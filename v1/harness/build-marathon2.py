#!/usr/bin/env python3
"""Stage 2: inject marathon runtime functions into playthrough.ps1 and
replace the deep-test main with the marathon main. Asserted replaces."""
import pathlib
P = pathlib.Path(__file__).with_name('playthrough.ps1')
s = P.read_text(encoding='utf-8-sig')

def rep(old, new, count=1):
    global s
    assert old in s, f"NOT FOUND: {old[:90]!r}"
    s = s.replace(old, new, count)

runtime = r'''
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
    param([string]$Tag)
    $base = Get-LocalBackupDir
    if (-not $base) { LogOnly '  save backup: no local backup dir available'; return $null }
    $dest = Join-Path $base ("marathon-saves-{0}-{1}" -f $Tag, (Get-Date -Format 'HHmmss'))
    try {
        New-Item -ItemType Directory -Path $dest -Force | Out-Null
        $n = 0
        foreach ($f in @(Get-ChildItem -LiteralPath $script:GameDir -File -ErrorAction SilentlyContinue |
                         Where-Object { $_.Extension -in @('.SVE', '.fce', '.map') -or $_.Name -eq 'saveDescs' })) {
            Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $dest $f.Name) -Force -ErrorAction SilentlyContinue; $n++
        }
        $sg = Join-Path $script:GameDir 'SaveGame'
        if (Test-Path -LiteralPath $sg) {
            $d2 = Join-Path $dest 'SaveGame'; New-Item -ItemType Directory -Path $d2 -Force | Out-Null
            foreach ($f in @(Get-ChildItem -LiteralPath $sg -File -ErrorAction SilentlyContinue)) {
                Copy-Item -LiteralPath $f.FullName -Destination (Join-Path $d2 $f.Name) -Force -ErrorAction SilentlyContinue; $n++
            }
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
        if ($kind -eq 'encounter') {
            $enc = Invoke-EncounterResolution -T $T -Win $w -Tag "$Tag-save"
            if ($enc -eq 'stuck') { Add-Incident 'softlock' 'Save blocked by encounter' 'encounter would not close before a save attempt'; return $false }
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
        [void](Snap-Win "$Tag-save-after-$attempt" $w)
        $diff = Compare-Snapshots $snapBefore (Get-FolderSnapshot $script:GameDir) $script:GameDir
        $saveish = @(Get-SaveishChanges $diff)
        if ($saveish.Count -gt 0) {
            $script:SaveCount++
            Add-Timeline ("save #$($script:SaveCount) verified on disk ($($saveish -join ', '))")
            [void](Backup-MarathonSaves "save$($script:SaveCount)")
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
    [void](Snap-Win "$Tag-town" $w)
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
        [void](Snap-Win "$Tag-town-$($btn.ToLower())" $w)
        [void](Dump-Tree $T "$Tag-town-$($btn.ToLower())")
        Add-Timeline "town sub-screen photographed: $btn"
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
function Invoke-MarathonDuel {
    # A campaign duel, played with the basic policy (Get-DuelPolicyAction):
    # dialogs by their button text (proven classifiers), then on the
    # table: play a hand card (left to right across the real HandClass
    # window), confirm at the table centre (attackers/OK), pass with
    # Enter. Stall = 4 unchanged beats -> remedy ladder (Enter, Space,
    # hand click, table click); 12 remedies -> 'stuck' and the caller
    # decides (kill + Resume, saves are backed up). Returns 'won',
    # 'lost', 'ended' or 'stuck' - W/L is only claimed when a result
    # screen's tree actually says so; otherwise 'ended' with photos.
    param($T, $Win, [string]$Tag, [int]$CapSec = 420)
    $end = (Get-Date).AddSeconds($CapSec)
    $stall = 0; $remedies = 0; $beats = 0; $handIdx = 0
    $prevGrid = $null
    Log '  Marathon duel policy engaged (dialogs by text, hand cards left-to-right, Enter to pass).'
    while ((Get-Date) -lt $end) {
        Check-Point 'marathon duel'
        $beats++
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -eq 0) { return 'ended' }
        $flat = Dump-Tree $T "$Tag-duel-tree"
        $table = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible }) | Select-Object -First 1
        $hand = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible }) | Select-Object -First 1
        # Dialogs first.
        $kind = ''
        $dlg = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq '#32770' -and $_.Win.Visible }) | Select-Object -First 1
        if ($dlg) {
            $titles = @($flat | Where-Object { $_.IsChild -and $_.Win.Pid -eq $dlg.Win.Pid } | ForEach-Object { $_.Win.Title })
            $btns = @(Get-VisibleButtons $flat $dlg.Win | ForEach-Object { $_.Title })
            $kind = Get-DuelDialogKind $titles $btns
            LogOnly "  duel dialog kind '$kind' (titles: $($titles -join ' | '))"
        }
        $action = Get-DuelPolicyAction $kind ($null -ne $hand) ($stall -ge 4) $stall ($null -eq $table -and $null -eq $dlg -and $beats -gt 6)
        switch ($action) {
            'done' {
                [void](Snap-Win "$Tag-duel-end" $Win)
                return 'ended'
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
            'remedy' {
                $remedies++
                if ($remedies -gt 12) {
                    [void](Snap-Win "$Tag-duel-stuck" $Win)
                    Add-Incident 'softlock' 'Duel stalled' "12 remedies at beat $beats; photographed, caller decides"
                    return 'stuck'
                }
                $r = @('Enter', 'Space', 'hand', 'table')[$remedies % 4]
                LogOnly "  duel remedy $remedies`: $r"
                if ($r -eq 'hand' -and $hand) {
                    $h = $hand.Win
                    $p = Get-FracPoint -X $h.X -Y $h.Y -W $h.W -H $h.H -Fx 0.5 -Fy 0.5
                    Invoke-ClickAt -X $p.X -Y $p.Y -Why 'duel stall remedy: a hand card'
                } elseif ($r -eq 'table' -and $table) {
                    [void](Click-Frac $table.Win 0.5 0.45 'duel stall remedy: table centre (confirm/OK)')
                } else { Send-Key $r '(duel stall remedy)' }
                $stall = 0
                Wait-Ms 800
            }
            'play-turn' {
                # One card per beat, left to right across the hand window;
                # then confirm at table centre; then pass. Verification is
                # the next beat's screenshot diff, nothing fancier - card
                # identity is NOT read (no OCR), so a click that was a
                # land, a spell or a no-op all look the same from here and
                # the log says exactly that.
                $h = $hand.Win
                $fracs = @(0.12, 0.26, 0.40, 0.54, 0.68, 0.82)
                $fx = $fracs[$handIdx % $fracs.Count]; $handIdx++
                $p = Get-FracPoint -X $h.X -Y $h.Y -W $h.W -H $h.H -Fx $fx -Fy 0.5
                Invoke-ClickAt -X $p.X -Y $p.Y -Why "duel policy: hand card at fraction $fx (play land/spell attempt $handIdx)"
                Wait-Ms 700
                if ($table) { [void](Click-Frac $table.Win 0.5 0.45 'table centre (confirm attackers / OK)') }
                Wait-Ms 500
                Send-Key 'Enter' '(pass / Done)'
                Wait-Ms 800
            }
            default {
                Send-Key 'Enter' '(pass)'
                Wait-Ms 800
            }
        }
        # Stall bookkeeping on the campaign window's picture.
        $now = Get-GridFor $Win
        if ($null -ne $now -and $null -ne $prevGrid) {
            $d = Get-GridDiff $prevGrid $now
            if ($d -ge 0 -and $d -lt 0.5) { $stall++ } else { $stall = 0 }
        }
        if ($null -ne $now) { $prevGrid = $now }
        if ($beats % 20 -eq 0) {
            [void](Snap-Win "$Tag-duel-beat$beats" $Win)
            Log ("  Duel: beat {0}, stall {1}, remedies {2}." -f $beats, $stall, $remedies)
        }
        # Back in the world (or a menu) with no table and no dialog: over.
        if (-not $table -and -not $dlg -and $beats -gt 6) {
            $kind2 = Get-MarathonScreen $Win
            if ($kind2 -eq 'world-or-other' -or $kind2 -eq 'village' -or $kind2 -eq 'menu') {
                [void](Snap-Win "$Tag-duel-end" $Win)
                return 'ended'
            }
        }
    }
    Add-Incident 'minor' 'Duel hit its time cap' "cap ${CapSec}s at beat $beats; photographed"
    [void](Snap-Win "$Tag-duel-cap" $Win)
    return 'stuck'
}
function Invoke-MarathonPhase {
    Banner 'Marathon - one long campaign session'
    [void](Backup-MarathonSaves 'start')
    $r = Start-Game -Target 'campaign' -Mode 'windowed' -Tag 'm1-marathon' -ExpectClass 'ShandalarMainClass'
    $T = $r.T
    try {
        if (-not $r.Win) {
            Add-Result 'Marathon' 'Launch' 'FAIL' 'no Shandalar window; launcher output and screenshots in the report'
            Add-Incident 'crash' 'Campaign did not launch' 'no window on the marathon launch'
            return
        }
        $win = $r.Win
        Add-Result 'Marathon' 'Launch' 'PASS' ("{0}x{1}, {2}" -f $win.W, $win.H, (Get-AspectVerdict $win.W $win.H))
        [void](Dump-Tree $T 'm1-menu')
        $menu = Snap-Win 'm1-menu' $win
        $sve = @(Get-ChildItem -LiteralPath $script:GameDir -Filter '*.SVE' -File -ErrorAction SilentlyContinue)
        $entered = $false
        if ($sve.Count -gt 0) {
            # Resume the accumulated campaign (preferred: progress builds
            # on runs 4/5's saves). Measured label, liveness-guarded.
            Log ("  Resuming the existing campaign ({0})." -f (($sve | ForEach-Object { $_.Name }) -join ', '))
            [void](Click-Frac $win 0.486 0.815 'Resume Game (measured label)')
            $after = Step-Shot $win 'm1-after-resume' $menu.Grid 1600
            $alive = ($null -ne (Update-Win $win))
            $dMenu = -1; if ($after) { $dMenu = Get-GridDiff $menu.Grid $after.Grid }
            if ((Get-StepVerdict $alive $dMenu) -eq 'PASS') { $entered = $true; Add-Timeline 'resumed the existing campaign' }
            else { Add-Incident 'minor' 'Resume did not enter' "verdict not PASS (alive=$alive, diff $(Format-Diff $dMenu)); falling back to new-game creation" }
        }
        if (-not $entered) {
            $walk = Invoke-CreationWalk -T $T -Win $win -MenuGrid $menu.Grid
            Log "  Creation walk: $($walk.Status) - $($walk.Detail)"
            if ($walk.Status -ne 'created') {
                Add-Result 'Marathon' 'Campaign entry' 'FAIL' "creation did not complete: $($walk.Detail)"
                return
            }
            $script:GoldEst = 150
            $w2 = Update-Win $win; if ($w2) { $win = $w2 }
            [void](Ensure-Foreground $win)
            Send-Key 'Enter' '(accept the pre-filled name - proven flow)'
            Wait-Ms 1200
            [void](Snap-Win 'm1-after-name' $win)
            $entered = $true
            Add-Timeline 'created a new campaign (FaceMaker flow)'
        }
        Add-Result 'Marathon' 'Campaign entry' 'PASS' 'in the game; the long session starts now'
        # First modal, if any, before the loop believes the world.
        $enc = Invoke-EncounterResolution -T $T -Win $win -Tag 'm1'
        if ($enc -eq 'stuck') { Add-Incident 'softlock' 'First encounter stuck' 'the entry encounter would not close' }
        $w2 = Update-Win $win; if ($w2) { $win = $w2 }

        $loopStart = Get-Date
        $lastSave = Get-Date
        $lastSnap = Get-Date
        $leg = 0
        $deadline = $script:RunStart.AddSeconds($script:InputCapSec)
        while ((Get-Date) -lt $deadline.AddSeconds(-120)) {
            Check-Point 'marathon loop'
            $w = Update-Win $win
            if (-not $w) {
                Add-Incident 'crash' 'Campaign window vanished mid-session' 'process tree and exit codes in the report; session ends'
                Add-Result 'Marathon' 'Session' 'FAIL' 'the game window disappeared mid-session (crash or exit); evidence in the report'
                return
            }
            $win = $w
            [void](Ensure-Foreground $win)
            $kind = Get-MarathonScreen $win
            LogOnly "  marathon loop: screen '$kind', leg $leg, saves $($script:SaveCount)"
            if ($kind -eq 'encounter') {
                $script:EncounterCount++
                $demand = 40
                $strat = Get-EncounterStrategy $script:GoldEst $demand
                Log ("  Encounter #{0}: gold estimate {1}, demand assumed {2} -> strategy {3}." -f $script:EncounterCount, $script:GoldEst, $demand, $strat)
                [void](Snap-Win "m1-encounter-$($script:EncounterCount)" $win)
                if ($strat -eq 'pay') {
                    [void](Click-Frac $win 0.452 0.666 'Pay the gold (measured)')
                    Wait-Ms 1400
                    if ((Get-MarathonScreen $win) -ne 'encounter') {
                        $script:GoldEst = [Math]::Max(0, $script:GoldEst - $demand)
                        [void]$script:DuelLog.Add("encounter $($script:EncounterCount): paid (est gold now $($script:GoldEst))")
                        Add-Timeline "encounter $($script:EncounterCount): paid"
                    } else { $strat = 'duel' }
                }
                if ($strat -eq 'duel' -or $strat -eq 'unknown') {
                    [void](Click-Frac $win 0.473 0.640 'Duel this creature (measured)')
                    Wait-Ms 2000
                    $outcome = Invoke-MarathonDuel -T $T -Win $win -Tag "m1-enc$($script:EncounterCount)" -CapSec 420
                    [void]$script:DuelLog.Add("encounter $($script:EncounterCount): duel -> $outcome")
                    Add-Timeline "encounter $($script:EncounterCount): duel $outcome"
                    if ($outcome -eq 'stuck') {
                        Add-Result 'Marathon' 'Session' 'UNKNOWN' 'a campaign duel stalled past its remedies; stopping the session with saves backed up rather than thrashing'
                        return
                    }
                }
                continue
            }
            if ($kind -eq 'village') {
                Invoke-MarathonTown -T $T -Win $win -Tag "m1-town$leg"
                continue
            }
            if ($kind -eq 'menu') {
                # Back at the menu mid-session: death/game over, most
                # likely. One Resume retry is the contract; then stop.
                [void](Snap-Win 'm1-back-at-menu' $win)
                if (-not $script:DeathRetryUsed) {
                    $script:DeathRetryUsed = $true
                    Add-Incident 'minor' 'Back at the main menu mid-session' 'character death / game over is the likely cause; photographed, one Resume retry'
                    [void](Click-Frac $win 0.486 0.815 'Resume Game (the one retry)')
                    Wait-Ms 1600
                    [void](Snap-Win 'm1-after-death-resume' $win)
                    continue
                }
                Add-Result 'Marathon' 'Session' 'UNKNOWN' 'back at the main menu a second time; photographed - the character may have died for real. Session ends here by contract.'
                return
            }
            if ($kind -eq 'facemaker' -or $kind -eq 'colour') {
                Add-Incident 'minor' 'Unexpected creation screen mid-session' "screen '$kind' during the world loop; photographed, session pauses here"
                [void](Snap-Win 'm1-unexpected-creation-screen' $win)
                return
            }
            # World (or a screen we cannot classify): snapshot cadence,
            # save cadence, then one movement leg.
            if (((Get-Date) - $lastSnap).TotalMinutes -ge 5) {
                $lastSnap = Get-Date
                [void](Snap-Win "m1-snap-$($script:SaveCount)-$leg" $win)
                [void](Dump-Tree $T "m1-snap-$leg")
                $f5before = Get-GridFor $win
                Send-Key 'F5' '(periodic status snapshot)'
                Wait-Ms 900
                [void](Snap-Win "m1-status-$leg" $win)
                Send-Key 'Esc' '(leave status)'
                Wait-Ms 700
                Add-Timeline "5-minute snapshot at leg $leg (status photographed)"
            }
            if (((Get-Date) - $lastSave).TotalMinutes -ge 10) {
                if (Invoke-MarathonSave -T $T -Win $win -Tag "m1-save$($script:SaveCount + 1)") { $lastSave = Get-Date }
                else { $lastSave = (Get-Date).AddMinutes(-5) }
                continue
            }
            $dir = Get-WaypointLeg $leg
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
            Wait-Ms 400
        }
        Add-Result 'Marathon' 'Session' 'PASS' ("time budget reached cleanly after {0} legs, {1} encounters, {2} verified saves - no unrecoverable hiccup" -f $leg, $script:EncounterCount, $script:SaveCount)
        Add-Timeline 'session ended on the time budget'
        # Final save attempt, then the polite close happens in finally.
        [void](Invoke-MarathonSave -T $T -Win $win -Tag 'm1-final')
    } finally {
        Stop-Tracked -T $T -Tag 'm1-marathon' -DialogKeys @('Y')
        LogOnly "display after marathon: $(Restore-Display 'after marathon')"
    }
}
function Write-MarathonExtras {
    $lines = @('MARATHON PLAY BOT - TIMELINE, DUELS, INCIDENTS', '')
    $lines += '--- TIMELINE ---'
    if ($script:Timeline.Count -eq 0) { $lines += '(nothing recorded)' } else { foreach ($l in $script:Timeline) { $lines += $l } }
    $lines += ''
    $lines += '--- ENCOUNTERS / DUELS ---'
    if ($script:DuelLog.Count -eq 0) { $lines += '(none)' } else { foreach ($l in $script:DuelLog) { $lines += $l } }
    $lines += ''
    $lines += ("Verified in-world saves this session: {0}" -f $script:SaveCount)
    $lines += ("Gold: an ESTIMATE only (no OCR exists for the canvas-drawn numbers); final estimate {0}." -f $script:GoldEst)
    $lines += 'Places: the screenshots are the record; town entry is logged in the timeline when the village signature fired.'
    $lines += ''
    $lines += '--- INCIDENTS (graded: crash / softlock / visual / minor) ---'
    if ($script:Incidents.Count -eq 0) { $lines += '(none - no anomaly was observed)' } else { foreach ($l in $script:Incidents) { $lines += $l } }
    Save-Text 'playthrough-timeline.txt' $lines
}

'''
anchor2 = "function Restore-Ini {"
rep(anchor2, runtime + anchor2)

# --- main replacement -----------------------------------------------------
start = s.index("try { [Console]::Title = 'MTG Restoration - Automated Deep Test' } catch { }")
main = r'''try { [Console]::Title = 'MTG Restoration - Marathon Play Bot' } catch { }
Banner 'Magic: The Gathering (1997) Restoration - MARATHON PLAY BOT'
Log ''
Log '  You do not play anything. Press Enter once and walk away.'
Log '  The bot RESUMES your Shandalar campaign (or creates one), then'
Log '  plays it for real: walks the world, tours towns, fights or pays'
Log '  off encounters, saves every ~10 minutes (verified on disk), and'
Log '  photographs everything. It stops at the time budget, a win, a'
Log '  death it cannot resume, or a hiccup it cannot get past - and'
Log '  every one of those is a photographed result, not a hang.'
Log ''
Log ("  Session length: up to {0} minutes. Change it in PLAYTHROUGH.cmd" -f $MaxMinutes)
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
'''
s = s[:start] + main

# Summary header text: retitle for the marathon.
rep("'MTG RESTORATION - AUTOMATED DEEP TEST, RUN 5'", "'MTG RESTORATION - MARATHON PLAY BOT, RUN 1'")
rep("$script:LogFile    = Join-Path $script:Report 'playthrough-log.txt'", "$script:LogFile    = Join-Path $script:Report 'playthrough-log.txt'")

P.write_text(s, encoding='utf-8-sig')
print('stage 2 ok, lines:', s.count('\n'))
