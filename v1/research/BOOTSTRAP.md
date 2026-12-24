# Bootstrap / launcher design for the clean v1 rewrite

Source: read-only audit mirror `audit-2026-12-11/` (paths below are relative to
`audit-2026-12-11/repo/` unless noted), plus `audit-2026-12-11/notes-B-code.md`.
Anything not in the mirror is labelled **unverified / general Win32 knowledge**.
Nothing here was tested in this pass.

## Recommendation up front

**Keep the earlier prepend-import bootstrap, stripped to ~150 lines, and throw away
everything around it.** It is the only mechanism in the repo *proven on the exact
binaries* (campaign host reached original initializers/window registration on
Win11), it needs no shellcode, no remote thread, no RWX memory, no entry-point or
context patching, and it puts our DLL in control at the one moment that solves
every timing problem at once: all static modules mapped, relocated and IAT-bound,
no game initializer or WinMain code run yet. The "simpler" alternatives are each
simpler only on paper — details in §3. Proxy `winmm.dll` is the credible fallback
if a launcher EXE ever becomes the problem (e.g. double-click-the-original-EXE
requirement), not the path for this release.

Shape of v1:

- `launcher.exe` (small; x86 is simplest — see §2.4): hash-check targets,
  `CreateProcessW(CREATE_SUSPENDED)`, prepend-import our DLL, resume, exit
  (or wait and report exit code). No job object, no child restriction, no
  shared-memory ticket, no attestation, no stage holds.
- `fix.dll` (x86): in `DllMain(PROCESS_ATTACH)` do *only* byte patches + IAT
  rewires + `LdrRegisterDllNotification` for late loads (MAGSND), then return.
  Defer anything heavy (window/presentation, file I/O, threads) to the first
  hooked API call. Config via an INI next to the DLL or one environment variable
  set by the launcher — no IPC channel needed.

## 1. How the prepend-import bootstrap works, step by step

Code: `src/loader/import_bootstrap.hpp` (`install()`, ~30 lines of substance),
`src/loader/suspended_process.hpp`, driven by
`src/loader/campaign_bootstrap_host.cpp` (~lines 285–310), DLL side
`src/loader/campaign_bootstrap_runtime.cpp:275-333`. Audit summary:
`notes-B-code.md` headline + §1/§5 ("the best idea in the repo", salvage ~250
lines including PE parse).

It is **not** a custom PE loader. Windows' loader maps, relocates and binds
everything; we only edit one data-directory entry in the suspended image.

1. **Parse the EXE from file bytes, host-side** (`mtg_bootstrap::Image`).
   Validates PE32/I386, sections, `NumberOfRvaAndSizes == 16`, and — important
   preconditions — **no bound-import directory**, and in `imports()` every
   descriptor has `Name && FirstThunk && !TimeDateStamp` (unbound). Returns the
   original `IMAGE_IMPORT_DESCRIPTOR` array (terminator excluded, cap 128).
   The host additionally hash-pins the file and refuses TLS / load-config /
   delay-import / COM directories on originals (`campaign_bootstrap_host.cpp`
   module loop) — those refusals passing is our evidence the originals have
   none of them (§4).
2. **`CreateProcessW` suspended** on the real, byte-identical EXE, cwd = game
   dir, command line `"…\shandalar.exe" /1`. The earlier flags:
   `CREATE_SUSPENDED|EXTENDED_STARTUPINFO_PRESENT|CREATE_UNICODE_ENVIRONMENT`
   (GUI channel variant) plus a creation-time job, child-process restriction
   and an exact inherited-handle list (`suspended_process.hpp`). **v1 needs
   only `CREATE_SUSPENDED`** (plus `CREATE_UNICODE_ENVIRONMENT` if we pass a
   custom environment). The job/restriction actively break the product
   (conhost, FaceMaker — §2).
   At this point the kernel has mapped the EXE image and ntdll and created the
   initial thread suspended *before* loader initialization: no imports
   resolved, no game DLLs mapped, no code of ours or theirs has run.
3. **Find the actual image base** (`imageBase()`): x64 host calls
   `Wow64GetThreadContext` on the suspended thread; `EBX` points at the 32-bit
   PEB, `*(EBX+8)` is `PEB.ImageBaseAddress`, read via `ReadProcessMemory`.
   Then identity-checks the remote DOS/NT headers against the parsed file
   (signature, machine, `SizeOfImage`, entry RVA). Don't hardcode `0x400000`
   even though that is what was always observed (§4) — this read is 5 lines.
4. **Allocate the new import table beyond the image** (`install()`):
   first 64 KiB boundary at/after `base + SizeOfImage`, then
   `VirtualAllocEx(MEM_RESERVE|MEM_COMMIT, 65536, PAGE_READWRITE)`, stepping
   +64 KiB up to 64 tries, refusing addresses ≥ `0x70000000`. Note the payload
   is **outside `SizeOfImage` and `SizeOfImage` is never changed** — the
   descriptor RVAs are simply `payloadAddress - base`, and the Windows loader
   happily follows import-directory RVAs past the declared image size. This is
   the one undocumented-ish behaviour the trick relies on, and it is proven
   here on Win11 builds 26200.9974 / 26300.9457
   (`docs/PRIVATE-COMPLETION-CHECKPOINT-2026-11-26.md`).
5. **Build the payload** (single `WriteProcessMemory` + readback):
   - `(n+2)` descriptors: **ours first**, then a verbatim copy of the original
     `n`, then the zero terminator (the buffer is zero-initialised);
   - our descriptor: `OriginalFirstThunk` → lookup table, `FirstThunk` → IAT,
     `Name` → **absolute ASCII path** of the fix DLL (so no DLL-search-order,
     cwd or PATH dependence; the earlier code enforces `X:\…`, printable ASCII, no quote);
   - lookup and IAT are each 8 bytes: `IMAGE_ORDINAL_FLAG32 | 1`, then 0.
     I.e. we import **ordinal 1** of our DLL — a dummy no-op export
     (`campaign_bootstrap_import`, `/EXPORT:…, @1`,
     `campaign_bootstrap_runtime.cpp:275`). By-ordinal avoids a hint/name
     entry; the import exists only to force the load.
6. **Repoint the import directory**: compute the address of
   `DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT]` in the remote headers
   (`base + e_lfanew + offsetof(OptionalHeader) + offsetof(DataDirectory) +
   8*1`), verify it still equals the file's value, `VirtualProtectEx` to
   `PAGE_READWRITE`, write `{payloadRVA, descriptorBytes}`, restore the
   original protection. Comment in the source, and the whole point: *"No code
   bytes, contexts, entrypoint, SizeOfImage or file data are changed."*
7. **`ResumeThread`.** The normal loader now maps every static dependency,
   applies relocations, binds all IATs (including our one ordinal), and runs
   initializers in dependency/descriptor order — our DLL first in practice,
   since it is descriptor 0 and depends on nothing in the game graph.
   Evidence this ordering held: in the runtime's `DllMain`, `GetModuleHandleW`
   finds all five original modules already mapped
   (shandalar.exe, deckdll.dll, drawcardlib.dll, cardartlib.dll, cdtools.dll —
   `campaign_bootstrap_protocol.hpp:167`), while a code comment warns
   *"GetProcAddress on an uninitialized game DLL can execute its initializer"*
   — i.e. game DLLs mapped + bound but **not yet initialized** when our
   `DllMain` runs. (Descriptor-order initialization is loader behaviour, not a
   documented contract — **unverified** as a guarantee; it is what the exact
   binaries demonstrably did, repeatedly. If we want belt-and-braces, our DLL
   can assert a canary, e.g. that a game DLL's known post-DllMain global is
   still zero, and log rather than die.)
8. **What the earlier implementation did next, and v1 must not:** the DLL blocked under the loader
   lock polling a shared-memory flag (`while (release != 1) Sleep(1);`) while
   the x64 host attested every code/writable byte and IAT slot of five modules,
   applied edits, and released stages one at a time (`notes-B-code.md`). It
   worked mechanically — polling `Sleep` in `DllMain` while another *process*
   does the work does not deadlock — but it buys nothing for v1. Our DLL can
   apply the same patches itself, in-process, in milliseconds.

### Why the timing is exactly right for the known fixes

- **Init/identity fix** (13 bytes; magic RVAs `0x3c36b/0x3c6bc`, shandalar
  `0x40a29/0x40d7a`, deckdll `0x14119/0x1446a` — `docs/PHASE1-INIT-CONTRACT.md`,
  `src/loader/init_admission.hpp`, `tools/phase1_init_code.cpp`): the settings
  routine is called from the *application entry* (WinMain at VA `0x5500d0`
  magic / `0x4ca090` shandalar; settings call `0x4ca156` in shandalar), after
  CRT startup, regardless of command line on a fresh start
  (`docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md`). Both EXEs' CRT initializer
  tables are all null pointers (same doc) — nothing game-owned runs before
  WinMain except DLL initializers. Patching in our `DllMain` is comfortably
  early.
- **L6** (`CreateFileMappingA` with `flProtect = 0x08000000` SEC_COMMIT alone →
  NULL; fix `0x08000002`): exactly three static sites — magic VA `0x492f39`
  (immediate at `0x492f2f`), shandalar `0x4636d4`, deckdll preferred VA
  `0x10030b24` (immediate RVA `0x30b1a`); twelve already-correct
  `SEC_COMMIT|PAGE_READWRITE` calls must be left alone
  (`docs/LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md`, `docs/PHASE1-L6-MAPPING.md`,
  `docs/L6-CHECK-CAPTURE-2026-10-10.md`, `docs/DEVELOPER-TOOLS.md`). First
  exercised loading menu art after the init gate — again, long after our
  `DllMain`. Patch the three immediates directly; no API hook needed.
  Caveat from the docs: duel sites live-verified (five mappings), the campaign
  site installed but **never actually exercised**
  (`docs/CAMPAIGN-OBSERVATION-2026-10-16.md`).
- **Card-art scaler / presentation hooks**: CardArtLib and DrawCardLib are
  static imports, so they are mapped and patchable in our `DllMain` — but note
  DrawCard's *initializer* already makes its first image request
  (`docs/PRIVATE-COMPLETION-CHECKPOINT-2026-11-26.md`). Hooks that must observe
  initializer-time drawing/palette work therefore need the prepend timing (or
  equivalent); a late proxy DLL may miss them (§3c). Whether v1's presentation
  layer actually needs initializer-time interception is **unverified** — the
  original initializers completed naturally under observation.
- **Late loads**: MAGSND.DLL is loaded by name (`"magsnd"`, ordinal exports) at
  runtime, not a static import; the earlier code used `LdrRegisterDllNotification` to
  hook its IAT before its `DllMain` (`notes-B-code.md` §1,
  `campaign_sound_child.hpp` — not in mirror). Keep that one mechanism if
  sound needs touching; it is ~40 lines.

## 2. Pitfalls they actually hit, and what v1 does instead

Most PHASE3 pain was **authored-tooling defects, not game defects** — the docs
say so themselves. The transferable lessons:

1. **TLS / pre-CRT C++** (`docs/PHASE3-LAUNCH-CHANNEL-TLS-DIAGNOSIS-2026-11-07.md`):
   an authored dependency's TLS callback touched a function-local static with a
   destructor; the compiler's thread-safe-init guard called
   `_Init_thread_header` → `EnterCriticalSection` on a CRT lock that CRT startup
   hadn't initialised yet → AV in SysWOW64 ntdll, exit `0xC0000005`. Fix
   recorded: constant-initialised, trivially-destructible storage for anything
   reachable pre-CRT; never a guarded local static in a TLS callback.
   **v1 rule:** the originals have no TLS directory at all (§4) and our DLL
   needs no TLS callback — don't add one. In `DllMain`, still avoid guarded
   local statics, iostream, exceptions across the boundary, and anything that
   loads another DLL. Plain globals + Win32 calls only.
2. **Resolver prefix / static CRT late-binding**
   (`docs/PHASE3-RESOLVER-PREFIX-2026-11-07.md`): their default-deny
   `GetProcAddress` hook admitted five lookups, then the sixth was the MSVC
   14.29 static CRT itself late-binding `InitializeCriticalSectionEx` (plus
   FLS APIs, `vcruntime/winapi_downlevel.cpp`) from KernelBase — unadmitted
   provider, run rejected. Pure allowlist self-harm. **v1:** default-allow;
   never hook `GetProcAddress` globally. If we statically link the CRT (`/MT`,
   as they did), expect our own CRT to `GetProcAddress` system APIs during
   startup and let it.
3. **Host stack overflow** (`docs/PHASE3-HOST-STACK-DIAGNOSIS-2026-11-08.md`):
   `*s = {}` on a 586,968-byte shared capture struct materialised two full
   stack temporaries (1,174,032 bytes requested vs 1 MiB reserve) →
   `0xc00000fd` before child creation. Fix: `ZeroMemory` the mapped
   destination directly. **v1:** no giant shared structs exist; just don't
   value-initialise large structs by assignment. (Separate, real, game-side
   stack issue: the MPS decoder switches to a small fixed data stack, and
   The earlier refill/read bridges exist because its heavy C++ file hooks
   couldn't run on it — whether native MSVCRT reads need any bridge was never
   tested, `notes-B-code.md` §1. v1 implication: keep any hook reachable from
   decoder callbacks tiny and allocation-free, and test native first.)
4. **Console + child restriction**
   (`docs/PHASE3-CONSOLE-STARTUP-DIAGNOSIS-2026-11-07.md`): a console fixture
   created `CREATE_NO_WINDOW` under `PROCESS_CREATION_CHILD_PROCESS_RESTRICTED`
   still needs `conhost.exe`; KernelBase's internal launch got `0xC000049D`,
   initializer returned FALSE, process exited `0xC0000142` before any owned
   callback. Their fix was `DETACHED_PROCESS` for the fixture. The games are
   GUI subsystem (host asserts `Subsystem == 2`), so conhost isn't in play —
   but the general lesson stands: **child restriction breaks ordinary Windows
   startup and the game's own children. v1 drops the job, the restriction and
   the handle list entirely.**
5. **Launch channel** (inherited handle + shared-memory ticket + environment):
   existed to pass a pinned, read-only, owner-verified ticket and to police
   `__COMPAT_LAYER` (`src/loader/child_environment.hpp` can omit exactly that
   one variable; the campaign host instead *refused* to launch if it was
   present). **v1:** no ticket. Decide the `__COMPAT_LAYER` question
   deliberately though — if a user (or Windows' own compatibility database)
   applies shims, behaviour changes under us. Simplest sane default: inherit
   the environment untouched, log `__COMPAT_LAYER` if present. Stripping it is
   a one-function job if testing shows shims hurt; `child_environment.hpp` is
   salvageable for that, minus the ceremony.
6. **Relocation timing false positive** (`docs/L6-CHECK-CAPTURE-2026-10-10.md`):
   at `LOAD_DLL_DEBUG_EVENT`, deckdll (actual `0x01090000`, preferred
   `0x10000000`) still contained preferred-base operands; their checker
   expected post-relocation values and rejected a healthy image. **v1:** we
   patch in `DllMain`, after relocation, so expected-bytes checks must use
   *relocated* expectations for any field with a HIGHLOW entry — or, simpler,
   check only bytes that are never relocated (opcodes, the L6 immediate
   `0x08000000`, init-fix entry bytes) plus the file hash up front. This is the
   one real lesson buried in `live_image.hpp`/`code_edit.hpp`: those files
   attest entire images byte-for-byte against file+relocations, reject tampered
   plan objects, cap edits at 32 sites, refuse edits partially covering a
   relocation word, require `PAGE_EXECUTE_READ` targets, write via temporary
   `PAGE_READWRITE`, restore, `FlushInstructionCache`, re-attest. v1 keeps the
   last five behaviours (they're ~30 lines and correct) and the
   "don't partially cover a relocation word" check as a design-time rule for
   our fixed patch table; the whole-image attestation goes.
   Note `live_image.hpp` also requires code ranges to be exactly
   `PAGE_EXECUTE_READ` — which is why the DrawCard `MPS_CODE` checkpoint was
   rejected (§4). Our patcher must not assume RX; read the actual protection
   and restore whatever it was.
7. **Loader-lock discipline** (from the runtime source, §1.7–1.8): don't call
   `GetProcAddress` on uninitialized game DLLs (can run their initializer
   re-entrantly), don't `LoadLibrary`, don't create-and-wait on threads, don't
   do window/GDI work in `DllMain`. The earlier code resolved game exports host-side from
   parsed PE files; v1 can do the same from the patch table (we know every RVA
   we need) or defer resolution to first use.
8. **ASCII absolute path**: `install()` rejects non-ASCII DLL paths. A player
   install under a non-ASCII username/folder would fail. The import name is an
   ANSI string the loader converts via the system code page, so the honest v1
   options are: encode with `WideCharToMultiByte(CP_ACP)` and fail clearly if
   lossy, or use the 8.3 short path (`GetShortPathNameW`) as fallback.
   **Unverified** in the mirror — flagged as a real shipping edge case.
9. **Path length**: DeckDLL has a 128-byte `UIStrings.txt` path buffer; the host
   refused install paths ≥128 chars (`notes-B-code.md` §1). Keep that check in
   the launcher with a human error message.

### 2.4 Host bitness

Earlier implementation: x64 host, x86 DLL, hence `Wow64GetThreadContext` and `uintptr_t` care
throughout. A **32-bit launcher** is simpler for v1: plain `GetThreadContext`,
all addresses `DWORD`, and — decisive for §5 — the *same* inject code compiles
into both launcher and fix DLL for child processes. Cost: none that matters
(launcher does no heavy work). Either way the fix DLL is x86, `/MT` so no
redistributable hunt.

## 3. Alternatives, honestly assessed

Constraints that decide this: (i) patches must land before WinMain's settings
routine and before menu-art L6 — easy; (ii) deckdll.dll patches (init + L6)
require acting *after* a non-EXE module is mapped; (iii) card-art/presentation
hooks may want initializer-time presence; (iv) children (FaceMaker) must be
covered; (v) unsigned binaries, a fixed deadline, one developer.

### (a) `CreateRemoteThread` + `LoadLibraryA` into the suspended process — reject

Textbook injection, and the textbook version doesn't work here without extra
machinery (**general Win32 knowledge, not mirror-tested**): a
`CREATE_SUSPENDED` process has only the EXE and ntdll mapped — kernel32 isn't
loaded, so there is no `LoadLibraryA` in the child to point a remote thread at,
and the loader/PEB aren't initialised. The usual workarounds (resume and race,
patch the entry point with a spin/breakpoint and catch it, debug API) each add
back the complexity this was supposed to save, plus a race or a debugger
relationship. It is also the single most AV-signatured pattern in existence
(`VirtualAllocEx` + `WriteProcessMemory` + `CreateRemoteThread`), and from an
x64 launcher into a WOW64 child it needs WOW64-specific thread creation.
No advantage over prepend-import on any axis.

### (b) APC injection ("early bird") — reject

`QueueUserAPC` on the suspended initial thread, then resume. Timing of APC
delivery relative to loader initialization is undocumented; in practice this
technique is used with position-independent shellcode precisely because you
cannot assume kernel32/`LoadLibraryA` availability or a fully initialised
loader when the APC runs (**general knowledge; exact stage unverified**).
So v1 would gain: hand-written x86 shellcode, an RWX allocation, undocumented
timing, and a technique AV vendors name in blog posts. Strictly worse than (d).

### (c) Proxy DLL — viable fallback, not the fast path

What the mirror actually proves about imports (full tables in §4):

- **`WINMM.dll` is the only candidate that covers both main EXEs.**
  shandalar.exe imports exactly four: `timeBeginPeriod`, `timeEndPeriod`,
  `timeKillEvent`, `timeSetEvent` (`src/loader/campaign_entry_routes.hpp`).
  magic.exe imports at least `mciSendCommandA` (`docs/AUDIO-EVENTS-2026-10-30.md`:
  "MAGSND uses DirectSoundCreate/MMIO while magic imports mciSendCommandA").
  winmm is the classic game-mod proxy target and is not a KnownDLL
  (**general knowledge; verify on the target Win11 build**), and no original
  winmm.dll in the game folder is mentioned anywhere in the mirror
  (**unverified** — check the install tree before ever shipping this).
- **`version.dll` covers magic only, if at all.** magic's helper at VA
  `0x5507be` calls `GetFileVersionInfoSizeA` / `GetFileVersionInfoA` /
  `VerQueryValueA` (`docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md`) — version.dll
  APIs, presumably static imports (**the descriptor itself is not in the
  mirror**). shandalar's complete 361-import table contains **no version.dll**.
  Dead end as the single mechanism.
- Others: `MSVFW32.dll` (1 import, `MCIWndCreateA`, shandalar only as far as we
  know), `comdlg32.dll` (shandalar 2; FaceMaker imports it too — the only
  non-core DLL shared by shandalar and FaceMaker), `SHELL32`/`COMCTL32`
  (1 each, but system-critical/SxS — the earlier work needed Authenticode provenance work
  just to *observe* comctl32; do not proxy it). KERNEL32/USER32/GDI32/ADVAPI32/
  MSVCRT are KnownDLLs or otherwise unproxyable in practice. Proxying a *game*
  DLL (CdTools, DrawCardLib…) means renaming original files — breaks
  byte-identical installs and hash checks; reject.

Costs of winmm proxy even though it "just loads":

- **Forwarding surface.** We must export everything any module in the process
  might import from winmm, not just the five known functions — MAGSND does MMIO
  (`docs/AUDIO-EVENTS-2026-10-30.md`, `docs/NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md`
  mentions native WinMM RIFF reads), and it loads late into the same process.
  Realistically: generate forwarders for the full winmm export list
  (~180 exports, **general knowledge**) or runtime-resolve thunks. Doable,
  scripted, but it is a build step and a class of "missing export" bugs that
  prepend-import simply doesn't have. Forwarder strings also bake in a system
  path or need a renamed copy.
- **Timing.** Descriptor order isn't in the mirror, but shandalar's IAT layout
  puts WINMM slots at VA `0x55bcc4–0x55bcd0`, near the very end (only comdlg32
  after), while CardArtLib/CdTools/DECKDLL/DrawCardLib slots sit at
  `0x55b734–0x55b780`. If descriptor order follows IAT layout (**inference,
  unverified**), a winmm proxy's `DllMain` runs *after* the game DLL
  initializers — including DrawCard's first image request. Init fix and L6
  would still be in time (both are WinMain-era or later, §1), so this is a
  risk to presentation/card-art interception, not to booting. It must be
  measured, not assumed, before choosing this route.
- **Children uncovered.** FaceMaker imports only KERNEL32, USER32, GDI32,
  comdlg32, MSVCRT (`docs/CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md`) — no
  winmm. A proxy-only design still needs spawn hooking (§5) or a second proxy.
- **Placement.** The DLL must sit in the game directory (app-dir search), which
  may be read-only/Program Files for some installs, and DLL-sideloading
  heuristics in AV products specifically watch for unsigned winmm/version
  proxies (**general knowledge**).
- Upside, and it's real: **no launcher** — double-clicking the original EXE or
  an existing shortcut works, which was the earlier project's stated acceptance test and
  which they never achieved (`docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`; they
  ruled out registry virtualization, private hives, package identity/PSF and
  manifest-only activation, but the mirror contains no proxy-DLL experiment).
  If that UX is wanted later, winmm proxy + the same fix DLL body is the way,
  after measuring initializer timing. For this release, a shortcut to our
  launcher is fine.

### (d) Prepend-import — recommended

Proven on the exact binaries; earliest and most deterministic timing; one
mechanism covers EXE + all static DLLs + (via §5) children; files on disk
untouched; DLL can live anywhere (absolute path); no shellcode, no RWX
(`PAGE_READWRITE` data only), no remote thread, no debugger, no entry/context
patching. Residual risks: the out-of-`SizeOfImage` import directory is
loader behaviour rather than documented contract (mitigated: proven on two
Win11 builds, and this trick has a long history in modding — **general
knowledge**); ANSI path edge case (§2.8); `VirtualAllocEx`+`WriteProcessMemory`
into a suspended child is still an injection-shaped heuristic for AV (below).

### Launcher-only patching + minimal DLL?

Tempting, but the suspended process only has the **EXE** mapped. The launcher
could patch shandalar/magic init + L6 pre-resume, but deckdll.dll (init RVAs
`0x14119/0x1446a`, L6 RVA `0x30b1a`), CardArtLib and DrawCardLib don't exist in
the address space yet. Catching their loads from outside means the debug API
(`DEBUG_ONLY_THIS_PROCESS`, with the relocation-timing trap of §2.6 and a
debugger relationship for the process's whole life) or polling module lists
and racing initializers. Since a DLL is needed anyway for deck/card-art/
presentation/spawn work, splitting patches between launcher and DLL only
creates two patchers, two expected-bytes conventions (pre- vs post-relocation)
and two places to be wrong. **One patcher, in the DLL, at `DllMain`.** The
launcher stays dumb: verify hashes, create suspended, prepend, resume.
(The one thing launcher-side patching would buy — booting even if our DLL
fails to load — is worthless: without the DLL the game dies at deck/L6 anyway.)

### AV / SmartScreen reality (**general knowledge, nothing in mirror**)

- SmartScreen is about the *downloaded unsigned EXE's* reputation, not the
  injection technique; every option above ships an unsigned binary and gets
  the same "Windows protected your PC" prompt until reputation or a code-signing
  certificate exists. A proxy-DLL-only package dodges the EXE prompt but
  trades it for sideloading heuristics.
- Defender/AV heuristics rank roughly: remote thread + RWX shellcode (worst) ≈
  APC shellcode > suspended-process `WriteProcessMemory` of a data table +
  normal on-disk DLL load by the Windows loader (prepend) — the last is close
  to what legitimate mod loaders and compatibility tools do, and the loaded
  DLL is a plain, inspectable PE with imports, no packing, no encryption.
- Practical mitigations regardless of mechanism: no packer/obfuscation, keep
  PDB-style strings and version resources honest, don't request admin, don't
  touch other processes than the child we created, submit false positives to
  Microsoft if flagged, and consider signing if this goes public on Nexus.

## 4. Imports and PE facts, as documented

### shandalar.exe — complete (361 imports, 14 DLLs)

From `src/loader/campaign_entry_routes.hpp` ("Complete original EXE import
policy"; 361 unique DLL/name/slot triples, matching `notes-B-code.md` and
`docs/NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md`). Slot addresses in the
table are preferred-base VAs (base `0x400000`).

| DLL | Count | Notes |
|---|---|---|
| USER32.dll | 118 | incl. `WinExec` is KERNEL32 (below); dialogs, menus, `ChangeDisplaySettingsA` era APIs |
| MSVCRT.dll | 89 | incl. `_spawnl` VA `0x55b970`, `_adjust_fdiv` (data import) |
| GDI32.dll | 71 | palette/DC/DIB work |
| KERNEL32.dll | 49 | incl. `WinExec` VA `0x55b94c`, `LoadLibraryA`, `GetPrivateProfileIntA/StringA`, `CreateFileMappingA`, `GetVersion` |
| ADVAPI32.dll | 8 | exactly the 8 ANSI registry APIs: RegCreateKeyA/ExA, RegOpenKeyA/ExA, RegQueryValueExA, RegSetValueExA, RegFlushKey, RegCloseKey |
| DrawCardLib.dll | 7 | DrawFullCard, DrawSmallCard(Title), DrawCardBack, DrawManaText, CalcDrawManaText, DestroyAllCardBackgrounds |
| CardArtLib.dll | 5 | DrawBigArt, DrawSmallArt, ReloadBigArtIfWrongSize, DestroyAllBig/SmallArts |
| CdTools.dll | 4 | IsCDDrive, CheckSotaCD, Autoplay_ShutDown/Restore |
| WINMM.dll | 4 | timeBeginPeriod/EndPeriod/SetEvent/KillEvent |
| comdlg32.dll | 2 | GetSaveFileNameA, GetFileTitleA |
| DECKDLL.dll | 1 | DeckBuilderMain |
| COMCTL32.dll | 1 | ordinal #17 (InitCommonControls era) |
| MSVFW32.dll | 1 | MCIWndCreateA |
| SHELL32.dll | 1 | SHAppBarMessage |

No version.dll, no ddraw/dsound direct imports (DirectSound is MAGSND's,
loaded late), no delay imports.

### magic.exe — **full table NOT in the mirror**

No route table for magic exists in the audit mirror; do not invent one.
Documented fragments only: the same 8 ADVAPI32 registry imports as deckdll
(`docs/AUDIT-RAM-REGISTRY-2026-10-10.md`, "16 slots" across magic+deck);
`GetPrivateProfileIntA/StringA` (`docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md`);
`GetFileVersionInfoSizeA/GetFileVersionInfoA/VerQueryValueA` called at VA
`0x5507be` (same doc — version.dll APIs, descriptor unconfirmed);
`mciSendCommandA` (`docs/AUDIO-EVENTS-2026-10-30.md`); `CreateFileMappingA`
IAT slot VA `0x941914` per the L6 positive control operand
(`docs/L6-CHECK-CAPTURE-2026-10-10.md`); `WinExec("manalink.exe RUNFROMSHELL")`
at VA `0x5502dd` behind an HKCU ManaLink option
(`docs/LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md`); deckdll.dll linked separately
(`docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`). **First v1 chore: dump magic.exe
(and FaceMaker/DECK.EXE) imports with pefile from the real install and check
this section in.** The repo already depends on pefile+capstone
(`requirements-audit.txt`, per `notes-B-code.md` §6).

### Other modules (from route tables / docs)

- deckdll.dll: 242 imports — USER32 90, GDI32 56, MSVCRT 49, KERNEL32 34,
  ADVAPI32 8 (same registry set), DrawCardLib 4, COMCTL32 1 (#17)
  (`campaign_deck_routes.hpp`).
- CdTools.dll: 72 — KERNEL32 66, ADVAPI32 5, USER32 1
  (`campaign_cdtools_routes.hpp`, `docs/NATIVE-CDTOOLS-CANDIDATE-2026-11-26.md`).
- drawcardlib 136, cardartlib 91, MAGSND 43 imports (counts only,
  `notes-B-code.md`; MAGSND uses DirectSoundCreate + MMIO).
- FaceMaker.exe: KERNEL32, USER32, GDI32, comdlg32, MSVCRT; no registry
  imports; 77,312 bytes (manifest-fixed copy), entry VA `0x40AD60`, no TLS
  (`docs/CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md`).
- Manalink.exe imports DPLAYX.dll ordinal 1; DirectPlay disabled on the test
  PC (`docs/LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md`) — out of v1 scope, and do
  not reconstruct the installer's "ManaLink on" setting.

### Base, ASLR, relocations, DEP, SafeSEH

- **EXEs at `0x400000`, observed, not just assumed.** magic.exe: actual and
  preferred base both `0x00400000` at `CREATE_PROCESS_DEBUG_EVENT`
  (`docs/L6-CHECK-CAPTURE-2026-10-10.md`); duel main image base `0x400000`
  (`docs/THREE-PHASE-RUN-2026-10-09.md`). FaceMaker image base `0x400000`
  (`docs/AUDIT-2026-10-07.md`). shandalar VAs throughout the docs
  (WinMain `0x4ca090`, IAT `0x55b7xx`) are consistent with `0x400000`, and
  test fixtures use base `0x400000` (`tests/test_campaign_entry.py`) — but I
  found no sentence in the mirror stating shandalar's measured actual base;
  **treat as near-certain, verify in the pefile dump**. Either way v1 reads
  the real base (§1.3) and works in RVAs.
- **ASLR / `DllCharacteristics`: exact values not recorded in the mirror.**
  What the code proves: the host branches on
  `IMAGE_DLLCHARACTERISTICS_DYNAMIC_BASE` — modules without it get a
  "pinned preferred legacy" header policy (live header `ImageBase` must still
  equal the preferred base even when the module is rebased), and the validator
  checks the policy matches the declared `0x40` bit
  (`campaign_bootstrap_host.cpp`, `tools/validate_campaign_bootstrap.py:94`).
  The legacy path existing, plus EXEs always landing on `0x400000` and deckdll
  rebasing by collision rather than randomisation, is consistent with
  **no DYNAMIC_BASE on the 1997 binaries** — but the declared values were only
  emitted into private traces. Verify in the dump; design so it doesn't matter
  (RVAs + actual bases everywhere). Note Windows can still force ASLR via
  mitigation policy (`ForceRelocateImages`) if a user/IT policy sets it —
  another reason to never hardcode VAs (**general knowledge**).
- **Relocations exist and matter for DLLs.** deckdll.dll: preferred
  `0x10000000`, observed actual `0x01090000`, full HIGHLOW table (reloc
  directory RVA `0x257000`, size `0x4F70`); load events may reuse or change
  bases, "not assumed to be a single immutable base"
  (`docs/PHASE1-INIT-CONTRACT.md`, `docs/L6-CHECK-CAPTURE-2026-10-10.md`).
  EXEs also carry a base-relocation directory (the initializer-table area was
  checked against it, `docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md`).
  `live_image.hpp` caps/validates up to 8,192 relocations per attested plan.
- **DEP/NX: effectively off, and the game needs it off.** Measured in the
  campaign process: "process DEP query flags 0", with DrawCard's `MPS_CODE`
  section (RVA `0x155000`, vsize `0x4a8`, characteristics `0xc0000040` =
  readable/writable initialized data, **no `IMAGE_SCN_MEM_EXECUTE`**,
  115 relocations, live protection `PAGE_WRITECOPY`) containing real decoder
  code (`docs/PRIVATE-COMPLETION-CHECKPOINT-2026-11-26.md`). FaceMaker also
  has an `MPS_CODE` section (`docs/PHASE1-FACEMAKER-DPI.md`). Whether
  `NX_COMPAT` is formally absent from `DllCharacteristics` is, again, not
  recorded — but a 1997 binary with data-section code running under DEP-flags-0
  tells v1 everything it needs: **do not enable DEP/NX mitigations, do not
  "fix" section protections, and expect patch targets that aren't RX.**
  (If a future Windows/policy forces DEP, `MPS_CODE` needs a
  `VirtualProtect(+EXECUTE)` in our DLL — cheap insurance to keep in mind,
  **unverified/unneeded today**.)
- **SafeSEH / load config / TLS / delay-load / COM: absent** on the five
  campaign modules — the host hard-requires all four directories empty for
  originals and the runs passed (`campaign_bootstrap_host.cpp` module loop).
  No load config ⇒ no SafeSEH table, no CFG, no guard metadata to appease when
  we detour or rewire IAT slots. SEH is classic frame-based; inline detours
  must preserve it if they wrap original code (the earlier boundary hooks did
  pushfd/pushad/fxsave/LastError/SEH preservation, `notes-B-code.md` §1 — v1
  should prefer IAT hooks and tiny byte patches over inline detours wherever
  possible).
- **Manifests:** neither main EXE has an embedded manifest or adjacent
  `.manifest` (six resource types each); a manifest changes reported Windows
  version (6.2 → 10.0) and DPI awareness but not the settings failure
  (`docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`). FaceMaker's accepted test copy
  *did* get a per-monitor DPI manifest resource added, which moved `.reloc`
  (RVA 167936 → 172032) — the only modified original in their test tree
  (`docs/PHASE1-FACEMAKER-DPI.md`, `docs/PHASE1-INIT-CONTRACT.md`). v1 should
  prefer doing DPI awareness from inside the injected DLL
  (`SetProcessDpiAwarenessContext` before any window exists — **general
  knowledge, unverified for FaceMaker**) over editing the player's EXE; test
  early, because FaceMaker's known crash is a divide-by-zero in a fixed-point
  scaler at VA `0x408fcd` (exception `0xc0000094`, `docs/AUDIT-2026-10-07.md`)
  and the DPI manifest was their route past it.

## 5. Child processes (M1): FaceMaker and friends

### What the game actually does (documented)

- **FaceMaker is spawned via MSVCRT `_spawnl`, not `CreateProcessA`.**
  Live-captured: shandalar IAT `_spawnl` gate, caller return VA `0x49F0BE`
  (RVA `0x9F0BE`), mode 0 (`_P_WAIT`, synchronous), path
  `…\Program\Facemaker.exe`; static caller shows
  `_spawnl(0, path, path, "/S", NULL)`, result tested against -1
  (`docs/CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md`,
  `docs/CAMPAIGN-OBSERVATION-2026-10-16.md`). New-game flow: main menu →
  Start New Game → Apprentice → colour → spawn. FaceMaker sets its own cwd
  from `GetModuleFileNameA` (`SetCurrentDirectoryA` at VA `0x403FFC`), reads
  `FaceMostRecent.txt`, writes portrait data via `fopen("wb")`/`fwrite`,
  imports `ChangeDisplaySettingsA`. Parent blocks in `_P_WAIT` until it exits.
- **Consequence: hooking the game's `CreateProcessA` IAT slot catches
  nothing.** `_spawnl` lives in MSVCRT and calls `CreateProcessA` through
  *MSVCRT's* imports, not shandalar's (**general knowledge**; consistent with
  shandalar's KERNEL32 table, which has `WinExec` but the spawn path is CRT).
  The task's "hook CreateProcessA in DLL" only works as an *inline* hook on
  kernel32/KernelBase itself — heavier, and it intercepts every caller in the
  process including Windows' own. Don't.
- Other child routes in the mirror: shandalar imports `WinExec`
  (VA `0x55b94c`, callers not inventoried in the mirror — **unverified** what
  it launches); magic can `WinExec("manalink.exe RUNFROMSHELL")` if the HKCU
  ManaLink option is on (`docs/LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md`).
  Shell/campaign/duel hand-offs also use window messages and command lines
  (`/MTGshell` prefix, `ShandalarMainClass` / `Magic Shell` lookups,
  `docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md`) — i.e. magic.exe launching
  shandalar.exe (or vice versa) as a child is plausible but **not documented
  in the mirror**; inventory `WinExec`/`_spawnl` callers in both EXEs during
  the pefile/capstone dump before M1.

### Simplest v1 design

Hook exactly two IAT slots in each EXE we inject into — MSVCRT `_spawnl` and
KERNEL32 `WinExec` — and reimplement them on top of our own launcher core:

1. Shared header `inject.hpp` (the stripped prepend-import code) compiled into
   both the x86 launcher and the x86 fix DLL. One function:
   `launchInjected(exePath, commandLine, cwd, wait, &exitCode)`.
2. `_spawnl` hook (cdecl varargs): read mode, path, then argv until NULL;
   rebuild a properly quoted command line; if the target basename is one we
   support (FaceMaker.exe, shandalar.exe, magic.exe, DECK.EXE…), do
   `CreateProcessA(CREATE_SUSPENDED)` + prepend-import fix DLL + resume;
   otherwise plain `CreateProcessA`. Honour `_P_WAIT` (mode 0): wait for exit,
   return the exit code; `_P_NOWAIT`: return the process handle as `intptr_t`.
   Return -1 with `errno` set on failure, because the caller tests -1.
   Preserve the original cwd semantics (inherit ours; FaceMaker fixes its own).
   Edge cases to handle, all cheap: quoted paths with spaces, `/S` argument
   passed through untouched, environment inherited (so our config env var, if
   any, propagates for free).
3. `WinExec` hook: parse the command line's first token; if it's a supported
   game EXE, route through `launchInjected` (no wait) and return >31 on
   success; otherwise call the real `WinExec`. Specifically let
   `manalink.exe` go native (or refuse cleanly) — DirectPlay is out of scope.
4. The fix DLL identifies its host process by EXE basename + hash/RVA canaries
   in `DllMain` and applies only that module's patch set (FaceMaker: DPI
   awareness + whatever the scaler divide needs; no init/L6 — it has no
   registry imports and no documented L6 site).
5. Display ownership is the real M1 risk, not process creation: parent is
   blocked in `_P_WAIT` with its window (and possibly a changed display mode /
   our presentation surface) up, child calls `ChangeDisplaySettingsA` itself.
   The earlier work never exercised the round trip ("neither a fresh retail launch nor a
   character-creation round trip was exercised",
   `docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`). v1 presentation layer should
   expect to hide/release its surface in the `_spawnl` hook before spawning
   and reacquire after — the hook is the perfect place for it, since we own
   both sides of the synchronous wait. **Design judgement, unverified.**

What not to do: job objects with kill-on-close (a launcher exit would murder
the game; the earlier containment was diagnostic-only), child-process restriction,
debug-API descendant tracking, or inline kernel32 hooks. Two IAT slots and a
shared inject function cover every documented child route.

## 6. Open items to verify before/at first build

1. pefile dump of magic.exe, shandalar.exe, FaceMaker.exe, DECK.EXE and the
   game DLLs: full imports (magic especially), descriptor order,
   `DllCharacteristics` (DYNAMIC_BASE/NX_COMPAT), `ImageBase`, `SizeOfImage`,
   sections incl. every `MPS_CODE`, bound-import absence. Fills every
   "unverified" in §4 in one script.
2. Inventory `_spawnl`/`WinExec`/`LoadLibraryA` callers in magic + shandalar
   (who launches whom; when MAGSND/MAGVID/STATWIN load).
3. Confirm our `DllMain` really runs before game DLL initializers on the
   target build (canary global), and that DrawCard initializer-time drawing
   doesn't need us.
4. FaceMaker: DPI-awareness-from-DLL vs manifest; scaler divide at `0x408fcd`.
5. Non-ASCII / long install paths (§2.8–2.9); DeckDLL 128-byte buffer.
6. Campaign L6 site actually exercised (never was); deck init-fix flags reader
   actually called in real play (`docs/PHASE1-INIT-CONTRACT.md` says the bounded
   runs never reached it).

## Sources

- `audit-2026-12-11/notes-B-code.md` — mechanism summary, salvage table, RE facts
- `src/loader/import_bootstrap.hpp`, `suspended_process.hpp`, `live_image.hpp`,
  `code_edit.hpp`, `child_environment.hpp`, `campaign_bootstrap_host.cpp`,
  `campaign_bootstrap_runtime.cpp`, `campaign_bootstrap_protocol.hpp`,
  `campaign_entry_routes.hpp`, `campaign_deck_routes.hpp`,
  `campaign_cdtools_routes.hpp`, `tools/validate_campaign_bootstrap.py`
- `docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`, `RETAIL-STARTUP-OPTIONS-2026-11-23.md`,
  `PHASE3-CONSOLE-STARTUP-DIAGNOSIS-2026-11-07.md`,
  `PHASE3-HOST-STACK-DIAGNOSIS-2026-11-08.md`,
  `PHASE3-LAUNCH-CHANNEL-TLS-DIAGNOSIS-2026-11-07.md`,
  `PHASE3-RESOLVER-PREFIX-2026-11-07.md`, `PHASE1-INIT-CONTRACT.md`,
  `PHASE1-L6-MAPPING.md`, `L6-CHECK-CAPTURE-2026-10-10.md`,
  `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md`, `CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md`,
  `CAMPAIGN-OBSERVATION-2026-10-16.md`, `PRIVATE-COMPLETION-CHECKPOINT-2026-11-26.md`,
  `PHASE1-FACEMAKER-DPI.md`, `AUDIT-2026-10-07.md`, `AUDIT-RAM-REGISTRY-2026-10-10.md`,
  `AUDIO-EVENTS-2026-10-30.md`, `NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md`,
  `DEVELOPER-TOOLS.md`, `THREE-PHASE-RUN-2026-10-09.md`
