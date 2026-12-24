# Card-art scratch redirection + L6 — exact, implementable (from GitHub source)

Fetched 2026-12-11, read-only, from `RealRama2120/MTG-Shandalar-Restoration`
into `github-extra/` beside this file. Citations `github-extra/...:line` are
those raw files; `audit/...` = `~/workspace/mtg-1997-restoration/audit-2026-12-11/`.
Nothing here is invented: source facts are cited, v1 engineering choices are
labelled **V1 CHOICE**, unknowns are labelled **UNKNOWN**.

**Headline: the missing operand is found.** The card-art null-output fallback
is one instruction at `cardartlib.dll` RVA `0x81ce`, and the October fix was
exactly a 4-byte operand write at RVA `0x81d1`. No detour, no ABI guess, no
relocation scan is needed. This supersedes the detour-first recommendation in
`RECIPE.md` §4 (written before this file was available).

---

## 1. Card-art: the exact patch

Module: `cardartlib.dll`, SHA-256
`fada9019ac4879ff606352194c3926e24f79d67dbf7e705c74b0e95fbfbd611a`
(`github-extra/tools/cardart_storage.cpp:40`), image size `0x128000`
(`github-extra/src/cardart/adapter.hpp:27,37`). Hash-gate before patching.

### 1.1 The instruction

```text
RVA 0x81ce:  C7 45 08 <imm32>        mov dword ptr [ebp+8], imm32
             imm32 field = RVA 0x81d1, 4 bytes, originally = actualBase + 0xAD498
RVA 0x81d5:  (next instruction; not recorded)
```

That is the harness's own validation, verbatim in substance: read 7 bytes at
`base+0x81ce`, require `C7 45 08`, require the DWORD at +3 to be either
`base+0xad498` (first call) or the already-installed `origin`, then
`codeWrite(base+0x81d1, &origin, 4)` (`cardart_storage.cpp:205-209`).
`[ebp+8]` is argument 1, the output pointer (see §1.3) — the original code
overwrites its own null output argument with the static scratch address
`base+0xAD498`. The output-origin local checked at return is `[ebp-0x5050]`
and must equal the provided origin (`cardart_storage.cpp:222-223`;
`adapter.hpp:60`).

**UNKNOWN:** the branch/condition guarding `0x81ce` is not in the fetched
code. It is named the fallback, and every admitted call had `arg1 == 0`
(the harness throws otherwise, `cardart_storage.cpp:192`; same in
`adapter.hpp:57`). Do not assume a non-null-output caller skips this
instruction — no non-null call was ever observed or admitted. If v1 logging
ever sees `arg1 != 0`, that is new evidence and the condition needs reading
from the binary before trusting the patch for that caller.

### 1.2 How to apply it (mechanics exactly as October)

`codeWrite` (`cardart_storage.cpp:25-32`): `VirtualProtectEx` the 4 bytes to
`PAGE_EXECUTE_READWRITE`, write, read back and `memcmp` (`:20-24`), restore
the original protection, `FlushInstructionCache`. In-process, same with
`VirtualProtect`/`memcpy`.

```c
// after relocations are applied (see 1.5), hash already verified
BYTE* insn = base + 0x81ce;
require(insn[0]==0xC7 && insn[1]==0x45 && insn[2]==0x08);
require(*(DWORD*)(base+0x81d1) == (DWORD)(base + 0xAD498)); // or == origin if re-arming
patch_dword(base + 0x81d1, (DWORD)origin);   // origin = our buffer
```

Abort with a clear error on any mismatch; do not search for a nearby offset.

Do **not** touch the old scratch at `0xAD498`, catalog payload staging at the
old origin (`cardart_storage.cpp:97`, `catalog_staging_redirected:false`),
the next known state at scratch+248,832, or the transform output pointer
global at RVA `0xEA320` (= scratch+249,480; `github-extra/tools/cardart_guard_code.hpp:9`
`boundary=248832, pointerOffset=249480, observedSpan=274104`;
watch armed on `base+0xea320` at `cardart_storage.cpp:176`). Declared scratch
capacity is **UNKNOWN** — 248,832 is a measured boundary, not a declaration
(`cardart_storage.cpp:96`).

### 1.3 Scaler contract (for logging / per-call sizing, not needed for the patch)

- Entry RVA `0x807f`; first byte `0x55` checked in the harness
  (`cardart_storage.cpp:46-48`); full 8 bytes `55 8B EC B8 60 50 00 00`
  (`push ebp; mov ebp,esp; mov eax,0x5060`) verified in the later loader
  (`audit/repo/src/loader/campaign_bootstrap_host.cpp:461-463`; shape check
  `github-extra/src/cardart/context_hook.hpp:13`).
- Return checkpoint RVA `0x8796`, first byte `0x8B` (`cardart_storage.cpp:46-48`).
  The later context hook's kind-2 ("returned") displaced shape is 6 bytes
  starting `8B 85` (`context_hook.hpp:14`); the fetched code does not
  explicitly bind kind 2 to `0x8796` or give bytes 3–6 — **do not hardcode
  them**; read them at runtime if you hook there.
- Arguments at entry, cdecl, from `cardart_storage.cpp:160-163,177-193` and
  `adapter.hpp:56-60`: `[esp]=return address`, `arg1=[esp+4]` output
  (0 in all admitted calls), `arg2=[esp+8]` source header (non-null),
  `arg3=[esp+12]` requested width, `arg4=[esp+16]` requested height.
  Source width `*(DWORD*)(header+0x1c)`, source height
  `*(DWORD*)(header+0x20)`; row-alignment global at RVA `0x1e0e0` required
  `== 4` (`cardart_storage.cpp:195`).
- Admitted caller return RVAs: `0x364b`, `0x3ea2`, `0x44b0`, plus `0x87d3`
  inventoried but not consumer-verified (`cardart_storage.cpp:182,190-191`;
  the in-process storage admits only the first three,
  `github-extra/src/cardart/storage.hpp:61`). Any other caller threw.
- Consumers: copy call sites `0x36b1` / `0x3f08` / `0x4516` for callers
  `0x364b` / `0x3ea2` / `0x44b0` respectively; at the copy call
  `[esp]=dest, [esp+4]=source (must == origin), [esp+8]=bytes
  (must == stride*height)` (`cardart_storage.cpp:120-131`;
  `storage.hpp:82-88`). Original memcpy-like copy at RVA `0xb7d0`
  (`adapter.hpp:37-38`).
- Catalog critical section RVA `0x1221d0` (recursion count `+8` =
  `0x1221d8`, owning TID `+12` = `0x1221dc`); verified calls ran with it
  owned by the calling thread, recursion exactly 1, previous consumer copy
  closed and lock released before the next call
  (`cardart_storage.cpp:109-115,182-184`; `adapter.hpp:31-32,37`).
  Acquisition return RVA `0x690d`; release returns
  `0x6ae0/0x6b84/0x6ba0/0x6bc5` (`adapter.hpp:47,51`).
- Return value in EAX: **UNKNOWN / not stated**. What is proven is the
  `[ebp-0x5050]` local and the consumer copying from `origin`. The operand
  patch needs no return-value assumption at all — another reason to prefer
  it over a detour.

### 1.4 Buffer sizing — October exact, and why v1 must not copy the ceiling

Exact size model (`cardart_guard_code.hpp:12-23`):

```text
stride   = round_up(3*W, 4)
rows     = max(H, sourceH)
required = stride * rows
provided = round_up(required, page) + page
ceiling  = round_up(248832 + round_up(274104-248832, gran), page)
           = 315,392  (page 4096, gran 65536; margin 66,560)
policy limits in measure(): 0<W<=4096, 0<H<=1024, 0<sourceH<=32767,
           provided <= ceiling  else throw
```

October allocation (`cardart_storage.cpp:59-63,197-211`): one reservation of
`ceiling + 2*page`, `MEM_RESERVE/PAGE_NOACCESS`; `origin = reserved + page`
(guard page below); separate RW control page and code page. **Per call**, at
the entry trap and before the original scaler body ran: decommit the previous
commit, `VirtualAlloc(origin, provided, MEM_COMMIT, PAGE_READWRITE)`
requiring the exact origin back, fill `[required, provided)` with `0xA7`
redzone, (re)write the fallback operand, arm the six store guards (§1.6).
At the return checkpoint: redzone must be unchanged and guard hits > 0
(`:225-232`). Allocations were never freed — retained valid until process
exit even across DLL unload generations (`:99-108`; `storage.hpp:56-59`).

**The ceiling is policy, not engine truth, and it broke the deck builder:**
9th deck call 385×335, source 288×232, caller `0x364B`, stride 1156,
required 387,260, provided 393,216 > 315,392, rejected before execution
(`audit/repo/docs/DECK-ADMISSION-2026-10-25.md:45-49`). The duel's formerly
fatal call was 324×282: stride 972, required 274,104, provided 278,528.

**V1 CHOICE (recommended):** keep the operand patch and the size *formula*,
drop the ceiling and the per-call decommit. Two acceptable forms:

1. **Minimal:** commit one generous process-lifetime RW buffer once (e.g.
   32 MiB, with a `PAGE_NOACCESS` page after it so a truly insane request
   faults loudly instead of corrupting), patch `0x81d1` once, never free,
   never move. Largest observed need is 387,260 B, so this is ~85× headroom,
   but it is a bound chosen by us, not a proof — the full caller/size matrix
   is **UNKNOWN** (`cardart_storage.cpp:96`).
2. **Guaranteed (preferred if an entry hook is already being installed for
   logging):** passive entry hook at `0x807f` that, before calling the
   trampoline, computes `required` with the exact formula above from
   `arg3/arg4` and `*(header+0x20)`, grows/commits the buffer if needed
   (re-writing `0x81d1` if the origin ever changes), logs
   caller/W/H/source/required, then runs the original untouched. No
   ceiling, no argument substitution — null still goes in, original code
   still picks our address. This also finally records the real size matrix,
   the `0x87d3` wrapper, and any campaign/FaceMaker calls.

Either way: one shared buffer matches original semantics (calls observed
serialised under the catalog lock, §1.3); contents are valid only until the
next scratch use; never free it.

Entry-hook bytes if form 2 is used: displace the verified 8 bytes
`55 8B EC B8 60 50 00 00` (position-independent), overwrite with
`E9 <rel32> 90 90 90` — exactly the shape the later loader used at this site
(`audit/repo/src/loader/campaign_bootstrap_host.cpp:463`); trampoline =
displaced 8 + `E9` back to `base+0x8087`. Preserve whatever EAX the original
returns. The earlier flags/FXSAVE/LastError-preserving observer stub is
`context_hook.hpp:11-27` if that hygiene is wanted; a plain cdecl detour
`void* __cdecl (void* out, void* header, int w, int h)` that does not modify
its arguments is sufficient for v1.

### 1.5 When to install — the relocation trap

October did **not** write the operand at DLL load. At load it installed
traps/guards only (`cardart_storage.cpp:38-90`; called from the load-event
handler, `audit/repo/tools/hardware_trace.cpp:611-618`, deferred to loader
readiness in campaign mode, `:841`); the operand write happened inside
`enter()`, on **every** scaler entry, long after relocations
(`cardart_storage.cpp:205-209,247`).

That timing matters: the imm32 at `0x81d1` is an absolute address in a
rebased DLL, i.e. relocation territory. The same harness explicitly warns
that `LOAD_DLL` can expose pre-relocation operands
(`audit/repo/tools/hardware_trace.cpp:627-632`, said of L6, §2.3). Writing
our origin before the loader applies a HIGHLOW relocation to that field
would let the loader add the rebase delta to our pointer.

**V1 rule:** patch only when the operand already reads
`actualBase + 0xAD498` — that check *is* the relocation-applied proof. Safe
moments: first scaler entry (October-proven), after the module's `DllMain`
has completed / loader-ready break, or any later point before first use.
If the operand reads the preferred-base form instead, you are too early:
defer, do not patch. The buffer itself can be allocated any time before.

Note the October harness allowed repeated cardart generations (unload/
reload, up to 16) and re-installed per generation
(`cardart_storage.cpp:99-108`; `hardware_trace.cpp:617`). V1 should likewise
key the patch to the loaded base, not assume one load forever, and keep old
buffers valid until process exit.

### 1.6 Optional instrumentation (exact, not required for the fix)

Six RGB store guards (`cardart_storage.cpp:17-19,64-85`). All stores are
`0x88 ...` byte stores through EAX; guard checks `EAX` against
`[origin, origin+required-offset)`:

| # | Site RVA | Displaced bytes | Store offset | Expected bytes | Continuation |
| --- | --- | ---: | ---: | --- | --- |
| 0 | `0x8383` | 8 | 0 | `88 08 ...` | site+8 |
| 1 | `0x83c0` | 9 | 1 | `88 48 01 ...` | site+9 |
| 2 | `0x83fe` | 7 | 2 | `88 48 02 ...` | site+7 |
| 3 | `0x85d0` | 8 | 0 | `88 10 ...` | site+8 |
| 4 | `0x8614` | 9 | 1 | `88 50 01 ...` | site+9 |
| 5 | `0x8659` | 8 (3 kept) | 2 | `88 50 02 E9 <rel32>` | `0x853d` (verified loop target) |

Expected second bytes `{0x08,0x48,0x48,0x10,0x50,0x50}`, third byte ==
offset when offset ≠ 0 (`:66-68`); site 5's displaced tail is a relative
jump, so only its 3 store bytes are replayed and the guard jumps to the
verified `base+0x853d` (`:70-75`). Detour per site: `E9 <rel32>` padded
with `0x90` to the displaced length (`:79-80`). Guard body
(`cardart_guard_code.hpp:30-42`): `pushfd; push ebx; cmp eax,[control+0] /
jb fail; cmp eax,[control+4] / jae fail; inc [control+8]; pop ebx; popfd;`
displaced bytes; `E9` continuation; failure = `pop ebx; popfd; CC; EB FE`.
Control record per store, 12 bytes: `{origin, origin+required-offset, 0}`
(`cardart_storage.cpp:210-211`; `storage.hpp:9-10,70`). Guard code page ends
`PAGE_EXECUTE_READ` (`:86-88`). The in-process variant swaps the `INT3`
failure for a jump to a non-returning fatal endpoint
(`github-extra/src/cardart/store_guard.hpp:8-20`).

Full original bytes of these sites beyond the checks above are **not** in
the repo (deliberately: "original displaced bytes are supplied privately at
runtime", `cardart_guard_code.hpp:1-2`) — read them from the loaded module,
as October did. For v1, the entry-hook size guarantee (§1.4 form 2) makes
these guards unnecessary except as a debug assertion.

Observer checkpoints (one-byte `0xCC` traps in October, original byte
listed; `cardart_storage.cpp:46-57,90`): scaler entry `0x807f=0x55`,
return `0x8796=0x8B`, catalog acquired `0x690e=0x8D`, release begin
`0x6bc0=0xFF`, release return `0x6bc6=0x83`, copy calls
`0x36b1/0x3f08/0x4516=0xE8`, copy returns `0x36b6/0x3f0d/0x451b=0x83`.

`src/cardart/handoff.hpp` contains no addresses: it is a per-generation
state machine (`released→held→producing→output→copying→consumed`) around
the original catalog critical section, requiring real ownership, recursion
1, same thread/epoch (`github-extra/src/cardart/handoff.hpp:13-20,27-55`).
Useful as an assertion model; not needed for the fix.

---

## 2. L6 `CreateFileMappingA` — exact sites, all modules

Source: `github-extra/tools/l6_pattern_mapping.cpp` (spec table `:6-12`) and
`github-extra/docs/PHASE1-L6-PATTERN.md:11-19`. Enumeration: 20 PE images in
the Program tree, 8 import a mapping API, 15 direct imported mapping calls
= **3 identical L6 sites + 12 already carrying page protection** (untouched);
2 import jump thunks (deckdll, nested FaceMaker) with no direct callers;
coverage is direct absolute imported calls only, not register-indirect or
dynamically resolved (`PHASE1-L6-PATTERN.md:9,19`;
`github-extra/tools/l6_pattern_inventory.py:18,37-61`).

### 2.1 The table (off-by-one in RECIPE.md §3 is now settled)

`protectRva` in the source is the **imm32 field**, and it equals
`callRva - 10`. The code requires `read(protectRva-1)==0x68` and
`u32(protectRva)==0x08000000` (`l6_pattern_mapping.cpp:19-20`). So the
`push` opcode is at call−11, not call−10. `RECIPE.md`'s contradiction came
from a doc calling `0x30b1a` the opcode; the code that actually ran is
unambiguous.

| Module | SHA-256 (short) | `push` opcode RVA (`0x68`) | imm32 RVA (write here) | Call RVA (`FF 15`) | Call operand field | IAT slot RVA |
| --- | --- | --- | --- | --- | --- | --- |
| `magic.exe` | `db44ce9b…209d5a` | `0x92f2e` | **`0x92f2f`** | `0x92f39` | `0x92f3b` | `0x541914` |
| `deckdll.dll` | `3b4623f4…b881a2` | `0x30b19` | **`0x30b1a`** | `0x30b24` | `0x30b26` | `0x252894` |
| `shandalar.exe` | `bed6672f…4e4bd37` | `0x636c9` | **`0x636ca`** | `0x636d4` | `0x636d6` | `0x55b93c` |

Full hashes: `l6_pattern_mapping.cpp:8-10` / `PHASE1-L6-PATTERN.md:25-27`
(magic `db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a`,
deckdll `3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2`,
shandalar `bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37`).
Campaign IAT slot `0x55b93c` and imm32 `0x636ca` are new here — RECIPE.md
had them missing/inferred. Note the historical transcription error
`0x2528c8` for the deck slot; correct is `0x252894`
(`PHASE1-L6-PATTERN.md:45,62`).

### 2.2 Bytes and validation (exactly what ran)

```text
imm32-1:  68 00 00 00 08        push 0x08000000     ; SEC_COMMIT alone
   ...    6 bytes: push 0 ; mov eax,[ebp-0x10] ; push eax   (see below)
call:     FF 15 <actualBase + iatRva>   call [CreateFileMappingA]
```

Write the full DWORD `0x08000002` (`SEC_COMMIT|PAGE_READONLY`, bytes
`02 00 00 08`) at the imm32 RVA; nothing else changes
(`l6_pattern_mapping.cpp:12,24-32`; `PHASE1-L6-PATTERN.md:31-35`).

Required pre-checks (`l6_pattern_mapping.cpp:15-21`): exact file SHA;
`protectRva == callRva-10`; byte at imm32−1 `== 0x68`;
`u32(imm32) == 0x08000000`; call bytes `FF 15`;
`u32(call+2) == actualBase + iatRva`. Then `PAGE_EXECUTE_READWRITE` the
4 bytes, write, restore protection, `FlushInstructionCache`, and verify the
11 bytes from imm32−1 differ only in the immediate (`:24-32`). Abort on any
mismatch — no nearby-offset guessing.

Decoded argument pattern, identical at all three sites (pushes in code
order): `push 0; push 0; push 0; push 0x8000000; push 0;
mov eax,dword ptr [ebp-0x10]; push eax` then the call — i.e.
`CreateFileMappingA(hFile, NULL, 0x08000000, 0, 0, NULL)`, unnamed
whole-file, `GENERIC_READ` open, `FILE_MAP_READ` view, bitmap-header path
advancing 14 bytes (`l6_pattern_inventory.py:53-58`;
`PHASE1-L6-PATTERN.md:17`). The 6 intervening bytes' exact encoding is not
recorded in the repo (listings kept private,
`l6_pattern_inventory.py:3`) — you don't need it; the checks above pin the
site.

Runtime status, do not over-claim: magic and deckdll sites were exercised
heavily in the successful duel runs; the shandalar site is statically
identical but was **never observed executing** (`PHASE1-L6-PATTERN.md:39`;
RECIPE.md §3). Patch it the same way and log its first hit if a call hook is
ever added. The 12 correct mapping calls' addresses are **not** in the
fetched files (private inventory only) — leave all other mapping calls
alone; no IAT hook was used or is needed.

### 2.3 When to install

Main image: at load. DLLs: deferred to the WOW64 loader debug break
(`0x4000001f`), because at `LOAD_DLL` the call operand can still be in
preferred-base (pre-relocation) form and the strict
`u32(call+2)==actualBase+iatRva` check would fail
(`audit/repo/tools/hardware_trace.cpp:625-632,801-807`). The immediate
itself is not relocated, so an early patch would be safe, but **V1 rule:**
apply the full strict check at a post-relocation moment (loader-ready,
post-`DllMain`, or first use) rather than weakening the check to patch
earlier. A late DLL load after loader readiness threw in October
(`hardware_trace.cpp:631`) — v1 should instead just run the same strict
install on any later load, since post-relocation is exactly what the check
wants.

---

## 3. Other exact patches in the fetched files

Only the init/edition entry replacements. No other repair patch (display,
DPI, timing, audio, registry) exists in these files.

Specs (`github-extra/tools/phase1_init_contract.cpp:8-13`), same three
hashes as §2.1:

| Module | Identity RVA | Reader RVA |
| --- | --- | --- |
| `magic.exe` | `0x3c36b` | `0x3c6bc` |
| `shandalar.exe` | `0x40a29` | `0x40d7a` |
| `deckdll.dll` | `0x14119` | `0x1446a` |

Both entries in all three modules must start `55 8B EC` or the install throws
(`phase1_init_contract.cpp:19-20`). Original bytes beyond those 3 are
**not** recorded. Replacement code, exact
(`github-extra/tools/phase1_init_code.cpp:4-10`):

```text
identity (3 B):  31 C0 C3
    xor eax,eax ; ret
reader  (13 B):  8B 44 24 04  C7 00 00 28 40 00  31 C0 C3
    mov eax,[esp+4] ; mov dword ptr [eax],0x00402800 ; xor eax,eax ; ret
```

`0x402800` = verified disc installer ownership mask
(`phase1_init_code.cpp:4`); per-bit meaning **UNKNOWN**, return it whole.
cdecl, nonvolatile registers and caller stack preserved, reader requires a
non-null output pointer (`phase1_init_contract.cpp:14-17`). Mechanics:
`PAGE_EXECUTE_READWRITE`, write, restore, flush icache, read-back compare
(`:21-25`). Installed in the load-event handler, before the replaced
routines executed (`phase1_init_contract.cpp:2`;
`audit/repo/tools/hardware_trace.cpp:619`) — see RECIPE.md §2 for why
pre-`DllMain` timing matters for `deckdll.dll`. Unlike the card-art operand
and the L6 call operand, these replacement bytes contain no absolute
addresses, so relocations cannot corrupt them; only execution timing is the
constraint.

---

## 4. Minimal v1 patch list (all in-memory, hash-gated, abort-on-mismatch)

1. Per module (magic / shandalar / deckdll), before its init runs:
   identity 3 B + reader 13 B (§3), verifying `55 8B EC` first.
2. Per module, post-relocation: L6 imm32 `0x08000000 → 0x08000002` at
   `0x92f2f` / `0x636ca` / `0x30b1a` (§2), full strict check.
3. `cardartlib.dll`, once the operand reads `actualBase+0xAD498`:
   verify `C7 45 08` at `0x81ce`, write our buffer origin at `0x81d1` (§1).
   Buffer: process-lifetime, never freed, no 315,392 ceiling; preferably
   sized/grown per call by a passive `0x807f` entry hook using
   `round_up(3W,4)*max(H,sourceH)`, with call logging.

That is the entire proven repair set from these sources: 3+13 bytes ×3
modules, 4 bytes ×3 modules, 4 bytes ×1 module. Everything else October
installed was instrumentation (traps, store guards, redzones, RAM registry)
or policy (ceilings, caller admission, handoff state machine).

### Remaining unknowns (honest list)

- Condition guarding `0x81ce`; any non-null-output scaler caller; scaler
  EAX return contract; full caller/size matrix incl. `0x87d3` consumer and
  campaign/FaceMaker/deck beyond the 9th call; declared scratch capacity;
  headroom of the fixed transform allocations at geometries larger than
  October reached (RECIPE.md §4).
- Shandalar L6 site never observed executing; 12 correct mapping calls'
  addresses; register-indirect/dynamic mapping calls not enumerated.
- Original bytes: reader/identity past `55 8B EC`, L6 intervening 6 bytes,
  store sites past the checked prefix, `0x8796` past `8B` (kind-2 shape
  `8B 85` + 4 unrecorded). None of these block the patches above — every
  write is pinned by a runtime check that October actually ran.
- `0x402800` per-bit meaning; whether deckdll init re-runs if patched after
  `DllMain` (RECIPE.md §2 timing warning still stands).

## Files fetched

`github-extra/tools/l6_pattern_mapping.cpp`, `tools/cardart_storage.cpp`,
`tools/phase1_init_contract.cpp`, `tools/phase1_init_code.cpp` (referenced
by the contract), `tools/cardart_guard_code.hpp`,
`tools/l6_pattern_inventory.py` (referenced by the L6 doc),
`docs/PHASE1-L6-PATTERN.md`, `src/cardart/handoff.hpp`,
`src/cardart/store_guard.hpp`, `src/cardart/storage.hpp`,
`src/cardart/adapter.hpp`, `src/cardart/context_hook.hpp` (the last three:
exact in-process addresses/contracts referenced by the above). GitHub was
read-only throughout (`get_file_contents` only).
