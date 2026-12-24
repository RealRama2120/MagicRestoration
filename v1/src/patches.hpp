// patches.hpp - DLL-local helpers for mtgfix.dll (MTG Restoration v1).
//
// Deliberately self-contained (small duplication of common.hpp logging is
// accepted per task): the fix DLL must not depend on iostream/exceptions and
// must do only minimal work under the loader lock. Everything here is plain
// Win32 + C, header-only, included by exactly one TU (fixdll.cpp).
//
// The pure L6 site finder (mtgfix_find_l6_immediate) has no Win32 dependency
// so tests can exercise it on synthetic bytes by defining MTGFIX_PURE_ONLY.
#pragma once

#include <stddef.h>
#include <stdint.h>
#include <string.h>

// ---------------------------------------------------------------- pure logic
// L6 self-verifying site finder (RECIPE.md section 3).
//   callBytes points at the call instruction; window points at call-16.
//   Require FF 15 at the call, and a UNIQUE `68 00 00 00 08`
//   (push 0x08000000) wholly inside [call-16, call).
// Returns offset (relative to the call, negative) of the imm32 low byte,
// i.e. opcode+1, or 0 on any mismatch / ambiguity. Never guesses.
// (October exact layout: opcode at call-11, imm32 at call-10 - verified in
//  research/github-extra/tools/l6_pattern_mapping.cpp:19, where protectRva
//  == callRva-10 and the 0x68 is read at protectRva-1. The scan does not
//  rely on that; it just confirms it.)
static inline int mtgfix_find_l6_immediate(const unsigned char* window16,
                                           const unsigned char* callBytes) {
    if (!window16 || !callBytes) return 0;
    if (callBytes[0] != 0xFF || callBytes[1] != 0x15) return 0;
    int found = -1;
    for (int i = 0; i + 5 <= 16; ++i) {
        const unsigned char* p = window16 + i;
        if (p[0] == 0x68 && p[1] == 0x00 && p[2] == 0x00 && p[3] == 0x00 &&
            p[4] == 0x08) {
            if (found >= 0) return 0; // ambiguous: refuse
            found = i;
        }
    }
    if (found < 0) return 0;
    return (found - 16) + 1; // imm32 low byte, relative to call
}

// Card-art workspace model (RECIPE.md section 4): stride = round_up(3*W,4),
// workspace = stride * max(H, source_H). 64-bit so insane geometry cannot
// wrap into looking small. Returns 0 for non-positive geometry.
static inline uint64_t mtgfix_cardart_bytes(long w, long h, long srcH) {
    if (w <= 0 || h <= 0) return 0;
    uint64_t stride = ((uint64_t)w * 3u + 3u) & ~3ull;
    uint64_t rows = (uint64_t)(srcH > h ? srcH : h);
    return stride * rows;
}

// Duel-shell geometry (fix-loop 1, 2026-12-11 forensics anomaly 2A).
// magic.exe never switches the display and never asks HORZRES on its shell
// screen: it sizes one big popup from GetSystemMetrics and StretchBlts its
// 800x600 art into whatever it got. On a 16:9 desktop that is the full
// 1.333x horizontal stretch (elliptical mana orbs) with the taskbar covering
// the bottom strip. The coherent lever is therefore the size it is TOLD,
// before any window exists - clamping the window rect afterwards would leave
// every cached layout number in the game describing a screen it no longer
// has. This computes the largest 4:3 rectangle that fits the logical WORK
// AREA (so the taskbar covers nothing), and where it sits.
//
// Why largest-fitting rather than a fixed 1024x768 or 800x600: both
// dimensions stay <= the real desktop the game already ran on in October
// and on 2026-12-11, so no buffer or blit sees a bigger number than the
// proven configuration on the same rig; the width stays well above 1024 on
// every realistic target rig, so any width branch the game has takes the same
// arm it took when it filled the desktop; and the player gets the biggest
// correct-shaped picture instead of a postcard. Floor division keeps the
// rect inside the work area by construction (aspect error under a pixel).
//
// Floor of 800x600, the design size: a logical work area too small for that
// (1080p at 175%+, say) gets 800x600 pinned to the work-area origin rather
// than a sub-design size no 1997 layout was ever tested at. The price is a
// few pixels under the taskbar again, which beats controls at 800-wide
// coordinates living in a 785-wide window. clampedMin says it happened so
// the log can too.
typedef struct {
    int x, y, w, h;   // the spoofed screen: size told to the game + placement
    int clampedMin;   // 1 = work area was smaller than the 800x600 design
} MtgDuelRect;

static inline MtgDuelRect mtgfix_duel_rect(int workX, int workY, int workW,
                                           int workH, int center) {
    MtgDuelRect r; r.x = workX; r.y = workY; r.w = 0; r.h = 0; r.clampedMin = 0;
    if (workW <= 0 || workH <= 0) return r;
    int w = workW, h = workW * 3 / 4;
    if (h > workH) { h = workH; w = workH * 4 / 3; }
    if (w < 800 || h < 600) {
        r.w = 800; r.h = 600; r.clampedMin = 1;
        return r;   // origin-pinned: top/left controls stay visible
    }
    r.w = w; r.h = h;
    if (center) {
        r.x = workX + (workW - w) / 2;
        r.y = workY + (workH - h) / 2;
    }
    return r;
}

#ifndef MTGFIX_PURE_ONLY

#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <windows.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>

// ------------------------------------------------------------------- logging
// One append-only file per process: <MTGFIX_LOG_DIR>\mtgfix-<exe>-<pid>.log
// (fallback %TEMP%\mtg-restoration-logs, then next to the DLL). Opened once;
// each line is a single WriteFile under a critical section, so hook threads
// and the loader-lock path cannot interleave. No LoadLibrary, no CRT file
// streams - safe enough for minimal DllMain logging.
static HANDLE g_logFile = INVALID_HANDLE_VALUE;
static CRITICAL_SECTION g_logCs;
static volatile LONG g_logReady = 0;
static char g_hostExe[64] = "unknown"; // basename, lower-cased, no extension use in log name
static char g_hostExeFile[128] = "";   // basename with extension
static char g_logPath[MAX_PATH] = "";

static void mtgfix_lower(char* s) {
    for (; *s; ++s) if (*s >= 'A' && *s <= 'Z') *s = (char)(*s - 'A' + 'a');
}
static const char* mtgfix_basename(const char* p) {
    const char* b = p;
    for (const char* s = p; *s; ++s) if (*s == '\\' || *s == '/') b = s + 1;
    return b;
}
static int mtgfix_ieq(const char* a, const char* b) { return _stricmp(a, b) == 0; }

static void mtgfix_log_init(HMODULE self) {
    InitializeCriticalSection(&g_logCs);
    char exe[MAX_PATH] = "";
    GetModuleFileNameA(NULL, exe, MAX_PATH);
    lstrcpynA(g_hostExeFile, mtgfix_basename(exe), (int)sizeof(g_hostExeFile));
    lstrcpynA(g_hostExe, g_hostExeFile, (int)sizeof(g_hostExe));
    char* dot = strrchr(g_hostExe, '.');
    if (dot) *dot = 0;
    mtgfix_lower(g_hostExe);

    char dir[MAX_PATH] = "";
    if (!GetEnvironmentVariableA("MTGFIX_LOG_DIR", dir, MAX_PATH) || !dir[0]) {
        char tmp[MAX_PATH] = "";
        if (GetTempPathA(MAX_PATH, tmp) && tmp[0]) {
            _snprintf(dir, MAX_PATH, "%smtg-restoration-logs", tmp);
        } else {
            GetModuleFileNameA(self, dir, MAX_PATH);
            char* s = strrchr(dir, '\\');
            if (s) *s = 0;
        }
    }
    CreateDirectoryA(dir, NULL); // fine if it already exists
    _snprintf(g_logPath, MAX_PATH, "%s\\mtgfix-%s-%lu.log", dir, g_hostExe,
              (unsigned long)GetCurrentProcessId());
    g_logFile = CreateFileA(g_logPath, FILE_APPEND_DATA,
                            FILE_SHARE_READ | FILE_SHARE_WRITE, NULL,
                            OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    InterlockedExchange(&g_logReady, 1);
}

static void mtgfix_log(const char* fmt, ...) {
    if (!g_logReady || g_logFile == INVALID_HANDLE_VALUE) return;
    char msg[1024];
    va_list ap; va_start(ap, fmt);
    _vsnprintf(msg, sizeof(msg) - 1, fmt, ap);
    va_end(ap);
    msg[sizeof(msg) - 1] = 0;
    SYSTEMTIME st; GetLocalTime(&st);
    char line[1200];
    int n = _snprintf(line, sizeof(line),
        "%04d-%02d-%02d %02d:%02d:%02d.%03d [%s pid=%lu tid=%lu] %s\r\n",
        st.wYear, st.wMonth, st.wDay, st.wHour, st.wMinute, st.wSecond,
        st.wMilliseconds, g_hostExe, (unsigned long)GetCurrentProcessId(),
        (unsigned long)GetCurrentThreadId(), msg);
    line[sizeof(line) - 1] = 0; // legacy _snprintf may not terminate on truncation
    if (n < 0 || n >= (int)sizeof(line)) n = (int)strlen(line);
    EnterCriticalSection(&g_logCs);
    DWORD wrote = 0;
    WriteFile(g_logFile, line, (DWORD)n, &wrote, NULL);
    LeaveCriticalSection(&g_logCs);
}
#define LOGF(...) mtgfix_log(__VA_ARGS__)

// Log at most `cap` times per call site counter (hot hooks).
#define LOGF_CAPPED(counter, cap, ...)                                     \
    do { LONG _n = InterlockedIncrement(&(counter));                      \
         if (_n <= (cap)) mtgfix_log(__VA_ARGS__);                         \
         else if (_n == (cap) + 1) mtgfix_log("(further identical log lines suppressed)"); \
    } while (0)

// --------------------------------------------------------------- config read
// Env wins (launcher sets it), then mtg-restoration.ini next to the DLL.
static char g_iniPath[MAX_PATH] = "";
static void mtgfix_config_init(HMODULE self) {
    if (GetEnvironmentVariableA("MTGFIX_INI", g_iniPath, MAX_PATH) && g_iniPath[0]) return;
    GetModuleFileNameA(self, g_iniPath, MAX_PATH);
    char* s = strrchr(g_iniPath, '\\');
    if (s) lstrcpynA(s + 1, "mtg-restoration.ini", MAX_PATH - (int)(s + 1 - g_iniPath));
}
static void mtgfix_cfg(const char* env, const char* section, const char* key,
                       const char* dflt, char* out, int outSize) {
    int got = (env && GetEnvironmentVariableA(env, out, (DWORD)outSize) && out[0]) ||
              (g_iniPath[0] && GetPrivateProfileStringA(section, key, "", out,
                                                        (DWORD)outSize, g_iniPath) && out[0]);
    if (!got) { lstrcpynA(out, dflt, outSize); return; }
    // GetPrivateProfileString keeps trailing comments, and the shipped ini's
    // commented examples carry them ("; dpi=auto ; auto, permonitor..."):
    // uncommenting one verbatim used to yield dpi="auto ; auto, p", which is
    // neither "auto" nor "unaware" and forced PMv2 on every host. Cut a
    // whitespace-introduced ; or # comment, trim, drop one pair of quotes.
    // (None of our values - modes, flags, cardart - contain " ;" legitimately.)
    for (char* q = out + 1; *q; ++q)
        if ((*q == ';' || *q == '#') && (q[-1] == ' ' || q[-1] == '\t')) { q[-1] = 0; break; }
    char* b = out; while (*b == ' ' || *b == '\t') ++b;
    char* e = b + strlen(b); while (e > b && (e[-1] == ' ' || e[-1] == '\t' || e[-1] == '\r')) *--e = 0;
    if (e - b >= 2 && b[0] == '"' && e[-1] == '"') { ++b; *--e = 0; }
    if (b != out) memmove(out, b, strlen(b) + 1);
    if (!out[0]) lstrcpynA(out, dflt, outSize);
}

// -------------------------------------------------------------- byte patching
// Verify-then-write with protection restore + icache flush. `expect` may be
// NULL (caller already verified a longer canary). Returns 1 on success.
static int mtgfix_patch_bytes(void* addr, const unsigned char* expect,
                              const unsigned char* bytes, size_t len,
                              const char* what) {
    unsigned char* p = (unsigned char*)addr;
    if (expect && memcmp(p, expect, len) != 0) {
        LOGF("ERROR patch %s REFUSED at %p: bytes %02x %02x %02x %02x, expected %02x %02x %02x %02x",
             what, addr, p[0], p[1], p[2], len > 3 ? p[3] : 0,
             expect[0], expect[1], expect[2], len > 3 ? expect[3] : 0);
        return 0;
    }
    DWORD oldProt = 0;
    if (!VirtualProtect(p, len, PAGE_EXECUTE_READWRITE, &oldProt)) {
        LOGF("ERROR patch %s: VirtualProtect failed at %p (err %lu)", what, addr,
             (unsigned long)GetLastError());
        return 0;
    }
    memcpy(p, bytes, len);
    DWORD tmp = 0;
    VirtualProtect(p, len, oldProt, &tmp);
    FlushInstructionCache(GetCurrentProcess(), p, len);
    int ok = memcmp(p, bytes, len) == 0;
    LOGF("%s patch %s at %p (%u bytes, page was 0x%lx)", ok ? "OK" : "ERROR readback",
         what, addr, (unsigned)len, (unsigned long)oldProt);
    return ok;
}

// ---------------------------------------------------------------- PE helpers
static IMAGE_NT_HEADERS* mtgfix_nt(HMODULE m) {
    if (!m) return NULL;
    unsigned char* b = (unsigned char*)m;
    if (((IMAGE_DOS_HEADER*)b)->e_magic != IMAGE_DOS_SIGNATURE) return NULL;
    IMAGE_NT_HEADERS* nt = (IMAGE_NT_HEADERS*)(b + ((IMAGE_DOS_HEADER*)b)->e_lfanew);
    return nt->Signature == IMAGE_NT_SIGNATURE ? nt : NULL;
}
static DWORD mtgfix_image_size(HMODULE m) {
    IMAGE_NT_HEADERS* nt = mtgfix_nt(m);
    return nt ? nt->OptionalHeader.SizeOfImage : 0;
}
// On-disk size of a loaded module (cheap identity canary; the launcher does
// the real SHA-256 gate per SPEC - hashing under the loader lock is not on).
static DWORD mtgfix_module_file_size(HMODULE m) {
    char path[MAX_PATH];
    if (!GetModuleFileNameA(m, path, MAX_PATH)) return 0;
    WIN32_FILE_ATTRIBUTE_DATA d;
    if (!GetFileAttributesExA(path, GetFileExInfoStandard, &d)) return 0;
    return d.nFileSizeHigh ? 0xFFFFFFFFu : d.nFileSizeLow;
}

// --------------------------------------------------------------- IAT hooking
// Replace one named import slot in one module. Returns the original pointer
// (or NULL if the module does not import it / it is already ours).
// Name match is exact and case-sensitive, as the loader binds it; the DLL
// name is not checked (KERNEL32 vs KernelBase forwarders vary, and these
// 1997 names are unambiguous).
static int mtgfix_write_iat_slot(void** slot, void* hook, void** origOut,
                                 const char* modName, const char* func,
                                 const char* from) {
    void* orig = *slot;
    // Publish the original BEFORE the slot points at us: on the poller path
    // the game is running, and a call landing between the two writes would
    // otherwise jump through a still-NULL o_* pointer.
    if (origOut && !*origOut) *origOut = orig;
    MEMORY_BASIC_INFORMATION mbi;
    DWORD want = PAGE_READWRITE;
    if (VirtualQuery(slot, &mbi, sizeof(mbi)) &&
        (mbi.Protect & (PAGE_EXECUTE | PAGE_EXECUTE_READ | PAGE_EXECUTE_READWRITE |
                        PAGE_EXECUTE_WRITECOPY)))
        want = PAGE_EXECUTE_READWRITE; // never strip X from a page another
                                       // thread may be executing (1997 IATs
                                       // can share a section with code)
    DWORD oldProt = 0;
    if (!VirtualProtect(slot, sizeof(void*), want, &oldProt)) {
        LOGF("ERROR IAT hook %s!%s: VirtualProtect failed (err %lu)",
             modName, func, (unsigned long)GetLastError());
        return 0;
    }
    *slot = hook;
    DWORD tmp = 0;
    VirtualProtect(slot, sizeof(void*), oldProt, &tmp);
    LOGF("OK IAT hook %s!%s (%s) slot %p orig %p", modName, func, from, (void*)slot, orig);
    return 1;
}

static void* mtgfix_iat_hook(HMODULE m, const char* modName, const char* func,
                             void* hook, const char* provider = NULL,
                             void** origOut = NULL) {
    IMAGE_NT_HEADERS* nt = mtgfix_nt(m);
    if (!nt) return NULL;
    unsigned char* base = (unsigned char*)m;
    DWORD soi = nt->OptionalHeader.SizeOfImage;
    IMAGE_DATA_DIRECTORY dir = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];
    if (!dir.VirtualAddress) return NULL;
    // NOTE: dir may point past SizeOfImage - for the EXE it is OUR prepended
    // payload (inject.hpp), whose descriptors are verbatim copies plus our
    // own ordinal-only one. So the directory itself is not bounds-checked,
    // but every thunk/name RVA we dereference must lie inside the image;
    // that skips our payload descriptor and any garbage in one rule.
    IMAGE_IMPORT_DESCRIPTOR* imp = (IMAGE_IMPORT_DESCRIPTOR*)(base + dir.VirtualAddress);
    for (int d = 0; d < 256 && imp->Name; ++d, ++imp) {
        if (!imp->FirstThunk || imp->FirstThunk >= soi) continue;
        IMAGE_THUNK_DATA* slots = (IMAGE_THUNK_DATA*)(base + imp->FirstThunk);
        const char* dllName = imp->Name < soi ? (const char*)(base + imp->Name) : "(payload)";
        if (!imp->OriginalFirstThunk) {
            // Single-thunk-array image (some mid-90s linkers): after binding
            // FirstThunk holds ADDRESSES, not name RVAs. The old fallback of
            // reading names through it dereferenced base+0x75xxxxxx and
            // would AV in DllMain. Match by bound address instead -
            // GetProcAddress resolves kernel32->KernelBase forwarders to
            // exactly what the loader bound. Only reached for such images.
            if (!provider || !mtgfix_ieq(dllName, provider)) continue;
            HMODULE prov = GetModuleHandleA(provider);
            void* real = prov ? (void*)GetProcAddress(prov, func) : NULL;
            if (!real) continue;
            for (int i = 0; i < 4096 && slots[i].u1.Function; ++i) {
                void** slot = (void**)&slots[i].u1.Function;
                if (*slot == hook) return NULL;
                if (*slot != real) continue;
                LOGF("WARN %s has no OriginalFirstThunk; %s matched by bound address",
                     modName, func);
                return mtgfix_write_iat_slot(slot, hook, origOut, modName, func, dllName)
                           ? real : NULL;
            }
            continue;
        }
        if (imp->OriginalFirstThunk >= soi) continue; // our payload descriptor
        IMAGE_THUNK_DATA* names = (IMAGE_THUNK_DATA*)(base + imp->OriginalFirstThunk);
        for (int i = 0; i < 4096 && names[i].u1.AddressOfData; ++i) {
            if (IMAGE_SNAP_BY_ORDINAL(names[i].u1.Ordinal)) continue;
            DWORD ibnRva = names[i].u1.AddressOfData;
            if (ibnRva + 2 >= soi) continue;
            IMAGE_IMPORT_BY_NAME* ibn = (IMAGE_IMPORT_BY_NAME*)(base + ibnRva);
            if (strcmp((const char*)ibn->Name, func) != 0) continue;
            void** slot = (void**)&slots[i].u1.Function;
            if (*slot == hook) return NULL; // already ours
            void* orig = *slot;
            return mtgfix_write_iat_slot(slot, hook, origOut, modName, func, dllName)
                       ? orig : NULL;
        }
    }
    return NULL;
}

#endif // MTGFIX_PURE_ONLY
