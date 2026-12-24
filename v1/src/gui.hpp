// ------------------------------------------------------------------ GUI --
// gui.hpp - the windowed front end for the launcher, included once by
// launcher.cpp after everything it drives (targets, disc install,
// shortcuts, diagnostics) exists.
//
// Shape of it, per the design Harry approved on 2026-12-24: one window,
// one big button (Install before the game exists, Campaign after), a
// progress bar for the disc install, a small row for the secondary
// actions, and no console anywhere. Prompts that used to be typed at a
// console are dialog boxes (askYesNo/readLine route here whenever
// g_dialogIo is set, which is always in this build). The uninstaller
// is a window of its own: it deletes with progress, removes the
// desktop shortcuts the install added, offers the mod folder as an
// opt-in extra, and leaves only the folder holding the running
// uninstaller itself for a hidden helper to sweep once it exits.

#ifndef MTG_GUI_HPP
#define MTG_GUI_HPP

#include <commctrl.h>
#include <shlobj.h>
#include <shobjidl.h>
#include <atomic>

namespace {

const char* kGuiTitle = "Magic: The Gathering (1997) - Restoration";

HWND g_mainWnd = 0;
HWND g_hStatus = 0, g_hBig = 0, g_hDuel = 0, g_hDeck = 0, g_hShort = 0,
     g_hUnin = 0, g_hReinstall = 0, g_hMode = 0, g_hProg = 0,
     g_hProgLabel = 0;
HFONT g_fontUI = 0, g_fontBig = 0, g_fontTitle = 0;
Options* g_guiOpts = 0;
std::string g_guiMode = "fullscreen";
bool g_guiInstalling = false;
bool g_uninstallWantsExit = false;
std::atomic<bool> g_installCancelFlag(false);
bool g_closeAfterInstall = false;

bool guiPollTick() {
    for (int i = 0; i < 12; ++i) {
        if (g_installCancelFlag.load()) return false;
        Sleep(100);
    }
    return !g_installCancelFlag.load();
}
bool guiCancelCheck() { return g_installCancelFlag.load(); }

enum {
    IDC_BIG = 1001, IDC_DUEL, IDC_DECK, IDC_SHORTCUTS, IDC_UNINSTALL,
    IDC_MODE, IDC_STATUS, IDC_REINSTALL
};
const UINT WM_INSTALL_PROGRESS = WM_APP + 1;
const UINT WM_INSTALL_STATUS = WM_APP + 2;
const UINT WM_INSTALL_DONE = WM_APP + 3;

std::string oneLine(const std::string& s) {
    std::string out;
    bool space = false;
    for (size_t i = 0; i < s.size(); ++i) {
        char c = s[i];
        if (c == '\n' || c == '\r' || c == '\t') c = ' ';
        if (c == ' ') {
            if (!out.empty()) space = true;
            continue;
        }
        if (space) { out += ' '; space = false; }
        out += c;
    }
    return out;
}

bool uninstallEntryExists() {
    HKEY k = 0;
    bool ok = RegOpenKeyExA(HKEY_CURRENT_USER, kUninstallKeyPath, 0,
                            KEY_READ, &k) == ERROR_SUCCESS;
    if (k) RegCloseKey(k);
    return ok;
}

std::string registeredUninstallExe() {
    HKEY k = 0;
    std::string root;
    if (RegOpenKeyExA(HKEY_CURRENT_USER, kUninstallKeyPath, 0, KEY_READ,
                      &k) == ERROR_SUCCESS) {
        std::vector<char> buf(1024, 0);
        DWORD type = 0, cb = (DWORD)buf.size() - 1;
        if (RegQueryValueExA(k, "InstallLocation", 0, &type,
                             (BYTE*)buf.data(), &cb) == ERROR_SUCCESS &&
            type == REG_SZ)
            root = buf.data();
        RegCloseKey(k);
    }
    if (root.empty()) return std::string();
    return joinPath(stripTrailingSep(root), "Uninstall.exe");
}

// ------------------------------------------------------- install status --
void guiInstallSay(const std::string& s) {
    std::string line = oneLine(s);
    if (line.empty() || !g_mainWnd) return;
    PostMessageA(g_mainWnd, WM_INSTALL_STATUS, 0,
                 (LPARAM)new std::string(line));
}
void guiInstallProgress(int done, int total) {
    if (!g_mainWnd) return;
    PostMessageA(g_mainWnd, WM_INSTALL_PROGRESS, (WPARAM)done,
                 (LPARAM)total);
}

void guiRefresh() {
    if (!g_mainWnd || !g_guiOpts) return;
    std::string dir = findGameDir(*g_guiOpts, false);
    bool installed = !dir.empty();
    SetWindowTextA(g_hStatus,
                   installed
                       ? ("The game is installed at " + dir + ".").c_str()
                       : "The game is not installed yet. Put the Duels of "
                         "the Planeswalkers disc in your drive and click "
                         "Install.");
    if (g_guiInstalling) {
        SetWindowTextA(g_hBig, "Cancel the install");
        EnableWindow(g_hBig, TRUE);
    } else {
        SetWindowTextA(g_hBig, installed ? "Campaign"
                                         : "Install the game from the "
                                           "original disc");
        EnableWindow(g_hBig, TRUE);
    }
    EnableWindow(g_hDuel, installed && !g_guiInstalling);
    EnableWindow(g_hDeck, installed && !g_guiInstalling);
    EnableWindow(g_hShort, installed && !g_guiInstalling);
    EnableWindow(g_hUnin,
                 (installed || uninstallEntryExists()) && !g_guiInstalling);
    EnableWindow(g_hReinstall, installed && !g_guiInstalling);
}

void guiSetInstalling(bool on) {
    ShowWindow(g_hProg, on ? SW_SHOW : SW_HIDE);
    ShowWindow(g_hProgLabel, on ? SW_SHOW : SW_HIDE);
    if (on) {
        SendMessageA(g_hProg, PBM_SETPOS, 0, 0);
        SetWindowTextA(g_hProgLabel, "Starting the install...");
    }
    guiRefresh();
}

DWORD WINAPI guiInstallThread(LPVOID) {
    int rc = runInstall(*g_guiOpts);
    if (g_mainWnd) PostMessageA(g_mainWnd, WM_INSTALL_DONE, (WPARAM)rc, 0);
    return 0;
}

void guiStartInstall() {
    g_guiInstalling = true;
    g_freshInstallDone = false;
    g_installCancelFlag.store(false);
    g_closeAfterInstall = false;
    g_saySink = guiInstallSay;
    g_installProgress = guiInstallProgress;
    g_installPoll = guiPollTick;
    g_installCancelled = guiCancelCheck;
    guiSetInstalling(true);
    HANDLE th = CreateThread(0, 0, guiInstallThread, 0, 0, 0);
    if (th) CloseHandle(th);
}

void guiLaunch(const Target& t) {
    ShowWindow(g_mainWnd, SW_HIDE);
    runTarget(t, *g_guiOpts, g_guiMode);
    ShowWindow(g_mainWnd, SW_SHOW);
    SetForegroundWindow(g_mainWnd);
    guiRefresh();
}

void guiUninstallClicked() {
    std::string un = registeredUninstallExe();
    if (!un.empty() && !iequals(un, exePath()) && fileExists(un)) {
        // Run the copy that lives with the game: unlike this process,
        // it can also delete the mod folder this window is running
        // from. This window closes and the uninstaller takes over.
        std::string cmd = "\"" + un + "\" --uninstall-game";
        std::vector<char> buf(cmd.begin(), cmd.end());
        buf.push_back(0);
        STARTUPINFOA si;
        PROCESS_INFORMATION pi;
        std::memset(&si, 0, sizeof(si));
        si.cb = sizeof(si);
        std::memset(&pi, 0, sizeof(pi));
        if (CreateProcessA(un.c_str(), buf.data(), 0, 0, FALSE, 0, 0,
                           dirName(un).c_str(), &si, &pi)) {
            CloseHandle(pi.hThread);
            CloseHandle(pi.hProcess);
            DestroyWindow(g_mainWnd);
            return;
        }
    }
    EnableWindow(g_mainWnd, FALSE);
    runUninstallGame();
    EnableWindow(g_mainWnd, TRUE);
    SetForegroundWindow(g_mainWnd);
    if (g_uninstallWantsExit) {
        g_uninstallWantsExit = false;
        DestroyWindow(g_mainWnd);
        return;
    }
    guiRefresh();
}

LRESULT CALLBACK guiWndProc(HWND wnd, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_CREATE: {
            HINSTANCE hi = (HINSTANCE)GetWindowLongPtrA(wnd, GWLP_HINSTANCE);
            HWND banner = CreateWindowA(
                "STATIC", 0, WS_CHILD | WS_VISIBLE | SS_BITMAP, 0, 0, 904,
                190, wnd, 0, hi, 0);
            HBITMAP bmp = (HBITMAP)LoadImageA(
                GetModuleHandleA(0), MAKEINTRESOURCEA(101), IMAGE_BITMAP,
                0, 0, LR_DEFAULTCOLOR);
            if (bmp) SendMessageA(banner, STM_SETIMAGE, IMAGE_BITMAP,
                                  (LPARAM)bmp);
            HWND title = CreateWindowA(
                "STATIC", "Magic: The Gathering (1997)",
                WS_CHILD | WS_VISIBLE | SS_LEFT, 24, 204, 856, 38, wnd, 0,
                hi, 0);
            SendMessageA(title, WM_SETFONT, (WPARAM)g_fontTitle, TRUE);
            HWND sub = CreateWindowA(
                "STATIC",
                ("Restoration " + std::string(versionString()) +
                 " - the 1997 game, running on modern Windows")
                    .c_str(),
                WS_CHILD | WS_VISIBLE | SS_LEFT, 24, 246, 856, 22, wnd, 0,
                hi, 0);
            SendMessageA(sub, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            g_hStatus = CreateWindowA("STATIC", "", WS_CHILD | WS_VISIBLE |
                                      SS_LEFT, 24, 278, 856, 40, wnd,
                                      (HMENU)(INT_PTR)IDC_STATUS, hi, 0);
            SendMessageA(g_hStatus, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            g_hBig = CreateWindowA("BUTTON", "", WS_CHILD | WS_VISIBLE |
                                   BS_PUSHBUTTON, 192, 330, 520, 62, wnd,
                                   (HMENU)(INT_PTR)IDC_BIG, hi, 0);
            SendMessageA(g_hBig, WM_SETFONT, (WPARAM)g_fontBig, TRUE);
            struct Small { int id; const char* text; int x; int w; };
            const Small smalls[] = {
                {IDC_DUEL, "Duel", 62, 130},
                {IDC_DECK, "Deck Builder", 208, 150},
                {IDC_REINSTALL, "Install from disc", 374, 170},
                {IDC_SHORTCUTS, "Shortcuts", 560, 130},
                {IDC_UNINSTALL, "Uninstall", 706, 140},
            };
            HWND* slots[] = {&g_hDuel, &g_hDeck, &g_hReinstall,
                             &g_hShort, &g_hUnin};
            for (size_t i = 0; i < sizeof(smalls) / sizeof(smalls[0]); ++i) {
                *slots[i] = CreateWindowA(
                    "BUTTON", smalls[i].text, WS_CHILD | WS_VISIBLE |
                    BS_PUSHBUTTON, smalls[i].x, 412, smalls[i].w, 36, wnd,
                    (HMENU)(INT_PTR)smalls[i].id, hi, 0);
                SendMessageA(*slots[i], WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            }
            HWND modeLabel = CreateWindowA(
                "STATIC", "Display:", WS_CHILD | WS_VISIBLE | SS_LEFT, 24,
                472, 70, 22, wnd, 0, hi, 0);
            SendMessageA(modeLabel, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            g_hMode = CreateWindowA(
                "COMBOBOX", 0, WS_CHILD | WS_VISIBLE | CBS_DROPDOWNLIST |
                WS_VSCROLL, 100, 468, 220, 120, wnd,
                (HMENU)(INT_PTR)IDC_MODE, hi, 0);
            SendMessageA(g_hMode, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            SendMessageA(g_hMode, CB_ADDSTRING, 0, (LPARAM)"Fullscreen");
            SendMessageA(g_hMode, CB_ADDSTRING, 0, (LPARAM)"Windowed");
            SendMessageA(g_hMode, CB_ADDSTRING, 0, (LPARAM)"Native");
            int sel = iequals(g_guiMode, "windowed") ? 1
                      : iequals(g_guiMode, "native") ? 2 : 0;
            SendMessageA(g_hMode, CB_SETCURSEL, sel, 0);
            g_hProg = CreateWindowA(PROGRESS_CLASSA, 0, WS_CHILD |
                                    PBS_SMOOTH, 24, 522, 856, 20, wnd,
                                    0, hi, 0);
            SendMessageA(g_hProg, PBM_SETRANGE32, 0, 1000);
            g_hProgLabel = CreateWindowA("STATIC", "", WS_CHILD | SS_LEFT,
                                         24, 548, 856, 22, wnd, 0, hi, 0);
            SendMessageA(g_hProgLabel, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            HWND foot = CreateWindowA(
                "STATIC",
                "Every fix is applied in memory only. Your game files "
                "are never changed.",
                WS_CHILD | WS_VISIBLE | SS_LEFT, 24, 624, 856, 20, wnd, 0,
                hi, 0);
            SendMessageA(foot, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            guiRefresh();
            return 0;
        }
        case WM_COMMAND: {
            int id = LOWORD(wp);
            if (id == IDC_BIG) {
                if (g_guiInstalling) {
                    g_installCancelFlag.store(true);
                    EnableWindow(g_hBig, FALSE);
                    SetWindowTextA(g_hProgLabel, "Stopping...");
                } else if (!findGameDir(*g_guiOpts, false).empty()) {
                    guiLaunch(kTargets[1]);
                } else {
                    guiStartInstall();
                }
            } else if (id == IDC_DUEL) {
                guiLaunch(kTargets[0]);
            } else if (id == IDC_DECK) {
                guiLaunch(kTargets[2]);
            } else if (id == IDC_SHORTCUTS) {
                int rc = setupShortcuts(*g_guiOpts, g_guiMode);
                guiInfo(rc == 0
                            ? "Desktop shortcuts are ready: Shandalar, "
                              "Magic Duel and Magic Deck Builder."
                            : "The shortcuts could not be created. See "
                              "the log in the mod folder's logs folder.");
            } else if (id == IDC_REINSTALL) {
                guiStartInstall();
            } else if (id == IDC_UNINSTALL) {
                guiUninstallClicked();
            } else if (id == IDC_MODE && HIWORD(wp) == CBN_SELCHANGE) {
                int i = (int)SendMessageA(g_hMode, CB_GETCURSEL, 0, 0);
                const char* modes[] = {"fullscreen", "windowed", "native"};
                if (i >= 0 && i < 3) {
                    g_guiMode = modes[i];
                    iniWriteValue("display", "mode", g_guiMode);
                }
            }
            return 0;
        }
        case WM_INSTALL_PROGRESS: {
            int done = (int)wp, total = (int)lp;
            if (total > 0)
                SendMessageA(g_hProg, PBM_SETPOS, done * 1000 / total, 0);
            return 0;
        }
        case WM_INSTALL_STATUS: {
            std::string* line = (std::string*)lp;
            if (line) {
                SetWindowTextA(g_hProgLabel, line->c_str());
                delete line;
            }
            return 0;
        }
        case WM_INSTALL_DONE: {
            int rc = (int)wp;
            g_saySink = 0;
            g_installProgress = 0;
            g_installPoll = 0;
            g_installCancelled = 0;
            g_guiInstalling = false;
            guiSetInstalling(false);
            if (g_closeAfterInstall) {
                g_closeAfterInstall = false;
                DestroyWindow(wnd);
                return 0;
            }
            if (rc == 0 && g_freshInstallDone) {
                g_freshInstallDone = false;
                if (guiAskYesNo("The game is installed. Add desktop "
                                "shortcuts for it?",
                                true))
                    setupShortcuts(*g_guiOpts, g_guiMode);
            }
            guiRefresh();
            return 0;
        }
        case WM_CLOSE:
            if (g_guiInstalling) {
                g_installCancelFlag.store(true);
                g_closeAfterInstall = true;
                EnableWindow(g_hBig, FALSE);
                SetWindowTextA(g_hProgLabel, "Stopping...");
                return 0;
            }
            DestroyWindow(wnd);
            return 0;
        case WM_DESTROY:
            PostQuitMessage(0);
            return 0;
    }
    return DefWindowProcA(wnd, msg, wp, lp);
}

// -------------------------------------------------------- input dialog --
struct InputDlg {
    std::string prompt;
    std::string text;
    bool stopped = false;
    bool done = false;
    HWND edit = 0, label = 0, okBtn = 0, stopBtn = 0;
    // Numbered-options prompts ("  1  Do this") render as one
    // button per option instead of a type-the-number box.
    bool choice = false;
    std::string head;
    std::vector<std::pair<std::string, std::string> > options;
    std::vector<HWND> optBtns;
};

LRESULT CALLBACK inputWndProc(HWND wnd, UINT msg, WPARAM wp, LPARAM lp) {
    InputDlg* st = (InputDlg*)GetWindowLongPtrA(wnd, GWLP_USERDATA);
    switch (msg) {
        case WM_CREATE: {
            CREATESTRUCTA* cs = (CREATESTRUCTA*)lp;
            st = (InputDlg*)cs->lpCreateParams;
            SetWindowLongPtrA(wnd, GWLP_USERDATA, (LONG_PTR)st);
            HINSTANCE hi = cs->hInstance;
            st->label = CreateWindowA(
                "STATIC",
                (st->choice ? st->head : st->prompt).c_str(),
                WS_CHILD | WS_VISIBLE | SS_LEFT, 18, 14, 524, 150, wnd,
                0, hi, 0);
            SendMessageA(st->label, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            if (st->choice) {
                for (size_t i = 0; i < st->options.size(); ++i) {
                    HWND b = CreateWindowA(
                        "BUTTON", st->options[i].second.c_str(),
                        WS_CHILD | WS_VISIBLE | BS_PUSHBUTTON, 18,
                        100 + (int)i * 44, 524, 36, wnd,
                        (HMENU)(INT_PTR)(300 + (int)i), hi, 0);
                    SendMessageA(b, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
                    st->optBtns.push_back(b);
                }
                return 0;
            }
            st->edit = CreateWindowA(
                "EDIT", "", WS_CHILD | WS_VISIBLE | WS_BORDER |
                ES_AUTOHSCROLL, 18, 176, 524, 26, wnd, (HMENU)100, hi, 0);
            SendMessageA(st->edit, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            st->okBtn = CreateWindowA("BUTTON", "Continue", WS_CHILD |
                                      WS_VISIBLE | BS_DEFPUSHBUTTON, 286,
                                      222, 120, 34, wnd, (HMENU)IDOK, hi,
                                      0);
            SendMessageA(st->okBtn, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            st->stopBtn = CreateWindowA("BUTTON", "Stop", WS_CHILD |
                                        WS_VISIBLE | BS_PUSHBUTTON, 420,
                                        222, 120, 34, wnd,
                                        (HMENU)IDCANCEL, hi, 0);
            SendMessageA(st->stopBtn, WM_SETFONT, (WPARAM)g_fontUI,
                         TRUE);
            SetFocus(st->edit);
            return 0;
        }
        case WM_COMMAND:
            if (st && st->choice && LOWORD(wp) >= 300 &&
                LOWORD(wp) < 300 + (int)st->options.size()) {
                st->text = st->options[LOWORD(wp) - 300].first;
                st->done = true;
                DestroyWindow(wnd);
                return 0;
            }
            if (LOWORD(wp) == IDOK || LOWORD(wp) == IDCANCEL) {
                if (st) {
                    st->stopped = LOWORD(wp) == IDCANCEL;
                    if (!st->stopped) {
                        char buf[1024];
                        GetWindowTextA(st->edit, buf, sizeof(buf));
                        st->text = buf;
                    }
                    st->done = true;
                }
                DestroyWindow(wnd);
                return 0;
            }
            break;
        case WM_CLOSE:
            if (st) { st->stopped = true; st->done = true; }
            DestroyWindow(wnd);
            return 0;
    }
    return DefWindowProcA(wnd, msg, wp, lp);
}

}  // namespace

// ------------------------------------------------------------ dialogs ----
void guiInfo(const std::string& text) {
    MessageBoxA(g_mainWnd, text.c_str(), kGuiTitle,
                MB_OK | MB_ICONINFORMATION | MB_SETFOREGROUND);
}

bool guiAskYesNo(const std::string& question, bool dflt) {
    UINT flags = MB_YESNO | MB_ICONQUESTION | MB_SETFOREGROUND |
                 (dflt ? MB_DEFBUTTON1 : MB_DEFBUTTON2);
    return MessageBoxA(g_mainWnd, question.c_str(), kGuiTitle, flags) ==
           IDYES;
}

// The input dialog shows only the current question: the last
// blank-line-separated block of the say() transcript. The running
// commentary before it (the install intro, retry reasons) already
// streamed across the main window's status line while it happened.
std::string dialogText(const std::string& s) {
    std::string out = s;
    while (!out.empty() && (out[out.size() - 1] == '\n' ||
                            out[out.size() - 1] == ' ' ||
                            out[out.size() - 1] == '>'))
        out.erase(out.size() - 1);
    size_t split = out.rfind("\n\n");
    if (split != std::string::npos) out = out.substr(split + 2);
    while (!out.empty() && (out[0] == '\n' || out[0] == ' '))
        out.erase(out.begin());
    if (out.size() > 900) {
        out = out.substr(out.size() - 900);
        size_t nl = out.find('\n');
        if (nl != std::string::npos && nl < 120)
            out = out.substr(nl + 1);
    }
    return out;
}

std::string guiReadLine(const std::string& prompt) {
    static bool registered = false;
    HINSTANCE hi = GetModuleHandleA(0);
    if (!registered) {
        WNDCLASSA wc;
        std::memset(&wc, 0, sizeof(wc));
        wc.lpfnWndProc = inputWndProc;
        wc.hInstance = hi;
        wc.hCursor = LoadCursorA(0, IDC_ARROW);
        wc.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
        wc.lpszClassName = "MtgInputWindow";
        RegisterClassA(&wc);
        registered = true;
    }
    if (!g_fontUI)
        g_fontUI = CreateFontA(-16, 0, 0, 0, FW_NORMAL, 0, 0, 0,
                               DEFAULT_CHARSET, 0, 0, 0, 0, "Segoe UI");
    InputDlg st;
    st.prompt = dialogText(prompt);
    if (st.prompt.empty()) st.prompt = "Press Continue when you are ready.";
    {
        // A prompt carrying numbered options becomes buttons: nobody
        // should have to guess whether to type the number first.
        std::vector<std::string> lines;
        std::string cur;
        for (size_t i = 0; i <= st.prompt.size(); ++i) {
            if (i == st.prompt.size() || st.prompt[i] == '\n') {
                lines.push_back(cur);
                cur.clear();
            } else {
                cur += st.prompt[i];
            }
        }
        std::string head;
        bool seenOpt = false;
        for (size_t i = 0; i < lines.size(); ++i) {
            std::string tr = trim(lines[i]);
            bool isOpt = false;
            if (tr.size() >= 4 &&
                std::isdigit((unsigned char)tr[0])) {
                size_t j = 1;
                while (j < tr.size() && tr[j] == ' ') ++j;
                if (j >= 3 && j < tr.size()) {
                    st.options.push_back(
                        std::make_pair(std::string(1, tr[0]),
                                       tr.substr(j)));
                    isOpt = true;
                    seenOpt = true;
                }
            }
            if (!isOpt && !tr.empty()) {
                if (!head.empty()) head += "\n";
                head += lines[i];
            }
            (void)seenOpt;
        }
        if (st.options.size() >= 2) {
            st.choice = true;
            st.head = head;
        } else {
            st.options.clear();
        }
    }
    int w = 560, h = 330;
    int x = (GetSystemMetrics(SM_CXSCREEN) - w) / 2;
    int y = (GetSystemMetrics(SM_CYSCREEN) - h) / 2;
    HWND owner = g_mainWnd;
    HWND wnd = CreateWindowExA(WS_EX_DLGMODALFRAME, "MtgInputWindow",
                               kGuiTitle, WS_POPUP | WS_CAPTION |
                               WS_SYSMENU, x, y, w, h, owner, 0, hi, &st);
    if (!wnd) return std::string();
    // Measure the prompt text and grow the dialog so all of it is
    // visible: a fixed-height label clipped the longer questions
    // (Harry's runs, 2026-12-24). Controls move down as one block.
    {
        HDC dc = GetDC(wnd);
        HFONT oldFont = (HFONT)SelectObject(dc, g_fontUI);
        RECT rc = {0, 0, 524, 0};
        DrawTextA(dc,
                  (st.choice ? st.head : st.prompt).c_str(), -1, &rc,
                  DT_LEFT | DT_WORDBREAK | DT_CALCRECT);
        SelectObject(dc, oldFont);
        ReleaseDC(wnd, dc);
        int labelH = rc.bottom < 20 ? 20 : (rc.bottom > 320 ? 320
                                                           : rc.bottom);
        int clientBottom;
        SetWindowPos(st.label, 0, 18, 14, 524, labelH, SWP_NOZORDER);
        if (st.choice) {
            int btnY = 14 + labelH + 14;
            for (size_t i = 0; i < st.optBtns.size(); ++i) {
                SetWindowPos(st.optBtns[i], 0, 18, btnY, 524, 36,
                             SWP_NOZORDER);
                btnY += 44;
            }
            clientBottom = btnY - 8 + 16;
        } else {
            int editY = 14 + labelH + 12;
            int btnY = editY + 26 + 14;
            SetWindowPos(st.edit, 0, 18, editY, 524, 26, SWP_NOZORDER);
            SetWindowPos(st.okBtn, 0, 286, btnY, 120, 34, SWP_NOZORDER);
            SetWindowPos(st.stopBtn, 0, 420, btnY, 120, 34,
                         SWP_NOZORDER);
            clientBottom = btnY + 34 + 16;
        }
        RECT wr = {0, 0, w - 16, clientBottom};
        AdjustWindowRectEx(&wr, WS_POPUP | WS_CAPTION | WS_SYSMENU, FALSE,
                           WS_EX_DLGMODALFRAME);
        int ww = wr.right - wr.left, wh = wr.bottom - wr.top;
        SetWindowPos(wnd, 0, (GetSystemMetrics(SM_CXSCREEN) - ww) / 2,
                     (GetSystemMetrics(SM_CYSCREEN) - wh) / 2, ww, wh,
                     SWP_NOZORDER);
    }
    if (owner) EnableWindow(owner, FALSE);
    ShowWindow(wnd, SW_SHOW);
    SetForegroundWindow(wnd);
    MSG m;
    while (!st.done && GetMessageA(&m, 0, 0, 0)) {
        if (IsDialogMessageA(wnd, &m)) continue;
        TranslateMessage(&m);
        DispatchMessageA(&m);
    }
    if (owner) EnableWindow(owner, TRUE);
    return st.stopped ? "q" : st.text;
}

// ------------------------------------------- visual prompt primitives --
bool confirmDeleteTree(const std::string& root) {
    std::string q = "Delete " + root +
                    " and everything in it, then install fresh from "
                    "the disc?";
    return MessageBoxA(g_mainWnd, q.c_str(), kGuiTitle,
                       MB_YESNO | MB_ICONWARNING | MB_DEFBUTTON2 |
                           MB_SETFOREGROUND) == IDYES;
}

std::string askFolderPath(const std::string& prompt) {
    std::string out;
    HRESULT initHr = CoInitializeEx(0, COINIT_APARTMENTTHREADED);
    IFileOpenDialog* dlg = 0;
    if (SUCCEEDED(CoCreateInstance(CLSID_FileOpenDialog, 0,
                                   CLSCTX_INPROC_SERVER,
                                   IID_PPV_ARGS(&dlg))) && dlg) {
        DWORD opts = 0;
        dlg->GetOptions(&opts);
        dlg->SetOptions(opts | FOS_PICKFOLDERS | FOS_FORCEFILESYSTEM);
        std::wstring wtitle(prompt.begin(), prompt.end());
        dlg->SetTitle(wtitle.c_str());
        if (SUCCEEDED(dlg->Show(g_mainWnd))) {
            IShellItem* item = 0;
            if (SUCCEEDED(dlg->GetResult(&item)) && item) {
                PWSTR path = 0;
                if (SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH,
                                                   &path)) && path) {
                    std::wstring wpath(path);
                    out.assign(wpath.begin(), wpath.end());
                    CoTaskMemFree(path);
                }
                item->Release();
            }
        }
        dlg->Release();
    }
    if (SUCCEEDED(initHr)) CoUninitialize();
    return out;
}

// ------------------------------------------------- GUI uninstaller -------
namespace {

struct UninUi {
    UninstallPlan plan;
    HWND wnd = 0, modCheck = 0, prog = 0, label = 0, okBtn = 0,
         cancelBtn = 0;
    bool removeMod = false, running = false, finished = false;
    long long total = 0, done = 0, failed = 0;
    int shortcuts = 0;
    std::vector<std::string> husks;
};
const UINT WM_UNIN_PROGRESS = WM_APP + 1;
const UINT WM_UNIN_DONE = WM_APP + 3;

void countTree(const std::string& path, long long& n) {
    WIN32_FIND_DATAA fd;
    HANDLE h = FindFirstFileA((path + "\\*").c_str(), &fd);
    if (h == INVALID_HANDLE_VALUE) return;
    do {
        if (!std::strcmp(fd.cFileName, ".") ||
            !std::strcmp(fd.cFileName, ".."))
            continue;
        std::string full = path + "\\" + fd.cFileName;
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY)
            countTree(full, n);
        else
            ++n;
    } while (FindNextFileA(h, &fd));
    FindClose(h);
}

bool deleteOneFile(const std::string& path) {
    SetFileAttributesA(path.c_str(), FILE_ATTRIBUTE_NORMAL);
    if (DeleteFileA(path.c_str())) return true;
    Sleep(250);
    SetFileAttributesA(path.c_str(), FILE_ATTRIBUTE_NORMAL);
    return DeleteFileA(path.c_str()) != 0;
}

void deleteTreeRec(const std::string& dir, const std::string& skip,
                   UninUi* ui) {
    WIN32_FIND_DATAA fd;
    HANDLE h = FindFirstFileA((dir + "\\*").c_str(), &fd);
    if (h == INVALID_HANDLE_VALUE) return;
    do {
        if (!std::strcmp(fd.cFileName, ".") ||
            !std::strcmp(fd.cFileName, ".."))
            continue;
        std::string full = dir + "\\" + fd.cFileName;
        if (fd.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) {
            deleteTreeRec(full, skip, ui);
        } else {
            if (!skip.empty() && iequals(full, skip)) continue;
            if (deleteOneFile(full))
                ++ui->done;
            else
                ++ui->failed;
            if (ui->total > 0 && ui->done % 40 == 0 && ui->wnd)
                PostMessageA(ui->wnd, WM_UNIN_PROGRESS, (WPARAM)ui->done,
                             (LPARAM)ui->total);
        }
    } while (FindNextFileA(h, &fd));
    FindClose(h);
    RemoveDirectoryA(dir.c_str());
}

void spawnHuskCleaner(const std::vector<std::string>& roots) {
    if (roots.empty()) return;
    SetEnvironmentVariableA("MTG_HUSK_1", roots[0].c_str());
    SetEnvironmentVariableA("MTG_HUSK_2",
                            roots.size() > 1 ? roots[1].c_str() : "");
    char sysDir[MAX_PATH];
    UINT sn = GetSystemDirectoryA(sysDir, MAX_PATH);
    std::string cmdExe = (sn > 0 && sn < MAX_PATH)
                             ? std::string(sysDir) + "\\cmd.exe"
                             : "cmd.exe";
    std::string script =
        "\"" + cmdExe + "\" /c ping -n 4 127.0.0.1 >nul & rmdir /s /q "
        "\"%MTG_HUSK_1%\" & rmdir /s /q \"%MTG_HUSK_2%\"";
    std::vector<char> buf(script.begin(), script.end());
    buf.push_back(0);
    STARTUPINFOA si;
    PROCESS_INFORMATION pi;
    std::memset(&si, 0, sizeof(si));
    si.cb = sizeof(si);
    si.dwFlags = STARTF_USESHOWWINDOW;
    si.wShowWindow = SW_HIDE;
    std::memset(&pi, 0, sizeof(pi));
    BOOL ok = CreateProcessA(cmdExe.c_str(), buf.data(), 0, 0, FALSE,
                             CREATE_NO_WINDOW, 0, 0, &si, &pi);
    SetEnvironmentVariableA("MTG_HUSK_1", 0);
    SetEnvironmentVariableA("MTG_HUSK_2", 0);
    if (ok) {
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
    }
}

DWORD WINAPI uninThread(LPVOID p) {
    UninUi* ui = (UninUi*)p;
    const UninstallPlan& plan = ui->plan;
    removeUninstallEntry();
    char desk[MAX_PATH];
    if (SUCCEEDED(SHGetFolderPathA(0, CSIDL_DESKTOPDIRECTORY, 0,
                                   SHGFP_TYPE_CURRENT, desk))) {
        const char* names[] = {"Shandalar.lnk", "Magic Duel.lnk",
                               "Magic Deck Builder.lnk"};
        for (size_t i = 0; i < sizeof(names) / sizeof(names[0]); ++i) {
            std::string lnk = joinPath(desk, names[i]);
            if (fileExists(lnk) && DeleteFileA(lnk.c_str()))
                ++ui->shortcuts;
        }
    }
    countTree(plan.root, ui->total);
    if (ui->removeMod) countTree(plan.modDir, ui->total);
    std::string self = exePath();
    deleteTreeRec(plan.root, self, ui);
    RemoveDirectoryA(plan.root.c_str());
    if (ui->removeMod) {
        deleteTreeRec(plan.modDir, self, ui);
        RemoveDirectoryA(plan.modDir.c_str());
    }
    if (dirExists(plan.root)) ui->husks.push_back(plan.root);
    if (ui->removeMod && dirExists(plan.modDir))
        ui->husks.push_back(plan.modDir);
    logInfo("uninstall: removed %lld of %lld files (%lld failed), %d "
            "shortcuts, %d husks left",
            ui->done, ui->total, ui->failed, ui->shortcuts,
            (int)ui->husks.size());
    if (ui->wnd) PostMessageA(ui->wnd, WM_UNIN_DONE, 0, 0);
    return 0;
}

LRESULT CALLBACK uninWndProc(HWND wnd, UINT msg, WPARAM wp, LPARAM lp) {
    UninUi* ui = (UninUi*)GetWindowLongPtrA(wnd, GWLP_USERDATA);
    switch (msg) {
        case WM_CREATE: {
            CREATESTRUCTA* cs = (CREATESTRUCTA*)lp;
            ui = (UninUi*)cs->lpCreateParams;
            ui->wnd = wnd;
            SetWindowLongPtrA(wnd, GWLP_USERDATA, (LONG_PTR)ui);
            HINSTANCE hi = cs->hInstance;
            std::string text =
                "Remove the game installed at " + ui->plan.root +
                "? This includes any saved games stored inside that "
                "folder.";
            HWND label = CreateWindowA("STATIC", text.c_str(), WS_CHILD |
                                       WS_VISIBLE | SS_LEFT, 20, 16, 544,
                                       52, wnd, 0, hi, 0);
            SendMessageA(label, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            int y = 76;
            if (ui->plan.offerMod) {
                ui->modCheck = CreateWindowA(
                    "BUTTON", "Also remove the mod folder", WS_CHILD |
                    WS_VISIBLE | BS_AUTOCHECKBOX, 20, y, 544, 24, wnd,
                    (HMENU)200, hi, 0);
                SendMessageA(ui->modCheck, WM_SETFONT, (WPARAM)g_fontUI,
                             TRUE);
                HWND path = CreateWindowA(
                    "STATIC", ui->plan.modDir.c_str(), WS_CHILD |
                    WS_VISIBLE | SS_LEFT, 44, y + 26, 520, 20, wnd, 0,
                    hi, 0);
                SendMessageA(path, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
                y += 56;
            }
            HWND note = CreateWindowA(
                "STATIC",
                "The desktop shortcuts for the game are removed too.",
                WS_CHILD | WS_VISIBLE | SS_LEFT, 20, y + 4, 544, 22, wnd,
                0, hi, 0);
            SendMessageA(note, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            ui->prog = CreateWindowA(PROGRESS_CLASSA, 0, WS_CHILD |
                                     PBS_SMOOTH, 20, 196, 544, 20, wnd, 0,
                                     hi, 0);
            SendMessageA(ui->prog, PBM_SETRANGE32, 0, 1000);
            ShowWindow(ui->prog, SW_HIDE);
            ui->label = CreateWindowA("STATIC", "", WS_CHILD | WS_VISIBLE |
                                      SS_LEFT, 20, 224, 544, 66, wnd, 0,
                                      hi, 0);
            SendMessageA(ui->label, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            ui->okBtn = CreateWindowA("BUTTON", "Uninstall", WS_CHILD |
                                      WS_VISIBLE | BS_DEFPUSHBUTTON, 308,
                                      356, 120, 34, wnd, (HMENU)IDOK, hi,
                                      0);
            SendMessageA(ui->okBtn, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            ui->cancelBtn = CreateWindowA("BUTTON", "Cancel", WS_CHILD |
                                          WS_VISIBLE | BS_PUSHBUTTON, 444,
                                          356, 120, 34, wnd,
                                          (HMENU)IDCANCEL, hi, 0);
            SendMessageA(ui->cancelBtn, WM_SETFONT, (WPARAM)g_fontUI, TRUE);
            return 0;
        }
        case WM_COMMAND:
            if (LOWORD(wp) == IDOK && ui && !ui->running &&
                !ui->finished) {
                ui->running = true;
                ui->removeMod = ui->modCheck &&
                    SendMessageA(ui->modCheck, BM_GETCHECK, 0, 0) ==
                        BST_CHECKED;
                EnableWindow(ui->okBtn, FALSE);
                EnableWindow(ui->cancelBtn, FALSE);
                if (ui->modCheck) EnableWindow(ui->modCheck, FALSE);
                ShowWindow(ui->prog, SW_SHOW);
                SetWindowTextA(ui->label, "Removing...");
                HANDLE th = CreateThread(0, 0, uninThread, ui, 0, 0);
                if (th) CloseHandle(th);
                return 0;
            }
            if (LOWORD(wp) == IDCANCEL && ui && !ui->running) {
                DestroyWindow(wnd);
                return 0;
            }
            break;
        case WM_UNIN_PROGRESS:
            if (ui && ui->prog) {
                int done = (int)wp, total = (int)lp;
                if (total > 0)
                    SendMessageA(ui->prog, PBM_SETPOS,
                                 done * 1000 / total, 0);
            }
            return 0;
        case WM_UNIN_DONE: {
            if (!ui) return 0;
            ui->running = false;
            ui->finished = true;
            SendMessageA(ui->prog, PBM_SETPOS, 1000, 0);
            std::string text = "Done. The game has been removed.";
            if (ui->shortcuts > 0)
                text += " Its desktop shortcuts were removed too.";
            if (ui->removeMod)
                text += " The mod folder was removed as well.";
            if (ui->failed > 0)
                text += " Some files could not be removed; delete the "
                        "leftovers by hand.";
            SetWindowTextA(ui->label, text.c_str());
            SetWindowTextA(ui->cancelBtn, "Close");
            EnableWindow(ui->cancelBtn, TRUE);
            return 0;
        }
        case WM_CLOSE:
            if (ui && ui->running) return 0;
            DestroyWindow(wnd);
            return 0;
        case WM_DESTROY:
            if (ui && ui->finished && !ui->husks.empty())
                spawnHuskCleaner(ui->husks);
            return 0;
    }
    return DefWindowProcA(wnd, msg, wp, lp);
}

}  // namespace

int runUninstallGui(const UninstallPlan& plan) {
    static bool registered = false;
    HINSTANCE hi = GetModuleHandleA(0);
    if (!registered) {
        INITCOMMONCONTROLSEX icc = {sizeof(icc), ICC_PROGRESS_CLASS |
                                        ICC_STANDARD_CLASSES};
        InitCommonControlsEx(&icc);
        WNDCLASSA wc;
        std::memset(&wc, 0, sizeof(wc));
        wc.lpfnWndProc = uninWndProc;
        wc.hInstance = hi;
        wc.hCursor = LoadCursorA(0, IDC_ARROW);
        wc.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
        wc.lpszClassName = "MtgUninstallWindow";
        RegisterClassA(&wc);
        registered = true;
    }
    if (!g_fontUI)
        g_fontUI = CreateFontA(-16, 0, 0, 0, FW_NORMAL, 0, 0, 0,
                               DEFAULT_CHARSET, 0, 0, 0, 0, "Segoe UI");
    UninUi* ui = new UninUi();
    ui->plan = plan;
    int w = 600, h = 448;
    int x = (GetSystemMetrics(SM_CXSCREEN) - w) / 2;
    int y = (GetSystemMetrics(SM_CYSCREEN) - h) / 2;
    HWND wnd = CreateWindowExA(WS_EX_DLGMODALFRAME, "MtgUninstallWindow",
                               "Uninstall Magic: The Gathering (1997)",
                               WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU,
                               x, y, w, h, g_mainWnd, 0, hi, ui);
    if (!wnd) {
        delete ui;
        return 1;
    }
    if (g_mainWnd) EnableWindow(g_mainWnd, FALSE);
    ShowWindow(wnd, SW_SHOW);
    SetForegroundWindow(wnd);
    MSG m;
    while (IsWindow(wnd) && GetMessageA(&m, 0, 0, 0)) {
        TranslateMessage(&m);
        DispatchMessageA(&m);
    }
    bool wantsExit = ui->finished && ui->removeMod &&
                     iequals(dirName(exePath()), ui->plan.modDir);
    delete ui;
    if (g_mainWnd) EnableWindow(g_mainWnd, TRUE);
    if (wantsExit) g_uninstallWantsExit = true;
    return 0;
}

// ------------------------------------------------------------ main -----
int runGui(Options& o, const std::string& mode) {
    g_guiOpts = &o;
    g_guiMode = mode;
    INITCOMMONCONTROLSEX icc = {sizeof(icc), ICC_PROGRESS_CLASS |
                                    ICC_STANDARD_CLASSES};
    InitCommonControlsEx(&icc);
    HINSTANCE hi = GetModuleHandleA(0);
    WNDCLASSA wc;
    std::memset(&wc, 0, sizeof(wc));
    wc.lpfnWndProc = guiWndProc;
    wc.hInstance = hi;
    wc.hCursor = LoadCursorA(0, IDC_ARROW);
    wc.hbrBackground = (HBRUSH)(COLOR_BTNFACE + 1);
    wc.lpszClassName = "MtgMainWindow";
    RegisterClassA(&wc);
    g_fontUI = CreateFontA(-16, 0, 0, 0, FW_NORMAL, 0, 0, 0,
                           DEFAULT_CHARSET, 0, 0, 0, 0, "Segoe UI");
    g_fontBig = CreateFontA(-22, 0, 0, 0, FW_BOLD, 0, 0, 0,
                            DEFAULT_CHARSET, 0, 0, 0, 0, "Segoe UI");
    g_fontTitle = CreateFontA(-28, 0, 0, 0, FW_BOLD, 0, 0, 0,
                              DEFAULT_CHARSET, 0, 0, 0, 0, "Segoe UI");
    RECT r = {0, 0, 904, 672};
    AdjustWindowRect(&r, WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU |
                       WS_MINIMIZEBOX, FALSE);
    int w = r.right - r.left, h = r.bottom - r.top;
    int x = (GetSystemMetrics(SM_CXSCREEN) - w) / 2;
    int y = (GetSystemMetrics(SM_CYSCREEN) - h) / 2;
    g_mainWnd = CreateWindowExA(0, "MtgMainWindow", kGuiTitle,
                                WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU |
                                WS_MINIMIZEBOX, x, y, w, h, 0, 0, hi, 0);
    if (!g_mainWnd) return 1;
    // WM_CREATE fired during CreateWindowEx, while g_mainWnd was
    // still 0, so the refresh in there was a no-op and the status
    // line and big button started blank. Refresh now that the
    // handle exists. (Found by Harry's first GUI run, 2026-12-24.)
    guiRefresh();
    ShowWindow(g_mainWnd, SW_SHOW);
    SetForegroundWindow(g_mainWnd);
    MSG m;
    while (GetMessageA(&m, 0, 0, 0)) {
        TranslateMessage(&m);
        DispatchMessageA(&m);
    }
    g_mainWnd = 0;
    return 0;
}

#endif  // MTG_GUI_HPP
