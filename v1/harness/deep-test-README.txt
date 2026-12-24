AUTOMATED DEEP TEST, RUN 2 - what it does, in plain English
============================================================

Double-click DEEP-TEST.cmd, press Enter, walk away. About 15 minutes at
the very most. One zip on the Desktop at the end: MTG-Deep-Test-Report-*.zip

You do not play anything, and there are no questions. Hands off the mouse
and keyboard, do not disconnect the remote session, do not let the PC
lock. Your cursor will move by itself - that is the test. The screen
switches to 1024x768 once near the end, and back.

To stop early: hold Ctrl+Alt+Q for a second. Cleanup and the report
still happen.

WHAT IS DIFFERENT IN RUN 2
--------------------------
Run 1 (Dec 11) photographed every screen for the first time. Its report
solved the two things that blocked it, and run 2 encodes those answers
instead of searching again:

* FaceMaker is SOLVED. It is a portrait editor with no child buttons and
  no name field; a finished default face is already assembled when it
  opens. Its Save button is measured from run 1's photographs at window
  fraction (0.384, 0.104), and run 2 clicks it FIRST. (Run 1 tried it
  8th, never reached it, and an Esc killed the editor unsaved.) Run 2
  never presses Esc in FaceMaker.
* Character creation no longer assumes an order. Run 1's logs showed
  FaceMaker can spawn BEFORE the difficulty and colour clicks (the test
  copy remembers profile choices). Run 2 classifies the screen after
  every click (menu / colour / FaceMaker / unknown, from pixel
  signatures measured on run 1's photographs), polls for the FaceMaker
  child after every click, and only ever clicks the window that is
  actually in front.
* Duel Start Match is SOLVED. Run 1 actually started a match - the
  "dialog" it Esc'd was the game's own coin-toss video ("Start of
  Duel"). Run 2 clicks the real Start button once, waits out the versus
  splash and the coin video, and confirms the opening hand from the
  game's own window titles ("Your hand (7)") before the passive duel
  begins - on the duel table window, not the shell behind it.
* Deck fixes from run 1's evidence: the second type-to-jump waits out
  the jump buffer (that is why "shiv" did nothing - it appended to
  "ligh"); the filter click now lands on the red mana icon (run 1
  clicked a dead gap between icon groups); and the card-art verdict is
  computed from the mtgfix logs at the end instead of left UNKNOWN.

WHAT IT RUNS
------------
0. Setup. Finds the TEST COPY only (it refuses the Clean baseline
   outright). Verifies FaceMaker.exe in the test copy is the pristine
   disc binary (run 1 already restored it; if it ever finds the October
   fixture again it restores from Clean, fixture backed up LOCALLY in
   C:\MagicRestoration-backups - a game binary never rides in the report
   zip). Saves, profile and decks backed up. Displays, key-file hashes
   and registry recorded.

1. Deck builder. Hover a card, type-to-jump ("ligh", then "shiv" after
   the buffer timeout), scroll four different ways, toggle the red mana
   filter on and off, double-click a card in and back out. Nothing
   saved. Card art is judged afterwards from the mtgfix scaler lines in
   the copied logs.

2. Campaign. The creation walker above, then - still exploratory,
   photographed with tight caps - a name (TESTER), the world, the
   F5/F2/F3/F4/F6 screens, a few seconds of movement with a stop after
   every move, Shift+S to save, verified by a save file actually
   appearing on disk, then the F1 deck screen, then quit the real way
   (Esc, then Y).

3. Relaunch and Load, with Resume as the fallback. Skipped cleanly if
   phase 2 never reached anywhere a save could exist.

4. Duel. If the ini has the duel_aspect knob, one short shell launch in
   the other setting for a before/after pair, ini put back byte-exact.
   Then the solved Start Match sequence above and a passive duel -
   Enter (Done) over and over while the AI plays, clicking a card in
   the real hand window when it stalls on discard. Losing is the plan;
   a full game against the AI is the evidence. Capped at 180 Enters, 8
   stall remedies, and the phase clock, whichever comes first.

5. The crash test. Fullscreen campaign, which really switches the
   desktop to 1024x768 - then the game process is killed on purpose,
   only that process, and we watch whether the LAUNCHER puts your
   displays back by itself (run 1 proved it does, in 0.4s; run 2
   re-proves it on this build). The harness restores the displays
   afterwards regardless.

HONEST EXPECTATIONS
-------------------
PASS means measured, on screen or on disk. FaceMaker and Start Match
are expected to PASS this time - if either does not, its photographs
are exact and the summary says precisely which step stopped. The name
screen, world and save flow are still first-contact territory, so
UNKNOWN with good photographs remains a normal, useful outcome there.
FAIL is real.

SAFETY
------
- Test copy only. Clean is read, never written, and refused as a target.
- The only game file the script ever writes is the FaceMaker restore in
  phase 0, and only when the hash says the test copy needs it.
  Everything else, the game writes through its own menus.
- Only processes descended from a launcher this script started are ever
  closed or killed, by PID. A copy of the game you opened yourself is
  noted in the log and left alone.
- Every step, phase and the whole run are time-capped. Displays are
  restored in a finally block - abort, crash or timeout. If that ever
  fails, the log says so in red with the manual fix and what was
  recorded.
- No admin, no network, no settings changed. The duel_aspect A/B edits
  the restoration's own ini for one launch and restores the exact
  original bytes, hash-checked.
- Screenshots can show a whole monitor; logs contain paths and your
  Windows username. Look inside the zip before sending it anywhere.

IF SOMETHING LOOKS STUCK
------------------------
Give it a minute - caps are per step and per phase, and a stuck screen is
photographed and moved on from, not poked forever. Ctrl+Alt+Q if you
want out now. Closing the console window is the crude option: no cleanup
of ours can run then, and if the screen is at 1024x768 you will be fixing
it in Display settings yourself.
