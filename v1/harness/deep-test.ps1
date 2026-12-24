# ===========================================================================
#  Magic: The Gathering (1997) Restoration - AUTOMATED DEEP TEST, run 5
#
#  The tester double-clicks DEEP-TEST.cmd, presses Enter once, and walks away.
#  Nobody plays anything. This script drives the game itself - real mouse
#  and keyboard input, the same clicks a person would make - photographs
#  every step, and leaves one zip on the Desktop. About 15 minutes at the
#  very most, usually much less.
#
#  RUN 4 ENCODES RUN 3'S FORENSICS (reports/20261211-deep3/
#  FORENSICS-RUN3.md - read it before changing any flow here):
#   * FaceMaker is SOLVED and creation COMPLETES: Wizard-arrow -> Save
#     -> Leave exited the child 0, the name screen accepted the
#     pre-filled remembered name ("Mojo Face 3" - typing into it did
#     nothing visible, Enter is the whole flow), and the game wrote
#     MAGIC3.fce/.map/.SVE (139,380 B campaign save) on disk.
#   * The screen after creation is a MODAL ENCOUNTER, not the world
#     map: a Druid, ante cards up (Wall of Wood vs Nafs Asp), "Duel
#     this Druid. / Pay 40 gold.", 150 gold in hand. Every run-3
#     F-key/movement/Shift+S probe hit that modal screen and correctly
#     did nothing - those UNKNOWNs were uninformative, not failures.
#     Run 4 classifies the encounter from the portrait's maroon
#     backdrop (probe at window fraction (0.60, 0.18)) and PAYS the
#     40 gold (measured click (0.452, 0.666)); duelling the Druid via
#     (0.473, 0.640) + an Enter-pass loop is the fallback. Only then
#     do the F-key tour, movement and the real Shift+S save run.
#   * Esc at the campaign MAIN MENU quits the game. Run 3's phase 3
#     sent Esc "back out of a slot screen", shandalar.exe exited 0
#     ("Thanks for playing."), and the Resume step then scored PASS
#     by diffing the Windows DESKTOP against the menu - the game was
#     already gone and its own log said "click skipped: window is
#     gone". Run 4: no Esc anywhere near the menu, and NO verdict is
#     believed unless the target window is alive (Get-StepVerdict).
#   * With a campaign .SVE on disk the menu enables RESUME (bright
#     gold), not Load (still greyed - Load wants a named slot save
#     from the in-world Shift+S flow). Phase 3 clicks Resume, clears
#     the encounter it lands in, and only tries Load when phase 2
#     actually made a slot save.
#   * Duel dialogs are decided by the coin toss: player takes the
#     first turn -> the ante dialog ("&Start the duel", run 2);
#     opponent takes it -> an informational RESULT dialog ("Sienetta
#     won the toss / and has chosen to draw first.", its Play/Draw
#     buttons HIDDEN, hands still (0)), which run 3 misread as
#     "unexpected". Run 4 classifies #32770 dialogs by their child
#     statics (Get-DuelDialogKind) and dismisses the result dialog by
#     clicking it, then Enter, then Space - never Esc.
#   * RUN 5: run 4 met the third toss outcome - the PLAYER won ("You
#     won the coin toss." / "Would you like to:") and its Play/Draw
#     buttons are REAL and VISIBLE (tree 041), where run 3's result
#     dialog had them hidden. Get-DuelDialogKind now returns
#     'toss-choice' when a visible Play/Draw button accompanies the
#     "won the toss" statics, and the duel loop clicks "Play first" by
#     child text, then loops back into the same dispatch (the ante
#     dialog or the deal follows). All three variants are handled by
#     one classification loop; nothing else changed behaviourally.
#   * Deck filter is CLOSED as an automated test: three runs, the
#     corrected click (0.304, 0.5) included, produced the identical
#     8.50% "ON diff", which is the strip's scroll snapping home when
#     the filter bar is clicked - the measurement, not the filter.
#     Run 4 photographs the filter row once and records MANUAL.
#  Character creation is still a STATE WALKER (run 1 proved the spawn
#  order is not fixed). The world map, the save-slot layout and the
#  resumed-game flow are still first contact: photographed candidates,
#  tight caps, UNKNOWN is a verdict.
#
#  Phases: 0 setup (FaceMaker decontamination, backups, displays)
#          1 deck builder canary (proves the input pipeline end to end)
#          2 campaign: new game -> FaceMaker -> name -> world -> F-keys ->
#            movement -> save -> deck screen -> quit
#          3 campaign relaunch: Load, or Resume as fallback
#          4 duel: shell -> Solo Duel -> Start Match -> passive Enter-pass
#            duel (losing is success), plus a duel_aspect A/B screenshot
#            pair if the shipped ini carries that knob
#          5 fullscreen campaign, game process killed on purpose, to prove
#            the LAUNCHER puts the displays back after a crash
#          then: displays restored no matter what, summary, zip.
#
#  Safety, in one place:
#   * TEST COPY ONLY. The default (and only auto-detected) install is
#     C:\Games\Magic-DOTP-v3.0-InstallAudit-20261007\Program. A path under
#     the Clean baseline is refused outright; Clean is only ever READ, to
#     fetch the pristine FaceMaker.exe from.
#   * The one game file this script writes is that FaceMaker.exe restore
#     (pre-approved; the October DPI fixture is backed up first, with
#     hashes). Everything else the game writes through its own UI. Saves,
#     profile and decks are backed up before we drive.
#   * Only processes descended from a launcher THIS script started are ever
#     closed or killed, tracked by PID with handles held. Never by name.
#   * Every step is capped, every phase is capped, the whole run is capped.
#     Display restore runs in a finally block - abort, crash or timeout.
#   * Ctrl+Alt+Q stops the input at the next check (within about a second)
#     and still runs cleanup and writes the report. Closing this window is
#     the crude option; no cleanup of ours can run then.
#   * No admin, no network, no OCR, no settings changed (the duel_aspect A/B
#     edits the restoration's OWN ini for one launch and puts the exact
#     original bytes back, verified by hash).
#   * Screenshots show the game window and sometimes a whole monitor.
#     Close anything private first; look inside the zip before sending it.
#
#  Windows PowerShell 5.1 compatible by construction: no ternary, no null
#  coalescing, no pipeline chains, no PS7-only cmdlets or parameters.
#  -SelfTest runs the pure functions (fraction maths, grid diff, budget,
#  ini toggling) with no Windows APIs at all, on any PowerShell.
# ===========================================================================
param(
    [string]$GamePath = '',
    [string]$CleanPath = 'C:\Games\Magic-DOTP-v3.0-Clean',
    [int]$MaxMinutes = 15,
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
$script:Report     = Join-Path $env:TEMP ("MTG-Deep-Test-Report-" + $script:Stamp)
$script:ShotDir    = Join-Path $script:Report 'screenshots'
$script:TreeDir    = Join-Path $script:Report 'window-trees'
$script:BackupDir  = Join-Path $script:Report 'backup'
$script:LogFile    = Join-Path $script:Report 'deep-test-log.txt'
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
                [System.Drawing.Imaging.Encoder]::Quality, [long]92)
            $Bitmap.Save($Path, $codec, $pars)
            return
        }
    }
    $Bitmap.Save($Path, [System.Drawing.Imaging.ImageFormat]::Png)
}
function Snap-Rect {
    # Photograph a rect, number it, grid it. Returns @{Grid;File;X;Y;W;H} or
    # $null. Campaign-sized crops are PNG (pixel-exact text); 4K duel/deck
    # crops are JPEG 92, because forty 4K PNGs is a zip nobody wants to send.
    param([string]$Name, [int]$X, [int]$Y, [int]$W, [int]$H)
    try {
        $cap = Get-CaptureBitmap -X $X -Y $Y -W $W -H $H
        if (-not $cap) { LogOnly "screenshot $Name skipped: rect ${W}x${H} at ($X,$Y) off-desktop or tiny"; return $null }
        try {
            $grid = Get-BitmapGrid $cap.Bitmap
            $script:ShotCount++
            $ext = 'png'; if (([int64]$cap.W * $cap.H) -gt 3000000) { $ext = 'jpg' }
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
    param([string]$Name, $Win)
    $w = Update-Win $Win
    if (-not $w) { $w = $Win }
    if (-not $w) { LogOnly "screenshot $Name skipped: no window"; return $null }
    return Snap-Rect -Name $Name -X $w.X -Y $w.Y -W $w.W -H $w.H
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
                     Where-Object { $_.Extension -in @('.scn', '.sav') })) {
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
    & $add 'MTG RESTORATION - AUTOMATED DEEP TEST, RUN 5'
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
    & $add 'How to read this: run 5 encodes run 4''s forensics. Run 4 proved'
    & $add 'the campaign end to end (creation, world map, movement, in-world'
    & $add 'save on disk, Resume AND Load round-trips, fullscreen restore).'
    & $add 'The one UNKNOWN left was the duel''s PLAYER-WON coin-toss dialog'
    & $add '("You won the coin toss." with real "Play first"/"Draw first"'
    & $add 'buttons, run 4 tree 041) - run 5 classifies it as toss-choice and'
    & $add 'clicks "Play first" by text, then the ante dialog as before, so'
    & $add 'all three toss outcomes are handled. Every PASS still requires'
    & $add 'the target window ALIVE. Deck filter is MANUAL: photographed for'
    & $add 'a human glance, automated judging closed (FORENSICS-RUN3.md SS6).'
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

try { [Console]::Title = 'MTG Restoration - Automated Deep Test' } catch { }
Banner 'Magic: The Gathering (1997) Restoration - AUTOMATED DEEP TEST'
Log ''
Log '  You do not play anything. Press Enter once and walk away.'
Log '  The script drives the deck builder, a new Shandalar campaign through'
Log '  FaceMaker to the world and a save, a relaunch and load, a passive'
Log '  duel against the AI, and one fullscreen crash test. About 15 minutes'
Log '  at the very most, usually much less, then one zip on your Desktop.'
Log ''
Log '  Before you press Enter:'
Log '    * Close anything private - screenshots show the game, and sometimes'
Log '      a whole monitor.'
Log '    * Hands off the mouse and keyboard while it runs, and do not'
Log '      disconnect the remote session or let the PC lock. Your cursor'
Log '      WILL move by itself. That is the test.'
Log '    * The screen will switch to 1024x768 once, near the end, and back.'
Log '    * To stop it early: hold Ctrl+Alt+Q for a second. Cleanup and the'
Log '      report still happen.'
Log ''
Log '  It only touches the TEST COPY of the game. It restores the pristine'
Log '  FaceMaker.exe into it from Clean (fixture backed up, Clean only read),'
Log '  backs up saves first, and puts your displays back no matter what.'
Log ''
if (-not $NoPause) { [void](Read-Host '  Press Enter to start (or close this window to do nothing)') }

# The clock starts when the work does, not while the tester reads the above.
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
        [DeepNative]::MinimizeConsole()   # so it never covers the game or steals focus
        # Caps sum to less than the driving budget on purpose: one stuck
        # screen cannot eat the phases after it.
        Invoke-Phase 'Deck'       120 { Invoke-DeckPhase }
        Invoke-Phase 'Campaign'   270 { Invoke-CampaignPhase }
        Invoke-Phase 'Load'       120 { Invoke-LoadPhase }
        Invoke-Phase 'Duel'       230 { Invoke-DuelPhase }
        Invoke-Phase 'Fullscreen'  75 { Invoke-FullscreenKillPhase }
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
            Add-Result 'Safety' 'Game binaries unchanged' 'FAIL' ("program files changed during the run: {0} - hashes are in game-folder-diff.txt" -f ($loud -join ', '))
        } else {
            Add-Result 'Safety' 'Game binaries unchanged' 'PASS' 'no .exe/.dll changed except the deliberate FaceMaker restore in phase 0'
        }
        Copy-Evidence $diff
        Resolve-CardArtVerdict
    } catch { LogOnly "evidence collection failed: $($_.Exception.Message)" }
}
try { Save-CrashEvents } catch { }
if ($displayVerdict -eq 'already') {
    Add-Result 'Safety' 'Displays at the end' 'PASS' 'exactly as recorded at the start'
} elseif ($displayVerdict -eq 'harness') {
    Add-Result 'Safety' 'Displays at the end' 'PASS' 'the harness backstop had to put them back (a finding about the game/launcher, noted above)'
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
    $zipPath = Join-Path $desktop ("MTG-Deep-Test-Report-" + $script:Stamp + '.zip')
    # Defence in depth, whatever any phase copied: no .exe/.dll/.bak leaves
    # this PC in the report. Anything found is moved to the local backup
    # folder (or deleted from the report copy if even that fails), loudly.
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
            Log ("  Kept a binary OUT of the report zip: {0} ({1})" -f $stray.FullName, $(if ($moved) { "moved to $localDir" } else { 'deleted from the report copy' })) 'Yellow'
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
    Log "  Report zip on your Desktop: $zipPath  ($size MB)" 'Green'
    Log '  Send that one file back. Look inside first if you like - SUMMARY.txt'
    Log '  is the plain-English version, screenshots are numbered in order.'
} catch {
    Log "  !! Zipping failed: $($_.Exception.Message)" 'Red'
    Log "  !! The report folder itself is complete, here: $script:Report" 'Red'
    Log '  !! Right-click it > Send to > Compressed folder, and send that.' 'Red'
}
Log ''
Log "  (Unzipped report kept at $script:Report )"
if (-not $NoPause) { [void](Read-Host '  Press Enter to close') }
exit 0
