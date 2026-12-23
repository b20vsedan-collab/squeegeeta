// WastelandCore.asi - the native half of the Squeegeeta Trainer's Wasteland mode (the Lua half is main.lua).
//
// Holds both leads' criminal profile (the game's "psycho" temperament) where it was when the session started, so
// killing zombies doesn't change it. The Trainer copies this file into mods\ only for a Wasteland session, which has its
// own save copy.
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
#include <cstring>

namespace {

using RegisterFn = void (*)(HMODULE, void (*)());
using UnregisterFn = void (*)(HMODULE);
using WaitFn = void (*)(DWORD);
using BaseFn = void* (*)();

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

void scriptMain() {
    // Scripts tick once the story is running; a little more for the save to finish loading the leads' records.
    g_wait(10000);
    for (;;) {
        if (ready()) {
            if (!g_on) lock();
            else guard();
        }
        g_wait(500);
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
        if (!reg || !g_wait || !g_base) {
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
