# Bugs / notes found while writing the v1 tests (Dec 11, 2026)

Scope: `src/common.hpp`, `src/patches.hpp`, `src/inject.hpp` pure logic, the
patch tables in `src/fixdll.cpp`, and the shape of the built binaries.
Another agent was reviewing `src/` in parallel (and editing it — a TLS-directory
warning and a `SetLastError` fix landed in `inject.hpp` mid-run), so nothing
here was fixed in `src/`; everything is flagged.

**Headline: no bug found in the logic that matters.** SHA-256, scaling math,
both L6 finders, the card-art size model, the PE parser, the import-payload
layout, and every patch RVA/byte against the research all check out, clean
under ASan+UBSan. What follows is one expectation gap worth deciding on, and
a handful of low-severity edges.

---

## 1. EXPECTATION GAP (not a code bug): `fitAspect()` does not place any window

`mtg::fitAspect()` has exactly one caller: the launcher's diagnostics report
(`src/launcher.cpp`, "1024x768 fits as ..."). Nothing resizes the game to it.

- **Fullscreen** switches to a real 1024×768 mode and asks the driver for
  aspect scaling. The fit table (1440×1080 at 1080p, 1920×1440 at 1440p,
  2880×2160 at 4K) is what a *correctly behaving* driver/monitor scaler
  should produce. If the screen shows a stretched 16:9 picture, the scaler
  ignored the request — the math being right does not help, and the report
  should not promise the table as a v1 deliverable.
- **Windowed** deliberately never resizes (the comment in `fixdll.cpp` is
  right: adding a caption/border or resizing shrinks the client area the
  game draws 1024×768 into and offsets every click). So at 100% display
  scaling windowed is a 1024×768 window centred at (448,156) on 1080p,
  (768,336) on 1440p, **(1408,696) on 4K — genuinely small on a 4K screen**.
  DPI-unaware virtualisation helps only if his display scaling is above
  100% (at 200% it would land near 2048×1536 physical, the 2× integer fit).

Open decision, not the tests' call: is "windowed at 4K/100% is small"
acceptable for v1 (fullscreen is the default and the real answer), or does
v1 need a presentation scaler? The test output now says this in plain words
next to the table so nobody quotes the table as a windowed promise.

## 2. LOW: `Ini::getInt()` parses leading-zero values as octal

`std::strtol(v, &end, 0)` in `common.hpp`: `08` → 0, `010` → 8, and `12abc`
→ 12 with no complaint. Verified by probe. `getInt()` currently has **no
caller in `src/`** (only its definition), so this is latent, not live. If it
ever gets one (a numeric ini knob), use base 10 plus an explicit `0x` check,
and reject trailing junk. The hex case (`0x402800`) is tested and works.

## 3. LOW: trailing INI comments need whitespace before the `;`

`iniParse()` strips ` ;` and `\t;` only. So:

- `mode=windowed;comment` → value `windowed;comment` →
  `normaliseDisplayMode()` falls back to **fullscreen, silently**.
- `mode=windowed # comment` → same, `#` trailing comments are not stripped
  at all by `iniParse()` (the DLL's `mtgfix_cfg()` in `patches.hpp` does
  strip whitespace-introduced `#`, so the two parsers disagree here).
- An unquoted game path containing ` ;` is truncated at it
  (`C:\Magic ; old\Program` → `C:\Magic`). Quoting the value works and is
  tested; the shipped ini does not mention that.

The shipped `mtg-restoration.ini` is safe (tested: defaults parse as
promised, commented knobs stay commented). This only bites a hand-edited ini,
and it bites by silently reverting to fullscreen rather than erroring.
Cheap fix if wanted: strip `;`/`#` comments for known enum/flag keys, or log
a warning when `normaliseDisplayMode()` had to fall back.

## 4. LOW: two INI parsers, slightly different rules

Launcher: `mtg::iniParse()`. DLL: `GetPrivateProfileStringA` + its own
trim/comment/quote cleanup in `mtgfix_cfg()`. In practice the launcher passes
mode and cardart through `MTGFIX_*` environment variables and env wins in the
DLL, so the important values cannot diverge on a normal launch. The DLL-only
knobs (`dpi`, `center`, `drop_topmost`, `backdrop`, `spoof_metrics`) are read
by the DLL parser alone. Worth knowing before debugging a "the ini says X"
report; not worth unifying for v1.

Also: `iniParse()` itself does not strip a UTF-8 BOM (a BOM'd `[display]`
is not recognised). The product path is safe — `readFileText()` strips it —
so this is only a trap for future direct callers.

## 5. LOW / footgun: `Sha256::finish()` is destructive and not idempotent

Calling `finishHex()` twice on the same object returns a different, wrong
digest the second time (padding is applied to already-padded state).
Verified by probe. Every current caller finishes once. A `finished_` flag,
or documenting it, would prevent a future silent wrong hash — which in this
project means a false "wrong game version" refusal.

## 6. NOTES on `inject.hpp`'s parser (all acceptable for trusted game binaries)

- `rvaToOffset()`: `rva < s.VirtualAddress + span` can wrap in `DWORD` for a
  hostile section header, and the headers fallback hardcodes `rva < 0x1000`
  rather than `SizeOfHeaders`. We parse the player's own 1997 executables,
  whose import tables are in a section; neither matters here. Do not reuse
  this parser on untrusted files without widening to 64-bit.
- `parsePe32()` ignores `importDir.Size` and reads descriptors until the zero
  terminator, capped at 128. A table with no terminator inside the file is
  refused ("runs off the end" / "more than 128"), which is tested in spirit
  by the truncation cases.
- Any descriptor with `TimeDateStamp != 0` is refused as bound. Correct for
  the originals and for everything llvm-mingw emits (dummy, launcher and DLL
  all parse), but it does mean a legitimately bound third-party build would
  be refused with that message rather than handled. That is the intended
  fail-closed behaviour; just don't be surprised by it.
- `buildImportPayload()` assumes `payloadAddr >= base` (the caller
  guarantees it, and refuses `>= 0x70000000`). No check inside the builder.

## 7. NOTE: `findL6Sites()` whole-image scan

`i + 6 <= n` means a call in the last five bytes of a buffer is not
reported, while `findL6Site()` at that offset would find it. Arguably
correct — `FF 15 <imm32>` is a six-byte instruction, so anything shorter is
truncated — and the scan is diagnostic only; the product patches the three
catalogued call RVAs. Recorded so nobody "fixes" it blindly.

## 8. NOTE: test brittleness, on purpose

`testPatchTables()` parses `kSpecs[]`, `kIdentity[3]`, `kReader[13]` and
`kEntry[8]` out of `src/fixdll.cpp` as text, and checks a few canary
expressions (`p[0]==0x55&&p[1]==0x8B&&p[2]==0xEC`, the strict
`finder!=(int)(s.l6ImmRva-s.l6CallRva)`, `C7 45 08`) with whitespace removed.
Renaming a table or restructuring a check will fail the tests loudly. That is
the intended trade: update the extractor, don't delete the check. The real
cure is moving the tables into a pure header both the DLL and the tests can
include — worth doing if `fixdll.cpp` gets another refactor pass.

## 9. NOT tested here, by construction

Loader binding of the prepended import, DllMain ordering, relocations being
applied before our patches, DPI awareness results, every IAT hook, window
placement, display mode switching/restoring, and anything about the actual
game binaries (not present on this VM). Wine is not installed here and was
not downloaded: the bootstrap depends on Microsoft loader behaviour (import
RVAs past `SizeOfImage`), so a Wine pass/fail would not settle the question
that matters. `tests/dummy_target.exe` exists for the on-PC harness to launch
through `launchInjected()` first — it prints whether `mtgfix.dll` is loaded,
its base, argv, cwd and the `MTGFIX_*` environment.
