# Registry / install / settings requirements — MTG Duels of the Planeswalkers v3.0

Extracted 2026-12-11 from the local audit mirror
`~/workspace/mtg-1997-restoration/audit-2026-12-11/` (repo paths below are
relative to `audit-2026-12-11/repo/` unless noted; `notes-A` / `notes-C` are
the Dec 11 audit notes in `audit-2026-12-11/`). Build in question: Duels of
the Planeswalkers **v3.0**, printed disc ID `0-506-47-101`, Redump 83703
(`docs/BASELINE.md`). Raw traces are private (not in the mirror), so where a
doc says "raw values remain in the private trace," those values are **not
recoverable from the mirror** and are marked as such below. Nothing here is
invented; general Windows/WOW64 facts not in the mirror are flagged
*(general Windows, not audit-measured)*.

---

## 0. Headline answers

1. **Yes — the in-memory init fix completely bypasses the HKLM gate, and no
   admin rights / no HKLM writes are needed at all.** One correction to the
   task's phrasing: it is not a single "13-byte init fix." It is **two**
   in-memory entry replacements per module (`docs/PHASE1-INIT-CONTRACT.md`,
   `tools/phase1_init_code.cpp`):
   - **3 bytes** — identity routine → `xor eax,eax; ret` (`31 C0 C3`),
     cdecl success. This is the one that kills the
     `FirstInstallDateTime`/`ProductId` HKLM read: the original routine
     never executes, so the registry is never even opened for OS identity.
   - **13 bytes** — flags/registration reader → writes `0x402800` (the
     verified Duels installer mask) through the caller's output pointer,
     returns 0. This kills the HKLM `SerialNumber` read.
   Applied before the original routines run, to magic (RVAs
   `0x3c36b/0x3c6bc`), campaign (`0x40a29/0x40d7a`), and deckdll.dll
   (`0x14119/0x1446a`), hash-allowlisted, protection restored, icache
   flushed. Live result Oct 8: both startup gates return **EAX=0** instead
   of 1, non-elevated, "No game registry values, OS identity, DirectPlay,
   fonts, drivers… were written/enabled." Every successful October run
   (full duel, save/load, campaign menu, deck palette) ran with **zero real
   registry writes and the game keys entirely absent** (notes-A §3).
2. **HKCU-only is not just feasible — zero-pre-seeded-registry is the proven
   configuration.** The only registry the game demonstrably wants at runtime
   is its own HKCU settings, which it **creates itself** (`RegCreateKeyExA`)
   from an empty store every run. The launcher does not need to write a
   single registry value; it just needs to *let the game* write HKCU (or
   redirect it to a private file if portability is wanted — a choice, not a
   requirement). Caveats in §2.3 (unexercised paths, CdTools imports).
3. **Do NOT reproduce the installer's `Manalink=on`** — it actively hurts
   (triggers a DirectPlay dependency, §1.4). Absent is correct.
4. **No game-side CD check was ever observed.** All October runs were from an
   extracted folder on `C:`; the launch gate was explicitly "NOT… CD check"
   (notes-A §2 L1). The every-launch CD demand in the late project was
   The earlier project's own `play_disc.hpp`, not the game's (§3.6).
5. **Short ASCII path is a hard engine constraint**, not tidiness: DeckDLL
   has a **128-byte buffer for the full path to `UIStrings.txt`** (§3.4).

---

## 1. Exact registry keys/values

### 1.1 The HKLM OS-identity gate (the launch killer, L1)

Sources: `docs/LAUNCH-AUDIT-CLOSEOUT-2026-10-08.md` L1,
`docs/LIVE-TRACING-2026-10-07.md`, `docs/AUDIT-2026-10-07.md`,
`docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`, notes-A §2.

| Item | Exact detail |
| --- | --- |
| Key | HKLM `SOFTWARE\Microsoft\Windows\CurrentVersion` — the **old Win9x path**, not `Windows NT\CurrentVersion`. Opened with `RegOpenKeyA`; the key itself **opens successfully** on Win11 (both views list e.g. `ProgramFilesDir`, checked Nov 23 on build 26200.9974). |
| Value 1 | `FirstInstallDateTime` — four-byte DWORD-like date. Type variable seeded with 4 (`REG_DWORD` code) but that is an API **output**, "not a validation request" — the audit does not establish that the game checks the returned type. |
| Value 2 | `ProductId` — same key, 1024-byte ANSI buffer, type variable seeded with the `REG_SZ` code. Static only: treated as non-empty NUL-terminated string, cyclically extended to ≥16 chars, last 8 bytes feed registration state. **Never reached live** (value 1 fails first). |
| Missing behavior | `RegQueryValueExA` returns 2 (`ERROR_FILE_NOT_FOUND`) → init routine returns 1 → startup gate takes failure branch → **clean natural exit code 0 before any window**. It does not create the value, prompt, or error-dialog. Magic query/return `0x43c4cc/0x43c4d2`, gate `0x550158/0x550160`; campaign `0x440b8a/0x440b90`, gate `0x4ca15b/0x4ca163` (preferred-image VAs). |
| Deck builder | Same gate inside `deckdll.dll` init; DllMain **ignores** the failure, internal directory stays empty, `_chdir("")` fails, palette path becomes `\DUELPALall.TR` → misleading "Couldn't create the palette." CreatePalette never reached (closeout L2). |
| Presence on Win11 | Both value names absent at that exact path in **both the 32-bit and 64-bit registry views** (Oct 7, re-checked Nov 23). These are OS identity values the installer *expected*; the installer never created them (`docs/INSTALLATION.md`). |

Why "just add the value" is unproven: `FirstInstallDateTime` alone gets you
to the `ProductId` read, and both feed the machine-bound `SerialNumber`
decoding (§1.2). A consistent fabricated triple was never demonstrated, and
the audit explicitly recommends against fabricating OS identity. The
in-memory replacement (§0.1) is the proven route.

**WOW6432Node implications.** The mirror never records a literal
`WOW6432Node` path — it consistently says "both inspected registry views"
and warns: "A 32-bit application's registry view matters on x64 Windows;
document the actual view for any future reproduction rather than blindly
creating duplicate keys in both views" (`docs/INSTALLATION.md`). What is
audit-established: the game is a 32-bit WOW64 process calling ANSI
`RegOpenKeyA`/`RegQueryValueExA` with no documented `KEY_WOW64_*` flags, and
the values are absent in both views, so the distinction never mattered
empirically. *(General Windows, not audit-measured: a 32-bit process
without `KEY_WOW64_64KEY` sees the 32-bit view of `HKLM\SOFTWARE` —
physically `HKLM\SOFTWARE\WOW6432Node` for redirected keys, with some
`Microsoft\Windows` subkeys shared/linked rather than redirected, which is
exactly why hardcoding a `WOW6432Node` literal is a bad idea. If anything
ever must touch the 32-bit view from a 64-bit launcher, use
`KEY_WOW64_32KEY`, or do it from a 32-bit process. `HKCU\Software` is not
redirected — the game's HKCU key is the same key a 64-bit tool sees.)*
Also audit-noted: Windows legacy registry **virtualization excludes
`HKLM\Software\Microsoft\Windows` and subkeys**, so a VirtualStore-style
trick cannot supply the missing values
(`docs/ORIGINAL-EXE-STARTUP-2026-11-23.md`). For v1 all of this is moot:
with the 3-byte identity replacement, this key is never opened.

### 1.2 HKLM `SerialNumber` — machine-bound expansion flags (L5)

Sources: closeout L5, `docs/INSTALLATION.md`, notes-A §1–2.

- Key: HKLM `SOFTWARE\MicroProse\Magic: The Gathering` (**no `\1.0`** —
  closeout L5 is explicit; INSTALLATION.md's table says "HKLM same game
  key," which is ambiguous against its `…\1.0` Path row, but the reader
  disassembly in L5 names the unversioned key).
- Value: `SerialNumber`, 12-byte `REG_BINARY` record (reader buffer seeded
  with REG_BINARY's type code). **Not a text serial, and the flag mask is
  not the payload**: encoding depends on the obsolete
  `FirstInstallDateTime`/`ProductId` state, with checksum/decoded-word
  checks.
- Readers: magic `0x43c6bc`, campaign `0x440d7a` (VAs; RVAs `0x3c6bc` /
  `0x40d7a`). Output flags initialized to zero; open/alloc/query failure →
  return 1; checksum or decoded-word mismatch → return 2; success → 0 with
  decoded flags.
- **Missing behavior: feature gating, not a proven exit.** Selectors (magic
  `0x496449`, campaign `0x466bd8`) return true immediately for requests
  containing bit 1; other requests call the reader and return **false** on
  failure. "A missing record can therefore hide expansion availability; it
  is not established that it must cause a second whole-program exit." No
  successful original reader call was ever observed live.
- Writer (installer only): `Program\DuelSounds\Deep.wav` is a disguised
  PE32 DLL (SHA-256 `b5b54fec…70d0a3f`, 23,552 B in the catalog), exports
  `FillProgramGlobals`/`ReadProgramFlags`/`WriteProgramFlags`; setup loads
  it, reads existing flags, writes ownership/expansion flags including the
  Duels mask **`0x402800`**.
- V1 handling (proven): the 13-byte reader replacement returns 0 and
  `0x402800`. Selectors/rules/cards untouched — "not a blanket true return
  from every feature selector" (`docs/PHASE1-INIT-CONTRACT.md`). Note the
  Oct 8 doc's honesty bound: in the first bounded runs the game hadn't yet
  called the new reader before the stops, so expansion availability was
  "NOT DEMONSTRATED" then; later full-duel runs played real decks/cards
  with this replacement in place (notes-A §3), but no doc in the mirror
  does a card-set/expansion-menu inventory. Verify expansion cards appear
  in v1 testing; don't assume the mask's full semantics beyond "verified
  Duels installer mask."

### 1.3 HKCU settings the game itself reads/writes (MultiOptions etc.)

Sources: `docs/AUDIT-RAM-REGISTRY-2026-10-10.md`,
`docs/V2-M3-MENU-SMOKE-2026-10-10.md`, `docs/AUDIT-FIRST-CHANCE-2026-10-10.md`,
`docs/V2-PHASE2-AUDIT-2026-10-10.md`, `docs/CAMPAIGN-AUDIT-2026-10-15.md`,
`docs/CAMPAIGN-OBSERVATION-2026-10-16.md`, `tools/audit_memory_registry.cpp`,
notes-A §3.

**Proven live (magic.exe, Oct 10, empty store):**

- Namespace: `Software\MicroProse\Magic: The Gathering` and descendants,
  HKCU/HKLM separated in the RAM model; everything observed at runtime was
  HKCU settings. Eight ANSI imports involved, in **both magic.exe and
  deckdll.dll** (16 IAT slots): `RegCreateKeyA/ExA`, `RegOpenKeyA/ExA`,
  `RegQueryValueExA`, `RegSetValueExA`, `RegFlushKey`, `RegCloseKey`.
- Sequence, fresh Run 01: calls 1–5 **open missing settings keys, return
  status 2** (the mirror does **not** name these five keys — private
  trace); call 6, on Duel selection, `RegCreateKeyExA` HKCU
  `Software\MicroProse\Magic: The Gathering\MultiOptions` → success, new
  disposition; calls 7–14: **eight `REG_SZ` writes**; calls 15–16:
  flush/close.
- The eight value names, exact: **`DeckMinimum`, `DeckType`, `PlayerDeck`,
  `PlayerRandom`, `BestOf`, `FreePlay`, `Ante`, `AllowSideboarding`** — all
  `REG_SZ`.
- **What values did the October runs use? The mirror does not say.** "The
  raw original values, arguments and caller addresses remain in the private
  trace… the original temporary-string values are preserved, not judged or
  corrected here." So: no documented defaults to pre-seed — and none
  needed, because the game generated them itself from empty. (If exact
  strings are ever wanted, one v1 run with real HKCU + `reg query` after
  Duel selection captures them legitimately.)
- Fuller runs: 40–50 registry calls, **24 successful writes**, eight
  same-session query readbacks matching the session writes (Runs 04/05/08).
  The mirror does **not** break down the 24 — whether that is the eight
  MultiOptions values written at three points (e.g. Duel submenu → Solo
  Duel setup → Start match) or additional keys/values is **not documented**.
  Only the eight names above are named anywhere in the mirror. Do not
  assume MultiOptions is the only settings key; do assume the game creates
  whatever it needs, since every run started from an empty store and
  succeeded.
- **Missing behavior: creates, never exits.** Missing opens return 2 and
  the game proceeds; settings are (re)created on Duel selection. Each
  harness process started empty; "no cross-run dependency demonstrated,
  settings recreated each empty start" (notes-A). Cross-run persistence was
  explicitly *unproven* (RAM store died with the process) — i.e. real HKCU
  persistence is the game's obvious original intent, but nobody in October
  tested "settings survive restart" because the store was RAM-only by
  policy. Cheap v1 test.
- No real mutation API ever executed in October; `MultiOptions` verified
  absent in both real registry views afterward. The RAM virtualization was
  project policy ("forbade real registry writes"), **not an engine
  requirement** — notes-A calls it "self-imposed complexity" for v1.

**Campaign (shandalar.exe):** three original "deck-settings" opens answered
from RAM, **zero writes, zero queries** observed across the Oct 15–16 menu
runs and the Nov 19 parent-layout runs ("zero RAM registry writes",
`docs/CAMPAIGN-WIDTH-SELECTION-2026-11-19.md`). Key names not in the mirror.
Campaign settings save/query and anything past FaceMaker are unexercised.

**Deck builder:** DECK.EXE itself imports no direct registry/file mutators;
deckdll.dll carries the eight registry imports
(`docs/DECK-ADMISSION-2026-10-25.md`). The one standalone run stopped at
~1,094 ms on the harness's card-art ceiling; no deck settings writes are
documented.

**FaceMaker:** no registry use documented; real-registry mutation guards
were armed on the child and never fired in the Oct 18 comparison
(`docs/FACEMAKER-CLEAN-COMPARISON-2026-10-18.md`).

**Unknown / unexercised:** `CdTools.dll` imports `RegOpenKeyExA`,
`RegQueryValueExA`, `RegSetValueExA`, `RegFlushKey`, `RegCloseKey`
(`src/loader/campaign_cdtools_routes.hpp`,
`docs/NATIVE-CDTOOLS-CANDIDATE-2026-11-26.md`) — what key it touches is
**not in the mirror**. Mitigating fact: October's real-mutation guards were
at the *API entry points*, not just magic/deckdll IATs ("a bypass through
those entry points still stops before a real write"), and none fired during
full duels — so CdTools made no registry *writes* on the exercised duel
path. Reads by untrapped modules would not have been seen. Tools/World/
Help/Player menus, campaign world, deck save, sealed/tournament were never
systematically exercised (notes-A §5), so "the complete registry surface"
is not knowable from the mirror; the exercised surface is HKCU-only and
self-creating.

### 1.4 Installer-only registry (static `setup.ins` decompile — never executed)

Source: `docs/INSTALLATION.md` (InstallShield 5.00 `Setup/setup.ins`,
66,280 B, isDcc decompile; exact optional/error branches unvalidated),
closeout L7 table, notes-A §1.

| Scope/key | Value | Type/data | V1 verdict |
| --- | --- | --- | --- |
| HKLM `Software\MicroProse\Magic: The Gathering\1.0` | `Path` | String, destination **root** (e.g. `C:\Magic`, not `Program`) | **Not needed.** Directory is derived from `GetModuleFileNameA` (magic helper `0x492603` via `0x422370`, campaign `0x462da3`); "not a demonstrated dependency on the installer Path key." All Oct runs had no Path key. |
| HKCU `Software\MicroProse\Magic: The Gathering` | `Manalink` | String `on` | **Do NOT set.** Magic routine `0x4966cd` reads it; absent key → false. `on` with no existing ManaLink window can `WinExec("manalink.exe RUNFROMSHELL")` at `0x5502dd` → disabled-DirectPlay dependency. |
| HKCU same game key | `Name`, `Email` | Strings entered in setup, optional | Skip. "Do not invent or collect unnecessarily." No runtime read documented. |
| HKLM game key | `LastInstallResult` | Numeric 0/1, installer bookkeeping, branch timing unvalidated | Skip. No runtime read documented. (Mirror doesn't pin whether this is the `\1.0` key or the unversioned one.) |
| HKLM `…\Magic: The Gathering` | `SerialNumber` | 12-byte REG_BINARY via Deep.wav helper | Replaced in memory (§1.2). Never write. |
| — | InstallShield uninstall metadata, `UninstDP.isu`, uninstall/website shortcuts | Schema not reconstructed | Skip; bookkeeping, not runtime. |

Also offered by the script and **not** to reproduce: old DirectX setup,
DirectPlay 5.0a, TEN, electronic registration. No permanent font
registration call found; the game imports runtime font-resource functions,
so fonts do not need global installation.

### 1.5 INI settings (not registry, but settings)

Both magic and shandalar import `GetPrivateProfileIntA/StringA`; the only
direct calls in each code section are one group (magic `0x494923/0x49495f/
0x4949cc`, campaign `0x4650b6/0x4650f2/0x46515f`): `Fonts` section, size
default **20**, bold default **0**, face default **`MS Sans Serif`**
(`docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md`). The mirror does **not** name
the INI file or the exact key names, and the routine is not on the
pre-settings startup path. Defaults exist for every read, so a missing INI
is fine — October runs had no reconstructed INI. (The catalog's only `.ini`
is `tengame.ini`, 116 B — TEN networking, irrelevant.) If v1 wants a font
tweak knob later, this is where it lives; find the filename by trace, don't
guess it.

---

## 2. Minimum setup the launcher must do

### 2.1 Admin rights: none, anywhere

- The init replacements (§0.1) remove the only HKLM reads that gate launch.
  They are process-local memory writes in a child the launcher created —
  no elevation, no registry, no system state. October runs were explicitly
  non-elevated throughout.
- Nothing else in the proven recipe needs admin: CreateFileMapping
  protection fix (in-memory), card-art buffer redirection (in-memory),
  HKCU settings (per-user), writable game folder (per-user location),
  display mode change (the game does it itself, unprivileged; flags 0, not
  `CDS_UPDATEREGISTRY` — `docs/DISPLAY-MODE-2026-10-08.md`).
- The earlier setup even *refused* elevated/UIAccess tokens
  (`src/setup/prepare_location.hpp`); notes-C recommends dropping that
  refusal as ceremony, but the underlying fact stands: ordinary account
  is sufficient and correct.

### 2.2 The actual minimum

1. **Files**: the 1,365-file `Program` tree (§3) in a short, ASCII,
   user-writable path, **plus an empty `Program\SaveGame` directory**
   (cabinet describes it; file-only assembly didn't create it; every
   successful copy created it explicitly). ~602 MB; the earlier guide said
   allow 650 MB.
2. **Registry pre-seeding: none.** Do not write Path, Manalink, Name/Email,
   LastInstallResult, SerialNumber, or OS identity. Let the game create
   HKCU `Software\MicroProse\Magic: The Gathering\…` itself.
3. **In-memory fixes at launch** (the October recipe, notes-A §3): identity
   3 B + flags reader 13 B per relevant module (magic / shandalar /
   deckdll — note deckdll loads into magic and campaign too, and "load
   events may include multiple deck-library image bases; each is separately
   checked"), L6 mapping protection, card-art scratch, coherent DPI (§4.3).
4. **Working directory = `Program`** (§3.5), correct arguments (§4).
5. **Shortcut** pointing at the launcher (original: `Program\Magic.exe`,
   CWD `Program`; v1 shortcut targets our loader instead — a normal `.lnk`,
   ~40 lines of COM per notes-C, not the earlier unwired `shortcut.hpp`
   apparatus).

### 2.3 HKCU-only feasibility — yes, with three honest caveats

Proven: empty-store start → game creates HKCU settings → full duel,
save/load, restart load, campaign menu, deck palette, all with real HKLM
game/OS values absent and mutation guards never firing.

Caveats, all "unexercised," none "known-broken":
- **Paths never run** (campaign world/save, deck edit/save, Tools/World/
  Help/Player, sealed, CdTools' registry imports, §1.3) could read or try
  to write keys not in the mirror. If some late path tries an HKLM *write*,
  unprivileged it will simply fail with access denied — original Win9x code
  generally didn't check, but that is *(general expectation, not measured)*.
  Mitigation is cheap: first v1 test runs under ProcMon (or a logging
  registry hook) and we learn the real surface in one session.
- **Cross-run HKCU persistence untested** (RAM store). Expect it to just
  work; verify settings survive restart and that pre-existing keys don't
  change startup (e.g. the five initially-missing opens now succeeding).
- **Shared HKCU key**: real HKCU means one settings set per Windows user,
  shared if another copy/pressing is ever run. Fine for the end-user build;
  private-file redirection (the earlier `src/settings/` broker — generic
  typed snapshot over `tools/audit_memory_registry.cpp`, no game keys
  hardcoded) is an optional portability feature, not a v1 need. Notes-A/C
  both say discard it as a requirement.

---

## 3. Install layout

Sources: `docs/INSTALLATION.md`, `docs/BASELINE.md`,
`src/setup/owner_build.hpp` (generated catalog: 1,365 entries, path + size
+ SHA-256, 601,729,673 B total), `src/setup/disc_source.hpp`,
`docs/OWNER-PREPARATION-*.md`, notes-A §1, notes-C §1.

### 3.1 Shape

- Original default: destination root `C:\Magic`, application under
  `<root>\Program`. Main shortcut `<root>\Program\Magic.exe`, CWD
  `<root>\Program`; ManaLink shortcut `Manalink.exe RUNFROMSHELL`, same CWD.
  The script removed older separate duel/campaign/deck/tutorial shortcuts.
- The proven test copy kept exactly this shape:
  `C:\Games\Magic-DOTP-v3.0-InstallAudit-20261007\Program` (baseline
  `C:\Games\Magic-DOTP-v3.0-Clean` was flattened and read-for-hashes only).
  Flattened EXE-parent is equivalent for relative assets, but there is no
  reason to deviate: ship `<root>\Program` + `Program\SaveGame`.
- Counts, carefully (notes-A): cabinet = 1,240 valid payload files (11
  invalid descriptors excluded); runnable assembly 1,364 files /
  596,635,645 B (cabinet + loose CD, cabinet precedence for one differing
  duplicate sound file); **install copy = 1,365 files / 601,729,673 B**
  (adds `Exp1Art\WinSealedTournament.avi`, 5,094,028 B, from CD
  `Autoplay\`). The other "1,365" (baseline + 123-byte FaceMaker assertion
  log) is a different set — do not conflate. `owner_build.hpp` catalogs the
  install copy.

### 3.2 Folder structure (from the catalog, relative to `Program\`)

201 files in the Program root, plus: `CardArt` (35), `DBArt` (47), `DECKS`
(55), `DuelArt` (91), `DuelSounds` (72), `Exp1Art` (24) + `Exp1Art\Rogues`
(66), `FaceArt` (20), `FaceMaker` (5), `FACES` (57), `ManaLink\Default`
(20) + `\Badges` (9), `ManaLink\Sounds` (9), `playdeck` (77), `PlayFace`
(12), `ScreenNames` (2), `ShellArt` (23), `Sound` (91), `SPR` / `SPR800` /
`SPR1024` (103 each — the three resolution sprite sets), `Statwin` (108),
`Tutorial` (32, 267.7 MB — nearly half the install, and the Tutorial is
broken anyway, §3.7), and empty `SaveGame`. Loose-CD (non-cabinet) files
are exactly `Sound\`, `Statwin\`, `Tutorial\` plus the Autoplay movie
remapped to `Exp1Art\` (`src/setup/disc_source.hpp`: 133 loose + cabinet).

### 3.3 Key files (size / SHA-256, from `src/setup/owner_build.hpp`)

Note: there is no `DrawCard.dll` — it is **`drawcardlib.dll`**.

| File | Bytes | SHA-256 |
| --- | ---: | --- |
| `magic.exe` | 1,700,864 | `db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a` |
| `shandalar.exe` | 1,852,416 | `bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37` |
| `DECK.EXE` (thin launcher, imports DeckBuilderMain) | 16,429 | `4c33775a7f6c091616bdb8ddf7a0bebfb972c0a9bfc2faddd8f2c9c82ec804b0` |
| `deckdll.dll` | 355,840 | `3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2` |
| `drawcardlib.dll` | 178,176 | `c87d7ac3b8bf46a36a030ce33a0bea09e67205919a432b985479c73b9181dff3` |
| `cardartlib.dll` | 139,264 | `fada9019ac4879ff606352194c3926e24f79d67dbf7e705c74b0e95fbfbd611a` |
| `FaceMaker.exe` (root — the one campaign spawns) | 76,288 | `b4f3d19614dcd825da846d097baa3cd9badc0c9852492bc27a8ba62c1741a493` |
| `FaceMaker\FaceMaker.exe` (different EXE, see §3.7) | 89,088 | `c8d15f006bb9bffe4dedf543dcc7fefe82f2eb651e1a1c165186a5c133bc3841` |
| `CdTools.dll` | 75,264 | `883602c7d6405fda468cd0eb46313c36b13f9d8bdd5d555e86ca1e479ebf91bc` |
| `MAGSND.DLL` | 25,088 | `213b7dc2e1d0eed131d38485cba8004c1d7760f8ff0a94486b86bba5f3aeba9e` |
| `MAGVID.DLL` | 45,056 | `b686bd43bb7f9ba040fc7416d8d74e59e27c3b5b1bbccd76bfc16c5505bcf90a` |
| `STATWIN.DLL` | 55,808 | `c1ca59496afa786f22fcd97b94052b937910a613f9321399b4ef4dd5dec76940` |
| `gcconn.dll` | 188,416 | `da1ba49826424c6139b7830754a2a59905cbcd9fd3fc116155d7b53f1608ee6f` |
| `Manalink.exe` / `ManalinkInterface.dll` | 304,640 / 46,080 | `7dbc75c9…bb531c` / `117a42fe…c5774` |
| `MSVCRT.DLL` / `MSVCRTD.DLL` (ship in Program) | 266,240 / 393,728 | `3a4cb463…9d62` / `24013cf2…de` |
| `MPStime.vxd` (Win9x VxD — dead weight on NT) | 4,358 | `7f925df9…9797` |
| `CARDS.DAT` | 340,009 | `19934360d2de798d91f0bb3b3fd5c37dffcd6c232f770c2b971b3acdee6f5e14` |
| `UIStrings.txt` (the 128-byte-path file) | 21,899 | `1f7bd6ca947668476fdb79566f07ffc6123d044fb533f61262211d1f8c429088` |
| `duelpalall.tr` / `duelpal.tr` | 8,090 / 7,134 | `c9dd3819…f014` / `a78db4b5…0d5a3` |
| `DuelSounds\Deep.wav` (disguised registration DLL) | 23,552 | `b5b54fec72358b096114d9a97b7d0be9526c1b0ea968469c045c6f52970d0a3f` |
| `ScreenNames\player.scn` (writable profile, §3.5) | 1,860 as shipped | `c00a60d23d8bc60c2fe385442b08240423a6e9f00d66a6439794bff2ac480766` |
| `Tutorial\TUTORIAL.EXE` / `Tutorial\FILEIO.DLL` | 1,458,555 / 12,832 | `d8fdb9e5…5c97` / `0b2aba6d…16b` |

Disc-side identities: `Setup\data1.cab` 107,486,295 B, SHA-256
`61cad1933abf763c5bf01422e530b18c896e2819383ff15ddcb2cd080ec115c6`
(`src/setup/disc_source.hpp`); `Setup\setup.ins` 66,280 B,
`e3f186b9…8e29`; data track 726,730,368 B, `4d9cdca2…0df9b`
(`docs/BASELINE.md`). Community-patch caution: rlerrr/shandalar-patch
targets ManaLink 1.3; this disc matches only 6/14 of its MD5/size
requirements (DECK.EXE, root FaceMaker, gcconn, MAGSND, MAGVID, STATWIN
match; magic/shandalar/deckdll/both card-art libs/CdTools/Manalink/
ManalinkInterface differ) — offsets not transferable (closeout,
`docs/AUDIT-2026-10-07.md`).

### 3.4 Path length / ASCII limits

- **Hard engine limit: full path to `Program\UIStrings.txt` must be < 128
  bytes.** DeckDLL has a 128-byte text-path buffer; the earlier host enforces
  `(directory/"UIStrings.txt").string().size() < 128` with "Private runtime
  path exceeds original DeckDLL's 128-byte text-path buffer"
  (`src/loader/campaign_bootstrap_host.cpp:208`), diagnostic runs kept it at
  100 bytes, and a Nov 28 startup acceptance actually **failed on "the
  separate DeckDLL text-path overflow"**
  (`docs/NATIVE-CDTOOLS-CANDIDATE-2026-11-26.md` header) — so this bit in
  practice, not just in theory. Notes-B: "long install paths corrupt it."
  October's test path was 68 chars to UIStrings.txt; `C:\Magic\Program\…`
  is 30. Budget: `Program` dir ≤ ~113 chars, and stay far under it —
  other original buffers are uninventoried.
- **Setup-side limit (earlier setup, not engine):** every output path `< MAX_PATH`
  (`src/setup/owner_copy.hpp` `checkOutputLayout`), surfaced to users as
  "destination path must fit within 206 UTF-16 code units"
  (`docs/OWNER-PREPARATION-*.md`). That 206 is *looser* than the engine's
  128-byte UIStrings constraint — notes-C flags exactly this gap:
  `%LOCALAPPDATA%\Shandalar Owner Files\Program\…` plus a long/Unicode
  username can break the engine while passing setup. V1 must enforce the
  engine limit, not the 206.
- **ASCII:** the game is ANSI (`*A` APIs, `GetModuleFileNameA`, `_chdir`,
  `fopen`) throughout every trace; the earlier code refuses non-ASCII paths
  (`src/files/path_route.hpp`: "Non-ASCII ANSI encoding is not admitted")
  and docs admit non-English paths are unqualified (notes-C). No October
  run tested a non-ASCII or even a space-containing install path — the
  proven path had neither spaces nor non-ASCII. Spaces are *probably* fine
  for the game itself (it derives its dir from the module path), but the
  FaceMaker spawn passes the path as `_spawnl` argv and ManaLink via
  `WinExec` string; untested. **Recommendation: enforce short ASCII, no
  spaces, and don't fight it.**

### 3.5 Writable needs / working directory

- **The install tree must be user-writable.** Observed original writes:
  `Program\SaveGame\AUTOSAVE.E1M` (129,372 B, naturally created/updated),
  manual saves `SaveGame\<name>.E1M` (129,372 B fixture; save + same-process
  load + restart load proven), `Program\ScreenNames\player.scn` rewritten
  in place (1,860 → 1,864 B, loss tally word increments 2→3→4→5 across
  runs; pattern `ScreenNames/%s.scn`), and `assertFile.txt` appended on
  assertion paths (FaceMaker). Deck saves (`DECKS\`? `playdeck\`?) and
  campaign saves were never exercised — assume more of the tree is written.
  Sources: `docs/AUDIT-CYCLE-2026-10-15.md`, `docs/V2-PHASE2-AUDIT-2026-10-15.md`,
  `docs/AUDIT-CARDART-WRITER-2026-10-10.md`, notes-A §3/§6. Consequence: no
  `Program Files`, no read-only tree, and **verification must be
  save-tolerant** — the earlier strict clean-tree preflight rejects a
  nonempty SaveGame, a documented footgun
  (`docs/PLAYER-SETUP-PRESERVATION-REVIEW-2026-11-27.md`, notes-C).
  `player.scn` will legitimately differ from catalog hash after first play.
- **Working directory = `Program`.** Original shortcut CWD; all October
  traces used the Program dir as CWD (`docs/LIVE-TRACING-2026-10-07.md`).
  The games also self-correct: magic derives exe dir via
  `GetModuleFileNameA` and changes CWD; deckdll `_chdir`s to the exact
  Program dir once init succeeds (proven Oct 25). Still launch with
  CWD=`Program` — relative opens exist (e.g. child FaceMaker's
  `bg/facebk0New.pcx`, `assertFile.txt`) and there's no upside to testing
  which ones depend on it.
- Exit code: magic's **normal close returns 1** (wrapper 0) — launcher must
  not treat 1 as a crash (notes-A §6). Campaign single-instance handoffs
  return 0 (§4.2).

### 3.6 CD check behavior

- **The game**: no CD check observed, ever. L1 was explicitly "missing
  obsolete OS registry value, NOT install Path, palette, timing, or CD
  check" (notes-A). Every October/November original run executed from the
  extracted `C:\Games\…\Program` copy; no doc in the mirror mentions a disc
  needing to be in a drive for those runs, an insert-disc prompt, or a
  volume-label/serial check. The one CD-adjacent original code found:
  shandalar's **sound-file search fallback** — `GetDriveTypeA` (IAT
  `0x55b8ac`) "to identify a CD drive **if its local sound-file probe
  fails**," found statically, never exercised live
  (`docs/NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md`,
  `src/loader/campaign_entry_routes.hpp`). I.e. with `Sound\` copied local
  (our layout), the fallback shouldn't trigger; it's an asset fallback, not
  copy protection. `CdTools.dll` (AutoPlay message registration, disc/file
  ops among its closed routes) is unexercised beyond initializer return —
  its name is not evidence of a check. Honest bound: campaign world /
  movies / sealed were never reached, so a late disc prompt on some
  unexercised path can't be 100% excluded from the mirror; nothing points
  to one, and the full local copy includes the movies/sounds a check would
  be looking for.
- **The earlier product** (do not inherit by accident): `src/setup/play_disc.hpp`
  demanded the physical CD **on every launch** — scans `DRIVE_CDROM` drives,
  exact size+SHA-256 of `AUTORUN.INF` (90 B) and `Setup\setup.ins`
  (66,280 B), Retry/Cancel dialog, no image route in the player (notes-C
  §1.2). That was a policy choice layered on top, with exact-pressing-only
  markers. Notes-C lists "CD-in-drive every launch, or copy-once-and-play"
  as a decision to re-make consciously. For the end-user build,
  copy-once-and-play is obviously the sane default; ownership is
  established at setup by reading the user's disc.

### 3.7 Known-broken / out-of-scope components (layout-relevant)

- `Tutorial\TUTORIAL.EXE` (Director 5.0): `#FileIO` handler undefined;
  `FILEIO.DLL` is 16-bit NE. Binding failure untraced. 267.7 MB of the copy
  is Tutorial — v1 could skip copying it, but then the tree differs from
  catalog; decide consciously (simplest: copy everything, ~602 MB is
  nothing).
- `Manalink.exe`: imports `DPLAYX.dll` ordinal 1; DirectPlay disabled on
  modern Windows; later `0xc0000022` unattributed. Out of scope; just don't
  set `Manalink=on` (§1.4).
- `FaceMaker\FaceMaker.exe` (child-folder EXE): standalone asserts
  `bg/facebk0New.pcx` missing (asset lives under `FaceArt`); intended
  invocation unproven, likely not the normal path — campaign spawns the
  **root** `FaceMaker.exe /S`. Don't "fix" the bg tree on spec.
- Stock installer: 16-bit launcher, incompatible with x64, never ran. There
  is no "just run setup" fallback; extraction is the install.

---

## 4. Arguments and DPI

### 4.1 `/1` (shandalar.exe) — the important one

Sources: `docs/CAMPAIGN-WIDTH-SELECTION-2026-11-19.md`,
`docs/CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md`, notes-A §4.5.

- Shandalar's WinMain reads its command tail. Given exactly `/1`, it follows
  its own `1` branch: **initializes the 1024×768 canvas directly and skips
  the second HORZRES query** (the one that returns DPI-virtualized 819 and
  drops the exact-case selector {640, 800, 1024} into the 640×480 default).
  First HORZRES and the original 1024×768 `ChangeDisplaySettingsA` still
  happen — `/1` fixes geometry selection, it does not suppress the mode
  change.
- Effect, measured: canvas globals 1024×768 (vs 640×480), named section
  rpbips2 = 1024×769 = 787,456 B ≥ the child's 786,432 B bitmap (vs
  640×481 = 307,840), character record at byte 204,800 / row 200 on both
  sides. Nov 20: with `/1`, the (DPI-manifest) FaceMaker child opened both
  named bitmaps and **both original CreateDIBSection calls succeeded** —
  the exact call that had been failing with NULL/error 87.
- Bonus: "`/1` argument skips the original `/MTGshell` post-exit shell
  branch" (`docs/NATIVE-CAMPAIGN-WINDOW-INTEGRATION-2026-11-29.md`) — i.e.
  campaign launched with `/1` won't try to hand back to the Magic shell on
  exit. Relevant if v1 launches shandalar directly rather than through
  magic.exe's World menu; relevant in the other direction if we *want*
  shell return.
- Unknowns: whether other digits exist (`/0`, `/2`, 800×600 branch?) — the
  mirror documents only the `1` branch and the {640,800,1024} selector.
  Do not invent `/8` etc.; if an 800×600 mode is wanted, read the WinMain
  command-tail branch in the binary first. Also untested: `/1` on magic.exe
  (no doc suggests magic parses it; magic's first command-line use is the
  `/MTGshell` prefix check).

### 4.2 Other switches (all that the mirror documents)

Source: `docs/RETAIL-STARTUP-OPTIONS-2026-11-23.md` unless noted.

| Switch | Who | Meaning |
| --- | --- | --- |
| `/MTGshell` | shandalar.exe, magic.exe | Shell-handoff marker. Shandalar, before the settings gate: if a `ShandalarMainClass` window exists → restore/foreground it, exit 0 (single instance). Else if only a `Magic Shell` window exists and first 9 chars of command line match `/MTGshell` (case-insensitive **prefix**, no end match) → start normally. Else if shell exists without the prefix → post a fixed window message to the shell, exit 0 (recipient response unobserved). Neither window → start normally without comparing the command line. Comparison at `0x4ca12b`, settings call `0x4ca156`. Magic: first command-line use at `0x5501d1`, *after* the gate, can compare `/MTGshell` prefix if an existing shell was found. **V1 implication:** launching shandalar standalone (no shell window) needs no switch for this; launching it while magic's shell is open without `/MTGshell` will make it message the shell and exit 0 instead of starting. Note `/1` vs `/MTGshell` interaction when a shell window exists is undocumented — test if v1 ever runs both. |
| `/S` | root FaceMaker.exe | Passed by campaign itself: `_spawnl(0 /*_P_WAIT*/, <Program>\Facemaker.exe, path, "/S", NULL)`, caller RVA `0x9F0BE`, synchronous wait (`docs/CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md`). **Meaning explicitly not inferred** in any doc. V1 doesn't need to know: the game passes it; just make sure the child spawn works and inherits our fixes/DPI. |
| `RUNFROMSHELL` | Manalink.exe | Original ManaLink shortcut argument, and what magic's `WinExec` uses when `Manalink=on` (§1.4). Out of scope. |
| — | DECK.EXE | No switches documented. Thin launcher into `DeckBuilderMain`. |
| — | fresh-start bypass | Explicitly negative result: "No documented fresh-start option in the reviewed retail materials or these application paths has demonstrated automatic restoration activation"; on a fresh start both EXEs enter the settings/identity routine **regardless of command line**. There is no magic switch that skips L1. |

### 4.3 DPI behavior per EXE (test PC: dual 3840×2160, 175%/168 DPI)

Sources: closeout L3/L4, `docs/PHASE1-FACEMAKER-DPI.md`,
`docs/CAMPAIGN-WIDTH-SELECTION-2026-11-19.md`, notes-A §2–4/§6.

- **magic.exe**: no display-mode change observed in any menu/duel run;
  windowed GDI (800×600 shell art, auxiliary Hand Card / Full-size card
  windows), visibly correct palette/art, mouse/keyboard fine at native
  desktop. Process awareness value not explicitly recorded in the mirror
  (no manifest in a 1998 binary, so unaware by default —
  *(inference, not measured)*); in practice DPI virtualization just scales
  its windows and October play worked. One caution from notes-A: the
  card-art scratch overflow (324×282 request) may itself be a
  larger-modern-window artifact — "at original 800x600-era sizes it may
  never have overflowed" (docs refuse to infer). Window size/DPI choices
  and card-art buffer sizing interact; size the buffer per-call generously.
- **shandalar.exe**: **DPI-unaware, measured.** First HORZRES 2194
  (=⌊3840×96/168⌋) → `ChangeDisplaySettingsA` 1024×768 on primary
  (secondary shifts) → second HORZRES **819** (=⌊1024×96/120⌋) →
  exact-case selector {640,800,1024} misses → **640×480 default canvas**
  (not a crash — campaign has a default branch, unlike FaceMaker). Menu
  still responsive. `/1` skips the second query → 1024×768 (§4.1). Nov 20
  unaware window: 1024×768 logical / 1280×960 physical, clipped, **1.25×
  input offset** — real presentation/input-alignment problem if mode and
  DPI are incoherent. Also: dismissible Low Memory/Swap File warning seen
  once (32-bit `GetDiskFreeSpaceA` overflow path; execution continues).
- **FaceMaker.exe (root)**: **DPI-unaware (awareness 0), measured, and it
  crashes**: 2194 → own mode switch to 1024×768 (if width >1024; DEVMODEA
  156, fields `0x180000`, flags 0) → 819 → selector {640,800,1024} matches
  nothing → canvas **0×0** (no default) → scaler `idiv` by zero at
  `0x408fcd`, `0xc0000094`. Mode persists on crash (normal-exit
  `ChangeDisplaySettingsA(NULL,0)` callback doesn't run). Proven bounded
  fix: **embedded per-monitor DPI manifest** → awareness 2, 3840 → switch
  → query 1024 → canvas 1024×768, division succeeds. System-aware failed
  (1434, still unsupported); external sidecar manifest ignored on that
  host. But that manifest test copy is a *modified EXE* and, by making only
  the child per-monitor-aware, **created** the parent/child section-size
  mismatch that ate weeks. V1 must do DPI coherently for the whole family
  at runtime (e.g. per-monitor awareness set before entry for campaign +
  child, and/or `/1` + aware child), not manifest one child. Untouched
  retail child in a normal launcher remains unqualified
  (`docs/CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md`). Note: at physical 4K,
  feeding 3840 directly to the exact-case selector is still unsupported —
  awareness alone only works *because* the program first switches the mode
  to 1024×768 and re-queries. If v1 suppresses the mode change
  (windowed containment), the selector inputs must be thought through
  again.
- **DECK.EXE/deckdll**: DPI behavior undocumented; the one run died (by
  harness policy) at ~1 s before any UI. Palette chain proven fine.
  Assume unaware, test.
- General: 8-bit indexed DIBs + 256-color logical palette work fine on
  Win11's 32-bit desktop; no DirectDraw wrapper, 256-color desktop, compat
  Layers, or shims were used or justified in any successful run. Desktop
  mode is not restored on abnormal exit — launcher should capture/restore
  display config around campaign/FaceMaker (the earlier guard concept is
  salvageable) or contain the mode change.

---

## 5. End-user build setup implications

Sources: notes-C §1/§5, `src/setup/` (disc_source, disc_spans,
disc_inflate, owner_build, owner_copy, image_source/extents,
installed_owner, guided_setup, prepare_owner.cpp, play_disc),
`docs/OWNER-PREPARATION-*.md`, `docs/PRIVATE-MANUAL-LAUNCHER-2026-11-25.md`.

### 5.1 Disc extraction — the hard part is already done and proven

- Stock installer can't run (16-bit). The salvageable core (notes-C:
  "the most genuinely finished, real-hardware-proven part of the project"):
  - `src/setup/owner_build.hpp` — catalog of all 1,365 files (path/size/
    SHA-256), reproducible via `tools/build_owner_catalog.py`. "The crown
    jewel."
  - `src/setup/disc_spans.hpp` — per-file `{offset, packedBytes}` into
    `Setup\data1.cab` (InstallShield cabinet, **not** a Microsoft CAB —
    sync-flushed deflate streams); `packedBytes==0` = loose CD file.
    `image_extents.hpp` adds sector offsets for BIN/ISO.
  - `src/setup/disc_inflate.hpp` — 158-line hand-written RFC 1951 inflate,
    dependency-free, proven.
  - `disc_source.hpp` — pins `Setup\data1.cab` (107,486,295 B, exact
    SHA-256) + 133 loose files (`Sound\`/`Statwin\`/`Tutorial\` +
    `Autoplay\WinSealedTournament.avi` → `Exp1Art\`), inflates spans.
  - Cabinet extraction cross-checked: verified image vs physical CD, all
    1,240 payload files byte-identical (`docs/BASELINE.md`).
  - Real-hardware proof: full physical-disc preparation on the test PC
    (Win11 26200, USB CD at F:, ordinary account), 1,365 files /
    601,729,673 B, baseline hashes matched before/after — but **26 min
    48 s** because of triple source verification + per-file
    `FlushFileBuffers` + same-object rechecks. "A normal installer does
    this in ~3–5 min with one post-hash pass" (notes-C). For the end user: copy
    once, hash once, progress + cancel.
- Inputs the earlier console tool (`PrepareOwnerFiles.exe`, `guided_setup.hpp`
  + `prepare_owner.cpp`) already handles: verified BIN/ISO, original CD
  drive or copied CD contents, complete clean game folder, verify prepared
  copy, verify existing install in place (save/deck-tolerant,
  `installed_owner.hpp`; accepts root or `Program\` child). Drag-drop image
  onto the EXE. This is the actually-useful end-user/dev prep tool; the GUI
  launcher re-implemented a subset.
- **Exact-pressing gate is the big product risk**: cabinet hash, disc
  markers, and all 1,365 hashes pin Duels v3.0 `0-506-47-101` only. For
  A single known user may be fine *if their disc is this pressing* — the
  baseline disc presumably is, but **verify which disc the
  end-user build will read** before assuming. If there's any chance of another
  pressing/region/ManaLink-1.3-updated install, notes-C's recommendation
  applies: accept-and-warn if the key EXE/DLL hashes match a known build,
  else fail with a useful message + log — our in-memory fix RVAs are
  exact-build anyway, so EXE/DLL hash admission is the gate that actually
  matters; a differing `.pic` shouldn't block the user.
- Scrap/park from setup (notes-C): triple verification, token/elevation
  refusal, 16+-folder known-folder blocklist, **hardcoded `C:\Games`
  refusal** (a test-PC path leaking into product code — and `C:\Games\…` is
  exactly where a sane short path wants to go!), receipts as authority,
  session-long pins on 1,365 files, ADS/hardlink paranoia, strict
  clean-tree contract, `shortcut.hpp` apparatus, every-launch CD check.

### 5.2 Short path recommendation

Constraints stacked: `Program\UIStrings.txt` full path < 128 bytes (engine,
§3.4), ASCII, no spaces (untested otherwise), user-writable (saves/profile
in-tree, §3.5), not `Program Files`, ordinary account, and headroom for
uninventoried original buffers.

- **Recommended default: `C:\Magic\`** — the original installer's own
  default, 30 chars to UIStrings.txt, maximal buffer headroom, and
  period-correct. Caveat: creating a folder at `C:\` root is allowed for
  standard users on default Win11 ACLs *(general Windows)*, but if the target PC
  policy differs, fall back rather than elevate.
- Equally good: `C:\Games\Shandalar\` (40 chars to UIStrings.txt) if a games
  folder convention is preferred — just delete the earlier hardcoded `C:\Games`
  refusal first.
- **Avoid `%LOCALAPPDATA%\Shandalar Owner Files`** (the earlier default):
  spaces, long, username-dependent, can breach the 128-byte engine limit
  while passing setup's 206 check, and buried where the user will never find their
  saves. If a per-user path is ever required, `%LOCALAPPDATA%\Shandalar`
  with an explicit <128-byte UIStrings check and ASCII validation, and
  refuse-with-explanation if the username breaks it.
- Setup should validate, before copying: ASCII-only, no spaces (or at least
  warn), `len(<root>\Program\UIStrings.txt) < 128` with margin (suggest
  enforcing ≤100 to match the diagnostic-proven envelope), writable,
  ≥650 MB free. One clear sentence to the user if rejected, with the
  suggested default pre-filled.

### 5.3 The rest of the end-user experience

- One setup path: disc **or** image **or** existing folder → copy once →
  hash once → empty `SaveGame` → real desktop shortcut → done. No registry
  writes, no fonts, no DirectPlay, no CD needed after setup (§3.6), no
  admin prompt ever.
- First launch creates HKCU settings by itself; nothing for the user to
  configure. Settings/saves live in HKCU + the game folder — backup =
  copy the folder (plus optionally export the one HKCU key).
- Uninstall = delete folder + shortcut (+ optionally the HKCU
  `Software\MicroProse` key). Say so in the readme; no uninstaller needed.
- Unsigned-EXE reality (notes-C §4): suspended-process creation +
  in-memory patching is textbook AV-heuristic territory, and a Nov 26
  authored-only fixture ZIP was already flagged by Google Drive. For a
  hand-delivered end-user build this is manageable (install it in person / walk
  through SmartScreen once), but don't be surprised by Defender, and keep
  the technique as boring as possible.
- Display safety is a user-facing feature, not a nicety: campaign/FaceMaker
  change the desktop to 1024×768 and a crash leaves it there (§4.3). The
  launcher capturing and restoring the pre-launch display config on *any*
  exit is probably the single most important "it just works" behavior after
  the game starting at all.

---

## 6. Explicit unknowns (not in the mirror — test, don't assume)

1. Raw `REG_SZ` values of the eight MultiOptions settings; names of the five
   initially-missing settings keys (magic) and three deck-settings opens
   (campaign); breakdown of the 24 writes in full runs.
2. CdTools.dll's registry key(s); any registry use on unexercised paths
   (campaign world/save, deck save, Tools/World/Help/Player, sealed).
3. Cross-run HKCU persistence behavior (expected fine, never tested).
4. Expansion/card-set inventory under the `0x402800` reader replacement.
5. INI filename and `Fonts` key names (§1.5).
6. Whether command-tail branches other than `/1` exist; `/S` meaning;
   `/1` + existing-shell-window interaction; shell's response to
   shandalar's fixed window message.
7. DECK.EXE DPI/UI behavior; magic.exe measured awareness value.
8. Spaces/non-ASCII in install path; other original path buffers beyond
   UIStrings 128 B.
9. Campaign/deck save locations and formats; late disc prompt on
   unexercised paths (nothing points to one).
10. `LastInstallResult` exact key; InstallShield uninstall schema (both
    irrelevant if we never write them).
