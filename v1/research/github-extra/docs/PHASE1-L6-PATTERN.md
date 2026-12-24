# Step 7 Phase 1 — L6 pattern enumeration and failed bounded re-test

2026-10-09. **Count: three identical static sites. The one authorized original-game re-test aborted inside our harness because its deck-DLL mapping-import reference was transcribed incorrectly. This is our tooling error, not a new game defect. Corrected source compiles and passes an independent static source-to-PE check, but has not been live-tested. Menu-image progression, menu readiness and gameplay remain unproved. Stopped; no second launch.**

## Authority and count before implementation

The user authorized enumeration of identical SEC_COMMIT-only calls in the documented menu-image mapping path, followed by the same proven protection correction and one bounded re-test. Any differently characterized instance must remain untouched and be reported separately. No other repair or gameplay audit is authorized.

The read-only inventory was completed and its count reported before implementing the pattern correction. It detects PE images by file headers throughout the accepted test-copy `Program` tree, including an executable with a `.wav` extension rather than limiting the search to `.exe`/`.dll`. Of **20 PE images**, eight import a mapping API. Their **15 direct imported mapping calls** divide into **three identical L6 sites** and **12 calls already carrying page protection**, which remain untouched. No differently characterized SEC_COMMIT-only candidate was found. Two additional import jump thunks, in `deckdll.dll` and the nested `FaceMaker/FaceMaker.exe`, have empty direct-call cross-reference results and are not counted as extra calls.

| Exact original module | Mapping call RVA | Protection immediate RVA | Mapping import slot RVA |
| --- | --- | --- | --- |
| magic.exe | `0x92f39` | `0x92f2f` | `0x541914` |
| deckdll.dll | `0x30b24` | `0x30b1a` | `0x252894` |
| shandalar.exe | `0x636d4` | `0x636ca` | `0x55b93c` |

For every candidate, the independently decoded context is the same: GENERIC_READ file open; unnamed whole-file mapping with SEC_COMMIT alone; read-only FILE_MAP_READ view; bitmap-header path advancing by 14 bytes. The instruction offsets, file SHA, argument pattern and neighboring open/view imports are checked independently. Raw absolute-IAT operand occurrences in executable sections are cross-checked against decoded instruction boundaries rather than accepting byte matches indiscriminately. See `tools/l6_pattern_inventory.py` and `tools/l6_pattern_evidence.py`.

**Coverage limit:** this enumeration covers direct absolute imported calls and the two observed import jump thunks. It does not claim exhaustive coverage of register-indirect calls, dynamically resolved APIs or generated code. No unresolved non-call IAT reference was found in this inventory. No new game-specific variant was identified that would permit a broader repair.

The two live image failures in the [Oct 8 narrow L6 report](PHASE1-L6-MAPPING.md) are two invocations of **one** static duel site, not two separate static sites. The three-site count additionally includes the shared deck DLL and campaign copy of the identical loader.

Exact original SHA-256 identities:

- magic.exe: `db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a`
- deckdll.dll: `3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2`
- shandalar.exe: `bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37`

## Exact correction prepared, not runtime-validated

New opt-in diagnostic mode `l6-pattern-magic` uses `tools/l6_pattern_mapping.cpp`. For each of the three enumerated modules **when it loads in the bounded test process**, it changes only the four-byte protection immediate from `0x08000000` to **`0x08000002` (`SEC_COMMIT | PAGE_READONLY`)**. This extends the same protection value previously proven for one duel background invocation to all invocations of each matching loaded site. It is not a blanket API hook or global byte replacement.

The [CreateFileMapping contract](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-createfilemappinga) requires page protection independently of optional allocation attributes. PAGE_READONLY matches this original read-only file open and subsequent [FILE_MAP_READ view](https://learn.microsoft.com/en-us/windows/win32/api/memoryapi/nf-memoryapi-mapviewoffile). The original API executes normally; its result, branch and instruction pointer are not fabricated. The 12 already protected mapping calls, including other allocation contracts, are excluded.

At a suspended debug image-load event, the implementation requires the physical accepted test-copy module, original SHA, expected immediate opcode/value and exact relocated indirect-call import slot. It temporarily permits a four-byte process-memory code write, restores the original page protection and flushes the instruction cache. An 11-byte surrounding read-back permits only the four-byte immediate difference. The IAT, saved executable, file open/view contract, registry and other game code remain unchanged. Unlike the earlier one-invocation stack experiment, this mode edits a loaded code immediate, not a stack argument; it discloses this scope explicitly.

The already accepted [Phase 1 init replacements](PHASE1-INIT-CONTRACT.md) remain the unchanged prerequisite. The earlier one-background L6 mode is retained separately and is not also applied. The new mode traces repeated duel calls/returns/views, correlates thread and call IDs, checks original test-copy asset hashes and records bitmap headers. It stops at the next initialization diagnostic, original exception, mismatched character or a ten-second bound. Image loading alone is never labelled menu/gameplay success.

No campaign or standalone deck executable was launched. The campaign specification is statically checked, not live-proven. The failed duel attempt below wrote only the main duel site's immediate before refusing the DLL installation; it did **not** apply or exercise all three sites. This diagnostic mode is not persistent normal-launch support, a released shim or an installer/patcher product.

## Before/after evidence and our failed candidate

**Before:** the accepted Oct 8 trace, SHA `5c56e820ba0d577aa092bd38e442a520b1fa59dcd7e6a780d2abdce84cdf9521`, proves that adding PAGE_READONLY for the first original 800x600 background makes its mapping/view succeed. The next original image invokes the same static site with unchanged SEC_COMMIT-only protection and returns NULL. That is the motivating runtime evidence; it is not evidence that the new three-site implementation works.

**After candidate:** exactly one original `magic.exe` was launched, from the marked test copy under the ready watchdog and contained job. The failed candidate's deck-DLL specification erroneously contained mapping-IAT RVA **`0x2528c8`**, whereas the independently parsed original PE import slot is **`0x252894`**. The runtime call-slot check therefore correctly refused the candidate before writing the deck site's protection immediate.

| Failed attempt checkpoint | Observed result |
| --- | --- |
| Original main image load | Expected original duel SHA, base `0x400000` |
| Existing main-image init replacements | Two accepted records, no registry or saved-binary writes |
| Main duel pattern installation | One four-byte immediate write at `0x492f2f`; read-back `0x08000002`; surrounding bytes unchanged; original executable/read page protection restored |
| Shared deck DLL load | Original test-copy module, actual relocated base 17367040; existing two init replacement records |
| Deck pattern installation | Refused by call/IAT-slot check because **our literal reference was wrong**; no deck pattern write recorded |
| Harness termination | Diagnostic `L6 differs from enumerated character; stop without correcting it`; child exit 1; trace ends during loader handling, about 109 ms |
| Startup return / mapping calls / views | None observed; no `trace_finish`, no original game exception |
| Guard recovery | Contained tree drained to zero processes, recovery status 0, both monitors verified against capture |

The wording of that generic harness diagnostic is not a finding of a different game pattern. The actual DLL's static character still matches L6; the discrepant value is in **our** candidate. The debugger catch/guard ended the process; it did not naturally finish startup. The raw trace is retained under its original filename `duel-l6-after.jsonl`; the name does not imply success.

The normal runtime-success validator rejected this trace because `trace_finish` is absent. That negative result is not suppressed or converted to a pass. A separate `--aborted` ledger records **`FAILED_IN_HARNESS_NOT_GAME_SUCCESS`**, one partial loaded-image correction, zero observed mapping calls, no menu/gameplay proof and no identified next game blocker. Preservation passing independently does not make runtime validation pass.

After stopping, the source literal was corrected to `0x252894`. A new independent check parses each original PE's actual mapping import slot and compares all three C++ specifications' SHA, call RVA, immediate RVA and IAT RVA. Its regression test deliberately substitutes the erroneous `0x2528c8` and requires rejection. The corrected source was compiled into a **separate** private build directory, preserving the failed candidate. **It has not been launched against the game.** No retry was performed under this run's stop rule.

Minor preparation errors were also corrected without original launches: a relative validator path resolved from the wrong directory, a synthetic fixture's trailing-backslash string syntax, and a path typo in a harmless crash-probe command. The material original-game failure is the IAT transcription error above, not these preparation issues.

## Private evidence ledger

Raw traces, original-derived listings, compiled tools and native monitor snapshots remain outside Git under workspace `work/l6-pattern-20261009`. Only our source, synthetic tests and this evidence summary are committed. The failed original-run build is retained in `build`; the corrected, unlaunched build is in `build-corrected`.

| Private record | SHA-256 |
| --- | --- |
| static-inventory.json | `35ceb224526d0981b4de4f472ca6e0be496ce5a9ad81092106d9aacbfa3f08b1` |
| static-validation.json | `0e24cd390ecc7977128ce6b61abe83f41ccfa8a6b824cf7f5ba48c11f1f6029e` |
| implementation-static-validation.json | `99a4098ca4429eafd97f475fe74aa443247e2027b498e1f420297bfb0a4c4dbc` |
| deck-mapping-thunk-xrefs.json / face-child-mapping-thunk-xrefs.json, each empty | `a5338d955b09046ec0b16f3a9625b7955c763aae07dc722e474e6078745f932f` |
| duel-l6-after.jsonl, failed original attempt | `5edbbb82c146feadd4d751194512ca73480f7e4e850f2a14bb8f0c467539120f` |
| duel-l6-guard.jsonl | `0e452cf1e3180989e31fa7426824f73456043aa3d059c2a3556e06f348269ec8` |
| aborted-validation.json, failure ledger | `727726c87124a8357fbe0a9cdc223c9c2fab7fa390764649b95db7297e0091ae` |
| preflight-validation.json | `053d0ee7fd799c6774402a879dda0e2acb67a71370cd45cb197da5b9c0a18f5b` |
| preservation-validation.json | `ff30e17750e940116a31e43b57c46cd7376a15c4f7b2950c3d112803df861685` |
| guard-preflight.jsonl | `ee92ac02decdb3d18bc8e4c9ba31914226f9fcd2f64df960dc9bb175f5778ae5` |
| guard-error.jsonl | `69313b05f679800af271aac17de4feedc6d000c49de3cdd90e9dcb7ad5037c41` |
| guard-crash.jsonl | `2be99256e06dec5b340e0007cb93f673f1915eef65696b1befe567753687b874` |
| Four guard native snapshots, each | `7014135514446caa3c8eaa56c640a8ae07ae454548794406c0db823260ed10a3` |
| environment-before.json | `5a8d37f2b999d54e70377bdeff9db27dde932d4901bb03f1e8a2e3f66da3176c` |
| environment-after.json | `1cba40af709b9e9ac992e00f878bece476bba5d4941864aa4ab78d081054df4d` |

Failed candidate tracer SHA: `2927bc036e23cb8f3ef12d786c3c081e1107295d6ff1468e5b5b55286fcc047d`; its unchanged-source guard build SHA: `04d36d63e5b81a1e2b454abe50d3ee93687795003da6ea911f7fe87d848913c6`.

Corrected **unlaunched** tracer SHA: `2b10bf555c761fd919a178daf8881a3dec8880e8af12adaf009691312352012e`; corrected-build guard SHA: `ec1d0b55d76c0cfeb5fc8e90c76e68f1acd49969a2bcacbda7f7d0a78bb6b7ff`. Guard source was not changed by this pattern work. Static source validation hashes canonical UTF-8 text rather than platform line endings: `d85ff936b660871c6911f0558138845f5d9f449ef784ea68a5753fc48b4a9f8b` for the corrected mapping source.

## Preservation and monitors

Before **and** after, all **1365 protected-baseline files** match their own accepted manifest, and all **1365 test-copy files** match the accepted Phase 1 manifest, with no extras, missing files or mismatches. Thus this turn changes **zero saved game files**. The previously accepted test-copy FaceMaker manifest change remains the only intentional payload difference. Baseline was never launched or edited. Each four comparison-summary record has SHA `f6d7638395652a38ca817c14c7c978dcbf966d50747c322a1ade38c61b55e8c0`; identical comparison summaries do not mean the baseline and intentionally modified test tree are identical to each other.

Every harmless preflight/error/crash probe and the one original attempt independently captured/restored/verified both monitors under the existing containment protocol. The original attempt's watchdog recorded no observed mode change, successful restoration/equality, no display-database save and zero active contained processes. Recorded primary state: 3840x2160 at (0,0), 144 Hz, DPI168, advanced-color RGB10. Secondary: 3840x2160 at (3840,0), 144050/1000 Hz, DPI168, advanced color disabled/RGB8. This proves equality of captured fields, not unrecorded ICC/gamma, monitor hardware controls or desktop icon positions.

Scoped registry, compatibility environment and DirectPlay state compare equal before/after. Both audit tokens are non-elevated; no game process remains. The read-only environment collector's `game_executed:false` describes that collector, not the phase, which attempted exactly one original duel run. No registry writes, other shim, compatibility setting, optional feature, GameBridge control, 4K/polish/gameplay change or gameplay audit was performed.

The corrected MSVC build succeeds, **70 synthetic diagnostic tests pass**, and the text/provenance gate passes. These are static/tooling checks, not proof of corrected runtime image loading or gameplay. The failed original run is reported independently and remains failed.

## Stop and next decision

**Stopped after the one bounded original attempt.** The three identical static sites are enumerated; source implements only their missing PAGE_READONLY correction, with the harness transcription error now independently checked. Runtime verification of the pattern fix is **incomplete**. The prior single-background proof is unchanged; this attempt establishes no further menu-image progress and no next game blocker.

The next decision is whether to authorize one fresh bounded re-test of the corrected harness, with the same test-copy/preservation/display gates and no additional repairs. No such launch has been performed. Campaign runtime validation is also absent. The [gameplay admission gate](GAMEPLAY-AUDIT-PREREQUISITES.md) remains unmet, and reaching a menu/gameplay smoke-test state in a future run still would not authorize a gameplay audit in that run.
