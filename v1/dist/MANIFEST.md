# dist/ manifest — built packages are NOT stored in this repo

The distribution zips are build outputs (they contain the compiled
`MagicRestoration.exe` / `mtgfix.dll`). They are excluded from git by policy
(source only in the repo). This manifest records what was built and shipped
locally so any copy can be verified by hash.

## Shipped product binaries (identical in every package from v3 through v6 and the marathon packages)

| File | Bytes | SHA-256 |
| --- | --- | --- |
| MagicRestoration.exe | 1,220,608 | `7820702f0500bd4428f9c491e5248c70f05f10f87f25374ab177f84a94dd2395` |
| mtgfix.dll | 689,152 | `31345a95115d9452a54d70dba7400e14c6feb802566cb1cd8d061efba0738f10` |

## v7 package binaries — the DLL changes for the first time (bug #1 fix, Dec 21)

The launcher is the shipped binary above, byte-identical (its source is
untouched). Only mtgfix.dll changed: the shadow repaint keeper
(src/fixdll.cpp section 6b). Note rebuilds of either binary are not
byte-reproducible in this environment (PE metadata differs per build;
the test suite's own rebuild hashes differently too) — the hashes below
are of the exact files inside the v7 zip.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| MagicRestoration.exe | 1,220,608 | `7820702f0500bd4428f9c491e5248c70f05f10f87f25374ab177f84a94dd2395` |
| mtgfix.dll | 695,296 | `a3882eade9876a6239448870421c6fd4edc95e31eb6e85b935ddd9333ae46e0e` |

## Packages (v1/dist/, local only)

| Package | Bytes | SHA-256 |
| --- | --- | --- |
| MagicRestoration-2026-12-11.zip | 808,568 | `87f9f32b96a8b2080a84b87ba451839468ac53461b36aa20aece1439c7f768c0` |
| MagicRestoration-v2-2026-12-11.zip | 880,312 | `3bdbb647a271c7a8a46a3fcdc8165d5aae3098181d1550dd9f321e98cba6ab48` |
| MagicRestoration-v3-2026-12-11.zip | 846,425 | `35d11723898b0e730ff9fb0ac3fed60f770cdd8c2ee903c5a72c9fcbed13fb26` |
| MagicRestoration-v4-2026-12-11.zip | 840,623 | `46f8f3cfc706ee7d4f789358124ba0737ad829e942a0dede02a720421bbb8a50` |
| MagicRestoration-v5-2026-12-12.zip | 846,297 | `ce7b864eab493eb43583fbd1fffb1c4eab7e1387b273382971ef31c0afa9df80` |
| MagicRestoration-v6-2026-12-12.zip | 856,532 | `a8250f7bfa98f2538910c8226d86f871e98f8ea5cd0b743c59c16a035ded93df` |
| MagicRestoration-v7-2026-12-21.zip | 863,263 | `d974747b37d458fe5c779f4c2ce72b1d20df257466913b12588ad7baba2cba66` |
| MagicRestoration-MarathonBot-2026-12-12.zip | 931,476 | `37af74490c6ad21206c033d61bcfa0e76e38d1380c0422284639c2e757263da0` |
| MagicRestoration-MarathonBot-v2-2026-12-13.zip | 935,544 | `b7cb772372a0215c2d20103aaf951dcb37b650180abfaa4f1a9a3968bb9f5b20` |
| MagicRestoration-MarathonBot-v3-2026-12-16.zip | 944,098 | `0e00aa34a672ce85c3dc0a93cd6ee310c22ec078fb82408e084e624ccc57ae2c` |
| MagicRestoration-MarathonBot-v4-2026-12-20.zip | 959,480 | `88534f799d277c0580914a46d7c69dead4137a35adf4e83f1ff5b64c1c6af924` |
| MagicRestoration-MarathonBot-v5-2026-12-20.zip | 974,642 | `067149fddf92f253f436687bb648002947dacc97fb80fa6364c1f3b02314b18a` |
| MagicRestoration-MarathonBot-v6-2026-12-20.zip | 985,956 | `dc55fc86a350e365217f2a1513a2c21793f5307573363ee982adf120a438921c` |
| MagicRestoration-MarathonBot-v7-2026-12-20.zip | 986,917 | `496dfbbdaed03d565b07ce3e1006fabdb6336a8b8f4e2c1fe83125ceec9db711` |
| MagicRestoration-MarathonBot-v8-2026-12-20.zip | 1,005,114 | `33abf233da6fc3a9790d76a710af0686dc43a0f55a3012f05ed03a5bf8ade26d` |
| MagicRestoration-v8-DiscInstall-2026-12-23.zip | 1,263,699 | `e81f82690c8a1725be10626b09506255f31719ddf97870bbe36b828675b75120` (the public 1.0 package with disc install; final zip: launcher 07f5ba3e (GUI window front end replacing the console menu, Dec 24 at Harry's direction: one big Install/Campaign button, install progress bar, shortcuts offered at the end of install, GUI uninstaller that also removes desktop shortcuts and offers the mod folder; disc install + Settings uninstall registration from Dec 23-24); the e01b45f5/856f3a59 build was the one disc-install-tested on hardware, and this build's play path and DLL are unchanged from it; bundled README carries Harry's wording edits and em-dash removal... + verified Bug #1-fix DLL a3882ead...; identical bytes to ~/workspace/mtg-public/MagicRestoration-1.0.zip. Final build after the on-PC test session: the first disc-install builds died in runInstall's prologue - a 1 MiB stack buffer inlined into it exceeded the 1 MiB main-thread stack (frame 1,048,912 B in the disassembly); fixed with a 64 KiB buffer (frame now 65,936 B) plus an 8 MiB stack reserve in build.sh. This build installed the game from a real disc to C:\Magic and the campaign was played from it, Dec 23) |

No package contains game assets: every zip ships the launcher, the fix DLL,
configuration, the test harness and documentation only. The game itself is
always supplied by the user's own legitimate install.
