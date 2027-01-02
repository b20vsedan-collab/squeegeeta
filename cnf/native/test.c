/* Loads the add-on the way cnf-loader does and reads through DirectStorage: what an archive has past its split must be the .o6tail's bytes.
 * test.exe <archive> <its .o6tail> <split>     (in a `bin` with mods\00-squeegta.dll, Microsoft's dstorage.dll and dstoragecore.dll) */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <windows.h>
typedef struct { void **vt; } Com;
typedef struct { uint8_t compression, zero[7]; uint64_t types; void *file; uint64_t offset; uint32_t size, pad; void *to; uint32_t to_size, pad2; uint8_t rest[24]; uint32_t whole, pad3; uint64_t tag; const char *name; } Request;
typedef struct { uint64_t source; uint16_t capacity; int8_t priority; const char *name; void *device; } Desc;
__declspec(dllimport) HRESULT WINAPI DStorageGetFactory(const GUID *, void **);
static const GUID k_factory = {0x6924ea0c, 0xc3cd, 0x4826, {0xb1, 0x0a, 0xf6, 0x4f, 0x4e, 0xd9, 0x27, 0xc1}};
static const GUID k_file = {0x5de95e7b, 0x955a, 0x4868, {0xa7, 0x3c, 0x24, 0x3b, 0x29, 0xf4, 0xb8, 0xda}};
static const GUID k_queue = {0xcfdbd83f, 0x9e06, 0x4fda, {0x8e, 0xa5, 0x69, 0x04, 0x21, 0x37, 0xf4, 0x9b}};
static const GUID k_status = {0x82397587, 0x7cd5, 0x453b, {0xa0, 0x2e, 0x31, 0x37, 0x9b, 0xd6, 0x46, 0x56}};
static int bad;
/* A pad with its touchpad pressed. */
__declspec(dllexport) unsigned char SDL_GetGamepadButton(void *pad, int button) { (void)pad; return button == 20; }
static void must(HRESULT hr, const char *what) { if (FAILED(hr)) { printf("%s: 0x%08lX\n", what, hr); ExitProcess(1); } }
static void plain(const wchar_t *path, uint64_t at, void *to, DWORD n) {
    HANDLE h = CreateFileW(path, GENERIC_READ, 7, NULL, OPEN_EXISTING, 0, NULL);
    LARGE_INTEGER o = {.QuadPart = (LONGLONG)at};
    DWORD got = 0;
    SetFilePointerEx(h, o, NULL, FILE_BEGIN);
    if (!ReadFile(h, to, n, &got, NULL) || got != n) printf("plain read of %ls at %llu: %lu of %lu\n", path, (unsigned long long)at, got, n), bad = 1;
    CloseHandle(h);
}
int wmain(int c, wchar_t **v) {
    if (c < 4) return 2;
    uint64_t split = _wcstoui64(v[3], NULL, 10);
    if (!LoadLibraryW(L"mods\\00-squeegta.dll")) return printf("the add-on did not load: %lu\n", GetLastError()), 1;
    if (c > 4 && !LoadLibraryW(L"mods\\opensix_lite.dll")) return printf("opensix_lite did not load: %lu\n", GetLastError()), 1;
    if (c > 4) Sleep(5000);
    {
        int (*press)(void *, int) = (void *)GetProcAddress(GetModuleHandleW(NULL), "SDL_GetGamepadButton");
        printf("View %d (1), Options %d (0)\n", press(NULL, 4) & 255, press(NULL, 6) & 255);
        bad |= (press(NULL, 4) & 255) != 1 || (press(NULL, 6) & 255) != 0;
    }
    void *factory, *file, *queue, *status;
    must(DStorageGetFactory(&k_factory, &factory), "factory");
    void **f = ((Com *)factory)->vt;
    must(((HRESULT(WINAPI *)(void *, const wchar_t *, const GUID *, void **))f[4])(factory, v[1], &k_file, &file), "open");
    Desc d = {0, 128, 0, "test", NULL};
    must(((HRESULT(WINAPI *)(void *, const Desc *, const GUID *, void **))f[3])(factory, &d, &k_queue, &queue), "queue");
    must(((HRESULT(WINAPI *)(void *, uint32_t, const char *, const GUID *, void **))f[5])(factory, 1, NULL, &k_status, &status), "status");
    void **q = ((Com *)queue)->vt, **s = ((Com *)status)->vt;
    static uint8_t got[1 << 20], want[1 << 20];
    struct { const char *what; int64_t at; uint32_t n; } t[] = {{"stock", -5000000, 65536}, {"cars", 0, 65536}, {"cars, further", 1234567, 1 << 20}, {"over the seam", -4096, 65536}, {"stock, up to the seam", -4096, 4096}};
    for (int i = 0; i < 5; i++) {
        memset(got, 0xCC, sizeof got);
        uint32_t n = t[i].n, before = t[i].at < 0 ? (uint32_t)(-t[i].at < n ? -t[i].at : n) : 0;
        if (before) plain(v[1], split + t[i].at, want, before);
        if (n > before) plain(v[2], t[i].at < 0 ? 0 : t[i].at, want + before, n - before);
        Request r = {.file = file, .offset = split + t[i].at, .size = n, .to = got, .to_size = n, .whole = i & 1 ? n : 0};
        ((void(WINAPI *)(void *, const Request *))q[3])(queue, &r);
        ((void(WINAPI *)(void *, void *, uint32_t))q[4])(queue, status, 0);
        ((void(WINAPI *)(void *))q[6])(queue);
        for (int w = 0; w < 5000 && !((BOOLEAN(WINAPI *)(void *, uint32_t))s[3])(status, 0); w++) Sleep(1);
        HRESULT hr = ((HRESULT(WINAPI *)(void *, uint32_t))s[4])(status, 0);
        int ok = hr == S_OK && !memcmp(got, want, n);
        printf("%-22s %s (0x%08lX)\n", t[i].what, ok ? "right" : "WRONG", hr);
        bad |= !ok;
    }
    puts(bad ? "FAILED" : "all right");
    fflush(stdout);
    ExitProcess(bad);
}
