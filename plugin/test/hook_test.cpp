// Tests ViceShift.cpp's SDL_GetGamepadButton hook on Linux, on real machine code: a stand-in for SDL's function is
// a 5-byte jump (E9 rel32) to a stand-in for ViceHook's detour, as MinHook leaves it, and the test calls through it.
// And its hook on the game's gearbox update: a stand-in game image with the three functions at the places they have
// in game build 1.0.2.1, a stand-in gearbox, and stand-ins for ViceHook's hookInstall, memRead and the build's name.
//   g++ -std=c++17 -I plugin/test plugin/test/hook_test.cpp -o build/hook_test && build/hook_test
#include <cwchar>
#include <cstdio>
#include "../ViceShift.cpp"

HMODULE g_testSdl;
void* g_testButtonFn;
ULONGLONG g_testNow = 1000000;

static int g_viceHookCalls;
static bool viceHookDetour(void*, int button) {  // ViceHook's detour: every button reads pressed
    g_viceHookCalls++;
    return button >= 0;
}
static bool otherDetour(void*, int) { return true; }

static int g_failed;
#define CHECK(c, what)                                                    \
    do {                                                                  \
        if (c) printf("pass %s\n", what);                                 \
        else printf("FAIL %s (line %d)\n", what, __LINE__), g_failed++;  \
    } while (0)

// An executable page within 2 GB of the test's code, holding SDL's stand-in at an 8-byte aligned address.
static uint8_t* sdlNear(void* code) {
    const uintptr_t base = reinterpret_cast<uintptr_t>(code) & ~uintptr_t(0xFFFF);
    for (uintptr_t i = 64; i < 0x7000; i++) {
        void* p = VirtualAlloc(reinterpret_cast<void*>(base + i * 0x10000), 4096, MEM_RESERVE | MEM_COMMIT,
                               PAGE_EXECUTE_READWRITE);
        if (p) return static_cast<uint8_t*>(p);
    }
    return nullptr;
}

static void jumpTo(uint8_t* at, void* to) {  // E9 rel32, then the rest of a function's first 8 bytes
    const int32_t rel = static_cast<int32_t>(reinterpret_cast<uint8_t*>(to) - (at + 5));
    at[0] = 0xE9;
    memcpy(at + 1, &rel, 4);
    at[5] = 0xCC, at[6] = 0xCC, at[7] = 0xCC;
}

static void state(const char* json) { onState("viceshift:state", json, nullptr); }

// ---- the game's own gearbox

static uint8_t* g_image;          // the stand-in game image
static uint8_t g_vehicle[0x100];  // a CVehicle: its ECS handle at +0x9C
static uint8_t g_c10[0x200];      // its handling component: the gearbox at +0x10
static uint8_t* const g_gb = g_c10 + 0x10;
static uint8_t g_other[0x200];    // a traffic car's gearbox
static float g_ratios[8];
static int g_updates, g_lowSeen, g_highSeen, g_wants = 6;
static bool g_updateCaps;  // the game's update sets a limit of its own during the call

static void* guidToVehicle(const Ent* e) { return e->a == 77 ? g_vehicle : nullptr; }
static void* vehicleToC10(uint32_t ecs) { return ecs == 0x51 ? g_c10 : nullptr; }
// the game's update: it wants a gear (g_wants) and takes the nearest one inside the limits
static float gameUpdate(void* gb, float, float, float, float, uint8_t a6, float a7, float, float, float, float,
                        float, float, float a14) {
    auto* p = static_cast<uint8_t*>(gb);
    g_updates++;
    g_lowSeen = i32(p, kLowest), g_highSeen = i32(p, kHighest);
    const int32_t want = g_wants > g_highSeen ? g_highSeen : (g_wants < g_lowSeen ? g_lowSeen : g_wants);
    setI32(p, kEngaged, want);
    if (g_updateCaps) setI32(p, kHighest, 4);
    return a6 + a7 + a14;
}
static void absJump(uint8_t* at, void* to) {  // mov rax, to; jmp rax
    at[0] = 0x48, at[1] = 0xB8;
    memcpy(at + 2, &to, 8);
    at[10] = 0xFF, at[11] = 0xE0;
}
static int g_installs, g_removes;
static bool g_refuse, g_noOriginal;
static int fakeHookInstall(HMODULE, void* target, void*, void** original, const void* expected, int n) {
    if (g_refuse || memcmp(target, expected, n) != 0) return 0;
    if (!g_noOriginal) *original = reinterpret_cast<void*>(&gameUpdate);
    g_installs++;
    return 5;
}
static BOOL fakeHookRemove(int id) { return g_removes += id == 5, TRUE; }
static BOOL fakeMemRead(const void* at, void* out, size_t n) {
    if (!at) return FALSE;
    memcpy(out, at, n);
    return TRUE;
}
static void* fakeGameBase() { return g_image; }
static uint32_t g_stamp = 1794606036u;
static const char* g_buildName = "Xbox Series 1.0.2.1";
static uint32_t fakeGameVersion() { return g_stamp; }
static int fakeBuildName(char* out, int cap) {
    snprintf(out, cap, "%s", g_buildName);
    return static_cast<int>(strlen(g_buildName));
}
static char g_json[256], g_logged[4096];
static BOOL fakeEmit(const char* name, const char* json) {
    if (strcmp(name, "viceshift:gearbox") == 0) snprintf(g_json, sizeof(g_json), "%s", json);
    return TRUE;
}
static void fakeLog(const char* line) {
    const size_t n = strlen(g_logged);
    snprintf(g_logged + n, sizeof(g_logged) - n, "%s\n", line);
}
static void gearboxIs(uint8_t* gb, int count, int first, int reverse, int engaged, int lo, int hi) {
    memset(gb, 0, 0x100);
    setI32(gb, kCount, count), setI32(gb, kFirst, first), setI32(gb, kReverse, reverse);
    setI32(gb, kEngaged, engaged), setI32(gb, kLowest, lo), setI32(gb, kHighest, hi);
    const float* r = g_ratios;
    memcpy(gb + kRatios, &r, 8);
}
static float update(uint8_t* gb) {
    return hkGearbox(gb, 0.5f, 90.f, 700.f, 350.f, 1, 2.f, 0, 0, 0, 0, 0, 0, 4.f);
}
static const char* tryGearboxHook() {  // as on a fresh load
    g_hookWhy = nullptr, g_hookId = 0, g_original = nullptr;
    return hookGearbox();
}
static bool has(const char* text, const char* part) { return text && strstr(text, part) != nullptr; }

static void gearboxTests() {
    g_image = static_cast<uint8_t*>(mmap(nullptr, 0x5200000, PROT_READ | PROT_WRITE | PROT_EXEC,
                                         MAP_PRIVATE | MAP_ANONYMOUS | MAP_NORESERVE, -1, 0));
    if (g_image == MAP_FAILED) {
        CHECK(false, "memory for the stand-in game image");
        return;
    }
    uint8_t* fn = g_image + kGearboxUpdate;
    memcpy(fn, kGearboxHead, 8);
    absJump(g_image + kGuidToVehicle, reinterpret_cast<void*>(&guidToVehicle));
    absJump(g_image + kVehicleToC10, reinterpret_cast<void*>(&vehicleToC10));
    const uint32_t ecs = 0x51;
    memcpy(g_vehicle + 0x9C, &ecs, 4);
    gearboxIs(g_gb, 7, 1, 0, 1, 0, 6);  // a road car: reverse, six forward gears
    gearboxIs(g_other, 7, 1, 0, 1, 0, 6);
    pHookInstall = fakeHookInstall, pHookRemove = fakeHookRemove, pMemRead = fakeMemRead, pGameBase = fakeGameBase;
    pGameVersion = fakeGameVersion, pGameBuildName = fakeBuildName, pEmit = fakeEmit, pLog = fakeLog;
    const Ent car{77, 0};

    // what keeps the hook out
    g_stamp = 123, g_buildName = "Xbox Series 1.0.3.0";
    CHECK(has(tryGearboxHook(), "isn't 1.0.2.1") && !g_installs, "another game build: not hooked");
    CHECK(has(g_logged, "Xbox Series 1.0.3.0, timestamp 123"), "and the log says what ViceHook calls this build");
    g_stamp = 1794606036u, g_buildName = "";
    CHECK(hookGearbox() != nullptr && !g_installs, "asked once a load: the answer stays");
    fn[0] = 0x48;
    CHECK(has(tryGearboxHook(), "isn't where") && !g_installs, "the update starts with other bytes: not hooked");
    fn[0] = 0xE9;
    CHECK(has(tryGearboxHook(), "another mod") && !g_installs, "a jump there already: another mod's, not hooked");
    memcpy(fn, kGearboxHead, 8);
    g_image[kVehicleToC10] = 0xCC;
    CHECK(has(tryGearboxHook(), "from a car to its gearbox") && !g_installs, "no function where one is called");
    absJump(g_image + kVehicleToC10, reinterpret_cast<void*>(&vehicleToC10));
    g_refuse = true;
    CHECK(has(tryGearboxHook(), "refused") && !g_installs, "ViceHook refuses the hook: said so");
    g_refuse = false, g_noOriginal = true;
    CHECK(has(tryGearboxHook(), "no way to call") && g_removes == 1, "no original to call: the hook comes out again");
    g_noOriginal = false;
    g_updates = 0;
    CHECK(update(g_gb) == 0.f && g_updates == 0, "the detour with no original to call yet: a step skipped, no crash");

    // the build known by its name alone, then by its timestamp alone
    g_stamp = 5, g_buildName = "Xbox Series 1.0.2.1";
    CHECK(tryGearboxHook() == nullptr, "hooked: the build known by name");
    g_stamp = 1794606036u, g_buildName = "";
    CHECK(tryGearboxHook() == nullptr && g_original == reinterpret_cast<void*>(&gameUpdate),
          "hooked: the build known by its timestamp");

    // the player's car: found, and what the mod is told
    state("{\"cap\":0,\"hide\":0,\"gear\":3,\"native\":1}");
    g_testNow += 150;
    nativeTick(car, true, g_testNow);
    CHECK(g_gearbox.load() == g_gb, "the player's gearbox is found");
    CHECK(has(g_json, "\"ok\":true,\"count\":6,\"gear\":1"), "the mod is told: six gears, in first");

    // the held gear: both limits on it for the call, put back after it
    CHECK(update(g_gb) == 7.f, "the update's arguments and result pass through");
    CHECK(g_lowSeen == 3 && g_highSeen == 3, "the game may only pick third during the call");
    CHECK(i32(g_gb, kEngaged) == 3, "and takes it");
    CHECK(i32(g_gb, kLowest) == 0 && i32(g_gb, kHighest) == 6, "the limits are back as they were after it");
    update(g_other);
    CHECK(g_lowSeen == 0 && g_highSeen == 6 && i32(g_other, kEngaged) == 6, "a traffic car's gearbox is left alone");
    state("{\"cap\":0,\"hide\":0,\"gear\":1,\"native\":1}");
    g_wants = 0;
    update(g_gb);
    CHECK(g_lowSeen == 0 && g_highSeen == 1 && i32(g_gb, kEngaged) == 0, "held in first, reverse stays allowed");
    g_wants = 6;
    state("{\"cap\":0,\"hide\":0,\"gear\":9,\"native\":1}");
    update(g_gb);
    CHECK(g_lowSeen == 6 && g_highSeen == 6, "a gear over the top one: the top one");
    setI32(g_gb, kHighest, 2);
    state("{\"cap\":0,\"hide\":0,\"gear\":5,\"native\":1}");
    update(g_gb);
    CHECK(g_lowSeen == 2 && g_highSeen == 2 && i32(g_gb, kHighest) == 2, "the game's own cap on the gears wins");
    setI32(g_gb, kHighest, 6), setI32(g_gb, kLowest, 1);
    state("{\"cap\":0,\"hide\":0,\"gear\":1,\"native\":1}");
    update(g_gb);
    CHECK(g_lowSeen == 1 && g_highSeen == 1, "reverse the game itself doesn't allow isn't opened");
    setI32(g_gb, kLowest, 0);
    state("{\"cap\":0,\"hide\":0,\"gear\":2,\"native\":1}");
    g_updateCaps = true;
    update(g_gb);
    CHECK(i32(g_gb, kHighest) == 4 && i32(g_gb, kLowest) == 0, "a limit the update set during the call is kept");
    g_updateCaps = false;
    setI32(g_gb, kHighest, 6);

    // nothing held: the mod silent, no gear asked for, the player out
    g_testNow += 401;
    update(g_gb);
    CHECK(g_lowSeen == 0 && g_highSeen == 6, "0.4 s after the mod's last word the gearbox is the game's again");
    state("{\"cap\":0,\"hide\":0,\"gear\":0,\"native\":1}");
    update(g_gb);
    CHECK(g_lowSeen == 0 && g_highSeen == 6, "no gear asked for: the game's own choice");
    state("{\"cap\":0,\"hide\":0,\"gear\":4,\"native\":1}");
    g_testNow += 150;
    nativeTick(car, false, g_testNow);
    update(g_gb);
    CHECK(g_gearbox.load() == nullptr && g_highSeen == 6, "not driving: let go");
    CHECK(g_holdGear.load() == 4, "(the gear to hold stays the mod's to set)");
    state("{\"cap\":0,\"hide\":0,\"gear\":4,\"native\":0}");
    g_testNow += 150;
    nativeTick(car, true, g_testNow);
    CHECK(g_gearbox.load() == nullptr, "the switch off: let go");

    // cars it stays off
    state("{\"cap\":0,\"hide\":0,\"gear\":2,\"native\":1}");
    gearboxIs(g_gb, 2, 1, 0, 1, 0, 1);
    g_testNow += 150;
    nativeTick(car, true, g_testNow);
    CHECK(g_gearbox.load() == nullptr && has(g_json, "\"ok\":false") && has(g_json, "one gear"), "a one-gear car");
    gearboxIs(g_gb, 7, 1, 0, 1, 0, 6);
    g_gb[kNoGears] = 1;
    g_testNow += 150;
    nativeTick(car, true, g_testNow);
    CHECK(g_gearbox.load() == nullptr && has(g_json, "no gears"), "an electric car");
    gearboxIs(g_gb, 7, 1, 0, 9, 0, 6);
    g_testNow += 150;
    nativeTick(car, true, g_testNow);
    CHECK(g_gearbox.load() == nullptr && has(g_json, "doesn't look like a gearbox"), "something that isn't a gearbox");
    g_testNow += 150;
    nativeTick(Ent{5, 5}, true, g_testNow);
    CHECK(g_gearbox.load() == nullptr && has(g_json, "no gearbox the mod can find"), "a car the game has no gearbox for");
    CHECK(!strchr(strstr(g_json, "why\":\"") + 6, '\\') && strchr(strstr(g_json, "why\":\"") + 6, '"')[1] == '}',
          "the reason is plain text inside the JSON");

    // a reload: the gearbox let go and the hook taken out
    gearboxIs(g_gb, 7, 1, 0, 1, 0, 6);
    g_testNow += 150;
    nativeTick(car, true, g_testNow);
    CHECK(g_gearbox.load() == g_gb, "found again");
    const int removes = g_removes;
    onUnload();
    CHECK(g_gearbox.load() == nullptr && g_removes == removes + 1 && g_hookId == 0, "unload: let go, the hook out");
}

int main() {
    uint8_t* page = sdlNear(reinterpret_cast<void*>(&viceHookDetour));
    if (!page) return printf("FAIL no memory near the code\n"), 1;
    uint8_t* sdl = page + 64;
    auto button = reinterpret_cast<bool (*)(void*, int)>(sdl);
    g_testSdl = reinterpret_cast<HMODULE>(0x1234);
    g_testButtonFn = sdl;

    // SDL3.dll not hooked by ViceHook yet: the plugin waits
    memcpy(sdl, "\x48\x89\x5C\x24\x08\x57\x48\x83", 8);  // an ordinary function start
    CHECK(tryHook() == HOOK_WAIT, "waits while ViceHook hasn't hooked SDL_GetGamepadButton");
    g_testSdl = nullptr;
    CHECK(tryHook() == HOOK_WAIT, "waits while SDL3.dll isn't loaded");
    g_testSdl = reinterpret_cast<HMODULE>(0x1234);

    // ViceHook's hook: the jump to its detour
    jumpTo(sdl, reinterpret_cast<void*>(&viceHookDetour));
    CHECK(button(nullptr, 1) == true, "before: ViceHook's detour answers through the jump");
    CHECK(tryHook() == HOOK_DONE, "hooks over ViceHook's jump");
    CHECK(g_hooked.load(), "says it's hooked");
    CHECK(sdl[0] == 0xE9 && memcmp(sdl + 5, "\xCC\xCC\xCC", 3) == 0, "still a 5-byte jump; the bytes after it kept");

    g_viceHookCalls = 0;
    CHECK(button(nullptr, 1) == true && g_viceHookCalls == 1, "nothing hidden yet: ViceHook still sees and answers");
    state("{\"cap\":12.5,\"hide\":6}");
    CHECK(g_cap.load() == 12.5f, "the cap is read");
    g_viceHookCalls = 0;
    CHECK(button(nullptr, 1) == false, "Circle (bit 1) hidden from the game");
    CHECK(button(nullptr, 2) == false, "Square (bit 2) hidden from the game");
    CHECK(button(nullptr, 0) == true, "Cross still reaches the game");
    CHECK(g_viceHookCalls == 3, "ViceHook's detour still ran for each read");
    CHECK(g_kept[1].load() == 1 && g_kept[2].load() == 1 && g_kept[0].load() == 0, "the kept presses are counted");
    CHECK(g_reads[0].load() >= 1 && g_reads[1].load() >= 2, "the reads are counted");
    g_testNow += 399;
    CHECK(button(nullptr, 1) == false, "still hidden 0.4 s after the last state");
    g_testNow += 2;
    CHECK(button(nullptr, 1) == true, "back to the game once the states stop");
    state("{\"cap\":0,\"hide\":0}");
    CHECK(button(nullptr, 1) == true && g_cap.load() == 0.f, "manual off: nothing hidden, no cap");

    state("{\"cap\":-3,\"hide\":-1}");
    CHECK(g_cap.load() == 0.f && g_hide.load() == 0u, "bad values are ignored");
    state("{\"hide\":\"x\"}");
    CHECK(g_hide.load() == 0u, "text where a number should be is ignored");
    state("{\"cap\":1e9,\"hide\":2}");
    CHECK(g_cap.load() == 0.f && g_hide.load() == 2u, "a cap out of range is none");
    state("garbage");
    CHECK(g_hide.load() == 0u, "not JSON: nothing hidden");

    CHECK(stillHooked(), "its jump is still there");
    // ViceHook hooks again (SDL3.dll reloaded, or its hook taken off and put back): the jump isn't ours
    jumpTo(sdl, reinterpret_cast<void*>(&otherDetour));
    CHECK(!stillHooked(), "sees that the jump changed");
    g_hooked.store(false);
    CHECK(tryHook() == HOOK_DONE, "hooks the new jump");
    state("{\"cap\":0,\"hide\":4}");
    CHECK(button(nullptr, 2) == false && button(nullptr, 3) == true, "and filters through it");
    g_testSdl = reinterpret_cast<HMODULE>(0x5678);
    CHECK(!stillHooked(), "a different SDL3.dll handle: not ours any more");
    g_testSdl = reinterpret_cast<HMODULE>(0x1234);

    // unhook puts ViceHook's jump back
    uint64_t before;
    memcpy(&before, sdl, 8);
    unhook();
    uint64_t after;
    memcpy(&after, sdl, 8);
    CHECK(!g_hooked.load(), "unhooked");
    CHECK(after != before && sdl[0] == 0xE9, "the jump goes back to ViceHook's detour");
    CHECK(button(nullptr, 2) == true, "nothing filtered after unhooking");
    unhook();
    CHECK(true, "a second unhook is harmless");

    // unhook leaves a jump alone that isn't ours
    CHECK(tryHook() == HOOK_DONE, "hooked again");
    jumpTo(sdl, reinterpret_cast<void*>(&viceHookDetour));
    memcpy(&before, sdl, 8);
    unhook();
    memcpy(&after, sdl, 8);
    CHECK(after == before, "someone else's jump is left as it is");

    CHECK(g_relay != nullptr, "one relay page, used again: no new page per hook");
    gearboxTests();
    printf("%s: %d failed\n", g_failed ? "FAIL" : "PASS", g_failed);
    return g_failed ? 1 : 0;
}
