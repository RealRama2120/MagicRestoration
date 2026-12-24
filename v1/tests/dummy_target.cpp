// tests/dummy_target.cpp - a harmless 32-bit Windows EXE standing in for
// magic.exe. Built by run-tests.sh with llvm-mingw and fed to the product's
// real PE parser (parse only; nothing runs it on Linux).
//
// It is also the obvious first thing to launch through launchInjected() on
// a real Windows PC or under Wine before ever pointing the launcher at the
// game: it prints whether mtgfix.dll is in the process, its own image base,
// its arguments, its working directory and the MTGFIX_* environment, then
// exits 0. If mtgfix is loaded here, the prepend-import bootstrap works and
// any remaining problem is in the fixes, not the loader.

#include <windows.h>
#include <cstdio>

int main(int argc, char** argv) {
    char cwd[MAX_PATH] = "";
    GetCurrentDirectoryA(MAX_PATH, cwd);
    HMODULE fix = GetModuleHandleA("mtgfix.dll");
    std::printf("dummy_target: base=%p mtgfix.dll=%s (%p) cwd=%s\n",
                (void*)GetModuleHandleA(nullptr),
                fix ? "LOADED" : "not loaded", (void*)fix, cwd);
    for (int i = 0; i < argc; ++i) std::printf("  argv[%d]=%s\n", i, argv[i]);
    const char* names[] = {"MTGFIX_MODE", "MTGFIX_LOG_DIR", "MTGFIX_GAME_DIR",
                           "MTGFIX_DLL", "MTGFIX_VERBOSE", "__COMPAT_LAYER"};
    for (const char* n : names) {
        char v[MAX_PATH] = "";
        DWORD got = GetEnvironmentVariableA(n, v, MAX_PATH);
        std::printf("  %s=%s\n", n, got ? v : "(unset)");
    }
    // Touch the APIs the game imports so this binary has a realistic,
    // multi-DLL unbound import table for the parser to walk.
    std::printf("  screen %dx%d, tick %lu\n", GetSystemMetrics(SM_CXSCREEN),
                GetSystemMetrics(SM_CYSCREEN), (unsigned long)GetTickCount());
    HANDLE m = CreateFileMappingA(INVALID_HANDLE_VALUE, nullptr,
                                  PAGE_READWRITE, 0, 4096, nullptr);
    if (m) CloseHandle(m);
    return 0;
}
