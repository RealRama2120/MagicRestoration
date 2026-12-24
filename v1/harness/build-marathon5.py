#!/usr/bin/env python3
"""Stage 5: marathon bot v4 - RELENTLESS campaigns + skilled pilot +
deck brain. Asserted replacements on playthrough.ps1, applied AFTER
build-marathon.py + build-marathon2.py + build-marathon3.py +
build-marathon4.py (the 1-4 chain still regenerates the shipped v3
harness byte-identically). Product binaries are never touched.

Run-3 evidence (MTG-Playthrough-Report-20261220-0756, Dec 20 07:56):
 * Town tour PASS; encounter 1 PAID (gold estimate 150 -> 110 - the
   v3 pay path works); encounter 2 was a REAL ~2-minute duel, logged
   honestly as 'ended' - no fake win. Then the character DIED: 10
   life, lost to a Druid, killing card Grizzly Bears. The final
   frames are the DEATH screen (a skull over dark water, the ante
   card displayed at the left).
 * v3's classifier called that screen 'colour' (its dark blue-green
   palette matches the colour-select signature: B>G>R at centre),
   so the session paused on 'Unexpected creation screen mid-session'
   after 2.4 minutes. A creation-class screen mid-attempt, after a
   duel, IS the death screen - that is the discrimination v4 makes.
 * MAGIC3.* root character files were last written at session start
   (07:57:18), NOT at death: death persistence is unproven, and the
   harness's local save backup did NOT cover the root MAGIC*.SVE /
   .fce / .map character sets or saveDescs (the report backup did
   cover the folders). Backup gap fixed in v4.

Project directive (Dec 20): "I want the bot to be more relentless
in testing the game through to completion. I don't care if it has
to restart the campaign ten times to get through to the end of the
game." Plus: play like a high-skilled player, including building an
actual good deck as the campaign progresses.

v4 changes (all harness-only):
 1. RELENTLESS ATTEMPTS: the session is now up to -MaxAttempts
    campaigns (default 10, PLAYTHROUGH.cmd knob) inside the session
    budget (default 240 min). Death (creation-class screen in the
    world loop, or back at the main menu mid-attempt) ends the
    ATTEMPT, not the session: photograph the death screen (PNG),
    log 'campaign attempt N: character died', advance through the
    game-over flow, then a FRESH campaign via the proven creation
    flow (never Resume - the character is dead). Stop conditions:
    victory, attempts exhausted, budget exhausted, Ctrl+Alt+Q, or
    two unrecoverable hiccups (existing rule). Per-attempt stats
    (duration, encounters, duels by outcome, saves, legs, deepest
    progress proxy) go to the timeline file.
 2. VICTORY DETECTION (best effort, honest): after every verified
    save the bot opens the F6 wizard-stats screen, photographs it
    (PNG) and scans its tree titles; after every duel it scans the
    post-duel tree too. Get-VictoryTextKind uses conservative
    patterns only (Arzakon + a defeat word; 'saved Shandalar' and
    kin). A hit ends the session as CAMPAIGN COMPLETE. No hit is
    ever upgraded to a claim: the F6 photographs are the evidence.
 3. BACKUP FIX: pre-session (report) and per-attempt / per-save
    (local) backups now cover the root character sets (MAGIC*.SVE /
    .fce / .map), saveDescs*, AND the SaveGame / ScreenNames /
    DECKS / FaceArt folders, selected by one pure function
    (Get-BackupCovered) so the policy is pinned by -SelfTest.
 4. SKILLED PILOT (same proven primitives; v3 integrity gates
    untouched):
    * main phase: after a hand click that PLAYED a card (hand count
      changed) the bot no longer sends the phase-ending Enter - it
      keeps playing the same phase (lands and castable spells all
      get attempted; the game itself refuses what cannot be
      played). Enter after a click now happens only through
      Get-PostClickAdvance.
    * attack: when the prompt text names attacking, the bot counts
      visible territory cards on both sides (tree) and applies
      Get-AttackDecision (attack all into an empty/smaller board,
      hold when outnumbered), clicking its own territory cards to
      declare, then confirming. Basis logged every time.
    * block: a block prompt is DECLINED (advance without selecting)
      - a chump block that prevents lethal needs the life total,
      which is canvas-drawn and unreadable; the game allows
      no-block by passing. Logged, never a hand click (v3 clicked
      a hand card at 'select' prompts, block prompts included).
    * mulligan: opening-hand identities are not exposed (titles
      carry counts only), so the proven accept stands; logged as a
      known limit once per duel.
 5. DECK BRAIN (pure logic, fully host-tested): a .dck parser
    (format verified on the game's own files: '.<id>\\t<count>\\t
    <name>' lines, '.v<Colour>' sideboard sections), a main-colour
    choice, and a 40-card deck plan (17-18 lands, 14-17 creatures,
    removal first, 4-copy cap, curve discipline) with a diff
    against the current deck. RUNTIME LIMIT, stated plainly: the
    campaign editor's tree exposes only the deck TOTAL ('Stats (N
    cards)' button title - marathon run 1 tree 004); card names
    are canvas-drawn and appear in NO window title, and the live
    campaign deck is inside the .SVE, not a .dck on disk. So the
    editor driver reads what is readable (the total, verified
    against the plan target), photographs the editor, logs the
    computed plan status at every checkpoint (creation, post-duel,
    town EditDeck) - and SKIPS editing, per the standing rule:
    never guess-click in the editor. The moment a readback channel
    exists, the plan/diff functions are the driver.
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

# --- 1. version labels, header evidence, params --------------------------
rep("MARATHON PLAY BOT, run 3", "MARATHON PLAY BOT, run 4")
rep("'MTG RESTORATION - MARATHON PLAY BOT, RUN 3'", "'MTG RESTORATION - MARATHON PLAY BOT, RUN 4'")
rep("""#  The tester double-clicks PLAYTHROUGH.cmd, presses Enter once, and walks away
#  for up to two hours (default; -MaxMinutes up to 240). The bot actually""",
    """#  The tester double-clicks PLAYTHROUGH.cmd, presses Enter once, and walks away
#  for up to four hours (default; -MaxMinutes knob in PLAYTHROUGH.cmd).
#  The bot actually""")
rep("""#  every anomaly as a graded incident with photographs. It stops when the
#  time budget ends, the campaign is won, the character dies (one Resume
#  retry), or an unrecoverable hiccup is found - and any of those is a""",
    """#  every anomaly as a graded incident with photographs. It stops when the
#  time budget ends, the campaign is won, TEN characters have died (v4
#  RELENTLESS mode: a death restarts the campaign, it does not end the
#  session), or an unrecoverable hiccup is found - and any of those is a""")
rep("""#     screen (run 2's one incident was a save attempted against an
#     open encounter). Screenshots are JPEG q80 except flagged key
#     frames - run 2's report was 2,916 PNGs and 10.1 GB.
#  Windows PowerShell 5.1 compatible by construction.""",
    """#     screen (run 2's one incident was a save attempted against an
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
#  Windows PowerShell 5.1 compatible by construction.""")
rep("""    [int]$MaxMinutes = 120,
    [switch]$SelfTest,""",
    """    [int]$MaxMinutes = 240,
    [int]$MaxAttempts = 10,
    [switch]$SelfTest,""")

# --- 2. pure functions: death, stop logic, victory, backup, deck, pilot --
rep("function Get-HiccupGrade {", r'''function Get-DeathVerdict {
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

function Get-HiccupGrade {''')

# --- 3. self-test asserts -------------------------------------------------
asserts = r'''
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

'''
rep("    Write-Host ''\n    Write-Host (\"SelfTest:", asserts + "    Write-Host ''\n    Write-Host (\"SelfTest:")

# --- 4. script-level state ------------------------------------------------
rep("$script:DeathRetryUsed = $false",
    """$script:DeathRetryUsed = $false
$script:CampaignComplete = $false
$script:UnrecoverableHiccups = 0
$script:DeckChecks = 0
$script:AttemptLog = New-Object System.Collections.ArrayList
$script:DuelOutcomes = @{ won = 0; lost = 0; ended = 0; aborted = 0; exited = 0; stuck = 0; paid = 0 }""")

# --- 5. backup fix: one selector, both backup paths -----------------------
rep("""    foreach ($rel in @('SaveGame', 'ScreenNames', 'DECKS', 'FaceArt')) {""",
    """    foreach ($rel in @('SaveGame', 'ScreenNames', 'DECKS', 'FaceArt')) {
        # (folder coverage unchanged; the root character sets join
        # below via Get-BackupCovered - the run-3 backup gap)""")
rep("""    foreach ($f in @(Get-ChildItem -LiteralPath $script:GameDir -File -ErrorAction SilentlyContinue |
                     Where-Object { $_.Extension -in @('.scn', '.sav') })) {""",
    """    foreach ($f in @(Get-ChildItem -LiteralPath $script:GameDir -File -ErrorAction SilentlyContinue |
                     Where-Object { $_.Extension -in @('.scn', '.sav') -or (Get-BackupCovered $_.Name) })) {""")
span_replace("function Backup-MarathonSaves {",
             "function Get-MarathonScreen {",
    r'''function Backup-MarathonSaves {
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
''')

# --- 6. save: F6 wizard-stats victory check after a verified save ---------
rep("""            $script:SaveCount++
            Add-Timeline ("save #$($script:SaveCount) verified on disk ($($saveish -join ', '))")
            [void](Backup-MarathonSaves "save$($script:SaveCount)")
            return $true""",
    """            $script:SaveCount++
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
            return $true""")

# --- 7. duel pilot v4 ------------------------------------------------------
rep("    Log '  Marathon duel policy v3 engaged (v2 mechanics + outcome integrity: a toss dialog is never a win; won/lost only after a dealt hand and >=45 s of verified play).'",
    "    Log '  Marathon duel policy v4 engaged (v3 outcome integrity unchanged; pilot upgrades: full main phases - no phase-ending Enter after a card plays - counted attack heuristic, block prompts declined; card identities are not exposed, so playable-card attempts rely on the game refusing what cannot be played).'")
rep("    $tried = @{}; $turnKey = ''; $layoutLogged = $false; $lastBeatSnap = [datetime]::MinValue",
    "    $tried = @{}; $turnKey = ''; $layoutLogged = $false; $lastBeatSnap = [datetime]::MinValue\n    $mulliganLogged = $false; $blockLoggedKey = ''")
rep("""        $promptKind = Get-DuelPromptKind $promptText""",
    """        $promptKind = Get-DuelPromptKind $promptText
        if (-not $mulliganLogged -and $maxHand -ge 5) {
            $mulliganLogged = $true
            LogOnly "  opening hand: $maxHand cards. Mulligan policy: ACCEPT - hand identities are not exposed (titles carry counts only), so the 0-land / 7-land mulligan rule cannot be grounded; the proven default stands."
        }""")
rep("""        $action = Get-DuelPolicyAction $kind ($null -ne $hand) ($stall -ge 4) $stall ($null -eq $table -and $null -eq $dlg -and $beats -gt 6) $promptKind ($null -ne $promptBtn) $rowsRemain""",
    """        $action = Get-DuelPolicyAction $kind ($null -ne $hand) ($stall -ge 4) $stall ($null -eq $table -and $null -eq $dlg -and $beats -gt 6) $promptKind ($null -ne $promptBtn) $rowsRemain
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
        }""")
rep("""            { $_ -in @('play-turn', 'select-card') } {""",
    """            'declare-attackers' {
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
            { $_ -in @('play-turn', 'select-card') } {""")
rep("""                Wait-Ms 700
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
                Wait-Ms 800""",
    """                Wait-Ms 700
                # Confirm only if the click visibly did nothing: a fresh
                # tree; if the count is unchanged, one table-centre
                # click (target/confirm) - never the phase button,
                # which would end the phase we are playing in.
                $countChanged = $false
                if ($action -eq 'play-turn') {
                    $flat2 = Dump-Tree $T "$Tag-duel-tree"
                    $hand2 = @($flat2 | Where-Object { $_.Win.ClassName -eq 'MAGICGAME_HandClass' -and $_.Win.Visible -and $_.Win.Title -match '^Your hand' }) | Select-Object -First 1
                    $count2 = -1; if ($hand2) { $count2 = Get-HandCountFromTitle $hand2.Win.Title }
                    $countChanged = ($count2 -ge 0 -and $count2 -ne $beforeCount)
                    if (-not $countChanged -and $table) {
                        [void](Click-Frac $table.Win 0.5 0.45 'table centre (confirm target / OK after a hand click that changed no count)')
                        Wait-Ms 500
                    }
                }
                # V4: the phase-ending Enter is GATED by
                # Get-PostClickAdvance. V3 sent it after every click
                # and so played at most one card per main phase.
                $advance = Get-PostClickAdvance $action $promptKind $countChanged
                if ($advance -eq 'enter') { Send-Key 'Enter' '(pass / Done)' }
                elseif ($advance -eq 'none') { LogOnly "  post-click advance 'none' (action $action, prompt '$promptKind', count changed $countChanged) - staying in the phase" }
                Wait-Ms 800""")

# --- 8. town: deck check inside the EditDeck visit -------------------------
rep("""        [void](Snap-Win "$Tag-town-$($btn.ToLower())" $w -Png)
        [void](Dump-Tree $T "$Tag-town-$($btn.ToLower())")
        Add-Timeline "town sub-screen photographed: $btn\"""",
    """        [void](Snap-Win "$Tag-town-$($btn.ToLower())" $w -Png)
        [void](Dump-Tree $T "$Tag-town-$($btn.ToLower())")
        Add-Timeline "town sub-screen photographed: $btn"
        if ($btn -eq 'EditDeck') { Invoke-DeckCheck -T $T -Win $w -Tag $Tag }""")

# --- 9. new runtime functions: deck check, deck note, death advance --------
rep("function Invoke-MarathonPhase {", r'''function Invoke-DeckCheck {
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
function Invoke-MarathonPhase {''')

P.write_text(s, encoding='utf-8-sig')
print('stage 5 part 1 ok, lines:', s.count('\n'))

# --- 10. Invoke-MarathonPhase: the relentless attempt loop ----------------
# The v3 body (entry, world loop, encounter handling, duel recovery,
# town, save/snapshot cadence) is ported whole into an attempt loop;
# only the exits change: v3's session-ending returns become attempt
# outcomes, death restarts the campaign, and victory/budget/attempt
# limits end the session through Get-SessionStopVerdict.
new_phase = r'''function Invoke-MarathonPhase {
    Banner 'Marathon - relentless campaign session (v4)'
    [void](Backup-MarathonSaves 'start')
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
'''
span_replace("function Invoke-MarathonPhase {", "\nfunction Write-MarathonExtras {", new_phase)

# --- 11. timeline file: attempts + duel totals + deck checks ---------------
rep("""    $lines += ("Verified in-world saves this session: {0}" -f $script:SaveCount)""",
    """    $lines += ''
    $lines += '--- CAMPAIGN ATTEMPTS (v4 relentless: death restarts the campaign) ---'
    if ($script:AttemptLog.Count -eq 0) { $lines += '(no attempt completed)' } else { foreach ($l in $script:AttemptLog) { $lines += $l } }
    $lines += ("Duels this session: won {0}, lost {1}, ended {2}, aborted {3}, exited {4}, stuck {5}; encounters paid {6} (all through the v3 integrity gates - a coin toss is never a win)" -f $script:DuelOutcomes.won, $script:DuelOutcomes.lost, $script:DuelOutcomes.ended, $script:DuelOutcomes.aborted, $script:DuelOutcomes.exited, $script:DuelOutcomes.stuck, $script:DuelOutcomes.paid)
    $lines += ("Deck checks this session: {0} (editor is read-only for the bot - card identities are not exposed; editing is skipped by the no-guess-click rule, the plan discipline is logged at each checkpoint)" -f $script:DeckChecks)
    $lines += ''
    $lines += ("Verified in-world saves this session: {0}" -f $script:SaveCount)""")

# --- 12. summary: replace the run-3 boilerplate with run 4 ------------------
span_replace("    & $add 'How to read this: MARATHON RUN 3 encodes marathon run 2''s'",
             "    $lastPhase = ''",
    """    & $add 'How to read this: MARATHON RUN 4 encodes marathon run 3''s'
    & $add 'forensics. Run 3 (Dec 20) proved the v3 gates work - encounter'
    & $add '1 paid (gold 150 -> 110), encounter 2 was a real ~2-minute duel'
    & $add 'logged honestly as "ended" - and then the character DIED (10'
    & $add 'life, Druid, Grizzly Bears). The death screen (skull over dark'
    & $add 'water) classifies as ''colour'', so v3 paused on an "unexpected'
    & $add 'creation screen" after 2.4 minutes. Run 4 is RELENTLESS: a'
    & $add 'creation-class screen inside an active attempt IS death - it'
    & $add 'is photographed (PNG), the game-over flow is advanced, and a'
    & $add 'NEW campaign starts (up to 10 attempts in the session budget;'
    & $add 'a dead character is never Resumed). Victory is checked after'
    & $add 'every verified save (F6 wizard-stats screen, photographed) and'
    & $add 'after every duel, with conservative text patterns only - no'
    & $add 'hit is ever upgraded to a claim. Backups now cover the root'
    & $add 'character sets (MAGIC*.SVE/.fce/.map) and saveDescs as well as'
    & $add 'SaveGame/ScreenNames/DECKS/FaceArt (run 3''s local backup'
    & $add 'missed them). The pilot plays full main phases (v3''s Enter'
    & $add 'after every card ended the phase early), declares attackers'
    & $add 'by counted territory cards, and declines block prompts (the'
    & $add 'life total it would need is canvas-drawn). The deck brain'
    & $add '(40-card plan: one main colour, 17 lands, creatures/removal'
    & $add 'discipline) runs at every checkpoint, but the editor is READ'
    & $add 'ONLY: its tree exposes the deck total (''Stats (N cards)'')'
    & $add 'and no card names, so editing is skipped rather than guessed.'
    & $add 'All v3 integrity gates are unchanged. Screenshots are JPEG'
    & $add 'q80 except flagged key frames; a 4-hour multi-attempt report'
    & $add 'will be bigger than run 3''s - the <500 MB target was for a'
    & $add 'single 2-hour attempt.'
    & $add ''
""")

# --- 13. main banner wording -------------------------------------------------
rep("""Log '  photographs everything. It stops at the time budget, a win, a'
Log '  death it cannot resume, or a hiccup it cannot get past - and'""",
    """Log '  photographs everything. It stops at the time budget, a win,'
Log '  ten dead characters, or a hiccup it cannot get past - a death'
Log '  restarts the campaign, it does not end the session - and'""")
rep("""Log ("  Session length: up to {0} minutes. Change it in PLAYTHROUGH.cmd" -f $MaxMinutes)""",
    """Log ("  Session length: up to {0} minutes. Change it in PLAYTHROUGH.cmd" -f $MaxMinutes)
Log ("  Campaign attempts: up to {0}. Death restarts the campaign." -f $MaxAttempts)""")

P.write_text(s, encoding='utf-8-sig')
print('stage 5 ok, lines:', s.count('\n'))
