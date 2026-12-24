# Deep-test run 2 — forensics from run 1 (Dec 11, 2026)

Source: `reports/20261211-deep1/` (SUMMARY.txt, deep-test-log.txt,
window-trees/, 38 screenshots, launcher logs). Everything below was
measured on that evidence; nothing is assumed from the manual alone.

## FaceMaker — what it actually is

- A separate pristine `FaceMaker.exe` (76,288 B, sha256 `b4f3d196…`),
  spawned by the parent with `_spawnl(_P_WAIT, "…\Facemaker.exe", "/S")`
  (mtgfix log, 14:16:13.165). The parent BLOCKS until it exits.
- One canvas window, same rect as the parent (1792×1344), class
  `OWL.Window` — **zero child controls** (run-1 tree). No name field, no
  randomize step: a complete default wizard face is already assembled.
- Layout (screenshots 016/020, identical bytes): portrait top-left;
  button column right of the portrait —
  **Save (0.384, 0.104)**, **Leave (0.384, 0.207)**,
  Wizard (0.384, 0.326), Variations (0.384, 0.430) — fractions of the
  window; six variation panels with ◀▶ arrows beneath.
- The child ran injected and healthy: HORZRES spoofed 1024, no mode
  switch, no divide-by-zero (its mtgfix log).
- Why run 1 failed: candidate 1 (0.380, 0.280) is the dead gap between
  Leave and the Wizard selector. Its "wholesale change" verdict compared
  the child against the COLOUR screenshot — Snap-Win uses
  CopyFromScreen over the shared rect, so the baseline was whichever
  window was on top. The harness then pressed Esc: **Esc exits the
  child, code 0xFFFFFFFF (-1), at 14:16:25.842, face unsaved.** The real
  Save point (0.38, 0.12) was candidate 8 of 8 and was never tried.
- Run-2 solution: foreground the child, verify the foreground pid,
  click **Save (0.384, 0.104) first**; success = child exits (any code,
  logged) AND parent is not back at the main menu. One activation retry,
  three micro-variants, then stop — never Esc, never Leave.

## Creation order is NOT fixed

Run 1's mtgfix log shows the spawn at 14:16:13 — ~1s after Start New
Game, BEFORE the harness's Apprentice (14:16:14) and Green (14:16:16)
clicks. October's measured order (difficulty → colour → spawn) does not
hold in the test copy, most likely because it remembers profile choices.
Run 2 is therefore a state walker: poll for the child after every
click; classify the parent screen before clicking it; never click the
parent while the child is alive.

Pixel signatures (box samples on run-1 shots, 1792×1344):
menu centre (132,107,90) top (181,187,198); colour centre (51,84,101);
FaceMaker centre (78,18,14), bottom-left (50,12,9). Classifier is a
pure function (`Get-ClassFromSamples`) pinned by -SelfTest. The
difficulty screen was never actually photographed in run 1 (shot 016
was the child) — the walker treats it as 'unknown' + Apprentice click.

## Duel Start Match — it worked in run 1

- The real `Start &match` BUTTON (357×91 at (2744,1750), found by child
  text) opened the versus splash (shot 030): statics "player", "vs.",
  "Sienetta", "playing with Mind Stealer" / "playing with Darkfall";
  shell DISABLED behind it.
- The splash auto-advanced into the duel: top-level
  `MAGICGAME_MainClass`, HandClass windows "Your hand (0)" /
  "Opponent (0)", and a #32770 dialog with static "Start of Duel" plus
  an MCIWndClass 560×420 — a coin-toss VIDEO. Hands stay (0) until it
  finishes. Shots 033–035 show the table at 20/20 with the coin result
  still up ~7s later.
- Run 1 misread all of this as "dialog opened", Esc'd, and force-killed.
  Run 2: click Start once → wait for versus → wait for MainClass →
  wait out the video (click MCI centre at 12s, Enter at 20s, Space at
  28s) → PASS when a HandClass title reads "Your hand (7)". Passive
  duel then drives the table window; skill-radio clicks did not change
  the selection in run 1, so defaults are used.

## Deck findings

- Type-jump: "ligh" worked (Lightning Bolt). "shiv" changed nothing —
  shot 005 is byte-identical to 004. The jump buffer is cumulative with
  a timeout; "shiv" typed ~1s later appended. Fix: ≥3s wait + refocus
  between jumps.
- Filter: run 1 clicked filters-child fraction 0.12 — the dead gap
  between the child's left icon pair and the main group (child:
  `MAGICDECK_CardListFiltersClass` 3787×123 at (26,1470)). Red mana
  icon centre ≈ child fraction (0.327, 0.5). PASS now requires the
  on-diff AND the off-diff.
- Card art: run 1's summary left it UNKNOWN, but its own deck log had
  scaler calls (same-day deck runs: 9 calls, max need 387,260 B, 32 MiB
  buffer OK). Run 2 computes the verdict from the copied logs.
  Duel-side scaler calls were 0 in run 1 — the duel never dealt a hand;
  run 2 re-checks after a real deal.
