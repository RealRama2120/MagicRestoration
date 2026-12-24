#!/usr/bin/env bash
# MTG Restoration v1 - one-command cross-compile from Linux.
#
#   ./build.sh              Release build into build/
#   ./build.sh --debug      -O0 -g, same output folder
#   ./build.sh --tests      also build and run the host unit tests
#   OUT=/tmp/x ./build.sh   somewhere else
#
# Toolchain: llvm-mingw (clang), i686. Override with MTG_MINGW_ROOT or CXX.
# No CMake required - this is two compiler invocations, which is all a
# two-binary project should need. CMakeLists.txt exists for Visual Studio
# (cmake -B build-vs -A Win32) and for anyone who prefers it.
#
# Output: build/MagicRestoration.exe, build/mtgfix.dll (when src/fixdll.cpp is
# present), build/mtg-restoration.ini. Static CRT, so those three files are
# the whole product. No game files are read or needed to build.
set -euo pipefail

cd "$(dirname "$0")"
ROOT="${MTG_MINGW_ROOT:-$HOME/workspace/tools/llvm-mingw}"
CXX="${CXX:-$ROOT/bin/i686-w64-mingw32-g++}"
OUT="${OUT:-build}"
OPT="-O2"
TESTS=0
for arg in "$@"; do
  case "$arg" in
    --debug) OPT="-O0 -g" ;;
    --tests) TESTS=1 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

if [ ! -x "$CXX" ]; then
  echo "No 32-bit MinGW compiler at $CXX" >&2
  echo "Set MTG_MINGW_ROOT to an llvm-mingw install, or CXX to an i686-w64-mingw32-g++." >&2
  exit 1
fi

mkdir -p "$OUT"
CXXFLAGS="-std=c++17 $OPT -Wall -Wextra -Wno-unused-parameter -Isrc
  -DWIN32_LEAN_AND_MEAN -DNOMINMAX -D_WIN32_WINNT=0x0A00 -D_CRT_SECURE_NO_WARNINGS"
LDFLAGS="-static -static-libgcc -static-libstdc++ -Wl,--stack,8388608"
# --stack 8 MiB: insurance after the 2026-12-23 prologue crash, where an
# inlined 1 MiB stack buffer pushed runInstall's frame past the default
# 1 MiB main-thread stack and the process died on menu entry to Install.

echo "compiler: $CXX"
"$CXX" --version | head -1

echo "==> MagicRestoration.exe"
# The launcher is a windowed program (-mwindows, no console): the GUI
# lives in src/gui.hpp and its banner strip is a compiled-in resource.
"$ROOT/bin/i686-w64-mingw32-windres" -I src src/launcher.rc \
  "$OUT/launcher_res.o"
# shellcheck disable=SC2086
"$CXX" $CXXFLAGS $LDFLAGS -mwindows -o "$OUT/MagicRestoration.exe" \
  src/launcher.cpp "$OUT/launcher_res.o" \
  -luser32 -lgdi32 -ladvapi32 -lshell32 -lole32 -luuid -lcomctl32

if [ -f src/fixdll.cpp ]; then
  echo "==> mtgfix.dll"
  DEF=""
  if [ -f src/mtgfix.def ]; then
    DEF="src/mtgfix.def"
    echo "    using src/mtgfix.def (pins export ordinal 1)"
  else
    echo "    WARNING: no src/mtgfix.def - nothing pins mtgfix_bootstrap to" >&2
    echo "             export ordinal 1, and the launcher imports it by ordinal." >&2
  fi
  # shellcheck disable=SC2086
  "$CXX" $CXXFLAGS $LDFLAGS -shared -o "$OUT/mtgfix.dll" src/fixdll.cpp $DEF \
    -luser32 -lgdi32 -ladvapi32 -lshell32 -lole32 -lwinmm -lcomdlg32 -lpsapi
else
  echo "==> mtgfix.dll skipped (src/fixdll.cpp not present yet)"
fi

cp -f mtg-restoration.ini "$OUT/mtg-restoration.ini"

if [ "$TESTS" = 1 ]; then
  if [ -f tests/test_main.cpp ]; then
    echo "==> host tests"
    g++ -std=c++17 -O1 -Wall -Wextra -Isrc -o "$OUT/mtg_tests" tests/test_main.cpp
    "$OUT/mtg_tests"
  else
    echo "==> host tests skipped (tests/test_main.cpp not present yet)"
  fi
fi

echo
echo "Built:"
ls -l "$OUT"/MagicRestoration.exe "$OUT"/mtg-restoration.ini \
      $([ -f "$OUT/mtgfix.dll" ] && echo "$OUT/mtgfix.dll")
# Prove the shape of what we made, rather than assuming it: 32-bit, and no
# runtime DLLs to ship alongside.
OBJDUMP="$ROOT/bin/i686-w64-mingw32-objdump"
if [ -x "$OBJDUMP" ]; then
  for f in "$OUT/MagicRestoration.exe" "$OUT/mtgfix.dll"; do
    [ -f "$f" ] || continue
    echo
    echo "$f"
    "$OBJDUMP" -f "$f" | sed -n '2,4p'
    echo "  imports: $("$OBJDUMP" -p "$f" | awk '/DLL Name:/ {print $3}' | tr '\n' ' ')"
  done
fi
