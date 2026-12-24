#!/usr/bin/env python3
"""Stage 4: marathon bot v3 - fix the encounter loop of marathon
run 2 (Dec 14). Asserted replacements on playthrough.ps1, applied
AFTER build-marathon.py + build-marathon2.py + build-marathon3.py.
Product binaries are never touched.

Run-2 evidence (MTG-Playthrough-Report-20261214-2251):
 * SUMMARY claimed Session PASS 'after 0 legs, 1453 encounters, 0
   verified saves'; the timeline declared 'encounter N: duel won'
   every ~4.7 s from 22:51:51 to 00:47 (N=1..1453). A real duel
   cannot take 4.7 s, and the final screenshot (2911) shows a FRESH
   duel vs the Druid still sitting at the coin-toss dialog - "You
   won the coin toss", Play first / Draw first buttons visible,
   hands (0)/(0), ante Killer Bees, gold 110 (one 40-gold toll had
   been paid out of the seeded 150).
 * ROOT CAUSE, in Invoke-MarathonDuel: the result-text scan matched
   '(?i)you (won|win)' against ALL tree titles - and the toss
   dialog's own static is "You won the coin toss." Every duel
   'won' itself on its first beats, the function returned, the
   loop head re-classified the campaign window (still showing the
   encounter behind the open duel table) as a new encounter, and
   the cycle repeated. The game ran 116.7 minutes continuously
   with zero crashes: stability PROVEN, encounter coverage NOT.
 * One incident: '[00:47:46] (softlock) Save blocked by encounter'
   - the final save was attempted with an encounter open.

v3 fixes (all harness-only):
 1. Outcome integrity: result texts are scanned by a pure function
    that excludes any title mentioning the coin toss and is blind
    while a pre-deal dialog is up; won/lost may only be declared
    after a dealt hand ('Your hand (N>=5)' seen) AND >= 45 s of
    play. Fast/no-hand exits are 'aborted' (minor incident).
 2. Encounter loop breaker: an encounter counts as resolved only
    on a VERIFIED world screen (world classifier AND no duel table
    open). The same encounter signature 3x with no verified world
    screen between trips the breaker: photograph, pay the toll if
    offered, exit any duel table, then movement-escape legs in a
    fixed direction. Legs count only when the world picture
    actually changes (grid diff >= 1.0).
 3. Save gating: saves only on a verified world screen; an open
    encounter must resolve AND verify as world first; an open duel
    table defers the save outright.
 4. Report size: screenshots are JPEG quality 80 by default, PNG
    only for caller-flagged key frames (-Png); duel beat photos
    are time-gated to >= 60 s; routine legs are grid-only. Target
    < 500 MB (run 2 wrote 2,916 PNGs = 10.1 GB).
"""
import pathlib
P = pathlib.Path(__file__).with_name('playthrough.ps1')
s = P.read_text(encoding='utf-8-sig')

def rep(old, new, count=1):
    global s
    assert old in s, f"NOT FOUND: {old[:90]!r}"
    s = s.replace(old, new, count)

def span_replace(start_marker, end_marker, new_text):
    """Replace the text from start_marker up to (not incl.) end_marker."""
    global s
    a = s.index(start_marker)
    b = s.index(end_marker, a)
    s = s[:a] + new_text + s[b:]

# --- 1. version labels + header evidence --------------------------------
rep("MARATHON PLAY BOT, run 2", "MARATHON PLAY BOT, run 3")
rep("'MTG RESTORATION - MARATHON PLAY BOT, RUN 2'", "'MTG RESTORATION - MARATHON PLAY BOT, RUN 3'")
rep("#  Windows PowerShell 5.1 compatible by construction.",
    """#   * MARATHON RUN 2 (Dec 14) LESSON, fixed in run 3: the game ran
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
#  Windows PowerShell 5.1 compatible by construction.""")

# --- 2. pure functions: outcome integrity, loop breaker, gates ----------
rep("function Get-HiccupGrade {", r'''function Get-DuelResultTextKind {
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

function Get-HiccupGrade {''')

# --- 3. self-test asserts -------------------------------------------------
asserts = r'''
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

'''
rep("    Write-Host ''\n    Write-Host (\"SelfTest:", asserts + "    Write-Host ''\n    Write-Host (\"SelfTest:")

# --- 4. screenshot format: JPEG q80 default, PNG for key frames ---------
rep("[System.Drawing.Imaging.Encoder]::Quality, [long]92)",
    "[System.Drawing.Imaging.Encoder]::Quality, [long]80)")
rep("""    # Photograph a rect, number it, grid it. Returns @{Grid;File;X;Y;W;H} or
    # $null. Campaign-sized crops are PNG (pixel-exact text); 4K duel/deck
    # crops are JPEG 92, because forty 4K PNGs is a zip nobody wants to send.
    param([string]$Name, [int]$X, [int]$Y, [int]$W, [int]$H)""",
    """    # Photograph a rect, number it, grid it. Returns @{Grid;File;X;Y;W;H} or
    # $null. v3: JPEG quality 80 for every routine frame; PNG only for
    # caller-flagged key frames (-Png). Run 2's PNG-under-3MP rule made
    # 2,916 PNGs and a 10.1 GB report; a q80 1792x1344 frame is ~0.3-0.5 MB.
    param([string]$Name, [int]$X, [int]$Y, [int]$W, [int]$H, [switch]$Png)""")
rep("            $ext = 'png'; if (([int64]$cap.W * $cap.H) -gt 3000000) { $ext = 'jpg' }",
    "            $ext = Get-SnapExt ($Png.IsPresent)")
rep("""function Snap-Win {
    param([string]$Name, $Win)
    $w = Update-Win $Win
    if (-not $w) { $w = $Win }
    if (-not $w) { LogOnly "screenshot $Name skipped: no window"; return $null }
    return Snap-Rect -Name $Name -X $w.X -Y $w.Y -W $w.W -H $w.H
}""",
    """function Snap-Win {
    param([string]$Name, $Win, [switch]$Png)
    $w = Update-Win $Win
    if (-not $w) { $w = $Win }
    if (-not $w) { LogOnly "screenshot $Name skipped: no window"; return $null }
    return Snap-Rect -Name $Name -X $w.X -Y $w.Y -W $w.W -H $w.H -Png:$Png
}""")
# Key frames keep PNG: duel end/stuck/cap, the menu, town coverage,
# verified saves. (Encounter + loop-breaker frames are flagged in the
# phase replacements below.)
rep('[void](Snap-Win "$Tag-duel-stuck" $Win)', '[void](Snap-Win "$Tag-duel-stuck" $Win -Png)')
rep('[void](Snap-Win "$Tag-duel-cap" $Win)', '[void](Snap-Win "$Tag-duel-cap" $Win -Png)')
rep('[void](Snap-Win "$Tag-save-after-$attempt" $w)', '[void](Snap-Win "$Tag-save-after-$attempt" $w -Png)')
rep('[void](Snap-Win "$Tag-town" $w)', '[void](Snap-Win "$Tag-town" $w -Png)')
rep('[void](Snap-Win "$Tag-town-$($btn.ToLower())" $w)', '[void](Snap-Win "$Tag-town-$($btn.ToLower())" $w -Png)')
rep("[void](Snap-Win 'm1-back-at-menu' $win)", "[void](Snap-Win 'm1-back-at-menu' $win -Png)")
rep("$menu = Snap-Win 'm1-menu' $win", "$menu = Snap-Win 'm1-menu' $win -Png")

# --- 5. helpers: duel-table detection, world signature, exit gate -------
rep("function Invoke-MarathonDuel {", r'''function Get-DuelTableOpen {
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
function Invoke-MarathonDuel {''')

# --- 6. the duel: integrity gate on every exit --------------------------
rep("""    # caller recovers (kill + Resume, once). Returns 'won', 'lost',
    # 'ended', 'exited' or 'stuck' - W/L only when a tree text says so.""",
    """    # caller recovers (kill + Resume, once). Returns 'won', 'lost',
    # 'ended', 'aborted', 'exited' or 'stuck'. V3 OUTCOME INTEGRITY:
    # 'won'/'lost' only from a result text that survives the gate
    # (coin-toss titles excluded, dealt hand N>=5 seen, >= 45 s of
    # play); every other exit goes through Resolve-DuelExit.""")
rep("    $prevCount = -2; $prevTexts = $null; $prevGrid = $null",
    "    $prevCount = -2; $prevTexts = $null; $prevGrid = $null\n    $duelStart = Get-Date; $maxHand = -1; $lastResultKind = ''")
rep("    $tried = @{}; $turnKey = ''; $layoutLogged = $false",
    "    $tried = @{}; $turnKey = ''; $layoutLogged = $false; $lastBeatSnap = [datetime]::MinValue")
rep("    Log '  Marathon duel policy v2 engaged (player hand by title, rows by child rect, prompt-driven phases).'",
    "    Log '  Marathon duel policy v3 engaged (v2 mechanics + outcome integrity: a toss dialog is never a win; won/lost only after a dealt hand and >=45 s of verified play).'")
rep("""        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -eq 0) { return 'ended' }""",
    """        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -eq 0) { return (Resolve-DuelExit -Tag $Tag -Win $Win -ResultKind $lastResultKind -MaxHand $maxHand -Start $duelStart -Why 'the game window closed') }""")
rep("""        # Result texts, if the game is showing one, settle W/L honestly.
        $allTitles = ($flat | ForEach-Object { $_.Win.Title }) -join ' | '
        if ($allTitles -match '(?i)you (won|win)\\b|opponent (lost|has been defeated)') { [void](Snap-Win "$Tag-duel-end" $Win); return 'won' }
        if ($allTitles -match '(?i)you (lost|lose)\\b|you have been defeated') { [void](Snap-Win "$Tag-duel-end" $Win); return 'lost' }""",
    """        # Result texts: scanned every beat, believed only through the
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
        }""")
rep("""            $hand = $handE.Win
            $count = Get-HandCountFromTitle $hand.Title""",
    """            $hand = $handE.Win
            $count = Get-HandCountFromTitle $hand.Title
            if ($count -gt $maxHand) { $maxHand = $count }""")
rep("""            'done' {
                [void](Snap-Win "$Tag-duel-end" $Win)
                return 'ended'
            }""",
    """            'done' {
                return (Resolve-DuelExit -Tag $Tag -Win $Win -ResultKind $lastResultKind -MaxHand $maxHand -Start $duelStart -Why 'the duel table closed')
            }""")
rep("""        if ($beats % 20 -eq 0) {
            [void](Snap-Win "$Tag-duel-beat$beats" $Win)""",
    """        if ($beats % 20 -eq 0 -and ((Get-Date) - $lastBeatSnap).TotalSeconds -ge 60) {
            $lastBeatSnap = Get-Date
            [void](Snap-Win "$Tag-duel-beat$beats" $Win)""")
rep("""        if (-not $table -and -not $dlg -and $beats -gt 6) {
            $kind2 = Get-MarathonScreen $Win
            if ($kind2 -eq 'world-or-other' -or $kind2 -eq 'village' -or $kind2 -eq 'menu') {
                [void](Snap-Win "$Tag-duel-end" $Win)
                return 'ended'
            }
        }""",
    """        if (-not $table -and -not $dlg -and $beats -gt 6) {
            $kind2 = Get-MarathonScreen $Win
            if ($kind2 -eq 'world-or-other' -or $kind2 -eq 'village' -or $kind2 -eq 'menu') {
                return (Resolve-DuelExit -Tag $Tag -Win $Win -ResultKind $lastResultKind -MaxHand $maxHand -Start $duelStart -Why "back on the '$kind2' screen")
            }
        }""")

# --- 7. save gating: verified world screen or it does not happen --------
rep("""        if ($kind -eq 'encounter') {
            $enc = Invoke-EncounterResolution -T $T -Win $w -Tag "$Tag-save"
            if ($enc -eq 'stuck') { Add-Incident 'softlock' 'Save blocked by encounter' 'encounter would not close before a save attempt'; return $false }
            continue
        }""",
    """        $gate = Get-SaveGateVerdict $kind (Get-DuelTableOpen $T)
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
        }""")

# --- 8. session loop: loop breaker, verified resolution, counted legs ---
rep("""        $loopStart = Get-Date
        $lastSave = Get-Date
        $lastSnap = Get-Date
        $leg = 0""",
    """        $loopStart = Get-Date
        $lastSave = Get-Date
        $lastSnap = Get-Date
        $leg = 0
        $legTry = 0
        $encStreak = 0; $encLastSig = ''; $worldVerified = $true; $loopBreaks = 0""")
rep("""            $kind = Get-MarathonScreen $win
            LogOnly "  marathon loop: screen '$kind', leg $leg, saves $($script:SaveCount)\"""",
    """            $kind = Get-MarathonScreen $win
            $tableOpen = Get-DuelTableOpen $T
            LogOnly "  marathon loop: screen '$kind', duel table open: $tableOpen, leg $leg, saves $($script:SaveCount)\"""")
rep("""            if ($kind -eq 'encounter') {
                $script:EncounterCount++""",
    """            if ($kind -eq 'encounter' -or $tableOpen) {
                $script:EncounterCount++""")
rep("""                Log ("  Encounter #{0}: gold estimate {1}, demand assumed {2} -> strategy {3}." -f $script:EncounterCount, $script:GoldEst, $demand, $strat)
                [void](Snap-Win "m1-encounter-$($script:EncounterCount)" $win)""",
    """                Log ("  Encounter #{0}: gold estimate {1}, demand assumed {2} -> strategy {3}." -f $script:EncounterCount, $script:GoldEst, $demand, $strat)
                if ($tableOpen -and $kind -ne 'encounter') { $strat = 'duel'; Log '  (a duel table is already open over the campaign window - going straight to the duel policy)' }
                [void](Snap-Win "m1-encounter-$($script:EncounterCount)" $win -Png)
                # LOOP DETECTION (run 2 cycled this 1,453 times). The
                # signature is the current view's grid picture; a repeat
                # with no verified world screen since the last encounter
                # grows the streak, and at 3 the breaker fires: pay the
                # toll if the encounter offers it, exit any duel table,
                # then movement-escape legs in one fixed direction.
                $encSig = Get-WorldSignature (Get-GridFor $win)
                if (-not $encSig) { $encSig = "enc-$kind-$tableOpen" }
                $encStreak = Get-EncounterStreakNext $encStreak $encLastSig $encSig $worldVerified
                $encAction = Get-EncounterStreakAction $encStreak $worldVerified
                LogOnly "  encounter signature '$encSig', same-encounter streak $encStreak, action '$encAction'"
                $encLastSig = $encSig
                $worldVerified = $false
                if ($encAction -eq 'break-loop') {
                    $loopBreaks++
                    [void](Snap-Win "m1-encounter-loop-$encStreak" $win -Png)
                    Add-Incident 'minor' 'Encounter loop detected' "the same encounter signature appeared $encStreak times with no verified world screen between (run 2 cycled 1,453 times); breaking the loop: pay the toll if offered, exit any duel table, then movement-escape legs in a fixed direction"
                    Add-Timeline "encounter loop detected at streak $encStreak - breaking it (breaker #$loopBreaks)"
                    if ($tableOpen) { [void](Invoke-DuelExitAttempt -T $T -Win $win -Tag 'm1-loopbreak') }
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
                        Add-Result 'Marathon' 'Session' 'UNKNOWN' 'the encounter loop survived two loop-breakers; photographed - stopping rather than cycling (run 2 cycled 1,453 times)'
                        return
                    }
                    continue
                }""")
rep("                    if ((Get-MarathonScreen $win) -ne 'encounter') {",
    "                    if (Test-WorldVerified (Get-MarathonScreen $win) (Get-DuelTableOpen $T)) {")
rep("""                        [void]$script:DuelLog.Add("encounter $($script:EncounterCount): paid (est gold now $($script:GoldEst))")
                        Add-Timeline "encounter $($script:EncounterCount): paid\"""",
    """                        [void]$script:DuelLog.Add("encounter $($script:EncounterCount): paid (est gold now $($script:GoldEst))")
                        Add-Timeline "encounter $($script:EncounterCount): paid"
                        $worldVerified = $true; $encStreak = 0; $encLastSig = ''""")
rep("""                    $outcome = Invoke-MarathonDuel -T $T -Win $win -Tag "m1-enc$($script:EncounterCount)" -CapSec 420
                    [void]$script:DuelLog.Add("encounter $($script:EncounterCount): duel -> $outcome")
                    Add-Timeline "encounter $($script:EncounterCount): duel $outcome\"""",
    """                    $outcome = Invoke-MarathonDuel -T $T -Win $win -Tag "m1-enc$($script:EncounterCount)" -CapSec 420
                    [void]$script:DuelLog.Add("encounter $($script:EncounterCount): duel -> $outcome")
                    Add-Timeline "encounter $($script:EncounterCount): duel $outcome"
                    # RESOLVED means VERIFIED: a world screen with no
                    # duel table open. Anything else and the encounter
                    # streak keeps counting (run 2 'resolved' 1,453
                    # duels that never happened).
                    if ($outcome -ne 'stuck') {
                        if (Test-WorldVerified (Get-MarathonScreen $win) (Get-DuelTableOpen $T)) {
                            $worldVerified = $true; $encStreak = 0; $encLastSig = ''
                            LogOnly '  encounter resolution VERIFIED: world screen, no duel table open'
                        } else {
                            LogOnly '  encounter NOT verified resolved: no world screen after the duel - the streak keeps counting'
                        }
                    }""")
rep("""                                if ((Get-StepVerdict $alive2 $d2) -eq 'PASS') {
                                    Add-Timeline 'recovered from a stuck duel: relaunched and resumed the campaign'
                                    continue
                                }""",
    """                                if ((Get-StepVerdict $alive2 $d2) -eq 'PASS') {
                                    Add-Timeline 'recovered from a stuck duel: relaunched and resumed the campaign'
                                    $encStreak = 0; $encLastSig = ''
                                    continue
                                }""")
rep("""            $dir = Get-WaypointLeg $leg
            $before = Get-GridFor $win
            Send-Key $dir "(marathon sweep leg $leg)"
            Wait-Ms 1600
            Send-Key 'NumPad5' '(stop)'
            Wait-Ms 600
            $shot = Snap-Win "m1-leg$leg" $win
            $d = -1; if ($shot) { $d = Get-GridDiff $before $shot.Grid }
            LogOnly "  leg $leg ($dir): $(Format-Diff $d)"
            if ($d -ge 25) {
                Log '  Big change after a leg - encounter, town or castle, probably. The loop head will classify it.' 'Yellow'
            } elseif ($d -ge 0 -and $d -lt 1.0) {
                LogOnly "  leg $leg moved nothing (blocked terrain?) - next leg changes direction"
            }
            $leg++
            Wait-Ms 400""",
    """            $dir = Get-WaypointLeg $legTry
            $before = Get-GridFor $win
            Send-Key $dir "(marathon sweep leg try $legTry)"
            Wait-Ms 1600
            Send-Key 'NumPad5' '(stop)'
            Wait-Ms 600
            $afterGrid = Get-GridFor $win
            $d = -1; if ($before -and $afterGrid) { $d = Get-GridDiff $before $afterGrid }
            # A leg counts ONLY when the world actually changed
            # (Get-LegCounted, diff >= 1.0). Blocked tries rotate the
            # sweep direction but never inflate the leg count, and
            # routine legs are grid-only: a photograph is taken when
            # the leg moved, every 10th try, or on a big change -
            # not every ~3 s (report-size discipline).
            $moved = Get-LegCounted $d
            if ($moved -or ($legTry % 10) -eq 0 -or $d -ge 25) { [void](Snap-Win "m1-leg$legTry" $win) }
            LogOnly "  leg try $legTry ($dir): $(Format-Diff $d) counted=$moved (counted legs: $leg)"
            if ($moved) { $worldVerified = $true; $leg++ }
            if ($d -ge 25) {
                Log '  Big change after a leg - encounter, town or castle, probably. The loop head will classify it.' 'Yellow'
            } elseif (-not $moved) {
                LogOnly "  leg try $legTry moved nothing (blocked terrain?) - not counted; next try changes direction"
            }
            $legTry++
            Wait-Ms 400""")

# --- 9. summary: replace the stale deep-test boilerplate ----------------
span_replace("    & $add 'How to read this: run 5 encodes run 4''s forensics. Run 4 proved'",
             "    $lastPhase = ''",
    """    & $add 'How to read this: MARATHON RUN 3 encodes marathon run 2''s'
    & $add 'forensics. Run 2 (Dec 14) ran 116.7 minutes with ZERO crashes -'
    & $add 'long-session stability is PROVEN - but its encounter bookkeeping'
    & $add 'was a bot bug: the coin-toss dialog''s static "You won the coin'
    & $add 'toss." matched the duel-result scan, so 1,453 "duel won" lines'
    & $add 'were declared ~4.7 s apart with hands at (0) and no duel ever'
    & $add 'played. Run 3 gates every outcome: won/lost only from a result'
    & $add 'text (coin-toss titles excluded) after a dealt hand (N>=5) and'
    & $add '>=45 s of play; fast exits are "aborted", a minor incident. An'
    & $add 'encounter counts as resolved only on a VERIFIED world screen'
    & $add '(world classifier + no duel table open); the same encounter'
    & $add 'signature 3 times without one trips the loop breaker (pay the'
    & $add 'toll / movement-escape). Legs count only when the world picture'
    & $add 'actually changes. Saves happen only on a verified world screen'
    & $add 'and still count only on a save-file hash change. Screenshots'
    & $add 'are JPEG q80 except flagged key frames (PNG); the report'
    & $add 'target is < 500 MB (run 2''s was 10.1 GB of PNGs).'
    & $add ''
""")

rep("                    } else { $strat = 'duel' }",
    """                    } else {
                        # Pay did not verify as world. Duel is the
                        # fallback ONLY if the encounter is genuinely
                        # still up (or a table is open); if the screen
                        # changed to something else (a village, say),
                        # duelling a non-encounter screen would click
                        # blind and log a spurious 'aborted'.
                        if ((Get-MarathonScreen $win) -eq 'encounter' -or $tableOpen) { $strat = 'duel' }
                        else { $strat = 'resolved-other'; LogOnly '  pay did not verify as world, but the encounter itself is gone (the screen changed) - not duelling a non-encounter screen; the loop head will classify what is actually up' }
                    }""")

P.write_text(s, encoding='utf-8-sig')
print('stage 4 ok, lines:', s.count('\n'))
