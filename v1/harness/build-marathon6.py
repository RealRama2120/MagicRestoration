#!/usr/bin/env python3
"""Stage 6: marathon bot v5 - ROBUST: local OCR, a generic overlay
handler, the story-panel fix, and self-diagnosis. Asserted
replacements on playthrough.ps1, applied AFTER build-marathon.py
through build-marathon5.py (the 1-4 chain still regenerates the
shipped v3 harness byte-identically; the 1-5 chain regenerates
the shipped v4 harness byte-identically). Product binaries are
never touched.

RUN-4 FORENSICS (MTG-Playthrough-Report-20261220-0824, Dec 20
08:24, 5.1 min, session UNKNOWN): attempt 1 resumed fine (run 3's
death never persisted - confirmed). Both duels stalled IDENTICALLY
against the Troll Shaman, a Red Wizardess territory guardian: the
duel table loaded (hand (6), opponent (7), a Swamp in play, the
Phase indicator) BUT the encounter narrative panel stayed open
over the table's lower centre - a dark box with yellow text
("...who enter the domain of the Mighty Red Wizardess must pay
for the privilege... duel this Troll Shaman") - and the game
waits for that panel to be dismissed. Beat-20 and beat-60 frames
are byte-identical; 12 remedies (TellUser / Enter / hand clicks)
never touched the panel; stall -> clean exit failed -> kill /
relaunch / Resume -> the same encounter, the same stall ->
session UNKNOWN at 5.1 minutes. Zero crashes, binaries unchanged,
displays restored, integrity gates held (0 fake results).

CALIBRATION (measured here on the actual frames, Python/PIL,
region x 0.44-0.62, y 0.52-0.67 of the game window; dark =
R<70,G<70,B<110; yellow = R>140,G>100,B<90):
 * run-4 stuck frame (POSITIVE): dark 0.740, yellow 0.160.
 * marathon run 1 duel frames 009-012: dark 0.747, yellow 0.147 -
   ALSO POSITIVE, not negatives: run 1's Druid duel had the same
   panel up ("...domain of the Mighty Green Wizard... 40 gold")
   in every beat frame. The panel is a general feature of
   campaign encounter duels, not a guardian-only quirk.
 * deep run 5 standalone duel frames (true negatives): duel table
   dark 0.012 / yellow 0.010; e15 0.002/0.000; e45 0.006/0.004;
   e60 (dark board) 0.364/0.004; duel end 0.006/0.004; first
   table 0.156/0.000; ante dialog (full screen) 0.019/0.002;
   toss choice 0.005/0.000.
 Thresholds dark >= 0.50 AND yellow >= 0.03 separate every frame
 with wide margins on both axes. Panel box (run-4 frame):
 x 0.428-0.628, y 0.508-0.677 -> click centre (0.528, 0.592).

SCOPE UPGRADE (Dec 20): "I can't keep going back and
forth like this... If you need to implement a local AI model or
something within the marathon bot to make it smarter, please do
so... I just want it done." V5 therefore adds:
 1. LOCAL OCR via the OS: Windows.Media.Ocr (WinRT) driven from
    PowerShell 5.1 (PLAYTHROUGH.cmd launches powershell.exe 5.1,
    whose WinRT projection supports this; no downloads, no cloud,
    no new binaries). The runtime SELF-TESTS OCR at session start
    (renders a known text image, OCRs it, verdict by the pure
    Get-OcrSelfTestVerdict) and logs OCR-OK / OCR-UNAVAILABLE in
    the summary; unavailable degrades to exact v4 behaviour.
 2. OCR-DRIVEN READING: the player's hand strip (card NAMES via
    a shipped card table for the green starter pool + common
    Shandalar cards; the pilot plays lands by name first, then
    the most expensive spells first - the game still refuses
    what cannot be played); prompt/panel text logged at every
    stall ("stalled; screen says X"); world status strip OCR
    (gold/food/cards/life) replacing the gold ESTIMATE with a
    reading where it succeeds.
 3. GENERIC OVERLAY HANDLER (subsumes the panel fix): screenshot
    + full-window OCR + the panel detector; actionable words
    (OK / Yes / Leave / Duel / Pay / No / Flee / Concede) are
    clicked by tree text first, OCR word rect second; narrative
    with no labelled control gets the panel-centre click. Every
    action is photographed and logged WITH the OCR text that
    justified it. It runs at every duel start, as stall remedy
    #1, and at encounter-resolution checks.
 4. HARDENED STATE MACHINE: transitions get a two-signal verdict
    (Get-TransitionVerdict: tree + OCR + pixel); unknown screens
    are registered as their own incident class with PNG + tree +
    OCR evidence, then the generic handler, then the existing
    recovery ladder (dismiss -> clean exit -> relaunch+Resume ->
    fresh attempt). Session-ending still requires the existing
    two-unrecoverable rule at the attempt level (unchanged).
 5. SELF-DIAGNOSIS: SUMMARY.txt and the timeline gain a "WHAT
    THE BOT COULDN'T READ/HANDLE" section: OCR status, every
    unknown screen with its OCR text, every hand card the OCR
    read that the card table does not know.
 All v3/v4 integrity gates are untouched (verified by diff after
 generation, same as v4's check). JPEG economy unchanged (OCR
 inputs are small crops or infrequent key frames).
"""
import pathlib
P = pathlib.Path(__file__).with_name('playthrough.ps1')
s = P.read_text(encoding='utf-8-sig')

def rep(old, new, count=1):
    global s
    assert old in s, f"NOT FOUND: {old[:90]!r}"
    s = s.replace(old, new, count)

def span_replace(start_marker, end_marker, new_text):
    global s
    a = s.index(start_marker)
    b = s.index(end_marker, a)
    s = s[:a] + new_text + s[b:]

# --- 1. version labels + header lesson ------------------------------------
rep("MARATHON PLAY BOT, run 4", "MARATHON PLAY BOT, run 5")
rep("'MTG RESTORATION - MARATHON PLAY BOT, RUN 4'", "'MTG RESTORATION - MARATHON PLAY BOT, RUN 5'")
rep("""#     (parser + 40-card plan) runs at every checkpoint - while the
#     editor itself is only READ (its tree exposes the deck total,
#     never card names), never guess-clicked.
#  Windows PowerShell 5.1 compatible by construction.""",
    """#     (parser + 40-card plan) runs at every checkpoint - while the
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
#  Windows PowerShell 5.1 compatible by construction.""")

# --- 2. pure functions ------------------------------------------------------
rep("function Get-HiccupGrade {", r'''function Get-StoryPanelVerdict {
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
    # Shandalar cards (classic card data - name, total mana cost,
    # colour, type). It exists so OCR'd hand names become plays:
    # lands by name, spells ordered by cost. Cards not in the
    # table are reported as unknown (self-diagnosis), never
    # invented. Type Removal marks the removal the deck plan and
    # the pilot both prize.
    return @(
        @{ Name = 'Forest'; Cost = 0; Colour = 'G'; Type = 'Land' },
        @{ Name = 'Swamp'; Cost = 0; Colour = 'B'; Type = 'Land' },
        @{ Name = 'Plains'; Cost = 0; Colour = 'W'; Type = 'Land' },
        @{ Name = 'Island'; Cost = 0; Colour = 'U'; Type = 'Land' },
        @{ Name = 'Mountain'; Cost = 0; Colour = 'R'; Type = 'Land' },
        @{ Name = 'Oasis'; Cost = 0; Colour = 'A'; Type = 'Land' },
        @{ Name = 'Llanowar Elves'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Fyndhorn Elves'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Scryb Sprites'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Shanodin Dryads'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Birds of Paradise'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Nafs Asp'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Wall of Wood'; Cost = 1; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Giant Growth'; Cost = 1; Colour = 'G'; Type = 'Spell' },
        @{ Name = 'Fog'; Cost = 1; Colour = 'G'; Type = 'Spell' },
        @{ Name = 'Grizzly Bears'; Cost = 2; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Elvish Archers'; Cost = 2; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Regeneration'; Cost = 2; Colour = 'G'; Type = 'Spell' },
        @{ Name = 'Hurricane'; Cost = 2; Colour = 'G'; Type = 'Spell' },
        @{ Name = 'Tranquility'; Cost = 2; Colour = 'G'; Type = 'Spell' },
        @{ Name = 'Killer Bees'; Cost = 3; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Giant Spider'; Cost = 4; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'War Mammoth'; Cost = 4; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Ironroot Treefolk'; Cost = 5; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Durkwood Boars'; Cost = 5; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Craw Wurm'; Cost = 6; Colour = 'G'; Type = 'Creature' },
        @{ Name = 'Amulet of Kroog'; Cost = 2; Colour = 'A'; Type = 'Artifact' },
        @{ Name = 'Wooden Sphere'; Cost = 1; Colour = 'A'; Type = 'Artifact' },
        @{ Name = 'Weakness'; Cost = 1; Colour = 'B'; Type = 'Spell' },
        @{ Name = 'Black Knight'; Cost = 2; Colour = 'B'; Type = 'Creature' },
        @{ Name = 'Drudge Skeletons'; Cost = 2; Colour = 'B'; Type = 'Creature' },
        @{ Name = 'Terror'; Cost = 2; Colour = 'B'; Type = 'Removal' },
        @{ Name = 'Bog Wraith'; Cost = 4; Colour = 'B'; Type = 'Creature' },
        @{ Name = 'Zephyr Falcon'; Cost = 2; Colour = 'U'; Type = 'Creature' },
        @{ Name = 'Lightning Bolt'; Cost = 1; Colour = 'R'; Type = 'Removal' },
        @{ Name = 'Hill Giant'; Cost = 4; Colour = 'R'; Type = 'Creature' },
        @{ Name = 'White Knight'; Cost = 2; Colour = 'W'; Type = 'Creature' },
        @{ Name = 'Mesa Pegasus'; Cost = 2; Colour = 'W'; Type = 'Creature' },
        @{ Name = 'Savannah Lions'; Cost = 1; Colour = 'W'; Type = 'Creature' },
        @{ Name = 'Benalish Hero'; Cost = 1; Colour = 'W'; Type = 'Creature' },
        @{ Name = 'Swords to Plowshares'; Cost = 1; Colour = 'W'; Type = 'Removal' },
        @{ Name = 'Disenchant'; Cost = 2; Colour = 'W'; Type = 'Removal' }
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

function Get-HiccupGrade {''')
print('stage 6 part 1 staged')

# --- 3. self-test asserts ---------------------------------------------------
asserts = r'''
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

'''
rep("    Write-Host ''\n    Write-Host (\"SelfTest:", asserts + "    Write-Host ''\n    Write-Host (\"SelfTest:")

# --- 4. script-level state --------------------------------------------------
rep("$script:DuelOutcomes = @{ won = 0; lost = 0; ended = 0; aborted = 0; exited = 0; stuck = 0; paid = 0 }",
    """$script:DuelOutcomes = @{ won = 0; lost = 0; ended = 0; aborted = 0; exited = 0; stuck = 0; paid = 0 }
$script:OcrEngine = $null
$script:OcrStatus = 'not tested'
$script:WinRtAsTask = $null
$script:GoldSource = 'estimate'
$script:PanelDismissals = 0
$script:UnknownScreens = New-Object System.Collections.ArrayList
$script:UnknownCards = @{}""")

# --- 5. runtime: WinRT OCR plumbing ------------------------------------------
rep("function Invoke-MarathonPhase {", r'''function Initialize-WinRtAwait {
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
    param($T, $Win, [string]$Tag, [string]$Context, [bool]$RegisterUnknown = $true)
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
function Invoke-MarathonPhase {''')
print('stage 6 part 2 staged')

# --- 6. marathon phase: OCR self-test at session start -----------------------
rep("""    Banner 'Marathon - relentless campaign session (v4)'
    [void](Backup-MarathonSaves 'start')""",
    """    Banner 'Marathon - relentless campaign session (v5)'
    [void](Backup-MarathonSaves 'start')
    # V5: OCR is a session-level capability, established ONCE and
    # reported honestly. Unavailable is not a failure of the run -
    # it is a fact in the summary, and every OCR consumer degrades
    # to exact run-4 behaviour.
    if (Initialize-Ocr) { $script:OcrStatus = Test-OcrSelfTest }
    else { $script:OcrStatus = 'OCR-UNAVAILABLE' }
    Log ("  OCR (Windows' own engine, local): {0}" -f $script:OcrStatus) $(if ($script:OcrStatus -eq 'OCR-OK') { 'Cyan' } else { 'Yellow' })
    if ($script:OcrStatus -ne 'OCR-OK') { Log '  The bot will play exactly as run 4 did (tree + pixels) and will say what it could not read in the self-diagnosis section.' 'Yellow' }
    Add-Timeline "OCR self-test at session start: $($script:OcrStatus)\"""")

# --- 7. duel: v5 banner line, panel sweep + generic sweep at start -----------
rep("    Log '  Marathon duel policy v4 engaged (v3 outcome integrity unchanged; pilot upgrades: full main phases - no phase-ending Enter after a card plays - counted attack heuristic, block prompts declined; card identities are not exposed, so playable-card attempts rely on the game refusing what cannot be played).'",
    """    Log '  Marathon duel policy v5 engaged (v3 outcome integrity and the v4 pilot unchanged; v5 adds: the story-panel sweep before the loop settles, OCR hand reading - lands by name first, then the most expensive spells - and the generic overlay handler as stall remedy 1).'
    # V5 STORY PANEL SWEEP (run 4's blocker): poll for the duel
    # table; when it is up, run the detector-gated dismissal
    # BEFORE the policy loop settles. No detector fire, no click.
    foreach ($pi in 1..6) {
        if (@(Get-AliveTracked $T).Count -eq 0) { break }
        $flatP = Dump-Tree $T "$Tag-duel-tree"
        $tblP = @($flatP | Where-Object { -not $_.IsChild -and $_.Win.ClassName -eq 'MAGICGAME_MainClass' -and $_.Win.Visible })
        if ($tblP.Count -eq 0) { Wait-Ms 700; continue }
        $pd = Invoke-StoryPanelDismiss -T $T -Win $Win -Tag $Tag -Context 'duel start'
        if ($pd -eq 'dismissed') { $script:PanelDismissals++; Log '  Story panel dismissed at duel start - the table is free (run 4 stalled behind it for the whole duel).' 'Green' }
        break
    }
    # One generic overlay sweep at duel start (labelled controls
    # the scripted flows do not know, photographed + OCR-logged;
    # a quiet sweep registers nothing).
    $ghStart = Invoke-GenericOverlayHandler -T $T -Win $Win -Tag $Tag -Context 'duel start' -RegisterUnknown $false
    if ($ghStart -ne 'none') { LogOnly "  generic handler acted at duel start: '$ghStart'" }""")

# --- 8. duel: OCR hand reading drives the row order ---------------------------
rep("    $mulliganLogged = $false; $blockLoggedKey = ''",
    "    $mulliganLogged = $false; $blockLoggedKey = ''\n    $playOrder = @(); $handCards = @()")
rep("""            $turnKey = $keyNow; $tried = @{}
        }""",
    """            $turnKey = $keyNow; $tried = @{}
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
        }""")
rep("                if ($count -gt 0) { foreach ($i in 0..($count - 1)) { if (-not $tried.ContainsKey($i)) { $idx = $i; break } } }",
    """                if ($count -gt 0) {
                    foreach ($i in $playOrder) { if ($i -lt $count -and -not $tried.ContainsKey($i)) { $idx = $i; break } }
                    if ($idx -lt 0) { foreach ($i in 0..($count - 1)) { if (-not $tried.ContainsKey($i)) { $idx = $i; break } } }
                }""")
rep("""                $tried[$idx] = $true
                $beforeCount = $count""",
    """                $tried[$idx] = $true
                if ($handCards.Count -gt $idx) { LogOnly ("  pilot plays row {0}: '{1}' (OCR hand; cost {2}, {3}) - {4}" -f ($idx + 1), $handCards[$idx].Name, $handCards[$idx].Cost, $handCards[$idx].Type, $action) }
                $beforeCount = $count""")

# --- 9. duel: remedy #1 = panel / generic handler, ladder unchanged -----------
rep("""            'remedy' {
                $remedies++""",
    """            'remedy' {
                # V5 REMEDY #1, before the v4 ladder (unchanged
                # below): a detected story panel is dismissed
                # first; otherwise, on the first stall of the
                # duel, the generic overlay handler reads the
                # screen and acts on what it says. A dismissal is
                # progress: stall resets, NO ladder remedy is
                # consumed. The stall is logged READABLY either
                # way - prompt text plus, via the handler, OCR.
                Add-Timeline ("duel stall at beat {0}: prompt '{1}', stall {2} - remedies in order: story panel, generic handler, ladder" -f $beats, $promptText, $stall)
                $skipLadder = $false
                $stallAction = Get-StallRemedyAction (Test-StoryPanel $Win) $script:PanelDismissals $remedies
                if ($stallAction -eq 'dismiss-panel') {
                    $script:PanelDismissals++
                    $pd = Invoke-StoryPanelDismiss -T $T -Win $Win -Tag $Tag -Context 'duel stall remedy 1'
                    if ($pd -eq 'dismissed') { $skipLadder = $true; $stall = 0; Log '  Stall remedy 1: story panel dismissed - stall counter reset, ladder untouched.' 'Green' }
                } elseif ($remedies -eq 0) {
                    $gh = Invoke-GenericOverlayHandler -T $T -Win $Win -Tag $Tag -Context 'duel stall'
                    if ($gh -ne 'none') { $skipLadder = $true; $stall = 0; LogOnly "  generic handler resolved the stall ('$gh') - ladder untouched" }
                }
                if (-not $skipLadder) {
                $remedies++""")
rep("""                } else { Send-Key $r '(duel stall remedy)' }
                $stall = 0
                Wait-Ms 800
            }""",
    """                } else { Send-Key $r '(duel stall remedy)' }
                $stall = 0
                Wait-Ms 800
                }
            }""")

# --- 10. encounter checks: generic handler ------------------------------------
rep("                if ($enc -eq 'stuck') { Add-Incident 'softlock' 'First encounter stuck' 'the entry encounter would not close' }",
    """                if ($enc -eq 'stuck') { Add-Incident 'softlock' 'First encounter stuck' 'the entry encounter would not close' }
                if ($enc -eq 'stuck') { $ghE = Invoke-GenericOverlayHandler -T $T -Win $win -Tag "$tagA-entry" -Context 'entry encounter check'; if ($ghE -ne 'none') { LogOnly "  generic handler acted at the entry encounter check ('$ghE')" } }""")
rep("                                    LogOnly '  encounter NOT verified resolved: no world screen after the duel - the streak keeps counting'",
    """                                    LogOnly '  encounter NOT verified resolved: no world screen after the duel - the streak keeps counting'
                                    $ghE = Invoke-GenericOverlayHandler -T $T -Win $win -Tag "$tagA-enc$($script:EncounterCount)" -Context 'encounter resolution check'
                                    if ($ghE -ne 'none') { LogOnly "  generic handler acted at the encounter check ('$ghE') - the loop head will re-classify" }""")

# --- 11. world status OCR at the snapshot cadence ------------------------------
rep("""                        Send-Key 'Esc' '(leave status)'
                        Wait-Ms 700
                        Add-Timeline "5-minute snapshot at leg $leg (status photographed)\"""",
    """                        Send-Key 'Esc' '(leave status)'
                        Wait-Ms 700
                        [void](Read-WorldStatusOcr $win "$tagA-statusocr-$leg")
                        Add-Timeline "5-minute snapshot at leg $leg (status photographed)\"""")

# --- 12. timeline: gold source + self-diagnosis --------------------------------
rep("""    $lines += ("Gold: an ESTIMATE only (no OCR exists for the canvas-drawn numbers); final estimate {0}." -f (Get-GoldDisplay $script:GoldEst))""",
    """    if ($script:GoldSource -eq 'OCR reading') { $lines += ("Gold: read by OCR from the world status strip during the session (source: OCR reading); final value {0}." -f (Get-GoldDisplay $script:GoldEst)) }
    else { $lines += ("Gold: an ESTIMATE only (OCR never produced a clean status-strip reading this session); final estimate {0}." -f (Get-GoldDisplay $script:GoldEst)) }
    $lines += ''
    $lines += "--- WHAT THE BOT COULDN'T READ/HANDLE (v5 self-diagnosis) ---"
    $lines += ("OCR (Windows engine, self-tested at session start): {0}" -f $script:OcrStatus)
    $lines += ("Story panels dismissed this session: {0}" -f $script:PanelDismissals)
    if ($script:UnknownScreens.Count -eq 0) { $lines += 'Unknown screens: none registered.' } else { $lines += 'Unknown screens (context [tag]: OCR text):'; foreach ($u in $script:UnknownScreens) { $lines += "  $u" } }
    if ($script:UnknownCards.Count -eq 0) { $lines += 'Hand tokens OCR read but not in the card table: none.' } else { $lines += ("Hand tokens OCR read but not in the card table: {0}" -f ((@($script:UnknownCards.Keys) | Sort-Object) -join ', ')) }""")

# --- 13. summary: run-5 boilerplate + self-diagnosis section --------------------
span_replace("    & $add 'How to read this: MARATHON RUN 4 encodes marathon run 3''s'",
             "    $lastPhase = ''",
    """    & $add 'How to read this: MARATHON RUN 5 encodes marathon run 4''s'
    & $add 'forensics. Run 4 (Dec 20, 08:24) resumed cleanly - run 3''s'
    & $add 'death had indeed never persisted - then stalled TWICE on'
    & $add 'the same screen: the Troll Shaman duel table loaded (hand'
    & $add '(6), a Swamp in play) but the encounter NARRATIVE PANEL'
    & $add '(dark box, yellow text: "...pay for the privilege... duel'
    & $add 'this Troll Shaman") stayed open over it, and the game waits'
    & $add 'for that panel to be dismissed. Twelve remedies never'
    & $add 'touched it; kill/relaunch/Resume met the same panel; the'
    & $add 'session ended UNKNOWN at 5.1 minutes - with zero crashes'
    & $add 'and every integrity gate holding (no fake results). Run 5'
    & $add 'detects the panel by its calibrated colour signature'
    & $add '(panel frames: dark 0.74 / yellow 0.16; mid-duel frames:'
    & $add '<= 0.36 / <= 0.01) and clicks its centre - ONLY when the'
    & $add 'detector fires - at duel start and as stall remedy 1.'
    & $add 'Run 5 also READS the game with Windows'' own OCR engine'
    & $add '(local, self-tested at session start; the verdict is a'
    & $add 'line in this summary): hand card names steer the pilot'
    & $add '(lands by name first, then the most expensive spells),'
    & $add 'prompt and panel text is logged at every stall, the world'
    & $add 'status strip replaces the gold estimate with a reading'
    & $add 'where it reads cleanly, and a generic overlay handler'
    & $add '(screenshot + OCR + panel detector) is the first remedy'
    & $add 'for any screen nobody scripted. Unknown screens are'
    & $add 'registered with their OCR text in the self-diagnosis'
    & $add 'section below instead of ending the session. All v3/v4'
    & $add 'integrity gates are unchanged; if OCR was unavailable,'
    & $add 'everything above degrades to exact run-4 behaviour and'
    & $add 'the self-diagnosis section says so.'
    & $add ''
""")
rep("""    & $add ''
    & $add '--- WHAT CHANGED IN THE GAME FOLDER ---'""",
    """    & $add ''
    & $add "--- WHAT THE BOT COULDN'T READ/HANDLE (v5 self-diagnosis) ---"
    & $add ("OCR (Windows engine, self-tested at session start): {0}" -f $script:OcrStatus)
    & $add ("Gold source this session: {0}" -f $script:GoldSource)
    & $add ("Story panels dismissed: {0}" -f $script:PanelDismissals)
    if ($script:UnknownScreens.Count -eq 0) { & $add 'Unknown screens: none registered.' } else { & $add 'Unknown screens (context [tag]: OCR text):'; foreach ($u in $script:UnknownScreens) { & $add "  $u" } }
    if ($script:UnknownCards.Count -eq 0) { & $add 'Hand tokens OCR read but not in the card table: none.' } else { & $add ("Hand tokens OCR read but not in the card table: {0}" -f ((@($script:UnknownCards.Keys) | Sort-Object) -join ', ')) }
    & $add ''
    & $add '--- WHAT CHANGED IN THE GAME FOLDER ---'""")

# --- 14. main banner: one line on the new senses --------------------------------
rep("""Log ("  Campaign attempts: up to {0}. Death restarts the campaign." -f $MaxAttempts)""",
    """Log ("  Campaign attempts: up to {0}. Death restarts the campaign." -f $MaxAttempts)
Log '  Run 5 reads the game: Windows'' own OCR (self-tested at start),'
Log '  a story-panel detector, and a generic overlay handler for'
Log '  screens nobody scripted. The summary reports what it could'
Log '  not read - see its self-diagnosis section.'""")

P.write_text(s, encoding='utf-8-sig')
print('stage 6 ok, lines:', s.count('\n'))
