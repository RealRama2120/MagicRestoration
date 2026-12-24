// tests/test_main.cpp - host unit tests for MTG Restoration v1.
//
// Pure logic only, plain Linux g++, no Windows and no game files:
//
//   g++ -std=c++17 -O1 -Wall -Wextra -Isrc -o mtg_tests tests/test_main.cpp
//   ./mtg_tests                                   (core tests)
//
// tests/run-tests.sh is the real entry point: it adds -DMTG_TEST_PE plus
// tests/win32_stub so the REAL src/inject.hpp PE parser / import-payload
// builder compile and run on the host (see win32_stub/windows.h for why
// that is safe and how its layouts are cross-checked), builds a dummy
// 32-bit Windows target and the product binaries with llvm-mingw, and
// verifies them with objdump. Without MTG_TEST_PE the PE section is
// reported as skipped, never silently counted as passed.
//
// What is deliberately NOT here: anything that needs a running Windows
// loader (prepend-import actually binding, DllMain order, DPI, hooks).
// Those are the on-PC harness's job. No test in this file reimplements
// product logic and then tests the reimplementation: the patch tables are
// parsed out of src/fixdll.cpp as text and compared with the research
// values hard-coded below, because the tables are function-local statics
// in a Windows TU and cannot be linked on the host.
//
// Usage: mtg_tests [--fixdll=PATH] [--ini=PATH] [--pe=PATH ...]
//                  [--tmpdir=DIR] [src/fixdll.cpp]
// Exit:  0 = all checks passed, 1 = at least one failed (all are run).

#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <string>
#include <vector>

#include "common.hpp"                 // pure half only: _WIN32 not defined yet

#define MTGFIX_PURE_ONLY 1
#include "patches.hpp"                // L6 finder + card-art size model

#ifdef MTG_TEST_PE
#include <windows.h>                  // tests/win32_stub/windows.h, not an SDK
namespace mtg {
// The four common.hpp Win32 helpers inject.hpp calls, host versions.
// Logging is swallowed: parsePe32 reports failures through its err string,
// which is what the tests assert on.
inline void logInfo(const char*, ...) {}
inline void logWarn(const char*, ...) {}
inline void logError(const char*, ...) {}
inline std::string win32ErrorString(DWORD e) {
    char b[64]; std::snprintf(b, sizeof(b), "Win32 error %lu", (unsigned long)e);
    return b;
}
inline bool readFileBytes(const std::string& p, std::vector<uint8_t>& out) {
    out.clear();
    std::FILE* f = std::fopen(p.c_str(), "rb");
    if (!f) return false;
    uint8_t buf[65536]; std::size_t n;
    while ((n = std::fread(buf, 1, sizeof(buf), f)) > 0)
        out.insert(out.end(), buf, buf + n);
    bool ok = std::ferror(f) == 0;
    std::fclose(f);
    return ok;
}
inline bool fileExists(const std::string& p) {
    std::FILE* f = std::fopen(p.c_str(), "rb");
    if (f) std::fclose(f);
    return f != nullptr;
}
}  // namespace mtg
#define _WIN32 1                      // now, and only now, unlock inject.hpp
#include "inject.hpp"                 // common.hpp is #pragma once: stays pure
#endif  // MTG_TEST_PE

// ---------------------------------------------------------------- harness --
static int g_checks = 0, g_failures = 0, g_sectionStart = 0, g_sectionFails = 0;
static const char* g_section = "";

static void section(const char* name) {
    if (*g_section)
        std::printf("  %-46s %4d checks, %d failed\n", g_section,
                    g_checks - g_sectionStart, g_failures - g_sectionFails);
    g_section = name; g_sectionStart = g_checks; g_sectionFails = g_failures;
}
static void failAt(const char* file, int line, const std::string& what) {
    ++g_failures;
    std::printf("FAIL %s:%d [%s] %s\n", file, line, g_section, what.c_str());
}
#define CHECK(cond)                                                        \
    do { ++g_checks; if (!(cond)) failAt(__FILE__, __LINE__, #cond); } while (0)
#define CHECK_EQ(got, want)                                                \
    do { ++g_checks; long long g_ = (long long)(got), w_ = (long long)(want); \
         if (g_ != w_) { char b_[256];                                     \
             std::snprintf(b_, sizeof(b_), "%s == %lld (0x%llx), want %s == %lld (0x%llx)", \
                           #got, g_, (unsigned long long)g_, #want, w_,   \
                           (unsigned long long)w_);                        \
             failAt(__FILE__, __LINE__, b_); } } while (0)
#define CHECK_STR(got, want)                                               \
    do { ++g_checks; std::string g_ = (got), w_ = (want);                  \
         if (g_ != w_) failAt(__FILE__, __LINE__,                          \
             std::string(#got " == \"") + g_ + "\", want \"" + w_ + "\""); } while (0)

static std::string readTextFile(const std::string& p) {
    std::FILE* f = std::fopen(p.c_str(), "rb");
    if (!f) return std::string();
    std::string s; char buf[65536]; std::size_t n;
    while ((n = std::fread(buf, 1, sizeof(buf), f)) > 0) s.append(buf, n);
    std::fclose(f);
    return s;
}
static bool fileReadable(const std::string& p) {
    std::FILE* f = std::fopen(p.c_str(), "rb");
    if (f) std::fclose(f);
    return f != nullptr;
}

// ----------------------------------------------------------------- SHA-256 --
static void testSha256() {
    section("SHA-256 (common.hpp, FIPS 180-4 vectors)");
    // NIST / well-known vectors, cross-checked against hashlib when written.
    CHECK_STR(mtg::sha256Hex(""),
              "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855");
    CHECK_STR(mtg::sha256Hex("abc"),
              "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
    // 56 bytes: the padding boundary where the length block spills over.
    CHECK_STR(mtg::sha256Hex("abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq"),
              "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1");
    CHECK_STR(mtg::sha256Hex("The quick brown fox jumps over the lazy dog"),
              "d7a8fbb307d7809469ca9abcb0082e4f8d5651e46d3cdb762d02d0bf37c9e592");
    CHECK_STR(mtg::sha256Hex(std::string(1000000, 'a')),
              "cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0");
    // Binary data: embedded NULs and high bytes must not be treated as text.
    std::vector<uint8_t> zeros(32, 0), all(256);
    for (int i = 0; i < 256; ++i) all[i] = (uint8_t)i;
    CHECK_STR(mtg::sha256Hex(zeros.data(), zeros.size()),
              "66687aadf862bd776c8fc18b8e9f8e20089714856ee233b3902a591d0d5f2925");
    CHECK_STR(mtg::sha256Hex(all.data(), all.size()),
              "40aff2e9d2d8922e47afd4648e6967497158785fbd1da870e7110266bf944880");

    // Streaming must equal one-shot at every block/padding boundary, fed in
    // awkward chunk sizes - this is how hashFile() actually uses it (64 KiB
    // reads of a 1.7 MB exe, last read short).
    const int lens[] = {0, 1, 54, 55, 56, 57, 63, 64, 65, 119, 120, 121,
                        127, 128, 129, 1000, 65535, 65536, 65537, 1700864};
    const std::size_t chunks[] = {1, 3, 63, 64, 65, 4096, 65536};
    for (int len : lens) {
        std::vector<uint8_t> d((std::size_t)len);
        uint32_t x = 0x12345678u;                    // deterministic LCG
        for (int i = 0; i < len; ++i) { x = x * 1664525u + 1013904223u; d[i] = (uint8_t)(x >> 24); }
        std::string want = mtg::sha256Hex(d.data(), d.size());
        for (std::size_t c : chunks) {
            mtg::Sha256 s;
            for (std::size_t off = 0; off < d.size(); off += c)
                s.update(d.data() + off, c < d.size() - off ? c : d.size() - off);
            CHECK_STR(s.finishHex(), want);
        }
        // reset() really resets (a reused object must not carry state).
        mtg::Sha256 s; s.update("garbage", 7); s.reset();
        s.update(d.data(), d.size());
        CHECK_STR(s.finishHex(), want);
    }
    // One flipped bit anywhere changes the digest: the whole point of the
    // launcher's baseline gate.
    std::string a = mtg::sha256Hex("magic.exe");
    CHECK(a != mtg::sha256Hex("magic.exf"));
    CHECK_EQ(a.size(), 64);
}

// ------------------------------------------------------------- scaling math --
static void testScaling() {
    section("fitAspect 1024x768 (common.hpp)");
    struct Case { int W, H, w, h, x, y, iscale, iw, ih; const char* who; };
    // Hand-computed, not copied from the code: scale = min(W/1024, H/768).
    // 1080p 1.40625, 1440p 1.875, 4K 2.8125, 1366x768 1.0, native 1.0,
    // ultrawide 1.875 (height-bound, so the extra width is all bar).
    const Case cases[] = {
        {1920, 1080, 1440, 1080, 240, 0, 1, 1024, 768,  "target 1080p"},
        {2560, 1440, 1920, 1440, 320, 0, 1, 1024, 768,  "target 1440p"},
        {3840, 2160, 2880, 2160, 480, 0, 2, 2048, 1536, "target 4K"},
        {1366, 768,  1024, 768,  171, 0, 1, 1024, 768,  "laptop 1366x768"},
        {1024, 768,  1024, 768,  0,   0, 1, 1024, 768,  "native 1024x768"},
        {3440, 1440, 1920, 1440, 760, 0, 1, 1024, 768,  "ultrawide 3440x1440"},
    };
    std::printf("\n  1024x768 campaign canvas, aspect-preserved fit\n");
    std::printf("  %-18s %-11s %7s  %-11s %-15s %-13s %s\n", "display", "game size",
                "scale", "offset", "bars L/R", "bars T/B", "integer scale");
    for (const Case& c : cases) {
        mtg::FitResult r = mtg::fitAspect(c.W, c.H);
        CHECK_EQ(r.rect.w, c.w); CHECK_EQ(r.rect.h, c.h);
        CHECK_EQ(r.rect.x, c.x); CHECK_EQ(r.rect.y, c.y);
        CHECK_EQ(r.integerScale, c.iscale);
        CHECK_EQ(r.integerRect.w, c.iw); CHECK_EQ(r.integerRect.h, c.ih);
        CHECK_EQ(r.integerRect.x, (c.W - c.iw) / 2);
        CHECK_EQ(r.integerRect.y, (c.H - c.ih) / 2);
        // Exactly 4:3 at every one of these sizes, no rounding slop at all.
        CHECK_EQ(r.rect.w * 3, r.rect.h * 4);
        // Centred to the pixel, never overflowing, and touching at least one
        // pair of edges (a fit that leaves bars on all four sides is wrong).
        CHECK(r.rect.x >= 0 && r.rect.y >= 0);
        CHECK(r.rect.x + r.rect.w <= c.W && r.rect.y + r.rect.h <= c.H);
        CHECK(std::abs((c.W - r.rect.w - r.rect.x) - r.rect.x) <= 1);
        CHECK(std::abs((c.H - r.rect.h - r.rect.y) - r.rect.y) <= 1);
        CHECK(r.rect.w == c.W || r.rect.h == c.H);
        CHECK(std::fabs(r.scale - (double)c.h / 768.0) < 1e-9 ||
              std::fabs(r.scale - (double)c.w / 1024.0) < 1e-9);
        char disp[64], size[64], off[64], lr[64], tb[64], isc[64];
        std::snprintf(disp, sizeof(disp), "%dx%d", c.W, c.H);
        std::snprintf(size, sizeof(size), "%dx%d", r.rect.w, r.rect.h);
        std::snprintf(off, sizeof(off), "(%d,%d)", r.rect.x, r.rect.y);
        std::snprintf(lr, sizeof(lr), "%d / %d px", r.rect.x, c.W - r.rect.w - r.rect.x);
        std::snprintf(tb, sizeof(tb), "%d / %d px", r.rect.y, c.H - r.rect.h - r.rect.y);
        std::snprintf(isc, sizeof(isc), "%dx = %dx%d at (%d,%d)", r.integerScale,
                      r.integerRect.w, r.integerRect.h, r.integerRect.x, r.integerRect.y);
        std::printf("  %-18s %-11s %6.4fx  %-11s %-15s %-13s %s   [%s]\n",
                    disp, size, r.scale, off, lr, tb, isc, c.who);
    }
    // The windowed offsets quoted below, checked rather than typed from memory.
    CHECK_EQ((1920 - 1024) / 2, 448);  CHECK_EQ((1080 - 768) / 2, 156);
    CHECK_EQ((2560 - 1024) / 2, 768);  CHECK_EQ((1440 - 768) / 2, 336);
    CHECK_EQ((3840 - 1024) / 2, 1408); CHECK_EQ((2160 - 768) / 2, 696);
    std::printf("  READ THIS TABLE CAREFULLY. fitAspect() is called by the launcher's\n"
                "  diagnostics report only; nothing in v1 resizes the game window to it.\n"
                "  Fullscreen switches the display to a real 1024x768 mode and asks the\n"
                "  driver for aspect scaling, so the table is what a correctly behaving\n"
                "  driver/monitor scaler should show - not a promise about a given one,\n"
                "  and a stretched 16:9 picture means the scaler ignored the request,\n"
                "  not that this math is wrong. Windowed mode leaves the window at its\n"
                "  own 1024x768 logical size and centres it (DPI-unaware, so Windows\n"
                "  virtualisation may scale it physically if the display is above\n"
                "  100%%); at 100%% that is 1024x768 at (448,156) on 1080p, (768,336)\n"
                "  on 1440p and (1408,696) on 4K - small on a 4K screen at 100%%, which\n"
                "  is the honest trade for untouched client area and exact clicks.\n\n");

    // Odd leftovers: the extra pixel goes right/bottom, never off-screen.
    mtg::FitResult odd = mtg::fitAspect(1367, 768);
    CHECK_EQ(odd.rect.w, 1024); CHECK_EQ(odd.rect.x, 171);
    CHECK_EQ(1367 - odd.rect.w - odd.rect.x, 172);
    // Portrait / rotated: width-bound, bars top and bottom.
    mtg::FitResult p = mtg::fitAspect(1080, 1920);
    CHECK_EQ(p.rect.w, 1080); CHECK_EQ(p.rect.h, 810);
    CHECK_EQ(p.rect.x, 0);    CHECK_EQ(p.rect.y, 555);
    // Smaller than the canvas: shrink, integer scale 0, integer rect = fit.
    mtg::FitResult s = mtg::fitAspect(800, 600);
    CHECK_EQ(s.rect.w, 800); CHECK_EQ(s.rect.h, 600); CHECK_EQ(s.integerScale, 0);
    CHECK_EQ(s.integerRect.w, 800); CHECK_EQ(s.integerRect.h, 600);
    mtg::FitResult tiny = mtg::fitAspect(640, 480);
    CHECK_EQ(tiny.rect.w, 640); CHECK_EQ(tiny.rect.h, 480);
    // Exact integer multiples and one pixel short of one.
    CHECK_EQ(mtg::fitAspect(2048, 1536).integerScale, 2);
    CHECK_EQ(mtg::fitAspect(2047, 1536).integerScale, 1);
    CHECK_EQ(mtg::fitAspect(2048, 1535).integerScale, 1);
    CHECK_EQ(mtg::fitAspect(3072, 2304).integerScale, 3);
    CHECK_EQ(mtg::fitAspect(4096, 3072).integerScale, 4);
    CHECK_EQ(mtg::integerScaleFor(1024, 768, 3840, 2160), 2);   // height-bound
    // Degenerate input must not divide by zero or invent a rectangle.
    for (int bad : {0, -1, -1920}) {
        mtg::FitResult b = mtg::fitAspect(bad, 1080);
        CHECK_EQ(b.rect.w, 0); CHECK_EQ(b.rect.h, 0); CHECK_EQ(b.integerScale, 0);
        CHECK_EQ(mtg::fitAspect(1920, bad).rect.w, 0);
        CHECK_EQ(mtg::fitAspect(bad, 768, 1920, 1080).rect.w, 0);
        CHECK_EQ(mtg::integerScaleFor(1024, 768, bad, 1080), 0);
    }
    // A different canvas through the general form (800x600 shell art).
    mtg::FitResult shell = mtg::fitAspect(800, 600, 1920, 1080);
    CHECK_EQ(shell.rect.w, 1440); CHECK_EQ(shell.rect.h, 1080); CHECK_EQ(shell.rect.x, 240);

    // Property sweep: every plausible desktop, including silly ones. Never
    // overflow by even one pixel (that pixel is a clipped column of the
    // game), always centred within a pixel, aspect within rounding error,
    // integer rect always a true whole multiple that also fits.
    for (int W = 320; W <= 5120; W += 37)
        for (int H = 240; H <= 2880; H += 41) {
            mtg::FitResult r = mtg::fitAspect(W, H);
            CHECK(r.rect.w >= 1 && r.rect.h >= 1);
            CHECK(r.rect.x >= 0 && r.rect.y >= 0);
            CHECK(r.rect.x + r.rect.w <= W && r.rect.y + r.rect.h <= H);
            CHECK(std::abs((W - r.rect.w - r.rect.x) - r.rect.x) <= 1);
            CHECK(std::abs((H - r.rect.h - r.rect.y) - r.rect.y) <= 1);
            // |w*768 - h*1024| <= half a pixel of each axis, i.e. 896.
            CHECK(std::abs(r.rect.w * 768 - r.rect.h * 1024) <= 896);
            CHECK(r.rect.w == W || r.rect.h == H ||
                  std::abs(r.rect.w - W) <= 1 || std::abs(r.rect.h - H) <= 1);
            if (r.integerScale >= 1) {
                CHECK_EQ(r.integerRect.w, 1024 * r.integerScale);
                CHECK_EQ(r.integerRect.h, 768 * r.integerScale);
                CHECK(r.integerRect.x + r.integerRect.w <= W);
                CHECK(r.integerRect.y + r.integerRect.h <= H);
                // And it really is the LARGEST whole scale that fits.
                CHECK(1024 * (r.integerScale + 1) > W || 768 * (r.integerScale + 1) > H);
            } else {
                CHECK(W < 1024 || H < 768);
            }
        }
}

// --------------------------------------------------------- duel 4:3 geometry --
// mtgfix_duel_rect (patches.hpp): the screen magic.exe is TOLD it has.
// Work areas below are logical (DPI-unaware) units with a taskbar already
// subtracted, because that is what SPI_GETWORKAREA hands an unaware process:
// physical / scale, taskbar likewise. The first row is the measured one
// (3840x2160 @175%, 84px taskbar -> logical desktop 2194x1234, work
// 2194x1186, 2026-12-11 forensics); the rest are the plausible grid.
static void testDuelGeometry() {
    section("duel 4:3 rect (patches.hpp mtgfix_duel_rect)");
    struct Case { const char* what; int wx, wy, W, H; int x, y, w, h, clamped; };
    const Case cases[] = {
        // what                        work area              spoofed rect
        {"4K@175% (measured)",         0, 0, 2194, 1186,      306, 0, 1581, 1186, 0},
        {"1080p@100%",                 0, 0, 1920, 1032,      272, 0, 1376, 1032, 0},
        {"1080p@125%",                 0, 0, 1536,  826,      217, 0, 1101,  826, 0},
        {"1080p@150%",                 0, 0, 1280,  688,      181, 0,  917,  688, 0},
        {"1440p@100%",                 0, 0, 2560, 1392,      352, 0, 1856, 1392, 0},
        {"1440p@125%",                 0, 0, 2048, 1114,      281, 0, 1485, 1114, 0},
        {"1440p@150%",                 0, 0, 1707,  928,      235, 0, 1237,  928, 0},
        {"4K@100%",                    0, 0, 3840, 2112,      512, 0, 2816, 2112, 0},
        {"4K@150%",                    0, 0, 2560, 1408,      341, 0, 1877, 1408, 0},
        {"4K@200%",                    0, 0, 1920, 1056,      256, 0, 1408, 1056, 0},
        {"1024x768 mode, taskbar",     0, 0, 1024,  720,       32, 0,  960,  720, 0},
        {"4:3 panel 1600x1200",        0, 0, 1600, 1152,       32, 0, 1536, 1152, 0},
        {"portrait 1080x1920",         0, 0, 1080, 1872,        0, 531, 1080, 810, 0},
        {"ultrawide 3440x1440",        0, 0, 3440, 1392,      792, 0, 1856, 1392, 0},
        {"taskbar on top",             0, 48, 1920, 1032,     272, 48, 1376, 1032, 0},
        {"taskbar on left",            64, 0, 1856, 1080,     272, 0, 1440, 1080, 0},
        {"primary left of origin",     -1920, 0, 1920, 1032,  -1648, 0, 1376, 1032, 0},
        {"exactly the design size",    0, 0,  800,  600,        0, 0,  800,  600, 0},
        // Sub-design logical areas: 800x600 pinned to the origin, flagged.
        {"1080p@175%-ish, too short",  0, 0, 1097,  589,        0, 0,  800,  600, 1},
        {"a pixel too narrow",         10, 20, 799, 600,      10, 20, 800,  600, 1},
    };
    for (const Case& c : cases) {
        MtgDuelRect r = mtgfix_duel_rect(c.wx, c.wy, c.W, c.H, 1);
        CHECK_EQ(r.x, c.x); CHECK_EQ(r.y, c.y);
        CHECK_EQ(r.w, c.w); CHECK_EQ(r.h, c.h);
        CHECK_EQ(r.clampedMin, c.clamped);
        if (!c.clamped) {
            // Inside the work area (nothing under the taskbar), 4:3 to
            // under a pixel, and maximal: one dimension is the work area's.
            CHECK(r.x >= c.wx && r.y >= c.wy);
            CHECK(r.x + r.w <= c.wx + c.W && r.y + r.h <= c.wy + c.H);
            CHECK(std::abs(r.w * 3 - r.h * 4) <= 3);
            CHECK(r.w == c.W || r.h == c.H);
            // Never bigger than the desktop the game already proved it can
            // fill - the whole safety argument for defaulting this on.
            CHECK(r.w <= c.W && r.h <= c.H);
            // Centred to within the odd pixel.
            CHECK(std::abs((c.W - r.w - (r.x - c.wx)) - (r.x - c.wx)) <= 1);
            CHECK(std::abs((c.H - r.h - (r.y - c.wy)) - (r.y - c.wy)) <= 1);
        }
        std::printf("    %-26s work %4dx%-4d -> told %4dx%-4d at (%d,%d)%s\n",
                    c.what, c.W, c.H, r.w, r.h, r.x, r.y,
                    r.clampedMin ? "  [800x600 floor]" : "");
    }
    // The measured physical result, the number a screenshot will be checked
    // against: logical 1581x1186 at x=306, x1.75 DPI virtualisation.
    CHECK_EQ((int)(1581 * 1.75), 2766); CHECK_EQ((int)(1186 * 1.75), 2075);
    CHECK_EQ((int)(306 * 1.75), 535);   // taskbar top is 2076: nothing covered

    // topleft: same size, work-area origin (the dialog-offset fallback).
    MtgDuelRect tl = mtgfix_duel_rect(64, 48, 1856, 1032, 0);
    CHECK_EQ(tl.x, 64); CHECK_EQ(tl.y, 48);
    CHECK_EQ(tl.w, mtgfix_duel_rect(64, 48, 1856, 1032, 1).w);
    CHECK_EQ(tl.h, mtgfix_duel_rect(64, 48, 1856, 1032, 1).h);
    // Garbage in, inactive out (w==0 is duel_setup's fall-back-to-fill signal).
    for (int bad : {0, -1, -1920}) {
        CHECK_EQ(mtgfix_duel_rect(0, 0, bad, 1032, 1).w, 0);
        CHECK_EQ(mtgfix_duel_rect(0, 0, 1920, bad, 1).w, 0);
    }
    // Sweep: no work area in any plausible range escapes the invariants.
    for (int W = 640; W <= 5120; W += 37)
        for (int H = 480; H <= 2880; H += 41) {
            MtgDuelRect r = mtgfix_duel_rect(-100, 50, W, H, 1);
            CHECK(r.w >= 800 && r.h >= 600);
            CHECK(std::abs(r.w * 3 - r.h * 4) <= 3);
            if (r.clampedMin) {
                CHECK_EQ(r.w, 800); CHECK_EQ(r.h, 600);
                CHECK_EQ(r.x, -100); CHECK_EQ(r.y, 50);
            } else {
                CHECK(r.x >= -100 && r.y >= 50);
                CHECK(r.x + r.w <= -100 + W && r.y + r.h <= 50 + H);
                CHECK(r.w == W || r.h == H);
            }
        }
}

// ------------------------------------------------------------ L6 site finder --
// Both implementations are exercised on the same bytes: mtg::findL6Site
// (common.hpp, launcher side) and mtgfix_find_l6_immediate (patches.hpp,
// the one that actually gates the in-process patch). They must agree.
//
// Catalogued layout (research/CARDART-EXACT.md 2.1/2.2, which settled
// RECIPE.md section 3's off-by-one): push opcode at call-11, imm32 at
// call-10, six bytes of `push 0; mov eax,[ebp-0x10]; push eax`, then
// FF 15 <base+iatRva>.
namespace {
const std::size_t kCall = 64;
std::vector<uint8_t> l6Buffer() {
    std::vector<uint8_t> b(128, 0x90);                 // NOP filler
    b[kCall] = 0xFF; b[kCall + 1] = 0x15;             // call [CreateFileMappingA]
    uint32_t slot = 0x400000u + 0x541914u;             // magic.exe slot VA
    std::memcpy(&b[kCall + 2], &slot, 4);
    return b;
}
void putPush(std::vector<uint8_t>& b, std::size_t opcodeAt, uint32_t imm) {
    b[opcodeAt] = 0x68;
    std::memcpy(&b[opcodeAt + 1], &imm, 4);
}
void putExact(std::vector<uint8_t>& b, uint32_t imm = 0x08000000u) {
    putPush(b, kCall - 11, imm);
    const uint8_t gap[6] = {0x6A, 0x00, 0x8B, 0x45, 0xF0, 0x50};
    std::memcpy(&b[kCall - 6], gap, 6);
}
int dllFinder(const std::vector<uint8_t>& b) {
    return mtgfix_find_l6_immediate(b.data() + kCall - 16, b.data() + kCall);
}
}  // namespace

static void testL6() {
    section("L6 CreateFileMapping site finder (both impls)");
    {   // Exact catalogued layout.
        std::vector<uint8_t> b = l6Buffer(); putExact(b);
        mtg::L6Site s = mtg::findL6Site(b.data(), b.size(), kCall);
        CHECK(s.found); CHECK_EQ(s.candidates, 1);
        CHECK_EQ(s.pushOffset, kCall - 11);
        CHECK_EQ(s.immOffset, kCall - 10);
        CHECK_EQ(s.callOffset, kCall);
        CHECK_EQ(dllFinder(b), -10);        // == l6ImmRva - l6CallRva, every module
        // The DWORD we would overwrite, and what we would write.
        uint32_t imm; std::memcpy(&imm, &b[s.immOffset], 4);
        CHECK_EQ(imm, 0x08000000u);
        uint32_t fixed = 0x08000002u;       // SEC_COMMIT | PAGE_READONLY
        std::memcpy(&b[s.immOffset], &fixed, 4);
        CHECK_EQ(b[kCall - 11], 0x68);      // opcode untouched
        CHECK_EQ(b[kCall - 10], 0x02); CHECK_EQ(b[kCall - 9], 0x00);
        CHECK_EQ(b[kCall - 8], 0x00);  CHECK_EQ(b[kCall - 7], 0x08);
        CHECK_EQ(b[kCall], 0xFF);      CHECK_EQ(b[kCall + 1], 0x15);
        // Idempotence: a patched site is no longer a candidate, so a second
        // pass (poller, DLL reload) cannot double-patch or "find" it again.
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found);
        CHECK_EQ(dllFinder(b), 0);
    }
    {   // The twelve already-correct calls: SEC_COMMIT|PAGE_READWRITE.
        // Leaving these alone is the entire reason for matching bytes
        // instead of hooking the API.
        for (uint32_t ok : {0x08000004u, 0x08000002u, 0x08000008u, 0x00000004u,
                            0x08000000u + 0x100u, 0x04000000u}) {
            std::vector<uint8_t> b = l6Buffer(); putExact(b, ok);
            CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found);
            CHECK_EQ(mtg::findL6Site(b.data(), b.size(), kCall).candidates, 0);
            CHECK_EQ(dllFinder(b), 0);
        }
    }
    {   // Ambiguous: two candidate pushes in the window. Refuse, do not pick.
        std::vector<uint8_t> b = l6Buffer(); putExact(b);
        putPush(b, kCall - 16, 0x08000000u);
        mtg::L6Site s = mtg::findL6Site(b.data(), b.size(), kCall);
        CHECK(!s.found); CHECK_EQ(s.candidates, 2);
        CHECK_EQ(s.immOffset, 0);           // no half-answer to patch by accident
        CHECK_EQ(dllFinder(b), 0);
    }
    {   // Bad call opcode / bad push opcode / truncated pattern.
        std::vector<uint8_t> b = l6Buffer(); putExact(b); b[kCall] = 0xE8;
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        b = l6Buffer(); putExact(b); b[kCall + 1] = 0xD0;          // FF D0 = call eax
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        b = l6Buffer(); putExact(b); b[kCall - 11] = 0x69;         // imul, not push
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        b = l6Buffer(); putExact(b); b[kCall - 7] = 0x07;          // imm high byte
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        b = l6Buffer();                                             // no push at all
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        // Pattern straddling the call, or wholly before the window.
        b = l6Buffer(); putPush(b, kCall - 4, 0x08000000u);
        b[kCall] = 0xFF; b[kCall + 1] = 0x15;   // putPush clobbered the call; restore
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        b = l6Buffer(); putPush(b, kCall - 17, 0x08000000u);
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
        b = l6Buffer(); putPush(b, kCall + 8, 0x08000000u);        // after the call
        CHECK(!mtg::findL6Site(b.data(), b.size(), kCall).found); CHECK_EQ(dllFinder(b), 0);
    }
    {   // Off by one, both ways. The finder is a *finder*: it reports where
        // the bytes really are, and fixdll.cpp's strict check
        // (finder == l6ImmRva - l6CallRva, i.e. -10) is what refuses a site
        // that is not at the catalogued offset. Both halves are asserted, so
        // the RECIPE.md contradiction can never be "resolved" by guessing.
        for (int delta : {-12, -10, -9, -16, -5}) {   // opcode position rel. to call
            std::vector<uint8_t> b = l6Buffer();
            putPush(b, (std::size_t)((int)kCall + delta), 0x08000000u);
            mtg::L6Site s = mtg::findL6Site(b.data(), b.size(), kCall);
            CHECK(s.found);
            CHECK_EQ(s.pushOffset, (long long)kCall + delta);
            CHECK_EQ(s.immOffset, (long long)kCall + delta + 1);
            CHECK_EQ(dllFinder(b), delta + 1);
            CHECK((dllFinder(b) == -10) == (delta == -11));  // only exact passes strict
        }
    }
    {   // The two implementations agree at every position and every window
        // edge, and neither reads out of bounds on a short buffer.
        for (int delta = -20; delta <= 4; ++delta) {
            std::vector<uint8_t> b = l6Buffer();
            if ((int)kCall + delta >= 0 && (int)kCall + delta + 5 <= (int)b.size()) {
                putPush(b, (std::size_t)((int)kCall + delta), 0x08000000u);
                b[kCall] = 0xFF; b[kCall + 1] = 0x15;
            }
            mtg::L6Site s = mtg::findL6Site(b.data(), b.size(), kCall);
            int d = dllFinder(b);
            CHECK(s.found == (d != 0));
            if (s.found) CHECK_EQ((long long)s.immOffset - (long long)kCall, d);
        }
        CHECK(!mtg::findL6Site(nullptr, 0, 0).found);
        CHECK_EQ(mtgfix_find_l6_immediate(nullptr, nullptr), 0);
        std::vector<uint8_t> b = l6Buffer(); putExact(b);
        CHECK(!mtg::findL6Site(b.data(), kCall + 1, kCall).found);   // FF but no 15
        CHECK(!mtg::findL6Site(b.data(), b.size(), b.size()).found);
        CHECK(!mtg::findL6Site(b.data(), b.size(), b.size() + 1000).found);
        // Call near the start of the image: window clamps instead of wrapping.
        std::vector<uint8_t> head(32, 0x90);
        head[11] = 0xFF; head[12] = 0x15; putPush(head, 0, 0x08000000u);
        mtg::L6Site s = mtg::findL6Site(head.data(), head.size(), 11);
        CHECK(s.found); CHECK_EQ(s.immOffset, 1);
    }
    {   // Whole-image inventory (diagnostic): three bad sites among correct
        // calls and decoy FF 15s must come back as exactly three.
        std::vector<uint8_t> img(4096, 0x90);
        const std::size_t bad[] = {200, 1000, 3000};
        for (std::size_t c : bad) {
            img[c] = 0xFF; img[c + 1] = 0x15; putPush(img, c - 11, 0x08000000u);
        }
        for (std::size_t c : {500u, 1500u, 2000u, 3500u}) {   // correct 0x08000004
            img[c] = 0xFF; img[c + 1] = 0x15; putPush(img, c - 11, 0x08000004u);
        }
        img[700] = 0xFF; img[701] = 0x15;                     // unrelated import call
        std::vector<mtg::L6Site> sites = mtg::findL6Sites(img.data(), img.size());
        CHECK_EQ(sites.size(), 3);
        if (sites.size() == 3)
            for (int i = 0; i < 3; ++i) {
                CHECK_EQ(sites[i].callOffset, bad[i]);
                CHECK_EQ(sites[i].immOffset, bad[i] - 10);
            }
        CHECK(mtg::findL6Sites(nullptr, 0).empty());
        CHECK(mtg::findL6Sites(img.data(), 0).empty());
    }
}

// ------------------------------------------------------- card-art size model --
static void testCardArt() {
    section("card-art workspace model (patches.hpp)");
    // The two observed requests that define the defect
    // (research/CARDART-EXACT.md 1.4, RECIPE.md section 4).
    // 324x282 duel: stride round_up(972,4)=972, 972*282 = 274,104.
    CHECK_EQ(mtgfix_cardart_bytes(324, 282, 232), 274104);
    // 385x335 deck builder, 9th call: stride round_up(1155,4)=1156,
    // 1156*335 = 387,260. October's 315,392 ceiling rejected this and broke
    // the deck builder; v1's buffer must not.
    CHECK_EQ(mtgfix_cardart_bytes(385, 335, 232), 387260);
    CHECK(387260 > 315392);                        // why there is no ceiling
    CHECK(274104 > 248832);                        // past the measured boundary
    CHECK(274104 > 249480);                        // and over the pointer global
    CHECK(mtgfix_cardart_bytes(385, 335, 232) < 32ull * 1024 * 1024);
    // Source geometry: rows = max(H, sourceH), both directions.
    CHECK_EQ(mtgfix_cardart_bytes(288, 232, 232), 864 * 232);
    CHECK_EQ(mtgfix_cardart_bytes(324, 282, 400), 972 * 400);   // source taller
    CHECK_EQ(mtgfix_cardart_bytes(324, 282, 0), 274104);        // header unread
    CHECK_EQ(mtgfix_cardart_bytes(324, 282, -5), 274104);
    // Stride rounding to 4, every residue.
    CHECK_EQ(mtgfix_cardart_bytes(1, 1, 0), 4);
    CHECK_EQ(mtgfix_cardart_bytes(2, 1, 0), 8);
    CHECK_EQ(mtgfix_cardart_bytes(3, 1, 0), 12);
    CHECK_EQ(mtgfix_cardart_bytes(4, 1, 0), 12);
    CHECK_EQ(mtgfix_cardart_bytes(5, 1, 0), 16);
    CHECK_EQ(mtgfix_cardart_bytes(323, 1, 0), 972);
    CHECK_EQ(mtgfix_cardart_bytes(385, 1, 0), 1156);
    for (long w = 1; w <= 4096; ++w) {
        uint64_t stride = mtgfix_cardart_bytes(w, 1, 0);
        CHECK(stride % 4 == 0 && stride >= (uint64_t)w * 3 && stride < (uint64_t)w * 3 + 4);
    }
    // Degenerate geometry is 0, never a small plausible number.
    CHECK_EQ(mtgfix_cardart_bytes(0, 282, 232), 0);
    CHECK_EQ(mtgfix_cardart_bytes(324, 0, 232), 0);
    CHECK_EQ(mtgfix_cardart_bytes(-324, 282, 232), 0);
    CHECK_EQ(mtgfix_cardart_bytes(324, -282, 232), 0);
    // 64-bit: insane geometry must stay insane instead of wrapping small
    // (the detour grows the buffer from this number, capped at 512 MiB).
    CHECK(mtgfix_cardart_bytes(100000, 100000, 0) > 0xFFFFFFFFull);
    CHECK_EQ(mtgfix_cardart_bytes(100000, 100000, 0), 300000ull * 100000ull);
    CHECK(mtgfix_cardart_bytes(4096, 1024, 32767) > 512ull * 1024 * 1024 / 2);
    // Monotonic in both axes.
    for (long w = 16; w < 1024; w += 16)
        CHECK(mtgfix_cardart_bytes(w + 16, 300, 232) > mtgfix_cardart_bytes(w, 300, 232));
    for (long h = 16; h < 1024; h += 16)
        CHECK(mtgfix_cardart_bytes(324, h + 16, 0) > mtgfix_cardart_bytes(324, h, 0));
}

// ---------------------------------------------------------------------- INI --
static void testIni(const std::string& shippedIniPath) {
    section("INI parser + string/path helpers (common.hpp)");
    mtg::Ini ini = mtg::iniParse(
        "; a comment\r\n"
        "# another comment\r\n"
        "orphan=before any section\r\n"
        "\r\n"
        "[Display]\r\n"
        "Mode = Windowed\r\n"
        "center=1\r\n"
        "backdrop = 0 ; trailing comment\r\n"
        "spoof_metrics=off\r\n"
        "[game]\n"
        "path=C:\\Magic\\Program\n"
        "quoted=\"C:\\Program Files\\Magic; The Gathering\\Program\"\n"
        "empty=\n"
        "equals=a=b=c\n"
        "  spaced key  =  spaced value  \n"
        "this line has no equals and is ignored\n"
        "=novaluekey\n"
        "[debug]\n"
        "verbose=1\n"
        "cardart=both\n"
        "hex=0x402800\n"
        "negative=-3\n"
        "word=banana\n"
        "[display]\n"                       // repeated section merges
        "dpi=permonitor\n"
        "center=0\n"                        // last write wins
        "[last]\n"
        "nofinalnewline=yes");              // no trailing newline
    CHECK_STR(ini.get("display", "mode"), "Windowed");     // case-insensitive names
    CHECK_STR(ini.get("DISPLAY", "MODE"), "Windowed");
    CHECK_STR(ini.get("display", "dpi"), "permonitor");
    CHECK_EQ(ini.getInt("display", "center", 9), 0);
    CHECK_EQ(ini.getInt("display", "backdrop", 9), 0);     // trailing comment stripped
    CHECK(!ini.getBool("display", "spoof_metrics", true));
    CHECK_STR(ini.get("game", "path"), "C:\\Magic\\Program");
    // Quoted values keep spaces AND semicolons - a game folder can have both.
    CHECK_STR(ini.get("game", "quoted"), "C:\\Program Files\\Magic; The Gathering\\Program");
    CHECK(ini.has("game", "empty")); CHECK_STR(ini.get("game", "empty", "x"), "");
    CHECK_STR(ini.get("game", "equals"), "a=b=c");         // split on FIRST '='
    CHECK_STR(ini.get("game", "spaced key"), "spaced value");
    CHECK_STR(ini.get("", "orphan"), "before any section");
    CHECK_EQ(ini.getInt("debug", "verbose", 0), 1);
    CHECK_EQ(ini.getInt("debug", "hex", 0), 0x402800);
    CHECK_EQ(ini.getInt("debug", "negative", 0), -3);
    CHECK_EQ(ini.getInt("debug", "word", 77), 77);         // unparsable -> default
    CHECK_EQ(ini.getInt("debug", "missing", 77), 77);
    CHECK_EQ(ini.getInt("nope", "missing", 77), 77);
    CHECK_STR(ini.get("debug", "missing", "fallback"), "fallback");
    CHECK(!ini.has("debug", "missing")); CHECK(!ini.has("nope", "x"));
    CHECK(ini.getBool("last", "nofinalnewline", false));
    for (const char* t : {"1", "true", "TRUE", "yes", "on", " On "})
        CHECK(mtg::iniParse(std::string("[s]\nk=") + t).getBool("s", "k", false));
    for (const char* f : {"0", "false", "FALSE", "no", "off"})
        CHECK(!mtg::iniParse(std::string("[s]\nk=") + f).getBool("s", "k", true));
    CHECK(mtg::iniParse("[s]\nk=maybe").getBool("s", "k", true));   // unknown -> default
    CHECK(!mtg::iniParse("[s]\nk=maybe").getBool("s", "k", false));
    // Empty / garbage input is an empty config, not a crash.
    CHECK(mtg::iniParse("").sections.empty());
    CHECK(mtg::iniParse("\n\n\n").sections.empty());
    CHECK(mtg::iniParse("[unclosed\nk=v").has("", "k"));
    CHECK(mtg::iniParse(std::string("\x00\x01\x02", 3)).sections.empty());
    mtg::Ini w; w.set("Display", "Mode", "native");
    CHECK_STR(w.get("display", "mode"), "native");

    // Display-mode vocabulary shared by ini, env var and command line.
    CHECK_STR(mtg::normaliseDisplayMode("fullscreen"), "fullscreen");
    CHECK_STR(mtg::normaliseDisplayMode(" FullScreen "), "fullscreen");
    CHECK_STR(mtg::normaliseDisplayMode("full"), "fullscreen");
    CHECK_STR(mtg::normaliseDisplayMode("fs"), "fullscreen");
    CHECK_STR(mtg::normaliseDisplayMode("window"), "windowed");
    CHECK_STR(mtg::normaliseDisplayMode("win"), "windowed");
    CHECK_STR(mtg::normaliseDisplayMode("native"), "native");
    CHECK_STR(mtg::normaliseDisplayMode(""), "fullscreen");
    CHECK_STR(mtg::normaliseDisplayMode("borderless"), "fullscreen");  // not a mode
    CHECK_STR(mtg::normaliseDisplayMode("borderless", "windowed"), "windowed");
    CHECK(mtg::isDisplayMode("windowed")); CHECK(!mtg::isDisplayMode("win"));

    // The ini we actually ship parses to the defaults the README promises.
    if (!shippedIniPath.empty() && fileReadable(shippedIniPath)) {
        mtg::Ini ship = mtg::iniParse(readTextFile(shippedIniPath));
        CHECK_STR(mtg::normaliseDisplayMode(ship.get("display", "mode")), "fullscreen");
        CHECK_EQ(ship.getInt("debug", "verbose", 0), 1);
        CHECK_STR(ship.get("debug", "cardart"), "both");
        CHECK(ship.has("game", "path"));
        CHECK_STR(ship.get("game", "path"), "");     // launcher fills it in
        CHECK_STR(ship.get("display", "duel_aspect"), "4x3");  // fix-loop 1 default
        CHECK(!ship.has("display", "duel_position"));
        // The commented-out knobs must stay commented out.
        CHECK(!ship.has("display", "center"));
        CHECK(!ship.has("display", "spoof_metrics"));
        CHECK(!ship.has("debug", "log_dir"));
    } else {
        ++g_checks;
        failAt(__FILE__, __LINE__, "shipped mtg-restoration.ini not found at " + shippedIniPath);
    }

    // INI write -> read-back round trip (mtg::iniUpdateText, what the
    // launcher's iniWriteValue wraps). This is the bare double-click path:
    // first launch finds the game and remembers [game] path=, every later
    // launch has only this file to go on. On 2026-12-11 it was never
    // exercised - every launch after the first passed --game explicitly.
    {
        const std::string shippedShape =
            "; Magic: The Gathering - Restoration\r\n"
            "\r\n"
            "[game]\r\n"
            "; The folder that contains magic.exe\r\n"
            "path=\r\n"
            "\r\n"
            "[display]\r\n"
            "mode=fullscreen\r\n"
            "duel_aspect=4x3\r\n"
            "; center=1          ; put the game window in the middle\r\n"
            "\r\n"
            "[debug]\r\n"
            "verbose=1\r\n";
        const char* paths[] = {
            "C:\\Games\\Magic-DOTP-v3.0-InstallAudit-20261007\\Program",
            "C:\\Magic\\Program",
            "C:\\Program Files\\Magic The Gathering\\Program",  // spaces
            "D:\\Games\\Magic ; The Gathering\\Program",          // " ;" inside
            "C:\\Magic=Program\\Program",                        // '=' inside
        };
        for (const char* pth : paths) {
            std::string written = mtg::iniUpdateText(shippedShape, "game", "path", pth);
            mtg::Ini back = mtg::iniParse(written);
            CHECK_STR(back.get("game", "path"), pth);            // the round trip
            CHECK_STR(back.get("display", "mode"), "fullscreen"); // neighbours intact
            CHECK_STR(back.get("display", "duel_aspect"), "4x3");
            CHECK_EQ(back.getInt("debug", "verbose", 0), 1);
            CHECK(written.find("; The folder that contains magic.exe") !=
                  std::string::npos);                            // comments kept
            CHECK(!back.has("display", "center"));               // still commented
            // Rewriting replaces, never duplicates (a second path= line would
            // make last-write-wins an accident of ordering).
            std::string twice = mtg::iniUpdateText(written, "game", "path",
                                                   "C:\\Elsewhere\\Program");
            CHECK_STR(mtg::iniParse(twice).get("game", "path"), "C:\\Elsewhere\\Program");
            CHECK_EQ(twice.find("path="), twice.rfind("path="));
        }
        // The other key the launcher writes, and a section that is not there.
        std::string m = mtg::iniUpdateText(shippedShape, "display", "mode", "windowed");
        CHECK_STR(mtg::iniParse(m).get("display", "mode"), "windowed");
        std::string n = mtg::iniUpdateText("[debug]\nverbose=1\n", "game", "path",
                                           "C:\\Magic\\Program");
        CHECK_STR(mtg::iniParse(n).get("game", "path"), "C:\\Magic\\Program");
        CHECK_EQ(mtg::iniParse(n).getInt("debug", "verbose", 0), 1);
        std::string e = mtg::iniUpdateText("", "game", "path", "C:\\Magic\\Program");
        CHECK_STR(mtg::iniParse(e).get("game", "path"), "C:\\Magic\\Program");
        // LF-only input, no trailing newline, key present but commented out.
        std::string c = mtg::iniUpdateText("[display]\n; duel_aspect=fill",
                                           "display", "duel_aspect", "4x3");
        CHECK_STR(mtg::iniParse(c).get("display", "duel_aspect"), "4x3");
        // Case-insensitive section/key match, as the parser promises.
        std::string u = mtg::iniUpdateText("[Game]\r\nPath=C:\\Old\r\n",
                                           "game", "path", "C:\\New\\Program");
        CHECK_STR(mtg::iniParse(u).get("game", "path"), "C:\\New\\Program");
        CHECK(u.find("C:\\Old") == std::string::npos);
    }

    // The October FaceMaker fixture, recognised by hash and only by hash.
    CHECK(mtg::isOctoberFaceMakerFixture(
        "2ba65cadf88f302f39371bad1ce789707e248a7143d91587b45c8ad94c3707ec"));
    CHECK(mtg::isOctoberFaceMakerFixture(
        " 2BA65CADF88F302F39371BAD1CE789707E248A7143D91587B45C8AD94C3707EC "));
    CHECK(!mtg::isOctoberFaceMakerFixture(mtg::faceMakerPristineSha256()));
    CHECK(!mtg::isOctoberFaceMakerFixture(""));
    CHECK(!mtg::isOctoberFaceMakerFixture("2ba65cad"));   // a prefix is not a hash
    CHECK(std::string(mtg::faceMakerFixtureWarning()).find(
              "don't prove a pristine install") != std::string::npos);

    // Path helpers: Windows-shaped in, Windows-shaped out, even on Linux.
    CHECK_STR(mtg::joinPath("C:\\Magic\\Program", "magic.exe"), "C:\\Magic\\Program\\magic.exe");
    CHECK_STR(mtg::joinPath("C:\\Magic\\Program\\", "magic.exe"), "C:\\Magic\\Program\\magic.exe");
    CHECK_STR(mtg::joinPath("C:\\Magic\\Program", "SaveGame/x.sav"), "C:\\Magic\\Program\\SaveGame\\x.sav");
    CHECK_STR(mtg::joinPath("C:\\Magic", "\\Program"), "C:\\Magic\\Program");
    CHECK_STR(mtg::joinPath("", "magic.exe"), "magic.exe");
    CHECK_STR(mtg::joinPath("C:\\Magic", ""), "C:\\Magic");
    CHECK_STR(mtg::baseName("C:\\Magic\\Program\\Shandalar.exe"), "Shandalar.exe");
    CHECK_STR(mtg::baseName("magic.exe"), "magic.exe");
    CHECK_STR(mtg::dirName("C:\\Magic\\Program\\magic.exe"), "C:\\Magic\\Program");
    CHECK_STR(mtg::dirName("C:\\magic.exe"), "C:\\");          // drive root keeps slash
    CHECK_STR(mtg::dirName("magic.exe"), "");
    CHECK_STR(mtg::stripTrailingSep("C:\\Magic\\Program\\"), "C:\\Magic\\Program");
    CHECK_STR(mtg::stripTrailingSep("C:\\"), "C:\\");
    CHECK_STR(mtg::stripExtension("Shandalar.exe"), "Shandalar");
    CHECK_STR(mtg::stripExtension("C:\\Magic.v3\\shandalar"), "C:\\Magic.v3\\shandalar");
    CHECK_STR(mtg::trim("  \t x y \r\n"), "x y");
    CHECK(mtg::iequals("MAGIC.EXE", "magic.exe"));
    CHECK(!mtg::iequals("magic.exe", "magic.dll"));
    CHECK(mtg::isPrintableAscii("C:\\Magic\\Restoration\\mtgfix.dll"));
    CHECK(!mtg::isPrintableAscii("C:\\M\xc3\xa4gic\\mtgfix.dll"));
    CHECK(mtg::containsSpace("C:\\Program Files"));
    CHECK(!mtg::containsSpace("C:\\Magic"));
    const uint8_t hb[] = {0x55, 0x8B, 0xEC, 0x00};
    CHECK_STR(mtg::hexBytes(hb, 4), "55 8b ec 00");
}

// ------------------------------------------------------------- patch tables --
// The tables live in src/fixdll.cpp (Windows TU, function-local statics), so
// they are parsed out of the source text and compared with the research
// values hard-coded here. That is the point: a transcription slip in
// fixdll.cpp - the exact failure that already happened once, deck IAT
// 0x2528c8 for 0x252894 (research/CARDART-EXACT.md 2.1) - fails this test
// instead of failing on a player's PC. If the tables move or are renamed, this
// section fails loudly rather than passing vacuously; update the extractor,
// do not delete the check.
namespace {
std::string squash(const std::string& s) {          // drop all whitespace
    std::string o;
    for (char c : s) if ((unsigned char)c > ' ') o += c;
    return o;
}
// Numbers (decimal or 0x) in s[begin,end), in order. Quoted text is skipped
// so "magic.exe" and log strings cannot contribute digits.
std::vector<unsigned long long> numbersIn(const std::string& s, std::size_t begin,
                                          std::size_t end) {
    std::vector<unsigned long long> out;
    for (std::size_t i = begin; i < end && i < s.size();) {
        if (s[i] == '"') { ++i; while (i < end && s[i] != '"') i += (s[i] == '\\' ? 2 : 1); ++i; continue; }
        if (s[i] == '/' && i + 1 < end && s[i + 1] == '/') {   // line comment
            while (i < end && s[i] != '\n') ++i;
            continue;
        }
        bool digit = s[i] >= '0' && s[i] <= '9';
        bool identBefore = i > begin && (std::isalnum((unsigned char)s[i - 1]) || s[i - 1] == '_');
        if (digit && !identBefore) {
            char* e = nullptr;
            out.push_back(std::strtoull(s.c_str() + i, &e, 0));
            i = (std::size_t)(e - s.c_str());
            while (i < end && (s[i] == 'u' || s[i] == 'U' || s[i] == 'l' || s[i] == 'L')) ++i;
            continue;
        }
        ++i;
    }
    return out;
}
// The {...} initialiser following `marker`.
bool initialiserAfter(const std::string& s, const std::string& marker,
                      std::size_t& begin, std::size_t& end) {
    std::size_t m = s.find(marker);
    if (m == std::string::npos) return false;
    begin = s.find('{', m + marker.size());
    if (begin == std::string::npos) return false;
    int depth = 0;
    for (std::size_t i = begin; i < s.size(); ++i) {
        if (s[i] == '{') ++depth;
        else if (s[i] == '}' && --depth == 0) { end = i; return true; }
    }
    return false;
}
}  // namespace

static void testPatchTables(const std::string& fixdllPath) {
    section("patch byte tables vs research (src/fixdll.cpp)");
    std::string src = readTextFile(fixdllPath);
    ++g_checks;
    if (src.empty()) {
        failAt(__FILE__, __LINE__, "cannot read " + fixdllPath +
               " - pass --fixdll=PATH (patch tables NOT verified)");
        return;
    }
    std::printf("  (patch tables read from %s)\n", fixdllPath.c_str());

    // Research truth. RECIPE.md section 2 (init/reader), CARDART-EXACT.md 2.1
    // (L6, superseding RECIPE section 3's inferred campaign row), file sizes
    // from the baseline inventory.
    struct Spec {
        const char* module; unsigned long long fileSize, identity, reader,
        l6Call, l6Imm, l6Iat;
    };
    const Spec want[] = {
        {"magic.exe",     1700864, 0x3c36b, 0x3c6bc, 0x92f39, 0x92f2f, 0x541914},
        {"shandalar.exe", 1852416, 0x40a29, 0x40d7a, 0x636d4, 0x636ca, 0x55b93c},
        {"deckdll.dll",    355840, 0x14119, 0x1446a, 0x30b24, 0x30b1a, 0x252894},
    };
    std::size_t b = 0, e = 0;
    ++g_checks;
    if (!initialiserAfter(src, "kSpecs[]", b, e)) {
        failAt(__FILE__, __LINE__, "kSpecs[] table not found in fixdll.cpp");
        return;
    }
    std::string table = src.substr(b, e - b);
    for (const Spec& w : want) {
        std::size_t row = table.find(std::string("\"") + w.module + "\"");
        ++g_checks;
        if (row == std::string::npos) {
            failAt(__FILE__, __LINE__, std::string("no kSpecs row for ") + w.module);
            continue;
        }
        std::size_t rowEnd = table.find('}', row);
        std::vector<unsigned long long> n = numbersIn(table, row, rowEnd);
        CHECK_EQ(n.size(), 6);
        if (n.size() != 6) continue;
        // Column order is the InitSpec declaration: fileSize, identityRva,
        // readerRva, l6CallRva, l6ImmRva, l6IatRva. Assert that too, below.
        CHECK_EQ(n[0], w.fileSize);
        CHECK_EQ(n[1], w.identity);
        CHECK_EQ(n[2], w.reader);
        CHECK_EQ(n[3], w.l6Call);
        CHECK_EQ(n[4], w.l6Imm);
        CHECK_EQ(n[5], w.l6Iat);
        // Relationships the runtime strict check depends on.
        CHECK_EQ((long long)n[4] - (long long)n[3], -10);   // imm32 = call-10
        CHECK_EQ(n[4] - 1, n[3] - 11);                     // 0x68 at call-11
        CHECK(n[2] > n[1]);                                 // reader after identity
        CHECK(n[1] < n[0] && n[3] < n[0]);                  // code RVAs inside the file
        CHECK(n[5] != 0x2528c8);                            // the October typo
        std::printf("    %-14s size %7llu  identity 0x%05llx reader 0x%05llx  "
                    "L6 push 0x%05llx imm 0x%05llx call 0x%05llx slot 0x%06llx\n",
                    w.module, n[0], n[1], n[2], n[4] - 1, n[4], n[3], n[5]);
    }
    // Column order guard: if InitSpec's fields are ever reordered, the numbers
    // above would still parse but mean something else.
    std::string flat = squash(src);
    CHECK(flat.find("DWORDfileSize;") != std::string::npos);
    CHECK(flat.find("DWORDidentityRva,readerRva;") != std::string::npos);
    CHECK(flat.find("DWORDl6CallRva,l6ImmRva,l6IatRva;") != std::string::npos);

    // Replacement bytes, exact (RECIPE.md section 2, phase1_init_code.cpp).
    const unsigned char wantIdentity[3] = {0x31, 0xC0, 0xC3};   // xor eax,eax; ret
    const unsigned char wantReader[13] = {
        0x8B, 0x44, 0x24, 0x04,        // mov eax,[esp+4]
        0xC7, 0x00, 0x00, 0x28, 0x40, 0x00,  // mov dword ptr [eax],0x00402800
        0x31, 0xC0, 0xC3};             // xor eax,eax; ret
    struct Arr { const char* name; const unsigned char* want; std::size_t len; };
    const Arr arrs[] = {{"kIdentity[3]", wantIdentity, 3},
                        {"kReader[13]", wantReader, 13}};
    std::vector<unsigned long long> reader;
    for (const Arr& a : arrs) {
        ++g_checks;
        if (!initialiserAfter(src, a.name, b, e)) {
            failAt(__FILE__, __LINE__, std::string(a.name) + " not found in fixdll.cpp");
            continue;
        }
        std::vector<unsigned long long> got = numbersIn(src, b, e);
        CHECK_EQ(got.size(), a.len);
        for (std::size_t i = 0; i < got.size() && i < a.len; ++i) CHECK_EQ(got[i], a.want[i]);
        if (a.len == 13) reader = got;
    }
    if (reader.size() == 13) {
        // Decode the mask out of the actual instruction stream rather than
        // trusting the comment next to it.
        CHECK_EQ(reader[4], 0xC7); CHECK_EQ(reader[5], 0x00);
        unsigned long long mask = reader[6] | (reader[7] << 8) |
                                  (reader[8] << 16) | (reader[9] << 24);
        CHECK_EQ(mask, 0x402800ull);
        CHECK_EQ(mask, 4204544ull);                       // October ABI probe output
        CHECK_EQ(mask, (1ull << 11) | (1ull << 13) | (1ull << 22));
        CHECK_EQ(reader[0], 0x8B); CHECK_EQ(reader[3], 0x04);   // [esp+4], arg1
        CHECK_EQ(reader[12], 0xC3);                              // cdecl ret, no imm16
        // Not a blanket "true": the reader writes the Duels mask and returns
        // 0, and 13 bytes is what was proven - no more of the original
        // function is overwritten than October overwrote.
        CHECK_EQ(reader.size(), 13);
    }
    // Verify-before-write canaries must still be in the code, with the right
    // bytes: both init entries start 55 8B EC and only those three bytes are
    // recorded, so this check plus the file hash is the whole identity proof.
    CHECK(flat.find("p[0]==0x55&&p[1]==0x8B&&p[2]==0xEC") != std::string::npos);
    CHECK(flat.find("0x08000002u") != std::string::npos);        // SEC_COMMIT|PAGE_READONLY
    CHECK(flat.find("0x08000000u") != std::string::npos);
    CHECK(flat.find("finder!=(int)(s.l6ImmRva-s.l6CallRva)") != std::string::npos);

    // Card-art sites (CARDART-EXACT.md 1.1-1.3): C7 45 08 at 0x81ce, operand
    // at 0x81d1 originally base+0xAD498, scaler entry 0x807f, span to 0x87a6.
    for (const char* lit : {"0x81ce", "0x81d1", "0xAD498", "0x807f", "0x87a6",
                            "139264", "0x364b", "0x3ea2", "0x44b0", "387260"})
        CHECK(src.find(lit) != std::string::npos);
    CHECK_EQ(0x81d1 - 0x81ce, 3);                    // imm32 right after C7 45 08
    CHECK_EQ(0xAD498 + 248832, 0xEA098);             // first known state after scratch
    CHECK_EQ(0xAD498 + 249480, 0xEA320);             // transform output pointer global
    CHECK(flat.find("insn[0]==0xC7&&insn[1]==0x45&&insn[2]==0x08") != std::string::npos);
    const unsigned char wantEntry[8] = {0x55, 0x8B, 0xEC, 0xB8, 0x60, 0x50, 0x00, 0x00};
    ++g_checks;
    if (initialiserAfter(src, "kEntry[8]", b, e)) {
        std::vector<unsigned long long> got = numbersIn(src, b, e);
        CHECK_EQ(got.size(), 8);
        for (std::size_t i = 0; i < got.size() && i < 8; ++i) CHECK_EQ(got[i], wantEntry[i]);
        if (got.size() == 8)   // mov eax,0x5060 - the displaced stack-probe setup
            CHECK_EQ(got[4] | (got[5] << 8) | (got[6] << 16) | (got[7] << 24), 0x5060ull);
    } else {
        failAt(__FILE__, __LINE__, "kEntry[8] scaler canary not found in fixdll.cpp");
    }
    // The dummy export the prepended import binds to by ordinal.
    CHECK(src.find("mtgfix_bootstrap") != std::string::npos);
}

// ----------------------------------------------------------------- PE parser --
#ifdef MTG_TEST_PE
// Stub layouts must be the real ones. tests/win32_layout_probe.cpp asserts
// the identical numbers against llvm-mingw's windows.h.
static_assert(sizeof(IMAGE_DOS_HEADER) == 64, "DOS header");
static_assert(offsetof(IMAGE_DOS_HEADER, e_lfanew) == 0x3c, "e_lfanew");
static_assert(sizeof(IMAGE_FILE_HEADER) == 20, "file header");
static_assert(sizeof(IMAGE_OPTIONAL_HEADER32) == 224, "optional header 32");
static_assert(offsetof(IMAGE_OPTIONAL_HEADER32, AddressOfEntryPoint) == 16, "entry");
static_assert(offsetof(IMAGE_OPTIONAL_HEADER32, ImageBase) == 28, "image base");
static_assert(offsetof(IMAGE_OPTIONAL_HEADER32, SizeOfImage) == 56, "size of image");
static_assert(offsetof(IMAGE_OPTIONAL_HEADER32, NumberOfRvaAndSizes) == 92, "dirs");
static_assert(offsetof(IMAGE_OPTIONAL_HEADER32, DataDirectory) == 96, "data dirs");
static_assert(sizeof(IMAGE_SECTION_HEADER) == 40, "section header");
static_assert(offsetof(IMAGE_SECTION_HEADER, VirtualAddress) == 12, "sec VA");
static_assert(offsetof(IMAGE_SECTION_HEADER, SizeOfRawData) == 16, "sec raw size");
static_assert(offsetof(IMAGE_SECTION_HEADER, PointerToRawData) == 20, "sec raw ptr");
static_assert(sizeof(IMAGE_IMPORT_DESCRIPTOR) == 20, "import descriptor");
static_assert(offsetof(IMAGE_IMPORT_DESCRIPTOR, Name) == 12, "desc name");
static_assert(offsetof(IMAGE_IMPORT_DESCRIPTOR, FirstThunk) == 16, "desc FT");

namespace {
// A minimal but honest PE32: DOS stub, NT headers at 0x80, .text and
// .idata, two import descriptors plus terminator. Built field by field so
// each refusal test below can break exactly one thing.
struct PeFixture {
    std::vector<uint8_t> b = std::vector<uint8_t>(0x600, 0);
    static const uint32_t kLfanew = 0x80, kImportRva = 0x2000, kImportRaw = 0x400;
    template <typename T> void put(std::size_t off, const T& v) {
        std::memcpy(b.data() + off, &v, sizeof(T));
    }
    std::size_t optOff() const { return kLfanew + 4 + sizeof(IMAGE_FILE_HEADER); }
    std::size_t secOff() const { return optOff() + sizeof(IMAGE_OPTIONAL_HEADER32); }
    PeFixture() {
        IMAGE_DOS_HEADER dos{}; dos.e_magic = IMAGE_DOS_SIGNATURE;
        dos.e_lfanew = (LONG)kLfanew; put(0, dos);
        put<uint32_t>(kLfanew, IMAGE_NT_SIGNATURE);
        IMAGE_FILE_HEADER fh{};
        fh.Machine = IMAGE_FILE_MACHINE_I386; fh.NumberOfSections = 2;
        fh.SizeOfOptionalHeader = (WORD)sizeof(IMAGE_OPTIONAL_HEADER32);
        fh.Characteristics = 0x010f;
        put(kLfanew + 4, fh);
        IMAGE_OPTIONAL_HEADER32 oh{};
        oh.Magic = IMAGE_NT_OPTIONAL_HDR32_MAGIC;
        oh.AddressOfEntryPoint = 0x1000; oh.ImageBase = 0x400000;
        oh.SectionAlignment = 0x1000; oh.FileAlignment = 0x200;
        oh.SizeOfImage = 0x3000; oh.SizeOfHeaders = 0x200;
        oh.NumberOfRvaAndSizes = 16;
        oh.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT] = {kImportRva, 60};
        put(optOff(), oh);
        IMAGE_SECTION_HEADER text{}, idata{};
        std::memcpy(text.Name, ".text", 5);
        text.VirtualSize = 0x180; text.VirtualAddress = 0x1000;
        text.SizeOfRawData = 0x200; text.PointerToRawData = 0x200;
        std::memcpy(idata.Name, ".idata", 6);
        idata.VirtualSize = 0x120; idata.VirtualAddress = kImportRva;
        idata.SizeOfRawData = 0x200; idata.PointerToRawData = kImportRaw;
        put(secOff(), text);
        put(secOff() + sizeof(IMAGE_SECTION_HEADER), idata);
        // Two unbound descriptors, then the zero terminator (already zero).
        IMAGE_IMPORT_DESCRIPTOR d0{0x2040, 0, 0, 0x2060, 0x2050};
        IMAGE_IMPORT_DESCRIPTOR d1{0x2080, 0, 0, 0x20a0, 0x2090};
        put(kImportRaw, d0);
        put(kImportRaw + sizeof(IMAGE_IMPORT_DESCRIPTOR), d1);
        std::memcpy(b.data() + kImportRaw + 0x60, "KERNEL32.dll", 13);
        std::memcpy(b.data() + kImportRaw + 0xa0, "USER32.dll", 11);
    }
    std::string write(const std::string& path) const {
        std::FILE* f = std::fopen(path.c_str(), "wb");
        if (f) { std::fwrite(b.data(), 1, b.size(), f); std::fclose(f); }
        return path;
    }
};
bool parse(const PeFixture& fx, const std::string& path, mtg::detail::PeImage& pe,
           std::string& err) {
    fx.write(path);
    pe = mtg::detail::PeImage();
    return mtg::detail::parsePe32(path, pe, &err);
}
}  // namespace

static void testPe(const std::string& tmpdir, const std::vector<std::string>& realPes) {
    section("PE32 parser + import payload (real inject.hpp)");
    const std::string path = tmpdir + "/mtg-test-fixture.exe";
    mtg::detail::PeImage pe; std::string err;

    CHECK(parse(PeFixture(), path, pe, err));
    CHECK_EQ(pe.eLfanew, 0x80);
    CHECK_EQ(pe.machine, IMAGE_FILE_MACHINE_I386);
    CHECK_EQ(pe.sizeOfImage, 0x3000);
    CHECK_EQ(pe.entryRva, 0x1000);
    CHECK_EQ(pe.preferredBase, 0x400000);
    CHECK_EQ(pe.importDir.VirtualAddress, 0x2000);
    CHECK_EQ(pe.importDir.Size, 60);
    CHECK_EQ(pe.sections.size(), 2);
    CHECK_EQ(pe.descriptors.size(), 2);          // terminator excluded
    if (pe.descriptors.size() == 2) {
        CHECK_EQ(pe.descriptors[0].Name, 0x2060);
        CHECK_EQ(pe.descriptors[0].FirstThunk, 0x2050);
        CHECK_EQ(pe.descriptors[0].OriginalFirstThunk, 0x2040);
        CHECK_EQ(pe.descriptors[1].Name, 0x20a0);
        CHECK_EQ(pe.descriptors[1].TimeDateStamp, 0);
    }
    std::size_t off = 0;
    CHECK(mtg::detail::rvaToOffset(pe, 0x2000, off)); CHECK_EQ(off, 0x400);
    CHECK(mtg::detail::rvaToOffset(pe, 0x10ff, off)); CHECK_EQ(off, 0x2ff);
    CHECK(mtg::detail::rvaToOffset(pe, 0x80, off));   CHECK_EQ(off, 0x80);  // headers
    CHECK(!mtg::detail::rvaToOffset(pe, 0x1800, off));                      // gap
    CHECK(!mtg::detail::rvaToOffset(pe, 0x541914, off));                    // BSS slot

    // ---- the payload the loader will actually walk -----------------------
    const DWORD base = 0x400000, payload = 0x410000;   // 64 KiB boundary past image
    const std::string dll = "C:\\Magic\\Restoration\\mtgfix.dll";
    DWORD descriptorBytes = 0;
    std::vector<uint8_t> buf =
        mtg::detail::buildImportPayload(pe, base, payload, dll, descriptorBytes);
    const DWORD rva = payload - base;                    // 0x10000, past SizeOfImage
    CHECK(rva > pe.sizeOfImage);                         // the whole trick, on purpose
    CHECK_EQ(descriptorBytes, 4 * 20);                   // ours + 2 originals + terminator
    CHECK_EQ(buf.size(), 80 + 8 + 8 + dll.size() + 1);
    CHECK(buf.size() <= 65536);
    IMAGE_IMPORT_DESCRIPTOR d[4];
    std::memcpy(d, buf.data(), sizeof(d));
    CHECK_EQ(d[0].OriginalFirstThunk, rva + 80);         // lookup table
    CHECK_EQ(d[0].FirstThunk, rva + 88);                 // IAT
    CHECK_EQ(d[0].Name, rva + 96);                       // absolute DLL path
    CHECK_EQ(d[0].TimeDateStamp, 0);                     // unbound: loader must resolve
    CHECK_EQ(d[0].ForwarderChain, 0);
    // Originals verbatim and in order - descriptor order is initialiser
    // order, and ours being first is the entire bootstrap.
    CHECK(std::memcmp(&d[1], &pe.descriptors[0], 20) == 0);
    CHECK(std::memcmp(&d[2], &pe.descriptors[1], 20) == 0);
    const IMAGE_IMPORT_DESCRIPTOR zero{};
    CHECK(std::memcmp(&d[3], &zero, 20) == 0);
    uint32_t lookup[2], iat[2];
    std::memcpy(lookup, buf.data() + 80, 8);
    std::memcpy(iat, buf.data() + 88, 8);
    CHECK_EQ(lookup[0], 0x80000001u);                    // IMAGE_ORDINAL_FLAG32 | 1
    CHECK_EQ(lookup[1], 0);
    CHECK_EQ(iat[0], 0x80000001u);
    CHECK_EQ(iat[1], 0);
    CHECK_STR(std::string((const char*)buf.data() + 96), dll);
    CHECK_EQ(buf.back(), 0);
    // A rebased image (forced ASLR) shifts every RVA with it, nothing else.
    DWORD db2 = 0;
    std::vector<uint8_t> buf2 =
        mtg::detail::buildImportPayload(pe, 0x1000000, 0x1010000, dll, db2);
    CHECK(buf2 == buf);                                  // same RVA distance
    // No imports at all: we become the only descriptor, still terminated.
    {
        PeFixture fx;
        IMAGE_DATA_DIRECTORY none{0, 0};
        fx.put(fx.optOff() + offsetof(IMAGE_OPTIONAL_HEADER32, DataDirectory) +
               IMAGE_DIRECTORY_ENTRY_IMPORT * sizeof(IMAGE_DATA_DIRECTORY), none);
        mtg::detail::PeImage bare;
        CHECK(parse(fx, path, bare, err));
        CHECK_EQ(bare.descriptors.size(), 0);
        DWORD db = 0;
        std::vector<uint8_t> p2 =
            mtg::detail::buildImportPayload(bare, base, payload, dll, db);
        CHECK_EQ(db, 40);
        IMAGE_IMPORT_DESCRIPTOR first, term;
        std::memcpy(&first, p2.data(), 20); std::memcpy(&term, p2.data() + 20, 20);
        CHECK_EQ(first.Name, rva + 56);
        CHECK(std::memcmp(&term, &zero, 20) == 0);
    }
    // Many descriptors: offsets stay 4-aligned and inside the 64 KiB block.
    {
        mtg::detail::PeImage many = pe;
        many.descriptors.assign(64, pe.descriptors[0]);
        DWORD db = 0;
        std::vector<uint8_t> p3 =
            mtg::detail::buildImportPayload(many, base, payload, dll, db);
        CHECK_EQ(db, 66 * 20);
        CHECK(db % 4 == 0);
        CHECK(p3.size() <= 65536);
        IMAGE_IMPORT_DESCRIPTOR first;
        std::memcpy(&first, p3.data(), 20);
        CHECK_EQ(first.OriginalFirstThunk, rva + db);
        CHECK_EQ(first.Name, rva + db + 16);
    }

    // ---- refusals: every one must fail with a sentence, not a crash -------
    struct Break { const char* what; void (*apply)(PeFixture&); const char* errHas; };
    const Break breaks[] = {
        {"no MZ", [](PeFixture& f) { f.b[0] = 'X'; }, "MZ"},
        {"no PE signature", [](PeFixture& f) { f.b[PeFixture::kLfanew] = 'X'; }, "PE"},
        {"e_lfanew zero", [](PeFixture& f) { f.put<uint32_t>(0x3c, 0); }, "PE header"},
        {"x86-64 machine", [](PeFixture& f) {
             f.put<uint16_t>(PeFixture::kLfanew + 4, 0x8664); }, "32-bit"},
        {"ARM machine", [](PeFixture& f) {
             f.put<uint16_t>(PeFixture::kLfanew + 4, 0x01c0); }, "32-bit"},
        {"PE32+ magic", [](PeFixture& f) { f.put<uint16_t>(f.optOff(), 0x20b); }, "PE32"},
        {"short optional header", [](PeFixture& f) {
             f.put<uint16_t>(PeFixture::kLfanew + 4 + 16, 96); }, "optional"},
        {"too few data directories", [](PeFixture& f) {
             f.put<uint32_t>(f.optOff() + 92, 8); }, "directories"},
        {"bound import directory", [](PeFixture& f) {
             f.put(f.optOff() + 96 + 11 * 8, IMAGE_DATA_DIRECTORY{0x2100, 32}); },
         "bound imports"},
        {"bound descriptor TimeDateStamp", [](PeFixture& f) {
             f.put<uint32_t>(PeFixture::kImportRaw + 4, 0x35f00000u); }, "bound"},
        {"descriptor with no name", [](PeFixture& f) {
             f.put<uint32_t>(PeFixture::kImportRaw + 12, 0); }, "malformed"},
        {"import table outside sections", [](PeFixture& f) {
             f.put(f.optOff() + 96 + 8, IMAGE_DATA_DIRECTORY{0x9000, 60}); }, "section"},
        {"truncated section table", [](PeFixture& f) {
             f.put<uint16_t>(PeFixture::kLfanew + 4 + 2, 90); }, "truncated"},
    };
    for (const Break& br : breaks) {
        PeFixture fx; br.apply(fx);
        mtg::detail::PeImage bad; std::string e;
        ++g_checks;
        if (parse(fx, path, bad, e))
            failAt(__FILE__, __LINE__, std::string("parsePe32 accepted: ") + br.what);
        ++g_checks;
        if (e.find(br.errHas) == std::string::npos)
            failAt(__FILE__, __LINE__, std::string(br.what) + " error was \"" + e +
                   "\", expected it to mention \"" + br.errHas + "\"");
    }
    {   // Truncation at every interesting length, and a missing file.
        for (std::size_t n : {0u, 1u, 63u, 64u, 0x80u, 0x90u, 0x120u, 0x1ffu, 0x400u, 0x410u}) {
            PeFixture fx; fx.b.resize(n);
            mtg::detail::PeImage bad; std::string e;
            CHECK(!parse(fx, path, bad, e));
            CHECK(!e.empty());
        }
        mtg::detail::PeImage bad; std::string e;
        CHECK(!mtg::detail::parsePe32(tmpdir + "/does-not-exist.exe", bad, &e));
        CHECK(!e.empty());
        // 16 directories is the originals' shape; 12..15 must still work.
        for (uint32_t dirs : {12u, 13u, 16u}) {
            PeFixture fx; fx.put<uint32_t>(fx.optOff() + 92, dirs);
            mtg::detail::PeImage ok; std::string e2;
            CHECK(parse(fx, path, ok, e2));
            CHECK_EQ(ok.descriptors.size(), 2);
        }
    }

    // ---- DLL path, quoting, environment -----------------------------------
    std::string out, e;
    CHECK(mtg::detail::usableDllPath(dll, out, &e)); CHECK_STR(out, dll);
    CHECK(mtg::detail::usableDllPath("\\\\server\\share\\mtgfix.dll", out, &e));
    CHECK(!mtg::detail::usableDllPath("mtgfix.dll", out, &e));       // search order!
    CHECK(!mtg::detail::usableDllPath("Restoration\\mtgfix.dll", out, &e));
    CHECK(!mtg::detail::usableDllPath("C:mtgfix.dll", out, &e));     // drive-relative
    CHECK(!mtg::detail::usableDllPath("C:\\Ma\"gic\\mtgfix.dll", out, &e));
    // Non-ASCII folder, no usable 8.3 name (stub returns none): must refuse
    // with advice, because the loader would mangle it through the code page.
    CHECK(!mtg::detail::usableDllPath("C:\\M\xc3\xa4gic\\mtgfix.dll", out, &e));
    CHECK(e.find("C:\\Magic") != std::string::npos);

    CHECK_STR(mtg::quoteArg("C:\\Magic\\Program\\magic.exe"), "C:\\Magic\\Program\\magic.exe");
    CHECK_STR(mtg::quoteArg("/1"), "/1");
    CHECK_STR(mtg::quoteArg(""), "\"\"");
    CHECK_STR(mtg::quoteArg("C:\\Program Files\\magic.exe"),
              "\"C:\\Program Files\\magic.exe\"");
    CHECK_STR(mtg::quoteArg("C:\\My Games\\"), "\"C:\\My Games\\\\\"");
    CHECK_STR(mtg::quoteArg("a\"b"), "\"a\\\"b\"");
    CHECK_STR(mtg::quoteArg("a\tb"), "\"a\tb\"");

    // Host stub has no inherited environment, so this checks the block we
    // build: NAME=value lines, single NULs between, double NUL at the end.
    std::vector<char> env = mtg::buildEnvironmentBlock(
        {{"MTGFIX_MODE", "windowed"}, {"MTGFIX_VERBOSE", "1"}, {"", "ignored"}},
        {"__COMPAT_LAYER"});
    std::string flat(env.data(), env.size());
    CHECK(flat == std::string("MTGFIX_MODE=windowed\0MTGFIX_VERBOSE=1\0\0", 39));
    CHECK(mtg::buildEnvironmentBlock({}, {}).size() >= 2);

    // ---- real 32-bit Windows binaries, parsed by the product parser -------
    for (const std::string& p : realPes) {
        mtg::detail::PeImage real; std::string re;
        ++g_checks;
        if (!mtg::detail::parsePe32(p, real, &re)) {
            failAt(__FILE__, __LINE__, "parsePe32 refused real binary " + p + ": " + re);
            continue;
        }
        CHECK_EQ(real.machine, IMAGE_FILE_MACHINE_I386);
        CHECK(real.sizeOfImage > 0 && real.entryRva > 0);
        CHECK(!real.sections.empty());
        CHECK(!real.descriptors.empty());
        for (const IMAGE_IMPORT_DESCRIPTOR& dsc : real.descriptors) {
            CHECK_EQ(dsc.TimeDateStamp, 0);       // unbound, as the parser requires
            CHECK(dsc.Name != 0 && dsc.FirstThunk != 0);
        }
        // And a payload can be built for it at the address the launcher
        // would pick: first 64 KiB boundary at/after base+SizeOfImage.
        DWORD bse = real.preferredBase ? real.preferredBase : 0x400000;
        DWORD first = (bse + real.sizeOfImage + 65535) & ~65535u;
        CHECK(first >= bse + real.sizeOfImage && first % 65536 == 0 && first < 0x70000000u);
        DWORD db = 0;
        std::vector<uint8_t> pl =
            mtg::detail::buildImportPayload(real, bse, first, dll, db);
        CHECK_EQ(db, (real.descriptors.size() + 2) * 20);
        CHECK(pl.size() <= 65536);
        IMAGE_IMPORT_DESCRIPTOR ours;
        std::memcpy(&ours, pl.data(), 20);
        CHECK_EQ(ours.Name, (first - bse) + db + 16);
        std::printf("    %-34s PE32 i386  base 0x%08lx SizeOfImage 0x%06lx  "
                    "%u sections, %u imports, payload would go at 0x%08lx (RVA 0x%lx, %u bytes)\n",
                    mtg::baseName(p).c_str(), (unsigned long)bse,
                    (unsigned long)real.sizeOfImage, (unsigned)real.sections.size(),
                    (unsigned)real.descriptors.size(), (unsigned long)first,
                    (unsigned long)(first - bse), (unsigned)pl.size());
    }
    if (realPes.empty())
        std::printf("    (no --pe= binaries given; run-tests.sh passes the dummy "
                    "target and both product binaries)\n");
}
#endif  // MTG_TEST_PE

// --------------------------------------------------------------------- main --

// ------------------------------------------------------- disc installing --
#include "disc_catalog.hpp"
#include "disc_inflate.hpp"

static void testDiscCatalog() {
    section("Disc catalog (Duels v3.0, generated from the verified tables)");
    CHECK_EQ(sizeof(mtg::kDiscFiles) / sizeof(mtg::kDiscFiles[0]), 1365);
    CHECK_EQ(mtg::kDiscFileCount, 1365);
    uint64_t total = 0;
    int packedCount = 0, looseCount = 0;
    std::vector<std::pair<uint32_t, uint32_t> > spans;
    std::vector<std::string> paths;
    size_t largest = 0;
    for (size_t i = 0; i < mtg::kDiscFileCount; ++i) {
        const mtg::DiscFile& e = mtg::kDiscFiles[i];
        total += e.bytes;
        if (e.bytes > mtg::kDiscFiles[largest].bytes) largest = i;
        std::string sha = e.sha256;
        CHECK_EQ(sha.size(), 64);
        bool hex = true;
        for (size_t j = 0; j < sha.size(); ++j)
            if (!((sha[j] >= '0' && sha[j] <= '9') || (sha[j] >= 'a' && sha[j] <= 'f'))) hex = false;
        CHECK(hex);
        std::string p = e.path;
        CHECK(!p.empty());
        bool ascii = true, backslash = false;
        for (size_t j = 0; j < p.size(); ++j) {
            if ((unsigned char)p[j] >= 128) ascii = false;
            if (p[j] == '\\') backslash = true;
        }
        CHECK(ascii);
        CHECK(!backslash);
        paths.push_back(p);
        if (e.cabPacked > 0) {
            ++packedCount;
            CHECK(e.cabOffset > 0);
            CHECK(e.cabOffset + e.cabPacked <= mtg::kDiscCabinetSize);
            CHECK(e.cabPacked <= 29975792);
            CHECK(e.bytes > 0 && e.bytes <= 31525661);
            spans.push_back(std::make_pair(e.cabOffset, e.cabOffset + e.cabPacked));
        } else {
            ++looseCount;
            CHECK_EQ(e.cabOffset, 0);
            std::string low = mtg::toLower(p);
            CHECK(low.rfind("sound/", 0) == 0 || low.rfind("statwin/", 0) == 0 ||
                  low.rfind("tutorial/", 0) == 0 ||
                  low == "exp1art/winsealedtournament.avi");
        }
    }
    CHECK_EQ(total, mtg::kDiscTotalBytes);
    CHECK_EQ(total, 601729673);
    CHECK_EQ(packedCount, 1232);
    CHECK_EQ(looseCount, 133);
    std::sort(spans.begin(), spans.end());
    for (size_t i = 1; i < spans.size(); ++i) CHECK(spans[i - 1].second <= spans[i].first);
    std::sort(paths.begin(), paths.end());
    for (size_t i = 1; i < paths.size(); ++i) CHECK(paths[i - 1] != paths[i]);
    CHECK_EQ(std::string(mtg::kDiscCabinetSha256).size(), 64);
    CHECK(mtg::kDiscFiles[largest].bytes > 1000000);  // the movie dwarfs the rest
}

static void testDiscInflate() {
    section("Disc inflate (sync-flushed RFC 1951, zlib-generated vectors)");
    static const uint8_t kV1[] = {242,72,205,201,201,215,81,8,206,72,204,75,73,204,73,44,82,84,8,201,72,85,72,203,44,75,85,40,207,172,74,44,74,41,86,72,44,79,204,44,209,3,0,0,0,255,255};
    static const uint8_t kV2[] = {242,77,76,207,76,182,82,8,201,72,85,112,79,44,201,72,45,202,204,75,87,208,85,112,41,77,205,41,86,200,79,83,0,10,41,4,228,36,230,165,22,151,39,230,100,167,22,21,235,41,248,142,106,25,213,50,170,101,84,203,168,150,81,45,163,90,134,166,22,6,70,38,102,22,86,54,118,14,78,46,110,30,94,62,126,1,65,33,97,17,81,49,113,9,73,41,105,25,89,57,121,5,69,37,101,21,85,53,117,13,77,45,109,29,93,61,125,3,67,35,99,19,83,51,115,11,75,43,107,27,91,59,123,7,71,39,103,23,87,55,119,15,79,47,111,31,95,63,255,128,192,160,224,144,208,176,240,136,200,168,232,152,216,184,248,132,196,164,228,148,212,180,244,140,204,172,236,156,220,188,252,130,194,162,226,146,210,178,242,138,202,170,234,154,218,186,250,134,198,166,230,150,214,182,246,142,206,174,238,158,222,190,254,9,19,39,77,158,50,117,218,244,25,51,103,205,158,51,119,222,252,5,11,23,45,94,178,116,217,242,21,43,87,173,94,179,118,221,250,13,27,55,109,222,178,117,219,246,29,59,119,237,222,179,119,223,254,3,7,15,29,62,114,244,216,241,19,39,79,157,62,115,246,220,249,11,23,47,93,190,114,245,218,245,27,55,111,221,190,115,247,222,253,7,15,31,61,126,242,244,217,243,23,47,95,189,126,243,246,221,251,15,31,63,125,254,242,245,219,247,31,63,127,253,254,243,247,223,255,81,255,143,108,255,3,0,0,0,255,255};
    static const uint8_t kV3[] = {92,91,9,146,163,58,18,189,10,87,147,13,46,20,93,160,14,192,159,224,246,163,183,100,66,79,196,76,117,149,13,82,238,249,114,249,199,92,214,161,108,211,80,134,177,142,195,57,13,107,59,134,215,53,204,117,231,39,109,29,206,185,241,215,223,214,254,12,103,217,135,245,187,188,166,109,104,223,99,56,90,127,19,159,205,165,191,221,182,254,84,253,51,245,79,174,254,249,210,250,193,109,235,47,174,63,253,163,163,191,179,182,83,231,148,23,94,239,23,29,243,180,196,137,253,250,254,231,176,148,177,19,116,240,97,60,53,149,247,140,239,42,111,225,183,252,8,180,245,171,251,43,117,27,62,253,162,189,191,124,206,21,79,131,128,223,223,161,174,195,88,120,201,62,245,183,247,33,159,239,143,30,103,27,174,246,221,134,229,26,254,78,237,239,239,52,140,109,248,105,195,103,107,203,240,169,235,216,159,237,116,244,67,94,211,180,138,191,165,31,199,151,112,23,62,192,197,58,82,228,239,248,217,165,218,143,234,239,206,157,7,144,213,214,105,120,131,162,115,218,38,113,86,127,251,29,219,222,207,63,72,47,223,122,137,76,16,13,77,244,19,246,150,199,111,62,186,30,187,132,219,229,135,99,190,251,68,186,254,150,237,0,113,34,236,224,139,253,169,239,223,124,247,144,162,182,122,76,82,139,158,224,135,84,208,82,160,190,250,27,180,5,67,147,228,9,179,0,93,63,211,33,10,40,211,254,5,62,216,167,137,250,194,191,253,206,46,0,27,210,92,23,31,220,159,126,183,165,171,114,167,213,85,136,190,19,5,38,240,230,218,44,241,143,121,238,31,128,255,186,64,177,253,11,168,172,125,248,252,216,78,153,46,254,152,227,96,50,10,89,136,124,218,9,30,146,158,203,202,235,146,41,29,162,147,58,19,180,93,218,215,1,178,249,103,55,178,78,227,187,75,157,162,79,243,238,90,175,212,110,88,43,205,154,26,32,185,56,189,83,15,213,156,237,251,59,14,165,155,19,40,233,98,217,75,119,167,215,87,186,194,191,82,200,204,255,65,245,122,131,162,224,241,96,15,76,157,245,152,245,131,6,185,131,99,136,164,91,13,232,151,156,64,220,87,138,38,77,148,11,78,133,217,132,59,146,132,174,36,217,36,85,15,102,58,213,221,188,86,153,206,2,111,113,60,32,45,146,102,231,195,254,138,171,105,106,254,91,238,12,123,166,243,44,215,195,24,169,189,238,18,176,94,26,4,249,14,167,32,191,73,49,57,164,86,126,232,143,228,19,132,240,151,6,155,181,143,54,57,62,165,65,237,210,215,250,201,122,168,219,14,25,223,25,196,196,166,12,3,111,129,56,216,105,127,34,226,9,46,209,201,248,49,43,90,44,52,98,201,244,63,152,24,206,197,147,245,144,192,32,7,28,136,123,120,7,185,232,118,154,246,14,102,95,65,186,185,133,200,11,149,64,51,152,108,242,148,224,71,250,164,157,158,184,66,222,113,146,88,185,62,88,86,100,229,113,85,36,43,52,245,99,113,38,28,49,35,55,62,128,151,202,227,241,87,39,23,79,128,16,154,53,205,167,200,42,161,33,216,35,24,166,238,194,53,33,72,112,211,201,238,204,201,112,169,154,137,246,222,99,165,67,105,127,219,65,158,166,218,191,214,195,97,93,155,108,54,3,227,35,28,225,124,154,69,229,143,110,12,124,66,154,147,43,218,129,251,195,138,39,7,196,173,143,125,191,110,163,90,14,106,146,230,5,62,75,156,170,92,97,246,20,171,41,236,98,189,82,110,52,101,92,250,166,156,165,96,138,170,223,72,186,160,254,119,113,146,232,70,4,107,193,231,12,78,171,132,222,31,169,10,78,188,129,78,186,58,6,219,248,20,201,24,101,50,24,73,183,12,125,52,174,93,223,55,249,78,165,36,224,83,25,28,242,245,254,6,84,127,219,39,216,192,123,202,202,31,197,223,131,65,161,138,211,174,23,166,171,73,65,133,65,159,78,197,147,251,101,12,26,35,149,28,57,13,36,67,118,111,233,146,159,51,8,234,26,218,187,21,2,57,84,233,246,80,128,213,215,69,127,128,90,176,198,207,120,28,62,193,217,20,91,224,129,53,220,196,97,225,197,80,28,158,2,125,146,74,6,157,23,80,8,181,66,223,128,201,174,202,210,12,172,23,126,215,59,50,45,24,61,146,101,55,113,230,181,46,73,129,35,250,162,221,133,127,52,5,11,139,135,71,24,103,48,253,224,195,114,241,60,138,249,147,168,226,52,160,80,128,196,131,244,119,248,4,174,204,196,6,222,241,127,201,117,131,212,253,116,177,176,75,122,154,157,6,124,2,58,224,245,119,164,42,10,67,135,80,176,200,71,157,69,136,146,161,130,33,28,234,37,117,114,216,183,99,15,48,71,23,133,130,70,221,195,1,232,87,184,160,159,99,59,225,159,138,83,171,249,167,195,67,196,244,23,92,43,32,179,234,135,100,60,82,68,212,35,152,125,153,139,217,94,194,52,49,77,78,189,230,182,172,255,134,85,156,164,132,26,150,0,173,215,245,78,24,162,123,97,6,180,165,136,209,158,160,66,47,116,68,72,165,235,138,80,133,66,58,116,156,120,128,167,144,87,156,185,208,129,101,234,137,100,9,142,78,105,179,115,91,141,210,8,228,246,0,161,48,163,102,25,35,138,248,145,103,52,163,132,68,53,181,41,32,242,61,66,220,11,188,129,136,203,79,47,180,202,119,164,73,138,235,124,96,66,82,164,88,210,121,118,230,85,174,63,156,68,240,135,190,216,40,99,145,195,184,48,139,234,42,167,234,2,82,204,160,9,67,135,180,73,73,212,30,237,208,217,249,212,199,200,40,176,12,253,69,17,95,206,24,39,1,5,81,206,79,75,108,174,52,184,219,178,20,226,63,126,29,126,2,230,31,53,201,5,249,139,63,252,114,59,161,144,23,222,101,144,21,216,232,6,67,120,122,18,110,239,118,128,72,91,112,124,101,158,168,74,104,240,114,47,200,66,177,130,148,72,151,76,146,142,249,98,224,187,79,150,12,84,142,191,120,189,161,165,107,5,114,37,150,24,21,192,48,63,234,242,0,127,228,141,208,5,225,229,21,102,72,105,83,171,54,75,203,167,80,245,109,227,251,102,70,225,150,236,201,19,34,45,25,112,118,18,9,101,78,81,0,173,32,3,188,194,117,47,19,210,13,4,111,241,86,148,36,69,149,33,195,161,254,234,186,131,92,205,92,141,124,174,236,107,65,178,108,81,93,195,232,121,242,66,40,88,89,228,6,20,117,53,215,140,137,129,33,4,80,1,181,225,15,15,128,223,194,52,164,239,102,44,56,54,121,130,180,64,115,173,17,69,171,106,44,57,6,229,120,202,253,4,68,119,241,106,12,169,211,80,146,69,157,186,73,171,204,78,160,218,94,200,76,8,65,195,168,20,39,121,224,35,162,10,67,59,198,236,70,88,55,254,133,201,227,225,168,121,87,171,103,202,188,77,146,5,79,21,0,105,200,79,100,201,39,105,107,248,26,82,167,242,37,176,7,100,84,224,88,71,178,192,108,208,141,172,123,6,222,96,240,100,84,13,244,70,104,16,5,135,43,50,168,8,114,15,136,83,4,0,86,85,18,187,203,49,37,100,130,71,4,144,200,81,228,193,64,80,30,173,50,103,156,72,1,5,99,24,174,92,56,171,69,192,151,173,9,121,84,101,220,83,12,99,73,144,72,152,23,210,14,144,191,96,105,159,136,91,187,49,32,173,173,127,155,221,0,202,59,177,148,170,202,176,171,246,145,165,71,241,229,72,181,74,95,17,8,236,206,27,157,134,22,11,84,33,152,126,224,128,69,117,59,131,106,125,100,212,57,147,197,173,67,91,54,27,2,225,215,175,103,92,207,178,97,113,226,40,235,179,69,35,233,243,10,191,141,104,236,236,82,213,191,224,69,76,221,23,165,13,11,140,76,220,169,135,25,81,130,132,177,198,111,129,238,120,177,76,70,50,17,174,112,101,40,157,64,226,252,237,182,140,170,170,95,22,209,175,91,210,187,4,163,69,124,137,28,244,138,138,190,70,47,99,98,58,119,233,68,38,87,97,21,241,122,38,212,40,12,210,160,144,146,233,20,68,67,132,113,132,199,211,29,249,244,28,101,140,156,30,85,242,238,112,200,52,39,127,23,107,44,78,77,117,102,49,86,154,56,253,199,199,140,153,213,171,61,241,17,117,4,134,28,6,224,102,129,242,214,192,254,197,47,217,219,34,193,130,170,0,221,160,43,66,0,131,44,123,45,204,232,144,101,103,87,126,2,199,109,225,153,66,36,155,27,43,56,174,184,117,210,159,7,242,130,138,93,101,42,151,251,130,93,254,69,38,198,52,73,163,162,63,180,33,114,37,79,222,105,87,210,89,96,205,91,55,244,53,37,105,164,221,69,73,7,246,70,155,137,92,227,182,15,255,81,160,235,143,3,221,111,12,181,253,143,48,14,82,192,24,167,74,184,186,145,39,88,35,252,192,160,158,80,137,149,100,148,59,29,40,144,185,110,2,120,149,65,169,238,174,124,37,29,29,66,127,87,137,102,115,20,87,137,190,109,22,80,169,155,135,170,210,213,79,64,57,10,54,168,211,162,10,141,242,82,33,22,30,109,240,96,146,78,10,6,102,245,145,5,10,125,74,43,129,216,18,22,186,127,137,147,250,243,162,65,128,193,214,110,101,144,137,52,226,104,103,250,23,119,178,118,102,30,242,70,49,133,18,116,92,245,141,153,183,2,125,28,187,75,120,245,151,132,221,93,92,37,143,27,45,134,42,147,255,80,80,81,144,102,137,227,48,228,200,169,34,26,50,160,199,51,111,116,191,201,88,70,7,162,4,146,159,215,148,49,128,229,1,4,139,232,65,59,65,214,82,51,79,21,153,80,138,170,124,241,202,160,162,86,227,127,147,186,53,232,108,70,134,23,59,166,22,143,145,88,200,153,229,52,171,8,144,187,27,147,168,155,233,170,53,74,186,46,227,221,217,5,98,82,163,252,110,51,201,90,172,170,236,72,54,231,248,199,137,76,116,84,59,72,111,171,3,56,40,68,55,109,102,108,202,92,199,95,16,190,100,35,84,24,245,125,243,76,67,99,253,190,39,42,188,131,140,192,40,67,98,81,7,238,229,16,70,195,141,126,76,116,143,212,143,132,45,193,157,20,237,171,90,203,139,85,152,193,222,61,7,213,141,77,13,45,245,244,20,72,2,184,64,153,32,74,206,169,230,194,102,251,134,20,71,67,150,219,99,95,211,157,166,121,4,94,207,118,49,19,134,212,246,118,151,129,99,16,80,205,0,15,41,49,71,143,77,25,161,74,127,108,146,231,156,97,159,220,84,114,102,234,255,226,1,155,4,237,191,8,215,122,206,98,27,33,156,183,220,120,11,163,125,212,55,209,153,47,174,244,12,225,89,131,211,211,156,36,54,215,109,20,221,155,93,162,63,138,242,236,153,186,148,226,35,159,7,181,239,232,231,255,223,176,198,134,199,210,11,208,57,145,9,187,170,45,208,167,200,180,215,48,204,16,205,245,179,92,17,57,244,11,186,242,69,170,63,46,19,119,176,34,54,143,109,142,106,79,236,143,228,37,124,210,143,76,113,176,35,3,67,174,236,221,16,156,211,74,100,199,235,244,232,168,51,149,172,25,248,114,124,85,108,206,142,1,10,236,225,192,105,78,246,53,79,49,92,26,242,107,184,176,113,185,143,102,102,101,40,118,137,88,141,60,217,240,146,189,178,241,234,224,77,26,239,194,158,212,140,74,71,129,234,86,125,69,99,126,93,150,184,71,93,36,134,185,249,253,40,125,32,161,162,198,46,72,250,171,30,121,37,122,136,128,171,246,171,250,243,83,162,30,114,174,252,103,184,124,135,228,53,123,133,124,251,187,79,247,216,134,60,9,10,146,134,28,156,100,160,102,237,15,252,161,242,203,227,167,139,231,209,209,52,237,91,61,35,164,122,100,86,116,83,167,199,191,150,33,120,119,172,223,220,44,81,67,69,37,191,71,113,149,76,91,186,69,153,99,158,254,77,32,209,91,152,163,14,160,7,66,118,81,116,16,155,55,245,73,84,82,71,47,83,29,139,232,197,180,168,206,88,19,16,238,40,158,169,123,138,40,76,177,128,209,26,128,155,85,88,139,104,175,33,155,37,165,252,200,232,253,186,238,102,46,219,60,129,194,212,47,110,214,185,168,20,168,162,97,32,81,16,10,197,44,195,211,72,30,77,218,84,121,186,51,158,19,0,152,255,221,7,65,231,207,233,230,114,155,153,105,245,116,33,71,229,219,221,187,57,68,84,158,162,17,18,131,81,245,147,79,37,99,165,17,15,20,160,21,150,71,197,21,117,96,10,141,114,230,27,119,69,223,61,203,127,91,237,26,241,41,6,156,60,38,90,178,150,46,7,130,217,148,159,213,196,136,42,95,137,189,70,223,132,212,98,22,124,185,61,196,28,170,74,104,117,253,86,212,103,100,46,83,49,160,121,138,195,192,238,249,246,159,201,41,52,122,17,174,55,217,252,34,154,93,159,227,116,106,81,52,104,188,198,251,71,145,35,30,214,241,174,171,12,4,155,74,115,54,187,98,152,189,222,13,57,37,8,246,196,85,227,188,30,174,173,147,246,200,110,188,195,227,49,254,30,177,237,175,85,237,153,177,90,65,145,72,1,208,29,78,9,190,92,85,120,227,64,47,86,143,218,164,124,205,238,179,157,158,35,104,149,4,205,232,147,66,165,171,27,142,84,9,91,18,119,175,86,223,66,25,203,101,32,102,232,33,19,147,193,79,142,178,196,148,26,24,221,217,196,210,224,116,61,122,251,53,50,216,35,72,231,132,248,204,124,194,233,219,236,168,87,93,197,236,110,222,30,50,156,28,55,113,94,138,91,213,215,134,213,173,142,12,149,136,48,162,172,53,206,67,126,114,158,201,209,134,163,53,73,210,155,97,156,11,228,166,114,5,65,58,136,10,62,5,16,56,247,116,193,224,252,76,253,40,145,168,64,83,26,74,162,63,49,221,129,230,28,52,26,107,231,253,6,112,197,162,114,97,65,67,198,99,168,96,228,114,229,136,78,172,199,98,117,80,35,36,43,39,235,252,30,237,228,38,201,3,176,194,127,86,79,185,102,71,50,222,230,237,144,160,230,158,38,114,154,138,62,102,205,193,249,158,35,198,223,95,55,120,23,238,113,172,99,142,237,25,15,225,231,238,232,70,147,153,106,240,190,67,117,103,66,176,200,91,5,151,145,104,117,76,57,154,232,207,115,2,39,155,21,151,110,140,149,236,43,29,251,243,177,215,148,245,24,242,189,149,49,182,27,167,26,244,231,224,82,191,46,129,50,34,165,34,222,188,190,105,162,75,52,221,2,183,122,106,195,54,232,245,0,252,162,239,49,56,102,96,145,103,158,142,129,49,184,244,120,45,150,12,136,189,100,142,52,176,226,244,248,216,253,137,232,190,68,43,34,70,145,42,252,69,190,170,231,152,42,24,132,43,163,186,88,102,9,164,191,46,14,26,39,163,223,199,78,82,177,137,177,208,127,54,247,96,33,25,201,105,89,55,44,203,170,79,101,173,251,155,74,228,116,85,247,207,85,66,186,147,229,32,103,240,203,74,116,7,221,156,137,58,71,254,51,214,219,13,83,148,252,255,40,49,114,50,201,65,14,91,20,26,199,7,124,243,114,146,243,173,201,12,68,250,211,114,132,242,95,224,20,22,44,86,225,232,25,191,74,37,88,171,58,100,212,241,105,108,253,137,30,150,119,145,62,54,21,143,164,240,12,238,243,178,0,71,23,134,103,218,210,184,212,159,191,114,59,65,211,139,53,106,21,134,77,220,77,199,120,132,41,117,59,8,223,164,154,105,83,191,242,191,233,110,210,80,14,97,159,251,228,88,187,177,28,94,253,83,86,32,111,238,18,244,180,130,61,174,220,51,114,174,240,178,136,38,183,211,99,188,157,171,30,12,251,106,97,103,3,161,167,69,251,216,154,163,39,146,73,29,102,135,110,142,89,161,32,138,150,116,212,161,122,204,144,241,94,44,112,8,70,180,53,0,58,37,170,6,134,203,228,133,47,105,246,242,61,162,233,241,104,31,168,93,171,90,97,159,239,225,232,122,121,50,190,106,55,36,199,192,26,244,142,119,67,140,85,236,33,111,186,220,25,109,89,162,71,231,92,237,26,202,74,66,28,217,45,172,209,86,96,7,20,209,222,47,43,226,228,14,146,199,0,48,89,234,214,230,73,93,185,109,233,169,141,58,230,185,194,248,144,51,68,139,89,99,147,122,192,142,38,88,220,37,89,199,232,197,141,207,8,73,132,172,18,118,27,162,60,62,162,189,142,173,176,44,148,78,15,236,255,41,52,180,77,16,171,131,170,141,66,121,244,120,219,40,159,81,59,156,1,168,238,33,99,68,42,182,47,102,135,6,149,237,244,206,147,1,89,163,152,187,159,250,206,78,177,112,9,179,100,206,224,84,75,229,210,10,243,4,199,215,252,237,167,9,80,10,127,110,211,189,147,72,150,209,246,197,164,130,102,42,120,198,97,41,61,236,116,51,43,139,232,255,166,123,19,133,38,197,208,1,123,66,160,163,62,188,41,51,184,231,76,49,188,34,191,251,154,88,1,8,152,231,6,233,233,228,104,180,117,207,234,192,249,3,212,188,166,103,247,181,230,90,65,238,120,158,66,26,2,45,49,112,228,108,151,155,25,44,156,10,119,3,238,237,56,45,54,92,119,12,125,150,193,37,59,223,183,178,239,109,165,153,112,69,177,139,43,119,235,141,213,97,110,148,207,241,172,89,60,119,196,157,34,242,46,196,53,149,207,85,41,230,25,202,14,67,13,201,125,84,104,225,214,101,211,14,210,189,87,165,118,249,157,94,115,201,193,11,108,164,189,123,141,65,159,58,63,218,68,101,147,173,37,236,216,140,20,34,101,43,166,113,159,195,128,155,32,140,198,235,33,227,157,160,37,128,151,247,20,161,167,221,21,159,177,64,164,59,187,249,220,34,58,179,235,179,115,11,212,197,79,52,86,32,139,209,125,116,133,172,202,216,85,99,172,76,105,144,102,251,82,192,239,206,111,80,181,220,253,161,187,215,1,205,189,99,76,161,117,153,230,49,55,36,45,8,231,110,96,108,112,92,55,16,226,86,145,80,249,234,118,92,70,146,178,62,102,66,54,139,124,13,79,221,173,63,207,74,93,254,221,19,188,199,184,225,30,75,240,245,18,177,76,5,101,206,25,115,207,128,157,5,85,190,37,7,36,212,70,150,230,158,218,151,156,239,221,62,193,40,128,167,127,90,76,90,213,236,136,181,194,151,129,197,114,233,43,139,243,129,31,37,40,47,145,29,26,168,185,219,161,150,223,163,38,73,2,235,99,214,197,37,180,35,119,24,121,180,81,79,172,21,141,90,217,118,113,80,29,137,232,208,209,91,205,222,75,76,60,114,54,161,185,103,238,143,187,144,2,88,152,85,202,44,197,204,61,23,186,119,47,228,196,162,167,39,56,71,14,242,25,5,47,119,101,175,199,152,20,100,225,125,183,0,110,189,223,243,34,91,218,185,106,127,77,35,78,47,96,60,230,71,42,140,220,231,184,30,224,176,122,87,43,234,193,4,6,107,122,155,193,92,236,168,54,181,37,180,88,211,220,50,18,106,225,128,239,97,140,49,196,117,216,224,216,61,86,157,94,57,217,220,216,164,101,239,247,222,24,194,90,50,65,151,91,194,209,73,57,188,171,95,142,127,6,79,57,128,119,128,222,92,222,131,143,111,236,205,74,33,208,62,197,92,2,182,133,197,114,217,62,76,253,240,162,192,99,138,112,68,175,159,193,13,9,14,114,137,17,55,55,64,215,152,56,107,37,44,54,225,158,173,87,105,165,198,132,52,151,203,119,99,63,153,186,26,138,229,120,252,39,11,238,11,36,178,37,5,24,197,69,163,78,91,14,158,120,7,104,213,98,69,110,236,5,134,139,138,246,235,14,122,172,127,127,218,118,163,232,88,18,116,94,80,199,250,19,197,228,242,216,178,47,26,116,106,38,163,93,109,15,64,36,226,81,157,255,216,115,143,70,233,238,66,90,91,17,208,179,83,247,170,222,153,218,108,135,71,40,197,248,150,131,137,24,128,196,127,86,192,233,163,4,165,49,160,214,151,34,105,169,210,244,10,224,34,255,85,189,19,255,25,73,100,101,111,206,101,33,36,180,87,61,69,253,31,0,0,0,255,255};
    struct Vec { const uint8_t* p; size_t packed; size_t plain; const char* sha; };
    const Vec vecs[] = {
        {kV1, sizeof(kV1), 41, "ec300beef0a64e2d37e61150daf3ba0c3e1a474d423a459aae9d429c5be318d1"},
        {kV2, sizeof(kV2), 2808, "8568111566720b521c2ae95469a91d9dd1d9a05ca7b2ebb58e539219e643f312"},
        {kV3, sizeof(kV3), 13093, "31dc97dd7931aa67bbc9d329992109cecf4e63f2150a5b37a98393c0cf6f9a24"},
    };
    for (size_t i = 0; i < sizeof(vecs) / sizeof(vecs[0]); ++i) {
        std::vector<uint8_t> packed(vecs[i].p, vecs[i].p + vecs[i].packed);
        std::vector<uint8_t> out;
        std::string err;
        CHECK(mtg_disc::expand(packed, vecs[i].plain, out, err));
        CHECK_EQ(out.size(), vecs[i].plain);
        CHECK_STR(mtg::sha256Hex(out.data(), out.size()), vecs[i].sha);
        // Wrong expected size and a truncated stream must both refuse.
        std::vector<uint8_t> out2;
        CHECK(!mtg_disc::expand(packed, vecs[i].plain + 1, out2, err));
        packed.pop_back();
        CHECK(!mtg_disc::expand(packed, vecs[i].plain, out2, err));
    }
    // A stored-block stream built by hand: one data block + the empty
    // stored block that is the sync flush, exactly the retail shape.
    {
        const char* msg = "Hello, Shandalar!";
        std::vector<uint8_t> s;
        s.push_back(0x00);  // BFINAL=0, BTYPE=stored
        s.push_back(17); s.push_back(0);
        s.push_back((uint8_t)~17); s.push_back(0xFF);
        s.insert(s.end(), msg, msg + 17);
        s.push_back(0x00);  // empty stored block = sync flush
        s.push_back(0); s.push_back(0);
        s.push_back(0xFF); s.push_back(0xFF);
        std::vector<uint8_t> out;
        std::string err;
        CHECK(mtg_disc::expand(s, 17, out, err));
        CHECK_EQ(out.size(), 17);
        CHECK(std::memcmp(out.data(), msg, 17) == 0);
    }
    // Empty input refuses.
    {
        std::vector<uint8_t> out;
        std::string err;
        CHECK(!mtg_disc::expand(std::vector<uint8_t>(), 10, out, err));
    }
}

int main(int argc, char** argv) {
    std::string fixdll, ini, tmpdir = "/tmp";
    std::vector<std::string> realPes;
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        auto val = [&](const char* k) { return a.substr(std::strlen(k)); };
        if (a.rfind("--fixdll=", 0) == 0) fixdll = val("--fixdll=");
        else if (a.rfind("--ini=", 0) == 0) ini = val("--ini=");
        else if (a.rfind("--tmpdir=", 0) == 0) tmpdir = val("--tmpdir=");
        else if (a.rfind("--pe=", 0) == 0) realPes.push_back(val("--pe="));
        else if (a == "--help" || a == "-h") {
            std::printf("usage: mtg_tests [--fixdll=PATH] [--ini=PATH] "
                        "[--pe=PATH ...] [--tmpdir=DIR] [src/fixdll.cpp]\n");
            return 0;
        } else fixdll = a;
    }
    if (fixdll.empty())
        for (const char* c : {"src/fixdll.cpp", "../src/fixdll.cpp",
                              "tests/../src/fixdll.cpp"})
            if (fileReadable(c)) { fixdll = c; break; }
    if (fixdll.empty()) fixdll = "src/fixdll.cpp";
    if (ini.empty()) {   // <root>/mtg-restoration.ini, next to src/
        std::string d = mtg::dirName(fixdll);
        ini = (d.empty() ? std::string() : d + "/../") + "mtg-restoration.ini";
        if (!fileReadable(ini) && fileReadable("mtg-restoration.ini"))
            ini = "mtg-restoration.ini";
    }

    std::printf("MTG Restoration v1 host tests (%s)\n", mtg::versionString());
    testSha256();
    testScaling();
    testDuelGeometry();
    testL6();
    testCardArt();
    testIni(ini);
    testPatchTables(fixdll);
    testDiscCatalog();
    testDiscInflate();
#ifdef MTG_TEST_PE
    testPe(tmpdir, realPes);
#else
    section("PE32 parser + import payload");
    std::printf("  SKIPPED: built without -DMTG_TEST_PE - use tests/run-tests.sh, "
                "which compiles the real inject.hpp against tests/win32_stub\n");
#endif
    section("");   // flush the last section's tally
    std::printf("\n%d checks, %d failed\n", g_checks, g_failures);
    return g_failures ? 1 : 0;
}
