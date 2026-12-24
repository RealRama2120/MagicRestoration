# DEEP-TEST UI MAP — automated blind UI test for MicroProse Magic / Duels of the Planeswalkers v3.0 / Shandalar

Dec 11, 2026. Research/design only; no product code touched. Goal: a script the tester
double-clicks on his Windows 11 PC (dual 3840×2160, 175%/168 DPI, Chrome Remote
Desktop) that drives the game by itself, screenshots everything, and never needs the tester
to play.

**Confidence tags used throughout**
- **[PROVEN-LOCAL]** — observed on the test PC in this project (Oct/Nov audit docs or the
  Dec 11 11:04 report run, screenshots + mtgfix logs).
- **[MANUAL]** — stated in the 1997 big manual or the 1998 Duels manual/readme (factual UI
  info, paraphrased; sources at end). Manuals describe the retail game, not our windowed
  presentation, and the 1997 manual predates the Duels shell/Face Builder.
- **[EST]** — estimated/inferred. Treat as a hypothesis the first run must photograph, not
  a fact to build a hard assertion on.
- **[UNKNOWN]** — nobody in this project has seen it, and public docs don't pin it down.

**The one-sentence honest summary:** everything up to the FaceMaker child, the duel shell
spheres, and the deck-builder first screen is measured; FaceMaker's buttons, the name
screen, the world, save slots, and the Solo Duel options panel have *never been
photographed in this project*, so the first deep-test run should be designed as a
**reconnaissance run that also tries to succeed** — enumerate child windows, photograph,
try the best candidate, photograph the result, and degrade gracefully — with a second,
deterministic run built from what run 1 captures. Promising a one-shot full
campaign→save→load pass blind would be guessing.

---

## 0. Measured ground truth (Dec 11 11:04 run, windowed unless noted)

| Exe | Window title | Class | Physical size (PMv2 harness) | Logical (game sees) | Notes |
|---|---|---|---|---|---|
| magic.exe | `Magic: The Gathering` | `MAGICGAME_MagicShellClass` | 3838×2160 at (2,0) | 2193×1234 at (1,0) | DPI-unaware; fills the 4K desktop; taskbar visible on top in screenshot. Exit code **1 = normal**. CloseMainWindow worked. |
| shandalar.exe | `Magic: Shandalar` | `ShandalarMainClass` | 1792×1344 at (1024,408) | 1024×768, centred 585,233 | DPI-unaware, HORZRES spoofed 1024, `/1` arg, TOPMOST dropped. Exit 0. CloseMainWindow worked from menu. |
| shandalar.exe fullscreen | same | same | 1024×768 at (0,0), real mode switch | 1024×768 | Display restored cleanly that run. |
| DECK.EXE | `Deck Maker` | `MAGICDECK_MainClass` | 3840×2160 at (0,0) | 2194×1234 | DPI-unaware, fills desktop, cards render correctly (Abomination showcase, alphabetical collection). Exit 0. |

Scale factor on the test PC: 175% ⇒ physical = logical × 1.75 (1024×1.75 = 1792,
768×1.75 = 1344, 2194 ≈ 3840/1.75). [PROVEN-LOCAL]

### 0.1 The most important discovery for automation: real Win32 child windows

The mtgfix logs show these are **not** pure single-canvas games (campaign probably is;
shell and deck are not):

- **magic.exe shell** creates ~10 `BUTTON` + paired `STATIC` rows (initially 241,66 …
  241,300, each 526×26 logical, presumably repositioned/rescaled on size — the creation
  coords are 800×600-era design coords, *do not click them*) plus a `SCROLLBAR`
  (767,56, 17×126). These are almost certainly the activity list on the right side that
  appears when a sphere is selected [EST]. Titles were empty at creation; they may be
  filled with text when a sphere is chosen [UNKNOWN — check with GetWindowText].
- **DECK.EXE** creates named child classes: `MAGICDECK_TitleClass`,
  `MagicFullCardClass` (showcase), `MAGICDECK_DeckSurfaceClass`,
  `MAGICDECK_HorzListClass` (bottom collection strip), `MAGICDECK_CardListFiltersClass`
  (filter buttons), `CueCardClass` (tooltip, hidden), a `LISTBOX`, and several
  owner-draw `BUTTON`s (style 0x…0b). Created 0×0, laid out later.
- **shandalar.exe** menu: no child windows logged beyond the main window; one focused
  pane, no accessibility surface (Oct 16). Assume single-canvas GDI [PROVEN-LOCAL for menu].
- **Duel table**: October docs mention auxiliary Hand Card / full-size card windows in
  magic.exe; the manual's floating Hand/Ante/Mulligan/Situation windows are plausibly
  real child/top-level windows [EST]. If so, the hand's rect is *findable*, which solves
  the discard problem (§1.2).
- **Duel save/load** used the standard Windows common file dialog in October (Save
  returned BOOL 1, created a 129,372-byte `.E1M`; same-process and restart load both
  worked) [PROVEN-LOCAL]. A `#32770` dialog is fully automatable by class + keyboard.

**Design rule that follows:** at *every* step, before clicking anything, dump the full
window tree of every game process — `EnumWindows` + `EnumChildWindows`, hwnd, pid, class,
title/text, rect (physical), visible/enabled, style — into the log, and prefer, in order:
(1) a child window whose text matches what we want, (2) a child window of a known class,
(3) a measured fractional coordinate, (4) an estimated coordinate, clearly logged as a
guess. Run 1's tree dumps are worth as much as its screenshots.

---

## 1. Flows

### 1.1 Campaign: new game → face → name → world → move → save → quit → load

1. **Launch** `campaign --mode windowed`. Window up in ~1 s [PROVEN-LOCAL]. Possible
   dismissible "Low Memory / Swap File" warning in the unpatched game (32-bit disk-size
   overflow); mtgfix caps `GetDiskFreeSpaceA`, and none appeared Dec 11 [PROVEN-LOCAL].
   Still: if an unexpected top-level window/dialog appears, photograph it, try Enter once,
   photograph again.
2. **Main menu**: Start New Game / Load Saved Game / Resume Game / Exit, painted text,
   Load+Resume greyed when no save exists [PROVEN-LOCAL, screenshot 009]. Click
   **Start New Game (0.50, 0.65)**. Confidence: high — Oct 16 a click at (392,388) in an
   800×600 capture = (0.490, 0.647) advanced to difficulty, and the Dec 11 1792×1344
   screenshot measures the label at (0.501, 0.645). Two independent measurements, two
   canvas sizes, same fraction ⇒ the menu art scales proportionally and fractions are the
   right currency.
3. **Select Difficulty Level**: Apprentice / Magician / Sorcerer / Wizard [MANUAL].
   Oct 16: **Apprentice at (478,145)/800×600 = (0.598, 0.242)** worked [PROVEN-LOCAL,
   single observation, 800×600 canvas]. Confidence: medium-high. Hover-highlight then
   click per manual, so move the cursor there, pause ~300 ms, then click (§4.5) — a
   teleport-and-click in the same instant may miss a hover-gated hit test [EST].
4. **Select Your Color**: five colors [MANUAL]. Oct 16: **Green at (201,391)/800×600 =
   (0.251, 0.652)** worked and immediately triggered the FaceMaker spawn
   [PROVEN-LOCAL, single observation]. Use Green again — not because Green is special,
   but because it's the only measured point on that screen.
5. **FaceMaker child process** — the crux of the whole campaign test.
   - Invocation is exact: `_spawnl(_P_WAIT, <Program>\Facemaker.exe, path, "/S", NULL)`,
     caller RVA 0x9F0BE; the parent **blocks synchronously** until the child exits
     [PROVEN-LOCAL, Oct 16 handoff doc]. Nov 20 the child (DPI-manifest audit copy) did
     start, open both shared bitmap sections (1024×−768, 8-bit) — and the run was stopped
     there on purpose. **Nobody has seen its UI in this project, and the untouched retail
     child under our launcher is unqualified** [PROVEN-LOCAL]. Dec 11 also flagged the test copy's
     root `FaceMaker.exe` as *not* the Duels v3.0 disc hash — the deep test must log which
     FaceMaker actually ran (path + hash) before anyone interprets a failure.
   - Layout per Duels manual [MANUAL]: Portrait window **top-left**; a button group
     **immediately to its right** containing Wizards (◀ ▶ cycle base wizard), Variations
     (◀ ▶ page the variation windows), **Save** (accept current look), **Leave** (exit
     without saving); the rest of the screen is up to six Variation windows, each with
     arrow buttons beneath. Button *order within the group and all coordinates are
     [UNKNOWN]* — the manual explicitly describes them "out of order."
   - After **Save**: a final full look at the character; **Esc goes back, a click
     proceeds** [MANUAL]. That last bit is automation gold: if we can find Save, the next
     step is "click anywhere central."
   - A default wizard is presumably already displayed, so Save-without-touching-anything
     should be legal [EST, high]. Do **not** click arrows/variations in the success path;
     optionally, in a separate exploratory phase *before* Save, click one Wizards arrow
     candidate and photograph — but only if the button group has been identified by child
     windows, otherwise it's blind poking near Leave.
   - **Finding Save blind, in preference order:**
     a. Child-window enumeration — FaceMaker imports USER32/GDI32/comdlg32; if its buttons
        are real `BUTTON`s (possibly with text), this is solved deterministically.
        comdlg32 also hints a file dialog may exist somewhere in it (maybe Tools-sphere
        face saving, not the `/S` campaign path) [EST].
     b. If single-canvas: run 1 photographs it and tries a *small, ordered candidate set*
        in the region right of the portrait (roughly x 0.30–0.55, y 0.05–0.35 [EST]),
        one click per attempt, checking after each whether (i) the child exited, (ii) the
        screen hash changed wholesale (final-look screen), or (iii) only the portrait
        changed (we hit an arrow — informative, harmless). **Danger: Leave.** If Leave is
        hit, the child exits without saving and the parent presumably returns to a menu or
        proceeds with no/default face [UNKNOWN]. That is recoverable: detect "child exited
        + parent screen ≈ main menu hash," log which candidate was Leave, and restart the
        new-game flow excluding it. Budget for up to ~3 such restarts in run 1; each is
        ~10 s. This is a search with a memory, not random clicking — and it must be capped
        and logged so run 2 is deterministic.
     c. Pixel sampling to locate button rectangles (bevels/text blocks) is possible but
        fragile on painted 1997 art; only worth it if (a) fails and (b)'s screenshots show
        a clean, high-contrast button group. Don't build it pre-emptively.
   - Display risk: retail FaceMaker does its **own** `ChangeDisplaySettingsA` to 1024×768
     if width >1024, and unaware+unfixed it divided by zero (819 selector miss → 0×0
     canvas → 0xC0000094), leaving the mode switched [PROVEN-LOCAL]. Whatever mtgfix does
     to the child in windowed mode, the test must assume the child *might* mode-switch,
     crash, or appear at a different size/position than the parent, and must re-acquire
     window rects from scratch after the spawn (never reuse parent geometry). Record
     displays before, check/restore after, exactly as the Dec 11 harness does.
6. **Name entry**: the 1997 manual goes face → game begins, but Duels-era sources describe
   naming the character after creating the look, and forum reports mention an "Enter Your
   Name" screen in this sequence [MANUAL-adjacent/EST, medium]. Screen layout [UNKNOWN];
   the sane blind move is: photograph, type `TESTER` (plain ASCII, no spaces), photograph
   (did glyphs appear? hash diff in the centre band), press Enter, photograph. If typing
   changed nothing, click centre-screen first (focus), retry once. If there is no name
   screen and we're already in the world, typing TESTER is mostly harmless — but note
   top-row number keys activate World Magics and letters are largely unbound in the world
   [MANUAL]; `S` unshifted should not save (save is Shift+S). Keep the name letters-only
   and avoid `Y/N` first letters in case a yes/no prompt is up. `TESTER` is fine.
7. **World entry**: character centred in the "Big Window" scrolling view; status boxes
   (gold/food/life/cards) under it; Deck/Map/Clues/Status painted buttons to the left;
   mana stones + World Magic icons at the bottom [MANUAL]. Starting position is
   randomised per game (near a village, by repute) [EST]. **Nothing about the world
   screen's exact geometry is measured** — run 1's screenshot is the deliverable.
   Immediate safety move on arrival: press **F2 (map) or F5 (status)** — function-key
   screens pause the game [MANUAL] — photograph, Esc/click out. Actually first just
   photograph the world untouched for ~2 s (creatures move in real time; an encounter in
   the first seconds is possible but unlikely [EST]), then do the F-key tour, which is
   high-value, low-risk coverage: **F1 deck screen, F2 map, F3 city info, F4 clues,
   F5 status, F6 wizard stats** (F6 from the v3.0 readme's mini-menu list) [MANUAL].
   How to *leave* each screen is [UNKNOWN] per screen: try Esc first, then Enter, then a
   click on a likely Done area (deck screen: rightmost of the small buttons near the
   bottom of the deck area, or right-click → Done [MANUAL]). Photograph before/after each
   exit attempt; if a screen won't close in 3 attempts, stop the tour, keep the evidence,
   and go to cleanup — do not keep poking a paused game for ten minutes.
   Order matters: do **F5/F2 first** (probably simple dismissals), **F1 deck last** (most
   complex exit, and it exercises deckdll inside the campaign — valuable, but the most
   likely place to get stuck).
8. **Movement**: numpad directions per the manual (8/2/4/6 cardinals, 7/9/1/3 diagonals;
   the diagram in the OCR is mangled, and whether **5 = stop** is [EST, likely]);
   arrow keys also reported by walkthroughs; v3.0 readme adds mouse movement (click in
   the direction to move, click the top half of your character to stop) [MANUAL].
   Character **keeps moving until stopped or blocked** [MANUAL/walkthrough] — so movement
   tests must be short and always paired with a stop attempt. Blind protocol:
   screenshot → NumPad6 → wait 1.5 s → screenshot (world should have scrolled: big hash
   diff in the centre) → NumPad5 → wait 0.5 s → screenshot ×2 1 s apart (should now be
   near-identical except creature animation) → repeat once in another direction
   (NumPad8). If numpad does nothing, try arrows; if neither, try a mouse click right of
   centre. Log which input actually moved the world — that answer matters for the campaign test.
   **Encounter risk is real**: walking can trigger a creature dialog (duel / pay / riddle
   options [MANUAL]) or enter a village. Keep total walking under ~6 seconds, and if a
   wholesale screen change happens that isn't scrolling, photograph, try **N**, then Esc,
   then stop moving and proceed to save if the world is back; if we're in a duel or town,
   that's actually great evidence — photograph thoroughly, then exit via CloseMainWindow
   rather than trying to play out blind. Note yes/no prompts in this game may accept
   **Y/N keys** even where buttons are painted (forum reports; [EST]).
   NumLock state: SendInput with `VK_NUMPAD6` etc. sends the numpad VK regardless, but a
   1997 game reading `WM_KEYDOWN` VKs vs scan codes may behave differently with NumLock
   off [EST]. Log NumLock state; don't toggle the keyboard state without restoring it.
9. **Save**: **Shift+S** anywhere in the world → click a save spot → must type a name →
   returns to game; Esc cancels a slot selection [MANUAL]. Slot count/layout [UNKNOWN]
   (a list of slots is likely [EST]). Blind protocol: Shift+S, photograph, dump window
   tree (slots might be child windows!), click the first plausible slot candidate
   (upper area of any list-like region; run 1 guess, logged), type `DEEPTEST1`, Enter,
   photograph. **Verification is on disk, not on screen**: snapshot `SaveGame\` (and game
   folder) file list+hashes before, diff after. A new/changed save file is the pass
   criterion; a pretty screenshot is not. If no file appears, try one more slot candidate,
   then give up gracefully with the screenshots — run 2 will know the layout.
   Also note Resume Game implies an autosave/current-game file may be written on exit or
   periodically [EST]; the before/after folder diff will reveal it either way.
10. **Quit**: manual path is Esc → Yes [MANUAL], and Y may work [EST]. But
    **CloseMainWindow is proven** on this exe (menu, Dec 11) and doesn't depend on finding
    a painted Yes. Recommended: try the *real* path once for evidence (Esc, photograph the
    prompt — that's a screen we want on record — press Y, wait 3 s), and if the process is
    still alive, CloseMainWindow, then the kill ladder (§4.8). Log which one actually
    exited and the exit code.
11. **Load**: relaunch campaign, menu should now have Load/Resume enabled (photograph —
    compare against run-start menu hash; the labels brightening is itself a check).
    Click **Load Saved Game (0.52, 0.73)** [measured label, PROVEN-LOCAL geometry],
    photograph the slot screen, click the same slot candidate used for saving, photograph.
    Pass = world screen returns (hash very different from menu, similar *structure* to the
    pre-quit world shot; exact hash won't match — creatures/time move). If Load's slots
    defeat us, try **Resume Game (0.49, 0.82)** as the fallback path and say so in the
    report. Then quit again via the proven route.

**Campaign confidence overall:** menu→difficulty→color high; FaceMaker spawn high, its UI
low (the single biggest unknown); name medium; world/F-keys/movement medium (manual is
clear, geometry unseen); save/load medium-low blind on run 1, high on run 2.

### 1.2 Duel shell → Solo Duel vs AI → pass turns

1. **Shell**: five spheres down the left — Duel, Tools, World, Help, Player — measured
   Dec 11 (§3) [PROVEN-LOCAL]. Clicking a sphere lists its activities upper-right;
   selecting an activity shows its options in the larger area below; clicking the sphere
   again deselects [MANUAL]. World is a *double*-click to launch Shandalar [MANUAL] — the
   test should not touch World (campaign is launched directly), Help (WinHelp archaeology),
   or Player (screen-name editing writes profile data) beyond, at most, a single-click
   photograph of each activity list. Even that: single clicks only, photograph, click
   Duel to come back. Cheap, useful coverage [EST that it's safe; Player single-click
   should only list activities].
2. **Duel sphere → Solo Duel**: Duel contains Solo Duel, Gauntlet, Duel Opponent
   (multiplayer — never click it) [MANUAL]. The activity rows are probably those
   BUTTON/STATIC children [EST]. Protocol: click Duel (0.155, 0.162), wait, **dump child
   tree with texts**, photograph. If a child says "Solo Duel" (or similar), click its rect
   centre — deterministic. If texts are empty (owner-drawn), click the topmost visible
   activity row [EST: Solo Duel listed first] and photograph what the options panel shows.
3. **Options → Start Match**: set nothing; defaults should have a player deck and an AI
   opponent/deck preselected (October runs reached e.g. Witch Slayer vs Baron Leckba,
   Darkfall vs Coranna Conjurer, Ape Lord vs Kobold Madness — pairings varied, so defaults
   may be random or remembered from registry settings like `PlayerDeck`) [PROVEN-LOCAL
   that defaults suffice; UNKNOWN which pairing]. "Start Match" is the button name
   [MANUAL]; position [UNKNOWN]. Child-text search first ("Start"), then visible BUTTON
   children in the lower panel, then estimated lower-right-of-panel candidates. This is
   the duel path's FaceMaker-equivalent unknown, but with better odds: this exe demonstrably
   uses real BUTTONs.
   Caution: options may include ante/match-length toggles; clicking random panel buttons
   could open a deck-selection list or a file dialog. One click at a time, photograph,
   and if a `#32770` dialog appears, Esc it and mark that candidate bad.
4. **Coin toss → ante → opening hand → start**: October sequence was coin toss, ante,
   seven-card opening hand, a "Start the duel" input, then main phase [PROVEN-LOCAL].
   Mulligan is only offered on no-land/all-land hands (5th-edition rules) [MANUAL], so it
   usually won't appear; ante/mulligan windows are floating and movable [MANUAL].
   Blind protocol: after Start Match, loop up to ~6 times: photograph, dump windows,
   press **Enter** (Done/sole-button advance is plausible [EST]), wait 1 s; stop when the
   screen stops changing wholesale or a hand/board is evident from window classes.
   If Enter does nothing on a coin-toss/ante screen, try Space, then a centre click, then
   a click on any new BUTTON child. Coin toss may ask play-or-draw if we win it [MANUAL
   implies a choice] — Enter/centre-click will pick *something* legal; we don't care what.
5. **Passing turns — the good news**: the manual documents keyboard equivalents for the
   Situation Bar: **Enter = Done, Esc = Cancel, Space = the sole button when there's only
   one** [MANUAL]. Done advances until a Stop, a required decision, or a fast-effect
   opportunity. So a passive duel is mostly: **Enter, wait, repeat** — the AI plays, we
   do nothing, we eventually lose, which is a perfectly good engine test (October's
   natural loss 20→0 was played by a human-ish driver; a passive loss still exercises AI,
   combat, damage, result screen).
   **The stall points, honestly:**
   - **Discard**: draw to 8 with no plays ⇒ discard phase requires clicking a hand card
     [MANUAL]. Enter will not satisfy it. Detection: screen hash unchanged after 3 Enters
     spaced 800 ms. Remedy: click a card in the hand window — if the hand is a child/
     top-level window (likely [EST]), click at fractions across its rect (e.g. 0.5,0.5,
     then 0.3/0.7); if not findable, the hand floats over the player's (lower) territory
     [MANUAL] — estimated candidates in the lower-centre, logged as guesses. One click,
     photograph, resume Enter loop. Risk: clicking a highlighted card in main phase starts
     casting it (mana prompt) — **Esc = Cancel** backs out [MANUAL]. So the stall remedy
     is: click candidate → if screen changed a little, press Esc → Enter. In discard, the
     click discards and Esc is a no-op-ish; in main, Esc cancels the cast. [EST, sound
     reasoning, unverified in this build.]
   - **Blocking/attackers**: Done with no blockers declared should be legal [MANUAL-ish].
   - **Targeted AI spells / choices** (e.g. "choose a card to discard," damage prevention
     windows): may require a click. Same stall remedy.
   - **AI think time**: 1997 AI on a 14900K should be fast, but animations/sound may pace
     it. Don't hammer Enter at 10 Hz; 700–1000 ms cadence, and only count a "stall" when
     the hash is stable *and* no window-tree change occurred.
   - Cap the duel at e.g. 240 Enters / 6 minutes. Photograph every ~10 Enters and on every
     wholesale change, not every Enter (report size).
6. **End of duel**: result information, click OK to move on [MANUAL, Gauntlet wording;
   solo similar EST]; "See Next Draws" may show upcoming cards. Enter first, then OK-ish
   BUTTON child, then centre click. Match play may offer another duel (best-of) — we want
   *out*: Esc / decline candidates, and if a new coin toss starts anyway, that's fine,
   concede or close. **Concede** exists on the territory right-click mini-menu with a
   confirmation [MANUAL] — a painted mini-menu at cursor position is actually
   semi-deterministic (menu appears where you right-clicked), but item order/offsets are
   [UNKNOWN]; don't rely on it. Exit route of record: CloseMainWindow (proven on shell;
   mid-duel it may prompt to save/confirm [UNKNOWN] — photograph any dialog, try N/Esc/
   Enter in that order… careful: Enter on "Save game?" might open the file dialog; Esc
   closes that too).
7. **Optional duel save test** (only if the duel is reached cleanly and time remains):
   right-click territory → Save Game is mini-menu-only per manual [MANUAL], offsets
   unknown — skip in run 1. October already proved duel save/load in this engine; the
   campaign save is the unproven one. Don't spend run-1 luck here.

**Duel confidence:** shell high; Solo Duel selection medium-high (child windows); Start
Match medium; coin/ante/start medium; Enter-pass loop medium-high with the discard remedy;
clean exit medium (CloseMainWindow + kill ladder always works eventually).

### 1.3 Deck builder → browse/scroll

Already the prettiest result of Dec 11: it opens, renders, alphabetical collection
(Abomination first), showcase left, deck surface centre/right, filter row, collection
strip bottom [PROVEN-LOCAL, screenshot 013]. Layout per manual matches: showcase shows
whatever the cursor hovers; collection has a scrollbar at its bottom; **typing the first
four letters of a card name jumps to it**; double-click or drag moves a card between
collection and deck; filter buttons toggle; right-click mini-menus [MANUAL].

Blind protocol (all low-risk, nothing saved):
1. Dump child tree — `MAGICDECK_HorzListClass`, `MagicFullCardClass`,
   `MAGICDECK_CardListFiltersClass`, `MAGICDECK_DeckSurfaceClass` rects make this test
   **geometry-deterministic** even at other resolutions. Use child rects, not §3 fractions,
   whenever they're non-empty.
2. **Hover test**: move cursor over the 3rd collection card, wait 600 ms, photograph —
   showcase should change from Abomination to Air Elemental (hash diff confined to
   showcase rect = clean pass).
3. **Type-to-jump**: click once on the collection strip (focus; a single click selects,
   doesn't move a card [EST]), type `ligh` (Lightning Bolt) slowly (80 ms/char),
   photograph. Then `shivan`→ actually first four letters: `shiv`. If typing does nothing,
   the strip may need keyboard focus via a click on a card first, or the feature may be
   campaign-deck-screen-only [UNKNOWN — manual describes it for the deck screen generally].
4. **Scroll**: the collection scrollbar is at the very bottom — in the Dec 11 3840×2160
   shot the cards run to ~0.97 of height and no clear scrollbar is visible (possibly
   below/clipped by the full-desktop window, or thin) [PROVEN-LOCAL observation, cause
   UNKNOWN]. Prefer: `WM_HSCROLL`/arrow keys? Arrow-key scrolling is undocumented [EST].
   Try in order, photographing each: Right arrow ×5, PageDown, mouse wheel over the strip
   (1997 code may ignore `WM_MOUSEWHEEL` [EST]), drag along the bottom edge, click at the
   strip's right end. Log what moved it. Type-to-jump, if it works, makes scrolling
   cosmetic.
5. **Filter toggle**: click one color filter in the filters child rect (e.g. at a measured
   fraction of that rect), photograph (collection should shrink/change), click it again
   to restore, photograph. Don't click filters whose right-click sub-menus we can't see —
   left clicks only.
6. **Add/remove a card (optional, valuable)**: double-click a collection card → should
   appear in the deck surface [MANUAL]; photograph; double-click it in the deck surface to
   remove [MANUAL]; photograph. Double-click timing must be real (two SendInput clicks
   ~120 ms apart at the same point). **Do not save the deck** — no Save button, no
   Ctrl+S; exit and decline any "save changes?" prompt (N, then Esc). If the prompt
   defeats us, kill ladder; an unsaved deck in a killed process changes nothing on disk.
   Verify with the folder diff that no `.dck` appeared.
7. Exit: CloseMainWindow (proven Dec 11), handle prompt as above.

**Deck confidence:** high for open/hover/filters; medium for type-jump/scroll/add-remove;
exit high.

---

## 2. Keyboard map vs mouse-only

| Context | Key | Action | Source |
|---|---|---|---|
| World | Numpad 1–9 (not 5) | Move in that direction, keeps moving | [MANUAL] |
| World | Numpad 5 | Stop (inferred from diagram) | [EST] |
| World | Arrows | Move (walkthroughs; manual says numpad) | [EST/medium] |
| World | **Shift+S** | Save screen | [MANUAL] |
| World | **Esc** | Quit prompt (Yes/No); also cancels save-slot pick | [MANUAL] |
| World | F1 / F2 / F3 / F4 / F5 / F6 | Deck / Map / Cities / Clues / Status / Wizard stats; game pauses | [MANUAL]+readme |
| World | Top-row digits | Activate World Magics (avoid in test!) | [MANUAL] |
| World | Right-click Big Window | Mini-menu: Save/Quit/Deck/Map/Cities/Clues/Stats/Wiz stats | [MANUAL readme] |
| Prompts | Y / N | Yes/no answers (reported; not in manual text we have) | [EST/medium] |
| Duel | **Enter** | Done | [MANUAL] |
| Duel | **Esc** | Cancel | [MANUAL] |
| Duel | **Space** | Sole Situation Bar button | [MANUAL] |
| Duel | Right-click territory | Mini-menu: Done/Cancel/Concede/Save Game/Options/Help/… | [MANUAL] |
| FaceMaker | Esc | On final-look screen: back to editing (avoid!) | [MANUAL] |
| Deck | First 4 letters of a name | Jump collection to that card | [MANUAL] |
| Deck | Shift+double-click | Move multiple copies (readme; avoid in test) | [MANUAL] |
| Any | Alt+F4 | **Did not close the game** in one Oct run (Help appeared) — don't use as exit | [PROVEN-LOCAL] |

**Mouse-only (no known keys):** campaign main menu, difficulty, color, all of FaceMaker,
save-slot picking, shell spheres/activities/Start Match, coin-toss choice (probably),
card selection/discard/blocking, phase bar, deck filters/drag, mini-menus. Assume no
mnemonics, no Tab order worth trusting, no Enter-to-activate on painted menus [EST].
F-keys in the duel/shell: undocumented — don't press F1 in magic.exe (Help risk).

---

## 3. Positions (fractions of the window rect; x right, y down)

Measured = Dec 11 screenshots and/or Oct clicks. Everything else is labelled.

**Campaign main menu** [PROVEN-LOCAL, shot 009, 1792×1344; Oct click agrees]
- Start New Game **(0.50, 0.65)** · Load Saved Game **(0.52, 0.73)** ·
  Resume Game **(0.49, 0.82)** · Exit **(0.39, 0.90)**. Labels are wide; ±0.05 x is safe.

**Difficulty** — Apprentice **(0.598, 0.242)** [PROVEN-LOCAL single Oct click, 800×600].
Other levels [UNKNOWN]; presumably a list/arrangement of four — photograph, don't guess.

**Color** — Green **(0.251, 0.652)** [PROVEN-LOCAL single Oct click]. Others [UNKNOWN].

**FaceMaker** — portrait top-left, button group immediately right of it, variation windows
elsewhere [MANUAL]. Coordinates [UNKNOWN]. Run-1 candidate region for Save:
x 0.30–0.55, y 0.05–0.35 [EST], only after child-window enumeration fails, with the
Leave-detection/restart logic of §1.1.5. Final-look screen: click (0.50, 0.50) [EST].

**Name screen** — [UNKNOWN]. Type blind; fallback click (0.50, 0.50) then type.

**World** — Big Window centre, buttons left, status below [MANUAL]; exact rects [UNKNOWN].
Character is always centre of the Big Window, *not* necessarily centre of the screen —
don't click (0.5,0.5) expecting the character until run 1 measures it.

**Save/load slots** — [UNKNOWN]. Run 1: child tree first, then upper-list candidates.

**Shell spheres** [PROVEN-LOCAL, shot 005, 3838×2160 — note: full-desktop window, so these
fractions are of a 16:9 window containing 4:3-era art; they will *not* transfer to a
different window aspect. Re-measure from the actual rect + screenshot if presentation
changes.]
- Duel **(0.155, 0.162)** · Tools **(0.111, 0.332)** · World **(0.097, 0.505)** ·
  Help **(0.112, 0.687)** · Player **(0.157, 0.857)** · painted Close ✕ (0.976, 0.031),
  with minimise/restore-ish buttons just left of it. Spheres are large (~0.12 wide);
  centres are forgiving. Prefer CloseMainWindow over the painted ✕.

**Solo Duel panel / Start Match / coin / ante / duel table** — [UNKNOWN] geometry.
Manual layout (Standard): opponent territory top, yours bottom, Situation Bar between
them (it moves to stay visible — never click it by coordinates; use Enter/Esc/Space),
Phase Bar vertical just left of the territories, Showcase centre-left, libraries/
graveyards/life registers around it, hand floating over your territory [MANUAL].

**Deck builder** [PROVEN-LOCAL, shot 013, 3840×2160; prefer child rects at runtime]
- "New Deck" title (0.16, 0.09) · showcase card centre (0.16, 0.40) ·
  filter row y ≈ **0.71** (buttons span x ~0.01–0.76) · collection strip y ≈ **0.86**,
  cards at x ≈ 0.07, 0.20, 0.34, 0.47, 0.60, 0.73, 0.86, 0.97 (8 visible, ~0.13 pitch) ·
  deck surface x 0.32–1.00, y 0.01–0.68 (empty patterned area).

---

## 4. Automation engineering (1997 GDI/palette game on Win11, CRD, 175% DPI)

### 4.1 Process/DPI posture of the test script
Keep the Dec 11 harness posture: **per-monitor-v2 aware** script, so `GetWindowRect`,
screenshots, and cursor coordinates are all *physical* pixels, and the game stays
unaware/virtualised. One coordinate system in the script (physical), fractions as the
portable layer, conversion in exactly one function. Never mix: the classic failure is
computing a point from a logical rect and feeding it to a physical API (Nov 20's 1.25×
input offset in a clipped fullscreen configuration is this bug wearing a trench coat).

### 4.2 SendInput vs PostMessage — use SendInput, keep PostMessage as a logged fallback
- **SendInput (recommended primary):** real input through the normal path; Windows
  virtualises coordinates for the unaware target, hover/`WM_MOUSEMOVE` happens, focus
  behaves, double-clicks and drags are genuine, and it works identically on painted
  canvas, child BUTTONs, and common dialogs. Costs: needs the target foreground and the
  desktop unlocked/interactive; moves the actual cursor; CRD viewer input can fight it.
- **PostMessage `WM_LBUTTONDOWN/UP`:** no focus/cursor needed, but (a) lParam client
  coordinates for a DPI-unaware target from an aware sender are a trap — posted mouse
  messages are not reliably transformed the way real input is, so you'd likely need
  *logical* client coords (physical ÷ 1.75 here) and would have to verify empirically
  per exe; (b) no hover, so hover-highlight menus (difficulty/color per manual) and
  showcase-on-hover may not trigger; (c) games that poll `GetCursorPos`/`GetAsyncKeyState`
  or use `SetCapture` drags can ignore or mishandle it; (d) `WM_KEYDOWN` posting skips
  keyboard layout/translation unless you also post `WM_CHAR` correctly. Verdict: only as
  a fallback for a *specific* click that SendInput demonstrably can't land (e.g. a window
  that won't come foreground), and log it loudly. For child BUTTONs, `BM_CLICK`/
  `WM_COMMAND` is another fallback — but a real click on the rect centre is more faithful
  evidence that a human could do it, which is the point of the test.
- Keyboard: SendInput with VK + scan code (`MapVirtualKey`), key-down/up pairs, ~40–80 ms
  dwell. For typed text, `KEYEVENTF_UNICODE` is layout-proof for ASCII names; for game
  keys (numpad, F-keys, Shift+S) use real VKs — 1997 code likely switches on VK in
  `WM_KEYDOWN`. Shift+S: Shift down, S down/up, Shift up, as one SendInput batch.

### 4.3 Coordinates and the DPI traps, concretely
- Point = `windowRect.left + fx*(width-1)`, same for y, from a **fresh** `GetWindowRect`
  immediately before the click (windows move: centring, mode switches, CRD resize).
- Campaign windowed: 1792×1344 physical for a 1024×768 logical game. A fraction click is
  correct in both worlds; an absolute "1024-era" pixel is not. If a future build presents
  the campaign at a different scale or with a backdrop/letterbox, fractions of the *window*
  break if the game image no longer fills the window — so log window size with every click
  and assert expected aspect (4:3 campaign) before trusting fractions. If aspect is off,
  photograph and bail out of that phase rather than clicking into a letterbox.
- Shell/deck fill a 16:9 desktop with stretched/anchored 4:3-era layouts; their fractions
  are test-PC-specific. Child rects are the portable answer there.
- Fullscreen campaign (1024×768 real mode): fractions still work, but screenshots, CRD
  scaling, and the second monitor all get weirder, and a crash can strand the mode.
  **Run the deep test windowed.** Fullscreen gets one short menu→Exit sanity pass at the
  end, if at all; fullscreen polish is a later, separate test.
- Multi-monitor: game on primary (0,0)–(3840,2160); SendInput absolute coords need
  `MOUSEEVENTF_VIRTUALDESK` normalisation over the 7680×2160 virtual desktop, or simpler:
  `SetCursorPos(x,y)` (physical, virtual-desktop aware) then SendInput buttons only.
  That sidesteps the 0–65535 normalisation arithmetic entirely. Verify with
  `GetCursorPos` after setting; if it didn't land (CRD weirdness, UIPI), log and retry once.

### 4.4 Foreground, focus, and Chrome Remote Desktop
- CRD gives a real interactive console session (not session 0, not a locked RDP-style
  disconnect while connected), so SendInput/SetCursorPos/screenshots all work — *while
  the session is connected and unlocked*. Failure modes to design for: the user disconnects
  or the host locks mid-run (input goes nowhere, screenshots go black/lock-screen),
  CRD resizes the host display to match the viewer (geometry changes under us), and the
  viewer's own mouse movements fight the script's cursor.
- Mitigations: opening screen tells the tester plainly "hands off mouse/keyboard, don't
  disconnect, ~N minutes, press [abort] to stop"; check `GetForegroundWindow` belongs to
  the target pid before every input burst; re-check display modes at each phase boundary
  and abort the phase (not the run) if geometry changed unexpectedly; detect a locked/
  black desktop (screenshot near-uniform + foreground is not ours) and pause-and-log
  rather than clicking blind into a lock screen.
- Foreground rules: a background script often can't `SetForegroundWindow` at will
  (foreground lock). We launch the game, so it should come up foreground; child processes
  (FaceMaker) usually do too. If focus is lost: `AllowSetForegroundWindow` isn't ours to
  grant ourselves — practical ladder: click the window's title/centre-safe area (a click
  *is* activation, but on a painted menu a centre click might activate a control — use a
  known-inert corner, e.g. campaign (0.05,0.05)), then `SetForegroundWindow` +
  `BringWindowToTop`, then `AttachThreadInput` trick as last resort. Log which worked.
  Keep the harness console minimised or on the second monitor so it never covers the game
  or steals focus back (Dec 11 harness already worries about this; keep that behaviour).
- Notifications/Defender/other apps: a toast over the game can eat a click. Can't fully
  prevent; the photograph-before/after + "did the expected change happen?" check catches it.

### 4.5 Timing
1997 GDI on modern hardware is fast, but palette realisation, sound init, CD-era asset
loads, AI, and animations are not instant, and some code may be timer-paced.
- After launch/spawn: wait for window + 1.5 s settle + hash-stable check (below), cap 20 s.
- Hover before click: move, 250–400 ms, click. Click dwell 60–100 ms. After a
  screen-changing click: poll hash every 300 ms until changed-then-stable, cap 8 s.
- Typing: 80 ms/char. Enter-pass loop: 700–1000 ms. Double-click: ~120 ms between clicks
  (well inside the system double-click time; don't change system settings).
- Never fixed-sleep 10 s "to be safe" everywhere — poll with caps, and log actual waits.
  Total run target: 10–18 minutes, hard cap ~25, per-phase caps so one stuck screen
  can't eat the evening.

### 4.6 Detecting screen changes without OCR
- Capture the **window rect** (not full screen) via the existing harness screenshot path;
  also keep full-monitor shots at phase boundaries for context.
- Reduce to a small grayscale grid (e.g. 64×48), compute mean absolute difference vs the
  previous capture and vs named reference captures taken *this run* (menu, world, etc.).
  Thresholds [EST, tune from run 1]: <0.5% = unchanged; 0.5–8% = local change (hover,
  portrait, a card); >8–15% = new screen. Exact-hash equality is too strict (cursor,
  animation, palette dither, creature movement, clock in taskbar if included).
- Exclude/ignore: move the cursor to a corner before "state" captures (cursor is usually
  not in BitBlt captures, but the game's own painted cursor/highlight may be), and crop
  inside the window by a few pixels.
- Region hashes where it matters: showcase rect (deck hover), centre band (name typing),
  Big Window-ish centre (movement). This is the justified extent of "pixel sampling" —
  *change detection*, not reading text. No OCR dependency, no template images shipped.
- Animation caveat: the world and possibly menus animate (water, creatures, crystal ball
  after duels). "Stable" should mean "diff below the new-screen threshold for two
  consecutive polls," not "identical."

### 4.7 Child processes, modal dialogs, unexpected windows
- Track the process tree from the launcher pid (Dec 11 harness already tracks descendants);
  poll for new pids (FaceMaker, possibly tutorial/video helpers — never launch those) and
  new top-level windows every 250 ms during transitions.
- Parent blocked in `_P_WAIT` won't pump messages: Windows may ghost the campaign window
  ("Not Responding" white-out) if we click it while FaceMaker runs. **Never click the
  parent while a child is alive.** Screenshots of a ghosted window are also misleading —
  photograph the child.
- Modal common dialogs (`#32770`): drive by keyboard (type filename, Enter; Esc to cancel).
  Assertion/message boxes from the game (1997 assert dialogs are a known species here):
  photograph, dump text via child STATICs if present (free error message!), then Enter/Esc
  once, and treat the phase as failed-but-documented. Windows crash dialogs (WerFault):
  photograph, don't click "debug," close/kill, collect crash records as Dec 11 does.
- Any window we didn't expect: photograph + tree dump *before* touching it. That ordering
  is the difference between evidence and anecdote.

### 4.8 Safe abort, kill ladder, display restore
- **Tester abort**: a clearly advertised hotkey the game doesn't use (e.g. F12 via
  `RegisterHotKey`, or Ctrl+Alt+Q) plus "close the console" as the crude option; also an
  abort-file check between steps. On abort: stop input immediately, still run cleanup.
- **Kill ladder per phase**: in-game exit if known → `CloseMainWindow`/`WM_CLOSE` (5 s) →
  `WM_CLOSE` to child first if a child is alive → `TerminateProcess` child, then game,
  then launcher if it lingers. Never kill by name alone — only pids in our tracked tree,
  so we can't nuke a copy the user opened themselves.
- **Display restore**: reuse the Dec 11 harness machinery verbatim in spirit — record all
  displays (mode, position, primary) at start, check after every phase and at the end,
  stage+apply restore, verify, and print the manual fix if it fails. FaceMaker and any
  fullscreen pass are the risk points. Cleanup must run on abort, crash, and timeout —
  `finally`, not best-effort at the end of the happy path.
- **Data safety**: snapshot game-folder file list/hashes before (Dec 11 already does);
  back up any pre-existing `SaveGame\`, profile (`player.scn`-type files), and faces to
  the report folder before driving, because a new game + save *will* write, and Player/
  profile writes are possible in the shell. Report exactly what changed. The test writes
  only through the game's own UI — no direct edits to game files, saves, or registry.

---

## 5. Pragmatic script design

### 5.1 Shape
One script, phases, each phase: *preconditions → steps → evidence → verdict → cleanup*,
and a phase failure never skips cleanup or (where sensible) later phases.

```
Phase 0  Preflight: displays recorded, folder snapshot+backup, DPI/geometry asserts,
         hands-off countdown (10 s, abortable), abort hotkey armed.
Phase 1  Deck builder (highest confidence first; proves input pipeline end-to-end:
         hover, typing, double-click, child rects — if THIS fails, input is broken and
         later phases would only produce noise).
Phase 2  Campaign new game → FaceMaker → name → world → F-key tour → movement →
         save → quit. (The main event; restart-budget for FaceMaker Leave accidents.)
Phase 3  Campaign load (or Resume fallback) → quit. Skipped cleanly if no save file.
Phase 4  Duel shell → Solo Duel → Start Match → coin/ante → Enter-pass duel → result/exit.
Phase 5  Optional short fullscreen campaign menu sanity (only if 1–4 clean and time left).
Phase 6  Restore displays, folder diff, summary with per-step verdicts, zip.
```

Deck first is deliberate: it's the input-pipeline canary. Campaign before duel because
campaign is the critical unknown and the tester's patience/CRD session is freshest;
the duel engine is already October-proven in substance.

### 5.2 Step primitives (the whole script is these, composed)
- `Snap(name)` — window + (sometimes) monitor screenshot, grid-hash, log.
- `Tree(pid)` — full window/child dump with texts/rects; returns objects to click.
- `ClickFrac(win, fx, fy, why)` / `ClickRect(rect, why)` / `ClickChild(class|text, why)` —
  fresh rect, foreground check, hover, click, log physical+fractional+why.
- `Key(...)`, `Type(text)`, `WaitChange(refHash, cap)`, `WaitWindow(pred, cap)`,
  `WaitProcessExit(pid, cap)`.
- `Expect(name, condition)` — records PASS/FAIL/UNKNOWN with evidence pointers; UNKNOWN
  is a first-class verdict, not a failure to hide.
- `TryCandidates(list, successTest, cap)` — the exploratory engine: one candidate at a
  time, photograph before/after, classify result (success / local change / nothing /
  bad-and-recover), remember bad candidates, stop at cap. Used for FaceMaker Save,
  Start Match, save slots, discard clicks — with *small, human-chosen* candidate lists,
  never a blind grid sweep over a whole screen.

### 5.3 Deterministic vs exploratory, honestly sorted
**Deterministic (assert hard):** launches, window class/title/size, campaign menu clicks,
difficulty/color clicks (single-observation but measured), FaceMaker *spawn detection*,
deck open/hover/filter via child rects, F-key *opening* screens (hash change), Shift+S
opening *something*, shell sphere clicks, Enter advancing a duel *at least sometimes*,
CloseMainWindow/kill/display-restore, folder diffs.
**Exploratory (screenshot-and-continue, verdict UNKNOWN if unresolved):** FaceMaker Save
(if no child buttons), name screen, F-key screen exits, movement input method, save/load
slot picks, Solo Duel row + Start Match (if no child texts), coin/ante advance, discard
remedy, duel result dismissal, deck type-jump/scroll method.
**Decision points use, in order:** process appearance/exit → window class/title/tree
changes → child texts → on-disk file diffs → hash-diff magnitude/region. Pixel *content*
recognition (OCR, templates, colour matching) is not needed for run 1 and probably not
run 2; the only pixel work is change detection (§4.6).

### 5.4 What run 1 must bring home even if everything goes wrong
Screenshots of: difficulty, color, **FaceMaker**, final-look, name, **world**, each F-key
screen reached, save screen, quit prompt, load screen, Duel activity list, Solo Duel
options, coin/ante, duel table (several), result, deck after each trick. Plus: window-tree
dump at every one of those moments, click log with fractions and outcomes, mtgfix logs,
folder diff, display check. With that, run 2 is a deterministic script written from
measurements — which is the actual goal. Frame it that way: run 1 is the robot
taking photographs and trying its best, not a pass/fail exam.

### 5.5 Risks and non-goals
- Randomness: starting position/deck, AI pairing, coin toss, hands, encounters. The test
  asserts *transitions*, never specific cards/places/outcomes (losing the duel is success).
- Sound: can't be verified by screenshot; at most log audio-device activity if trivial,
  otherwise leave "did it make noise?" as one optional question for the tester — they're on CRD,
  he may not even have audio. Don't block on it.
- No tutorial/video, no multiplayer/ManaLink, no Gauntlet, no sealed/tournament, no
  shops/dungeons/quests beyond whatever movement stumbles into, no deck saving, no
  profile editing. The current scope is campaign-playable+save; this test serves that.
- If FaceMaker crashes (0xC0000094 or other) or mode-switches and strands the display:
  that's a *finding*, captured with crash records + restore, and phases 3–4 still run.

---

## Sources
Local: `reports/20261211-1104/` (SUMMARY, pc-and-displays, harness-log, screenshots
005/009/013/017, mtgfix logs for magic/shandalar/deck); `audit-2026-12-11/AUDIT-VERDICT.md`,
`repo/docs/CAMPAIGN-OBSERVATION-2026-10-16.md` (the three measured clicks),
`CAMPAIGN-FACEMAKER-HANDOFF-2026-10-16.md` (`_spawnl … /S`), `CAMPAIGN-FAMILY-BITMAPS-2026-11-20.md`
(child bitmaps, 1.25× offset), `V2-PHASE2-AUDIT-2026-10-15.md` + `AUDIT-AV-DISPATCH-2026-10-10.md`
(duel/save/load), `AUDIO-PARTIAL-2026-10-25.md` (Alt+F4); `v1/research/REGISTRY-INSTALL.md`
§4.3 (DPI per exe), `v1/SPEC.md`, `v1/STATUS.md`, `v1/harness/test-everything.ps1`
(display/screenshot machinery).
Public (factual UI info only, paraphrased; no assets, patches, or code consulted —
decompilation/fan-patch repos that surfaced in search were deliberately not opened):
1997 MicroProse manual text (archive.org `mtg_manual`), Duels of the Planeswalkers manual
and v3.0 readme (oldgamesdownload manual/readme pages), plus walkthrough/retrospective
corroboration for arrow-key movement, name entry, and Y/N prompts (Agent Palmer
retrospective; Slightly Magic forum thread; Before I Play wiki).
