# Adversarial review — MTG Restoration v1 (Dec 11, 2026)

Scope: `src/common.hpp inject.hpp launcher.cpp fixdll.cpp patches.hpp`, truth =
SPEC.md + research/RECIPE.md, BOOTSTRAP.md, CARDART-EXACT.md. Blind build; nothing
here was run on Windows. Clean rebuild after fixes: `rm -rf build && ./build.sh`
(build.sh has no `clean` verb) — zero warnings in `src/`, both binaries i686,
`mtgfix_bootstrap` verified export ordinal 1 by objdump. (`--tests` currently
fails to link: tests/test_main.cpp has no `main` yet — parallel work, untouched.)

## Fixed bugs

### Critical / high

1. **IAT hooking would AV in DllMain on a single-thunk-array image** (`patches.hpp`).
   `nameRva = OriginalFirstThunk ? OFT : FirstThunk` — after binding, FirstThunk
   holds *addresses*, so name matching dereferenced `base + 0x75xxxxxx`. Whether
   the 1997 binaries have OFT is **not recorded anywhere in the research** (grep:
   no mention), and mid-90s linkers did emit OFT=0. Fixed: OFT=0 now matches by
   bound address (`GetProcAddress` on the named provider, which resolves
   kernel32→KernelBase forwarders to exactly what the loader bound); every
   thunk/name RVA dereferenced must lie inside SizeOfImage (one rule that also
   skips our own prepended payload descriptor, which lives past SizeOfImage);
   descriptor/thunk counts capped. Hook specs now carry their provider DLL
   (note `GetDeviceCaps` = gdi32, `_spawn*` = the game's own msvcrt.dll).
2. **AB-BA deadlock: loader lock vs `g_applyCs`** (`fixdll.cpp`). The poller holds
   `g_applyCs` and calls `GetModuleHandleA` (wants loader lock); a `LoadLibrary`
   thread holds the loader lock and its DLL notification wanted `g_applyCs`.
   Poller every 500 ms, MAGSND loads mid-game — the window is real. Notification
   path now `TryEnterCriticalSection` and skips; the poller retries ≤500 ms later.
3. **Hook could be called through a still-NULL original** (`patches.hpp`/`fixdll.cpp`).
   The slot was repointed first, `o_*` assigned after `mtgfix_iat_hook` returned.
   Harmless in DllMain, a real race on the poller path with the game running.
   Original is now published before the slot write.
4. **IAT slot `VirtualProtect(PAGE_READWRITE)` stripped X** from the page. If a
   1997 IAT shares a page/section with code and another thread is executing it
   (poller path), that's an NX fault. Now VirtualQuery first, preserve execute.
5. **Card-art: a transient pre-relocation deferral permanently flipped modes, and
   nothing retried at call time** (`fixdll.cpp`). `art_patch_operand` returned 0
   for both "refused" and "not relocated yet"; in operand-only mode the first
   deferral switched config to `detour` for the life of the process. Worse, in
   `both` mode a deferred operand meant the passive detour let the original run
   with null output into the unpatched 1997 scratch — the exact overflow, if the
   scaler ran before the next poller tick. Now: -1 = deferred (retry, no mode
   flip, no reloc scan), and the detour retries the operand patch on the first
   null-output call (relocation certainly complete then), substituting our
   buffer for that call if it still fails.

### Medium

6. **DPI awareness was set after querying virtualised metrics.** DllMain logged
   `GetSystemMetrics(SM_CXSCREEN/CYSCREEN)` before `apply_dpi()`. Awareness
   should be the first user32 opinion the process forms; some builds cache
   virtualisation state on first query. `apply_dpi()` moved before all metrics
   logging (the log line now also shows the post-DPI numbers, which is what we
   actually want in a bug report).
7. **Uncommenting the shipped ini's own examples broke config.** `GetPrivateProfileStringA`
   keeps trailing comments; `; dpi=auto ; auto, permonitor...` uncommented
   verbatim gave `dpi="auto ; auto, p"` — neither `auto` nor `unaware`, so
   `apply_dpi` forced PMv2 on *every* host, including magic.exe. `mtgfix_cfg`
   now cuts whitespace-introduced `;`/`#` comments, trims, drops quotes.
8. **Child argv quoting was naive** (`append_quoted`: `"%s"`). Embedded quote or
   trailing backslash (read by the child CRT as an escaped closing quote)
   silently merged argv. Now uses inject.hpp's full MSVC `quoteArg`.
9. **`first_token` took the *last* `.exe`** in an unquoted command line, so
   `magic.exe deck.exe` resolved to the whole string. Now first qualifying `.exe`
   (a path like `C:\Games.exe\magic.exe` still works: the first `.exe` is
   followed by `\`, not space/end).
10. **Environment block was unsorted** (MTGFIX_* appended after the inherited
    block). CreateProcess documents name-sorted, case-insensitive; NT lookup is
    linear in practice, but this is the one channel every fix is configured
    through. Now sorted (`=C:` drive entries first naturally).
11. **`--setup-shortcut` baked `--mode` into shortcut args** (known flag): removed.
    Shortcuts are now `<target> --yes`; the ini/menu mode rules, so changing mode
    later actually does something.
12. **Backdrop window had no message pump** — created on the deferred thread,
    which only slept, so WM_PAINT was never dispatched and it might never paint
    black. Deferred loop now drains its own queue each tick.

### Low / diagnostic

13. `ChangeDisplaySettingsExW` was the one unhooked member of the family; added
    (no 1997 caller catalogued, but a stray import shouldn't switch the desktop
    out from under windowed mode).
14. `GetSystemMetrics` spoof logged uncapped, every call. Capped at 16.
15. Legacy `_snprintf` truncation need not NUL-terminate: log line and child
    command buffer now force termination (the log path could `strlen` past the
    buffer).
16. inject: `GetLastError` for a failed import-directory write was read *after*
    the protection-restore call could clobber it; captured first. TLS directory
    on a target now logged (originals have none; callbacks could run game code
    around our DllMain).
17. common: log-dir write probe was a shared name opened share-mode 0 — a second
    process initialising simultaneously would conclude the folder was unwritable
    and silently log to %TEMP%. Probe is pid-unique now.

### Decision: spawn failure = `-1`, no unfixed fallback (documented at the site)

The catalogued `_spawnl(_P_WAIT, Facemaker.exe, path, "/S", NULL)` caller tests
exactly -1, so -1 is a state the 1997 code was written to handle. An unfixed
FaceMaker is not: in windowed mode it really switches the desktop, and at any
DPI above 100% its unaware HORZRES (819 at 125%) misses the {640,800,1024}
selector and idiv-crashes — and `_P_WAIT` hands the campaign that crash code,
which is != -1, i.e. "the portrait succeeded", with the shared section unwritten
and the desktop left switched for the rest of the session. A clean -1 plus a loud
log line beats a lying success. WinExec/CreateProcessA keep their unfixed
fallback deliberately: their targets are the init-gated EXEs, whose unfixed
failure is a clean exit 0, and their callers aren't catalogued to handle failure.

## Remaining risks (not fixed — need Windows evidence or a bigger call)

- **Initializer order is loader behaviour, not a contract** (BOOTSTRAP §1.7).
  Descriptor 0 + no game-graph deps got us first repeatedly in October, but if a
  Win11 build ever initialises a game DLL first, deckdll latches failed init.
  The logs will show it (patch lines after game activity); no canary was added.
- **mtgfix.dll imports USER32/GDI32**, so those initialise before our DllMain.
  That's fine and needed (DPI), but `SetProcessDpiAwarenessContext` under the
  loader lock is unproven here — if it fails, the log says so and windowed mode
  is the answer. Same for `LdrRegisterDllNotification`/`CreateThread` in DllMain
  (standard, not waited on, but blind).
- **DllMain does real file I/O** (log create, ini reads, `mtg::logInit` probe,
  module file sizes). No LoadLibrary, no waiting, no MessageBox — but it is more
  than BOOTSTRAP's "only byte patches + IAT rewires". Judged acceptable; first
  thing to trim if attach ever hangs.
- **Poller-path byte patching is not thread-safe.** If notification+DllMain both
  miss a module, the poller memcpy's an 8-byte detour / 13-byte stub while the
  game may be executing that entry. Static imports (the catalogued case) are
  patched in DllMain with no game thread running; the race only exists in the
  already-degraded path. Suspend-threads patching was not worth the complexity.
- **Hook stack use**: `mtgfix_log` ≈2.3 KB of stack plus vsnprintf. Research
  warns the MPS decoder switches to a small fixed data stack; no catalogued hook
  is reachable from decoder callbacks, but the scaler detour + logging is the
  closest. If card art crashes weirdly, check stack first.
- **`IsBadReadPtr`** on the scaler header (can trip guard pages); header is
  game-supplied and trusted in practice.
- **Log spam on persistent failure**: a refused L6/init/card-art site re-logs
  every poller tick (500 ms for a minute, then 2 s). Bounded-ish (~MBs/hour),
  and arguably what you want in a first bug report. Cap after first Windows run.
- **Two loggers, one file, two locks** (mtgfix CS vs common SRW): lines can
  interleave when inject logging races a hook log. Cosmetic.
- **Crash filter** is installed on the deferred thread ~immediately, but the
  game's CRT may install its own later and override us. **Init-failure
  MessageBox** at ~3.5 s will usually lose the race with the game exiting 0;
  the log is the real report.
- **Aspect-scaling request is a persistent system setting**, not restored after
  the run, and applied for duel too (the shell can launch the campaign). Drivers
  may ignore/own it. Logged either way; decide after seeing it on a real panel.
- **Launcher display restore only happens if the launcher lives.** Closing its
  console mid-game (or `--no-wait`) leaves the desktop wherever the game left it.
- **Fast-exit heuristic**: exit 0/1 in <3 s returns 3 with the "fix probably did
  not apply" message — also fires on a legit single-instance handoff or a very
  fast quit. Wording is a hint, not a verdict; fine for v1.
- **Child launch fidelity**: `bInheritHandles=FALSE` and no STARTF_USESHOWWINDOW
  (WinExec's show command is dropped; child gets SW_SHOWDEFAULT). FaceMaker
  communicates by named shared section, so no catalogued need — but it is a
  difference from CRT `_spawnl` if a child ever misbehaves.
- **Ordinal imports of hooked APIs are invisible** (name/address matching only);
  catalogued tables import these by name (COMCTL32 #17 is the ordinal one).
- **`_spawnl` failure doesn't set errno**; caller tests -1 only. `_P_OVERLAY`
  is emulated as wait+ExitProcess. `HOST_OTHER` (e.g. manalink) still gets
  windowed-mode ChangeDisplaySettings no-ops despite the "no display changes"
  log line — judged desirable, log line is slightly wrong.
- **Windowed centring is primary-monitor, logical units**; every big popup is
  re-centred at creation (never fought afterwards). HORZRES spoof applies to all
  DCs incl. a hypothetical printer DC (documented in code, none catalogued).

## Checked OK

- **Self-hook recursion (the flagged question): no.** `hook_module` is only ever
  called on the EXE and the named game DLLs — never on mtgfix.dll. inject.hpp
  compiled into mtgfix calls `CreateProcessA` through mtgfix's *own* IAT
  (verified in the built DLL's kernel32 imports), so our child launches cannot
  intercept themselves. Same for the backdrop's `CreateWindowExA` and the
  centring code's `GetSystemMetrics` — the latter deliberately reads real,
  unspoofed metrics. Do not "simplify" by hooking all modules.
- **Prepend-import** vs BOOTSTRAP §1, step by step: PE32/I386, bound imports and
  non-zero descriptor TimeDateStamp refused, descriptor cap, RVA→offset via
  sections (headers 1:1), EBX→PEB+8 real base (32-bit host, CONTEXT_INTEGER,
  no hardcoded 0x400000), remote header identity + import-dir equality verified
  before and again before the write, 64 KiB RW block at first 64 KiB boundary
  past SizeOfImage, 64 tries, refuses ≥0x70000000, payload = ours + verbatim
  originals + zero terminator, lookup/IAT `{IMAGE_ORDINAL_FLAG32|1, 0}`,
  absolute ASCII DLL path (short-path rescue, quote refused), directory
  `{payloadRVA, descriptorBytes}`, protection restored, readback compared,
  suspended child terminated on any failure, `ResumeThread == -1` checked.
  Import-dir Size = descriptor bytes only, as proven. Wow64: launcher is i686,
  so plain GetThreadContext on a 32-bit child is correct; `_WIN64` is a hard error.
- **Patch tables vs research, exact**: init magic 0x3c36b/0x3c6bc, shandalar
  0x40a29/0x40d7a, deckdll 0x14119/0x1446a; `31 C0 C3` and the 13-byte
  `8B 44 24 04 C7 00 00 28 40 00 31 C0 C3` (*out=0x402800, cdecl, plain `ret`
  is correct — caller cleans); verify `55 8B EC` first. L6 imm32s 0x92f2f /
  0x636ca / 0x30b1a (call−10, opcode call−11), calls 0x92f39/0x636d4/0x30b24,
  IAT slots 0x541914/0x55b93c/0x252894 (not the historical 0x2528c8),
  0x08000000→0x08000002, strict operand check doubles as relocation proof, pure
  unique-pattern finder cross-checks. Card art `C7 45 08` at 0x81ce, operand
  0x81d1 was base+0xAD498, entry 0x807f `55 8B EC B8 60 50 00 00`, file sizes
  1700864/1852416/355840/139264, FaceMaker 76288 vs 89088. Launcher SHA-256s
  spot-checked against RECIPE §1/CARDART-EXACT §2.1.
- **Relocation timing**: init/L6 bytes contain no absolute addresses; L6 and
  card-art operand checks require post-relocation values, so a pre-relocation
  attempt defers instead of being corrupted by a later HIGHLOW fixup. Reloc-scan
  fallback can't fire pre-relocation on a rebased image (values are
  preferred-base form, zero candidates).
- **Detour**: 8 displaced bytes are position-independent, E9 rel32 both ways
  (mod-2^32 arithmetic is correct across the whole 32-bit user space), 3 NOPs,
  icache flush via patch helper. 8-DWORD cdecl forwarding: caller pushed 4,
  a5–a8 read caller stack (readable), original ignores extras, detour cleans
  its 32, caller cleans its 16, EAX preserved.
- **`_spawnl` varargs ABI**: `(int, const char*, const char*, ...)`, argv[0]
  included, NULL-terminated rebuild bounded at 32, `_P_WAIT` returns the exit
  code (crash codes != -1 pass through as the CRT would), `_P_NOWAIT` returns
  the process handle and closes only the thread handle. Exit code 1 treated as
  normal everywhere; launcher 0/1 vs crash-meaning table sane.
- **Hook signatures**: ChangeDisplaySettings A/W/ExA (+ExW now), GetDeviceCaps,
  GetSystemMetrics, CreateWindowExA (12 args), GetDiskFreeSpaceA caps keep
  total ≥ free and 32-bit math unwrapped, CreateFileMappingA backstop is exact
  (`0x08000000` + real file handle; the 12 correct `0x08000004` calls untouched),
  WinExec success >31, CreateProcessA custom env/suspended warnings.
- **UCRT in a 1997 process: fine, and actually the right call.** `-static`
  still imports `api-ms-win-crt-*` (llvm-mingw's CRT is UCRT; static covers
  libgcc/libstdc++). On Win11 those are SysWOW64 system components resolved by
  ApiSet regardless of the host EXE's age/manifest — and crucially mtgfix does
  **not** import msvcrt.dll, so it can't collide with the game's own 1997
  MSVCRT.DLL in Program\. `real_spawnv`'s `GetModuleHandleA("msvcrt.dll")`
  therefore gets the game's CRT, as intended. mtgfix does carry a TLS directory
  (mingw/libstdc++), but as a static import the loader handles it; an earlier build's TLS
  crash was a guarded local static in an MSVC TLS callback, and there are no
  guarded local statics or iostream in the DLL. Plain globals, constant init.
- **Loader lock**: no LoadLibrary, MessageBox, or waiting in DllMain (MessageBox
  is deferred-thread only); `GetModuleHandleA` under the lock is recursive-safe;
  deferred thread created but never waited on; DisableThreadLibraryCalls set.
- **Env/config plumbing**: MTGFIX_* set by launcher, `__COMPAT_LAYER`/`__COMPAT_TEXT`
  dropped, children inherit (so mode/log dir propagate and parent/child geometry
  stays coherent), env wins over ini in the DLL, cardart default `both`.
- **Display restore**: capture all attached displays, stage CDS_NORESET
  (+CDS_SET_PRIMARY), apply once, verify, retry, registry fallback last; runs on
  crash and launch-failure paths too. Game never uses CDS_UPDATEREGISTRY, so no
  persisted damage to undo.
- **Baseline discipline**: nothing writes game files; only registry touch is
  deleting HKCU `Manalink` when exactly `"on"`; SaveGame creation + write probe
  only. Hash check is warn-not-block with byte verification in the DLL as the
  real gate.
