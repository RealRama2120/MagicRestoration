# ===========================================================================
#  Magic: The Gathering (1997) Restoration - MARATHON PLAY BOT, run 6
#
#  The tester double-clicks PLAYTHROUGH.cmd, presses Enter once, and walks away
#  for up to four hours (default; -MaxMinutes knob in PLAYTHROUGH.cmd).
#  The bot actually
#  PLAYS Shandalar: it resumes the existing campaign (or creates one with
#  the proven FaceMaker flow), walks the world map in a systematic sweep,
#  tours the first village it reaches, resolves encounters (pay when the
#  gold estimate says rich, duel otherwise - duels are played with a real
#  basic policy, not Enter-mashing), saves on a ~10-minute discipline with
#  on-disk verification only, snapshots state every 5 minutes, and logs
#  every anomaly as a graded incident with photographs. It stops when the
#  time budget ends, the campaign is won, TEN characters have died (v4
#  RELENTLESS mode: a death restarts the campaign, it does not end the
#  session), or an unrecoverable hiccup is found - and any of those is a
#  RESULT, photographed with full logs, in one zip on the Desktop.
#
#  CONTRACT (honest): coverage + stability, not a guaranteed win. The bot
#  cannot read card text or the status numbers off the screen (no OCR -
#  the numbers are canvas-drawn), so gold/life are ESTIMATES tracked from
#  proven starting values and its own actions, and any screen it cannot
#  classify is photographed and reported UNKNOWN rather than guessed at.
#  It never buys or sells anything: town screens are photographed and
#  backed out of, because no town sub-screen's controls are proven yet.
#
#  WHAT THE EVIDENCE SAYS (read before changing any flow):
#   * Creation completes (Wizard-arrow -> Save -> Leave in FaceMaker,
#     Enter on the pre-filled name) and writes MAGIC*.SVE (runs 3-5).
#   * Run 5's Shift+S + F1 UNKNOWNs after movement are EXPLAINED by
#     run 5's own shot 037: the movement leg had walked INTO Celestine
#     Village - a modal town screen (Buy Cards / Edit deck-Sell cards /
#     Begin a Quest / Buy 10 food for 15 gold / Leave the village, all
#     labelled, measured below). F-keys and Shift+S do nothing there;
#     run 4 stayed in the open world and the identical Shift+S flow
#     wrote MAGIC5.SVE. The marathon save therefore classifies the
#     screen BEFORE trusting a key: village -> Leave first, encounter ->
#     resolve first, focus re-verified, and a save counts ONLY when a
#     save file changes on disk.
#   * Resume (menu fraction (0.486, 0.815)) is the route back into a
#     campaign .SVE; Load needs a named slot save. Esc at the main menu
#     QUITS the game - never sent near a menu.
#   * Duel dialogs are classified by child text (Get-DuelDialogKind):
#     ante -> click "&Start the duel"; toss-choice -> click "Play
#     first"; toss-result -> click/Enter/Space; video -> wait. Never Esc.
#   * Only processes descended from a launcher THIS script started are
#     ever closed or killed. Displays are restored in a finally block
#     no matter what. Ctrl+Alt+Q aborts at the next check.
#   * TEST COPY ONLY, same as the deep test: the InstallAudit tree is
#     the default; the Clean baseline is refused as a play target and
#     only ever read for the pristine FaceMaker restore in setup.
#   * MARATHON RUN 1 (Dec 13) LESSON, fixed in run 2: the duel policy
#     clicked the first HandClass in the tree - the OPPONENT's hand -
#     as a horizontal row. The player's hand is a VERTICAL LIST of
#     Hand Card children stacked ~26px apart (run 1 trees 058-072,
#     shot 012), and the game was in fact waiting politely at
#     "Select card to discard." Run 2 selects the hand by its
#     "Your hand (N)" title, detects the layout from the hand rect,
#     clicks real child rects row by row, verifies every click by
#     the hand count in the next tree, and drives phases through the
#     MAGIC_TellUserClass prompt (its visible Button child is the
#     phase/OK control; hidden during selection prompts). A duel
#     that still stalls gets one clean-exit attempt, then one
#     kill + relaunch + Resume recovery; only a second stall ends
#     the session. The game itself was never the bug.
#   * MARATHON RUN 2 (Dec 14) LESSON, fixed in run 3: the game ran
#     116.7 minutes with ZERO crashes (long-session stability is
#     PROVEN), but the bot declared 1,453 'duel won' results ~4.7 s
#     apart and never moved a single leg. Root cause: the duel
#     result scan matched 'you won' against every tree title, and
#     the coin-toss dialog's own static reads "You won the coin
#     toss." - every duel 'won' itself at the toss, the loop head
#     re-read the still-open encounter behind the duel table as a
#     new encounter, and the cycle repeated. Run 3: result texts
#     exclude coin-toss titles and count only after a dealt hand
#     (N>=5) plus >= 45 s of play; fast exits are 'aborted', never
#     wins. An encounter is resolved only on a VERIFIED world
#     screen (classifier + no duel table open); the same encounter
#     signature 3x without one trips a loop breaker (pay the toll,
#     then movement-escape legs). Legs count only when the world
#     picture changes. Saves are gated on the verified world
#     screen (run 2's one incident was a save attempted against an
#     open encounter). Screenshots are JPEG q80 except flagged key
#     frames - run 2's report was 2,916 PNGs and 10.1 GB.
#   * MARATHON RUN 3 (Dec 20) LESSON, fixed in run 4: the v3 gates
#     WORKED - encounter 1 paid (150 -> 110), encounter 2 was a real
#     ~2-minute duel logged honestly as 'ended'. Then the character
#     DIED (10 life, Druid, Grizzly Bears) and the session stopped:
#     the death screen (skull over dark water) classifies as
#     'colour' - its palette matches the colour-select signature -
#     so v3 logged 'unexpected creation screen' and paused. In v4 a
#     creation-class screen inside an active attempt IS death:
#     photograph it, advance through the game-over flow, and start
#     a NEW campaign (up to 10 attempts; never Resume a dead
#     character). Run 3 also proved the local save backup missed
#     the root MAGIC*.SVE/.fce/.map character sets and saveDescs;
#     v4's backups cover them (one pure selector, self-tested).
#     The pilot is upgraded too (full main phases instead of an
#     Enter after every card, a counted attack heuristic, block
#     prompts declined rather than hand-clicked) and a deck brain
#     (parser + 40-card plan) runs at every checkpoint - while the
#     editor itself is only READ (its tree exposes the deck total,
#     never card names), never guess-clicked.
#   * MARATHON RUN 4 (Dec 20) LESSON, fixed in run 5: attempt 1
#     resumed fine (run 3's death never persisted), then BOTH duels
#     stalled identically against the Troll Shaman: the table
#     loaded (hand (6), a Swamp in play) but the encounter
#     NARRATIVE PANEL - a dark box with yellow text over the
#     table's lower centre ("...pay for the privilege... duel
#     this Troll Shaman") - stayed open, and the game waits for
#     it to be dismissed. Twelve remedies never touched it; the
#     session ended UNKNOWN at 5.1 minutes. Marathon run 1's duel
#     frames show the same panel (the Druid's text) - it is a
#     general feature of campaign encounter duels. Run 5 detects
#     it by colour signature (calibrated on the real frames:
#     panel dark 0.74 / yellow 0.16 vs mid-duel <= 0.36 / <= 0.01)
#     and clicks its centre - but ONLY when the detector fires.
#   * RUN 5 IS THE ROBUSTNESS BUILD (Dec 20: "I can't keep
#     going back and forth like this... implement whatever it
#     takes to make it smarter"). The bot now READS the game with
#     Windows' own OCR engine (Windows.Media.Ocr via WinRT from
#     PowerShell 5.1 - local, no downloads, no cloud), self-tested
#     at session start and degraded honestly to run-4 behaviour
#     if unavailable: hand card NAMES drive the pilot (lands by
#     name first, then the most expensive spells), prompt and
#     panel text is logged at every stall, the world status strip
#     is read instead of estimated where OCR succeeds, a GENERIC
#     OVERLAY HANDLER (screenshot + OCR + panel detector, acting
#     on labelled words by tree text or OCR word rect) is the
#     first stall remedy and runs at every duel start and
#     encounter check, unknown screens are registered with full
#     evidence instead of ending anything, and the summary gains
#     a self-diagnosis section ("WHAT THE BOT COULDN'T
#     READ/HANDLE") so the next fix is driven by the bot's own
#     field report. All v3/v4 integrity gates are unchanged.
#   * MARATHON RUN 5 (Dec 20) LESSON, fixed in run 6: OCR-OK, the
#     panels dismissed (3), duels cycled real phases - then the
#     pilot clicked PHANTASMAL TERRAIN (cost 2U) with ONE SWAMP
#     in play. The game does not refuse an unpayable card; it
#     PENDS - waiting on mana/target forever - and no remedy in
#     the ladder cancels a pending cast. The duel hung at the
#     Discard Phase prompt for ~40 beats, twice (same Troll
#     Shaman after recovery). Run 6 is CAST DISCIPLINE + CURE:
#     the card table carries real mana costs (generic + pips)
#     and target kinds; a card is clicked only when the mana in
#     the player's territory can pay it AND a legal target
#     exists; targeted spells get a chosen target clicked; a
#     cast that does not verify within 2 beats is CANCELLED
#     (right-click the hand / the full-size card) and the card
#     is blacklisted for the duel; the story panel counts as
#     blocking only with no live prompt or pre-deal (mid-duel it
#     is a fixture, not a blocker); and every cast attempt is
#     logged with its cost check and outcome, so a stall names
#     its suspect. All v3/v4/v5 integrity gates are unchanged.
#  Windows PowerShell 5.1 compatible by construction.
# ===========================================================================
param(
    [string]$GamePath = '',
    [string]$CleanPath = 'C:\Games\Magic-DOTP-v3.0-Clean',
    [int]$MaxMinutes = 240,
    [int]$MaxAttempts = 10,
    [switch]$SelfTest,
    [switch]$NoPause
)

$ErrorActionPreference = 'Continue'

# ---------------------------------------------------------------------------
# Pure functions. No Windows, no files, no globals - these are what
# -SelfTest exercises, and the rest of the script uses exactly these.
# ---------------------------------------------------------------------------
function Get-FracPoint {
    # The ONE place fractions become pixels. Rect is physical pixels from a
    # fresh GetWindowRect; the game is DPI-unaware and Windows virtualises
    # real input consistently, so a fraction is correct in both worlds.
    # (w-1) so fraction 1.0 is the last pixel INSIDE the window, not the
    # first pixel of whatever is next to it.
    param([int]$X, [int]$Y, [int]$W, [int]$H, [double]$Fx, [double]$Fy)
    if ($W -lt 1) { $W = 1 }
    if ($H -lt 1) { $H = 1 }
    if ($Fx -lt 0) { $Fx = 0 } ; if ($Fx -gt 1) { $Fx = 1 }
    if ($Fy -lt 0) { $Fy = 0 } ; if ($Fy -gt 1) { $Fy = 1 }
    return [pscustomobject]@{
        X = [int][Math]::Round($X + $Fx * ($W - 1))
        Y = [int][Math]::Round($Y + $Fy * ($H - 1))
    }
}

function Get-GridDiff {
    # Mean absolute difference of two equal grayscale grids, as a percentage
    # of full black-to-white. -1 means "cannot compare" (missing or different
    # shapes) - callers must treat that as UNKNOWN, never as "changed".
    param($A, $B)
    if ($null -eq $A -or $null -eq $B) { return -1.0 }
    $a = @($A); $b = @($B)
    if ($a.Count -eq 0 -or $a.Count -ne $b.Count) { return -1.0 }
    $sum = 0.0
    for ($i = 0; $i -lt $a.Count; $i++) { $sum += [Math]::Abs([double]$a[$i] - [double]$b[$i]) }
    return ($sum / $a.Count) / 255.0 * 100.0
}

function Get-ChangeClass {
    # Thresholds are estimates to be tuned from run 1 (UI map 4.6): exact-hash
    # equality is too strict (animation, dither, creature movement), so
    # "unchanged" allows a little life, "local" is a hover/portrait/card, and
    # "wholesale" is a new screen.
    param([double]$Diff)
    if ($Diff -lt 0)   { return 'unknown' }
    if ($Diff -lt 0.5) { return 'none' }
    if ($Diff -lt 8.0) { return 'local' }
    return 'wholesale'
}

function Format-Diff {
    param([double]$Diff)
    if ($Diff -lt 0) { return 'diff n/a' }
    return ('diff {0:0.00}% ({1})' -f $Diff, (Get-ChangeClass $Diff))
}

function Get-RemainingSeconds {
    # Budget maths in one testable place. Negative means over budget; it is
    # deliberately NOT clamped to zero, so logs can say by how much.
    param([datetime]$Start, [datetime]$Now, [double]$CapSeconds)
    return $CapSeconds - ($Now - $Start).TotalSeconds
}

function Get-CandidateKey {
    # Stable identity for an exploratory candidate, so "that one was Leave"
    # survives a restart of the flow. Fractions rounded to 3 places; child
    # windows keyed by class+text+rounded rect, since hwnds change per launch.
    param([string]$Kind, [string]$Label, [double]$Fx = -1, [double]$Fy = -1)
    if ($Fx -ge 0) { return ('{0}|{1}|{2:0.000},{3:0.000}' -f $Kind, $Label, $Fx, $Fy) }
    return ('{0}|{1}' -f $Kind, $Label)
}

function Get-IniKeyInfo {
    # Finds "key=value" in ini lines, live or commented out with ; or #.
    # Returns Found / Commented / Value / Index. First live line wins; a
    # commented line still counts as "the knob exists in the shipped ini".
    param([string[]]$Lines, [string]$Key)
    $commented = $null
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $l = $Lines[$i]
        if ($l -match ('^\s*' + [regex]::Escape($Key) + '\s*=\s*([^;#]*?)\s*([;#].*)?$')) {
            return [pscustomobject]@{ Found = $true; Commented = $false; Value = $Matches[1].Trim(); Index = $i }
        }
        if ($null -eq $commented -and $l -match ('^\s*[;#]\s*' + [regex]::Escape($Key) + '\s*=\s*([^;#]*?)\s*([;#].*)?$')) {
            $commented = [pscustomobject]@{ Found = $true; Commented = $true; Value = $Matches[1].Trim(); Index = $i }
        }
    }
    if ($commented) { return $commented }
    return [pscustomobject]@{ Found = $false; Commented = $false; Value = ''; Index = -1 }
}

function Set-IniKeyText {
    # Returns a NEW line array with the key set live to $Value: replaces the
    # line Get-IniKeyInfo found (uncommenting it if needed), or returns $null
    # if the key is not in the file at all. We never invent keys in somebody
    # else's ini - an absent knob means the A/B is skipped, by design.
    param([string[]]$Lines, [string]$Key, [string]$Value)
    $info = Get-IniKeyInfo -Lines $Lines -Key $Key
    if (-not $info.Found) { return $null }
    $out = @($Lines)
    $out[$info.Index] = ('{0}={1}' -f $Key, $Value)
    return , $out
}

function Get-AspectVerdict {
    # Is a window rect roughly 4:3? Tolerance is wide because the duel window
    # has known minus-a-pixel quirks; 16:9 (1.778) is nowhere near either way.
    param([int]$W, [int]$H)
    if ($W -le 0 -or $H -le 0) { return 'unknown' }
    $r = [double]$W / [double]$H
    if ($r -ge 1.22 -and $r -le 1.46) { return '4:3-ish' }
    if ($r -ge 1.65 -and $r -le 1.95) { return '16:9-ish' }
    return ('other ({0:0.000})' -f $r)
}

function Get-ClassFromSamples {
    # Run-2 screen classifier, PURE so -SelfTest can pin it. Inputs are box
    # averages (R,G,B arrays) measured on the run-1 photographs at window
    # fractions: Centre=(0.50,0.50), Top=(0.50,0.05), BL=(0.05,0.95),
    # TL=(0.10,0.10). Run-1 ground truth (1792x1344 window):
    #   main menu     Centre (132,107,90) Top (181,187,198) TL (165,165,189)
    #   colour screen Centre (51,84,101)  Top (28,29,40)    TL (49,57,82)
    #   FaceMaker     Centre (78,18,14)   Top (17,4,3)      BL (50,12,9)
    # The three textures are far apart: menu sky is bright, the colour
    # screen is teal (B>G>R), the FaceMaker editor is dark red (R>>G,B).
    # Anything else (difficulty, name, world) is 'unknown' ON PURPOSE: the
    # creation walker treats unknown contextually instead of guessing.
    # RUN 4 adds $Portrait: a fifth box at (0.60,0.18), the campaign
    # ENCOUNTER portrait's maroon backdrop (FORENSICS-RUN3.md SS2,
    # measured on run 3's shot 025 and cross-checked against the name,
    # menu, colour and FaceMaker shots):
    #   encounter (99,25,28)   name (108,127,97)   menu (170,158,180)
    #   colour    (38,48,64)   FaceMaker (37,23,24)
    # Maroon is the only one with R>=60 and R beating G and B by 50+.
    param($Centre, $Top, $BL, $TL, $Portrait = $null)
    if ($null -eq $Centre -or $null -eq $Top) { return 'unknown' }
    $cr = [double]$Centre[0]; $cg = [double]$Centre[1]; $cb = [double]$Centre[2]
    if ($cr -gt ($cg + 25) -and $cr -gt ($cb + 25) -and $cr -gt 35 -and $cr -lt 160) { return 'facemaker' }
    if ($cb -gt $cg -and $cg -gt $cr) { return 'colour' }
    if ($null -ne $Portrait) {
        $pr = [double]$Portrait[0]; $pg = [double]$Portrait[1]; $pb = [double]$Portrait[2]
        if ($pr -ge 60 -and ($pr - $pg) -ge 50 -and ($pr - $pb) -ge 50) { return 'encounter' }
    }
    $tb = ([double]$Top[0] + [double]$Top[1] + [double]$Top[2]) / 3.0
    if ($tb -gt 130) { return 'menu' }
    return 'unknown'
}

function Get-DuelDialogKind {
    # Run-4 duel dialog classifier, PURE so -SelfTest can pin it. Inputs:
    # every child title found on a #32770 dialog, and the titles of its
    # VISIBLE buttons only (hidden buttons must not count - run 3's
    # toss-result dialog carries "Play first"/"Draw first" buttons that
    # are present but hidden, and treating them as choices was the trap).
    #   ante        - the ante/mulligan dialog: a visible "&Start the
    #                 duel" button, or its statics ("Your ante:") -
    #                 click the button by text.
    #   toss-choice - RUN 5: the PLAYER won the toss ("You won the coin
    #                 toss." / "Would you like to:") and its "Play first"
    #                 / "Draw first" choices are REAL, VISIBLE buttons
    #                 (run 4 tree 041: Button 168x65 at (1836,1041) and
    #                 (1836,1118) on the table, hands still (0)). Click
    #                 "Play first" BY TEXT. The discriminator against
    #                 toss-result is button VISIBILITY: run 3's result
    #                 dialog carries the same button titles but HIDDEN,
    #                 so they never reach $VisibleButtons.
    #   toss-result - "<name> won the toss" + "has chosen to draw
    #                 first." and NO visible choice: informational,
    #                 dismiss by clicking it / Enter / Space.
    #   video       - the "Start of Duel" MCI coin-toss window.
    #   unknown     - anything else: photograph, do not touch.
    param([string[]]$Titles, [string[]]$VisibleButtons)
    $t = (@($Titles) -join ' | ')
    $b = (@($VisibleButtons) -join ' | ')
    if ($b -match '(?i)start the duel' -or $t -match '(?i)your ante') { return 'ante' }
    # NB the two phrasings differ: the opponent's dialog says "<name>
    # won the toss", the player's says "You won the COIN toss." - the
    # run-5 self-test caught a 'won the toss' pattern missing the
    # player variant entirely.
    if ($t -match '(?i)won the (coin )?toss' -and $b -match '(?i)play first|draw first') { return 'toss-choice' }
    if ($t -match '(?i)won the (coin )?toss') { return 'toss-result' }
    if ($t -match '(?i)start of duel') { return 'video' }
    return 'unknown'
}

function Get-StepVerdict {
    # Run-4 verdict guard, PURE so -SelfTest can pin the run-3 bug shut:
    # a step whose target window is GONE can never PASS, however big the
    # grid diff is - run 3's phase 3 diffed the Windows desktop against
    # the campaign menu (32.42%) and called Resume a PASS after the game
    # had already exited. Window liveness is checked BEFORE any diff is
    # believed, here and at every call site.
    param([bool]$WindowAlive, [double]$Diff, [double]$PassAt = 8.0)
    if (-not $WindowAlive) { return 'FAIL' }
    if ($Diff -ge $PassAt) { return 'PASS' }
    if ($Diff -ge 0) { return 'UNKNOWN' }
    return 'UNKNOWN'
}


# ---------------------------------------------------------------------------
# MARATHON pure functions. No Windows, no files - pinned by -SelfTest.
# ---------------------------------------------------------------------------
function Get-VillageVerdict {
    # Run 5 shot 037 IS a village (Celestine Village): the sample boxes at
    # (0.60,0.18) [sky over the fields] and (0.50,0.10) [title band] read
    # (177,197,226) and (118,123,153). The open world (run 4 shot 023)
    # reads (83,78,69) and (49,54,41) at the same boxes. Bright blue-ish
    # sky + a bright title band is the village signature; the world map
    # is dark green-brown at both.
    param($Sky, $Title)
    if ($null -eq $Sky -or $null -eq $Title) { return $false }
    $skyAvg = ([double]$Sky[0] + [double]$Sky[1] + [double]$Sky[2]) / 3.0
    $titleAvg = ([double]$Title[0] + [double]$Title[1] + [double]$Title[2]) / 3.0
    return ($skyAvg -ge 150 -and [double]$Sky[2] -ge [double]$Sky[0] -and $titleAvg -ge 100)
}

function Get-SaveSlotVerdict {
    # The save/load slot screen is a warm tan panel: run 4 shot 037 centre
    # box reads (186,140,97). The world centre reads (110,108,75), the
    # village (117,105,60): only the slot screen is bright with red far
    # ahead of blue.
    param($Centre)
    if ($null -eq $Centre) { return $false }
    return ([double]$Centre[0] -ge 150 -and ([double]$Centre[0] - [double]$Centre[2]) -ge 60 -and ([double]$Centre[0] - [double]$Centre[1]) -ge 25)
}

function Get-TownButton {
    # Celestine Village, run 5 shot 037 - every button is LABELLED on the
    # photograph, fractions of the 1792x1344 window. Other towns may lay
    # out differently; the marathon photographs before trusting these.
    param([string]$Name)
    switch ($Name) {
        'BuyCards' { return @(0.263, 0.197) }
        'EditDeck' { return @(0.735, 0.197) }
        'Quest'    { return @(0.498, 0.410) }
        'Food'     { return @(0.263, 0.604) }
        'Leave'    { return @(0.735, 0.604) }
    }
    return $null
}

function Get-EncounterStrategy {
    # Pay when rich, duel otherwise. "Rich" = the gold ESTIMATE covers
    # the demand with a campaign float left over. The estimate starts at
    # the proven new-game 150 (run 3 encounter photograph) and is only
    # adjusted by the bot's own pays/duel outcomes - it is an estimate,
    # logged as one, never presented as a reading.
    param([int]$Gold, [int]$Demand)
    if ($Gold -lt 0 -or $Demand -lt 0) { return 'unknown' }
    if ($Gold -ge ($Demand + 60)) { return 'pay' }
    return 'duel'
}

function Get-DuelPolicyAction {
    # One beat of the duel policy, v2 (marathon run 2). Dialogs outrank
    # the table; a selection prompt (discard/target) outranks phase
    # advancement - run 1 wedged exactly there; hand rows are attempted
    # while any remain untried this turn; the prompt's OK button (the
    # visible Button child of MAGIC_TellUserClass) advances the phase
    # once no hand play is plausible; a stall escalates to a remedy;
    # a gone table ends the duel. Pure so the order is pinned by tests.
    param([string]$DialogKind, [bool]$HandVisible, [bool]$Stalled, [int]$StallCount, [bool]$TableGone,
          [string]$PromptKind = '', [bool]$PromptButtonVisible = $false, [bool]$RowsRemain = $true)
    if ($TableGone) { return 'done' }
    if ($DialogKind -eq 'ante') { return 'start-duel' }
    if ($DialogKind -eq 'toss-choice') { return 'play-first' }
    if ($DialogKind -eq 'toss-result') { return 'dismiss' }
    if ($DialogKind -eq 'video') { return 'wait' }
    if ($Stalled -and $StallCount -ge 3) { return 'remedy' }
    if ($PromptKind -eq 'discard' -or $PromptKind -eq 'select') { return 'select-card' }
    if ($HandVisible -and $RowsRemain) { return 'play-turn' }
    if ($PromptButtonVisible) { return 'prompt-ok' }
    if ($HandVisible) { return 'play-turn' }
    return 'pass'
}

function Get-HandCountFromTitle {
    # The player's hand window is titled "Your hand (N)"; the count in
    # the title is the bot's only verified read of the hand (run 1
    # trees). Anything else - the opponent's "Opponent (N)", the bare
    # "Your hand" of a 0-size window - is not a count: -1.
    param([string]$Title)
    if ($Title -match '^Your hand \((\d+)\)') { return [int]$Matches[1] }
    return -1
}

function Get-DuelLayout {
    # Layout from the PLAYER hand rect alone. Campaign (run 1):
    # 256x494 - tall/narrow, a vertical list. A wide/short hand rect
    # is the horizontal row layout. Both real fixtures to date are
    # lists (deep run 5 standalone: 397x705); 'row' is the honest
    # fallback for a rect that is wider than tall, never a guess
    # from which duel launched us.
    param([int]$W, [int]$H)
    if ($W -le 0 -or $H -le 0) { return 'unknown' }
    if ($H -ge $W) { return 'list' }
    return 'row'
}

function Get-HandRowStep {
    # Vertical distance between adjacent hand rows. From real child
    # tops when there are at least two (run 1: (1057-873)/7 = 26.3);
    # a single card falls back to its own height.
    param([int]$FirstY, [int]$LastY, [int]$Count, [int]$ChildH)
    if ($Count -gt 1 -and $LastY -gt $FirstY) { return ($LastY - $FirstY) / [double]($Count - 1) }
    if ($ChildH -gt 0) { return [double]$ChildH }
    return 26.0
}

function Get-HandRowClickY {
    # Click point for row Index (0 = top): the middle of the row's
    # visible strip. Hand Card children overlap - each card is 224px
    # tall but only its top ~step px show - so the click must land in
    # the strip, NOT the child centre (that is the next card down).
    param([int]$FirstY, [int]$LastY, [int]$Count, [int]$Index, [int]$ChildH)
    $step = Get-HandRowStep $FirstY $LastY $Count $ChildH
    return [int][Math]::Round($FirstY + $Index * $step + $step / 2.0)
}

function Get-DuelPromptKind {
    # MAGIC_TellUserClass's title is the game's own prompt text.
    # 'discard'/'select' mean the game is waiting for a card click;
    # 'main' is a main phase (play first, then advance); anything
    # else with text is a generic 'prompt' whose OK button advances.
    param([string]$Title)
    if (-not $Title) { return '' }
    if ($Title -match '(?i)discard') { return 'discard' }
    if ($Title -match '(?i)^select|choose|target') { return 'select' }
    if ($Title -match '(?i)main phase') { return 'main' }
    return 'prompt'
}

function Test-DuelProgress {
    # A beat made progress iff the hand count changed, the tree texts
    # (prompt/hand titles) changed, or the picture moved. Run 1 burned
    # remedies while its clicks landed on the wrong window and the
    # picture flickered; v2 counts only these three.
    param([int]$PrevCount, [int]$NowCount, [string]$PrevTexts, [string]$NowTexts, [double]$Diff)
    if ($PrevCount -ne $NowCount) { return $true }
    if ($PrevTexts -ne $NowTexts) { return $true }
    if ($Diff -ge 0.5) { return $true }
    return $false
}

function Get-GoldDisplay {
    # The timeline never prints a negative gold estimate (run 1
    # printed -1). Unknown is a word, not a number.
    param([int]$Gold)
    if ($Gold -lt 0) { return 'unknown' }
    return "$Gold"
}

function Get-DuelResultTextKind {
    # Scan tree titles for a duel RESULT. Run 2's fatal false
    # positive: the coin-toss dialog's static "You won the coin
    # toss." matched a naive 'you won' pattern, so the bot declared
    # a win ~5 seconds into every duel, 1,453 times. A title that
    # mentions the coin toss is NEVER a result, whatever else it
    # says, and no title counts while a pre-deal dialog (ante /
    # toss / video) is up. Returns 'win' / 'lose' / ''.
    param([string[]]$Titles, [string]$DialogKind = '')
    if ($DialogKind -eq 'ante' -or $DialogKind -eq 'toss-choice' -or $DialogKind -eq 'toss-result' -or $DialogKind -eq 'video') { return '' }
    $t = (@($Titles) | Where-Object { $_ -and $_ -notmatch '(?i)coin toss' }) -join ' | '
    if ($t -match '(?i)you (won|win) the duel|you have won|won the duel|opponent (lost|has been defeated)') { return 'win' }
    if ($t -match '(?i)you (lost|lose) the duel|you lost the duel|you have been defeated') { return 'lose' }
    return ''
}

function Get-DuelOutcomeVerdict {
    # Whether a duel may be REPORTED as won/lost, completed
    # ('ended'), or must be called what run 2's exits really were:
    # 'aborted'. A result counts only after a dealt hand ('Your
    # hand (N>=5)' was seen) AND a plausible minimum of real play
    # (>= 45 s). A result text without that behind it is
    # 'unverified' - remembered, never declared. A duel that exits
    # with the play criteria met but no readable result text is
    # 'ended' (completed; W/L unknown, photographs say more).
    param([string]$ResultKind, [int]$MaxHand, [double]$ElapsedSec, [bool]$Exited)
    $played = ($MaxHand -ge 5 -and $ElapsedSec -ge 45)
    if ($ResultKind -eq 'win' -and $played) { return 'won' }
    if ($ResultKind -eq 'lose' -and $played) { return 'lost' }
    if ($ResultKind -ne '') { return 'unverified' }
    if ($Exited -and $played) { return 'ended' }
    if ($Exited) { return 'aborted' }
    return 'in-progress'
}

function Get-EncounterStreakNext {
    # Encounter-loop bookkeeping, pure. A verified world screen
    # since the last encounter resets the streak (this encounter
    # starts at 1); the same signature again increments it; a
    # different signature starts a new streak of 1.
    param([int]$Streak, [string]$LastSig, [string]$Sig, [bool]$WorldVerifiedSince)
    if ($WorldVerifiedSince) { return 1 }
    if ($Sig -and $LastSig -and $Sig -eq $LastSig) { return $Streak + 1 }
    return 1
}

function Get-EncounterStreakAction {
    # Three consecutive sightings of the same encounter with no
    # verified world screen in between = the bot is cycling
    # (run 2: 1,453 cycles), not playing: break the loop.
    param([int]$SameStreak, [bool]$WorldVerifiedSince)
    if ($WorldVerifiedSince) { return 'continue' }
    if ($SameStreak -ge 3) { return 'break-loop' }
    return 'continue'
}

function Test-WorldVerified {
    # A world screen is VERIFIED only when the classifier says
    # world AND no duel table is open. Run 2's loop hid behind
    # this: the campaign window kept classifying as encounter /
    # world while a duel table sat open on top of it, so 'back in
    # the world' was believed 1,453 times without ever being true.
    param([string]$ScreenKind, [bool]$DuelTableOpen)
    if ($DuelTableOpen) { return $false }
    return ($ScreenKind -eq 'world-or-other')
}

function Get-LegCounted {
    # A movement leg counts only when the world actually changed
    # (grid diff >= 1.0, the harness's own movement threshold).
    # Blocked legs are logged, never counted.
    param([double]$Diff)
    return ($Diff -ge 1.0)
}

function Get-SaveGateVerdict {
    # Saves happen ONLY on a verified world screen: no encounter
    # up, no duel table open (run 2's one incident was a save
    # attempted against an open encounter). Returns 'save' or the
    # blocker, so the caller's log names the actual reason.
    param([string]$ScreenKind, [bool]$DuelTableOpen)
    if ($ScreenKind -eq 'encounter') { return 'blocked-encounter' }
    if ($DuelTableOpen) { return 'blocked-duel' }
    if ($ScreenKind -eq 'village') { return 'leave-village' }
    if ($ScreenKind -eq 'world-or-other') { return 'save' }
    return 'blocked-screen'
}

function Get-SnapExt {
    # Report-size discipline (run 2: 2,916 PNGs, 10.1 GB). Routine
    # frames are JPEG; PNG is reserved for key frames the caller
    # flags. Pure so the policy is pinned by -SelfTest.
    param([bool]$KeyFrame)
    if ($KeyFrame) { return 'png' }
    return 'jpg'
}

function Get-DeathVerdict {
    # Death vs creation, by CONTEXT - the run-3 lesson. The death
    # screen (skull over dark water, ante card at the left) samples
    # as 'colour' under Get-ClassFromSamples: its dark blue-green
    # palette satisfies the colour-select rule (B>G>R at centre).
    # Pixel signatures alone cannot separate it from the genuine
    # colour-select screen, so context decides:
    #   * inside the creation flow -> 'creation' (expected screen);
    #   * inside an ACTIVE campaign attempt (the world loop only
    #     runs after entry) -> 'death' - the game only returns to a
    #     creation-class screen mid-attempt via game over, and a
    #     duel since the last verified world screen is exactly the
    #     lethal route (run 3: duel 'ended', then this screen);
    #   * anywhere else -> 'unexpected' (photograph, do not touch).
    param([string]$ScreenKind, [bool]$AttemptActive, [bool]$DuelSinceWorld, [bool]$InCreation)
    if ($ScreenKind -ne 'colour' -and $ScreenKind -ne 'facemaker') { return 'not-creation-class' }
    if ($InCreation) { return 'creation' }
    if ($AttemptActive) { return 'death' }
    return 'unexpected'
}

function Get-SessionStopVerdict {
    # The relentless session's stop logic, pure. Outcomes from an
    # attempt: 'victory', 'budget', 'died', 'died-menu', 'hiccup'
    # (a restart could not be started), and the session-ending
    # 'crash' / 'entry-fail' / 'loopbreaker' / 'stuck'. Returns:
    # 'restart', 'end-victory', 'end-budget', 'end-budget-death',
    # 'end-attempts', 'end-hiccups', 'end-session'.
    param([string]$Outcome, [int]$AttemptsUsed, [int]$MaxAttempts, [double]$MinutesLeft, [int]$Hiccups)
    if ($Outcome -eq 'victory') { return 'end-victory' }
    if ($Outcome -eq 'budget') { return 'end-budget' }
    if ($Outcome -eq 'died' -or $Outcome -eq 'died-menu') {
        if ($AttemptsUsed -ge $MaxAttempts) { return 'end-attempts' }
        if ($MinutesLeft -lt 10) { return 'end-budget-death' }
        return 'restart'
    }
    if ($Outcome -eq 'hiccup') {
        if ($Hiccups -ge 2) { return 'end-hiccups' }
        if ($AttemptsUsed -ge $MaxAttempts) { return 'end-attempts' }
        if ($MinutesLeft -lt 10) { return 'end-budget-death' }
        return 'restart'
    }
    return 'end-session'
}

function Get-VictoryTextKind {
    # Campaign-victory text scan, conservative by design: this is
    # the one claim the bot must never fake. Arzakon (the final
    # antagonist) counts only WITH a defeat word - clues and lore
    # can name him mid-game. 'saved Shandalar' and its kin are
    # unambiguous. Anything else is '' (the F6 wizard-stats
    # photographs are the human-checkable evidence either way).
    param([string[]]$Titles)
    $t = (@($Titles) | Where-Object { $_ }) -join ' | '
    if ($t -match '(?i)arzakon' -and $t -match '(?i)defeat|slain|destroy|dead|fallen|vanquish') { return 'victory' }
    if ($t -match '(?i)saved shandalar|shandalar (is )?(saved|free)|you have saved|victory is yours|you are victorious') { return 'victory' }
    if ($t -match '(?i)congratulations' -and $t -match '(?i)shandalar|wizard|defeat|saved|victory') { return 'victory' }
    return ''
}

function Get-BackupCovered {
    # The backup file-set policy, pure: which game-folder-relative
    # paths a save/character backup must include. Run 3's gap: the
    # local backups covered SaveGame only, while a character lives
    # in the ROOT sets (MAGIC*.SVE/.fce/.map) plus saveDescs - and
    # death persistence is unproven, so a rollback needs all of it.
    # Binaries and unrelated data are never backup cargo.
    param([string]$RelPath)
    if (-not $RelPath) { return $false }
    $p = $RelPath -replace '/', '\'
    if ($p -match '(?i)^(SaveGame|ScreenNames|DECKS|FaceArt)\\') { return $true }
    if ($p -match '\\') { return $false }
    if ($p -match '(?i)^saveDescs') { return $true }
    if ($p -match '(?i)\.(sve|fce|map)$') { return $true }
    return $false
}

function ConvertFrom-DckText {
    # Parse the game's own .dck deck format (verified on the disc's
    # prebuilt decks, e.g. DECKS\0016.dck 'Undead Knight'):
    #   line 1: deck name (with a '(colours, set)' suffix)
    #   card lines: '.<card id>\t<count>\t<card name>'
    #   '.v<Colour>' lines open sideboard-vs-colour sections; card
    #   lines after one are sideboard, not main deck.
    # Returns @{ Name; Cards = @(@{Id;Count;Card}); Sideboard = same }.
    param([string]$Text)
    $cards = @(); $side = @(); $name = ''; $inSide = $false
    foreach ($line in ($Text -split "`r?`n")) {
        if ($line -match '^\.v') { $inSide = $true; continue }
        if ($line -match '^\.(\d+)\s+(\d+)\s+(.+)$') {
            $rec = @{ Id = [int]$Matches[1]; Count = [int]$Matches[2]; Card = $Matches[3].Trim() }
            if ($inSide) { $side += $rec } else { $cards += $rec }
            continue
        }
        if (-not $name -and $line.Trim()) { $name = $line.Trim() }
    }
    return @{ Name = $name; Cards = $cards; Sideboard = $side }
}

function Get-DeckTotalFromTitle {
    # The ONE deck number the editor exposes: its Stats button is
    # titled 'Stats (46 cards)' (marathon run 1 tree 004 - the
    # campaign starter read 46). Anything else is -1, not a guess.
    param([string]$Title)
    if ($Title -match 'Stats \((\d+) cards?\)') { return [int]$Matches[1] }
    return -1
}

function Get-DeckSizeVerdict {
    # Deck size against the skilled target (40). The campaign
    # starter is 46 (run 1 tree), so 'over' is the expected early
    # reading; -1 means the editor did not expose a total at all.
    param([int]$Total)
    if ($Total -lt 0) { return 'unknown' }
    if ($Total -eq 40) { return 'target' }
    if ($Total -gt 40) { return 'over' }
    return 'under'
}

function Get-MainColourChoice {
    # Pick the ONE main colour from an owned pool: the colour whose
    # creatures and removal are strongest (creatures x2, removal
    # x3, other spells x1, by copies). Lands and artifacts do not
    # vote. Ties break in WUBRG order so the choice is stable.
    # Pool records: @{Name;Count;Colour;Cost;Type;Rating} with
    # Colour in W/U/B/R/G/A/L and Type Creature/Removal/Spell/
    # Land/Artifact. Returns '' for an empty pool.
    param([array]$Pool)
    $best = ''; $bestScore = -1
    foreach ($c in @('W', 'U', 'B', 'R', 'G')) {
        $score = 0
        foreach ($card in $Pool) {
            if ($card.Colour -ne $c) { continue }
            if ($card.Type -eq 'Creature') { $score += 2 * [int]$card.Count }
            elseif ($card.Type -eq 'Removal') { $score += 3 * [int]$card.Count }
            elseif ($card.Type -eq 'Spell') { $score += 1 * [int]$card.Count }
        }
        if ($score -gt $bestScore) { $bestScore = $score; $best = $c }
    }
    if ($bestScore -le 0) { return '' }
    return $best
}

function Get-DeckPlan {
    # Build the target 40-card deck from an owned pool under the
    # skilled Shandalar rules (Dec 20):
    #   * ONE main colour (+ colourless artifacts); off-colour
    #     spells stay in the pool, never in the deck;
    #   * 17 lands (main-colour basics first, then other main-
    #     colour lands, then any lands) - inside the 17-18 band;
    #   * removal first (up to 6), then creatures to 15 (inside
    #     the 14-17 band), then the best remaining spells, then
    #     extra creatures if slots remain;
    #   * at most 4 copies of any nonland card; at most 6 cards
    #     costing 5+ (curve discipline);
    #   * deterministic order inside a tier: rating desc, cost
    #     asc, name asc - the same pool always plans the same deck.
    # Returns @{ Cards = @(@{Name;Count}); Lands; Creatures;
    # Removal; Size; Shortfalls = @(...) }.
    param([array]$Pool, [string]$MainColour)
    $short = @()
    if (-not $MainColour) { $short += 'no main colour (empty pool?)'; return @{ Cards = @(); Lands = 0; Creatures = 0; Removal = 0; Size = 0; Shortfalls = $short } }
    $byName = @{}
    foreach ($card in $Pool) { $byName[$card.Name] = $card }
    $picked = @{}
    $lands = 0; $creatures = 0; $removal = 0; $big = 0
    $landTarget = 17; $creatureTarget = 15; $removalCap = 6; $bigCap = 6; $sizeTarget = 40
    $state = @{ Big = 0 }
    $sorted = {
        param($list)
        @($list | Sort-Object @{ Expression = { -[int]$_.Rating } }, @{ Expression = { [int]$_.Cost } }, @{ Expression = { $_.Name } })
    }
    $take = {
        param($card, $want)
        $have = 0; if ($picked.ContainsKey($card.Name)) { $have = $picked[$card.Name] }
        $cap = 4; if ($card.Type -eq 'Land') { $cap = 99 }
        $n = [Math]::Min($want, [int]$card.Count - $have)
        $n = [Math]::Min($n, $cap - $have)
        if ($card.Type -ne 'Land' -and [int]$card.Cost -ge 5) { $n = [Math]::Min($n, $bigCap - $state.Big) }
        if ($n -le 0) { return 0 }
        $picked[$card.Name] = $have + $n
        if ($card.Type -ne 'Land' -and [int]$card.Cost -ge 5) { $state.Big += $n }
        return $n
    }
    # Lands: main-colour first (basics are Type Land with the main
    # colour), then any other lands, until the land target is met.
    $landPool = @($Pool | Where-Object { $_.Type -eq 'Land' } | Sort-Object @{ Expression = { if ($_.Colour -eq $MainColour) { 0 } else { 1 } } }, @{ Expression = { $_.Name } })
    foreach ($card in $landPool) {
        if ($lands -ge $landTarget) { break }
        $lands += (& $take $card ($landTarget - $lands))
    }
    if ($lands -lt $landTarget) { $short += "only $lands of $landTarget lands owned" }
    $slots = $sizeTarget - $lands
    $eligible = @($Pool | Where-Object { $_.Type -ne 'Land' -and ($_.Colour -eq $MainColour -or $_.Colour -eq 'A') })
    # Removal first.
    foreach ($card in (& $sorted @($eligible | Where-Object { $_.Type -eq 'Removal' }))) {
        if ($removal -ge $removalCap -or $slots -le 0) { break }
        $n = & $take $card ([Math]::Min($removalCap - $removal, $slots))
        $removal += $n; $slots -= $n
    }
    # Creatures to target.
    foreach ($card in (& $sorted @($eligible | Where-Object { $_.Type -eq 'Creature' }))) {
        if ($creatures -ge $creatureTarget -or $slots -le 0) { break }
        $n = & $take $card ([Math]::Min($creatureTarget - $creatures, $slots))
        $creatures += $n; $slots -= $n
    }
    # Best remaining spells (any nonland type not yet full), then
    # extra creatures past target if slots still remain.
    foreach ($card in (& $sorted $eligible)) {
        if ($slots -le 0) { break }
        $n = & $take $card $slots
        if ($card.Type -eq 'Creature') { $creatures += $n }
        if ($card.Type -eq 'Removal') { $removal += $n }
        $slots -= $n
    }
    if ($slots -gt 0) { $short += "pool too thin: deck is $($sizeTarget - $slots) of $sizeTarget cards" }
    $cards = @()
    foreach ($k in ($picked.Keys | Sort-Object)) { $cards += @{ Name = $k; Count = $picked[$k] } }
    $size = 0; foreach ($c in $cards) { $size += $c.Count }
    return @{ Cards = $cards; Lands = $lands; Creatures = $creatures; Removal = $removal; Size = $size; Shortfalls = $short }
}

function Get-DeckDiff {
    # Current deck vs target plan -> the add/remove lists a driver
    # would execute (and the timeline logs). Pure set arithmetic on
    # @{Name;Count} lists.
    param([array]$Current, [array]$Target)
    $cur = @{}; foreach ($c in $Current) { $cur[$c.Name] = [int]$c.Count }
    $tgt = @{}; foreach ($c in $Target) { $tgt[$c.Name] = [int]$c.Count }
    $add = @(); $remove = @()
    foreach ($k in ($tgt.Keys | Sort-Object)) {
        $have = 0; if ($cur.ContainsKey($k)) { $have = $cur[$k] }
        if ($tgt[$k] -gt $have) { $add += @{ Name = $k; Count = ($tgt[$k] - $have) } }
    }
    foreach ($k in ($cur.Keys | Sort-Object)) {
        $want = 0; if ($tgt.ContainsKey($k)) { $want = $tgt[$k] }
        if ($cur[$k] -gt $want) { $remove += @{ Name = $k; Count = ($cur[$k] - $want) } }
    }
    return @{ Add = $add; Remove = $remove }
}

function Get-PostClickAdvance {
    # What may follow a hand-row click (v4 pilot). V3 sent Enter
    # ('pass / Done') after EVERY click - which ends the main phase
    # after the first card played, lands unplayed, spells uncast.
    # V4: in a main phase, a click that PLAYED a card (hand count
    # changed) is followed by NOTHING - the phase is still open and
    # the next row is attempted; a click that changed nothing gets
    # the table-centre confirm only. Selection prompts (discard /
    # target) are answered BY the click: no Enter either. Anything
    # else keeps v3's Enter.
    param([string]$Action, [string]$PromptKind, [bool]$CountChanged)
    if ($Action -eq 'select-card') { return 'none' }
    if ($Action -eq 'play-turn') {
        if ($PromptKind -eq 'main') {
            if ($CountChanged) { return 'none' }
            return 'confirm-only'
        }
        return 'confirm-only'
    }
    return 'enter'
}

function Get-AttackPromptVerdict {
    # Is this TellUser prompt the attack declaration? The prompt
    # title is the game's own words; only a title naming the attack
    # counts - anything else keeps the v3 behaviour (no regression
    # on unproven wordings).
    param([string]$Title)
    if (-not $Title) { return $false }
    return ($Title -match '(?i)attack')
}

function Get-BlockPromptVerdict {
    # Is this TellUser prompt a blocking decision? Blocking needs
    # the life total to judge 'chump prevents lethal', and life is
    # canvas-drawn (MAGICGAME_LifeClass carries no number in its
    # title) - so a block prompt is always DECLINED in v4: advance
    # without selecting a blocker. The game allows no-block.
    param([string]$Title)
    if (-not $Title) { return $false }
    return ($Title -match '(?i)block')
}

function Get-AttackDecision {
    # Attack heuristic over VISIBLE territory card counts (the
    # tree exposes the counts, never the card identities): attack
    # with everything into an empty or smaller board; hold when
    # outnumbered (attacking just feeds deaths); hold on an even
    # board (a trade the bot cannot evaluate without identities).
    # The caller logs the counts this was decided on.
    param([int]$Mine, [int]$Opponents)
    if ($Mine -le 0) { return 'hold' }
    if ($Opponents -eq 0) { return 'attack-all' }
    if ($Mine -gt $Opponents) { return 'attack-all' }
    return 'hold'
}

function Get-StoryPanelVerdict {
    # The encounter narrative panel, by colour signature over its
    # region of the game window (fractions x 0.44-0.62, y 0.52-
    # 0.67 - the sampler, Get-StoryPanelStats, owns the region;
    # this verdict owns the thresholds). CALIBRATED on the real
    # frames (see build-marathon6.py): run-4 stuck panel dark
    # 0.740 / yellow 0.160; marathon run 1 panel 0.747 / 0.147;
    # every mid-duel negative <= 0.364 dark and <= 0.013 yellow
    # (the e60 dark board has NO yellow text; the first-table
    # frame has NO dark fill). Dark fill AND yellow text, with
    # enough samples to mean it - anything else is '' (no panel),
    # and '' NEVER produces a click.
    param([double]$DarkFrac, [double]$YellowFrac, [int]$Samples)
    if ($Samples -lt 100) { return '' }
    if ($DarkFrac -ge 0.50 -and $YellowFrac -ge 0.03) { return 'panel' }
    return ''
}

function Get-StoryPanelCentre {
    # The panel box measured on run 4's stuck frame (1792x1344):
    # x 0.428-0.628, y 0.508-0.677 of the game window. Its centre
    # is the ONLY click the panel logic may make, and only when
    # Get-StoryPanelVerdict fired on the same capture.
    return @{ Fx = 0.528; Fy = 0.592 }
}

function Get-StallRemedyAction {
    # Stall remedy ORDER, pure: a detected story panel is remedy
    # #1 (dismiss it - a dismissal is progress, the stall counter
    # resets, and no ladder remedy is consumed); after 3 failed
    # dismissals, or with no panel, the v4 remedy ladder runs
    # exactly as before.
    param([bool]$PanelPresent, [int]$PanelDismissals, [int]$Remedies)
    if ($PanelPresent -and $PanelDismissals -lt 3) { return 'dismiss-panel' }
    return 'ladder'
}

function Get-OcrNorm {
    # Normalize OCR text for matching: lowercase, undo the classic
    # digit-for-letter confusions (0->o, 1->l, 5->s), punctuation
    # to spaces, collapse whitespace. Card names and button words
    # are matched in this space only.
    param([string]$Text)
    if (-not $Text) { return '' }
    $t = $Text.ToLower()
    $t = $t -replace '0', 'o' -replace '1', 'l' -replace '5', 's'
    $t = $t -replace '[^a-z ]', ' '
    $t = $t -replace '\s+', ' '
    return $t.Trim()
}

function Get-OcrIntegers {
    # Every integer in a text, in order. '46/46' yields 46, 46 -
    # which is exactly how the world status strip reads.
    param([string]$Text)
    if (-not $Text) { return @() }
    $out = @()
    foreach ($m in [regex]::Matches($Text, '\d+')) { $out += [int]$m.Value }
    return $out
}

function Get-OcrSelfTestVerdict {
    # The session-start OCR self-test renders the word SHANDALAR
    # plus digits in a clean image and OCRs it. OK only if the
    # normalized read contains the word - anything less means the
    # engine is absent or broken, and the bot must say so and
    # degrade, never guess.
    param([string]$Text)
    return ((Get-OcrNorm $Text) -match 'shandalar')
}

function Get-EditDistance {
    # Levenshtein distance, pure - the fuzzy half of card-name
    # matching (one misread letter in a long name still matches).
    param([string]$A, [string]$B)
    $m = $A.Length; $n = $B.Length
    $prev = New-Object 'int[]' ($n + 1)
    for ($j = 0; $j -le $n; $j++) { $prev[$j] = $j }
    for ($i = 1; $i -le $m; $i++) {
        $cur = New-Object 'int[]' ($n + 1)
        $cur[0] = $i
        for ($j = 1; $j -le $n; $j++) {
            $cost = 0; if ($A[$i - 1] -ne $B[$j - 1]) { $cost = 1 }
            $cur[$j] = [Math]::Min([Math]::Min($cur[$j - 1] + 1, $prev[$j] + 1), $prev[$j - 1] + $cost)
        }
        $prev = $cur
    }
    return $prev[$n]
}

function Get-CardTable {
    # The shipped card table: the green starter pool and common
    # Shandalar cards (classic card data). V6 fields: Cost (total),
    # Generic (colourless part), Pips (coloured part, one letter
    # per pip), Target ('none' / 'land' / 'creature' / 'any' /
    # 'artifact'), Beneficial (a creature spell meant for our own
    # side), X (an X spell - X may be 0 for castability), Mana
    # (what a land produces; 'C' = colourless only). The table is
    # what makes cast discipline possible: a card is clicked only
    # when its cost is payable from the lands actually in play
    # and, for targeted spells, a legal target exists. Cards not
    # in the table are reported as unknown (self-diagnosis), never
    # invented. Type Removal marks the removal the deck plan and
    # the pilot both prize.
    return @(
        @{ Name = 'Forest'; Cost = 0; Generic = 0; Pips = ''; Colour = 'G'; Type = 'Land'; Target = 'none'; Beneficial = $false; X = $false; Mana = 'G' },
        @{ Name = 'Swamp'; Cost = 0; Generic = 0; Pips = ''; Colour = 'B'; Type = 'Land'; Target = 'none'; Beneficial = $false; X = $false; Mana = 'B' },
        @{ Name = 'Plains'; Cost = 0; Generic = 0; Pips = ''; Colour = 'W'; Type = 'Land'; Target = 'none'; Beneficial = $false; X = $false; Mana = 'W' },
        @{ Name = 'Island'; Cost = 0; Generic = 0; Pips = ''; Colour = 'U'; Type = 'Land'; Target = 'none'; Beneficial = $false; X = $false; Mana = 'U' },
        @{ Name = 'Mountain'; Cost = 0; Generic = 0; Pips = ''; Colour = 'R'; Type = 'Land'; Target = 'none'; Beneficial = $false; X = $false; Mana = 'R' },
        @{ Name = 'Oasis'; Cost = 0; Generic = 0; Pips = ''; Colour = 'A'; Type = 'Land'; Target = 'none'; Beneficial = $false; X = $false; Mana = 'C' },
        @{ Name = 'Llanowar Elves'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Fyndhorn Elves'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Scryb Sprites'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Shanodin Dryads'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Birds of Paradise'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Nafs Asp'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Wall of Wood'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Giant Growth'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Spell'; Target = 'creature'; Beneficial = $true; X = $false },
        @{ Name = 'Fog'; Cost = 1; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Spell'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Grizzly Bears'; Cost = 2; Generic = 1; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Elvish Archers'; Cost = 2; Generic = 1; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Regeneration'; Cost = 2; Generic = 1; Pips = 'G'; Colour = 'G'; Type = 'Spell'; Target = 'creature'; Beneficial = $true; X = $false },
        @{ Name = 'Hurricane'; Cost = 2; Generic = 0; Pips = 'G'; Colour = 'G'; Type = 'Spell'; Target = 'none'; Beneficial = $false; X = $true },
        @{ Name = 'Tranquility'; Cost = 2; Generic = 1; Pips = 'G'; Colour = 'G'; Type = 'Spell'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Killer Bees'; Cost = 3; Generic = 1; Pips = 'GG'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Giant Spider'; Cost = 4; Generic = 3; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'War Mammoth'; Cost = 4; Generic = 3; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Ironroot Treefolk'; Cost = 5; Generic = 4; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Durkwood Boars'; Cost = 5; Generic = 4; Pips = 'G'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Craw Wurm'; Cost = 6; Generic = 4; Pips = 'GG'; Colour = 'G'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Amulet of Kroog'; Cost = 2; Generic = 2; Pips = ''; Colour = 'A'; Type = 'Artifact'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Wooden Sphere'; Cost = 1; Generic = 1; Pips = ''; Colour = 'A'; Type = 'Artifact'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Weakness'; Cost = 1; Generic = 0; Pips = 'B'; Colour = 'B'; Type = 'Spell'; Target = 'creature'; Beneficial = $false; X = $false },
        @{ Name = 'Black Knight'; Cost = 2; Generic = 0; Pips = 'BB'; Colour = 'B'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Drudge Skeletons'; Cost = 2; Generic = 1; Pips = 'B'; Colour = 'B'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Terror'; Cost = 2; Generic = 1; Pips = 'B'; Colour = 'B'; Type = 'Removal'; Target = 'creature'; Beneficial = $false; X = $false },
        @{ Name = 'Bog Wraith'; Cost = 4; Generic = 3; Pips = 'B'; Colour = 'B'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Zephyr Falcon'; Cost = 2; Generic = 1; Pips = 'U'; Colour = 'U'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Phantasmal Terrain'; Cost = 3; Generic = 2; Pips = 'U'; Colour = 'U'; Type = 'Spell'; Target = 'land'; Beneficial = $false; X = $false },
        @{ Name = 'Lightning Bolt'; Cost = 1; Generic = 0; Pips = 'R'; Colour = 'R'; Type = 'Removal'; Target = 'any'; Beneficial = $false; X = $false },
        @{ Name = 'Fireball'; Cost = 2; Generic = 0; Pips = 'R'; Colour = 'R'; Type = 'Spell'; Target = 'any'; Beneficial = $false; X = $true },
        @{ Name = 'Stone Giant'; Cost = 3; Generic = 2; Pips = 'R'; Colour = 'R'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Hill Giant'; Cost = 4; Generic = 3; Pips = 'R'; Colour = 'R'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'White Knight'; Cost = 2; Generic = 0; Pips = 'WW'; Colour = 'W'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Mesa Pegasus'; Cost = 2; Generic = 1; Pips = 'W'; Colour = 'W'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Savannah Lions'; Cost = 1; Generic = 0; Pips = 'W'; Colour = 'W'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Benalish Hero'; Cost = 1; Generic = 0; Pips = 'W'; Colour = 'W'; Type = 'Creature'; Target = 'none'; Beneficial = $false; X = $false },
        @{ Name = 'Swords to Plowshares'; Cost = 1; Generic = 0; Pips = 'W'; Colour = 'W'; Type = 'Removal'; Target = 'creature'; Beneficial = $false; X = $false },
        @{ Name = 'Disenchant'; Cost = 2; Generic = 1; Pips = 'W'; Colour = 'W'; Type = 'Removal'; Target = 'artifact'; Beneficial = $false; X = $false }
    )
}

function Get-CardInfo {
    # Look a (possibly noisy) name up in the card table: exact in
    # normalized space, else a one-edit match on names of 5+
    # letters. Returns the table record or $null - an unknown card
    # is data for the self-diagnosis section, not an error.
    param([string]$Name)
    $key = Get-OcrNorm $Name
    if (-not $key) { return $null }
    $table = Get-CardTable
    foreach ($c in $table) { if ((Get-OcrNorm $c.Name) -eq $key) { return $c } }
    foreach ($c in $table) {
        $ck = Get-OcrNorm $c.Name
        if ($ck.Length -ge 5 -and [Math]::Abs($ck.Length - $key.Length) -le 1) {
            if ((Get-EditDistance $ck $key) -le 1) { return $c }
        }
    }
    return $null
}

function ConvertFrom-OcrHandText {
    # Parse OCR text of the player's hand strip into card records
    # IN DISPLAY ORDER (the list's row order - row i of the result
    # is hand row i, which is what the pilot clicks). Token-stream
    # matching: at each token, the longest table name whose tokens
    # match (exact, or one edit on a 5+ letter token) wins; tokens
    # that match nothing are returned as Unknown so the caller can
    # log what the bot could not read. Duplicates are preserved -
    # two Forests are two rows.
    param([string]$Text)
    $tokens = @((Get-OcrNorm $Text) -split ' ' | Where-Object { $_ })
    $entries = @()
    foreach ($c in (Get-CardTable)) {
        $entries += @{ Card = $c; Toks = @((Get-OcrNorm $c.Name) -split ' ' | Where-Object { $_ }) }
    }
    $entries = @($entries | Sort-Object @{ Expression = { $_.Toks.Count }; Descending = $true }, @{ Expression = { $_.Card.Name } })
    $found = @(); $unknown = @()
    $i = 0
    while ($i -lt $tokens.Count) {
        $hit = $null; $hitLen = 0
        foreach ($e in $entries) {
            $n = $e.Toks.Count
            if ($n -eq 0 -or ($i + $n) -gt $tokens.Count) { continue }
            $ok = $true
            for ($j = 0; $j -lt $n; $j++) {
                $want = $e.Toks[$j]; $got = $tokens[$i + $j]
                if ($want -eq $got) { continue }
                if ($want.Length -ge 5 -and [Math]::Abs($want.Length - $got.Length) -le 1 -and (Get-EditDistance $want $got) -le 1) { continue }
                $ok = $false; break
            }
            if ($ok) { $hit = $e; $hitLen = $n; break }
        }
        if ($hit) { $found += $hit.Card; $i += $hitLen }
        else { $unknown += $tokens[$i]; $i++ }
    }
    return @{ Cards = $found; Unknown = $unknown }
}

function Get-HandPlayOrder {
    # The skilled attempt order over hand rows (indices into the
    # OCR'd hand, display order): lands first (a land drop is
    # never wrong to try first), then non-lands by cost DESC -
    # the most expensive affordable play is attempted first and
    # the game itself refuses what cannot be paid for, exactly
    # the v4 contract, now aimed by name instead of by row.
    # Stable within a tier (hand order preserved). Pure.
    param([array]$Cards)
    $order = @()
    for ($i = 0; $i -lt $Cards.Count; $i++) { if ($Cards[$i].Type -eq 'Land') { $order += $i } }
    $maxCost = 0
    foreach ($c in $Cards) { if ([int]$c.Cost -gt $maxCost) { $maxCost = [int]$c.Cost } }
    for ($cost = $maxCost; $cost -ge 0; $cost--) {
        for ($i = 0; $i -lt $Cards.Count; $i++) {
            if ($Cards[$i].Type -ne 'Land' -and [int]$Cards[$i].Cost -eq $cost) { $order += $i }
        }
    }
    return $order
}

function Get-DialogActionFromOcr {
    # Choose what the generic overlay handler may do, from OCR
    # text (+ the panel detector). Conservative priority: a
    # detected panel is dismissed as a panel; labelled controls
    # are clicked by word in a fixed order (confirm/exit words -
    # OK, Yes, Leave, No, Concede, Flee - before the encounter
    # action words Duel and Pay, so a confirmation or exit is
    # never mistaken for starting a fight); a long
    # narrative with no labelled control gets the generic centre
    # dismiss; anything else is 'none' (photograph and register,
    # never guess-click).
    param([string]$Text, [bool]$PanelPresent)
    if ($PanelPresent) { return 'dismiss-panel' }
    $norm = Get-OcrNorm $Text
    if (-not $norm) { return 'none' }
    $tokens = @($norm -split ' ' | Where-Object { $_ })
    foreach ($w in @('ok', 'yes', 'leave', 'no', 'concede', 'flee', 'duel', 'pay')) {
        if ($tokens -contains $w) { return "click-word:$w" }
    }
    if ($norm.Length -ge 60) { return 'dismiss-centre' }
    return 'none'
}

function Get-TransitionVerdict {
    # Two-signal rule for phase transitions (v5 hardening): a
    # transition is 'verified' only when at least two independent
    # signals agree (tree, OCR, pixel); one signal is 'single'
    # (proceed, but log it); none is 'none' (do not believe it).
    param([bool]$TreeSignal, [bool]$OcrSignal, [bool]$PixelSignal)
    $n = 0
    if ($TreeSignal) { $n++ }
    if ($OcrSignal) { $n++ }
    if ($PixelSignal) { $n++ }
    if ($n -ge 2) { return 'verified' }
    if ($n -eq 1) { return 'single' }
    return 'none'
}

function Get-WorldStatusFromOcr {
    # The world status strip (gold / food / cards / life) as OCR
    # integers, in reading order. The caller adopts gold only
    # when at least 3 numbers read cleanly; partial reads stay
    # estimates and are labelled as such.
    param([string]$Text)
    return @(Get-OcrIntegers $Text)
}

function Get-CastVerdict {
    # CAST DISCIPLINE, pure (v6 - run 5's Phantasmal Terrain
    # death): may this card be CLICKED right now? Inputs: the
    # table record ($null = not in the table), the land records
    # actually IDENTIFIED in the player's territory (territory
    # OCR), the tree's count of ALL permanents in that territory
    # (the hard bound on mana - unidentified permanents might be
    # lands, never more), and whether a legal target exists.
    # Verdicts:
    #  'castable'     - cost payable from identified lands alone
    #                   (pips covered colour-by-colour, total
    #                   covered) and the target exists. CLICK.
    #  'not-castable' - provably impossible: total cost exceeds
    #                   every permanent in play, or a colour pip
    #                   exceeds identified sources + unidentified
    #                   permanents, or no legal target, or the
    #                   card is not in the table. DO NOT CLICK.
    #  'unknown'      - the mana base is not fully readable (the
    #                   cost fits the permanent count but not the
    #                   identified lands). DO NOT CLICK either -
    #                   an unverifiable cast is how run 5 hung -
    #                   but it is logged differently, because a
    #                   better territory read could unlock it.
    param($Card, [array]$LandCards, [int]$PermanentCount, [bool]$TargetAvailable)
    if ($null -eq $Card) { return @{ Verdict = 'not-castable'; Reason = 'card not in the shipped table'; Needed = -1; Available = $LandCards.Count } }
    if ($Card.Type -eq 'Land') { return @{ Verdict = 'castable'; Reason = 'land drop (no mana cost)'; Needed = 0; Available = $LandCards.Count } }
    $need = [int]$Card.Generic + ([string]$Card.Pips).Length
    if ($Card.Target -ne 'none' -and -not $TargetAvailable) {
        return @{ Verdict = 'not-castable'; Reason = ("no legal target on the board for a '{0}' spell" -f $Card.Target); Needed = $need; Available = $LandCards.Count }
    }
    if ($need -gt $PermanentCount) {
        return @{ Verdict = 'not-castable'; Reason = ("needs {0} mana; only {1} permanent(s) in play" -f $need, $PermanentCount); Needed = $need; Available = $LandCards.Count }
    }
    $unknown = $PermanentCount - $LandCards.Count
    if ($unknown -lt 0) { $unknown = 0 }
    $pipsCovered = $true
    foreach ($col in @('W', 'U', 'B', 'R', 'G')) {
        $pips = ([string]$Card.Pips).Split($col).Count - 1
        if ($pips -le 0) { continue }
        $have = @($LandCards | Where-Object { $_.Mana -eq $col }).Count
        if ($pips -gt ($have + $unknown)) {
            return @{ Verdict = 'not-castable'; Reason = ("needs {0} {1} mana; at most {2} source(s) in play" -f $pips, $col, ($have + $unknown)); Needed = $need; Available = $LandCards.Count }
        }
        if ($pips -gt $have) { $pipsCovered = $false }
    }
    if ($need -le $LandCards.Count -and $pipsCovered) {
        return @{ Verdict = 'castable'; Reason = ("payable from {0} identified land(s)" -f $LandCards.Count); Needed = $need; Available = $LandCards.Count }
    }
    return @{ Verdict = 'unknown'; Reason = ("cost {0} fits {1} permanent(s) but only {2} land(s) are identified - mana base not fully readable" -f $need, $PermanentCount, $LandCards.Count); Needed = $need; Available = $LandCards.Count }
}

function Get-TargetAvailable {
    # Does a legal target for this card exist, from territory
    # child counts alone (identities are never exposed)? 'any'
    # always has one (the opponent's face/LifeClass is a target);
    # a beneficial creature spell needs one of OUR permanents,
    # a harmful one one of THEIRS; land/artifact spells need an
    # opposing permanent. Pure.
    param($Card, [int]$MyKids, [int]$OpKids)
    switch ([string]$Card.Target) {
        'land' { return ($OpKids -gt 0) }
        'artifact' { return ($OpKids -gt 0) }
        'creature' { if ($Card.Beneficial) { return ($MyKids -gt 0) } return ($OpKids -gt 0) }
        'any' { return $true }
        default { return $true }
    }
}

function Get-CastablePlayOrder {
    # The v6 attempt order over hand rows: only rows whose cast
    # verdict is 'castable' - lands first (v5 order), then non-
    # lands by cost DESC. Everything else is returned as Skipped
    # with its reason, for the log and the self-diagnosis. Pure.
    param([array]$Cards, [array]$Verdicts)
    $order = @()
    for ($i = 0; $i -lt $Cards.Count; $i++) { if ($Cards[$i].Type -eq 'Land' -and $Verdicts[$i].Verdict -eq 'castable') { $order += $i } }
    $maxCost = 0
    foreach ($c in $Cards) { if ([int]$c.Cost -gt $maxCost) { $maxCost = [int]$c.Cost } }
    for ($cost = $maxCost; $cost -ge 0; $cost--) {
        for ($i = 0; $i -lt $Cards.Count; $i++) {
            if ($Cards[$i].Type -ne 'Land' -and [int]$Cards[$i].Cost -eq $cost -and $Verdicts[$i].Verdict -eq 'castable') { $order += $i }
        }
    }
    $skipped = @()
    for ($i = 0; $i -lt $Cards.Count; $i++) {
        if ($Verdicts[$i].Verdict -ne 'castable') { $skipped += ("{0}: {1} ({2})" -f $Cards[$i].Name, $Verdicts[$i].Verdict, $Verdicts[$i].Reason) }
    }
    return @{ Order = $order; Skipped = $skipped }
}

function Get-TargetChoice {
    # Choose the click point for a targeted spell, from territory
    # child rects (objects with X/Y/W/H). 'land' -> the opponent's
    # FIRST in-play card (identities are not exposed; the spec's
    # fallback); harmful 'creature' -> the opponent's LARGEST card
    # (rect area is the only size signal); beneficial 'creature'
    # -> our largest; 'any' -> the opponent's largest creature,
    # else 'opponent-face' (the caller clicks the opponent
    # LifeClass); 'artifact' -> the opponent's first card. No
    # candidate = Side 'none' - the caller cancels, never guesses.
    param([string]$TargetKind, [bool]$Beneficial, [array]$MyKids, [array]$OpKids)
    $none = @{ Side = 'none'; Index = -1; Cx = -1; Cy = -1 }
    if ($TargetKind -eq 'land') {
        if ($OpKids.Count -gt 0) { $k = $OpKids[0]; return @{ Side = 'opponent'; Index = 0; Cx = ($k.X + [int]($k.W / 2)); Cy = ($k.Y + [int]($k.H / 2)) } }
        return $none
    }
    if ($TargetKind -eq 'artifact') {
        if ($OpKids.Count -gt 0) { $k = $OpKids[0]; return @{ Side = 'opponent'; Index = 0; Cx = ($k.X + [int]($k.W / 2)); Cy = ($k.Y + [int]($k.H / 2)) } }
        return $none
    }
    if ($TargetKind -eq 'creature' -or $TargetKind -eq 'any') {
        $kids = $OpKids; $side = 'opponent'
        if ($TargetKind -eq 'creature' -and $Beneficial) { $kids = $MyKids; $side = 'player' }
        $best = -1; $bestArea = -1
        for ($i = 0; $i -lt $kids.Count; $i++) { $a = [int]$kids[$i].W * [int]$kids[$i].H; if ($a -gt $bestArea) { $bestArea = $a; $best = $i } }
        if ($best -ge 0) { $k = $kids[$best]; return @{ Side = $side; Index = $best; Cx = ($k.X + [int]($k.W / 2)); Cy = ($k.Y + [int]($k.H / 2)) } }
        if ($TargetKind -eq 'any') { return @{ Side = 'opponent-face'; Index = -1; Cx = -1; Cy = -1 } }
        return $none
    }
    return $none
}

function Get-PanelBlockingVerdict {
    # V6 panel gating (run 5): the dark message box is a semi-
    # permanent FIXTURE of guardian-duel screens - it sat behind
    # a live prompt for run 5's whole duel and meant nothing. It
    # is 'blocking' only when there is NO live TellUser prompt,
    # or pre-deal (no hand dealt yet). Mid-duel with a live
    # prompt it is 'fixture' and the handler leaves it alone.
    param([bool]$PanelPresent, [bool]$PromptVisible, [bool]$Dealt)
    if (-not $PanelPresent) { return 'fixture' }
    if ((-not $PromptVisible) -or (-not $Dealt)) { return 'blocking' }
    return 'fixture'
}

function Get-StallRemedyPlan {
    # Stall remedy ORDER, pure (v6): a BLOCKING panel (gated by
    # Get-PanelBlockingVerdict) is dismissed first, up to 3
    # times; then, on the duel's first stall, the generic
    # overlay handler reads the screen; then the pending-cast
    # CANCEL (up to 2) - the remedy run 5 needed and did not
    # have; then the v4 ladder, unchanged.
    param([bool]$PanelPresent, [bool]$PromptVisible, [bool]$Dealt, [int]$PanelDismissals, [int]$CancelsUsed, [int]$Remedies)
    if (((Get-PanelBlockingVerdict $PanelPresent $PromptVisible $Dealt) -eq 'blocking') -and $PanelDismissals -lt 3) { return 'dismiss-panel' }
    if ($Remedies -eq 0) { return 'generic-handler' }
    if ($CancelsUsed -lt 2) { return 'cancel-pending' }
    return 'ladder'
}

function Get-HiccupGrade {
    param([string]$Kind)
    switch ($Kind) {
        'crash'    { return 'crash' }
        'softlock' { return 'softlock' }
        'visual'   { return 'visual' }
        default    { return 'minor' }
    }
}

function Get-WaypointLeg {
    # The world sweep: cycle the eight numpad directions, one leg each,
    # so coverage spreads instead of pacing one wall. Stuck detection is
    # the caller's (screenshot diffs), not this function's.
    param([int]$Index)
    $dirs = @('NumPad8', 'NumPad9', 'NumPad6', 'NumPad3', 'NumPad2', 'NumPad1', 'NumPad4', 'NumPad7')
    return $dirs[[Math]::Abs($Index) % $dirs.Count]
}

function Get-SaveRetryPlan {
    # The marathon save ladder, in order. On-disk change is the only
    # PASS; this plan only decides what to try before the next attempt.
    return @('focus-world', 'leave-village', 'resolve-encounter', 'refocus-retry')
}

# ---------------------------------------------------------------------------
# -SelfTest: pure functions only, no Windows APIs, exits before any native
# code is even compiled. Run it anywhere PowerShell runs.
# ---------------------------------------------------------------------------
if ($SelfTest) {
    $script:TestFails = 0; $script:TestCount = 0
    function Assert-Equal {
        param([string]$Name, $Got, $Want)
        $script:TestCount++
        if ("$Got" -ne "$Want") {
            $script:TestFails++
            Write-Host ("FAIL {0}: got [{1}] want [{2}]" -f $Name, $Got, $Want) -ForegroundColor Red
        } else { Write-Host ("ok   {0}" -f $Name) }
    }
    function Assert-Near {
        param([string]$Name, [double]$Got, [double]$Want, [double]$Tol = 0.001)
        $script:TestCount++
        if ([Math]::Abs($Got - $Want) -gt $Tol) {
            $script:TestFails++
            Write-Host ("FAIL {0}: got {1} want {2} (+/-{3})" -f $Name, $Got, $Want, $Tol) -ForegroundColor Red
        } else { Write-Host ("ok   {0}" -f $Name) }
    }

    # Campaign menu, the measured Dec 11 window: 1792x1344 at (1024,408).
    $p = Get-FracPoint -X 1024 -Y 408 -W 1792 -H 1344 -Fx 0.45 -Fy 0.645
    Assert-Equal 'frac campaign Start New Game x' $p.X 1830
    Assert-Equal 'frac campaign Start New Game y' $p.Y 1274
    $p = Get-FracPoint -X 0 -Y 0 -W 1024 -H 768 -Fx 0.598 -Fy 0.242
    Assert-Equal 'frac Apprentice x (1024 canvas)' $p.X 612
    Assert-Equal 'frac Apprentice y (768 canvas)'  $p.Y 186
    $p = Get-FracPoint -X 10 -Y 20 -W 100 -H 50 -Fx 1.0 -Fy 1.0
    Assert-Equal 'frac 1.0 is last pixel inside x' $p.X 109
    Assert-Equal 'frac 1.0 is last pixel inside y' $p.Y 69
    $p = Get-FracPoint -X 10 -Y 20 -W 100 -H 50 -Fx 0 -Fy 0
    Assert-Equal 'frac 0,0 is the corner' ("{0},{1}" -f $p.X, $p.Y) '10,20'
    $p = Get-FracPoint -X 0 -Y 0 -W 100 -H 100 -Fx 1.7 -Fy -0.3
    Assert-Equal 'frac out of range clamps' ("{0},{1}" -f $p.X, $p.Y) '99,0'
    $p = Get-FracPoint -X 5 -Y 5 -W 0 -H 0 -Fx 0.5 -Fy 0.5
    Assert-Equal 'frac degenerate rect does not throw' ("{0},{1}" -f $p.X, $p.Y) '5,5'

    Assert-Near  'grid identical is 0'        (Get-GridDiff @(0,128,255) @(0,128,255)) 0
    Assert-Near  'grid black to white is 100' (Get-GridDiff @(0,0,0,0) @(255,255,255,255)) 100
    Assert-Near  'grid half flipped is 50'    (Get-GridDiff @(0,0,0,0) @(255,255,0,0)) 50
    Assert-Near  'grid missing is -1'         (Get-GridDiff $null @(1,2)) (-1)
    Assert-Near  'grid shape mismatch is -1'  (Get-GridDiff @(1,2,3) @(1,2)) (-1)
    Assert-Near  'grid empty is -1'           (Get-GridDiff @() @()) (-1)
    Assert-Equal 'change none'      (Get-ChangeClass 0.49) 'none'
    Assert-Equal 'change local'     (Get-ChangeClass 0.5)  'local'
    Assert-Equal 'change wholesale' (Get-ChangeClass 8.0)  'wholesale'
    Assert-Equal 'change unknown'   (Get-ChangeClass (-1)) 'unknown'

    $t0 = [datetime]'2026-12-11T12:00:00'
    Assert-Near 'budget full at start'   (Get-RemainingSeconds $t0 $t0 900) 900
    Assert-Near 'budget half spent'      (Get-RemainingSeconds $t0 $t0.AddSeconds(450) 900) 450
    Assert-Near 'budget over is negative, not clamped' (Get-RemainingSeconds $t0 $t0.AddSeconds(1000) 900) (-100)

    Assert-Equal 'candidate key fraction' (Get-CandidateKey 'frac' 'facemaker' 0.38 0.28) 'frac|facemaker|0.380,0.280'
    Assert-Equal 'candidate key child'    (Get-CandidateKey 'child' 'BUTTON|Save') 'child|BUTTON|Save'

    $ini = @('[display]', 'mode=fullscreen', '; duel_aspect=4x3   ; 4x3 or fill', '[debug]', 'verbose=1')
    $info = Get-IniKeyInfo -Lines $ini -Key 'duel_aspect'
    Assert-Equal 'ini commented knob found'     $info.Found 'True'
    Assert-Equal 'ini commented flag'           $info.Commented 'True'
    Assert-Equal 'ini commented value'          $info.Value '4x3'
    $set = Set-IniKeyText -Lines $ini -Key 'duel_aspect' -Value 'fill'
    Assert-Equal 'ini set uncomments in place'  $set[2] 'duel_aspect=fill'
    Assert-Equal 'ini set touches nothing else' $set[1] 'mode=fullscreen'
    Assert-Equal 'ini original array unchanged' $ini[2] '; duel_aspect=4x3   ; 4x3 or fill'
    $info2 = Get-IniKeyInfo -Lines $set -Key 'duel_aspect'
    Assert-Equal 'ini live value reads back'    $info2.Value 'fill'
    Assert-Equal 'ini live is not commented'    $info2.Commented 'False'
    Assert-Equal 'ini absent knob'              (Get-IniKeyInfo -Lines $ini -Key 'no_such_knob').Found 'False'
    Assert-Equal 'ini absent knob set is null'  ($null -eq (Set-IniKeyText -Lines $ini -Key 'no_such_knob' -Value 'x')) 'True'
    $both = @('; duel_aspect=4x3', 'duel_aspect=fill')
    Assert-Equal 'ini live line beats comment'  (Get-IniKeyInfo -Lines $both -Key 'duel_aspect').Value 'fill'

    Assert-Equal 'aspect campaign 1792x1344' (Get-AspectVerdict 1792 1344) '4:3-ish'
    Assert-Equal 'aspect duel Dec 11 3838x2160' (Get-AspectVerdict 3838 2160) '16:9-ish'
    Assert-Equal 'aspect degenerate' (Get-AspectVerdict 0 100) 'unknown'

    # Screen classifier, pinned to the run-1 photographs (see the function).
    Assert-Equal 'class menu'      (Get-ClassFromSamples @(132,107,90) @(181,187,198) @(90,80,70) @(165,165,189)) 'menu'
    Assert-Equal 'class colour'    (Get-ClassFromSamples @(51,84,101) @(28,29,40) @(40,50,60) @(49,57,82)) 'colour'
    Assert-Equal 'class facemaker' (Get-ClassFromSamples @(78,18,14) @(17,4,3) @(50,12,9) @(58,20,19)) 'facemaker'
    Assert-Equal 'class unknown dark'  (Get-ClassFromSamples @(10,10,10) @(10,10,10) @(10,10,10) @(10,10,10)) 'unknown'
    Assert-Equal 'class missing is unknown' (Get-ClassFromSamples $null $null $null $null) 'unknown'
    # FaceMaker button centres, measured on the run-2 photograph by
    # pixel diffing (FORENSICS-RUN2.md): the Save plaque is x 575..815,
    # y 106..192 of the 1792x1344 window -> centre fraction
    # (0.388, 0.111); the Leave plaque centre is (0.388, 0.208).
    $p = Get-FracPoint -X 1024 -Y 408 -W 1792 -H 1344 -Fx 0.388 -Fy 0.111
    Assert-Equal 'frac FaceMaker Save x' $p.X 1719
    Assert-Equal 'frac FaceMaker Save y' $p.Y 557
    $p = Get-FracPoint -X 1024 -Y 408 -W 1792 -H 1344 -Fx 0.388 -Fy 0.208
    Assert-Equal 'frac FaceMaker Leave x' $p.X 1719
    Assert-Equal 'frac FaceMaker Leave y' $p.Y 687

    # Run-4: encounter signature, measured on run 3's shot 025 (the
    # Druid) with the (0.60,0.18) portrait-backdrop probe, cross-checked
    # against run 3's name/menu shots and run 1's colour shot
    # (FORENSICS-RUN3.md SS2). Centre/Top/BL/TL for encounter and name
    # are run 3's measured boxes too.
    Assert-Equal 'class encounter' (Get-ClassFromSamples @(107,110,93) @(184,152,131) @(85,68,54) @(66,78,65) @(99,25,28)) 'encounter'
    Assert-Equal 'class name is not encounter' (Get-ClassFromSamples @(127,117,103) @(112,123,95) @(109,65,38) @(104,120,90) @(108,127,97)) 'unknown'
    Assert-Equal 'class menu with portrait probe' (Get-ClassFromSamples @(127,107,89) @(181,179,197) @(37,40,44) @(160,152,181) @(170,158,180)) 'menu'
    Assert-Equal 'class colour with portrait probe' (Get-ClassFromSamples @(51,84,101) @(28,29,40) @(40,50,60) @(49,57,82) @(38,48,64)) 'colour'
    Assert-Equal 'class facemaker beats portrait probe' (Get-ClassFromSamples @(78,18,14) @(17,4,3) @(50,12,9) @(58,20,19) @(37,23,24)) 'facemaker'
    Assert-Equal 'class no portrait probe still works' (Get-ClassFromSamples @(132,107,90) @(181,187,198) @(90,80,70) @(165,165,189)) 'menu'
    # Encounter option centres, measured on run 3's shot 025: the
    # "Pay 40 gold." line is fraction (0.452, 0.666), "Duel this
    # Druid." is (0.473, 0.640) of the 1792x1344 window.
    $p = Get-FracPoint -X 1024 -Y 408 -W 1792 -H 1344 -Fx 0.452 -Fy 0.666
    Assert-Equal 'frac encounter Pay x' $p.X 1834
    Assert-Equal 'frac encounter Pay y' $p.Y 1302
    $p = Get-FracPoint -X 1024 -Y 408 -W 1792 -H 1344 -Fx 0.473 -Fy 0.640
    Assert-Equal 'frac encounter Duel x' $p.X 1871
    Assert-Equal 'frac encounter Duel y' $p.Y 1268

    # Run-4: duel dialog kinds, from the actual window trees (run 2
    # tree 029 = ante, run 3 tree 032 = toss-result).
    Assert-Equal 'duel dialog ante by button' (Get-DuelDialogKind @('You will take the first turn', 'Your ante:') @('&Start the duel')) 'ante'
    Assert-Equal 'duel dialog ante by statics' (Get-DuelDialogKind @('Your ante:', 'Zaevil Hand ante:') @()) 'ante'
    Assert-Equal 'duel dialog toss-result' (Get-DuelDialogKind @('Sienetta won the toss', 'and has chosen to draw first.') @()) 'toss-result'
    # Run-5: the player-won variant (run 4 tree 041). Same "won the toss"
    # statics family, but the Play/Draw buttons are VISIBLE - a choice,
    # not a notice. Titles alone must NOT promote it: with the buttons
    # hidden (empty visible list) it stays toss-result.
    Assert-Equal 'duel dialog toss-choice' (Get-DuelDialogKind @('You won the coin toss.', 'Would you like to:') @('Play first', 'Draw first')) 'toss-choice'
    Assert-Equal 'duel dialog toss-choice one button' (Get-DuelDialogKind @('You won the coin toss.') @('Play first')) 'toss-choice'
    Assert-Equal 'duel dialog toss hidden buttons stay result' (Get-DuelDialogKind @('You won the coin toss.', 'Play first', 'Draw first', 'Would you like to:') @()) 'toss-result'
    Assert-Equal 'duel dialog ante beats toss-choice' (Get-DuelDialogKind @('You won the coin toss.', 'Your ante:') @('&Start the duel', 'Play first')) 'ante'
    Assert-Equal 'duel dialog video' (Get-DuelDialogKind @('Start of Duel') @()) 'video'
    Assert-Equal 'duel dialog unknown' (Get-DuelDialogKind @('Pick a card, any card') @('OK')) 'unknown'

    # Run-4: the verdict guard. Run 3's phase-3 bug, pinned: the game
    # had exited (window gone) and a 32.42% desktop-vs-menu diff was
    # still scored PASS. A dead window must FAIL at ANY diff.
    Assert-Equal 'verdict dead window huge diff' (Get-StepVerdict $false 32.42) 'FAIL'
    Assert-Equal 'verdict dead window no diff' (Get-StepVerdict $false 0) 'FAIL'
    Assert-Equal 'verdict alive wholesale' (Get-StepVerdict $true 32.42) 'PASS'
    Assert-Equal 'verdict alive nothing' (Get-StepVerdict $true 0.0) 'UNKNOWN'
    Assert-Equal 'verdict alive unmeasurable' (Get-StepVerdict $true (-1)) 'UNKNOWN'


    # Marathon pure functions, pinned to the run-4/run-5 photographs.
    Assert-Equal 'village run5 Celestine' (Get-VillageVerdict @(177,197,226) @(118,123,153)) 'True'
    Assert-Equal 'village world is not'   (Get-VillageVerdict @(83,78,69) @(49,54,41)) 'False'
    Assert-Equal 'village missing is not' (Get-VillageVerdict $null $null) 'False'
    Assert-Equal 'saveslot run4 centre'   (Get-SaveSlotVerdict @(186,140,97)) 'True'
    Assert-Equal 'saveslot world is not'  (Get-SaveSlotVerdict @(110,108,75)) 'False'
    $tb = Get-TownButton 'Leave'
    Assert-Near  'town Leave fx' $tb[0] 0.735
    Assert-Near  'town Leave fy' $tb[1] 0.604
    $p = Get-FracPoint -X 1024 -Y 408 -W 1792 -H 1344 -Fx $tb[0] -Fy $tb[1]
    Assert-Equal 'frac town Leave x' $p.X 2340
    Assert-Equal 'frac town Leave y' $p.Y 1219
    Assert-Equal 'town unknown is null' ($null -eq (Get-TownButton 'Dungeon')) 'True'
    Assert-Equal 'encounter rich pays'  (Get-EncounterStrategy 150 40) 'pay'
    Assert-Equal 'encounter poor duels' (Get-EncounterStrategy 50 40) 'duel'
    Assert-Equal 'encounter broke duels' (Get-EncounterStrategy 10 40) 'duel'
    Assert-Equal 'encounter unknown gold' (Get-EncounterStrategy (-1) 40) 'unknown'
    Assert-Equal 'duel policy ante'        (Get-DuelPolicyAction 'ante' $false $false 0 $false) 'start-duel'
    Assert-Equal 'duel policy toss-choice' (Get-DuelPolicyAction 'toss-choice' $false $false 0 $false) 'play-first'
    Assert-Equal 'duel policy toss-result' (Get-DuelPolicyAction 'toss-result' $false $false 0 $false) 'dismiss'
    Assert-Equal 'duel policy video waits' (Get-DuelPolicyAction 'video' $false $false 0 $false) 'wait'
    Assert-Equal 'duel policy table gone'  (Get-DuelPolicyAction '' $true $false 0 $true) 'done'
    Assert-Equal 'duel policy stall remedy' (Get-DuelPolicyAction '' $true $true 3 $false) 'remedy'
    Assert-Equal 'duel policy play turn'   (Get-DuelPolicyAction '' $true $false 0 $false) 'play-turn'
    Assert-Equal 'duel policy pass'        (Get-DuelPolicyAction '' $false $false 0 $false) 'pass'
    Assert-Equal 'hiccup crash'    (Get-HiccupGrade 'crash') 'crash'
    Assert-Equal 'hiccup softlock' (Get-HiccupGrade 'softlock') 'softlock'
    Assert-Equal 'hiccup visual'   (Get-HiccupGrade 'visual') 'visual'
    Assert-Equal 'hiccup other'    (Get-HiccupGrade 'weird') 'minor'
    Assert-Equal 'waypoint leg 0' (Get-WaypointLeg 0) 'NumPad8'
    Assert-Equal 'waypoint leg wraps' (Get-WaypointLeg 8) 'NumPad8'
    Assert-Equal 'save plan steps' ((Get-SaveRetryPlan) -join ',') 'focus-world,leave-village,resolve-encounter,refocus-retry'


    # Marathon v2: duel layout / rows / prompt / progress, pinned to
    # the run-1 trees (campaign) and deep run 5 trees (standalone).
    Assert-Equal 'handcount run1 eight' (Get-HandCountFromTitle 'Your hand (8)') '8'
    Assert-Equal 'handcount zero' (Get-HandCountFromTitle 'Your hand (0)') '0'
    Assert-Equal 'handcount opponent is not ours' (Get-HandCountFromTitle 'Opponent (7)') '-1'
    Assert-Equal 'handcount bare title' (Get-HandCountFromTitle 'Your hand') '-1'
    Assert-Equal 'layout run1 campaign 256x494' (Get-DuelLayout 256 494) 'list'
    Assert-Equal 'layout deep5 standalone 397x705' (Get-DuelLayout 397 705) 'list'
    Assert-Equal 'layout wide short is row' (Get-DuelLayout 1200 133) 'row'
    Assert-Equal 'layout empty is unknown' (Get-DuelLayout 0 0) 'unknown'
    Assert-Near  'row step run1' (Get-HandRowStep 873 1057 8 224) 26.2857 0.001
    Assert-Equal 'row click y top' (Get-HandRowClickY 873 1057 8 0 224) '886'
    Assert-Equal 'row click y bottom' (Get-HandRowClickY 873 1057 8 7 224) '1070'
    Assert-Equal 'row click y single' (Get-HandRowClickY 873 873 1 0 224) '985'
    Assert-Equal 'prompt discard' (Get-DuelPromptKind 'Select card to discard.') 'discard'
    Assert-Equal 'prompt main' (Get-DuelPromptKind 'Main phase (before combat): cast spells, play land') 'main'
    Assert-Equal 'prompt select' (Get-DuelPromptKind 'Select a creature to block') 'select'
    Assert-Equal 'prompt empty' (Get-DuelPromptKind '') ''
    Assert-Equal 'policy v2 discard selects' (Get-DuelPolicyAction '' $true $false 0 $false 'discard' $false $true) 'select-card'
    Assert-Equal 'policy v2 main plays first' (Get-DuelPolicyAction '' $true $false 0 $false 'main' $true $true) 'play-turn'
    Assert-Equal 'policy v2 main then prompt-ok' (Get-DuelPolicyAction '' $true $false 0 $false 'main' $true $false) 'prompt-ok'
    Assert-Equal 'policy v2 prompt-ok no hand' (Get-DuelPolicyAction '' $false $false 0 $false 'prompt' $true $true) 'prompt-ok'
    Assert-Equal 'progress count change' (Test-DuelProgress 8 7 'a' 'a' 0.1) 'True'
    Assert-Equal 'progress text change' (Test-DuelProgress 8 8 'a' 'b' 0.1) 'True'
    Assert-Equal 'progress picture change' (Test-DuelProgress 8 8 'a' 'a' 0.6) 'True'
    Assert-Equal 'progress none' (Test-DuelProgress 8 8 'a' 'a' 0.1) 'False'
    Assert-Equal 'gold display unknown' (Get-GoldDisplay (-1)) 'unknown'
    Assert-Equal 'gold display zero' (Get-GoldDisplay 0) '0'
    Assert-Equal 'gold display 150' (Get-GoldDisplay 150) '150'


    # Marathon v3: outcome integrity / loop breaker / save gate,
    # pinned to marathon run 2's evidence (the toss dialog that
    # 'won' 1,453 duels in ~4.7 s each, hands at (0)).
    Assert-Equal 'result toss-choice dialog is blind' (Get-DuelResultTextKind @('You won the coin toss.', 'Would you like to:', 'Play first', 'Draw first') 'toss-choice') ''
    Assert-Equal 'result coin toss title never a win' (Get-DuelResultTextKind @('You won the coin toss.') '') ''
    Assert-Equal 'result ante dialog is blind' (Get-DuelResultTextKind @('You won the duel!') 'ante') ''
    Assert-Equal 'result real win text' (Get-DuelResultTextKind @('You won the duel!') '') 'win'
    Assert-Equal 'result real lose text' (Get-DuelResultTextKind @('You have been defeated') '') 'lose'
    Assert-Equal 'result phase text is nothing' (Get-DuelResultTextKind @('Main phase (before combat): cast spells, play land') '') ''
    Assert-Equal 'outcome verified win' (Get-DuelOutcomeVerdict 'win' 7 120 $false) 'won'
    Assert-Equal 'outcome verified loss' (Get-DuelOutcomeVerdict 'lose' 6 90 $true) 'lost'
    Assert-Equal 'outcome toss-speed win is unverified' (Get-DuelOutcomeVerdict 'win' 0 5 $false) 'unverified'
    Assert-Equal 'outcome fast exit no hand aborted' (Get-DuelOutcomeVerdict '' 0 4.7 $true) 'aborted'
    Assert-Equal 'outcome dealt hand but too fast aborted' (Get-DuelOutcomeVerdict '' 7 30 $true) 'aborted'
    Assert-Equal 'outcome completed no text ended' (Get-DuelOutcomeVerdict '' 7 300 $true) 'ended'
    Assert-Equal 'outcome still playing' (Get-DuelOutcomeVerdict '' -1 10 $false) 'in-progress'
    Assert-Equal 'streak same sig increments' (Get-EncounterStreakNext 1 'sigA' 'sigA' $false) '2'
    Assert-Equal 'streak third sighting' (Get-EncounterStreakNext 2 'sigA' 'sigA' $false) '3'
    Assert-Equal 'streak new sig restarts' (Get-EncounterStreakNext 2 'sigA' 'sigB' $false) '1'
    Assert-Equal 'streak world verified restarts' (Get-EncounterStreakNext 4 'sigA' 'sigA' $true) '1'
    Assert-Equal 'streak action breaks at three' (Get-EncounterStreakAction 3 $false) 'break-loop'
    Assert-Equal 'streak action continues at two' (Get-EncounterStreakAction 2 $false) 'continue'
    Assert-Equal 'streak action world seen continues' (Get-EncounterStreakAction 5 $true) 'continue'
    Assert-Equal 'world verified plain' (Test-WorldVerified 'world-or-other' $false) 'True'
    Assert-Equal 'world not verified with table open' (Test-WorldVerified 'world-or-other' $true) 'False'
    Assert-Equal 'world not verified on encounter' (Test-WorldVerified 'encounter' $false) 'False'
    Assert-Equal 'leg counted on real change' (Get-LegCounted 25.0) 'True'
    Assert-Equal 'leg not counted when blocked' (Get-LegCounted 0.5) 'False'
    Assert-Equal 'leg not counted on no reading' (Get-LegCounted (-1)) 'False'
    Assert-Equal 'save gate world' (Get-SaveGateVerdict 'world-or-other' $false) 'save'
    Assert-Equal 'save gate encounter' (Get-SaveGateVerdict 'encounter' $false) 'blocked-encounter'
    Assert-Equal 'save gate duel table' (Get-SaveGateVerdict 'world-or-other' $true) 'blocked-duel'
    Assert-Equal 'save gate village' (Get-SaveGateVerdict 'village' $false) 'leave-village'
    Assert-Equal 'save gate menu' (Get-SaveGateVerdict 'menu' $false) 'blocked-screen'
    Assert-Equal 'snap ext key frame png' (Get-SnapExt $true) 'png'
    Assert-Equal 'snap ext routine jpg' (Get-SnapExt $false) 'jpg'


    # Marathon v4: death/stop/victory/backup/deck/pilot, pinned to
    # marathon run 3's evidence (the death screen that classified
    # as 'colour' after a real duel; the backup gap) and to the
    # game's own .dck files and editor trees.
    Assert-Equal 'death colour after duel in attempt' (Get-DeathVerdict 'colour' $true $true $false) 'death'
    Assert-Equal 'death colour in attempt no duel' (Get-DeathVerdict 'colour' $true $false $false) 'death'
    Assert-Equal 'death facemaker in attempt' (Get-DeathVerdict 'facemaker' $true $true $false) 'death'
    Assert-Equal 'creation colour in creation flow' (Get-DeathVerdict 'colour' $false $false $true) 'creation'
    Assert-Equal 'creation colour at entry no attempt' (Get-DeathVerdict 'colour' $false $false $false) 'unexpected'
    Assert-Equal 'death verdict world is not creation class' (Get-DeathVerdict 'world-or-other' $true $true $false) 'not-creation-class'
    Assert-Equal 'stop victory ends' (Get-SessionStopVerdict 'victory' 3 10 100 0) 'end-victory'
    Assert-Equal 'stop budget ends' (Get-SessionStopVerdict 'budget' 3 10 0 0) 'end-budget'
    Assert-Equal 'stop death restarts' (Get-SessionStopVerdict 'died' 3 10 100 0) 'restart'
    Assert-Equal 'stop death-menu restarts' (Get-SessionStopVerdict 'died-menu' 1 10 100 0) 'restart'
    Assert-Equal 'stop tenth death ends attempts' (Get-SessionStopVerdict 'died' 10 10 100 0) 'end-attempts'
    Assert-Equal 'stop death no time ends budget-death' (Get-SessionStopVerdict 'died' 3 10 5 0) 'end-budget-death'
    Assert-Equal 'stop one hiccup restarts' (Get-SessionStopVerdict 'hiccup' 2 10 100 1) 'restart'
    Assert-Equal 'stop two hiccups end' (Get-SessionStopVerdict 'hiccup' 2 10 100 2) 'end-hiccups'
    Assert-Equal 'stop crash ends session' (Get-SessionStopVerdict 'crash' 1 10 100 0) 'end-session'
    Assert-Equal 'stop stuck ends session' (Get-SessionStopVerdict 'stuck' 1 10 100 0) 'end-session'
    Assert-Equal 'victory arzakon defeated' (Get-VictoryTextKind @('Arzakon has been defeated!')) 'victory'
    Assert-Equal 'victory arzakon named only is nothing' (Get-VictoryTextKind @('The clue mentions Arzakon the archmage')) ''
    Assert-Equal 'victory saved shandalar' (Get-VictoryTextKind @('You have saved Shandalar!')) 'victory'
    Assert-Equal 'victory bare congratulations is nothing' (Get-VictoryTextKind @('Congratulations, planeswalker!')) ''
    Assert-Equal 'victory congratulations shandalar' (Get-VictoryTextKind @('Congratulations! Shandalar is free!')) 'victory'
    Assert-Equal 'victory toss text is nothing' (Get-VictoryTextKind @('You won the coin toss.')) ''
    Assert-Equal 'victory phase text is nothing' (Get-VictoryTextKind @('Main phase (before combat): cast spells, play land')) ''
    Assert-Equal 'backup root sve covered' (Get-BackupCovered 'MAGIC3.SVE') 'True'
    Assert-Equal 'backup root fce covered' (Get-BackupCovered 'MAGIC3.fce') 'True'
    Assert-Equal 'backup root map covered' (Get-BackupCovered 'MAGIC5.map') 'True'
    Assert-Equal 'backup savedescs covered' (Get-BackupCovered 'saveDescs') 'True'
    Assert-Equal 'backup savegame covered' (Get-BackupCovered 'SaveGame\AUTOSAVE.E1M') 'True'
    Assert-Equal 'backup decks covered' (Get-BackupCovered 'DECKS\0010.dck') 'True'
    Assert-Equal 'backup faceart covered' (Get-BackupCovered 'FaceArt\fb1') 'True'
    Assert-Equal 'backup screenname covered' (Get-BackupCovered 'ScreenNames\player.scn') 'True'
    Assert-Equal 'backup exe refused' (Get-BackupCovered 'magic.exe') 'False'
    Assert-Equal 'backup dll refused' (Get-BackupCovered 'mtgfix.dll') 'False'
    Assert-Equal 'backup statwin tmp refused' (Get-BackupCovered 'Statwin\statscrn.tmp') 'False'
    Assert-Equal 'backup nested sve refused' (Get-BackupCovered 'Sub\MAGIC3.SVE') 'False'
    $dckFixture = "Undead Knight (Bl, 4th Edition)`r`n`r`n.239`t22`tSwamp`r`n.16`t4`tBlack Knight`r`n.70`t2`tDrudge Skeletons`r`n`r`n.vNone`r`n.242`t3`tTerror`r`n.vBlack`r`n.24`t3`tBog Wraith`r`n"
    $dckParsed = ConvertFrom-DckText $dckFixture
    Assert-Equal 'dck parse name' $dckParsed.Name 'Undead Knight (Bl, 4th Edition)'
    Assert-Equal 'dck parse main count' $dckParsed.Cards.Count 3
    Assert-Equal 'dck parse first card' $dckParsed.Cards[0].Card 'Swamp'
    Assert-Equal 'dck parse first count' $dckParsed.Cards[0].Count 22
    Assert-Equal 'dck parse first id' $dckParsed.Cards[0].Id 239
    Assert-Equal 'dck parse sideboard count' $dckParsed.Sideboard.Count 2
    Assert-Equal 'deck total from stats title' (Get-DeckTotalFromTitle 'Stats (46 cards)') 46
    Assert-Equal 'deck total from non-stats title' (Get-DeckTotalFromTitle 'Deck Info') -1
    Assert-Equal 'deck size 46 is over' (Get-DeckSizeVerdict 46) 'over'
    Assert-Equal 'deck size 40 is target' (Get-DeckSizeVerdict 40) 'target'
    Assert-Equal 'deck size 35 is under' (Get-DeckSizeVerdict 35) 'under'
    Assert-Equal 'deck size unknown' (Get-DeckSizeVerdict (-1)) 'unknown'
    $poolGreen = @(
        @{ Name = 'Forest'; Count = 24; Colour = 'G'; Cost = 0; Type = 'Land'; Rating = 3 },
        @{ Name = 'Grizzly Bears'; Count = 4; Colour = 'G'; Cost = 2; Type = 'Creature'; Rating = 3 },
        @{ Name = 'Hill Giant'; Count = 4; Colour = 'G'; Cost = 4; Type = 'Creature'; Rating = 2 },
        @{ Name = 'War Mammoth'; Count = 4; Colour = 'G'; Cost = 4; Type = 'Creature'; Rating = 3 },
        @{ Name = 'Craw Wurm'; Count = 4; Colour = 'G'; Cost = 6; Type = 'Creature'; Rating = 2 },
        @{ Name = 'Giant Growth'; Count = 4; Colour = 'G'; Cost = 1; Type = 'Spell'; Rating = 3 },
        @{ Name = 'Naturalize-ish Remedy'; Count = 2; Colour = 'G'; Cost = 2; Type = 'Removal'; Rating = 4 },
        @{ Name = 'Llanowar Elves'; Count = 4; Colour = 'G'; Cost = 1; Type = 'Creature'; Rating = 4 },
        @{ Name = 'Lightning Bolt'; Count = 4; Colour = 'R'; Cost = 1; Type = 'Removal'; Rating = 5 },
        @{ Name = 'Mountain'; Count = 10; Colour = 'R'; Cost = 0; Type = 'Land'; Rating = 3 }
    )
    Assert-Equal 'main colour picks green over splash red' (Get-MainColourChoice $poolGreen) 'G'
    Assert-Equal 'main colour empty pool' (Get-MainColourChoice @()) ''
    $planGreen = Get-DeckPlan $poolGreen 'G'
    Assert-Equal 'plan size is 40' $planGreen.Size 40
    Assert-Equal 'plan lands 17' $planGreen.Lands 17
    Assert-Equal 'plan creatures in band' ($planGreen.Creatures -ge 14 -and $planGreen.Creatures -le 17) 'True'
    Assert-Equal 'plan removal included' ($planGreen.Removal -ge 1) 'True'
    Assert-Equal 'plan has no off-colour bolt' (@($planGreen.Cards | Where-Object { $_.Name -eq 'Lightning Bolt' }).Count) 0
    Assert-Equal 'plan has no mountain' (@($planGreen.Cards | Where-Object { $_.Name -eq 'Mountain' }).Count) 0
    Assert-Equal 'plan forest count is lands' (@($planGreen.Cards | Where-Object { $_.Name -eq 'Forest' })[0].Count) 17
    Assert-Equal 'plan copy cap holds' (@($planGreen.Cards | Where-Object { $_.Count -gt 4 -and $_.Name -ne 'Forest' }).Count) 0
    $planBig = Get-DeckPlan @(
        @{ Name = 'Forest'; Count = 24; Colour = 'G'; Cost = 0; Type = 'Land'; Rating = 3 },
        @{ Name = 'Big Wurm A'; Count = 4; Colour = 'G'; Cost = 6; Type = 'Creature'; Rating = 5 },
        @{ Name = 'Big Wurm B'; Count = 4; Colour = 'G'; Cost = 7; Type = 'Creature'; Rating = 5 },
        @{ Name = 'Small Bear'; Count = 4; Colour = 'G'; Cost = 2; Type = 'Creature'; Rating = 3 },
        @{ Name = 'Small Bear B'; Count = 4; Colour = 'G'; Cost = 2; Type = 'Creature'; Rating = 3 },
        @{ Name = 'Small Bear C'; Count = 4; Colour = 'G'; Cost = 3; Type = 'Creature'; Rating = 3 },
        @{ Name = 'Small Bear D'; Count = 4; Colour = 'G'; Cost = 3; Type = 'Creature'; Rating = 3 }
    ) 'G'
    $bigInPlan = 0; foreach ($c in $planBig.Cards) { if (@('Big Wurm A', 'Big Wurm B') -contains $c.Name) { $bigInPlan += $c.Count } }
    Assert-Equal 'plan curve cap: at most 6 cards at 5+' ($bigInPlan -le 6) 'True'
    $diffDeck = Get-DeckDiff @(@{ Name = 'Forest'; Count = 20 }, @{ Name = 'Old Card'; Count = 3 }) @(@{ Name = 'Forest'; Count = 17 }, @{ Name = 'New Card'; Count = 2 })
    Assert-Equal 'diff add list' $diffDeck.Add.Count 1
    Assert-Equal 'diff add card' $diffDeck.Add[0].Name 'New Card'
    Assert-Equal 'diff remove list' $diffDeck.Remove.Count 2
    Assert-Equal 'postclick played card in main: no enter' (Get-PostClickAdvance 'play-turn' 'main' $true) 'none'
    Assert-Equal 'postclick refused card in main: confirm only' (Get-PostClickAdvance 'play-turn' 'main' $false) 'confirm-only'
    Assert-Equal 'postclick selection click is the answer' (Get-PostClickAdvance 'select-card' 'discard' $true) 'none'
    Assert-Equal 'postclick other action keeps enter' (Get-PostClickAdvance 'pass' '' $false) 'enter'
    Assert-Equal 'attack prompt named' (Get-AttackPromptVerdict 'Declare your attackers') 'True'
    Assert-Equal 'attack prompt main phase is not attack' (Get-AttackPromptVerdict 'Main phase (before combat): cast spells, play land') 'False'
    Assert-Equal 'block prompt named' (Get-BlockPromptVerdict 'Select a blocker') 'True'
    Assert-Equal 'block prompt discard is not block' (Get-BlockPromptVerdict 'Select card to discard.') 'False'
    Assert-Equal 'attack into empty board' (Get-AttackDecision 3 0) 'attack-all'
    Assert-Equal 'attack into smaller board' (Get-AttackDecision 4 2) 'attack-all'
    Assert-Equal 'attack outnumbered holds' (Get-AttackDecision 2 4) 'hold'
    Assert-Equal 'attack even board holds' (Get-AttackDecision 3 3) 'hold'
    Assert-Equal 'attack no creatures holds' (Get-AttackDecision 0 0) 'hold'


    # Marathon v5: story panel (calibrated on run 4's stuck frame,
    # marathon run 1's panel frames, and deep run 5's mid-duel
    # negatives), stall remedy order, and the OCR pure logic
    # (parsers, card table, dialog actions) on synthetic fixtures -
    # live OCR cannot run here, so everything downstream of the
    # engine is pinned offline.
    Assert-Equal 'panel run4 stuck frame stats' (Get-StoryPanelVerdict 0.740 0.160 7344) 'panel'
    Assert-Equal 'panel marathon run1 frame stats' (Get-StoryPanelVerdict 0.747 0.147 7344) 'panel'
    Assert-Equal 'panel negative e60 dark board no yellow' (Get-StoryPanelVerdict 0.364 0.004 7344) ''
    Assert-Equal 'panel negative duel table' (Get-StoryPanelVerdict 0.012 0.010 7344) ''
    Assert-Equal 'panel negative first table' (Get-StoryPanelVerdict 0.156 0.000 7344) ''
    Assert-Equal 'panel dark fill without yellow text is not panel' (Get-StoryPanelVerdict 0.85 0.005 7344) ''
    Assert-Equal 'panel yellow without dark fill is not panel' (Get-StoryPanelVerdict 0.20 0.25 7344) ''
    Assert-Equal 'panel too few samples is not panel' (Get-StoryPanelVerdict 0.90 0.50 10) ''
    Assert-Near 'panel centre fx' (Get-StoryPanelCentre).Fx 0.528 0.001
    Assert-Near 'panel centre fy' (Get-StoryPanelCentre).Fy 0.592 0.001
    Assert-Equal 'remedy panel first' (Get-StallRemedyAction $true 0 0) 'dismiss-panel'
    Assert-Equal 'remedy panel second dismissal' (Get-StallRemedyAction $true 2 5) 'dismiss-panel'
    Assert-Equal 'remedy panel after 3 dismissals is ladder' (Get-StallRemedyAction $true 3 0) 'ladder'
    Assert-Equal 'remedy no panel is ladder' (Get-StallRemedyAction $false 0 0) 'ladder'
    Assert-Equal 'ocr norm confusions' (Get-OcrNorm 'Scryb  Sprites! 5wamp') 'scryb sprites swamp'
    Assert-Equal 'ocr selftest clean read' (Get-OcrSelfTestVerdict 'SHANDALAR 12345') 'True'
    Assert-Equal 'ocr selftest noisy read' (Get-OcrSelfTestVerdict '5HANDALAR 12345') 'True'
    Assert-Equal 'ocr selftest wrong text' (Get-OcrSelfTestVerdict 'hello world') 'False'
    Assert-Equal 'ocr integers count' (@(Get-OcrIntegers 'gold 30 food 43').Count) 2
    Assert-Equal 'ocr integers first' (@(Get-OcrIntegers 'gold 30 food 43')[0]) 30
    Assert-Equal 'world status integers' (@(Get-WorldStatusFromOcr '30 43 46/46 10').Count) 5
    Assert-Equal 'world status gold' (@(Get-WorldStatusFromOcr '30 43 46/46 10')[0]) 30
    Assert-Equal 'world status life' (@(Get-WorldStatusFromOcr '30 43 46/46 10')[4]) 10
    Assert-Equal 'edit distance kitten sitting' (Get-EditDistance 'kitten' 'sitting') 3
    Assert-Equal 'edit distance same' (Get-EditDistance 'forest' 'forest') 0
    Assert-Equal 'card info grizzly cost' (Get-CardInfo 'Grizzly Bears').Cost 2
    Assert-Equal 'card info forest is land' (Get-CardInfo 'Forest').Type 'Land'
    Assert-Equal 'card info noisy falcon' (Get-CardInfo 'Zephyr Fa1con').Name 'Zephyr Falcon'
    Assert-Equal 'card info one-edit match' (Get-CardInfo 'Grizzly Bear').Name 'Grizzly Bears'
    Assert-Equal 'card info unknown is null' ($null -eq (Get-CardInfo 'Totally Fake Card')) 'True'
    $handFixture = ConvertFrom-OcrHandText 'Scryb Sprites Ironroot Treefolk Swamp Forest Amulet of Kroog Zephyr Fa1con'
    Assert-Equal 'hand parse count' $handFixture.Cards.Count 6
    Assert-Equal 'hand parse first' $handFixture.Cards[0].Name 'Scryb Sprites'
    Assert-Equal 'hand parse falcon last' $handFixture.Cards[5].Name 'Zephyr Falcon'
    Assert-Equal 'hand parse no unknowns' $handFixture.Unknown.Count 0
    $handNoisy = ConvertFrom-OcrHandText 'Forest xyzzy Grizzly Bears'
    Assert-Equal 'hand parse noisy cards' $handNoisy.Cards.Count 2
    Assert-Equal 'hand parse noisy unknown token' $handNoisy.Unknown[0] 'xyzzy'
    $handDup = ConvertFrom-OcrHandText 'Forest Forest Swamp'
    Assert-Equal 'hand parse duplicates kept' $handDup.Cards.Count 3
    $orderFixture = Get-HandPlayOrder @(
        @{ Name = 'Craw Wurm'; Cost = 6; Type = 'Creature' },
        @{ Name = 'Forest'; Cost = 0; Type = 'Land' },
        @{ Name = 'Llanowar Elves'; Cost = 1; Type = 'Creature' },
        @{ Name = 'Swamp'; Cost = 0; Type = 'Land' }
    )
    Assert-Equal 'play order lands first then cost desc' ($orderFixture -join ',') '1,3,0,2'
    Assert-Equal 'dialog panel beats words' (Get-DialogActionFromOcr 'you must pay for the privilege' $true) 'dismiss-panel'
    Assert-Equal 'dialog ok word' (Get-DialogActionFromOcr 'press ok to continue' $false) 'click-word:ok'
    Assert-Equal 'dialog leave word' (Get-DialogActionFromOcr 'leave the village' $false) 'click-word:leave'
    Assert-Equal 'dialog concede is last resort' (Get-DialogActionFromOcr 'concede the duel' $false) 'click-word:concede'
    Assert-Equal 'dialog pay word' (Get-DialogActionFromOcr 'pay 40 gold' $false) 'click-word:pay'
    Assert-Equal 'dialog narrative gets centre dismiss' (Get-DialogActionFromOcr 'the ancient guardian rises from the deep water and speaks in a voice like grinding stone and thunder' $false) 'dismiss-centre'
    Assert-Equal 'dialog phase text is none' (Get-DialogActionFromOcr 'main phase cast spells play land' $false) 'none'
    Assert-Equal 'dialog empty is none' (Get-DialogActionFromOcr '' $false) 'none'
    Assert-Equal 'transition two signals verified' (Get-TransitionVerdict $true $true $false) 'verified'
    Assert-Equal 'transition one signal single' (Get-TransitionVerdict $true $false $false) 'single'
    Assert-Equal 'transition no signal none' (Get-TransitionVerdict $false $false $false) 'none'


    # Marathon v6: cast discipline (the run-5 fixture first),
    # target availability/choice, panel gating, remedy plan.
    $ptCard = Get-CardInfo 'Phantasmal Terrain'
    Assert-Equal 'v6 pt target kind' $ptCard.Target 'land'
    Assert-Equal 'v6 pt generic' $ptCard.Generic 2
    Assert-Equal 'v6 pt pips' $ptCard.Pips 'U'
    Assert-Equal 'v6 pt total cost' $ptCard.Cost 3
    $swampL = Get-CardInfo 'Swamp'; $forestL = Get-CardInfo 'Forest'; $islandL = Get-CardInfo 'Island'; $mountL = Get-CardInfo 'Mountain'
    # RUN 5'S EXACT BOARD: Phantasmal Terrain, one Swamp in play.
    Assert-Equal 'v6 RUN5 FIXTURE pt vs one swamp not castable' (Get-CastVerdict $ptCard @($swampL) 1 $true).Verdict 'not-castable'
    Assert-Equal 'v6 pt payable with island forest island' (Get-CastVerdict $ptCard @($islandL, $forestL, $islandL) 3 $true).Verdict 'castable'
    Assert-Equal 'v6 pt no target not castable' (Get-CastVerdict $ptCard @($islandL, $forestL, $islandL) 3 $false).Verdict 'not-castable'
    Assert-Equal 'v6 pt pip impossible under permanent bound' (Get-CastVerdict $ptCard @($swampL, $forestL, $swampL) 3 $true).Verdict 'not-castable'
    Assert-Equal 'v6 grizzly forest plus swamp castable' (Get-CastVerdict (Get-CardInfo 'Grizzly Bears') @($forestL, $swampL) 2 $true).Verdict 'castable'
    Assert-Equal 'v6 grizzly one forest alone not castable' (Get-CastVerdict (Get-CardInfo 'Grizzly Bears') @($forestL) 1 $true).Verdict 'not-castable'
    Assert-Equal 'v6 grizzly no green source not castable' (Get-CastVerdict (Get-CardInfo 'Grizzly Bears') @($swampL, $islandL) 2 $true).Verdict 'not-castable'
    Assert-Equal 'v6 grizzly unreadable base is unknown' (Get-CastVerdict (Get-CardInfo 'Grizzly Bears') @($swampL) 3 $true).Verdict 'unknown'
    Assert-Equal 'v6 black knight two swamps castable' (Get-CastVerdict (Get-CardInfo 'Black Knight') @($swampL, $swampL) 2 $true).Verdict 'castable'
    Assert-Equal 'v6 black knight one swamp not castable' (Get-CastVerdict (Get-CardInfo 'Black Knight') @($swampL) 1 $true).Verdict 'not-castable'
    Assert-Equal 'v6 bolt one mountain castable' (Get-CastVerdict (Get-CardInfo 'Lightning Bolt') @($mountL) 1 $true).Verdict 'castable'
    Assert-Equal 'v6 terror no creature target not castable' (Get-CastVerdict (Get-CardInfo 'Terror') @($swampL, $forestL) 2 $false).Verdict 'not-castable'
    Assert-Equal 'v6 unknown card not castable' (Get-CastVerdict $null @($forestL) 1 $true).Verdict 'not-castable'
    Assert-Equal 'v6 land always castable' (Get-CastVerdict $forestL @() 0 $true).Verdict 'castable'
    Assert-Equal 'v6 craw wurm too expensive not castable' (Get-CastVerdict (Get-CardInfo 'Craw Wurm') @($forestL, $forestL, $swampL) 3 $true).Verdict 'not-castable'
    Assert-Equal 'v6 target avail land needs opp permanent' (Get-TargetAvailable $ptCard 2 0) 'False'
    Assert-Equal 'v6 target avail land ok' (Get-TargetAvailable $ptCard 2 1) 'True'
    Assert-Equal 'v6 target avail beneficial needs own' (Get-TargetAvailable (Get-CardInfo 'Giant Growth') 0 3) 'False'
    Assert-Equal 'v6 target avail any always' (Get-TargetAvailable (Get-CardInfo 'Lightning Bolt') 0 0) 'True'
    $boardLands = @($forestL, $forestL, $swampL)
    $vHand = @((Get-CardInfo 'Phantasmal Terrain'), (Get-CardInfo 'Swamp'), (Get-CardInfo 'Grizzly Bears'), (Get-CardInfo 'Craw Wurm'), (Get-CardInfo 'Forest'))
    $vVerdicts = @($vHand | ForEach-Object { Get-CastVerdict $_ $boardLands 3 $true })
    $vOrder = Get-CastablePlayOrder $vHand $vVerdicts
    Assert-Equal 'v6 gated order lands then castable' ($vOrder.Order -join ',') '1,4,2'
    Assert-Equal 'v6 gated order skipped count' $vOrder.Skipped.Count 2
    $kidA = @{ X = 100; Y = 100; W = 50; H = 50 }
    $kidB = @{ X = 300; Y = 100; W = 80; H = 80 }
    $kidC = @{ X = 500; Y = 100; W = 60; H = 60 }
    Assert-Equal 'v6 target land first opp card' (Get-TargetChoice 'land' $false @($kidA) @($kidB, $kidC)).Index 0
    Assert-Equal 'v6 target land centre x' (Get-TargetChoice 'land' $false @($kidA) @($kidB, $kidC)).Cx 340
    Assert-Equal 'v6 target creature largest opp' (Get-TargetChoice 'creature' $false @($kidA) @($kidC, $kidB)).Index 1
    Assert-Equal 'v6 target creature beneficial own largest' (Get-TargetChoice 'creature' $true @($kidC, $kidB) @($kidA)).Side 'player'
    Assert-Equal 'v6 target any no creatures is face' (Get-TargetChoice 'any' $false @($kidA) @()).Side 'opponent-face'
    Assert-Equal 'v6 target artifact no opp is none' (Get-TargetChoice 'artifact' $false @($kidA) @()).Side 'none'
    Assert-Equal 'v6 target creature no opp is none' (Get-TargetChoice 'creature' $false @($kidA) @()).Side 'none'
    Assert-Equal 'v6 panel mid-duel live prompt is fixture' (Get-PanelBlockingVerdict $true $true $true) 'fixture'
    Assert-Equal 'v6 panel no prompt is blocking' (Get-PanelBlockingVerdict $true $false $true) 'blocking'
    Assert-Equal 'v6 panel pre-deal is blocking' (Get-PanelBlockingVerdict $true $true $false) 'blocking'
    Assert-Equal 'v6 panel absent is fixture' (Get-PanelBlockingVerdict $false $false $false) 'fixture'
    Assert-Equal 'v6 plan panel no prompt dismisses' (Get-StallRemedyPlan $true $false $true 0 0 0) 'dismiss-panel'
    Assert-Equal 'v6 plan panel live prompt is NOT dismiss' (Get-StallRemedyPlan $true $true $true 0 0 1) 'cancel-pending'
    Assert-Equal 'v6 plan first stall is handler' (Get-StallRemedyPlan $false $true $true 0 0 0) 'generic-handler'
    Assert-Equal 'v6 plan cancel after handler' (Get-StallRemedyPlan $false $true $true 0 0 1) 'cancel-pending'
    Assert-Equal 'v6 plan cancels exhausted is ladder' (Get-StallRemedyPlan $false $true $true 0 2 3) 'ladder'
    Assert-Equal 'v6 plan panel dismissals exhausted falls through' (Get-StallRemedyPlan $true $false $true 3 0 0) 'generic-handler'

    Write-Host ''
    Write-Host ("SelfTest: {0} checks, {1} failure(s)." -f $script:TestCount, $script:TestFails)
    if ($script:TestFails -gt 0) { exit 1 }
    exit 0
}

# ---------------------------------------------------------------------------
# Native helpers. Display machinery is the Dec 11 harness's, proven on
# the test rig (DEVMODEW/DISPLAY_DEVICEW offsets verified against the Windows
# headers there); window-tree enumeration and SendInput are new.
#
# Input choice (UI map 4.2): SendInput + SetCursorPos, not PostMessage.
# Real input goes through the normal path - Windows virtualises coordinates
# for the DPI-unaware game, hover/WM_MOUSEMOVE happens (difficulty and colour
# are hover-highlight menus), double-clicks are genuine. SetCursorPos is
# virtual-desktop aware, which sidesteps SendInput's 0-65535 absolute
# normalisation over a 7680x2160 desktop entirely; SendInput then sends
# buttons and keys only.
# ---------------------------------------------------------------------------
$nativeCode = @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

public class DeepDisplay { public string Name; public bool Primary; public byte[] Mode; }

public class DeepWin {
    public long Hwnd; public long Parent; public int Pid;
    public string Title; public string ClassName;
    public int X; public int Y; public int W; public int H;
    public bool Visible; public bool Enabled; public long Style; public long ExStyle;
}

public static class DeepNative {
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [StructLayout(LayoutKind.Sequential)]
    struct RECT { public int Left; public int Top; public int Right; public int Bottom; }
    [StructLayout(LayoutKind.Sequential)]
    struct POINT { public int X; public int Y; }

    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern bool EnumChildWindows(IntPtr parent, EnumProc cb, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindowEnabled(IntPtr h);
    [DllImport("user32.dll")] static extern bool IsWindow(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern IntPtr GetParent(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetWindowLongW")]
    static extern int GetWindowLongW(IntPtr h, int index);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    [DllImport("user32.dll")] static extern bool PostMessageW(IntPtr h, uint msg, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern IntPtr GetConsoleWindow();
    [DllImport("user32.dll")] static extern bool SetProcessDpiAwarenessContext(IntPtr ctx);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern uint GetDpiForSystem();
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll")] static extern short GetKeyState(int vk);
    [DllImport("user32.dll")] static extern uint MapVirtualKeyW(uint code, uint mapType);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplaySettingsW(string dev, int mode, byte[] dm);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsW")]
    static extern int ChangeDisplaySettingsNull(IntPtr dm, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern bool EnumDisplayDevicesW(string dev, uint i, byte[] dd, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
    static extern int ChangeDisplaySettingsExDm(string dev, byte[] dm, IntPtr hwnd, uint flags, IntPtr p);
    [DllImport("user32.dll", CharSet = CharSet.Unicode, EntryPoint = "ChangeDisplaySettingsExW")]
    static extern int ChangeDisplaySettingsExNull(string dev, IntPtr dm, IntPtr hwnd, uint flags, IntPtr p);

    // SendInput. INPUT is 40 bytes on x64 (4 type + 4 padding + 32 union),
    // 28 on x86; the sequential/explicit layout below lets the marshaller
    // work that out, and Marshal.SizeOf is what we pass as cbSize - never a
    // remembered constant.
    [StructLayout(LayoutKind.Sequential)]
    struct MOUSEINPUT { public int dx; public int dy; public uint mouseData;
                        public uint dwFlags; public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Sequential)]
    struct KEYBDINPUT { public ushort wVk; public ushort wScan; public uint dwFlags;
                        public uint time; public IntPtr dwExtraInfo; }
    [StructLayout(LayoutKind.Explicit)]
    struct InputUnion {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct INPUT { public uint type; public InputUnion u; }
    [DllImport("user32.dll", SetLastError = true)]
    static extern uint SendInput(uint n, INPUT[] inputs, int cbSize);

    public static string MakeDpiAware() {
        // Before any window/screenshot work, or Windows lies about pixels on
        // a 175% desktop and every coordinate in this script is wrong.
        try { if (SetProcessDpiAwarenessContext(new IntPtr(-4))) return "per-monitor-v2"; } catch { }
        try { if (SetProcessDPIAware()) return "system-aware"; } catch { }
        return "unaware (coordinates may be scaled - results suspect)";
    }
    public static int SystemDpi() { try { return (int)GetDpiForSystem(); } catch { return 0; } }
    public static bool NumLockOn() { try { return (GetKeyState(0x90) & 1) != 0; } catch { return false; } }
    public static bool AsyncDown(int vk) { try { return (GetAsyncKeyState(vk) & 0x8000) != 0; } catch { return false; } }

    public static void MinimizeConsole() {
        try { IntPtr h = GetConsoleWindow(); if (h != IntPtr.Zero) ShowWindow(h, 6); } catch { }  // SW_MINIMIZE
    }
    public static void RestoreConsole() {
        try { IntPtr h = GetConsoleWindow();
              if (h != IntPtr.Zero) { ShowWindow(h, 9); SetForegroundWindow(h); } } catch { }     // SW_RESTORE
    }

    static DeepWin Describe(IntPtr h) {
        uint pid; GetWindowThreadProcessId(h, out pid);
        StringBuilder t = new StringBuilder(512);
        StringBuilder c = new StringBuilder(256);
        GetWindowTextW(h, t, t.Capacity);
        GetClassNameW(h, c, c.Capacity);
        RECT r; GetWindowRect(h, out r);
        DeepWin w = new DeepWin();
        w.Hwnd = h.ToInt64(); w.Parent = GetParent(h).ToInt64(); w.Pid = (int)pid;
        w.Title = t.ToString(); w.ClassName = c.ToString();
        w.X = r.Left; w.Y = r.Top; w.W = r.Right - r.Left; w.H = r.Bottom - r.Top;
        w.Visible = IsWindowVisible(h); w.Enabled = IsWindowEnabled(h);
        w.Style = (long)(uint)GetWindowLongW(h, -16);    // GWL_STYLE
        w.ExStyle = (long)(uint)GetWindowLongW(h, -20);  // GWL_EXSTYLE
        return w;
    }
    public static List<DeepWin> GetWindows() {
        List<DeepWin> list = new List<DeepWin>();
        EnumWindows(delegate(IntPtr h, IntPtr l) {
            try { list.Add(Describe(h)); } catch { }
            return true;
        }, IntPtr.Zero);
        return list;
    }
    public static List<DeepWin> GetChildren(long hwnd) {
        List<DeepWin> list = new List<DeepWin>();
        IntPtr h = new IntPtr(hwnd);
        if (!IsWindow(h)) return list;
        EnumChildWindows(h, delegate(IntPtr c, IntPtr l) {
            try { list.Add(Describe(c)); } catch { }
            return true;
        }, IntPtr.Zero);
        return list;
    }
    public static DeepWin GetOne(long hwnd) {
        IntPtr h = new IntPtr(hwnd);
        if (!IsWindow(h)) return null;
        try { return Describe(h); } catch { return null; }
    }
    public static long ForegroundHwnd() { try { return GetForegroundWindow().ToInt64(); } catch { return 0; } }
    public static int ForegroundPid() {
        try { uint pid; GetWindowThreadProcessId(GetForegroundWindow(), out pid); return (int)pid; }
        catch { return 0; }
    }
    public static bool Activate(long hwnd) {
        try { IntPtr h = new IntPtr(hwnd); BringWindowToTop(h); return SetForegroundWindow(h); }
        catch { return false; }
    }
    public static bool PostClose(long hwnd) {
        try { return PostMessageW(new IntPtr(hwnd), 0x0010, IntPtr.Zero, IntPtr.Zero); }  // WM_CLOSE
        catch { return false; }
    }

    public static bool SetCursor(int x, int y) { try { return SetCursorPos(x, y); } catch { return false; } }
    public static string CursorPos() {
        try { POINT p; if (GetCursorPos(out p)) return p.X + "," + p.Y; } catch { }
        return "?";
    }
    // flags: LEFTDOWN 0x0002 LEFTUP 0x0004 RIGHTDOWN 0x0008 RIGHTUP 0x0010
    //        WHEEL 0x0800 (data = signed delta, 120 per notch)
    public static int Mouse(uint flags, int data) {
        INPUT[] a = new INPUT[1];
        a[0].type = 0;  // INPUT_MOUSE
        a[0].u.mi.dwFlags = flags;
        a[0].u.mi.mouseData = (uint)data;
        return (int)SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }
    public static int KeyVk(int vk, bool down) {
        INPUT[] a = new INPUT[1];
        a[0].type = 1;  // INPUT_KEYBOARD
        a[0].u.ki.wVk = (ushort)vk;
        a[0].u.ki.wScan = (ushort)MapVirtualKeyW((uint)vk, 0);
        a[0].u.ki.dwFlags = down ? 0u : 0x0002u;  // KEYEVENTF_KEYUP
        return (int)SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }
    public static int KeyUnicode(int ch, bool down) {
        INPUT[] a = new INPUT[1];
        a[0].type = 1;
        a[0].u.ki.wVk = 0;
        a[0].u.ki.wScan = (ushort)ch;
        a[0].u.ki.dwFlags = 0x0004u | (down ? 0u : 0x0002u);  // KEYEVENTF_UNICODE
        return (int)SendInput(1, a, Marshal.SizeOf(typeof(INPUT)));
    }

    // DEVMODEW 220 bytes; dmSize 68, dmFields 72, dmPosition 76/80,
    // dmDisplayOrientation 84, dmBitsPerPel 168, dmPelsWidth 172,
    // dmPelsHeight 176, dmDisplayFrequency 184. DISPLAY_DEVICEW 840 bytes;
    // cb 0, DeviceName 4, StateFlags 324. (Dec 11 harness, header-verified.)
    public static List<DeepDisplay> GetDisplays() {
        List<DeepDisplay> list = new List<DeepDisplay>();
        for (uint i = 0; i < 64; i++) {
            byte[] dd = new byte[840];
            BitConverter.GetBytes(840).CopyTo(dd, 0);
            if (!EnumDisplayDevicesW(null, i, dd, 0)) break;
            int state = BitConverter.ToInt32(dd, 324);
            if ((state & 0x00000001) == 0) continue;
            string name = Encoding.Unicode.GetString(dd, 4, 64).TrimEnd('\0');
            byte[] dm = new byte[220];
            BitConverter.GetBytes((short)220).CopyTo(dm, 68);
            if (!EnumDisplaySettingsW(name, -1, dm)) continue;
            DeepDisplay d = new DeepDisplay();
            d.Name = name; d.Primary = (state & 0x00000004) != 0; d.Mode = dm;
            list.Add(d);
        }
        return list;
    }
    public static string ModeText(byte[] dm) {
        if (dm == null || dm.Length < 220) return "(unknown)";
        return BitConverter.ToInt32(dm, 172) + "x" + BitConverter.ToInt32(dm, 176)
             + " " + BitConverter.ToInt32(dm, 168) + "bpp "
             + BitConverter.ToInt32(dm, 184) + "Hz at ("
             + BitConverter.ToInt32(dm, 76) + "," + BitConverter.ToInt32(dm, 80) + ")"
             + (BitConverter.ToInt32(dm, 84) != 0 ? " rotated " + BitConverter.ToInt32(dm, 84) : "");
    }
    public static bool SameMode(byte[] a, byte[] b) {
        if (a == null || b == null) return false;
        int[] offs = new int[] { 76, 80, 84, 168, 172, 176, 184 };
        foreach (int o in offs) if (BitConverter.ToInt32(a, o) != BitConverter.ToInt32(b, o)) return false;
        return true;
    }
    public static int StageDisplay(string name, byte[] saved, bool primary) {
        byte[] dm = (byte[])saved.Clone();
        BitConverter.GetBytes((short)220).CopyTo(dm, 68);
        int fields = 0x00080000 | 0x00100000 | 0x00040000 | 0x00400000 | 0x00000020 | 0x00000080;
        BitConverter.GetBytes(fields).CopyTo(dm, 72);
        uint flags = 0x10000000;                        // CDS_NORESET
        if (primary) flags |= 0x00000010;               // CDS_SET_PRIMARY
        return ChangeDisplaySettingsExDm(name, dm, IntPtr.Zero, flags, IntPtr.Zero);
    }
    public static int ApplyDisplays() {
        return ChangeDisplaySettingsExNull(null, IntPtr.Zero, IntPtr.Zero, 0, IntPtr.Zero);
    }
    public static int ResetMode() { return ChangeDisplaySettingsNull(IntPtr.Zero, 0); }
}
'@

$script:DpiMode = 'unknown'
try {
    Add-Type -TypeDefinition $nativeCode -Language CSharp -ErrorAction Stop
    $script:DpiMode = [DeepNative]::MakeDpiAware()
} catch {
    Write-Host "FATAL: native helpers failed to compile: $($_.Exception.Message)" -ForegroundColor Red
    Write-Host 'Without them there is no input, no window tree and no display restore.'
    Write-Host 'Photograph this window and send it back; nothing has been touched.'
    if (-not $NoPause) { [void](Read-Host 'Press Enter to close') }
    exit 1
}
try { Add-Type -AssemblyName System.Drawing, System.Windows.Forms -ErrorAction Stop } catch {
    Write-Host "FATAL: System.Drawing unavailable: $($_.Exception.Message)" -ForegroundColor Red
    if (-not $NoPause) { [void](Read-Host 'Press Enter to close') }
    exit 1
}

# ---------------------------------------------------------------------------
# Report folder, logging, verdicts, budget, abort
# ---------------------------------------------------------------------------
$script:Stamp      = Get-Date -Format 'yyyyMMdd-HHmm'
$script:RunStart   = Get-Date
$script:Report     = Join-Path $env:TEMP ("MTG-Playthrough-Report-" + $script:Stamp)
$script:ShotDir    = Join-Path $script:Report 'screenshots'
$script:TreeDir    = Join-Path $script:Report 'window-trees'
$script:BackupDir  = Join-Path $script:Report 'backup'
$script:LogFile    = Join-Path $script:Report 'playthrough-log.txt'
$script:Results    = New-Object System.Collections.ArrayList
$script:ShotCount  = 0
$script:TreeCount  = 0
$script:Aborted    = $false
$script:InCleanup  = $false
$script:PhaseName  = 'setup'
$script:PhaseStart = Get-Date
$script:PhaseCapSec = 99999
# Phases must be done by here; what is left of MaxMinutes is report+zip time.
$script:InputCapSec = [Math]::Max(180, $MaxMinutes * 60 - 90)
$script:GameDir    = $null
$script:Launcher   = $null
$script:LauncherDir = $null
$script:FaceMakerState = 'not checked yet'
$script:LocalBackupDir = $null   # OUTSIDE the report: no game binary ever rides in the zip
$script:FaceMakerBackup = $null
$script:IniRestore = $null      # @{ Path; Bytes } while the A/B ini edit is live
$script:WorldReached = $false
$script:SaveCandidate = $null
$script:DeckArtPending = $false
$script:Incidents  = New-Object System.Collections.ArrayList
$script:Timeline   = New-Object System.Collections.ArrayList
$script:Places     = @{}
$script:DuelLog    = New-Object System.Collections.ArrayList
$script:SaveCount  = 0
$script:GoldEst    = -1
$script:EncounterCount = 0
$script:DeathRetryUsed = $false
$script:CampaignComplete = $false
$script:UnrecoverableHiccups = 0
$script:DeckChecks = 0
$script:AttemptLog = New-Object System.Collections.ArrayList
$script:DuelOutcomes = @{ won = 0; lost = 0; ended = 0; aborted = 0; exited = 0; stuck = 0; paid = 0 }
$script:OcrEngine = $null
$script:OcrStatus = 'not tested'
$script:WinRtAsTask = $null
$script:GoldSource = 'estimate'
$script:PanelDismissals = 0
$script:UnknownScreens = New-Object System.Collections.ArrayList
$script:UnknownCards = @{}
$script:CastLog = New-Object System.Collections.ArrayList
$script:CastStats = @{ attempted = 0; resolved = 0; targeted = 0; cancelled = 0; landRefused = 0 }
$script:CancelCount = 0
foreach ($d in @($script:Report, $script:ShotDir, $script:TreeDir, $script:BackupDir)) {
    try { New-Item -ItemType Directory -Path $d -Force | Out-Null } catch { }
}

function Log {
    param([string]$Text = '', [string]$Color = '')
    $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Text)
    try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 } catch { }
    if ($Color) { Write-Host $Text -ForegroundColor $Color } else { Write-Host $Text }
}
function LogOnly {
    param([string]$Text = '')
    $line = ('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $Text)
    try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 } catch { }
}
function Banner {
    param([string]$Text)
    Log ''
    Log ('=' * 72) 'Cyan'
    Log ("  " + $Text) 'Cyan'
    Log ('=' * 72) 'Cyan'
}
function Save-Text {
    param([string]$Name, $Content)
    try {
        $p = Join-Path $script:Report $Name
        $dir = Split-Path -Parent $p
        if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
        $Content | Out-File -LiteralPath $p -Encoding UTF8 -Width 400
    } catch { LogOnly "Save-Text $Name failed: $($_.Exception.Message)" }
}
function Add-Result {
    # Verdicts: PASS / FAIL / UNKNOWN / SKIPPED / MANUAL. UNKNOWN means
    # "we photographed it and a human (or the next run) has to say".
    # MANUAL (run 4) is a photographed item closed as an automated test
    # on purpose - a human glances at the shots; it gates nothing.
    param([string]$Phase, [string]$Step, [string]$Verdict, [string]$Detail = '')
    [void]$script:Results.Add([pscustomobject]@{
        Phase = $Phase; Step = $Step; Verdict = $Verdict; Detail = $Detail
        At = (Get-Date -Format 'HH:mm:ss') })
    LogOnly "RESULT | $Phase | $Step | $Verdict | $Detail"
    $c = 'Gray'
    if ($Verdict -eq 'PASS') { $c = 'Green' } elseif ($Verdict -eq 'FAIL') { $c = 'Red' }
    elseif ($Verdict -eq 'UNKNOWN') { $c = 'Yellow' }
    Write-Host ("  [{0}] {1} - {2}" -f $Verdict, $Step, $Detail) -ForegroundColor $c
}

function Test-AbortPressed {
    # Ctrl+Alt+Q, polled inside every wait. F12 was the other candidate and
    # is a debugger key on some setups; a chord nobody presses by accident
    # while a game is being driven for them is the safer abort.
    try {
        return ([DeepNative]::AsyncDown(0x11) -and [DeepNative]::AsyncDown(0x12) -and [DeepNative]::AsyncDown(0x51))
    } catch { return $false }
}
function Wait-Ms {
    # The only sleep in the script. Checks the abort chord every 100 ms;
    # during cleanup it just sleeps, because cleanup must not be abortable.
    param([int]$Ms)
    $end = (Get-Date).AddMilliseconds($Ms)
    while ((Get-Date) -lt $end) {
        if (-not $script:InCleanup -and -not $script:Aborted -and (Test-AbortPressed)) {
            $script:Aborted = $true
            Log '  Ctrl+Alt+Q seen - stopping the driving, still cleaning up and writing the report.' 'Yellow'
            throw 'MTG-ABORT'
        }
        $left = [int]($end - (Get-Date)).TotalMilliseconds
        if ($left -le 0) { break }
        Start-Sleep -Milliseconds ([Math]::Min(100, $left))
    }
}
function Check-Point {
    # Step boundary: abort and phase/global caps. Throws a tagged string the
    # phase runner catches; the phase finally block still closes the game.
    param([string]$Where = '')
    if ($script:Aborted) { throw 'MTG-ABORT' }
    if (Test-AbortPressed) { $script:Aborted = $true; throw 'MTG-ABORT' }
    $phaseLeft = Get-RemainingSeconds $script:PhaseStart (Get-Date) $script:PhaseCapSec
    if ($phaseLeft -lt 0) {
        Log ("  Phase cap reached ({0}, {1}s) at: {2}. Moving on with the evidence we have." -f `
            $script:PhaseName, $script:PhaseCapSec, $Where) 'Yellow'
        throw 'MTG-PHASE-CAP'
    }
    $allLeft = Get-RemainingSeconds $script:RunStart (Get-Date) $script:InputCapSec
    if ($allLeft -lt 0) {
        Log ("  Whole-run driving budget reached at: {0}. Wrapping up." -f $Where) 'Yellow'
        throw 'MTG-RUN-CAP'
    }
}
function Get-PhaseSecondsLeft {
    $a = Get-RemainingSeconds $script:PhaseStart (Get-Date) $script:PhaseCapSec
    $b = Get-RemainingSeconds $script:RunStart (Get-Date) $script:InputCapSec
    return [Math]::Min($a, $b)
}

# ---------------------------------------------------------------------------
# Displays. Recorded once, checked after every phase, restored in a finally.
# Fresh EnumDisplaySettings reads everywhere - the Dec 11 fullscreen screen
# shot was a stale WinForms Screen.Bounds cache, and that bug does not get
# a second run. Honest limits, same as Dec 11: resolution/depth/refresh/
# position/orientation are recorded and re-applied; scaling percentages,
# HDR, taskbar and window positions are Windows' to shuffle.
# ---------------------------------------------------------------------------
$script:HomeDisplays = @()
try { $script:HomeDisplays = @([DeepNative]::GetDisplays()) } catch { }

function Get-HomeDisplayText {
    if (@($script:HomeDisplays).Count -eq 0) { return '(could not record the displays)' }
    return ((@($script:HomeDisplays) | ForEach-Object {
        "{0} {1}{2}" -f $_.Name, [DeepNative]::ModeText($_.Mode), $(if ($_.Primary) { ' [primary]' } else { '' })
    }) -join ' ; ')
}
function Get-DisplayTextNow {
    try {
        return ((@([DeepNative]::GetDisplays()) | ForEach-Object {
            "{0} {1}{2}" -f $_.Name, [DeepNative]::ModeText($_.Mode), $(if ($_.Primary) { ' [primary]' } else { '' })
        }) -join ' ; ')
    } catch { return '(could not enumerate displays)' }
}
function Get-DisplayRects {
    # Physical rects straight from the current DEVMODEs: position 76/80,
    # width 172, height 176.
    $out = @()
    try {
        foreach ($d in @([DeepNative]::GetDisplays())) {
            $out += [pscustomobject]@{
                Name = $d.Name; Primary = $d.Primary
                X = [BitConverter]::ToInt32($d.Mode, 76);  Y = [BitConverter]::ToInt32($d.Mode, 80)
                W = [BitConverter]::ToInt32($d.Mode, 172); H = [BitConverter]::ToInt32($d.Mode, 176) }
        }
    } catch { }
    return @($out)
}
function Get-DisplayDifferences {
    $diffs = @()
    $now = @()
    try { $now = @([DeepNative]::GetDisplays()) } catch { return @('could not enumerate displays') }
    foreach ($h in @($script:HomeDisplays)) {
        $m = @($now | Where-Object { $_.Name -eq $h.Name }) | Select-Object -First 1
        if (-not $m) { $diffs += "$($h.Name) is no longer attached (was $([DeepNative]::ModeText($h.Mode)))" }
        elseif (-not [DeepNative]::SameMode($m.Mode, $h.Mode)) {
            $diffs += "$($h.Name) is $([DeepNative]::ModeText($m.Mode)), was $([DeepNative]::ModeText($h.Mode))"
        }
    }
    foreach ($n in $now) {
        if (-not (@($script:HomeDisplays) | Where-Object { $_.Name -eq $n.Name })) {
            $diffs += "$($n.Name) appeared during the run ($([DeepNative]::ModeText($n.Mode)))"
        }
    }
    return @($diffs)
}
function Restore-Display {
    # 'already' / 'harness' (we had to fix it - a finding) / 'failed' /
    # 'unknown'. Runs with InCleanup set by callers where it matters.
    param([string]$Why)
    if (@($script:HomeDisplays).Count -eq 0) { return 'unknown' }
    try {
        if (@(Get-DisplayDifferences).Count -eq 0) { return 'already' }
        Start-Sleep -Seconds 2   # the launcher may be restoring as we look
        $diffs = @(Get-DisplayDifferences)
        if ($diffs.Count -eq 0) {
            LogOnly "display: back to the recorded configuration without our help ($Why)"
            return 'already'
        }
        Log '  The displays were not left as we found them:' 'Yellow'
        foreach ($d in $diffs) { Log "    $d" 'Yellow' }
        Log '  Putting the recorded modes back...'
        LogOnly "display: NOT restored before harness check ($Why): $($diffs -join ' ; ')"
        foreach ($attempt in 1..2) {
            foreach ($h in @($script:HomeDisplays)) {
                $rc = [DeepNative]::StageDisplay($h.Name, $h.Mode, $h.Primary)
                LogOnly "display: stage $($h.Name) -> $([DeepNative]::ModeText($h.Mode)) returned $rc (attempt $attempt)"
            }
            $rc = [DeepNative]::ApplyDisplays()
            LogOnly "display: apply returned $rc (attempt $attempt)"
            Start-Sleep -Milliseconds 900
            if (@(Get-DisplayDifferences).Count -eq 0) {
                Log '  Recorded display modes are back. (Window positions are another matter.)'
                return 'harness'
            }
        }
        $rc2 = [DeepNative]::ResetMode()
        LogOnly "display: exact restore did not take; Windows saved configuration asked for, returned $rc2"
        Start-Sleep -Milliseconds 900
        if (@(Get-DisplayDifferences).Count -eq 0) { return 'harness' }
        Log '  !! Could not get the displays back to what we recorded.' 'Red'
        foreach ($d in @(Get-DisplayDifferences)) { Log "  !!   $d" 'Red' }
        Log '  !! By hand: right-click desktop > Display settings, set each display' 'Red'
        Log '  !! back to Recommended, drag them into order, check scaling.' 'Red'
        Log ("  !! Recorded at the start: {0}" -f (Get-HomeDisplayText)) 'Red'
        return 'failed'
    } catch {
        LogOnly "Restore-Display threw ($Why): $($_.Exception.Message)"
        Log ("  !! Display check itself failed. Recorded: {0}" -f (Get-HomeDisplayText)) 'Red'
        return 'failed'
    }
}

# ---------------------------------------------------------------------------
# Screenshots and change detection (UI map 4.6). Window crops, a 64x48
# grayscale grid per capture, mean-absolute diff. No OCR, no templates -
# change detection is the whole of the pixel work, on purpose.
# ---------------------------------------------------------------------------
function Get-CaptureBitmap {
    param([int]$X, [int]$Y, [int]$W, [int]$H)
    # Clip to the union of the displays AS THEY ARE NOW (a window hanging
    # off the edge is a finding, not a reason to crash the capture).
    $rects = @(Get-DisplayRects)
    if ($rects.Count -gt 0) {
        $vx = ($rects | Measure-Object -Property X -Minimum).Minimum
        $vy = ($rects | Measure-Object -Property Y -Minimum).Minimum
        $vr = ($rects | ForEach-Object { $_.X + $_.W } | Measure-Object -Maximum).Maximum
        $vb = ($rects | ForEach-Object { $_.Y + $_.H } | Measure-Object -Maximum).Maximum
        if ($X -lt $vx) { $W -= ($vx - $X); $X = $vx }
        if ($Y -lt $vy) { $H -= ($vy - $Y); $Y = $vy }
        if (($X + $W) -gt $vr) { $W = $vr - $X }
        if (($Y + $H) -gt $vb) { $H = $vb - $Y }
    }
    if ($W -lt 8 -or $H -lt 8) { return $null }
    $bmp = New-Object System.Drawing.Bitmap($W, $H)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    try { $g.CopyFromScreen($X, $Y, 0, 0, (New-Object System.Drawing.Size($W, $H))) }
    finally { $g.Dispose() }
    return [pscustomobject]@{ Bitmap = $bmp; X = $X; Y = $Y; W = $W; H = $H }
}
function Get-BitmapGrid {
    param($Bitmap)
    $cols = 64; $rows = 48
    $grid = New-Object 'int[]' ($cols * $rows)
    for ($r = 0; $r -lt $rows; $r++) {
        $y = [int](($r + 0.5) * $Bitmap.Height / $rows)
        if ($y -ge $Bitmap.Height) { $y = $Bitmap.Height - 1 }
        for ($c = 0; $c -lt $cols; $c++) {
            $x = [int](($c + 0.5) * $Bitmap.Width / $cols)
            if ($x -ge $Bitmap.Width) { $x = $Bitmap.Width - 1 }
            $px = $Bitmap.GetPixel($x, $y)
            $grid[$r * $cols + $c] = [int](($px.R * 3 + $px.G * 6 + $px.B) / 10)
        }
    }
    return , $grid
}
function Save-BitmapFile {
    param($Bitmap, [string]$Path)
    if ($Path -match '\.jpg$') {
        $codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() |
                 Where-Object { $_.MimeType -eq 'image/jpeg' } | Select-Object -First 1
        if ($codec) {
            $pars = New-Object System.Drawing.Imaging.EncoderParameters(1)
            $pars.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter(
                [System.Drawing.Imaging.Encoder]::Quality, [long]80)
            $Bitmap.Save($Path, $codec, $pars)
            return
        }
    }
    $Bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
}
function Snap-Rect {
    # Photograph a rect, number it, grid it. Returns @{Grid;File;X;Y;W;H} or
    # $null. v3: JPEG quality 80 for every routine frame; PNG only for
    # caller-flagged key frames (-Png). Run 2's PNG-under-3MP rule made
    # 2,916 PNGs and a 10.1 GB report; a q80 1792x1344 frame is ~0.3-0.5 MB.
    param([string]$Name, [int]$X, [int]$Y, [int]$W, [int]$H, [switch]$Png)
    try {
        $cap = Get-CaptureBitmap -X $X -Y $Y -W $W -H $H
        if (-not $cap) { LogOnly "screenshot $Name skipped: rect ${W}x${H} at ($X,$Y) off-desktop or tiny"; return $null }
        try {
            $grid = Get-BitmapGrid $cap.Bitmap
            $script:ShotCount++
            $ext = Get-SnapExt ($Png.IsPresent)
            $safe = ($Name -replace '[^A-Za-z0-9._-]', '_')
            $file = Join-Path $script:ShotDir ('{0:000}-{1}-{2}.{3}' -f $script:ShotCount, (Get-Date -Format 'HHmmss'), $safe, $ext)
            Save-BitmapFile $cap.Bitmap $file
            LogOnly ("screenshot {0}  {1}x{2} at ({3},{4})" -f (Split-Path -Leaf $file), $cap.W, $cap.H, $cap.X, $cap.Y)
            return [pscustomobject]@{ Grid = $grid; File = $file; Leaf = (Split-Path -Leaf $file)
                                      X = $cap.X; Y = $cap.Y; W = $cap.W; H = $cap.H; Name = $Name }
        } finally { $cap.Bitmap.Dispose() }
    } catch {
        LogOnly "screenshot $Name FAILED: $($_.Exception.Message)"
        return $null
    }
}
function Update-Win {
    # Fresh rect for a window we already know; $null if it is gone. Windows
    # move (centring, mode switches, CRD) - stale geometry is how blind
    # automation clicks into the desktop.
    param($Win)
    if (-not $Win) { return $null }
    try { return [DeepNative]::GetOne([int64]$Win.Hwnd) } catch { return $null }
}
function Snap-Win {
    param([string]$Name, $Win, [switch]$Png)
    $w = Update-Win $Win
    if (-not $w) { $w = $Win }
    if (-not $w) { LogOnly "screenshot $Name skipped: no window"; return $null }
    return Snap-Rect -Name $Name -X $w.X -Y $w.Y -W $w.W -H $w.H -Png:$Png
}
function Snap-Screen {
    # Whole primary display, fresh mode read. Context shots and the
    # "something unexpected is up" shots.
    param([string]$Name)
    $rects = @(Get-DisplayRects)
    $p = @($rects | Where-Object { $_.Primary }) | Select-Object -First 1
    if (-not $p) { $p = $rects | Select-Object -First 1 }
    if (-not $p) { return $null }
    return Snap-Rect -Name $Name -X $p.X -Y $p.Y -W $p.W -H $p.H
}
function Get-GridFor {
    # Grid only, no file - the duel Enter loop polls this every beat and
    # photographs only when something actually happened.
    param($Win)
    $w = Update-Win $Win
    if (-not $w) { return $null }
    try {
        $cap = Get-CaptureBitmap -X $w.X -Y $w.Y -W $w.W -H $w.H
        if (-not $cap) { return $null }
        try { return , (Get-BitmapGrid $cap.Bitmap) } finally { $cap.Bitmap.Dispose() }
    } catch { return $null }
}
function Get-SampleBox {
    # Average RGB over a small box around a fractional point of a bitmap.
    # A box, not a pixel: the game art dithers, and run 1's signatures were
    # measured on areas, not points.
    param($Bitmap, [int]$W, [int]$H, [double]$Fx, [double]$Fy)
    $cx = [int][Math]::Round($Fx * ($W - 1)); $cy = [int][Math]::Round($Fy * ($H - 1))
    $r = 0.0; $g = 0.0; $b = 0.0; $n = 0
    foreach ($dx in @(-8, -4, 0, 4, 8)) { foreach ($dy in @(-8, -4, 0, 4, 8)) {
        $x = $cx + $dx; $y = $cy + $dy
        if ($x -lt 0 -or $y -lt 0 -or $x -ge $W -or $y -ge $H) { continue }
        $c = $Bitmap.GetPixel($x, $y)
        $r += $c.R; $g += $c.G; $b += $c.B; $n++
    } }
    if ($n -eq 0) { return $null }
    return @([int][Math]::Round($r / $n), [int][Math]::Round($g / $n), [int][Math]::Round($b / $n))
}
function Get-WinScreenClass {
    # Classify what a window is SHOWING right now: 'menu', 'colour',
    # 'facemaker' or 'unknown'. CopyFromScreen captures whatever is ON TOP
    # of the rect, so the caller must foreground the target window first -
    # that run-1 lesson is why the walker checks the foreground pid before
    # trusting this. Returns 'unknown' on any capture trouble.
    param($Win)
    $w = Update-Win $Win
    if (-not $w) { return 'unknown' }
    try {
        $cap = Get-CaptureBitmap -X $w.X -Y $w.Y -W $w.W -H $w.H
        if (-not $cap) { return 'unknown' }
        try {
            $centre = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.50 0.50
            $top    = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.50 0.05
            $bl     = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.05 0.95
            $tl     = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.10 0.10
            $portrait = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.60 0.18
            $cls = Get-ClassFromSamples $centre $top $bl $tl $portrait
            LogOnly ("  screen class: {0} (centre {1}, top {2}, portrait {3})" -f $cls,
                     $(if ($centre) { $centre -join ',' } else { '?' }),
                     $(if ($top) { $top -join ',' } else { '?' }),
                     $(if ($portrait) { $portrait -join ',' } else { '?' }))
            return $cls
        } finally { $cap.Bitmap.Dispose() }
    } catch { return 'unknown' }
}
function Get-ForegroundPid {
    # Whose window is actually in front? Run 1's campaign screenshots lied
    # because nobody asked. Returns 0 when it cannot be known.
    try { return [DeepNative]::ForegroundPid() } catch { return 0 }
}

function Wait-Stable {
    # Poll until the picture stops changing wholesale (two consecutive polls
    # under the new-screen threshold - menus and the world animate, so
    # "identical" would wait forever), or the cap runs out. Returns the last
    # grid. Never a fixed 10-second sleep "to be safe".
    param($Win, [int]$CapMs = 6000, [int]$PollMs = 350)
    $end = (Get-Date).AddMilliseconds($CapMs)
    $prev = Get-GridFor $Win
    $quiet = 0
    while ((Get-Date) -lt $end) {
        Wait-Ms $PollMs
        $now = Get-GridFor $Win
        if ($null -eq $now) { return $prev }
        $d = Get-GridDiff $prev $now
        if ($d -ge 0 -and $d -lt 8.0) { $quiet++ } else { $quiet = 0 }
        $prev = $now
        if ($quiet -ge 2) { break }
    }
    return $prev
}

# ---------------------------------------------------------------------------
# Window trees: the other half of the evidence. Every screen, before we
# touch it - hwnd, pid, class, text, physical rect, visible/enabled, style.
# Preference order everywhere: child with matching text, child of a known
# class, measured fraction, estimated fraction logged as a guess.
# ---------------------------------------------------------------------------
function Format-WinLine {
    param($W, [string]$Indent = '')
    return ('{0}pid={1} {2}{3} "{4}" class=[{5}] {6}x{7} at ({8},{9}) hwnd=0x{10:X} parent=0x{11:X} style=0x{12:X8} ex=0x{13:X8}' -f `
        $Indent, $W.Pid, $(if ($W.Visible) { 'VISIBLE ' } else { 'hidden  ' }),
        $(if ($W.Enabled) { '' } else { 'DISABLED ' }), $W.Title, $W.ClassName,
        $W.W, $W.H, $W.X, $W.Y, [int64]$W.Hwnd, [int64]$W.Parent, [int64]$W.Style, [int64]$W.ExStyle)
}
function Get-TrackedWindows {
    param($T, [switch]$VisibleOnly)
    $ids = @($T.Pids.Keys)
    if ($T.Launcher) { $ids += [int]$T.Launcher.Id }
    if ($ids.Count -eq 0) { return @() }
    try {
        $mine = @([DeepNative]::GetWindows() | Where-Object { $ids -contains $_.Pid })
        if ($VisibleOnly) { $mine = @($mine | Where-Object { $_.Visible -and $_.W -gt 0 -and $_.H -gt 0 }) }
        return @($mine)
    } catch { return @() }
}
function Dump-Tree {
    # Writes the full tree of every tracked process to window-trees\ and
    # returns a flat object list (top-level and children, IsChild marked) so
    # the caller can click what it just read.
    param($T, [string]$Name)
    $script:TreeCount++
    $lines = @("Window tree: $Name   $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
               "Displays now: $(Get-DisplayTextNow)",
               "Foreground: hwnd=0x$('{0:X}' -f [DeepNative]::ForegroundHwnd()) pid=$([DeepNative]::ForegroundPid())", '')
    $flat = @()
    $tops = @(Get-TrackedWindows $T)
    if ($tops.Count -eq 0) { $lines += '(no windows for any tracked process)' }
    foreach ($w in ($tops | Sort-Object Pid, Hwnd)) {
        $lines += Format-WinLine $w
        $flat += [pscustomobject]@{ Win = $w; IsChild = $false }
        $kids = @()
        try { $kids = @([DeepNative]::GetChildren([int64]$w.Hwnd)) } catch { }
        foreach ($k in $kids) {
            $lines += Format-WinLine $k '    '
            $flat += [pscustomobject]@{ Win = $k; IsChild = $true }
        }
        if ($kids.Count -eq 0) { $lines += '    (no child windows - single canvas, or not built yet)' }
    }
    $safe = ($Name -replace '[^A-Za-z0-9._-]', '_')
    $file = '{0:000}-{1}.txt' -f $script:TreeCount, $safe
    try { $lines | Out-File -LiteralPath (Join-Path $script:TreeDir $file) -Encoding UTF8 -Width 400 } catch { }
    LogOnly "window tree $file ($($tops.Count) top-level, $($flat.Count) total)"
    return @($flat)
}
function Find-ChildByText {
    # Visible, enabled child whose text matches; optionally only under one
    # top-level window. The deterministic path, whenever the game allows it.
    param($Flat, [string]$Pattern, $Under = $null, [string]$Exclude = '')
    foreach ($e in @($Flat)) {
        if (-not $e.IsChild) { continue }
        $w = $e.Win
        if (-not $w.Visible -or -not $w.Enabled -or $w.W -lt 8 -or $w.H -lt 8) { continue }
        if ($Under -and [int64]$w.Parent -ne [int64]$Under.Hwnd) {
            # Grandchildren have the child as parent; accept same-pid too,
            # because a button in a panel is still the button we want.
            if ($w.Pid -ne $Under.Pid) { continue }
        }
        if ($w.Title -and $w.Title -match $Pattern) {
            if ($Exclude -and $w.Title -match $Exclude) { continue }
            return $w
        }
    }
    return $null
}
function Find-ChildByClass {
    param($Flat, [string]$ClassName)
    $hits = @(@($Flat) | Where-Object { $_.IsChild -and $_.Win.ClassName -eq $ClassName -and $_.Win.W -gt 20 -and $_.Win.H -gt 10 })
    if ($hits.Count -eq 0) { return $null }
    return ($hits | Sort-Object { $_.Win.W * $_.Win.H } -Descending | Select-Object -First 1).Win
}
function Get-VisibleButtons {
    param($Flat, $Under = $null)
    $out = @()
    foreach ($e in @($Flat)) {
        $w = $e.Win
        if (-not $e.IsChild -or -not $w.Visible -or -not $w.Enabled) { continue }
        if ($w.ClassName -ne 'BUTTON' -or $w.W -lt 16 -or $w.H -lt 10) { continue }
        if ($Under -and $w.Pid -ne $Under.Pid) { continue }
        $out += $w
    }
    return @($out)
}

# ---------------------------------------------------------------------------
# Input primitives. Every click logs physical point, fraction, window size
# and WHY, so run 2 can be written from the log alone.
# ---------------------------------------------------------------------------
$script:VK = @{
    Enter = 0x0D; Esc = 0x1B; Space = 0x20; Shift = 0x10; Tab = 0x09
    S = 0x53; Y = 0x59; N = 0x4E
    F1 = 0x70; F2 = 0x71; F3 = 0x72; F4 = 0x73; F5 = 0x74; F6 = 0x75
    NumPad5 = 0x65; NumPad6 = 0x66; NumPad8 = 0x68
    Right = 0x27; Left = 0x25; Up = 0x26; Down = 0x28; PageDown = 0x22
}
function Send-Key {
    param([string]$Name, [string]$Why = '')
    $vk = $script:VK[$Name]
    if ($null -eq $vk) { LogOnly "Send-Key: no VK for $Name"; return }
    LogOnly "key $Name (vk 0x$('{0:X2}' -f $vk)) $Why"
    [void][DeepNative]::KeyVk($vk, $true)
    Wait-Ms 60
    [void][DeepNative]::KeyVk($vk, $false)
}
function Send-ShiftS {
    # Shift down, S down/up, Shift up - the game's save key is Shift+S, and
    # a unicode capital S is not the same thing to 1997 WM_KEYDOWN code.
    LogOnly 'key Shift+S (save)'
    [void][DeepNative]::KeyVk($script:VK.Shift, $true)
    Wait-Ms 50
    [void][DeepNative]::KeyVk($script:VK.S, $true)
    Wait-Ms 60
    [void][DeepNative]::KeyVk($script:VK.S, $false)
    Wait-Ms 50
    [void][DeepNative]::KeyVk($script:VK.Shift, $false)
}
function Send-Text {
    # KEYEVENTF_UNICODE: layout-proof for plain ASCII names. Slow on purpose.
    param([string]$Text, [int]$MsPerChar = 80)
    LogOnly "type '$Text'"
    foreach ($ch in $Text.ToCharArray()) {
        [void][DeepNative]::KeyUnicode([int]$ch, $true)
        Wait-Ms 30
        [void][DeepNative]::KeyUnicode([int]$ch, $false)
        Wait-Ms $MsPerChar
    }
}
function Move-Cursor {
    param([int]$X, [int]$Y)
    [void][DeepNative]::SetCursor($X, $Y)
    $pos = [DeepNative]::CursorPos()
    if ($pos -ne "$X,$Y") {
        LogOnly "  cursor asked for ($X,$Y), GetCursorPos says ($pos) - retrying once"
        Wait-Ms 120
        [void][DeepNative]::SetCursor($X, $Y)
        $pos = [DeepNative]::CursorPos()
        if ($pos -ne "$X,$Y") { LogOnly "  cursor STILL at ($pos); input may not be landing (CRD? locked?)" }
    }
}
function Invoke-ClickAt {
    param([int]$X, [int]$Y, [string]$Why, [switch]$Double, [switch]$Right, [int]$HoverMs = 320)
    LogOnly ("click ({0},{1}){2}{3} - {4}" -f $X, $Y, $(if ($Double) { ' x2' } else { '' }),
             $(if ($Right) { ' RIGHT' } else { '' }), $Why)
    Move-Cursor $X $Y
    Wait-Ms $HoverMs      # hover first: hover-gated hit tests are real here
    $down = 0x0002; $up = 0x0004
    if ($Right) { $down = 0x0008; $up = 0x0010 }
    [void][DeepNative]::Mouse([uint32]$down, 0)
    Wait-Ms 70
    [void][DeepNative]::Mouse([uint32]$up, 0)
    if ($Double) {
        Wait-Ms 120       # well inside any sane double-click time
        [void][DeepNative]::Mouse([uint32]$down, 0)
        Wait-Ms 70
        [void][DeepNative]::Mouse([uint32]$up, 0)
    }
}
function Ensure-Foreground {
    # We launched the game, so it should be foreground; children usually are
    # too. Ladder: SetForegroundWindow, then one activation click on a
    # known-inert corner (a click IS activation, but the first click can be
    # eaten by it - better to spend that click on a corner than on a menu).
    param($Win, [double]$SafeFx = 0.02, [double]$SafeFy = 0.02)
    $w = Update-Win $Win
    if (-not $w) { return $false }
    if ([DeepNative]::ForegroundPid() -eq $w.Pid) { return $true }
    [void][DeepNative]::Activate([int64]$w.Hwnd)
    Wait-Ms 200
    if ([DeepNative]::ForegroundPid() -eq $w.Pid) { LogOnly '  foreground: SetForegroundWindow worked'; return $true }
    $p = Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx $SafeFx -Fy $SafeFy
    LogOnly "  foreground: pid $([DeepNative]::ForegroundPid()) has it, game is $($w.Pid); activation click on inert corner"
    Invoke-ClickAt -X $p.X -Y $p.Y -Why 'activation click (inert corner)' -HoverMs 120
    Wait-Ms 250
    $ok = ([DeepNative]::ForegroundPid() -eq $w.Pid)
    LogOnly "  foreground after activation click: $ok (foreground pid $([DeepNative]::ForegroundPid()))"
    return $ok
}
function Click-Frac {
    param($Win, [double]$Fx, [double]$Fy, [string]$Why, [switch]$Double, [switch]$Right, [switch]$NoForeground)
    $w = Update-Win $Win
    if (-not $w) { LogOnly "click skipped ($Why): window is gone"; return $false }
    if (-not $NoForeground) { [void](Ensure-Foreground $w); $w = Update-Win $Win; if (-not $w) { return $false } }
    $p = Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx $Fx -Fy $Fy
    Invoke-ClickAt -X $p.X -Y $p.Y -Double:$Double -Right:$Right `
        -Why ("{0} [frac {1:0.000},{2:0.000} of {3}x{4} at ({5},{6}) class {7}]" -f `
              $Why, $Fx, $Fy, $w.W, $w.H, $w.X, $w.Y, $w.ClassName)
    return $true
}
function Click-WinCentre {
    param($Win, [string]$Why, [switch]$Double)
    $w = Update-Win $Win
    if (-not $w) { LogOnly "click skipped ($Why): window is gone"; return $false }
    $p = Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx 0.5 -Fy 0.5
    Invoke-ClickAt -X $p.X -Y $p.Y -Double:$Double `
        -Why ("{0} [centre of class {1} ""{2}"" {3}x{4} at ({5},{6})]" -f $Why, $w.ClassName, $w.Title, $w.W, $w.H, $w.X, $w.Y)
    return $true
}
function Hover-Frac {
    param($Win, [double]$Fx, [double]$Fy, [string]$Why, [int]$Ms = 650)
    $w = Update-Win $Win
    if (-not $w) { return }
    $p = Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx $Fx -Fy $Fy
    LogOnly ("hover ({0},{1}) frac {2:0.000},{3:0.000} - {4}" -f $p.X, $p.Y, $Fx, $Fy, $Why)
    Move-Cursor $p.X $p.Y
    Wait-Ms $Ms
}

# ---------------------------------------------------------------------------
# Processes: descendants of OUR launcher only, handles held so PIDs cannot
# be recycled under us. The Dec 11 harness's approach, same reasons: a copy
# of the game the user opened themselves must never be adopted or closed.
# ---------------------------------------------------------------------------
$script:GameNames = @('magic', 'shandalar', 'deck', 'facemaker', 'manalink', 'tutorial')
$script:MySession = $null
try { $script:MySession = (Get-Process -Id $PID).SessionId } catch { }

function Get-GameProcesses {
    $found = @()
    foreach ($n in $script:GameNames) {
        try {
            $found += @(Get-Process -Name $n -ErrorAction SilentlyContinue |
                        Where-Object { $null -eq $script:MySession -or $_.SessionId -eq $script:MySession })
        } catch { }
    }
    return @($found)
}
function Update-Tracked {
    param($T)
    if (-not $T.ContainsKey('Noted')) { $T.Noted = @{} }
    if (-not $T.Launcher) { return }
    foreach ($pass in 1..4) {
        $added = 0
        $parents = @($T.Launcher.Id) + @($T.Pids.Keys)
        foreach ($pp in ($parents | Select-Object -Unique)) {
            $kids = @()
            try { $kids = @(Get-CimInstance Win32_Process -Filter "ParentProcessId=$pp" -ErrorAction SilentlyContinue) } catch { }
            foreach ($k in $kids) {
                $id = [int]$k.ProcessId
                if ($T.Pids.ContainsKey($id)) { continue }
                if ($k.Name -match '^(conhost|cmd|powershell|WerFault|dw20|wermgr|csrss)\.exe$') { continue }
                try {
                    $proc = Get-Process -Id $id -ErrorAction SilentlyContinue
                    if (-not $proc) { continue }
                    $null = $proc.Handle
                    $T.Pids[$id] = $proc
                    $added++
                    $path = ''; try { $path = $proc.Path } catch { }
                    LogOnly "  tracking descendant: $($proc.ProcessName).exe pid=$id (parent $pp) $path"
                } catch { }
            }
        }
        if ($added -eq 0) { break }
    }
    foreach ($g in @(Get-GameProcesses)) {
        if (-not $T.Pids.ContainsKey([int]$g.Id) -and -not $T.Noted.ContainsKey([int]$g.Id)) {
            $T.Noted[[int]$g.Id] = $true
            LogOnly "  NOT OURS, left alone: $($g.ProcessName).exe pid=$($g.Id)"
        }
    }
}
function Get-AliveTracked {
    param($T)
    $alive = @()
    foreach ($id in @($T.Pids.Keys)) {
        try { $T.Pids[$id].Refresh(); if (-not $T.Pids[$id].HasExited) { $alive += $T.Pids[$id] } } catch { }
    }
    return @($alive)
}
function Format-ExitCode {
    param($Code, [string]$Name = '')
    if ($null -eq $Code) { return 'exit code unknown' }
    $hex = '0x{0:X8}' -f ([int64]$Code -band 4294967295)
    $known = @{
        '0xC0000005' = 'ACCESS VIOLATION (crash)'
        '0xC0000094' = 'INTEGER DIVIDE BY ZERO (the old FaceMaker DPI crash)'
        '0xC0000135' = 'DLL NOT FOUND'
        '0xC0000139' = 'DLL ENTRY POINT NOT FOUND'
        '0xC000007B' = 'INVALID IMAGE FORMAT (32/64-bit mix-up?)'
        '0xC0000142' = 'DLL INITIALIZATION FAILED'
        '0xE06D7363' = 'unhandled C++ exception'
    }
    if ($known.ContainsKey($hex)) { return "exit $Code ($hex) = $($known[$hex])" }
    if ($Name -eq 'launcher') {
        if ($Code -eq 0) { return 'exit 0 (launcher: all fine)' }
        if ($Code -eq 1) { return 'exit 1 (launcher: could not start the game / bad usage)' }
        if ($Code -eq 3) { return 'exit 3 (launcher: the GAME ended abnormally)' }
    }
    if ($Code -eq 1 -and $Name -match 'magic') { return 'exit 1 (NORMAL for magic.exe - not a crash)' }
    return "exit $Code ($hex)"
}
function Get-ExitLines {
    param($T)
    $lines = @()
    foreach ($id in @($T.Pids.Keys)) {
        $p = $T.Pids[$id]
        try {
            $p.Refresh()
            if ($p.HasExited) { $lines += ("{0}.exe pid={1}: {2}" -f $p.ProcessName, $id, (Format-ExitCode $p.ExitCode $p.ProcessName)) }
            else { $lines += ("{0}.exe pid={1}: still running" -f $p.ProcessName, $id) }
        } catch { $lines += ("pid={0}: could not read exit state" -f $id) }
    }
    if ($T.Launcher) {
        try {
            $T.Launcher.Refresh()
            if ($T.Launcher.HasExited) { $lines += ("MagicRestoration.exe pid={0}: {1}" -f $T.Launcher.Id, (Format-ExitCode $T.Launcher.ExitCode 'launcher')) }
            else { $lines += ("MagicRestoration.exe pid={0}: still running" -f $T.Launcher.Id) }
        } catch { }
    }
    if ($lines.Count -eq 0) { $lines = @('(no game process was ever seen)') }
    return @($lines)
}
function Wait-ProcessesGone {
    param($T, [int]$Seconds)
    $end = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $end -and @(Get-AliveTracked $T).Count -gt 0) { Start-Sleep -Milliseconds 350 }
    return (@(Get-AliveTracked $T).Count -eq 0)
}
function Stop-Tracked {
    # The kill ladder (UI map 4.8): CloseMainWindow (proven on all three
    # exes Dec 11) -> photograph whatever dialog that produced, dump its
    # text, answer it with the caller's keys -> TerminateProcess, tracked
    # PIDs only, children before parents as far as we know them. Then give
    # the launcher its chance to restore displays and exit by itself.
    param($T, [string]$Tag, [string[]]$DialogKeys = @('N', 'Esc'))
    if (-not $T) { return }
    $wasCleanup = $script:InCleanup
    $script:InCleanup = $true
    try {
        Update-Tracked $T
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -gt 0) {
            # A live child (FaceMaker) blocks its parent in _P_WAIT; close
            # the youngest first so the parent can pump messages again.
            foreach ($p in @($alive | Sort-Object StartTime -Descending)) {
                try { $p.Refresh(); $ok = $p.CloseMainWindow(); LogOnly "  CloseMainWindow $($p.ProcessName) pid=$($p.Id) -> $ok" } catch { }
            }
            [void](Wait-ProcessesGone $T 6)
        }
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -gt 0) {
            Log '  Still open after the polite close - photographing whatever it is asking.'
            [void](Snap-Screen ($Tag + '-after-close-request'))
            [void](Dump-Tree $T ($Tag + '-after-close-request'))
            foreach ($k in $DialogKeys) {
                if (@(Get-AliveTracked $T).Count -eq 0) { break }
                LogOnly "  answering the close dialog with $k"
                try { Send-Key $k '(close dialog)' } catch { }
                [void](Wait-ProcessesGone $T 3)
            }
        }
        $alive = @(Get-AliveTracked $T)
        foreach ($p in @($alive | Sort-Object StartTime -Descending)) {
            Log ("  Force-closing {0}.exe (pid {1}) - a descendant of the launcher this test started." -f $p.ProcessName, $p.Id) 'Yellow'
            try { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue } catch { }
        }
        if ($alive.Count -gt 0) { Start-Sleep -Milliseconds 700 }
        if ($T.Launcher) {
            try {
                $end = (Get-Date).AddSeconds(12)
                while ((Get-Date) -lt $end) {
                    $T.Launcher.Refresh(); if ($T.Launcher.HasExited) { break }
                    Start-Sleep -Milliseconds 350
                }
                $T.Launcher.Refresh()
                if (-not $T.Launcher.HasExited) {
                    Log '  The launcher was still sitting there 12s after the game closed - closing it too (a finding).' 'Yellow'
                    LogOnly '  FINDING: launcher did not exit within 12s of the game closing'
                    try { Stop-Process -Id $T.Launcher.Id -Force -ErrorAction SilentlyContinue } catch { }
                }
            } catch { }
        }
        foreach ($l in @(Get-ExitLines $T)) { LogOnly "  $l" }
    } finally { $script:InCleanup = $wasCleanup }
}

# ---------------------------------------------------------------------------
# Launching. CLI verified in src/launcher.cpp:
#   MagicRestoration.exe [duel|campaign|deck] --game "PATH"
#                        --mode fullscreen|windowed|native --yes --verbose
# The launcher WAITS for the game (that is how it restores displays), so it
# is started async here and the game window is driven while it waits.
# ---------------------------------------------------------------------------
function Quote-Args {
    param([string[]]$ArgList)
    $out = @()
    foreach ($a in $ArgList) {
        if ($a -match '[\s"]' -and $a -notmatch '^".*"$') { $out += ('"' + ($a -replace '"', '\"') + '"') }
        else { $out += $a }
    }
    return @($out)
}
function Start-Game {
    # Returns @{ T; Win; Seconds } - Win is $null if no main window appeared
    # inside the cap, with everything that DID appear photographed and dumped.
    param([string]$Target, [string]$Mode, [string]$Tag, [string]$ExpectClass, [int]$CapSec = 25)
    $T = @{ Pids = @{}; Launcher = $null; Noted = @{}; Tag = $Tag }
    $argList = @($Target, '--game', $script:GameDir, '--mode', $Mode, '--yes', '--verbose')
    Log ("  Launching: MagicRestoration.exe {0} --mode {1} (game: {2})" -f $Target, $Mode, $script:GameDir)
    LogOnly "  RUN: `"$script:Launcher`" $($argList -join ' ')"
    $sp = @{
        FilePath = $script:Launcher; ArgumentList = (Quote-Args $argList)
        WorkingDirectory = $script:LauncherDir; PassThru = $true; ErrorAction = 'Stop'
        RedirectStandardOutput = (Join-Path $script:Report "$Tag-launcher-output.txt")
        RedirectStandardError  = (Join-Path $script:Report "$Tag-launcher-errors.txt")
        NoNewWindow = $true
    }
    $t0 = Get-Date
    try {
        $T.Launcher = Start-Process @sp
        try { $null = $T.Launcher.Handle } catch { }
    } catch {
        Log "  Could not start the launcher: $($_.Exception.Message)" 'Red'
        Log '  (If that mentions a virus or "operation did not complete", Defender probably ate it.)' 'Yellow'
        return [pscustomobject]@{ T = $T; Win = $null; Seconds = 0; Error = $_.Exception.Message }
    }
    $win = $null; $dialogShot = $false
    $end = (Get-Date).AddSeconds($CapSec)
    while ((Get-Date) -lt $end) {
        Update-Tracked $T
        $wins = @(Get-TrackedWindows $T -VisibleOnly)
        $win = @($wins | Where-Object { $_.ClassName -eq $ExpectClass -and $_.W -ge 200 }) |
               Sort-Object { $_.W * $_.H } -Descending | Select-Object -First 1
        if ($win) { break }
        # An unexpected dialog BEFORE the main window (assertion box, common
        # dialog, crash reporter): photograph and dump its text first, touch
        # it never - that ordering is evidence versus anecdote.
        $odd = @($wins | Where-Object { $_.ClassName -in @('#32770', 'DirectUIHWND') -or $_.Title -match 'error|assert|warning|memory' })
        if ($odd.Count -gt 0 -and -not $dialogShot) {
            $dialogShot = $true
            Log '  An unexpected dialog appeared before the game window. Photographing it, not touching it.' 'Yellow'
            [void](Snap-Screen ($Tag + '-unexpected-dialog'))
            [void](Dump-Tree $T ($Tag + '-unexpected-dialog'))
        }
        try {
            $T.Launcher.Refresh()
            if ($T.Launcher.HasExited -and @(Get-AliveTracked $T).Count -eq 0) { break }
        } catch { }
        Wait-Ms 400
    }
    if (-not $win) {
        # Class name may have changed under us; a big visible tracked window
        # is still worth driving, loudly labelled.
        $wins = @(Get-TrackedWindows $T -VisibleOnly)
        $win = @($wins | Where-Object { $_.W -ge 400 -and $_.H -ge 300 -and $_.Pid -ne $T.Launcher.Id }) |
               Sort-Object { $_.W * $_.H } -Descending | Select-Object -First 1
        if ($win) {
            Log ("  No {0} window; using the biggest tracked window instead: class [{1}] ""{2}"" {3}x{4}." -f `
                $ExpectClass, $win.ClassName, $win.Title, $win.W, $win.H) 'Yellow'
        }
    }
    $secs = [Math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
    if ($win) {
        Wait-Ms 1200                       # settle: palette, sound init, first paint
        [void](Wait-Stable $win -CapMs 5000)
        $win = Update-Win $win
        if ($win) {
            Log ("  Window up in ~{0}s: ""{1}"" class [{2}] {3}x{4} at ({5},{6}), {7}." -f `
                $secs, $win.Title, $win.ClassName, $win.W, $win.H, $win.X, $win.Y, (Get-AspectVerdict $win.W $win.H))
        }
    } else {
        Log "  No game window inside ${CapSec}s. Photographing whatever is there." 'Yellow'
        [void](Snap-Screen ($Tag + '-no-window'))
        [void](Dump-Tree $T ($Tag + '-no-window'))
        foreach ($l in @(Get-ExitLines $T)) { Log "    $l" }
    }
    return [pscustomobject]@{ T = $T; Win = $win; Seconds = $secs; Error = '' }
}
function Get-UnexpectedDialogs {
    # Visible top-level dialogs belonging to tracked processes, other than
    # the window we are driving. #32770 covers message boxes and the common
    # file dialog the duel save/load used in October.
    param($T, $MainWin)
    return @(Get-TrackedWindows $T -VisibleOnly | Where-Object {
        $_.ClassName -eq '#32770' -and (-not $MainWin -or [int64]$_.Hwnd -ne [int64]$MainWin.Hwnd) })
}

# ---------------------------------------------------------------------------
# Files: hashes, snapshots, diffs. A save is proven ON DISK, not on screen.
# The full-folder snapshot is name+size+mtime (fast, and the Dec 11 run
# already proved byte-identity of the whole install); key binaries and
# anything that changes get real SHA-256s.
# ---------------------------------------------------------------------------
function Get-Sha256 {
    param([string]$Path)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    $fs = $null
    try {
        $fs = [System.IO.File]::Open($Path, [System.IO.FileMode]::Open,
                  [System.IO.FileAccess]::Read, [System.IO.FileShare]::ReadWrite)
        return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLower()
    } catch { return '' }
    finally { if ($fs) { $fs.Dispose() }; $sha.Dispose() }
}
$script:KeyFiles = @('magic.exe', 'shandalar.exe', 'DECK.EXE', 'FaceMaker.exe',
                     'FaceMaker\FaceMaker.exe', 'deckdll.dll', 'CardArtLib.dll',
                     'DrawCardLib.dll', 'cdtools.dll', 'magsnd.dll', 'manalinkinterface.dll')
function Save-KeyHashes {
    param([string]$When)
    $rows = @()
    foreach ($rel in $script:KeyFiles) {
        $p = Join-Path $script:GameDir $rel
        $row = [pscustomobject]@{ File = $rel; Bytes = ''; SHA256 = 'MISSING' }
        if (Test-Path -LiteralPath $p) {
            try { $row.Bytes = (Get-Item -LiteralPath $p).Length; $row.SHA256 = Get-Sha256 $p } catch { }
        }
        $rows += $row
    }
    foreach ($rel in @('ScreenNames\player.scn', 'assertFile.txt')) {
        $p = Join-Path $script:GameDir $rel
        $row = [pscustomobject]@{ File = $rel; Bytes = ''; SHA256 = '(not present - game writes this)' }
        if (Test-Path -LiteralPath $p) {
            try { $row.Bytes = (Get-Item -LiteralPath $p).Length; $row.SHA256 = Get-Sha256 $p } catch { }
        }
        $rows += $row
    }
    try { $rows | Export-Csv -LiteralPath (Join-Path $script:Report "key-hashes-$When.csv") -NoTypeInformation -Encoding UTF8 } catch { }
    return @($rows)
}
function Get-FolderSnapshot {
    param([string]$Dir)
    $map = @{}
    try {
        foreach ($f in @(Get-ChildItem -LiteralPath $Dir -Recurse -File -ErrorAction SilentlyContinue)) {
            $rel = $f.FullName.Substring($Dir.Length).TrimStart('\')
            $map[$rel] = ('{0}|{1}' -f $f.Length, $f.LastWriteTimeUtc.Ticks)
        }
    } catch { LogOnly "snapshot of $Dir failed: $($_.Exception.Message)" }
    return $map
}
function Compare-Snapshots {
    # Returns @{ Lines; Added; Changed; Removed } with SHA-256 for anything
    # added or changed that still exists.
    param($Before, $After, [string]$Dir)
    $added = @(); $changed = @(); $removed = @(); $lines = @()
    foreach ($k in $After.Keys) {
        if (-not $Before.ContainsKey($k)) { $added += $k }
        elseif ($Before[$k] -ne $After[$k]) { $changed += $k }
    }
    foreach ($k in $Before.Keys) { if (-not $After.ContainsKey($k)) { $removed += $k } }
    foreach ($pair in @(@('ADDED', $added), @('CHANGED', $changed))) {
        foreach ($rel in @($pair[1] | Sort-Object)) {
            $p = Join-Path $Dir $rel
            $size = '?'; try { $size = (Get-Item -LiteralPath $p).Length } catch { }
            $lines += ('{0}  {1}  {2} bytes  sha256 {3}' -f $pair[0], $rel, $size, (Get-Sha256 $p))
        }
    }
    foreach ($rel in @($removed | Sort-Object)) { $lines += "REMOVED  $rel" }
    if ($lines.Count -eq 0) { $lines = @('(nothing in the game folder changed)') }
    return [pscustomobject]@{ Lines = @($lines); Added = @($added); Changed = @($changed); Removed = @($removed) }
}
function Get-SaveishChanges {
    # What counts as "the game saved something": SaveGame\, faces, profile,
    # decks, or any new file that is not a log/assertion dump.
    param($Diff)
    $all = @($Diff.Added) + @($Diff.Changed)
    return @($all | Where-Object {
        $_ -match '(?i)^(SaveGame|ScreenNames|DECKS|FaceArt|Faces)\\' -or
        $_ -match '(?i)\.(scn|sav|sve|fce|dck|e1m|face)$' })
}
function Save-Registry {
    # READ ONLY. Name/Email values blanked, same as Dec 11.
    param([string]$When)
    $keys = @('HKCU\Software\MicroProse', 'HKLM\Software\MicroProse', 'HKLM\Software\WOW6432Node\MicroProse')
    $out = @("Game registry keys, $When the deep test. Read-only query; this script writes nothing.",
             'Manalink=on would be a problem (it drags in dead DirectPlay code).', '')
    foreach ($k in $keys) {
        $out += "=== $k ==="
        try {
            $txt = & reg.exe query $k /s 2>&1 | Out-String
            if ($LASTEXITCODE -ne 0 -or $txt -match 'unable to find|ERROR:') { $out += '  (key does not exist)' }
            else {
                foreach ($l in ($txt -split "`r?`n")) {
                    if ($l -match '^\s+(Name|Email)\s+REG_\w+\s+') { $out += ($l -replace '(REG_\w+\s+).*$', '$1<blanked out by the harness>') }
                    elseif ($l.Trim()) { $out += $l }
                }
            }
        } catch { $out += "  (query failed: $($_.Exception.Message))" }
        $out += ''
    }
    Save-Text "registry-$When.txt" $out
}
function Save-CrashEvents {
    $out = @('Windows Application log, crashes/hangs since this run started.', '')
    try {
        $ev = Get-WinEvent -FilterHashtable @{
            LogName = 'Application'; Id = @(1000, 1001, 1002, 1005)
            StartTime = $script:RunStart.AddMinutes(-2)
        } -ErrorAction SilentlyContinue
        $mine = @(@($ev) | Where-Object { $_.Message -match 'magic|shandalar|deck|facemaker|mtgfix|MagicRestoration|cardart|drawcard' })
        if ($mine.Count -eq 0) { $out += 'None. (No crash was recorded by Windows during this run.)' }
        foreach ($e in $mine) {
            $out += ("--- {0}  id {1}  {2} ---" -f $e.TimeCreated, $e.Id, $e.ProviderName)
            $out += $e.Message; $out += ''
        }
    } catch { $out += "Could not read the event log: $($_.Exception.Message)" }
    Save-Text 'windows-crash-records.txt' $out
}

# ---------------------------------------------------------------------------
# Phase 0 - setup. Test copy only, FaceMaker decontaminated, backups taken,
# displays and hashes recorded. Nothing is launched in this phase.
# ---------------------------------------------------------------------------
$script:DefaultGame = 'C:\Games\Magic-DOTP-v3.0-InstallAudit-20261007\Program'
$script:FaceMakerPristine = 'b4f3d19614dcd825da846d097baa3cd9badc0c9852492bc27a8ba62c1741a493'  # 76,288 B, Duels v3.0 disc
$script:FaceMakerFixture  = '2ba65cadf88f302f39371bad1ce789707e248a7143d91587b45c8ad94c3707ec'  # 77,312 B, October DPI manifest

function Find-Launcher {
    $here = $PSScriptRoot
    if (-not $here) { $here = (Get-Location).Path }
    $cands = @($here, (Split-Path -Parent $here), (Join-Path $here 'bin'),
               (Join-Path (Split-Path -Parent $here) 'bin'),
               (Join-Path (Split-Path -Parent $here) 'build'),
               (Join-Path (Split-Path -Parent $here) 'dist'))
    foreach ($c in $cands) {
        if ($c -and (Test-Path -LiteralPath (Join-Path $c 'MagicRestoration.exe'))) {
            return (Join-Path $c 'MagicRestoration.exe')
        }
    }
    try {
        $found = Get-ChildItem -LiteralPath (Split-Path -Parent $here) -Filter 'MagicRestoration.exe' `
                     -Recurse -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    } catch { }
    return $null
}
function Test-GameDir {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
    $Path = $Path.Trim().Trim('"').TrimEnd('\')
    foreach ($cand in @($Path, (Join-Path $Path 'Program'))) {
        try {
            if ((Test-Path -LiteralPath (Join-Path $cand 'magic.exe')) -and
                (Test-Path -LiteralPath (Join-Path $cand 'shandalar.exe'))) { return $cand }
        } catch { }
    }
    return $null
}
function Get-LocalBackupDir {
    # Where a replaced GAME BINARY may live: on the test PC, never inside
    # the report folder, so it can never be zipped up and sent anywhere.
    # C:\MagicRestoration-backups first (obvious, survives TEMP cleanups);
    # if C:\ root refuses, a sibling of the report folder - still outside it.
    if ($script:LocalBackupDir) { return $script:LocalBackupDir }
    foreach ($cand in @('C:\MagicRestoration-backups',
                        (Join-Path (Split-Path -Parent $script:Report) 'MagicRestoration-backups'))) {
        try {
            if (-not (Test-Path -LiteralPath $cand)) {
                New-Item -ItemType Directory -Path $cand -Force -ErrorAction Stop | Out-Null
            }
            $probe = Join-Path $cand (".write-test-" + $PID)
            [System.IO.File]::WriteAllText($probe, 'ok')
            Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
            $script:LocalBackupDir = $cand
            return $cand
        } catch { LogOnly "  local backup folder $cand unusable: $($_.Exception.Message)" }
    }
    return $null
}
function Repair-FaceMaker {
    # THE pre-flight fix (FORENSICS anomaly 1). The test copy still contains
    # October's DPI-manifested FaceMaker.exe: per-monitor-aware before mtgfix
    # ever runs, so a campaign test against it would prove the wrong thing
    # while looking broken. Restore the pristine disc binary FROM the Clean
    # baseline (read-only there, always), fixture backed up first, hashes
    # verified on both sides. If the pristine copy cannot be found we still
    # run - but the summary says in plain words that the campaign child was
    # the fixture, so nobody misreads the result.
    $target = Join-Path $script:GameDir 'FaceMaker.exe'
    $lines = @('FaceMaker decontamination', '=========================', '',
               "Test copy:  $target",
               "Pristine:   76288 bytes  sha256 $script:FaceMakerPristine  (Duels v3.0 disc)",
               "Fixture:    77312 bytes  sha256 $script:FaceMakerFixture  (October DPI-manifested test EXE)", '')
    if (-not (Test-Path -LiteralPath $target)) {
        $script:FaceMakerState = 'MISSING from the test copy'
        $lines += 'FaceMaker.exe is MISSING from the test copy. The campaign child cannot spawn.'
        Save-Text 'facemaker.txt' $lines
        Add-Result 'Setup' 'FaceMaker decontamination' 'FAIL' 'FaceMaker.exe missing from the test copy'
        return
    }
    $curHash = Get-Sha256 $target
    $curSize = (Get-Item -LiteralPath $target).Length
    $lines += "Found:      $curSize bytes  sha256 $curHash"
    if ($curHash -eq $script:FaceMakerPristine) {
        $script:FaceMakerState = 'pristine disc binary (already correct)'
        $lines += 'Already the pristine disc binary. Nothing to do.'
        Save-Text 'facemaker.txt' $lines
        Add-Result 'Setup' 'FaceMaker decontamination' 'PASS' 'already pristine (76288 B, hash matches the disc)'
        return
    }
    $what = 'an UNRECOGNISED binary'
    if ($curHash -eq $script:FaceMakerFixture) { $what = "October's DPI-manifested fixture, exactly as forensics predicted" }
    Log "  FaceMaker.exe in the test copy is $what ($curSize bytes)." 'Yellow'
    $lines += "That is $what."

    # Find the pristine one in Clean: any FaceMaker.exe in any subfolder
    # whose size AND hash match. (FaceMaker\FaceMaker.exe is a different,
    # 89,088-byte standalone binary - the hash check is what keeps us from
    # grabbing it.) Clean is only read.
    $source = $null; $searched = @()
    if (Test-Path -LiteralPath $CleanPath) {
        $cands = @(Get-ChildItem -LiteralPath $CleanPath -Recurse -File -ErrorAction SilentlyContinue |
                   Where-Object { $_.Name -ieq 'FaceMaker.exe' })
        foreach ($c in $cands) {
            $h = Get-Sha256 $c.FullName
            $searched += ("  {0}  {1} bytes  {2}" -f $c.FullName, $c.Length, $h)
            if ($c.Length -eq 76288 -and $h -eq $script:FaceMakerPristine -and -not $source) { $source = $c.FullName }
        }
    }
    $lines += ''; $lines += "Searched $CleanPath (read-only) for FaceMaker.exe:"
    if ($searched.Count -eq 0) { $lines += '  (folder missing, or no FaceMaker.exe anywhere under it)' }
    $lines += $searched

    if (-not $source) {
        $script:FaceMakerState = "STILL THE FIXTURE/UNKNOWN ($curSize B, $curHash) - pristine copy not found under $CleanPath"
        $lines += ''
        $lines += '!! Pristine FaceMaker NOT FOUND. The run continues, but the campaign'
        $lines += '!! child is NOT the disc binary: its window size, DPI behaviour and'
        $lines += '!! centring prove nothing about a fresh install. Read phase 2 that way.'
        Save-Text 'facemaker.txt' $lines
        Log '  !! Pristine FaceMaker not found in Clean. Continuing, flagged everywhere.' 'Red'
        Add-Result 'Setup' 'FaceMaker decontamination' 'FAIL' "pristine copy not found under $CleanPath; campaign child is the fixture/unknown binary"
        return
    }

    # The fixture is a game binary: it is backed up LOCALLY, outside the
    # report folder, and only its path and hashes go in the zip. If no local
    # folder can be made, we do not replace anything - an unbacked-up
    # replacement is worse than a flagged fixture.
    $localDir = Get-LocalBackupDir
    if (-not $localDir) {
        $script:FaceMakerState = "STILL THE OLD BINARY - no writable local backup folder (C:\MagicRestoration-backups refused, report sibling refused)"
        $lines += '!! No writable LOCAL backup folder, so nothing was replaced.'
        $lines += '!! (The fixture never goes in the report zip, and never gets'
        $lines += '!!  overwritten without a backup. Treat phase 2 as fixture-grade.)'
        Save-Text 'facemaker.txt' $lines
        Log '  !! No writable local backup folder; FaceMaker left exactly as found.' 'Red'
        Add-Result 'Setup' 'FaceMaker decontamination' 'FAIL' 'no writable local backup folder; nothing replaced'
        return
    }
    $backup = Join-Path $localDir ("FaceMaker-replaced-{0}-{1}.exe.bak" -f $script:Stamp, $curHash.Substring(0, 8))
    $script:FaceMakerBackup = $backup
    try {
        Copy-Item -LiteralPath $target -Destination $backup -Force -ErrorAction Stop
        if ((Get-Sha256 $backup) -ne $curHash) { throw 'backup hash does not match the original' }
        $lines += ''; $lines += "Backed up the old one to: $backup (hash verified)"
        $lines += '                           LOCAL ONLY - a game binary never rides in the report zip;' 
        $lines += '                           only this path and the hashes above are in the zip.' 
        Copy-Item -LiteralPath $source -Destination $target -Force -ErrorAction Stop
        $newHash = Get-Sha256 $target
        $newSize = (Get-Item -LiteralPath $target).Length
        $lines += "Copied pristine from:     $source"
        $lines += "Test copy now:            $newSize bytes  sha256 $newHash"
        if ($newHash -eq $script:FaceMakerPristine -and $newSize -eq 76288) {
            $script:FaceMakerState = 'pristine disc binary (restored this run, fixture backed up)'
            $lines += 'VERIFIED: the test copy now has the disc FaceMaker. Clean was only read.'
            Log "  FaceMaker restored to the pristine disc binary and hash-verified. Fixture backed up LOCALLY at $backup (not in the report zip)." 'Green'
            Add-Result 'Setup' 'FaceMaker decontamination' 'PASS' "fixture backed up locally at $backup (never in the zip), pristine 76288 B copied from Clean, hash verified"
        } else {
            $script:FaceMakerState = "RESTORE DID NOT VERIFY ($newSize B, $newHash)"
            $lines += '!! The copy landed but the hash does NOT match. Treat phase 2 as fixture-grade evidence.'
            Add-Result 'Setup' 'FaceMaker decontamination' 'FAIL' "copied, but hash after copy is $newHash"
        }
    } catch {
        $script:FaceMakerState = "STILL THE OLD BINARY - restore failed: $($_.Exception.Message)"
        $lines += "!! Restore failed: $($_.Exception.Message)"
        $lines += '!! (A running copy of the game would lock the file. Nothing else was touched.)'
        Log "  !! FaceMaker restore failed: $($_.Exception.Message)" 'Red'
        Add-Result 'Setup' 'FaceMaker decontamination' 'FAIL' $_.Exception.Message
    }
    Save-Text 'facemaker.txt' $lines
}
function Backup-GameData {
    # A new game + save WILL write, and the shell may write profile data.
    # Whatever is there now goes in the report backup first, small as it is.
    $dest = Join-Path $script:BackupDir 'game-data-before'
    $copied = @()
    foreach ($rel in @('SaveGame', 'ScreenNames', 'DECKS', 'FaceArt')) {
        # (folder coverage unchanged; the root character sets join
        # below via Get-BackupCovered - the run-3 backup gap)
        $src = Join-Path $script:GameDir $rel
        if (-not (Test-Path -LiteralPath $src)) { continue }
        try {
            $files = @(Get-ChildItem -LiteralPath $src -Recurse -File -ErrorAction SilentlyContinue)
            foreach ($f in $files) {
                if ($f.Length -gt 16MB) { $copied += "SKIPPED (over 16 MB) $($f.FullName)"; continue }
                $sub = $f.FullName.Substring($script:GameDir.Length).TrimStart('\')
                $to = Join-Path $dest $sub
                $dir = Split-Path -Parent $to
                if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
                Copy-Item -LiteralPath $f.FullName -Destination $to -Force -ErrorAction SilentlyContinue
                $copied += ("{0}  {1} bytes  {2}" -f $sub, $f.Length, (Get-Sha256 $f.FullName))
            }
            if ($files.Count -eq 0) { $copied += "$rel\ exists and is empty" }
        } catch { $copied += "$rel backup failed: $($_.Exception.Message)" }
    }
    foreach ($f in @(Get-ChildItem -LiteralPath $script:GameDir -File -ErrorAction SilentlyContinue |
                     Where-Object { $_.Extension -in @('.scn', '.sav') -or (Get-BackupCovered $_.Name) })) {
        try {
            if (-not (Test-Path -LiteralPath $dest)) { New-Item -ItemType Directory -Path $dest -Force | Out-Null }
            Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dest $f.Name) -Force -ErrorAction SilentlyContinue
            $copied += ("{0}  {1} bytes  {2}" -f $f.Name, $f.Length, (Get-Sha256 $f.FullName))
        } catch { }
    }
    if ($copied.Count -eq 0) { $copied = @('(no saves, profile, decks or faces existed before this run)') }
    Save-Text 'backup\what-was-backed-up.txt' (@('Game data backed up before driving (in backup\game-data-before):', '') + $copied)
    LogOnly "game data backup: $($copied.Count) line(s)"
    return @($copied)
}
function Invoke-Setup {
    Banner 'Phase 0 - setup (nothing launched yet)'
    Log ("  Script DPI awareness: {0}; system DPI {1}; NumLock {2} (left exactly as found)." -f `
        $script:DpiMode, [DeepNative]::SystemDpi(), $(if ([DeepNative]::NumLockOn()) { 'on' } else { 'OFF - numpad movement may behave oddly, logged for the record' }))
    Log "  Displays recorded: $(Get-HomeDisplayText)"

    $script:Launcher = Find-Launcher
    if (-not $script:Launcher) {
        Add-Result 'Setup' 'Find launcher' 'FAIL' 'MagicRestoration.exe not found next to this script or one folder up'
        return $false
    }
    $script:LauncherDir = Split-Path -Parent $script:Launcher
    Log "  Launcher: $script:Launcher"
    # Which build is actually being tested, by hash - so a stale v1 folder
    # can never be misread as a v2 result (the launcher log also carries
    # the version string; this is the belt to that braces).
    $script:BuildHashes = @()
    foreach ($f in @($script:Launcher, (Join-Path $script:LauncherDir 'mtgfix.dll'),
                     (Join-Path $script:LauncherDir 'mtg-restoration.ini'))) {
        if (Test-Path -LiteralPath $f) {
            $script:BuildHashes += ("{0}  {1} bytes  sha256 {2}" -f $f, (Get-Item -LiteralPath $f).Length, (Get-Sha256 $f))
        } else { $script:BuildHashes += "$f  MISSING" }
    }
    foreach ($l in $script:BuildHashes) { LogOnly "  build: $l" }
    if (-not (Test-Path -LiteralPath (Join-Path $script:LauncherDir 'mtgfix.dll'))) {
        Add-Result 'Setup' 'mtgfix.dll next to launcher' 'FAIL' 'the launcher will refuse every launch without it; unzip the whole package together'
        return $false
    }

    $wanted = $script:DefaultGame
    if ($GamePath) { $wanted = $GamePath }
    if ($wanted -match '(?i)Magic-DOTP-v3\.0-Clean') {
        Log '  REFUSING: that is the Clean baseline. This test drives, saves and' 'Red'
        Log '  restores a file - it only ever runs against the test copy.' 'Red'
        Add-Result 'Setup' 'Game folder' 'FAIL' 'Clean baseline path refused by design'
        return $false
    }
    $script:GameDir = Test-GameDir $wanted
    if (-not $script:GameDir) {
        Log "  No game at $wanted (magic.exe + shandalar.exe)." 'Red'
        Log '  This test does not go hunting through other installs. If the test'
        Log '  copy moved, run:  DEEP-TEST.cmd -GamePath "C:\path\to\Program"'
        Add-Result 'Setup' 'Game folder' 'FAIL' "no magic.exe+shandalar.exe at $wanted"
        return $false
    }
    if ($script:GameDir -match '(?i)Magic-DOTP-v3\.0-Clean') {
        Add-Result 'Setup' 'Game folder' 'FAIL' 'resolved path is inside Clean; refused'
        return $false
    }
    Log "  Game (test copy): $script:GameDir"
    Add-Result 'Setup' 'Game folder' 'PASS' $script:GameDir

    $running = @(Get-GameProcesses)
    if ($running.Count -gt 0) {
        Log ("  Note: {0} game process(es) already running ({1}). They are not ours" -f `
            $running.Count, (($running | ForEach-Object { "$($_.ProcessName) pid=$($_.Id)" }) -join ', ')) 'Yellow'
        Log '  and will not be touched - but they may lock files or steal focus.' 'Yellow'
        Add-Result 'Setup' 'No game already running' 'UNKNOWN' "$($running.Count) game process(es) were already up; left alone"
    } else {
        Add-Result 'Setup' 'No game already running' 'PASS' 'clean desktop'
    }

    Repair-FaceMaker
    [void](Backup-GameData)
    [void](Save-KeyHashes 'before')
    Save-Registry 'before'
    $script:SnapshotBefore = Get-FolderSnapshot $script:GameDir
    Log ("  Game folder snapshot: {0} files. Key hashes, registry and backups are in the report." -f $script:SnapshotBefore.Count)
    Save-Text 'setup.txt' @(
        "Deep test run 1 - $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')",
        "PC: $env:COMPUTERNAME   user: $env:USERNAME   PowerShell: $($PSVersionTable.PSVersion)",
        "Script DPI: $script:DpiMode   system DPI: $([DeepNative]::SystemDpi())   NumLock: $([DeepNative]::NumLockOn())",
        "Displays recorded: $(Get-HomeDisplayText)",
        "Launcher: $script:Launcher",
        ("Build under test: " + ($script:BuildHashes -join ' | ')),
        "Game (test copy only): $script:GameDir",
        "Clean baseline (read-only, FaceMaker source): $CleanPath",
        "FaceMaker: $script:FaceMakerState",
        "Driving budget: $($script:InputCapSec)s of the $MaxMinutes minute cap; the rest is report and zip.",
        "Abort: Ctrl+Alt+Q (checked inside every wait).")
    return $true
}

# ---------------------------------------------------------------------------
# Phase 1 - deck builder, the canary. Highest confidence first: real child
# windows with known classes, so this is geometry-deterministic, and if THIS
# fails the input pipeline is broken and later phases would only be noise.
# Nothing is saved; any "save changes?" prompt is declined.
# ---------------------------------------------------------------------------
function Invoke-DeckPhase {
    Banner 'Phase 1 - deck builder (the input canary)'
    $r = Start-Game -Target 'deck' -Mode 'windowed' -Tag 'p1-deck' -ExpectClass 'MAGICDECK_MainClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Deck' 'Launch' 'FAIL' 'no deck window; see p1-deck launcher output and screenshots'
            return
        }
        $win = $r.Win
        Add-Result 'Deck' 'Launch' 'PASS' ("{0}x{1} at ({2},{3}), {4}; deck is NOT clamped by design, widescreen is expected" -f `
            $win.W, $win.H, $win.X, $win.Y, (Get-AspectVerdict $win.W $win.H))
        $flat = Dump-Tree $T 'p1-deck-open'
        $shot0 = Snap-Win 'p1-deck-open' $win
        [void](Snap-Screen 'p1-deck-screen')

        $strip   = Find-ChildByClass $flat 'MAGICDECK_HorzListClass'
        $filters = Find-ChildByClass $flat 'MAGICDECK_CardListFiltersClass'
        $surface = Find-ChildByClass $flat 'MAGICDECK_DeckSurfaceClass'
        $show    = Find-ChildByClass $flat 'MagicFullCardClass'
        foreach ($pair in @(@('collection strip', $strip), @('filters', $filters),
                            @('deck surface', $surface), @('showcase', $show))) {
            if ($pair[1]) { LogOnly ("  deck child {0}: {1}x{2} at ({3},{4})" -f $pair[0], $pair[1].W, $pair[1].H, $pair[1].X, $pair[1].Y) }
            else { LogOnly "  deck child $($pair[0]): NOT found by class; falling back to Dec 11 fractions" }
        }
        if ($strip) {
            Add-Result 'Deck' 'Child window tree' 'PASS' 'collection strip found by class; clicks use child rects, not guesses'
        } else {
            Add-Result 'Deck' 'Child window tree' 'UNKNOWN' 'known child classes not found with real rects; Dec 11 fractions used (tree dump has the truth)'
        }
        # One helper so every deck step prefers the child rect and says so.
        $inStrip = {
            param([double]$Fx, [double]$Fy)
            if ($strip) { $s = Update-Win $strip; if ($s) { return Get-FracPoint -X $s.X -Y $s.Y -W $s.W -H $s.H -Fx $Fx -Fy $Fy } }
            $w = Update-Win $win
            return Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx (0.02 + 0.96 * $Fx) -Fy 0.856
        }

        Check-Point 'deck hover'
        # Hover: showcase should swap Abomination for a later card.
        $p = & $inStrip 0.30 0.5
        Move-Cursor $p.X $p.Y; Wait-Ms 750
        $shot = Snap-Win 'p1-deck-hover-third-card' $win
        $d = Get-GridDiff $shot0.Grid $shot.Grid
        if ($d -ge 0.5) { Add-Result 'Deck' 'Hover changes showcase' 'PASS' ("screen {0}; screenshot {1}" -f (Format-Diff $d), $shot.Leaf) }
        else { Add-Result 'Deck' 'Hover changes showcase' 'UNKNOWN' ("screen {0} - hover may not have landed on a card, or the showcase needs a click" -f (Format-Diff $d)) }
        $prev = $shot

        Check-Point 'deck type-jump'
        # Type-to-jump: first four letters, per the manual. Click the strip
        # once for focus (a single click selects, it should not move a card).
        # RUN-1 FINDING: 'ligh' worked (Lightning Bolt in the showcase), then
        # 'shiv' changed NOTHING - its screenshot was byte-identical. The
        # jump buffer is cumulative with a timeout: 'shiv' typed ~1s after
        # 'ligh' appended to the buffer ("lighshiv" matches no card). Run 2
        # waits out the buffer (3.5s) and re-clicks the strip for focus
        # before the second jump, so each jump is judged on its own.
        $p = & $inStrip 0.12 0.5
        Invoke-ClickAt -X $p.X -Y $p.Y -Why 'collection strip, focus for type-to-jump'
        Wait-Ms 400
        Send-Text 'ligh' 90
        Wait-Ms 800
        $shot = Snap-Win 'p1-deck-type-ligh' $win
        $d1 = Get-GridDiff $prev.Grid $shot.Grid
        $prev = $shot
        Wait-Ms 3500
        $p = & $inStrip 0.12 0.5
        Invoke-ClickAt -X $p.X -Y $p.Y -Why 'collection strip, refocus after the jump-buffer timeout'
        Wait-Ms 400
        Send-Text 'shiv' 90
        Wait-Ms 800
        $shot = Snap-Win 'p1-deck-type-shiv' $win
        $d2 = Get-GridDiff $prev.Grid $shot.Grid
        $prev = $shot
        if ($d1 -ge 0.5 -and $d2 -ge 0.5) {
            Add-Result 'Deck' 'Type-to-jump (ligh / shiv)' 'PASS' ("ligh {0} (Lightning Bolt in run 1), shiv {1} after a 3.5s buffer reset - Shivan Dragon expected in the showcase shot" -f (Format-Diff $d1), (Format-Diff $d2))
        } elseif ($d1 -ge 0.5) {
            Add-Result 'Deck' 'Type-to-jump (ligh / shiv)' 'UNKNOWN' ("ligh {0} worked again; shiv {1} STILL changed nothing even after the buffer-reset wait - not a timing artefact then; screenshots decide" -f (Format-Diff $d1), (Format-Diff $d2))
        } else {
            Add-Result 'Deck' 'Type-to-jump (ligh / shiv)' 'UNKNOWN' ("ligh {0}, shiv {1} - typing changed nothing this time; focus, or the feature is campaign-deck-screen only" -f (Format-Diff $d1), (Format-Diff $d2))
        }

        Check-Point 'deck scroll'
        # Scroll, in order, photographing each: arrows, PageDown, wheel,
        # click at the strip's right end. Which one moved it is the finding.
        $moved = @()
        foreach ($try in @('Right arrows', 'PageDown', 'mouse wheel', 'right-end click')) {
            Check-Point "deck scroll $try"
            if ($try -eq 'Right arrows') { foreach ($i in 1..5) { Send-Key 'Right'; Wait-Ms 120 } }
            elseif ($try -eq 'PageDown') { Send-Key 'PageDown' }
            elseif ($try -eq 'mouse wheel') {
                $p = & $inStrip 0.5 0.5; Move-Cursor $p.X $p.Y; Wait-Ms 200
                [void][DeepNative]::Mouse([uint32]0x0800, -360)
            } else {
                $p = & $inStrip 0.985 0.5
                Invoke-ClickAt -X $p.X -Y $p.Y -Why 'collection strip right end (scroll guess)'
            }
            Wait-Ms 650
            $shot = Snap-Win ("p1-deck-scroll-" + ($try -replace ' ', '-')) $win
            $d = Get-GridDiff $prev.Grid $shot.Grid
            LogOnly "  deck scroll via $try`: $(Format-Diff $d)"
            if ($d -ge 0.5) { $moved += $try }
            $prev = $shot
        }
        if ($moved.Count -gt 0) { Add-Result 'Deck' 'Collection scrolls' 'PASS' ("moved by: {0}" -f ($moved -join ', ')) }
        else { Add-Result 'Deck' 'Collection scrolls' 'UNKNOWN' 'arrows/PageDown/wheel/right-end all changed nothing measurable; scrollbar geometry is in the tree dump' }

        Check-Point 'deck filters'
        # RUN 4: MANUAL-CHECK ITEM, CLOSED as an automated test
        # (FORENSICS-RUN3.md SS6). Three runs produced the identical
        # symptom - ON diff 8.50%, OFF ~0.4% - including run 3 with the
        # pixel-measured click (child frac (0.304, 0.5) = screen
        # (1177,1531), log-verified). The 8.50% is deterministic because
        # it is the STRIP'S SCROLL snapping home when the filter bar is
        # clicked (the comparison grid is the last scroll shot), not
        # filtering; both ON and OFF photographs show every colour in
        # the strip. The automated toggle test measures the wrong thing,
        # so run 4 clicks the icon once each way purely to PHOTOGRAPH
        # the states for a human glance and records MANUAL. No verdict
        # logic, no reset re-judgement, no more cycles: deck filters
        # are cosmetic in a builder that is otherwise fully proven.
        $flat = Dump-Tree $T 'p1-deck-before-filters'
        $filters = Find-ChildByClass $flat 'MAGICDECK_CardListFiltersClass'
        if ($filters) {
            $f = Update-Win $filters
            $p = Get-FracPoint -X $f.X -Y $f.Y -W $f.W -H $f.H -Fx 0.304 -Fy 0.5
            LogOnly "  filters child $($f.W)x$($f.H) at ($($f.X),$($f.Y)); red mana icon at child frac (0.304,0.5) = ($($p.X),$($p.Y))"
        } else {
            $w = Update-Win $win
            $p = Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx 0.10 -Fy 0.709
        }
        Invoke-ClickAt -X $p.X -Y $p.Y -Why 'red mana filter ON (photograph for the manual check)'
        Wait-Ms 800
        $shot = Snap-Win 'p1-deck-filter-on' $win
        $dOn = Get-GridDiff $prev.Grid $shot.Grid
        Invoke-ClickAt -X $p.X -Y $p.Y -Why 'red mana filter OFF again (photograph for the manual check)'
        Wait-Ms 800
        $prev = Snap-Win 'p1-deck-filter-off' $win
        $dOff = -1; if ($prev -and $shot) { $dOff = Get-GridDiff $shot.Grid $prev.Grid }
        LogOnly "  filter photographs taken (on $(Format-Diff $dOn), off $(Format-Diff $dOff)) - diffs logged for the record, NOT judged: the ON diff is the strip scroll snap (FORENSICS-RUN3.md SS6)"
        Add-Result 'Deck' 'Filter toggle' 'MANUAL' ("photographed on/off for a human glance (shots p1-deck-filter-on/off); automated judging closed after 3 identical runs - the measured diff is the strip scroll snap, not the filter (FORENSICS-RUN3.md SS6). Cosmetic; does not gate anything")

        Check-Point 'deck add/remove'
        # Double-click a collection card into the deck, then double-click it
        # back out. NOT saved, ever; the folder diff at the end is the check
        # that no .dck appeared.
        $p = & $inStrip 0.20 0.5
        Invoke-ClickAt -X $p.X -Y $p.Y -Why 'double-click collection card into the deck' -Double
        Wait-Ms 900
        $shot = Snap-Win 'p1-deck-card-added' $win
        $dAdd = Get-GridDiff $prev.Grid $shot.Grid
        $prev = $shot
        $flat = Dump-Tree $T 'p1-deck-after-add'
        $surface = Find-ChildByClass $flat 'MAGICDECK_DeckSurfaceClass'
        if ($surface) {
            $s = Update-Win $surface
            $p = Get-FracPoint -X $s.X -Y $s.Y -W $s.W -H $s.H -Fx 0.10 -Fy 0.14
        } else {
            $w = Update-Win $win
            $p = Get-FracPoint -X $w.X -Y $w.Y -W $w.W -H $w.H -Fx 0.40 -Fy 0.12
        }
        Invoke-ClickAt -X $p.X -Y $p.Y -Why 'double-click the added card back out of the deck (top-left of the surface, estimated)' -Double
        Wait-Ms 900
        $shot = Snap-Win 'p1-deck-card-removed' $win
        $dRem = Get-GridDiff $prev.Grid $shot.Grid
        if ($dAdd -ge 0.5) {
            Add-Result 'Deck' 'Add a card (double-click)' 'PASS' ("deck surface {0}; remove attempt {1}; nothing saved" -f (Format-Diff $dAdd), (Format-Diff $dRem))
        } else {
            Add-Result 'Deck' 'Add a card (double-click)' 'UNKNOWN' ("double-click {0} - timing, target, or drag is the only way in this build" -f (Format-Diff $dAdd))
        }
        # Card art verdict is NOT guessed here: it is computed at the end
        # from the copied mtgfix logs (Resolve-CardArtVerdict), because the
        # scaler lines are the proof and run 1 left this UNKNOWN even
        # though its own deck log had 9 calls in it.
        $script:DeckArtPending = $true
    } finally {
        # Decline any save prompt: N, then Esc. A killed unsaved deck changes
        # nothing on disk, which is exactly the point.
        Stop-Tracked -T $T -Tag 'p1-deck' -DialogKeys @('N', 'Esc')
        $disp = Restore-Display 'after deck'
        LogOnly "display after deck: $disp"
    }
}

# ---------------------------------------------------------------------------
# Phase 2 - campaign. Creation is a state walker over classified
# screens (menu/colour/facemaker/encounter/unknown), the FaceMaker
# child is polled after every click, and its Save button is a MEASURED
# point now. Run 4: creation is proven; the name screen is Enter on a
# pre-filled field; the modal encounter is resolved before the world
# probes; the world map and save slots are still first contact.
# ---------------------------------------------------------------------------
function Step-Shot {
    # Wait for the picture to settle, photograph, log the diff against the
    # previous state. Returns the shot (or $null).
    param($Win, [string]$Name, $PrevGrid = $null, [int]$SettleMs = 700)
    Wait-Ms $SettleMs
    [void](Wait-Stable $Win -CapMs 4500)
    $shot = Snap-Win $Name $Win
    if ($shot -and $null -ne $PrevGrid) {
        LogOnly ("  {0}: {1} vs previous screen" -f $Name, (Format-Diff (Get-GridDiff $PrevGrid $shot.Grid)))
    }
    return $shot
}
function Get-FaceMakerChild {
    # Any tracked process other than the campaign parent: in this phase
    # that can only be the FaceMaker child (the launcher is tracked
    # separately, saves are files). Returns @{ Kind='alive'|'exited'; Proc }
    # or $null when no child has been seen at all.
    param($T, $ParentWin)
    Update-Tracked $T
    $exited = $null
    foreach ($id in @($T.Pids.Keys)) {
        if ($id -eq $ParentWin.Pid) { continue }
        $p = $T.Pids[$id]
        try {
            $p.Refresh()
            if (-not $p.HasExited) { return @{ Kind = 'alive'; Proc = $p } }
            if (-not $exited) { $exited = $p }
        } catch { }
    }
    if ($exited) { return @{ Kind = 'exited'; Proc = $exited } }
    return $null
}
function Test-ChildExited {
    param($Child, [int]$WaitSec)
    $end = (Get-Date).AddSeconds($WaitSec)
    while ((Get-Date) -lt $end) {
        try { $Child.Refresh(); if ($Child.HasExited) { return $true } } catch { return $true }
        Wait-Ms 400
    }
    try { $Child.Refresh(); return $Child.HasExited } catch { return $true }
}
function Invoke-FaceMakerSave {
    # What FaceMaker is (run-1/2 photographs, window trees, mtgfix child
    # log): a separate pristine FaceMaker.exe the parent spawns with
    # _spawnl(_P_WAIT, "/S") and BLOCKS on. A single canvas window, same
    # rect as the parent, ZERO child controls, no name field - a complete
    # default wizard face is already assembled. The editor is:
    #   portrait top-left; a button column right of it -
    #     Save       centre (0.388, 0.111)   <- pixel-measured, run 2
    #     Leave      centre (0.388, 0.208)
    #     Wizard     centre (0.388, 0.317), arrows at x 0.325 / 0.446
    #     Variations centre (0.388, 0.421)
    #   six variation panels with arrow pairs beneath (y ~0.934).
    # RUN 2'S LESSON (FORENSICS-RUN2.md): the Save clicks LANDED (the
    # plaque's hover highlight is the only pixel change they made) but
    # Save neither exits the child nor writes a file. The face most
    # likely returns through the shared sections rpbips1/rpbips2,
    # making LEAVE the exit verb; and Save may be gated on the face
    # being modified. Run 3 therefore branches, in order:
    #   1. Wizard right-arrow - a visible portrait change proves button
    #      input works AND modifies the face (ungates Save).
    #   2. Save (measured centre). A #32770 dialog (comdlg32 is among
    #      the child's imports) is photographed/handled, not assumed.
    #   3. Leave (measured centre) - the expected exit.
    #   4. Enter, once, in case the child waits on a key.
    #   5. Esc - LABELLED LAST-RESORT DIAGNOSTIC ONLY. Run 1 proved Esc
    #      exits the child unsaved (code -1); a branch that needs it is
    #      reported as creation-aborted, never as success.
    # Returns @{ Status = proceed|leave-menu|failed; Detail }
    param($T, $ParentWin, $Child, $MenuGrid, [int]$SaveNo)
    $tag = "p2-facemaker-s$SaveNo"
    $path = ''; try { $path = $Child.Path } catch { }
    Log ("  FaceMaker child is ALIVE: {0}.exe pid={1} {2}" -f $Child.ProcessName, $Child.Id, $path) 'Green'
    LogOnly "  FaceMaker binary state this run: $script:FaceMakerState"
    LogOnly "  displays with child up: $(Get-DisplayTextNow)"

    $cwin = $null
    $end = (Get-Date).AddSeconds(12)
    while ((Get-Date) -lt $end -and -not $cwin) {
        $wins = @(Get-TrackedWindows $T -VisibleOnly | Where-Object { $_.Pid -eq $Child.Id -and $_.W -ge 150 -and $_.H -ge 100 })
        $cwin = $wins | Sort-Object { $_.W * $_.H } -Descending | Select-Object -First 1
        if (-not $cwin) { Wait-Ms 400 }
    }
    if (-not $cwin) {
        [void](Snap-Screen ($tag + '-child-no-window'))
        [void](Dump-Tree $T ($tag + '-child-no-window'))
        return [pscustomobject]@{ Status = 'failed'; Detail = 'child process alive but no real window inside 12s' }
    }
    Wait-Ms 1000
    [void](Wait-Stable $cwin -CapMs 5000)
    $cwin = Update-Win $cwin
    # Foreground BEFORE photographing - run 1's editor shots only showed
    # the editor by luck of z-order; its "difficulty" shot showed the
    # child while labelled as the parent. Verify who is in front.
    [void](Ensure-Foreground $cwin)
    $fg = Get-ForegroundPid
    if ($fg -ne 0 -and $fg -ne $Child.Id) {
        Log "  Foreground pid is $fg, not the FaceMaker child $($Child.Id) - screenshots may show another window; proceeding carefully." 'Yellow'
    }
    Log ("  FaceMaker window: ""{0}"" class [{1}] {2}x{3} at ({4},{5}), {6}; foreground pid {7}." -f `
        $cwin.Title, $cwin.ClassName, $cwin.W, $cwin.H, $cwin.X, $cwin.Y, (Get-AspectVerdict $cwin.W $cwin.H), $fg) 'Green'
    [void](Dump-Tree $T ($tag + '-open'))
    $shot = Snap-Win ($tag + '-open') $cwin
    [void](Snap-Screen ($tag + '-screen'))
    $cls = Get-WinScreenClass $cwin
    if ($cls -ne 'facemaker') {
        Log "  Child screen classifies as '$cls', not 'facemaker' - the Save coordinates are still the measured editor layout; the photograph decides." 'Yellow'
    }

    $finish = {
        param([string]$How)
        $code = $null; try { $code = $Child.ExitCode } catch { }
        $disp = Restore-Display 'after FaceMaker child exit'
        # The child is gone, so the parent owns its rect again; foreground
        # it before trusting the comparison (same run-1 lesson).
        [void](Ensure-Foreground $ParentWin)
        $pshot = Step-Shot $ParentWin ($tag + '-child-exited-parent') $MenuGrid
        $dMenu = -1; if ($pshot) { $dMenu = Get-GridDiff $MenuGrid $pshot.Grid }
        LogOnly ("  child exited ({0}) via {1}; parent vs main menu {2}; display {3}" -f `
            (Format-ExitCode $code 'facemaker'), $How, (Format-Diff $dMenu), $disp)
        if ($dMenu -ge 0 -and $dMenu -lt 2.5) {
            return [pscustomobject]@{ Status = 'leave-menu'; Detail = ("{0} ended the child ({1}) but the parent is back at the MAIN MENU - that was Leave, not Save" -f $How, (Format-ExitCode $code 'facemaker')) }
        }
        return [pscustomobject]@{ Status = 'proceed'; Detail = ("{0} ended the child ({1}) and the parent moved on ({2} vs menu) - creation advanced past FaceMaker" -f $How, (Format-ExitCode $code 'facemaker'), (Format-Diff $dMenu)) }
    }

    # Branch 1 (diagnostic + ungating): the Wizard right-arrow. If the
    # portrait visibly changes, button input provably reaches this child
    # (hover already did) and the face is now MODIFIED, so a Save that
    # was gated on "nothing to save" is ungated. If even this does
    # nothing, the problem is input activation, and the log says so.
    $before = Get-GridFor $cwin
    [void](Click-Frac $cwin 0.446 0.317 'FaceMaker Wizard right-arrow (MEASURED arrowhead centre; diagnostic + modifies the face)')
    Wait-Ms 900
    $shotW = Snap-Win ($tag + '-after-wizard-arrow') $cwin
    $dW = -1; if ($shotW) { $dW = Get-GridDiff $before $shotW.Grid }
    $inputWorks = ($dW -ge 0.5)
    LogOnly "  after the Wizard arrow: child alive=$( -not (Test-ChildExited $Child 0) ), screen $(Format-Diff $dW) - button input $(if ($inputWorks) { 'PROVEN (portrait changed)' } else { 'NOT proven by this click' })"
    if (Test-ChildExited $Child 2) { return (& $finish 'Wizard arrow click (child exited on it)') }

    # Branch 2: Save, measured centre (0.388, 0.111) - run 2 pixel-diffed
    # the plaque at x 575..815, y 106..192; its clicks landed inside it
    # and only the hover highlight changed. With the face modified
    # (branch 1) Save gets its fair second chance.
    $before = Get-GridFor $cwin
    [void](Click-Frac $cwin 0.388 0.111 'FaceMaker Save (MEASURED plaque centre, run-2 pixel diff)')
    if (Test-ChildExited $Child 6) { return (& $finish 'Save click (0.388, 0.111) after a Wizard-arrow modification') }
    $shotA = Snap-Win ($tag + '-after-save-click') $cwin
    $dA = -1; if ($shotA) { $dA = Get-GridDiff $before $shotA.Grid }
    LogOnly "  after the Save click: child alive, screen $(Format-Diff $dA)"
    # A file dialog after Save (comdlg32 is in the child's imports) would
    # be a #32770 top-level window: photograph it, tree it, and press
    # Enter (the default button is the confirm in a save dialog).
    $flatD = Dump-Tree $T ($tag + '-after-save-tree')
    $dlgD = @($flatD | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq '#32770' -and $_.Win.Visible }) | Select-Object -First 1
    if ($dlgD) {
        Log '  A #32770 dialog is up after Save - photographing it and pressing Enter (a save-file dialog confirms on Enter).' 'Yellow'
        [void](Snap-Screen ($tag + '-save-dialog'))
        Send-Key 'Enter' '(confirm the dialog Save opened, if it is one)'
        if (Test-ChildExited $Child 6) { return (& $finish 'Save, then Enter on the dialog it opened') }
        [void](Snap-Win ($tag + '-save-dialog-stuck') $cwin)
    }
    if ((Get-ChangeClass $dA) -eq 'wholesale') {
        # A full-screen change with the child alive (run-2 code called
        # this the final-look screen): one centre click to proceed.
        Log '  Wholesale change with the child alive after Save - clicking its centre to proceed.'
        [void](Click-Frac $cwin 0.50 0.50 'post-Save wholesale screen: centre click to proceed')
        if (Test-ChildExited $Child 6) { return (& $finish 'Save, then a centre click on the screen that followed') }
        [void](Snap-Win ($tag + '-final-look-stuck') $cwin)
    }

    # Branch 3: Leave - the expected exit verb in run 3's model (the face
    # returns via the shared sections; Save commits, Leave leaves). The
    # finish closure separates the outcomes by where the PARENT lands:
    # advanced = creation proceeds; main menu = Leave aborted creation.
    Log '  Save did not exit the child. Clicking Leave (MEASURED centre (0.388, 0.208)) - the expected exit; Save above should already have committed the face.'
    [void](Ensure-Foreground $cwin)
    LogOnly "  foreground pid before Leave: $(Get-ForegroundPid) (child $($Child.Id)); cursor read-back is logged by the click itself"
    [void](Click-Frac $cwin 0.388 0.208 'FaceMaker Leave (MEASURED plaque centre)')
    if (Test-ChildExited $Child 10) { return (& $finish 'Save, then Leave (Save commits via shared section, Leave exits)') }
    [void](Snap-Win ($tag + '-after-leave-click') $cwin)
    [void](Dump-Tree $T ($tag + '-after-leave'))

    # Branch 4: one Enter, in case the child is waiting on a keypress
    # rather than a button (its keyboard path is proven: run-1 Esc).
    Send-Key 'Enter' '(FaceMaker still open after Save+Leave - one Enter in case it waits on a key)'
    if (Test-ChildExited $Child 5) { return (& $finish 'Save, Leave, then Enter') }

    # Branch 5: Esc - LAST-RESORT DIAGNOSTIC, LABELLED. Run 1 proved Esc
    # exits this child UNSAVED (code -1), which aborts creation. It is
    # pressed here only to prove the keyboard path still reaches the
    # child in this run; the result is reported as failed either way,
    # and the walker must not treat anything after it as created.
    Log '  DIAGNOSTIC ONLY: Save, Leave and Enter all failed. Pressing Esc to prove the keyboard path reaches the child (run 1: Esc exits UNSAVED, code -1). Creation is scored ABORTED if this is what ends the child.' 'Red'
    Send-Key 'Esc' '(DIAGNOSTIC ONLY - expected to exit FaceMaker unsaved and abort creation)'
    if (Test-ChildExited $Child 5) {
        $code = $null; try { $code = $Child.ExitCode } catch { }
        [void](Snap-Win ($tag + '-after-diagnostic-esc') $ParentWin)
        return [pscustomobject]@{ Status = 'failed'; Detail = ("DIAGNOSTIC Esc exited the child ({0}) after Save and Leave both failed - creation ABORTED unsaved; button input $(if ($inputWorks) { 'was proven by the Wizard arrow' } else { 'was NOT proven (Wizard arrow changed nothing)' }); see p2-facemaker shots" -f (Format-ExitCode $code 'facemaker')) }
    }
    [void](Snap-Win ($tag + '-save-failed') $cwin)
    [void](Dump-Tree $T ($tag + '-save-failed'))
    return [pscustomobject]@{ Status = 'failed'; Detail = ("FaceMaker survived everything: Wizard arrow (portrait $(if ($inputWorks) { 'CHANGED - button input proven' } else { 'unchanged - button input NOT proven' })), Save (0.388,0.111), Leave (0.388,0.208), Enter and the diagnostic Esc; editor photographed open - see p2-facemaker shots") }
}
function Invoke-CreationWalk {
    # Character creation as a STATE WALKER (run 2). Run 1 assumed the
    # October order menu -> difficulty -> colour -> spawn; its own logs
    # prove the spawn fired ~1s after Start New Game, BEFORE the
    # difficulty/colour clicks (the test copy remembers profile choices).
    # So the order is not fixed: after EVERY click, poll for the child
    # first, and classify the parent screen before clicking anything.
    # Returns @{ Status = created|failed|no-child; Detail }
    param($T, $Win, $MenuGrid)
    $clicked = @{ sng = 0; apprentice = 0; green = 0 }
    $saves = 0; $leaves = 0; $sawChild = $false; $exitedFast = $null
    $sngReported = $false
    foreach ($step in 1..16) {
        Check-Point "creation walk step $step"
        # 1. The child outranks everything: while it lives the parent is
        #    blocked in _P_WAIT and must never be clicked.
        $found = Get-FaceMakerChild $T $Win
        if ($found -and $found.Kind -eq 'alive') {
            $sawChild = $true
            $fr = Invoke-FaceMakerSave -T $T -ParentWin $Win -Child $found.Proc -MenuGrid $MenuGrid -SaveNo ($saves + 1)
            if ($fr.Status -eq 'proceed') {
                $saves++
                return [pscustomobject]@{ Status = 'created'; Detail = $fr.Detail }
            }
            if ($fr.Status -eq 'leave-menu') {
                $leaves++
                Log "  FaceMaker ended at the menu (Leave?) - restarting creation, attempt $($leaves + 1)." 'Yellow'
                if ($leaves -ge 2) {
                    return [pscustomobject]@{ Status = 'failed'; Detail = 'FaceMaker Save landed us back at the main menu twice; the measured Save point is wrong in a way photographs must settle' }
                }
                Wait-Ms 1000
                continue
            }
            return [pscustomobject]@{ Status = 'failed'; Detail = $fr.Detail }
        }
        if ($found -and $found.Kind -eq 'exited' -and -not $sawChild) { $exitedFast = $found.Proc }

        # 2. No child: classify the parent (foregrounded + verified first).
        [void](Ensure-Foreground $Win)
        $fg = Get-ForegroundPid
        if ($fg -ne 0 -and $fg -ne $Win.Pid) {
            Log "  Foreground pid is $fg, not the campaign parent $($Win.Pid); classifying anyway, clicks may need a retry." 'Yellow'
        }
        $cls = Get-WinScreenClass $Win
        Log "  Creation walk step $step`: parent screen class '$cls' (clicks so far: sng=$($clicked.sng) apprentice=$($clicked.apprentice) green=$($clicked.green), saves=$saves leaves=$leaves)"
        if ($cls -eq 'menu') {
            if ($saves -gt 0) {
                return [pscustomobject]@{ Status = 'failed'; Detail = 'parent is back at the main menu AFTER a FaceMaker Save - creation did not stick' }
            }
            if ($clicked.sng -ge 3) {
                return [pscustomobject]@{ Status = 'failed'; Detail = 'Start New Game clicked 3 times and the menu never changed' }
            }
            $beforeM = Get-GridFor $Win
            [void](Click-Frac $Win 0.45 0.645 'Start New Game (measured)')
            $clicked.sng++
            Wait-Ms 1300
            if (-not $sngReported) {
                $sngReported = $true
                $afterM = Get-GridFor $Win
                $dM = Get-GridDiff $beforeM $afterM
                if ($dM -ge 8) { Add-Result 'Campaign' 'Start New Game click' 'PASS' ("new screen, {0}" -f (Format-Diff $dM)) }
                else { Add-Result 'Campaign' 'Start New Game click' 'UNKNOWN' ("screen {0} after the measured click; the walker continues regardless" -f (Format-Diff $dM)) }
            }
            continue
        }
        if ($cls -eq 'colour') {
            if ($clicked.green -ge 2) {
                return [pscustomobject]@{ Status = 'failed'; Detail = 'colour screen survived 2 Green clicks and no child ever appeared' }
            }
            [void](Click-Frac $Win 0.251 0.652 'Green (the only measured point on this screen; spawns FaceMaker)')
            $clicked.green++
            # The spawn can take a moment; give the child poll a real
            # chance before classifying (and never re-click a parent that
            # may already be blocked in _P_WAIT).
            $end = (Get-Date).AddSeconds(6)
            $spawned = $false
            while ((Get-Date) -lt $end) {
                $f2 = Get-FaceMakerChild $T $Win
                if ($f2 -and $f2.Kind -eq 'alive') { $spawned = $true; break }
                Wait-Ms 400
            }
            LogOnly "  after Green click: child spawned=$spawned"
            continue
        }
        if ($cls -eq 'facemaker') {
            # The parent's rect shows the editor texture but no child
            # process is tracked: the child may have spawned and exited
            # between polls, or tracking missed it. Wait once, re-poll.
            Log '  Parent rect shows FaceMaker texture but no child is tracked; waiting and re-polling once.' 'Yellow'
            Wait-Ms 1500
            $f3 = Get-FaceMakerChild $T $Win
            if ($f3 -and $f3.Kind -eq 'alive') { continue }
            if ($exitedFast -or ($f3 -and $f3.Kind -eq 'exited')) {
                $p = $exitedFast; if (-not $p) { $p = $f3.Proc }
                $code = $null; try { $code = $p.ExitCode } catch { }
                return [pscustomobject]@{ Status = 'failed'; Detail = ("FaceMaker texture on screen but the child already exited ({0}) before it could be driven" -f (Format-ExitCode $code 'facemaker')) }
            }
            return [pscustomobject]@{ Status = 'failed'; Detail = 'parent rect classifies as FaceMaker but no child process exists - z-order or tracking anomaly; photographs in the report' }
        }
        # 'unknown': the difficulty screen (never photographed - run 1's
        # "difficulty" shot was the child), or a post-creation screen
        # (name / world). Context decides.
        [void](Snap-Win ("p2-walk-step$step-unknown") $Win)
        [void](Dump-Tree $T ("p2-walk-step$step-unknown"))
        if ($clicked.sng -gt 0 -and $clicked.apprentice -eq 0) {
            [void](Click-Frac $Win 0.598 0.242 'Apprentice (single measured Oct click, hover first)')
            $clicked.apprentice++
            Wait-Ms 1300
            continue
        }
        if ($clicked.apprentice -gt 0 -and $clicked.green -eq 0 -and -not $sawChild) {
            # Difficulty is done but the colour screen did not classify as
            # 'colour' (signature risk): one measured Green click. If this
            # is really the colour screen the child spawns and the next
            # step handles it; if it is a later screen the click is a
            # photographed, logged gamble on an empty area.
            Log '  Unknown screen after Apprentice; trying the measured Green point once in case this IS the colour screen.' 'Yellow'
            [void](Click-Frac $Win 0.251 0.652 'Green (measured; colour-screen insurance)')
            $clicked.green++
            Wait-Ms 1300
            continue
        }
        if ($sawChild -or $clicked.green -gt 0 -or $clicked.apprentice -gt 0) {
            return [pscustomobject]@{ Status = 'created'; Detail = 'creation chain finished (FaceMaker handled or bypassed by remembered profile); the unknown screen ahead is name or world' }
        }
        return [pscustomobject]@{ Status = 'failed'; Detail = 'first creation screen classifies as unknown and no click has been made yet - photographs in the report' }
    }
    if ($exitedFast -and -not $sawChild) {
        $code = $null; try { $code = $exitedFast.ExitCode } catch { }
        return [pscustomobject]@{ Status = 'failed'; Detail = ("FaceMaker spawned and exited before it could be driven ({0})" -f (Format-ExitCode $code 'facemaker')) }
    }
    if (-not $sawChild -and $clicked.green -eq 0) {
        return [pscustomobject]@{ Status = 'no-child'; Detail = 'the walk never reached a colour click and no child ever spawned; screens photographed at every step' }
    }
    return [pscustomobject]@{ Status = 'failed'; Detail = 'creation walk exhausted its 16 steps; every screen is photographed and classified in the log' }
}

function Invoke-EncounterResolution {
    # RUN 4 (FORENSICS-RUN3.md SS2): entering the world fires a MODAL
    # encounter before anything else can happen - a creature portrait,
    # both ante cards face up, and a text box offering "Duel this
    # <creature>. / Pay N gold." While it is up, F-keys, movement keys
    # and Shift+S all land on it and do nothing (run 3's phase-2
    # UNKNOWNs, all against a byte-identical screen). Detection is the
    # classifier's 'encounter' signature (the portrait's maroon
    # backdrop), never a grid diff. Strategy, safest first:
    #   1. PAY the gold (measured (0.452, 0.666) on run 3's Druid;
    #      the run-3 player had 150 gold against a 40-gold demand).
    #      Twice at most - a second identical screen after two pays
    #      is a NEW encounter, and paying a chain blind is not a test.
    #   2. DUEL it (measured (0.473, 0.640)), then drive whatever
    #      comes with the campaign's own tools: Enter-pass on the
    #      duel table if one appears (the campaign duel is a child
    #      flow of shandalar.exe here, not magic.exe), capped hard.
    # Returns 'none' (no encounter up), 'paid', 'dueled' or 'stuck'.
    # Every state is photographed; 'stuck' is a report, not a hang.
    param($T, $Win, [string]$Tag)
    $w = Update-Win $Win
    if (-not $w) { return 'none' }
    [void](Ensure-Foreground $w)
    $cls = Get-WinScreenClass $w
    if ($cls -ne 'encounter') {
        LogOnly "  encounter check ($Tag): screen class is '$cls', not an encounter"
        return 'none'
    }
    [void](Snap-Win "$Tag-encounter" $w)
    [void](Dump-Tree $T "$Tag-encounter")
    Log '  A campaign ENCOUNTER is up (modal - run 3 spent its whole world phase against one). Paying the gold demand.' 'Yellow'
    foreach ($try in 1..2) {
        Check-Point "encounter pay $try"
        [void](Click-Frac $w 0.452 0.666 "Pay the gold (measured on run 3's Druid encounter)")
        Wait-Ms 1400
        $w2 = Update-Win $w
        if (-not $w2) { Log '  The campaign window closed after Pay - the folder diff and exit codes say why.' 'Yellow'; return 'stuck' }
        $w = $w2
        [void](Snap-Win "$Tag-encounter-after-pay-$try" $w)
        [void](Ensure-Foreground $w)
        $cls = Get-WinScreenClass $w
        LogOnly "  after Pay $try`: screen class '$cls'"
        if ($cls -ne 'encounter') { return 'paid' }
    }
    Log '  Pay did not close it in 2 clicks (or a second encounter chained). Trying Duel, then an Enter-pass duel if a table appears.' 'Yellow'
    [void](Click-Frac $w 0.473 0.640 'Duel this creature (measured on run 3''s Druid encounter)')
    Wait-Ms 2000
    $w2 = Update-Win $w
    if (-not $w2) { return 'stuck' }
    $w = $w2
    [void](Snap-Win "$Tag-encounter-after-duel-click" $w)
    [void](Dump-Tree $T "$Tag-encounter-duel")
    [void](Ensure-Foreground $w)
    if ((Get-WinScreenClass $w) -ne 'encounter') {
        # A duel table (or anything else) replaced the encounter: pass
        # turns with Enter, the passive-duel method, capped at 60, and
        # watch for the world (or another encounter) to come back.
        $prevGrid = Get-GridFor $w
        foreach ($i in 1..60) {
            Check-Point 'encounter duel pass'
            if (-not (Update-Win $w)) { break }
            Send-Key 'Enter' '(pass the campaign duel turn)'
            Wait-Ms 800
            $now = Get-GridFor $w
            if ($null -eq $now) { break }
            if ($i % 10 -eq 0) { [void](Snap-Win "$Tag-encounter-duel-e$i" $w) }
            $prevGrid = $now
        }
        $w2 = Update-Win $w
        if ($w2) {
            [void](Snap-Win "$Tag-encounter-duel-end" $w2)
            [void](Ensure-Foreground $w2)
            if ((Get-WinScreenClass $w2) -ne 'encounter') { return 'dueled' }
        }
    }
    return 'stuck'
}

function Invoke-CampaignPhase {
    Banner 'Phase 2 - campaign: new game, FaceMaker, world, save'
    $r = Start-Game -Target 'campaign' -Mode 'windowed' -Tag 'p2-campaign' -ExpectClass 'ShandalarMainClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Campaign' 'Launch (windowed)' 'FAIL' 'no Shandalar window; see launcher output and screenshots'
            return
        }
        $win = $r.Win
        $aspect = Get-AspectVerdict $win.W $win.H
        Add-Result 'Campaign' 'Launch (windowed)' 'PASS' ("{0}x{1} at ({2},{3}), {4}" -f $win.W, $win.H, $win.X, $win.Y, $aspect)
        [void](Dump-Tree $T 'p2-menu')
        $menu = Snap-Win 'p2-menu' $win
        [void](Snap-Screen 'p2-menu-screen')
        if ($aspect -ne '4:3-ish') {
            # Fractions of the window are only fractions of the GAME if the
            # game fills the window at 4:3. Clicking into a letterbox would
            # produce confident nonsense; photograph and stop this phase.
            Add-Result 'Campaign' 'Window aspect' 'FAIL' ("window is {0}, not 4:3 - measured menu fractions cannot be trusted, phase stopped with photographs" -f $aspect)
            return
        }

        # Character creation: the run-2 state walker. It classifies the
        # parent screen, polls for the FaceMaker child after every click,
        # and clicks the measured Save in the child deterministically.
        $walk = Invoke-CreationWalk -T $T -Win $win -MenuGrid $menu.Grid
        Log "  Creation walk: $($walk.Status) - $($walk.Detail)"
        if ($walk.Status -eq 'no-child') {
            Add-Result 'Campaign' 'FaceMaker child spawns' 'FAIL' $walk.Detail
            Add-Result 'Campaign' 'World / save' 'SKIPPED' 'no way past character creation this run; every creation screen is photographed'
            return
        }
        if ($walk.Status -ne 'created') {
            Add-Result 'Campaign' 'FaceMaker child spawns' 'PASS' 'child process and window photographed, tree dumped (see the walk log)'
            Add-Result 'Campaign' 'FaceMaker Save' 'UNKNOWN' $walk.Detail
            Add-Result 'Campaign' 'World / save' 'SKIPPED' 'character creation did not complete; the photographs say exactly where it stopped'
            return
        }
        Add-Result 'Campaign' 'FaceMaker child + Save' 'PASS' $walk.Detail

        # Name entry. RUN 3 PHOTOGRAPHED IT (shot 022): a portrait
        # screen, "Enter Your Name", PRE-FILLED with the remembered
        # profile name ("Mojo Face 3"). Typing TESTER changed nothing
        # visible (0.00% - the field already held a name) and Enter
        # accepted it and moved on. Run 4 therefore presses Enter
        # FIRST; typing survives only as the fallback for an empty
        # field (letters only - top-row digits activate World Magics
        # in the world, and the first letter is never Y or N).
        Check-Point 'name entry'
        $win = Update-Win $win
        if (-not $win) {
            Add-Result 'Campaign' 'After FaceMaker' 'FAIL' 'campaign window gone after the child exited; exit codes and logs in the report'
            return
        }
        [void](Ensure-Foreground $win)
        $flat = Dump-Tree $T 'p2-after-facemaker'
        $shot = Step-Shot $win 'p2-name-or-world' $menu.Grid
        $edit = @($flat | Where-Object { $_.IsChild -and $_.Win.ClassName -eq 'Edit' -and $_.Win.Visible }) | Select-Object -First 1
        if ($edit) {
            Log '  A real Edit control - clicking it before confirming.'
            [void](Click-WinCentre $edit.Win 'name Edit control')
            Wait-Ms 300
        }
        $before = Get-GridFor $win
        Send-Key 'Enter' '(accept the pre-filled name - run 3''s proven flow)'
        Wait-Ms 900
        $shotA = Snap-Win 'p2-after-name-enter' $win
        $dEnter = -1; if ($shotA) { $dEnter = Get-GridDiff $before $shotA.Grid }
        $dType = -1
        if ($dEnter -ge 0 -and $dEnter -lt 1.0) {
            Log '  Enter alone did not advance - empty field this time; typing TESTER, then Enter.'
            Send-Text 'TESTER' 90
            Wait-Ms 600
            $shotT = Snap-Win 'p2-name-typed' $win
            if ($shotT) { $dType = Get-GridDiff $before $shotT.Grid }
            Send-Key 'Enter' '(confirm the typed name)'
            Wait-Ms 900
        }
        $world = Step-Shot $win 'p2-world-first-look' $menu.Grid 1500
        [void](Dump-Tree $T 'p2-world')
        [void](Snap-Screen 'p2-world-screen')
        $dMenu = -1; if ($world) { $dMenu = Get-GridDiff $menu.Grid $world.Grid }
        $alive = ($null -ne (Update-Win $win))
        $verdict = Get-StepVerdict $alive $dMenu
        if ($verdict -eq 'PASS') {
            $script:WorldReached = $true
            Add-Result 'Campaign' 'Name + world entry' 'PASS' ("Enter {0}, typing {1}; somewhere wholesale-not-the-menu ({2}) with the window alive - run 3 says that screen is the first encounter, handled next" -f (Format-Diff $dEnter), (Format-Diff $dType), (Format-Diff $dMenu))
        } elseif ($verdict -eq 'FAIL') {
            Add-Result 'Campaign' 'Name + world entry' 'FAIL' 'the campaign window is GONE after name entry (a diff against a dead window proves nothing - run 3''s phase-3 lesson); exit codes and logs in the report'
            return
        } else {
            Add-Result 'Campaign' 'Name + world entry' 'UNKNOWN' ("Enter {0}, typing {1}; screen vs menu {2} - photographs decide" -f (Format-Diff $dEnter), (Format-Diff $dType), (Format-Diff $dMenu))
        }
        if (-not $world) { return }
        $worldGrid = $world.Grid

        # RUN 4: the encounter comes FIRST (FORENSICS-RUN3.md SS2).
        # Run 3 entered the world straight into a modal Druid encounter
        # and spent its F-key tour, movement and save probes against it;
        # every one read 0.00% because the screen is modal. Resolve it
        # (pay, else duel) before any of those probes are believed.
        Check-Point 'first encounter'
        $script:EncounterBlocked = $false
        $enc = Invoke-EncounterResolution -T $T -Win $win -Tag 'p2'
        if ($enc -eq 'paid') {
            Add-Result 'Campaign' 'First encounter' 'PASS' 'the modal encounter (run 3''s Druid screen) was detected by its portrait signature and closed by paying the gold demand; the world should be behind it now'
            $w2 = Update-Win $win; if ($w2) { $win = $w2 }
            $shotW = Snap-Win 'p2-world-after-encounter' $win
            if ($shotW) { $worldGrid = $shotW.Grid }
            [void](Dump-Tree $T 'p2-world-after-encounter')
        } elseif ($enc -eq 'dueled') {
            Add-Result 'Campaign' 'First encounter' 'PASS' 'paying did not close the encounter, so it was duelled (Enter-pass) until the encounter screen went away'
            $w2 = Update-Win $win; if ($w2) { $win = $w2 }
            $shotW = Snap-Win 'p2-world-after-encounter' $win
            if ($shotW) { $worldGrid = $shotW.Grid }
        } elseif ($enc -eq 'stuck') {
            $script:EncounterBlocked = $true
            Add-Result 'Campaign' 'First encounter' 'UNKNOWN' 'the encounter would not close by paying (x2) or duelling; F-key/movement/save probes are SKIPPED, not failed - run 3 proved they read 0.00% against this modal screen and mean nothing'
        } else {
            Add-Result 'Campaign' 'First encounter' 'SKIPPED' 'no encounter signature on the first world screen this time (it may be random, or the signature missed it - the photograph is the evidence)'
            $shotW = Snap-Win 'p2-world-after-encounter' $win
            if ($shotW) { $worldGrid = $shotW.Grid }
        }

        # F-key tour. F5/F2 first (probably simple dismissals), F1 deck LAST
        # and after the save, deliberately: it is the most complex exit and
        # the save is critical, so the deck screen does not get to
        # eat it. Function-key screens pause the game (manual).
        # RUN 4: if the encounter is still modal, the whole tour is
        # skipped as ONE result - run 3 generated five meaningless
        # UNKNOWNs by touring against it.
        $tourStuck = $false
        if ($script:EncounterBlocked) {
            Add-Result 'Campaign' 'F-key tour' 'SKIPPED' 'the modal encounter never closed; F-keys do nothing under it (run 3)'
            $tourStuck = $true
        }
        foreach ($fk in @(@('F5','status'), @('F2','map'), @('F3','cities'), @('F4','clues'), @('F6','wizard-stats'))) {
            Check-Point "F-key $($fk[0])"
            if ($tourStuck) {
                Add-Result 'Campaign' ("{0} {1}" -f $fk[0], $fk[1]) 'SKIPPED' 'an earlier F-key screen would not close; not poking a paused game for ten minutes'
                continue
            }
            $before = Get-GridFor $win
            Send-Key $fk[0] ("(" + $fk[1] + ' screen)')
            $shot = Step-Shot $win ("p2-" + $fk[0].ToLower() + '-' + $fk[1]) $before 800
            $d = -1; if ($shot) { $d = Get-GridDiff $before $shot.Grid }
            if ($d -ge 0 -and $d -lt 1.0) {
                Add-Result 'Campaign' ("{0} {1}" -f $fk[0], $fk[1]) 'UNKNOWN' ("key changed nothing measurable ({0})" -f (Format-Diff $d))
                continue
            }
            [void](Dump-Tree $T ("p2-" + $fk[0].ToLower() + '-' + $fk[1]))
            $closed = ''
            foreach ($exit in @('Esc', 'Enter', 'done-click')) {
                if ($exit -eq 'done-click') {
                    [void](Click-Frac $win 0.92 0.94 'likely Done corner (estimated)')
                } else { Send-Key $exit ("(leave " + $fk[1] + ')') }
                Wait-Ms 700
                $now = Get-GridFor $win
                if ((Get-GridDiff $shot.Grid $now) -ge 4.0) { $closed = $exit; break }
            }
            $back = Snap-Win ("p2-" + $fk[0].ToLower() + '-closed') $win
            if ($closed) {
                Add-Result 'Campaign' ("{0} {1}" -f $fk[0], $fk[1]) 'PASS' ("opened ({0}), photographed, left via {1}" -f (Format-Diff $d), $closed)
                if ($back) { $worldGrid = $back.Grid }
            } else {
                $tourStuck = $true
                Add-Result 'Campaign' ("{0} {1}" -f $fk[0], $fk[1]) 'UNKNOWN' 'opened and photographed, but Esc/Enter/Done-corner would not close it in 3 attempts'
            }
        }

        # Movement: short, always paired with a stop. The character keeps
        # moving until stopped or blocked, encounters are real, and which
        # input actually moves the world matters for the campaign.
        Check-Point 'movement'
        $movedBy = ''
        if (-not $tourStuck) {
            foreach ($method in @('numpad', 'arrows', 'mouse')) {
                Check-Point "movement $method"
                $before = Get-GridFor $win
                if ($method -eq 'numpad') { Send-Key 'NumPad6' '(east, manual)' }
                elseif ($method -eq 'arrows') { Send-Key 'Right' '(east, walkthroughs)' }
                else { [void](Click-Frac $win 0.66 0.44 'click east of centre (v3.0 mouse movement, estimated)') }
                Wait-Ms 1500
                Send-Key 'NumPad5' '(stop)'
                Wait-Ms 500
                $shot = Snap-Win "p2-move-$method" $win
                $d = -1; if ($shot) { $d = Get-GridDiff $before $shot.Grid }
                LogOnly "  movement via $method`: $(Format-Diff $d)"
                if ($d -gt 25) {
                    # Too big for scrolling: encounter dialog or a village.
                    # RUN 4: do NOT poke keys at it here (run 3: keys do
                    # nothing under the modal encounter, and Esc is far
                    # too dangerous to guess with). Photograph it; the
                    # encounter re-check after movement resolves it by
                    # signature (pay/duel) before the save.
                    Log '  That change is too big for scrolling - encounter or town, probably. Photographing; the re-check after movement handles it.' 'Yellow'
                    [void](Dump-Tree $T 'p2-encounter-or-town')
                    [void](Snap-Win 'p2-encounter-or-town' $win)
                    $movedBy = "$method (and straight into something - see photographs)"
                    break
                }
                if ($d -ge 1.0) { $movedBy = $method; $worldGrid = $shot.Grid; break }
            }
            if ($movedBy -eq 'numpad' -or $movedBy -eq 'arrows') {
                # One more direction, briefly, since the first worked.
                $before = Get-GridFor $win
                if ($movedBy -eq 'numpad') { Send-Key 'NumPad8' '(north)' } else { Send-Key 'Up' '(north)' }
                Wait-Ms 1200
                Send-Key 'NumPad5' '(stop)'
                Wait-Ms 500
                $shot = Snap-Win 'p2-move-north' $win
                if ($shot) { $worldGrid = $shot.Grid }
                LogOnly "  north: $(Format-Diff (Get-GridDiff $before $shot.Grid))"
            }
            if ($movedBy) { Add-Result 'Campaign' 'World movement' 'PASS' "the world scrolled via $movedBy, stop attempted after every move" }
            else { Add-Result 'Campaign' 'World movement' 'UNKNOWN' 'numpad, arrows and a mouse click changed nothing measurable (blocked terrain is possible; NumLock state is in setup.txt)' }
        } else {
            Add-Result 'Campaign' 'World movement' 'SKIPPED' $(if ($script:EncounterBlocked) { 'the modal encounter never closed (run 3: movement keys read 0.00% under it)' } else { 'an F-key screen would not close' })
        }

        # RUN 4: movement (or the F-key tour) can trigger ANOTHER
        # encounter. Re-check before the save: Shift+S against a modal
        # encounter is run 3's wasted probe all over again.
        if (-not $script:EncounterBlocked) {
            Check-Point 'encounter re-check before save'
            $enc2 = Invoke-EncounterResolution -T $T -Win $win -Tag 'p2b'
            if ($enc2 -eq 'paid' -or $enc2 -eq 'dueled') {
                Add-Result 'Campaign' 'Second encounter' 'PASS' ("walking raised another encounter; closed by {0}" -f $enc2)
                $w2 = Update-Win $win; if ($w2) { $win = $w2 }
            } elseif ($enc2 -eq 'stuck') {
                $script:EncounterBlocked = $true
                Add-Result 'Campaign' 'Second encounter' 'UNKNOWN' 'a second encounter would not close; the save probe is SKIPPED rather than wasted on a modal screen'
            }
        }

        # Save. Shift+S, photograph, tree (slots might be child windows),
        # first plausible slot, name it, and verify ON DISK. Two slot
        # candidates at most; a pretty screenshot is not a pass.
        # RUN 4: never against a modal encounter (run 3's Shift+S read
        # 0.00% there and proved nothing).
        Check-Point 'save'
        $saveBefore = Get-FolderSnapshot $script:GameDir
        $saved = $false; $saveDetail = ''
        if ($script:EncounterBlocked) {
            Add-Result 'Campaign' 'Save game' 'SKIPPED' 'the modal encounter never closed; Shift+S under it is a wasted probe (run 3). The creation save (MAGIC*.SVE from character creation) is already on disk and phase 3 tests Resume against it'
            $saveDetail = 'skipped - encounter blocked'
        }
        $slotFracs = @(@(0.50,0.26), @(0.50,0.38), @(0.36,0.26))
        foreach ($try in 0..1) {
            if ($script:EncounterBlocked) { break }
            Check-Point "save try $($try + 1)"
            $before = Get-GridFor $win
            Send-ShiftS
            $shot = Step-Shot $win "p2-save-screen-$($try + 1)" $before 900
            $d = -1; if ($shot) { $d = Get-GridDiff $before $shot.Grid }
            if ($d -ge 0 -and $d -lt 1.0) {
                $saveDetail = "Shift+S changed nothing measurable ($(Format-Diff $d)) - not in the world, or the key did not land"
                break
            }
            $flat = Dump-Tree $T "p2-save-screen-$($try + 1)"
            $slot = $null
            $list = @($flat | Where-Object { $_.IsChild -and $_.Win.ClassName -eq 'LISTBOX' -and $_.Win.Visible }) | Select-Object -First 1
            if ($list) { $slot = $list.Win; LogOnly '  save slots are a real LISTBOX' }
            if (-not $slot) {
                $btns = @(Get-VisibleButtons $flat $win | Sort-Object Y, X)
                if ($btns.Count -gt $try) { $slot = $btns[$try] }
            }
            if ($slot) {
                [void](Click-WinCentre $slot "save slot candidate $($try + 1) (real child window)")
                $script:SaveCandidate = $null
            } else {
                $f = $slotFracs[$try]
                [void](Click-Frac $win $f[0] $f[1] "save slot candidate $($try + 1) (ESTIMATED upper-list fraction)")
                $script:SaveCandidate = $f
            }
            Wait-Ms 700
            [void](Snap-Win "p2-save-slot-clicked-$($try + 1)" $win)
            Send-Text 'DEEPTEST' 90
            Wait-Ms 400
            [void](Snap-Win "p2-save-named-$($try + 1)" $win)
            Send-Key 'Enter' '(confirm save)'
            Wait-Ms 1500
            [void](Snap-Win "p2-save-after-$($try + 1)" $win)
            $diff = Compare-Snapshots $saveBefore (Get-FolderSnapshot $script:GameDir) $script:GameDir
            $saveish = @(Get-SaveishChanges $diff)
            LogOnly "  save try $($try + 1) folder diff: $($diff.Lines -join ' ; ')"
            if ($saveish.Count -gt 0) {
                $saved = $true
                $saveDetail = ("ON DISK: {0}" -f (($diff.Lines | Where-Object { $_ -match 'ADDED|CHANGED' }) -join ' ; '))
                break
            }
            $saveDetail = 'save screen photographed, slot clicked, name typed - but no save file appeared'
            Send-Key 'Esc' '(cancel slot selection before the next candidate)'
            Wait-Ms 700
        }
        if ($saved) { Add-Result 'Campaign' 'Save game' 'PASS' $saveDetail }
        elseif (-not $script:EncounterBlocked) { Add-Result 'Campaign' 'Save game' 'UNKNOWN' ($saveDetail + '; the next run gets the slot layout from the photographs') }
        $script:CampaignSaved = $saved

        # F1 deck screen, now that the save is safe. Exercises deckdll inside
        # the campaign; the most likely place to get stuck, so it goes last.
        Check-Point 'F1 deck screen'
        if (-not $tourStuck) {
            $before = Get-GridFor $win
            Send-Key 'F1' '(campaign deck screen)'
            $shot = Step-Shot $win 'p2-f1-deck-screen' $before 1100
            $d = -1; if ($shot) { $d = Get-GridDiff $before $shot.Grid }
            [void](Dump-Tree $T 'p2-f1-deck-screen')
            $closed = ''
            if ($d -ge 1.0) {
                foreach ($exit in @('Esc', 'Enter', 'done-click')) {
                    if ($exit -eq 'done-click') { [void](Click-Frac $win 0.92 0.94 'likely Done corner (estimated)') }
                    else { Send-Key $exit '(leave deck screen)' }
                    Wait-Ms 800
                    if ((Get-GridDiff $shot.Grid (Get-GridFor $win)) -ge 4.0) { $closed = $exit; break }
                }
            }
            [void](Snap-Win 'p2-f1-after' $win)
            if ($d -ge 1.0 -and $closed) { Add-Result 'Campaign' 'F1 deck screen' 'PASS' "opened, photographed, left via $closed" }
            elseif ($d -ge 1.0) { Add-Result 'Campaign' 'F1 deck screen' 'UNKNOWN' 'opened and photographed; exit not found in 3 attempts (quit below goes through the proven route)' }
            else { Add-Result 'Campaign' 'F1 deck screen' 'UNKNOWN' ("F1 changed nothing measurable ({0})" -f (Format-Diff $d)) }
        }

        # Quit the real way once, for the record: Esc, photograph the prompt,
        # Y. CloseMainWindow in the finally is the proven backstop.
        Check-Point 'quit'
        Send-Key 'Esc' '(quit prompt, manual path)'
        Wait-Ms 900
        [void](Snap-Win 'p2-quit-prompt' $win)
        [void](Dump-Tree $T 'p2-quit-prompt')
        Send-Key 'Y' '(yes, quit - if Y works on painted prompts)'
        $gone = Wait-ProcessesGone $T 5
        if ($gone) { Add-Result 'Campaign' 'Quit via Esc + Y' 'PASS' 'the manual path works and the process exited by itself' }
        else { Add-Result 'Campaign' 'Quit via Esc + Y' 'UNKNOWN' 'still running after Esc+Y; the proven CloseMainWindow ladder takes it from here' }
    } finally {
        Stop-Tracked -T $T -Tag 'p2-campaign' -DialogKeys @('Y', 'Esc')
        $disp = Restore-Display 'after campaign'
        LogOnly "display after campaign: $disp"
        try {
            $diff = Compare-Snapshots $script:SnapshotBefore (Get-FolderSnapshot $script:GameDir) $script:GameDir
            Save-Text 'game-folder-diff-after-campaign.txt' $diff.Lines
            # RUN 4: keep the two save kinds apart. CampaignSaved means
            # the in-world SLOT save (set by the save block above);
            # CampaignSaveOnDisk means any save-ish file changed,
            # creation's MAGIC*.SVE included - that feeds Resume.
            if (@(Get-SaveishChanges $diff).Count -gt 0) { $script:CampaignSaveOnDisk = $true }
        } catch { }
    }
}

# Phase 3 - relaunch: Resume the current game, Load a slot save.
# RUN 4 REWRITE (FORENSICS-RUN3.md SS3+SS4). Run 3's phase 3 is the
# cautionary tale: it clicked greyed Load (no-op), sent Esc to "back
# out", and Esc at the main menu QUIT the game; the Resume click was
# then skipped ("window is gone") and the step still scored PASS by
# diffing the desktop against the menu. Run 4 rules:
#   * NO Esc anywhere in this phase. It is the menu's quit key.
#   * Every verdict goes through Get-StepVerdict with the window's
#     liveness checked first - a dead window FAILs, never PASSes.
#   * RESUME is the primary path when a campaign .SVE sits in the
#     game folder (run 3 shot 039: Resume bright gold, Load still
#     greyed - the .SVE feeds Resume). Resuming lands in the world
#     or straight back into the encounter; the encounter is cleared
#     with the same pay/duel resolution as phase 2.
#   * LOAD runs only when phase 2 made a real slot save (Shift+S) -
#     that is the file Load's slot list reads.
# ---------------------------------------------------------------------------
function Invoke-LoadPhase {
    Banner 'Phase 3 - campaign relaunch: Resume (and Load, if a slot save exists)'
    $sve = @(Get-ChildItem -LiteralPath $script:GameDir -Filter '*.SVE' -File -ErrorAction SilentlyContinue)
    $hasSve = ($sve.Count -gt 0)
    LogOnly ("  campaign .SVE files in the game folder: {0}" -f $(if ($hasSve) { ($sve | ForEach-Object { $_.Name }) -join ', ' } else { 'none' }))
    $r = Start-Game -Target 'campaign' -Mode 'windowed' -Tag 'p3-load' -ExpectClass 'ShandalarMainClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Load' 'Relaunch' 'FAIL' 'no Shandalar window on the second launch'
            return
        }
        $win = $r.Win
        [void](Dump-Tree $T 'p3-menu')
        $menu = Snap-Win 'p3-menu' $win
        Add-Result 'Load' 'Relaunch' 'PASS' 'menu photographed again; Resume/Load state versus the run-start menu is itself evidence (run 3 shot 039: Resume bright, Load greyed, with a .SVE on disk)'

        if (-not $hasSve -and -not $script:CampaignSaveOnDisk) {
            Add-Result 'Load' 'Resume Game' 'SKIPPED' 'no campaign .SVE in the game folder and phase 2 wrote no save - Resume has nothing to resume (AUTOSAVE.E1M is a duel file, FORENSICS-RUN2.md SS3); menu photograph is the evidence'
            return
        }

        # Resume: the measured label (0.486, 0.815). NO Esc before or
        # after - see the header. Verdict by liveness + diff, and the
        # screen CLASS decides what "resumed" means.
        Check-Point 'resume click'
        [void](Click-Frac $win 0.486 0.815 'Resume Game (measured label)')
        $after = Step-Shot $win 'p3-after-resume' $menu.Grid 1600
        [void](Dump-Tree $T 'p3-after-resume')
        $alive = ($null -ne (Update-Win $win))
        $dMenu = -1; if ($after) { $dMenu = Get-GridDiff $menu.Grid $after.Grid }
        $verdict = Get-StepVerdict $alive $dMenu
        if ($verdict -eq 'FAIL') {
            Add-Result 'Load' 'Resume Game' 'FAIL' 'the campaign window is GONE after the Resume click - the game exited instead of resuming (the exact failure run 3 misread as a PASS); exit codes and the launcher output say why'
            return
        }
        if ($verdict -ne 'PASS') {
            Add-Result 'Load' 'Resume Game' 'UNKNOWN' ("Resume click changed little ({0}) with the window alive - still at the menu, most likely; photographs decide" -f (Format-Diff $dMenu))
            return
        }
        $w2 = Update-Win $win; if ($w2) { $win = $w2 }
        [void](Ensure-Foreground $win)
        $cls = Get-WinScreenClass $win
        if ($cls -eq 'encounter') {
            Add-Result 'Load' 'Resume Game' 'PASS' 'Resume left the menu and landed back in the modal encounter (the run-3 game was saved mid-encounter); clearing it the phase-2 way'
            $enc = Invoke-EncounterResolution -T $T -Win $win -Tag 'p3'
            if ($enc -eq 'paid' -or $enc -eq 'dueled') {
                Add-Result 'Load' 'Resume -> world' 'PASS' ("encounter cleared by {0} after Resume - the resumed game is playable in the world" -f $enc)
                $script:ResumeProven = $true
            } else {
                Add-Result 'Load' 'Resume -> world' 'UNKNOWN' ("Resume reached the encounter but it would not close ({0}); photographs in the report" -f $enc)
            }
        } else {
            Add-Result 'Load' 'Resume Game' 'PASS' ("left the menu ({0}), window alive, screen class '{1}' - the screenshot says if it is the world" -f (Format-Diff $dMenu), $cls)
            $script:ResumeProven = $true
        }
    } finally {
        Stop-Tracked -T $T -Tag 'p3-load' -DialogKeys @('Y')
        LogOnly "display after load: $(Restore-Display 'after load')"
    }

    # Load Saved Game gets its own launch, and only when phase 2's
    # Shift+S actually wrote a slot save - run 3 proved the creation
    # .SVE alone leaves Load greyed.
    if (-not $script:CampaignSaved) {
        Add-Result 'Load' 'Load Saved Game' 'SKIPPED' 'phase 2 made no slot save (Shift+S), and run 3 proved the creation .SVE leaves Load greyed - nothing for the slot list to read; Resume above is the proven route back'
        return
    }
    Banner 'Phase 3b - campaign relaunch: Load the slot save'
    $r = Start-Game -Target 'campaign' -Mode 'windowed' -Tag 'p3b-load' -ExpectClass 'ShandalarMainClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Load' 'Load relaunch' 'FAIL' 'no Shandalar window on the third launch'
            return
        }
        $win = $r.Win
        [void](Dump-Tree $T 'p3b-menu')
        $menu = Snap-Win 'p3b-menu' $win
        Check-Point 'load click'
        [void](Click-Frac $win 0.517 0.730 'Load Saved Game (measured label)')
        $shot = Step-Shot $win 'p3b-load-slots' $menu.Grid 900
        $d = -1; if ($shot) { $d = Get-GridDiff $menu.Grid $shot.Grid }
        $alive = ($null -ne (Update-Win $win))
        if (-not $alive) {
            Add-Result 'Load' 'Load Saved Game' 'FAIL' 'the campaign window is GONE after the Load click; exit codes and launcher output in the report'
            return
        }
        if ($d -lt 1.0) {
            Add-Result 'Load' 'Load Saved Game' 'UNKNOWN' ("Load click changed nothing ({0}) with a slot save supposedly on disk - still greyed, or the slot save went somewhere Load does not read; photographs decide" -f (Format-Diff $d))
            return
        }
        $flat = Dump-Tree $T 'p3b-load-slots'
        $slot = $null
        $list = @($flat | Where-Object { $_.IsChild -and $_.Win.ClassName -eq 'LISTBOX' -and $_.Win.Visible }) | Select-Object -First 1
        if ($list) { $slot = $list.Win }
        if (-not $slot) {
            $btns = @(Get-VisibleButtons $flat $win | Sort-Object Y, X)
            if ($btns.Count -gt 0) { $slot = $btns[0] }
        }
        if ($slot) {
            [void](Click-WinCentre $slot 'first load slot (real child window)')
        } elseif ($script:SaveCandidate) {
            [void](Click-Frac $win $script:SaveCandidate[0] $script:SaveCandidate[1] 'the same slot fraction the save used')
        } else {
            [void](Click-Frac $win 0.50 0.26 'first load slot (ESTIMATED upper-list fraction)')
        }
        Wait-Ms 800
        [void](Snap-Win 'p3b-load-slot-clicked' $win)
        Send-Key 'Enter' '(confirm load, if a click only selected)'
        $after = Step-Shot $win 'p3b-after-load' $menu.Grid 1600
        [void](Dump-Tree $T 'p3b-after-load')
        $alive = ($null -ne (Update-Win $win))
        $dMenu = -1; if ($after) { $dMenu = Get-GridDiff $menu.Grid $after.Grid }
        $verdict = Get-StepVerdict $alive $dMenu
        if ($verdict -eq 'PASS') {
            Add-Result 'Load' 'Load Saved Game' 'PASS' ("slot screen, a pick, then somewhere wholesale-not-the-menu ({0}) with the window alive; screenshot says if it is our world" -f (Format-Diff $dMenu))
        } elseif ($verdict -eq 'FAIL') {
            Add-Result 'Load' 'Load Saved Game' 'FAIL' 'the campaign window is GONE after the slot pick - the load crashed or exited the game; exit codes in the report'
        } else {
            Add-Result 'Load' 'Load Saved Game' 'UNKNOWN' ("after the pick: {0} vs menu with the window alive; photographs decide" -f (Format-Diff $dMenu))
        }
    } finally {
        Stop-Tracked -T $T -Tag 'p3b-load' -DialogKeys @('Y')
        LogOnly "display after load-slots: $(Restore-Display 'after load-slots')"
    }
}


# Phase 4 - duel. The shell demonstrably uses real BUTTON children, so the
# odds here are better than FaceMaker's. The passive duel is the manual's
# own keyboard map: Enter = Done, Esc = Cancel, Space = the sole button.
# We do nothing, the AI plays, we eventually lose - a perfectly good engine
# test. Never Duel Opponent (multiplayer), never World/Help/Player.
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# MARATHON runtime. Everything below drives ONE long campaign session.
# It reuses the deep test's proven primitives (Start-Game, creation
# walker, encounter resolution, trees, snapshots, display restore) and
# adds: screen classification for village/save-slot screens, a save that
# only believes the disk, a town tour that buys NOTHING, a duel policy
# that plays turns, a watchdog, and 5-minute state snapshots.
# ---------------------------------------------------------------------------
function Add-Incident {
    param([string]$Kind, [string]$What, [string]$Detail)
    $grade = Get-HiccupGrade $Kind
    $line = ("[{0}] ({1}) {2} - {3}" -f (Get-Date).ToString('HH:mm:ss'), $grade, $What, $Detail)
    [void]$script:Incidents.Add($line)
    Log "  INCIDENT $line" 'Yellow'
}
function Add-Timeline {
    param([string]$What)
    $line = ("[{0}] {1}" -f (Get-Date).ToString('HH:mm:ss'), $What)
    [void]$script:Timeline.Add($line)
    LogOnly "  timeline: $What"
}
function Get-SaveHashMap {
    $map = @{}
    $files = @()
    foreach ($f in @(Get-ChildItem -LiteralPath $script:GameDir -File -ErrorAction SilentlyContinue |
                     Where-Object { $_.Extension -in @('.SVE', '.fce', '.map') -or $_.Name -eq 'saveDescs' })) { $files += $f }
    $sg = Join-Path $script:GameDir 'SaveGame'
    if (Test-Path -LiteralPath $sg) {
        foreach ($f in @(Get-ChildItem -LiteralPath $sg -File -ErrorAction SilentlyContinue)) { $files += $f }
    }
    foreach ($f in $files) {
        $rel = $f.FullName.Substring($script:GameDir.Length).TrimStart('\')
        $map[$rel] = Get-Sha256 $f.FullName
    }
    return $map
}
function Backup-MarathonSaves {
    # Local backup (outside the report): the rollback for duel
    # recovery, death restarts and verified saves. V4 COVERAGE FIX
    # (run 3 gap): v3 copied only the root save files it knew plus
    # SaveGame - the root character sets were covered by luck of
    # the extension list and saveDescs/FaceArt/DECKS/ScreenNames
    # were missing entirely. Now ONE policy (Get-BackupCovered,
    # self-tested) selects: root *.SVE/.fce/.map + saveDescs* +
    # SaveGame/ScreenNames/DECKS/FaceArt, recursively, 16 MB cap
    # per file like the report backup.
    param([string]$Tag)
    $base = Get-LocalBackupDir
    if (-not $base) { LogOnly '  save backup: no local backup dir available'; return $null }
    $dest = Join-Path $base ("marathon-saves-{0}-{1}" -f $Tag, (Get-Date -Format 'HHmmss'))
    try {
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        $n = 0
        $all = @(Get-ChildItem -LiteralPath $script:GameDir -Recurse -File -ErrorAction SilentlyContinue)
        foreach ($f in $all) {
            $rel = $f.FullName.Substring($script:GameDir.Length).TrimStart('\')
            if (-not (Get-BackupCovered $rel)) { continue }
            if ($f.Length -gt 16MB) { LogOnly "  save backup: skipped over-16MB $rel"; continue }
            $to = Join-Path $dest $rel
            $dir = Split-Path -Parent $to
            if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
            Copy-Item -LiteralPath $f.FullName -Destination $to -Force -ErrorAction SilentlyContinue; $n++
        }
        LogOnly "  save backup ($Tag): $n file(s) -> $dest"
        return $dest
    } catch { LogOnly "  save backup failed: $($_.Exception.Message)"; return $null }
}
function Get-MarathonScreen {
    # 'menu'/'colour'/'facemaker'/'encounter' from the proven classifier;
    # then the marathon's own: 'village' (run 5 shot 037 signature),
    # 'saveslot' (run 4 shot 037 signature), else 'world-or-other'.
    param($Win)
    $base = Get-WinScreenClass $Win
    if ($base -ne 'unknown') { return $base }
    $w = Update-Win $Win
    if (-not $w) { return 'gone' }
    try {
        $cap = Get-CaptureBitmap -X $w.X -Y $w.Y -W $w.W -H $w.H
        if (-not $cap) { return 'world-or-other' }
        try {
            $sky    = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.60 0.18
            $title  = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.50 0.10
            $centre = Get-SampleBox $cap.Bitmap $cap.W $cap.H 0.50 0.50
            if (Get-VillageVerdict $sky $title) { return 'village' }
            if (Get-SaveSlotVerdict $centre) { return 'saveslot' }
        } finally { $cap.Bitmap.Dispose() }
    } catch { }
    return 'world-or-other'
}
function Invoke-MarathonSave {
    # THE save. Run 4 proved the flow (Shift+S -> slot (0.50,0.26) ->
    # name -> Enter -> MAGIC5.SVE on disk). Run 5 proved the failure
    # mode: the same keys against Celestine Village's modal town screen
    # do nothing at all. So: classify first, clear modals by the retry
    # plan, re-verify focus before every attempt, and believe ONLY a
    # save-file hash change on disk.
    param($T, $Win, [string]$Tag)
    $beforeMap = Get-SaveHashMap
    foreach ($attempt in 1..3) {
        Check-Point "marathon save attempt $attempt"
        $w = Update-Win $Win
        if (-not $w) { Add-Incident 'crash' 'Save: window gone' "attempt $attempt found no campaign window"; return $false }
        [void](Ensure-Foreground $w)
        $fg = Get-ForegroundPid
        if ($fg -ne 0 -and $fg -ne $w.Pid) {
            LogOnly "  save attempt $attempt`: foreground pid $fg is not the game ($($w.Pid)) - refocusing and retrying"
            Wait-Ms 600
            [void](Ensure-Foreground $w)
        }
        $kind = Get-MarathonScreen $w
        LogOnly "  save attempt $attempt`: screen '$kind'"
        if ($kind -eq 'village') {
            $lb = Get-TownButton 'Leave'
            [void](Click-Frac $w $lb[0] $lb[1] 'Leave the village (measured, run 5 shot 037) - saving happens in the world, not in town')
            Wait-Ms 1200
            continue
        }
        $gate = Get-SaveGateVerdict $kind (Get-DuelTableOpen $T)
        LogOnly "  save attempt $attempt`: save gate '$gate' (screen '$kind')"
        if ($gate -eq 'blocked-duel') { Add-Incident 'minor' 'Save deferred: a duel table is open' 'a save is attempted only on a verified world screen; the caller retries on its normal cadence'; return $false }
        if ($kind -eq 'encounter') {
            $enc = Invoke-EncounterResolution -T $T -Win $w -Tag "$Tag-save"
            if ($enc -eq 'stuck') { Add-Incident 'softlock' 'Save blocked by encounter' 'encounter would not close before a save attempt'; return $false }
            # The resolution is believed only on a VERIFIED world
            # screen (run 2's save incident: 'resolved' was taken on
            # faith while the encounter/duel was still up).
            $kindAfter = Get-MarathonScreen $w
            if (-not (Test-WorldVerified $kindAfter (Get-DuelTableOpen $T))) {
                Add-Incident 'softlock' 'Save blocked by encounter' ("encounter resolution returned '{0}' but the screen after it is '{1}', not a verified world screen - save NOT attempted against a modal" -f $enc, $kindAfter)
                return $false
            }
            continue
        }
        if ($kind -eq 'menu' -or $kind -eq 'facemaker' -or $kind -eq 'colour') {
            Add-Incident 'minor' 'Save attempted off-world' "screen is '$kind'; not a saveable place"
            return $false
        }
        $snapBefore = Get-FolderSnapshot $script:GameDir
        $gridBefore = Get-GridFor $w
        Send-ShiftS
        $shot = Step-Shot $w "$Tag-save-screen-$attempt" $gridBefore 900
        $d = -1; if ($shot) { $d = Get-GridDiff $gridBefore $shot.Grid }
        if ($d -ge 0 -and $d -lt 1.0) {
            LogOnly "  save attempt $attempt`: Shift+S changed nothing ($(Format-Diff $d)) - plan step: refocus-retry"
            [void](Snap-Win "$Tag-save-nothing-$attempt" $w)
            continue
        }
        [void](Dump-Tree $T "$Tag-save-screen-$attempt")
        $flat = Dump-Tree $T "$Tag-save-tree-$attempt"
        $slot = $null
        $list = @($flat | Where-Object { $_.IsChild -and $_.Win.ClassName -eq 'LISTBOX' -and $_.Win.Visible }) | Select-Object -First 1
        if ($list) { $slot = $list.Win }
        if ($slot) { [void](Click-WinCentre $slot 'save slot (real LISTBOX)') }
        else { [void](Click-Frac $w 0.50 0.26 'save slot candidate 1 (proven run 4 fraction)') }
        Wait-Ms 700
        Send-Text 'MARATHON' 90
        Wait-Ms 400
        Send-Key 'Enter' '(confirm save)'
        Wait-Ms 1500
        [void](Snap-Win "$Tag-save-after-$attempt" $w -Png)
        $diff = Compare-Snapshots $snapBefore (Get-FolderSnapshot $script:GameDir) $script:GameDir
        $saveish = @(Get-SaveishChanges $diff)
        if ($saveish.Count -gt 0) {
            $script:SaveCount++
            Add-Timeline ("save #$($script:SaveCount) verified on disk ($($saveish -join ', '))")
            [void](Backup-MarathonSaves "save$($script:SaveCount)")
            # V4 VICTORY CHECK: the F6 wizard-stats screen, opened
            # after every verified save, photographed (PNG) and its
            # tree titles scanned by the conservative victory
            # patterns. A hit sets CampaignComplete and the world
            # loop ends the session as CAMPAIGN COMPLETE; no hit
            # proves nothing either way - the photograph is the
            # evidence a human can re-check.
            try {
                Send-Key 'F6' '(wizard stats - v4 victory check after a verified save)'
                Wait-Ms 900
                [void](Snap-Win "$Tag-wizard-stats" $w -Png)
                $flat6 = Dump-Tree $T "$Tag-wizard-stats"
                $titles6 = @($flat6 | ForEach-Object { $_.Win.Title } | Where-Object { $_ })
                if ((Get-VictoryTextKind $titles6) -eq 'victory') {
                    $script:CampaignComplete = $true
                    Add-Timeline 'VICTORY text detected on the wizard-stats screen - campaign complete'
                    Log '  VICTORY text on the wizard-stats screen - the campaign is complete.' 'Green'
                } else {
                    LogOnly '  wizard-stats check: no victory text (photograph is the evidence)'
                }
                Send-Key 'Esc' '(leave wizard stats - the F5 status flow proves Esc here)'
                Wait-Ms 700
            } catch { LogOnly "  wizard-stats check failed: $($_.Exception.Message)" }
            return $true
        }
        LogOnly "  save attempt $attempt`: slot flow ran but no save file changed - photographed, retrying per plan"
        Send-Key 'Esc' '(cancel slot selection before retry)'
        Wait-Ms 700
    }
    Add-Incident 'minor' 'Save not verified' 'three attempts, no save-file change on disk; photographs in the report'
    return $false
}
function Invoke-MarathonTown {
    # Photograph EVERYTHING, buy NOTHING. No town sub-screen's controls
    # are proven, so each labelled button is opened, photographed with
    # its tree, and backed out of with Esc; a screen that will not back
    # out is an incident, and Leave is the last resort. The one thing
    # never clicked inside a sub-screen is anything that could spend
    # gold or cards on a guess.
    param($T, $Win, [string]$Tag)
    $w = Update-Win $Win
    if (-not $w) { return }
    [void](Snap-Win "$Tag-town" $w -Png)
    [void](Dump-Tree $T "$Tag-town")
    Add-Timeline 'entered a town/village screen (photographed)'
    $script:Places['town'] = $true
    foreach ($btn in @('BuyCards', 'EditDeck', 'Quest')) {
        Check-Point "town $btn"
        $w = Update-Win $Win; if (-not $w) { return }
        $f = Get-TownButton $btn
        $before = Get-GridFor $w
        [void](Click-Frac $w $f[0] $f[1] "town button $btn (measured, run 5 shot 037)")
        Wait-Ms 1300
        $w2 = Update-Win $w; if (-not $w2) { Add-Incident 'crash' "Town $btn closed the game" 'window gone after the click'; return }
        $w = $w2
        [void](Snap-Win "$Tag-town-$($btn.ToLower())" $w -Png)
        [void](Dump-Tree $T "$Tag-town-$($btn.ToLower())")
        Add-Timeline "town sub-screen photographed: $btn"
        if ($btn -eq 'EditDeck') { Invoke-DeckCheck -T $T -Win $w -Tag $Tag }
        $after = Get-GridFor $w
        if ((Get-GridDiff $before $after) -ge 1.0) {
            Send-Key 'Esc' "(back out of $btn - photographed, nothing bought or sold)"
            Wait-Ms 900
            $w2 = Update-Win $w; if ($w2) { $w = $w2 }
            $kind = Get-MarathonScreen $w
            if ($kind -ne 'village') {
                LogOnly "  town $btn`: after Esc the screen is '$kind', not the village - photographing and trying Esc once more"
                [void](Snap-Win "$Tag-town-$($btn.ToLower())-after-esc" $w)
                Send-Key 'Esc' '(second back-out attempt)'
                Wait-Ms 900
                $w2 = Update-Win $w; if ($w2) { $w = $w2 }
                if ((Get-MarathonScreen $w) -ne 'village') {
                    Add-Incident 'minor' "Town $btn back-out unclear" 'screen after two Esc is not the village signature; continuing to Leave from wherever this is, photographed'
                }
            }
        }
    }
    $w = Update-Win $Win; if (-not $w) { return }
    $lb = Get-TownButton 'Leave'
    [void](Click-Frac $w $lb[0] $lb[1] 'Leave the village (measured)')
    Wait-Ms 1300
    Add-Timeline 'left the town'
}
function Invoke-DuelExitAttempt {
    # Last in-duel resort before a kill: a tree-visible exit control
    # by text (Concede/Resign/Flee/...), then a short Esc ladder -
    # each step checked against the tree, never blind. Returns $true
    # iff the duel table is gone afterwards.
    param($T, $Win, [string]$Tag)
    $flat = Dump-Tree $T "$Tag-duel-exit"
    foreach ($txt in @('Concede', 'Resign', 'Flee', 'Yield', 'Quit duel', 'Leave duel')) {
        $b = Find-ChildByText $flat $txt
        if ($b) {
            LogOnly "  duel exit attempt: clicking visible control '$txt'"
            [void](Click-WinCentre $b "duel exit control '$txt' (by text)")
            Wait-Ms 1200
            $flat = Dump-Tree $T "$Tag-duel-exit-after"
            $tbl = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible })
            if ($tbl.Count -eq 0) { return $true }
        }
    }
    foreach ($i in 1..2) {
        Send-Key 'Esc' "(duel exit attempt $i - only reached after remedies and the text search failed)"
        Wait-Ms 1000
        $flat = Dump-Tree $T "$Tag-duel-exit-esc$i"
        $tbl = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible })
        if ($tbl.Count -eq 0) { return $true }
        $dlg = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq '#32770' -and $_.Win.Visible }) | Select-Object -First 1
        if ($dlg) { Send-Key 'Enter' '(answer the dialog Esc produced, never a second blind Esc)'; Wait-Ms 800 }
    }
    return $false
}
function Get-DuelTableOpen {
    # Is a duel table (MAGICGAME_MainClass) visible anywhere in the
    # tracked tree right now? The campaign window's own classifier
    # cannot see it - run 2's encounter loop hid behind exactly that.
    param($T)
    $flat = Dump-Tree $T 'm1-table-check'
    $tbl = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible })
    return ($tbl.Count -gt 0)
}
function Get-WorldSignature {
    # A cheap signature of the current view from its 64x48 grid: two
    # sightings of the same picture share a signature; real movement
    # changes it. Used for encounter-loop detection (the same
    # encounter picture three times with no verified world screen
    # between = a loop, run 2).
    param($Grid)
    if ($null -eq $Grid) { return '' }
    $sum = 0; foreach ($v in $Grid) { $sum += $v }
    return ("g{0}-{1}" -f $Grid.Length, $sum)
}
function Resolve-DuelExit {
    # Map any duel exit through the outcome-integrity gate (run 2's
    # lesson): fast exits and no-hand exits are 'aborted' (a minor
    # incident - photographed, never a win), a verified result text
    # after a dealt hand and >= 45 s of play is 'won'/'lost', and a
    # completed duel with no readable result text is 'ended'.
    param([string]$Tag, $Win, [string]$ResultKind, [int]$MaxHand, [datetime]$Start, [string]$Why)
    $elapsed = ((Get-Date) - $Start).TotalSeconds
    $v = Get-DuelOutcomeVerdict $ResultKind $MaxHand $elapsed $true
    if ($v -eq 'unverified') { $v = 'aborted' }
    Log ("  Duel exit ({0}): {1:F0}s elapsed, max hand {2}, result text '{3}' -> outcome '{4}'." -f $Why, $elapsed, $MaxHand, $ResultKind, $v)
    if ($v -eq 'aborted') { Add-Incident 'minor' 'Duel aborted (fast exit)' ("{0}: exited after {1:F0}s with max hand {2} - no complete duel was played, so no win is claimed" -f $Why, $elapsed, $MaxHand) }
    [void](Snap-Win "$Tag-duel-end" $Win -Png)
    return $v
}
function Invoke-MarathonDuel {
    # A campaign duel, played with the v2 policy (Get-DuelPolicyAction).
    # Run 1's bug is designed out: the hand is found by its "Your hand
    # (N)" title (never first-HandClass-in-tree - that is the
    # OPPONENT's), the layout comes from the hand rect, list rows are
    # clicked on the real Hand Card child rects (strip centre, not
    # card centre), every click is verified by the hand count in the
    # next tree, and phases advance through the MAGIC_TellUserClass
    # prompt - its visible Button child when there is one, else Enter.
    # A selection prompt (discard/target) is answered with a card
    # click, never the phase button. Stall = a beat with NO count,
    # text or picture change; remedies escalate only on those. After
    # 12 remedies: one clean-exit attempt, then 'stuck' and the
    # caller recovers (kill + Resume, once). Returns 'won', 'lost',
    # 'ended', 'aborted', 'exited' or 'stuck'. V3 OUTCOME INTEGRITY:
    # 'won'/'lost' only from a result text that survives the gate
    # (coin-toss titles excluded, dealt hand N>=5 seen, >= 45 s of
    # play); every other exit goes through Resolve-DuelExit.
    param($T, $Win, [string]$Tag, [int]$CapSec = 420)
    $end = (Get-Date).AddSeconds($CapSec)
    $stall = 0; $remedies = 0; $beats = 0
    $prevCount = -2; $prevTexts = $null; $prevGrid = $null
    $duelStart = Get-Date; $maxHand = -1; $lastResultKind = ''
    $tried = @{}; $turnKey = ''; $layoutLogged = $false; $lastBeatSnap = [datetime]::MinValue
    $mulliganLogged = $false; $blockLoggedKey = ''
    $playOrder = @(); $handCards = @()
    $castGating = $false; $castVerdicts = @(); $duelBlacklist = @{}; $cancelsUsed = 0; $lastCastDesc = 'none yet'
    Log '  Marathon duel policy v6 engaged (v3 outcome integrity, the v4 pilot and the v5 senses unchanged; v6 adds CAST DISCIPLINE - only table-verified, payable, target-legal cards are clicked - TARGETING for the spells that need it, the PENDING-CAST CANCEL when a cast does not verify in 2 beats, and panel gating: the dark box is a fixture mid-duel, a blocker only with no live prompt or pre-deal).'
    # V5 STORY PANEL SWEEP (run 4's blocker): poll for the duel
    # table; when it is up, run the detector-gated dismissal
    # BEFORE the policy loop settles. No detector fire, no click.
    foreach ($pi in 1..6) {
        if (@(Get-AliveTracked $T).Count -eq 0) { break }
        $flatP = Dump-Tree $T "$Tag-duel-tree"
        $tblP = @($flatP | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible })
        if ($tblP.Count -eq 0) { Wait-Ms 700; continue }
        # V6 gating: at duel start we are PRE-DEAL, so a present
        # panel is blocking by rule and the dismissal stands -
        # but the verdict is computed and logged, and a panel
        # found beside a live prompt with a dealt hand would be
        # left alone as the fixture it is.
        $tellS = @($flatP | Where-Object { $_.Win.ClassName -eq 'MAGIC_TellUserClass' -and $_.Win.Visible }) | Select-Object -First 1
        $panelS = Test-StoryPanel $Win
        $blockS = Get-PanelBlockingVerdict $panelS ($null -ne $tellS) $false
        if ($panelS -and $blockS -ne 'blocking') { LogOnly '  story panel signature present at duel start but NOT blocking (fixture beside a live prompt) - leaving it alone (v6 gating)' }
        elseif ($panelS) {
            $pd = Invoke-StoryPanelDismiss -T $T -Win $Win -Tag $Tag -Context 'duel start'
            if ($pd -eq 'dismissed') { $script:PanelDismissals++; Log '  Story panel dismissed at duel start - the table is free (run 4 stalled behind it for the whole duel).' 'Green' }
        }
        break
    }
    # One generic overlay sweep at duel start (labelled controls
    # the scripted flows do not know, photographed + OCR-logged;
    # a quiet sweep registers nothing).
    $ghStart = Invoke-GenericOverlayHandler -T $T -Win $Win -Tag $Tag -Context 'duel start' -RegisterUnknown $false
    if ($ghStart -ne 'none') { LogOnly "  generic handler acted at duel start: '$ghStart'" }
    while ((Get-Date) -lt $end) {
        Check-Point 'marathon duel'
        $beats++
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -eq 0) { return (Resolve-DuelExit -Tag $Tag -Win $Win -ResultKind $lastResultKind -MaxHand $maxHand -Start $duelStart -Why 'the game window closed') }
        $flat = Dump-Tree $T "$Tag-duel-tree"
        $table = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible }) | Select-Object -First 1
        $handE = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
        $hand = $null; $count = -1; $layout = 'unknown'; $kids = @()
        if ($handE) {
            $hand = $handE.Win
            $count = Get-HandCountFromTitle $hand.Title
            if ($count -gt $maxHand) { $maxHand = $count }
            $layout = Get-DuelLayout $hand.W $hand.H
            $kids = @($flat | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$hand.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win } | Sort-Object Y)
            if (-not $layoutLogged) {
                $layoutLogged = $true
                LogOnly ("  duel layout '{0}': player hand '{1}' {2}x{3} at ({4},{5}), {6} card children" -f $layout, $hand.Title, $hand.W, $hand.H, $hand.X, $hand.Y, $kids.Count)
            }
        }
        # The prompt: MAGIC_TellUserClass, title = the game's own words.
        $tellE = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGIC_TellUserClass' -and $_.Win.Visible }) | Select-Object -First 1
        $promptText = ''; $promptBtn = $null
        if ($tellE) {
            $promptText = $tellE.Win.Title
            $promptBtn = @($flat | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$tellE.Win.Hwnd -and $_.Win.ClassName -eq 'Button' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) | Select-Object -First 1
        }
        $promptKind = Get-DuelPromptKind $promptText
        if (-not $mulliganLogged -and $maxHand -ge 5) {
            $mulliganLogged = $true
            LogOnly "  opening hand: $maxHand cards. Mulligan policy: ACCEPT - hand identities are not exposed (titles carry counts only), so the 0-land / 7-land mulligan rule cannot be grounded; the proven default stands."
        }
        # Result texts: scanned every beat, believed only through the
        # integrity gate. RUN 2'S BUG DIED HERE: the old scan matched
        # 'you won' in the coin-toss dialog's own static ("You won the
        # coin toss.") and returned 'won' on the duel's first beats,
        # 1,453 times. Get-DuelResultTextKind excludes coin-toss
        # titles; Get-DuelOutcomeVerdict additionally demands a dealt
        # hand (max N>=5) and >= 45 s of play before 'won'/'lost' may
        # be returned. An early text is remembered, not acted on.
        $allTitleList = @($flat | ForEach-Object { $_.Win.Title } | Where-Object { $_ })
        $rk = Get-DuelResultTextKind $allTitleList ''
        if ($rk) {
            $lastResultKind = $rk
            $elapsed0 = ((Get-Date) - $duelStart).TotalSeconds
            $v0 = Get-DuelOutcomeVerdict $rk $maxHand $elapsed0 $false
            if ($v0 -eq 'won' -or $v0 -eq 'lost') { [void](Snap-Win "$Tag-duel-end" $Win -Png); return $v0 }
            LogOnly "  duel result text '$rk' seen but NOT verified (max hand $maxHand, $([int]$elapsed0)s) - playing on; a toss dialog is never an outcome"
        }
        # Turn bookkeeping: a new count or prompt = a new turn context;
        # a count INCREASE is a draw step - either way rows reset.
        $keyNow = "$count|$promptText"
        if ($keyNow -ne $turnKey) {
            if ($prevCount -ge 0 -and $count -gt $prevCount) { LogOnly "  duel: hand grew $prevCount -> $count (draw step) - row iteration reset" }
            $turnKey = $keyNow; $tried = @{}
            # V5: read the hand by OCR whenever the turn context
            # changes; the play order (lands by name, then cost
            # desc) steers which rows get clicked. OCR failure or
            # absence leaves $playOrder empty = v4 row order.
            $playOrder = @(); $handCards = @()
            if ($script:OcrEngine -and $hand -and $count -gt 0) {
                try {
                    $parsed = Read-HandOcr $Win $hand "$Tag-hand"
                    if ($parsed -and $parsed.Cards.Count -gt 0) {
                        $handCards = @($parsed.Cards)
                        $playOrder = @(Get-HandPlayOrder $handCards)
                        LogOnly ("  pilot play order (OCR hand): {0}" -f (($playOrder | ForEach-Object { $handCards[$_].Name }) -join ' -> '))
                    }
                } catch { LogOnly "  hand OCR failed: $($_.Exception.Message) - v4 row order" }
            }
            # V6 CAST GATING: only when the hand read is COMPLETE
            # (every row named, no unknown tokens - row indices
            # must line up with the real rows) the play order is
            # rebuilt from cast verdicts: territory child count
            # bounds the mana, territory OCR names the lands, and
            # only 'castable' cards may be clicked. An incomplete
            # read leaves v5 order in charge and says so.
            $castGating = $false; $castVerdicts = @()
            if ($script:OcrEngine -and $handCards.Count -gt 0 -and $handCards.Count -eq $count) {
                $parsedNow = $null
                try { $parsedNow = Read-HandOcr $Win $hand "$Tag-hand" } catch { $parsedNow = $null }
                if ($parsedNow -and $parsedNow.Unknown.Count -eq 0 -and $parsedNow.Cards.Count -eq $count) {
                    $handCards = @($parsedNow.Cards)
                    $myTerrE = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_TerritoryClass' -and $_.Win.Title -eq 'Player Territory' }) | Select-Object -First 1
                    $opTerrE = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_TerritoryClass' -and $_.Win.Title -eq 'Oppon Territory' }) | Select-Object -First 1
                    $myKidsT = @(); $opKidsT = @()
                    if ($myTerrE) { $myKidsT = @($flat | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$myTerrE.Win.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) }
                    if ($opTerrE) { $opKidsT = @($flat | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$opTerrE.Win.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) }
                    $landCards = @()
                    if ($myTerrE) { $terrRead = Read-TerritoryLands $Win $myTerrE.Win "$Tag-territory"; if ($terrRead) { $landCards = @($terrRead.Lands) } }
                    $verdicts = @()
                    foreach ($c in $handCards) {
                        $ta = Get-TargetAvailable $c $myKidsT.Count $opKidsT.Count
                        $v = Get-CastVerdict $c $landCards $myKidsT.Count $ta
                        if ($duelBlacklist.ContainsKey($c.Name)) { $v = @{ Verdict = 'not-castable'; Reason = 'blacklisted this duel (an earlier cast of it failed to verify and was cancelled)'; Needed = $v.Needed; Available = $v.Available } }
                        $verdicts += $v
                    }
                    $castVerdicts = $verdicts
                    $gated = Get-CastablePlayOrder $handCards $castVerdicts
                    $playOrder = @($gated.Order)
                    $castGating = $true
                    Log ("  cast gating (v6): {0} permanent(s) in play, {1} land(s) identified [{2}]; clickable: {3}; gated OUT: {4}" -f $myKidsT.Count, $landCards.Count, (($landCards | ForEach-Object { $_.Name }) -join ', '), (($playOrder | ForEach-Object { $handCards[$_].Name }) -join ' -> '), (@($gated.Skipped) -join '; '))
                } else { LogOnly '  cast gating NOT engaged: the hand read was incomplete (unknown tokens or a short parse) - v5 play order stands this context' }
            }
        }
        $rowsRemain = $false
        if ($count -gt 0) { foreach ($i in 0..($count - 1)) { if (-not $tried.ContainsKey($i)) { $rowsRemain = $true; break } } }
        # Dialogs first (proven classifiers, by button text).
        $kind = ''
        $dlg = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq '#32770' -and $_.Win.Visible }) | Select-Object -First 1
        if ($dlg) {
            $titles = @($flat | Where-Object { $_.IsChild -and $_.Win.Pid -eq $dlg.Win.Pid } | ForEach-Object { $_.Win.Title })
            $btns = @(Get-VisibleButtons $flat $dlg.Win | ForEach-Object { $_.Title })
            $kind = Get-DuelDialogKind $titles $btns
            LogOnly "  duel dialog kind '$kind' (titles: $($titles -join ' | '))"
        }
        $action = Get-DuelPolicyAction $kind ($null -ne $hand) ($stall -ge 4) $stall ($null -eq $table -and $null -eq $dlg -and $beats -gt 6) $promptKind ($null -ne $promptBtn) $rowsRemain
        # V4 PILOT OVERRIDES (dialogs still outrank everything: the
        # overrides apply only when no dialog is up). An attack
        # prompt is answered by declaring attackers from the
        # territory counts; a block prompt is declined (advance
        # without selecting - a chump block needs the unreadable
        # life total, and v3's hand click at a 'select' prompt was
        # simply wrong there).
        if (-not $kind) {
            if (Get-AttackPromptVerdict $promptText) { $action = 'declare-attackers' }
            elseif ((Get-BlockPromptVerdict $promptText) -and $action -eq 'select-card') {
                $action = 'prompt-ok'
                if ($blockLoggedKey -ne $promptText) { $blockLoggedKey = $promptText; LogOnly "  block prompt '$promptText': declining to block (life total is canvas-drawn and unreadable, so 'chump prevents lethal' cannot be judged; the game allows no-block by advancing)" }
            }
        }
        # V6 CAST-GATE OVERRIDE: with gating on, a 'play-turn'
        # whose gated rows are all tried becomes a prompt
        # advance. The v5 fallback (click the next row anyway)
        # is exactly how run 5 hung a duel on Phantasmal Terrain.
        if ($castGating -and $action -eq 'play-turn') {
            $anyCastable = $false
            foreach ($i in $playOrder) { if (-not $tried.ContainsKey($i)) { $anyCastable = $true; break } }
            if (-not $anyCastable) { $action = 'prompt-ok'; LogOnly '  cast gating: nothing castable remains this phase - advancing instead of clicking a gated-out card' }
        }
        switch ($action) {
            'done' {
                return (Resolve-DuelExit -Tag $Tag -Win $Win -ResultKind $lastResultKind -MaxHand $maxHand -Start $duelStart -Why 'the duel table closed')
            }
            'start-duel' {
                $b = Find-ChildByText $flat 'Start the duel'
                if ($b) { [void](Click-WinCentre $b 'Start the duel (by button text)') }
                Wait-Ms 1200
            }
            'play-first' {
                $b = Find-ChildByText $flat 'Play first'
                if ($b) { [void](Click-WinCentre $b 'Play first (by button text)') }
                Wait-Ms 1200
            }
            'dismiss' {
                Send-Key 'Enter' '(dismiss toss-result)'
                Wait-Ms 900
            }
            'wait' { Wait-Ms 1500 }
            'prompt-ok' {
                if ($promptBtn) { [void](Click-WinCentre $promptBtn 'prompt OK / Done (TellUser button child, by tree rect)') }
                else { Send-Key 'Enter' '(prompt advance - no visible prompt button)' }
                Wait-Ms 800
            }
            'remedy' {
                # V5 REMEDY #1, before the v4 ladder (unchanged
                # below): a detected story panel is dismissed
                # first; otherwise, on the first stall of the
                # duel, the generic overlay handler reads the
                # screen and acts on what it says. A dismissal is
                # progress: stall resets, NO ladder remedy is
                # consumed. The stall is logged READABLY either
                # way - prompt text plus, via the handler, OCR.
                Add-Timeline ("duel stall at beat {0}: prompt '{1}', stall {2}, hand {3}, last cast attempt: {4} - remedy plan: panel (gated), generic handler, cancel-pending, ladder" -f $beats, $promptText, $stall, $count, $lastCastDesc)
                $skipLadder = $false
                $panelNow = Test-StoryPanel $Win
                $plan = Get-StallRemedyPlan $panelNow ($null -ne $tellE) ($maxHand -ge 5) $script:PanelDismissals $cancelsUsed $remedies
                LogOnly ("  stall remedy plan: '{0}' (panel present {1}, prompt visible {2}, dealt {3}, panel dismissals {4}, cancels used {5})" -f $plan, $panelNow, ($null -ne $tellE), ($maxHand -ge 5), $script:PanelDismissals, $cancelsUsed)
                if ($plan -eq 'dismiss-panel') {
                    $script:PanelDismissals++
                    $pd = Invoke-StoryPanelDismiss -T $T -Win $Win -Tag $Tag -Context 'duel stall remedy 1'
                    if ($pd -eq 'dismissed') { $skipLadder = $true; $stall = 0; Log '  Stall remedy 1: story panel dismissed - stall counter reset, ladder untouched.' 'Green' }
                } elseif ($plan -eq 'generic-handler') {
                    $gh = Invoke-GenericOverlayHandler -T $T -Win $Win -Tag $Tag -Context 'duel stall' -PromptVisible ($null -ne $tellE)
                    if ($gh -ne 'none') { $skipLadder = $true; $stall = 0; LogOnly "  generic handler resolved the stall ('$gh') - ladder untouched" }
                } elseif ($plan -eq 'cancel-pending') {
                    $cancelsUsed++
                    $cr = Invoke-CancelPendingCast -T $T -Win $Win -Tag $Tag -Hand $hand -CardName '(stall: the pending selection, if any)' -PromptBefore $promptText
                    if ($cr -ne 'failed') { $skipLadder = $true; $stall = 0; Log ("  Stall remedy: pending cast/selection CANCELLED ({0}) - stall counter reset, ladder untouched." -f $cr) 'Green' }
                }
                if (-not $skipLadder) {
                $remedies++
                if ($remedies -gt 12) {
                    [void](Snap-Win "$Tag-duel-stuck" $Win -Png)
                    Add-Incident 'softlock' 'Duel stalled' "12 remedies at beat $beats with no count/text/picture progress; trying a clean exit before calling it stuck"
                    if (Invoke-DuelExitAttempt -T $T -Win $Win -Tag $Tag) {
                        Add-Timeline 'duel stall: exited the duel cleanly after remedies (no kill needed)'
                        return 'exited'
                    }
                    return 'stuck'
                }
                $r = @('Enter', 'Space', 'prompt', 'hand', 'table')[$remedies % 5]
                LogOnly "  duel remedy $remedies`: $r (stall $stall)"
                if ($r -eq 'prompt') {
                    if ($promptBtn) { [void](Click-WinCentre $promptBtn 'duel stall remedy: prompt OK button') }
                    else { Send-Key 'Enter' '(duel stall remedy: prompt, no button visible)' }
                } elseif ($r -eq 'hand' -and $kids.Count -gt 0) {
                    $k0 = $kids[0]
                    $stepY = Get-HandRowClickY $kids[0].Y $kids[$kids.Count - 1].Y $kids.Count 0 $k0.H
                    Invoke-ClickAt -X ($k0.X + [int]($k0.W / 2)) -Y $stepY -Why 'duel stall remedy: first hand row (child rect)'
                } elseif ($r -eq 'table' -and $table) {
                    [void](Click-Frac $table.Win 0.5 0.45 'duel stall remedy: table centre (confirm/OK)')
                } else { Send-Key $r '(duel stall remedy)' }
                $stall = 0
                Wait-Ms 800
                }
            }
            'declare-attackers' {
                # Count VISIBLE territory cards on both sides from
                # the tree (identities are never exposed), decide by
                # Get-AttackDecision, log the basis, click each of
                # my visible territory cards once to declare it,
                # then confirm via the prompt button / Enter.
                $myTerr = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_TerritoryClass' -and $_.Win.Title -eq 'Player Territory' }) | Select-Object -First 1
                $opTerr = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_TerritoryClass' -and $_.Win.Title -eq 'Oppon Territory' }) | Select-Object -First 1
                $myKids = @(); $opKids = @()
                if ($myTerr) { $myKids = @($flat | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$myTerr.Win.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) }
                if ($opTerr) { $opKids = @($flat | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$opTerr.Win.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) }
                $decision = Get-AttackDecision $myKids.Count $opKids.Count
                Log ("  attack prompt '{0}': my visible territory cards {1}, opponent's {2} -> {3} (counts from the tree; identities and tapped state are not exposed - lands and sick creatures are ignored by the game itself)" -f $promptText, $myKids.Count, $opKids.Count, $decision)
                if ($decision -eq 'attack-all') {
                    foreach ($k in $myKids) {
                        Invoke-ClickAt -X ($k.X + [int]($k.W / 2)) -Y ($k.Y + [int]($k.H / 2)) -Why 'declare attacker (territory card, by tree rect)'
                        Wait-Ms 350
                    }
                }
                if ($promptBtn) { [void](Click-WinCentre $promptBtn 'confirm attackers (TellUser button)') }
                else { Send-Key 'Enter' '(confirm attackers - no visible prompt button)' }
                Wait-Ms 800
            }
            { $_ -in @('play-turn', 'select-card') } {
                # Next untried row, top to bottom. List layout: the real
                # child rects (strip centre). Row layout / no children:
                # fractions across the hand rect, as before.
                $idx = -1
                if ($count -gt 0) {
                    foreach ($i in $playOrder) { if ($i -lt $count -and -not $tried.ContainsKey($i)) { $idx = $i; break } }
                    if ($idx -lt 0) { foreach ($i in 0..($count - 1)) { if (-not $tried.ContainsKey($i)) { $idx = $i; break } } }
                }
                if ($idx -lt 0) { $idx = 0 }
                $tried[$idx] = $true
                if ($handCards.Count -gt $idx) { LogOnly ("  pilot plays row {0}: '{1}' (OCR hand; cost {2}, {3}) - {4}" -f ($idx + 1), $handCards[$idx].Name, $handCards[$idx].Cost, $handCards[$idx].Type, $action) }
                $beforeCount = $count
                if ($layout -eq 'list' -and $kids.Count -gt 0) {
                    $ki = [Math]::Min($idx, $kids.Count - 1)
                    $k = $kids[$ki]
                    $cx = $k.X + [int]($k.W / 2)
                    $cy = Get-HandRowClickY $kids[0].Y $kids[$kids.Count - 1].Y $kids.Count $ki $k.H
                    if ($cy -gt ($hand.Y + $hand.H - 4)) { $cy = $hand.Y + $hand.H - 4 }
                    if ($cy -lt ($hand.Y + 4)) { $cy = $hand.Y + 4 }
                    Invoke-ClickAt -X $cx -Y $cy -Why ("duel policy: hand row {0} of {1} (child rect, strip centre) - {2}" -f ($idx + 1), $count, $action)
                } elseif ($layout -eq 'list') {
                    $firstY = $hand.Y + [int][Math]::Round(0.14 * $hand.H)
                    $step = [Math]::Max(8.0, 0.054 * $hand.H)
                    $lastY = $firstY + [int][Math]::Round($step * [Math]::Max(0, $count - 1))
                    $cy = Get-HandRowClickY $firstY $lastY ([Math]::Max(1, $count)) $idx 0
                    Invoke-ClickAt -X ($hand.X + [int]($hand.W / 2)) -Y $cy -Why ("duel policy: hand row {0} of {1} (list fallback math, no child rects) - {2}" -f ($idx + 1), $count, $action)
                } else {
                    $fracs = @(0.12, 0.26, 0.40, 0.54, 0.68, 0.82)
                    $fx = $fracs[$idx % $fracs.Count]
                    $p = Get-FracPoint -X $hand.X -Y $hand.Y -W $hand.W -H $hand.H -Fx $fx -Fy 0.5
                    Invoke-ClickAt -X $p.X -Y $p.Y -Why ("duel policy: hand card at fraction $fx (row layout) - {0}" -f $action)
                }
                Wait-Ms 700
                # V6 VERIFY / TARGET / CANCEL (run 5's death): a
                # click on a KNOWN card must resolve - hand count
                # or prompt change - within 2 beats. A targeted
                # spell gets its chosen target clicked in between.
                # Still pending after that: the cast is CANCELLED
                # on the spot and the card blacklisted for this
                # duel - never left hanging while remedies fire
                # around it. The v5 table-centre confirm survives
                # ONLY for unknown cards (no OCR read), where no
                # cast was knowingly started. A land that does not
                # verify is just a refused land drop (one was
                # already played this turn): logged, no cancel,
                # no blacklist.
                $countChanged = $false
                if ($action -eq 'play-turn') {
                    $castCard = $null; if ($handCards.Count -gt $idx) { $castCard = $handCards[$idx] }
                    $flat2 = Dump-Tree $T "$Tag-duel-tree"
                    $hand2 = @($flat2 | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
                    $count2 = -1; if ($hand2) { $count2 = Get-HandCountFromTitle $hand2.Win.Title }
                    $tell2 = @($flat2 | Where-Object { $_.Win.ClassName -eq 'MAGIC_TellUserClass' -and $_.Win.Visible }) | Select-Object -First 1
                    $prompt2 = ''; if ($tell2) { $prompt2 = $tell2.Win.Title }
                    $countChanged = ($count2 -ge 0 -and $count2 -ne $beforeCount)
                    $resolved = ($countChanged -or ($prompt2 -ne $promptText))
                    if ($castCard) {
                        $script:CastStats.attempted++
                        $cv = $null; if ($castVerdicts.Count -gt $idx) { $cv = $castVerdicts[$idx] }
                        $costNote = "cost $($castCard.Cost)"; if ($cv) { $costNote = ("needed {0} mana, available {1} identified land(s) [{2}]" -f $cv.Needed, $cv.Available, $cv.Reason) }
                        $castOutcome = ''
                        if (-not $resolved -and $castCard.Target -ne 'none') {
                            $tc = Invoke-TargetClick -T $T -Win $Win -Tag $Tag -Card $castCard
                            if ($tc -eq 'clicked') {
                                Wait-Ms 600
                                $flat3 = Dump-Tree $T "$Tag-duel-tree"
                                $hand3 = @($flat3 | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
                                $count3 = -1; if ($hand3) { $count3 = Get-HandCountFromTitle $hand3.Win.Title }
                                $tell3 = @($flat3 | Where-Object { $_.Win.ClassName -eq 'MAGIC_TellUserClass' -and $_.Win.Visible }) | Select-Object -First 1
                                $prompt3 = ''; if ($tell3) { $prompt3 = $tell3.Win.Title }
                                if (($count3 -ge 0 -and $count3 -ne $beforeCount) -or ($prompt3 -ne $promptText)) { $resolved = $true; $countChanged = ($count3 -ge 0 -and $count3 -ne $beforeCount); $castOutcome = 'targeted' }
                            }
                        }
                        if (-not $resolved) {
                            Wait-Ms 600
                            $flat4 = Dump-Tree $T "$Tag-duel-tree"
                            $hand4 = @($flat4 | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
                            $count4 = -1; if ($hand4) { $count4 = Get-HandCountFromTitle $hand4.Win.Title }
                            $tell4 = @($flat4 | Where-Object { $_.Win.ClassName -eq 'MAGIC_TellUserClass' -and $_.Win.Visible }) | Select-Object -First 1
                            $prompt4 = ''; if ($tell4) { $prompt4 = $tell4.Win.Title }
                            if (($count4 -ge 0 -and $count4 -ne $beforeCount) -or ($prompt4 -ne $promptText)) { $resolved = $true; $countChanged = ($count4 -ge 0 -and $count4 -ne $beforeCount); if (-not $castOutcome) { $castOutcome = 'resolved' } }
                        }
                        if ($resolved) {
                            if (-not $castOutcome) { $castOutcome = 'resolved' }
                            if ($castOutcome -eq 'targeted') { $script:CastStats.targeted++ } else { $script:CastStats.resolved++ }
                            [void]$script:CastLog.Add(("cast: {0} ({1}) -> {2}" -f $castCard.Name, $costNote, $castOutcome))
                            $lastCastDesc = "$($castCard.Name) -> $castOutcome"
                            LogOnly ("  cast attempt: '{0}' ({1}) -> {2}" -f $castCard.Name, $costNote, $castOutcome)
                        } elseif ($castCard.Type -eq 'Land') {
                            $script:CastStats.landRefused++
                            [void]$script:CastLog.Add(("cast: {0} (land drop) -> NOT PLAYED (refused - a land was already played this turn, most likely)" -f $castCard.Name))
                            $lastCastDesc = "$($castCard.Name) -> land refused"
                            LogOnly ("  land play of '{0}' did not verify - a refused land drop, not a pending cast; moving on" -f $castCard.Name)
                        } else {
                            $cc = Invoke-CancelPendingCast -T $T -Win $Win -Tag $Tag -Hand $hand -CardName $castCard.Name -PromptBefore $promptText
                            $duelBlacklist[$castCard.Name] = $true
                            $script:CastStats.cancelled++
                            [void]$script:CastLog.Add(("cast: {0} ({1}) -> CANCELLED (pending cast; cancel: {2}); blacklisted for this duel" -f $castCard.Name, $costNote, $cc))
                            $lastCastDesc = "$($castCard.Name) -> cancelled (pending cast; blacklisted)"
                            Log ("  Cast of '{0}' never verified - the pending cast is CANCELLED ({1}) and the card is blacklisted for this duel. Run 5 died leaving exactly this hanging." -f $castCard.Name, $cc) 'Yellow'
                        }
                    } else {
                        if (-not $countChanged -and $table) {
                            [void](Click-Frac $table.Win 0.5 0.45 'table centre (confirm target / OK after a hand click that changed no count)')
                            Wait-Ms 500
                        }
                    }
                }
                # V4: the phase-ending Enter is GATED by
                # Get-PostClickAdvance. V3 sent it after every click
                # and so played at most one card per main phase.
                $advance = Get-PostClickAdvance $action $promptKind $countChanged
                if ($advance -eq 'enter') { Send-Key 'Enter' '(pass / Done)' }
                elseif ($advance -eq 'none') { LogOnly "  post-click advance 'none' (action $action, prompt '$promptKind', count changed $countChanged) - staying in the phase" }
                Wait-Ms 800
            }
            default {
                Send-Key 'Enter' '(pass)'
                Wait-Ms 800
            }
        }
        # Progress bookkeeping: count, tree texts, or picture. Only a
        # truly unchanged beat feeds the stall counter.
        $textsNow = "$promptText|$($hand.Title)|$count"
        $now = Get-GridFor $Win
        $d = -1
        if ($null -ne $now -and $null -ne $prevGrid) { $d = Get-GridDiff $prevGrid $now }
        if ($beats -gt 1) {
            if (Test-DuelProgress $prevCount $count $prevTexts $textsNow $d) { $stall = 0 } else { $stall++ }
        }
        $prevCount = $count; $prevTexts = $textsNow
        if ($null -ne $now) { $prevGrid = $now }
        if ($beats % 20 -eq 0 -and ((Get-Date) - $lastBeatSnap).TotalSeconds -ge 60) {
            $lastBeatSnap = Get-Date
            [void](Snap-Win "$Tag-duel-beat$beats" $Win)
            Log ("  Duel: beat {0}, hand {1}, prompt '{2}', stall {3}, remedies {4}." -f $beats, $count, $promptText, $stall, $remedies)
        }
        # Back in the world (or a menu) with no table and no dialog: over.
        if (-not $table -and -not $dlg -and $beats -gt 6) {
            $kind2 = Get-MarathonScreen $Win
            if ($kind2 -eq 'world-or-other' -or $kind2 -eq 'village' -or $kind2 -eq 'menu') {
                return (Resolve-DuelExit -Tag $Tag -Win $Win -ResultKind $lastResultKind -MaxHand $maxHand -Start $duelStart -Why "back on the '$kind2' screen")
            }
        }
    }
    Add-Incident 'minor' 'Duel hit its time cap' "cap ${CapSec}s at beat $beats; trying a clean exit"
    [void](Snap-Win "$Tag-duel-cap" $Win -Png)
    if (Invoke-DuelExitAttempt -T $T -Win $Win -Tag $Tag) { return 'exited' }
    return 'stuck'
}
function Invoke-DeckCheck {
    # The deck checkpoint inside a town EditDeck visit. READ-ONLY
    # by the standing rule (never guess-click in the editor): the
    # editor tree exposes exactly one number - the Stats button's
    # 'Stats (N cards)' title - and NO card names anywhere (every
    # MAGICDECK_CardClass title is empty in every tree on record;
    # the live campaign deck is inside the .SVE, not a .dck). So:
    # read the total, verify it against the 40-card target, photo-
    # graph (the town flow already did), log the verdict - and SKIP
    # editing with the reason on the record. The deck brain
    # (ConvertFrom-DckText / Get-DeckPlan / Get-DeckDiff, host-
    # tested) is ready to drive the moment a readback exists.
    param($T, $Win, [string]$Tag)
    $script:DeckChecks++
    $flat = Dump-Tree $T "$Tag-deckcheck"
    $statsE = @($flat | Where-Object { $_.Win.Title -match 'Stats \(' }) | Select-Object -First 1
    $total = -1; if ($statsE) { $total = Get-DeckTotalFromTitle $statsE.Win.Title }
    $verdict = Get-DeckSizeVerdict $total
    Log ("  Deck check: editor reports {0} cards (verdict '{1}' vs the 40-card target). Card identities are NOT readable here (canvas-drawn; no names in any window title) and the campaign deck is not a .dck on disk - editing SKIPPED by the no-guess-click rule; the computed plan discipline (one main colour, 17 lands, 14-17 creatures, removal first) is logged at every checkpoint for the record." -f $total, $verdict)
    Add-Timeline ("deck check (town editor): {0} cards, verdict {1}; editing skipped - identities not exposed (see playthrough-README)" -f $total, $verdict)
}
function Invoke-DeckNote {
    # A deck checkpoint where no editor is open (creation, after a
    # duel whose ante changed the pool): the same honest status,
    # logged, nothing clicked.
    param([string]$Context)
    $script:DeckChecks++
    Add-Timeline ("deck checkpoint ({0}): pool/deck identities are not readable outside the editor either (ante and pool are canvas-drawn) - no edit attempted; the deck brain stands ready for a readback channel" -f $Context)
    LogOnly "  deck checkpoint ($Context): identities unreadable; no edit attempted (no-guess rule)"
}
function Invoke-DeathAdvance {
    # Advance through the game-over flow after a death: gentle,
    # photographed steps (Enter, then a centre click, alternating),
    # classifying after each. NEVER Esc - it is the main menu's quit
    # key and its death-screen meaning is unproven. Returns 'menu',
    # 'colour', 'world' (false alarm - the attempt lives), 'gone'
    # or 'stuck'.
    param($T, $Win, [string]$Tag)
    foreach ($step in 1..4) {
        Check-Point "death advance step $step"
        if (($step % 2) -eq 1) { Send-Key 'Enter' '(death screen: advance through game over)' }
        else { [void](Click-WinCentre $Win 'death screen: advance (centre click)') }
        Wait-Ms 1400
        $w2 = Update-Win $Win
        if (-not $w2) { return 'gone' }
        $kind = Get-MarathonScreen $w2
        [void](Snap-Win "$Tag-death-step$step" $w2)
        LogOnly "  death advance step $step`: screen '$kind'"
        if ($kind -eq 'menu' -or $kind -eq 'colour') { return $kind }
        if ($kind -eq 'world-or-other' -or $kind -eq 'village') { return 'world' }
    }
    return 'stuck'
}
function Initialize-WinRtAwait {
    # Find System.WindowsRuntimeSystemExtensions.AsTask(IAsync-
    # Operation<T>) once; Await-WinRt generic-invokes it. This is
    # the standard WinRT-from-PowerShell 5.1 pattern (PS 5.1 is
    # what PLAYTHROUGH.cmd launches, and 5.1 carries the WinRT
    # projection; nothing is downloaded).
    try {
        Add-Type -AssemblyName System.Runtime.WindowsRuntime -ErrorAction Stop
        foreach ($m in [System.WindowsRuntimeSystemExtensions].GetMethods()) {
            if ($m.Name -eq 'AsTask' -and $m.IsGenericMethod) {
                $ps = $m.GetParameters()
                if ($ps.Count -eq 1 -and $ps[0].ParameterType.Name -like 'IAsyncOperation*') { $script:WinRtAsTask = $m; return $true }
            }
        }
    } catch { LogOnly "  WinRT await init failed: $($_.Exception.Message)" }
    return $false
}
function Await-WinRt {
    param($Op, [type]$ResultType)
    $gm = $script:WinRtAsTask.MakeGenericMethod($ResultType)
    $task = $gm.Invoke($null, @($Op))
    [void]$task.Wait(-1)
    return $task.Result
}
function Initialize-Ocr {
    # Windows' own OCR engine (Windows.Media.Ocr), local only.
    # Returns $true with $script:OcrEngine set, else $false and
    # the caller degrades to run-4 behaviour and SAYS SO.
    $script:OcrEngine = $null
    try {
        if (-not (Initialize-WinRtAwait)) { LogOnly '  OCR: WinRT await helper unavailable'; return $false }
        $null = [Windows.Storage.StorageFile, Windows.Foundation, ContentType = WindowsRuntime]
        $null = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
        $engType = [Windows.Media.Ocr.OcrEngine, Windows.Foundation, ContentType = WindowsRuntime]
        $eng = $engType::TryCreateFromUserProfileLanguages()
        if (-not $eng) { LogOnly '  OCR: TryCreateFromUserProfileLanguages returned nothing (no OCR language data for the profile?)'; return $false }
        $script:OcrEngine = $eng
        return $true
    } catch { LogOnly "  OCR init failed: $($_.Exception.Message)"; $script:OcrEngine = $null; return $false }
}
function Invoke-OcrFile {
    # OCR one image file with the OS engine. Returns
    # @{ Text; Words = @(@{Text;X;Y;W;H}) } (word rects in image
    # pixels) or $null. The ONLY engine call site - everything
    # else consumes its text through the pure parsers.
    param([string]$Path)
    if (-not $script:OcrEngine) { return $null }
    try {
        $sfType = [Windows.Storage.StorageFile, Windows.Foundation, ContentType = WindowsRuntime]
        $file = Await-WinRt ($sfType::GetFileFromPathAsync($Path)) $sfType
        $stream = Await-WinRt ($file.OpenAsync([Windows.Storage.FileAccessMode, Windows.Foundation, ContentType = WindowsRuntime]::Read)) ([Windows.Storage.Streams.IRandomAccessStream, Windows.Foundation, ContentType = WindowsRuntime])
        $decType = [Windows.Graphics.Imaging.BitmapDecoder, Windows.Foundation, ContentType = WindowsRuntime]
        $dec = Await-WinRt ($decType::CreateAsync($stream)) $decType
        $bmp = Await-WinRt ($dec.GetSoftwareBitmapAsync()) ([Windows.Graphics.Imaging.SoftwareBitmap, Windows.Foundation, ContentType = WindowsRuntime])
        $res = Await-WinRt ($script:OcrEngine.RecognizeAsync($bmp)) ([Windows.Media.Ocr.OcrResult, Windows.Foundation, ContentType = WindowsRuntime])
        $words = @()
        foreach ($line in $res.Lines) {
            foreach ($w in $line.Words) {
                $words += @{ Text = $w.Text; X = [double]$w.BoundingRect.X; Y = [double]$w.BoundingRect.Y; W = [double]$w.BoundingRect.Width; H = [double]$w.BoundingRect.Height }
            }
        }
        return @{ Text = $res.Text; Words = $words }
    } catch { LogOnly "  OCR failed on ${Path}: $($_.Exception.Message)"; return $null }
}
function Invoke-OcrCapture {
    # Capture a screen rect, save it (PNG - OCR input, small or
    # infrequent), OCR it. Returns @{ Text; Words; X; Y } with the
    # capture origin so word rects map back to screen pixels.
    param([int]$X, [int]$Y, [int]$W, [int]$H, [string]$Tag)
    if (-not $script:OcrEngine) { return $null }
    $cap = Get-CaptureBitmap -X $X -Y $Y -W $W -H $H
    if (-not $cap) { return $null }
    try {
        $safe = ($Tag -replace '[^A-Za-z0-9._-]', '_')
        $path = Join-Path $script:Report "ocr-$safe.png"
        $cap.Bitmap.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        $r = Invoke-OcrFile $path
        if (-not $r) { return $null }
        $r.X = $cap.X; $r.Y = $cap.Y
        return $r
    } catch { LogOnly "  OCR capture failed: $($_.Exception.Message)"; return $null }
    finally { $cap.Bitmap.Dispose() }
}
function Test-OcrSelfTest {
    # Render a known string, OCR it, judge with the pure verdict.
    # The result is a session-level fact, printed in the summary:
    # OCR-OK, or OCR-UNAVAILABLE with run-4 behaviour from here.
    try {
        $bmp = New-Object System.Drawing.Bitmap(720, 150)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        try {
            $g.FillRectangle([System.Drawing.Brushes]::White, 0, 0, 720, 150)
            $font = New-Object System.Drawing.Font('Arial', 44, [System.Drawing.FontStyle]::Bold)
            try { $g.DrawString('SHANDALAR 12345', $font, [System.Drawing.Brushes]::Black, 20, 45) }
            finally { $font.Dispose() }
        } finally { $g.Dispose() }
        $path = Join-Path $script:Report 'ocr-selftest.png'
        $bmp.Save($path, [System.Drawing.Imaging.ImageFormat]::Png)
        $bmp.Dispose()
        $r = Invoke-OcrFile $path
        if ($r -and (Get-OcrSelfTestVerdict $r.Text)) {
            LogOnly "  OCR self-test read back: '$($r.Text)'"
            return 'OCR-OK'
        }
        LogOnly "  OCR self-test did NOT read the test image back (got: '$(if ($r) { $r.Text } else { '<no result>' })')"
        return 'OCR-UNAVAILABLE'
    } catch { LogOnly "  OCR self-test crashed: $($_.Exception.Message)"; return 'OCR-UNAVAILABLE' }
}
function Get-StoryPanelStats {
    # Sample the panel region of a window capture: fractions of
    # dark (R<70,G<70,B<110) and yellow-text (R>140,G>100,B<90)
    # pixels, every 4th pixel. Region x 0.44-0.62, y 0.52-0.67 -
    # the calibration in build-marathon6.py. Returns the stats
    # plus the capture grid (for the dismissal verification diff).
    param($Win)
    $w = Update-Win $Win
    if (-not $w) { return $null }
    $cap = Get-CaptureBitmap -X $w.X -Y $w.Y -W $w.W -H $w.H
    if (-not $cap) { return $null }
    try {
        $bmp = $cap.Bitmap
        $x0 = [int](0.44 * $bmp.Width); $x1 = [int](0.62 * $bmp.Width)
        $y0 = [int](0.52 * $bmp.Height); $y1 = [int](0.67 * $bmp.Height)
        $dark = 0; $yellow = 0; $n = 0
        for ($y = $y0; $y -lt $y1; $y += 4) {
            for ($x = $x0; $x -lt $x1; $x += 4) {
                $px = $bmp.GetPixel($x, $y)
                $n++
                if ($px.R -lt 70 -and $px.G -lt 70 -and $px.B -lt 110) { $dark++ }
                if ($px.R -gt 140 -and $px.G -gt 100 -and $px.B -lt 90) { $yellow++ }
            }
        }
        $grid = Get-BitmapGrid $bmp
        return @{ DarkFrac = $(if ($n) { $dark / $n } else { 0.0 }); YellowFrac = $(if ($n) { $yellow / $n } else { 0.0 }); Samples = $n; Grid = $grid }
    } catch { LogOnly "  panel stats failed: $($_.Exception.Message)"; return $null }
    finally { $cap.Bitmap.Dispose() }
}
function Test-StoryPanel {
    param($Win)
    $st = Get-StoryPanelStats $Win
    if (-not $st) { return $false }
    return ((Get-StoryPanelVerdict $st.DarkFrac $st.YellowFrac $st.Samples) -eq 'panel')
}
function Invoke-StoryPanelDismiss {
    # THE run-4 fix, gated: detect, photograph, OCR the panel
    # text into the log, click the panel CENTRE (the only click
    # this logic may make), then verify - detector quiet OR the
    # picture changed. Returns 'dismissed', 'still-present' or
    # 'absent' (detector did not fire: nothing was clicked).
    param($T, $Win, [string]$Tag, [string]$Context)
    $st = Get-StoryPanelStats $Win
    if (-not $st) { return 'absent' }
    if ((Get-StoryPanelVerdict $st.DarkFrac $st.YellowFrac $st.Samples) -ne 'panel') {
        LogOnly ("  story panel check ({0}): no panel (dark {1:0.000}, yellow {2:0.000}, {3} samples)" -f $Context, $st.DarkFrac, $st.YellowFrac, $st.Samples)
        return 'absent'
    }
    Log ("  STORY PANEL detected ({0}): dark {1:0.000}, yellow {2:0.000} over the duel table - the run-4 blocker. Photographing, then clicking its centre." -f $Context, $st.DarkFrac, $st.YellowFrac) 'Yellow'
    [void](Snap-Win "$Tag-panel-before" $Win -Png)
    if ($script:OcrEngine) {
        $w0 = Update-Win $Win
        if ($w0) {
            $ocrP = Invoke-OcrCapture ($w0.X + [int](0.42 * $w0.W)) ($w0.Y + [int](0.50 * $w0.H)) ([int](0.22 * $w0.W)) ([int](0.20 * $w0.H)) "$Tag-panel"
            if ($ocrP) {
                $short = ($ocrP.Text -replace '\s+', ' ')
                LogOnly "  story panel text (OCR): '$short'"
                Add-Timeline ("story panel ({0}), OCR: {1}" -f $Context, $short)
            }
        }
    }
    $c = Get-StoryPanelCentre
    [void](Click-Frac $Win $c.Fx $c.Fy 'story panel centre (detector fired; the run-4 dismissal)')
    Wait-Ms 1000
    $st2 = Get-StoryPanelStats $Win
    $cleared = $false
    if ($st2) {
        if ((Get-StoryPanelVerdict $st2.DarkFrac $st2.YellowFrac $st2.Samples) -ne 'panel') { $cleared = $true }
        $d = Get-GridDiff $st.Grid $st2.Grid
        if ($d -ge 1.0) { $cleared = $true }
        LogOnly ("  panel after click: dark {0:0.000}, yellow {1:0.000}, grid {2} -> cleared {3}" -f $st2.DarkFrac, $st2.YellowFrac, (Format-Diff $d), $cleared)
    }
    if ($cleared) { Add-Timeline ("story panel dismissed ({0})" -f $Context); return 'dismissed' }
    return 'still-present'
}
function Invoke-GenericOverlayHandler {
    # The generic "something is over the game and the expected
    # state is not advancing" routine: PNG + tree + full-window
    # OCR, a two-signal transition verdict logged, then the pure
    # Get-DialogActionFromOcr decides ONE action - dismiss the
    # panel, click a labelled word (tree text first, OCR word
    # rect second), or a centre dismiss for bare narrative. No
    # actionable signal: the screen is REGISTERED as unknown
    # with its OCR text (its own incident class) and nothing is
    # clicked. Returns the action taken, or 'none'.
    param($T, $Win, [string]$Tag, [string]$Context, [bool]$RegisterUnknown = $true, [bool]$PromptVisible = $false)
    $w = Update-Win $Win
    if (-not $w) { return 'none' }
    [void](Snap-Win "$Tag-overlay" $w -Png)
    $flat = Dump-Tree $T "$Tag-overlay"
    $treeTitles = @($flat | ForEach-Object { $_.Win.Title } | Where-Object { $_ })
    $ocrText = ''; $words = @(); $capX = 0; $capY = 0
    if ($script:OcrEngine) {
        $cap = Invoke-OcrCapture $w.X $w.Y $w.W $w.H "$Tag-overlay"
        if ($cap) { $ocrText = $cap.Text; $words = @($cap.Words); $capX = $cap.X; $capY = $cap.Y }
    }
    $panel = Test-StoryPanel $w
    # V6 gating: with a live duel prompt up, the dark box is a
    # fixture of the screen, not a blocker - do not dismiss it.
    if ($panel -and $PromptVisible) { LogOnly '  overlay handler: panel signature present but a live duel prompt is up - fixture, not a blocker (v6 gating); panel dismissal suppressed'; $panel = $false }
    $action = Get-DialogActionFromOcr $ocrText $panel
    $short = ($ocrText -replace '\s+', ' '); if ($short.Length -gt 300) { $short = $short.Substring(0, 300) }
    $tv = Get-TransitionVerdict ($treeTitles.Count -gt 0) ($ocrText.Length -gt 0) $panel
    Log ("  Generic overlay handler ({0}): action '{1}' (panel {2}, transition signals '{3}'). Screen says (OCR): '{4}'" -f $Context, $action, $panel, $tv, $short) 'Yellow'
    Add-Timeline ("overlay handler ({0}): action {1}; screen text (OCR): {2}" -f $Context, $action, $short)
    if ($action -eq 'dismiss-panel') {
        $r = Invoke-StoryPanelDismiss -T $T -Win $w -Tag $Tag -Context $Context
        if ($r -eq 'dismissed') { return 'dismiss-panel' }
        return 'none'
    }
    if ($action -like 'click-word:*') {
        $word = $action.Substring(11)
        $b = Find-ChildByText $flat ("^\&?" + $word)
        if ($b) { [void](Click-WinCentre $b "overlay handler: '$word' control (tree text, OCR-justified)"); Wait-Ms 900; return $action }
        foreach ($wd in $words) {
            if ((Get-OcrNorm $wd.Text) -eq $word) {
                Invoke-ClickAt -X ($capX + [int]($wd.X + $wd.W / 2)) -Y ($capY + [int]($wd.Y + $wd.H / 2)) -Why "overlay handler: '$word' (OCR word rect)"
                Wait-Ms 900
                return $action
            }
        }
        LogOnly "  overlay handler: word '$word' was read but no control or word rect could be clicked"
        return 'none'
    }
    if ($action -eq 'dismiss-centre') {
        [void](Click-Frac $w 0.5 0.55 'overlay handler: centre dismiss (bare narrative, no labelled control)')
        Wait-Ms 900
        return $action
    }
    if ($RegisterUnknown) {
        $entry = ("{0} [{1}]: OCR: {2}" -f $Context, $Tag, $short)
        [void]$script:UnknownScreens.Add($entry)
        Add-Incident 'minor' 'Unknown screen (generic handler)' ("context {0}: no actionable OCR word and no panel; evidence PNG + tree + OCR in the report. OCR text: {1}" -f $Context, $short)
    }
    return 'none'
}
function Read-HandOcr {
    # OCR the player's hand strip (its tree rect) and parse card
    # NAMES in display order. Returns the ConvertFrom-OcrHandText
    # result or $null (OCR unavailable / capture failed - the
    # pilot then plays v4 row order, unchanged).
    param($Win, $Hand, [string]$Tag)
    if (-not $script:OcrEngine) { return $null }
    $cap = Invoke-OcrCapture $Hand.X $Hand.Y $Hand.W $Hand.H $Tag
    if (-not $cap) { return $null }
    $parsed = ConvertFrom-OcrHandText $cap.Text
    foreach ($tok in $parsed.Unknown) { $script:UnknownCards[$tok] = $true }
    $names = @($parsed.Cards | ForEach-Object { $_.Name })
    LogOnly ("  hand OCR: {0} card(s) read [{1}]; unknown tokens: {2}" -f $names.Count, ($names -join ', '), (@($parsed.Unknown) -join ' '))
    return $parsed
}
function Read-TerritoryLands {
    # OCR the player's territory window and return the LAND
    # records identified there (card-name labels sit above the
    # in-play cards - run 5's frame shows the Swamp's label).
    # This is the mana base cast discipline judges against; the
    # tree's territory child count is the permanent bound.
    # Returns @{ Lands; Unknown } or $null (OCR unavailable /
    # capture failed - verdicts then lean on the bound alone).
    param($Win, $TerrWin, [string]$Tag)
    if (-not $script:OcrEngine -or -not $TerrWin) { return $null }
    $cap = Invoke-OcrCapture $TerrWin.X $TerrWin.Y $TerrWin.W $TerrWin.H $Tag
    if (-not $cap) { return $null }
    $parsed = ConvertFrom-OcrHandText $cap.Text
    $lands = @($parsed.Cards | Where-Object { $_.Type -eq 'Land' })
    LogOnly ("  territory OCR: {0} land(s) identified [{1}]; unknown tokens: {2}" -f $lands.Count, (($lands | ForEach-Object { $_.Name }) -join ', '), (@($parsed.Unknown) -join ' '))
    return @{ Lands = $lands; Unknown = $parsed.Unknown }
}
function Invoke-TargetClick {
    # Click the target for a just-cast targeted spell, chosen by
    # the pure Get-TargetChoice over fresh territory rects.
    # 'opponent-face' clicks the opponent's LifeClass (the topmost
    # one - the opponent sits above the player on this table).
    # Returns 'clicked' or 'no-target' (the caller then cancels).
    param($T, $Win, [string]$Tag, $Card)
    $flatT = Dump-Tree $T "$Tag-target-tree"
    $myTerr = @($flatT | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_TerritoryClass' -and $_.Win.Title -eq 'Player Territory' }) | Select-Object -First 1
    $opTerr = @($flatT | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_TerritoryClass' -and $_.Win.Title -eq 'Oppon Territory' }) | Select-Object -First 1
    $myKids = @(); $opKids = @()
    if ($myTerr) { $myKids = @($flatT | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$myTerr.Win.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) }
    if ($opTerr) { $opKids = @($flatT | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$opTerr.Win.Hwnd -and $_.Win.ClassName -eq 'MAGICGAME_CardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) }
    $choice = Get-TargetChoice ([string]$Card.Target) ([bool]$Card.Beneficial) $myKids $opKids
    LogOnly ("  targeting '{0}': kind '{1}', beneficial {2} -> side '{3}' index {4} (my territory {5} card(s), opponent's {6})" -f $Card.Name, $Card.Target, $Card.Beneficial, $choice.Side, $choice.Index, $myKids.Count, $opKids.Count)
    if ($choice.Side -eq 'opponent' -or $choice.Side -eq 'player') {
        Invoke-ClickAt -X $choice.Cx -Y $choice.Cy -Why ("target for '{0}' ({1} territory card {2}, chosen by Get-TargetChoice)" -f $Card.Name, $choice.Side, ($choice.Index + 1))
        return 'clicked'
    }
    if ($choice.Side -eq 'opponent-face') {
        $life = @($flatT | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_LifeClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win } | Sort-Object Y) | Select-Object -First 1
        if ($life) { [void](Click-WinCentre $life "target for '$($Card.Name)': opponent face (topmost LifeClass)"); return 'clicked' }
        LogOnly "  targeting: no LifeClass visible for the face target"
        return 'no-target'
    }
    return 'no-target'
}
function Test-CancelVerified {
    # Did a cancel gesture land? The prompt text changed, or the
    # picture moved (a deselected card loses its highlight - a
    # small change, so the threshold is a lenient 0.3, and the
    # measured diff is logged either way).
    param($T, $Win, [string]$PromptBefore, $GridBefore)
    $flatC = Dump-Tree $T 'cancel-verify-tree'
    $tellC = @($flatC | Where-Object { $_.Win.ClassName -eq 'MAGIC_TellUserClass' -and $_.Win.Visible }) | Select-Object -First 1
    $promptNow = ''; if ($tellC) { $promptNow = $tellC.Win.Title }
    $now = Get-GridFor $Win
    $d = -1
    if ($null -ne $now -and $null -ne $GridBefore) { $d = Get-GridDiff $GridBefore $now }
    $ok = (($promptNow -ne $PromptBefore) -or ($d -ge 0.3))
    LogOnly ("  cancel verify: prompt '{0}' -> '{1}', grid diff {2} -> {3}" -f $PromptBefore, $promptNow, (Format-Diff $d), $ok)
    return $ok
}
function Invoke-CancelPendingCast {
    # THE RUN-5 CURE, generic: cancel a pending cast/selection.
    # Sequence, each step verified before the next is spent:
    # 1) right-click the hand strip centre; 2) right-click the
    # full-size card display if one is shown, else re-click the
    # hand strip centre (the selected card's row). Returns which
    # step landed ('right-click-hand' / 'right-click-fullcard' /
    # 'reclick-hand') or 'failed'. Logged as its own remedy class
    # everywhere it is used.
    param($T, $Win, [string]$Tag, $Hand, [string]$CardName, [string]$PromptBefore)
    $script:CancelCount++
    Log ("  CANCEL pending cast/selection: '{0}' - right-clicking the hand strip (remedy class: cancel-pending)." -f $CardName) 'Yellow'
    [void](Snap-Win "$Tag-cancel" $Win)
    $grid0 = Get-GridFor $Win
    if ($Hand) { Invoke-ClickAt -X ($Hand.X + [int]($Hand.W / 2)) -Y ($Hand.Y + [int]($Hand.H / 2)) -Right -Why ("cancel pending cast/selection ('{0}'): right-click the hand strip" -f $CardName) }
    Wait-Ms 700
    if (Test-CancelVerified $T $Win $PromptBefore $grid0) { Add-Timeline ("cancelled a pending cast/selection: {0} (right-click hand)" -f $CardName); return 'right-click-hand' }
    $flatC = Dump-Tree $T "$Tag-cancel-tree"
    $full = @($flatC | Where-Object { $_.Win.ClassName -eq 'MagicFullCardClass' -and $_.Win.Visible -and $_.Win.W -gt 0 } | ForEach-Object { $_.Win }) | Select-Object -First 1
    if ($full) {
        Invoke-ClickAt -X ($full.X + [int]($full.W / 2)) -Y ($full.Y + [int]($full.H / 2)) -Right -Why ("cancel pending cast/selection ('{0}'): right-click the full-size card" -f $CardName)
        Wait-Ms 700
        if (Test-CancelVerified $T $Win $PromptBefore $grid0) { Add-Timeline ("cancelled a pending cast/selection: {0} (right-click full-size card)" -f $CardName); return 'right-click-fullcard' }
    } elseif ($Hand) {
        Invoke-ClickAt -X ($Hand.X + [int]($Hand.W / 2)) -Y ($Hand.Y + [int]($Hand.H / 2)) -Why ("cancel pending cast/selection ('{0}'): re-click the selected card's row" -f $CardName)
        Wait-Ms 700
        if (Test-CancelVerified $T $Win $PromptBefore $grid0) { Add-Timeline ("cancelled a pending cast/selection: {0} (re-click hand row)" -f $CardName); return 'reclick-hand' }
    }
    LogOnly ("  cancel pending cast/selection ('{0}'): no step verified - the ladder takes it from here" -f $CardName)
    return 'failed'
}
function Read-WorldStatusOcr {
    # OCR the world status strip (bottom-left boxes: gold, food,
    # cards, life - run 1 shot 012 / run 4 frames). With >= 3
    # clean integers the gold ESTIMATE is replaced by the gold
    # READING (first integer) and the source is labelled OCR
    # from here on; partial reads change nothing.
    param($Win, [string]$Tag)
    if (-not $script:OcrEngine) { return $false }
    $w = Update-Win $Win
    if (-not $w) { return $false }
    $cap = Invoke-OcrCapture ($w.X + [int](0.01 * $w.W)) ($w.Y + [int](0.72 * $w.H)) ([int](0.36 * $w.W)) ([int](0.26 * $w.H)) $Tag
    if (-not $cap) { return $false }
    $ints = @(Get-WorldStatusFromOcr $cap.Text)
    if ($ints.Count -ge 3 -and $ints[0] -ge 0 -and $ints[0] -le 100000) {
        Log ("  World status read by OCR: numbers {0} - gold is now a READING ({1}), not an estimate." -f ($ints -join ', '), $ints[0])
        Add-Timeline ("world status OCR: {0} (gold reading {1})" -f ($ints -join ', '), $ints[0])
        $script:GoldEst = $ints[0]
        $script:GoldSource = 'OCR reading'
        return $true
    }
    LogOnly ("  world status OCR: only {0} number(s) read ('{1}') - gold stays an estimate" -f $ints.Count, ($cap.Text -replace '\s+', ' '))
    return $false
}
function Invoke-MarathonPhase {
    Banner 'Marathon - relentless campaign session (v6)'
    [void](Backup-MarathonSaves 'start')
    # V5: OCR is a session-level capability, established ONCE and
    # reported honestly. Unavailable is not a failure of the run -
    # it is a fact in the summary, and every OCR consumer degrades
    # to exact run-4 behaviour.
    if (Initialize-Ocr) { $script:OcrStatus = Test-OcrSelfTest }
    else { $script:OcrStatus = 'OCR-UNAVAILABLE' }
    Log ("  OCR (Windows' own engine, local): {0}" -f $script:OcrStatus) $(if ($script:OcrStatus -eq 'OCR-OK') { 'Cyan' } else { 'Yellow' })
    if ($script:OcrStatus -ne 'OCR-OK') { Log '  The bot will play exactly as run 4 did (tree + pixels) and will say what it could not read in the self-diagnosis section.' 'Yellow' }
    Add-Timeline "OCR self-test at session start: $($script:OcrStatus)"
    $deadline = $script:RunStart.AddSeconds($script:InputCapSec)
    $attempt = 0
    $sessionLegs = 0
    $sessionEnd = $null
    $T = $null; $win = $null
    try {
        while ($true) {
            $attempt++
            $tagA = "m1a$attempt"
            $script:DuelRecoveryUsed = $false
            [void](Backup-MarathonSaves "attempt$attempt-start")
            $attemptStart = Get-Date
            $encBase = $script:EncounterCount; $saveBase = $script:SaveCount
            $outBase = $script:DuelOutcomes.Clone()
            $leg = 0
            $attemptOutcome = ''
            Log ("  === Campaign attempt {0} of up to {1} ===" -f $attempt, $MaxAttempts) 'Cyan'
            Add-Timeline "campaign attempt $attempt started"
            $r = Start-Game -Target 'campaign' -Mode 'windowed' -Tag "$tagA-marathon" -ExpectClass 'ShandalarMainClass'
            $T = $r.T
            if (-not $r.Win) {
                Add-Result 'Marathon' "Launch (attempt $attempt)" 'FAIL' 'no Shandalar window; launcher output and screenshots in the report'
                Add-Incident 'crash' 'Campaign did not launch' "no window on the attempt $attempt launch"
                $sessionEnd = @{ Verdict = 'FAIL'; Detail = "the campaign did not launch on attempt $attempt; evidence in the report" }
                break
            }
            $win = $r.Win
            Add-Result 'Marathon' "Launch (attempt $attempt)" 'PASS' ("{0}x{1}, {2}" -f $win.W, $win.H, (Get-AspectVerdict $win.W $win.H))
            [void](Dump-Tree $T "$tagA-menu")
            $menu = Snap-Win "$tagA-menu" $win -Png
            $entered = $false
            if ($attempt -eq 1) {
                $sve = @(Get-ChildItem -LiteralPath $script:GameDir -Filter '*.SVE' -File -ErrorAction SilentlyContinue)
                if ($sve.Count -gt 0) {
                    # Resume the accumulated campaign (preferred on
                    # attempt 1 only: progress builds on runs 4/5's
                    # saves). Measured label, liveness-guarded.
                    Log ("  Resuming the existing campaign ({0})." -f (($sve | ForEach-Object { $_.Name }) -join ', '))
                    [void](Click-Frac $win 0.486 0.815 'Resume Game (measured label)')
                    $after = Step-Shot $win "$tagA-after-resume" $menu.Grid 1600
                    $alive = ($null -ne (Update-Win $win))
                    $dMenu = -1; if ($after) { $dMenu = Get-GridDiff $menu.Grid $after.Grid }
                    if ((Get-StepVerdict $alive $dMenu) -eq 'PASS') { $entered = $true; Add-Timeline 'resumed the existing campaign'; if ($script:GoldEst -lt 0) { $script:GoldEst = 150; LogOnly '  gold estimate seeded at 150 - photographed on THIS campaign (marathon run 1 shot 012 status panel: 150 gold, 48 food, 46/46 cards, 10 life); an estimate, adjusted only by the bot''s own pays from here' } }
                    else { Add-Incident 'minor' 'Resume did not enter' "verdict not PASS (alive=$alive, diff $(Format-Diff $dMenu)); falling back to new-game creation" }
                }
            }
            if (-not $entered) {
                # New campaign: attempt 1 fallback, and the ONLY
                # entry on later attempts - a dead character is
                # never Resumed (run 3: the root .SVE was not even
                # rewritten at death; Resume semantics after death
                # are unproven, and the standing directive is a restart).
                $walk = Invoke-CreationWalk -T $T -Win $win -MenuGrid $menu.Grid
                Log "  Creation walk (attempt $attempt): $($walk.Status) - $($walk.Detail)"
                if ($walk.Status -ne 'created' -and $attempt -ge 2) {
                    # One relaunch retry before this counts as an
                    # unrecoverable hiccup.
                    Add-Incident 'minor' 'Restart creation failed once' "attempt $attempt creation walk: $($walk.Detail); relaunching once"
                    Stop-Tracked -T $T -Tag "$tagA-restart-retry" -DialogKeys @('Y')
                    Wait-Ms 1500
                    $r2 = Start-Game -Target 'campaign' -Mode 'windowed' -Tag "$tagA-restart" -ExpectClass 'ShandalarMainClass'
                    if ($r2.Win) {
                        $T = $r2.T; $win = $r2.Win
                        [void](Dump-Tree $T "$tagA-restart-menu")
                        $menu = Snap-Win "$tagA-restart-menu" $win -Png
                        $walk = Invoke-CreationWalk -T $T -Win $win -MenuGrid $menu.Grid
                        Log "  Creation walk retry (attempt $attempt): $($walk.Status) - $($walk.Detail)"
                    }
                }
                if ($walk.Status -eq 'created') {
                    $script:GoldEst = 150
                    $w2 = Update-Win $win; if ($w2) { $win = $w2 }
                    [void](Ensure-Foreground $win)
                    Send-Key 'Enter' '(accept the pre-filled name - proven flow)'
                    Wait-Ms 1200
                    [void](Snap-Win "$tagA-after-name" $win)
                    $entered = $true
                    Add-Timeline "created a new campaign (attempt $attempt, FaceMaker flow)"
                    Invoke-DeckNote "creation, attempt $attempt (main colour: the proven Green pick - the deck plan aligns to it)"
                }
            }
            if (-not $entered) {
                if ($attempt -eq 1) {
                    Add-Result 'Marathon' 'Campaign entry' 'FAIL' 'creation did not complete on attempt 1'
                    $sessionEnd = @{ Verdict = 'FAIL'; Detail = 'campaign entry failed on attempt 1; evidence in the report' }
                    break
                }
                $script:UnrecoverableHiccups++
                Add-Incident 'softlock' 'Campaign restart failed' "attempt $attempt could not create a new campaign even after a relaunch (hiccup $($script:UnrecoverableHiccups) of 2)"
                $attemptOutcome = 'hiccup'
            }
            if ($entered) {
                Add-Result 'Marathon' "Campaign entry (attempt $attempt)" 'PASS' 'in the game; the session plays on'
                # First modal, if any, before the loop believes the world.
                $enc = Invoke-EncounterResolution -T $T -Win $win -Tag $tagA
                if ($enc -eq 'stuck') { Add-Incident 'softlock' 'First encounter stuck' 'the entry encounter would not close' }
                if ($enc -eq 'stuck') { $ghE = Invoke-GenericOverlayHandler -T $T -Win $win -Tag "$tagA-entry" -Context 'entry encounter check'; if ($ghE -ne 'none') { LogOnly "  generic handler acted at the entry encounter check ('$ghE')" } }
                $w2 = Update-Win $win; if ($w2) { $win = $w2 }

                $loopStart = Get-Date
                $lastSave = Get-Date
                $lastSnap = Get-Date
                $legTry = 0
                $duelSinceWorld = $false
                $encStreak = 0; $encLastSig = ''; $worldVerified = $true; $loopBreaks = 0
                while ((Get-Date) -lt $deadline.AddSeconds(-120)) {
                    Check-Point 'marathon loop'
                    $w = Update-Win $win
                    if (-not $w) {
                        Add-Incident 'crash' 'Campaign window vanished mid-session' 'process tree and exit codes in the report; session ends'
                        $attemptOutcome = 'crash'
                        break
                    }
                    $win = $w
                    [void](Ensure-Foreground $win)
                    if ($script:CampaignComplete) { $attemptOutcome = 'victory'; break }
                    $kind = Get-MarathonScreen $win
                    $tableOpen = Get-DuelTableOpen $T
                    LogOnly "  marathon loop: screen '$kind', duel table open: $tableOpen, leg $leg, saves $($script:SaveCount)"
                    if ($kind -eq 'encounter' -or $tableOpen) {
                        $script:EncounterCount++
                        $demand = 40
                        $strat = Get-EncounterStrategy $script:GoldEst $demand
                        Log ("  Encounter #{0}: gold estimate {1}, demand assumed {2} -> strategy {3}." -f $script:EncounterCount, $script:GoldEst, $demand, $strat)
                        if ($tableOpen -and $kind -ne 'encounter') { $strat = 'duel'; Log '  (a duel table is already open over the campaign window - going straight to the duel policy)' }
                        [void](Snap-Win "$tagA-encounter-$($script:EncounterCount)" $win -Png)
                        # LOOP DETECTION (run 2 cycled this 1,453 times).
                        $encSig = Get-WorldSignature (Get-GridFor $win)
                        if (-not $encSig) { $encSig = "enc-$kind-$tableOpen" }
                        $encStreak = Get-EncounterStreakNext $encStreak $encLastSig $encSig $worldVerified
                        $encAction = Get-EncounterStreakAction $encStreak $worldVerified
                        LogOnly "  encounter signature '$encSig', same-encounter streak $encStreak, action '$encAction'"
                        $encLastSig = $encSig
                        $worldVerified = $false
                        if ($encAction -eq 'break-loop') {
                            $loopBreaks++
                            [void](Snap-Win "$tagA-encounter-loop-$encStreak" $win -Png)
                            Add-Incident 'minor' 'Encounter loop detected' "the same encounter signature appeared $encStreak times with no verified world screen between (run 2 cycled 1,453 times); breaking the loop: pay the toll if offered, exit any duel table, then movement-escape legs in a fixed direction"
                            Add-Timeline "encounter loop detected at streak $encStreak - breaking it (breaker #$loopBreaks)"
                            if ($tableOpen) { [void](Invoke-DuelExitAttempt -T $T -Win $win -Tag "$tagA-loopbreak") }
                            if ((Get-MarathonScreen $win) -eq 'encounter') {
                                [void](Click-Frac $win 0.452 0.666 'Pay the gold (loop-breaker toll, measured)')
                                Wait-Ms 1400
                                $script:GoldEst = [Math]::Max(0, $script:GoldEst - $demand)
                            }
                            foreach ($esc in 1..4) {
                                $g0 = Get-GridFor $win
                                Send-Key 'NumPad8' "(loop-breaker movement-escape leg $esc - fixed direction)"
                                Wait-Ms 1600
                                Send-Key 'NumPad5' '(stop)'
                                Wait-Ms 600
                                $g1 = Get-GridFor $win
                                $ed = -1; if ($g0 -and $g1) { $ed = Get-GridDiff $g0 $g1 }
                                LogOnly "  loop-breaker escape leg $esc`: $(Format-Diff $ed)"
                                if ((Get-MarathonScreen $win) -ne 'encounter' -and -not (Get-DuelTableOpen $T)) { break }
                            }
                            $encStreak = 0; $encLastSig = ''
                            if ($loopBreaks -ge 2 -and (Get-MarathonScreen $win) -eq 'encounter' -and -not (Get-DuelTableOpen $T)) {
                                $attemptOutcome = 'loopbreaker'
                                break
                            }
                            continue
                        }
                        if ($strat -eq 'pay') {
                            [void](Click-Frac $win 0.452 0.666 'Pay the gold (measured)')
                            Wait-Ms 1400
                            if (Test-WorldVerified (Get-MarathonScreen $win) (Get-DuelTableOpen $T)) {
                                $script:GoldEst = [Math]::Max(0, $script:GoldEst - $demand)
                                $script:DuelOutcomes.paid++
                                [void]$script:DuelLog.Add("encounter $($script:EncounterCount): paid (est gold now $($script:GoldEst))")
                                Add-Timeline "encounter $($script:EncounterCount): paid"
                                $worldVerified = $true; $encStreak = 0; $encLastSig = ''; $duelSinceWorld = $false
                            } else {
                                if ((Get-MarathonScreen $win) -eq 'encounter' -or $tableOpen) { $strat = 'duel' }
                                else { $strat = 'resolved-other'; LogOnly '  pay did not verify as world, but the encounter itself is gone (the screen changed) - not duelling a non-encounter screen; the loop head will classify what is actually up' }
                            }
                        }
                        if ($strat -eq 'duel' -or $strat -eq 'unknown') {
                            [void](Click-Frac $win 0.473 0.640 'Duel this creature (measured)')
                            Wait-Ms 2000
                            $outcome = Invoke-MarathonDuel -T $T -Win $win -Tag "$tagA-enc$($script:EncounterCount)" -CapSec 420
                            if ($script:DuelOutcomes.ContainsKey($outcome)) { $script:DuelOutcomes[$outcome]++ }
                            [void]$script:DuelLog.Add("encounter $($script:EncounterCount): duel -> $outcome")
                            Add-Timeline "encounter $($script:EncounterCount): duel $outcome"
                            $duelSinceWorld = $true
                            Invoke-DeckNote "after a duel (ante changed the pool), attempt $attempt"
                            # V4 VICTORY SCAN: a wizard duel can end
                            # the campaign; scan the post-duel tree.
                            $flatV = Dump-Tree $T "$tagA-enc$($script:EncounterCount)-postduel"
                            $titlesV = @($flatV | ForEach-Object { $_.Win.Title } | Where-Object { $_ })
                            if ((Get-VictoryTextKind $titlesV) -eq 'victory') {
                                $script:CampaignComplete = $true
                                Add-Timeline 'VICTORY text detected after a duel - campaign complete'
                                Log '  VICTORY text after the duel - the campaign is complete.' 'Green'
                            }
                            # RESOLVED means VERIFIED (run 2 lesson).
                            if ($outcome -ne 'stuck') {
                                if (Test-WorldVerified (Get-MarathonScreen $win) (Get-DuelTableOpen $T)) {
                                    $worldVerified = $true; $encStreak = 0; $encLastSig = ''; $duelSinceWorld = $false
                                    LogOnly '  encounter resolution VERIFIED: world screen, no duel table open'
                                } else {
                                    LogOnly '  encounter NOT verified resolved: no world screen after the duel - the streak keeps counting'
                                    $ghE = Invoke-GenericOverlayHandler -T $T -Win $win -Tag "$tagA-enc$($script:EncounterCount)" -Context 'encounter resolution check'
                                    if ($ghE -ne 'none') { LogOnly "  generic handler acted at the encounter check ('$ghE') - the loop head will re-classify" }
                                }
                            }
                            if ($outcome -eq 'stuck') {
                                if (-not $script:DuelRecoveryUsed) {
                                    $script:DuelRecoveryUsed = $true
                                    Add-Incident 'softlock' 'Duel unrecoverable in place' 'clean exit failed; killing the game, relaunching and resuming (the one recovery) - saves are backed up'
                                    Stop-Tracked -T $T -Tag "$tagA-duel-recovery" -DialogKeys @('Y')
                                    Wait-Ms 1500
                                    $r2 = Start-Game -Target 'campaign' -Mode 'windowed' -Tag "$tagA-recovery" -ExpectClass 'ShandalarMainClass'
                                    if ($r2.Win) {
                                        $T = $r2.T; $win = $r2.Win
                                        [void](Dump-Tree $T "$tagA-recovery-menu")
                                        $menu2 = Snap-Win "$tagA-recovery-menu" $win
                                        [void](Click-Frac $win 0.486 0.815 'Resume Game (after duel recovery)')
                                        $after2 = Step-Shot $win "$tagA-after-duel-recovery" $menu2.Grid 1600
                                        $alive2 = ($null -ne (Update-Win $win))
                                        $d2 = -1; if ($after2) { $d2 = Get-GridDiff $menu2.Grid $after2.Grid }
                                        if ((Get-StepVerdict $alive2 $d2) -eq 'PASS') {
                                            Add-Timeline 'recovered from a stuck duel: relaunched and resumed the campaign'
                                            $encStreak = 0; $encLastSig = ''
                                            continue
                                        }
                                        Add-Incident 'crash' 'Duel recovery Resume did not enter' "verdict not PASS (alive=$alive2, diff $(Format-Diff $d2)); photographed"
                                    } else {
                                        Add-Incident 'crash' 'Duel recovery relaunch failed' 'no campaign window after the recovery relaunch'
                                    }
                                }
                                $attemptOutcome = 'stuck'
                                break
                            }
                        }
                        continue
                    }
                    if ($kind -eq 'village') {
                        Invoke-MarathonTown -T $T -Win $win -Tag "$tagA-town$leg"
                        continue
                    }
                    if ($kind -eq 'menu') {
                        # Back at the menu mid-attempt: the game-over
                        # flow already completed (death is the likely
                        # cause - run 3). V3 did one Resume retry and
                        # stopped; v4 treats it as a death and the
                        # attempt ends - a NEW campaign follows, never
                        # a Resume of a dead character.
                        [void](Snap-Win "$tagA-back-at-menu" $win -Png)
                        Add-Incident 'minor' 'Back at the main menu mid-attempt' "campaign attempt $attempt ended at the menu (death / game over is the likely cause, run 3 forensics); v4 restarts the campaign instead of Resuming"
                        $attemptOutcome = 'died-menu'
                        break
                    }
                    if ($kind -eq 'facemaker' -or $kind -eq 'colour') {
                        # THE RUN-3 DEATH. A creation-class screen in
                        # the world loop is the death screen wearing
                        # the colour signature (Get-DeathVerdict).
                        $verdict = Get-DeathVerdict $kind $true $duelSinceWorld $false
                        if ($verdict -eq 'death') {
                            [void](Snap-Win "$tagA-death" $win -Png)
                            Add-Incident 'minor' 'Character died' ("campaign attempt {0}: a creation-class screen ('{1}') appeared mid-attempt{2} - the run-3 death screen; photographed (PNG), advancing through the game-over flow, then a NEW campaign" -f $attempt, $kind, $(if ($duelSinceWorld) { ' after a duel' } else { '' }))
                            Add-Timeline "campaign attempt $attempt`: character died (screen '$kind')"
                            $adv = Invoke-DeathAdvance -T $T -Win $win -Tag $tagA
                            LogOnly "  death advance returned '$adv'"
                            if ($adv -eq 'world') {
                                Log '  The death advance found the world again - false alarm; the attempt continues.' 'Yellow'
                                Add-Timeline "campaign attempt $attempt`: death suspected but the world came back - attempt continues"
                                $duelSinceWorld = $false
                                continue
                            }
                            $attemptOutcome = 'died'
                            break
                        }
                        Add-Incident 'minor' 'Unexpected creation screen mid-session' "screen '$kind' during the world loop (death verdict '$verdict'); photographed, session pauses here"
                        [void](Snap-Win "$tagA-unexpected-creation-screen" $win)
                        $attemptOutcome = 'hiccup'
                        $script:UnrecoverableHiccups++
                        break
                    }
                    # World (or unclassifiable): snapshot cadence,
                    # save cadence, then one movement leg.
                    if (((Get-Date) - $lastSnap).TotalMinutes -ge 5) {
                        $lastSnap = Get-Date
                        [void](Snap-Win "$tagA-snap-$($script:SaveCount)-$leg" $win)
                        [void](Dump-Tree $T "$tagA-snap-$leg")
                        Send-Key 'F5' '(periodic status snapshot)'
                        Wait-Ms 900
                        [void](Snap-Win "$tagA-status-$leg" $win)
                        Send-Key 'Esc' '(leave status)'
                        Wait-Ms 700
                        [void](Read-WorldStatusOcr $win "$tagA-statusocr-$leg")
                        Add-Timeline "5-minute snapshot at leg $leg (status photographed)"
                    }
                    if (((Get-Date) - $lastSave).TotalMinutes -ge 10) {
                        if (Invoke-MarathonSave -T $T -Win $win -Tag "$tagA-save$($script:SaveCount + 1)") { $lastSave = Get-Date }
                        else { $lastSave = (Get-Date).AddMinutes(-5) }
                        continue
                    }
                    $dir = Get-WaypointLeg $legTry
                    $before = Get-GridFor $win
                    Send-Key $dir "(marathon sweep leg try $legTry)"
                    Wait-Ms 1600
                    Send-Key 'NumPad5' '(stop)'
                    Wait-Ms 600
                    $afterGrid = Get-GridFor $win
                    $d = -1; if ($before -and $afterGrid) { $d = Get-GridDiff $before $afterGrid }
                    $moved = Get-LegCounted $d
                    if ($moved -or ($legTry % 10) -eq 0 -or $d -ge 25) { [void](Snap-Win "$tagA-leg$legTry" $win) }
                    LogOnly "  leg try $legTry ($dir): $(Format-Diff $d) counted=$moved (counted legs: $leg)"
                    if ($moved) { $worldVerified = $true; $leg++ }
                    if ($d -ge 25) {
                        Log '  Big change after a leg - encounter, town or castle, probably. The loop head will classify it.' 'Yellow'
                    } elseif (-not $moved) {
                        LogOnly "  leg try $legTry moved nothing (blocked terrain?) - not counted; next try changes direction"
                    }
                    $legTry++
                    Wait-Ms 400
                }
                if (-not $attemptOutcome) {
                    $attemptOutcome = 'budget'
                    # Final save attempt at a clean budget end (v3).
                    [void](Invoke-MarathonSave -T $T -Win $win -Tag "$tagA-final")
                }
            }
            # Per-attempt stats + the stop decision.
            $sessionLegs += $leg
            $attemptMin = ((Get-Date) - $attemptStart).TotalMinutes
            $encD = $script:EncounterCount - $encBase
            $saveD = $script:SaveCount - $saveBase
            $wonD = $script:DuelOutcomes.won - $outBase.won; $lostD = $script:DuelOutcomes.lost - $outBase.lost
            $endD = $script:DuelOutcomes.ended - $outBase.ended; $abD = $script:DuelOutcomes.aborted - $outBase.aborted
            $paidD = $script:DuelOutcomes.paid - $outBase.paid
            $statLine = ("attempt {0}: {1} - {2:0.0} min, {3} encounters ({4} paid), duels won {5} / lost {6} / ended {7} / aborted {8}, {9} verified saves, {10} legs; deepest progress (proxy - legs/encounters/saves/wins, no wizard count is readable): {10} legs, {3} encounters, {9} saves, {5} wins" -f $attempt, $attemptOutcome, $attemptMin, $encD, $paidD, $wonD, $lostD, $endD, $abD, $saveD, $leg)
            [void]$script:AttemptLog.Add($statLine)
            Add-Timeline "campaign attempt $attempt ended: $attemptOutcome"
            Log "  $statLine" 'Cyan'
            if ($sessionEnd) { break }
            $minutesLeft = ($deadline - (Get-Date)).TotalMinutes
            $stop = Get-SessionStopVerdict $attemptOutcome $attempt $MaxAttempts $minutesLeft $script:UnrecoverableHiccups
            LogOnly "  attempt $attempt outcome '$attemptOutcome' -> stop verdict '$stop' (attempts $attempt/$MaxAttempts, $([int]$minutesLeft) min left, hiccups $($script:UnrecoverableHiccups))"
            if ($stop -eq 'restart') {
                Stop-Tracked -T $T -Tag "$tagA-end" -DialogKeys @('Y')
                $T = $null
                Wait-Ms 1200
                continue
            }
            switch ($stop) {
                'end-victory' { $sessionEnd = @{ Verdict = 'PASS'; Detail = "CAMPAIGN COMPLETE on attempt $attempt - victory text detected and photographed; $sessionLegs legs, $($script:EncounterCount) encounters, $($script:SaveCount) verified saves across $attempt attempt(s)" } }
                'end-budget' { $sessionEnd = @{ Verdict = 'PASS'; Detail = ("time budget reached cleanly after {0} legs, {1} encounters, {2} verified saves over {3} attempt(s) - no unrecoverable hiccup" -f $sessionLegs, $script:EncounterCount, $script:SaveCount, $attempt) } }
                'end-attempts' { $sessionEnd = @{ Verdict = 'UNKNOWN'; Detail = "$attempt campaign attempts used and the campaign was not completed - every death is photographed in the report" } }
                'end-budget-death' { $sessionEnd = @{ Verdict = 'UNKNOWN'; Detail = "the campaign attempt $attempt ended (death or a failed restart) with no session budget left for another attempt" } }
                'end-hiccups' { $sessionEnd = @{ Verdict = 'UNKNOWN'; Detail = 'two unrecoverable hiccups ended the session; see the incident list' } }
                default {
                    if ($attemptOutcome -eq 'crash') { $sessionEnd = @{ Verdict = 'FAIL'; Detail = 'the game window disappeared mid-session (crash or exit); evidence in the report' } }
                    elseif ($attemptOutcome -eq 'loopbreaker') { $sessionEnd = @{ Verdict = 'UNKNOWN'; Detail = 'the encounter loop survived two loop-breakers; photographed - stopping rather than cycling (run 2 cycled 1,453 times)' } }
                    elseif ($attemptOutcome -eq 'stuck') { $sessionEnd = @{ Verdict = 'UNKNOWN'; Detail = 'a campaign duel stalled past its remedies and the one recovery did not restore play; stopping with saves backed up rather than thrashing' } }
                    else { $sessionEnd = @{ Verdict = 'UNKNOWN'; Detail = "attempt $attempt ended with outcome '$attemptOutcome'; see the timeline" } }
                }
            }
            break
        }
    } finally {
        if ($T) { Stop-Tracked -T $T -Tag 'm1-marathon' -DialogKeys @('Y') }
        LogOnly "display after marathon: $(Restore-Display 'after marathon')"
    }
    if ($sessionEnd) { Add-Result 'Marathon' 'Session' $sessionEnd.Verdict $sessionEnd.Detail }
}

function Write-MarathonExtras {
    $lines = @('MARATHON PLAY BOT - TIMELINE, DUELS, INCIDENTS', '')
    $lines += '--- TIMELINE ---'
    if ($script:Timeline.Count -eq 0) { $lines += '(nothing recorded)' } else { foreach ($l in $script:Timeline) { $lines += $l } }
    $lines += ''
    $lines += '--- ENCOUNTERS / DUELS ---'
    if ($script:DuelLog.Count -eq 0) { $lines += '(none)' } else { foreach ($l in $script:DuelLog) { $lines += $l } }
    $lines += ''
    $lines += ''
    $lines += '--- CAMPAIGN ATTEMPTS (v4 relentless: death restarts the campaign) ---'
    if ($script:AttemptLog.Count -eq 0) { $lines += '(no attempt completed)' } else { foreach ($l in $script:AttemptLog) { $lines += $l } }
    $lines += ("Duels this session: won {0}, lost {1}, ended {2}, aborted {3}, exited {4}, stuck {5}; encounters paid {6} (all through the v3 integrity gates - a coin toss is never a win)" -f $script:DuelOutcomes.won, $script:DuelOutcomes.lost, $script:DuelOutcomes.ended, $script:DuelOutcomes.aborted, $script:DuelOutcomes.exited, $script:DuelOutcomes.stuck, $script:DuelOutcomes.paid)
    $lines += ("Deck checks this session: {0} (editor is read-only for the bot - card identities are not exposed; editing is skipped by the no-guess-click rule, the plan discipline is logged at each checkpoint)" -f $script:DeckChecks)
    $lines += ''
    $lines += ("Verified in-world saves this session: {0}" -f $script:SaveCount)
    if ($script:GoldSource -eq 'OCR reading') { $lines += ("Gold: read by OCR from the world status strip during the session (source: OCR reading); final value {0}." -f (Get-GoldDisplay $script:GoldEst)) }
    else { $lines += ("Gold: an ESTIMATE only (OCR never produced a clean status-strip reading this session); final estimate {0}." -f (Get-GoldDisplay $script:GoldEst)) }
    $lines += ''
    $lines += "--- WHAT THE BOT COULDN'T READ/HANDLE (v6 self-diagnosis) ---"
    $lines += ("OCR (Windows engine, self-tested at session start): {0}" -f $script:OcrStatus)
    $lines += ("Story panels dismissed this session: {0}" -f $script:PanelDismissals)
    if ($script:UnknownScreens.Count -eq 0) { $lines += 'Unknown screens: none registered.' } else { $lines += 'Unknown screens (context [tag]: OCR text):'; foreach ($u in $script:UnknownScreens) { $lines += "  $u" } }
    if ($script:UnknownCards.Count -eq 0) { $lines += 'Hand tokens OCR read but not in the card table: none.' } else { $lines += ("Hand tokens OCR read but not in the card table: {0}" -f ((@($script:UnknownCards.Keys) | Sort-Object) -join ', ')) }
    $lines += ("Cast attempts (v6 discipline): {0} attempted, {1} resolved, {2} targeted, {3} CANCELLED as pending casts, {4} land drop(s) refused; pending-cast cancels used as a stall remedy are inside the cancelled count and the cancel total is {5}." -f $script:CastStats.attempted, $script:CastStats.resolved, $script:CastStats.targeted, $script:CastStats.cancelled, $script:CastStats.landRefused, $script:CancelCount)
    if ($script:CastLog.Count -eq 0) { $lines += 'Cast log: no cast attempts were made.' } else { $lines += 'Cast log (card, cost check, outcome):'; foreach ($cl in $script:CastLog) { $lines += "  $cl" } }
    $lines += 'Places: the screenshots are the record; town entry is logged in the timeline when the village signature fired.'
    $lines += ''
    $lines += '--- INCIDENTS (graded: crash / softlock / visual / minor) ---'
    if ($script:Incidents.Count -eq 0) { $lines += '(none - no anomaly was observed)' } else { foreach ($l in $script:Incidents) { $lines += $l } }
    Save-Text 'playthrough-timeline.txt' $lines
}

function Restore-Ini {
    if (-not $script:IniRestore) { return }
    try {
        [System.IO.File]::WriteAllBytes($script:IniRestore.Path, $script:IniRestore.Bytes)
        $ok = ((Get-Sha256 $script:IniRestore.Path) -eq $script:IniRestore.Hash)
        LogOnly "ini restored to its exact original bytes: $ok"
        if (-not $ok) { Log '  !! The restoration ini did not verify after restore; the original is in the report backup.' 'Red' }
    } catch { Log "  !! Ini restore failed: $($_.Exception.Message) (original in report backup)" 'Red' }
    $script:IniRestore = $null
    try { Remove-Item Env:\MTGFIX_DUEL_ASPECT -ErrorAction SilentlyContinue } catch { }
}
function Invoke-DuelAspectAB {
    # Product fix in parallel with this script: duel_aspect=4x3 (default) vs
    # fill, in mtg-restoration.ini. If the shipped ini carries the knob -
    # live or commented - photograph the shell in the OTHER setting for one
    # short launch, then put the exact original bytes back. If it is not
    # there, skip gracefully: the main duel launch still proves the actual
    # window aspect from its rect, which is the number that matters.
    $ini = Join-Path $script:LauncherDir 'mtg-restoration.ini'
    if (-not (Test-Path -LiteralPath $ini)) {
        Add-Result 'Duel' 'duel_aspect A/B' 'SKIPPED' 'no mtg-restoration.ini next to the launcher'
        return
    }
    $lines = @(Get-Content -LiteralPath $ini -ErrorAction SilentlyContinue)
    $info = Get-IniKeyInfo -Lines $lines -Key 'duel_aspect'
    if (-not $info.Found) {
        Add-Result 'Duel' 'duel_aspect A/B' 'SKIPPED' 'the shipped ini has no duel_aspect knob (checked live and commented); main duel rect still proves the aspect'
        return
    }
    $current = $info.Value.ToLower()
    if ($info.Commented -or -not $current) { $current = '4x3 (commented/absent value, product default)' }
    $other = 'fill'; if ($current -match 'fill') { $other = '4x3' }
    Log "  duel_aspect is in the ini (current: $current). One short shell launch at duel_aspect=$other for the A/B pair."
    $bytes = [System.IO.File]::ReadAllBytes($ini)
    try { Copy-Item -LiteralPath $ini -Destination (Join-Path $script:BackupDir 'mtg-restoration.ini.original') -Force } catch { }
    $script:IniRestore = @{ Path = $ini; Bytes = $bytes; Hash = (Get-Sha256 $ini) }
    $T = $null
    try {
        $new = Set-IniKeyText -Lines $lines -Key 'duel_aspect' -Value $other
        $new | Out-File -LiteralPath $ini -Encoding ASCII
        $env:MTGFIX_DUEL_ASPECT = $other    # belt and braces; cleared on restore
        $r = Start-Game -Target 'duel' -Mode 'windowed' -Tag 'p4-duel-ab' -ExpectClass 'MAGICGAME_MagicShellClass' -CapSec 20
        $T = $r.T
        if ($r.Win) {
            [void](Dump-Tree $T "p4-shell-duel-aspect-$other")
            [void](Snap-Win "p4-shell-duel-aspect-$other" $r.Win)
            [void](Snap-Screen "p4-shell-duel-aspect-$other-screen")
            Add-Result 'Duel' 'duel_aspect A/B' 'PASS' ("duel_aspect={0}: {1}x{2} at ({3},{4}), {5}; compare with the main duel shell shot (current setting: {6})" -f `
                $other, $r.Win.W, $r.Win.H, $r.Win.X, $r.Win.Y, (Get-AspectVerdict $r.Win.W $r.Win.H), $current)
        } else {
            Add-Result 'Duel' 'duel_aspect A/B' 'UNKNOWN' "shell did not come up at duel_aspect=$other inside the cap"
        }
    } finally {
        if ($T) { Stop-Tracked -T $T -Tag 'p4-duel-ab' -DialogKeys @('N', 'Esc') }
        Restore-Ini
        LogOnly "display after duel A/B: $(Restore-Display 'after duel A/B')"
    }
}
function Invoke-DuelPhase {
    Banner 'Phase 4 - duel: shell, Solo Duel, a passive game against the AI'
    Invoke-DuelAspectAB
    Check-Point 'duel main launch'
    $r = Start-Game -Target 'duel' -Mode 'windowed' -Tag 'p4-duel' -ExpectClass 'MAGICGAME_MagicShellClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Duel' 'Launch shell' 'FAIL' 'no shell window; see launcher output and screenshots'
            return
        }
        $win = $r.Win
        Add-Result 'Duel' 'Launch shell' 'PASS' ("{0}x{1} at ({2},{3}), {4} - the ACTUAL rect, whatever the ini says; all clicks below are fractions of it" -f `
            $win.W, $win.H, $win.X, $win.Y, (Get-AspectVerdict $win.W $win.H))
        [void](Dump-Tree $T 'p4-shell')
        $shell = Snap-Win 'p4-shell' $win
        [void](Snap-Screen 'p4-shell-screen')

        # Duel sphere. Fractions measured on the stretched Dec 11 window;
        # forensics notes they stay valid if the window is clamped to 4:3,
        # because the art stretches uniformly.
        Check-Point 'duel sphere'
        [void](Click-Frac $win 0.155 0.164 'Duel sphere (measured)')
        $shot = Step-Shot $win 'p4-duel-activities' $shell.Grid 900
        $flat = Dump-Tree $T 'p4-duel-activities'
        $d = -1; if ($shot) { $d = Get-GridDiff $shell.Grid $shot.Grid }
        Add-Result 'Duel' 'Duel sphere' $(if ($d -ge 0.5) { 'PASS' } else { 'UNKNOWN' }) `
            ("activity list {0}; child texts are in the tree dump" -f (Format-Diff $d))

        # Solo Duel: child text first, then the topmost visible activity row,
        # then an estimated fraction. NEVER anything that says opponent,
        # network or multiplayer.
        Check-Point 'solo duel'
        $prev = $shot
        $solo = Find-ChildByText $flat '(?i)solo' $win '(?i)opponent|network|multi'
        if ($solo) {
            Log "  A child window says ""$($solo.Title)"" - deterministic."
            [void](Ensure-Foreground $win)
            [void](Click-WinCentre $solo 'Solo Duel (child text)')
        } else {
            $w = Update-Win $win
            $rows = @(Get-VisibleButtons $flat $win | Where-Object {
                $_.X -gt ($w.X + $w.W * 0.18) -and $_.H -le 90 -and $_.W -ge 60 } | Sort-Object Y, X)
            if ($rows.Count -gt 0) {
                LogOnly "  activity rows found: $(($rows | ForEach-Object { '[' + $_.Title + '] ' + $_.W + 'x' + $_.H + ' at ' + $_.X + ',' + $_.Y }) -join ' ; ')"
                [void](Ensure-Foreground $win)
                [void](Click-WinCentre $rows[0] 'topmost activity row (Solo Duel listed first, estimated)')
            } else {
                [void](Click-Frac $win 0.55 0.15 'first activity row (ESTIMATED - no child rows found)')
            }
        }
        $shot = Step-Shot $win 'p4-solo-duel-options' $prev.Grid 1000
        $flat = Dump-Tree $T 'p4-solo-duel-options'
        $d = -1; if ($shot) { $d = Get-GridDiff $prev.Grid $shot.Grid }
        Add-Result 'Duel' 'Solo Duel selected' $(if ($d -ge 0.5) { 'PASS' } else { 'UNKNOWN' }) `
            ("options panel {0}; photograph and tree say what we actually selected" -f (Format-Diff $d))

        # Start Match - RUN 2, DETERMINISTIC. Run 1's forensics: the real
        # "Start &match" BUTTON (357x91, found by child text) DID start a
        # match. What follows is a fixed sequence, none of it a deck picker:
        #   1. a versus splash window ("player vs. Sienetta", decks named
        #      in its statics) - auto-advances in seconds, shell DISABLED
        #      behind it;
        #   2. the duel table, top-level class MAGICGAME_MainClass;
        #   3. on the table, a modal #32770 "Start of Duel" dialog holding
        #      an MCIWndClass VIDEO (the coin toss) - both hands stay at
        #      (0) until it finishes or is dismissed.
        # Run 1 called step 3 a deck picker, Esc'd, and never dealt a hand.
        # Run 2 waited out the video but scored the ANTE dialog (step 4,
        # below) as UNKNOWN - the hand was already dealt behind it.
        # Run 3 knows the whole sequence:
        #   4. the ante/mulligan dialog: "You will take the first turn",
        #      ante cards face up, and a visible "&Start the duel" button.
        #      Click it, by its child text. No Esc anywhere in this flow.
        # RUN 4 (FORENSICS-RUN3.md SS5): step 4 has a sibling. When the
        # OPPONENT wins the toss, a RESULT dialog comes first ("<name>
        # won the toss / and has chosen to draw first.", choice buttons
        # hidden, hands still (0)); run 3 called it "unexpected" and
        # stopped a duel that was seconds from dealing. The dialog
        # dispatch below classifies all three kinds by child statics.
        Check-Point 'start match'
        $startBtn = Find-ChildByText $flat '(?i)start' $win '(?i)opponent|network|multi|gauntlet'
        if (-not $startBtn) {
            [void](Snap-Win 'p4-start-no-button' $win)
            [void](Dump-Tree $T 'p4-start-no-button')
            Add-Result 'Duel' 'Start Match' 'UNKNOWN' 'no child button says Start on the options panel this time; panel photographed and treed'
            return
        }
        Log "  Start button: ""$($startBtn.Title)"" $($startBtn.W)x$($startBtn.H) at ($($startBtn.X),$($startBtn.Y)) - clicking it once, then waiting the sequence out."
        $shellWin = $win
        [void](Ensure-Foreground $win)
        [void](Click-WinCentre $startBtn 'Start Match (the real BUTTON, by its text)')

        $tableWin = $null; $versusInfo = ''; $versusSince = $null; $versusClicked = $false
        $videoSince = $null; $videoClicked = $false; $videoKeyed = 0; $videoGoneAt = $null
        $anteSeen = $false
        $tossSeen = $false; $tossSince = $null; $tossClicked = $false; $tossKeyed = 0
        $choiceSeen = $false; $choiceSince = $null; $choiceClicks = 0; $choiceKeyed = $false
        $handN = -1; $seqDetail = ''
        # Run 5: 60s -> 90s. The toss-choice dialog sits AFTER the coin
        # video in the sequence, and answering it plus the ante dialog
        # that follows needs the extra room; the phase clock (Check-Point)
        # still caps the whole duel phase as before.
        $deadline = (Get-Date).AddSeconds(90)
        $poll = 0
        while ((Get-Date) -lt $deadline) {
            Check-Point 'start match sequence'
            $poll++
            Wait-Ms 1200
            Update-Tracked $T
            $flat2 = Dump-Tree $T "p4-seq-$poll"
            if (-not $tableWin) {
                $main = @($flat2 | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible }) | Select-Object -First 1
                if ($main) {
                    $tableWin = $main.Win
                    Log "  Duel table is up: MAGICGAME_MainClass $($tableWin.W)x$($tableWin.H) at ($($tableWin.X),$($tableWin.Y))." 'Green'
                    [void](Snap-Win 'p4-duel-table-first' $tableWin)
                }
            }
            if (-not $tableWin) {
                # Versus splash: a Static that says exactly "vs.".
                $vs = @($flat2 | Where-Object { $_.Win.Title -eq 'vs.' }) | Select-Object -First 1
                if ($vs) {
                    if (-not $versusSince) {
                        $versusSince = Get-Date
                        $versusInfo = (@($flat2 | Where-Object { $_.Win.Title } | ForEach-Object { $_.Win.Title }) -join ' | ')
                        [void](Snap-Screen 'p4-versus-splash')
                        Log "  Versus splash up ($versusInfo). Waiting for it to advance by itself."
                    } elseif (((Get-Date) - $versusSince).TotalSeconds -gt 4 -and -not $versusClicked) {
                        $top = @($flat2 | Where-Object { -not $_.IsChild -and $_.Win.Visible -and $_.Win.Pid -eq $shellWin.Pid -and
                                 [int64]$_.Win.Hwnd -ne [int64]$shellWin.Hwnd -and $_.Win.ClassName -ne '#32770' } |
                                 Sort-Object { $_.Win.W * $_.Win.H } -Descending) | Select-Object -First 1
                        if ($top) { [void](Click-WinCentre $top.Win 'versus splash still up after 4s - click to advance'); $versusClicked = $true }
                    }
                    continue
                }
            }
            # Dialogs on the table. Run 2 proved the VIDEO (#32770 with
            # a "Start of Duel" static and an MCI window) and the ANTE
            # dialog (run-2 tree 029: "You will take the first turn",
            # both ante cards, a VISIBLE "&Start the duel" button, hands
            # already dealt (7) behind it). RUN 3 added a third kind
            # (FORENSICS-RUN3.md SS5, tree 032): the coin-toss RESULT
            # dialog - "Sienetta won the toss" / "and has chosen to draw
            # first.", its Play/Draw buttons HIDDEN, hands still (0).
            # Which post-video dialog appears depends on who won the
            # toss. Run 4 classifies by child statics (Get-DuelDialogKind,
            # self-tested) and handles each kind on its own terms -
            # never by Esc.
            $dlg = @($flat2 | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq '#32770' -and $_.Win.Visible }) | Select-Object -First 1
            if ($dlg) {
                $dlgKids = @($flat2 | Where-Object { $_.IsChild -and [int64]$_.Win.Parent -eq [int64]$dlg.Win.Hwnd })
                $dlgTitles = @($dlgKids | ForEach-Object { $_.Win.Title } | Where-Object { $_ })
                $dlgBtns = @($dlgKids | Where-Object { $_.Win.Visible -and $_.Win.ClassName -eq 'Button' } | ForEach-Object { $_.Win.Title } | Where-Object { $_ })
                $kind = Get-DuelDialogKind $dlgTitles $dlgBtns
                LogOnly "  duel dialog kind: $kind (statics: $($dlgTitles -join ' | '); visible buttons: $($dlgBtns -join ' | '))"
                if ($kind -eq 'ante') {
                    $startDuelBtn = Find-ChildByText $flat2 '(?i)start the duel' $dlg.Win
                    if ($startDuelBtn) {
                        if (-not $anteSeen) {
                            $anteSeen = $true
                            [void](Snap-Screen 'p4-ante-dialog')
                            Log '  Ante/mulligan dialog is up (run-2 tree 029 identified it): both hands already dealt; clicking "&Start the duel".'
                        }
                        [void](Ensure-Foreground $win)
                        [void](Click-WinCentre $startDuelBtn 'Start the duel (the ante dialog''s real BUTTON, by its text)')
                        Wait-Ms 1500
                        continue
                    }
                    # Ante statics but the button is not up yet: give it
                    # one poll cycle rather than calling it unexpected.
                    Log '  Ante dialog statics seen but its button is not visible yet; waiting one cycle.'
                    continue
                }
                if ($kind -eq 'toss-result') {
                    # Informational: the opponent won the toss and has
                    # already chosen. Nothing to pick - dismiss it and
                    # let the deal/ante follow. Click its centre first,
                    # then Enter, then Space, staggered; if it survives
                    # all three it is photographed and scored, not Esc'd.
                    if (-not $tossSeen) {
                        $tossSeen = $true; $tossSince = Get-Date
                        [void](Snap-Screen 'p4-toss-result')
                        Log '  Coin-toss RESULT dialog is up (run-3 tree 032): the opponent won and chose; dismissing it (click, then Enter, then Space).'
                    }
                    $age = ((Get-Date) - $tossSince).TotalSeconds
                    if (-not $tossClicked) {
                        [void](Click-WinCentre $dlg.Win 'toss-result dialog - click to dismiss')
                        $tossClicked = $true
                    } elseif ($age -gt 6 -and $tossKeyed -eq 0) {
                        Send-Key 'Enter' '(toss-result still up after 6s)'; $tossKeyed = 1
                    } elseif ($age -gt 12 -and $tossKeyed -eq 1) {
                        Send-Key 'Space' '(toss-result still up after 12s)'; $tossKeyed = 2
                    } elseif ($age -gt 20) {
                        [void](Snap-Screen 'p4-toss-result-stuck')
                        Add-Result 'Duel' 'Start Match' 'UNKNOWN' 'the coin-toss result dialog survived a click, Enter and Space over 20s; photographed (p4-toss-result-stuck), deliberately not Esc''d blind'
                        return
                    }
                    Wait-Ms 1200
                    continue
                }
                if ($kind -eq 'toss-choice') {
                    # RUN 5: the player won the toss and the game is
                    # ASKING: "Play first" / "Draw first" are real,
                    # visible buttons (run 4 tree 041). Run 4 scored
                    # this 'unknown' and stopped a duel that only
                    # needed one click. Click "Play first" by its child
                    # text (playing first is the passive duel's best
                    # case: the AI's turns interleave with our Enters).
                    # After it closes the loop continues - the ante
                    # dialog (player-first form, run 2) or the deal
                    # follows. One re-click, then Enter, then give up
                    # photographed; never Esc.
                    if (-not $choiceSeen) {
                        $choiceSeen = $true; $choiceSince = Get-Date
                        [void](Snap-Screen 'p4-toss-choice')
                        Log '  Coin-toss CHOICE dialog is up (run 4 tree 041): the player won; clicking "Play first", its real BUTTON, by text.'
                    }
                    $playBtn = Find-ChildByText $flat2 '(?i)play first' $dlg.Win
                    $age = ((Get-Date) - $choiceSince).TotalSeconds
                    if ($playBtn -and $choiceClicks -eq 0) {
                        [void](Ensure-Foreground $win)
                        [void](Click-WinCentre $playBtn 'Play first (the toss-choice dialog''s real BUTTON, by its text)')
                        $choiceClicks = 1
                    } elseif ($playBtn -and $age -gt 7 -and $choiceClicks -eq 1) {
                        [void](Click-WinCentre $playBtn 'Play first still up after 7s - one re-click')
                        $choiceClicks = 2
                    } elseif ($age -gt 14 -and -not $choiceKeyed) {
                        Send-Key 'Enter' '(toss-choice still up after 14s - Enter for the default button)'; $choiceKeyed = $true
                    } elseif ($age -gt 24) {
                        [void](Snap-Screen 'p4-toss-choice-stuck')
                        Add-Result 'Duel' 'Start Match' 'UNKNOWN' 'the coin-toss choice dialog survived two "Play first" clicks and Enter over 24s; photographed (p4-toss-choice-stuck), deliberately not Esc''d blind'
                        return
                    }
                    Wait-Ms 1200
                    continue
                }
                $hasStart = ($kind -eq 'video')
                if ($hasStart) {
                    if (-not $videoSince) {
                        $videoSince = Get-Date
                        [void](Snap-Screen 'p4-coin-video')
                        Log '  "Start of Duel" coin-toss video dialog is up. Waiting for it to finish by itself (the ante dialog follows it).'
                    }
                    $age = ((Get-Date) - $videoSince).TotalSeconds
                    if ($age -gt 12 -and -not $videoClicked) {
                        $mci = @($flat2 | Where-Object { $_.Win.ClassName -eq 'MCIWndClass' }) | Select-Object -First 1
                        if ($mci) { [void](Click-WinCentre $mci.Win 'coin video still up after 12s - click the video window'); $videoClicked = $true }
                    } elseif ($age -gt 20 -and $videoKeyed -eq 0) {
                        Send-Key 'Enter' '(coin video still up after 20s)'; $videoKeyed = 1
                    } elseif ($age -gt 28 -and $videoKeyed -eq 1) {
                        Send-Key 'Space' '(coin video still up after 28s)'; $videoKeyed = 2
                    }
                    continue
                }
                [void](Snap-Screen 'p4-unexpected-dialog')
                [void](Dump-Tree $T 'p4-unexpected-dialog')
                Add-Result 'Duel' 'Start Match' 'UNKNOWN' ("a #32770 dialog classified 'unknown' opened in the start sequence (statics: {0}); photographed (p4-unexpected-dialog), deliberately not Esc'd blind" -f ($dlgTitles -join ' | '))
                return
            }
            if ($videoSince -and -not $videoGoneAt) { $videoGoneAt = Get-Date; Log '  Coin-toss video dialog is gone.' }
            # Opening hand: the HandClass titles carry the card counts.
            $hand = @($flat2 | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
            if ($hand -and $hand.Win.Title -match '\((\d+)\)') { $handN = [int]$Matches[1] }
            if ($tableWin -and $handN -ge 1) { $seqDetail = 'hand dealt'; break }
            if ($tableWin -and $videoGoneAt -and ((Get-Date) - $videoGoneAt).TotalSeconds -gt 12) { $seqDetail = 'video gone 12s+, hand still not dealt'; break }
            if ($tableWin -and -not $videoSince -and $poll -ge 10) { $seqDetail = 'table up, no video dialog ever seen'; break }
        }
        if (-not $tableWin) {
            [void](Snap-Screen 'p4-start-sequence-stuck')
            Add-Result 'Duel' 'Start Match' 'UNKNOWN' ("clicked the real Start button but no MAGICGAME_MainClass appeared inside 60s (versus seen: {0}); sequence trees p4-seq-* are the evidence" -f $(if ($versusSince) { 'yes' } else { 'no' }))
            return
        }
        Add-Result 'Duel' 'Start Match' 'PASS' ("Start button clicked once; versus splash ({0}); duel table MAGICGAME_MainClass reached; coin video {1}; toss-choice dialog {2}; toss-result dialog {3}; ante dialog {4}" -f `
            $(if ($versusInfo) { $versusInfo } else { 'not photographed - advanced too fast' }),
            $(if ($videoSince) { 'seen and waited out' } else { 'not seen' }),
            $(if ($choiceSeen) { 'seen and answered via its "Play first" button' } else { 'not seen (opponent took the first turn, or it advanced too fast)' }),
            $(if ($tossSeen) { 'seen and dismissed' } else { 'not seen' }),
            $(if ($anteSeen) { 'seen and started via its "&Start the duel" button' } else { 'not seen' }))
        if ($handN -ge 7) {
            Add-Result 'Duel' 'Coin toss / opening hand' 'PASS' ("opening hand dealt: ""Your hand ({0})"" in the window tree" -f $handN)
        } elseif ($handN -ge 0) {
            Add-Result 'Duel' 'Coin toss / opening hand' 'UNKNOWN' ("hand window reads ""Your hand ({0})"" - dealt short or mid-mulligan; table photographs decide ({1})" -f $handN, $seqDetail)
        } else {
            Add-Result 'Duel' 'Coin toss / opening hand' 'UNKNOWN' ("no ""Your hand (N)"" title found ({0}); the table shot says where we are" -f $seqDetail)
        }
        # From here the passive duel drives the TABLE window, not the shell
        # (the shell sits disabled behind it for the whole match).
        $win = Update-Win $tableWin
        if (-not $win) { $win = $tableWin }
        [void](Snap-Win 'p4-duel-table' $win)
        [void](Dump-Tree $T 'p4-duel-table')

        # The passive duel. Enter every ~800 ms, capped by count AND by the
        # phase clock. A stall (3 Enters, no change) is usually discard or a
        # required choice: click a hand card, Esc to cancel if it was a cast,
        # carry on. Remedies capped; photographs every 15 Enters and on
        # wholesale changes, not every beat.
        Check-Point 'passive duel'
        $enters = 0; $changed = 0; $stalls = 0; $remedies = 0; $quiet = 0
        $prevGrid = Get-GridFor $win
        $duelEnd = (Get-Date).AddSeconds([Math]::Min(210, [Math]::Max(20, (Get-PhaseSecondsLeft) - 25)))
        $handFracs = @(@(0.50,0.84), @(0.36,0.84), @(0.64,0.84), @(0.50,0.72), @(0.28,0.84), @(0.72,0.84))
        while ($enters -lt 180 -and (Get-Date) -lt $duelEnd) {
            if (@(Get-AliveTracked $T).Count -eq 0) { break }
            Send-Key 'Enter'
            $enters++
            Wait-Ms 800
            $now = Get-GridFor $win
            if ($null -eq $now) { break }
            $d = Get-GridDiff $prevGrid $now
            if ($d -ge 0.5) { $changed++; $quiet = 0 } else { $quiet++ }
            if ($d -ge 12) {
                [void](Snap-Win "p4-duel-wholesale-e$enters" $win)
                # Duel over = the table window is GONE (run 2 drives the
                # table, not the shell; run 1 compared grids against the
                # shell, which cannot work now the windows are distinct).
                $flatW = Dump-Tree $T "p4-duel-wholesale-e$enters"
                $mainAlive = @($flatW | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible }).Count -gt 0
                if (-not $mainAlive) {
                    Log '  The duel table window is gone - the duel ended.'
                    $prevGrid = $now
                    break
                }
            }
            if ($enters % 15 -eq 0) {
                [void](Snap-Win "p4-duel-e$enters" $win)
                Log ("  Duel: {0} Enters, {1} changed the screen, {2} stall remedies so far." -f $enters, $changed, $remedies)
                if ($enters % 45 -eq 0) {
                    # Run 5: a tree every 45 Enters pins the hand counts
                    # ("Your hand (N)") over time - the life totals are
                    # canvas-drawn, so the periodic screenshots above are
                    # their evidence; the trees pin the hand sizes.
                    $flatE = Dump-Tree $T "p4-duel-e$enters"
                    $hNow = @($flatE | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' } | ForEach-Object { $_.Win.Title }) -join ' ; '
                    LogOnly "  duel hands at Enter $enters`: $hNow"
                }
                Check-Point 'passive duel loop'
            }
            if ($quiet -ge 3) {
                $stalls++
                if ($remedies -ge 8) {
                    Log '  Stalled for good after 8 remedies - photographing the position and stopping the duel here.' 'Yellow'
                    break
                }
                $remedies++; $quiet = 0
                [void](Snap-Win "p4-duel-stall-$remedies" $win)
                $flat = Dump-Tree $T "p4-duel-stall-$remedies"
                # The REAL hand window first (run 1's trees: class
                # MAGICGAME_HandClass, title "Your hand (N)"); the generic
                # lower-window heuristic is only the fallback.
                $w = Update-Win $win
                $hand = @($flat | Where-Object {
                    $_.Win.Visible -and $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Title -match '^Your hand' } |
                    Select-Object -First 1)
                if (-not $hand) {
                    $hand = @($flat | Where-Object {
                        $_.Win.Visible -and $_.Win.Pid -eq $w.Pid -and [int64]$_.Win.Hwnd -ne [int64]$w.Hwnd -and
                        $_.Win.W -ge 150 -and $_.Win.H -ge 70 -and ($_.Win.Y - $w.Y) -gt ($w.H * 0.45) -and
                        $_.Win.ClassName -notin @('BUTTON', 'STATIC', 'SCROLLBAR') } |
                        Sort-Object { $_.Win.W * $_.Win.H } -Descending | Select-Object -First 1)
                }
                if ($hand) {
                    $h = Update-Win $hand.Win
                    $fx = @(0.5, 0.3, 0.7, 0.5, 0.2, 0.8, 0.5, 0.4)[$remedies - 1]
                    $p = Get-FracPoint -X $h.X -Y $h.Y -W $h.W -H $h.H -Fx $fx -Fy 0.5
                    Invoke-ClickAt -X $p.X -Y $p.Y -Why "stall remedy $remedies`: a card in the real hand window [$($h.ClassName)] (discard, probably)"
                } else {
                    $f = $handFracs[($remedies - 1) % $handFracs.Count]
                    [void](Click-Frac $win $f[0] $f[1] "stall remedy $remedies`: ESTIMATED hand card, lower territory")
                }
                Wait-Ms 700
                Send-Key 'Esc' '(Cancel - backs out if that click started casting instead of discarding)'
                Wait-Ms 500
                [void](Snap-Win "p4-duel-stall-$remedies-after" $win)
                $now = Get-GridFor $win
            }
            if ($null -ne $now) { $prevGrid = $now }
        }
        [void](Snap-Win 'p4-duel-end' $win)
        [void](Dump-Tree $T 'p4-duel-end')
        if ($changed -ge 10) {
            Add-Result 'Duel' 'Passive duel vs the AI' 'PASS' ("{0} Enters, {1} visibly advanced the game, {2} stall(s), {3} discard remedies; losing was the plan and the photographs show the game" -f $enters, $changed, $stalls, $remedies)
        } elseif ($changed -gt 0) {
            Add-Result 'Duel' 'Passive duel vs the AI' 'UNKNOWN' ("only {0} of {1} Enters changed anything; {2} stalls - the table photographs say what we were actually in" -f $changed, $enters, $stalls)
        } else {
            Add-Result 'Duel' 'Passive duel vs the AI' 'UNKNOWN' ("{0} Enters changed nothing measurable - we may never have reached the table" -f $enters)
        }
        # Result dismissal, gently: Enter, then an OK-ish button. If a new
        # coin toss starts anyway, the close ladder below is the exit.
        Send-Key 'Enter' '(result OK, if there is one)'
        Wait-Ms 900
        [void](Snap-Win 'p4-duel-after-result-enter' $win)
    } finally {
        Stop-Tracked -T $T -Tag 'p4-duel' -DialogKeys @('N', 'Esc')
        LogOnly "display after duel: $(Restore-Display 'after duel')"
        try {
            $diff = Compare-Snapshots $script:SnapshotBefore (Get-FolderSnapshot $script:GameDir) $script:GameDir
            Save-Text 'game-folder-diff-after-duel.txt' $diff.Lines
        } catch { }
    }
}

# ---------------------------------------------------------------------------
# Phase 5 - the crash test. Fullscreen campaign really switches the desktop
# to 1024x768; Dec 11 the GAME restored itself, so the launcher's own
# restore path - the one that matters when the game crashes - has never
# executed. Kill the tracked game process only, watch what the launcher
# does, and restore it ourselves in the finally regardless.
# ---------------------------------------------------------------------------
function Invoke-FullscreenKillPhase {
    Banner 'Phase 5 - fullscreen, then the game is killed on purpose'
    Log '  The screen will switch to 1024x768 and back. That is the test.'
    $r = Start-Game -Target 'campaign' -Mode 'fullscreen' -Tag 'p5-fullscreen' -ExpectClass 'ShandalarMainClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Fullscreen' 'Launch' 'FAIL' 'no fullscreen Shandalar window; displays checked in cleanup either way'
            return
        }
        $win = $r.Win
        [void](Dump-Tree $T 'p5-fullscreen-menu')
        [void](Snap-Win 'p5-fullscreen-menu' $win)
        [void](Snap-Screen 'p5-fullscreen-screen-fresh-mode-read')
        $during = Get-DisplayTextNow
        $switched = (@(Get-DisplayDifferences).Count -gt 0)
        Add-Result 'Fullscreen' 'Launch + mode switch' $(if ($switched) { 'PASS' } else { 'UNKNOWN' }) `
            ("window {0}x{1} at ({2},{3}); displays during: {4}{5}" -f $win.W, $win.H, $win.X, $win.Y, $during,
             $(if ($switched) { '' } else { ' - NO mode switch detected, so the kill below proves less' }))

        $game = @(@(Get-AliveTracked $T) | Where-Object { $_.Id -eq $win.Pid }) | Select-Object -First 1
        if (-not $game) { $game = @(Get-AliveTracked $T) | Select-Object -First 1 }
        if (-not $game) {
            Add-Result 'Fullscreen' 'Kill the game, launcher restores' 'UNKNOWN' 'no live tracked game process to kill'
            return
        }
        Log ("  Killing {0}.exe (pid {1}) ONLY - not the launcher. This is the crash case." -f $game.ProcessName, $game.Id) 'Yellow'
        $t0 = Get-Date
        try { Stop-Process -Id $game.Id -Force -ErrorAction Stop } catch {
            Add-Result 'Fullscreen' 'Kill the game, launcher restores' 'UNKNOWN' "could not kill the tracked game: $($_.Exception.Message)"
            return
        }
        # Watch, do not help: up to 20s for the launcher to notice, restore
        # and exit by itself.
        $launcherGone = $false
        $end = (Get-Date).AddSeconds(20)
        while ((Get-Date) -lt $end) {
            try { $T.Launcher.Refresh(); if ($T.Launcher.HasExited) { $launcherGone = $true; break } } catch { break }
            Start-Sleep -Milliseconds 400
        }
        $secs = [Math]::Round(((Get-Date) - $t0).TotalSeconds, 1)
        $diffs = @(Get-DisplayDifferences)
        $code = $null; try { $T.Launcher.Refresh(); if ($T.Launcher.HasExited) { $code = $T.Launcher.ExitCode } } catch { }
        LogOnly "  after kill: launcher gone=$launcherGone in ${secs}s, $(Format-ExitCode $code 'launcher'); displays: $(Get-DisplayTextNow)"
        if ($diffs.Count -eq 0 -and $switched) {
            Add-Result 'Fullscreen' 'Kill the game, launcher restores' 'PASS' `
                ("displays back to the recorded configuration with NO harness help, launcher {0} in {1}s ({2}). The crash case works." -f `
                 $(if ($launcherGone) { 'exited by itself' } else { 'still running' }), $secs, (Format-ExitCode $code 'launcher'))
        } elseif ($diffs.Count -eq 0) {
            Add-Result 'Fullscreen' 'Kill the game, launcher restores' 'UNKNOWN' `
                'displays are correct, but no mode switch was detected before the kill, so there was nothing to restore'
        } else {
            Add-Result 'Fullscreen' 'Kill the game, launcher restores' 'FAIL' `
                ("{0}s after the kill the displays were still wrong ({1}); launcher {2}. The harness restores them now, but this needs fixing in the launcher." -f `
                 $secs, ($diffs -join ' ; '), (Format-ExitCode $code 'launcher'))
        }
        [void](Snap-Screen 'p5-after-kill')
    } finally {
        # Bounded and unconditional: whatever the launcher did or did not do,
        # The desktop ends this phase as it started the run.
        Stop-Tracked -T $T -Tag 'p5-fullscreen' -DialogKeys @('Y', 'Esc')
        $disp = Restore-Display 'after fullscreen kill test'
        LogOnly "display after fullscreen kill test (harness backstop): $disp"
        if ($disp -eq 'failed') {
            Add-Result 'Fullscreen' 'Harness display backstop' 'FAIL' 'see the red manual-fix lines in the log'
        }
    }
}

# ---------------------------------------------------------------------------
# Evidence, summary, zip
# ---------------------------------------------------------------------------
function Copy-Evidence {
    param($Diff)
    $logSources = @((Join-Path $script:LauncherDir 'logs'),
                    (Join-Path $env:TEMP 'mtg-restoration-logs'),
                    (Join-Path $script:GameDir 'logs'))
    $n = 0; $copiedLogs = @()
    foreach ($src in $logSources) {
        if (-not (Test-Path -LiteralPath $src)) { LogOnly "no log folder at $src"; continue }
        $n++
        $dest = Join-Path $script:Report ("launcher-logs-{0}" -f $n)
        try {
            New-Item -ItemType Directory -Path $dest -Force | Out-Null
            $files = @(Get-ChildItem -LiteralPath $src -Recurse -File -ErrorAction SilentlyContinue)
            $listing = @("Copied from: $src",
                         'Only .log/.txt files modified since this run started; the rest is listed, not taken.', '')
            $listing += @($files | ForEach-Object { "{0}  {1} bytes  {2}" -f $_.FullName, $_.Length, $_.LastWriteTime })
            Save-Text ("launcher-logs-{0}\_where-these-came-from.txt" -f $n) $listing
            foreach ($f in $files) {
                if ($f.Extension -in @('.log', '.txt') -and $f.LastWriteTime -ge $script:RunStart.AddMinutes(-5) -and $f.Length -lt 50MB) {
                    Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dest $f.Name) -Force -ErrorAction SilentlyContinue
                    $copiedLogs += (Join-Path $dest $f.Name)
                }
            }
            Log "  Logs copied from $src"
        } catch { LogOnly "log copy from $src failed: $($_.Exception.Message)" }
    }
    if ($n -eq 0) {
        Log '  No launcher log folder found anywhere we looked. That is itself a finding.' 'Yellow'
        Save-Text 'launcher-logs-MISSING.txt' 'No logs\ next to the launcher, none in %TEMP%\mtg-restoration-logs, none in the game folder.'
    }
    # The card-art question, answered from the logs rather than left as
    # homework: every scaler/cardart line, per process log. Deck proved the
    # buffer Dec 11; duel card art was the unexercised one.
    $art = @('Card-art scaler lines pulled from this run''s mtgfix logs.',
             'Deck proved the 32 MiB buffer on Dec 11 (9 calls, largest need 387,260).',
             'The question this run adds: did the DUEL make scaler calls, and how big?', '')
    $anyArt = $false
    foreach ($log in $copiedLogs) {
        try {
            $hits = @(Select-String -LiteralPath $log -Pattern 'cardart|scaler|card-art' -ErrorAction SilentlyContinue)
            $art += "=== $(Split-Path -Leaf $log): $($hits.Count) line(s) ==="
            foreach ($h in @($hits | Select-Object -First 60)) { $art += $h.Line; $anyArt = $true }
            if ($hits.Count -gt 60) { $art += "  ... and $($hits.Count - 60) more in the log itself" }
            $art += ''
        } catch { }
    }
    if ($copiedLogs.Count -eq 0) { $art += '(no logs were copied, so this cannot be answered from the report)' }
    elseif (-not $anyArt) { $art += '(no card-art lines in any log - either the scaler never ran or it logs under another word)' }
    Save-Text 'card-art-log-lines.txt' $art

    # Saves/profile/decks/faces this run produced, plus the game's assertion
    # log. Small files from the game's own writable folders only, never a
    # program file - a changed magic.exe belongs in the report as a hash and
    # a loud line, not as a copy of somebody's game in a zip.
    $dest = Join-Path $script:Report 'game-wrote-these'
    try { New-Item -ItemType Directory -Path $dest -Force | Out-Null } catch { }
    $wanted = @()
    if ($Diff) { $wanted += @($Diff.Added) + @($Diff.Changed) }
    $wanted += 'assertFile.txt'
    foreach ($rel in ($wanted | Select-Object -Unique)) {
        if ($rel -notmatch '(?i)^(SaveGame|ScreenNames|DECKS|FaceArt|Faces)\\' -and $rel -ne 'assertFile.txt' -and $rel -notmatch '(?i)\.(scn|sav|dck|e1m)$') {
            LogOnly "  not copied into the report (outside the game's writable folders): $rel"
            continue
        }
        if ($rel -match '\.(exe|dll|vxd|com|bat|cmd|ps1|scr|ocx|sys)$') { continue }
        $p = Join-Path $script:GameDir $rel
        try {
            $item = Get-Item -LiteralPath $p -ErrorAction SilentlyContinue
            if ($item -and -not $item.PSIsContainer -and $item.Length -lt 8MB) {
                Copy-Item -LiteralPath $p -Destination (Join-Path $dest ($rel -replace '[\\/:*?"<>|]', '_')) -Force -ErrorAction SilentlyContinue
            }
        } catch { }
    }
}
function Resolve-CardArtVerdict {
    # The deck card-art verdict is COMPUTED from the copied mtgfix
    # logs, not left UNKNOWN. The deck process log is the one whose name
    # says deck; a scaler/cardart line in it means the 32 MiB scratch
    # buffer path actually executed while the builder rendered card art.
    if (-not $script:DeckArtPending) { return }
    $script:DeckArtPending = $false
    $dirs = @(Get-ChildItem -LiteralPath $script:Report -Directory -Filter 'launcher-logs-*' -ErrorAction SilentlyContinue)
    $deckHits = 0; $deckLogs = 0; $sample = ''
    foreach ($d in $dirs) {
        foreach ($f in @(Get-ChildItem -LiteralPath $d.FullName -File -ErrorAction SilentlyContinue |
                         Where-Object { $_.Name -match '(?i)deck' })) {
            $deckLogs++
            try {
                $hits = @(Select-String -LiteralPath $f.FullName -Pattern 'cardart|scaler|card-art' -ErrorAction SilentlyContinue)
                $deckHits += $hits.Count
                if (-not $sample -and $hits.Count -gt 0) { $sample = $hits[0].Line.Trim() }
            } catch { }
        }
    }
    if ($deckHits -gt 0) {
        Add-Result 'Deck' 'Card art (from mtgfix logs)' 'PASS' ("{0} scaler/card-art line(s) in the deck process log - the scratch-buffer path ran while art rendered; first: {1}" -f $deckHits, $sample)
    } elseif ($deckLogs -gt 0) {
        Add-Result 'Deck' 'Card art (from mtgfix logs)' 'UNKNOWN' 'deck process log copied but contains no scaler lines - art rendered another way, or the scaler logs under another word; card-art-log-lines.txt has the full pull'
    } else {
        Add-Result 'Deck' 'Card art (from mtgfix logs)' 'UNKNOWN' 'no deck process log was copied, so the scaler question cannot be answered from this report'
    }
}
function Write-Summary {
    param($Diff, [string]$DisplayVerdict)
    $mins = [Math]::Round(((Get-Date) - $script:RunStart).TotalMinutes, 1)
    $s = @()
    $add = { param($t) $script:SummaryLines += $t }
    $script:SummaryLines = @()
    & $add 'MTG RESTORATION - MARATHON PLAY BOT, RUN 6'
    & $add '============================================'
    & $add ''
    & $add ("Run: {0}   took {1} minutes   screenshots: {2}   window trees: {3}" -f `
        $script:RunStart.ToString('yyyy-MM-dd HH:mm'), $mins, $script:ShotCount, $script:TreeCount)
    & $add "Game (test copy only): $script:GameDir"
    & $add "FaceMaker: $script:FaceMakerState"
    if ($script:FaceMakerState -notmatch '^pristine') {
        & $add '!! READ THAT LINE AGAIN: the campaign child was NOT the pristine disc'
        & $add '!! binary, so its size/DPI/centring prove nothing about a fresh install.'
    }
    & $add "Displays at the end: $DisplayVerdict  ($(Get-DisplayTextNow))"
    if ($script:Aborted) { & $add 'The run was STOPPED EARLY with Ctrl+Alt+Q; cleanup and this report still ran.' }
    & $add ''
    & $add 'How to read this: MARATHON RUN 6 encodes marathon run 5''s'
    & $add 'forensics. Run 5 (Dec 20, 17:28) proved the v5 senses work:'
    & $add 'OCR-OK at start, three story panels dismissed, duels starting'
    & $add 'and cycling real phases. Then the pilot clicked PHANTASMAL'
    & $add 'TERRAIN - visibly highlighted in the stuck frame - with ONE'
    & $add 'Swamp in play against its 2U cost. The game does not refuse'
    & $add 'an unpayable card: it PENDS, waiting on mana and a target,'
    & $add 'and the TellUser prompt ("Fast Effects?...Discard Phase")'
    & $add 'never resolves while a cast is pending. All 12 remedies'
    & $add 'fired for ~40 beats; none of them cancels a pending cast.'
    & $add 'Recovery met the same Troll Shaman and the same stall; the'
    & $add 'session ended UNKNOWN at 5.6 minutes, zero crashes, gates'
    & $add 'held. Run 6 attacks the CLASS, not the instance: CAST'
    & $add 'DISCIPLINE (the card table now carries real mana costs -'
    & $add 'generic plus coloured pips - and target kinds; a card is'
    & $add 'clicked only when the lands identified in the player''s'
    & $add 'territory can pay it AND a legal target exists; unknown,'
    & $add 'unpayable, unreadable-base and targetless cards are never'
    & $add 'clicked), TARGETING (the chosen target is clicked for'
    & $add 'spells that need one), the PENDING-CAST CANCEL (a cast that'
    & $add 'does not verify within 2 beats is cancelled on the spot -'
    & $add 'right-click the hand strip, then the full-size card - and'
    & $add 'blacklisted for the duel; the same cancel is a stall'
    & $add 'remedy), and PANEL GATING (the dark message box is a'
    & $add 'fixture of guardian duels mid-duel; it counts as blocking'
    & $add 'only with no live prompt or pre-deal). Every cast attempt'
    & $add 'is logged with its cost check and outcome in the'
    & $add 'self-diagnosis section, and stalls record the last cast'
    & $add 'attempt by name. All v3/v4/v5 integrity gates unchanged.'
    & $add ''
    $lastPhase = ''
    foreach ($r in $script:Results) {
        if ($r.Phase -ne $lastPhase) {
            $lastPhase = $r.Phase
            & $add ("--- {0} ---" -f $r.Phase.ToUpper())
        }
        & $add ("  [{0,-7}] {1}" -f $r.Verdict, $r.Step)
        if ($r.Detail) { & $add ("            {0}" -f $r.Detail) }
    }
    & $add ''
    & $add "--- WHAT THE BOT COULDN'T READ/HANDLE (v6 self-diagnosis) ---"
    & $add ("OCR (Windows engine, self-tested at session start): {0}" -f $script:OcrStatus)
    & $add ("Gold source this session: {0}" -f $script:GoldSource)
    & $add ("Story panels dismissed: {0}" -f $script:PanelDismissals)
    if ($script:UnknownScreens.Count -eq 0) { & $add 'Unknown screens: none registered.' } else { & $add 'Unknown screens (context [tag]: OCR text):'; foreach ($u in $script:UnknownScreens) { & $add "  $u" } }
    if ($script:UnknownCards.Count -eq 0) { & $add 'Hand tokens OCR read but not in the card table: none.' } else { & $add ("Hand tokens OCR read but not in the card table: {0}" -f ((@($script:UnknownCards.Keys) | Sort-Object) -join ', ')) }
    & $add ("Cast attempts (v6 discipline): {0} attempted, {1} resolved, {2} targeted, {3} CANCELLED as pending casts, {4} land drop(s) refused; total cancel gestures {5}." -f $script:CastStats.attempted, $script:CastStats.resolved, $script:CastStats.targeted, $script:CastStats.cancelled, $script:CastStats.landRefused, $script:CancelCount)
    if ($script:CastLog.Count -eq 0) { & $add 'Cast log: no cast attempts were made.' } else { & $add 'Cast log (card, cost check, outcome):'; foreach ($cl in $script:CastLog) { & $add "  $cl" } }
    & $add ''
    & $add '--- WHAT CHANGED IN THE GAME FOLDER ---'
    & $add '(FaceMaker.exe is the one file the SCRIPT restored, in phase 0, with'
    & $add ' the fixture backed up. Everything else here, the game wrote itself.)'
    if ($Diff) { foreach ($l in $Diff.Lines) { & $add "  $l" } }
    & $add ''
    & $add '--- WHAT IS IN THIS ZIP ---'
    & $add '  SUMMARY.txt                  this file'
    & $add '  screenshots\                 numbered, in the order they happened'
    & $add '  window-trees\                real Win32 child windows at every screen'
    & $add '  deep-test-log.txt            every click (fraction + pixels + why), key, diff and cap'
    & $add '  launcher-logs-*\             launcher and mtgfix.dll logs from this run'
    & $add '  card-art-log-lines.txt       the scaler question, pulled out of the logs'
    & $add '  facemaker.txt                decontamination, hashes both sides'
    & $add '  backup\                      saves/profile before, ini original (NO game binaries)'
    if ($script:FaceMakerBackup) {
        & $add ("  (the replaced FaceMaker fixture stayed on this PC, at {0} -" -f $script:FaceMakerBackup)
        & $add '   deliberately not in this zip; facemaker.txt has its hashes)'
    }
    & $add '  key-hashes-*.csv             key binaries before and after'
    & $add '  game-folder-diff*.txt        what the game wrote, with hashes'
    & $add '  game-wrote-these\            the saves/faces/assertion log themselves'
    & $add '  registry-*.txt               read-only, before and after'
    & $add '  windows-crash-records.txt    Windows'' own crash log for this run'
    & $add ''
    & $add 'Screenshots can show a whole monitor and logs contain paths and your'
    & $add 'Windows username. Look inside before sending it anywhere.'
    Save-Text 'SUMMARY.txt' $script:SummaryLines
    return @($script:SummaryLines)
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
function Invoke-Phase {
    param([string]$Name, [int]$CapSec, [scriptblock]$Body)
    if ($script:Aborted) {
        Add-Result $Name 'Whole phase' 'SKIPPED' 'the run was stopped with Ctrl+Alt+Q'
        return
    }
    $left = Get-RemainingSeconds $script:RunStart (Get-Date) $script:InputCapSec
    if ($left -lt 25) {
        Add-Result $Name 'Whole phase' 'SKIPPED' ("driving budget nearly spent ({0:0}s left); report and zip matter more" -f $left)
        return
    }
    $script:PhaseName = $Name
    $script:PhaseStart = Get-Date
    $script:PhaseCapSec = [Math]::Min($CapSec, [int]$left)
    LogOnly "phase $Name starts; cap $($script:PhaseCapSec)s (phase cap $CapSec, run budget left $([int]$left)s)"
    try {
        & $Body
    } catch {
        $msg = $_.Exception.Message
        if ($msg -eq 'MTG-ABORT') {
            Add-Result $Name 'Phase ended' 'UNKNOWN' 'stopped with Ctrl+Alt+Q; cleanup ran'
        } elseif ($msg -eq 'MTG-PHASE-CAP') {
            Add-Result $Name 'Phase ended' 'UNKNOWN' "phase cap of $($script:PhaseCapSec)s reached; evidence up to that point is in the report"
        } elseif ($msg -eq 'MTG-RUN-CAP') {
            Add-Result $Name 'Phase ended' 'UNKNOWN' 'whole-run driving budget reached'
        } else {
            Log "  Phase $Name hit an unexpected error: $msg" 'Red'
            LogOnly "  phase error detail: $($_ | Out-String)"
            Add-Result $Name 'Phase ended' 'FAIL' "unexpected script error (not necessarily the game): $msg"
            try { [void](Snap-Screen ($Name.ToLower() + '-script-error')) } catch { }
        }
    }
    LogOnly ("phase {0} took {1:0}s" -f $Name, ((Get-Date) - $script:PhaseStart).TotalSeconds)
}

try { [Console]::Title = 'MTG Restoration - Marathon Play Bot' } catch { }
Banner 'Magic: The Gathering (1997) Restoration - MARATHON PLAY BOT'
Log ''
Log '  You do not play anything. Press Enter once and walk away.'
Log '  The bot RESUMES your Shandalar campaign (or creates one), then'
Log '  plays it for real: walks the world, tours towns, fights or pays'
Log '  off encounters, saves every ~10 minutes (verified on disk), and'
Log '  photographs everything. It stops at the time budget, a win,'
Log '  ten dead characters, or a hiccup it cannot get past - a death'
Log '  restarts the campaign, it does not end the session - and'
Log '  every one of those is a photographed result, not a hang.'
Log ''
Log ("  Session length: up to {0} minutes. Change it in PLAYTHROUGH.cmd" -f $MaxMinutes)
Log ("  Campaign attempts: up to {0}. Death restarts the campaign." -f $MaxAttempts)
Log '  Run 5 reads the game: Windows'' own OCR (self-tested at start),'
Log '  a story-panel detector, and a generic overlay handler for'
Log '  screens nobody scripted. The summary reports what it could'
Log '  not read - see its self-diagnosis section.'
Log '  Run 6 adds cast discipline: only table-verified, payable,'
Log '  target-legal cards are clicked, and a cast that does not'
Log '  verify is cancelled - never left pending (run 5''s lesson).'
Log '  Before you press Enter:'
Log '    * Close anything private - screenshots show the game, and'
Log '      sometimes a whole monitor.'
Log '    * Hands off the mouse and keyboard, keep the PC unlocked and'
Log '      the remote session connected. Your cursor WILL move.'
Log '    * To stop early: hold Ctrl+Alt+Q for a second. Cleanup and'
Log '      the report still happen, and your displays come back.'
Log ''
Log '  It only touches the TEST COPY of the game, backs up your saves'
Log '  before and during the session (outside the report zip), and the'
Log '  game''s own files stay byte-identical - the fixes live in memory.'
Log ''
if (-not $NoPause) { [void](Read-Host '  Press Enter to start (or close this window to do nothing)') }

$script:RunStart = Get-Date
$setupOk = $false
try { $setupOk = Invoke-Setup } catch {
    Log "  Setup hit an unexpected error: $($_.Exception.Message)" 'Red'
    LogOnly "  setup error: $($_ | Out-String)"
}
if ($setupOk) {
    Log ''
    Log '  Starting in 8 seconds. Hands off from here. (Ctrl+Alt+Q stops it.)' 'Cyan'
    foreach ($i in 8..1) {
        Write-Host ("    {0}..." -f $i)
        Start-Sleep -Seconds 1
        if (Test-AbortPressed) { $script:Aborted = $true; break }
    }
    if (-not $script:Aborted) {
        [DeepNative]::MinimizeConsole()
        Invoke-Phase 'Marathon' ([int]($script:InputCapSec)) { Invoke-MarathonPhase }
    }
}

# Cleanup and report, whatever happened above.
$script:InCleanup = $true
try { [DeepNative]::RestoreConsole() } catch { }
Restore-Ini
$displayVerdict = 'unknown'
try { $displayVerdict = Restore-Display 'end of run, unconditional' } catch { }
$diff = $null
if ($script:GameDir -and $script:SnapshotBefore) {
    try {
        [void](Save-KeyHashes 'after')
        Save-Registry 'after'
        $diff = Compare-Snapshots $script:SnapshotBefore (Get-FolderSnapshot $script:GameDir) $script:GameDir
        Save-Text 'game-folder-diff.txt' $diff.Lines
        $loud = @(@($diff.Added) + @($diff.Changed) | Where-Object {
            $_ -match '(?i)\.(exe|dll)$' -and $_ -ne 'FaceMaker.exe' })
        if ($loud.Count -gt 0) {
            Add-Result 'Safety' 'Game binaries unchanged' 'FAIL' ("program files changed during the run: {0}" -f ($loud -join ', '))
        } else {
            Add-Result 'Safety' 'Game binaries unchanged' 'PASS' 'no .exe/.dll changed except the deliberate FaceMaker restore in phase 0'
        }
        Copy-Evidence $diff
    } catch { LogOnly "evidence collection failed: $($_.Exception.Message)" }
}
try { Save-CrashEvents } catch { }
try { Write-MarathonExtras } catch { LogOnly "marathon extras failed: $($_.Exception.Message)" }
if ($displayVerdict -eq 'already') {
    Add-Result 'Safety' 'Displays at the end' 'PASS' 'exactly as recorded at the start'
} elseif ($displayVerdict -eq 'harness') {
    Add-Result 'Safety' 'Displays at the end' 'PASS' 'the harness backstop had to put them back (a finding, noted above)'
} elseif ($displayVerdict -eq 'failed') {
    Add-Result 'Safety' 'Displays at the end' 'FAIL' 'could not be restored automatically; manual fix is in the log in red'
}
$summary = Write-Summary -Diff $diff -DisplayVerdict $displayVerdict

Banner 'Done'
foreach ($l in $summary) { Write-Host $l }
$zipPath = $null
try {
    $desktop = [Environment]::GetFolderPath('Desktop')
    if (-not $desktop) { $desktop = Join-Path $env:USERPROFILE 'Desktop' }
    $zipPath = Join-Path $desktop ("MTG-Playthrough-Report-" + $script:Stamp + '.zip')
    try {
        $strays = @(Get-ChildItem -LiteralPath $script:Report -Recurse -File -ErrorAction SilentlyContinue |
                    Where-Object { $_.Extension -in @('.exe', '.dll', '.bak', '.com', '.scr', '.ocx', '.sys', '.vxd') })
        foreach ($stray in $strays) {
            $localDir = Get-LocalBackupDir
            $moved = $false
            if ($localDir) {
                try {
                    Move-Item -LiteralPath $stray.FullName -Destination (Join-Path $localDir ("kept-out-of-zip-{0}-{1}" -f $script:Stamp, $stray.Name)) -Force -ErrorAction Stop
                    $moved = $true
                } catch { }
            }
            if (-not $moved) { try { Remove-Item -LiteralPath $stray.FullName -Force -ErrorAction Stop } catch { } }
            Log ("  Kept a binary OUT of the report zip: {0}" -f $stray.FullName) 'Yellow'
        }
    } catch { LogOnly "  pre-zip binary sweep failed: $($_.Exception.Message)" }
    try {
        Compress-Archive -Path (Join-Path $script:Report '*') -DestinationPath $zipPath -CompressionLevel Optimal -Force -ErrorAction Stop
    } catch {
        Log "  Compress-Archive failed ($($_.Exception.Message)); trying .NET directly." 'Yellow'
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
        [System.IO.Compression.ZipFile]::CreateFromDirectory($script:Report, $zipPath)
    }
    $size = [Math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 1)
    Log ''
    Log "  Playthrough report zip on your Desktop: $zipPath  ($size MB)" 'Green'
    Log '  SUMMARY.txt is the overview; playthrough-timeline.txt has the'
    Log '  session story, the duels and every graded incident.'
} catch {
    Log "  !! Zipping failed: $($_.Exception.Message)" 'Red'
    Log "  !! The report folder itself is complete, here: $script:Report" 'Red'
}
Log ''
Log "  (Unzipped report kept at $script:Report )"
if (-not $NoPause) { [void](Read-Host '  Press Enter to close') }
exit 0
