// ViceDriftCam.asi: the native half of Vice Drift Cam for GTA VI, for ViceHook 0.24.0 or newer (MIT licence).
//
// Vice Shift's two cameras as a mod of their own (github.com/Claus-GS/ViceShift, 1.7.0): the drift chase camera and the
// in-car view, each the game's own camera, placed on every frame the game draws. No gearbox and no speed cap: nothing
// here touches how a car drives. The Lua mod (scripts\vice-drift-cam\main.lua) says what is wanted.
//
//   1. The chase camera: the game's third-person camera, placed by chasefx.h's rule.
//   2. The in-car view: the game's first-person camera, the driver's head leaning and looking into the slide as
//      Assetto Corsa's NeckFX does (neckfx.h).
//      The facts about the game (the cameras' last step, their fields, the view's component) are fp-drivecam's
//      (github.com/reqlay/fp-drivecam), FirstPersonRealism's (github.com/watafoki/FirstPersonRealism) and ViceHook's
//      own (camview.cpp), all MIT; the code here is our own.
//   3. Buttons, filtered in what the game reads from SDL_GetGamepadButton, after ViceHook's own hook there (so
//      ViceHook and the Lua mod still see them):
//      * D-pad up while driving: held, it is the camera's button; tapped, it is the game's (the phone). See upButton.
//      * the buttons that work the mod's menu while it is open, and R3 while the chase camera shows ("hide").
//      * Options, Share and the touchpad are held back for a frame or two while the mod's menu is on screen, until it
//        is gone: the pause menu holds the game's scripts, and ViceHook would go on showing the menu over it.
//
// Messages on ViceHook's event bus (all begin with "vicedriftcam:"):
//   Lua -> plugin  "state"  {"hide": SDL_GamepadButton bits, "up": 1 = D-pad up is the camera's button when held}, a
//                           few times a second and on every change. After 0.4 s of silence every button is the game's.
//                  "shown"  {"on": 1 = the menu was drawn this frame}
//                  "chase"  the chase camera's word, on every frame of the mod's (onChase)
//                  "neck"   the in-car view's options, five times a second while it is wanted (onNeck)
//                  "hello"  {} : asks for "plugin".   "meter" {} : asks for "spent", once a second.
//   plugin -> Lua  "plugin" {"build": "1.0.0", "hooked": bool}
//                  "next"   {} : D-pad up was held: the next camera
//                  "hold"   {"buttons": bits} : a press of Options, Share or the touchpad is being held back
//                  "chased" / "view"  how each camera is doing;  "spent" what the plugin's work took
#include <windows.h>
#ifdef _WIN32
#include <psapi.h>  // (for the shape of PSAPI_WORKING_SET_EX_INFORMATION alone: nothing of psapi.dll is used)
#endif

#include <atomic>
#include <cmath>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>

#include "chasefx.h"
#include "neckfx.h"
#include "version.h"

namespace {

#pragma pack(push, 1)
struct Ent {  // a script entity: two 8-byte cells in GTA VI
    uint64_t a, b;
    bool valid() const { return a || b; }
    bool operator==(const Ent& o) const { return a == o.a && b == o.b; }
    bool operator!=(const Ent& o) const { return !(*this == o); }
};
#pragma pack(pop)
static_assert(sizeof(Ent) == 16, "a script entity is 16 bytes");

using ScriptRegisterFn = void (*)(HMODULE, void (*)());
using ScriptUnregisterFn = void (*)(HMODULE);
using ScriptWaitFn = void (*)(DWORD);
using NativeInitFn = void (*)(uint64_t);
using NativePushFn = void (*)(uint64_t);
using NativeCallFn = uint64_t* (*)();
using EventHandler = void (*)(const char*, const char*, void*);
using EventSubscribeFn = int (*)(HMODULE, const char*, EventHandler, void*);
using EventEmitFn = BOOL (*)(const char*, const char*);
using LogLineFn = void (*)(const char*);
using UnloadHandlerRegisterFn = void (*)(HMODULE, void (*)());
using HookVersionFn = uint32_t (*)();
using GameBaseFn = void* (*)();
using MemReadFn = BOOL (*)(const void*, void*, size_t);
using MemWriteFn = BOOL (*)(void*, const void*, size_t);
using GameVersionFn = uint32_t (*)();
using GameBuildNameFn = int (*)(char*, int);

ScriptRegisterFn pScriptRegister;
ScriptUnregisterFn pScriptUnregister;
ScriptWaitFn pWait;
NativeInitFn pInit;
NativePushFn pPush;
NativeCallFn pCall;
EventSubscribeFn pSubscribe;
EventEmitFn pEmit;
LogLineFn pLog;
UnloadHandlerRegisterFn pUnloadHandlerRegister;
HookVersionFn pHookVersion;
GameBaseFn pGameBase;
MemReadFn pMemRead;
MemWriteFn pMemWrite;
GameVersionFn pGameVersion;
GameBuildNameFn pGameBuildName;

HMODULE g_module;

void log(const char* fmt, ...) {
    if (!pLog) return;
    char line[512] = "ViceDriftCam.asi: ";
    const size_t n = strlen(line);
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(line + n, sizeof(line) - n, fmt, ap);
    va_end(ap);
    pLog(line);
}

// ---- the game's memory, read on every frame -------------------------------------------------------------------------
// ViceHook's guarded read (memRead) asks Windows about the pages on every call: a system call or two, and where the
// game keeps its things (regions of gigabytes) that can take up to a millisecond. Several of them on every frame cost
// Vice Shift's first frame-by-frame camera about 20 frames a second.
// So a place in this code that reads the same block on every frame asks Windows itself, the quick way: are these one
// or two pages in the working set (so there, touched, no guard page) and readable (K32QueryWorkingSetEx, about the
// pages alone: under a microsecond). Yes: the block is copied as it is. No, or not known (a large page, a page not
// touched yet, a Windows without the call): ViceHook's guarded read, the long way, and its yes stands for that place
// and those pages for kPeekMs (each place a little apart from the others, kPeekApart, so that no frame waits for
// several). What the guarded read is for stays: memory that isn't there is never read. The car is the one thing a
// camera reads that the game can take away while the script thread is held: see carVouched().
constexpr ULONGLONG kPeekMs = 2000, kPeekApart = 170;
struct Peek {  // one place in this code that reads; one thread at a time
    uintptr_t first = 0, last = 0;  // the pages found readable
    ULONGLONG at = 0;               // and when
};

// Time spent at a place, summed by the thread that spends it; read and emptied by the script thread for the mod's
// developer page and log (the timer's own ticks: 100 ns on Windows).
int64_t g_perfHz = 0;
inline int64_t perfNow() {
    LARGE_INTEGER t;
    QueryPerformanceCounter(&t);
    return t.QuadPart;
}
struct Spent {
    std::atomic<int64_t> sum{0}, most{0};
    std::atomic<uint32_t> n{0};
    void add(int64_t t) {
        sum.fetch_add(t, std::memory_order_relaxed), n.fetch_add(1, std::memory_order_relaxed);
        int64_t m = most.load(std::memory_order_relaxed);
        while (t > m && !most.compare_exchange_weak(m, t, std::memory_order_relaxed)) {}
    }
    // microseconds: the average and the most since the last call, and how many
    void take(double* avg, double* top, uint32_t* count) {
        const uint32_t c = n.exchange(0, std::memory_order_relaxed);
        const int64_t s = sum.exchange(0, std::memory_order_relaxed), m = most.exchange(0, std::memory_order_relaxed);
        if (g_perfHz <= 0) {
            LARGE_INTEGER f;
            if (QueryPerformanceFrequency(&f)) g_perfHz = f.QuadPart;
        }
        const double us = g_perfHz > 0 ? 1e6 / double(g_perfHz) : 0.0;
        *avg = c ? double(s) * us / double(c) : 0.0, *top = double(m) * us, *count = c;
    }
};
Spent g_spentGuard, g_spentQuick, g_spentCamera, g_spentScript;  // ViceHook's guarded reads, the quick page questions,
                                                                 // the cameras' work on a frame, the script's tick

// Windows' quick question about pages, from kernel32 by name (Windows 7 on); without it everything goes the long way.
using PagesFn = BOOL (WINAPI*)(HANDLE, PVOID, DWORD);
PagesFn pPages;
constexpr DWORD kReadable = PAGE_READONLY | PAGE_READWRITE | PAGE_WRITECOPY | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE |
                            PAGE_EXECUTE_WRITECOPY;
// Pages FIRST to LAST are in the working set and readable, as far as Windows says now. A guard, no-access, free or
// never touched page is never in the working set; a large page is left to the long way, as ViceHook leaves it.
bool pagesThere(uintptr_t first, uintptr_t last) {
    if (!pPages || last - first > 1) return false;  // (what is read here is well under a page: one page or two)
    PSAPI_WORKING_SET_EX_INFORMATION ws[2];
    memset(ws, 0, sizeof(ws));
    const DWORD count = static_cast<DWORD>(last - first + 1);
    for (DWORD i = 0; i < count; i++) ws[i].VirtualAddress = reinterpret_cast<void*>((first + i) << 12);
    const int64_t t0 = perfNow();
    const BOOL ok = pPages(GetCurrentProcess(), ws, count * static_cast<DWORD>(sizeof(ws[0])));
    g_spentQuick.add(perfNow() - t0);
    if (!ok) return false;
    for (DWORD i = 0; i < count; i++) {
        const auto& v = ws[i].VirtualAttributes;
        const DWORD protection = static_cast<DWORD>(v.Win32Protection);
        if (!v.Valid || v.LargePage || v.Bad || !(protection & kReadable) || (protection & (PAGE_GUARD | PAGE_NOACCESS)))
            return false;
    }
    return true;
}

// ViceHook's guarded read, its time counted
bool ask(const void* from, void* out, size_t n) {
    const int64_t t0 = perfNow();
    const bool ok = pMemRead(from, out, n);
    g_spentGuard.add(perfNow() - t0);
    return ok;
}
bool peek(Peek& k, const void* from, void* out, size_t n) {
    const auto a = reinterpret_cast<uintptr_t>(from);
    if (a < 0x10000 || !n || a + n < a) return false;
    const uintptr_t first = a >> 12, last = (a + n - 1) >> 12;
    const ULONGLONG now = GetTickCount64();
    // (the long way's yes: each place asks again at its own pace, so that no frame has to wait for several of them)
    const ULONGLONG every = kPeekMs + kPeekApart * ((reinterpret_cast<uintptr_t>(&k) / sizeof(Peek)) % 8);
    if ((first == k.first && last == k.last && now - k.at < every) || pagesThere(first, last)) {
        memcpy(out, from, n);
        return true;
    }
    const bool ok = ask(from, out, n);
    if (ok) k.first = first, k.last = last, k.at = now;
    else k = Peek{};
    return ok;
}

// ---- natives, by the ids in ViceHook's natives.h. Script thread only.

Ent playerPed() {
    pInit(0x6471F11FF69D8A77ull);  // PLAYER::PLAYER_PED_ID
    const uint64_t* r = pCall();
    return Ent{r[0], r[1]};
}
Ent vehicleOf(Ent ped) {
    pInit(0xE5D157829F6B52FEull);  // PED::GET_VEHICLE_PED_IS_USING
    pPush(ped.a), pPush(ped.b), pPush(0);
    const uint64_t* r = pCall();
    return Ent{r[0], r[1]};
}
Ent driverOf(Ent car) {
    pInit(0x8F49AC9944BF22DDull);  // VEHICLE::GET_PED_IN_VEHICLE_SEAT, seat -1
    pPush(car.a), pPush(car.b), pPush(0xFFFFFFFFull);
    const uint64_t* r = pCall();
    return Ent{r[0], r[1]};
}
// ---- what the Lua mod asked for. Written on the script thread, read by the game's input threads too.

std::atomic<uint32_t> g_hide{0};        // SDL_GamepadButton bits
std::atomic<bool> g_upWanted{false};    // D-pad up is the camera's button when it is held (the player drives)
std::atomic<ULONGLONG> g_stateAt{0};    // when the mod last said so (GetTickCount64)
// ---- keeping buttons from the game: SDL_GetGamepadButton
//
// ViceHook hooks SDL_GetGamepadButton with MinHook, which puts a 5-byte jump (E9 rel32) at its start. This plugin
// points that jump at a small relay of its own, which jumps to hkButton, and hkButton calls where the jump went
// before (ViceHook's detour). The change is one atomic 8-byte compare-and-swap, so a thread running through the jump
// at that moment sees either the old target or the new one. Every two seconds the plugin looks again: if ViceHook
// hooked a new SDL3.dll, or took its hook off, the jump isn't ours any more and the plugin hooks again.

using SdlButtonFn = bool (*)(void*, int);
std::atomic<SdlButtonFn> g_next{nullptr};  // where the jump went before us: ViceHook's detour
uint8_t* g_target;                         // SDL_GetGamepadButton
HMODULE g_sdl;                             // the SDL3.dll it's in
uint64_t g_oldHead;                        // its first 8 bytes before us
uint64_t g_newHead;                        // and with our jump
uint8_t* g_relay;                          // the relay page; kept for the life of the process
std::atomic<bool> g_hooked{false};

// The mod's last word counts for 0.4 s: silent (the game paused, the mod off or failed), every button is the game's.
bool stateFresh(ULONGLONG now) { return now - g_stateAt.load(std::memory_order_relaxed) < 400; }

bool hiding(int button) {
    if (button < 0 || button > 31) return false;
    if (!(g_hide.load(std::memory_order_relaxed) & (1u << button))) return false;
    return stateFresh(GetTickCount64());
}

// ---- the pause menu and the map: their buttons held back until the mod's picture is off the screen
//
// A gated button is the game's at once (PASS) unless the mod has something on screen when it goes down. Then the
// game doesn't get it (HELD) until the mod says its picture is gone, or stops talking, or kGateMaxMs are over. From
// then it is the game's while it is down (PASS), or for kTapMs when it was let go meanwhile (TAP), so a short tap
// still opens the screen. A button that is PASS stays so until it is let go: one the game already has (the press
// that closed the pause menu, still down as the mod draws again) is never taken away and handed back.
constexpr uint32_t kGated = (1u << 4) | (1u << 6) | (1u << 20);  // Share, Options, the touchpad
constexpr ULONGLONG kGateMaxMs = 250;
constexpr ULONGLONG kTapMs = 100;
enum : int { GATE_IDLE, GATE_PASS, GATE_HELD, GATE_TAP };
struct Gate {
    std::atomic<int> state{GATE_IDLE};
    std::atomic<ULONGLONG> at{0};  // HELD: since when. TAP: until when
};
Gate g_gate[32];
std::atomic<bool> g_shown{false};       // the mod has something on screen
std::atomic<ULONGLONG> g_shownAt{0};    // when it last said so (GetTickCount64)
std::atomic<uint32_t> g_gateAsk{0};     // buttons held back that the mod hasn't been told of yet
std::atomic<uint32_t> g_gateHeld{0};    // presses held back and then given to the game, so far
std::atomic<uint32_t> g_gateLate{0};    // of them, those the mod didn't answer in time
std::atomic<uint32_t> g_gateWaited{0};  // ms the last one was held back

bool gateArmed(ULONGLONG now) {
    return g_shown.load(std::memory_order_relaxed) && now - g_shownAt.load(std::memory_order_relaxed) < 400;
}

// What the game gets for a gated button that reads DOWN (or up) now.
bool gate(int button, bool down, ULONGLONG now) {
    Gate& g = g_gate[button];
    switch (g.state.load(std::memory_order_relaxed)) {
    case GATE_PASS:
        if (!down) g.state.store(GATE_IDLE, std::memory_order_relaxed);
        return down;
    case GATE_HELD: {
        const ULONGLONG waited = now - g.at.load(std::memory_order_relaxed);
        const bool armed = gateArmed(now);
        if (armed && waited < kGateMaxMs) return false;
        g_gateWaited.store(static_cast<uint32_t>(waited), std::memory_order_relaxed);
        g_gateHeld.fetch_add(1, std::memory_order_relaxed);
        if (armed) g_gateLate.fetch_add(1, std::memory_order_relaxed);
        if (!down) g.at.store(now + kTapMs, std::memory_order_relaxed);
        g.state.store(down ? GATE_PASS : GATE_TAP, std::memory_order_relaxed);
        return true;
    }
    case GATE_TAP:
        if (now < g.at.load(std::memory_order_relaxed)) return true;
        g.state.store(down ? GATE_PASS : GATE_IDLE, std::memory_order_relaxed);
        return down;
    default:
        if (!down) return false;
        if (!gateArmed(now)) {
            g.state.store(GATE_PASS, std::memory_order_relaxed);
            return true;
        }
        g.at.store(now, std::memory_order_relaxed);
        g.state.store(GATE_HELD, std::memory_order_relaxed);
        g_gateAsk.fetch_or(1u << button, std::memory_order_relaxed);
        return false;
    }
}

// ---- D-pad up: tapped it is the game's (the phone), held it is the camera's
//
// Which of the two a press is can't be known as it goes down, so while the player drives (the mod says so, g_upWanted)
// the game doesn't get it yet (HELD). Let go before kUpHoldMs: the game gets it then, as a tap of kTapMs. Held that
// long: the mod is told to go to the next camera, once, and the game never hears of that press (TAKEN). A press that
// begins with L1 or R1 down (the game's weapon wheel, aiming) is the game's at once, and so is every press while the
// player doesn't drive or has the phone up (PASS). When the mod stops asking for it with a press HELD (he got out, the
// phone came up, a pause), the game gets the press from there on.
// With two pads connected the game reads both: a press belongs to the pad it began on, and the other's readings are
// passed on as they are.
constexpr int kUp = 11, kL1 = 9, kR1 = 10;
constexpr ULONGLONG kUpHoldMs = 450;
enum : int { UP_IDLE, UP_PASS, UP_HELD, UP_TAKEN, UP_TAP };
struct UpButton {
    std::atomic<int> state{UP_IDLE};
    std::atomic<ULONGLONG> at{0};      // HELD: since when. TAP: until when
    std::atomic<void*> pad{nullptr};   // the pad the press is on
};
UpButton g_up;
std::atomic<uint32_t> g_upNext{0};     // holds the mod hasn't been told of yet
std::atomic<uint32_t> g_upTaps{0};     // taps handed on, so far

// What the game gets for D-pad up that reads DOWN (or up) now on PAD.
bool upButton(void* pad, bool down, ULONGLONG now, SdlButtonFn next) {
    UpButton& u = g_up;
    const int state = u.state.load(std::memory_order_relaxed);
    const auto to = [&](int s) { u.state.store(s, std::memory_order_relaxed); };
    if (state != UP_IDLE && pad != u.pad.load(std::memory_order_relaxed)) {
        // (the pad it was on is gone, pulled out in the middle of a press: that press is over)
        if (!down || now - u.at.load(std::memory_order_relaxed) < 10000) return down;
        to(UP_IDLE);
        return down;
    }
    const bool wanted = g_upWanted.load(std::memory_order_relaxed) && stateFresh(now);
    switch (state) {
    case UP_PASS:
        if (!down) to(UP_IDLE);
        return down;
    case UP_TAKEN:
        if (!down) to(UP_IDLE);
        return false;
    case UP_HELD: {
        const ULONGLONG held = now - u.at.load(std::memory_order_relaxed);
        if (down && wanted && held < kUpHoldMs) return false;
        if (down && wanted) {
            to(UP_TAKEN);
            g_upNext.fetch_add(1, std::memory_order_relaxed);
            return false;
        }
        if (down) return to(UP_PASS), true;
        g_upTaps.fetch_add(1, std::memory_order_relaxed);
        u.at.store(now + kTapMs, std::memory_order_relaxed);
        to(UP_TAP);
        return true;
    }
    case UP_TAP:
        if (now < u.at.load(std::memory_order_relaxed)) return true;
        to(down ? UP_PASS : UP_IDLE);
        return down;
    default:
        if (!down) return false;
        u.pad.store(pad, std::memory_order_relaxed), u.at.store(now, std::memory_order_relaxed);
        if (!wanted || next(pad, kL1) || next(pad, kR1)) return to(UP_PASS), true;
        to(UP_HELD);
        return false;
    }
}
// Hidden from the game altogether (the mod's menu is open and the arrow works it): a press that is down stays the
// mod's until it is let go, so the menu closing hands the game no arrow held down.
void upHidden(void* pad, bool down, ULONGLONG now) {
    if (g_up.state.load(std::memory_order_relaxed) != UP_IDLE && pad != g_up.pad.load(std::memory_order_relaxed)) return;
    if (down) g_up.pad.store(pad, std::memory_order_relaxed), g_up.at.store(now, std::memory_order_relaxed);
    g_up.state.store(down ? UP_TAKEN : UP_IDLE, std::memory_order_relaxed);
}

// What the game read, for ViceHook.log: each button's reads, and the reads where a held button was kept from it.
std::atomic<uint32_t> g_reads[32];
std::atomic<uint32_t> g_kept[32];

bool hkButton(void* pad, int button) {
    const SdlButtonFn next = g_next.load(std::memory_order_acquire);
    const bool down = next ? next(pad, button) : false;
    if (button < 0 || button > 31) return down;
    g_reads[button].fetch_add(1, std::memory_order_relaxed);
    const bool hidden = hiding(button);
    if (hidden && button == kUp) upHidden(pad, down, GetTickCount64());
    if (down && hidden) {
        g_kept[button].fetch_add(1, std::memory_order_relaxed);
        return false;
    }
    if (button == kUp && next && !hidden) return upButton(pad, down, GetTickCount64(), next);
    if (kGated & (1u << button)) return gate(button, down, GetTickCount64());
    return down;
}

const char* buttonName(int b) {
    static const char* const names[] = {"Cross", "Circle", "Square", "Triangle", "Share", "PS", "Options", "L3", "R3",
                                        "L1", "R1", "D-pad up", "D-pad down", "D-pad left", "D-pad right"};
    return b >= 0 && b < 15 ? names[b] : b == 20 ? "the touchpad" : "a button";
}

// On the script thread, every frame: tells the mod of D-pad up held, and ViceHook.log of the first of each kind.
void upTick() {
    static bool saidHold, saidTap;
    if (g_upNext.exchange(0, std::memory_order_relaxed)) {
        if (pEmit) pEmit("vicedriftcam:next", "{}");
        if (!saidHold) saidHold = true, log("D-pad up held: the next camera (the game never got the press)");
    }
    if (!saidTap && g_upTaps.load(std::memory_order_relaxed)) {
        saidTap = true;
        log("D-pad up tapped: handed to the game as it was let go");
    }
}

// On the script thread, every frame: tells the mod of a press being held back, and ViceHook.log of the first one
// that was held back and of the first few the mod didn't answer in time.
void gateTick() {
    static uint32_t late;
    static bool said;
    if (const uint32_t ask = g_gateAsk.exchange(0, std::memory_order_relaxed)) {
        char json[48];
        snprintf(json, sizeof(json), "{\"buttons\":%u}", static_cast<unsigned>(ask));
        if (pEmit) pEmit("vicedriftcam:hold", json);
    }
    const unsigned waited = static_cast<unsigned>(g_gateWaited.load(std::memory_order_relaxed));
    const uint32_t l = g_gateLate.load(std::memory_order_relaxed);
    if (l != late) {
        late = l;
        if (l <= 5)
            log("a pause or map press went to the game after %u ms with the mod's picture still up: the mod didn't "
                "answer in time",
                waited);
    } else if (!said && g_gateHeld.load(std::memory_order_relaxed) > l) {
        said = true;
        log("a pause or map press was held back %u ms, until the mod's menu was off the screen", waited);
    }
}

// Once a second: says in ViceHook.log that the game reads the pad here, the first time each hidden button was
// pressed and kept from the game, and when the game doesn't read a button that should be hidden.
void reportReads(ULONGLONG now) {
    static ULONGLONG at, hiddenMs;
    static uint32_t reads[32], kept[32];
    static bool saidReads, saidKept[32], saidMissing;
    if (now - at < 1000) return;
    const ULONGLONG span = at ? now - at : 0;
    at = now;
    const uint32_t mask = now - g_stateAt.load(std::memory_order_relaxed) < 400 ? g_hide.load() : 0u;
    uint32_t total = 0, hiddenReads = 0;
    for (int b = 0; b < 32; b++) {
        const uint32_t r = g_reads[b].load(std::memory_order_relaxed), k = g_kept[b].load(std::memory_order_relaxed);
        const uint32_t dr = r - reads[b], dk = k - kept[b];
        reads[b] = r, kept[b] = k;
        total += dr;
        if (mask & (1u << b)) hiddenReads += dr;
        if (dk && !saidKept[b]) {
            saidKept[b] = true;
            log("%s pressed: kept from the game (it read %s %u times in the last second)", buttonName(b),
                buttonName(b), dr);
        }
    }
    if (!span) return;
    if (total && !saidReads) {
        saidReads = true;
        log("the game reads the pad through SDL_GetGamepadButton, about %u times a second",
            static_cast<unsigned>(total * 1000ull / span));
    }
    if (mask && g_hooked.load()) {
        hiddenMs = hiddenReads ? 0 : hiddenMs + span;
        if (hiddenMs > 15000 && !saidMissing) {
            saidMissing = true;
            log("for 15 s the game hasn't read the hidden buttons through SDL_GetGamepadButton: it reads them some "
                "other way here, so they can't be kept from it");
        }
    }
}

// Can a 5-byte jump or call at FROM go to P?
bool inReach(const uint8_t* from, const uint8_t* p) {
    const intptr_t d = reinterpret_cast<intptr_t>(p) - reinterpret_cast<intptr_t>(from + 5);
    return d < INT32_MAX - 64 && d > INT32_MIN + 64;
}

// A page of its own within 2 GB of TARGET with the N bytes of CODE in it, ready to run. Null when there is none free.
uint8_t* codeNear(const uint8_t* target, const uint8_t* code, size_t n) {
    SYSTEM_INFO si;
    GetSystemInfo(&si);
    const uintptr_t gran = si.dwAllocationGranularity;
    const uintptr_t base = reinterpret_cast<uintptr_t>(target) & ~(gran - 1);
    for (uintptr_t i = 1; i < 0x7000; i++) {
        for (int side = 0; side < 2; side++) {
            const uintptr_t at = side ? base + i * gran : base - i * gran;
            if (side == 0 && at > base) continue;  // wrapped below zero
            auto* p = static_cast<uint8_t*>(
                VirtualAlloc(reinterpret_cast<void*>(at), n, MEM_RESERVE | MEM_COMMIT, PAGE_EXECUTE_READWRITE));
            if (!p) continue;
            if (!inReach(target, p)) {
                VirtualFree(p, 0, MEM_RELEASE);
                continue;
            }
            memcpy(p, code, n);
            DWORD was;
            VirtualProtect(p, n, PAGE_EXECUTE_READ, &was);
            FlushInstructionCache(GetCurrentProcess(), p, n);
            return p;
        }
    }
    return nullptr;
}

// A page within 2 GB of TARGET with a jump to hkButton in it, for a 5-byte jump at TARGET to reach. The one made
// before is used again while it is in reach.
uint8_t* relayNear(uint8_t* target) {
    if (g_relay && inReach(target, g_relay)) return g_relay;
    uint8_t code[14] = {0xFF, 0x25};  // jmp [rip+0]
    const uint64_t abs = reinterpret_cast<uint64_t>(&hkButton);
    memcpy(code + 6, &abs, 8);
    uint8_t* p = codeNear(target, code, sizeof(code));
    if (p) g_relay = p;
    return p;
}

bool swapHead(uint8_t* fn, uint64_t want, uint64_t have) {
    DWORD was;
    if (!VirtualProtect(fn, 8, PAGE_EXECUTE_READWRITE, &was)) return false;
    const LONG64 seen = InterlockedCompareExchange64(reinterpret_cast<volatile LONG64*>(fn), static_cast<LONG64>(want),
                                                     static_cast<LONG64>(have));
    DWORD tmp;
    VirtualProtect(fn, 8, was, &tmp);
    FlushInstructionCache(GetCurrentProcess(), fn, 8);
    return static_cast<uint64_t>(seen) == have;
}

enum HookResult { HOOK_DONE, HOOK_WAIT, HOOK_NO };

// Only over a 5-byte jump that is already there (ViceHook's hook), and only with one atomic 8-byte write.
HookResult tryHook() {
    HMODULE sdl = GetModuleHandleW(L"SDL3.dll");
    if (!sdl) return HOOK_WAIT;  // the runner hasn't loaded SDL 3 (yet)
    auto* fn = reinterpret_cast<uint8_t*>(GetProcAddress(sdl, "SDL_GetGamepadButton"));
    if (!fn) {
        log("SDL3.dll has no SDL_GetGamepadButton: the mod's buttons can't work on the pad");
        return HOOK_NO;
    }
    if (reinterpret_cast<uintptr_t>(fn) & 7) {
        log("SDL_GetGamepadButton isn't 8-byte aligned: not hooked");
        return HOOK_NO;
    }
    uint64_t head;
    memcpy(&head, fn, 8);
    if ((head & 0xFF) != 0xE9) return HOOK_WAIT;  // ViceHook hasn't hooked it yet
    int32_t rel;
    memcpy(&rel, fn + 1, 4);
    uint8_t* next = fn + 5 + rel;
    uint8_t* relay = relayNear(fn);
    if (!relay) {
        log("no memory near SDL3.dll for a jump: the mod's buttons can't work on the pad");
        return HOOK_NO;
    }
    uint8_t bytes[8];
    memcpy(bytes, &head, 8);
    const int32_t ours = static_cast<int32_t>(relay - (fn + 5));
    memcpy(bytes + 1, &ours, 4);
    uint64_t mine;
    memcpy(&mine, bytes, 8);
    g_next.store(reinterpret_cast<SdlButtonFn>(next), std::memory_order_release);  // before the jump goes live
    if (!swapHead(fn, mine, head)) return HOOK_WAIT;  // it changed under us: next time
    g_target = fn, g_sdl = sdl, g_oldHead = head, g_newHead = mine;
    g_hooked.store(true);
    log("the pad's buttons can be worked with (SDL_GetGamepadButton, after ViceHook's hook)");
    return HOOK_DONE;
}

// Is our jump still the one at SDL_GetGamepadButton?
bool stillHooked() {
    if (GetModuleHandleW(L"SDL3.dll") != g_sdl) return false;  // SDL3.dll was loaded again: ViceHook hooks the new one
    uint64_t head;
    memcpy(&head, g_target, 8);
    return head == g_newHead;
}

void unhook() {
    if (!g_hooked.exchange(false)) return;
    if (GetModuleHandleW(L"SDL3.dll") == g_sdl) swapHead(g_target, g_oldHead, g_newHead);  // only if it's still ours
    // The relay page stays, pointing at this module: a thread may be on its way through it. After an unload the
    // jump no longer leads there, as the swap above put ViceHook's own target back.
}

// ---- the mods that have these cameras already
//
// Vice Shift and ViceUnleashed hook the same pad function and the same camera calls, and each hooks the pad again when
// it finds another jump over its own. Two mods doing that end up calling each other without end, which crashes the
// game. So with either of them loaded this plugin hooks nothing, and says so to the mod (hello's "other").
void sayHello();
const char* g_other;  // script thread

const char* otherMod() {
    if (GetModuleHandleW(L"ViceUnleashed.asi")) return "ViceUnleashed";
    if (GetModuleHandleW(L"ViceShift.asi")) return "Vice Shift";
    return nullptr;
}

// Looks for them again. True: one is there. Our jump comes out if it is still the one at the function; under another's
// it stays where it is, and is not put back on top.
bool standsBack() {
    const char* const other = otherMod();
    if (other != g_other) {
        g_other = other;
        if (other) log("%s is loaded and has the same cameras: this plugin does nothing beside it", other);
        if (other && g_hooked.load() && stillHooked()) unhook();
        sayHello();
    }
    return other != nullptr;
}

// ---- the game build the addresses belong to
//
// Two checks before anything is hooked or called: ViceHook names this executable 1.0.2.1 (its timestamp, or its build
// name), and the bytes at each place are the ones it has there.
constexpr uint32_t kBuildStamp = 1794606036u;    // the executable's PE timestamp: Xbox Series 1.0.2.1 (ViceHook's main.h)
constexpr uintptr_t kGuidToVehicle = 0x4372D0;   // RVA in game build 1.0.2.1
using GuidToVehicleFn = void* (*)(const Ent*);

// Is this the game executable the addresses belong to? SAID gets what ViceHook calls it, for the log.
bool knownBuild(char* said, size_t cap) {
    const uint32_t stamp = pGameVersion ? pGameVersion() : 0;
    char name[64] = "";
    if (pGameBuildName) pGameBuildName(name, static_cast<int>(sizeof(name)) - 1);
    name[sizeof(name) - 1] = 0;
    snprintf(said, cap, "%s, timestamp %u", name[0] ? name : "a build ViceHook has no name for",
             static_cast<unsigned>(stamp));
    return stamp == kBuildStamp || strstr(name, "1.0.2.1") != nullptr;
}

// ---- the in-car view (build 1.0.2.1)
//
// The game works its first-person camera out afresh each frame, and the last thing it does with it is one call. That
// call goes through a small thunk of ours first: it hands the finished camera to onFirstPerson, which adds the lean and
// the look neckfx.h works out, and then goes on to the game's own function as if nothing had been in between. The game
// rebuilds the camera on the next frame, so nothing adds up, and with nothing to add nothing is written.
//
// Only the 4 bytes that say where the call goes are changed, in one 8-byte write; the thunk is a CALL's target, not a
// jump's, so the stack is as the game's function expects it. When another mod has that call already, it is left alone.
//
// First person itself is asked for as ViceHook's cameraViewModeSet does (newer than the 0.24.0 this plugin runs on):
// the view's component takes a request each frame, and is given third person and then its own "no request" back.

constexpr uintptr_t kFinalizeCall = 0x0420C5A1, kFinalize = 0x00FBCF70;  // the call, and the function it goes to
constexpr uintptr_t kViewState = 0x05047900, kViewStateVtable = 0x065B7D70;
constexpr uintptr_t kFirstPersonVtable = 0x065B5F10, kLookVtable = 0x065B8C00;
constexpr uintptr_t kGameMs = 0x0ABBEF40, kGameStep = 0x0ABBEF4C;  // the game's timer, and this frame's length on it (s)
const uint8_t kFinalizeCallBytes[5] = {0xE8, 0xCA, 0x09, 0xDB, 0xFC};

constexpr size_t kViewMode = 0x98, kViewRequest = 0xA8;              // int32: 0 third person, 2 first person, -1 none
constexpr size_t kLookHelper = 0x1080, kLookedAt = 0x1B80;           // in the camera: when the player last looked round
constexpr int32_t kThird = 0, kFirstPerson = 2, kNoRequest = -1;
constexpr uint32_t kLookRestMs = 1500;  // after the player's own look the head stays the game's this long
// The hood and bumper views, from the driver's eyes: metres ahead of them and below them (mountShift)
constexpr float kHoodAhead = 0.85f, kHoodDown = 0.05f, kBumperAhead = 2.6f, kBumperDown = 0.65f;

#define VS_MS_ABI __attribute__((ms_abi))  // (the game's calling convention; the tests run this on Linux)

struct Packed {  // a place as the game keeps it: metres inside a 32 m square, and which square
    float x, y, z;
    int16_t sx, sy;
};
struct Axis {
    float x, y, z, pad;
    neckfx::Vec vec() const { return {x, y, z}; }
    void set(neckfx::Vec v) { x = v.x, y = v.y, z = v.z; }
};
struct Pose {  // the same in a camera (+0x20) and in a car (+0x40)
    Axis right, forward, up;
    Packed at;
};
static_assert(sizeof(Pose) == 0x40, "three axes and a packed place");

std::atomic<bool> g_neckWant{false}, g_neckLook{false};  // what the mod asked for
std::atomic<float> g_neckSlide{0.5f}, g_neckTrack{0.7f}, g_neckSteer{0.f}, g_neckFar{20.f};  // NeckFX's options
std::atomic<float> g_optLean{1.f}, g_optTilt{1.f}, g_optPush{1.f}, g_optBumps{1.f};  // ours: shares of NeckFX's own
std::atomic<float> g_optUp{0.f}, g_optFwd{0.f};                                      // the head from the seat's place, m
std::atomic<float> g_optSlidePace{1.f}, g_optSteerPace{1.f}, g_optRoadPace{1.f};     // how fast each look follows
std::atomic<float> g_optSlideFrom{1.f};                                              // NeckFX's dead zone, the share kept
std::atomic<int> g_optView{0};                                                       // 0 the seat, 1 the hood, 2 the bumper
std::atomic<float> g_neckUp{0.f}, g_neckFwd{0.f};                                              // the head from the seat, m
std::atomic<ULONGLONG> g_neckAt{0};                      // and when
std::atomic<uint8_t*> g_neckCar{nullptr};                // the player's CVehicle while the view is wanted
// When the script thread last handed a car to a camera's thread (GetTickCount64): the game was running then and the
// car was there. A camera reads the car as it is only while that is no older than kVouchMs; with the script thread
// held up (a loading screen, the pause menu) it asks first, as before.
constexpr ULONGLONG kVouchMs = 150;
std::atomic<ULONGLONG> g_carVouchedAt{0};
inline bool carVouched() { return GetTickCount64() - g_carVouchedAt.load(std::memory_order_relaxed) < kVouchMs; }
std::atomic<uint32_t> g_neckFrames{0};                   // for the log: frames worked on, the furthest look and lean
std::atomic<float> g_neckTurn{0.f}, g_neckLean{0.f};
bool g_neckIn;                                           // the call goes through our thunk (script thread)
const char* g_neckWhy;                                   // why it doesn't; tried once a load
uint8_t* g_neckCell;                                     // the 8 bytes the call is in
uint64_t g_neckOld, g_neckNew;                           // as the game has them, and with our call

bool sound(const Pose& p) {
    for (const Axis* a : {&p.right, &p.forward, &p.up}) {
        const float n = neckfx::dot(a->vec(), a->vec());
        if (!(n > 0.8f && n < 1.2f)) return false;  // (not a number fails too)
    }
    return std::fabs(neckfx::dot(p.right.vec(), p.forward.vec())) < 0.05f && std::isfinite(p.at.x) &&
           std::isfinite(p.at.y) && std::isfinite(p.at.z);
}

// Moves a place by D metres. The square changes only when the place leaves it.
Packed moved(Packed p, neckfx::Vec d) {
    const auto along = [](float& v, int16_t& square, float by) {
        const bool inside = v >= 0;
        v += by;
        if (v >= 32) v -= 32, square++;
        else if (v < (inside ? 0 : -32)) v += 32, square--;
    };
    along(p.x, p.sx, d.x), along(p.y, p.sy, d.y);
    p.z += d.z;
    return p;
}

// What the head does, from the car's place on each frame. Only the thread the game works its camera out on uses it.
class Head {
public:
    // The lean for this frame, at the game's time MS with a frame STEP seconds long. LOOK: the head may turn. REACH: how
    // many metres ahead the road look goes.
    neckfx::Lean at(const Pose& car, uint32_t ms, float step, bool look, const neckfx::Settings& s, float reach) {
        if (known_ && ms == ms_) return lean_;  // the same frame again, or the game is paused: as it is
        const uint32_t gap = ms - ms_;
        if (!known_ || gap > 350) {  // the first frame, or the first after a break
            *this = Head();
            known_ = true, ms_ = ms, was_ = car.at, rightWas_ = car.right.vec(), mix_ = look ? 1.f : 0.f;
            return lean_;
        }
        // the time since the last frame: the game's own step, or its timer when a frame was missed in between
        float dt = std::isfinite(step) && step >= 0.0005f && step <= 0.25f ? step : float(gap) * 0.001f;
        if (float(gap) > dt * 1500.f + 1.5f) dt = float(gap) * 0.001f;
        ms_ = ms;

        const neckfx::Vec right = car.right.vec(), forward = car.forward.vec(), up = car.up.vec();
        neckfx::Vec v{(car.at.x - was_.x + 32.f * float(car.at.sx - was_.sx)) / dt,
                      (car.at.y - was_.y + 32.f * float(car.at.sy - was_.sy)) / dt, (car.at.z - was_.z) / dt};
        was_ = car.at;
        neckfx::Car c;
        c.dt = dt;
        if (neckfx::dot(v, v) > 200.f * 200.f) {  // no car goes 720 km/h: it was put somewhere else
            c.teleported = true, moving_ = false;
            v = {};
        } else {
            const neckfx::Vec a = moving_ ? (v + v_ * -1.f) * (1.f / dt) : neckfx::Vec{};
            const auto g = [](float ms2) { return std::clamp(ms2 / 9.81f, -6.f, 6.f); };
            c.side = neckfx::dot(v, right), c.speed = std::sqrt(neckfx::dot(v, v));
            c.gSide = g(neckfx::dot(a, right)), c.gUp = g(neckfx::dot(a, up)), c.gForward = g(neckfx::dot(a, forward));
            const float ahead = neckfx::dot(v, forward);
            road(c, ahead, reach);
            wheels(c, ahead, neckfx::dot(forward, rightWas_) / dt);
            moving_ = true;
        }
        v_ = v, rightWas_ = right;

        mix_ = std::clamp(mix_ + (look ? dt / 0.7f : -dt / 0.15f), 0.f, 1.f);
        c.lookMix = mix_ * mix_ * (3 - 2 * mix_);
        return lean_ = neck_.step(c, s);
    }
    void reset() { *this = Head(); }

private:
    // The road ahead. GTA VI has no racing line to look along, so it is taken to be the bend the car is on now,
    // carried on for as far as NeckFX looks ahead.
    static void road(neckfx::Car& c, float ahead, float reach) {
        const float v = std::hypot(c.side, ahead);
        if (v <= 1.5f) return;
        const float curve = (c.gSide * ahead - c.gForward * c.side) * 9.81f / (v * v * v);  // 1 / the bend's radius
        const float way = std::atan2(c.side, ahead) + std::clamp(curve * reach / 2, -1.f, 1.f);
        c.roadSide = std::sin(way), c.roadForward = std::cos(way);
    }
    // The front wheels' angle, for the steering look: the way the front axle goes over the ground, which is where a
    // driver holds them, in a bend and against a slide. TURN: the nose's turning, radians a second, + to the right.
    static void wheels(neckfx::Car& c, float ahead, float turn) {
        const float axle = 1.35f, lock = 0.663f;  // metres ahead of the car's middle; 38 degrees
        c.tyreSide = 0;  // (rolling, so not slipping)
        const float side = c.side + std::clamp(turn, -10.f, 10.f) * axle;
        const float angle = std::atan(side / std::max(std::fabs(ahead), 0.5f));
        c.steer = std::clamp(ahead < -0.5f ? -angle : angle, -lock, lock);
        c.tyreSpeed = std::hypot(side, ahead);
    }

    neckfx::Neck neck_;
    neckfx::Lean lean_;
    neckfx::Vec v_, rightWas_;
    Packed was_{};
    uint32_t ms_ = 0;
    float mix_ = 0;
    bool known_ = false, moving_ = false;
};
Head g_head;
std::atomic_flag g_headBusy = ATOMIC_FLAG_INIT;

void raise(std::atomic<float>& most, float v) {
    if (v > most.load(std::memory_order_relaxed)) most.store(v, std::memory_order_relaxed);
}

// The view straight ahead when the in-car view starts.
// The game's first person comes up looking wherever its camera looked before, sideways out of a slide. From the
// first frame the view is turned round the car's up axis onto the nose, by as much as the game's view is off it,
// until the game's own view has come round to the nose (within 2 degrees) or the player looks round himself; then
// what is left of it is let go over 0.3 s. Nothing is written while there is nothing to turn.
struct Centre {
    bool armed = true, on = false;
    float share = 0;
} g_centre;
neckfx::Vec turnedRound(neckfx::Vec v, neckfx::Vec axis, float angle) {  // (Rodrigues; AXIS a unit vector)
    const float c = std::cos(angle), s = std::sin(angle);
    return v * c + neckfx::cross(axis, v) * s + axis * (neckfx::dot(axis, v) * (1 - c));
}
// Turns POSE's axes; true when it changed them.
bool centreView(Pose& pose, const Pose& car, bool looking, float step) {
    Centre& k = g_centre;
    const neckfx::Vec f = pose.forward.vec();
    const float off = std::atan2(neckfx::dot(f, car.right.vec()), neckfx::dot(f, car.forward.vec()));
    if (k.armed) k.armed = false, k.on = true, k.share = 1;
    if (k.on && (looking || std::fabs(off) < 0.035f)) k.on = false;
    if (!k.on) k.share = std::max(0.f, k.share - std::clamp(step, 0.f, 0.1f) / 0.3f);
    const float angle = off * k.share;  // (about the car's up axis, from its right towards its nose)
    if (!(std::fabs(angle) > 1e-5f)) return false;
    const neckfx::Vec up = car.up.vec();
    pose.forward.set(neckfx::unit(turnedRound(f, up, angle)));
    pose.right.set(neckfx::unit(turnedRound(pose.right.vec(), up, angle)));
    pose.up.set(neckfx::unit(turnedRound(pose.up.vec(), up, angle)));
    return true;
}

// The hood and bumper views. The game's first-person camera is kept, with its own looking round, and moved from the
// driver's eyes to a place on the car's middle line: over the hood just ahead of the windscreen, or ahead of the
// bumper, low. The game gives a plugin no car sizes, so the place is measured from the driver's eyes, which sit
// much the same way behind the windscreen in every car; the menu's height and forward move it.
// How far to move the camera, in the world's axes. VIEW: 1 the hood, 2 the bumper.
neckfx::Vec mountShift(const Pose& cam, const Pose& car, int view) {
    const neckfx::Vec right = car.right.vec(), forward = car.forward.vec(), up = car.up.vec();
    const neckfx::Vec eyes{cam.at.x - car.at.x + 32.f * float(cam.at.sx - car.at.sx),
                           cam.at.y - car.at.y + 32.f * float(cam.at.sy - car.at.sy), cam.at.z - car.at.z};
    if (!(neckfx::dot(eyes, eyes) < 5.f * 5.f)) return {};  // (not a seat in this car: left where it is)
    const float ahead = view == 2 ? kBumperAhead : kHoodAhead, down = view == 2 ? kBumperDown : kHoodDown;
    return right * -neckfx::dot(eyes, right) + forward * ahead + up * -down;
}

void leanCamera(uint8_t* cam) {
    auto* base = static_cast<uint8_t*>(pGameBase());
    uint8_t* car = g_neckCar.load(std::memory_order_acquire);
    if (!car) return g_centre = Centre(), g_head.reset();
    struct { uint64_t vtable; uint8_t between[0x18]; Pose pose; } c;
    Pose p;
    static Peek atCamera, atCar, atHelper, atLooked;  // (the camera's thread)
    if (!carVouched()) atCar = Peek{};
    if (!peek(atCamera, cam, &c, sizeof(c)) || c.vtable != reinterpret_cast<uint64_t>(base + kFirstPersonVtable)) return;
    if (!peek(atCar, car + 0x40, &p, sizeof(p)) || !sound(p) || !sound(c.pose)) return g_head.reset();
    uint32_t ms;
    float step;
    memcpy(&ms, base + kGameMs, 4), memcpy(&step, base + kGameStep, 4);
    // the player's own look round (the right stick, the mouse) goes before the head's
    bool look = g_neckLook.load(std::memory_order_relaxed);
    uint64_t helper = 0;
    struct { uint32_t at; uint8_t now; } looked{};
    const bool known = peek(atHelper, cam + kLookHelper, &helper, 8) &&
                       helper == reinterpret_cast<uint64_t>(base + kLookVtable) &&
                       peek(atLooked, cam + kLookedAt, &looked, 5);
    if (look && known) look = !looked.now && !(looked.at && ms - looked.at < kLookRestMs);
    const bool centred = centreView(c.pose, p, !g_neckLook.load(std::memory_order_relaxed) || (known && looked.now), step);

    neckfx::Settings s;
    s.slideLook = g_neckSlide.load(std::memory_order_relaxed), s.roadLook = g_neckTrack.load(std::memory_order_relaxed);
    s.steerLook = g_neckSteer.load(std::memory_order_relaxed);
    s.lean = g_optLean.load(std::memory_order_relaxed), s.tilt = g_optTilt.load(std::memory_order_relaxed);
    s.push = g_optPush.load(std::memory_order_relaxed), s.bumps = g_optBumps.load(std::memory_order_relaxed);
    s.seatUp = g_optUp.load(std::memory_order_relaxed), s.seatForward = g_optFwd.load(std::memory_order_relaxed);
    s.slideSpeed = g_optSlidePace.load(std::memory_order_relaxed);
    s.steerSpeed = g_optSteerPace.load(std::memory_order_relaxed);
    s.roadSpeed = g_optRoadPace.load(std::memory_order_relaxed);
    s.slideFrom = g_optSlideFrom.load(std::memory_order_relaxed);
    const int view = g_optView.load(std::memory_order_relaxed);
    s.rigid = view != 0;
    const neckfx::Lean l = g_head.at(p, ms, step, look, s, g_neckFar.load(std::memory_order_relaxed));
    const neckfx::Vec mount = view != 0 ? mountShift(c.pose, p, view) : neckfx::Vec{};
    const bool mounted = neckfx::dot(mount, mount) > 1e-8f;
    if (mounted) c.pose.at = moved(c.pose.at, mount);
    g_neckFrames.fetch_add(1, std::memory_order_relaxed);
    const float most = std::max({std::fabs(l.lookSide), std::fabs(l.lookUp), std::fabs(l.tiltSide),
                                 std::fabs(l.moveSide), std::fabs(l.moveUp), std::fabs(l.moveForward)});
    const bool leaning = most > 1e-6f;
    if (!leaning && !centred && !mounted) return;  // nothing to add (standing), or not a number
    neckfx::Vec shift;
    if (leaning) {
        neckfx::Vec right, forward = c.pose.forward.vec(), up = c.pose.up.vec();
        neckfx::apply(l, p.right.vec(), p.up.vec(), p.forward.vec(), right, forward, up, shift);
        c.pose.right.set(right), c.pose.forward.set(forward), c.pose.up.set(up);
        c.pose.at = moved(c.pose.at, shift);
    }
    if (!sound(c.pose)) return;
    memcpy(cam + 0x20, &c.pose, sizeof(Pose));  // (the camera the game is working on: alive and its own)
    raise(g_neckTurn, std::fabs(l.lookSide));
    raise(g_neckLean, std::sqrt(neckfx::dot(shift, shift)));
}

VS_MS_ABI void onFirstPerson(uint8_t* cam) {
    if (!cam || g_headBusy.test_and_set(std::memory_order_acquire)) return;
    const int64_t t0 = perfNow();
    leanCamera(cam);
    g_spentCamera.add(perfNow() - t0);
    g_headBusy.clear(std::memory_order_release);
}

// Our thunk's code: keeps every register the call's target may read, hands the camera (in rsi there) to CALLBACK,
// and jumps on to the game's function with the call's own return address still on the stack.
size_t neckThunk(uint8_t* out, const void* target, const void* callback) {
    uint8_t* p = out;
    const auto put = [&](std::initializer_list<uint8_t> bytes) { for (uint8_t b : bytes) *p++ = b; };
    const auto address = [&](const void* a) { memcpy(p, &a, 8), p += 8; };
    put({0x9C, 0x50, 0x51, 0x52, 0x41, 0x50, 0x41, 0x51, 0x41, 0x52, 0x41, 0x53});  // pushfq; push rax rcx rdx r8-r11
    put({0x48, 0x81, 0xEC, 0x88, 0, 0, 0});                                         // sub rsp, 88h: the stack aligned
    for (int x = 0; x < 6; x++) put({0xF3, 0x0F, 0x7F, uint8_t(0x44 | x << 3), 0x24, uint8_t(0x20 + 16 * x)});
    put({0x48, 0x89, 0xF1, 0x48, 0xB8}), address(callback);  // mov rcx, rsi; mov rax, callback
    put({0xFF, 0xD0});                                                              // call rax
    for (int x = 0; x < 6; x++) put({0xF3, 0x0F, 0x6F, uint8_t(0x44 | x << 3), 0x24, uint8_t(0x20 + 16 * x)});
    put({0x48, 0x81, 0xC4, 0x88, 0, 0, 0});
    put({0x41, 0x5B, 0x41, 0x5A, 0x41, 0x59, 0x41, 0x58, 0x5A, 0x59, 0x58, 0x9D});
    put({0xFF, 0x25, 0, 0, 0, 0}), address(target);                                 // jmp [rip+0]
    return size_t(p - out);
}

// The hook, once a load. NULL when it is in, else why not (plain words, no quotes: it goes into a JSON string).
const char* hookNeck() {
    if (g_neckIn) return nullptr;
    if (g_neckWhy) return g_neckWhy;
    if (!pGameBase || !pMemRead || !pMemWrite || !(pGameVersion || pGameBuildName))
        return g_neckWhy = "ViceHook is too old for the in-car view";
    char said[128];
    if (!knownBuild(said, sizeof(said))) {
        log("the in-car view is known in game build 1.0.2.1 only; ViceHook says this one is %s", said);
        return g_neckWhy = "this game build isn't 1.0.2.1, the one the in-car view is known in";
    }
    auto* base = static_cast<uint8_t*>(pGameBase());
    uint8_t* cell = base + (kFinalizeCall & ~uintptr_t(7));
    uint8_t* const call = base + kFinalizeCall;
    static_assert((kFinalizeCall & 7) <= 3, "the whole call is in one 8-byte cell");
    uint8_t b[8];
    if (!base || !pMemRead(cell, b, 8)) return g_neckWhy = "the game's first-person camera can't be read";
    uint8_t* const at = b + (kFinalizeCall & 7);
    if (memcmp(at, kFinalizeCallBytes, 5) != 0) {
        const bool taken = at[0] == 0xE8 || at[0] == 0xE9;
        log("the in-car view can't be used: %s (%02X %02X %02X %02X %02X)",
            taken ? "another mod works the game's first-person camera already (fp-drivecam, FirstPersonRealism?)"
                  : "the first-person camera isn't where game build 1.0.2.1 has it", at[0], at[1], at[2], at[3], at[4]);
        return g_neckWhy = taken ? "another mod already works the game's first-person camera"
                                 : "the game's first-person camera isn't where build 1.0.2.1 has it";
    }
    for (const uintptr_t rva : {kFinalize, kViewState, kGuidToVehicle}) {
        uint8_t first = 0;
        if (!pMemRead(base + rva, &first, 1) || first == 0xCC || first == 0x00) {
            log("the in-car view can't be used: no function at +0x%llX", static_cast<unsigned long long>(rva));
            return g_neckWhy = "a function the in-car view needs isn't where build 1.0.2.1 has it";
        }
    }
    uint8_t code[192];
    const size_t n = neckThunk(code, base + kFinalize, reinterpret_cast<const void*>(&onFirstPerson));
    uint8_t* thunk = codeNear(call, code, n);  // kept for the life of the process: a thread may be on its way through
    if (!thunk) return g_neckWhy = "no memory near the game for the in-car view";
    memcpy(&g_neckOld, b, 8);
    const int32_t rel = static_cast<int32_t>(thunk - (call + 5));
    memcpy(at + 1, &rel, 4);
    memcpy(&g_neckNew, b, 8);
    if (!swapHead(cell, g_neckNew, g_neckOld)) return g_neckWhy = "the game's code can't be changed";
    g_neckCell = cell, g_neckIn = true;
    log("the in-car view is ready (the game's first-person camera, %s)", said);
    return nullptr;
}

void unhookNeck() {
    g_neckCar.store(nullptr, std::memory_order_release);
    if (!g_neckIn) return;
    g_neckIn = false;
    swapHead(g_neckCell, g_neckOld, g_neckNew);  // only if it's still ours
}

// The component that holds the view (third or first person). Null when it isn't there, as while the game loads.
uint8_t* viewState() {
    auto* base = static_cast<uint8_t*>(pGameBase());
    auto* v = reinterpret_cast<uint8_t* (*)()>(base + kViewState)();
    uint64_t vtable = 0;
    static Peek at;
    return v && peek(at, v, &vtable, 8) && vtable == reinterpret_cast<uint64_t>(base + kViewStateVtable) ? v : nullptr;
}

bool g_viewOurs;          // our request is in the component (script thread)
int32_t g_viewWas;        // the request it had before
ULONGLONG g_viewBackBy;   // giving it back: third person asked for until then

void requestView(uint8_t* view, int32_t mode) {
    int32_t now;
    static Peek at;
    if (peek(at, view + kViewRequest, &now, 4) && now != mode) pMemWrite(view + kViewRequest, &mode, 4);
}

// Each tick after the view was ours: third person first (the game's own "no request" never switches back), then the
// request the component had.
void giveViewBack(ULONGLONG now) {
    if (!g_viewOurs) return;
    if (!g_viewBackBy) {
        g_viewBackBy = now + 3000;
        log("the in-car view is given back: %u frames, the head turned up to %.0f degrees and moved up to %.0f mm",
            static_cast<unsigned>(g_neckFrames.exchange(0)), std::atan(g_neckTurn.exchange(0.f)) * 57.29578f,
            g_neckLean.exchange(0.f) * 1000.f);
    }
    uint8_t* view = viewState();
    int32_t mode = kThird;
    static Peek atMode;
    if (view && !peek(atMode, view + kViewMode, &mode, 4)) view = nullptr;
    if (view && mode != kThird && now < g_viewBackBy) return requestView(view, kThird);
    if (view) requestView(view, g_viewWas);
    // (said to the mod: its chase camera waits for this word before it covers the game's own camera again)
    if (view && mode != kThird) log("the game stayed in first person (view %d) for 3 s after the in-car view was given "
                                    "back: left as it is", static_cast<int>(mode));
    if (pEmit) pEmit("vicedriftcam:view", view && mode != kThird ? "{\"ok\":true,\"first\":true,\"back\":true}"
                                                                : "{\"ok\":true,\"first\":false,\"back\":true}");
    g_viewOurs = false, g_viewBackBy = 0;
}

void neckTick(Ent car, bool driving, ULONGLONG now) {
    static ULONGLONG sentAt, leftFrom;
    static bool saidFirst, fought;
    static int left;
    const bool want = driving && g_neckWant.load(std::memory_order_relaxed) &&
                      now - g_neckAt.load(std::memory_order_relaxed) < 1000;
    if (!want) {
        g_neckCar.store(nullptr, std::memory_order_release);
        sentAt = 0, saidFirst = false, left = 0, fought = false;
        return giveViewBack(now);
    }
    // Something else that switches the view (another mod, or a setting of the runner's): after the fourth time in three seconds the in-car
    // view stands back, until it is asked for anew (the next car, the menu's switch).
    if (fought) {
        g_neckCar.store(nullptr, std::memory_order_release);
        giveViewBack(now);
        if (sentAt && now - sentAt < 200) return;
        sentAt = now;
        if (pEmit) pEmit("vicedriftcam:view", "{\"ok\":false,\"why\":\"something else keeps switching the view\"}");
        return;
    }
    const char* why = hookNeck();
    uint8_t* view = why ? nullptr : viewState();
    if (!why && !view) why = "the game's view can't be found";
    uint8_t* body = nullptr;
    int32_t mode = kThird;
    if (!why) {
        body = static_cast<uint8_t*>(reinterpret_cast<GuidToVehicleFn>(static_cast<uint8_t*>(pGameBase()) +
                                                                       kGuidToVehicle)(&car));
        if (!g_viewOurs) {
            int32_t was = kNoRequest;
            ask(view + kViewRequest, &was, 4);
            g_viewWas = was == kThird || was == kFirstPerson ? kNoRequest : was;  // (a request some mod left there)
        }
        g_viewOurs = true, g_viewBackBy = 0;
        requestView(view, kFirstPerson);
        static Peek atMode;
        peek(atMode, view + kViewMode, &mode, 4);
    }
    if (body) g_carVouchedAt.store(now, std::memory_order_relaxed);
    g_neckCar.store(body, std::memory_order_release);
    const bool first = mode == kFirstPerson;
    if (first != saidFirst && first && !left) log("the in-car view: the game is in first person");
    const bool changed = first != saidFirst;
    if (changed && !first && !why) {
        if (now - leftFrom > 3000) leftFrom = now, left = 0;
        if (++left >= 4) {
            fought = true;
            log("the in-car view stands back: the game left first person %d times in %u ms with this plugin asking for "
                "it, so something else switches the view", left, static_cast<unsigned>(now - leftFrom));
        }
    }
    saidFirst = first;
    if (!changed && sentAt && now - sentAt < 200) return;
    sentAt = now;
    char json[160];
    if (why) snprintf(json, sizeof(json), "{\"ok\":false,\"why\":\"%s\"}", why);
    else snprintf(json, sizeof(json), "{\"ok\":true,\"first\":%s}", first ? "true" : "false");
    if (pEmit) pEmit("vicedriftcam:view", json);
}

// ---- the one camera -----------------------------------------------------------------------------------------------
// The chase camera is the game's own third-person camera, placed by this plugin on every frame the game draws: DIST
// behind the view's direction in the world's axes, HEIGHT up (plus the road's rise), looking at the car's middle AIM
// up, with no roll. The direction is worked out here too ("rule": 1 in the mod's word; chasefx.h, ruleHere below),
// from the car's place on that very frame, so nothing has to be carried over the frames the mod isn't run on. The
// mod's word brings the rule's numbers, a held look, and where its own swing is, to begin from.
// The plumbing is the in-car view's: the two follow cameras finish through the same function as the first-person
// one, called from two places (found in FirstPersonRealism by watafoki, MIT, for game build 1.0.2.1; the bytes
// there are checked before anything is changed). Only the camera the game's director shows is touched, in third
// person, while the player drives and the mod asks; coming and going is eased over kChaseEase seconds between the
// game's own place for the camera and ours, so there is no cut either way.
constexpr uintptr_t kFollowCallA = 0x00FBCEB5, kFollowCallB = 0x03223153;  // the follow cameras' calls to kFinalize
const uint8_t kFollowBytesA[5] = {0xE8, 0xB6, 0x00, 0x00, 0x00}, kFollowBytesB[5] = {0xE8, 0x18, 0x9E, 0xD9, 0xFD};
constexpr uintptr_t kDirector = 0x099FECE8;  // a pointer to the gameplay director; the camera that shows at +0x238
constexpr size_t kDirectorActive = 0x238;
constexpr uintptr_t kLensStore = 0x053AFAC5;  // vmovss [rcx+50h], xmm0: the frame's field of view, degrees
const uint8_t kLensBytes[5] = {0xC5, 0xFA, 0x11, 0x41, 0x50};
constexpr uint32_t kChaseStaleMs = 400;  // of the game's time: the mod's word older than this is no longer followed
constexpr uint32_t kChaseBreakMs = 250;  // not placed for this long (another camera showed): eased in anew
constexpr float kChaseEase = 0.35f;      // seconds from the game's own camera to ours, and back
constexpr float kChaseAhead = 0.1f;      // the yaw is carried on at its turning speed for this long at most
constexpr float kChaseFar = 60.f;        // metres: further than this from the game's own camera, something is wrong
constexpr float kChaseGrade = 0.6f;      // (the mod's GRADE_MAX)

struct ChaseView {  // the mod's word
    bool on = false;
    float yaw = 0, rate = 0, dist = 5.5f, height = 1.6f, aim = 0.7f, gx = 0, gy = 0, lens = 0;
    // The rule worked out here (ruleHere below): its numbers as the mod has them, the player's own look (behind, to
    // a side) on top, the car's travel as the mod has it, and a count that changes when the mod began its own swing
    // anew (a respawn): the rule begins anew from the mod's yaw then.
    bool rule = false;
    chasefx::Settings set;
    float look = 0, looks = 0, tvx = 0, tvy = 0;  // (looks: seconds the view takes to swing round to a look; 0: a cut)
    int anew = 0;
    uint32_t ms = 0;  // the game's time when it came
};
ChaseView g_chaseView;
std::atomic_flag g_chaseLock = ATOMIC_FLAG_INIT, g_chaseBusy = ATOMIC_FLAG_INIT;
std::atomic<ULONGLONG> g_chaseAt{0}, g_chaseWroteAt{0};  // when the mod last spoke, and when the camera was last placed
std::atomic<uint8_t*> g_chaseCar{nullptr};               // the player's CVehicle while he drives in third person
std::atomic<uint32_t> g_chaseFrames{0}, g_chaseCalls{0}, g_chaseFarOff{0};
std::atomic<float> g_chaseWeight{0.f}, g_chaseLens{0.f}, g_gameLens{0.f};
std::atomic<bool> g_chaseRule{false};  // (for the log: the view is worked out here)
std::atomic<uint32_t> g_lensCalls{0};  // (for the meter: how often the game sets a field of view)
struct CallSite {
    uintptr_t rva;
    const uint8_t* bytes;  // as the game has them
    uint8_t now[5];        // with our thunk
    bool in;
};
CallSite g_follow[2] = {{kFollowCallA, kFollowBytesA, {}, false}, {kFollowCallB, kFollowBytesB, {}, false}};
uint8_t g_lensNow[5];
bool g_chaseIn, g_lensIn;
const char* g_chaseWhy;
struct Chaser {  // (the thread the game works its camera out on)
    float w = 0;
    uint32_t ms = 0;
    bool has = false;
    Pose wrote;
    // the rule worked out here (ruleHere): its state, the game's time and the car's place on the frame before, and
    // the mod's count of new beginnings
    chasefx::Rule rule;
    chasefx::Look look;  // the player's look on top of it, as far round as it has swung
    uint32_t ruleMs = 0;
    Packed was{};
    int anew = -1;
    float nose = 0;
} g_chaser;

ChaseView chaseView() {
    while (g_chaseLock.test_and_set(std::memory_order_acquire)) {}
    const ChaseView v = g_chaseView;
    g_chaseLock.clear(std::memory_order_release);
    return v;
}

// From one place to another, metres.
neckfx::Vec between(const Packed& from, const Packed& to) {
    return {to.x - from.x + 32.f * float(to.sx - from.sx), to.y - from.y + 32.f * float(to.sy - from.sy), to.z - from.z};
}

// The view's direction in the world for this frame (radians), by the mod's rule worked out here from the car's place
// now (chasefx.h). It begins where the mod's own swing is (its yaw, less a held look), with the car's travel as the
// mod has it: on the first frame, after a break (another camera showed), and when the mod began its swing anew.
// From then on nothing of the mod's frames is in it but the rule's numbers. The player's look is not in it: that is
// put on top (placeCamera). TOOK: how long the frame was for the rule, 0 when it didn't step (begun, or paused).
constexpr uint32_t kRuleFreshMs = 150;  // the mod's word no older than this is of this moment
float ruleHere(Chaser& k, const ChaseView& v, const Pose& car, uint32_t ms, float step, float* took) {
    const neckfx::Vec f = car.forward.vec();
    if (f.x * f.x + f.y * f.y > 0.01f) k.nose = std::atan2(f.y, f.x);  // (not of a car on its nose or its tail)
    const uint32_t gap = ms - k.ruleMs;
    *took = 0;
    if (!k.rule.begun() || gap > 350 || v.anew != k.anew) {
        k.anew = v.anew, k.ruleMs = ms, k.was = car.at;
        if (v.on && ms - v.ms <= kRuleFreshMs) k.rule.start(v.yaw - v.look, true, v.tvx, v.tvy);
        else k.rule.start(k.nose);
        return k.rule.yaw();
    }
    if (gap == 0) return k.rule.yaw();  // the same frame again, or the game is paused: as it is
    // the time since the last frame: the game's own step, or its timer when a frame was missed in between
    float dt = std::isfinite(step) && step >= 0.0005f && step <= 0.25f ? step : float(gap) * 0.001f;
    if (float(gap) > dt * 1500.f + 1.5f) dt = float(gap) * 0.001f;
    k.ruleMs = ms;
    const neckfx::Vec m = between(k.was, car.at);
    k.was = car.at;
    *took = dt;
    return k.rule.step(k.nose, m.x, m.y, dt, v.set);
}

// The player's look on top of the rule's direction RULE (behind, to a side; the view behind while backing up): how
// far round it is on this frame. It is no cut: swung round to on every drawn frame (chasefx::Look), in about the
// seconds the mod says ("looks"; none: at once). While the view is whole it goes to the look
// asked for. Coming from the game's own view it starts where that view looks (behind the car, or behind as well:
// the game's own look behind) and waits there until the view is whole; going back to the game's own view (the mod
// stands aside, or is silent) it swings to where that view looks first.
float lookHere(Chaser& k, const ChaseView& v, const Pose& game, float rule, float dt, bool wanted, bool begins) {
    const neckfx::Vec g = game.forward.vec();
    const auto along = [&g](float yaw) { return g.x * std::cos(yaw) + g.y * std::sin(yaw); };
    const bool gameLooks = v.look != 0 && along(rule + v.look) > along(rule);  // (the game's own view looks that way too)
    float to = v.look;
    if (!wanted) {
        to = gameLooks ? v.look : 0.f;
    } else if (!(k.w >= 1)) {
        if (begins) k.look.set(gameLooks ? v.look : 0.f);
        to = k.look.at();
    }
    if (!(v.looks > 0)) return k.look.set(to), k.look.at();
    // (straight across with nothing else to go by, the look goes on round the side the view already leans to)
    return dt > 0 ? k.look.step(to, v.looks, dt, chasefx::wrap(rule - k.nose)) : k.look.at();
}

void placeCamera(uint8_t* cam) {
    auto* base = static_cast<uint8_t*>(pGameBase());
    Chaser& k = g_chaser;
    g_chaseCalls.fetch_add(1, std::memory_order_relaxed);
    const ChaseView v = chaseView();
    uint8_t* car = g_chaseCar.load(std::memory_order_acquire);
    uint32_t ms;
    float step;
    memcpy(&ms, base + kGameMs, 4), memcpy(&step, base + kGameStep, 4);
    const bool wanted = v.on && car && ms - v.ms <= kChaseStaleMs;
    const auto none = [&k] {
        k.w = 0, k.has = false, k.look.set(0);  // (a look begins from the game's own view, behind the car)
        g_chaseWeight.store(0.f, std::memory_order_relaxed);
    };
    if (!car || (!wanted && !(k.w > 0))) return none();
    // only the camera the game shows (not in a cutscene, not the other follow camera)
    uint64_t director = 0, active = 0;
    static Peek atActive, atCamera, atCar;  // (one thread at a time: onFollow's guard)
    if (!carVouched()) atCar = Peek{};
    memcpy(&director, base + kDirector, 8);  // (a cell of the game's own image, read when the hooks went in)
    if (director < 0x10000 || !peek(atActive, reinterpret_cast<uint8_t*>(director) + kDirectorActive, &active, 8) ||
        active != reinterpret_cast<uint64_t>(cam))
        return;
    Pose game, p;
    if (!peek(atCamera, cam + 0x20, &game, sizeof(game)) || !sound(game)) return;
    if (k.has && memcmp(&game, &k.wrote, sizeof(Pose)) == 0) return;  // ours already: the second call of a frame
    if (ms - k.ms > kChaseBreakMs) k.w = 0, k.rule.reset(), k.look.set(0);
    k.ms = ms;
    const bool begins = !(k.w > 0);
    const float dt = step > 0 ? std::min(step, 0.1f) : 0.f;
    k.w = std::clamp(k.w + (wanted ? dt : -dt) / kChaseEase, 0.f, 1.f);
    if (!(k.w > 0) || !peek(atCar, car + 0x40, &p, sizeof(p)) || !sound(p)) return none();
    // where the mod's rule has the camera: behind the view's direction, in the world's axes, from the car's place now
    const float age = std::min(float(ms - v.ms) / 1000.f, kChaseAhead), d = v.dist;
    float yaw = v.yaw + v.rate * age;
    if (v.rule) {
        float took = 0;
        yaw = ruleHere(k, v, p, ms, step, &took);
        yaw += lookHere(k, v, game, yaw, took, wanted, begins);
    } else {
        k.rule.reset(), k.look.set(0);
    }
    g_chaseRule.store(v.rule, std::memory_order_relaxed);
    neckfx::Vec off{-d * std::cos(yaw), -d * std::sin(yaw), 0};
    off.z = v.height + std::clamp(v.gx * off.x + v.gy * off.y, -kChaseGrade * d, kChaseGrade * d);
    neckfx::Vec f = neckfx::unit(p.up.vec() * v.aim + off * -1.f);  // at the car's middle, AIM up
    const Packed ours = moved(p.at, off);
    const neckfx::Vec gap = between(game.at, ours);
    if (!(neckfx::dot(gap, gap) < kChaseFar * kChaseFar)) {
        g_chaseFarOff.fetch_add(1, std::memory_order_relaxed);
        return none();
    }
    // Coming and going is eased between the game's own view and ours. Not while the two look opposite ways (a look
    // behind): there is nothing to ease between them, so ours stays whole until the look has swung back.
    float e = k.w * k.w * (3 - 2 * k.w);
    if (neckfx::dot(game.forward.vec(), f) < -0.5f) e = 1, k.w = 1;
    if (e < 1) f = neckfx::unit(game.forward.vec() * (1 - e) + f * e);
    const neckfx::Vec right = neckfx::unit(neckfx::cross(f, neckfx::Vec{0, 0, 1}));
    Pose out = game;
    out.right.set(right), out.forward.set(f), out.up.set(neckfx::cross(right, f));
    out.at = e < 1 ? moved(game.at, gap * e) : ours;
    if (!sound(out)) return none();
    memcpy(cam + 0x20, &out, sizeof(Pose));  // (the camera the game is working on: alive and its own)
    k.wrote = out, k.has = true;
    g_chaseLens.store(v.lens, std::memory_order_relaxed), g_chaseWeight.store(e, std::memory_order_relaxed);
    g_chaseWroteAt.store(GetTickCount64(), std::memory_order_relaxed);
    g_chaseFrames.fetch_add(1, std::memory_order_relaxed);
}

VS_MS_ABI void onFollow(uint8_t* cam) {
    if (!cam || g_chaseBusy.test_and_set(std::memory_order_acquire)) return;
    const int64_t t0 = perfNow();
    placeCamera(cam);
    g_spentCamera.add(perfNow() - t0);
    g_chaseBusy.clear(std::memory_order_release);
}

// The lens: the game's own field of view for the frame, on its way into the frame. While the camera is placed here
// it is the mod's (cam_fov), eased with the camera's place; otherwise it goes through as it comes.
VS_MS_ABI float onLens(float fov) {
    g_lensCalls.fetch_add(1, std::memory_order_relaxed);
    const float e = g_chaseWeight.load(std::memory_order_relaxed);
    if (!(e > 0) || !(fov > 1 && fov < 170)) return fov;
    if (GetTickCount64() - g_chaseWroteAt.load(std::memory_order_relaxed) > 150) return fov;
    const float want = g_chaseLens.load(std::memory_order_relaxed);
    if (!(want >= 20 && want <= 120)) return fov;
    g_gameLens.store(fov, std::memory_order_relaxed);
    return fov + (want - fov) * e;
}

// The lens's thunk, jumped to from the store itself: every register kept but xmm0, which onLens answers in; then the
// store as the game has it, and back to what follows it. (The stack is lined up here: a jump in the middle of a
// function comes with it anyhow.)
size_t lensThunk(uint8_t* out, const void* back) {
    uint8_t* p = out;
    const auto put = [&](std::initializer_list<uint8_t> bytes) { for (uint8_t b : bytes) *p++ = b; };
    const auto address = [&](const void* a) { memcpy(p, &a, 8), p += 8; };
    put({0x9C, 0x50, 0x51, 0x52, 0x41, 0x50, 0x41, 0x51, 0x41, 0x52, 0x41, 0x53});  // pushfq; push rax rcx rdx r8-r11
    put({0x55, 0x48, 0x89, 0xE5, 0x48, 0x83, 0xE4, 0xF0, 0x48, 0x83, 0xEC, 0x70});  // push rbp; mov rbp, rsp; and rsp, -16; sub rsp, 70h
    for (int x = 1; x < 6; x++) put({0xF3, 0x0F, 0x7F, uint8_t(0x44 | x << 3), 0x24, uint8_t(0x10 + 16 * x)});
    put({0x48, 0xB8}), address(reinterpret_cast<const void*>(&onLens));              // mov rax, onLens
    put({0xFF, 0xD0});                                                              // call rax
    for (int x = 1; x < 6; x++) put({0xF3, 0x0F, 0x6F, uint8_t(0x44 | x << 3), 0x24, uint8_t(0x10 + 16 * x)});
    put({0x48, 0x89, 0xEC, 0x5D});                                                  // mov rsp, rbp; pop rbp
    put({0x41, 0x5B, 0x41, 0x5A, 0x41, 0x59, 0x41, 0x58, 0x5A, 0x59, 0x58, 0x9D});
    for (uint8_t b : kLensBytes) *p++ = b;                                          // vmovss [rcx+50h], xmm0
    put({0xFF, 0x25, 0, 0, 0, 0}), address(back);                                   // jmp [rip+0]
    return size_t(p - out);
}

// Five bytes of the game's code changed from HAVE to WANT while the game's threads may be running them. In one
// 8-byte cell it is one atomic write. Across two, a thread could come by between the two writes and run half of each:
// so the first two bytes become a jump to itself first (a thread that comes by waits there), then the far cell is
// written, then the near one, which lets the waiting thread go on into the whole new five bytes.
bool swapFive(uint8_t* at, const uint8_t* have, const uint8_t* want) {
    const size_t off = reinterpret_cast<uintptr_t>(at) & 7;
    uint8_t* const cell = at - off;
    const auto with = [](uint64_t v, size_t from, const uint8_t* bytes, size_t n) {
        memcpy(reinterpret_cast<uint8_t*>(&v) + from, bytes, n);
        return v;
    };
    if (memcmp(at, have, 5) != 0) return false;
    uint64_t a, b;
    memcpy(&a, cell, 8);
    if (off <= 3) return swapHead(cell, with(a, off, want, 5), a);
    if (off == 7) return false;  // (one byte in the near cell: no room for the wait. None of ours is so)
    memcpy(&b, cell + 8, 8);
    const size_t head = 8 - off;
    const uint8_t wait[2] = {0xEB, 0xFE};
    const uint64_t held = with(a, off, wait, 2);
    if (!swapHead(cell, held, a)) return false;
    if (!swapHead(cell + 8, with(b, 0, want + head, 5 - head), b)) return swapHead(cell, a, held), false;
    return swapHead(cell, with(a, off, want, head), held);
}

void unhookChase() {
    g_chaseCar.store(nullptr, std::memory_order_release);
    if (!pGameBase) return;
    auto* base = static_cast<uint8_t*>(pGameBase());
    for (CallSite& s : g_follow) {
        if (s.in) swapFive(base + s.rva, s.now, s.bytes);  // only if it's still ours
        s.in = false;
    }
    if (g_lensIn) swapFive(base + kLensStore, g_lensNow, kLensBytes);
    g_lensIn = g_chaseIn = false;
}

// The hooks, once a load. NULL when they are in, else why not (plain words, no quotes: it goes into a JSON string).
const char* hookChase() {
    if (g_chaseIn) return nullptr;
    if (g_chaseWhy) return g_chaseWhy;
    if (!pGameBase || !pMemRead || !(pGameVersion || pGameBuildName))
        return g_chaseWhy = "ViceHook is too old for the one camera";
    char said[128];
    if (!knownBuild(said, sizeof(said))) {
        log("the one camera is known in game build 1.0.2.1 only; ViceHook says this one is %s", said);
        return g_chaseWhy = "this game build isn't 1.0.2.1, the one the one camera is known in";
    }
    auto* base = static_cast<uint8_t*>(pGameBase());
    if (!base) return g_chaseWhy = "the game's third-person camera can't be read";
    for (const CallSite& s : g_follow) {
        uint8_t b[5];
        if (!pMemRead(base + s.rva, b, 5)) return g_chaseWhy = "the game's third-person camera can't be read";
        if (memcmp(b, s.bytes, 5) != 0) {
            const bool taken = b[0] == 0xE8 || b[0] == 0xE9;
            log("the one camera can't be used: %s (+0x%llX: %02X %02X %02X %02X %02X)",
                taken ? "another mod works the game's third-person camera already (FirstPersonRealism?)"
                      : "the third-person camera isn't where game build 1.0.2.1 has it",
                static_cast<unsigned long long>(s.rva), b[0], b[1], b[2], b[3], b[4]);
            return g_chaseWhy = taken ? "another mod already works the game's third-person camera"
                                      : "the game's third-person camera isn't where build 1.0.2.1 has it";
        }
    }
    for (const uintptr_t rva : {kFinalize, kViewState, kGuidToVehicle}) {
        uint8_t first = 0;
        if (!pMemRead(base + rva, &first, 1) || first == 0xCC || first == 0x00) {
            log("the one camera can't be used: no function at +0x%llX", static_cast<unsigned long long>(rva));
            return g_chaseWhy = "a function the one camera needs isn't where build 1.0.2.1 has it";
        }
    }
    uint64_t director = 0;
    if (!pMemRead(base + kDirector, &director, 8)) return g_chaseWhy = "the game's camera director can't be read";
    for (CallSite& s : g_follow) {
        uint8_t* const call = base + s.rva;
        uint8_t code[192];
        const size_t n = neckThunk(code, base + kFinalize, reinterpret_cast<const void*>(&onFollow));
        uint8_t* thunk = codeNear(call, code, n);  // kept for the life of the process, as the in-car view's
        memcpy(s.now, s.bytes, 5);
        const int32_t rel = thunk ? static_cast<int32_t>(thunk - (call + 5)) : 0;
        memcpy(s.now + 1, &rel, 4);
        if (!thunk || !swapFive(call, s.bytes, s.now)) {
            unhookChase();
            return g_chaseWhy = thunk ? "the game's code can't be changed" : "no memory near the game for the one camera";
        }
        s.in = true;
    }
    g_chaseIn = true;
    // the lens, if it is where it is known to be; without it the camera is placed all the same, with the game's own
    uint8_t* const store = base + kLensStore;
    uint8_t b[5] = {};
    if (pMemRead(store, b, 5) && memcmp(b, kLensBytes, 5) == 0) {
        uint8_t code[160];
        const size_t n = lensThunk(code, store + 5);
        if (uint8_t* thunk = codeNear(store, code, n)) {
            const int32_t rel = static_cast<int32_t>(thunk - (store + 5));
            g_lensNow[0] = 0xE9, memcpy(g_lensNow + 1, &rel, 4);
            g_lensIn = swapFive(store, kLensBytes, g_lensNow);
        }
    }
    if (!g_lensIn)
        log("the one camera keeps the game's own field of view: its place isn't as game build 1.0.2.1 has it "
            "(%02X %02X %02X %02X %02X)", b[0], b[1], b[2], b[3], b[4]);
    log("the one camera is ready (the game's third-person camera, %s%s)", said, g_lensIn ? ", with its lens" : "");
    return nullptr;
}

// On the script thread: is it wanted, which car, and the mod is told twice a second how it goes.
void chaseTick(Ent car, bool driving, ULONGLONG now) {
    static ULONGLONG sentAt;
    static bool saidPlaced;
    if (!driving || now - g_chaseAt.load(std::memory_order_relaxed) >= 1000) {  // (nothing asked, or not for a second)
        g_chaseCar.store(nullptr, std::memory_order_release);
        sentAt = 0;
        return;
    }
    const char* why = hookChase();
    uint8_t* body = nullptr;
    bool first = false;
    if (!why) {
        body = static_cast<uint8_t*>(reinterpret_cast<GuidToVehicleFn>(static_cast<uint8_t*>(pGameBase()) +
                                                                       kGuidToVehicle)(&car));
        int32_t mode = kThird;
        static Peek atMode;
        if (uint8_t* view = viewState())
            if (peek(atMode, view + kViewMode, &mode, 4) && mode == kFirstPerson) first = true, body = nullptr;
    }
    if (body) g_carVouchedAt.store(now, std::memory_order_relaxed);
    g_chaseCar.store(body, std::memory_order_release);
    if (sentAt && now - sentAt < 500) return;
    sentAt = now;
    const uint32_t frames = g_chaseFrames.exchange(0, std::memory_order_relaxed);
    const uint32_t calls = g_chaseCalls.exchange(0, std::memory_order_relaxed);
    if (frames && !saidPlaced) {
        saidPlaced = true;
        log("the one camera places the view (%u of the game's last %u camera frames; the game's own field of view "
            "%.1f, the mod's %.1f; the view is %s)", frames, calls, g_gameLens.load(), g_chaseLens.load(),
            g_chaseRule.load() ? "worked out here on every frame" : "the mod's, carried on between its frames");
    }
    char json[200];
    if (why) snprintf(json, sizeof(json), "{\"ok\":false,\"why\":\"%s\"}", why);
    else snprintf(json, sizeof(json), "{\"ok\":true,\"frames\":%u,\"calls\":%u,\"first\":%s,\"lens\":%s,\"far\":%u}",
                  frames, calls, first ? "true" : "false", g_lensIn ? "true" : "false",
                  g_chaseFarOff.load(std::memory_order_relaxed));
    if (pEmit) pEmit("vicedriftcam:chased", json);
}

// ---- events

void sayHello() {
    char json[128];
    snprintf(json, sizeof(json), "{\"build\":\"%s\",\"hooked\":%s,\"other\":\"%s\"}", MG_VERSION_STR,
             g_hooked.load() ? "true" : "false", g_other ? g_other : "");
    if (pEmit) pEmit("vicedriftcam:plugin", json);
}

double field(const char* json, const char* key, double fallback) {
    char k[32];
    snprintf(k, sizeof(k), "\"%s\":", key);
    const char* p = strstr(json, k);
    if (!p) return fallback;
    char* end = nullptr;
    const double v = strtod(p + strlen(k), &end);
    return end != p + strlen(k) ? v : fallback;
}

void onState(const char*, const char* json, void*) {
    if (!json) return;
    const double hide = field(json, "hide", 0);
    g_hide.store(hide >= 0 && hide < 4294967296.0 ? static_cast<uint32_t>(hide) : 0u, std::memory_order_relaxed);
    g_upWanted.store(field(json, "up", 0) > 0, std::memory_order_relaxed);
    g_stateAt.store(GetTickCount64(), std::memory_order_relaxed);
}
void onNeck(const char*, const char* json, void*) {
    if (!json) return;
    g_neckWant.store(field(json, "in", 0) > 0, std::memory_order_relaxed);
    g_neckLook.store(field(json, "look", 0) > 0, std::memory_order_relaxed);
    const auto option = [json](std::atomic<float>& o, const char* name, double usual, float low, float high) {
        o.store(std::clamp(static_cast<float>(field(json, name, usual)), low, high), std::memory_order_relaxed);
    };
    option(g_neckSlide, "slide", 0.5, 0.f, 1.f), option(g_neckTrack, "track", 0.7, 0.f, 1.f);
    option(g_neckSteer, "steer", 0, 0.f, 2.f), option(g_neckFar, "far", 20, 10.f, 40.f);
    option(g_optLean, "lean", 1, 0.f, 2.f), option(g_optTilt, "tilt", 1, 0.f, 2.f);
    option(g_optPush, "push", 1, 0.f, 2.f), option(g_optBumps, "bumps", 1, 0.f, 2.f);
    option(g_optUp, "up", 0, -1.f, 1.f), option(g_optFwd, "fwd", 0, -1.5f, 1.5f);
    option(g_optSlidePace, "sspeed", 1, 0.1f, 8.f), option(g_optSteerPace, "stspeed", 1, 0.1f, 8.f);
    option(g_optRoadPace, "tspeed", 1, 0.1f, 8.f), option(g_optSlideFrom, "from", 1, 0.f, 2.f);
    g_optView.store(std::clamp(static_cast<int>(field(json, "view", 0)), 0, 2), std::memory_order_relaxed);
    g_neckAt.store(GetTickCount64(), std::memory_order_relaxed);
}
void onChase(const char*, const char* json, void*) {
    if (!json) return;
    const auto number = [json](const char* name, double usual, float low, float high) {
        const double v = field(json, name, usual);
        return std::isfinite(v) ? std::clamp(static_cast<float>(v), low, high) : static_cast<float>(usual);
    };
    ChaseView v;
    const double yaw = field(json, "yaw", NAN);
    v.on = field(json, "on", 0) > 0 && std::isfinite(yaw) && std::fabs(yaw) < 1000;
    v.yaw = v.on ? static_cast<float>(yaw) : 0.f;
    v.rate = number("rate", 0, -20.f, 20.f);
    v.dist = number("dist", 5.5, 1.f, 30.f), v.height = number("height", 1.6, -2.f, 15.f);
    v.aim = number("aim", 0.7, -2.f, 5.f);
    v.gx = number("gx", 0, -kChaseGrade, kChaseGrade), v.gy = number("gy", 0, -kChaseGrade, kChaseGrade);
    v.lens = number("fov", 0, 0.f, 120.f);
    // the rule worked out here: its numbers as main.lua has them (each held to what makes sense)
    v.rule = field(json, "rule", 0) > 0;
    const chasefx::Settings built;
    v.set.swing = number("swing", built.swing, 0.f, 1.5f), v.set.lag = number("lag", built.lag, 0.5f, 40.f);
    v.set.easeAim = number("ease", built.easeAim, 0.5f, 60.f), v.set.dead = number("dead", built.dead, 0.f, 1.f);
    v.set.deadIn = number("din", built.deadIn, 0.05f, 5.f), v.set.deadStill = number("still", built.deadStill, 0.f, 5.f);
    v.set.deadQuiet = number("quiet", built.deadQuiet, 0.f, 1.f), v.set.deadTurn = number("turn", built.deadTurn, 0.f, 6.f);
    v.set.deadSlide = number("dslide", built.deadSlide, 0.f, 3.2f);
    v.set.deadStraight = number("straight", built.deadStraight, 0.f, 1.f);
    v.set.deadOff = number("doff", built.deadOff, 0.f, 1.f);
    v.set.farthest = number("far", built.farthest, 0.5f, 3.1416f);
    v.look = number("look", 0, -3.2f, 3.2f), v.looks = number("looks", 0, 0.f, 3.f);
    v.tvx = number("tvx", 0, -200.f, 200.f), v.tvy = number("tvy", 0, -200.f, 200.f);
    v.anew = static_cast<int>(number("anew", 0, 0.f, 1e6f));
    if (pGameBase) memcpy(&v.ms, static_cast<uint8_t*>(pGameBase()) + kGameMs, 4);
    while (g_chaseLock.test_and_set(std::memory_order_acquire)) {}
    if (!v.on) {  // (off: the view it had is kept for the way out)
        const ChaseView was = g_chaseView;
        v.yaw = was.yaw, v.rate = 0, v.dist = was.dist, v.height = was.height, v.aim = was.aim;
        v.gx = was.gx, v.gy = was.gy, v.lens = was.lens;
        v.rule = was.rule, v.set = was.set, v.look = was.look, v.looks = was.looks;
        v.tvx = was.tvx, v.tvy = was.tvy, v.anew = was.anew;
    }
    g_chaseView = v;
    g_chaseLock.clear(std::memory_order_release);
    g_chaseAt.store(GetTickCount64(), std::memory_order_relaxed);
}
// The developer's meter (dev.lua, not in the release) asks once a second; while it does, the plugin says once a second
// what its own work took: the one camera's frame, the script thread's tick, ViceHook's guarded reads and the quick
// page questions (microseconds: the average, the most, how many). Nothing is said to a mod that doesn't ask.
std::atomic<ULONGLONG> g_meterAt{0};
void onMeter(const char*, const char*, void*) { g_meterAt.store(GetTickCount64(), std::memory_order_relaxed); }
void spentTick(ULONGLONG now) {
    static ULONGLONG sentAt;
    if (now - g_meterAt.load(std::memory_order_relaxed) >= 3000 || now - sentAt < 1000) return;
    double c, cm, t, tm, g, gm, q, qm;
    uint32_t cn, tn, gn, qn;
    g_spentCamera.take(&c, &cm, &cn), g_spentScript.take(&t, &tm, &tn), g_spentGuard.take(&g, &gm, &gn);
    g_spentQuick.take(&q, &qm, &qn);
    const uint32_t lens = g_lensCalls.exchange(0, std::memory_order_relaxed);
    const bool first = now - sentAt > 5000;  // (what gathered while nobody asked isn't of this second)
    sentAt = now;
    if (first || !pEmit) return;
    char json[400];
    snprintf(json, sizeof(json), "{\"cam\":%.2f,\"camMost\":%.1f,\"camN\":%u,\"tick\":%.2f,\"tickMost\":%.1f,"
             "\"tickN\":%u,\"guard\":%.1f,\"guardMost\":%.1f,\"guardN\":%u,\"quick\":%.2f,\"quickMost\":%.1f,"
             "\"quickN\":%u,\"lensN\":%u}", c, cm, cn, t, tm, tn, g, gm, gn, q, qm, qn, lens);
    pEmit("vicedriftcam:spent", json);
}
void onShown(const char*, const char* json, void*) {
    if (!json) return;
    g_shown.store(field(json, "on", 0) > 0, std::memory_order_relaxed);
    g_shownAt.store(GetTickCount64(), std::memory_order_relaxed);
}
void onHello(const char*, const char*, void*) { sayHello(); }

// ---- the script

// Runs on the script thread just before a plugin reload unloads this module.
void onUnload() {
    unhook();
    // the cameras: their calls the game's own again, third person asked for (there is no next tick to put "no request"
    // back in), and a moment for a thread still in one of them to leave it before this module goes
    const bool wait = g_neckIn || g_chaseIn;
    if (g_viewOurs)
        if (uint8_t* view = viewState()) requestView(view, kThird);
    g_viewOurs = false, g_viewBackBy = 0;
    unhookNeck();
    unhookChase();
    if (wait) Sleep(30);
}

void scriptMain() {
    if (pSubscribe) {
        pSubscribe(g_module, "vicedriftcam:state", onState, nullptr);
        pSubscribe(g_module, "vicedriftcam:hello", onHello, nullptr);
        pSubscribe(g_module, "vicedriftcam:neck", onNeck, nullptr);
        pSubscribe(g_module, "vicedriftcam:shown", onShown, nullptr);
        pSubscribe(g_module, "vicedriftcam:chase", onChase, nullptr);
        pSubscribe(g_module, "vicedriftcam:meter", onMeter, nullptr);
    }
    if (pUnloadHandlerRegister) pUnloadHandlerRegister(g_module, onUnload);
    const uint32_t hv = pHookVersion ? pHookVersion() : 0;
    log("%s loaded, under ViceHook %u.%u.%u", MG_VERSION_STR, (hv >> 16) & 0xFF, (hv >> 8) & 0xFF, hv & 0xFF);
    if (pPages) log("what the one camera reads on every frame is asked of Windows the quick way (the pages alone)");
    else log("Windows' quick question about pages isn't there: what the one camera reads on every frame is asked of "
             "ViceHook, and that stands for %u ms", static_cast<unsigned>(kPeekMs));
    sayHello();
    ULONGLONG nextLook = 0;
    int waits = 0;
    bool gaveUp = false;
    for (;;) {
        const ULONGLONG now = GetTickCount64();
        const int64_t began = perfNow();
        if (now >= nextLook) {
            nextLook = now + (g_hooked.load() ? 2000 : 500);
            const bool back = standsBack();
            if (!back && g_hooked.load() && !stillHooked()) {
                g_hooked.store(false);  // ViceHook moved its hook: ours went with it
                gaveUp = false, waits = 0;
                log("SDL_GetGamepadButton was hooked again by ViceHook: looking again");
            }
            if (!back && !g_hooked.load() && !gaveUp) {
                const HookResult r = tryHook();
                if (r == HOOK_DONE) {
                    sayHello();
                } else if (r == HOOK_NO || ++waits > 240) {  // 2 minutes
                    gaveUp = true;
                    if (r != HOOK_NO)
                        log("SDL_GetGamepadButton never got ViceHook's hook: the mod's buttons can't work on the "
                            "pad (this runner may not read pads through SDL 3)");
                    sayHello();
                }
            }
        }

        if (g_hooked.load()) reportReads(now), gateTick(), upTick();
        const Ent me = playerPed();
        const Ent car = me.valid() ? vehicleOf(me) : Ent{};
        const bool driving = !g_other && car.valid() && driverOf(car) == me;
        neckTick(car, driving, now);
        chaseTick(car, driving, now);
        g_spentScript.add(perfNow() - began);
        spentTick(now);
        pWait(0);
    }
}

bool resolve() {
    HMODULE vh = GetModuleHandleW(L"ViceHook.dll");
    if (!vh) return false;
    auto get = [&](const char* n) { return reinterpret_cast<void*>(GetProcAddress(vh, n)); };
    pLog = reinterpret_cast<LogLineFn>(get("logLine"));
    pScriptRegister = reinterpret_cast<ScriptRegisterFn>(get("scriptRegister"));
    pScriptUnregister = reinterpret_cast<ScriptUnregisterFn>(get("scriptUnregister"));
    pWait = reinterpret_cast<ScriptWaitFn>(get("scriptWait"));
    pInit = reinterpret_cast<NativeInitFn>(get("nativeInit"));
    pPush = reinterpret_cast<NativePushFn>(get("nativePush64"));
    pCall = reinterpret_cast<NativeCallFn>(get("nativeCall"));
    pSubscribe = reinterpret_cast<EventSubscribeFn>(get("eventSubscribe"));
    pEmit = reinterpret_cast<EventEmitFn>(get("eventEmit"));
    pUnloadHandlerRegister = reinterpret_cast<UnloadHandlerRegisterFn>(get("unloadHandlerRegister"));
    pHookVersion = reinterpret_cast<HookVersionFn>(get("getHookVersion"));
    pGameBase = reinterpret_cast<GameBaseFn>(get("getGameBase"));
    pMemRead = reinterpret_cast<MemReadFn>(get("memRead"));
    if (HMODULE k32 = GetModuleHandleW(L"kernel32.dll"))
        pPages = reinterpret_cast<PagesFn>(reinterpret_cast<void*>(GetProcAddress(k32, "K32QueryWorkingSetEx")));
    pMemWrite = reinterpret_cast<MemWriteFn>(get("memWrite"));
    pGameVersion = reinterpret_cast<GameVersionFn>(get("getGameVersion"));
    pGameBuildName = reinterpret_cast<GameBuildNameFn>(get("getGameBuildName"));
    if (!pScriptRegister || !pWait || !pInit || !pPush || !pCall || !pSubscribe || !pEmit) {
        log("this ViceHook.dll lacks what the plugin needs (0.24.0 or newer): not started");
        return false;
    }
    return true;
}

}  // namespace

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        g_module = module;
        DisableThreadLibraryCalls(module);
        if (resolve()) pScriptRegister(module, scriptMain);
    } else if (reason == DLL_PROCESS_DETACH) {
        unhook(), unhookNeck(), unhookChase();  // in case the unload handler didn't run (an older ViceHook)
        if (pScriptUnregister) pScriptUnregister(module);
    }
    return TRUE;
}
