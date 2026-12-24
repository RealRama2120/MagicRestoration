#!/usr/bin/env python3
"""Generate playthrough.ps1 from deep-test.ps1 (harness-only marathon bot).
Product binaries are never touched by this script. It copies the proven
deep-test harness, swaps the header/params/report naming, injects pure
marathon policy functions + self-test asserts, injects the marathon
runtime (entry, world loop, town tour, robust save, duel policy,
watchdog, snapshots), and replaces the deep-test main with a marathon
main. All replacements are asserted so a silent no-op fails loudly."""
import pathlib, re, sys

SRC = pathlib.Path(__file__).with_name('deep-test.ps1')
DST = pathlib.Path(__file__).with_name('playthrough.ps1')
s = SRC.read_text(encoding='utf-8-sig')

def rep(old, new, count=1):
    global s
    assert old in s, f"NOT FOUND: {old[:80]!r}"
    s = s.replace(old, new, count)

# --- header: replace everything up to the param( line -------------------
head_end = s.index('param(')
header = '''# ===========================================================================
#  Magic: The Gathering (1997) Restoration - MARATHON PLAY BOT, run 1
#
#  The tester double-clicks PLAYTHROUGH.cmd, presses Enter once, and walks away
#  for up to two hours (default; -MaxMinutes up to 240). The bot actually
#  PLAYS Shandalar: it resumes the existing campaign (or creates one with
#  the proven FaceMaker flow), walks the world map in a systematic sweep,
#  tours the first village it reaches, resolves encounters (pay when the
#  gold estimate says rich, duel otherwise - duels are played with a real
#  basic policy, not Enter-mashing), saves on a ~10-minute discipline with
#  on-disk verification only, snapshots state every 5 minutes, and logs
#  every anomaly as a graded incident with photographs. It stops when the
#  time budget ends, the campaign is won, the character dies (one Resume
#  retry), or an unrecoverable hiccup is found - and any of those is a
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
#  Windows PowerShell 5.1 compatible by construction.
# ===========================================================================
'''
s = header + s[head_end:]

rep("[int]$MaxMinutes = 15,", "[int]$MaxMinutes = 120,")
rep("$script:Report     = Join-Path $env:TEMP (\"MTG-Deep-Test-Report-\" + $script:Stamp)",
    "$script:Report     = Join-Path $env:TEMP (\"MTG-Playthrough-Report-\" + $script:Stamp)")
rep("$script:LogFile    = Join-Path $script:Report 'deep-test-log.txt'",
    "$script:LogFile    = Join-Path $script:Report 'playthrough-log.txt'")
rep("$script:DeckArtPending = $false",
    """$script:DeckArtPending = $false
$script:Incidents  = New-Object System.Collections.ArrayList
$script:Timeline   = New-Object System.Collections.ArrayList
$script:Places     = @{}
$script:DuelLog    = New-Object System.Collections.ArrayList
$script:SaveCount  = 0
$script:GoldEst    = -1
$script:EncounterCount = 0
$script:DeathRetryUsed = $false""")

# --- pure marathon functions, injected before the -SelfTest block -------
pure = r'''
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
    # One beat of the duel policy. Dialogs outrank the table; a dealt
    # hand means play the turn; a stall escalates to a remedy; a gone
    # table ends the duel. Pure so the order is pinned by tests.
    param([string]$DialogKind, [bool]$HandVisible, [bool]$Stalled, [int]$StallCount, [bool]$TableGone)
    if ($TableGone) { return 'done' }
    if ($DialogKind -eq 'ante') { return 'start-duel' }
    if ($DialogKind -eq 'toss-choice') { return 'play-first' }
    if ($DialogKind -eq 'toss-result') { return 'dismiss' }
    if ($DialogKind -eq 'video') { return 'wait' }
    if ($Stalled -and $StallCount -ge 3) { return 'remedy' }
    if ($HandVisible) { return 'play-turn' }
    return 'pass'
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

'''
anchor = "# ---------------------------------------------------------------------------\n# -SelfTest: pure functions only"
rep(anchor, pure + anchor)

asserts = r'''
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

'''
rep("    Write-Host ''\n    Write-Host (\"SelfTest:", asserts + "    Write-Host ''\n    Write-Host (\"SelfTest:")

DST.write_text(s, encoding='utf-8-sig')
print("stage 1 ok, lines:", s.count("\n"))
