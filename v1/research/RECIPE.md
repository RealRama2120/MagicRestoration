# EXACT October in-memory fix recipe — magic.exe (MTG Duels/Shandalar disc build)

Extracted 2026-12-11 from the local audit mirror only
(`~/workspace/mtg-1997-restoration/audit-2026-12-11/`; citations below are
relative to that directory, `repo/` = the mirrored repo subset).
No bytes were invented. Anything not in the mirror is labelled **MISSING**,
anything inferred is labelled **INFERRED**, contradictions are flagged.

**Mirror gaps that matter (files exist in the GitHub repo per `inventory.json`,
but were NOT mirrored):** `tools/l6_pattern_mapping.cpp`,
`tools/cardart_storage.cpp`, `tools/phase1_init_contract.cpp`,
`tools/audit_registry_intercept.cpp`, `docs/PHASE1-L6-PATTERN.md`,
`tools/cardart_guard_code.hpp`, `src/cardart/handoff.hpp`,
`src/cardart/store_guard.hpp`. Consequences: the exact card-art fallback
*operand RVA* and the exact L6 spec table are not directly readable here;
both are reconstructed below from mirrored docs/code, with the uncertainty
called out. Fetching those three tools files from GitHub would close both
gaps in minutes and is worth doing before coding.

---

## 0. What actually ran, and what is proven vs. proposed

Proven live (test machine: Win11 x64 build 26200, dual 3840×2160, 168 DPI/175%,
non-elevated, **always under a debugger harness**, untouched on-disk binaries):
untouched `magic.exe` + (1) init/edition entry replacement, (2) L6 mapping
immediate correction, (3) a **RAM-only virtual registry store** for settings,
(4) card-art scratch redirection → main menu, Solo Duel, a complete duel to
natural loss (20→0), manual save, same-process and restart load, sound
effects, focus/minimize recovery, normal close. No compat layers/shims,
DirectDraw wrapper, 256-colour desktop, CPU throttling, patched EXE, or
real registry writes (`notes-A-baseline.md:5-9`, `AUDIT-VERDICT.md:15`).

Scope limits — do not over-claim when coding/testing:

- **Duel is the only end-to-end proven path.** Campaign reached a responsive
  menu → difficulty → colour → FaceMaker spawn in October and was stopped by
  the harness; **no campaign world/gameplay was ever played, in October or
  later** (`notes-A-baseline.md:63-64`). Deck builder stopped ~1 s in on the
  harness's own buffer ceiling, no UI/edit/save (`notes-A-baseline.md:65`).
- The card-art redirection is **duel-proven** (and exercised in the deck
  admission run for 8 calls). There is no evidence in the mirror that
  FaceMaker or the campaign ever made the overflowing card-art call; the
  324×282 request is attributed only to the duel
  (`repo/docs/AUDIT-CARDART-WRITER-2026-10-10.md:40`, `notes-A-baseline.md:72`).
  Treat campaign/FaceMaker card-art behaviour as untested, not fixed-by-proof.
- **Real HKCU registry writes were never observed.** Every successful run
  used the RAM store (see §5). Letting the game write its own HKCU game key
  is a plausible v1 simplification, **not an observed result** — it is the
  audit's recommendation (`notes-A-baseline.md:51,99`), not October evidence.
  Test it as a new variable, ideally one change at a time.
- No debugger-free run ever happened; timing/AI speed without a debugger is
  unproven either way (`notes-A-baseline.md:93`).

---

## 1. Binary identity

Edition: Duels of the Planeswalkers v3.0, printed ID `0-506-47-101`, Redump
disc 83703 (`repo/docs/BASELINE.md:9-17`). Community ManaLink 1.3 offsets do
**not** transfer: disc differs on 8/14 binaries incl. duel/campaign/deck DLL
(`repo/docs/LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:137`).

| File | Size (bytes) | SHA-256 | Preferred base | Source |
| --- | ---: | --- | --- | --- |
| `magic.exe` | 1,700,864 | `db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a` | `0x00400000` (actual = preferred in runs) | `repo/src/setup/owner_build.hpp:573`; base `repo/docs/L6-CHECK-CAPTURE-2026-10-10.md:77` |
| `shandalar.exe` | 1,852,416 | `bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37` | `0x00400000` (**INFERRED**: VA `0x440a29` − RVA `0x40a29`) | `owner_build.hpp:758`; `repo/src/loader/init_admission.hpp:11` |
| `deckdll.dll` | 355,840 | `3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2` | `0x10000000`, **routinely rebased** (seen at `0x01090000`) | `owner_build.hpp:146`; `L6-CHECK-CAPTURE-2026-10-10.md:25-26` |
| `cardartlib.dll` | 139,264 | `fada9019ac4879ff606352194c3926e24f79d67dbf7e705c74b0e95fbfbd611a` | **MISSING** (seen loaded at `0x01450000`, `0x014A0000`); image size `0x128000` | `owner_build.hpp:71`; `AUDIT-CARDART-WRITER-2026-10-10.md:24`; `AUDIT-CARDART-CONTEXT-2026-10-10.md:13`; size `repo/src/cardart/adapter.hpp:27,37` |
| `DECK.EXE` | 16,429 | `4c33775a7f6c091616bdb8ddf7a0bebfb972c0a9bfc2faddd8f2c9c82ec804b0` | not recorded | `owner_build.hpp:144` |
| `FaceMaker.exe` (root) | 76,288 | `b4f3d19614dcd825da846d097baa3cd9badc0c9852492bc27a8ba62c1741a493` | `0x400000` (entry VA `0x40ad60`, RVA `0xad60`) | `owner_build.hpp:499`; `repo/tools/hardware_trace.cpp:605-607` |
| `drawcardlib.dll` | 178,176 | `c87d7ac3b8bf46a36a030ce33a0bea09e67205919a432b985479c73b9181dff3` | not recorded; **no fix in this recipe touches it** | `owner_build.hpp:202` |

**MISSING from mirror:** PE `TimeDateStamp`, section tables, `SizeOfImage`
for magic/shandalar, entry-point RVA for magic. The later code reads these
from the pinned file at runtime rather than hardcoding
(`repo/src/loader/live_plan.hpp:29`, `live_image.hpp:59`) — do the same.
Useful anchors that *are* recorded:

- magic IAT is up around RVA `0x5417xx–0x5419xx` (huge BSS): `RegSetValueExA`
  slot RVA `0x541710`, `RegCreateKeyExA` `0x541714`, `RegCreateKeyA`
  `0x541720` (`repo/tools/hardware_trace.cpp:812-815`); `CreateFileMappingA`
  slot VA `0x00941914` = RVA `0x541914` (`L6-CHECK-CAPTURE-2026-10-10.md:77`).
- shandalar registry IAT slots: `0x55b714/0x55b720/0x55b718`
  (`hardware_trace.cpp:812-815`). deckdll: `0x252664/0x252668/0x252650`,
  `CreateFileMappingA` slot RVA `0x252894`, relocation directory RVA
  `0x257000` size `0x4F70` (`hardware_trace.cpp:812-815`;
  `L6-CHECK-CAPTURE-2026-10-10.md:30,61`).
- Code pages are `PAGE_EXECUTE_READ` (32); the harness required exactly that
  before writing and restored it after (`repo/src/loader/code_edit.hpp:47-66`,
  `repo/docs/THREE-PHASE-RUN-2026-10-09.md:47`).

Gate every patch on the file SHA-256 above (that is what October did:
`init_admission.hpp:9-16`, `hardware_trace.cpp:972-979`).

---

## 2. Fix 1 — init/edition entry replacement (3 bytes + 13 bytes per module)

Note on naming: it is **two** entry replacements per module — a 3-byte
identity stub and a 13-byte flags-reader stub — not one 13-byte fix
(`repo/docs/PHASE1-INIT-CONTRACT.md:11`; `AUDIT-VERDICT.md:44` compresses
this to "13 bytes", which is imprecise).

### What the originals do

- **Identity routine** (L1): requires HKLM
  `SOFTWARE\Microsoft\Windows\CurrentVersion\FirstInstallDateTime` (4-byte
  DWORD-like date); key opens, `RegQueryValueExA` returns 2
  (ERROR_FILE_NOT_FOUND), routine returns 1, startup gate clean-exits 0
  before any window. Next static read would be `ProductId` at the same key
  (1024-byte ANSI, cyclically extended to ≥16 chars, last 8 bytes feed
  registration state) — never observed succeeding, so just adding
  `FirstInstallDateTime` is unproven
  (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:36-42`).
  Magic query call/return VA `0x43c4cc/0x43c4d2`, gate return `0x550158`,
  failure branch `0x550160`; campaign `0x440b8a/0x440b90`, gate
  `0x4ca15b/0x4ca163` (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:40`). The magic
  startup call site is VA `0x550153` → routine `0x43c36b`
  (`repo/docs/AUDIT-2026-10-07.md:22`).
- **Flags reader** (L5): zeroes the output flags, opens HKLM
  `SOFTWARE\MicroProse\Magic: The Gathering`, requests `SerialNumber` in a
  12-byte buffer; open/alloc/query failure → return 1, checksum/decoded-word
  mismatch → 2, success → 0 with decoded flags. Encoding depends on the
  obsolete OS-date/ProductId state (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:85-87`).
  Selectors (magic VA `0x496449`, campaign `0x466bd8`) return true immediately
  for requests containing bit 1; other requests call the reader and return
  false on failure — i.e. a missing record hides expansion availability, it
  was **not** proven to cause a whole-program exit
  (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:89`).
- **Mask `0x402800`**: the Duels ownership/expansion flags mask the disc
  installer writes, via the disguised PE32 DLL `Program\DuelSounds\Deep.wav`
  (exports `FillProgramGlobals/ReadProgramFlags/WriteProgramFlags`); the
  on-disk record is a 12-byte machine-bound `REG_BINARY`, and the mask is
  **not** a valid raw `SerialNumber` payload (`repo/docs/INSTALLATION.md:42-44`;
  `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:91`). **MISSING:** no per-bit decode of
  `0x402800` (= bits 11, 13, 22) exists in the mirror — do not assign bit
  meanings; just return the mask whole. Selectors/rules/card data stay
  untouched (`PHASE1-INIT-CONTRACT.md:9`).

### Exact sites and bytes

Sites (`init_admission.hpp:10-12`, `PHASE1-INIT-CONTRACT.md:11`):

| Module | Identity RVA | Reader RVA | VA at preferred base |
| --- | --- | --- | --- |
| `magic.exe` | `0x3c36b` | `0x3c6bc` | `0x43c36b` / `0x43c6bc` |
| `shandalar.exe` | `0x40a29` | `0x40d7a` | `0x440a29` / `0x440d7a` |
| `deckdll.dll` | `0x14119` | `0x1446a` | `0x10014119` / `0x1001446a` (rebase!) |

Original bytes: only the first 3 are recorded — both entries in all three
modules start `55 8B EC` (`push ebp; mov ebp,esp`), and the code refuses to
patch otherwise (`init_admission.hpp:19-20`). **MISSING:** original bytes
4–13 of the reader entries. That is fine for patching (verify `55 8B EC` +
file hash), but you cannot byte-verify the full original reader prologue
from the mirror.

Replacement bytes — exact, from `repo/tools/phase1_init_code.cpp:4-10`:

```text
identity (3 B): 31 C0 C3
    xor eax,eax ; ret                      ; cdecl, returns 0 = success

reader  (13 B): 8B 44 24 04  C7 00 00 28 40 00  31 C0 C3
    mov eax,[esp+4]                        ; arg1 = DWORD* outFlags
    mov dword ptr [eax],0x00402800         ; imm32 LE = 00 28 40 00
    xor eax,eax ; ret                      ; returns 0 = success
```

ABI notes: cdecl both; identity takes whatever args the original took and
ignores them (caller cleans stack); reader's only used arg is `[esp+4]`.
Nonvolatile registers untouched. Independently ABI-probed: identity 0,
reader 0, output 4204544 = `0x402800` (`PHASE1-INIT-CONTRACT.md:19`).
Live: both EXE gates then returned EAX=0 instead of 1
(`PHASE1-INIT-CONTRACT.md:17`; magic gate `0x550158` EAX=0,
`repo/docs/PHASE1-L6-MAPPING.md:19`).

Application mechanics used: write while execution is suspended at the debug
load event, per loaded module (deckdll load events can repeat/reuse a base —
check each), restore page protection, `FlushInstructionCache`
(`PHASE1-INIT-CONTRACT.md:11`; `PHASE1-L6-MAPPING.md:57`;
`code_edit.hpp:55-66`).

**Timing warning for a non-debugger loader:** October patched at
`LOAD_DLL_DEBUG_EVENT` / create-process, i.e. *before* the module's
initialisation ran (`hardware_trace.cpp:619` — `phase1_init::install` in the
load-event handler). This matters most for `deckdll.dll`: its `DllMain`
ignores the L1 init failure and continues with an empty internal directory,
which is the whole DECK "couldn't create the palette" chain
(`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:46-50`). If your injected DLL only gets
control after static imports' `DllMain`s have run (the usual
`CREATE_SUSPENDED` + remote-thread/APC situation), deckdll may already have
latched the failed-init state. Whether magic.exe re-runs that init later is
**not established in the mirror**. Options, in order of fidelity:
(a) debug-event loader (`DEBUG_ONLY_THIS_PROCESS`, patch on load events,
then `DebugActiveProcessStop` and let it run free — closest to proven, and
the game then runs debugger-free); (b) test empirically whether
patch-at-entry is enough for magic (it may be — the reader is called by
selectors later — but DECK.EXE almost certainly needs pre-`DllMain`);
(c) `LdrRegisterDllNotification` — check on the target Windows whether the
loaded notification precedes `DllMain` before relying on it. Do not assume.

---

## 3. Fix 2 — L6 `CreateFileMappingA` protection `0x08000000 → 0x08000002`

Defect: three exact-build call sites pass `flProtect = 0x08000000`
(`SEC_COMMIT` alone, no page protection) for a read-only file; modern
Windows returns NULL (host probe error 87; original `GetLastError` never
captured). Fix value `0x08000002` = `SEC_COMMIT | PAGE_READONLY`, compatible
with the `GENERIC_READ` open and `FILE_MAP_READ` (4) view
(`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:95-103`; `PHASE1-L6-MAPPING.md:9-11`).
**Twelve other mapping calls are already correct** (paging-file buffers use
`0x08000004`) and must be left alone
(`THREE-PHASE-RUN-2026-10-09.md:28`; `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:101`).
No DrawCard/cardartlib site is catalogued — the three sites are magic,
campaign, deckdll only.

How October did it, two stages:

1. First proof (Oct 8): hardware breakpoint at the magic call, rewrote the
   one stack DWORD at `ESP+8` from `0x08000000` to `0x08000002` for the first
   invocation only (`PHASE1-L6-MAPPING.md:9,25-27`).
2. All successful play runs: **code-immediate patch** — "l6-pattern-magic
   corrects enumerated immediates; DLLs wait for WOW64 loader readiness"
   (`hardware_trace.cpp:6`, install at `hardware_trace.cpp:624-634` for the
   main image at load, DLLs deferred to the WOW64 loader break
   `hardware_trace.cpp:801-807`). Scope record: 3 enumerated sites
   (`hardware_trace.cpp:989`).

### Sites

| Module | Call RVA | Call VA (preferred) | `push imm32` | IAT slot | Exercised? |
| --- | --- | --- | --- | --- | --- |
| `magic.exe` | `0x92f39` | `0x492f39` | call−10 = RVA `0x92f2f` (see flag) | RVA `0x541914` | **Yes**, heavily |
| `deckdll.dll` | `0x30b24` | `0x10030b24` | RVA `0x30b1a` = call−10 | RVA `0x252894` | **Yes** (duel runs) |
| `shandalar.exe` | `0x636d4` (**INFERRED** RVA from VA−`0x400000`) | `0x4636d4` | not recorded; expect call−10 | not recorded | **No — zero calls observed in October** |

Sources: call VAs `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:97`; magic RVA
`PHASE1-L6-MAPPING.md:7`; deck table `L6-CHECK-CAPTURE-2026-10-10.md:23-30`;
campaign unexercised `notes-A-baseline.md:41`, `AUDIT-VERDICT.md:45`;
"two active L6 corrections… third in campaign, not exercised"
`repo/docs/V2-PHASE1-LAUNCH-2026-10-10.md:17`.

Instruction shape, verified live for deckdll
(`L6-CHECK-CAPTURE-2026-10-10.md:32-41,63`):

```text
RVA 0x30b1a: 68 00 00 00 08        push 0x08000000     ; flProtect
             ... 5 bytes (push attrs / push hFile — exact bytes MISSING)
RVA 0x30b24: FF 15 <slot VA>        call [CreateFileMappingA]
             operand field RVA 0x30b26, one HIGHLOW relocation on it
```

Magic call context: call `0x492f39`, return `0x492f3f` (so a 6-byte
`FF 15` indirect call), `MapViewOfFile` call `0x492f58`, view return
`0x492f5e`, decoder return `0x492f85` (`PHASE1-L6-MAPPING.md:25-31`;
breakpoint RVAs `hardware_trace.cpp:355-373`). Arguments at the call:
real file handle, attrs 0, `flProtect`, size high 0, size low 0, name 0
(whole-file, unnamed) — the harness enforced exactly that shape
(`hardware_trace.cpp:504`, `PHASE1-L6-MAPPING.md:13,25`). First asset:
`ShellArt\WINBK_ShellScreen16.bmp` (800×600), then
`ShellArt\WINBK_ShellSphereHighlight16.bmp` at the same site
(`PHASE1-L6-MAPPING.md:25-33`) — i.e. one site, many invocations; patch the
immediate once, do not per-call hook.

> **⚠ Off-by-one contradiction — resolve at runtime, not by guessing.**
> The deck check calls RVA `0x30b1a` the "protection immediate RVA", but its
> own predicate table puts the `0x68` push **opcode** there, so the imm32
> DWORD is at `0x30b1b` (`L6-CHECK-CAPTURE-2026-10-10.md:28,36-38`).
> Meanwhile `THREE-PHASE-RUN-2026-10-09.md:47` says the magic run made "one
> four-byte immediate write at `0x492f2f`" — and `0x492f2f` is exactly
> call−10, which by the deck layout is the opcode, not the DWORD. Either
> magic's layout differs by a byte, or that doc records the site address
> rather than the write address. The spec table that would settle it
> (`tools/l6_pattern_mapping.cpp`) is not mirrored.
>
> **Implement it self-verifying:** at each site, read the 16 bytes ending at
> the call; require `FF 15` at the call RVA; find the unique
> `68 00 00 00 08` in `[call−16, call)`; write `02` over the imm32's low
> byte only (or the full DWORD `02 00 00 08` at opcode+1); read back. If the
> opcode, the immediate, or the `FF 15` is not exactly as expected,
> **abort the launch with a clear error naming the module, site and bytes
> seen** — do not guess a nearby offset, and do not silently skip the fix
> and let the game fail mysteriously downstream. Log the resolved offset
> once so it can be hardcoded (still verified) afterwards.

Rebase trap that already burned the earlier implementation once: at `LOAD_DLL_DEBUG_EVENT` the
deckdll call operand is still in preferred-base form (`0x10252894`); the
HIGHLOW relocation at RVA `0x30b26` fixes it later. Don't validate the
operand against the actual base at load-event time
(`L6-CHECK-CAPTURE-2026-10-10.md:41-71`). The immediate itself is not
relocated, so patching it early is safe. (Also recorded: an earlier
transcription error `0x2528c8` for the deck IAT slot — correct is
`0x252894`, `THREE-PHASE-RUN-2026-10-09.md:28`.)

Alternative considered and **not** what October did: an IAT hook on
`CreateFileMappingA` adding `PAGE_READONLY` when no protection bits are
present. It would also cover the unexercised campaign site, but it changes
behaviour for the 12 correct calls' module-mates and any uncatalogued
caller; the immediate patch is the proven, narrower fix. If you use the
hook as a belt-and-braces for campaign, scope it to
`flProtect == 0x08000000 && hFile != INVALID_HANDLE_VALUE` and log hits.

---

## 4. Fix 3 — card-art scratch redirection (`cardartlib.dll`)

### The defect, exactly

All RVAs are `cardartlib.dll` (SHA above, image size `0x128000`).

- Scaler function: entry RVA **`0x807f`**, treated as spanning
  `0x807f..0x87a6` (`hardware_trace.cpp:225`). Entry bytes, verified in code:
  `55 8B EC B8 60 50 00 00` = `push ebp; mov ebp,esp; mov eax,0x5060`
  (0x5060-byte stack frame / stack-probe setup)
  (`repo/src/loader/campaign_bootstrap_host.cpp:461-463`;
  shape check `repo/src/cardart/context_hook.hpp:13`).
- Scaler ABI (cdecl), from the later in-process adapter that hooks this entry:
  `arg1 = output pointer (0 in all admitted calls)`,
  `arg2 = source header pointer`, `arg3 = requested width`,
  `arg4 = requested height`; source width = `*(DWORD*)(header+0x1c)`,
  source height = `*(DWORD*)(header+0x20)`; a global alignment value at
  RVA `0x1e0e0` was required to be 4
  (`repo/src/cardart/adapter.hpp:54-60`).
- When output is NULL, original code selects a **fixed static scratch at
  RVA `0xAD498`**; the output-origin local is `[ebp-0x5050]`
  (`AUDIT-CARDART-WRITER-2026-10-10.md:40`; `hardware_trace.cpp:226`;
  `adapter.hpp:60`). Source header local sample was `[ebp+12]`
  (`hardware_trace.cpp:227`), consistent with arg2.
- First independent state after the scratch: RVA `0xEA098` (scratch +
  248,832); transform output pointer global RVA **`0xEA320`** (scratch +
  249,480) (`repo/docs/CARDART-OPTION-B-DESIGN-2026-10-12.md:5`).
  Declared array capacity: **unknown** — 248,832 is a measured boundary to
  the next known state, not a declaration.
- Duel request that killed it: **324×282**, source 288×232, caller return
  RVA `0x364B`; RGB span 324·282·3 = **274,104 bytes** > 249,480. Hardware
  write-watch caught the allocator storing a valid pointer (`0x08540068`,
  DWORD store RVA `0x72FF`, post-store EIP `0x7304`; two `0x32000`-byte
  allocations statically) and then 7 RGB byte stores (RVAs `0x8383`,
  `0x83C0`, `0x83FE`, `0x8383`, `0x85D0`, `0x8614`, `0x8659`) overwriting all
  four pointer bytes → `0x111B1817` (MEM_FREE); later transform reuse AVs
  writing at RVA `0x74A6`
  (`AUDIT-CARDART-WRITER-2026-10-10.md:24-44`;
  `AUDIT-CARDART-CONTEXT-2026-10-10.md:15-25`).
- Other recorded globals: transform-initialized flag RVA `0x1E124`,
  allocator callback global RVA `0x1E3C4` (held RVA `0xF820`), initialized
  globals sample `0x1e118`, transform globals `0xea310`, allocator globals
  `0x1e3c0`, catalog critical section RVA `0x1221d0`, original memcpy-like
  copy RVA `0xb7d0` (`AUDIT-CARDART-CONTEXT-2026-10-10.md:18-22`;
  `hardware_trace.cpp:272-274`; `adapter.hpp:37-38`).
- Caller matrix (return RVAs into cardartlib) admitted later: `0x364b`,
  `0x3ea2`, `0x44b0`, with consumer copy call sites `0x36b1`, `0x3f08`,
  `0x4516` respectively; the consumer copies `stride·height` bytes **from
  the scaler's returned/produced pointer** (`repo/src/cardart/storage.hpp:61,82-87`;
  `adapter.hpp:63-67`). A wrapper at `0x87D3` was never admitted/characterised
  (`repo/docs/V2-PHASE2-AUDIT-2026-10-15.md:44`) — unknown caller, assume it
  exists. Catalog lock acquire return `0x690d`, releases
  `0x6ae0/0x6b84/0x6ba0/0x6bc5` (`adapter.hpp:46-52`); scaler calls were
  observed serialised under that catalog critical section (8 worker
  handoffs, no concurrency violation, `V2-PHASE2-AUDIT-2026-10-15.md:44`).

### What the October fix did

"Redirect only the scaler's null-output fallback into separate test-process
memory… The intended correction changes only the four-byte null-output
fallback operand in process RAM; instrumentation bytes are separately
disclosed… Catalog payload staging at the old origin must remain untouched"
(`CARDART-OPTION-B-DESIGN-2026-10-12.md:5,13`). Per call, the debugger
harness sized storage as: stride = `round_up(3·W,4)`, workspace =
`stride·max(H, source_H)`, provided = `round_up(workspace,page)+page`
(extra page = checked redzone), guard pages around it, every RGB store
bounds-checked by instrumentation, hard stop on any violation
(`CARDART-OPTION-B-DESIGN-2026-10-12.md:9-17`; later in-process version
`storage.hpp:28-34,60-71`). Fixed ceiling **315,392 bytes** (248,832 +
66,560 margin) — **policy, not engine truth** (`notes-A-baseline.md:72`).
It blocked the deck builder: 9th call 385×335, source 288×232, return
`0x364B`, stride 1156, needs **387,260 bytes** (393,216 provided) > ceiling,
rejected before execution at 1,094 ms; the prior 8 calls were byte-identical
(`repo/docs/DECK-ADMISSION-2026-10-25.md:45-49`). Duel proof: run03, 28
closed scaler/copy consumers, 8,195,952 checked RGB stores, zero bounds
violations incl. the formerly fatal 324×282; 4 historical before/after
captures pixel-identical (`V2-PHASE2-AUDIT-2026-10-15.md:44-45`).

**MISSING — the one address you'd most like:** the RVA of that four-byte
fallback operand. It lives in `tools/cardart_storage.cpp` (included at
`hardware_trace.cpp:74`, `art.install(...)` at `hardware_trace.cpp:611-618`),
which is not mirrored. Also missing: the 6 RGB store-guard sites' exact
instruction bytes (`tools/cardart_guard_code.hpp`, `src/cardart/store_guard.hpp`;
6 controls in `storage.hpp:70,74` — note 6 guarded stores vs. the 6 distinct
store RVAs watched above, **INFERRED** to be the same set), and the
kind-2 "returned" hook site RVA (shape only: 6 bytes starting `8B 85`,
`context_hook.hpp:14` — plausibly `mov eax,[ebp-0x5050]`, **INFERRED, do
not patch on that guess**).

### Recommended non-debugger implementation (primary): inline detour at scaler entry

Everything needed for this one *is* in the mirror and byte-verified, which
is why it's primary:

1. On `cardartlib.dll` load (hash-gated), verify RVA `0x807f` ==
   `55 8B EC B8 60 50 00 00`. If not, abort with a clear error.
2. Allocate one process-lifetime buffer with `VirtualAlloc`
   (RW, never freed — matches the original "valid until next scratch use"
   lifetime, `CARDART-OPTION-B-DESIGN-2026-10-12.md:13`; `storage.hpp:56-59`).
   **Size: 32 MiB committed is plenty and cheap.** Justification: largest
   observed need 387,260 B; even a hypothetical 3840×2160 RGB request is
   ~24.9 MB at stride `round_up(3·3840,4)`. No ceiling logic, no per-call
   realloc — the ceiling is what broke the deck builder. Optionally leave a
   `PAGE_NOACCESS` page after it so a truly insane request faults loudly
   instead of corrupting.
3. Detour: overwrite the 8 entry bytes with `E9 <rel32> 90 90 90`
   (the later code does exactly this shape at this site:
   `campaign_bootstrap_host.cpp:463` — jump + pad to 8 with `0x90`).
   Trampoline = displaced 8 bytes + `E9` back to `base+0x807f+8`.
   The displaced `mov eax,0x5060` is position-independent, so no relocation
   is needed. (The earlier full context-preserving hook stub, if you want
   flags/FXSAVE/LastError hygiene, is `repo/src/cardart/context_hook.hpp:11-27`;
   for v1 a plain C detour with the right signature is simpler.)
4. Detour body, cdecl, same signature:
   `void* __cdecl scaler(void* out, void* srcHeader, int w, int h)` —
   **return type INFERRED**: consumers copy from the produced pointer and
   the adapter checks `[ebp-0x5050] == provided origin`
   (`storage.hpp:78-79,86`), so the origin propagates to callers; whether
   via EAX return or a global is not stated in the mirror. Preserve EAX
   from the original either way (just return whatever the trampoline call
   returns). Body:
   - if `out == NULL`, substitute `out = ourBuffer`;
   - log (debug build) `w, h, *(DWORD*)(srcHeader+0x1c), *(DWORD*)(srcHeader+0x20), return address` — this is how you learn the real size/caller matrix, incl. the `0x87D3` wrapper and any campaign/FaceMaker calls, instead of guessing;
   - sanity-check `round_up(3·w,4)·max(h,srcH) <= bufferSize`; on violation, log loudly (and in a debug build, break) rather than truncating silently;
   - call trampoline, return its result untouched.
5. Threading: observed calls are serialised under the catalog critical
   section (RVA `0x1221d0`), so one shared buffer matches original
   semantics. If your logging ever shows concurrent entry, that's new
   evidence — the original static scratch had the same hazard.

**The one semantic risk, stated plainly:** October proved redirecting the
*fallback operand* (NULL still goes in; original code picks our address).
Substituting a non-NULL argument assumes the scaler treats caller-supplied
output identically apart from the address. That is very likely (the
fallback is described as pure origin selection, and consumers use the
produced pointer), but it is **not proven in the mirror** — e.g. a non-NULL
path could skip an initialisation or use a different stride. Verify before
trusting: render the same card at a geometry that fits the original scratch
(e.g. a small request) with (a) no fix, (b) detour substitution, and compare
the consumer's copied bytes / a lossless capture. The earlier admission
standard was exactly this pixel-identity check
(`CARDART-OPTION-B-DESIGN-2026-10-12.md:17`).

### Alternative if that check fails: fallback-operand patch, located by relocation scan

Reproduces October bit-for-bit, at the cost of one discovery step:

- In the loaded `cardartlib.dll`, walk the base-relocation directory;
  collect HIGHLOW entries whose current DWORD == `actualBase + 0xAD498`.
  Expect **more than one** — catalog payload staging also references the old
  origin and must not be touched (`CARDART-OPTION-B-DESIGN-2026-10-12.md:5`).
- The fallback operand is the one inside the scaler, RVA
  `0x807f..0x87a6` (`hardware_trace.cpp:225`). Require **exactly one**
  candidate in that range; if zero or several, abort and log all candidates
  (then go fetch `tools/cardart_storage.cpp` from GitHub instead of guessing).
- Patch that DWORD to `ourBuffer`, restore protection, flush icache. NULL
  semantics preserved exactly; no detour, no ABI assumptions. You lose the
  per-call logging unless you also keep a passive entry hook.
- Caveat: this assumes the fallback address is a relocated absolute operand
  (true for the L6 call operand pattern in these binaries, and "four-byte
  null-output fallback operand" strongly implies it) — **INFERRED**, hence
  the exactly-one assertion.

Either way: do not touch the old scratch, the transform globals, or the
`0x32000` transform allocations. Unknown worth a log line: whether those
fixed `0x32000` (204,800 B) transform allocations overflow at geometries
larger than anything October reached — never tested (`notes-A-baseline.md:72`
flags the caller/size matrix as unknown).

---

## 5. Everything else in the successful duel runs

- **Settings registry (RAM store, harness-imposed):** on Duel selection the
  game does `RegCreateKeyExA HKCU\Software\MicroProse\Magic: The
  Gathering\MultiOptions`, 8 `REG_SZ` writes (`DeckMinimum, DeckType,
  PlayerDeck, PlayerRandom, BestOf, FreePlay, Ante, AllowSideboarding`),
  flush/close; same-session readbacks match; store started empty every run
  and no cross-run dependency was demonstrated. Implementation was IAT traps:
  8 ANSI registry APIs (`CreateKeyA/ExA, OpenKeyA/ExA, QueryValueExA,
  SetValueExA, FlushKey, CloseKey`) × magic+deckdll = 16 slots, game
  namespace only, HKCU/HKLM separated, missing key/value → status 2
  (`repo/docs/AUDIT-RAM-REGISTRY-2026-10-10.md:7-23`;
  `notes-A-baseline.md:51`). **For v1:** letting it write its own real HKCU
  key is the obvious simplification but, per §0, unobserved — the one
  behaviour change to watch is persistence across runs (October always
  started empty). Note the game is 32-bit: HKLM reads land in the WOW6432
  view (`repo/docs/INSTALLATION.md:38`).
- **No `Path` key, no installer registry at all** in the duel runs: game keys
  were absent, and magic derives its directory from `GetModuleFileNameA`
  (setup VA `0x422370`, helper `0x492603`, truncates filename, changes CWD;
  campaign helper `0x462da3`) (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:111,117`;
  `notes-A-baseline.md:51`). Precise claim: *the duel* demonstrably needed no
  `Path` key. No campaign path was ever played past the menu, so "no game
  path needs it" is **not** established.
- **Do NOT set `Manalink=on`.** Routine VA `0x4966cd` reads HKCU `ManaLink`;
  absent → false; `"on"` with no ManaLink window can `WinExec("manalink.exe
  RUNFROMSHELL")` at `0x5502dd` → disabled-DirectPlay dependency
  (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:114`; `notes-A-baseline.md:20`).
  If you allow real registry, make sure a pre-existing value can't do this
  (or at least know about it).
- **Launch context (exact):** executable in `<root>\Program`, **working
  directory = Program**, command line = quoted exe path with **no arguments**
  for magic, inherited environment with `__COMPAT_LAYER` required absent,
  non-elevated, `CreateProcessW` (`hardware_trace.cpp:963,981,995-1008`).
  Matches the original shortcut (`Program\Magic.exe`, CWD Program,
  `INSTALLATION.md:20`). Test copy was
  `C:\Games\Magic-DOTP-v3.0-InstallAudit-20261007\Program`
  (`notes-A-baseline.md:21`).
- **Layout prerequisites:** empty `Program\SaveGame` must exist (file
  assembly didn't create it; test copy added it) and
  `Autoplay\WinSealedTournament.avi` → `Program\Exp1Art` was added to the
  test copy (`INSTALLATION.md:24-25`; `notes-A-baseline.md:19`). Whether the
  duel needs the .avi: untested. Writable install dir assumed (saves +
  `player.scn` written in place).
- **DPI / display (duel):** nothing. Magic ran DPI-unaware at 175% on dual
  4K, **no display-mode change observed**, windowed GDI (main + auxiliary
  Hand Card / full-size card windows), 800×600 shell art, 8-bit indexed DIBs
  + 256-colour logical palette fine on a 32-bit desktop; mouse + Space +
  context menus worked (`notes-A-baseline.md:55,95-96`). The display
  guard/watchdog around every run was harness safety, not a game need.
  Whatever DPI awareness v1 chooses is a *new* variable for the duel —
  October's proven configuration is "leave it unaware".
- **Exceptions:** first-chance C++ `0xE06D7363` (thousands per run) and the
  save-dialog `0x8001010D` ShellIpcClient thread-name notification are
  normal and handled by the original handlers (`notes-A-baseline.md:54,61`;
  `V2-PHASE2-AUDIT-2026-10-15.md:13-17`). A non-debugger launch gets this for
  free; a debug-event loader must pass exceptions through
  (`DBG_EXCEPTION_NOT_HANDLED`), never swallow or terminate on first chance.
- **Audio:** no intervention. Duel effect proven digitally (Forest play →
  `DuelSounds/GREEN.WAV`, correlation 0.987); MAGSND DirectSound/MMIO,
  `mciSendCommandA`; music trigger unknown, no MIDI evidence
  (`notes-A-baseline.md:92`).
- **Timing:** no intervention, no CPU cap/sleep — and no evidence either way
  without the debugger (`notes-A-baseline.md:93`). Don't add throttling on
  spec.
- **Fonts:** no registration; game imports runtime font-resource functions,
  duel fonts demonstrably worked (`INSTALLATION.md:50`; `notes-A-baseline.md:7`).

### Exit code, saves, profile

- **Original exit code 1 on normal close** (both normal-close runs; wrapper
  0 meant its checks passed). A launcher must not treat 1 as a crash
  (`V2-PHASE2-AUDIT-2026-10-15.md:62`; `notes-A-baseline.md:94`). Unfixed L1
  exit is 0, perversely (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:38`).
- Saves: `SaveGame\AUTOSAVE.E1M` created/updated naturally, 129,372 bytes;
  manual `AH1014A.E1M` also 129,372 bytes via the original dialog (Save
  BOOL 1), same-process + restart load restored sampled hand/lives/phase/
  empty board (`V2-PHASE2-AUDIT-2026-10-15.md:47`;
  `AUDIT-CARDART-WRITER-2026-10-10.md:52`). Only an initial-turn fixture;
  later-combat/corrupt/campaign saves unproven.
- Profile `player.scn`: one 1,864-byte `fwrite` (magic RVA `0x8E59C`),
  loss tally increments observed (`V2-PHASE2-AUDIT-2026-10-15.md:48`).

---

## 6. NOT October, NOT duel — November campaign/FaceMaker findings (keep separate)

Included because v1 will hit them, but none of this was in the proven duel
recipe, and the campaign was still never played:

- FaceMaker (root) divide-by-zero `0xc0000094` at RVA `0x8fcd`: DPI-unaware
  HORZRES 2194 → `ChangeDisplaySettingsA` 1024×768 → effective 120 DPI →
  HORZRES **819** → exact-case selector {640,800,1024} matches nothing → 0×0
  canvas → `idiv` by zero. Bounded fix proven Oct 8: embedded per-monitor
  DPI manifest on a *test copy* (SHA `2ba65cad…`); system-aware failed,
  sidecar ignored (`notes-A-baseline.md:36-38`;
  `repo/docs/PHASE1-FACEMAKER-DPI.md`). Entry RVA `0xad60`, first bytes
  `64 A1 00 00 00 00` (`hardware_trace.cpp:605-609`). Manifesting one child
  is what *created* the later geometry mismatch — v1 should do DPI
  coherently for the family, at runtime.
- Campaign spawns `Facemaker.exe /S` via `_spawnl(_P_WAIT, …)`, caller RVA
  `0x9F0BE` (`notes-A-baseline.md:63`; check `hardware_trace.cpp:643-650`).
  Shared sections `rpbips1/2/3/5`; unaware parent defaults 640×480
  (`rpbips2` 307,840 B) vs. DPI-manifest child needing 786,432 →
  `CreateDIBSection` NULL/87, assert `lib.c:315`.
- **`/1` is a November finding** (Nov 19–20): shandalar's own `/1` argument
  forces 1024×768, skips the second width query, `rpbips2` = 787,456, both
  child DIBs succeed (`notes-A-baseline.md:76`;
  `repo/docs/CAMPAIGN-WIDTH-SELECTION-2026-11-19.md`,
  `CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md`; harness passes it only in those
  modes, `hardware_trace.cpp:996`). Nobody then let it play: portrait
  confirmation, natural child exit, world entry, campaign save all remain
  unobserved. Also on file: one transient `lib.c:311` zero-width (Oct 18,
  inconclusive), a dismissible Low Memory/Swap File warning (32-bit
  `GetDiskFreeSpaceA` overflow, call VA `0x4ca1a6`,
  `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:116`; `notes-A-baseline.md:63`),
  campaign/FaceMaker really do change the display mode to 1024×768 and
  don't restore it on abnormal exit (`notes-A-baseline.md:55,77`), and
  Nov 20 unaware campaign window was clipped with 1.25× input offset
  (`notes-A-baseline.md:95`).

---

## 7. Minimal v1 checklist (duel first)

1. Hash-gate `magic.exe`, `deckdll.dll`, `cardartlib.dll` (§1). Ensure
   `Program\SaveGame` exists; CWD = Program; no args; no `__COMPAT_LAYER`;
   no `Manalink=on`.
2. Patch init+reader entries in magic and deckdll (§2 bytes; verify
   `55 8B EC` first; mind the pre-`DllMain` timing warning).
3. Patch the two exercised L6 immediates, self-verifying, abort-on-mismatch
   (§3). Add campaign's site the same way when you get there — it has never
   executed, so log its first hit.
4. Card-art: entry detour at `0x807f` + 32 MiB buffer + call logging (§4),
   then the pixel-identity check; fall back to the relocation-scan operand
   patch if identity fails.
5. Registry: decide consciously — RAM store (proven) vs. real HKCU
   (simpler, unobserved). Either way, no `Path` key needed for the duel,
   no `SerialNumber`, no OS identity values.
6. Leave DPI, display mode, audio, timing, fonts alone for the duel.
   Treat exit code 1 as normal.
7. Before coding, consider fetching from GitHub the three unmirrored files
   that remove all remaining guesswork: `tools/cardart_storage.cpp`
   (fallback operand RVA), `tools/l6_pattern_mapping.cpp` (exact L6 specs,
   settles the off-by-one), `tools/phase1_init_contract.cpp` (install
   mechanics).

### Open unknowns, consolidated

- Card-art fallback operand RVA; scaler return-value contract; `0x87D3`
  wrapper; full caller/size matrix; `0x32000` transform allocation headroom;
  declared scratch capacity; why the duel UI requests 324×282.
- L6 magic immediate off-by-one (runtime-resolvable, §3); campaign L6 site
  layout + IAT slot; the 12 correct mapping calls' addresses.
- Reader original bytes 4–13; `0x402800` per-bit meaning; whether deckdll
  init re-runs if patched late.
- PE timestamps/sections/entry points (read at runtime); cardartlib
  preferred base.
- Everything past the campaign menu and the deck-builder's first second;
  winning a duel; music; debugger-free timing; real-registry persistence.

---

## 8. SCOPE UPDATE (2026-12-11): all binaries, blind build

Live test loops are scarce, so this section catalogues every
binary and every fix/address in the mirror, plus a presentation design that
degrades safely at 1080p/1440p/4K without live tuning. Evidence discipline
is unchanged: **duel = proven end-to-end; campaign = menu + FaceMaker bitmaps
only; deck = first second only; everything past that is untested, not
known-hard.** Blind-build recommendations are labelled **PROPOSED** and are
chosen so that if the guess is wrong, the failure is visible in a log and
the fallback is a config switch, not a rebuild.

### 8.1 Complete binary inventory

Sizes/hashes from `repo/src/setup/owner_build.hpp` (line per row). "Fixes"
= catalogued in-memory interventions in the mirror.

| Binary | Bytes | SHA-256 (short) | Role / fixes | Line |
| --- | ---: | --- | --- | ---: |
| `magic.exe` | 1,700,864 | `db44ce9b…209d5a` | Duel/shell. Init+reader, L6 (§2–3) | 573 |
| `shandalar.exe` | 1,852,416 | `bed6672f…bd37` | Campaign. Init+reader, L6 (unexercised), display (§8.2) | 758 |
| `FaceMaker.exe` (root) | 76,288 | `b4f3d196…a493` | Character creator child. DPI/geometry only (§8.3) | 499 |
| `FaceMaker/FaceMaker.exe` | 89,088 | `c8d15f00…3841` | **Different EXE**, standalone asserts `bg/facebk0New.pcx` (asset is under `FaceArt`, call VA `0x4044df`); intended invocation unproven, campaign spawns the root one. No fix; do not launch | 502; `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:129` |
| `DECK.EXE` | 16,429 | `4c33775a…804b0` | Thin launcher importing `DeckBuilderMain`; no patch sites of its own | 144; `DECK-ADMISSION-2026-10-25.md:9-10` |
| `deckdll.dll` | 355,840 | `3b4623f4…881a2` | Deck builder + shared init/data. Init+reader, L6 (§2–3, §8.4) | 146 |
| `cardartlib.dll` | 139,264 | `fada9019…611a` | Card-art scaler. Scratch redirection (§4) | 71 |
| `drawcardlib.dll` | 178,176 | `c87d7ac3…dff3` | Card rendering. **No defect, no fix** (§8.5) | 202 |
| `CdTools.dll` | 75,264 | `883602c7…91bc` | CD/AutoPlay/disc. **No defect, no fix** (§8.5) | 74 |
| `MAGSND.DLL` | 25,088 | `213b7dc2…bae9e` | Sound, dynamically loaded as `"magsnd"`, 27 ordinal exports, DirectSoundCreate/MMIO. No fix | 577; `CAMPAIGN-AUDIT-2026-10-15.md:36,48`; `campaign_main_child.hpp:124-127` |
| `MAGVID.DLL` | 45,056 | `b686bd43…f90a` | Video (AVI). Never exercised in mirror; no fix, unknown | 578 |
| `STATWIN.DLL` | 55,808 | `c1ca5949…6940` | StatWin screens/AVIs. Never exercised; unknown | 1189 |
| `Manalink.exe` | 304,640 | `7dbc75c9…531c` | Multiplayer; DPLAYX ordinal 1, DirectPlay disabled, later `0xc0000022` unattributed. **Out of scope; never auto-launch** (§5) | 579; `notes-A-baseline.md:43` |
| `ManalinkInterface.dll` | 46,080 | `117a42fe…5774` | ManaLink glue; untested | 619 |
| `gcconn.dll` | 188,416 | `da1ba498…ee6f` | Presumably TEN/online connection; untested, no fix | 564 |
| `MSVCRT.DLL` / `MSVCRTD.DLL` | 266,240 / 393,728 | `3a4cb463…` / `24013cf2…` | Shipped CRTs. Later candidates excluded both and used system CRT (`CLOUD-CONTINUE.md:61`); October runs used the test copy as-is. **PROPOSED:** keep October behaviour (leave in place) unless a load failure is logged | 636-637 |
| `DuelSounds\Deep.wav` | — | `b5b54fec…d0a3f` | Disguised installer registration DLL (§2). Never load it | `INSTALLATION.md:42` |
| `Tutorial/TUTORIAL.EXE` + `FILEIO.DLL` | — | — | Director 5.0, `#FileIO` handler missing, FILEIO is 16-bit NE. **Out of scope** | `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:131` |

Full SHA-256 values for the patched six are in §1; the rest are in
`owner_build.hpp` at the lines above — copy them from there, not from the
short forms here.

**Install-path length — real blind-build trap.** A DeckDLL text-load
overflow was caught in November on a long diagnostic path; the working rule
recorded is: keep the ASCII path to `UIStrings.txt` **under 128 bytes**
(working candidates used a 100-byte UI path, "within the original buffer")
(`repo/docs/NATIVE-CDTOOLS-CANDIDATE-2026-11-26.md:3-6`;
`repo/docs/CLOUD-CONTINUE.md:61`;
`repo/docs/NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md:170,256`).
Exact buffer size/site: **MISSING**. **PROPOSED:** installer defaults to a
short ASCII path (e.g. `C:\Magic\Program`, the original default,
`INSTALLATION.md:18-20`), warns/blocks if `<Program>\UIStrings.txt` ≥ 120
chars or non-ASCII. October's path
(`C:\Games\Magic-DOTP-v3.0-InstallAudit-20261007\Program`) worked for
duel/campaign-menu, so this is a guardrail, not a proven threshold.

### 8.2 shandalar.exe — everything catalogued

Base `0x400000` (INFERRED, §1). Application entry (WinMain) VA `0x4ca090`
(RVA `0xca090`), entry bytes `55 8B EC 81 EC F0 03 00 00`
(`RETAIL-STARTUP-OPTIONS-2026-11-23.md:7`;
`repo/src/loader/campaign_boundary_plan.hpp:41`). Magic's equivalent entry:
VA `0x5500d0` (`RETAIL-STARTUP-OPTIONS-2026-11-23.md:7`).

Fixes (same bytes as §2–3):

- Identity RVA `0x40a29` → `31 C0 C3`; reader RVA `0x40d7a` → 13-byte stub
  (`init_admission.hpp:11`). Gate return VA `0x4ca15b`, settings call
  `0x4ca156` (`RETAIL-STARTUP-OPTIONS-2026-11-23.md:20`). Live: startup
  EAX 0 at 282 ms (`CAMPAIGN-OBSERVATION-2026-10-16.md:38`).
- L6 call VA `0x4636d4` (RVA `0x636d4` INFERRED), **zero calls observed** in
  any October campaign run (`CAMPAIGN-OBSERVATION-2026-10-16.md:39,76-77`).
  Patch it self-verifying per §3 and log the first hit — blind build must
  assume it fires in the world/deck paths nobody reached.
- deckdll + cardartlib fixes apply in-process too (campaign loads five
  initial modules incl. deckdll/cardartlib/drawcardlib/cdtools;
  `CAMPAIGN-AUDIT-2026-10-15.md:35`, `notes-B-code.md:20`). Card-art
  redirection in the campaign is **unexercised evidence-wise** (§0) but
  harmless to install: same DLL, same hash, same detour.

Startup sequence / addresses (static + live, for log checkpoints):

| Step | VA (RVA) | Notes |
| --- | --- | --- |
| Single-instance check | cmdline copy `0x4ca0a6`, compare `0x4ca12b` | `FindWindow` class lookups at RVA `0xca0d0/0xca113` for `ShandalarMainClass` / `Magic Shell`. Existing campaign window → restore/foreground, exit 0. Only shell + `/MTGshell` prefix (9 chars, case-insensitive) → continue; shell without prefix → posts fixed message, exit 0. Neither → normal start. **Blind trap: a leftover/zombie window makes launches silently exit 0** — log this case | `RETAIL-STARTUP-OPTIONS-2026-11-23.md:11-20`; `campaign_main_child.hpp:73` |
| Free-space warning | `GetDiskFreeSpaceA` `0x4ca1a6`, IAT RVA `0x55b95c` | 32-bit multiplication overflow; "Low Memory/Swap File" dialog seen once, dismissible, execution continues | `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:116`; `notes-A-baseline.md:63`; `campaign_entry_routes.hpp:146` |
| String tables | dir helper `0x462da3`; `AdvStrings.txt` `0x4ca239`, `AdvBlocks.txt` `0x4ca269` | Zero result → error + exit | `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:117` |
| Class registration | `0x4ca356` (return RVA `0xca35c`) | Class **`ShandalarMainClass`**, style `0x23` (CS_HREDRAW\|CS_VREDRAW\|CS_DBLCLKS), WndProc RVA `0xca93a`, no class/window extra, icon 101 (RVA `0xca326`), cursor IDC_ARROW 32512 (`0xca336`) | `campaign_main_child.hpp:102-108` |
| Width query + mode helper | `0x4ca3b5` | See display below | `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:118` |
| Cleanup callback | WinMain RVA `0xca382` registers `0x4cadeb` via atexit wrapper RVA `0x1788c0` | Calls `GetVersion` IAT RVA `0x55b8ec` — ordinary, leave native | `NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md:288-292` |
| Window creation | `0x4ca641` (return RVA `0xca647`) | **`WS_EX_TOPMOST`, `WS_POPUP`**, class `ShandalarMainClass`, title **`Magic: Shandalar`**; ShowWindow return RVA `0xca660`. Width/height are the selected canvas (logical) | `campaign_main_child.hpp:118-121` |
| Sound | `LoadLibraryA("magsnd")` return RVA `0x166fa3`, ordinal lookups `0x166fe4` | 27 ordinals dispatched live Oct 15; audible campaign sound unproven | `campaign_main_child.hpp:124-127`; `CAMPAIGN-AUDIT-2026-10-15.md:36` |
| Timer | `timeBeginPeriod` `0x4ca6f1`, `timeSetEvent` `0x4ca70c` | Periodic, callback RVA `0xcabed`, resolution = period; kill/end RVA `0xcacf8/0xcad04` | `LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:119`; `campaign_main_child.hpp:140-148` |
| Engine thread | `0x4ca7f5` | `CreateThread`, stack `0x2000`, start RVA `0x6cd90` (**cdecl, ends in RET not RET 4** — only matters if you wrap it; don't), critical section RVA `0x50f280`, worker posts `WM_CLOSE` before returning | `campaign_main_child.hpp:154-172` |
| Display restore | `ChangeDisplaySettingsA(NULL,0)` return RVA `0xcad96`, IAT RVA `0x55bb10` | The only campaign `ChangeDisplaySettingsA` site the later code catalogued is this cleanup call — **the mode-set call site itself is MISSING from the mirror** (helper at `0x4ca3b5` presumably reaches it, possibly via a shared library). Hook the IAT, not a guessed site | `campaign_main_child.hpp:176-177`; `campaign_entry_routes.hpp:180` |
| FaceMaker spawn | caller `0x49F0A1-0x49F0BE`, `_spawnl` IAT VA `0x95B970` (RVA `0x55b970`) | `_spawnl(0 /*_P_WAIT*/, path, path, "/S", NULL)`, `"/S"` at VA `0x581E24`, tests result −1. Synchronous: parent blocks until child exits | `CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md:14-31` |
| CD/sound fallback | `GetDriveTypeA` IAT RVA `0x55b8ac` | Sound-file search identifies a CD drive **only if its local probe fails**; static, never exercised. No CD check gates startup (L1 was the gate). Keep local `Sound\` complete and this should never fire; log if it does | `NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md:296-302` |
| INI fonts | `GetPrivateProfile*` calls `0x4650b6/0x4650f2/0x46515f` (magic: `0x494923/0x49495f/0x4949cc`) | `[Fonts]` size default 20, bold 0, face default `MS Sans Serif`. No INI needed | `RETAIL-STARTUP-OPTIONS-2026-11-23.md:22` |
| Palette debug window | class `ShowPaletteClass`, title `Current Palette`, sites RVA `0x17429f/0xcaa73` | Exists; when it appears is unrecorded. Don't be surprised by it in window enumeration | `repo/src/loader/campaign_main_messages.hpp:8` |

Display behaviour, measured (Nov 19–20, dual 4K 175%):

1. First screen-DC `HORZRES` = 2194 (unaware). Program requests a
   **1024×768 mode** (primary only; secondary stayed 3840×2160, shifted).
2. Second `HORZRES` = **819** (1024 physical at 120 effective DPI).
   Selector recognises exactly **640 / 800 / 1024**; default branch keeps
   the **640×480 canvas globals** — campaign does not divide by zero, it
   silently picks the wrong canvas.
3. With **`/1`**: WinMain's own `1` branch initialises 1024×768 before any
   named section and **skips the second query**. `/1` also skips the
   `/MTGshell` post-exit shell branch (recorded Nov 29). First query still
   happens (2194). Whether `/1` still performs the mode switch: the Nov 20
   run's window was 1024×768 logical / 1280×960 physical, only 1024×768
   visible, clicks offset **1.25×** — i.e. the desktop *was* at 1024×768
   with 125% virtualisation and the unaware window got clipped
   (`CAMPAIGN-WIDTH-SELECTION-2026-11-19.md:3-17`;
   `CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md:16`;
   `NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md:302`).
4. Oct 16 menu capture was 800×600 while canvas globals were (per Nov 19)
   640×480 default — window size ≠ canvas; don't infer canvas from captures
   (`notes-A-baseline.md:56`; `CAMPAIGN-OBSERVATION-2026-10-16.md:52`).

Shared sections (parent-created, name-based, `PAGE_READWRITE|SEC_COMMIT`,
hFile `INVALID_HANDLE_VALUE`, all return to shandalar RVA `0x173114`):
`rpbips1` 819,200 (1024×−800 8-bit header), `rpbips2` 307,840 = 640×481
unaware-default / **787,456 = 1024×769 with `/1`** (note the extra row),
`rpbips5` 20,992 (102×524 aux at 1024 geometry… recorded as measured),
`rpbips3` 99,200 (1024×247 aux recorded Nov 20 — sizes are
geometry-dependent, don't hardcode)
(`SECTION-PROVENANCE-2026-10-25.md:10-21`;
`CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md:7-12`). Child requests both main
sections by name at 786,432 (1024×768), gets error 183 (exists), and
`CreateDIBSection` (1024×−768, 8-bit, `BI_RGB`, `PAL_COLORS`, offset 0)
succeeds iff the parent section is big enough. Character record: row 200,
byte 204,800 at 1024 stride (`CAMPAIGN-WIDTH-SELECTION-2026-11-19.md:17`).
**Blind implication: geometry coherence is the whole ballgame — parent and
child must both land on 1024×768, every launch, on any monitor.**

GDI surface (imports, IAT RVAs in shandalar): `GetDeviceCaps 0x55b78c`,
`AddFontResourceA 0x55b7fc`, `SetDIBitsToDevice 0x55b800`, `BitBlt 0x55b83c`,
`CreatePalette 0x55b850`, `StretchBlt 0x55b85c`, `CreateDIBSection 0x55b864`,
`SelectPalette 0x55b86c`, `RealizePalette 0x55b870`,
`SetStretchBltMode 0x55b874` (mode required `COLORONCOLOR` in later code),
`CreateWindowExA 0x55bbe4`, `RegisterClassA 0x55bcb4`,
`GetSystemMetrics 0x55bbdc`, `timeBeginPeriod 0x55bccc`
(`campaign_entry_routes.hpp:146-668` passim; `campaign_main_child.hpp:117`).
Which of BitBlt/StretchBlt/SetDIBitsToDevice presents the final frame, and
at what rect: **MISSING** — another reason not to build a capture-and-scale
presenter blind (§8.7). `SetSystemPaletteUse` sites RVA
`0xca77c/0xcad1d/0xca8a2` (`campaign_main_child.hpp:149`).
Fonts: shandalar, drawcardlib, deckdll import
`AddFontResourceA/RemoveFontResourceA`, FaceMaker `AddFontResourceA`; seven
disc fonts were selectable after runs (`CAMPAIGN-FONT-GUARDS-2026-11-20.md:3-17`).
**PROPOSED:** let fonts register natively (October duel fonts worked);
optionally reroute to `AddFontResourceExA(FR_PRIVATE)` behind a config flag
if system-wide registration is unwanted — unproven, default off.

**PROPOSED free-space fix (unproven, low risk):** hook `GetDiskFreeSpaceA`
(IAT RVA `0x55b95c`), call original, then cap the reported free clusters so
`sectorsPerCluster·bytesPerSector·freeClusters ≤ ~1.5 GB` and total
similarly ≤ ~2 GB−ε. Kills the Low Memory dialog class without touching
code. Config-switchable; log original vs. capped.

### 8.3 FaceMaker.exe (root) — everything catalogued

Base `0x400000`, entry VA `0x40ad60` (RVA `0xad60`), first bytes
`64 A1 00 00 00 00`, no TLS, imports KERNEL32/USER32/GDI32/comdlg32/MSVCRT,
**no registry imports, no init/reader/L6 sites** — geometry is its only
catalogued defect (`CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md:38-53`;
`hardware_trace.cpp:605-609`). Sections include `.text/.rdata/.data/.idata/
MPS_CODE/.reloc` (reloc originally RVA 167,936); no original resources
(`PHASE1-FACEMAKER-DPI.md:7,17`). It sets its own CWD from
`GetModuleFileNameA` (`SetCurrentDirectoryA` VA `0x403FFC`), reads
`FaceMostRecent.txt` (fopen `0x40445B`, fscanf `0x40448F`), has a file-write
helper VA `0x408970` (fopen `"wb"` `0x40898D`, fwrite `0x40899D`, length from
`_msize`) whose caller/path were never observed
(`CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md:47-53`).

Exact failure chain (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:54-73`;
`DISPLAY-MODE-2026-10-08.md:24-26`):

| Checkpoint | VA | Behaviour |
| --- | --- | --- |
| Initial `HORZRES` | call `0x4056a1`, ret `0x4056a7` | If reported width **> 1024**, call mode helper |
| Mode helper | `0x4061bd` | `ChangeDisplaySettingsA` at `0x40622c`: DEVMODEA size 156, 1024×768, fields `0x180000` (DM_PELSWIDTH\|DM_PELSHEIGHT), flags 0 (not `CDS_UPDATEREGISTRY`); ret `0x406232` |
| Restore | callback `0x40623c` via `_onexit`; `ChangeDisplaySettingsA(NULL,0)` at `0x4061e1` | Normal exit only; crash/terminate leaves desktop at 1024×768, secondary shifted |
| Second `HORZRES` | call `0x405832`, ret `0x405838` | 819 unaware on the test rig |
| Selector done | `0x4058d4` | Exact 640/800/1024 only; **no default — canvas stays 0×0** (unlike campaign) |
| Scaler call | `0x40270a` | 37×29 source, zero scaled dims; conversion is `selected_width·dim/640` (1024 → 59×46) |
| Crash | `idiv esi` `0x408fcd` (RVA `0x8fcd`) | Numerator 2,424,832 (`37<<16`), ESI=0, `0xc0000094` |

Proven bounded fix (Oct 8): embedded **per-monitor** DPI manifest on a test
copy (SHA `2ba65cad…`, 77,312 B) → awareness 2, queries 3840 → real switch
to 1024×768 → 1024 → canvas 1024×768, 37×29→59×46, division succeeds.
System-aware failed (1434), external sidecar ignored. Stopped after the
division; UI/save never proven standalone, and in-family it only got as far
as opening both bitmaps (Nov 20, with `/1` parent)
(`PHASE1-FACEMAKER-DPI.md:11-15`; `CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md:3-18`).
**Do not ship a manifested EXE** (byte-identical baseline rule, and it
creates parent/child incoherence). Runtime equivalent in §8.7. Note the
closeout's warning: feeding physical 3840 to the exact-case selector is
still unsupported — awareness alone only works *because* the real mode
switch happens first (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:71`).

Child-injection requirement: FaceMaker is spawned by the game, not by us.
**PROPOSED:** hook `CreateProcessA` (MSVCRT `_spawnl` goes through it) in
shandalar — or use `DEBUG_PROCESS` in the loader — to get the child
suspended, install the same display hooks (§8.7), resume. Match on image
name `FaceMaker.exe` + hash; pass everything else through untouched. Also
expect the child to need writable `Program\` (FaceMostRecent / portrait
outputs, paths unobserved) and to return an exit status the parent tests
against −1 only (static; natural return never observed).

### 8.4 DECK.EXE / deckdll.dll

- Fixes: init RVA `0x14119`, reader `0x1446a`, L6 call RVA `0x30b24`
  (§2–3). Pre-`DllMain` timing matters most here (§2 warning): DllMain
  ignores L1 failure, internal directory stays empty, `_chdir("")` fails,
  palette path becomes `\DUELPALall.TR`.
- Palette chain, cleared live Oct 25 with init fixed (deckdll RVAs):
  initializer status 0 `0x11208`, internal dir = Program `0x11281`,
  `_chdir` `0x11628/0x1162E`, `fopen(DUELPALall.TR,"rt")` `0xEB7F/0xEB85`,
  LOGPALETTE `0x300`/256 `0x310D4`, `CreatePalette` nonzero `0x310DA`,
  setup returns 1 `0x1183E` (`DECK-ADMISSION-2026-10-25.md:26-34`).
  Palette file 1,028 B, version `0x300`, 256 entries, optional
  `DUEL.plogpal` overlay; setup call VA `0x10011839` → `0x10031003`
  (`AUDIT-2026-10-07.md:42-44`). GDI logical palette, **not DirectDraw**;
  works on 32-bit desktop.
- Then 8 card-art calls byte-identical, 9th 385×335 stopped by the earlier
  ceiling (§4). With the 32 MiB buffer this path should simply proceed —
  **first deck UI/edit/save will happen in v1, unobserved**. Log scaler
  calls, window creation, and file writes (deck saves: format/dir
  **MISSING** from mirror).
- IAT anchors (deckdll RVAs): `CreateWindowExA 0x252a60`,
  `RegisterClassA 0x252ab0`, `GetSystemMetrics 0x252b30`,
  `CreateDIBSection 0x252710`, `StretchBlt 0x25271c`,
  `SetDIBitsToDevice 0x252720`, `BitBlt 0x252754`, `GetDeviceCaps 0x25276c`,
  `AddFontResourceA 0x25277c`, `CreatePalette 0x2527ac`,
  `SelectPalette 0x2527d0`, `RealizePalette 0x2527d4`
  (`repo/src/loader/campaign_deck_routes.hpp:57-182`). Window class name /
  size / display-mode behaviour of the deck builder: **MISSING** (never
  reached a window in the mirror). No `ChangeDisplaySettingsA` route was
  catalogued for deckdll — **INFERRED** windowed like the duel, verify by
  import scan at build time and log.
- Campaign also imports `DeckBuilderMain` from DECKDLL (IAT RVA `0x55b760`,
  `campaign_entry_routes.hpp:658`) — in-campaign deck editing presumably
  calls it in-process, inheriting campaign geometry/hooks. Untested.

### 8.5 drawcardlib.dll, CdTools.dll, MAGSND, video

- **DrawCard: no defect found.** November containment work (not bug-fixing)
  established: initializer creates indexed 8-bit DIBs with full 256-colour
  palettes (first image section 6,208 B), three unnamed paging-file
  allocations from its caller in the campaign (all succeeded; these are
  among the 12 correct `0x08000004` mapping calls — do not touch), logical
  fonts/pens/brushes, natural return Nov 28
  (`PRIVATE-COMPLETION-CHECKPOINT-2026-11-26.md:3-11`;
  `CAMPAIGN-WIDTH-SELECTION-2026-11-19.md:23`;
  `NATIVE-PLAYER-INTEGRATION-2026-11-27.md:127-135`). Section quirk if you
  ever patch it (you shouldn't): `MPS_CODE` RVA `0x155000`, vsize `0x4a8`,
  raw `0x600`, characteristics `0xc0000040` — data flags, not executable
  (`PRIVATE-COMPLETION-CHECKPOINT-2026-11-26.md:21`). Catalogued call
  returns: `CreatePalette` RVA `0xadcc`, `SelectPalette 0xa693`,
  `RealizePalette 0xa69d`, `SetStretchBltMode 0xa6c5`
  (`repo/src/loader/campaign_drawcard_child.hpp:287-294`).
- **CdTools: no defect found.** 72 imports (registry, AutoPlay message
  registration, disc/file ops, `GetDiskFreeSpaceA` IAT RVA `0x14198`);
  initializer returned naturally in the Nov 28 combined profile; the failure
  that day was the DeckDLL text-path overflow, not CdTools
  (`NATIVE-CDTOOLS-CANDIDATE-2026-11-26.md:3-24`;
  `repo/src/loader/campaign_cdtools_routes.hpp:35`). In October it loaded
  as one of the five initial campaign modules with no intervention and the
  menu worked. **PROPOSED:** leave entirely native; log AutoPlay/disc calls
  only if a hang is reported. No CD-in-drive requirement was ever observed.
- **MAGSND:** dynamic load, 27 ordinals, DirectSoundCreate/MMIO; magic also
  imports `mciSendCommandA` (WAV music, trigger unknown). Duel effects
  proven; campaign audio unproven but no defect catalogued
  (`AUDIO-EVENTS-2026-10-30.md:54`; `notes-A-baseline.md:92`).
- **MAGVID/STATWIN/AVI:** completely unexercised. Blind risk: 1997 AVI
  codecs (likely Indeo/Cinepak-era — **codec identity MISSING from
  mirror**) may not decode on Win11. **PROPOSED:** do nothing pre-emptively;
  make sure a failed video can't hang the loader (it can't — it's in-game),
  log `MAGVID`/`STATWIN` loads and MCI errors, and note "skip intros" as a
  known-unknown for the first test session rather than guessing a patch.

### 8.6 Duel (magic.exe) presentation facts

- No display-mode change, ever observed. Windowed GDI; main window plus
  auxiliary top-level windows (**Hand Card**, **Full-size card** — Alt-Tab
  cycles among them; minimize hides auxiliaries; context menus, original
  file dialogs) (`FOCUS-DISPLAY-AUDIT-2026-10-31.md:22-32`;
  `notes-A-baseline.md:55,95`). Menu capture 3816×2149 on the 4K/175% rig
  (`V2-M3-MENU-SMOKE-2026-10-10.md:13`) — i.e. the unaware window was
  effectively desktop-sized and OS-scaled; 800×600 shell art inside it.
  Exact main-window class/style/size logic: **MISSING** (class name
  presumably `Magic Shell`, per the campaign's lookup — **INFERRED**).
  `RegisterClassA` VA `0x550e66`, `CreateWindowExA` VA `0x550349`,
  init-failure MessageBox `0x550411`
  (`LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md:113-115`).
- Card-art requests scale with window size (324×282 on that rig; deck
  385×335) — bigger/higher-DPI desktops will request more. The 32 MiB
  buffer + call logging covers this blind; do not clamp dimensions.
- **PROPOSED: do not spoof `GetDeviceCaps` or touch DPI in magic.exe.**
  Its proven configuration is "unaware, OS-scaled, desktop-sized window";
  that already works at 1080p/1440p/4K in principle, with Windows doing
  the scaling and input virtualisation consistently. Any "improvement"
  (awareness, forced canvas) is an unproven variable — config-flag it
  default-off if built at all.

### 8.7 Presentation design for 1080p / 1440p / 4K (blind)

Principle: **make the game believe it is on a 1024×768 desktop, let Windows
DPI virtualisation do the scaling, never change the user's display mode.**
This is **PROPOSED** — October/November proved real mode switches, not
spoofing — but each piece maps to a measured checkpoint, and the fallback
(real switch) is one config switch away.

Campaign + FaceMaker (same hooks both processes, §8.3 child injection):

1. Launch shandalar with **`/1`** (canvas 1024×768, skips second query,
   skips `/MTGshell` post-exit branch).
2. Hook `ChangeDisplaySettingsA` (IAT; shandalar RVA `0x55bb10`, FaceMaker
   by import name): log DEVMODE, return `DISP_CHANGE_SUCCESSFUL` (0) without
   calling the original — both for the 1024×768 set and the `(NULL,0)`
   restore. No desktop disruption, no secondary-monitor shift, no
   abnormal-exit residue, works on monitors that don't even offer 1024×768.
3. Hook `GetDeviceCaps`: for screen DCs return `HORZRES=1024`,
   `VERTRES=768`; pass everything else through. Consequences at measured
   checkpoints: FaceMaker's `>1024` check (`0x4056a1`) doesn't fire,
   selector (`0x405832`) gets exactly 1024 → 1024×768 canvas, no zero
   divisor; campaign first query is coherent with `/1`. **Do not** spoof
   `BITSPIXEL=8`/`SIZEPALETTE` blind — the earlier private renderer did
   (`campaign_main_child.hpp:111-113`), but the original demonstrably ran
   its 8-bit DIB/palette path on a real 32-bit desktop in October; lying
   about colour depth is an unproven variable. (If a palette-path failure
   is ever logged, that spoof is the documented next lever.)
4. Leave the processes **DPI-unaware** (default). The 1024×768 logical
   `WS_POPUP` window is then bitmap-scaled by Windows by the monitor's
   scale factor, with mouse coordinates virtualised to match — no input
   transform code, no 1.25× offset class of bug. Expected sizes:
   1080p@100% → 1024×768 (fits, unscaled); 1080p@125% → 1280×960;
   1440p@125–150% → 1280×960…1536×1152; 4K@175% → 1792×1344;
   4K@200% → 2048×1536. All fit their desktops. It will not be
   edge-to-edge fullscreen — that is the honest blind trade; true
   fullscreen scaling needs the missing present-path evidence (which blit,
   what rect) or a live session.
5. **PROPOSED window placement:** hook `CreateWindowExA` for
   `ShandalarMainClass` (and FaceMaker's main window by size/style match,
   class name MISSING — log it first run): centre the 1024×768 logical
   window using real `GetSystemMetrics(SM_CXSCREEN/SM_CYSCREEN)` (unspoofed,
   logical units), and drop `WS_EX_TOPMOST` (config-switchable) so Alt-Tab
   and dialogs behave. Don't resize — the game draws 1024×768 regardless.
   Risk: game may assume (0,0) for cursor clipping/`ClipCursor` or
   screen-DC drawing. **MISSING evidence either way** → make centering a
   config option, default **on** but first thing to flip if input is offset.
   Similarly log `ClipCursor`/`SetCursorPos` calls if present.
6. Fallback mode (`display=real-switch`): no caps spoof, no mode no-op;
   set per-monitor DPI awareness programmatically at injection time
   (`SetProcessDpiAwarenessContext`, before any window) for campaign +
   child, keep `/1`, let the real 1024×768 switch happen, and have the
   *loader* capture all monitors' modes pre-launch and restore on exit/
   crash (the games' own restore is normal-exit-only). This is closest to
   the Nov 20 proven geometry (which was unaware parent + manifested child
   + `/1`, clipped window and all — awareness-for-both is itself
   unproven, hence fallback, not default).

Duel/deck: no display hooks (§8.6). Deck window behaviour unknown — log
`CreateWindowExA`/`GetDeviceCaps`/`ChangeDisplaySettingsA` (if imported)
from day one so the first test session produces the missing evidence
automatically.

Logging is part of the blind design, not an extra: one line per hook hit
(module, API, args, return, caller RVA), scaler calls with geometry,
section creations with sizes, child spawn, exit codes. Every PROPOSED item
above should be individually switchable in a config file so the tester can flip
one variable per session without a rebuild.

### 8.8 Blind-build risk register (what will most likely bite first)

1. **Deckdll pre-`DllMain` patch timing** (§2) — mitigated by debug-event
   loader or equivalent; verify by logging deckdll internal-dir/palette
   path success.
2. **FaceMaker child injection + natural return** — never observed end to
   end; parent blocks in `_spawnl`. If the child hangs, the campaign hangs
   with it. Loader watchdog + clear log line at spawn/return.
3. **Campaign world first entry** — literally never run. L6 site, card-art,
   DrawCard, MAGSND, timer thread, save format all get their first real
   exercise in v1. Expect a new bug; the logs are how it gets found.
4. **Real HKCU registry persistence** vs. October's always-empty RAM store
   (§0/§5), incl. a pre-existing `Manalink=on`.
5. **Long/non-ASCII install path** text overflow (§8.1) — guardrailed.
6. **AVI codecs** (MAGVID/STATWIN) — unknown, possibly silent no-video.
7. **Debugger-free timing** — AI/timer speed unproven; `timeSetEvent`
   periodic engine thread may run hot or fast. No pre-emptive throttling;
   log timer period.
8. **Single-instance zombie window** silently exiting launches (§8.2).
9. **Deck builder UI/save** first run; **in-campaign `DeckBuilderMain`**.
10. **Transform `0x32000` allocations** at geometries beyond October's
    (§4) — scaler logging will show the request that does it.
