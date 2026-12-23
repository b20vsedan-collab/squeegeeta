// WastelandCore.asi - the native half of the Squeegeeta Trainer's Wasteland mode (the Lua half is main.lua).
//
// Holds both leads' criminal profile (the game's "psycho" temperament) where it was when the session started, so
// killing zombies doesn't change it. The Trainer copies this file into mods\ only for a Wasteland session, which has its
// own save copy.
//
// (0.6) It also keeps the streets empty, which Lua can't do well: Lua has no list of the world's cars and people, and
// the "closest vehicle" query only finds some. Cars out to 1,500 m and people out to 500 m: every half second (every 150 ms for the first 20 s) the cars and people
// round the player are found three ways, as Leonida Undead's sweep does: ViceHook's worldGetAll (entities with a
// script handle), the game's own entities-near-a-point query (item sets), and each ped's list of nearby peds and
// vehicles. A car with anyone in it (not the player) goes with its occupants; a person who isn't the player goes.
// Parked, empty cars stay (wrecks); mission entities stay (the dog, zombies, crates, other mods' things). The other
// lead (Jason or Lucia), who turns up in a car when phoned, is sent back below the map, where the game keeps the lead
// you aren't playing, and the car goes.
//
// How: the game keeps, per lead (key: joaat of the first name), a score and a lock mode; mode 3 is locked. We read both,
// set mode 3 and put the score back whenever it moves. The four
// game functions and their first bytes are the ones Leonida Undead (MIT, ssyst3mfr) found for build 1.0.2.1, the same
// mechanism as Menyoo DX12's "Lock Karma / Profile"; each is called only when its first 8 bytes are the expected ones,
// so another game build gets no lock rather than a crash.
//
// ViceHook is reached by name (GetProcAddress on ViceHook.dll), so this builds with a plain compiler and no ViceHook SDK:
// scriptRegister gives a script on the game's script thread (game code is only called from there), scriptWait yields,
// getGameBase says where the game's image is. Log: WastelandCore.log beside this file.
#include <windows.h>

#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cmath>
#include <cstring>
#include <initializer_list>
#include <type_traits>

namespace {

using RegisterFn = void (*)(HMODULE, void (*)());
using UnregisterFn = void (*)(HMODULE);
using WaitFn = void (*)(DWORD);
using BaseFn = void* (*)();
struct Entity {
    uint64_t a = 0, b = 0;
    bool valid() const { return a != 0 || b != 0; }
    bool operator==(const Entity& o) const { return a == o.a && b == o.b; }
    bool operator!=(const Entity& o) const { return !(*this == o); }
};
struct Vector3 {
    float x = 0, y = 0, z = 0, w = 0;
};
using WorldFn = int (*)(int, Entity*, int);
using InitFn = void (*)(uint64_t);
using PushFn = void (*)(uint64_t);
using CallFn = uint64_t* (*)();
WorldFn g_world = nullptr;
InitFn g_init = nullptr;
PushFn g_push = nullptr;
CallFn g_call = nullptr;

HMODULE g_self = nullptr;
UnregisterFn g_unregister = nullptr;
WaitFn g_wait = nullptr;
BaseFn g_base = nullptr;
wchar_t g_logPath[MAX_PATH] = {};

void logf(const char* fmt, ...) {
    if (!g_logPath[0]) return;
    FILE* f = _wfopen(g_logPath, L"a");
    if (!f) return;
    SYSTEMTIME t;
    GetLocalTime(&t);
    fprintf(f, "[%02d:%02d:%02d] ", t.wHour, t.wMinute, t.wSecond);
    va_list a;
    va_start(a, fmt);
    vfprintf(f, fmt, a);
    va_end(a);
    fputc('\n', f);
    fclose(f);
}

bool readable(uint64_t p, size_t n) {
    if (p < 0x10000 || p + n < p) return false;
    MEMORY_BASIC_INFORMATION mi;
    for (uint64_t q = p & ~0xFFFull; q < p + n; q += 0x1000)
        if (!VirtualQuery(reinterpret_cast<void*>(q), &mi, sizeof(mi)) || mi.State != MEM_COMMIT ||
            (mi.Protect & (PAGE_GUARD | PAGE_NOACCESS)) || !(mi.Protect & 0xEE))
            return false;
    return true;
}

// Build 1.0.2.1 (Leonida Undead's zombie.cpp, namespace temper).
constexpr uint64_t kSetLock = 0x450FBE0, kGetLock = 0x45162F0, kSetScore = 0x450FB70, kGetScore = 0x4516290;
constexpr uint8_t kSetLockHead[] = {0x56, 0x48, 0x83, 0xEC, 0x20, 0x89, 0xD6, 0xE8};
constexpr uint8_t kGetLockHead[] = {0x48, 0x83, 0xEC, 0x28, 0xE8, 0x27, 0x09, 0x62};
constexpr uint8_t kSetScoreHead[] = {0x48, 0x83, 0xEC, 0x38, 0xC5, 0xF8, 0x29, 0x74};
constexpr uint8_t kGetScoreHead[] = {0x48, 0x83, 0xEC, 0x28, 0xE8, 0x87, 0x09, 0x62};
constexpr uint32_t kChars[] = {0x2FE5AF54u /* lucia */, 0x257E5BACu /* jason */};
constexpr const char* kNames[] = {"Lucia", "Jason"};
constexpr int kLocked = 3;

uint64_t g_lo = 0, g_hi = 0;
int g_ok = -1;  // -1 not checked yet, 0 not this build, 1 ready
bool g_on = false;
int g_mode[2] = {};
float g_score[2] = {};

bool imageRange() {
    if (g_hi) return true;
    const uint64_t base = reinterpret_cast<uint64_t>(g_base());
    if (!readable(base, 0x400)) return false;
    const uint32_t pe = *reinterpret_cast<const uint32_t*>(base + 0x3C);
    if (!readable(base + pe, 0x100)) return false;
    const uint32_t size = *reinterpret_cast<const uint32_t*>(base + pe + 0x18 + 0x38);  // SizeOfImage
    if (!size) return false;
    g_lo = base;
    g_hi = base + size;
    return true;
}
bool head(uint64_t rva, const uint8_t* bytes, size_t n) {
    const uint64_t a = g_lo + rva;
    return a + n <= g_hi && readable(a, n) && memcmp(reinterpret_cast<const void*>(a), bytes, n) == 0;
}
bool ready() {
    if (g_ok < 0) {
        if (!imageRange()) return false;
        g_ok = head(kSetLock, kSetLockHead, 8) && head(kGetLock, kGetLockHead, 8) && head(kSetScore, kSetScoreHead, 8) &&
               head(kGetScore, kGetScoreHead, 8);
        logf(g_ok ? "criminal profile: the game's functions found (build 1.0.2.1)"
                  : "criminal profile: the game's functions are not where build 1.0.2.1 has them: no lock");
    }
    return g_ok == 1;
}
int getLock(uint32_t c) { return reinterpret_cast<int (*)(uint32_t)>(g_lo + kGetLock)(c); }
void setLock(uint32_t c, int m) { reinterpret_cast<void (*)(uint32_t, int)>(g_lo + kSetLock)(c, m); }
float getScore(uint32_t c) { return reinterpret_cast<float (*)(uint32_t)>(g_lo + kGetScore)(c); }
void setScore(uint32_t c, float v) { reinterpret_cast<void (*)(uint32_t, float)>(g_lo + kSetScore)(c, v); }

void lock() {
    for (int i = 0; i < 2; ++i) {
        g_mode[i] = getLock(kChars[i]);
        g_score[i] = getScore(kChars[i]);
        setLock(kChars[i], kLocked);
    }
    g_on = true;
    logf("criminal profile locked (Lucia %.1f, mode %d; Jason %.1f, mode %d)", g_score[0], g_mode[0], g_score[1], g_mode[1]);
}
void guard() {
    for (int i = 0; i < 2; ++i) {
        if (getLock(kChars[i]) != kLocked) setLock(kChars[i], kLocked);  // a load can reset it
        const float v = getScore(kChars[i]);
        if (v != g_score[i]) {
            setScore(kChars[i], g_score[i]);
            logf("criminal profile: %s %.1f put back to %.1f", kNames[i], v, g_score[i]);
        }
    }
}

// ---- calling the game (ViceHook's nativeInit / nativePush64 / nativeCall, as its nativecaller.h) ----
template <typename T>
void push(const T& v) {
    static_assert(sizeof(T) <= 16, "one or two cells");
    if constexpr (sizeof(T) <= 8) {
        uint64_t c = 0;
        memcpy(&c, &v, sizeof(T));
        g_push(c);
    } else {
        uint64_t c[2] = {0, 0};
        memcpy(c, &v, sizeof(T));
        g_push(c[0]);
        g_push(c[1]);
    }
}
inline void push(bool v) { g_push(v ? 1 : 0); }
template <typename R, typename... A>
R call(uint64_t id, A... args) {
    g_init(id);
    (push(args), ...);
    uint64_t* ret = g_call();
    if constexpr (!std::is_void_v<R>) {
        R out{};
        if constexpr (std::is_same_v<R, bool>) out = (ret[0] & 0xFF) != 0;
        else memcpy(&out, ret, sizeof(R));
        return out;
    }
}

namespace id {
constexpr uint64_t PLAYER_PED_ID = 0x6471F11FF69D8A77ull, SECONDARY_PLAYER_PED = 0xDA47D31E9BE29968ull;
constexpr uint64_t DOES_ENTITY_EXIST = 0xD1F0E9882BD42914ull, IS_ENTITY_A_PED = 0xD225B15A307E896Eull;
constexpr uint64_t IS_ENTITY_A_VEHICLE = 0xA03313B33C26950Bull, IS_MISSION_ENTITY = 0xB24B442EEC7E6F09ull;
constexpr uint64_t POPULATION_TYPE = 0x492847A4521D779Dull, IS_PED_A_PLAYER = 0x73934974EDACB3CBull;
constexpr uint64_t IS_PED_HUMAN = 0x566D8862467FF9E2ull, VEHICLE_PED_IS_USING = 0xE5D157829F6B52FEull;
constexpr uint64_t PED_IN_SEAT = 0x8F49AC9944BF22DDull, ENTITY_COORDS = 0x6C660BB25792A0F9ull;
constexpr uint64_t SET_MISSION_ENTITY = 0xF7D1A79123E63D77ull, DELETE_PED = 0x066C9A3A33F10EBFull;
constexpr uint64_t DELETE_VEHICLE = 0x73B58F071DF56F62ull, DELETE_ENTITY = 0x42E65B68B32C7387ull;
constexpr uint64_t SET_COORDS = 0xF9F5FD94F97BC258ull, FREEZE = 0x294E68AB82610485ull;
constexpr uint64_t NEARBY_PEDS = 0x8173B594DC070A03ull, NEARBY_VEHICLES = 0x05DEF27D30079634ull;
constexpr uint64_t CREATE_ITEMSET = 0xCCDFF9A55E50E9F7ull, DESTROY_ITEMSET = 0xEFAB646D8ED43960ull;
constexpr uint64_t ITEMSET_SIZE = 0x539FE756AA0D1C8Aull, INDEXED_ITEM = 0xF05489EDD8A5D1D3ull;
constexpr uint64_t ENTITIES_NEAR_POINT = 0xF9ACE1E1A64A83B4ull, PED_FROM_ITEM = 0xBF98232BC004EAACull;
constexpr uint64_t VEHICLE_FROM_ITEM = 0xE8C8E64C1A873751ull;
}  // namespace id

bool exists(const Entity& e) { return e.valid() && call<bool>(id::DOES_ENTITY_EXIST, e); }
Vector3 coords(const Entity& e) { return call<Vector3>(id::ENTITY_COORDS, e, false); }
float dist(const Vector3& a, const Vector3& b) {
    const float x = a.x - b.x, y = a.y - b.y, z = a.z - b.z;
    return sqrtf(x * x + y * y + z * z);
}
bool kept(const Entity& e) {  // the game's and every mod's own: missions, the dog, zombies, crates
    return call<bool>(id::IS_MISSION_ENTITY, e) || call<uint32_t>(id::POPULATION_TYPE, e) == 7;
}
bool remove(const Entity& e) {
    if (!exists(e)) return true;
    call<void>(id::SET_MISSION_ENTITY, e, true, true);
    alignas(16) Entity ref = e;
    if (call<bool>(id::IS_ENTITY_A_PED, e)) call<void>(id::DELETE_PED, reinterpret_cast<uint64_t>(&ref));
    else if (call<bool>(id::IS_ENTITY_A_VEHICLE, e)) call<void>(id::DELETE_VEHICLE, reinterpret_cast<uint64_t>(&ref));
    if (exists(e)) {
        ref = e;
        call<void>(id::DELETE_ENTITY, reinterpret_cast<uint64_t>(&ref));
    }
    return !exists(e);
}

// A list the game wrote into a buffer (GET_PED_NEARBY_*): its first word points at {type, ?, count, ?, element type,
// then 16-byte references from word 5} (Kerosene's game.cpp, as Leonida Undead reads it).
template <typename Fill, typename Accept>
void scanManaged(Fill fill, Accept accept) {
    alignas(16) uint64_t buf[8] = {};
    fill(reinterpret_cast<uint64_t>(buf));
    const uint64_t arr = buf[0];
    if (!readable(arr, 0x30)) return;
    const uint64_t* q = reinterpret_cast<const uint64_t*>(arr);
    const uint64_t count = q[2];
    if (count == 0 || count > 512 || !readable(arr + 0x28, size_t(count) * 16)) return;
    for (uint64_t i = 0; i < count; ++i) {
        Entity e;
        e.a = q[5 + i * 2];
        e.b = q[6 + i * 2];
        if (e.valid()) accept(e);
    }
}

constexpr int kCap = 1024;
Entity g_peds[kCap], g_vehs[kCap];
int g_np = 0, g_nv = 0;
int g_itemOrder = 0;  // 0 not known yet, 1 (index, set), 2 (set, index)
void addTo(Entity* list, int& n, const Entity& e) {
    if (!e.valid() || n >= kCap) return;
    for (int i = 0; i < n; ++i)
        if (list[i] == e) return;
    list[n++] = e;
}
void nearPoint(const Vector3& c, float r, int type) {  // type 1 peds, 2 vehicles
    const int set = call<int>(id::CREATE_ITEMSET, true);
    if (set == 0 || set == -1) return;
    call<int>(id::ENTITIES_NEAR_POINT, c, r, set, type);
    const int size = call<int>(id::ITEMSET_SIZE, set);
    const uint64_t from = type == 2 ? id::VEHICLE_FROM_ITEM : id::PED_FROM_ITEM;
    auto get = [&](int i, int order) {
        const int item = order == 1 ? call<int>(id::INDEXED_ITEM, i, set) : call<int>(id::INDEXED_ITEM, set, i);
        return call<Entity>(from, item);
    };
    for (int i = 0; i < size && i < 800; ++i) {
        Entity e;
        if (g_itemOrder) e = get(i, g_itemOrder);
        else
            for (int order : {1, 2}) {
                e = get(i, order);
                if (exists(e)) { g_itemOrder = order; break; }
            }
        if (type == 2) addTo(g_vehs, g_nv, e);
        else addTo(g_peds, g_np, e);
    }
    call<void>(id::DESTROY_ITEMSET, set);
}

int g_carsGone = 0, g_peopleGone = 0, g_leadSent = 0;
DWORD g_lastReport = 0;
constexpr float kPeopleR = 500.f, kCarsR = 1500.f;  // (0.7, user: a car still seen now and then) Leonida's 1500 m for cars

void sweep(const Entity& me) {
    const Vector3 c = coords(me);
    const Entity mine = call<Entity>(id::VEHICLE_PED_IS_USING, me, false);
    const Entity lead = call<Entity>(id::SECONDARY_PLAYER_PED);
    g_np = g_nv = 0;
    if (g_world) {
        int n = g_world(1, g_vehs, kCap);  // VH_WORLD_VEHICLES
        g_nv = n < 0 ? 0 : (n > kCap ? kCap : n);
        n = g_world(0, g_peds, kCap);  // VH_WORLD_PEDS
        g_np = n < 0 ? 0 : (n > kCap ? kCap : n);
    }
    nearPoint(c, kCarsR, 2);
    nearPoint(c, kPeopleR, 1);
    scanManaged([&](uint64_t b) { call<void>(id::NEARBY_VEHICLES, me, b); }, [&](const Entity& e) { addTo(g_vehs, g_nv, e); });
    scanManaged([&](uint64_t b) { call<void>(id::NEARBY_PEDS, me, b, -1); }, [&](const Entity& e) { addTo(g_peds, g_np, e); });
    for (int i = 0; i < g_np && i < 24; ++i) {  // what the people found know of round them, as Leonida's hops
        const Entity src = g_peds[i];
        if (!exists(src)) continue;
        scanManaged([&](uint64_t b) { call<void>(id::NEARBY_VEHICLES, src, b); }, [&](const Entity& e) { addTo(g_vehs, g_nv, e); });
    }

    // The other lead: back below the map, the car gone.
    if (exists(lead) && lead != me) {
        Vector3 lp = coords(lead);
        if (lp.z > -100.f && dist(lp, c) < 250.f) {
            const Entity car = call<Entity>(id::VEHICLE_PED_IS_USING, lead, false);
            Vector3 below = lp;
            below.z = -180.f;
            call<void>(id::SET_COORDS, lead, below, false, false, false, false, -1.0f);
            call<void>(id::FREEZE, lead, true);
            if (exists(car) && car != mine) remove(car);
            ++g_leadSent;
            logf("the other lead turned up %.0f m off: sent back below the map", dist(lp, c));
        }
    }

    for (int i = 0; i < g_nv; ++i) {
        const Entity v = g_vehs[i];
        if (v == mine || !exists(v) || !call<bool>(id::IS_ENTITY_A_VEHICLE, v) || dist(coords(v), c) > kCarsR) continue;
        bool someone = false, player = false;
        for (int s = -1; s < 6; ++s) {
            const Entity o = call<Entity>(id::PED_IN_SEAT, v, s);
            if (!o.valid()) continue;
            someone = true;
            if (o == me || o == lead || call<bool>(id::IS_PED_A_PLAYER, o)) player = true;
        }
        if (!someone || player || kept(v)) continue;  // parked and empty: a wreck; or a mission's or a mod's
        for (int s = -1; s < 6; ++s) {
            const Entity o = call<Entity>(id::PED_IN_SEAT, v, s);
            if (o.valid() && !kept(o)) remove(o);
        }
        if (remove(v)) ++g_carsGone;
    }
    for (int i = 0; i < g_np; ++i) {
        const Entity p = g_peds[i];
        if (p == me || p == lead || !exists(p) || !call<bool>(id::IS_ENTITY_A_PED, p)) continue;
        if (call<bool>(id::IS_PED_A_PLAYER, p) || !call<bool>(id::IS_PED_HUMAN, p) || kept(p)) continue;
        if (call<Entity>(id::VEHICLE_PED_IS_USING, p, false).valid()) continue;  // with their car, above
        if (dist(coords(p), c) > kPeopleR) continue;
        if (remove(p)) ++g_peopleGone;
    }
    const DWORD now = GetTickCount();
    if (now - g_lastReport > 30000 && (g_carsGone || g_peopleGone)) {
        logf("streets: %d cars and %d people cleared (lists: %d cars, %d people; item order %d)", g_carsGone, g_peopleGone,
             g_nv, g_np, g_itemOrder);
        g_carsGone = g_peopleGone = 0;
        g_lastReport = now;
    }
}

// A fault in the sweep (a call this build doesn't like) turns the sweep off, not the game.
bool g_sweepOn = true;
void safeSweep(const Entity& me) {
#ifdef _MSC_VER
    __try {
        sweep(me);
    } __except (EXCEPTION_EXECUTE_HANDLER) {
        g_sweepOn = false;
        logf("streets: the sweep faulted (0x%08lX): turned off for this session", GetExceptionCode());
    }
#else
    sweep(me);
#endif
}

void scriptMain() {
    DWORD started = GetTickCount(), playerAt = 0, lastSweep = 0, lastGuard = 0;
    for (;;) {
        const DWORD now = GetTickCount();
        // The profile: once the save has had 10 s to load the leads' records.
        if (now - started > 10000 && now - lastGuard >= 500 && ready()) {
            lastGuard = now;
            if (!g_on) lock();
            else guard();
        }
        // The streets: from 1 s after the player is there (the world's queries fault while it is still loading).
        const Entity me = call<Entity>(id::PLAYER_PED_ID);
        if (exists(me)) {
            if (!playerAt) playerAt = now;
            const DWORD every = now - playerAt < 20000 ? 150 : 500;
            if (g_sweepOn && g_init && now - playerAt > 1000 && now - lastSweep >= every) {
                lastSweep = now;
                safeSweep(me);
            }
        } else {
            playerAt = 0;
        }
        g_wait(0);
    }
}

}  // namespace

BOOL APIENTRY DllMain(HMODULE module, DWORD reason, LPVOID) {
    if (reason == DLL_PROCESS_ATTACH) {
        g_self = module;
        DisableThreadLibraryCalls(module);
        if (GetModuleFileNameW(module, g_logPath, MAX_PATH)) {
            wchar_t* dot = wcsrchr(g_logPath, L'.');
            if (dot) wcscpy(dot, L".log");
        }
        HMODULE vh = GetModuleHandleW(L"ViceHook.dll");
        auto reg = vh ? reinterpret_cast<RegisterFn>(GetProcAddress(vh, "scriptRegister")) : nullptr;
        g_unregister = vh ? reinterpret_cast<UnregisterFn>(GetProcAddress(vh, "scriptUnregister")) : nullptr;
        g_wait = vh ? reinterpret_cast<WaitFn>(GetProcAddress(vh, "scriptWait")) : nullptr;
        g_base = vh ? reinterpret_cast<BaseFn>(GetProcAddress(vh, "getGameBase")) : nullptr;
        g_world = vh ? reinterpret_cast<WorldFn>(GetProcAddress(vh, "worldGetAll")) : nullptr;
        g_init = vh ? reinterpret_cast<InitFn>(GetProcAddress(vh, "nativeInit")) : nullptr;
        g_push = vh ? reinterpret_cast<PushFn>(GetProcAddress(vh, "nativePush64")) : nullptr;
        g_call = vh ? reinterpret_cast<CallFn>(GetProcAddress(vh, "nativeCall")) : nullptr;
        if (!reg || !g_wait || !g_base || !g_init || !g_push || !g_call) {
            logf("ViceHook.dll or its exports not found: nothing done");
            return TRUE;
        }
        logf("WastelandCore loaded");
        reg(module, scriptMain);
    }
    // No unlock on unload: game code is only safe from the script thread, and at the game's exit it is already being
    // torn down. The lock lives in the Wasteland session's own save copy only.
    return TRUE;
}
