# Magic: The Gathering (1997) — Restoration v1

> **v2 test build, Dec 11, 2026 (1.0.0-m0-v2-test) — read this first.**
> `START HERE.txt` is the instruction for this package: unzip to a FRESH
> `C:\MagicRestoration`, double-click **`DEEP-TEST.cmd`** (top level of the
> zip, next to the launcher), press Enter, walk away ~10-15 minutes.
> What changed since the v1 text below was written: v1 RAN on the test rig
> Dec 11 (automated A-D) — all four real UIs, zero crashes, zero game-file
> damage, campaign windowed exactly 1792x1344 at 4K/175% as predicted,
> deck card-art buffer proven live. Fix loop 1 in this build: the duel is
> no longer stretched 16:9 under the taskbar — it is told the biggest 4:3
> screen that fits above the taskbar and centred (`duel_aspect=4x3` in
> `mtg-restoration.ini`; `duel_aspect=fill` or `MTGFIX_DUEL_ASPECT=fill`
> restores the old stretched window; the deck builder stays widescreen on
> purpose), October's DPI-manifested FaceMaker test fixture is recognised
> by name instead of "different build", and the deep test restores the
> pristine disc FaceMaker into the TEST COPY automatically (fixture backed
> up locally in `C:\MagicRestoration-backups`, never in a report zip).
> Still unproven, and exactly what the deep test is for: FaceMaker child
> injection, the world, save/load, a real duel, and the launcher putting
> displays back after a crash. Where the v1 manual below says
> `harness\TEST-EVERYTHING.cmd`, in this zip both test scripts sit at the
> top level next to `MagicRestoration.exe`.

Shandalar, duels and the deck builder from the original *Duels of the
Planeswalkers* disc, on Windows 11. No installer and no admin rights. The code
fixes are applied **in memory**, after the game has started, and are gone when
it closes — the restoration does not edit your game programs or game data. What
does get written is worth stating plainly rather than hiding behind "never":
logs and settings next to the launcher, a `SaveGame` folder if one was missing,
one stale `Manalink` registry value removed if the old installer left it, and
whatever the 1997 game itself saves. Parts of the game nobody has reached yet
could write somewhere we have not seen, which is why the test harness hashes
the whole game folder before and after instead of asking you to take this
paragraph on faith.

> **Honest status, December 2026:** this is v1 and it has not yet been through
> a full run on real hardware. A complete duel was proven working in October
> under a debugger; this is that same recipe turned into something you can
> double-click. The campaign has never been played past its menu in this
> project. That is exactly what the test harness below is for. See
> [What is not verified yet](#what-is-not-verified-yet) before you promise anyone
> anything.

---

## If you have ten minutes: run the test

This is the most useful thing you can do, and it is designed for having no time.

1. **Before unzipping:** right-click the ZIP → **Properties** → tick
   **Unblock** at the bottom → OK. Then unzip. That removes the "downloaded
   from the internet" mark and avoids the SmartScreen prompt that goes with it.
   It does **not** stop Defender forming its own opinion about an unsigned
   program that patches another program in memory — see further down.
2. Open the `harness` folder and double-click **`TEST-EVERYTHING.cmd`**.
3. Answer the question about which copy of the game to use if it asks (Enter
   is usually right), then mostly keep your hands off. Roughly 5–10 minutes
   for the automatic part, depending on the disk and how the games behave.
4. It will offer you two short play sessions. If you only have time for one,
   **do the campaign** — getting a character through FaceMaker and into the
   world is the thing nobody has ever seen work.
5. Send back the zip it leaves on your Desktop:
   `MTG-Test-Report-YYYYMMDD-HHMM.zip` — look inside it first, for the reasons
   below. It tries to open Explorer with the zip selected; if zipping itself
   fails it tells you where the report folder is instead.

### What to expect during the test

| Step | What happens | You do |
|---|---|---|
| 1. Fingerprint | Finds the game, records your PC, monitors and scaling, hashes **every** file in the game folder | Pick the game folder if asked |
| 2. Diagnose | Runs the launcher's `--help` and `--diagnose` | Nothing |
| 3A. Duel, windowed | The Magic shell in a window | Nothing |
| 3B. Campaign, windowed | Shandalar menu in a window, no mode switch. The game thinks 1024×768; Windows may scale that up | Nothing |
| 3C. Deck builder, windowed | Nobody has seen past its first second | Nothing |
| 3D. Campaign, **fullscreen** | **Your main screen is asked for 1024×768.** Everything looks huge, other windows shuffle. The launcher should restore the display modes, the harness checks and tries again, and whether that works is one of the things being tested | Nothing. Do not panic |
| 4. You play | A duel and/or a new campaign, screenshot every 15 seconds (up to 60 per session), then a few Y/N questions | Play for ~5 minutes each |
| 5. What changed + zip | Hashes the whole game folder again, diffs it file by file, packs the zip | Check the zip, then send it |

- **S** skips any single automatic test. **Enter** moves on early. A game crash
  or a hang in one test is recorded and the run carries on to the next — that is
  a good result, not a failed afternoon. A Windows crash, a power cut, or
  closing the harness window ends the run where it is, with no zip and possibly
  no display cleanup. **Ctrl+C** should let the cleanup try but still gives you
  no zip; **S** is the polite way out.
- If a game asks "save your game?" when the harness tries to close it, you get
  15 seconds and a choice: **W** to answer it yourself, **K** to force-close,
  or do nothing and it force-closes it. What it can close is narrow on purpose:
  that launcher and **its descendants as Windows reports parentage**, rather
  than by name, so a copy of the game you start yourself mid-test is logged and
  left alone. The one exception is a copy already running before the tests,
  which it only closes if you say yes, and then only the exact PIDs it listed.
- A **"Low Memory / Swap File"** warning from Shandalar is a known 1997 lie: it
  misreads the size of a modern disk. Dismiss it.
- If something locks up solid: **Ctrl+Alt+Del → Task Manager → end the game**,
  then come back to the harness window. As long as that window is still running
  it should notice, check the displays, try to re-apply the recorded modes, and
  tell you plainly if it could not. If the screen is still wrong:
  **right-click desktop → Display settings**, and set each display back to its
  usual resolution and scaling. The harness prints what it recorded at the start.
- **Look inside the zip before sending it.** The harness has no network code and
  sends nothing anywhere; what it collects on purpose is listed in
  `SUMMARY.txt`, and it does not copy game programs, artwork or the card
  database, documents, browser or mail data, or read passwords or keys from
  anywhere. Saves, decks, faces and profile from the game's writable folders
  are the deliberate exception. That is still
  not the same as "nothing personal can be in here":
  - Screenshots show a **whole monitor** — the one the game was on, or the
    primary one when there was no game window. A document, a chat, a
    notification or a password manager left open on that screen is in the
    picture. Close anything private before you start.
  - Logs and paths usually include your Windows user name, folder layout, PC
    and GPU model, driver, monitor setup and Windows build.
  - Game registry keys are quoted with `Name` and `Email` values blanked, but
    the rest is verbatim.
  - Saves, decks, faces and your player profile from the run are included,
    including whatever name you typed into the game.
  - Launcher logs are copied as written; the harness does not read them first.

  Delete anything in the zip you do not want to send. The report still works
  with pieces missing.

---

## Just playing it (2-minute quick start)

1. Unzip somewhere short and simple. `C:\MagicRestoration\` is ideal. Not
   Program Files (it needs to write its own logs and settings), not deep inside
   Documents.
2. Make sure the game itself is in a **short path with no spaces** —
   `C:\Magic\Program` is the original installer's default and still the best
   answer. This is not tidiness: the 1997 deck builder has a 128-byte buffer
   for the full path to `UIStrings.txt`, and a real run failed on that overflow.
3. Double-click **`MagicRestoration.exe`**. You get a menu:

   ```
     1  Duel
     2  Campaign (Shandalar)
     3  Deck Builder
     4  Display mode
     5  Diagnostics
     6  Put shortcuts on my Desktop
     Q  Quit
   ```

4. Pick **6** once, and from then on there are **Shandalar**, **Magic Duel** and
   **Magic Deck Builder** shortcuts on the Desktop with the game's own icons.
   That is the intended experience: double-click Shandalar, play. Whether
   it is there yet is what the test run decides.

No CD check has ever been observed in the paths exercised so far, and the
October and November runs were all from a copied folder — but a prompt in some
unreached corner of the game cannot be ruled out yet. No compatibility mode, no
"run as administrator", no DirectPlay, no fonts to install. If Windows offers you a
compatibility troubleshooter, say no — compatibility shims are one of the
things we deliberately keep away from this game.

### Telling it where the game is

It looks in the usual places by itself. If it cannot find the game, any one of
these fix it until the game moves again:

- Run it once with the path, and it remembers:
  `MagicRestoration.exe campaign --game "C:\Magic\Program"`
- Or edit `mtg-restoration.ini` next to the launcher:

  ```ini
  [game]
  path=C:\Magic\Program

  [display]
  mode=fullscreen

  [debug]
  verbose=1
  ```

Point it at the folder containing `magic.exe` (usually `Program`) or at its
parent — either works. The folder must be **writable**: the game keeps its saves
and your player profile in its own tree, the way it always did.

---

## Display modes

The campaign and FaceMaker are 1024×768 programs that ask the screen to change
mode. No mode change was ever observed from the duel — it is a windowed GDI
program with 800×600 shell art, and we do not ask it to do anything else, so it
stays a window in every mode. If the duel looks like a window in "fullscreen",
that is expected, not a bug.

| Mode | What it does | Who it is for |
|---|---|---|
| **`fullscreen`** (default) | Lets the game ask the main display for 1024×768 as it did in 1997, asks Windows for aspect-ratio-centred scaling first, makes Shandalar and FaceMaker DPI-aware so they should read 1024 instead of a scaled-down 819, then re-applies the display modes it recorded before launch | **Recommended, if the test run bears it out.** Biggest picture, nothing to configure |
| **`windowed`** | Blocks the game's mode-switch calls, tells it the screen is 1024×768, and centres its window. Your display modes should not change at all | Testing, second-monitor life, anyone who hates mode switches |
| **`native`** | No DPI handling and no display hooks from us — the game can still switch modes itself, and the launcher still tries to restore them afterwards | Diagnosis only. On a scaled display this is close to the configuration that produced the original FaceMaker divide-by-zero, so expect breakage |

### What "restoring your screen" actually covers

The launcher records every attached display before launch and re-applies it
afterwards; the test harness records them again independently and checks. That
covers **resolution, colour depth, refresh rate, position and orientation** of
each display that was attached at the start.

It does **not** cover per-monitor scaling percentages, HDR, colour profiles,
taskbar placement, or **where your windows were** — Windows shuffles windows on
a mode switch and no mode set un-shuffles them. And it only happens if something
of ours is still alive to do it: a game crash is fine, because the launcher is
waiting for exactly that, but killing the launcher, closing its window, a
Windows crash, a power cut, a driver refusing a mode, or a monitor being
unplugged or asleep can all leave the desktop at 1024×768. When the launcher or
harness can tell that the restore did not take, they say so and print what was
recorded. The manual fix is **Display settings**, and it is a minute's work —
but "it will always put your screen back" would be a lie, and the player deserves the
version with the caveats stated up front rather than buried after.

Things worth knowing:

- **1080p, 1440p and 4K are the target, not yet a result.** In fullscreen the
  idea is the same at all three: the monitor or GPU
  scales 1024×768 up. How good that looks, and whether you get proper black
  bars, is partly up to the monitor and the GPU driver. If it comes out
  stretched wide, check the GPU control panel for "aspect ratio" / "maintain
  aspect ratio" scaling, and the monitor's own aspect setting — the launcher
  asks Windows for it, but a driver set to "full screen" can overrule the ask.
  The log says what was requested and what Windows said.
- **Windowed on a scaled desktop** (125% / 150% / 175%) will look bigger and a
  little softer than 1024×768, because Windows is scaling the window and the
  mouse together. That is deliberate — leaving the game DPI-unaware means
  Windows scales picture and pointer as one, which should keep them in
  agreement. *Should*: windowed campaign geometry has not been seen on real
  hardware yet. A clipped window or a mouse that clicks
  somewhere other than where it points is a bug — please report it with the
  scaling percentage.
- A mode switch acts on the **primary** monitor, and windowed mode centres on
  it. If you want the game on the other screen, making that screen primary is
  the reliable way to ask.
- Mode switches shuffle other windows around, especially with several monitors.
  Windows does that, not us. Windowed mode avoids the switch, so it should
  avoid the shuffle — another thing the test run will confirm or deny.

Change it in the menu (option 4, remembered), in the ini, or per launch:
`MagicRestoration.exe campaign --mode windowed`

---

## Windows says it is dangerous

Do not be surprised by it. It also does not prove anything either way about the
build — which is why the source and the hashes are there to be checked.

**"Windows protected your PC" (blue SmartScreen box).** Click **More info**,
then **Run anyway**. This appears because the program is unsigned and arrived
from the internet — Windows has never seen it before and nobody paid a
certificate authority several hundred dollars a year to vouch for a
gift. The Unblock tick on the ZIP, before unzipping, removes the
downloaded-from-the-internet mark that triggers this particular box. It does
not sign the program, and it does not stop Defender below.

**Defender quarantines `mtgfix.dll`, or the launcher says it is missing.** This
is the one to be ready for, and the reasoning is fair from Defender's point of
view: an
unsigned DLL that gets loaded into another program and patches its code in
memory is, mechanically, exactly what malware does. Ours patches a 1997 card
game that you own, in a process it just started, after verifying every byte it
is about to change — but a heuristic cannot tell the difference, and it should
not try.

To allow it: **Windows Security → Virus & threat protection → Protection
history** → find `mtgfix.dll` → **Actions → Allow** (or Restore). If it keeps
happening, add the restoration folder as an exclusion under *Virus & threat
protection settings → Exclusions*. Only do that for a folder whose contents you
actually trust and can account for — which, for this one, is the point of the
source being right there and the hashes being in the test report.

Other things you may see:

- **A firewall prompt:** the launcher, the fix DLL and the harness contain no
  network code, and ManaLink multiplayer is deliberately left dead (it depends
  on DirectPlay, which Windows removed years ago). The 1997 game is somebody
  else's code with corners nobody has reached, so if a prompt does appear, say
  no to it and tell us exactly when.
- **An admin / UAC prompt:** nothing here asks for elevation or needs it. If you
  get one, check what is actually asking before you click yes.
- **"This app can't run on your PC"** or a missing DLL: check `mtgfix.dll` is
  still next to `MagicRestoration.exe` (see Defender, above), and that the
  folder was not half-unzipped.

---

## What it is built to fix

Four defects, all catalogued from the disc build, each addressed in memory after
verifying the exact bytes first; if a byte is not what we expect, that fix is
skipped and logged rather than forced. The first three are the October recipe,
which produced a complete duel under a debugger. This is a reimplementation of
that recipe as a double-clickable loader, and until the test run says otherwise
it is a reimplementation, not a result.

1. **The 1997 startup gate.** The game reads Windows 95-era OS identity and a
   machine-bound registration value from the registry, does not find them, and
   exits before drawing anything — silently, with exit code 0. Both routines
   are replaced in memory, which is why no registry values need to be written
   and no admin rights are needed.
2. **A shared-memory protection bug** (`CreateFileMapping` with a protection
   flag that modern Windows rejects). One immediate value, in each module.
3. **The card-art buffer overflow.** The card scaler writes past the end of a
   scratch buffer at modern window sizes — smeared or garbled big card art, and
   a crash waiting to happen. Redirected to a buffer with room to spare.
4. **DPI and display geometry.** On a scaled modern desktop, FaceMaker was told
   the screen was 819 pixels wide, matched none of its {640, 800, 1024} cases,
   built a 0×0 canvas and divided by zero. Addressed by making the campaign
   family DPI-coherent and launching Shandalar with its own `/1` switch, which
   builds the 1024×768 canvas directly. The `/1` half was measured working in
   November; the whole family playing nicely together has not been seen yet.

Plus the unglamorous parts: `SaveGame` created if missing, `Manalink=on`
removed from your own user registry if the old installer left it there (that one
value and no other registry value), compatibility shims kept out of the game's
environment, and the display handling above, caveats included.

**Exit code 1 is normal.** `magic.exe` returns 1 on a perfectly clean close, and
0 when its startup gate fails. Yes, really. The launcher knows.

---

## Saves, settings, backup, uninstall

Everything the game has been **observed** writing, it writes into its own
folder or its own user registry key. Unexercised paths may yet surprise us:

| What | Where |
|---|---|
| Duel saves, autosave | `Program\SaveGame\*.E1M` |
| Your player profile and record | `Program\ScreenNames\player.scn` |
| Decks | `Program\DECKS\`, `Program\playdeck\` |
| Faces | `Program\FACES\`, `Program\PlayFace\` |
| Campaign saves | in the game tree — exact folder still to be confirmed by the first successful campaign save |
| Game settings | `HKCU\Software\MicroProse\Magic: The Gathering` — created by the game itself, per Windows user |
| Our settings and logs | `mtg-restoration.ini` and `logs\` next to the launcher |

**Backup:** copy the game folder, and export the one registry key above if you
care about duel options. That covers everything known to matter, and it is worth
doing before a long campaign — and before the first test run, come to that.

**Uninstall:** delete the restoration folder (logs and settings go with it) and
the Desktop shortcuts if you made them. Then, if you want the rest gone too:
`HKCU\Software\MicroProse` in the registry, any `MTG-Test-Report-*.zip` on your
Desktop and the matching report folder in `%TEMP%`, and the saves, profile and
`SaveGame` folder inside the game tree. The stale `Manalink` value the launcher
removed is not put back — it was actively harmful, and absent is the correct
state. Nothing is installed as a Windows program, no service or scheduled task
is created, and no system files are touched, which is why there is no
uninstaller; but "nothing else on the PC was changed" would be tidier than the
truth, so there is the list.

**Logs:** `logs\MagicRestoration.log`, `logs\magic.log`, `logs\shandalar.log`
and friends, one per program, timestamped. `MagicRestoration.exe --diagnose`
writes `logs\diagnostics.txt`. If anything goes wrong, those files plus what you
last clicked are the report.

---

## Command line

```
MagicRestoration.exe                  menu
MagicRestoration.exe duel             Magic: The Gathering shell and duels
MagicRestoration.exe campaign         Shandalar
MagicRestoration.exe deck             deck builder

  --game "C:\Magic\Program"   where the game is (remembered afterwards)
  --mode fullscreen|windowed|native
  --wait / --no-wait          wait for the game (default) so the screen can be restored
  --yes                       never ask a question (what the shortcuts use)
  --verbose                   fuller logs
  --diagnose                  write logs\diagnostics.txt and print it
  --setup-shortcut            Shandalar, Magic Duel and Deck Builder on the Desktop
  --help
```

Exit codes: `0` fine, `1` could not start or bad usage, `3` the game itself
ended abnormally (its own code is in the log). `--no-wait` means nobody is left
to put your screen back, so do not use it for the campaign.

---

## What is not verified yet

Straight, because a deadline is not a reason to pretend:

- **The campaign has never been played.** Menu, yes. FaceMaker opening and both
  of its bitmaps succeeding, yes, in November, under instrumentation. Portrait
  confirmed, world entered, campaign saved and reloaded — never observed by
  anyone in this project. This is the big one.
- **The deck builder past its first second**, including editing and saving a deck.
- **Winning a duel**, long duels, later combat, sideboarding, sealed, ante.
  October proved a duel, a save, and a reload of an initial-turn position.
- **Music.** Duel sound effects are proven; what triggers music, and whether
  there is any on a modern system, is unknown. No MIDI evidence either way.
- **Speed without a debugger.** No throttling has been added, because there is
  no evidence it is needed — and none that it is not. If animations are absurdly
  fast or the AI thinks in geological time, that is new information.
- **Real registry persistence across runs.** October used an in-memory registry
  that started empty every time. Letting the game write its real `HKCU` settings
  is the obvious simplification and is expected to just work, but settings
  surviving a restart has not been watched happening.
- **Windowed campaign geometry and mouse alignment** at 125/150/175% scaling,
  and fullscreen aspect behaviour on any specific monitor or GPU driver.
- **Other pressings of the disc.** The fixes are exact-byte for Duels v3.0,
  disc `0-506-47-101`. Another pressing, a regional release, or a
  community-patched install (ManaLink 1.3 and friends) will have different
  bytes; the launcher warns, the fixes that do not recognise their bytes stand
  down, and it will probably not work. A differing picture file will not stop
  you; a differing `magic.exe` matters.
- **Tutorial, ManaLink multiplayer, sealed tournament movie, help files** —
  broken, dead, or out of scope. The Tutorial is nearly half the install size
  and does not work; it is not part of this.
- **Spaces or non-English characters in the game path**, and paths anywhere
  near the 128-byte engine limit.
- **Long sessions.** Memory leaks in a 1997 game over three hours of Shandalar
  are a real possibility that only three hours of Shandalar can settle.

---

## Troubleshooting

| Symptom | Likely cause | Do this |
|---|---|---|
| Blue "Windows protected your PC" | Unsigned, downloaded | **More info → Run anyway.** Next time Unblock the ZIP first |
| `mtgfix.dll` missing | Defender quarantined it | Windows Security → Protection history → Allow/Restore. See above |
| Nothing happens, no window, launcher returns | Startup gate fix did not apply — usually a different build of the game | `MagicRestoration.exe --diagnose`, send `logs\`. Check the hash warnings |
| Game closes again within a second or two | Same as above; the launcher says so in plain English | Send the logs; they name the fix that stood down |
| "I could not find the game" | Path not set, or game moved | `--game "C:\Magic\Program"` once, or edit the ini |
| Deck builder breaks, everything else fine | Game path too long (128-byte buffer) or has spaces | Move the game to `C:\Magic\Program` |
| FaceMaker crashes instantly | DPI geometry — the classic divide-by-zero | Note your scaling % and mode, try the other mode, send logs. This one we specifically want to hear about |
| Screen stuck at 1024×768, or monitors in the wrong order | The launcher/harness was killed or closed, Windows crashed, a driver refused the mode, or a display was asleep or unplugged | Right-click desktop → **Display settings**: set each display back to its usual resolution (usually **Recommended**), drag them into order, check the scaling percentage. Then tell us which of those it was — a plain game crash should *not* do this, and if it did, that is a bug worth chasing |
| Picture stretched wide, no black bars | GPU or monitor scaling set to full screen | GPU control panel → scaling → **aspect ratio**; check the monitor's own aspect setting |
| Window cut off at the edges, or mouse clicks offset from the pointer | Scaling/geometry mismatch | Report mode + scaling % + resolution, try fullscreen. Do not "fix" it with compatibility settings |
| Everything tiny in windowed mode | 1024×768 on a 4K screen at 100% scaling is genuinely small | Use fullscreen, or raise Windows scaling |
| "Low Memory / Swap File" warning | 1997 code misreading a modern disk | Dismiss it |
| Second copy of Shandalar does nothing | It appears to be single-instance: with a campaign window already present it brings that forward and exits | Close the running copy (check Task Manager for a leftover) |
| Campaign will not start while the duel shell is open | Original shell-handoff behaviour | Close the shell first |
| No sound | Unknown; effects were proven, music was not | Check the Windows volume mixer for the game, note whether it is effects, music, or both, and report it |
| Saves do not stick | Game folder not writable, or in Program Files | Move it somewhere you own, e.g. `C:\Magic\Program` |
| Antivirus complains every launch | Unsigned in-memory patcher | Allow the file, or exclude the restoration folder |
| Something else entirely | It is v1 | Run `harness\TEST-EVERYTHING.cmd`, look inside the zip, and send it. Usually faster than describing it |

---

## For the record

A loader and wrapper for a game you own, from your own disc. It contains no game
code, no game data and no artwork, it does not edit, rewrite or redistribute the
game, and it does nothing at all without your copy sitting next to it. The
restoration is not supposed to alter the baseline files at all — and rather
than asking you to take that on faith, the test harness hashes every file in
the game folder before and after and prints the diff, including the parts it
could not check.
