// disc_install.hpp - install the game from the original disc.
//
// The game was never sold digitally: the disc is the only way anyone gets
// it, so a restoration that cannot install from the disc is a restoration
// nobody can use. This is that missing half. It copies the game from the
// player's own Duels of the Planeswalkers v3.0 disc into a short folder
// (C:\Magic by default), checking every file's SHA-256 as it is produced.
// It writes exactly one thing to the registry: the standard per-user
// uninstall entry further down this file, so the install shows in
// Settings > Apps like any installed program. The launcher's in-memory
// fixes already cover the gates the 1998 installer used the registry for
// (research/REGISTRY-INSTALL.md 0.1/2.2), so nothing else is needed.
//
// The disc knowledge - the file catalog, the cabinet span table, the
// inflate reader, the drive-scan shape - comes from the project's research
// code, whose generator decompressed and hash-checked every span against
// the verified install before emitting it, and whose extractor produced a
// verified 1,365-file install from the physical disc. What is new here is
// only the driver: one pass, hash as you go, no receipts, no re-reads.
//
// Included by launcher.cpp after checkFiles/iniWriteValue; uses the
// launcher's say/readLine/askYesNo and common.hpp's helpers unqualified,
// like the rest of the launcher body.
#pragma once

#include "disc_catalog.hpp"
#include "disc_inflate.hpp"

// The catalog lives in namespace mtg; launcher.cpp's using-directive predates
// this header, so name the pieces explicitly.
using mtg::DiscFile;
using mtg::kDiscFiles;
using mtg::kDiscFileCount;
using mtg::kDiscCabinetSize;
using mtg::kDiscCabinetSha256;

// ------------------------------------------------------------ small tools --
inline std::string discWinPath(const std::string& rel) {
    std::string s = rel;
    for (size_t i = 0; i < s.size(); ++i) if (s[i] == '/') s[i] = '\\';
    return s;
}

inline bool ensureDirDeep(const std::string& dir) {
    if (dir.empty() || dirExists(dir)) return true;
    // Create each missing component in turn ("C:\Magic\Program\Sound").
    std::string cur;
    size_t i = 0;
    if (dir.size() >= 2 && dir[1] == ':') { cur = dir.substr(0, 2); i = 2; }
    for (; i <= dir.size(); ++i) {
        if (i == dir.size() || dir[i] == '\\' || dir[i] == '/') {
            if (!cur.empty() && !dirExists(cur)) {
                if (!CreateDirectoryA(cur.c_str(), 0) && !dirExists(cur)) return false;
            }
            if (i < dir.size()) cur += '\\';
        } else {
            cur += dir[i];
        }
    }
    return dirExists(dir);
}

inline bool deleteTree(const std::string& dir) {
    WIN32_FIND_DATAA fd;
    HANDLE h = FindFirstFileA((dir + "\\*").c_str(), &fd);
    if (h != INVALID_HANDLE_VALUE) {
        do {
            std::string name = fd.cFileName;
            if (name == "." || name == "..") continue;
            std::string p = dir + "\\" + name;
            SetFileAttributesA(p.c_str(), FILE_ATTRIBUTE_NORMAL);
            if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
                if (!deleteTree(p)) { FindClose(h); return false; }
            } else if (!DeleteFileA(p.c_str())) {
                FindClose(h); return false;
            }
        } while (FindNextFileA(h, &fd));
        FindClose(h);
    }
    SetFileAttributesA(dir.c_str(), FILE_ATTRIBUTE_NORMAL);
    return RemoveDirectoryA(dir.c_str()) != 0;
}

// ------------------------------------------------------------- disc scan --
enum class DiscState { noDrive, empty, wrongDisc, unreadable, ready };
struct DiscScan { DiscState state; std::string drive; };  // drive: "D:\"

inline DiscState probeDisc(const std::string& root) {
    DWORD serial = 0;
    if (!GetVolumeInformationA(root.c_str(), 0, 0, &serial, 0, 0, 0, 0)) {
        DWORD e = GetLastError();
        return (e == ERROR_NOT_READY || e == ERROR_NO_MEDIA_IN_DRIVE)
                   ? DiscState::empty : DiscState::unreadable;
    }
    // Two small files measured on the supported disc: instant identity,
    // without reading the 107 MB cabinet yet (research play_disc.hpp).
    struct Marker { const char* rel; long long bytes; const char* sha256; };
    static const Marker kMarkers[] = {
        {"AUTORUN.INF",     90,    "53540966a53910a44d9daab2bbd6fec32aa8dd15436964a468968b37a818c415"},
        {"Setup\\setup.ins", 66280, "e3f186b96a0188cb3437448b3a47fd2a4dfc136a7a6f07aa226ba172382e8e29"},
    };
    for (size_t i = 0; i < sizeof(kMarkers) / sizeof(kMarkers[0]); ++i) {
        std::string p = root + kMarkers[i].rel;
        if (!fileExists(p)) return DiscState::wrongDisc;
        if (fileSize(p) != kMarkers[i].bytes) return DiscState::wrongDisc;
        std::string hex;
        if (!hashFile(p, hex)) return DiscState::unreadable;
        if (!iequals(hex, kMarkers[i].sha256)) return DiscState::wrongDisc;
    }
    return DiscState::ready;
}

inline DiscScan scanDisc() {
    DWORD prevMode = 0;
    SetThreadErrorMode(SEM_FAILCRITICALERRORS, &prevMode);
    DiscScan best; best.state = DiscState::noDrive;
    DWORD mask = GetLogicalDrives();
    for (int i = 0; i < 26; ++i) {
        if (!(mask & (1u << i))) continue;
        std::string root = std::string(1, (char)('A' + i)) + ":\\";
        if (GetDriveTypeA(root.c_str()) != DRIVE_CDROM) continue;
        DiscState s = probeDisc(root);
        if (s == DiscState::ready) {
            SetThreadErrorMode(prevMode, 0);
            DiscScan out; out.state = s; out.drive = root;
            return out;
        }
        // Strongest signal wins: an unreadable disc tells the player more
        // than a wrong one, a wrong one more than an empty drive.
        if (s == DiscState::unreadable ||
            (s == DiscState::wrongDisc && best.state != DiscState::unreadable) ||
            best.state == DiscState::noDrive)
            best.state = s;
    }
    SetThreadErrorMode(prevMode, 0);
    return best;
}

// ------------------------------------------------------------ file moves --
// Stream-copy one loose disc file, hashing as it goes. False on any read,
// write or size problem; the caller names the file.
inline bool copyLooseFile(const std::string& src, const std::string& dst,
                          const DiscFile& e, std::string& err) {
    FILE* in = std::fopen(src.c_str(), "rb");
    if (!in) { err = "could not be opened on the disc"; return false; }
    FILE* out = std::fopen(dst.c_str(), "wb");
    if (!out) { std::fclose(in); err = "could not be created on the hard drive"; return false; }
    Sha256 sha;
    // 64 KiB, NOT 1 MiB: this helper inlines into runInstall, and a 1 MiB
    // stack array there pushed runInstall's frame past the main thread's
    // 1 MiB stack reserve - the process died in runInstall's prologue,
    // before its first log line, the instant the menu picked Install
    // (verified in the shipped binary's disassembly, 2026-12-23). Keep
    // every stack buffer in this header small; stream through vectors
    // (heap) for anything big.
    uint8_t buf[64 << 10];
    uint64_t done = 0;
    bool ok = true;
    for (;;) {
        size_t n = std::fread(buf, 1, sizeof(buf), in);
        if (n > 0) {
            sha.update(buf, n);
            if (std::fwrite(buf, 1, n, out) != n) { err = "the hard drive would not take the data (is it full?)"; ok = false; break; }
            done += n;
        }
        if (n < sizeof(buf)) {
            if (std::ferror(in)) { err = "could not be read from the disc"; ok = false; }
            break;
        }
    }
    std::fclose(in);
    if (std::fclose(out) != 0 && ok) { err = "could not be finished on the hard drive"; ok = false; }
    if (ok && done != e.bytes) { err = "is a different size than the catalogue says"; ok = false; }
    if (ok && !iequals(sha.finishHex(), e.sha256)) { err = "does not match the catalogue checksum"; ok = false; }
    return ok;
}

// ------------------------------------------------------- uninstall entry --
// A copy of this program sits next to the installed game as Uninstall.exe,
// and one per-user registry key points Settings > Apps at it. Per-user
// (HKCU) means no administrator rights, and the key lives under the
// player's own account like the rest of the product's footprint. The entry
// covers only installs this launcher made; a game folder the player
// installed some other way is never registered (and never deleted).
inline const char* kUninstallKeyPath =
    "Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\MagicRestorationGame";

inline std::string uninstallStringFor(const std::string& root) {
    return "\"" + joinPath(root, "Uninstall.exe") + "\" --uninstall-game";
}

inline bool isUninstallerName(const std::string& exeFileName) {
    return iequals(stripExtension(baseName(exeFileName)), "Uninstall");
}

// True when this process is the copy installed as Uninstall.exe, however
// it was started (Settings runs it with --uninstall-game; a double-click
// runs it bare, and should still offer the uninstall, not the menu).
inline bool isUninstallerInvocation() { return isUninstallerName(exePath()); }

inline void regSetString(HKEY k, const char* name, const std::string& v) {
    RegSetValueExA(k, name, 0, REG_SZ, (const BYTE*)v.c_str(),
                   (DWORD)v.size() + 1);
}
inline void regSetDword(HKEY k, const char* name, DWORD v) {
    RegSetValueExA(k, name, 0, REG_DWORD, (const BYTE*)&v, sizeof(v));
}

// Copy this program next to the game and (re)write the Settings entry.
// Idempotent: re-running an install refreshes both. False on failure; the
// install itself still counts, the entry is a courtesy.
inline bool registerUninstallEntry(const std::string& root,
                                   const std::string& programDir) {
    std::string un = joinPath(root, "Uninstall.exe");
    if (!iequals(exePath(), un)) {
        if (!CopyFileA(exePath().c_str(), un.c_str(), FALSE)) {
            logError("install: could not place the uninstaller at %s",
                     un.c_str());
            return false;
        }
    }
    HKEY k = 0;
    if (RegCreateKeyExA(HKEY_CURRENT_USER, kUninstallKeyPath, 0, 0, 0,
                        KEY_WRITE, 0, &k, 0) != ERROR_SUCCESS) {
        logError("install: could not open the uninstall registry key");
        return false;
    }
    unsigned long long total = 0;
    for (size_t i = 0; i < kDiscFileCount; ++i) total += kDiscFiles[i].bytes;
    regSetString(k, "DisplayName", "Magic: The Gathering (1997)");
    regSetString(k, "Publisher", "MicroProse");
    regSetString(k, "DisplayVersion", "3.0");
    regSetString(k, "InstallLocation", root);
    // Remember where the mod itself lives, so the uninstaller can offer
    // to remove it too. Registration only ever runs from the launcher in
    // the mod folder, so this program's folder is the mod folder.
    std::string modDir = dirName(exePath());
    if (!modDir.empty() && !iequals(modDir, root))
        regSetString(k, "ModFolder", modDir);
    regSetString(k, "UninstallString", uninstallStringFor(root));
    regSetString(k, "DisplayIcon", joinPath(programDir, "magic.exe") + ",0");
    regSetDword(k, "NoModify", 1);
    regSetDword(k, "NoRepair", 1);
    regSetDword(k, "EstimatedSize", (DWORD)(total / 1024));
    RegCloseKey(k);
    logInfo("install: uninstall entry registered for %s", root.c_str());
    return true;
}

inline void removeUninstallEntry() {
    RegDeleteTreeA(HKEY_CURRENT_USER, kUninstallKeyPath);
}

// The Settings > Apps uninstall: confirm, drop the entry, then hand the
// folder deletion to a built-in Windows command (cmd.exe) that waits for
// this process to exit and removes the tree. This exe lives inside the
// folder being deleted and a running program cannot delete itself; an
// earlier design handed the job to a temporary copy of this program in
// %TEMP%, and Windows refused to start it - a just-copied unsigned exe in
// the temp folder is exactly what prevalence-based antivirus rules block
// (seen on real hardware, 2026-12-23: the copy was intact on disk and
// CreateProcess still failed). Spawning no new executable avoids that.
inline int runUninstallGame() {
    std::string root;
    std::string modDir;
    HKEY k = 0;
    if (RegOpenKeyExA(HKEY_CURRENT_USER, kUninstallKeyPath, 0, KEY_READ,
                      &k) == ERROR_SUCCESS) {
        std::vector<char> buf(1024, 0);
        DWORD type = 0, cb = (DWORD)buf.size() - 1;
        if (RegQueryValueExA(k, "InstallLocation", 0, &type,
                             (BYTE*)buf.data(), &cb) == ERROR_SUCCESS &&
            type == REG_SZ)
            root = buf.data();
        cb = (DWORD)buf.size() - 1;
        if (RegQueryValueExA(k, "ModFolder", 0, &type, (BYTE*)buf.data(),
                             &cb) == ERROR_SUCCESS &&
            type == REG_SZ)
            modDir = buf.data();
        RegCloseKey(k);
    }
    if (root.empty()) root = exeDir();
    root = stripTrailingSep(root);
    std::string programDir = joinPath(root, "Program");
    logInfo("uninstall: root=%s", root.c_str());
    say("\nUninstall the game\n"
        "------------------\n");
    if (!dirExists(programDir)) {
        say("The game folder at " + root + " is already gone, so there is\n"
            "nothing to delete. The Settings entry has been removed.\n");
        removeUninstallEntry();
        return 0;
    }
    if (!fileExists(joinPath(programDir, "magic.exe")) &&
        !fileExists(joinPath(programDir, "shandalar.exe"))) {
        say(root + " does not look like a game install (no game programs\n"
            "in its Program folder), so nothing was deleted and the\n"
            "Settings entry was left as it is.\n");
        logError("uninstall: %s does not look like an install; refused",
                 root.c_str());
        return 1;
    }
    say("This removes the game installed at " + root + ", including any\n"
        "saved games stored inside that folder.\n");
    if (!askYesNo("Remove the game at " + root + "?", false)) {
        say("Nothing was removed.\n");
        return 0;
    }
    // Offer to take the mod folder too, when registration recorded one,
    // it is genuinely the mod (the launcher is in it), and it is not
    // inside the game tree that is about to be deleted anyway.
    bool removeMod = false;
    if (!modDir.empty()) {
        modDir = stripTrailingSep(modDir);
        bool insideGame = iequals(modDir, root) ||
                          (modDir.size() > root.size() &&
                           iequals(modDir.substr(0, root.size()), root) &&
                           modDir[root.size()] == '\\');
        if (!insideGame &&
            fileExists(joinPath(modDir, "MagicRestoration.exe"))) {
            say("\nThe mod itself is at " + modDir + ".\n");
            removeMod = askYesNo(
                "Also remove the mod folder? You can download the mod "
                "again at any time.",
                false);
        }
    }
    removeUninstallEntry();
    // The folder paths travel in environment variables, so the command
    // line needs no quoting of them at all.
    SetEnvironmentVariableA("MTG_UNINSTALL_ROOT", root.c_str());
    if (removeMod)
        SetEnvironmentVariableA("MTG_UNINSTALL_MOD", modDir.c_str());
    char sysDir[MAX_PATH];
    UINT sn = GetSystemDirectoryA(sysDir, MAX_PATH);
    std::string cmdExe = (sn > 0 && sn < MAX_PATH)
                             ? std::string(sysDir) + "\\cmd.exe"
                             : "cmd.exe";
    std::string doneMsg = removeMod
                              ? "The game and the mod folder have been "
                                "removed."
                              : "The game has been uninstalled.";
    std::string script =
        "\"" + cmdExe + "\" /c title Uninstalling Magic: The Gathering "
        "(1997) & ping -n 4 127.0.0.1 >nul & rmdir /s /q "
        "\"%MTG_UNINSTALL_ROOT%\" & if defined MTG_UNINSTALL_MOD "
        "rmdir /s /q \"%MTG_UNINSTALL_MOD%\" & if exist "
        "\"%MTG_UNINSTALL_ROOT%\" "
        "(echo Some files could not be removed. Close the game if it is "
        "running, then delete the folder by hand.) else (echo " +
        doneMsg +
        ") & if defined MTG_UNINSTALL_MOD if exist \"%MTG_UNINSTALL_MOD%\" "
        "echo Some mod files could not be removed; delete the mod folder "
        "by hand. & pause";
    std::vector<char> cmdBuf(script.begin(), script.end());
    cmdBuf.push_back(0);
    STARTUPINFOA si;
    PROCESS_INFORMATION pi;
    std::memset(&si, 0, sizeof(si));
    si.cb = sizeof(si);
    std::memset(&pi, 0, sizeof(pi));
    BOOL started = CreateProcessA(cmdExe.c_str(), cmdBuf.data(), 0, 0, FALSE,
                                  CREATE_NEW_CONSOLE, 0, 0, &si, &pi);
    DWORD err = started ? 0 : GetLastError();
    SetEnvironmentVariableA("MTG_UNINSTALL_ROOT", 0);
    SetEnvironmentVariableA("MTG_UNINSTALL_MOD", 0);
    if (!started) {
        say("The removal window could not be started. Delete " + root +
            " by hand instead; the Settings entry is already removed.\n");
        logError("uninstall: CreateProcess(cmd) failed, error %lu",
                 (unsigned long)err);
        return 1;
    }
    CloseHandle(pi.hThread);
    CloseHandle(pi.hProcess);
    say("Removing the game in the window that just opened...\n");
    logInfo("uninstall: removal window started for %s (mod folder %s)",
            root.c_str(), removeMod ? modDir.c_str() : "kept");
    return 0;
}

// ------------------------------------------------------------------ main --
// Returns 0 when the game is installed (or already was) and verified; the
// caller then falls through to the menu with the game found.
inline int runInstall(const Options& o) {
    logInfo("install: starting");
    say("\nInstall the game from the original disc\n"
        "----------------------------------------\n"
        "This copies the game from your own Duels of the Planeswalkers disc\n"
        "to a short folder on this PC and checks every file as it goes.\n"
        "No administrator rights are needed, and the only registry write\n"
        "is the standard uninstall entry under your own account, so the\n"
        "game appears in Settings > Apps and can be removed there. The\n"
        "disc is not needed again after this.\n");

    // Already installed and verified somewhere the launcher knows about?
    // That only ends the install when the verified copy is the one this
    // install would produce (the default destination). A verified copy
    // somewhere else - an old test install, say - must not veto an
    // install the player explicitly asked for; ask, and mean it.
    {
        std::string found = findGameDir(o, false);
        logInfo("install: existing-copy check: %s",
                found.empty() ? "(none found)" : found.c_str());
        if (!found.empty()) {
            std::vector<FileCheck> files = checkFiles(found);
            logInfo("install: existing copy checked");
            int okCount = 0;
            for (size_t i = 0; i < files.size(); ++i) if (files[i].hashOk) ++okCount;
            if (okCount == (int)files.size()) {
                if (iequals(stripTrailingSep(found), "C:\\Magic\\Program")) {
                    say("\nThe game is already installed and verified at " + found +
                        " - nothing to do.\n");
                    if (registerUninstallEntry(dirName(stripTrailingSep(found)),
                                               stripTrailingSep(found)))
                        say("Its entry in Settings > Apps is in place, so it can\n"
                            "be removed there.\n");
                    if (!iequals(g_ini.get("game", "path"), found))
                        iniWriteValue("game", "path", found);
                    return 0;
                }
                say("\nThe game is already installed and verified at " + found + ".\n"
                    "Installing from the disc puts a fresh copy in C:\\Magic and\n"
                    "makes that the copy the launcher uses.\n");
                if (!askYesNo("Install a fresh copy anyway?", false)) {
                    if (!iequals(g_ini.get("game", "path"), found))
                        iniWriteValue("game", "path", found);
                    return 0;
                }
            } else {
                say("\nA copy of the game exists at " + found + " but does not fully\n"
                    "verify, so a fresh copy from the disc is the clean fix.\n");
            }
        }
    }

    // ---------------------------------------------------- choose the home --
    std::string root;        // e.g. C:\Magic
    std::string programDir;  // root + \Program
    for (;;) {
        if (root.empty()) root = "C:\\Magic";
        programDir = joinPath(root, "Program");
        if (dirExists(programDir)) {
            std::vector<FileCheck> files = checkFiles(programDir);
            int okCount = 0;
            for (size_t i = 0; i < files.size(); ++i) if (files[i].hashOk) ++okCount;
            if (okCount == (int)files.size()) {
                say("\nThe game is already installed and verified at " + programDir + ".\n");
                registerUninstallEntry(root, programDir);
                iniWriteValue("game", "path", programDir);
                return 0;
            }
            say("\n" + root + " already holds a partial or different copy of the game\n"
                "(an earlier install that did not finish, most likely).\n"
                "  1  Delete it and install fresh from the disc\n"
                "  2  Install to a different folder instead\n"
                "  3  Stop here\n> ");
            std::string a = toLower(readLine());
            if (a == "1") {
                say("Type DELETE to remove " + root + " and everything in it:\n> ");
                if (toLower(readLine()) != "delete") {
                    say("Nothing was deleted.\n");
                    return 1;
                }
                if (!deleteTree(root) && dirExists(root)) {
                    say("Windows would not delete " + root +
                        " (is something in it open?). Nothing was installed.\n");
                    logError("install: could not delete partial tree %s", root.c_str());
                    return 1;
                }
            } else if (a == "2") {
                say("Type the folder to install into (the game goes in its Program\n"
                    "subfolder; short and plain, like C:\\Games\\Magic):\n> ");
                std::string typed = trim(readLine());
                if (typed.empty()) return 1;
                if (typed.size() >= 2 && typed.front() == '"' && typed.back() == '"')
                    typed = typed.substr(1, typed.size() - 2);
                root = stripTrailingSep(typed);
                continue;
            } else {
                return 1;
            }
        }
        // Path sanity, in the open: the 1997 deck builder has a 128-byte
        // buffer for the full UIStrings.txt path.
        std::string ui = joinPath(programDir, "UIStrings.txt");
        if (!isPrintableAscii(root) || ui.size() >= 128) {
            say("\nThat folder will not do: the game's own buffers need a short,\n"
                "plain-ASCII path (the full path to UIStrings.txt must stay under\n"
                "128 characters, and this one is " + std::to_string(ui.size()) + ").\n"
                "Type a different folder:\n> ");
            std::string typed = trim(readLine());
            if (typed.empty()) return 1;
            root = stripTrailingSep(typed);
            continue;
        }
        // Space, before anything is created.
        std::string driveRoot = root.size() >= 2 && root[1] == ':'
                                    ? root.substr(0, 2) + "\\" : root;
        ULARGE_INTEGER freeBytes;
        if (GetDiskFreeSpaceExA(driveRoot.c_str(), &freeBytes, 0, 0)) {
            const unsigned long long need = 700ull * 1024 * 1024;
            if (freeBytes.QuadPart < need) {
                say("\n" + driveRoot + " has only " +
                    std::to_string(freeBytes.QuadPart / (1024 * 1024)) +
                    " MB free. Installing the game needs about 700 MB.\n"
                    "Free some space and run this again - nothing was created.\n");
                logError("install: not enough space on %s", driveRoot.c_str());
                return 1;
            }
        }
        if (!ensureDirDeep(programDir)) {
            say("\nWindows would not let me create " + programDir + ".\n"
                "Type a different folder to install into, or press Enter to stop:\n> ");
            std::string typed = trim(readLine());
            if (typed.empty()) return 1;
            root = stripTrailingSep(typed);
            continue;
        }
        break;
    }

    // --------------------------------------------------------- find disc --
    std::string drive;
    for (;;) {
        say("\nInsert the Duels of the Planeswalkers disc (the combined edition,\n"
            "printed ID 0-506-47-101), then press Enter. Q stops.\n> ");
        std::string a = toLower(readLine());
        if (a == "q" || a == "quit") return 1;
        DiscScan scan = scanDisc();
        logInfo("install: disc scan state=%d drive=%s", (int)scan.state,
                scan.drive.c_str());
        if (scan.state == DiscState::ready) { drive = scan.drive; break; }
        switch (scan.state) {
            case DiscState::noDrive:
                say("Windows could not find a CD or DVD drive. Connect your drive,\n"
                    "then press Enter to try again.\n");
                break;
            case DiscState::empty:
                say("Your CD or DVD drive is empty.\n");
                break;
            case DiscState::wrongDisc:
                say("The disc in the drive is not the Duels of the Planeswalkers\n"
                    "game disc.\n");
                break;
            default:
                say("The disc in the drive could not be read.\n");
                break;
        }
    }

    // The cabinet is the real identity gate: exact size, then full hash.
    std::string cabPath = drive + "Setup\\data1.cab";
    if (fileSize(cabPath) != (long long)kDiscCabinetSize) {
        say("\nThis disc is not the supported edition. This release of the\n"
            "restoration works with the Duels of the Planeswalkers v3.0 disc\n"
            "only - the original 1997 discs are not supported yet.\n");
        logError("install: cabinet size mismatch on %s", cabPath.c_str());
        return 1;
    }
    say("Checking the disc (this reads the whole setup cabinet and can take\n"
        "a minute or two)...\n");
    {
        std::string hex;
        if (!hashFile(cabPath, hex) || !iequals(hex, kDiscCabinetSha256)) {
            say("\nThis disc is not the supported edition, or it could not be read\n"
                "cleanly. This release of the restoration works with the Duels of\n"
                "the Planeswalkers v3.0 disc only - the original 1997 discs are\n"
                "not supported yet.\n");
            logError("install: cabinet hash mismatch on %s", cabPath.c_str());
            return 1;
        }
    }
    logInfo("install: disc verified at %s, installing to %s",
            drive.c_str(), programDir.c_str());

    // ------------------------------------------------------------ extract --
    FILE* cab = std::fopen(cabPath.c_str(), "rb");
    if (!cab) {
        say("\nThe setup cabinet on the disc could not be opened. Nothing was\n"
            "installed.\n");
        return 1;
    }
    bool failed = false;
    std::string failWhat;
    for (size_t i = 0; i < kDiscFileCount && !failed; ++i) {
        const DiscFile& e = kDiscFiles[i];
        std::string dst = joinPath(programDir, discWinPath(e.path));
        if (!ensureDirDeep(dirName(dst))) {
            failWhat = "the folder for " + std::string(e.path) + " could not be created";
            failed = true;
            break;
        }
        if (e.cabPacked > 0) {
            std::vector<uint8_t> packed(e.cabPacked);
            if (_fseeki64(cab, e.cabOffset, SEEK_SET) != 0 ||
                std::fread(packed.data(), 1, packed.size(), cab) != packed.size()) {
                failWhat = std::string(e.path) + " could not be read from the disc";
                failed = true;
                break;
            }
            std::vector<uint8_t> out;
            std::string err;
            if (!mtg_disc::expand(packed, (size_t)e.bytes, out, err)) {
                failWhat = std::string(e.path) + ": " + err;
                failed = true;
                break;
            }
            if (!iequals(sha256Hex(out.data(), out.size()), e.sha256)) {
                failWhat = std::string(e.path) + " does not match the catalogue checksum";
                failed = true;
                break;
            }
            FILE* f = std::fopen(dst.c_str(), "wb");
            if (!f || std::fwrite(out.data(), 1, out.size(), f) != out.size() ||
                std::fclose(f) != 0) {
                if (f) std::fclose(f);
                failWhat = std::string(e.path) + " could not be written to the hard drive (is it full?)";
                failed = true;
                break;
            }
        } else {
            std::string rel = e.path;
            if (iequals(rel, "Exp1Art/WinSealedTournament.avi"))
                rel = "Autoplay/WinSealedTournament.avi";
            std::string err;
            if (!copyLooseFile(drive + discWinPath(rel), dst, e, err)) {
                failWhat = std::string(e.path) + ": " + err;
                failed = true;
                break;
            }
        }
        if ((i + 1) % 50 == 0 || i + 1 == kDiscFileCount)
            say("  Copied and checked " + std::to_string(i + 1) + " of " +
                std::to_string(kDiscFileCount) + " game files\n");
    }
    std::fclose(cab);
    if (failed) {
        say("\nThe install stopped: " + failWhat + ".\n"
            "The half-finished copy is still in " + root + " and has not been\n"
            "touched further. Check the disc and run this again - you will be\n"
            "offered the choice to start over.\n");
        logError("install: %s", failWhat.c_str());
        return 1;
    }
    ensureDirDeep(joinPath(programDir, "SaveGame"));

    // ----------------------------------------------------------- post-pass --
    {
        std::vector<FileCheck> files = checkFiles(programDir);
        for (size_t i = 0; i < files.size(); ++i) {
            if (!files[i].hashOk) {
                say("\nThe copy finished but " + std::string(files[i].known->name) +
                    " does not verify in " + programDir + ", so this install is\n"
                    "not trusted. Run the install again and choose start over.\n");
                logError("install: post-pass check failed on %s", files[i].known->name);
                return 1;
            }
        }
        // Spot sample re-read from disk: catches write-side corruption the
        // in-memory hashing cannot see.
        size_t largest = 0;
        for (size_t i = 0; i < kDiscFileCount; ++i)
            if (kDiscFiles[i].bytes > kDiscFiles[largest].bytes) largest = i;
        std::vector<size_t> sample;
        sample.push_back(0);
        sample.push_back(kDiscFileCount - 1);
        sample.push_back(largest);
        for (size_t i = 97; i < kDiscFileCount; i += 97) sample.push_back(i);
        for (size_t s = 0; s < sample.size(); ++s) {
            const DiscFile& e = kDiscFiles[sample[s]];
            std::string hex;
            std::string p = joinPath(programDir, discWinPath(e.path));
            if (!hashFile(p, hex) || !iequals(hex, e.sha256)) {
                say("\nThe copy finished but " + std::string(e.path) +
                    " does not verify on disk, so this install is not trusted.\n"
                    "Run the install again and choose start over.\n");
                logError("install: post-pass sample failed on %s", e.path);
                return 1;
            }
        }
    }

    iniWriteValue("game", "path", programDir);
    bool entryOk = registerUninstallEntry(root, programDir);
    say("\nDone. The game is installed at " + programDir + " - 1,365 files,\n"
        "every one checked. Pick Campaign from the menu and play. (Desktop\n"
        "shortcuts are menu option 6.)\n");
    if (entryOk)
        say("It is also listed in Settings > Apps, if you ever want to\n"
            "remove it.\n");
    logInfo("install: complete at %s", programDir.c_str());
    return 0;
}
