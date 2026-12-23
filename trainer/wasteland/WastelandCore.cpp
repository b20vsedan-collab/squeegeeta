// WastelandCore.asi - the native half of the Squeegeeta Trainer's Wasteland mode (the Lua half is main.lua).
//
// Holds both leads' criminal profile (the game's "psycho" temperament) where it was when the session started, so
// killing zombies doesn't change it. The Trainer copies this file into mods\ only for a Wasteland session, which has its
// own save copy.
//
// (0.8) It also keeps the other lead (Jason or Lucia), who turns up in a car when phoned, away. The streets are empty
// because the launcher sets crowds and traffic to 0 at the engine (the game makes none): 0.6-0.7 swept them here
// instead, three searches out to 1.5 km twice a second, and play hitched.
//
// ViceHook is reached by name (GetProcAddress on ViceHook.dll), so this builds with a plain compiler and no ViceHook SDK:
// scriptRegister gives a script on the game's script thread (game code is only called from there), scriptWait yields,
// getGameBase says where the game's image is. Log: WastelandCore.log beside this file.
#include <windows.h>

#include <cstdarg>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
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
using ScriptListFn = int (*)(uint32_t*, uint32_t*, int);
using WorldFn = int (*)(int, Entity*, int);
using OwnerGetFn = int (*)(Entity, char*, int);
using InitFn = void (*)(uint64_t);
using PushFn = void (*)(uint64_t);
using CallFn = uint64_t* (*)();
ScriptListFn g_scriptList = nullptr;
WorldFn g_world = nullptr;
OwnerGetFn g_ownerGet = nullptr;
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
constexpr uint64_t TERMINATE_THREAD = 0xBF15E5AD7812AD51ull;
constexpr uint64_t IS_ENTITY_DEAD = 0x18AFB44582A4E077ull;
}  // namespace id

bool exists(const Entity& e) { return e.valid() && call<bool>(id::DOES_ENTITY_EXIST, e); }
Vector3 coords(const Entity& e) { return call<Vector3>(id::ENTITY_COORDS, e, false); }
float dist(const Vector3& a, const Vector3& b) {
    const float x = a.x - b.x, y = a.y - b.y, z = a.z - b.z;
    return sqrtf(x * x + y * y + z * z);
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

// The other lead (Jason or Lucia), who turns up in a car when phoned: back below the map, where the game keeps the
// lead you aren't playing, and the car goes. Looked at once a second (a call and a position: nothing a frame).
DWORD g_lastLead = 0;
void keepLeadAway(const Entity& me) {
    const Entity lead = call<Entity>(id::SECONDARY_PLAYER_PED);
    if (!exists(lead) || lead == me) return;
    const Vector3 lp = coords(lead), c = coords(me);
    if (lp.z <= -100.f || dist(lp, c) > 250.f) return;
    const Entity car = call<Entity>(id::VEHICLE_PED_IS_USING, lead, false);
    const Entity mine = call<Entity>(id::VEHICLE_PED_IS_USING, me, false);
    Vector3 below = lp;
    below.z = -180.f;
    call<void>(id::SET_COORDS, lead, below, false, false, false, false, -1.0f);
    call<void>(id::FREEZE, lead, true);
    if (exists(car) && car != mine) remove(car);
    logf("the other lead turned up %.0f m off: sent back below the map", dist(lp, c));
}

// ---- people the game's scenes bring (0.18, user: came round a corner to two cops pulling someone over; the zombies
// killed them, took their guns and shot at me) -------------------------------------------------------------------------
// The engine makes no ambient people (crowds 0), so a person near the player who isn't the player, the other lead, or
// Wasteland's (its zombies and dog, tagged "Wasteland") came with a scene: every 2 s, from ViceHook's list of the
// peds with a script handle (worldGetAll: a read of the ped pool, nothing searched), each within 400 m goes, with
// the vehicle they sit in (unless it is Wasteland's). Their guns go with them.
int g_peopleGone = 0;
DWORD g_peopleSaid = 0;
bool ours(const Entity& e) {
    if (!g_ownerGet) return false;
    char tag[64] = {};
    return g_ownerGet(e, tag, sizeof(tag)) > 0 && strcmp(tag, "Wasteland") == 0;
}
void clearScenePeople(const Entity& me) {
    if (!g_world) return;
    static Entity peds[512];
    int n = g_world(0, peds, 512);  // VH_WORLD_PEDS
    if (n <= 0) return;
    if (n > 512) n = 512;
    const Entity lead = call<Entity>(id::SECONDARY_PLAYER_PED);
    const Vector3 c = coords(me);
    for (int i = 0; i < n; ++i) {
        const Entity p = peds[i];
        if (p == me || p == lead || !exists(p) || !call<bool>(id::IS_PED_HUMAN, p) || call<bool>(id::IS_PED_A_PLAYER, p)) continue;
        if (ours(p) || dist(coords(p), c) > 400.f) continue;
        const Entity car = call<Entity>(id::VEHICLE_PED_IS_USING, p, false);
        if (exists(car) && !ours(car) && car != call<Entity>(id::VEHICLE_PED_IS_USING, me, false)) {
            for (int s = -1; s < 6; ++s) {
                const Entity o = call<Entity>(id::PED_IN_SEAT, car, s);
                if (o.valid() && o != me && o != lead && !ours(o)) remove(o);
            }
            remove(car);
        }
        if (remove(p)) ++g_peopleGone;
    }
    const DWORD now = GetTickCount();
    if (g_peopleGone && now - g_peopleSaid > 30000) {
        logf("scenes: %d people cleared", g_peopleGone);
        g_peopleGone = 0;
        g_peopleSaid = now;
    }
}

// ---- the game's scripts (0.16, user: "dynamic scenes" still appear on the drive) -----------------------------------
// Which scripts run those scenes isn't known (ViceHook has the running scripts' name hashes, not their names). So:
// every second, the scripts that started or ended are written to WastelandCore.log with where the player was; a
// script seen starting where a scene appeared can then go in WastelandBlock.txt (beside this file: one 0x hash a
// line, # for notes), and any thread of a script on it is ended as it starts. Nothing is ended unless listed.
constexpr int kMaxScripts = 512;
uint32_t g_seen[kMaxScripts], g_blocked[64], g_ended[256];
int g_seenN = -1, g_blockedN = 0, g_endedN = 0;
void loadBlockList() {
    wchar_t path[MAX_PATH];
    if (!GetModuleFileNameW(g_self, path, MAX_PATH)) return;
    wchar_t* slash = wcsrchr(path, L'\\');
    if (!slash) return;
    wcscpy(slash + 1, L"WastelandBlock.txt");
    FILE* f = _wfopen(path, L"r");
    if (!f) return;
    char line[256];
    while (fgets(line, sizeof(line), f) && g_blockedN < 64) {
        char* p = line;
        while (*p == ' ' || *p == '\t') ++p;
        if (*p == '#' || *p == '\n' || *p == '\r' || !*p) continue;
        g_blocked[g_blockedN++] = uint32_t(strtoul(p, nullptr, 16));
    }
    fclose(f);
    logf("scripts: %d on the block list", g_blockedN);
}
bool inList(const uint32_t* list, int n, uint32_t v) {
    for (int i = 0; i < n; ++i)
        if (list[i] == v) return true;
    return false;
}
void watchScripts(const Entity& me) {
    if (!g_scriptList) return;
    static uint32_t ids[kMaxScripts], hashes[kMaxScripts];
    int n = g_scriptList(ids, hashes, kMaxScripts);
    if (n < 0) return;
    if (n > kMaxScripts) n = kMaxScripts;
    const Vector3 at = coords(me);
    // End the blocked ones (each thread once).
    for (int i = 0; i < n; ++i)
        if (inList(g_blocked, g_blockedN, hashes[i]) && !inList(g_ended, g_endedN, ids[i])) {
            call<void>(id::TERMINATE_THREAD, int(ids[i]));
            if (g_endedN < 256) g_ended[g_endedN++] = ids[i];
            logf("scripts: ended 0x%08X (thread %u, blocked) at %.0f, %.0f", hashes[i], ids[i], at.x, at.y);
        }
    if (g_seenN < 0) {  // the first look: what runs anyway
        char line[4096];
        int len = snprintf(line, sizeof(line), "scripts: %d running at the start:", n);
        for (int i = 0; i < n && len < int(sizeof(line)) - 12; ++i) len += snprintf(line + len, sizeof(line) - len, " %08X", hashes[i]);
        logf("%s", line);
    } else {
        for (int i = 0; i < n; ++i)
            if (!inList(g_seen, g_seenN, hashes[i])) logf("scripts: started 0x%08X (thread %u) at %.0f, %.0f", hashes[i], ids[i], at.x, at.y);
        for (int i = 0; i < g_seenN; ++i)
            if (!inList(hashes, n, g_seen[i])) logf("scripts: ended 0x%08X at %.0f, %.0f", g_seen[i], at.x, at.y);
    }
    memcpy(g_seen, hashes, sizeof(uint32_t) * size_t(n));
    g_seenN = n;
}

void scriptMain() {
    DWORD started = GetTickCount(), lastGuard = 0, lastScripts = 0, lastPeople = 0;
    loadBlockList();
    for (;;) {
        const DWORD now = GetTickCount();
        // The profile: once the save has had 10 s to load the leads' records.
        if (now - started > 10000 && now - lastGuard >= 500 && ready()) {
            lastGuard = now;
            if (!g_on) lock();
            else guard();
        }
        // The game's scripts, once a second while the player is there.
        if (g_init && now - lastScripts >= 1000) {
            lastScripts = now;
            const Entity me = call<Entity>(id::PLAYER_PED_ID);
            if (exists(me)) watchScripts(me);
        }
        // People from the game's scenes, every 2 s while the player is there.
        if (g_init && now - lastPeople >= 2000) {
            lastPeople = now;
            const Entity me = call<Entity>(id::PLAYER_PED_ID);
            if (exists(me)) clearScenePeople(me);
        }
        // The other lead, once a second while the player is there.
        if (g_init && now - g_lastLead >= 1000) {
            g_lastLead = now;
            const Entity me = call<Entity>(id::PLAYER_PED_ID);
            if (exists(me)) keepLeadAway(me);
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
        g_init = vh ? reinterpret_cast<InitFn>(GetProcAddress(vh, "nativeInit")) : nullptr;
        g_scriptList = vh ? reinterpret_cast<ScriptListFn>(GetProcAddress(vh, "scriptList")) : nullptr;
        g_world = vh ? reinterpret_cast<WorldFn>(GetProcAddress(vh, "worldGetAll")) : nullptr;
        g_ownerGet = vh ? reinterpret_cast<OwnerGetFn>(GetProcAddress(vh, "entityOwnerGet")) : nullptr;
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
