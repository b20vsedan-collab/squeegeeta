/* squeegta-cnf: what SqueeGTA's replacement cars and a PlayStation pad need in CNF 2.0. A mod for cnf-loader's `mods` folder.
 *
 * Cars. OpenSix Lite makes the game believe that levels.rpf and packs.rpf go on past their end, and answers ordinary reads there from
 * mods\*.o6tail. CNF has the game's big reads done by Microsoft's DirectStorage, which OpenSix Lite does not answer. Here each such
 * request is pointed at the .o6tail file itself before DirectStorage gets it. No file of the game or of CNF is changed.
 * CNF has a cars folder of its own (<cnf>\cars, laid out by CnfMods.ps1): OpenSix Lite is told of it, so SqueeGTA's stays apart.
 *
 * Touchpad. CNF asks SDL for a pad's buttons and leaves the touchpad's click out. It counts as the View button here (off: touchpad = 0
 * in squeegta-cnf.ini).
 *
 * The place to catch DirectStorage's requests and its structures were learned from carswap.c of robin00795/gta6-real-car-logos; this is
 * written anew. GPL-3.0-or-later. */
#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <windows.h>

static FILE *g_log;
static CRITICAL_SECTION g_lock;
static void say(const char *fmt, ...) {
    if (!g_log) return;
    SYSTEMTIME t;
    GetLocalTime(&t);
    EnterCriticalSection(&g_lock);
    fprintf(g_log, "%02d:%02d:%02d ", t.wHour, t.wMinute, t.wSecond);
    va_list a;
    va_start(a, fmt);
    vfprintf(g_log, fmt, a);
    va_end(a);
    fputc('\n', g_log);
    fflush(g_log);
    LeaveCriticalSection(&g_lock);
}

/* Puts `with` into `module`'s import table in place of `name`; what was there, NULL if it is not imported. */
static void *replace_import(HMODULE module, const char *library, const char *name, void *with) {
    uint8_t *b = (uint8_t *)module;
    IMAGE_NT_HEADERS *nt = (IMAGE_NT_HEADERS *)(b + ((IMAGE_DOS_HEADER *)b)->e_lfanew);
    DWORD rva = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress;
    for (IMAGE_IMPORT_DESCRIPTOR *d = (IMAGE_IMPORT_DESCRIPTOR *)(b + rva); rva && d->Name; d++) {
        if (_stricmp((char *)b + d->Name, library) || !d->OriginalFirstThunk) continue;
        IMAGE_THUNK_DATA *n = (IMAGE_THUNK_DATA *)(b + d->OriginalFirstThunk), *s = (IMAGE_THUNK_DATA *)(b + d->FirstThunk);
        for (; n->u1.AddressOfData; n++, s++) {
            if (IMAGE_SNAP_BY_ORDINAL(n->u1.Ordinal) || strcmp((char *)((IMAGE_IMPORT_BY_NAME *)(b + n->u1.AddressOfData))->Name, name)) continue;
            DWORD old;
            if (!VirtualProtect(&s->u1.Function, 8, PAGE_READWRITE, &old)) return NULL;
            void *was = InterlockedExchangePointer((void **)&s->u1.Function, with);
            VirtualProtect(&s->u1.Function, 8, old, &old);
            return was;
        }
    }
    return NULL;
}

/* ---- the cars ---- */

typedef struct {
    const wchar_t *name;
    wchar_t tail_path[MAX_PATH + 40];
    uint64_t split, tail_size; /* where the tail begins in the archive, and its length */
    DWORD volume, high, low;   /* the archive, whatever name it was opened by */
    void *tail;                /* the .o6tail, opened by DirectStorage */
    volatile LONG given;
} Archive;
static Archive g_archives[2] = {{.name = L"levels"}, {.name = L"packs"}};
static volatile LONG g_odd, g_followed;

typedef struct { void **vt; } Com;
#define SLOT(o, i, type) ((type)((Com *)(o))->vt[i])
typedef HRESULT(WINAPI *QueryFn)(void *, const GUID *, void **);
typedef ULONG(WINAPI *ReleaseFn)(void *);
typedef HRESULT(WINAPI *FactoryFn)(const GUID *, void **);
typedef HRESULT(WINAPI *CreateQueueFn)(void *, const void *, const GUID *, void **);
typedef HRESULT(WINAPI *OpenFileFn)(void *, const wchar_t *, const GUID *, void **);
typedef HRESULT(WINAPI *FileInfoFn)(void *, BY_HANDLE_FILE_INFORMATION *);
typedef struct { /* DSTORAGE_REQUEST, dstorage.h */
    uint8_t compression, zero[7];
    uint64_t types; /* bit 0: the source (0: a file); bits 1-7: the destination (0: memory) */
    void *file;
    uint64_t offset;
    uint32_t size, pad;
    uint8_t *to; /* when the destination is memory */
    uint32_t to_size, pad2;
    uint8_t rest[24];
    uint32_t whole, pad3; /* the size once unpacked */
    uint64_t tag;
    const char *name;
} Request;
_Static_assert(sizeof(Request) == 104 && offsetof(Request, to) == 40 && offsetof(Request, whole) == 80, "DSTORAGE_REQUEST");
typedef void(WINAPI *EnqueueFn)(void *, const Request *);

static const GUID k_factory = {0x6924ea0c, 0xc3cd, 0x4826, {0xb1, 0x0a, 0xf6, 0x4f, 0x4e, 0xd9, 0x27, 0xc1}};
static const GUID k_file = {0x5de95e7b, 0x955a, 0x4868, {0xa7, 0x3c, 0x24, 0x3b, 0x29, 0xf4, 0xb8, 0xda}};
static const GUID k_queues[4] = {{0xcfdbd83f, 0x9e06, 0x4fda, {0x8e, 0xa5, 0x69, 0x04, 0x21, 0x37, 0xf4, 0x9b}},
                                 {0xdd2f482c, 0x5eff, 0x41e8, {0x9c, 0x9e, 0xd2, 0x37, 0x4b, 0x27, 0x81, 0x28}},
                                 {0xb1c9d643, 0x3a49, 0x44a2, {0xb4, 0x6f, 0x65, 0x36, 0x49, 0x47, 0x0d, 0x18}},
                                 {0xdeb54c52, 0xeca8, 0x46b3, {0x82, 0xa7, 0x03, 0x1b, 0x72, 0x26, 0x26, 0x53}}};
static FactoryFn g_factory;
static CreateQueueFn g_create_queue;
static struct { void **vt; EnqueueFn real; } g_classes[4];
static volatile LONG g_class_count;

/* Which archive a DirectStorage file is. Asked for every request past the smaller split: an object's address may be used again. */
static Archive *archive_of(void *file) {
    BY_HANDLE_FILE_INFORMATION i;
    if (FAILED(SLOT(file, 4, FileInfoFn)(file, &i))) return NULL;
    for (int n = 0; n < 2; n++) {
        Archive *a = &g_archives[n];
        if (a->tail && a->volume == i.dwVolumeSerialNumber && a->high == i.nFileIndexHigh && a->low == i.nFileIndexLow) return a;
    }
    return NULL;
}

/* 1: the request went on, from the .o6tail. 0: it is none of ours. */
static int redirect(void *queue, const Request *q, EnqueueFn real) {
    uint64_t end = q->offset + q->size;
    if (q->types & 1 || !q->file || !q->size || !((g_archives[0].tail && end > g_archives[0].split) || (g_archives[1].tail && end > g_archives[1].split))) return 0;
    Archive *a = archive_of(q->file);
    if (!a || end <= a->split) return 0;
    Request p = *q;
    p.file = a->tail;
    if (end - a->split > a->tail_size) {
        if (InterlockedIncrement(&g_odd) <= 20) say("%ls: a request past the end of the cars' data (%u bytes at %llu)", a->name, q->size, (unsigned long long)q->offset);
        return 0;
    }
    if (q->offset >= a->split) {
        p.offset = q->offset - a->split;
        real(queue, &p);
    } else { /* begins in the archive, ends in the .o6tail: in two, which only plain bytes to memory can be */
        uint32_t before = (uint32_t)(a->split - q->offset);
        if (q->compression || q->types >> 1 & 0x7F || q->to_size != q->size || (q->whole && q->whole != q->size)) {
            if (InterlockedIncrement(&g_odd) <= 20) say("%ls: a packed request over the seam was left alone (%u bytes at %llu)", a->name, q->size, (unsigned long long)q->offset);
            return 0;
        }
        Request f = *q;
        f.size = f.to_size = before;
        if (q->whole) f.whole = before;
        real(queue, &f);
        p.offset = 0;
        p.to = q->to + before;
        p.size = p.to_size = q->size - before;
        if (q->whole) p.whole = p.size;
        real(queue, &p);
    }
    LONG n = InterlockedIncrement(&a->given);
    if (n <= 3 || n == 100 || n % 1000 == 0) say("%ls: %ld requests answered from the cars' data (this one %u bytes, kind %u)", a->name, n, q->size, q->compression);
    return 1;
}
static void WINAPI enqueue_hook(void *queue, const Request *q) {
    EnqueueFn real = g_classes[0].real;
    for (LONG i = 0; i < g_class_count; i++)
        if (g_classes[i].vt == ((Com *)queue)->vt) real = g_classes[i].real;
    DWORD error = GetLastError();
    int done = q && redirect(queue, q, real);
    SetLastError(error);
    if (!done) real(queue, q);
}

static void *replace_slot(void **slot, void *with) {
    DWORD old;
    if (!VirtualProtect(slot, sizeof *slot, PAGE_READWRITE, &old)) return NULL;
    void *was = InterlockedExchangePointer(slot, with);
    VirtualProtect(slot, sizeof *slot, old, &old);
    return was;
}
/* From a queue to its class. None of our own is made: CNF sets DirectStorage's buffer size, which has to come before the first queue. */
static void follow_queue(void *queue) {
    EnterCriticalSection(&g_lock);
    for (int i = 0; i < 4; i++) {
        void *q = NULL;
        if (FAILED(SLOT(queue, 0, QueryFn)(queue, &k_queues[i], &q)) || !q) continue;
        void **vt = ((Com *)q)->vt;
        int known = 0;
        for (LONG k = 0; k < g_class_count; k++) known |= g_classes[k].vt == vt;
        if (!known && g_class_count < 4) {
            g_classes[g_class_count].vt = vt;
            g_classes[g_class_count].real = (EnqueueFn)vt[3];
            InterlockedIncrement(&g_class_count);
            if (!replace_slot(&vt[3], (void *)enqueue_hook)) say("DirectStorage: a queue cannot be followed");
            else say("DirectStorage: followed");
        }
        SLOT(q, 2, ReleaseFn)(q);
    }
    LeaveCriticalSection(&g_lock);
}
static HRESULT WINAPI create_queue_hook(void *factory, const void *desc, const GUID *iid, void **out) {
    HRESULT hr = g_create_queue(factory, desc, iid, out);
    if (SUCCEEDED(hr) && out && *out) follow_queue(*out);
    return hr;
}
static HRESULT WINAPI factory_hook(const GUID *iid, void **out) {
    HRESULT hr = g_factory(iid, out);
    void *factory = NULL;
    if (FAILED(hr) || !out || !*out || InterlockedExchange(&g_followed, 1)) return hr;
    if (FAILED(SLOT(*out, 0, QueryFn)(*out, &k_factory, &factory))) {
        say("DirectStorage: not the one this was made for; no cars");
        return hr;
    }
    for (int i = 0; i < 2; i++) {
        Archive *a = &g_archives[i];
        if (!a->split) continue;
        HRESULT opened = SLOT(factory, 4, OpenFileFn)(factory, a->tail_path, &k_file, &a->tail);
        if (FAILED(opened)) a->tail = NULL;
        say(a->tail ? "%ls: the cars' data is open" : "%ls: the cars' data cannot be opened (0x%08lX)", a->name, opened);
    }
    void **vt = ((Com *)factory)->vt;
    g_create_queue = (CreateQueueFn)vt[3];
    if (!replace_slot(&vt[3], (void *)create_queue_hook)) say("DirectStorage: cannot be followed; no cars");
    SLOT(factory, 2, ReleaseFn)(factory);
    return hr;
}

/* `cars` has levels.rpf and packs.rpf (the game's own, under a second name) and mods\*.o6meta, which say where a tail begins. */
static int find_archives(const wchar_t *cars) {
    int found = 0;
    for (int i = 0; i < 2; i++) {
        Archive *a = &g_archives[i];
        wchar_t path[MAX_PATH + 40];
        uint8_t meta[168];
        DWORD got = 0;
        BY_HANDLE_FILE_INFORMATION info;
        swprintf(path, MAX_PATH + 40, L"%ls\\mods\\%ls.o6meta", cars, a->name);
        HANDLE h = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL);
        if (h == INVALID_HANDLE_VALUE) continue;
        int ok = ReadFile(h, meta, sizeof meta, &got, NULL) && got == sizeof meta && !memcmp(meta, "O6LITE1", 8);
        CloseHandle(h);
        swprintf(path, MAX_PATH + 40, L"%ls\\%ls.rpf", cars, a->name);
        h = ok ? CreateFileW(path, FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, 0, NULL) : INVALID_HANDLE_VALUE;
        ok = h != INVALID_HANDLE_VALUE && GetFileInformationByHandle(h, &info);
        if (h != INVALID_HANDLE_VALUE) CloseHandle(h);
        if (!ok) {
            say("%ls: the cars folder is not complete", a->name);
            continue;
        }
        a->volume = info.dwVolumeSerialNumber, a->high = info.nFileIndexHigh, a->low = info.nFileIndexLow;
        memcpy(&a->split, meta + 24, 8);
        memcpy(&a->tail_size, meta + 32, 8);
        swprintf(a->tail_path, MAX_PATH + 40, L"%ls\\mods\\%ls.o6tail", cars, a->name);
        found++;
    }
    return found;
}

/* ---- the touchpad ---- */

enum { BACK = 4, TOUCHPAD = 20 }; /* SDL_GamepadButton */
typedef unsigned char (*ButtonFn)(void *, int);
typedef FARPROC(WINAPI *AddressFn)(HMODULE, const char *);
static ButtonFn g_button;
static AddressFn g_address;
static unsigned char button_hook(void *pad, int button) {
    unsigned char down = g_button(pad, button);
    return down || button != BACK ? down : g_button(pad, TOUCHPAD);
}
static FARPROC WINAPI address_hook(HMODULE module, const char *name) {
    FARPROC f = g_address(module, name);
    if (f && (uintptr_t)name > 0xFFFF && !strcmp(name, "SDL_GetGamepadButton")) {
        DWORD error = GetLastError();
        if (!g_button) say("the touchpad's click is the View button");
        g_button = (ButtonFn)f;
        SetLastError(error);
        return (FARPROC)button_hook;
    }
    return f;
}

BOOL WINAPI DllMain(HINSTANCE self, DWORD reason, void *reserved) {
    (void)reserved;
    if (reason != DLL_PROCESS_ATTACH) return TRUE;
    DisableThreadLibraryCalls(self);
    InitializeCriticalSection(&g_lock);
    wchar_t mods[MAX_PATH], path[MAX_PATH + 40];
    DWORD n = GetModuleFileNameW(self, mods, MAX_PATH);
    if (!n || n >= MAX_PATH) return TRUE;
    wchar_t *cut = wcsrchr(mods, L'\\');
    if (!cut) return TRUE;
    *cut = 0; /* <cnf>\bin\mods */
    swprintf(path, MAX_PATH + 40, L"%ls\\..\\squeegta-cnf.log", mods);
    g_log = _wfopen(path, L"w");
    say("squeegta-cnf 1.0");
    HMODULE program = GetModuleHandleW(NULL);

    swprintf(path, MAX_PATH + 40, L"%ls\\squeegta-cnf.ini", mods);
    if (GetPrivateProfileIntW(L"squeegta", L"touchpad", 1, path)) {
        g_address = (AddressFn)(void *)GetProcAddress; /* (may be asked before the next line is done) */
        void *was = replace_import(program, "KERNEL32.dll", "GetProcAddress", (void *)address_hook);
        if (was) g_address = (AddressFn)was;
        else say("the touchpad: this CNF gets its functions another way");
    }

    swprintf(path, MAX_PATH + 40, L"%ls\\opensix_lite.dll", mods);
    if (GetFileAttributesW(path) == INVALID_FILE_ATTRIBUTES) {
        say("cars: off");
        return TRUE;
    }
    wchar_t cars[MAX_PATH];
    swprintf(path, MAX_PATH + 40, L"%ls\\..\\..\\cars", mods);
    if (!GetFullPathNameW(path, MAX_PATH, cars, NULL)) return TRUE;
    /* OpenSix Lite, which is loaded after this, looks here and nowhere else. (Set also when a file is missing: not SqueeGTA's cars.) */
    SetEnvironmentVariableW(L"OPENSIX_GAME_DIR", cars);
    if (!find_archives(cars)) {
        say("cars: nothing in %ls", cars);
        return TRUE;
    }
    g_factory = (FactoryFn)replace_import(program, "DSTORAGE.dll", "DStorageGetFactory", (void *)factory_hook);
    say(g_factory ? "cars: waiting for DirectStorage" : "cars: this CNF does not use DirectStorage as expected");
    return TRUE;
}
