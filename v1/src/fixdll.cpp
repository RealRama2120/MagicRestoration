// fixdll.cpp - mtgfix.dll, the in-process fix layer for MTG Restoration v1.
//
// Default-ALLOW: this DLL repairs catalogued defects and gets out of the way.
// No containment, no admission control, no ceilings. Every byte patch is
// verified before it is written and fails soft + loud (log; the game still
// runs) rather than crashing a 1997 game for a nonfatal fix.
//
// Sources of truth (research/): RECIPE.md (incl. sec 8), CARDART-EXACT.md,
// BOOTSTRAP.md, REGISTRY-INSTALL.md. Exact sites:
//   init/reader  magic 0x3c36b/0x3c6bc  shandalar 0x40a29/0x40d7a
//                deckdll 0x14119/0x1446a        (verify 55 8B EC)
//   L6 imm32     magic 0x92f2f  deckdll 0x30b1a  shandalar 0x636ca
//                (68 00 00 00 08 at imm-1, FF 15 <base+iatRva> at imm+10)
//   card-art     cardartlib C7 45 08 at 0x81ce, operand 0x81d1 was
//                base+0xAD498 -> our 32 MiB process-lifetime buffer
//
// Loader-lock discipline: DllMain does config read, DPI, byte patches, IAT
// rewires, one thread create (never waited on), and minimal logging.
// Prepend-import bootstrap (inject.hpp) means static modules are already
// mapped/relocated/IAT-bound and no game initializer has run - that is what
// makes deckdll pre-DllMain patching and the strict relocation checks work.
// Late loads are covered by LdrRegisterDllNotification + a polling thread;
// strict checks refuse pre-relocation operands and the poller retries.
//
// Display (RECIPE sec 8.7), MTGFIX_MODE / ini [display] mode:
//   windowed   DPI-UNAWARE everywhere (Windows virtualisation scales window
//              and mouse consistently - no input transform), ChangeDisplay-
//              Settings* no-op'd, HORZRES/VERTRES spoofed 1024/768 for
//              shandalar/FaceMaker only, main popup centred + TOPMOST
//              dropped (both switchable). GetSystemMetrics is NOT spoofed
//              by default: HORZRES is the measured selector input, metrics
//              feed placement/dialogs (MTGFIX_SPOOF_METRICS=1 to try it).
//   fullscreen per-monitor-aware v2 for shandalar/FaceMaker + the games' own
//              real 1024x768 mode switch (awareness is what makes the
//              second HORZRES read 1024 instead of 819). Launcher restores
//              the desktop. magic.exe stays unaware (proven Oct config).
//   native     no DPI, no display hooks (window creation still logged).
//   Bug #1 (2026-12-21): the windowed campaign shell draws imperatively
//   and does not repaint its scene in WM_PAINT, so any invalidation (our
//   centring SetWindowPos, a move, the duel windows closing over it)
//   leaves black that only mouse-hover widget redraws ever fill. A
//   shadow-surface repaint keeper (section 6b below: campaign family +
//   windowed only, repaint_fix=1 by default, MTGFIX_REPAINT_FIX=0 kills
//   it) mirrors the main window's blits into a shadow DIB and restores
//   invalidated regions from the copy. Duel and fullscreen untouched.
// Duel geometry (fix-loop 1): magic.exe never switches the display in ANY
//   mode - "fullscreen" for it was always a desktop-sized popup with the
//   800x600 art stretched 4:3->16:9 and the taskbar over the bottom strip
//   (measured 2026-12-11). So duel_aspect=4x3 (default) applies in windowed
//   AND fullscreen alike: the process is told the largest 4:3 screen that
//   fits the logical work area (GetSystemMetrics screen family +
//   HORZRES/VERTRES on display DCs + SPI_GETWORKAREA, all coherent), and the
//   screen-sized popup is centred in the real work area. duel_aspect=fill
//   restores the exact proven 2026-12-11 behaviour; native mode touches
//   nothing either way. DECK.EXE is never clamped - it reflows its layout to
//   widescreen and looked genuinely good doing it.
// DECK.EXE DPI: left unaware in every mode - deck window behaviour is
// unrecorded, it is inferred windowed GDI like the duel, and awareness could
// feed an exact-case selector a physical width it never expected. Override
// with MTGFIX_DPI=permonitor|system|unaware.

#include "patches.hpp"
#include <process.h> // _P_WAIT etc. (values only; we do not call CRT spawn)

#if __has_include("inject.hpp")
#include "inject.hpp"
#define MTGFIX_HAVE_INJECT 1
#endif

// --------------------------------------------------------------------- state
enum Host { HOST_OTHER, HOST_MAGIC, HOST_SHANDALAR, HOST_FACEMAKER, HOST_DECK };
enum Mode { MODE_FULLSCREEN, MODE_WINDOWED, MODE_NATIVE };
static Host g_host = HOST_OTHER;
static Mode g_mode = MODE_FULLSCREEN;
static HMODULE g_self = NULL;
static char g_gameDir[MAX_PATH] = "";
static char g_dllPath[MAX_PATH] = "";
static char g_cardartCfg[32] = "both";
static int g_center = 1, g_dropTopmost = 1, g_backdrop = 0, g_spoofMetrics = 0;
static int g_repaintFix = 1; // bug #1 keeper, section 6b (default ON: it is a fix)
static volatile LONG g_mainWindowPlaced = 0;
// Duel 4:3 spoof, resolved once in DllMain after DPI (see duel_setup).
// g_duelRect.w == 0 means inactive: fill, native, not magic, or no work area.
static char g_duelAspect[16] = "4x3";
static char g_duelPosition[16] = "center";
static MtgDuelRect g_duelRect = {0, 0, 0, 0, 0};
static RECT g_workArea = {0, 0, 0, 0};   // real, logical units
static int duel_spoof_active() { return g_host == HOST_MAGIC && g_duelRect.w > 0; }

static const char* mode_name() {
    return g_mode == MODE_WINDOWED ? "windowed" : g_mode == MODE_NATIVE ? "native" : "fullscreen";
}
static int host_is_campaign_family() { return g_host == HOST_SHANDALAR || g_host == HOST_FACEMAKER; }

// Originals captured from the first IAT slot we rewire (same system DLL for
// every module; MSVCRT _spawn* likewise). NULL = nobody imported it.
typedef HANDLE (WINAPI* PFN_CreateFileMappingA)(HANDLE, LPSECURITY_ATTRIBUTES, DWORD, DWORD, DWORD, LPCSTR);
typedef LONG   (WINAPI* PFN_ChangeDisplaySettingsA)(DEVMODEA*, DWORD);
typedef LONG   (WINAPI* PFN_ChangeDisplaySettingsW)(DEVMODEW*, DWORD);
typedef LONG   (WINAPI* PFN_ChangeDisplaySettingsExA)(LPCSTR, DEVMODEA*, HWND, DWORD, LPVOID);
typedef LONG   (WINAPI* PFN_ChangeDisplaySettingsExW)(LPCWSTR, DEVMODEW*, HWND, DWORD, LPVOID);
typedef int    (WINAPI* PFN_GetDeviceCaps)(HDC, int);
typedef int    (WINAPI* PFN_GetSystemMetrics)(int);
typedef HWND   (WINAPI* PFN_CreateWindowExA)(DWORD, LPCSTR, LPCSTR, DWORD, int, int, int, int, HWND, HMENU, HINSTANCE, LPVOID);
typedef BOOL   (WINAPI* PFN_SystemParametersInfoA)(UINT, UINT, PVOID, UINT);
typedef BOOL   (WINAPI* PFN_GetDiskFreeSpaceA)(LPCSTR, LPDWORD, LPDWORD, LPDWORD, LPDWORD);
typedef BOOL   (WINAPI* PFN_BitBlt)(HDC, int, int, int, int, HDC, int, int, DWORD);
typedef BOOL   (WINAPI* PFN_StretchBlt)(HDC, int, int, int, int, HDC, int, int, int, int, DWORD);
typedef int    (WINAPI* PFN_SetDIBitsToDevice)(HDC, int, int, DWORD, DWORD, int, int, UINT, UINT, const VOID*, const BITMAPINFO*, UINT);
typedef int    (WINAPI* PFN_StretchDIBits)(HDC, int, int, int, int, int, int, int, int, const VOID*, const BITMAPINFO*, UINT, DWORD);
typedef UINT   (WINAPI* PFN_WinExec)(LPCSTR, UINT);
typedef BOOL   (WINAPI* PFN_CreateProcessA)(LPCSTR, LPSTR, LPSECURITY_ATTRIBUTES, LPSECURITY_ATTRIBUTES, BOOL, DWORD, LPVOID, LPCSTR, LPSTARTUPINFOA, LPPROCESS_INFORMATION);
typedef intptr_t (__cdecl* PFN_spawnv)(int, const char*, const char* const*);
static PFN_CreateFileMappingA o_CreateFileMappingA;
static PFN_ChangeDisplaySettingsA o_ChangeDisplaySettingsA;
static PFN_ChangeDisplaySettingsW o_ChangeDisplaySettingsW;
static PFN_ChangeDisplaySettingsExA o_ChangeDisplaySettingsExA;
static PFN_ChangeDisplaySettingsExW o_ChangeDisplaySettingsExW;
static PFN_GetDeviceCaps o_GetDeviceCaps;
static PFN_GetSystemMetrics o_GetSystemMetrics;
static PFN_CreateWindowExA o_CreateWindowExA;
static PFN_SystemParametersInfoA o_SystemParametersInfoA;
static PFN_GetDiskFreeSpaceA o_GetDiskFreeSpaceA;
static PFN_BitBlt o_BitBlt;
static PFN_StretchBlt o_StretchBlt;
static PFN_SetDIBitsToDevice o_SetDIBitsToDevice;
static PFN_StretchDIBits o_StretchDIBits;
static PFN_WinExec o_WinExec;
static PFN_CreateProcessA o_CreateProcessA;
static PFN_spawnv o_spawnv, o_spawnvp;
static void* o_spawnl_raw;  // varargs: only used via the v-forms / logged
static void* o_spawnlp_raw;

// ------------------------------------------------------- 1+2+3. byte patches
struct InitSpec {
    const char* module; DWORD fileSize;
    DWORD identityRva, readerRva;
    DWORD l6CallRva, l6ImmRva, l6IatRva;
};
static const InitSpec kSpecs[] = {
    {"magic.exe",     1700864, 0x3c36b, 0x3c6bc, 0x92f39, 0x92f2f, 0x541914},
    {"shandalar.exe", 1852416, 0x40a29, 0x40d7a, 0x636d4, 0x636ca, 0x55b93c},
    {"deckdll.dll",    355840, 0x14119, 0x1446a, 0x30b24, 0x30b1a, 0x252894},
};
static volatile LONG g_specDone[3]; // bit0 init, bit1 L6 (per loaded base, see below)
static HMODULE g_specBase[3];

static int identity_ok(HMODULE m, const char* name, DWORD expectSize) {
    DWORD sz = mtgfix_module_file_size(m);
    if (expectSize && sz != expectSize) {
        LOGF("ERROR %s on-disk size %lu != catalogued %lu - REFUSING byte patches "
             "(wrong build? launcher SHA-256 gate should have caught this)",
             name, (unsigned long)sz, (unsigned long)expectSize);
        return 0;
    }
    return 1;
}

static int patch_init_entries(HMODULE m, const InitSpec& s) {
    static const unsigned char kIdentity[3] = {0x31, 0xC0, 0xC3};
    static const unsigned char kReader[13] =
        {0x8B,0x44,0x24,0x04, 0xC7,0x00,0x00,0x28,0x40,0x00, 0x31,0xC0,0xC3};
    unsigned char* base = (unsigned char*)m;
    int ok = 1;
    struct { DWORD rva; const unsigned char* bytes; size_t len; const char* what; } sites[2] = {
        {s.identityRva, kIdentity, 3, "identity (xor eax,eax; ret)"},
        {s.readerRva,   kReader,  13, "flags reader (*out=0x402800; return 0)"},
    };
    for (int i = 0; i < 2; ++i) {
        unsigned char* p = base + sites[i].rva;
        char what[160];
        _snprintf(what, sizeof(what), "%s %s RVA 0x%lx", s.module, sites[i].what,
                  (unsigned long)sites[i].rva);
        if (memcmp(p, sites[i].bytes, sites[i].len) == 0) continue; // already ours
        if (!(p[0] == 0x55 && p[1] == 0x8B && p[2] == 0xEC)) {
            LOGF("ERROR %s REFUSED: entry %02x %02x %02x, expected 55 8B EC "
                 "(push ebp; mov ebp,esp). Startup gate will likely exit cleanly - "
                 "this is a wrong-build/offset problem, not a mystery crash.",
                 what, p[0], p[1], p[2]);
            ok = 0; continue;
        }
        ok &= mtgfix_patch_bytes(p, NULL, sites[i].bytes, sites[i].len, what);
    }
    return ok;
}

static int patch_l6(HMODULE m, const InitSpec& s) {
    unsigned char* base = (unsigned char*)m;
    unsigned char* imm = base + s.l6ImmRva;
    unsigned char* call = base + s.l6CallRva;
    DWORD cur; memcpy(&cur, imm, 4);
    if (cur == 0x08000002u) return 1; // already corrected
    // Full strict check, exactly what October ran (CARDART-EXACT 2.2), plus
    // the pure unique-pattern finder as a cross-check. The call-operand
    // check doubles as the relocation-applied proof: pre-relocation it
    // reads preferred-base form and we defer instead of weakening anything.
    DWORD operand; memcpy(&operand, call + 2, 4);
    int finder = mtgfix_find_l6_immediate(call - 16, call);
    if (imm[-1] != 0x68 || cur != 0x08000000u || call[0] != 0xFF || call[1] != 0x15 ||
        operand != (DWORD)(uintptr_t)(base + s.l6IatRva) ||
        finder != (int)(s.l6ImmRva - s.l6CallRva)) {
        LOGF("WARN L6 %s not patched (yet): opcode=%02x imm=0x%08lx call=%02x %02x "
             "operand=0x%08lx want 0x%08lx finder=%d want %d. If this repeats after "
             "loader readiness it is a wrong build; the CreateFileMappingA hook "
             "still covers the call.", s.module, imm[-1], (unsigned long)cur,
             call[0], call[1], (unsigned long)operand,
             (unsigned long)(uintptr_t)(base + s.l6IatRva), finder,
             (int)(s.l6ImmRva - s.l6CallRva));
        return 0;
    }
    DWORD fixed = 0x08000002u; // SEC_COMMIT | PAGE_READONLY
    char what[128];
    _snprintf(what, sizeof(what), "%s L6 CreateFileMappingA flProtect 0x08000000->0x08000002 RVA 0x%lx%s",
              s.module, (unsigned long)s.l6ImmRva,
              mtgfix_ieq(s.module, "shandalar.exe") ? " (site never observed executing in Oct)" : "");
    return mtgfix_patch_bytes(imm, NULL, (const unsigned char*)&fixed, 4, what);
}

// ------------------------------------------------------------ 4. card-art
// One shared, process-lifetime, never-freed buffer (original static-scratch
// semantics; calls observed serialised under the catalog lock). Guard pages
// both sides so an insane request faults loudly instead of corrupting.
static unsigned char* g_artBuf = NULL;
static unsigned char* g_artPrevBuf = NULL; // operand may still point here after a grow
static SIZE_T g_artSize = 0;
static HMODULE g_artBase = NULL;
static volatile LONG g_artOperandDone = 0, g_artDetourDone = 0, g_artCalls = 0;
static void* g_artTrampoline = NULL;

static int art_alloc(SIZE_T want) {
    const SIZE_T page = 4096;
    SIZE_T total = want + 2 * page;
    unsigned char* r = (unsigned char*)VirtualAlloc(NULL, total, MEM_RESERVE, PAGE_NOACCESS);
    if (!r) { LOGF("ERROR card-art VirtualAlloc reserve %u failed (err %lu)",
                   (unsigned)total, (unsigned long)GetLastError()); return 0; }
    if (!VirtualAlloc(r + page, want, MEM_COMMIT, PAGE_READWRITE)) {
        LOGF("ERROR card-art VirtualAlloc commit failed (err %lu)", (unsigned long)GetLastError());
        return 0;
    }
    // Old buffer (if growing) is deliberately leaked: a consumer may still
    // hold a pointer into it until the next scratch use.
    g_artPrevBuf = g_artBuf; g_artBuf = r + page; g_artSize = want;
    LOGF("OK card-art buffer %p, %u bytes committed, NOACCESS guard pages both sides "
         "(largest observed need 387260; no ceiling)", (void*)g_artBuf, (unsigned)want);
    return 1;
}

static int art_patch_operand(HMODULE m) {
    unsigned char* base = (unsigned char*)m;
    unsigned char* insn = base + 0x81ce;
    DWORD cur; memcpy(&cur, base + 0x81d1, 4);
    if (cur == (DWORD)(uintptr_t)g_artBuf) return 1;
    if (!(insn[0] == 0xC7 && insn[1] == 0x45 && insn[2] == 0x08)) {
        LOGF("ERROR card-art operand REFUSED: RVA 0x81ce is %02x %02x %02x, expected "
             "C7 45 08 (mov [ebp+8],imm32)", insn[0], insn[1], insn[2]);
        return 0;
    }
    if (cur != (DWORD)(uintptr_t)(base + 0xAD498) &&
        !(g_artPrevBuf && cur == (DWORD)(uintptr_t)g_artPrevBuf)) {
        // Not relocated yet (preferred-base form), or someone else patched it.
        // Patching now could let the loader add the rebase delta to our
        // pointer - defer and let the poller / first scaler call retry.
        LOGF("WARN card-art operand deferred: 0x81d1 reads 0x%08lx, want base+0xAD498="
             "0x%08lx (pre-relocation?)", (unsigned long)cur,
             (unsigned long)(uintptr_t)(base + 0xAD498));
        return -1; // deferred, NOT failed: caller must retry, not fall back
    }
    DWORD origin = (DWORD)(uintptr_t)g_artBuf;
    return mtgfix_patch_bytes(base + 0x81d1, NULL, (const unsigned char*)&origin, 4,
                              "cardartlib null-output fallback operand RVA 0x81d1 -> our buffer");
}

// Fallback discovery only (exact site above is primary): exactly-one HIGHLOW
// relocation inside the scaler pointing at base+0xAD498. Refuses ambiguity.
static int art_patch_operand_by_reloc_scan(HMODULE m) {
    IMAGE_NT_HEADERS* nt = mtgfix_nt(m);
    if (!nt) return 0;
    unsigned char* base = (unsigned char*)m;
    IMAGE_DATA_DIRECTORY dir = nt->OptionalHeader.DataDirectory[IMAGE_DIRECTORY_ENTRY_BASERELOC];
    if (!dir.VirtualAddress) return 0;
    DWORD found = 0; int count = 0;
    unsigned char* p = base + dir.VirtualAddress;
    unsigned char* end = p + dir.Size;
    while (p + sizeof(IMAGE_BASE_RELOCATION) <= end) {
        IMAGE_BASE_RELOCATION* b = (IMAGE_BASE_RELOCATION*)p;
        if (!b->SizeOfBlock) break;
        DWORD n = (b->SizeOfBlock - sizeof(IMAGE_BASE_RELOCATION)) / 2;
        WORD* e = (WORD*)(p + sizeof(IMAGE_BASE_RELOCATION));
        for (DWORD i = 0; i < n; ++i) {
            if ((e[i] >> 12) != IMAGE_REL_BASED_HIGHLOW) continue;
            DWORD rva = b->VirtualAddress + (e[i] & 0xFFF);
            if (rva < 0x807f || rva > 0x87a6) continue;
            DWORD v; memcpy(&v, base + rva, 4);
            if (v == (DWORD)(uintptr_t)(base + 0xAD498)) { found = rva; ++count; }
        }
        p += b->SizeOfBlock;
    }
    LOGF("card-art relocation scan: %d candidate(s) in scaler 0x807f..0x87a6 (last RVA 0x%lx)",
         count, (unsigned long)found);
    if (count != 1) return 0;
    DWORD origin = (DWORD)(uintptr_t)g_artBuf;
    char what[128];
    _snprintf(what, sizeof(what), "cardartlib fallback operand by reloc scan RVA 0x%lx",
              (unsigned long)found);
    return mtgfix_patch_bytes(base + found, NULL, (const unsigned char*)&origin, 4, what);
}

// Scaler detour. cdecl; 8 DWORD args forwarded untouched (catalogued ABI is
// 4 - out, header, w, h - and extra stack values are harmless under cdecl,
// so an uncatalogued 5th argument cannot be dropped). EAX preserved by
// returning the trampoline's result. Modes: "both" = passive (log + grow,
// null still goes in, original code picks our address via the patched
// operand); "detour" = substitute our buffer for a null output.
typedef void* (__cdecl* PFN_scaler)(DWORD, DWORD, DWORD, DWORD, DWORD, DWORD, DWORD, DWORD);
static void* __cdecl scaler_detour(DWORD out, DWORD header, DWORD w, DWORD h,
                                   DWORD a5, DWORD a6, DWORD a7, DWORD a8) {
    void* caller = __builtin_return_address(0);
    LONG n = InterlockedIncrement(&g_artCalls);
    long srcW = 0, srcH = 0;
    if (header && !IsBadReadPtr((void*)(uintptr_t)header, 0x24)) {
        srcW = (long)*(DWORD*)(uintptr_t)(header + 0x1c);
        srcH = (long)*(DWORD*)(uintptr_t)(header + 0x20);
    }
    uint64_t need = mtgfix_cardart_bytes((long)w, (long)h, srcH);
    DWORD callerRva = g_artBase ? (DWORD)((unsigned char*)caller - (unsigned char*)g_artBase) : 0;
    if (n <= 64 || need > 387260 || out != 0)
        LOGF("card-art scaler #%ld caller RVA 0x%lx%s out=0x%08lx header=0x%08lx "
             "%lux%lu src %ldx%ld need %llu bytes (buffer %u)%s",
             (long)n, (unsigned long)callerRva,
             (callerRva == 0x364b || callerRva == 0x3ea2 || callerRva == 0x44b0) ? "" :
             callerRva == 0x87d3 ? " [0x87d3 wrapper - consumer never verified]" :
                                   " [UNCATALOGUED caller]",
             (unsigned long)out, (unsigned long)header, (unsigned long)w, (unsigned long)h,
             srcW, srcH, (unsigned long long)need, (unsigned)g_artSize,
             out ? "  <-- NON-NULL output: never observed in Oct; condition guarding "
                   "0x81ce is unknown, treat this caller as new evidence" : "");
    if (!out && need > g_artSize) {
        // Grow instead of ceiling-rejecting (the ceiling is what broke the
        // deck builder). Re-point the operand before the original runs.
        LOGF("WARN card-art request %llu bytes exceeds buffer %u - growing",
             (unsigned long long)need, (unsigned)g_artSize);
        if (need <= 512ull * 1024 * 1024 && art_alloc((SIZE_T)need + 16 * 1024 * 1024)) {
            InterlockedExchange(&g_artOperandDone, 0);
            if (g_artBase && mtgfix_ieq(g_cardartCfg, "both"))
                InterlockedExchange(&g_artOperandDone, art_patch_operand(g_artBase) == 1 ? 1 : 0);
        } else {
            LOGF("ERROR card-art request is insane or allocation failed; letting the "
                 "original run - the guard page will fault loudly rather than corrupt");
        }
    }
    if (!out && !g_artOperandDone && mtgfix_ieq(g_cardartCfg, "both") && g_artBase) {
        // Operand was deferred (pre-relocation) or refused at apply time.
        // We are about to run the original with a null output, which is the
        // exact overflow if 0x81d1 still points at the 1997 scratch - one
        // retry here, when relocation is certainly complete, closes that.
        if (art_patch_operand(g_artBase) == 1) InterlockedExchange(&g_artOperandDone, 1);
        else LOGF("ERROR card-art operand STILL unpatched at scaler call #%ld; "
                  "substituting our buffer for the null output this call rather "
                  "than letting it overflow the original scratch", (long)n),
             out = (DWORD)(uintptr_t)g_artBuf;
    }
    if (!out && mtgfix_ieq(g_cardartCfg, "detour"))
        out = (DWORD)(uintptr_t)g_artBuf; // NOTE: non-null path unproven (RECIPE sec 4)
    return ((PFN_scaler)g_artTrampoline)(out, header, w, h, a5, a6, a7, a8);
}

static int art_install_detour(HMODULE m) {
    static const unsigned char kEntry[8] = {0x55,0x8B,0xEC,0xB8,0x60,0x50,0x00,0x00};
    unsigned char* base = (unsigned char*)m;
    unsigned char* entry = base + 0x807f;
    if (memcmp(entry, kEntry, 8) != 0) {
        LOGF("ERROR card-art detour REFUSED: entry RVA 0x807f is %02x %02x %02x %02x "
             "%02x %02x %02x %02x, expected 55 8B EC B8 60 50 00 00",
             entry[0],entry[1],entry[2],entry[3],entry[4],entry[5],entry[6],entry[7]);
        return 0;
    }
    unsigned char* tr = (unsigned char*)VirtualAlloc(NULL, 4096, MEM_COMMIT | MEM_RESERVE,
                                                      PAGE_EXECUTE_READWRITE);
    if (!tr) return 0;
    memcpy(tr, kEntry, 8);                    // displaced, position-independent
    tr[8] = 0xE9;
    DWORD back = (DWORD)(uintptr_t)((entry + 8) - (tr + 13));
    memcpy(tr + 9, &back, 4);
    g_artTrampoline = tr;
    unsigned char jmp[8] = {0xE9,0,0,0,0,0x90,0x90,0x90};
    DWORD rel = (DWORD)(uintptr_t)((unsigned char*)(void*)&scaler_detour - (entry + 5));
    memcpy(jmp + 1, &rel, 4);
    return mtgfix_patch_bytes(entry, kEntry, jmp, 8,
                              "cardartlib scaler entry detour RVA 0x807f (logging/grow)");
}

static void apply_cardart(HMODULE m) {
    if (!identity_ok(m, "cardartlib.dll", 139264)) return;
    if (g_artBase != m) { // new generation (unload/reload): re-arm, keep buffer
        if (g_artBase) LOGF("cardartlib reloaded at new base %p (was %p) - re-arming",
                            (void*)m, (void*)g_artBase);
        g_artBase = m;
        InterlockedExchange(&g_artOperandDone, 0);
        InterlockedExchange(&g_artDetourDone, 0);
    }
    if (!g_artBuf && !art_alloc(32 * 1024 * 1024)) return;
    int wantOperand = !mtgfix_ieq(g_cardartCfg, "detour");
    int wantDetour  = !mtgfix_ieq(g_cardartCfg, "operand");
    if (wantOperand && !g_artOperandDone) {
        int r = art_patch_operand(m);
        int ok = r == 1;
        if (r == 0) ok = art_patch_operand_by_reloc_scan(m);
        if (r < 0) ok = 0; // deferred: poller/detour retries; do NOT flip modes
        else
        if (ok) InterlockedExchange(&g_artOperandDone, 1);
        else if (!wantDetour) {
            LOGF("WARN card-art operand patch failed in operand-only mode; installing "
                 "the detour as fallback so the game is not left with the overflow");
            lstrcpynA(g_cardartCfg, "detour", sizeof(g_cardartCfg));
            wantDetour = 1;
        }
    }
    if (wantDetour && !g_artDetourDone && art_install_detour(m))
        InterlockedExchange(&g_artDetourDone, 1);
}

// ------------------------------------------- 3b. CreateFileMappingA backstop
// The three catalogued L6 immediates are patched above; this hook exists only
// for uncatalogued callers (register-indirect / dynamic calls were never
// enumerated). Scope is exact: flProtect == SEC_COMMIT alone AND a real file
// handle. The 12 correct 0x08000004 paging-file calls pass through untouched;
// named shared sections (rpbips*) are logged because parent/child geometry
// coherence is the campaign ballgame (RECIPE 8.2).
static volatile LONG g_cfmHits = 0, g_cfmSections = 0, g_cfmL6 = 0, g_cfmUnnamed = 0;
static HANDLE WINAPI hook_CreateFileMappingA(HANDLE hFile, LPSECURITY_ATTRIBUTES a,
                                             DWORD prot, DWORD hi, DWORD lo, LPCSTR name) {
    void* caller = __builtin_return_address(0);
    if (prot == 0x08000000u && hFile != INVALID_HANDLE_VALUE && hFile != NULL) {
        LONG n = InterlockedIncrement(&g_cfmHits);
        if (n <= 16)
            LOGF("L6 backstop #%ld: CreateFileMappingA flProtect 0x08000000 -> 0x08000002 "
                 "(uncatalogued caller %p, size %lu:%lu, name %s). Catalogued sites are "
                 "immediate-patched, so this caller is new evidence.",
                 (long)n, caller, (unsigned long)hi,
                 (unsigned long)lo, name ? name : "(null)");
        prot = 0x08000002u;
    }
    HANDLE h = o_CreateFileMappingA(hFile, a, prot, hi, lo, name);
    DWORD err = GetLastError();   // ONCE, immediately: the old code called it
                                  // twice inside one log line (the first call's
                                  // result was not guaranteed to survive the
                                  // argument evaluation), and our own logging
                                  // below would happily overwrite it. Restored
                                  // before return - ERROR_ALREADY_EXISTS is
                                  // load-bearing for the rpbips* sections.
    if (name && name[0]) {
        LONG n = InterlockedIncrement(&g_cfmSections);
        if (n <= 32)
            LOGF("shared section '%s' size %lu prot 0x%lx -> handle %p (err %lu%s)",
                 name, (unsigned long)lo, (unsigned long)prot, (void*)h,
                 (unsigned long)err,
                 err == ERROR_ALREADY_EXISTS ? ", already existed - parent's size wins" : "");
    } else if (prot == 0x08000002u) {
        // The catalogued L6 sites, after our immediate patch - and only them,
        // as far as anyone knows. Unnamed mappings were invisible on
        // 2026-12-11, which is why shandalar 0x636ca and deckdll 0x30b1a are
        // still "patched, execution unconfirmed". Own counter so a flood of
        // ordinary art mappings can never crowd this evidence out.
        LONG n = InterlockedIncrement(&g_cfmL6);
        if (n <= 16)
            LOGF("L6 site executed #%ld: unnamed CreateFileMappingA prot 0x08000002 "
                 "file=%p size %lu:%lu caller %p -> handle %p (err %lu)%s",
                 (long)n, (void*)hFile, (unsigned long)hi, (unsigned long)lo,
                 caller, (void*)h, (unsigned long)err,
                 h ? "" : "  <-- FAILED: the art behind this mapping will be missing");
        else if (n == 17) LOGF("(further L6-site mapping lines suppressed)");
    } else {
        LONG n = InterlockedIncrement(&g_cfmUnnamed);
        if (n <= 16)
            LOGF("unnamed CreateFileMappingA #%ld prot 0x%lx file=%p size %lu:%lu "
                 "caller %p -> handle %p (err %lu)",
                 (long)n, (unsigned long)prot, (void*)hFile, (unsigned long)hi,
                 (unsigned long)lo, caller, (void*)h, (unsigned long)err);
        else if (n == 17)
            LOGF("(further unnamed CreateFileMappingA lines suppressed; named "
                 "sections and L6-prot calls keep their own counters)");
    }
    SetLastError(err);
    return h;
}

// ------------------------------------- 6b. shadow repaint keeper (bug #1)
// The campaign shell draws its screens imperatively: menus, the world map
// and dialogs are blitted straight to the window DC when they change, and
// its WM_PAINT handler does not redraw the scene. Any invalidation - our
// deferred centring SetWindowPos, a window move, the duel child windows
// closing over the shell - leaves black behind, and only mouse-hover
// widget redraws ever paint again (field report, 2026-12-21: "I saw black until
// I hovered my mouse over some things"). The keeper gives the window the
// repaint it never had: while the game draws, every blit that lands on
// the main window is mirrored into a shadow surface, read back from the
// window itself so the copy holds the game's own pixels (palette and
// format quirks included), and the subclassed window proc restores
// invalidated regions from that shadow after the game's own proc runs.
// No message is eaten and nothing is resized; unhandled messages pass to
// the game's proc untouched. Scope is exact: campaign family + windowed
// mode + repaint_fix (default 1; repaint_fix=0 / MTGFIX_REPAINT_FIX=0
// removes the hooks and the subclass entirely). The duel window repaints
// properly and fullscreen switches the real display - both out of scope.
static HWND g_mainHwnd = NULL;
static WNDPROC g_mainOrigProc = NULL;
static HDC g_shadowDc = NULL;
static HBITMAP g_shadowBmp = NULL, g_shadowPrevBmp = NULL;
static int g_shadowW = 0, g_shadowH = 0, g_shadowFresh = 0;
static volatile LONG g_bltGuard = 0, g_restoreLog = 0;
static const UINT kMsgRepaintRestore = WM_APP + 0x4D; // private: full restore

static int repaint_active() {
    return g_repaintFix && g_mode == MODE_WINDOWED && host_is_campaign_family();
}

static void shadow_free() {
    if (g_shadowDc) {
        if (g_shadowPrevBmp) SelectObject(g_shadowDc, g_shadowPrevBmp);
        DeleteDC(g_shadowDc); g_shadowDc = NULL;
    }
    if (g_shadowBmp) { DeleteObject(g_shadowBmp); g_shadowBmp = NULL; }
    g_shadowPrevBmp = NULL; g_shadowW = g_shadowH = 0; g_shadowFresh = 0;
}

// (Re)create the shadow at exactly the client size: a 32-bit top-down DIB
// section in a memory DC. Returns 0 when the shadow does not match w x h
// afterwards (allocation failure) - callers then skip this mirror/restore;
// the game is never blocked waiting on the keeper.
static int shadow_ensure(int w, int h) {
    if (g_shadowDc && g_shadowW == w && g_shadowH == h) return 1;
    shadow_free();
    if (w <= 0 || h <= 0) return 0;
    BITMAPINFO bi; memset(&bi, 0, sizeof(bi));
    bi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
    bi.bmiHeader.biWidth = w;
    bi.bmiHeader.biHeight = -h; // top-down: shadow rows match client rows
    bi.bmiHeader.biPlanes = 1;
    bi.bmiHeader.biBitCount = 32;
    bi.bmiHeader.biCompression = BI_RGB;
    void* bits = NULL;
    HBITMAP bmp = CreateDIBSection(NULL, &bi, DIB_RGB_COLORS, &bits, NULL, 0);
    HDC dc = CreateCompatibleDC(NULL);
    if (!bmp || !dc) {
        LOGF("ERROR repaint keeper: shadow %dx%d allocation failed (err %lu); keeper idle",
             w, h, (unsigned long)GetLastError());
        if (bmp) DeleteObject(bmp);
        if (dc) DeleteDC(dc);
        return 0;
    }
    g_shadowPrevBmp = (HBITMAP)SelectObject(dc, bmp);
    g_shadowDc = dc; g_shadowBmp = bmp; g_shadowW = w; g_shadowH = h;
    g_shadowFresh = 1;
    LOGF("repaint keeper: shadow surface %dx%d created (32-bit DIB section)", w, h);
    return 1;
}

// Mirror a just-drawn rectangle of the main window into the shadow, by
// readback from a fresh window DC. Only a destination DC that belongs to
// the main window counts: memory DCs (the game's off-screen composition)
// return NULL from WindowFromDC and are skipped - we keep what actually
// reached the screen, which is the only thing a repaint can lose.
static void repaint_mirror(HDC destDc, int x, int y, int w, int h) {
    if (!repaint_active() || g_bltGuard || !g_mainHwnd) return;
    if (WindowFromDC(destDc) != g_mainHwnd) return;
    RECT cl; if (!GetClientRect(g_mainHwnd, &cl)) return;
    if (!shadow_ensure((int)cl.right, (int)cl.bottom)) return;
    // Normalise (StretchBlt flips with negative sizes) and clamp to client.
    int x0 = x, y0 = y, x1 = x + w, y1 = y + h, t;
    if (x1 < x0) { t = x0; x0 = x1; x1 = t; }
    if (y1 < y0) { t = y0; y0 = y1; y1 = t; }
    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
    if (x1 > g_shadowW) x1 = g_shadowW; if (y1 > g_shadowH) y1 = g_shadowH;
    if (x1 <= x0 || y1 <= y0) return;
    // Our own readback/restore blits go through this DLL's imports, which
    // are not hooked, so they cannot recurse; the guard is belt-and-braces
    // for a nested hooked blit arriving while a mirror is in flight.
    InterlockedExchange(&g_bltGuard, 1);
    HDC scr = GetDC(g_mainHwnd);
    if (scr) {
        BitBlt(g_shadowDc, x0, y0, x1 - x0, y1 - y0, scr, x0, y0, SRCCOPY);
        ReleaseDC(g_mainHwnd, scr);
        if (g_shadowFresh) { // first successful mirror at this size
            g_shadowFresh = 0;
            LOGF("repaint keeper: first mirror at %dx%d - (%d,%d)-(%d,%d) read back "
                 "into the shadow", g_shadowW, g_shadowH, x0, y0, x1, y1);
        }
    }
    InterlockedExchange(&g_bltGuard, 0);
}

// Blit one region of the shadow back onto the window. A stale-size shadow
// is worse than none (this game's client never legitimately resizes, so a
// mismatch means the world moved on): drop it and let the next game blit
// rebuild it at the right size.
static void repaint_restore(HWND hwnd, const RECT* rc) {
    if (!repaint_active() || g_bltGuard || !g_shadowDc) return;
    RECT cl; if (!GetClientRect(hwnd, &cl)) return;
    if (g_shadowW != (int)cl.right || g_shadowH != (int)cl.bottom) { shadow_free(); return; }
    int x0 = (int)rc->left, y0 = (int)rc->top, x1 = (int)rc->right, y1 = (int)rc->bottom;
    if (x0 < 0) x0 = 0; if (y0 < 0) y0 = 0;
    if (x1 > g_shadowW) x1 = g_shadowW; if (y1 > g_shadowH) y1 = g_shadowH;
    if (x1 <= x0 || y1 <= y0) return;
    InterlockedExchange(&g_bltGuard, 1);
    HDC dc = GetDC(hwnd);
    if (dc) {
        BitBlt(dc, x0, y0, x1 - x0, y1 - y0, g_shadowDc, x0, y0, SRCCOPY);
        ReleaseDC(hwnd, dc);
        if (InterlockedIncrement(&g_restoreLog) <= 8)
            LOGF("repaint keeper: restored (%d,%d)-(%d,%d) from the shadow",
                 x0, y0, x1, y1);
        else if (g_restoreLog == 9)
            LOGF("(further repaint keeper restore lines suppressed)");
    }
    InterlockedExchange(&g_bltGuard, 0);
}

static LRESULT CALLBACK main_wndproc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp) {
    if (msg == WM_PAINT) {
        // Read the update rect BEFORE the game's proc runs: the BeginPaint
        // inside it validates the region, and afterwards there is nothing
        // left to learn. The game's proc runs first and untouched; we only
        // repaint what it left black, from the shadow.
        RECT upd; BOOL has = GetUpdateRect(hwnd, &upd, FALSE);
        LRESULT r = CallWindowProcA(g_mainOrigProc, hwnd, msg, wp, lp);
        if (has) repaint_restore(hwnd, &upd);
        return r;
    }
    if (msg == WM_WINDOWPOSCHANGED) {
        LRESULT r = CallWindowProcA(g_mainOrigProc, hwnd, msg, wp, lp);
        // A move is exactly what invalidates this game (the deferred
        // centring SetWindowPos included). Restore from a posted message
        // so it runs after the move completes, not halfway through it.
        PostMessageA(hwnd, kMsgRepaintRestore, 0, 0);
        return r;
    }
    if (msg == kMsgRepaintRestore) {
        RECT cl; if (GetClientRect(hwnd, &cl)) repaint_restore(hwnd, &cl);
        return 0;
    }
    if (msg == WM_DESTROY && hwnd == g_mainHwnd) g_mainHwnd = NULL;
    return CallWindowProcA(g_mainOrigProc, hwnd, msg, wp, lp);
}

// Adopt a window as the campaign main window and subclass it. Criteria are
// the centring code's big top-level popup test, re-checked here so BOTH
// adoption paths (CreateWindowExA hook, deferred-thread fallback) apply
// exactly the same gate - which is what keeps FaceMaker out: it is
// campaign family, but its window is small and owned, never a big
// unowned popup.
static void repaint_adopt_main(HWND hwnd, const char* how) {
    if (!repaint_active() || !hwnd || g_mainHwnd) return;
    DWORD style = (DWORD)GetWindowLongA(hwnd, GWL_STYLE);
    RECT r; GetWindowRect(hwnd, &r);
    if (!(style & WS_POPUP) || GetWindow(hwnd, GW_OWNER) ||
        r.right - r.left < 600 || r.bottom - r.top < 400) return;
    WNDPROC prev = (WNDPROC)SetWindowLongPtrA(hwnd, GWLP_WNDPROC,
                                              (LONG_PTR)&main_wndproc);
    if (!prev) {
        LOGF("ERROR repaint keeper: subclassing main window %p failed (err %lu); "
             "keeper idle", (void*)hwnd, (unsigned long)GetLastError());
        return;
    }
    g_mainOrigProc = prev;
    g_mainHwnd = hwnd;
    LOGF("repaint keeper: main window %p adopted via %s and subclassed (game proc "
         "%p); shadow mirroring armed", (void*)hwnd, how, (void*)prev);
}

static BOOL WINAPI hook_BitBlt(HDC dc, int x, int y, int w, int h, HDC src,
                               int xs, int ys, DWORD rop) {
    BOOL ok = o_BitBlt(dc, x, y, w, h, src, xs, ys, rop);
    if (ok) repaint_mirror(dc, x, y, w, h);
    return ok;
}
static BOOL WINAPI hook_StretchBlt(HDC dc, int x, int y, int w, int h, HDC src,
                                   int xs, int ys, int sw, int sh, DWORD rop) {
    BOOL ok = o_StretchBlt(dc, x, y, w, h, src, xs, ys, sw, sh, rop);
    if (ok) repaint_mirror(dc, x, y, w, h);
    return ok;
}
static int WINAPI hook_SetDIBitsToDevice(HDC dc, int x, int y, DWORD w, DWORD h,
                                         int xs, int ys, UINT start, UINT lines,
                                         const VOID* bits, const BITMAPINFO* bmi,
                                         UINT use) {
    int r = o_SetDIBitsToDevice(dc, x, y, w, h, xs, ys, start, lines, bits, bmi, use);
    // Mirror the full destination rect, not just the lines drawn: readback
    // copies what is actually on the window, so over-mirroring is harmless.
    if (r > 0) repaint_mirror(dc, x, y, (int)w, (int)h);
    return r;
}
static int WINAPI hook_StretchDIBits(HDC dc, int x, int y, int w, int h,
                                     int xs, int ys, int sw, int sh,
                                     const VOID* bits, const BITMAPINFO* bmi,
                                     UINT use, DWORD rop) {
    int r = o_StretchDIBits(dc, x, y, w, h, xs, ys, sw, sh, bits, bmi, use, rop);
    if (r > 0) repaint_mirror(dc, x, y, w, h);
    return r;
}

// ------------------------------------------------------- 6. display / window
static volatile LONG g_capsLog = 0, g_modeLog = 0, g_winLog = 0, g_diskLog = 0;
static volatile LONG g_horzresQueries = 0, g_modeSwitchSeen = 0, g_metricsLog = 0;

static LONG WINAPI hook_ChangeDisplaySettingsA(DEVMODEA* dm, DWORD flags) {
    LONG n = InterlockedIncrement(&g_modeLog);
    if (n <= 16)
        LOGF("ChangeDisplaySettingsA(%s %lux%lu fields=0x%lx, flags=0x%lx) caller %p - %s",
             dm ? "set" : "restore(NULL)", dm ? (unsigned long)dm->dmPelsWidth : 0ul,
             dm ? (unsigned long)dm->dmPelsHeight : 0ul,
             dm ? (unsigned long)dm->dmFields : 0ul, (unsigned long)flags,
             __builtin_return_address(0),
             g_mode == MODE_WINDOWED ? "NO-OP, returning DISP_CHANGE_SUCCESSFUL (desktop untouched)"
                                     : "passing through (real mode switch)");
    if (dm) InterlockedExchange(&g_modeSwitchSeen, 1);
    if (g_mode == MODE_WINDOWED) return DISP_CHANGE_SUCCESSFUL;
    return o_ChangeDisplaySettingsA(dm, flags);
}
static LONG WINAPI hook_ChangeDisplaySettingsW(DEVMODEW* dm, DWORD flags) {
    LOGF("ChangeDisplaySettingsW(%s, flags=0x%lx) - %s", dm ? "set" : "restore",
         (unsigned long)flags, g_mode == MODE_WINDOWED ? "no-op" : "pass through");
    if (dm) InterlockedExchange(&g_modeSwitchSeen, 1);
    if (g_mode == MODE_WINDOWED) return DISP_CHANGE_SUCCESSFUL;
    return o_ChangeDisplaySettingsW(dm, flags);
}
static LONG WINAPI hook_ChangeDisplaySettingsExA(LPCSTR dev, DEVMODEA* dm, HWND h,
                                                 DWORD flags, LPVOID p) {
    LOGF("ChangeDisplaySettingsExA(%s, %s) - %s", dev ? dev : "(null)",
         dm ? "set" : "restore", g_mode == MODE_WINDOWED ? "no-op" : "pass through");
    if (dm) InterlockedExchange(&g_modeSwitchSeen, 1);
    if (g_mode == MODE_WINDOWED) return DISP_CHANGE_SUCCESSFUL;
    return o_ChangeDisplaySettingsExA(dev, dm, h, flags, p);
}

static LONG WINAPI hook_ChangeDisplaySettingsExW(LPCWSTR dev, DEVMODEW* dm, HWND h,
                                                 DWORD flags, LPVOID q) {
    // No 1997 binary is catalogued calling this; hooked so a stray import
    // cannot switch the desktop out from under windowed mode.
    LOGF("ChangeDisplaySettingsExW(%s) - %s", dm ? "set" : "restore",
         g_mode == MODE_WINDOWED ? "no-op" : "pass through");
    if (dm) InterlockedExchange(&g_modeSwitchSeen, 1);
    if (g_mode == MODE_WINDOWED) return DISP_CHANGE_SUCCESSFUL;
    return o_ChangeDisplaySettingsExW(dev, dm, h, flags, q);
}

// HORZRES/VERTRES spoof, two hosts, two reasons.
//   Campaign family, windowed: 1024/768 on ALL DCs. HORZRES is the display
//   width even on a window/memory DC, and the measured failure is an
//   exact-case selector {640,800,1024} with no default in FaceMaker (0x0
//   canvas -> idiv by zero). Coherence beats purity; a printer DC in the
//   campaign would be the theoretical casualty and none is catalogued.
//   magic.exe, duel_aspect=4x3: the spoofed duel size, but only on DISPLAY
//   DCs (TECHNOLOGY == DT_RASDISPLAY, which covers screen, window and
//   compatible-memory DCs). The shell made zero HORZRES calls on 2026-12-11,
//   so this is coherence insurance for duel sub-screens, not the lever -
//   and unlike the campaign, magic/deckdll plausibly prints a deck list,
//   so a printer DC keeps its real page size.
// BITSPIXEL/palette are NOT spoofed anywhere (RECIPE 8.7: the original
// 8-bit DIB path demonstrably ran on a 32-bit desktop).
static int WINAPI hook_GetDeviceCaps(HDC dc, int index) {
    int real = o_GetDeviceCaps(dc, index);
    if (index != HORZRES && index != VERTRES) return real;
    void* caller = __builtin_return_address(0);
    LONG q = index == HORZRES ? InterlockedIncrement(&g_horzresQueries) : 0;
    int fake = 0;
    const char* why = "";
    if (g_mode == MODE_WINDOWED && host_is_campaign_family()) {
        fake = index == HORZRES ? 1024 : 768;
        why = "windowed campaign";
    } else if (duel_spoof_active() && o_GetDeviceCaps(dc, TECHNOLOGY) == DT_RASDISPLAY) {
        fake = index == HORZRES ? g_duelRect.w : g_duelRect.h;
        why = "duel 4:3";
    }
    if (fake) {
        if (InterlockedIncrement(&g_capsLog) <= 16)
            LOGF("GetDeviceCaps(%s) real=%d -> spoofed %d (%s, caller %p)",
                 index == HORZRES ? "HORZRES" : "VERTRES", real, fake, why, caller);
        return fake;
    }
    if (InterlockedIncrement(&g_capsLog) <= 16) {
        // The 2026-12-11 false alarm, retired: fullscreen campaign HORZRES=
        // 3840 got flagged "NOT in the selector; if this is the second query
        // the canvas is wrong", but it was the FIRST query - the one whose
        // >1024 answer is what makes the game switch modes at all - and /1
        // means there is no second. We track both facts now, so the alarm
        // only sounds when it is real: a non-selector width read AFTER a
        // mode switch (819 = DPI-unaware after switching to 1024x768).
        const char* note = "";
        if (index == HORZRES && host_is_campaign_family() &&
            real != 640 && real != 800 && real != 1024)
            note = g_modeSwitchSeen
                ? "  <-- WARN: NOT in the exact-case selector {640,800,1024} and a mode "
                  "switch already happened - this canvas is wrong (819 = unaware "
                  "after a switch; see the DPI lines above)"
                : "  (expected: before any mode switch this is the query whose >1024 "
                  "answer makes the game switch; only a non-selector width AFTER a "
                  "switch is a problem)";
        LOGF("GetDeviceCaps(%s) = %d (real, mode=%s, caller %p)%s",
             index == HORZRES ? "HORZRES" : "VERTRES", real, mode_name(),
             caller, note);
        if (index == HORZRES)
            LOGF("  (HORZRES query #%ld this process, mode switch %s)", (long)q,
                 g_modeSwitchSeen ? "already seen" : "not seen yet");
    }
    return real;
}

// GetSystemMetrics: the duel lever, plus provenance logging everywhere.
// magic.exe sized its shell 2193x1234 at x=1 on 2026-12-11 - desktop minus
// a pixel, straight from here - and caches what it reads, so the spoof has
// to be in place before its first call and has to cover the whole screen
// family coherently, not just CX/CYSCREEN: a sub-screen that asks
// CXFULLSCREEN or the virtual screen and gets the real 16:9 desktop back
// would lay itself out for a screen the window is not. (1997 code most
// likely asks CX/CYSCREEN only; the rest is cheap coherence, and the log
// below will say which ones actually get asked.) Frame/caption/scrollbar
// metrics pass through real - they describe chrome, not the screen, and
// lying about them would misplace real controls. The whole PROCESS is
// spoofed, deckdll included: a deckdll screen inside the shell laying
// itself out desktop-sized inside a 4:3 window is the incoherence this
// exists to prevent. Standalone DECK.EXE is a different host and is never
// touched. Our own calls in this DLL go through mtgfix's imports, which
// are not hooked, so placement math below still sees the real desktop.
static const char* metric_name(int i) {
    switch (i) {
        case SM_CXSCREEN: return "SM_CXSCREEN";
        case SM_CYSCREEN: return "SM_CYSCREEN";
        case SM_CXFULLSCREEN: return "SM_CXFULLSCREEN";
        case SM_CYFULLSCREEN: return "SM_CYFULLSCREEN";
        case SM_CXMAXTRACK: return "SM_CXMAXTRACK";
        case SM_CYMAXTRACK: return "SM_CYMAXTRACK";
        case SM_CXMAXIMIZED: return "SM_CXMAXIMIZED";
        case SM_CYMAXIMIZED: return "SM_CYMAXIMIZED";
        case SM_XVIRTUALSCREEN: return "SM_XVIRTUALSCREEN";
        case SM_YVIRTUALSCREEN: return "SM_YVIRTUALSCREEN";
        case SM_CXVIRTUALSCREEN: return "SM_CXVIRTUALSCREEN";
        case SM_CYVIRTUALSCREEN: return "SM_CYVIRTUALSCREEN";
        default: return NULL;
    }
}
static int WINAPI hook_GetSystemMetrics(int index) {
    int real = o_GetSystemMetrics(index);
    const char* name = metric_name(index);
    if (!name) return real;              // chrome metrics: real, unlogged
    int out = real;
    const char* why = "";
    if (duel_spoof_active()) {
        switch (index) {
            case SM_CXSCREEN: case SM_CXFULLSCREEN: case SM_CXMAXTRACK:
            case SM_CXMAXIMIZED: case SM_CXVIRTUALSCREEN:
                out = g_duelRect.w; break;
            case SM_CYSCREEN: case SM_CYFULLSCREEN: case SM_CYMAXTRACK:
            case SM_CYMAXIMIZED: case SM_CYVIRTUALSCREEN:
                out = g_duelRect.h; break;
            // The spoofed desktop IS the placed rectangle, origin included,
            // so anything that positions from the virtual origin lands on
            // the game window instead of the real top-left corner.
            case SM_XVIRTUALSCREEN: out = g_duelRect.x; break;
            case SM_YVIRTUALSCREEN: out = g_duelRect.y; break;
        }
        why = "duel 4:3";
    } else if (g_spoofMetrics && g_mode == MODE_WINDOWED && host_is_campaign_family() &&
               (index == SM_CXSCREEN || index == SM_CYSCREEN)) {
        out = index == SM_CXSCREEN ? 1024 : 768;
        why = "MTGFIX_SPOOF_METRICS";
    }
    // First calls in every host, spoofed or not: sizing provenance for
    // magic/deck was inference on 2026-12-11 ("sizes itself from
    // GetSystemMetrics") because nothing logged it. Now it is a fact with
    // a caller address, and deck's numbers come free for the 1440p/1080p
    // overlap question.
    LONG n = InterlockedIncrement(&g_metricsLog);
    if (n <= 32)
        LOGF("GetSystemMetrics(%s) real=%d -> %d%s%s (caller %p)", name, real, out,
             out != real ? " spoofed, " : "", out != real ? why : "",
             __builtin_return_address(0));
    else if (n == 33) LOGF("(further GetSystemMetrics screen lines suppressed)");
    return out;
}

// SPI_GETWORKAREA: no 1997 binary is catalogued importing this, and the
// hook simply does not install where the import is absent. If magic does
// ask, the honest answer under the duel spoof is the placed 4:3 rectangle
// itself - that is the area the game can actually show and click, and a
// dialog centred in it lands on the window. Everything else passes through.
static BOOL WINAPI hook_SystemParametersInfoA(UINT action, UINT param, PVOID pv,
                                             UINT winIni) {
    if (action == SPI_GETWORKAREA && pv && duel_spoof_active()) {
        RECT* r = (RECT*)pv;
        r->left = g_duelRect.x;            r->top = g_duelRect.y;
        r->right = g_duelRect.x + g_duelRect.w;
        r->bottom = g_duelRect.y + g_duelRect.h;
        static volatile LONG spiLog = 0;
        if (InterlockedIncrement(&spiLog) <= 8)
            LOGF("SystemParametersInfoA(SPI_GETWORKAREA) -> spoofed duel rect "
                 "(%d,%d)-(%d,%d) (real work area (%ld,%ld)-(%ld,%ld), caller %p)",
                 (int)r->left, (int)r->top, (int)r->right, (int)r->bottom,
                 (long)g_workArea.left, (long)g_workArea.top,
                 (long)g_workArea.right, (long)g_workArea.bottom,
                 __builtin_return_address(0));
        return TRUE;
    }
    return o_SystemParametersInfoA(action, param, pv, winIni);
}

// Window creation: logged in every mode (deck/FaceMaker window behaviour is
// missing evidence this produces for free), modified only in windowed
// campaign family - centre the big popup in real logical units and drop
// WS_EX_TOPMOST - and, under the duel 4:3 spoof, to place magic's
// screen-sized popup (see below). Size and style are otherwise untouched:
// no caption/border
// is added (that would shrink the client area the game draws 1024x768 into
// and offset every click), and the window is never resized.
static HWND WINAPI hook_CreateWindowExA(DWORD ex, LPCSTR cls, LPCSTR title, DWORD style,
                                        int x, int y, int w, int h, HWND parent,
                                        HMENU menu, HINSTANCE inst, LPVOID param) {
    const char* clsName = ((uintptr_t)cls > 0xFFFF) ? cls : "(atom)";
    int bigPopup = !parent && (style & WS_POPUP) && w >= 600 && h >= 400;
    int moved = 0, dropped = 0;
    int reqX = x, reqY = y;
    if (g_mode == MODE_WINDOWED && host_is_campaign_family() && bigPopup) {
        if (g_dropTopmost && (ex & WS_EX_TOPMOST)) { ex &= ~WS_EX_TOPMOST; dropped = 1; }
        if (g_center) {
            int sw = GetSystemMetrics(SM_CXSCREEN), sh = GetSystemMetrics(SM_CYSCREEN);
            if (sw > w) x = (sw - w) / 2;
            if (sh > h) y = (sh - h) / 2;
            moved = 1;
        }
        InterlockedExchange(&g_mainWindowPlaced, 1);
    }
    if (duel_spoof_active() && !parent && (style & WS_POPUP) &&
        w >= g_duelRect.w - 16 && h >= g_duelRect.h - 16) {
        // A screen-sized popup in a process that believes the screen is
        // g_duelRect: the shell (asked desktop-minus-1px at x=1 on
        // 2026-12-11, hence the 16px slack) or a full-screen sub-screen.
        // The game positions it against the spoofed origin; we translate
        // that to where the spoofed screen actually sits, keeping the
        // game's own small offsets (its x=1 quirk survives) and never
        // touching the size - the size is the one number its layout was
        // computed from. Smaller popups and dialogs are left exactly where
        // the game put them: parent-rect and DS_CENTER dialogs are already
        // right, and a metrics-centred one is at worst offset toward the
        // real top-left, visible and clickable - duel_position=topleft is
        // the one-line fallback if a screenshot ever shows that mattering.
        x = g_duelRect.x + (x > 0 && x < 64 ? x : 0);
        y = g_duelRect.y + (y > 0 && y < 64 ? y : 0);
        // ...but never let a kept offset push pixels back under the
        // taskbar or off the edge: no covered game pixels is half the point.
        if (x + w > g_workArea.right  && g_workArea.right  - w >= g_workArea.left)
            x = (int)g_workArea.right - w;
        if (y + h > g_workArea.bottom && g_workArea.bottom - h >= g_workArea.top)
            y = (int)g_workArea.bottom - h;
        moved = 2;
    }
    HWND hwnd = o_CreateWindowExA(ex, cls, title, style, x, y, w, h, parent, menu, inst, param);
    LONG n = InterlockedIncrement(&g_winLog);
    if (n <= 48 || bigPopup)
        LOGF("CreateWindowExA class='%s' title='%s' style=0x%lx ex=0x%lx %d,%d %dx%d "
             "parent=%p -> %p%s%s", clsName, title ? title : "", (unsigned long)style,
             (unsigned long)ex, x, y, w, h, (void*)parent, (void*)hwnd,
             moved == 2 ? " [duel 4:3 placement]" : moved ? " [centred]" : "",
             dropped ? " [TOPMOST dropped]" : "");
    if (moved == 2)
        LOGF("  duel window: game asked (%d,%d) %dx%d against spoofed screen "
             "%dx%d; placed at (%d,%d) in real work area (%ld,%ld)-(%ld,%ld)",
             reqX, reqY, w, h, g_duelRect.w, g_duelRect.h, x, y,
             (long)g_workArea.left, (long)g_workArea.top,
             (long)g_workArea.right, (long)g_workArea.bottom);
    // Bug #1 keeper: the big campaign popup just created IS the main
    // window - adopt + subclass it now (repaint_adopt_main re-checks the
    // same criteria and the repaint_fix/windowed/campaign gates).
    if (hwnd && bigPopup) repaint_adopt_main(hwnd, "CreateWindowExA hook");
    return hwnd;
}

// --------------------------------------------- 8. free-space overflow (8.2)
// shandalar 0x4ca1a6: 32-bit sectors*bytes*clusters overflows on any modern
// drive -> dismissible "Low Memory/Swap File" dialog. Call the original,
// then cap free to ~1.5 GB and total to <2 GB so the game's DWORD math
// cannot wrap. Nothing else reads this for real capacity decisions.
static BOOL WINAPI hook_GetDiskFreeSpaceA(LPCSTR root, LPDWORD spc, LPDWORD bps,
                                          LPDWORD freeCl, LPDWORD totalCl) {
    BOOL ok = o_GetDiskFreeSpaceA(root, spc, bps, freeCl, totalCl);
    if (!ok || !spc || !bps || !*spc || !*bps) return ok;
    uint64_t cluster = (uint64_t)*spc * *bps;
    DWORD origFree = freeCl ? *freeCl : 0, origTotal = totalCl ? *totalCl : 0;
    if (freeCl  && cluster * *freeCl  > 1500ull * 1024 * 1024)
        *freeCl  = (DWORD)(1500ull * 1024 * 1024 / cluster);
    if (totalCl && cluster * *totalCl > 2000ull * 1024 * 1024)
        *totalCl = (DWORD)(2000ull * 1024 * 1024 / cluster);
    if (totalCl && freeCl && *totalCl < *freeCl) *totalCl = *freeCl;
    LONG n = InterlockedIncrement(&g_diskLog);
    if (n <= 8)
        LOGF("GetDiskFreeSpaceA(%s) cluster=%llu free %lu->%lu total %lu->%lu "
             "(capped so 32-bit math cannot overflow into Low Memory)",
             root ? root : "(null)", (unsigned long long)cluster,
             (unsigned long)origFree, freeCl ? (unsigned long)*freeCl : 0ul,
             (unsigned long)origTotal, totalCl ? (unsigned long)*totalCl : 0ul);
    return ok;
}

// ---------------------------------------------------------------- 7. children
// The campaign spawns FaceMaker itself: _spawnl(_P_WAIT, <Program>\
// Facemaker.exe, path, "/S", NULL), caller RVA 0x9F0BE, result tested
// against -1 (RECIPE 8.2). Hooking the game's CreateProcessA alone would
// catch nothing - _spawnl lives in MSVCRT and calls CreateProcess through
// MSVCRT's imports - so the spawn family, WinExec and CreateProcessA IAT
// slots in game modules all route here. Game children go through the same
// prepend-import door (inject.hpp) with the environment inherited, so
// MTGFIX_MODE/log dir propagate and parent/child geometry stays coherent.
// Everything else passes through to the real API untouched.

static void dir_of(const char* path, char* out, int n) {
    lstrcpynA(out, path, n);
    char* s = strrchr(out, '\\');
    if (s) *s = 0; else out[0] = 0;
}
static int same_dir(const char* a, const char* b) {
    char x[MAX_PATH], y[MAX_PATH];
    lstrcpynA(x, a, MAX_PATH); lstrcpynA(y, b, MAX_PATH);
    for (char* p = x + strlen(x); p > x && p[-1] == '\\'; --p) p[-1] = 0;
    for (char* p = y + strlen(y); p > y && p[-1] == '\\'; --p) p[-1] = 0;
    return x[0] && mtgfix_ieq(x, y);
}

// Resolve a spawn target to an existing absolute path, or return 0.
static int resolve_exe(const char* path, char* out, int n) {
    if (!path || !path[0]) return 0;
    char cand[MAX_PATH];
    const char* tries[3]; char t0[MAX_PATH], t1[MAX_PATH], t2[MAX_PATH];
    lstrcpynA(t0, path, MAX_PATH);
    _snprintf(t1, MAX_PATH, "%s\\%s", g_gameDir, mtgfix_basename(path));
    _snprintf(t2, MAX_PATH, "%s.exe", path);
    tries[0] = t0; tries[1] = t1; tries[2] = t2;
    for (int i = 0; i < 3; ++i) {
        if (GetFullPathNameA(tries[i], MAX_PATH, cand, NULL) &&
            GetFileAttributesA(cand) != INVALID_FILE_ATTRIBUTES) {
            lstrcpynA(out, cand, n); return 1;
        }
    }
    return 0;
}

static int is_game_exe(const char* absPath) {
    static const char* kGame[] = {"facemaker.exe", "shandalar.exe", "magic.exe",
                                  "deck.exe", "manalink.exe"};
    const char* b = mtgfix_basename(absPath);
    int named = 0;
    for (size_t i = 0; i < sizeof(kGame) / sizeof(kGame[0]); ++i)
        if (mtgfix_ieq(b, kGame[i])) named = 1;
    if (!named) return 0;
    char d[MAX_PATH], exe[MAX_PATH], exeDir[MAX_PATH];
    dir_of(absPath, d, MAX_PATH);
    GetModuleFileNameA(NULL, exe, MAX_PATH); dir_of(exe, exeDir, MAX_PATH);
    // Same folder as the game / as us. (The FaceMaker\ subfolder EXE is a
    // different, broken-standalone binary - RECIPE 8.1 - and is deliberately
    // NOT matched here; the campaign spawns the Program-root one.)
    return same_dir(d, g_gameDir) || same_dir(d, exeDir);
}

static int launch_game_child(const char* exeAbs, const char* cmdline, const char* cwd,
                             int wait, PROCESS_INFORMATION* pi, DWORD* exitCode) {
#ifdef MTGFIX_HAVE_INJECT
    std::string err;
    DWORD t0 = GetTickCount();
    LOGF("child: launching %s INJECTED cmd=[%s] cwd=[%s] wait=%d mode=%s%s",
         exeAbs, cmdline, cwd && cwd[0] ? cwd : "(inherit)", wait, mode_name(),
         mtgfix_ieq(mtgfix_basename(exeAbs), "manalink.exe")
             ? "  [ManaLink: DirectPlay is disabled on modern Windows, expect it to fail]" : "");
    bool ok = mtg::launchInjectedCommandLine(
        exeAbs, cmdline, cwd ? cwd : "", g_dllPath,
        NULL /*inherit environment: MTGFIX_* propagate*/, wait != 0, pi, &err, exitCode);
    if (!ok) LOGF("ERROR child launch failed: %s", err.c_str());
    else if (wait)
        LOGF("child %s returned after %lu ms, exit code %lu (1 is normal for these games)",
             mtgfix_basename(exeAbs), (unsigned long)(GetTickCount() - t0),
             exitCode ? (unsigned long)*exitCode : 0ul);
    else LOGF("child %s started pid=%lu", mtgfix_basename(exeAbs),
              pi ? (unsigned long)pi->dwProcessId : 0ul);
    return ok ? 1 : 0;
#else
    (void)exeAbs; (void)cmdline; (void)cwd; (void)wait; (void)pi; (void)exitCode;
    LOGF("ERROR inject.hpp was not present at build time - cannot launch children");
    return 0;
#endif
}

static void append_quoted(char* cmd, int n, const char* arg) {
    int len = (int)strlen(cmd);
    if (len >= n - 1) return;
    if (len) { cmd[len++] = ' '; cmd[len] = 0; }
    // Full MSVC quoting (inject.hpp): the naive "\"%s\"" broke on an
    // embedded quote and on a trailing backslash, which the child's CRT
    // reads as an escaped closing quote - argv silently merged.
#ifdef MTGFIX_HAVE_INJECT
    std::string q = mtg::quoteArg(arg);
    _snprintf(cmd + len, n - len, "%s", q.c_str());
#else
    _snprintf(cmd + len, n - len, "%s", arg);
#endif
    cmd[n - 1] = 0; // legacy _snprintf truncation need not terminate
}

static PFN_spawnv real_spawnv(int pathSearch) {
    PFN_spawnv f = pathSearch ? o_spawnvp : o_spawnv;
    if (!f) {
        HMODULE crt = GetModuleHandleA("msvcrt.dll");
        if (crt) f = (PFN_spawnv)(void*)GetProcAddress(crt, pathSearch ? "_spawnvp" : "_spawnv");
    }
    return f;
}

static intptr_t spawn_common(const char* api, int mode, const char* path,
                             const char* const* argv, int pathSearch) {
    char abs[MAX_PATH] = "";
    int resolved = resolve_exe(path, abs, MAX_PATH);
    LOGF("%s(mode=%d%s, path=[%s]) resolved=[%s] caller %p", api, mode,
         mode == _P_WAIT ? " _P_WAIT" : mode == _P_OVERLAY ? " _P_OVERLAY" : "",
         path ? path : "(null)", resolved ? abs : "(not found)",
         __builtin_return_address(0));
    if (!resolved || !is_game_exe(abs)) {
        PFN_spawnv f = real_spawnv(pathSearch);
        if (!f) { LOGF("ERROR %s: no real _spawnv to pass through to", api); return -1; }
        intptr_t r = f(mode, path, argv);
        LOGF("%s non-game target passed through -> %ld", api, (long)r);
        return r;
    }
    char cmd[2048] = "";
    if (argv && argv[0]) {
        for (int i = 0; argv[i] && i < 32; ++i) append_quoted(cmd, sizeof(cmd), argv[i]);
    } else append_quoted(cmd, sizeof(cmd), abs);
    if (mode == _P_WAIT || mode == _P_OVERLAY) {
        DWORD code = 0;
        if (!launch_game_child(abs, cmd, NULL, 1, NULL, &code)) {
            // DECISION (review, Dec 11): -1, never an unfixed fallback here.
            // The catalogued caller tests exactly -1, so this is a state the
            // 1997 code was written to handle. An unfixed FaceMaker is not:
            // in windowed mode it really switches the desktop, and at any
            // DPI above 100% its unaware HORZRES (819 at 125%) misses the
            // {640,800,1024} selector and idiv-crashes - and _P_WAIT would
            // hand the campaign that crash code, which is != -1, i.e. "the
            // portrait succeeded", with the shared section unwritten and
            // the desktop left switched for the rest of the session. A clean
            // -1 with this log line beats a lying success. (WinExec/
            // CreateProcessA keep their unfixed fallback: their targets are
            // the init-gated EXEs, whose unfixed failure is a clean exit 0,
            // and their callers are not catalogued to handle failure.)
            LOGF("ERROR %s: injected %s failed; returning -1 (the value the "
                 "caller tests) instead of running it unfixed", api,
                 mtgfix_basename(abs));
            return -1;
        }
        if (mode == _P_OVERLAY) { LOGF("_P_OVERLAY: exiting with child's code %lu",
                                       (unsigned long)code); ExitProcess(code); }
        return (intptr_t)code; // caller tests -1 only (catalogued)
    }
    PROCESS_INFORMATION pi;
    if (!launch_game_child(abs, cmd, NULL, 0, &pi, NULL)) return -1;
    CloseHandle(pi.hThread);
    return (intptr_t)pi.hProcess; // _P_NOWAIT/_P_DETACH: CRT returns the handle
}

static intptr_t __cdecl hook_spawnv(int mode, const char* path, const char* const* argv) {
    return spawn_common("_spawnv", mode, path, argv, 0);
}
static intptr_t __cdecl hook_spawnvp(int mode, const char* path, const char* const* argv) {
    return spawn_common("_spawnvp", mode, path, argv, 1);
}
static intptr_t __cdecl hook_spawnl(int mode, const char* path, const char* first, ...) {
    // first is argv[0]; rebuild the full list including it.
    const char* argv[34]; int n = 0;
    argv[n++] = first;
    va_list ap; va_start(ap, first);
    while (first && n < 32) { const char* a = va_arg(ap, const char*); argv[n++] = a; if (!a) break; }
    va_end(ap);
    argv[n] = NULL;
    return spawn_common("_spawnl", mode, path, argv, 0);
}
static intptr_t __cdecl hook_spawnlp(int mode, const char* path, const char* first, ...) {
    const char* argv[34]; int n = 0;
    argv[n++] = first;
    va_list ap; va_start(ap, first);
    while (first && n < 32) { const char* a = va_arg(ap, const char*); argv[n++] = a; if (!a) break; }
    va_end(ap);
    argv[n] = NULL;
    return spawn_common("_spawnlp", mode, path, argv, 1);
}

// First token of a command line, honouring quotes and the classic unquoted
// "C:\path with spaces\game.exe /S" case (longest prefix ending in .exe).
static int first_token(const char* cmd, char* out, int n) {
    if (!cmd) return 0;
    while (*cmd == ' ' || *cmd == '\t') ++cmd;
    if (*cmd == '"') {
        const char* e = strchr(cmd + 1, '"');
        if (!e) return 0;
        int len = (int)(e - cmd - 1); if (len >= n) len = n - 1;
        memcpy(out, cmd + 1, len); out[len] = 0; return 1;
    }
    const char* best = NULL;
    for (const char* p = cmd; *p && !best; ++p) // FIRST qualifying .exe:
        if (_strnicmp(p, ".exe", 4) == 0 && (p[4] == 0 || p[4] == ' ' || p[4] == '\t'))
            best = p + 4; // "magic.exe deck.exe" must not swallow the argument
    if (!best) { best = cmd; while (*best && *best != ' ' && *best != '\t') ++best; }
    int len = (int)(best - cmd); if (len >= n) len = n - 1;
    memcpy(out, cmd, len); out[len] = 0;
    return len > 0;
}

static UINT WINAPI hook_WinExec(LPCSTR cmd, UINT show) {
    char tok[MAX_PATH] = "", abs[MAX_PATH] = "";
    LOGF("WinExec([%s], show=%u) caller %p", cmd ? cmd : "(null)", show,
         __builtin_return_address(0));
    if (first_token(cmd, tok, MAX_PATH) && resolve_exe(tok, abs, MAX_PATH) && is_game_exe(abs)) {
        PROCESS_INFORMATION pi;
        if (launch_game_child(abs, cmd, NULL, 0, &pi, NULL)) {
            CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
            return 33; // WinExec success is > 31
        }
        LOGF("WARN WinExec injected launch failed; falling back to the real WinExec "
             "(unfixed child beats no child)");
    }
    return o_WinExec(cmd, show);
}

static BOOL WINAPI hook_CreateProcessA(LPCSTR app, LPSTR cmd, LPSECURITY_ATTRIBUTES pa,
                                       LPSECURITY_ATTRIBUTES ta, BOOL inherit, DWORD flags,
                                       LPVOID env, LPCSTR cwd, LPSTARTUPINFOA si,
                                       LPPROCESS_INFORMATION pi) {
    char tok[MAX_PATH] = "", abs[MAX_PATH] = "";
    const char* target = app;
    if (!target && first_token(cmd, tok, MAX_PATH)) target = tok;
    LOGF("CreateProcessA(app=[%s] cmd=[%s] flags=0x%lx cwd=[%s]) caller %p",
         app ? app : "", cmd ? cmd : "", (unsigned long)flags, cwd ? cwd : "",
         __builtin_return_address(0));
    if (target && resolve_exe(target, abs, MAX_PATH) && is_game_exe(abs)) {
        if (flags & CREATE_SUSPENDED)
            LOGF("WARN caller asked CREATE_SUSPENDED for a game child; our launcher "
                 "resumes it itself, so the child will be running on return");
        if (env) LOGF("WARN caller supplied a custom environment for a game child; "
                      "inheriting ours instead so MTGFIX_* survive");
        char line[2048];
        if (cmd && cmd[0]) lstrcpynA(line, cmd, sizeof(line));
        else { line[0] = 0; append_quoted(line, sizeof(line), abs); }
        PROCESS_INFORMATION local;
        if (launch_game_child(abs, line, cwd, 0, pi ? pi : &local, NULL)) return TRUE;
        LOGF("WARN CreateProcessA injected launch failed; falling back to the real API");
    }
    return o_CreateProcessA(app, cmd, pa, ta, inherit, flags, env, cwd, si, pi);
}

// ---------------------------------------------------------- hook installation
static const char* kGameModules[] = {
    "deckdll.dll", "cardartlib.dll", "drawcardlib.dll", "cdtools.dll",
    "magsnd.dll", "magvid.dll", "statwin.dll", "manalinkinterface.dll", "gcconn.dll",
};
#define N_GAME_MODULES (sizeof(kGameModules) / sizeof(kGameModules[0]))
static HMODULE g_hookedBase[N_GAME_MODULES + 1]; // [0] = exe

struct HookSpec { const char* func; void* hook; void** orig; int display; const char* provider; };
static void hook_module(HMODULE m, const char* name) {
    HookSpec specs[] = {
        {"CreateFileMappingA",        (void*)&hook_CreateFileMappingA,        (void**)&o_CreateFileMappingA, 0, "kernel32.dll"},
        {"GetDiskFreeSpaceA",         (void*)&hook_GetDiskFreeSpaceA,         (void**)&o_GetDiskFreeSpaceA, 0, "kernel32.dll"},
        {"_spawnl",                   (void*)&hook_spawnl,                    &o_spawnl_raw, 0, "msvcrt.dll"},
        {"_spawnlp",                  (void*)&hook_spawnlp,                   &o_spawnlp_raw, 0, "msvcrt.dll"},
        {"_spawnv",                   (void*)&hook_spawnv,                    (void**)&o_spawnv, 0, "msvcrt.dll"},
        {"_spawnvp",                  (void*)&hook_spawnvp,                   (void**)&o_spawnvp, 0, "msvcrt.dll"},
        {"WinExec",                   (void*)&hook_WinExec,                   (void**)&o_WinExec, 0, "kernel32.dll"},
        {"CreateProcessA",            (void*)&hook_CreateProcessA,            (void**)&o_CreateProcessA, 0, "kernel32.dll"},
        {"ChangeDisplaySettingsA",    (void*)&hook_ChangeDisplaySettingsA,    (void**)&o_ChangeDisplaySettingsA, 1, "user32.dll"},
        {"ChangeDisplaySettingsW",    (void*)&hook_ChangeDisplaySettingsW,    (void**)&o_ChangeDisplaySettingsW, 1, "user32.dll"},
        {"ChangeDisplaySettingsExA",  (void*)&hook_ChangeDisplaySettingsExA,  (void**)&o_ChangeDisplaySettingsExA, 1, "user32.dll"},
        {"ChangeDisplaySettingsExW",    (void*)&hook_ChangeDisplaySettingsExW,  (void**)&o_ChangeDisplaySettingsExW, 1, "user32.dll"},
        {"GetDeviceCaps",             (void*)&hook_GetDeviceCaps,             (void**)&o_GetDeviceCaps, 1, "gdi32.dll"},
        {"BitBlt",                    (void*)&hook_BitBlt,                    (void**)&o_BitBlt, 1, "gdi32.dll"},
        {"StretchBlt",                (void*)&hook_StretchBlt,                (void**)&o_StretchBlt, 1, "gdi32.dll"},
        {"SetDIBitsToDevice",         (void*)&hook_SetDIBitsToDevice,         (void**)&o_SetDIBitsToDevice, 1, "gdi32.dll"},
        {"StretchDIBits",             (void*)&hook_StretchDIBits,             (void**)&o_StretchDIBits, 1, "gdi32.dll"},
        {"GetSystemMetrics",          (void*)&hook_GetSystemMetrics,          (void**)&o_GetSystemMetrics, 1, "user32.dll"},
        {"CreateWindowExA",           (void*)&hook_CreateWindowExA,           (void**)&o_CreateWindowExA, 1, "user32.dll"},
        {"SystemParametersInfoA",     (void*)&hook_SystemParametersInfoA,     (void**)&o_SystemParametersInfoA, 1, "user32.dll"},
    };
    for (size_t i = 0; i < sizeof(specs) / sizeof(specs[0]); ++i) {
        if (specs[i].display && g_mode == MODE_NATIVE) continue; // native = untouched
        // orig is published inside, before the slot is repointed (poller race)
        mtgfix_iat_hook(m, name, specs[i].func, specs[i].hook, specs[i].provider,
                        specs[i].orig);
    }
}

// Idempotent; called from DllMain, the DLL notification, and the poller.
// Strict checks inside decide what is safe to write right now.
static CRITICAL_SECTION g_applyCs;
static void apply_all_locked(const char* why);
static void apply_all(const char* why) {
    EnterCriticalSection(&g_applyCs);
    apply_all_locked(why);
    LeaveCriticalSection(&g_applyCs);
}
static void apply_all_try(const char* why) {
    // Loader-lock path only. AB-BA deadlock otherwise: the poller holds
    // g_applyCs and calls GetModuleHandleA (wants the loader lock) while a
    // LoadLibrary thread holds the loader lock and its notification wants
    // g_applyCs. Poller runs every 500 ms and MAGSND loads mid-game, so the
    // window is real. Skipping is free - the poller retries within 500 ms.
    if (!TryEnterCriticalSection(&g_applyCs)) return;
    apply_all_locked(why);
    LeaveCriticalSection(&g_applyCs);
}
static void apply_all_locked(const char* why) {
    HMODULE exe = GetModuleHandleA(NULL);
    if (g_hookedBase[0] != exe) { g_hookedBase[0] = exe; hook_module(exe, g_hostExeFile); }
    for (size_t i = 0; i < N_GAME_MODULES; ++i) {
        HMODULE m = GetModuleHandleA(kGameModules[i]);
        if (m && g_hookedBase[i + 1] != m) {
            g_hookedBase[i + 1] = m;
            char p[MAX_PATH] = ""; GetModuleFileNameA(m, p, MAX_PATH);
            LOGF("module %s present at %p (image 0x%lx, %s) [%s]", kGameModules[i],
                 (void*)m, (unsigned long)mtgfix_image_size(m), p, why);
            hook_module(m, kGameModules[i]);
        }
    }
    for (int i = 0; i < 3; ++i) {
        const InitSpec& s = kSpecs[i];
        HMODULE m = mtgfix_ieq(s.module, g_hostExeFile) ? exe : GetModuleHandleA(s.module);
        if (!m) continue;
        if (g_specBase[i] != m) { g_specBase[i] = m; InterlockedExchange(&g_specDone[i], 0); }
        if (g_specDone[i] == 3) continue;
        if (!identity_ok(m, s.module, s.fileSize)) { InterlockedExchange(&g_specDone[i], 3); continue; }
        LONG done = g_specDone[i];
        if (!(done & 1) && patch_init_entries(m, s)) done |= 1;
        if (!(done & 2) && patch_l6(m, s)) done |= 2;
        InterlockedExchange(&g_specDone[i], done);
    }
    if (HMODULE art = GetModuleHandleA("cardartlib.dll")) apply_cardart(art);
}

// ---------------------------------------------------------------------- 5. DPI
static void apply_dpi() {
    char cfg[32];
    mtgfix_cfg("MTGFIX_DPI", "display", "dpi", "auto", cfg, sizeof(cfg));
    const char* want = cfg;
    if (mtgfix_ieq(cfg, "auto")) {
        // windowed: unaware + spoof is the coherent pair (RECIPE 8.7).
        // fullscreen: only the campaign family needs awareness, and only so
        // the post-switch HORZRES reads 1024 instead of 819. magic.exe's
        // proven configuration is unaware; DECK is an unrecorded windowed
        // GDI program and stays unaware too. native: untouched.
        want = (g_mode == MODE_FULLSCREEN && host_is_campaign_family())
                   ? "permonitor" : "unaware";
    }
    LOGF("DPI: mode=%s host=%s config=%s -> %s", mode_name(), g_hostExe, cfg, want);
    if (mtgfix_ieq(want, "unaware") || mtgfix_ieq(want, "none")) {
        LOGF("DPI: leaving process unaware (1997 default; Windows virtualisation "
             "scales window and mouse together)");
        return;
    }
    // Dynamic, so the DLL still loads anywhere: per-monitor v2, then system.
    typedef BOOL (WINAPI* PFN_SetCtx)(void*);
    typedef BOOL (WINAPI* PFN_SetAware)(void);
    HMODULE u = GetModuleHandleA("user32.dll");
    PFN_SetCtx setCtx = u ? (PFN_SetCtx)(void*)GetProcAddress(u, "SetProcessDpiAwarenessContext") : NULL;
    if (setCtx) {
        void* ctx = (void*)(intptr_t)(mtgfix_ieq(want, "system") ? -2 : -4); // SYSTEM / PMv2
        if (setCtx(ctx)) { LOGF("OK DPI SetProcessDpiAwarenessContext(%s)",
                                mtgfix_ieq(want, "system") ? "SYSTEM_AWARE" : "PER_MONITOR_AWARE_V2"); return; }
        LOGF("WARN SetProcessDpiAwarenessContext failed (err %lu); trying per-monitor v1",
             (unsigned long)GetLastError());
        if (setCtx((void*)(intptr_t)-3)) { LOGF("OK DPI PER_MONITOR_AWARE (v1)"); return; }
    }
    PFN_SetAware setAware = u ? (PFN_SetAware)(void*)GetProcAddress(u, "SetProcessDPIAware") : NULL;
    if (setAware && setAware())
        LOGF("WARN DPI fell back to SetProcessDPIAware (system-aware). NOTE: system-aware "
             "FaceMaker FAILED in Oct (HORZRES 1434, still unsupported) - if the campaign "
             "misbehaves, this line is why; use mode=windowed.");
    else
        LOGF("ERROR DPI: no awareness API worked; process stays unaware. In fullscreen the "
             "819-HORZRES selector failure is expected - use mode=windowed.");
}

// ------------------------------------------------------------- 9. crash logging
static LPTOP_LEVEL_EXCEPTION_FILTER g_prevFilter = NULL;
static LONG WINAPI crash_filter(EXCEPTION_POINTERS* ep) {
    DWORD code = ep->ExceptionRecord->ExceptionCode;
    void* addr = ep->ExceptionRecord->ExceptionAddress;
    char mod[MAX_PATH] = "(unknown module)"; DWORD rva = 0;
    HMODULE m = NULL;
    if (GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                           GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                           (LPCSTR)addr, &m) && m) {
        GetModuleFileNameA(m, mod, MAX_PATH);
        rva = (DWORD)((unsigned char*)addr - (unsigned char*)m);
    }
    LOGF("CRASH unhandled exception 0x%08lx at %p = %s + RVA 0x%lx%s. "
         "Card-art calls so far: %ld. This log line plus the ones above it are the bug report.",
         (unsigned long)code, addr, mod, (unsigned long)rva,
         code == 0xC0000094 ? " (integer divide by zero - FaceMaker 0x8fcd is the catalogued one: "
                              "geometry/DPI, see GetDeviceCaps lines above)" :
         code == 0xC0000005 ? " (access violation)" : "",
         (long)g_artCalls);
    if (code == 0xC0000005 && ep->ExceptionRecord->NumberParameters >= 2)
        LOGF("CRASH access %s address 0x%08lx%s",
             ep->ExceptionRecord->ExceptionInformation[0] ? "writing" : "reading",
             (unsigned long)ep->ExceptionRecord->ExceptionInformation[1],
             g_artBuf && ep->ExceptionRecord->ExceptionInformation[1] >= (ULONG_PTR)g_artBuf &&
             ep->ExceptionRecord->ExceptionInformation[1] < (ULONG_PTR)(g_artBuf + g_artSize + 8192)
                 ? "  <-- inside/next to OUR card-art buffer (guard page?) " : "");
    return g_prevFilter ? g_prevFilter(ep) : EXCEPTION_CONTINUE_SEARCH;
}

// ---------------------------------------------------- 10. late DLLs + deferred
typedef struct {
    ULONG Flags; const void* FullDllName; const void* BaseDllName;
    void* DllBase; ULONG SizeOfImage;
} MtgDllNotification;
typedef void (CALLBACK* PFN_DllNotify)(ULONG, const MtgDllNotification*, void*);
typedef LONG (NTAPI* PFN_LdrRegister)(ULONG, PFN_DllNotify, void*, void**);
static void CALLBACK dll_notify(ULONG reason, const MtgDllNotification* d, void*) {
    if (reason != 1 /*LDR_DLL_NOTIFICATION_REASON_LOADED*/ || !d) return;
    // Loader lock is held. apply_all only does verified byte writes, IAT
    // rewires, VirtualAlloc and WriteFile - no LoadLibrary, no waiting.
    // Anything not yet relocated is refused by its strict check and retried
    // by the poller. This is the insurance for a late deckdll/cardartlib/
    // MAGSND load; static imports are already handled in DllMain.
    apply_all_try("dll-notification");
}
static void register_dll_notification() {
    HMODULE nt = GetModuleHandleA("ntdll.dll");
    PFN_LdrRegister reg = nt ? (PFN_LdrRegister)(void*)GetProcAddress(nt, "LdrRegisterDllNotification") : NULL;
    void* cookie = NULL;
    if (reg && reg(0, &dll_notify, NULL, &cookie) == 0)
        LOGF("OK LdrRegisterDllNotification (late loads patched on arrival)");
    else
        LOGF("WARN LdrRegisterDllNotification unavailable; polling thread is the late-load path");
}

struct FindMain { HWND hwnd; };
static BOOL CALLBACK find_main_cb(HWND h, LPARAM lp) {
    DWORD pid = 0; GetWindowThreadProcessId(h, &pid);
    if (pid != GetCurrentProcessId() || !IsWindowVisible(h) || GetWindow(h, GW_OWNER))
        return TRUE;
    RECT r; GetWindowRect(h, &r);
    if (r.right - r.left >= 600 && r.bottom - r.top >= 400) {
        ((FindMain*)lp)->hwnd = h; return FALSE;
    }
    return TRUE;
}

static void make_backdrop(HWND game) {
    // Opt-in only (backdrop=1): a borderless black window on the game's
    // monitor, parked directly behind it, never activated. No message pump
    // of its own - the class brush paints it; if it ever misbehaves, one
    // ini line removes it.
    WNDCLASSA wc; memset(&wc, 0, sizeof(wc));
    wc.lpfnWndProc = DefWindowProcA;
    wc.hInstance = g_self;
    wc.hbrBackground = (HBRUSH)GetStockObject(BLACK_BRUSH);
    wc.lpszClassName = "MtgRestorationBackdrop";
    RegisterClassA(&wc);
    int sw = GetSystemMetrics(SM_CXSCREEN), sh = GetSystemMetrics(SM_CYSCREEN);
    HWND b = CreateWindowExA(WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW, wc.lpszClassName, "",
                             WS_POPUP, 0, 0, sw, sh, NULL, NULL, g_self, NULL);
    if (b) {
        ShowWindow(b, SW_SHOWNOACTIVATE);
        SetWindowPos(b, game, 0, 0, sw, sh, SWP_NOACTIVATE);
        SetForegroundWindow(game);
        LOGF("backdrop: black %dx%d window behind game window %p", sw, sh, (void*)game);
    }
}

static DWORD WINAPI deferred_thread(LPVOID) {
    g_prevFilter = SetUnhandledExceptionFilter(&crash_filter);
#ifdef MTGFIX_HAVE_INJECT
    if (g_host == HOST_FACEMAKER) {
        // Hash confirmation off the loader lock (DllMain could only go by
        // size). 77 KB, read once, on our own thread.
        char exe[MAX_PATH] = ""; GetModuleFileNameA(NULL, exe, MAX_PATH);
        std::string sha;
        if (mtg::hashFile(exe, sha))
            LOGF("FaceMaker sha256 %s (%s)", sha.c_str(),
                 mtg::isOctoberFaceMakerFixture(sha)
                     ? "CONFIRMED October DPI test fixture - campaign results on "
                       "this copy don't prove a pristine install"
                 : mtg::iequals(sha, mtg::faceMakerPristineSha256())
                     ? "pristine disc binary"
                     : "neither pristine nor the October fixture");
    }
#endif
    // Single-instance trap (RECIPE 8.2): a leftover ShandalarMainClass /
    // Magic Shell window makes shandalar silently exit 0 or message the shell.
    if (g_host == HOST_SHANDALAR) {
        const char* classes[2] = {"ShandalarMainClass", "Magic Shell"};
        for (int i = 0; i < 2; ++i) {
            HWND h = FindWindowA(classes[i], NULL);
            DWORD pid = 0; if (h) GetWindowThreadProcessId(h, &pid);
            if (h && pid != GetCurrentProcessId())
                LOGF("WARN pre-existing '%s' window %p from pid %lu. Shandalar's "
                     "single-instance check may make THIS launch exit 0 silently or "
                     "message the shell (unless /1 or /MTGshell). If nothing appears, "
                     "that zombie is why.", classes[i], (void*)h, (unsigned long)pid);
        }
    }
    int warned = 0, backdropDone = 0;
    for (int tick = 0;; ++tick) {
        Sleep(tick < 120 ? 500 : 2000);
        // The backdrop window (if any) lives on this thread; without a pump
        // its WM_PAINT is never dispatched and it may never paint black.
        MSG msg; while (PeekMessageA(&msg, NULL, 0, 0, PM_REMOVE)) {
            TranslateMessage(&msg); DispatchMessageA(&msg);
        }
        apply_all("poller");
        if (tick == 6 && !warned) {
            warned = 1;
            int idx = g_host == HOST_MAGIC ? 0 : g_host == HOST_SHANDALAR ? 1 :
                      g_host == HOST_DECK ? 2 : -1;
            if (idx >= 0 && g_specBase[idx] && !(g_specDone[idx] & 1)) {
                char msg[640];
                _snprintf(msg, sizeof(msg),
                    "Magic Restoration could not apply the startup fix to %s.\n\n"
                    "The game will probably close immediately. This usually means the "
                    "game files are a different version than the one this was built for.\n\n"
                    "Details are in:\n%s", kSpecs[idx].module, g_logPath);
                LOGF("ERROR startup fix missing for %s - showing the player a plain error",
                     kSpecs[idx].module);
                MessageBoxA(NULL, msg, "Magic Restoration", MB_OK | MB_ICONWARNING);
            }
        }
        if (repaint_active() && !g_mainHwnd) {
            // Keeper fallback: the CreateWindowExA hook normally adopts
            // the main window, but if it was created before our hooks
            // landed, adopt the first window find_main_cb turns up.
            // repaint_adopt_main re-checks the big-popup criteria, so
            // FaceMaker's small owned window can never be adopted here.
            FindMain f = {NULL};
            EnumWindows(&find_main_cb, (LPARAM)&f);
            if (f.hwnd) repaint_adopt_main(f.hwnd, "deferred thread");
        }
        if (g_mode == MODE_WINDOWED && host_is_campaign_family() &&
            (!g_mainWindowPlaced || (g_backdrop && !backdropDone))) {
            FindMain f = {NULL};
            EnumWindows(&find_main_cb, (LPARAM)&f);
            if (f.hwnd) {
                if (!g_mainWindowPlaced && g_center) {
                    RECT r; GetWindowRect(f.hwnd, &r);
                    int w = r.right - r.left, h = r.bottom - r.top;
                    int sw = GetSystemMetrics(SM_CXSCREEN), sh = GetSystemMetrics(SM_CYSCREEN);
                    // Once only, and only if the CreateWindow hook missed it.
                    // Never fight the player for the window afterwards.
                    SetWindowPos(f.hwnd, g_dropTopmost ? HWND_NOTOPMOST : NULL,
                                 sw > w ? (sw - w) / 2 : r.left,
                                 sh > h ? (sh - h) / 2 : r.top, 0, 0,
                                 SWP_NOSIZE | SWP_NOACTIVATE | (g_dropTopmost ? 0 : SWP_NOZORDER));
                    LOGF("windowed: centred main window %p (%dx%d) from the deferred thread",
                         (void*)f.hwnd, w, h);
                }
                InterlockedExchange(&g_mainWindowPlaced, 1);
                if (g_backdrop && !backdropDone) { backdropDone = 1; make_backdrop(f.hwnd); }
            }
        }
    }
}

// ------------------------------------------------------------ duel geometry
// Resolved once, in DllMain, AFTER apply_dpi() (the work area must be read
// in the same logical units the unaware game will live in) and before any
// hook can fire. magic.exe only; windowed and fullscreen alike, because
// magic switches no display in either - fullscreen duel on 2026-12-11
// would have been the identical stretched desktop popup, taskbar and all,
// so there is no separate fullscreen behaviour to preserve. Native mode is
// "leave the display completely alone" and stays that way.
//
// Default is 4x3, deliberately, even though only fill has been SEEN
// running: the spoofed size is smaller than the proven desktop in both
// dimensions on any rig, the game computes its own layout from it before
// creating anything (no rect is clamped behind its back), clicks need no
// transform because the window really is the size the game thinks it is
// and Windows virtualises the mouse to match, and fill is one ini line or
// one environment variable away (MTGFIX_DUEL_ASPECT=fill, which the deep
// test uses to screenshot both in a single run). The honest unknowns, all
// visible in one screenshot each: sub-screens whose hidden controls sat at
// 800-wide coordinates inside a 2193-wide window (they may reposition on
// show, or a setup screen may simply be small in a 4:3 window too),
// metrics-centred dialogs offset toward the real top-left (duel_position=
// topleft removes even that), and the custom maximise button, which asks
// WINDOWS for the real work area and can re-stretch the window if the
// player clicks it - a player action with an obvious undo, not a trap.
static void duel_setup() {
    mtgfix_cfg("MTGFIX_DUEL_ASPECT", "display", "duel_aspect", "4x3",
               g_duelAspect, sizeof(g_duelAspect));
    mtgfix_cfg("MTGFIX_DUEL_POSITION", "display", "duel_position", "center",
               g_duelPosition, sizeof(g_duelPosition));
    if (g_host != HOST_MAGIC) return;
    int fourThree = mtgfix_ieq(g_duelAspect, "4x3") || mtgfix_ieq(g_duelAspect, "4:3") ||
                    mtgfix_ieq(g_duelAspect, "aspect");
    if (!fourThree && !mtgfix_ieq(g_duelAspect, "fill")) {
        LOGF("WARN duel_aspect='%s' is not 4x3 or fill; using 4x3", g_duelAspect);
        lstrcpynA(g_duelAspect, "4x3", sizeof(g_duelAspect));
        fourThree = 1;
    }
    if (!fourThree || g_mode == MODE_NATIVE) {
        LOGF("duel geometry: %s - magic.exe gets the real desktop and stretches "
             "its 800x600 art to fill it, taskbar over the bottom strip "
             "(the proven 2026-12-11 configuration)",
             g_mode == MODE_NATIVE ? "native mode, display untouched" : "duel_aspect=fill");
        return;
    }
    RECT wa = {0, 0, 0, 0};
    if (!SystemParametersInfoA(SPI_GETWORKAREA, 0, &wa, 0) ||
        wa.right <= wa.left || wa.bottom <= wa.top) {
        // No work area, no spoof: guessing a taskbar height is how pixels
        // end up covered anyway. Fill is proven; fall back to it loudly.
        LOGF("WARN duel geometry: SPI_GETWORKAREA failed (err %lu); falling back "
             "to fill rather than guessing", (unsigned long)GetLastError());
        return;
    }
    g_workArea = wa;
    int center = !mtgfix_ieq(g_duelPosition, "topleft") &&
                 !mtgfix_ieq(g_duelPosition, "top-left");
    g_duelRect = mtgfix_duel_rect((int)wa.left, (int)wa.top,
                                  (int)(wa.right - wa.left), (int)(wa.bottom - wa.top),
                                  center);
    LOGF("duel geometry: 4:3. Real logical desktop %dx%d, work area (%ld,%ld)-(%ld,%ld) "
         "%ldx%ld; magic.exe will be told the screen is %dx%d and its window placed "
         "at (%d,%d)%s%s. duel_aspect=fill (or MTGFIX_DUEL_ASPECT=fill) restores the "
         "stretched desktop-sized window.",
         GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN),
         (long)wa.left, (long)wa.top, (long)wa.right, (long)wa.bottom,
         (long)(wa.right - wa.left), (long)(wa.bottom - wa.top),
         g_duelRect.w, g_duelRect.h, g_duelRect.x, g_duelRect.y,
         center ? " (centred)" : " (top-left)",
         g_duelRect.clampedMin
             ? "  [work area is smaller than the 800x600 design size, so 800x600 "
               "pinned to the work-area origin: a few pixels may sit under the "
               "taskbar, which beats a sub-design layout]"
             : "");
}

// ------------------------------------------------------------------------ main
extern "C" __declspec(dllexport) void mtgfix_bootstrap(void) {}
// (Ordinal 1 via mtgfix.def. The import exists only to force the load.)

static int cfg_flag(const char* env, const char* key, int dflt) {
    char v[16]; mtgfix_cfg(env, "display", key, dflt ? "1" : "0", v, sizeof(v));
    return !(v[0] == '0' || mtgfix_ieq(v, "no") || mtgfix_ieq(v, "off") || mtgfix_ieq(v, "false"));
}

BOOL WINAPI DllMain(HINSTANCE inst, DWORD reason, LPVOID) {
    if (reason != DLL_PROCESS_ATTACH) return TRUE;
    DisableThreadLibraryCalls(inst);
    g_self = inst;
    mtgfix_log_init(inst);
    InitializeCriticalSection(&g_applyCs);
    mtgfix_config_init(inst);

    g_host = mtgfix_ieq(g_hostExeFile, "magic.exe") ? HOST_MAGIC :
             mtgfix_ieq(g_hostExeFile, "shandalar.exe") ? HOST_SHANDALAR :
             mtgfix_ieq(g_hostExeFile, "facemaker.exe") ? HOST_FACEMAKER :
             mtgfix_ieq(g_hostExeFile, "deck.exe") ? HOST_DECK : HOST_OTHER;

    char v[64];
    mtgfix_cfg("MTGFIX_MODE", "display", "mode", "fullscreen", v, sizeof(v));
    g_mode = mtgfix_ieq(v, "windowed") ? MODE_WINDOWED :
             mtgfix_ieq(v, "native") ? MODE_NATIVE : MODE_FULLSCREEN;
    // Default "both", not SPEC's example "operand": the passive entry hook
    // is what sizes/grows the buffer per call and records the real caller/
    // geometry matrix on a blind build (CARDART-EXACT 1.4 form 2, preferred).
    // Null still goes in; the patched operand does the actual fixing.
    mtgfix_cfg("MTGFIX_CARDART", "debug", "cardart", "both", g_cardartCfg, sizeof(g_cardartCfg));
    g_center = cfg_flag("MTGFIX_CENTER", "center", 1);
    g_dropTopmost = cfg_flag("MTGFIX_DROP_TOPMOST", "drop_topmost", 1);
    g_backdrop = cfg_flag("MTGFIX_BACKDROP", "backdrop", 0);
    g_spoofMetrics = cfg_flag("MTGFIX_SPOOF_METRICS", "spoof_metrics", 0);
    g_repaintFix = cfg_flag("MTGFIX_REPAINT_FIX", "repaint_fix", 1);

    if (!GetEnvironmentVariableA("MTGFIX_GAME_DIR", g_gameDir, MAX_PATH) || !g_gameDir[0]) {
        char exe[MAX_PATH]; GetModuleFileNameA(NULL, exe, MAX_PATH);
        dir_of(exe, g_gameDir, MAX_PATH);
    }
    if (!GetEnvironmentVariableA("MTGFIX_DLL", g_dllPath, MAX_PATH) || !g_dllPath[0])
        GetModuleFileNameA(inst, g_dllPath, MAX_PATH);

    apply_dpi(); // BEFORE the GetSystemMetrics logging below, and before any
                 // HWND can exist: awareness must be the first user32 opinion
                 // this process forms, not a change of mind after querying
                 // virtualised metrics (which some Windows builds cache).
    duel_setup(); // after DPI (logical units), before hooks can fire
    char exePath[MAX_PATH] = "", cwd[MAX_PATH] = "";
    GetModuleFileNameA(NULL, exePath, MAX_PATH);
    GetCurrentDirectoryA(MAX_PATH, cwd);
    LOGF("=== mtgfix attached: host=%s (%s) mode=%s cardart=%s center=%d drop_topmost=%d "
         "backdrop=%d spoof_metrics=%d repaint_fix=%d duel_aspect=%s duel_position=%s",
         g_hostExeFile, exePath, mode_name(), g_cardartCfg,
         g_center, g_dropTopmost, g_backdrop, g_spoofMetrics, g_repaintFix,
         g_duelAspect, g_duelPosition);
    LOGF("cmdline=[%s] cwd=[%s] game_dir=[%s] dll=[%s] ini=[%s] desktop logical %dx%d",
         GetCommandLineA(), cwd, g_gameDir, g_dllPath, g_iniPath,
         GetSystemMetrics(SM_CXSCREEN), GetSystemMetrics(SM_CYSCREEN));
    if (g_host == HOST_OTHER)
        LOGF("WARN unrecognised host exe; applying only generic hooks and any catalogued "
             "module fixes that show up. No DPI or display changes.");
    if (g_host == HOST_FACEMAKER) {
        DWORD sz = mtgfix_module_file_size(GetModuleHandleA(NULL));
        LOGF("FaceMaker size %lu (%s)", (unsigned long)sz,
             sz == 76288 ? "Program-root EXE, the one the campaign spawns" :
             sz == 89088 ? "FaceMaker\\ subfolder EXE - different binary, standalone "
                           "asserts on missing art; geometry hooks still apply"
                         : "UNRECOGNISED size");
        if (sz == 77312)
            // Size names it here; the deferred thread confirms the hash off
            // the loader lock, and the launcher/harness check the hash
            // before launch. Not blocked: geometry/DPI hooks are all mtgfix
            // does to FaceMaker (no byte patches), but the embedded manifest
            // makes it DPI-aware before we run, so windowed it will be an
            // unscaled 1024x768 physical window against a scaled parent and
            // fullscreen the DPI call above probably failed. That is the
            // fixture talking, not the restoration.
            LOGF("WARN FaceMaker: 77312 bytes is the October DPI-manifest test "
                 "fixture (sha256 2ba65cad...), NOT the pristine 76288-byte disc "
                 "binary - %s. Replace it with the disc original before trusting "
                 "any campaign result from this copy.",
#ifdef MTGFIX_HAVE_INJECT
                 mtg::faceMakerFixtureWarning());
#else
                 "campaign results on this copy don't prove a pristine install");
#endif
    }
    char ui[MAX_PATH];
    _snprintf(ui, MAX_PATH, "%s\\UIStrings.txt", g_gameDir);
    if (strlen(ui) >= 120)
        LOGF("WARN install path is long: %s is %u chars. A DeckDLL text-load overflow was "
             "caught on long paths in Nov (working rule: UIStrings.txt path under 128 bytes). "
             "A short path like C:\\Magic\\Program is the safe install.", ui, (unsigned)strlen(ui));

#ifdef MTGFIX_HAVE_INJECT
    {   // Point inject.hpp/common.hpp logging at this same file.
        char dir[MAX_PATH], stem[128];
        dir_of(g_logPath, dir, MAX_PATH);
        _snprintf(stem, sizeof(stem), "mtgfix-%s-%lu", g_hostExe,
                  (unsigned long)GetCurrentProcessId());
        mtg::logInit(dir, stem);
    }
#endif

    apply_all("dllmain");        // byte patches + IAT rewires, pre-initializer
    register_dll_notification();
    HANDLE t = CreateThread(NULL, 0, &deferred_thread, NULL, 0, NULL);
    if (t) CloseHandle(t);
    LOGF("=== mtgfix DllMain done; game initializers run next. Exit code 1 is normal "
         "for these games; a clean exit 0 right now would mean the startup gate.");
    return TRUE;
}
