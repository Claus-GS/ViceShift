// ViceShift.asi: the native half of the Vice Shift mod for GTA VI, for ViceHook 0.24.0 or newer.
// https://github.com/Claus-GS/ViceShift (MIT licence)
//
// The Lua mod (scripts\vice-shift\main.lua) decides everything. This plugin does the two things a Lua mod can't:
//   1. A real rev limiter. It sets the car's own physics speed cap (vehicleHandlingSet with VH_HANDLING_SPEED_CAP),
//      so a car on the limiter gains no speed while the game's physics run as usual.
//   2. It keeps the shift buttons (Circle and Square by default) from the game while manual is on, so they don't
//      flash the headlights or open the door. It filters what the game reads from SDL_GetGamepadButton. The filter
//      sits after ViceHook's own hook there, so ViceHook (and the Lua mod) still see the buttons.
//
// Messages on ViceHook's event bus:
//   Lua -> plugin  "viceshift:state"  {"cap": m/s or 0, "hide": SDL_GamepadButton bits}, a few times a second and
//                                        on every change. When they stop (the game paused, the mod off or failed),
//                                        the buttons come back after 0.4 s and the cap after 1 s.
//   Lua -> plugin  "viceshift:hello"  {} : asks for the next message.
//   plugin -> Lua  "viceshift:plugin" {"version": 2, "build": "1.3.0", "hooked": bool}
//   plugin -> Lua  "viceshift:cap_refused" {} : ViceHook couldn't set this car's speed cap.
//
//   3. With "native": 1 in "viceshift:state" (the mod's native_gears switch), the game's OWN gearbox: the player's car
//      keeps its own gears, and "gear": n (1 = first forward gear, 0 = none) holds the n-th of them. It hooks the
//      game's gearbox update (game build 1.0.2.1; the hook is refused on any other build, its first bytes checked)
//      and, for the player's gearbox only, narrows the gears the game may pick to the held one for that one call.
//      The facts about the game (where the update is, its arguments, the fields, the way from a car to its gearbox)
//      are Manual 6's research (github.com/jackonick/Manual-6) and vise-manuals' notes; the code here is our own.
//   plugin -> Lua  "viceshift:gearbox" {"ok": true, "count": forward gears, "gear": engaged forward gear, "rpm": 0..1}
//                                       about ten times a second while the player drives with "native" on;
//                  {"ok": false, "why": "..."} when it can't (another game build, no gearbox found for this car).
#include <windows.h>

#include <atomic>
#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>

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
using HandlingSetFn = BOOL (*)(Ent, uint32_t, float);
using HandlingResetFn = void (*)(Ent);
using EventHandler = void (*)(const char*, const char*, void*);
using EventSubscribeFn = int (*)(HMODULE, const char*, EventHandler, void*);
using EventEmitFn = BOOL (*)(const char*, const char*);
using LogLineFn = void (*)(const char*);
using UnloadHandlerRegisterFn = void (*)(HMODULE, void (*)());
using HookVersionFn = uint32_t (*)();
using GameBaseFn = void* (*)();
using MemReadFn = BOOL (*)(const void*, void*, size_t);
using HookInstallFn = int (*)(HMODULE, void*, void*, void**, const void*, int);

ScriptRegisterFn pScriptRegister;
ScriptUnregisterFn pScriptUnregister;
ScriptWaitFn pWait;
NativeInitFn pInit;
NativePushFn pPush;
NativeCallFn pCall;
HandlingSetFn pHandlingSet;
HandlingResetFn pHandlingReset;
EventSubscribeFn pSubscribe;
EventEmitFn pEmit;
LogLineFn pLog;
UnloadHandlerRegisterFn pUnloadHandlerRegister;
HookVersionFn pHookVersion;
GameBaseFn pGameBase;
MemReadFn pMemRead;
HookInstallFn pHookInstall;

HMODULE g_module;
constexpr uint32_t kSpeedCap = 0x03F0E258u;  // VH_HANDLING_SPEED_CAP (ViceHook 0.24.0)
constexpr int kProtocol = 2;                 // the version in "viceshift:plugin"

void log(const char* fmt, ...) {
    if (!pLog) return;
    char line[512] = "ViceShift.asi: ";
    const size_t n = strlen(line);
    va_list ap;
    va_start(ap, fmt);
    vsnprintf(line + n, sizeof(line) - n, fmt, ap);
    va_end(ap);
    pLog(line);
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
bool exists(Ent e) {
    pInit(0xD1F0E9882BD42914ull);  // ENTITY::DOES_ENTITY_EXIST
    pPush(e.a), pPush(e.b);
    return (pCall()[0] & 0xFFFFFFFFull) != 0;
}

// ---- what the Lua mod asked for. Written on the script thread, read by the game's input threads too.

std::atomic<float> g_cap{0.f};          // m/s, 0 = none
std::atomic<uint32_t> g_hide{0};        // SDL_GamepadButton bits
std::atomic<ULONGLONG> g_stateAt{0};    // when the mod last said so (GetTickCount64)
std::atomic<bool> g_native{false};      // the game's own gearbox wanted
std::atomic<int> g_holdGear{0};         // its forward gear to hold, 1 up; 0 = the game's own choice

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

bool hiding(int button) {
    if (button < 0 || button > 31) return false;
    if (!(g_hide.load(std::memory_order_relaxed) & (1u << button))) return false;
    return GetTickCount64() - g_stateAt.load(std::memory_order_relaxed) < 400;
}

// What the game read, for ViceHook.log: each button's reads, and the reads where a held button was kept from it.
std::atomic<uint32_t> g_reads[32];
std::atomic<uint32_t> g_kept[32];

bool hkButton(void* pad, int button) {
    const SdlButtonFn next = g_next.load(std::memory_order_acquire);
    const bool down = next ? next(pad, button) : false;
    if (button < 0 || button > 31) return down;
    g_reads[button].fetch_add(1, std::memory_order_relaxed);
    if (down && hiding(button)) {
        g_kept[button].fetch_add(1, std::memory_order_relaxed);
        return false;
    }
    return down;
}

const char* buttonName(int b) {
    static const char* const names[] = {"Cross", "Circle", "Square", "Triangle", "Share", "PS", "Options", "L3", "R3",
                                        "L1", "R1", "D-pad up", "D-pad down", "D-pad left", "D-pad right"};
    return b >= 0 && b < 15 ? names[b] : "a button";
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
    // the totals for the buttons being hidden, for the Lua mod: it compares them with the presses it saw
    static ULONGLONG emitAt;
    if (mask && now - emitAt >= 2000 && pEmit) {
        emitAt = now;
        uint32_t r = 0, k = 0;
        for (int b = 0; b < 32; b++)
            if (mask & (1u << b)) r += reads[b], k += kept[b];
        char json[64];
        snprintf(json, sizeof(json), "{\"reads\":%u,\"kept\":%u}", r, k);
        pEmit("viceshift:buttons", json);
    }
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

// A page within 2 GB of TARGET with a jump to hkButton in it, for a 5-byte jump at TARGET to reach. The one made
// before is used again while it is in reach.
uint8_t* relayNear(uint8_t* target) {
    auto reach = [&](const uint8_t* p) {
        const intptr_t d = reinterpret_cast<intptr_t>(p) - reinterpret_cast<intptr_t>(target + 5);
        return d < INT32_MAX - 64 && d > INT32_MIN + 64;
    };
    if (g_relay && reach(g_relay)) return g_relay;
    SYSTEM_INFO si;
    GetSystemInfo(&si);
    const uintptr_t gran = si.dwAllocationGranularity;
    const uintptr_t base = reinterpret_cast<uintptr_t>(target) & ~(gran - 1);
    for (uintptr_t i = 1; i < 0x7000; i++) {
        for (int side = 0; side < 2; side++) {
            const uintptr_t at = side ? base + i * gran : base - i * gran;
            if (side == 0 && at > base) continue;  // wrapped below zero
            auto* p = static_cast<uint8_t*>(
                VirtualAlloc(reinterpret_cast<void*>(at), 64, MEM_RESERVE | MEM_COMMIT, PAGE_EXECUTE_READWRITE));
            if (!p) continue;
            if (!reach(p)) {
                VirtualFree(p, 0, MEM_RELEASE);
                continue;
            }
            p[0] = 0xFF, p[1] = 0x25, memset(p + 2, 0, 4);  // jmp [rip+0]
            const uint64_t abs = reinterpret_cast<uint64_t>(&hkButton);
            memcpy(p + 6, &abs, 8);
            DWORD was;
            VirtualProtect(p, 64, PAGE_EXECUTE_READ, &was);
            FlushInstructionCache(GetCurrentProcess(), p, 14);
            g_relay = p;
            return p;
        }
    }
    return nullptr;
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
        log("SDL3.dll has no SDL_GetGamepadButton: the shift buttons can't be kept from the game");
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
        log("no memory near SDL3.dll for a jump: the shift buttons can't be kept from the game");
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
    log("the shift buttons are kept from the game while manual is on (SDL_GetGamepadButton, after ViceHook's hook)");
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

// ---- the game's own gearbox (build 1.0.2.1)
//
// The game updates each car's gearbox every physics step through one function. For the player's gearbox, while the
// mod holds a gear, the lowest and highest gears the update may pick are both set to that gear for the call and put
// back after it, so the game shifts there itself (its own shift, clutch and sound) and keeps it. Held in first, the
// reverse gear stays allowed, so braking to a stop still backs up as in the game. Only those two fields are written,
// and only for the length of the call.

constexpr uintptr_t kGearboxUpdate = 0x5199C60;  // RVAs in game build 1.0.2.1
constexpr uintptr_t kGuidToVehicle = 0x4372D0;
constexpr uintptr_t kVehicleToC10 = 0x5056860;
const uint8_t kGearboxHead[8] = {0x41, 0x57, 0x41, 0x56, 0x41, 0x55, 0x41, 0x54};  // push r15/r14/r13/r12

// the gearbox's fields, 32-bit each
constexpr size_t kEngaged = 0xC4, kCount = 0xD4, kHighest = 0xD8, kLowest = 0xDC, kReverse = 0xE4, kFirst = 0xE8;
constexpr size_t kRatios = 0x28, kNoGears = 0xF5;

using GearboxUpdateFn = float (*)(void*, float, float, float, float, uint8_t, float, float, float, float, float,
                                  float, float, float);
using GuidToVehicleFn = void* (*)(const Ent*);
using VehicleToC10Fn = void* (*)(uint32_t);

GearboxUpdateFn g_update;                // the game's update, as it was
std::atomic<uint8_t*> g_gearbox{nullptr};  // the player's car's gearbox, while it is driven with "native" on
std::atomic<float> g_engine{0.f}, g_redline{0.f};
std::atomic<int> g_engagedSeen{-1};
int g_hookId;                            // script thread
bool g_hookTried;                        // tried once this load: the answer doesn't change

int32_t i32(const uint8_t* p, size_t at) {
    int32_t v;
    memcpy(&v, p + at, 4);
    return v;
}
void setI32(uint8_t* p, size_t at, int32_t v) { memcpy(p + at, &v, 4); }

float hkGearbox(void* gearbox, float throttle, float idle, float top, float engine, uint8_t a6, float a7, float a8,
                float a9, float a10, float a11, float a12, float a13, float a14) {
    auto* p = static_cast<uint8_t*>(gearbox);
    const int hold = g_holdGear.load(std::memory_order_relaxed);
    const bool fresh = GetTickCount64() - g_stateAt.load(std::memory_order_relaxed) < 400;
    if (!p || p != g_gearbox.load(std::memory_order_acquire))
        return g_update(gearbox, throttle, idle, top, engine, a6, a7, a8, a9, a10, a11, a12, a13, a14);
    g_engine.store(engine, std::memory_order_relaxed), g_redline.store(top, std::memory_order_relaxed);
    const int32_t count = i32(p, kCount), first = i32(p, kFirst), reverse = i32(p, kReverse);
    if (!hold || !fresh || count < 2 || count > 24 || first < 0 || count - first <= 1) {
        const float r = g_update(gearbox, throttle, idle, top, engine, a6, a7, a8, a9, a10, a11, a12, a13, a14);
        g_engagedSeen.store(i32(p, kEngaged), std::memory_order_relaxed);
        return r;
    }
    const int32_t highest = i32(p, kHighest), lowest = i32(p, kLowest);
    int32_t gear = first + hold - 1;
    if (gear > count - 1) gear = count - 1;
    setI32(p, kHighest, gear);
    setI32(p, kLowest, hold == 1 && reverse >= 0 && reverse < first ? reverse : gear);
    const float r = g_update(gearbox, throttle, idle, top, engine, a6, a7, a8, a9, a10, a11, a12, a13, a14);
    setI32(p, kHighest, highest);
    setI32(p, kLowest, lowest);
    g_engagedSeen.store(i32(p, kEngaged), std::memory_order_relaxed);
    return r;
}

// The hook, once a load. NULL reason when it is in.
const char* hookGearbox() {
    if (g_hookId) return nullptr;
    if (g_hookTried) return "the game's gearbox couldn't be hooked (see the line above)";
    g_hookTried = true;
    if (!pHookInstall || !pGameBase || !pMemRead) {
        log("the game's own gearbox needs ViceHook 0.12.0 or newer");
        return "ViceHook is too old for the game's own gearbox";
    }
    auto* base = static_cast<uint8_t*>(pGameBase());
    void* original = nullptr;
    g_hookId = pHookInstall(g_module, base + kGearboxUpdate, reinterpret_cast<void*>(&hkGearbox), &original,
                            kGearboxHead, sizeof(kGearboxHead));
    if (!g_hookId || !original) {
        g_hookId = 0;
        log("the game's own gearbox can't be used: its update isn't where game build 1.0.2.1 has it (another build?)");
        return "this game build isn't the one the game's own gearbox is known in (1.0.2.1)";
    }
    g_update = reinterpret_cast<GearboxUpdateFn>(original);
    log("the game's own gearbox is hooked (its gearbox update, build 1.0.2.1)");
    return nullptr;
}

// The player's car's gearbox: car -> CVehicle -> its handling component -> the gearbox in it. Only once the hook is
// in (its byte check is what says this is the build these addresses belong to). Checked as a gearbox before use.
uint8_t* gearboxOf(Ent car, const char** why) {
    auto* base = static_cast<uint8_t*>(pGameBase());
    auto* vehicle = static_cast<uint8_t*>(reinterpret_cast<GuidToVehicleFn>(base + kGuidToVehicle)(&car));
    uint32_t ecs = 0;
    if (!vehicle || !pMemRead(vehicle + 0x9C, &ecs, 4) || !ecs)
        return *why = "this car has no gearbox the mod can find", nullptr;
    auto* c10 = static_cast<uint8_t*>(reinterpret_cast<VehicleToC10Fn>(base + kVehicleToC10)(ecs));
    if (!c10) return *why = "this car has no gearbox the mod can find", nullptr;
    uint8_t* gb = c10 + 0x10;
    uint8_t f[0x100];
    if (!pMemRead(gb, f, sizeof(f))) return *why = "this car's gearbox can't be read", nullptr;
    const int32_t count = i32(f, kCount), first = i32(f, kFirst), reverse = i32(f, kReverse);
    const int32_t engaged = i32(f, kEngaged), hi = i32(f, kHighest), lo = i32(f, kLowest);
    uint64_t ratios;
    memcpy(&ratios, f + kRatios, 8);
    if (f[kNoGears]) return *why = "this car has no gears (electric)", nullptr;
    if (count < 2 || count > 24 || first < 0 || first >= count || reverse < -1 || reverse >= count || engaged < 0 ||
        engaged >= count || lo < 0 || hi >= count || lo > hi || !ratios)
        return *why = "what was found for this car doesn't look like a gearbox", nullptr;
    if (count - first <= 1) return *why = "this car has one gear", nullptr;
    return gb;
}

void nativeTick(Ent car, bool driving, ULONGLONG now) {
    static ULONGLONG sentAt;
    static Ent seenCar;
    static const char* said;
    const bool want = g_native.load(std::memory_order_relaxed) &&
                      now - g_stateAt.load(std::memory_order_relaxed) < 1000;
    if (!want || !driving) {
        g_gearbox.store(nullptr, std::memory_order_release);
        g_holdGear.store(0, std::memory_order_relaxed);
        seenCar = Ent{}, said = nullptr;
        return;
    }
    if (now - sentAt < 100 && car == seenCar) return;
    sentAt = now;
    const char* why = hookGearbox();
    uint8_t* gb = why ? nullptr : gearboxOf(car, &why);  // again each time: the game can swap it mid-drive
    if (gb != g_gearbox.load()) g_engagedSeen.store(-1), g_engine.store(0.f), g_redline.store(0.f);
    g_gearbox.store(gb, std::memory_order_release);
    if (car != seenCar) said = nullptr;
    seenCar = car;
    char json[160];
    if (!gb) {
        if (why != said) log("the game's own gearbox: %s", why), said = why;
        snprintf(json, sizeof(json), "{\"ok\":false,\"why\":\"%s\"}", why);
    } else {
        int32_t count = 0, first = 0;
        pMemRead(gb + kCount, &count, 4), pMemRead(gb + kFirst, &first, 4);
        int engaged = g_engagedSeen.load();
        if (engaged < 0) pMemRead(gb + kEngaged, &engaged, 4);
        const float red = g_redline.load(), eng = g_engine.load();
        const double rpm = red > 1.f ? eng / red : 0.0;
        if (said) log("the game's own gearbox: found, %d forward gears", count - first), said = nullptr;
        snprintf(json, sizeof(json), "{\"ok\":true,\"count\":%d,\"gear\":%d,\"rpm\":%.3f}", count - first,
                 engaged - first + 1, rpm < 0 ? 0.0 : (rpm > 1.2 ? 1.2 : rpm));
    }
    if (pEmit) pEmit("viceshift:gearbox", json);
}

// ---- events

void sayHello() {
    char json[128];
    snprintf(json, sizeof(json), "{\"version\":%d,\"build\":\"%s\",\"hooked\":%s,\"native\":true}", kProtocol,
             MG_VERSION_STR, g_hooked.load() ? "true" : "false");
    if (pEmit) pEmit("viceshift:plugin", json);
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
    const double cap = field(json, "cap", 0), hide = field(json, "hide", 0);
    g_cap.store(cap > 0 && cap < 500 ? static_cast<float>(cap) : 0.f, std::memory_order_relaxed);
    g_hide.store(hide >= 0 && hide < 4294967296.0 ? static_cast<uint32_t>(hide) : 0u, std::memory_order_relaxed);
    const double gear = field(json, "gear", 0);
    g_native.store(field(json, "native", 0) > 0, std::memory_order_relaxed);
    g_holdGear.store(gear >= 1 && gear <= 24 ? static_cast<int>(gear) : 0, std::memory_order_relaxed);
    g_stateAt.store(GetTickCount64(), std::memory_order_relaxed);
}
void onHello(const char*, const char*, void*) { sayHello(); }

// ---- the script: the speed cap on the player's car

Ent g_capped;  // the car this plugin capped (script thread)

void dropCap() {
    if (g_capped.valid() && exists(g_capped)) pHandlingReset(g_capped);
    g_capped = Ent{};
}

// Runs on the script thread just before a plugin reload unloads this module.
void onUnload() {
    dropCap();
    unhook();
}

void scriptMain() {
    if (pSubscribe) {
        pSubscribe(g_module, "viceshift:state", onState, nullptr);
        pSubscribe(g_module, "viceshift:hello", onHello, nullptr);
    }
    if (pUnloadHandlerRegister) pUnloadHandlerRegister(g_module, onUnload);
    const uint32_t hv = pHookVersion ? pHookVersion() : 0;
    log("%s loaded, under ViceHook %u.%u.%u", MG_VERSION_STR, (hv >> 16) & 0xFF, (hv >> 8) & 0xFF, hv & 0xFF);
    sayHello();
    Ent refused{};      // a car whose cap couldn't be set
    float applied = 0;  // the cap on g_capped
    ULONGLONG nextLook = 0;
    int waits = 0;
    bool gaveUp = false;
    for (;;) {
        const ULONGLONG now = GetTickCount64();
        if (now >= nextLook) {
            nextLook = now + (g_hooked.load() ? 2000 : 500);
            if (g_hooked.load() && !stillHooked()) {
                g_hooked.store(false);  // ViceHook moved its hook: ours went with it
                gaveUp = false, waits = 0;
                log("SDL_GetGamepadButton was hooked again by ViceHook: looking again");
            }
            if (!g_hooked.load() && !gaveUp) {
                const HookResult r = tryHook();
                if (r == HOOK_DONE) {
                    sayHello();
                } else if (r == HOOK_NO || ++waits > 240) {  // 2 minutes
                    gaveUp = true;
                    if (r != HOOK_NO)
                        log("SDL_GetGamepadButton never got ViceHook's hook: the shift buttons can't be kept from "
                            "the game (this runner may not read pads through SDL 3)");
                    sayHello();
                }
            }
        }

        if (g_hooked.load()) reportReads(now);
        const Ent me = playerPed();
        const Ent car = me.valid() ? vehicleOf(me) : Ent{};
        const bool driving = car.valid() && driverOf(car) == me;
        const bool fresh = now - g_stateAt.load(std::memory_order_relaxed) < 1000;
        nativeTick(car, driving, now);
        const float want = driving && fresh ? g_cap.load(std::memory_order_relaxed) : 0.f;
        if (g_capped.valid() && (g_capped != car || want <= 0)) dropCap(), applied = 0;
        if (car != refused) refused = Ent{};
        if (want > 0 && car != refused && (car != g_capped || want != applied)) {
            if (pHandlingSet(car, kSpeedCap, want)) {
                g_capped = car, applied = want;
            } else {
                refused = car;  // ViceHook.log says why; not again for this car
                log("this car's speed cap can't be set: the limiter can't hold it");
                if (pEmit) pEmit("viceshift:cap_refused", "{}");
            }
        }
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
    pHandlingSet = reinterpret_cast<HandlingSetFn>(get("vehicleHandlingSet"));
    pHandlingReset = reinterpret_cast<HandlingResetFn>(get("vehicleHandlingReset"));
    pSubscribe = reinterpret_cast<EventSubscribeFn>(get("eventSubscribe"));
    pEmit = reinterpret_cast<EventEmitFn>(get("eventEmit"));
    pUnloadHandlerRegister = reinterpret_cast<UnloadHandlerRegisterFn>(get("unloadHandlerRegister"));
    pHookVersion = reinterpret_cast<HookVersionFn>(get("getHookVersion"));
    pGameBase = reinterpret_cast<GameBaseFn>(get("getGameBase"));
    pMemRead = reinterpret_cast<MemReadFn>(get("memRead"));
    pHookInstall = reinterpret_cast<HookInstallFn>(get("hookInstall"));
    if (!pScriptRegister || !pWait || !pInit || !pPush || !pCall || !pHandlingSet || !pHandlingReset || !pSubscribe ||
        !pEmit) {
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
        unhook();  // in case the unload handler didn't run (an older ViceHook)
        if (pScriptUnregister) pScriptUnregister(module);
    }
    return TRUE;
}
