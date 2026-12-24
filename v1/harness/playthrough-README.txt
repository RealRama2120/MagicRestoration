MTG RESTORATION - MARATHON PLAY BOT
====================================

RUN 6 (Dec 20, 2026) - CAST DISCIPLINE: NEVER CLICK A CARD THE
MANA CANNOT PAY FOR, AND CANCEL ANY CAST THAT DOES NOT VERIFY
Marathon run 5 (Dec 20, 17:28) proved the new senses work:
OCR-OK, three story panels dismissed, duels starting and cycling
real phases ("Main phase (before combat)" -> "(after combat)" ->
"Fast Effects?...Discard Phase"). Then the pilot clicked
PHANTASMAL TERRAIN - visibly highlighted in the stuck frame -
with ONE Swamp in play against its 2U cost (3 mana, one blue).
The game does not refuse an unpayable card: it PENDS, waiting on
mana payment and a target, and while a cast is pending the
TellUser prompt never resolves. All 12 remedies fired for ~40
beats; NONE of them cancels a pending cast. Recovery met the
same Troll Shaman and the same stall; session UNKNOWN at 5.6
minutes, zero crashes, gates held. Run 6 attacks the class:
* CAST DISCIPLINE (prevention). The card table now carries real
  mana costs (generic + coloured pips) and target kinds. On each
  turn context the bot reads the player's territory (tree child
  count = the permanent bound; OCR names the lands in play) and
  judges every hand card: a card is clicked ONLY when its cost
  is payable from the identified lands AND, for targeted
  spells, a legal target exists. Unknown cards, unpayable
  cards, unreadable mana bases and targetless targeted spells
  are NOT clicked - the pilot advances the phase instead.
  Lands and untargeted castable spells keep the run-5 order
  (lands by name first, then most expensive).
* TARGETING. After clicking a castable targeted spell, the bot
  clicks a chosen target: a land spell takes the opponent's
  first in-play card; a harmful creature spell takes the
  opponent's largest creature; a beneficial one takes our
  largest; an "any" spell takes the opponent's largest creature
  or, with none in play, the opponent's face (LifeClass).
* PENDING-CAST CANCEL (the cure, generic). A cast attempt that
  does not verify (hand count or prompt change) within 2 beats
  is cancelled on the spot: right-click the hand strip, then
  right-click the full-size card / re-click the row, each step
  verified - and the card is blacklisted for the rest of the
  duel. The same cancel is a stall remedy (after the panel and
  the generic handler, before the old ladder). A land drop that
  does not verify is only a refused land drop: logged, no
  cancel, no blacklist.
* PANEL GATING. Run 5 showed the dark message box is a
  semi-permanent fixture of guardian-duel screens (it sat
  behind a live prompt all duel). It now counts as BLOCKING
  only when no live TellUser prompt is visible, or pre-deal.
  Mid-duel with a live prompt, the handler leaves it alone.
* SELF-DIAGNOSIS. Every cast attempt is logged with the card
  name, the cost check (needed vs available) and the outcome
  (resolved / targeted / cancelled+blacklisted / land refused);
  the full cast log and totals land in SUMMARY.txt and the
  timeline. Stalls record the hand count and the last cast
  attempt by name, so a stall after a cast names its suspect.
Everything else - the v3 outcome integrity gates, the relentless
attempt loop, OCR, the generic handler, the recovery ladder -
is unchanged. If OCR is unavailable, cast gating cannot read
the board and the pilot degrades to exact run-5 behaviour, and
the summary says so.

RUN 5 (Dec 20, 2026) - IT READS THE GAME: OCR, THE STORY PANEL,
AND A GENERIC HANDLER FOR SCREENS NOBODY SCRIPTED
Marathon run 4 (Dec 20, 08:24) resumed cleanly - run 3's death had
never persisted - then stalled TWICE on the same screen in 5.1
minutes: the Troll Shaman duel table loaded (hand (6), a Swamp in
play) but the encounter NARRATIVE PANEL - a dark box with yellow
text over the table's lower centre ("...pay for the privilege...
duel this Troll Shaman") - stayed open, and the game waits for it
to be dismissed. Twelve remedies never touched it; a kill /
relaunch / Resume met the same panel; session UNKNOWN. Zero
crashes, gates held, no fake results. Marathon run 1's frames
show the same panel in the Druid duel - it is a general feature
of campaign encounter duels. Run 5 is the robustness build:
* THE STORY PANEL, DETECTED AND DISMISSED. A colour-signature
  detector samples the panel's region of the game window
  (calibrated on the real frames: panel dark 0.74 / yellow 0.16;
  mid-duel frames at most 0.36 / 0.01 - wide margins). When, and
  only when, it fires, the bot photographs the panel, OCRs its
  text into the log, clicks its centre (measured fraction
  0.528, 0.592), and verifies it cleared. It runs before the
  duel policy settles and again as stall remedy 1 - a dismissal
  is progress: the stall counter resets and no ladder remedy is
  consumed. After 3 failed dismissals the old ladder runs.
* LOCAL OCR, WINDOWS' OWN ENGINE. Windows.Media.Ocr (WinRT)
  driven from PowerShell 5.1 - on the machine already, nothing
  downloaded, nothing in the cloud. At session start the bot
  renders a test image ("SHANDALAR 12345"), OCRs it, and logs
  OCR-OK or OCR-UNAVAILABLE; the summary repeats the verdict. If
  OCR is unavailable the bot plays EXACTLY like run 4 (tree +
  pixels) and the self-diagnosis section says what it could not
  read. First live run is the shakedown for this - it has never
  executed on Windows yet.
* THE BOT READS. The player's hand strip is OCR'd every turn
  context: card NAMES (matched against a shipped table of the
  green starter pool + common Shandalar cards) steer the pilot -
  lands by name first, then the most expensive spells first; the
  game still refuses what cannot be played. Prompt/panel text is
  logged at every stall ("stalled; screen says X"). The world
  status strip (gold/food/cards/life) is OCR'd at the snapshot
  cadence; a clean read replaces the gold ESTIMATE with a gold
  READING, labelled as such everywhere it is used.
* A GENERIC OVERLAY HANDLER for screens nobody scripted. On a
  stall, at every duel start, and at encounter-resolution
  checks: screenshot (PNG) + window tree + full-window OCR, then
  ONE justified action - dismiss a detected panel, click a
  labelled word (OK / Yes / Leave / No / Concede / Flee / Duel /
  Pay - by tree text first, OCR word rect second), or a centre
  dismiss for bare narrative. Every action is logged WITH the
  OCR text that justified it. No actionable signal: the screen
  is registered as UNKNOWN with its OCR text and nothing is
  clicked. Phase transitions carry a two-signal verdict (tree +
  OCR + pixel). Recovery ladder unchanged: dismiss overlays ->
  clean exit -> relaunch+Resume -> fresh attempt; a session
  still ends only on the two-unrecoverable rule, at attempt
  level, with up to 10 attempts.
* SELF-DIAGNOSIS. SUMMARY.txt and playthrough-timeline.txt gain
  "WHAT THE BOT COULDN'T READ/HANDLE": the OCR verdict, panels
  dismissed, every unknown screen with its OCR text, and every
  hand token OCR read that the card table does not know. The
  next fix should be driven by that section, not by guesswork.
* UNCHANGED, VERIFIED BY DIFF: every v3/v4 integrity gate (a
  coin toss is never a win; won/lost only after a dealt hand and
  45 s; verified-world encounter resolution; save gating), the
  product binaries, the backup coverage, the JPEG economy (OCR
  inputs are small crops or infrequent key frames).

RUN 4 (Dec 20, 2026) - RELENTLESS, A SKILLED PILOT, AND A DECK BRAIN
Marathon run 3 (Dec 20, 07:56) proved the run-3 bookkeeping honest:
the town tour passed, encounter 1 was PAID (gold estimate 150 ->
110, exactly one toll), and encounter 2 was a real two-minute duel
logged as "ended" - no invented victory. Then the character DIED:
10 life, beaten by a Druid, killing card Grizzly Bears. The final
screenshots are the game's death screen - a skull over dark water
with the ante card beside it. The bot misread that screen as a
character-creation screen (its dark blue-green palette matches the
colour-select signature) and stopped after 2.4 minutes, per the
old contract. The directive: be relentless. Run 4 is:
* RELENTLESS ATTEMPTS. A creation-class screen inside an active
  campaign attempt IS the death screen (context decides what the
  pixels cannot). The bot photographs it (PNG), advances through
  the game-over flow, and starts a NEW campaign with the proven
  creation flow - up to 10 attempts (PLAYTHROUGH.cmd knob) inside
  the session budget (now 240 minutes by default). A dead
  character is never Resumed. The session ends on a detected
  victory, 10 dead characters, the budget, Ctrl+Alt+Q, or two
  unrecoverable hiccups. Every attempt gets a stats line in
  playthrough-timeline.txt: duration, encounters, duels by
  outcome, verified saves, legs, and a deepest-progress proxy.
* VICTORY DETECTION, BEST EFFORT AND HONEST. After every verified
  save the bot opens the F6 wizard-stats screen, photographs it,
  and scans its window-tree titles; it also scans the tree after
  every duel. Only conservative text patterns count (Arzakon plus
  a defeat word; "saved Shandalar" and kin) - a hit ends the
  session as CAMPAIGN COMPLETE, and no near-miss is ever upgraded
  to a claim. The F6 photographs are the human-checkable record.
* BACKUP FIX. Run 3's local save backups missed the root
  character sets (MAGIC*.SVE/.fce/.map) and saveDescs. All
  backups (pre-session, per-attempt, per-verified-save) now use
  one tested selector covering those plus SaveGame, ScreenNames,
  DECKS and FaceArt.
* A SKILLED PILOT. Same proven primitives, better decisions:
  - Full main phases. Run 3 sent Enter ("pass/Done") after every
    hand click, ending the main phase after the first card. Now a
    click that played a card (hand count changed) is followed by
    the next card attempt, so lands and castable spells all get
    played; the game itself refuses what cannot be played.
  - Attacks with a basis. On an attack prompt the bot counts
    visible territory cards on both sides from the tree and
    attacks with everything into an empty or smaller board, holds
    when outnumbered or even, and logs the counts it decided on.
  - Block prompts are declined (advance, no selection): judging
    "a chump block prevents lethal" needs the life total, which
    is canvas-drawn and unreadable. Run 3 clicked a hand card at
    such prompts; that is gone.
  - Mulligans stay ACCEPT: hand identities are not exposed
    (titles carry counts only), so a 0-land/7-land rule cannot be
    grounded. Logged once per duel as a known limit.
* A DECK BRAIN, AND AN HONEST LIMIT. The harness now carries a
  tested deck model: a parser for the game's .dck files, a
  main-colour choice, and a 40-card plan (17 lands, 14-17
  creatures, removal first, at most 4 copies of a card, curve
  discipline) with a diff against the current deck. It runs at
  every checkpoint (creation, after each duel, every town
  EditDeck visit) and logs its verdict. BUT the campaign editor
  cannot be driven safely today: its window tree exposes only
  the deck TOTAL (a "Stats (46 cards)" button title) - every
  card window's title is empty, the cards are canvas-drawn, and
  the live campaign deck sits inside the .SVE save, not in a
  .dck file. Per the standing rule (never guess-click in the
  editor), the bot READS the total, photographs the editor, logs
  the plan status - and skips editing. The day a readback
  channel exists (a .SVE deck parser, say), the plan and diff
  functions are the driver. Deck size today: the campaign
  starter is 46 cards; the plan target is 40.

RUN 3 (Dec 16, 2026) - WHAT CHANGED AND WHY
Marathon run 2 (Dec 14) is two results in one. THE GAME: 116.7
minutes of continuous play, ZERO crashes - long-session stability
is proven, and that verdict stands. THE BOT: its encounter
bookkeeping was fiction. The timeline declared "encounter N: duel
won" 1,453 times, ~4.7 seconds apart, while the final screenshot
shows a fresh duel still sitting at the coin-toss dialog with
hands at (0). Root cause: the duel result scan matched "you won"
against every window title, and the coin-toss dialog's own text
is "You won the coin toss." Every duel "won" itself at the toss,
the bot walked back into the same still-open encounter, and the
cycle repeated all night. It never moved a leg and never saved.
Run 3 fixes the bookkeeping, not the game:
* OUTCOME INTEGRITY. Result texts are scanned by a function that
  excludes any title mentioning the coin toss and is blind while
  a pre-deal dialog is up. "Won"/"lost" may only be declared
  after a dealt hand (Your hand N>=5 was seen) AND at least 45
  seconds of real play. A duel that exits faster, or before a
  hand is dealt, is recorded as "aborted" - a minor incident,
  never a win. A completed duel with no readable result text is
  "ended", with photographs.
* LOOP BREAKER. An encounter counts as resolved only on a
  VERIFIED world screen: the world classifier says world AND no
  duel table is open (run 2's loop hid behind an open table).
  The same encounter picture three times with no verified world
  screen between trips the breaker: photograph, pay the toll if
  offered, exit any duel table, then movement-escape legs in one
  fixed direction. Legs now count only when the world picture
  actually changes.
* SAVE GATING. Saves are attempted only on a verified world
  screen. An open encounter must resolve AND verify as world
  first (run 2's single incident was a save attempted against an
  open encounter); an open duel table defers the save. A save
  still counts only when a save file changes on disk.
* REPORT SIZE. Run 2's report was 2,916 PNG screenshots and
  10.1 GB - too big to send anywhere. Run 3 photographs in JPEG
  quality 80 by default (PNG only for key frames: menus,
  encounters, duel ends, verified saves, incidents), gates duel
  beat photos to at most one a minute, and only photographs a
  movement leg when it moved, every 10th try, or on a big change.
  Estimated report for a full 2-hour session: roughly 100-300 MB,
  hard target under 500 MB.

RUN 2 (Dec 13, 2026) - WHAT CHANGED AND WHY
Marathon run 1 toured a town end to end, resumed the campaign, took
an encounter and started the duel correctly - then "stalled". The
forensics (run 1 trees 058-072, shot 012) showed a BOT bug, not a
game bug: the policy clicked the OPPONENT's hand window as a
horizontal row for 67 beats, while the game waited politely at
"Select card to discard." Run 2 fixes the duel policy:
* the player's hand is found by its "Your hand (N)" title; the
  layout (vertical list vs horizontal row) is detected from the
  hand rect; list rows are clicked on the real card-child rects,
  and every click is verified by the hand count in the next tree;
* phases are driven by the game's own prompt window: its visible
  OK button advances a phase, and selection prompts (discard,
  target) are answered with a card click instead;
* a stall now means a beat with no count, text or picture change -
  remedies no longer burn on a live game;
* a duel that still stalls gets a clean-exit attempt, then ONE
  kill + relaunch + Resume recovery; only a second stall ends the
  session. The gold estimate can no longer print negative.

WHAT IT IS
A long-session test bot that actually PLAYS Shandalar in the test copy
for up to 4 hours (default; PLAYTHROUGH.cmd sets the minutes and the
campaign attempts, default 10).
The deep test proves the game starts and every screen works. The
marathon proves a real session holds together: travel, towns,
encounters, duels, saves, over and over, with a watchdog watching.

WHAT IT DOES
* Resumes the existing campaign (runs 4/5 saves) or creates one with
  the proven FaceMaker flow.
* Walks the world map in a rotating 8-direction sweep with
  stuck-detection; photographs the F2 map / F3 cities / F5 status
  screens on a 5-minute snapshot cadence.
* Tours the first town it enters: Buy Cards, Edit deck/Sell cards and
  Begin a Quest screens are opened and photographed - and backed out
  of. It NEVER buys or sells: no town sub-screen's controls are proven
  yet, and the bot does not gamble the campaign's gold or cards on
  unproven clicks.
* Encounters: pays the gold demand when the gold ESTIMATE says rich,
  duels otherwise. Duels are played with a basic real policy: dialogs
  answered by their button text, hand rows played top-to-bottom on
  the real card windows (verified by the hand count), the game's
  prompt button advancing phases, table-centre confirms, Enter to
  pass, a stall remedy ladder.
* Saves about every 10 minutes and before risky screens. A save counts
  ONLY when a save file changes on disk (the run-4 flow: Shift+S, slot,
  name, Enter). Every verified save is also backed up outside the game
  folder. All saves are backed up before the session starts.
* Watchdog: process liveness, window responsiveness, Windows crash
  records, launcher/DLL log tails at cleanup. Every anomaly becomes a
  graded incident (crash / softlock / visual / minor) with a
  screenshot, a window tree and a log slice in the report.

HOW IT ENDS
A detected campaign win (victory text on the wizard-stats screen or
after a duel, photographed), the time budget, ten dead characters
(each death photographed and followed by a fresh campaign), a stuck
duel (clean exit, then one kill + relaunch + Resume recovery; a
second stuck duel stops it), or two unrecoverable hiccups
(photographed - that is a finding, not a failure of the bot). Displays
are always restored; the PC is left clean; one
MTG-Playthrough-Report-*.zip lands on the Desktop.

WHAT IT WILL NOT PROVE (honest list)
* It cannot read card text or the status numbers - they are drawn on
  canvas and there is no OCR. Gold and life are estimates tracked from
  proven starting values and the bot's own actions. Duel wins/losses
  are claimed only when a result screen's window tree says so;
  otherwise a duel is recorded as "ended" with photographs.
* It is not a speedrunner and not a strategist. Castles and dungeons
  are entered and photographed opportunistically if the sweep reaches
  them, but beating all five wizards inside one session is luck, not
  a promise. The contract is coverage + stability.
* Town economies (buying/selling), quest acceptance and long duel
  strategy remain human-verified territory; the bot photographs those
  screens so a person can judge them.
* One session is one session: it raises confidence a lot, it does not
  make a hiccup mathematically impossible.

SAFETY
Test copy only (the Clean baseline is refused as a play target).
Only processes this script started are ever closed. Ctrl+Alt+Q aborts
at the next check and still cleans up. No admin, no network.
