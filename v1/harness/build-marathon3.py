#!/usr/bin/env python3
"""Stage 3: marathon bot v2 - fix the campaign-duel stall of marathon
run 1 (Dec 13). Asserted replacements on playthrough.ps1, applied
AFTER build-marathon.py + build-marathon2.py. Product binaries are
never touched.

Run-1 forensics (reports/20261213-marathon1):
 * The duel policy picked the FIRST visible HandClass in the tree -
   the OPPONENT's hand ("Opponent (7)", 256x86 at (1433,537)) - and
   clicked a horizontal fraction row across it at y=580 for 67 beats.
   The PLAYER's hand is a VERTICAL LIST: "Your hand (8)" 256x494 at
   (1433,805), its Hand Card children 224x224 stacked at ~26.3px
   steps (tops 873..1057). Screenshot 012 shows the list.
 * The game was never stuck: it advanced to "Select card to
   discard." (MAGIC_TellUserClass, visible from tree 022 on) and
   waited for a click on a hand card that never came.
 * The prompt control is MAGIC_TellUserClass: its title IS the phase
   text, and it carries a real Button child (121x46 at (543,649))
   that is VISIBLE during main-phase prompts and HIDDEN during
   selection prompts (discard) - the discriminator v2 uses.
 * The standalone duel (deep run 5) hand is the same list idea at a
   bigger scale (397x705, children 341x341 at ~38.5px steps), so the
   layout rule is geometric, not campaign-vs-standalone by name.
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
rep("MARATHON PLAY BOT, run 1", "MARATHON PLAY BOT, run 2")
rep("'MTG RESTORATION - MARATHON PLAY BOT, RUN 1'", "'MTG RESTORATION - MARATHON PLAY BOT, RUN 2'")
rep("#  Windows PowerShell 5.1 compatible by construction.",
    """#   * MARATHON RUN 1 (Dec 13) LESSON, fixed in run 2: the duel policy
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
#  Windows PowerShell 5.1 compatible by construction.""")

# --- 2. pure functions: policy v2 + new helpers --------------------------
span_replace("function Get-DuelPolicyAction {", "function Get-HiccupGrade {", r'''function Get-DuelPolicyAction {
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

''')

# --- 3. self-test asserts -------------------------------------------------
asserts = r'''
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

'''
rep("    Write-Host ''\n    Write-Host (\"SelfTest:", asserts + "    Write-Host ''\n    Write-Host (\"SelfTest:")

# --- 4. gold: seed on Resume, honest display ------------------------------
rep("if ((Get-StepVerdict $alive $dMenu) -eq 'PASS') { $entered = $true; Add-Timeline 'resumed the existing campaign' }",
    """if ((Get-StepVerdict $alive $dMenu) -eq 'PASS') { $entered = $true; Add-Timeline 'resumed the existing campaign'; if ($script:GoldEst -lt 0) { $script:GoldEst = 150; LogOnly '  gold estimate seeded at 150 - photographed on THIS campaign (marathon run 1 shot 012 status panel: 150 gold, 48 food, 46/46 cards, 10 life); an estimate, adjusted only by the bot''s own pays from here' } }""")
rep('''$lines += ("Gold: an ESTIMATE only (no OCR exists for the canvas-drawn numbers); final estimate {0}." -f $script:GoldEst)''',
    '''$lines += ("Gold: an ESTIMATE only (no OCR exists for the canvas-drawn numbers); final estimate {0}." -f (Get-GoldDisplay $script:GoldEst))''')

# --- 5. the duel itself ----------------------------------------------------
span_replace("function Invoke-MarathonDuel {", "function Invoke-MarathonPhase {", r'''function Invoke-DuelExitAttempt {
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
    # 'ended', 'exited' or 'stuck' - W/L only when a tree text says so.
    param($T, $Win, [string]$Tag, [int]$CapSec = 420)
    $end = (Get-Date).AddSeconds($CapSec)
    $stall = 0; $remedies = 0; $beats = 0
    $prevCount = -2; $prevTexts = $null; $prevGrid = $null
    $tried = @{}; $turnKey = ''; $layoutLogged = $false
    Log '  Marathon duel policy v2 engaged (player hand by title, rows by child rect, prompt-driven phases).'
    while ((Get-Date) -lt $end) {
        Check-Point 'marathon duel'
        $beats++
        $alive = @(Get-AliveTracked $T)
        if ($alive.Count -eq 0) { return 'ended' }
        $flat = Dump-Tree $T "$Tag-duel-tree"
        $table = @($flat | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible }) | Select-Object -First 1
        $handE = @($flat | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
        $hand = $null; $count = -1; $layout = 'unknown'; $kids = @()
        if ($handE) {
            $hand = $handE.Win
            $count = Get-HandCountFromTitle $hand.Title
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
        # Result texts, if the game is showing one, settle W/L honestly.
        $allTitles = ($flat | ForEach-Object { $_.Win.Title }) -join ' | '
        if ($allTitles -match '(?i)you (won|win)\b|opponent (lost|has been defeated)') { [void](Snap-Win "$Tag-duel-end" $Win); return 'won' }
        if ($allTitles -match '(?i)you (lost|lose)\b|you have been defeated') { [void](Snap-Win "$Tag-duel-end" $Win); return 'lost' }
        # Turn bookkeeping: a new count or prompt = a new turn context;
        # a count INCREASE is a draw step - either way rows reset.
        $keyNow = "$count|$promptText"
        if ($keyNow -ne $turnKey) {
            if ($prevCount -ge 0 -and $count -gt $prevCount) { LogOnly "  duel: hand grew $prevCount -> $count (draw step) - row iteration reset" }
            $turnKey = $keyNow; $tried = @{}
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
            'prompt-ok' {
                if ($promptBtn) { [void](Click-WinCentre $promptBtn 'prompt OK / Done (TellUser button child, by tree rect)') }
                else { Send-Key 'Enter' '(prompt advance - no visible prompt button)' }
                Wait-Ms 800
            }
            'remedy' {
                $remedies++
                if ($remedies -gt 12) {
                    [void](Snap-Win "$Tag-duel-stuck" $Win)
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
            { $_ -in @('play-turn', 'select-card') } {
                # Next untried row, top to bottom. List layout: the real
                # child rects (strip centre). Row layout / no children:
                # fractions across the hand rect, as before.
                $idx = -1
                if ($count -gt 0) { foreach ($i in 0..($count - 1)) { if (-not $tried.ContainsKey($i)) { $idx = $i; break } } }
                if ($idx -lt 0) { $idx = 0 }
                $tried[$idx] = $true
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
                # Confirm only if the click visibly did nothing: a fresh
                # tree; if the count is unchanged, one table-centre
                # click (target/confirm) - never the phase button,
                # which would end the phase we are playing in.
                if ($action -eq 'play-turn') {
                    $flat2 = Dump-Tree $T "$Tag-duel-tree"
                    $hand2 = @($flat2 | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
                    $count2 = -1; if ($hand2) { $count2 = Get-HandCountFromTitle $hand2.Win.Title }
                    if ($count2 -eq $beforeCount -and $table) {
                        [void](Click-Frac $table.Win 0.5 0.45 'table centre (confirm target / OK after a hand click that changed no count)')
                        Wait-Ms 500
                    }
                }
                Send-Key 'Enter' '(pass / Done)'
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
        if ($beats % 20 -eq 0) {
            [void](Snap-Win "$Tag-duel-beat$beats" $Win)
            Log ("  Duel: beat {0}, hand {1}, prompt '{2}', stall {3}, remedies {4}." -f $beats, $count, $promptText, $stall, $remedies)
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
    Add-Incident 'minor' 'Duel hit its time cap' "cap ${CapSec}s at beat $beats; trying a clean exit"
    [void](Snap-Win "$Tag-duel-cap" $Win)
    if (Invoke-DuelExitAttempt -T $T -Win $Win -Tag $Tag) { return 'exited' }
    return 'stuck'
}
''')

# --- 6. session recovery: one kill + Resume per session -------------------
rep("    [void](Backup-MarathonSaves 'start')",
    "    $script:DuelRecoveryUsed = $false\n    [void](Backup-MarathonSaves 'start')")
rep("""                    if ($outcome -eq 'stuck') {
                        Add-Result 'Marathon' 'Session' 'UNKNOWN' 'a campaign duel stalled past its remedies; stopping the session with saves backed up rather than thrashing'
                        return
                    }""",
    """                    if ($outcome -eq 'stuck') {
                        if (-not $script:DuelRecoveryUsed) {
                            # The one recovery: kill the game, relaunch,
                            # Resume. Saves were backed up before the
                            # session and at every verified save, so the
                            # campaign survives this by construction.
                            $script:DuelRecoveryUsed = $true
                            Add-Incident 'softlock' 'Duel unrecoverable in place' 'clean exit failed; killing the game, relaunching and resuming (the one recovery) - saves are backed up'
                            Stop-Tracked -T $T -Tag 'm1-duel-recovery' -DialogKeys @('Y')
                            Wait-Ms 1500
                            $r2 = Start-Game -Target 'campaign' -Mode 'windowed' -Tag 'm1-recovery' -ExpectClass 'ShandalarMainClass'
                            if ($r2.Win) {
                                $T = $r2.T; $win = $r2.Win
                                [void](Dump-Tree $T 'm1-recovery-menu')
                                $menu2 = Snap-Win 'm1-recovery-menu' $win
                                [void](Click-Frac $win 0.486 0.815 'Resume Game (after duel recovery)')
                                $after2 = Step-Shot $win 'm1-after-duel-recovery' $menu2.Grid 1600
                                $alive2 = ($null -ne (Update-Win $win))
                                $d2 = -1; if ($after2) { $d2 = Get-GridDiff $menu2.Grid $after2.Grid }
                                if ((Get-StepVerdict $alive2 $d2) -eq 'PASS') {
                                    Add-Timeline 'recovered from a stuck duel: relaunched and resumed the campaign'
                                    continue
                                }
                                Add-Incident 'crash' 'Duel recovery Resume did not enter' "verdict not PASS (alive=$alive2, diff $(Format-Diff $d2)); photographed"
                            } else {
                                Add-Incident 'crash' 'Duel recovery relaunch failed' 'no campaign window after the recovery relaunch'
                            }
                        }
                        Add-Result 'Marathon' 'Session' 'UNKNOWN' 'a campaign duel stalled past its remedies and the one recovery did not restore play; stopping with saves backed up rather than thrashing'
                        return
                    }""")

P.write_text(s, encoding='utf-8-sig')
print('stage 3 ok, lines:', s.count('\n'))
