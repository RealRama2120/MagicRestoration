# MTG Restoration v1 - shared spec (Dec 11 2026)
Research: research/RECIPE.md, BOOTSTRAP.md, REGISTRY-INSTALL.md, CARDART-EXACT.md (if present). Those are truth; this is interfaces.
Toolchain: ~/workspace/tools/llvm-mingw/bin/i686-w64-mingw32-g++ (clang 19, i686). C++17, Win32 ANSI mostly, -static, no exceptions in DLL hot paths, no iostream in DLL. Plain globals.
Names: launcher = MagicRestoration.exe, fix DLL = mtgfix.dll (export ordinal 1 dummy `mtgfix_bootstrap`), config = mtg-restoration.ini next to launcher/DLL, logs = logs\ subfolder next to launcher (fallback %TEMP%\mtg-restoration-logs).
Env vars launcher->child: MTGFIX_LOG_DIR, MTGFIX_MODE (fullscreen|windowed|native), MTGFIX_GAME_DIR, MTGFIX_DLL (abs path), MTGFIX_VERBOSE=1
Config ini [display] mode=fullscreen (fullscreen=game mode-switch, DPI-coherent, launcher restores desktop+aspect scaling attempt; windowed=block ChangeDisplaySettings, fake HORZRES/VERTRES 1024x768 for campaign/facemaker, center window, black backdrop optional; native=leave everything alone) ; [game] path= ; [debug] verbose=1 cardart=operand (operand|detour|both)
Files ownership:
- src/common.hpp : logging (header-only, timestamp, pid, exe name), ini read, scaling math (fit 1024x768 into WxH preserve aspect, integer scale), path helpers, SHA256 (use BCrypt or simple own impl - own impl preferred, testable)
- src/inject.hpp : prepend-import launchInjected(exe,args,cwd,dllAbs, env, wait, PROCESS_INFORMATION*) shared launcher+DLL
- src/launcher.cpp
- src/fixdll.cpp (+ src/patches.hpp if wanted)
- tests/test_main.cpp : host-compilable (Linux g++) tests for scaling, SHA256, PE import payload building logic if factored, L6 site finder on synthetic bytes, ini parsing. Factor pure logic so it compiles without windows.h where feasible (common.hpp guard).
Rules: verify bytes before patching, fail soft+log loudly (never crash game for a nonfatal fix; init/L6 failure = log + MessageBox plain error but let user see), baseline files never modified, no registry writes by us (game writes own HKCU; ensure Manalink not 'on' - read and warn/remove? Read HKCU Software\MicroProse\Magic: The Gathering Manalink, if 'on' log and delete that value only, document), exit code 1 = normal.
