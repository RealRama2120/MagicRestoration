#!/usr/bin/env bash
# MTG Restoration v1 - everything that can be proven without Windows.
#
#   tests/run-tests.sh              host tests + sanitizers + dummy target
#                                   + fresh product build + objdump checks
#   MTG_SKIP_PRODUCT_BUILD=1 ...    verify the binaries already in build/
#   MTG_TEST_OUT=/tmp/x ...         put test artefacts somewhere else
#   MTG_RUN_WINE=1 ...              also run the dummy under Wine, if present
#
# What this does NOT prove, and does not pretend to: that the Windows loader
# binds the prepended import, that mtgfix's DllMain runs before the game's
# initialisers, DPI behaviour, or any hook. Those need the on-PC harness
# (or Wine, with the caveat that Wine's loader is not Microsoft's - a pass
# there is encouraging, a fail there is not conclusive).
#
# The product is built into the test output directory, never over build/,
# so running the tests cannot clobber a build someone is about to ship.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 1
ROOT="$PWD"
MINGW="${MTG_MINGW_ROOT:-$HOME/workspace/tools/llvm-mingw}"
WCXX="${CXX:-$MINGW/bin/i686-w64-mingw32-g++}"
OBJDUMP="$MINGW/bin/i686-w64-mingw32-objdump"
OUT="${MTG_TEST_OUT:-$ROOT/build/tests}"
mkdir -p "$OUT"
FAILURES=0

say()  { printf '\n==> %s\n' "$*"; }
ok()   { printf '    ok   %s\n' "$*"; }
bad()  { printf '    FAIL %s\n' "$*"; FAILURES=$((FAILURES + 1)); }
check() { # check "description" command...
    local what="$1"; shift
    if "$@" >/dev/null 2>&1; then ok "$what"; else bad "$what"; fi
}

# ------------------------------------------------------------------ toolchain
say "toolchain"
printf '    host:  %s\n' "$(g++ --version | head -1)"
if [ -x "$WCXX" ]; then
    printf '    win32: %s (%s)\n' "$("$WCXX" --version | head -1)" "$WCXX"
else
    bad "no i686 MinGW compiler at $WCXX - Windows half cannot be checked"
fi

# ------------------------------------------------- dummy target + layout probe
PE_ARGS=()
if [ -x "$WCXX" ]; then
    say "dummy 32-bit Windows target + Win32 layout probe"
    if "$WCXX" -std=c++17 -O1 -Wall -Wextra -static -static-libgcc -static-libstdc++ \
            -o "$OUT/dummy_target.exe" tests/dummy_target.cpp -luser32; then
        ok "dummy_target.exe built"
        PE_ARGS+=("--pe=$OUT/dummy_target.exe")
    else
        bad "dummy_target.cpp did not compile"
    fi
    # Compile-only: static_asserts the host stub's PE layouts against the
    # real windows.h, and that inject.hpp stands alone for i686.
    if "$WCXX" -std=c++17 -O1 -Wall -Wextra -Isrc -DWIN32_LEAN_AND_MEAN -DNOMINMAX \
            -D_WIN32_WINNT=0x0A00 -static -static-libgcc -static-libstdc++ \
            -o "$OUT/win32_layout_probe.exe" tests/win32_layout_probe.cpp -luser32; then
        ok "PE struct layouts in tests/win32_stub == real windows.h; inject.hpp compiles i686"
    else
        bad "layout probe failed - host stub has drifted from the real headers, or inject.hpp no longer compiles alone"
    fi
fi

# ---------------------------------------------------------------- product build
PRODUCT="$ROOT/build"
if [ "${MTG_SKIP_PRODUCT_BUILD:-0}" != 1 ] && [ -x "$WCXX" ]; then
    say "fresh product build (into $OUT/product, build/ untouched)"
    PRODUCT="$OUT/product"
    if OUT="$PRODUCT" ./build.sh >"$OUT/product-build.log" 2>&1; then
        ok "build.sh succeeded (log: $OUT/product-build.log)"
        grep -iE 'warning|error' "$OUT/product-build.log" | head -20 || true
    else
        bad "build.sh FAILED - see $OUT/product-build.log"
        tail -30 "$OUT/product-build.log"
        PRODUCT="$ROOT/build"
    fi
fi
for f in "$PRODUCT/MagicRestoration.exe" "$PRODUCT/mtgfix.dll"; do
    [ -f "$f" ] && PE_ARGS+=("--pe=$f") || bad "missing $f"
done

# ------------------------------------------------------------------ host tests
say "host unit tests (real common.hpp / patches.hpp / inject.hpp)"
HOST_FLAGS=(-std=c++17 -O1 -Wall -Wextra -Isrc -DMTG_TEST_PE -Itests/win32_stub)
if g++ "${HOST_FLAGS[@]}" -o "$OUT/mtg_tests" tests/test_main.cpp; then
    if "$OUT/mtg_tests" --fixdll="$ROOT/src/fixdll.cpp" \
            --ini="$ROOT/mtg-restoration.ini" --tmpdir="$OUT" "${PE_ARGS[@]}"; then
        ok "host tests passed"
    else
        bad "host tests FAILED (see FAIL lines above)"
    fi
else
    bad "tests/test_main.cpp did not compile"
fi

say "host tests again under AddressSanitizer + UndefinedBehaviorSanitizer"
if g++ "${HOST_FLAGS[@]}" -O0 -g -fsanitize=address,undefined \
        -fno-sanitize-recover=all -o "$OUT/mtg_tests_asan" tests/test_main.cpp 2>"$OUT/asan-build.log"; then
    if "$OUT/mtg_tests_asan" --fixdll="$ROOT/src/fixdll.cpp" \
            --ini="$ROOT/mtg-restoration.ini" --tmpdir="$OUT" "${PE_ARGS[@]}" \
            >"$OUT/asan-run.log" 2>&1; then
        ok "no memory errors, no UB ($(tail -1 "$OUT/asan-run.log"))"
    else
        bad "sanitizer run FAILED"
        tail -40 "$OUT/asan-run.log"
    fi
else
    printf '    skipped: this g++ has no sanitizer runtime (see %s)\n' "$OUT/asan-build.log"
fi

# The core tests must also build the plain way build.sh --tests builds them:
# no stub, no defines, run from the project root.
say "plain build, as build.sh --tests does it"
if g++ -std=c++17 -O1 -Wall -Wextra -Isrc -o "$OUT/mtg_tests_plain" tests/test_main.cpp \
        && "$OUT/mtg_tests_plain" >"$OUT/plain-run.log" 2>&1; then
    ok "plain host build passes, PE section reported skipped ($(tail -1 "$OUT/plain-run.log"))"
else
    bad "plain host build/run failed - build.sh --tests would break"
    tail -20 "$OUT/plain-run.log" 2>/dev/null
fi

# --------------------------------------------------------------- binary checks
say "binary shape (objdump): PE32 i386, exports, no runtime DLLs to ship"
# api-ms-win-crt-* is the Universal CRT that ships with Windows 10/11, not a
# runtime we have to carry. Everything below would be one we do.
BANNED='libstdc\+\+|libc\+\+|libgcc|libunwind|libwinpthread|libssp|msvcp[0-9]|vcruntime|msvcr[0-9]'
verify_pe() { # verify_pe <file> <label>
    local f="$1" label="$2" p imports
    [ -f "$f" ] || { bad "$label missing ($f)"; return; }
    p="$("$OBJDUMP" -p "$f" 2>/dev/null)"
    imports="$(printf '%s\n' "$p" | awk '/DLL Name:/ {print $3}' | sort -u)"
    if "$OBJDUMP" -f "$f" 2>/dev/null | grep -q 'file format pe-i386'; then
        ok "$label is pe-i386"
    else
        bad "$label is NOT pe-i386: $("$OBJDUMP" -f "$f" | head -2 | tail -1)"
    fi
    if printf '%s\n' "$p" | grep -qE '^Magic[[:space:]]+010b.*\(PE32\)'; then
        ok "$label optional header is PE32 (0x10b), not PE32+"
    else
        bad "$label is not PE32"
    fi
    if printf '%s\n' "$imports" | grep -qiE "$BANNED"; then
        bad "$label depends on a runtime DLL we would have to ship: $(printf '%s\n' "$imports" | grep -iE "$BANNED" | tr '\n' ' ')"
    else
        ok "$label has no libstdc++/libc++/libgcc/libwinpthread/MSVCP dependency"
    fi
    if printf '%s\n' "$p" | grep -qE 'Bound Import Directory.*00000000 00000000|Entry b[[:space:]]+00000000 00000000'; then
        ok "$label has no bound imports"
    else
        printf '    note %s bound-import directory line not matched; parser test above is authoritative\n' "$label"
    fi
    printf '    %s imports: %s\n' "$label" "$(printf '%s\n' "$imports" | tr '\n' ' ')"
    printf '    %s %s, %s bytes\n' "$label" \
        "$(printf '%s\n' "$p" | awk '/^Subsystem/ {print $0}' | sed 's/  */ /g')" \
        "$(stat -c %s "$f")"
}

if [ -x "$OBJDUMP" ]; then
    verify_pe "$OUT/dummy_target.exe" "dummy_target.exe"
    verify_pe "$PRODUCT/MagicRestoration.exe" "MagicRestoration.exe"
    verify_pe "$PRODUCT/mtgfix.dll" "mtgfix.dll"

    DLL_P="$("$OBJDUMP" -p "$PRODUCT/mtgfix.dll" 2>/dev/null)"
    # The prepended import binds BY ORDINAL 1, with no name entry at all.
    # If this ever slips, every launch fails in the loader before any of our
    # code runs, with nothing in the log to say why.
    if printf '%s\n' "$DLL_P" | grep -qE '^[[:space:]]+1[[:space:]]+0x[0-9a-f]+[[:space:]]+mtgfix_bootstrap'; then
        ok "mtgfix.dll exports mtgfix_bootstrap at ordinal 1"
    else
        bad "mtgfix.dll does NOT export mtgfix_bootstrap at ordinal 1 - the bootstrap import cannot bind"
        printf '%s\n' "$DLL_P" | sed -n '/Export Table/,/^$/p' | head -25
    fi
    EXPORTS="$(printf '%s\n' "$DLL_P" | awk '/Ordinal +RVA +Name/ {f=1; next} f && NF>=3 && $1 ~ /^[0-9]+$/ {print $1, $3}')"
    printf '    mtgfix.dll exports: %s\n' "$(printf '%s\n' "$EXPORTS" | tr '\n' ';')"
    if [ "$(printf '%s\n' "$EXPORTS" | grep -c .)" = 1 ]; then
        ok "mtgfix.dll exports exactly one symbol (nothing else to collide with the game)"
    else
        printf '    note mtgfix.dll exports more than the dummy; harmless, but ordinal 1 must stay put\n'
    fi
    check "src/mtgfix.def pins ordinal 1" \
        grep -qE '^[[:space:]]*mtgfix_bootstrap[[:space:]]+@1' src/mtgfix.def
    # A static import would load the fix DLL into the LAUNCHER, where its
    # DllMain would go looking for a game that is not there.
    if "$OBJDUMP" -p "$PRODUCT/MagicRestoration.exe" 2>/dev/null | grep -qi 'DLL Name: mtgfix'; then
        bad "MagicRestoration.exe statically imports mtgfix.dll"
    else
        ok "MagicRestoration.exe does not statically import mtgfix.dll"
    fi
    # 32-bit-ness of the code itself, not just the header.
    # sed, not head: head closes the pipe, objdump dies of SIGPIPE, pipefail lies.
    if "$OBJDUMP" -d "$PRODUCT/mtgfix.dll" 2>/dev/null | sed -n '1,60p' | grep -qE '%e(sp|bp|ax)'; then
        ok "mtgfix.dll code is i386 (esp/ebp, no r-registers in the entry path)"
    else
        printf '    note could not sample mtgfix.dll disassembly\n'
    fi
else
    bad "no objdump at $OBJDUMP"
fi

# ------------------------------------------------------------------------ Wine
say "Wine"
if command -v wine >/dev/null 2>&1; then
    if [ "${MTG_RUN_WINE:-0}" = 1 ]; then
        printf '    running the dummy under Wine (loader smoke test only)\n'
        WINEDEBUG=-all timeout 120 wine "$OUT/dummy_target.exe" /1 || bad "dummy under Wine exited non-zero"
    else
        printf '    present but not run; MTG_RUN_WINE=1 to try the dummy.\n'
        printf '    Remember Wine is not the Microsoft loader: encouraging either way, conclusive neither way.\n'
    fi
else
    printf '    not installed on this VM, and not worth a portable download here:\n'
    printf '    the prepend-import trick depends on Microsoft loader behaviour\n'
    printf '    (import RVAs past SizeOfImage), which Wine implements differently,\n'
    printf '    so a Wine result would not settle the question that matters.\n'
    printf '    The on-PC harness with tests/dummy_target.exe is the real check.\n'
fi

printf '\n'
if [ "$FAILURES" = 0 ]; then
    echo "ALL TESTS PASSED  (artefacts in $OUT)"
    exit 0
fi
echo "$FAILURES TEST GROUP(S) FAILED  (artefacts in $OUT)"
exit 1
