![Magic: The Gathering (1997) - Restoration](assets/banner.png)

# Magic: The Gathering (1997) - Restoration

A compatibility patch for MicroProse's 1997 *Magic: The Gathering*,
the *Duels of the Planeswalkers* edition with the Shandalar campaign,
so the original game runs properly on modern Windows.

The patch changes nothing on disk. The launcher starts the game and
applies every fix **in memory**, only after checking that each fix
matches your copy of the game byte-for-byte. Close the game and the
fixes are gone. Your game files are never edited.

**This project contains no game files, and neither does the release.**
You need your own copy of the game.

## Download

Grab the latest release, unzip it anywhere (a short path such as
`C:\MagicRestoration` is best), and double-click
**MagicRestoration.exe**. No installer, no administrator rights.

## Requirements

- Windows 10 or 11
- Your own copy of *Duels of the Planeswalkers*
  (the 1998 v3.0 combined edition, printed disc ID 0-506-47-101):
  either the original disc, or the game already installed on your hard
  drive (a folder containing `magic.exe` and `shandalar.exe`)
- The disc is needed only to install; it does **not** need to be in
  the drive to play

If the game is not installed yet, the launcher window offers to
install it from the disc: it asks where the game should go
(`C:\Magic` is the suggested home; you can pick a different
folder), verifies the disc is the supported edition, copies the
game there, and checks every one of the 1,365 files as it goes.
At the end it asks whether you want desktop shortcuts. The only
registry write is the standard uninstall entry under your own
account, so the game appears in Settings > Apps and can be
removed there.

For owners of the original 1997 release on two separate
discs is not supported yet. Those discs contain different game
binaries that this patch does not match. If you put one in, the
launcher will tell you instead of failing. Support for the two-disc
set is planned for a later release.

## What it fixes

- **The game starts at all.** The original startup checks fail on a
  current system; two of the game's own data bugs (an edition check
  and a file-mapping flag) are corrected in memory.
- **A real buffer overflow** in the card-art code: the game could
  write ~274 KB past a buffer and corrupt itself. It is redirected
  to a guarded 32 MB buffer.
- **FaceMaker's divide-by-zero crash** on high-DPI displays, fixed by
  giving character creation sane display metrics.
- **Display handling.** Fullscreen keeps the game's correct 4:3 shape
  instead of stretching it across a widescreen monitor; duels are
  centred in the largest 4:3 area that fits above the taskbar; your
  desktop resolution is restored when the game ends, including after
  a crash.
- **Windowed repaint.** The original campaign window never repaints
  its scene, so moving it or covering it left it black. The patch
  keeps a shadow copy of the window and restores it.
- **Every part of the game is covered**: the fixes follow the game's
  child programs (campaign, duels, deck builder, FaceMaker).

Display modes (fullscreen / windowed / native) are picked from
the launcher window's Display dropdown; other options live in
`mtg-restoration.ini`, documented in the file itself.

## Status

Verified on Windows 11 at 1080p, 1440p and 4K: character creation end
to end, the campaign world map, movement, saving and loading (checked
on disk), the deck builder, FaceMaker, and duels from coin toss to
final turn. One continuous session ran just under two hours with no
crashes and no game files changed.

Not yet done, stated plainly: nobody has played a full campaign
through to the final wizard under the patch yet. Bug reports are welcome:
the `logs` folder the launcher writes next to itself is what a
report needs.

## Building

The launcher (`MagicRestoration.exe`) and fix library (`mtgfix.dll`)
are C++ built with llvm-mingw; see `v1/` for the source, build script
and host test suite.

## Credits

Restoration by Rama2120. An unofficial fan patch, not affiliated with
or endorsed by Wizards of the Coast or MicroProse. *Magic: The
Gathering* is a trademark of Wizards of the Coast. No game assets are
included in or distributed with this project.
