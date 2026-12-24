// inject.hpp - prepend-import launch, shared by the launcher and the fix DLL
//
// The prepend-import bootstrap, stripped to the mechanism
// (research/BOOTSTRAP.md section 1, proven on the exact binaries on Win11
// 26200.9974 / 26300.9457). We do NOT write a PE loader, shellcode, a remote
// thread, an APC or a debugger relationship. Windows maps, relocates and
// binds everything; we edit exactly one data-directory entry in a suspended
// process so that the normal loader loads mtgfix.dll first.
//
//   1. Parse the target EXE from file bytes, host side. PE32/I386, no bound
//      imports, every descriptor unbound.
//   2. CreateProcessA(CREATE_SUSPENDED) on the real, byte-identical EXE.
//      Only the EXE image and ntdll are mapped; no game code has run.
//   3. Read the real image base: the suspended thread's EBX points at the
//      32-bit PEB and *(PEB+8) is ImageBaseAddress. Never hardcode 0x400000,
//      even though that is what was always observed - a forced-ASLR policy
//      would make a hardcoded base silently wrong.
//   4. VirtualAllocEx one 64 KiB PAGE_READWRITE block at the first 64 KiB
//      boundary at/after base+SizeOfImage, stepping up to 64 times, refusing
//      anything >= 0x70000000. The payload lives OUTSIDE SizeOfImage and
//      SizeOfImage is never changed; descriptor RVAs are simply
//      payloadAddress - base, and the loader follows import RVAs past the
//      declared image size. That is the one undocumented-ish behaviour this
//      relies on, and it is the behaviour that was measured working.
//   5. Payload: (n+2) descriptors - ours first, then a verbatim copy of the
//      original n, then the zero terminator - plus an 8-byte lookup table and
//      an 8-byte IAT, both { IMAGE_ORDINAL_FLAG32|1, 0 }, plus the ABSOLUTE
//      ASCII path of our DLL. Absolute means no DLL search order, no cwd and
//      no PATH dependence; by-ordinal means no hint/name entry. The import
//      exists only to force the load: mtgfix.dll export ordinal 1 is a dummy.
//   6. Repoint DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT] in the remote
//      headers after verifying it still equals the file's value, restoring
//      the original page protection afterwards.
//   7. ResumeThread. The loader maps every static dependency, applies
//      relocations, binds every IAT, and runs initializers in dependency /
//      descriptor order - ours first in practice, because we are descriptor 0
//      and depend on nothing in the game graph. So in mtgfix's DllMain the
//      game DLLs are mapped and bound but not yet initialized, and no game
//      initializer or WinMain code has run. That is the moment every fix
//      needs (init gate, L6, card art, DPI).
//
// No code bytes, thread contexts, entry point, SizeOfImage or file data are
// changed, here or anywhere else in this project. Baseline files stay
// byte-identical on disk.
//
// Header-only and iostream-free because mtgfix.dll compiles this in too, to
// launch the game's own children (FaceMaker via _spawnl, WinExec targets)
// through exactly the same door. 32-bit only, deliberately: a 32-bit
// launcher gets plain GetThreadContext and DWORD addresses, and the same code
// works in both binaries (BOOTSTRAP.md 2.4).
//
// Failure policy: every step returns a plain sentence saying what failed and
// the Win32 error, the suspended child is terminated rather than left frozen
// on the player's screen, and nothing is retried blindly.

#pragma once

#include "common.hpp"

#ifdef _WIN32

#include <windows.h>
#include <algorithm>
#include <cstdint>
#include <cstring>
#include <string>
#include <utility>
#include <vector>

#if defined(_WIN64)
#error "inject.hpp is 32-bit only: build the launcher and mtgfix.dll for x86/i686."
#endif

namespace mtg {

struct InjectInfo {
    DWORD imageBase;
    DWORD payloadAddress;
    DWORD sizeOfImage;
    int   originalDescriptors;
    InjectInfo() : imageBase(0), payloadAddress(0), sizeOfImage(0),
                   originalDescriptors(0) {}
};

namespace detail {

inline bool fail(std::string* err, const std::string& msg) {
    if (err) *err = msg;
    logError("inject: %s", msg.c_str());
    return false;
}
inline bool failWin32(std::string* err, const char* what) {
    DWORD e = GetLastError();
    return fail(err, std::string(what) + " failed: " + win32ErrorString(e));
}

// ---- the target EXE, as parsed from file bytes ---------------------------
struct PeImage {
    std::vector<uint8_t> bytes;
    DWORD eLfanew;
    DWORD sizeOfImage;
    DWORD entryRva;
    DWORD preferredBase;
    WORD  machine;
    IMAGE_DATA_DIRECTORY importDir;
    std::vector<IMAGE_IMPORT_DESCRIPTOR> descriptors;   // terminator excluded
    std::vector<IMAGE_SECTION_HEADER> sections;
    PeImage() : eLfanew(0), sizeOfImage(0), entryRva(0), preferredBase(0),
                machine(0) { importDir.VirtualAddress = 0; importDir.Size = 0; }
};

template <typename T>
bool readAt(const std::vector<uint8_t>& b, size_t off, T& out) {
    if (off > b.size() || b.size() - off < sizeof(T)) return false;
    std::memcpy(&out, b.data() + off, sizeof(T));
    return true;
}

inline bool rvaToOffset(const PeImage& pe, DWORD rva, size_t& off) {
    for (size_t i = 0; i < pe.sections.size(); ++i) {
        const IMAGE_SECTION_HEADER& s = pe.sections[i];
        DWORD span = s.SizeOfRawData;
        if (rva >= s.VirtualAddress && rva < s.VirtualAddress + span) {
            off = s.PointerToRawData + (rva - s.VirtualAddress);
            return off < pe.bytes.size();
        }
    }
    // Headers are mapped 1:1 at the start of the image.
    if (rva < pe.bytes.size() && rva < 0x1000) { off = rva; return true; }
    return false;
}

inline bool parsePe32(const std::string& path, PeImage& pe, std::string* err) {
    if (!readFileBytes(path, pe.bytes) || pe.bytes.empty())
        return fail(err, "could not read " + path);
    IMAGE_DOS_HEADER dos;
    if (!readAt(pe.bytes, 0, dos) || dos.e_magic != IMAGE_DOS_SIGNATURE)
        return fail(err, baseName(path) + " is not a Windows program (no MZ header)");
    if (dos.e_lfanew <= 0)
        return fail(err, baseName(path) + " has no PE header");
    pe.eLfanew = (DWORD)dos.e_lfanew;

    DWORD sig = 0;
    IMAGE_FILE_HEADER fh;
    IMAGE_OPTIONAL_HEADER32 oh;
    if (!readAt(pe.bytes, pe.eLfanew, sig) || sig != IMAGE_NT_SIGNATURE)
        return fail(err, baseName(path) + " is not a PE program");
    if (!readAt(pe.bytes, pe.eLfanew + 4, fh))
        return fail(err, baseName(path) + " is truncated (file header)");
    if (fh.Machine != IMAGE_FILE_MACHINE_I386)
        return fail(err, baseName(path) + " is not a 32-bit x86 program");
    if (fh.SizeOfOptionalHeader < sizeof(IMAGE_OPTIONAL_HEADER32))
        return fail(err, baseName(path) + " has a short optional header");
    if (!readAt(pe.bytes, pe.eLfanew + 4 + sizeof(IMAGE_FILE_HEADER), oh))
        return fail(err, baseName(path) + " is truncated (optional header)");
    if (oh.Magic != IMAGE_NT_OPTIONAL_HDR32_MAGIC)
        return fail(err, baseName(path) + " is not PE32");
    // Exactly 16 directories were once required; the originals have 16. We need
    // import (1) and bound import (11) to be addressable, so require 12 and
    // log the real number rather than refusing a binary we could handle.
    if (oh.NumberOfRvaAndSizes < 12)
        return fail(err, baseName(path) + " has too few data directories to inspect safely");
    if (oh.NumberOfRvaAndSizes != 16)
        logWarn("inject: %s has %lu data directories (originals have 16)",
                baseName(path).c_str(), (unsigned long)oh.NumberOfRvaAndSizes);

    if (oh.DataDirectory[IMAGE_DIRECTORY_ENTRY_TLS].VirtualAddress)
        logWarn("inject: %s has a TLS directory (the originals do not); its "
                "callbacks may run game code around our DllMain",
                baseName(path).c_str());
    pe.machine = fh.Machine;
    pe.sizeOfImage = oh.SizeOfImage;
    pe.entryRva = oh.AddressOfEntryPoint;
    pe.preferredBase = oh.ImageBase;
    pe.importDir = oh.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT];

    // Bound imports would let the loader skip name resolution and trust
    // pre-bound addresses - exactly the assumption our prepended descriptor
    // breaks. The originals have none; refuse loudly if one ever shows up.
    const IMAGE_DATA_DIRECTORY& bound =
        oh.DataDirectory[IMAGE_DIRECTORY_ENTRY_BOUND_IMPORT];
    if (bound.VirtualAddress != 0 || bound.Size != 0)
        return fail(err, baseName(path) +
                             " has bound imports, which this loader cannot safely prepend to");

    size_t secOff = pe.eLfanew + 4 + sizeof(IMAGE_FILE_HEADER) + fh.SizeOfOptionalHeader;
    for (WORD i = 0; i < fh.NumberOfSections; ++i) {
        IMAGE_SECTION_HEADER s;
        if (!readAt(pe.bytes, secOff + i * sizeof(s), s))
            return fail(err, baseName(path) + " is truncated (section table)");
        pe.sections.push_back(s);
    }

    if (pe.importDir.VirtualAddress == 0) {
        // No imports at all. Prepending still works (we become the only
        // descriptor); none of the game binaries look like this.
        logWarn("inject: %s imports nothing; our DLL will be its only import",
                baseName(path).c_str());
        return true;
    }
    size_t off = 0;
    if (!rvaToOffset(pe, pe.importDir.VirtualAddress, off))
        return fail(err, baseName(path) + " import table is not inside any section");
    for (int i = 0; i < 128; ++i) {
        IMAGE_IMPORT_DESCRIPTOR d;
        if (!readAt(pe.bytes, off + i * sizeof(d), d))
            return fail(err, baseName(path) + " import table runs off the end of the file");
        if (d.Name == 0 && d.FirstThunk == 0 && d.OriginalFirstThunk == 0) return true;
        if (d.Name == 0 || d.FirstThunk == 0)
            return fail(err, baseName(path) + " has a malformed import descriptor");
        if (d.TimeDateStamp != 0)
            return fail(err, baseName(path) +
                                 " has a bound import descriptor (TimeDateStamp set), refusing");
        pe.descriptors.push_back(d);
    }
    return fail(err, baseName(path) + " has more than 128 import descriptors, refusing");
}

// The import name is an ANSI string the loader converts through the system
// code page, so a non-ASCII folder would come back mangled. Try the 8.3 short
// path before giving up, and say plainly what to do if that fails too.
inline bool usableDllPath(const std::string& in, std::string& out, std::string* err) {
    out = in;
    bool absolute = (in.size() > 2 && in[1] == ':' && (in[2] == '\\' || in[2] == '/')) ||
                    (in.size() > 2 && in[0] == '\\' && in[1] == '\\');
    if (!absolute)
        return fail(err, "the fix DLL path must be absolute, got: " + in);
    if (in.find('"') != std::string::npos)
        return fail(err, "the fix DLL path contains a quote: " + in);
    if (isPrintableAscii(in)) return true;
    char shortBuf[MAX_PATH * 2];
    DWORD n = GetShortPathNameA(in.c_str(), shortBuf, (DWORD)sizeof(shortBuf));
    if (n && n < sizeof(shortBuf) && isPrintableAscii(std::string(shortBuf, n))) {
        out.assign(shortBuf, n);
        logWarn("inject: DLL path is not ASCII, using its short path %s", out.c_str());
        return true;
    }
    return fail(err, "the folder this program is in contains characters the 1997 "
                     "game loader cannot read (" + in + "). Please put the "
                     "restoration in a plain folder such as C:\\Magic\\Restoration.");
}

inline bool readRemote(HANDLE proc, DWORD addr, void* dst, size_t n) {
    SIZE_T got = 0;
    return ReadProcessMemory(proc, (LPCVOID)(uintptr_t)addr, dst, n, &got) && got == n;
}
inline bool writeRemote(HANDLE proc, DWORD addr, const void* src, size_t n) {
    SIZE_T put = 0;
    return WriteProcessMemory(proc, (LPVOID)(uintptr_t)addr, src, n, &put) && put == n;
}

// Build the payload for a given payload address. Factored out (and free of
// process handles) so the layout can be inspected and tested on its own.
//   [0] our descriptor, [1..n] the originals verbatim, [n+1] zero terminator
//   then the lookup table, the IAT, then the DLL path, NUL terminated.
inline std::vector<uint8_t> buildImportPayload(const PeImage& pe, DWORD base,
                                               DWORD payloadAddr,
                                               const std::string& dllPath,
                                               DWORD& descriptorBytes) {
    const size_t count = pe.descriptors.size() + 2;
    descriptorBytes = (DWORD)(count * sizeof(IMAGE_IMPORT_DESCRIPTOR));
    size_t lookupOff = (descriptorBytes + 3) & ~(size_t)3;
    size_t iatOff = lookupOff + 8;
    size_t nameOff = iatOff + 8;
    std::vector<uint8_t> buf(nameOff + dllPath.size() + 1, 0);

    DWORD rva = payloadAddr - base;
    IMAGE_IMPORT_DESCRIPTOR ours;
    std::memset(&ours, 0, sizeof(ours));
    ours.OriginalFirstThunk = rva + (DWORD)lookupOff;
    ours.TimeDateStamp = 0;          // unbound: the loader must resolve it
    ours.ForwarderChain = 0;
    ours.Name = rva + (DWORD)nameOff;
    ours.FirstThunk = rva + (DWORD)iatOff;
    std::memcpy(buf.data(), &ours, sizeof(ours));
    for (size_t i = 0; i < pe.descriptors.size(); ++i)
        std::memcpy(buf.data() + (i + 1) * sizeof(IMAGE_IMPORT_DESCRIPTOR),
                    &pe.descriptors[i], sizeof(IMAGE_IMPORT_DESCRIPTOR));
    // Terminator is already zero.
    DWORD ordinal1 = IMAGE_ORDINAL_FLAG32 | 1;
    std::memcpy(buf.data() + lookupOff, &ordinal1, 4);
    std::memcpy(buf.data() + iatOff, &ordinal1, 4);
    std::memcpy(buf.data() + nameOff, dllPath.c_str(), dllPath.size() + 1);
    return buf;
}

}  // namespace detail

// ------------------------------------------------------------ environment --
// A double-NUL-terminated ANSI environment block: ours inherited, minus the
// names in `drop` and minus anything we are about to set, plus `set`.
// __COMPAT_LAYER is dropped by the launcher on purpose: the proven October
// configuration required it absent, and a shim applied by Windows or by a
// well-meaning compatibility tab changes behaviour underneath the fixes.
inline std::vector<char> buildEnvironmentBlock(
        const std::vector<std::pair<std::string, std::string> >& set,
        const std::vector<std::string>& drop) {
    std::vector<std::string> lines;
    char* block = GetEnvironmentStringsA();
    if (block) {
        for (const char* p = block; *p; p += std::strlen(p) + 1) {
            std::string line = p;
            size_t eq = line.find('=', 1);        // skip "=C:=..." drive entries
            std::string name = (eq == std::string::npos) ? line : line.substr(0, eq);
            bool skip = false;
            for (size_t i = 0; i < drop.size() && !skip; ++i)
                skip = iequals(name, drop[i]);
            for (size_t i = 0; i < set.size() && !skip; ++i)
                skip = iequals(name, set[i].first);
            if (!skip && !line.empty()) lines.push_back(line);
        }
        FreeEnvironmentStringsA(block);
    }
    for (size_t i = 0; i < set.size(); ++i)
        if (!set[i].first.empty()) lines.push_back(set[i].first + "=" + set[i].second);
    // CreateProcess documents the block as sorted by name, case-insensitively.
    // Appending MTGFIX_* after the inherited block left it unsorted; NT's
    // lookup is linear in practice, but there is no reason to depend on that
    // in the one channel every fix is configured through. "=C:" drive entries
    // sort first naturally ('=' < letters).
    std::sort(lines.begin(), lines.end(), [](const std::string& a, const std::string& b) {
        return toLower(a.substr(0, a.find('=', 1))) < toLower(b.substr(0, b.find('=', 1)));
    });
    std::vector<char> out;
    for (size_t i = 0; i < lines.size(); ++i) {
        out.insert(out.end(), lines[i].begin(), lines[i].end());
        out.push_back('\0');
    }
    out.push_back('\0');
    if (out.size() < 2) out.push_back('\0');
    return out;
}

inline std::string quoteArg(const std::string& a) {
    if (!a.empty() && a.find_first_of(" \t\"") == std::string::npos) return a;
    std::string s = "\"";
    size_t slashes = 0;
    for (size_t i = 0; i < a.size(); ++i) {
        if (a[i] == '\\') { ++slashes; continue; }
        if (a[i] == '"') { s.append(slashes * 2 + 1, '\\'); s += '"'; }
        else { s.append(slashes, '\\'); s += a[i]; }
        slashes = 0;
    }
    s.append(slashes * 2, '\\');
    s += '"';
    return s;
}

// ------------------------------------------------------------------ launch --
// Core entry point: full command line supplied by the caller (the DLL's
// _spawnl / WinExec hooks need this, because they must pass the game's own
// argv through untouched).
//
//   exe         absolute path to the original EXE
//   commandLine complete command line, including argv[0]
//   cwd         working directory, or "" to inherit
//   dllAbs      absolute path of mtgfix.dll
//   envBlock    ANSI double-NUL block, or NULL to inherit this process's
//   wait        wait for exit; handles are then closed and *outPi zeroed
//   outPi       receives PROCESS_INFORMATION when not waiting (caller closes)
//   err         plain-language failure sentence
//   exitCode    child's exit code when waiting
inline bool launchInjectedCommandLine(const std::string& exe,
                                      const std::string& commandLine,
                                      const std::string& cwd,
                                      const std::string& dllAbs,
                                      char* envBlock, bool wait,
                                      PROCESS_INFORMATION* outPi,
                                      std::string* err = 0,
                                      DWORD* exitCode = 0,
                                      InjectInfo* info = 0) {
    using namespace detail;
    if (outPi) std::memset(outPi, 0, sizeof(*outPi));
    if (err) err->clear();
    if (!fileExists(exe)) return fail(err, "the game program is missing: " + exe);
    if (!fileExists(dllAbs))
        return fail(err, "the fix library is missing: " + dllAbs +
                             " (it must sit next to MagicRestoration.exe)");

    std::string dllPath;
    if (!usableDllPath(dllAbs, dllPath, err)) return false;

    PeImage pe;
    if (!parsePe32(exe, pe, err)) return false;

    STARTUPINFOA si;
    std::memset(&si, 0, sizeof(si));
    si.cb = sizeof(si);
    PROCESS_INFORMATION pi;
    std::memset(&pi, 0, sizeof(pi));
    std::vector<char> cmd(commandLine.begin(), commandLine.end());
    cmd.push_back('\0');

    // CREATE_SUSPENDED and nothing else. No job object, no child-process
    // restriction, no inherited-handle list: those are what broke conhost and
    // FaceMaker in the old project (BOOTSTRAP.md 2.4 / section 2 item 4).
    if (!CreateProcessA(exe.c_str(), cmd.data(), 0, 0, FALSE, CREATE_SUSPENDED,
                        envBlock, cwd.empty() ? 0 : cwd.c_str(), &si, &pi))
        return failWin32(err, ("starting " + baseName(exe)).c_str());

    // From here on, any failure must not leave a frozen process behind.
    struct Guard {
        PROCESS_INFORMATION* pi; bool armed;
        ~Guard() {
            if (!armed) return;
            TerminateProcess(pi->hProcess, 0x4D5447 /*"MTG"*/);
            WaitForSingleObject(pi->hProcess, 5000);
            CloseHandle(pi->hThread);
            CloseHandle(pi->hProcess);
        }
    } guard = {&pi, true};

    // -- real image base, via the suspended thread's PEB pointer ------------
    CONTEXT ctx;
    std::memset(&ctx, 0, sizeof(ctx));
    ctx.ContextFlags = CONTEXT_INTEGER;
    if (!GetThreadContext(pi.hThread, &ctx))
        return failWin32(err, "reading the new process's starting state");
    DWORD peb = ctx.Ebx;
    DWORD base = 0;
    if (peb == 0 || !readRemote(pi.hProcess, peb + 8, &base, 4) || base == 0)
        return fail(err, "could not find where Windows loaded " + baseName(exe));

    // Identity-check the remote headers against the file we parsed, so we can
    // never patch some other image that happens to be at that address.
    IMAGE_DOS_HEADER rdos;
    DWORD rsig = 0;
    IMAGE_FILE_HEADER rfh;
    IMAGE_OPTIONAL_HEADER32 roh;
    if (!readRemote(pi.hProcess, base, &rdos, sizeof(rdos)) ||
        rdos.e_magic != IMAGE_DOS_SIGNATURE || (DWORD)rdos.e_lfanew != pe.eLfanew ||
        !readRemote(pi.hProcess, base + pe.eLfanew, &rsig, 4) || rsig != IMAGE_NT_SIGNATURE ||
        !readRemote(pi.hProcess, base + pe.eLfanew + 4, &rfh, sizeof(rfh)) ||
        !readRemote(pi.hProcess, base + pe.eLfanew + 4 + sizeof(IMAGE_FILE_HEADER),
                    &roh, sizeof(roh)))
        return fail(err, "the loaded copy of " + baseName(exe) + " could not be verified");
    if (rfh.Machine != pe.machine || roh.SizeOfImage != pe.sizeOfImage ||
        roh.AddressOfEntryPoint != pe.entryRva)
        return fail(err, "the loaded copy of " + baseName(exe) +
                             " does not match the file on disk; refusing to touch it");
    if (roh.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].VirtualAddress !=
            pe.importDir.VirtualAddress ||
        roh.DataDirectory[IMAGE_DIRECTORY_ENTRY_IMPORT].Size != pe.importDir.Size)
        return fail(err, baseName(exe) + " import table was already altered before we got there");

    // -- one RW block beyond the image ---------------------------------------
    const DWORD k64k = 65536;
    DWORD first = (base + pe.sizeOfImage + k64k - 1) & ~(k64k - 1);
    DWORD payload = 0;
    for (int i = 0; i < 64; ++i) {
        DWORD want = first + (DWORD)i * k64k;
        if (want >= 0x70000000u || want < base) break;
        LPVOID got = VirtualAllocEx(pi.hProcess, (LPVOID)(uintptr_t)want, k64k,
                                    MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
        if (got) { payload = (DWORD)(uintptr_t)got; break; }
    }
    if (!payload)
        return fail(err, "no room after " + baseName(exe) +
                             " in memory for the fix library entry: " +
                             win32ErrorString(GetLastError()));

    DWORD descriptorBytes = 0;
    std::vector<uint8_t> buf = buildImportPayload(pe, base, payload, dllPath, descriptorBytes);
    if (buf.size() > k64k)
        return fail(err, "import table payload is implausibly large, refusing");
    if (!writeRemote(pi.hProcess, payload, buf.data(), buf.size()))
        return failWin32(err, "writing the fix library entry");
    std::vector<uint8_t> back(buf.size());
    if (!readRemote(pi.hProcess, payload, back.data(), back.size()) || back != buf)
        return fail(err, "the fix library entry did not read back as written");

    // -- repoint the import directory, then put the protection back ----------
    DWORD dirAddr = base + pe.eLfanew + 4 + sizeof(IMAGE_FILE_HEADER) +
                    (DWORD)offsetof(IMAGE_OPTIONAL_HEADER32, DataDirectory) +
                    IMAGE_DIRECTORY_ENTRY_IMPORT * sizeof(IMAGE_DATA_DIRECTORY);
    IMAGE_DATA_DIRECTORY current;
    if (!readRemote(pi.hProcess, dirAddr, &current, sizeof(current)) ||
        current.VirtualAddress != pe.importDir.VirtualAddress ||
        current.Size != pe.importDir.Size)
        return fail(err, baseName(exe) + " import directory changed under us; refusing");
    DWORD oldProtect = 0;
    if (!VirtualProtectEx(pi.hProcess, (LPVOID)(uintptr_t)dirAddr, sizeof(current),
                          PAGE_READWRITE, &oldProtect))
        return failWin32(err, "unlocking the program headers");
    IMAGE_DATA_DIRECTORY replacement;
    replacement.VirtualAddress = payload - base;
    replacement.Size = descriptorBytes;
    bool wrote = writeRemote(pi.hProcess, dirAddr, &replacement, sizeof(replacement));
    DWORD writeErr = GetLastError(); // before the restore call can clobber it
    DWORD ignored = 0;
    VirtualProtectEx(pi.hProcess, (LPVOID)(uintptr_t)dirAddr, sizeof(current),
                     oldProtect, &ignored);
    if (!wrote) { SetLastError(writeErr);
                  return failWin32(err, "pointing the loader at the fix library"); }

    if (info) {
        info->imageBase = base;
        info->payloadAddress = payload;
        info->sizeOfImage = pe.sizeOfImage;
        info->originalDescriptors = (int)pe.descriptors.size();
    }
    logInfo("inject: %s base=0x%08lx SizeOfImage=0x%lx preferred=0x%08lx "
            "original imports=%d payload=0x%08lx (RVA 0x%lx) dll=%s cmd=%s cwd=%s",
            baseName(exe).c_str(), (unsigned long)base, (unsigned long)pe.sizeOfImage,
            (unsigned long)pe.preferredBase, (int)pe.descriptors.size(),
            (unsigned long)payload, (unsigned long)(payload - base), dllPath.c_str(),
            commandLine.c_str(), cwd.empty() ? "(inherited)" : cwd.c_str());

    if (ResumeThread(pi.hThread) == (DWORD)-1)
        return failWin32(err, "letting the game start");
    guard.armed = false;

    if (wait) {
        WaitForSingleObject(pi.hProcess, INFINITE);
        DWORD code = 0;
        GetExitCodeProcess(pi.hProcess, &code);
        if (exitCode) *exitCode = code;
        logInfo("inject: %s exited with code %lu (0x%08lx)", baseName(exe).c_str(),
                (unsigned long)code, (unsigned long)code);
        CloseHandle(pi.hThread);
        CloseHandle(pi.hProcess);
        if (outPi) std::memset(outPi, 0, sizeof(*outPi));
        return true;
    }
    if (outPi) *outPi = pi;
    else { CloseHandle(pi.hThread); CloseHandle(pi.hProcess); }
    return true;
}

// SPEC.md signature: arguments only ("" or "/1"), argv[0] is the quoted EXE
// path - which is exactly the command line the proven October runs used.
inline bool launchInjected(const std::string& exe, const std::string& args,
                           const std::string& cwd, const std::string& dllAbs,
                           char* envBlock, bool wait, PROCESS_INFORMATION* outPi,
                           std::string* err = 0, DWORD* exitCode = 0,
                           InjectInfo* info = 0) {
    std::string cmd = quoteArg(exe);
    if (!trim(args).empty()) cmd += " " + trim(args);
    return launchInjectedCommandLine(exe, cmd, cwd, dllAbs, envBlock, wait, outPi,
                                     err, exitCode, info);
}

}  // namespace mtg

#endif  // _WIN32
