// launcher.cpp - MagicRestoration.exe
//
// The dumb half, on purpose (research/BOOTSTRAP.md: "The launcher stays dumb:
// verify hashes, create suspended, prepend, resume."). Everything that has to
// happen inside the game process lives in mtgfix.dll, because at
// CREATE_SUSPENDED time only the EXE is mapped - deckdll, CardArtLib and
// DrawCardLib do not exist yet, so a launcher-side patcher could only ever do
// half the job and would mean two patchers with two conventions.
//
// What this program does do, and why each piece exists:
//
//   * Finds the game. Short ASCII paths are an engine constraint, not
//     tidiness: DeckDLL has a 128-byte buffer for the full path to
//     UIStrings.txt and a real run failed on that overflow
//     (research/REGISTRY-INSTALL.md 3.4). We warn, we do not silently
//     corrupt anything, and we never block a player who knows better.
//   * Hashes the key binaries against the Duels v3.0 disc build
//     (RECIPE.md 1 / REGISTRY-INSTALL.md 3.3). Warn-not-block: our fix RVAs
//     are exact-build, so a mismatch probably means another pressing or a
//     community patch, and mtgfix verifies bytes before every patch anyway.
//     A differing .pic should never stop the game launching; a differing magic.exe
//     deserves one clear sentence first.
//   * Creates Program\SaveGame if it is missing (the cabinet describes it,
//     file-only extraction does not create it, every working copy added it).
//   * Removes HKCU Manalink=on, and only that one value. The installer set
//     it; with it on, magic.exe can WinExec manalink.exe into a disabled
//     DirectPlay dependency. Absent is the proven configuration. The launch
//     path writes no other registry value: no Path, no SerialNumber, no OS
//     identity, no HKLM at all, no admin rights. The game creates its own
//     HKCU settings from empty, which is what October proved. (The one
//     registry write in the whole product is the disc installer's
//     per-user uninstall entry, so an install shows in Settings > Apps;
//     see disc_install.hpp.)
//   * Drops __COMPAT_LAYER from the child's environment (required absent in
//     the proven runs) and passes MTGFIX_* down.
//   * Owns the display around the run. Campaign and FaceMaker really do
//     switch the desktop to 1024x768 and do not restore it on abnormal exit,
//     so "your screen is back the way you left it, whatever happened" is a
//     feature, not a nicety. We record every active display's mode before
//     launch, ask Windows for aspect-ratio-centred scaling in fullscreen
//     mode (best effort, logged, never fatal), wait, and restore anything
//     that changed.
//   * Treats exit code 1 as normal. magic.exe's normal close returns 1 and
//     the unfixed startup-gate failure returns 0, perversely.
//
// Console application, deliberately: a menu you can read, a command line a
// shortcut can use, no dialog resources, no message loop to get wrong, and
// the same binary works for a desktop shortcut, manual testing and an
// automated harness.
//
//   MagicRestoration.exe [duel|campaign|deck]
//                        [--game "C:\Magic\Program"]
//                        [--mode fullscreen|windowed|native]
//                        [--wait | --no-wait] [--yes] [--verbose]
//                        [--diagnose] [--setup-shortcut] [--help]
//
// No arguments = the menu. Exit codes: 0 fine, 1 could not start / bad usage,
// 3 the game itself ended abnormally (its own code is in the log).

#include "common.hpp"
#include "inject.hpp"

#include <windows.h>
#include <shlobj.h>
#include <objbase.h>
#include <shellapi.h>

#include <cstdio>
#include <cstring>
#include <string>
#include <utility>
#include <vector>

using namespace mtg;

namespace {

// ------------------------------------------------------------- the targets --
// Exact names and arguments from the research, not from memory:
//   duel      magic.exe, no arguments, cwd Program  (RECIPE.md 5: "command
//             line = quoted exe path with no arguments"; original shortcut)
//   campaign  shandalar.exe /1   - /1 is shandalar's OWN branch: it builds
//             the 1024x768 canvas directly and skips the second HORZRES query
//             that returns a DPI-virtualised 819 and drops the exact-case
//             selector {640,800,1024} into 640x480. It also skips the
//             post-exit /MTGshell shell branch, which is what we want when
//             launching the campaign directly. (REGISTRY-INSTALL.md 4.1)
//   deck      DECK.EXE, capitalised as it is on the disc; a 16,429-byte thin
//             launcher into deckdll's DeckBuilderMain. No switches exist.
struct Target {
    const char* key;
    const char* label;
    const char* exe;
    const char* args;
    bool        changesDisplay;
};
const Target kTargets[] = {
    {"duel",     "Duel (Magic: The Gathering)", "magic.exe",     "",   false},
    {"campaign", "Campaign (Shandalar)",        "shandalar.exe", "/1", true},
    {"deck",     "Deck Builder",                "DECK.EXE",      "",   false},
};
const Target* findTarget(const std::string& key) {
    std::string k = toLower(trim(key));
    if (k == "magic" || k == "shell") k = "duel";
    if (k == "shandalar" || k == "world") k = "campaign";
    if (k == "deckbuilder" || k == "deck-builder") k = "deck";
    for (size_t i = 0; i < sizeof(kTargets) / sizeof(kTargets[0]); ++i)
        if (k == kTargets[i].key) return &kTargets[i];
    return 0;
}

// Duels of the Planeswalkers v3.0, printed disc ID 0-506-47-101.
// RECIPE.md 1 and REGISTRY-INSTALL.md 3.3. Only binaries our fixes reason
// about; player.scn and saves legitimately change and are never checked.
struct KnownFile { const char* name; long long size; const char* sha256; bool patched; };
const KnownFile kKnown[] = {
    {"magic.exe",      1700864, "db44ce9b6bfd2530f4c92558cfa484bf8305a77a7844f72679eb708a7e209d5a", true},
    {"shandalar.exe",  1852416, "bed6672f8a154fc1d75181cc7b82c7022aa954c1a511be1a6583e8f234e4bd37", true},
    {"DECK.EXE",         16429, "4c33775a7f6c091616bdb8ddf7a0bebfb972c0a9bfc2faddd8f2c9c82ec804b0", false},
    {"deckdll.dll",     355840, "3b4623f412dfa5db31c88ce0b698acf857261e2b75ef35150383dafaa6b881a2", true},
    {"cardartlib.dll",  139264, "fada9019ac4879ff606352194c3926e24f79d67dbf7e705c74b0e95fbfbd611a", true},
    {"drawcardlib.dll", 178176, "c87d7ac3b8bf46a36a030ce33a0bea09e67205919a432b985479c73b9181dff3", false},
    // patched=false on purpose: mtgfix applies NO byte patches to FaceMaker,
    // geometry/DPI hooks only, so "some fixes may not apply" was the wrong
    // warning for it even before the October fixture was recognised by name.
    {"FaceMaker.exe",    76288, "b4f3d19614dcd825da846d097baa3cd9badc0c9852492bc27a8ba62c1741a493", false},
    {"CdTools.dll",      75264, "883602c7d6405fda468cd0eb46313c36b13f9d8bdd5d555e86ca1e479ebf91bc", false},
    {"MAGSND.DLL",       25088, "213b7dc2e1d0eed131d38485cba8004c1d7760f8ff0a94486b86bba5f3aeba9e", false},
    {"CARDS.DAT",       340009, "19934360d2de798d91f0bb3b3fd5c37dffcd6c232f770c2b971b3acdee6f5e14", false},
    {"UIStrings.txt",    21899, "1f7bd6ca947668476fdb79566f07ffc6123d044fb533f61262211d1f8c429088", false},
};

struct Options {
    std::string target;
    std::string gameArg;
    std::string modeArg;
    bool wait = true;          // default: wait, so the display can be restored
    bool yes = false;          // never prompt (shortcuts, harness)
    bool diagnose = false;
    bool setupShortcut = false;
    bool install = false;
    bool uninstallGame = false;
    std::string uninstallNowRoot;
    bool help = false;
    bool verbose = true;
};

std::string g_home;            // folder MagicRestoration.exe lives in
std::string g_iniPath;
Ini         g_ini;

void say(const std::string& s) { std::fputs(s.c_str(), stdout); std::fflush(stdout); }

std::string readLine() {
    char buf[1024];
    if (!std::fgets(buf, sizeof(buf), stdin)) return std::string();
    return trim(buf);
}
bool askYesNo(const std::string& question, bool dflt) {
    say(question + (dflt ? " [Y/n] " : " [y/N] "));
    std::string a = toLower(readLine());
    if (a.empty()) return dflt;
    return a[0] == 'y';
}

// ------------------------------------------------------------------- ini ---
// Update one key in place, keeping the player's comments and ordering. A
// config file we rewrite from scratch every launch is a config file nobody
// trusts with a hand edit.
void iniWriteValue(const std::string& section, const std::string& key,
                   const std::string& value) {
    // The text surgery is mtg::iniUpdateText (common.hpp), pure and
    // unit-tested including this exact round trip: write [game] path into
    // the shipped ini, parse it back, get the same folder. That read-back
    // is what a bare double-click launch stands on - on 2026-12-11 every
    // launch after the first passed --game explicitly, so it had never
    // actually been exercised. Only the file IO lives here.
    std::string text;
    readFileText(g_iniPath, text);
    std::string updated = iniUpdateText(text, section, key, value);
    FILE* f = std::fopen(g_iniPath.c_str(), "wb");
    if (!f) { logWarn("could not update %s", g_iniPath.c_str()); return; }
    std::fputs(updated.c_str(), f);
    std::fclose(f);
    g_ini.set(section, key, value);
    logInfo("config: [%s] %s=%s", section.c_str(), key.c_str(), value.c_str());
}

// ---------------------------------------------------------- finding the game
// A folder counts as the game if it holds magic.exe and shandalar.exe; a
// parent folder counts if its Program child does (C:\Magic vs C:\Magic\Program
// is the one confusion everybody has, so we just accept both).
std::string asGameDir(const std::string& candidate) {
    if (trim(candidate).empty()) return std::string();
    std::string c = stripTrailingSep(trim(candidate));
    if (fileExists(c)) c = dirName(c);                 // they pointed at an EXE
    const std::string tries[2] = {c, joinPath(c, "Program")};
    for (int i = 0; i < 2; ++i)
        if (fileExists(joinPath(tries[i], "magic.exe")) &&
            fileExists(joinPath(tries[i], "shandalar.exe")))
            return tries[i];
    return std::string();
}

std::vector<std::string> gameCandidates(const Options& o) {
    std::vector<std::string> c;
    c.push_back(o.gameArg);
    c.push_back(g_ini.get("game", "path"));
    c.push_back(envVar("MTGFIX_GAME_DIR"));
    c.push_back(g_home);                               // dropped in with the game
    c.push_back(joinPath(g_home, "Program"));
    c.push_back(dirName(g_home));                      // ...\Magic\Restoration
    // The proven test copy, then the sane short defaults, then the clean
    // flattened baseline copy (REGISTRY-INSTALL.md 3.1 / 5.2).
    c.push_back("C:\\Games\\Magic-DOTP-v3.0-InstallAudit-20261007\\Program");
    c.push_back("C:\\Magic\\Program");
    c.push_back("C:\\Magic");
    c.push_back("C:\\Games\\Magic\\Program");
    c.push_back("C:\\Games\\Shandalar\\Program");
    c.push_back("C:\\Shandalar\\Program");
    c.push_back("C:\\Games\\Magic-DOTP-v3.0-Clean\\Program");
    c.push_back("C:\\Games\\Magic-DOTP-v3.0-Clean");
    return c;
}

std::string findGameDir(const Options& o, bool mayPrompt) {
    std::vector<std::string> c = gameCandidates(o);
    for (size_t i = 0; i < c.size(); ++i) {
        std::string hit = asGameDir(c[i]);
        if (!hit.empty()) {
            logInfo("game folder: %s (from %s)", hit.c_str(),
                    i == 0 ? "--game" : i == 1 ? "mtg-restoration.ini"
                    : i == 2 ? "MTGFIX_GAME_DIR" : "search");
            return hit;
        }
        if (i < 2 && !trim(c[i]).empty())
            logWarn("configured game folder does not contain the game: %s", c[i].c_str());
    }
    if (!mayPrompt) return std::string();
    say("\nI could not find the game by myself.\n"
        "Type the folder that contains magic.exe and shandalar.exe\n"
        "(usually something like C:\\Magic\\Program), or press Enter to stop:\n> ");
    for (int tries = 0; tries < 3; ++tries) {
        std::string typed = readLine();
        if (typed.empty()) return std::string();
        if (typed.size() >= 2 && typed.front() == '"' && typed.back() == '"')
            typed = typed.substr(1, typed.size() - 2);
        std::string hit = asGameDir(typed);
        if (!hit.empty()) return hit;
        say("There is no magic.exe and shandalar.exe in \"" + typed +
            "\" or its Program folder.\nTry again, or press Enter to stop:\n> ");
    }
    return std::string();
}

// --------------------------------------------------------------- preflight --
struct FileCheck { const KnownFile* known; bool present; bool hashOk; long long size; std::string sha; };

std::vector<FileCheck> checkFiles(const std::string& gameDir) {
    std::vector<FileCheck> out;
    for (size_t i = 0; i < sizeof(kKnown) / sizeof(kKnown[0]); ++i) {
        FileCheck fc;
        fc.known = &kKnown[i];
        std::string p = joinPath(gameDir, kKnown[i].name);
        fc.present = fileExists(p);
        fc.size = fc.present ? fileSize(p) : -1;
        fc.hashOk = false;
        if (fc.present && hashFile(p, fc.sha)) fc.hashOk = iequals(fc.sha, kKnown[i].sha256);
        out.push_back(fc);
    }
    return out;
}

// Returns false only when the player says no. Everything here is a warning:
// the DLL verifies the exact bytes at every patch site before writing, so a
// different pressing degrades to "that fix was skipped and logged", not to
// corrupted code.
bool preflight(const std::string& gameDir, const Target& t, const Options& o) {
    std::vector<std::string> warnings;
    std::vector<FileCheck> files = checkFiles(gameDir);
    int ok = 0;
    for (size_t i = 0; i < files.size(); ++i) {
        const FileCheck& f = files[i];
        if (f.hashOk) { ++ok; continue; }
        if (!f.present) {
            logWarn("missing: %s", f.known->name);
            warnings.push_back(std::string(f.known->name) + " is missing");
        } else if (iequals(f.known->name, "FaceMaker.exe") &&
                   isOctoberFaceMakerFixture(f.sha)) {
            // Named, not "different build" (2026-12-11 forensics, anomaly 1):
            // pristine binary + October's embedded per-monitor DPI manifest.
            // Warned, never hard-blocked - the game still runs, and mtgfix
            // patches no FaceMaker bytes - but nobody should read a campaign
            // result off this copy as evidence about a pristine install.
            logWarn("FaceMaker.exe is the OCTOBER DPI TEST FIXTURE: %lld bytes "
                    "sha256 %s (pristine is %lld bytes %s). %s. The manifest "
                    "makes it DPI-aware before mtgfix runs: windowed expect an "
                    "unscaled 1024x768 physical window against a scaled parent, "
                    "fullscreen expect the DPI call to fail. Replace it with the "
                    "disc original; the expected hash here stays pristine.",
                    f.size, f.sha.c_str(), f.known->size, f.known->sha256,
                    faceMakerFixtureWarning());
            warnings.push_back(std::string("FaceMaker.exe: ") +
                               faceMakerFixtureWarning() +
                               ". Replace it with the original from the disc "
                               "(76,288 bytes) before trusting campaign tests");
        } else {
            logWarn("hash mismatch: %s size=%lld (expected %lld) sha256=%s (expected %s)",
                    f.known->name, f.size, f.known->size, f.sha.c_str(), f.known->sha256);
            warnings.push_back(std::string(f.known->name) +
                               (f.known->patched
                                    ? " is not the Duels v3.0 disc version, so some fixes may not apply"
                                    : " is not the Duels v3.0 disc version"));
        }
    }
    logInfo("binary check: %d of %d key files match the Duels v3.0 disc build",
            ok, (int)files.size());

    std::string ui = joinPath(gameDir, "UIStrings.txt");
    if (ui.size() >= 128)
        warnings.push_back("the game folder path is too long for the 1997 deck builder "
                           "(its buffer for UIStrings.txt is 128 characters and this path is " +
                           std::to_string(ui.size()) + "). C:\\Magic is a good home for it");
    else if (gameDir.size() >= 110)
        warnings.push_back("the game folder path is long (" + std::to_string(gameDir.size()) +
                           " characters); the original has small fixed buffers, so a short "
                           "folder like C:\\Magic is safer");
    if (!isPrintableAscii(gameDir))
        warnings.push_back("the game folder contains characters outside plain ASCII; the game "
                           "uses 1997 ANSI file APIs and may not find its own files");
    if (containsSpace(gameDir))
        logWarn("game path contains spaces (untested in the original research): %s",
                gameDir.c_str());
    if (!fileExists(joinPath(gameDir, t.exe))) {
        say("\n" + std::string(t.exe) + " is not in " + gameDir + ", so " + t.label +
            " cannot start.\n");
        logError("target missing: %s in %s", t.exe, gameDir.c_str());
        return false;
    }

    std::string saves = joinPath(gameDir, "SaveGame");
    if (!dirExists(saves)) {
        if (ensureDir(saves)) logInfo("created missing SaveGame folder: %s", saves.c_str());
        else warnings.push_back("the SaveGame folder is missing and could not be created, "
                                "so saving will probably fail (is the game folder read-only?)");
    }
    // Writable? Saves and ScreenNames\player.scn are written in place, so a
    // Program Files install fails in confusing ways an hour in.
    std::string probe = joinPath(saves, ".mtg-write-test");
    HANDLE h = CreateFileA(probe.c_str(), GENERIC_WRITE, 0, 0, CREATE_ALWAYS,
                           FILE_ATTRIBUTE_TEMPORARY | FILE_FLAG_DELETE_ON_CLOSE, 0);
    if (h == INVALID_HANDLE_VALUE)
        warnings.push_back("the game folder is not writable, so saves and your player "
                           "profile cannot be written");
    else
        CloseHandle(h);

    if (warnings.empty()) return true;
    for (size_t i = 0; i < warnings.size(); ++i) logWarn("preflight: %s", warnings[i].c_str());
    say("\nBefore we start, you should know:\n");
    for (size_t i = 0; i < warnings.size(); ++i) say("  - " + warnings[i] + "\n");
    if (o.yes) { say("Continuing anyway (--yes).\n"); return true; }
    return askYesNo("Start the game anyway?", true);
}

// HKCU Manalink=on is the single registry value we will ever touch, and we
// only ever delete it. See the header comment.
void clearManalink() {
    const char* key = "Software\\MicroProse\\Magic: The Gathering";
    HKEY h = 0;
    if (RegOpenKeyExA(HKEY_CURRENT_USER, key, 0, KEY_QUERY_VALUE | KEY_SET_VALUE, &h) !=
        ERROR_SUCCESS)
        return;                                        // absent: the good case
    char buf[256];
    DWORD type = 0, n = sizeof(buf);
    LONG r = RegQueryValueExA(h, "Manalink", 0, &type, (LPBYTE)buf, &n);
    if (r == ERROR_SUCCESS && type == REG_SZ && n > 0) {
        std::string v = toLower(trim(std::string(buf, buf[n - 1] == 0 ? n - 1 : n)));
        if (v == "on") {
            LONG d = RegDeleteValueA(h, "Manalink");
            logWarn("HKCU %s Manalink was \"on\" (the 1997 installer set it; it makes "
                    "magic.exe launch the DirectPlay ManaLink client). Deleted that one "
                    "value: %s", key, d == ERROR_SUCCESS ? "done" : "FAILED");
            say("Turned off the old ManaLink setting, which would have made the game try "
                "to start the 1997 online client.\n");
        } else {
            logInfo("HKCU Manalink present but not \"on\" (%s); left alone", v.c_str());
        }
    }
    RegCloseKey(h);
}

// ----------------------------------------------------------------- display --
struct DisplayState { std::string device; std::string friendly; DEVMODEA mode; bool primary; };

std::vector<DisplayState> captureDisplays() {
    std::vector<DisplayState> out;
    for (DWORD i = 0;; ++i) {
        DISPLAY_DEVICEA dd;
        std::memset(&dd, 0, sizeof(dd));
        dd.cb = sizeof(dd);
        if (!EnumDisplayDevicesA(0, i, &dd, 0)) break;
        if (!(dd.StateFlags & DISPLAY_DEVICE_ATTACHED_TO_DESKTOP)) continue;
        DisplayState s;
        s.device = dd.DeviceName;
        s.friendly = dd.DeviceString;
        s.primary = (dd.StateFlags & DISPLAY_DEVICE_PRIMARY_DEVICE) != 0;
        std::memset(&s.mode, 0, sizeof(s.mode));
        s.mode.dmSize = sizeof(s.mode);
        if (EnumDisplaySettingsA(dd.DeviceName, ENUM_CURRENT_SETTINGS, &s.mode))
            out.push_back(s);
    }
    return out;
}

std::string modeText(const DEVMODEA& m) {
    char b[160];
    std::snprintf(b, sizeof(b), "%lux%lu %lubpp %luHz at (%ld,%ld)",
                  (unsigned long)m.dmPelsWidth, (unsigned long)m.dmPelsHeight,
                  (unsigned long)m.dmBitsPerPel, (unsigned long)m.dmDisplayFrequency,
                  (long)m.dmPosition.x, (long)m.dmPosition.y);
    return b;
}

bool sameMode(const DEVMODEA& a, const DEVMODEA& b) {
    return a.dmPelsWidth == b.dmPelsWidth && a.dmPelsHeight == b.dmPelsHeight &&
           a.dmBitsPerPel == b.dmBitsPerPel &&
           a.dmDisplayFrequency == b.dmDisplayFrequency &&
           a.dmPosition.x == b.dmPosition.x && a.dmPosition.y == b.dmPosition.y &&
           a.dmDisplayOrientation == b.dmDisplayOrientation;
}

// Put every display back exactly as it was. The game calls
// ChangeDisplaySettingsA with flags 0 (never CDS_UPDATEREGISTRY), so nothing
// is persisted and an ordinary mode set is all the undo we need. Multi-monitor
// is staged with CDS_NORESET and applied once, because restoring the primary
// alone leaves the secondary wherever the 1024x768 switch shoved it.
void restoreDisplays(const std::vector<DisplayState>& before) {
    if (before.empty()) return;
    std::vector<DisplayState> now = captureDisplays();
    bool changed = false;
    for (size_t i = 0; i < before.size(); ++i) {
        bool found = false;
        for (size_t j = 0; j < now.size(); ++j)
            if (now[j].device == before[i].device) {
                found = true;
                if (!sameMode(now[j].mode, before[i].mode)) {
                    changed = true;
                    logInfo("display %s is %s, was %s", before[i].device.c_str(),
                            modeText(now[j].mode).c_str(), modeText(before[i].mode).c_str());
                }
            }
        if (!found) { changed = true; logWarn("display %s vanished during the run",
                                              before[i].device.c_str()); }
    }
    if (!changed) { logInfo("display: unchanged, nothing to restore"); return; }

    // Three attempts, not two: after a KILL mid-mode-switch the driver can
    // still be settling when we get here (the game never ran its own restore,
    // and Windows may not have finished tearing the 1024x768 surface down),
    // and the first staging can be refused for reasons that are gone half a
    // second later.
    for (int attempt = 0; attempt < 3; ++attempt) {
        LONG worst = DISP_CHANGE_SUCCESSFUL;
        for (size_t i = 0; i < before.size(); ++i) {
            DEVMODEA dm = before[i].mode;
            dm.dmSize = sizeof(dm);
            dm.dmFields = DM_PELSWIDTH | DM_PELSHEIGHT | DM_BITSPERPEL |
                          DM_DISPLAYFREQUENCY | DM_POSITION | DM_DISPLAYORIENTATION;
            DWORD flags = CDS_NORESET | (before[i].primary ? CDS_SET_PRIMARY : 0);
            LONG r = ChangeDisplaySettingsExA(before[i].device.c_str(), &dm, 0, flags, 0);
            if (r != DISP_CHANGE_SUCCESSFUL) {
                worst = r;
                logWarn("display restore: staging %s to %s returned %ld",
                        before[i].device.c_str(), modeText(dm).c_str(), r);
            }
        }
        LONG applied = ChangeDisplaySettingsExA(0, 0, 0, 0, 0);
        logInfo("display restore attempt %d: staged=%ld applied=%ld", attempt + 1, worst,
                applied);
        std::vector<DisplayState> after = captureDisplays();
        bool good = after.size() == before.size();
        for (size_t i = 0; i < before.size() && good; ++i) {
            good = false;
            for (size_t j = 0; j < after.size(); ++j)
                if (after[j].device == before[i].device &&
                    sameMode(after[j].mode, before[i].mode)) good = true;
        }
        if (good) { logInfo("display: restored"); return; }
        Sleep(500);                                    // drivers need a moment
    }
    // Last resort: ask Windows for the registry (i.e. the player's own saved)
    // configuration. Better a correct desktop than a 1024x768 one.
    LONG r = ChangeDisplaySettingsA(0, 0);
    logWarn("display: exact restore did not take; asked Windows for the saved "
            "configuration instead (returned %ld)", r);
    say("Your screen settings may need a look: Windows would not put them back exactly "
        "as they were. Right-click the desktop, Display settings, and pick your usual "
        "resolution. Details are in the log.\n");
}

// Best effort: tell Windows that when something asks for a smaller mode on
// the PRIMARY display, it should keep the aspect ratio and centre it,
// rather than stretching 4:3 across a 16:9 panel. Honest limits, logged
// rather than hidden: this is a per-path CCD setting, some drivers own
// scaling themselves (NVIDIA/AMD control panels), and a mode switch by the
// game may re-derive it. If it does not take, fullscreen still works - it
// may just be stretched, and the log says so. Never fatal, never applied in
// windowed/native mode.
//
// Fix-loop 1 (2026-12-11: both paths read scaling=1, both were set, nothing
// was ever read back): primary path(s) only - the game never touches the
// second monitor, so neither do we; the configuration is re-queried FRESH
// after SetDisplayConfig and the scaling Windows actually holds is logged
// per path, so "accepted" and "took" stop being the same log line. And the
// persistence question, decided explicitly: the setting is LEFT IN PLACE
// after exit. It is a preference for how smaller modes are presented, not a
// mode; restoring the old value on exit would need a second display
// reconfiguration at the exact moment we are putting the desktop back, for
// the privilege of re-breaking the next launch's aspect ratio. The log says
// what it was and what it is, so it is never silent.
const char* scalingName(int v) {
    switch (v) {
        case DISPLAYCONFIG_SCALING_IDENTITY: return "identity";
        case DISPLAYCONFIG_SCALING_CENTERED: return "centered";
        case DISPLAYCONFIG_SCALING_STRETCHED: return "stretched";
        case DISPLAYCONFIG_SCALING_ASPECTRATIOCENTEREDMAX: return "aspect-ratio-centred-max";
        case DISPLAYCONFIG_SCALING_CUSTOM: return "custom";
        case DISPLAYCONFIG_SCALING_PREFERRED: return "preferred";
        default: return "unknown";
    }
}
bool queryDisplayPaths(std::vector<DISPLAYCONFIG_PATH_INFO>& path,
                       std::vector<DISPLAYCONFIG_MODE_INFO>& mode, LONG& err) {
    UINT32 paths = 0, modes = 0;
    err = GetDisplayConfigBufferSizes(QDC_ONLY_ACTIVE_PATHS, &paths, &modes);
    if (err != ERROR_SUCCESS || paths == 0) return false;
    path.assign(paths, DISPLAYCONFIG_PATH_INFO());
    mode.assign(modes, DISPLAYCONFIG_MODE_INFO());
    err = QueryDisplayConfig(QDC_ONLY_ACTIVE_PATHS, &paths, path.data(), &modes,
                             mode.data(), 0);
    if (err != ERROR_SUCCESS) return false;
    path.resize(paths);
    mode.resize(modes);
    return true;
}
// A path is primary when its source mode sits at (0,0) - that is what
// "primary" means in the virtual desktop, clone groups included (every
// cloned path of the primary source qualifies, correctly).
bool pathIsPrimary(const DISPLAYCONFIG_PATH_INFO& p,
                   const std::vector<DISPLAYCONFIG_MODE_INFO>& mode) {
    UINT32 i = p.sourceInfo.modeInfoIdx;
    return i < mode.size() &&
           mode[i].infoType == DISPLAYCONFIG_MODE_INFO_TYPE_SOURCE &&
           mode[i].sourceMode.position.x == 0 && mode[i].sourceMode.position.y == 0;
}
void logDisplayScaling(const char* when,
                       const std::vector<DISPLAYCONFIG_PATH_INFO>& path,
                       const std::vector<DISPLAYCONFIG_MODE_INFO>& mode) {
    for (size_t i = 0; i < path.size(); ++i)
        logInfo("display scaling %s: path %d%s target %lu scaling=%d (%s)", when,
                (int)i, pathIsPrimary(path[i], mode) ? " [primary]" : "",
                (unsigned long)path[i].targetInfo.id,
                (int)path[i].targetInfo.scaling,
                scalingName((int)path[i].targetInfo.scaling));
}
void requestAspectScaling() {
    std::vector<DISPLAYCONFIG_PATH_INFO> path;
    std::vector<DISPLAYCONFIG_MODE_INFO> mode;
    LONG r = 0;
    if (!queryDisplayPaths(path, mode, r)) {
        logWarn("display scaling: could not read the display configuration (%ld), skipping", r);
        return;
    }
    logDisplayScaling("before", path, mode);
    bool anyPrimary = false, anyChange = false;
    for (size_t i = 0; i < path.size(); ++i) {
        if (!pathIsPrimary(path[i], mode)) continue;
        anyPrimary = true;
        if (path[i].targetInfo.scaling != DISPLAYCONFIG_SCALING_ASPECTRATIOCENTEREDMAX) {
            path[i].targetInfo.scaling = DISPLAYCONFIG_SCALING_ASPECTRATIOCENTEREDMAX;
            anyChange = true;
        }
    }
    if (!anyPrimary) {
        logWarn("display scaling: no path has its source at (0,0), so the primary "
                "could not be identified; leaving every display's scaling alone "
                "rather than changing monitors the game never touches");
        return;
    }
    if (!anyChange) {
        logInfo("display scaling: primary already aspect-ratio centred");
        return;
    }
    r = SetDisplayConfig((UINT32)path.size(), path.data(), (UINT32)mode.size(), mode.data(),
                         SDC_APPLY | SDC_USE_SUPPLIED_DISPLAY_CONFIG | SDC_ALLOW_CHANGES);
    if (r != ERROR_SUCCESS) {
        logWarn("display scaling: Windows refused aspect-ratio-centred scaling (%ld). "
                "The game will still run; if it looks stretched, set scaling to "
                "\"Aspect ratio\" in your graphics control panel.", r);
        return;
    }
    logInfo("display scaling: asked Windows for aspect-ratio-centred scaling on the "
            "primary (left in place after exit - it is a presentation preference, "
            "not a mode; the lines above say what it was)");
    // Read it back fresh. SetDisplayConfig succeeding means the request was
    // accepted, not that the driver kept it - NVIDIA in particular can own
    // scaling and quietly hold its own answer. Whether 1024x768 actually
    // pillarboxes on the panel still needs eyes; this at least separates
    // "Windows says aspect" from "Windows says identity" in the log.
    std::vector<DISPLAYCONFIG_PATH_INFO> afterPath;
    std::vector<DISPLAYCONFIG_MODE_INFO> afterMode;
    if (!queryDisplayPaths(afterPath, afterMode, r)) {
        logWarn("display scaling: read-back query failed (%ld); whether the setting "
                "took is unknown", r);
        return;
    }
    logDisplayScaling("read back", afterPath, afterMode);
    for (size_t i = 0; i < afterPath.size(); ++i)
        if (pathIsPrimary(afterPath[i], afterMode) &&
            afterPath[i].targetInfo.scaling != DISPLAYCONFIG_SCALING_ASPECTRATIOCENTEREDMAX)
            logWarn("display scaling: primary path %d read back as %d (%s), NOT "
                    "aspect-ratio-centred - the graphics driver probably owns "
                    "scaling. Fullscreen may stretch; set \"Aspect ratio\" in the "
                    "graphics control panel, or use windowed mode.",
                    (int)i, (int)afterPath[i].targetInfo.scaling,
                    scalingName((int)afterPath[i].targetInfo.scaling));
}

void makeDpiAware() {
    // The launcher wants true numbers for diagnostics. The GAME's awareness is
    // mtgfix's decision, made inside the game process before any window
    // exists - nothing here leaks into the child.
    HMODULE user = GetModuleHandleA("user32.dll");
    typedef BOOL(WINAPI * SetCtx)(HANDLE);
    SetCtx set = user ? (SetCtx)(void*)GetProcAddress(user, "SetProcessDpiAwarenessContext") : 0;
    if (set) set((HANDLE)(INT_PTR)-4);                 // per-monitor v2
}

// -------------------------------------------------------------- diagnostics -
std::string windowsVersionText() {
    OSVERSIONINFOW v;
    std::memset(&v, 0, sizeof(v));
    v.dwOSVersionInfoSize = sizeof(v);
    HMODULE ntdll = GetModuleHandleA("ntdll.dll");
    typedef LONG(WINAPI * RtlGetVersionFn)(OSVERSIONINFOW*);
    RtlGetVersionFn fn =
        ntdll ? (RtlGetVersionFn)(void*)GetProcAddress(ntdll, "RtlGetVersion") : 0;
    if (fn && fn(&v) == 0) {
        char b[160];
        std::snprintf(b, sizeof(b), "Windows %lu.%lu build %lu",
                      (unsigned long)v.dwMajorVersion, (unsigned long)v.dwMinorVersion,
                      (unsigned long)v.dwBuildNumber);
        return b;
    }
    return "Windows (version query failed)";
}

int displayDpi(const DEVMODEA& m) {
    HMODULE shcore = LoadLibraryA("shcore.dll");
    if (shcore) {
        typedef HRESULT(WINAPI * GetDpi)(HMONITOR, int, UINT*, UINT*);
        GetDpi fn = (GetDpi)(void*)GetProcAddress(shcore, "GetDpiForMonitor");
        if (fn) {
            POINT p = {m.dmPosition.x + 8, m.dmPosition.y + 8};
            UINT x = 0, y = 0;
            HRESULT hr = fn(MonitorFromPoint(p, MONITOR_DEFAULTTONEAREST), 0, &x, &y);
            FreeLibrary(shcore);
            if (SUCCEEDED(hr) && x) return (int)x;
            return 0;
        }
        FreeLibrary(shcore);
    }
    HDC dc = GetDC(0);
    int dpi = dc ? GetDeviceCaps(dc, LOGPIXELSX) : 0;
    if (dc) ReleaseDC(0, dc);
    return dpi;
}

std::string registryReport() {
    std::string s;
    const char* key = "Software\\MicroProse\\Magic: The Gathering";
    HKEY h = 0;
    if (RegOpenKeyExA(HKEY_CURRENT_USER, key, 0, KEY_QUERY_VALUE | KEY_ENUMERATE_SUB_KEYS,
                      &h) == ERROR_SUCCESS) {
        s += "  HKCU " + std::string(key) + " : present (the game made it)\n";
        char name[256];
        for (DWORD i = 0;; ++i) {
            DWORD n = sizeof(name);
            if (RegEnumKeyExA(h, i, name, &n, 0, 0, 0, 0) != ERROR_SUCCESS) break;
            s += "    subkey: " + std::string(name) + "\n";
        }
        char buf[128];
        DWORD type = 0, n = sizeof(buf);
        if (RegQueryValueExA(h, "Manalink", 0, &type, (LPBYTE)buf, &n) == ERROR_SUCCESS &&
            type == REG_SZ)
            s += "    Manalink = \"" + std::string(buf, n && buf[n-1] == 0 ? n - 1 : n) +
                 "\"  (\"on\" is removed at launch)\n";
        else
            s += "    Manalink : absent (correct)\n";
        RegCloseKey(h);
    } else {
        s += "  HKCU " + std::string(key) + " : absent (normal before first play)\n";
    }
    // Read-only presence check only. We never write HKLM and never need it.
    HKEY lm = 0;
    bool lmPresent = RegOpenKeyExA(HKEY_LOCAL_MACHINE, key, 0,
                                   KEY_QUERY_VALUE | KEY_WOW64_32KEY, &lm) == ERROR_SUCCESS;
    if (lmPresent) RegCloseKey(lm);
    s += std::string("  HKLM (32-bit view) ") + key + " : " +
         (lmPresent ? "present (left over from an old install; not used, not touched)\n"
                    : "absent (expected; the fixes make it unnecessary)\n");
    return s;
}

int diagnose(const Options& o) {
    std::string out;
    char b[1024];
    out += "MTG Restoration diagnostics\n===========================\n";
    out += "MagicRestoration.exe " + std::string(versionString()) + "\n";
    out += "Launcher: " + exePath() + "\n";
    std::string dll = joinPath(g_home, "mtgfix.dll");
    std::string dllHash;
    if (fileExists(dll) && hashFile(dll, dllHash))
        std::snprintf(b, sizeof(b), "mtgfix.dll: %s  %lld bytes  sha256 %s\n", dll.c_str(),
                      fileSize(dll), dllHash.c_str());
    else
        std::snprintf(b, sizeof(b), "mtgfix.dll: MISSING (expected %s)\n", dll.c_str());
    out += b;
    out += "System: " + windowsVersionText();
    BOOL wow = FALSE;
    IsWow64Process(GetCurrentProcess(), &wow);
    out += wow ? ", 64-bit Windows, this launcher is 32-bit on purpose\n" : ", 32-bit Windows\n";
    MEMORYSTATUSEX ms;
    std::memset(&ms, 0, sizeof(ms));
    ms.dwLength = sizeof(ms);
    if (GlobalMemoryStatusEx(&ms)) {
        std::snprintf(b, sizeof(b), "Memory: %llu MB total, %llu MB free\n",
                      (unsigned long long)(ms.ullTotalPhys >> 20),
                      (unsigned long long)(ms.ullAvailPhys >> 20));
        out += b;
    }
    out += "Logs: " + logDir() + "\n";
    std::string compat = envVar("__COMPAT_LAYER");
    out += "__COMPAT_LAYER: " +
           (compat.empty() ? std::string("absent (good)\n")
                           : compat + "  (removed for the game)\n");

    out += "\nDisplays\n--------\n";
    std::vector<DisplayState> d = captureDisplays();
    for (size_t i = 0; i < d.size(); ++i) {
        int dpi = displayDpi(d[i].mode);
        FitResult fit = fitAspect((int)d[i].mode.dmPelsWidth, (int)d[i].mode.dmPelsHeight);
        std::snprintf(b, sizeof(b),
                      "  %s %s%s\n    %s, DPI %d (%d%%)\n"
                      "    1024x768 fits as %dx%d at (%d,%d), scale %.3f, integer scale %d (%dx%d)\n",
                      d[i].device.c_str(), d[i].friendly.c_str(),
                      d[i].primary ? "  [primary]" : "", modeText(d[i].mode).c_str(), dpi,
                      dpi ? dpi * 100 / 96 : 0, fit.rect.w, fit.rect.h, fit.rect.x,
                      fit.rect.y, fit.scale, fit.integerScale, fit.integerRect.w,
                      fit.integerRect.h);
        out += b;
    }

    out += "\nConfig (" + g_iniPath + ")\n-------\n";
    std::string iniText;
    out += readFileText(g_iniPath, iniText) ? iniText : "  (no config file; defaults in use)\n";
    if (!out.empty() && out.back() != '\n') out += "\n";

    std::string gameDir = findGameDir(o, false);
    out += "\nGame\n----\n";
    if (gameDir.empty()) {
        out += "  Not found. Looked in:\n";
        std::vector<std::string> c = gameCandidates(o);
        for (size_t i = 0; i < c.size(); ++i)
            if (!trim(c[i]).empty()) out += "    " + c[i] + "\n";
    } else {
        out += "  Folder: " + gameDir + "\n";
        std::snprintf(b, sizeof(b),
                      "  Path length %d, UIStrings.txt path %d of 128, ASCII %s, spaces %s, "
                      "SaveGame %s\n",
                      (int)gameDir.size(),
                      (int)joinPath(gameDir, "UIStrings.txt").size(),
                      isPrintableAscii(gameDir) ? "yes" : "NO",
                      containsSpace(gameDir) ? "yes" : "no",
                      dirExists(joinPath(gameDir, "SaveGame")) ? "present" : "missing");
        out += b;
        std::vector<FileCheck> files = checkFiles(gameDir);
        for (size_t i = 0; i < files.size(); ++i) {
            const FileCheck& f = files[i];
            std::snprintf(b, sizeof(b), "  %-16s %-8s %9lld bytes  %s\n", f.known->name,
                          !f.present ? "MISSING" : f.hashOk ? "ok" : "DIFFERS", f.size,
                          f.sha.empty() ? "-" : f.sha.c_str());
            out += b;
            if (f.present && !f.hashOk) {
                out += "                   expected " + std::to_string(f.known->size) +
                       " bytes  " + f.known->sha256 + "\n";
                if (iequals(f.known->name, "FaceMaker.exe") &&
                    isOctoberFaceMakerFixture(f.sha))
                    out += std::string("                   RECOGNISED: ") +
                           faceMakerFixtureWarning() + "\n";
            }
        }
        const char* extras[] = {"SaveGame", "CardArt", "DuelArt", "SPR1024", "Sound",
                                "DECKS", "ScreenNames", "FaceArt"};
        out += "  Folders:";
        for (size_t i = 0; i < sizeof(extras) / sizeof(extras[0]); ++i)
            out += std::string(" ") + extras[i] +
                   (dirExists(joinPath(gameDir, extras[i])) ? "" : "(MISSING)");
        out += "\n";
    }

    out += "\nRegistry (read only)\n--------------------\n" + registryReport();

    std::string path = joinPath(logDir(), "diagnostics.txt");
    FILE* f = std::fopen(path.c_str(), "wb");
    if (f) {
        for (size_t i = 0; i < out.size(); ++i) {
            if (out[i] == '\n' && (i == 0 || out[i-1] != '\r')) std::fputc('\r', f);
            std::fputc(out[i], f);
        }
        std::fclose(f);
    }
    say("\n" + out + "\nSaved to " + path + "\n");
    logInfo("diagnostics written to %s", path.c_str());
    return gameDir.empty() ? 1 : 0;
}

// ---------------------------------------------------------------- shortcuts --
bool makeShortcut(const std::string& linkPath, const std::string& args,
                  const std::string& iconExe, const std::string& description) {
    IShellLinkA* link = 0;
    HRESULT hr = CoCreateInstance(CLSID_ShellLink, 0, CLSCTX_INPROC_SERVER, IID_IShellLinkA,
                                  (void**)&link);
    if (FAILED(hr) || !link) { logWarn("shortcut: CoCreateInstance failed 0x%08lx", (unsigned long)hr); return false; }
    link->SetPath(exePath().c_str());
    link->SetArguments(args.c_str());
    link->SetWorkingDirectory(g_home.c_str());
    link->SetDescription(description.c_str());
    link->SetShowCmd(SW_SHOWNORMAL);
    if (!iconExe.empty() && fileExists(iconExe)) link->SetIconLocation(iconExe.c_str(), 0);
    IPersistFile* persist = 0;
    bool ok = false;
    if (SUCCEEDED(link->QueryInterface(IID_IPersistFile, (void**)&persist)) && persist) {
        wchar_t wide[MAX_PATH * 2];
        if (MultiByteToWideChar(CP_ACP, 0, linkPath.c_str(), -1, wide,
                                (int)(sizeof(wide) / sizeof(wide[0]))))
            ok = SUCCEEDED(persist->Save(wide, TRUE));
        persist->Release();
    }
    link->Release();
    logInfo("shortcut %s -> %s %s : %s", linkPath.c_str(), exePath().c_str(), args.c_str(),
            ok ? "created" : "FAILED");
    return ok;
}

int setupShortcuts(const Options& o, const std::string& mode) {
    std::string gameDir = findGameDir(o, !o.yes);
    char desktop[MAX_PATH];
    if (FAILED(SHGetFolderPathA(0, CSIDL_DESKTOPDIRECTORY, 0, SHGFP_TYPE_CURRENT, desktop))) {
        say("Windows would not tell me where your Desktop is.\n");
        return 1;
    }
    HRESULT hr = CoInitializeEx(0, COINIT_APARTMENTTHREADED);
    // --yes in the shortcut: double-click and play. Warnings still go to
    // the log and still print; they just do not stop him with a question.
    struct Item { const char* file; const char* target; const char* icon; const char* desc; };
    const Item items[] = {
        {"Shandalar.lnk", "campaign", "shandalar.exe",
         "Magic: The Gathering - Shandalar campaign (restoration)"},
        {"Magic Duel.lnk", "duel", "magic.exe",
         "Magic: The Gathering - duel and shell (restoration)"},
        {"Magic Deck Builder.lnk", "deck", "DECK.EXE",
         "Magic: The Gathering - deck builder (restoration)"},
    };
    int made = 0;
    for (size_t i = 0; i < sizeof(items) / sizeof(items[0]); ++i) {
        // Deliberately NO --mode: a baked-in mode silently overrides
        // mtg-restoration.ini forever, so changing the mode in the menu or
        // the ini would appear to do nothing from the shortcut. The ini
        // (current mode: see `mode`, already saved there by the menu) rules.
        (void)mode;
        std::string args = std::string(items[i].target) + " --yes";
        std::string icon = gameDir.empty() ? std::string() : joinPath(gameDir, items[i].icon);
        std::string path = joinPath(desktop, items[i].file);
        if (makeShortcut(path, args, icon, items[i].desc)) {
            ++made;
            say("  " + path + "\n");
        }
    }
    if (SUCCEEDED(hr)) CoUninitialize();
    say(made ? "Desktop shortcuts are ready. Double-click Shandalar and play.\n"
             : "No shortcuts could be created; see the log.\n");
    return made ? 0 : 1;
}

// ------------------------------------------------------- disc installing --
// The install-from-disc flow lives in its own header (disc_install.hpp):
// catalog, drive scan, one-pass verified extraction. Included here, after
// checkFiles and iniWriteValue exist, because it builds on both.
#include "disc_install.hpp"

// ---------------------------------------------------------------------- run --
const char* crashMeaning(DWORD code) {
    switch (code) {
        case 0xC0000005: return "it tried to use memory that was not there (access violation)";
        case 0xC0000094: return "it divided by zero - the known FaceMaker display-size crash";
        case 0xC00000FD: return "it ran out of stack";
        case 0xC0000135: return "a library it needs could not be found";
        case 0xC0000139: return "a library it needs is the wrong version";
        case 0xC0000142: return "a library refused to start up";
        case 0xC0000022: return "Windows denied it access to something";
        case 0x80000003: return "it hit a breakpoint";
        case 0xE06D7363: return "an unhandled C++ exception escaped";
        default: return 0;
    }
}

int runTarget(const Target& t, const Options& o, const std::string& mode) {
    std::string gameDir = findGameDir(o, !o.yes);
    if (gameDir.empty() && !o.yes &&
        askYesNo("\nI could not find the game. Install it from the original\n"
                 "Duels of the Planeswalkers disc instead?", false)) {
        if (runInstall(o) == 0) gameDir = findGameDir(o, false);
    }
    if (gameDir.empty()) {
        say("\nI could not find the game. Put this program next to the game, set "
            "[game] path= in\n" + g_iniPath +
            ",\nor start it with:  MagicRestoration.exe campaign --game \"C:\\Magic\\Program\"\n"
            "or install from the disc:  MagicRestoration.exe --install\n");
        logError("game folder not found");
        return 1;
    }
    if (!iequals(g_ini.get("game", "path"), gameDir)) iniWriteValue("game", "path", gameDir);

    std::string dll = joinPath(g_home, "mtgfix.dll");
    if (!fileExists(dll)) {
        say("\nmtgfix.dll is missing from " + g_home +
            ".\nIt has to sit next to MagicRestoration.exe - it is the half that actually "
            "fixes the game.\n");
        logError("mtgfix.dll missing at %s", dll.c_str());
        return 1;
    }
    if (!preflight(gameDir, t, o)) { logInfo("launch cancelled at preflight"); return 1; }
    clearManalink();

    std::vector<std::pair<std::string, std::string> > set;
    set.push_back(std::make_pair(std::string("MTGFIX_LOG_DIR"), logDir()));
    set.push_back(std::make_pair(std::string("MTGFIX_MODE"), mode));
    set.push_back(std::make_pair(std::string("MTGFIX_GAME_DIR"), gameDir));
    set.push_back(std::make_pair(std::string("MTGFIX_DLL"), dll));
    set.push_back(std::make_pair(std::string("MTGFIX_VERBOSE"), std::string(o.verbose ? "1" : "0")));
    set.push_back(std::make_pair(std::string("MTGFIX_INI"), g_iniPath));
    set.push_back(std::make_pair(std::string("MTGFIX_VERSION"), std::string(versionString())));
    std::string cardart = g_ini.get("debug", "cardart", "both");
    if (!cardart.empty())
        set.push_back(std::make_pair(std::string("MTGFIX_CARDART"), cardart));
    std::vector<std::string> drop;
    drop.push_back("__COMPAT_LAYER");
    drop.push_back("__COMPAT_TEXT");
    if (!envVar("__COMPAT_LAYER").empty())
        logWarn("__COMPAT_LAYER=%s was set; removed for the game (the proven "
                "configuration has no compatibility shims)",
                envVar("__COMPAT_LAYER").c_str());
    std::vector<char> env = buildEnvironmentBlock(set, drop);

    std::vector<DisplayState> before = captureDisplays();
    for (size_t i = 0; i < before.size(); ++i)
        logInfo("display before: %s %s%s", before[i].device.c_str(),
                modeText(before[i].mode).c_str(), before[i].primary ? " [primary]" : "");
    if (mode == "fullscreen") requestAspectScaling();
    else logInfo("display scaling: not touched in %s mode", mode.c_str());

    std::string exe = joinPath(gameDir, t.exe);
    say("\nStarting " + std::string(t.label) + " (" + mode + ")...\n");
    logInfo("launch: target=%s exe=%s args=\"%s\" cwd=%s mode=%s wait=%d", t.key, exe.c_str(),
            t.args, gameDir.c_str(), mode.c_str(), o.wait ? 1 : 0);

    PROCESS_INFORMATION pi;
    std::string err;
    InjectInfo info;
    // We wait ourselves rather than inside launchInjected, so the display
    // restore happens on every path out of here, including a crash.
    if (!launchInjected(exe, t.args, gameDir, dll, env.data(), false, &pi, &err, 0, &info)) {
        say("\nThe game could not be started.\n  " + err +
            "\nDetails: " + joinPath(logDir(), "MagicRestoration.log") + "\n");
        restoreDisplays(before);
        return 1;
    }
    logInfo("game running: pid=%lu base=0x%08lx imports=%d", (unsigned long)pi.dwProcessId,
            (unsigned long)info.imageBase, info.originalDescriptors);

    if (!o.wait) {
        say("The game is running. This window is not waiting for it, so it cannot put "
            "your screen back afterwards.\n");
        logWarn("--no-wait: display will not be restored by us");
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
        return 0;
    }

    DWORD started = GetTickCount();
    // Every way the game can end lands here identically: clean close, crash,
    // Task Manager kill, harness kill-test. A killed process is a signalled
    // handle with whatever exit code the killer chose, and the restore below
    // runs BEFORE the code is interpreted, so no exit code - expected,
    // crash, or 1-from-TerminateProcess - can skip putting the desktop back.
    // (The one thing this cannot survive is the LAUNCHER itself being
    // killed; the harness records the displays too and is the second line,
    // and the game's mode switch is never written to the registry, so a
    // sign-out always recovers the saved desktop.)
    DWORD waited = WaitForSingleObject(pi.hProcess, INFINITE);
    if (waited != WAIT_OBJECT_0)
        logWarn("waiting for the game returned %lu (error %lu); restoring the "
                "display anyway", (unsigned long)waited,
                (unsigned long)GetLastError());
    DWORD code = 0;
    if (!GetExitCodeProcess(pi.hProcess, &code)) {
        logWarn("could not read the game's exit code (error %lu)",
                (unsigned long)GetLastError());
        code = 0xFFFFFFFF;
    }
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    DWORD seconds = (GetTickCount() - started) / 1000;
    restoreDisplays(before);
    logInfo("%s exited: code %lu (0x%08lx) after %lu s", t.exe, (unsigned long)code,
            (unsigned long)code, (unsigned long)seconds);

    // 1 is magic.exe's normal close. 0 is normal for the campaign and for a
    // single-instance handoff - and also what the unfixed startup gate returns
    // when it exits before drawing anything, which is why a very fast 0 gets
    // a hint instead of a cheerful silence.
    if (code == 1 || code == 0) {
        if (seconds < 3)
            say("\nThe game closed again almost immediately (exit code " +
                std::to_string(code) + ").\nThat is what the original does when its 1997 "
                "startup check fails, so a fix probably\ndid not apply. The log says which "
                "one: " + logDir() + "\nRun  MagicRestoration.exe --diagnose  and send "
                "diagnostics.txt plus the logs.\n");
        else
            say("\nThanks for playing.\n");
        return seconds < 3 ? 3 : 0;
    }
    const char* meaning = crashMeaning(code);
    char b[512];
    std::snprintf(b, sizeof(b), "0x%08lX", (unsigned long)code);
    say("\nThe game ended abnormally (code " + std::string(b) + ")" +
        (meaning ? std::string(": ") + meaning : std::string()) +
        ".\nYour screen has been put back. Nothing in your game folder was changed by us.\n"
        "The logs in " + logDir() + " say exactly how far it got - send those plus\n"
        "MagicRestoration.exe --diagnose output if you want it looked at.\n");
    return 3;
}

// --------------------------------------------------------------------- menu --
void printHelp() {
    say("MagicRestoration.exe " + std::string(versionString()) + "\n\n"
        "  MagicRestoration.exe                  menu\n"
        "  MagicRestoration.exe duel             Magic: The Gathering shell and duels\n"
        "  MagicRestoration.exe campaign         Shandalar\n"
        "  MagicRestoration.exe deck             deck builder\n\n"
        "  --game \"C:\\Magic\\Program\"   where the game is (remembered afterwards)\n"
        "  --mode fullscreen|windowed|native\n"
        "        fullscreen  the game switches to 1024x768 as it always did, with\n"
        "                    aspect-ratio scaling requested and your desktop restored\n"
        "                    afterwards, whatever happens\n"
        "        windowed    no mode switch; the game is told 1024x768 and centred\n"
        "        native      leave the display completely alone\n"
        "  --wait / --no-wait   wait for the game (default) so the screen can be restored\n"
        "  --yes                never ask a question (what the shortcuts use)\n"
        "  --diagnose           write logs\\diagnostics.txt and print it\n"
        "  --setup-shortcut     put Shandalar, Magic Duel and Deck Builder on the Desktop\n"
        "  --install            install the game from the original disc\n"
        "  --uninstall-game     remove a game install made from the disc\n"
        "                       (this is what Settings > Apps runs)\n"
        "  --help               this\n\n"
        "Config: mtg-restoration.ini next to this program. Logs: the logs folder.\n"
        "Your game files are never modified and no administrator rights are needed.\n"
        "The only registry write anywhere is the disc installer's standard uninstall\n"
        "entry under your own account, so the game can be removed from Settings.\n");
}

std::string chooseMode(std::string mode) {
    say("\nDisplay mode (currently " + mode + ")\n"
        "  1  Fullscreen - the game switches to 1024x768, your desktop comes back after\n"
        "  2  Windowed   - no mode switch, 1024x768 window in the middle of the screen\n"
        "  3  Native     - leave the display completely alone\n"
        "  Enter to keep " + mode + "\n> ");
    std::string a = readLine();
    if (a == "1") mode = "fullscreen";
    else if (a == "2") mode = "windowed";
    else if (a == "3") mode = "native";
    else if (isDisplayMode(a)) mode = normaliseDisplayMode(a);
    else return mode;
    iniWriteValue("display", "mode", mode);
    say("Display mode is now " + mode + ".\n");
    return mode;
}

int menu(Options& o, std::string mode) {
    for (;;) {
        std::string gameDir = findGameDir(o, false);
        say("\n  Magic: The Gathering - Restoration   " + std::string(versionString()) + "\n"
            "  ---------------------------------------------------------------\n"
            "  Game:    " + (gameDir.empty() ? std::string("(not found yet - pick a game and I will ask)") : gameDir) + "\n"
            "  Display: " + mode + "\n\n"
            "    1  Duel\n"
            "    2  Campaign (Shandalar)\n"
            "    3  Deck Builder\n"
            "    4  Display mode\n"
            "    5  Diagnostics\n"
            "    6  Put shortcuts on my Desktop\n"
            "    7  Install the game from the original disc\n"
            "    Q  Quit\n\n> ");
        std::string a = toLower(readLine());
        if (a.empty()) continue;
        if (a == "q" || a == "quit" || a == "0" || a == "exit") return 0;
        if (a == "1" || a == "duel") return runTarget(kTargets[0], o, mode);
        if (a == "2" || a == "campaign" || a == "shandalar") return runTarget(kTargets[1], o, mode);
        if (a == "3" || a == "deck") return runTarget(kTargets[2], o, mode);
        if (a == "4" || a == "mode") { mode = chooseMode(mode); continue; }
        if (a == "5" || a == "diagnose") { diagnose(o); continue; }
        if (a == "6" || a == "shortcuts") { setupShortcuts(o, mode); continue; }
        if (a == "7" || a == "install") { runInstall(o); continue; }
        say("Please pick one of the numbered choices, or Q.\n");
    }
}

bool parseArgs(int argc, char** argv, Options& o, std::string& problem) {
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        std::string low = toLower(a);
        std::string inlineValue;
        size_t eq = low.find('=');
        if (low.rfind("--", 0) == 0 && eq != std::string::npos) {
            inlineValue = a.substr(eq + 1);
            low = low.substr(0, eq);
        }
        // --flag value and --flag=value both work; shortcuts and humans differ.
        if (low == "--help" || low == "-h" || low == "/?" || low == "-?") o.help = true;
        else if (low == "--wait") o.wait = true;
        else if (low == "--no-wait" || low == "--nowait") o.wait = false;
        else if (low == "--yes" || low == "-y" || low == "--no-prompt") o.yes = true;
        else if (low == "--diagnose" || low == "--diagnostics") o.diagnose = true;
        else if (low == "--setup-shortcut" || low == "--setup-shortcuts") o.setupShortcut = true;
        else if (low == "--install") o.install = true;
        else if (low == "--uninstall-game") o.uninstallGame = true;
        else if (low == "--uninstall-game-now") {
            if (!inlineValue.empty()) o.uninstallNowRoot = inlineValue;
            else if (i + 1 < argc) o.uninstallNowRoot = argv[++i];
            else { problem = "--uninstall-game-now needs the install folder"; return false; }
        }
        else if (low == "--verbose") o.verbose = true;
        else if (low == "--quiet") o.verbose = false;
        else if (low == "--game" || low == "--path") {
            if (!inlineValue.empty()) o.gameArg = inlineValue;
            else if (i + 1 < argc) o.gameArg = argv[++i];
            else { problem = "--game needs a folder"; return false; }
        } else if (low == "--mode") {
            if (!inlineValue.empty()) o.modeArg = inlineValue;
            else if (i + 1 < argc) o.modeArg = argv[++i];
            else { problem = "--mode needs fullscreen, windowed or native"; return false; }
            if (!isDisplayMode(normaliseDisplayMode(o.modeArg, ""))) {
                problem = "\"" + o.modeArg + "\" is not a display mode "
                          "(fullscreen, windowed or native)";
                return false;
            }
        } else if (!a.empty() && a[0] == '-') {
            problem = "I do not know the option " + a;
            return false;
        } else if (findTarget(a)) {
            if (!o.target.empty()) { problem = "pick one game at a time"; return false; }
            o.target = findTarget(a)->key;
        } else {
            problem = "\"" + a + "\" is not duel, campaign or deck";
            return false;
        }
    }
    return true;
}

}  // namespace

int main(int argc, char** argv) {
    makeDpiAware();
    SetConsoleTitleA("Magic: The Gathering - Restoration");
    g_home = exeDir();
    g_iniPath = joinPath(g_home, "mtg-restoration.ini");
    g_ini = iniLoadFile(g_iniPath);

    std::string logs = g_ini.get("debug", "log_dir");
    if (logs.empty()) logs = joinPath(g_home, "logs");
    logInit(logs, baseName(exePath()));

    Options o;
    o.verbose = g_ini.getBool("debug", "verbose", true);
    std::string problem;
    std::string commandLine;
    for (int i = 0; i < argc; ++i) commandLine += std::string(i ? " " : "") + argv[i];
    logInfo("=== MagicRestoration %s | %s | %s", versionString(),
            windowsVersionText().c_str(), commandLine.c_str());

    if (!parseArgs(argc, argv, o, problem)) {
        say("\n" + problem + ".\n\n");
        logError("bad command line: %s", problem.c_str());
        printHelp();
        return 1;
    }
    g_logVerbose = o.verbose ? 1 : 0;
    if (o.help) { printHelp(); return 0; }

    std::string mode = normaliseDisplayMode(
        o.modeArg.empty() ? g_ini.get("display", "mode", "fullscreen") : o.modeArg);
    logInfo("mode=%s (from %s) wait=%d yes=%d", mode.c_str(),
            o.modeArg.empty() ? "config" : "command line", o.wait ? 1 : 0, o.yes ? 1 : 0);

    int rc;
    if (o.diagnose) rc = diagnose(o);
    else if (o.setupShortcut) rc = setupShortcuts(o, mode);
    else if (!o.uninstallNowRoot.empty()) rc = runUninstallGameNow(o.uninstallNowRoot);
    else if (o.uninstallGame) rc = runUninstallGame();
    else if (o.install) { rc = runInstall(o); if (rc == 0) rc = menu(o, mode); }
    else if (!o.target.empty()) rc = runTarget(*findTarget(o.target), o, mode);
    else if (isUninstallerInvocation()) rc = runUninstallGame();
    else rc = menu(o, mode);
    logInfo("=== launcher exiting with %d", rc);
    return rc;
}
