// tests/win32_stub/windows.h - NOT a Windows SDK. Test-only shim.
//
// src/inject.hpp is entirely #ifdef _WIN32, but its PE parser
// (detail::parsePe32), import-payload builder (detail::buildImportPayload),
// usableDllPath, quoteArg and buildEnvironmentBlock are pure logic over
// bytes. Rather than reimplement them in the test (which would test the
// copy, not the product), test_main.cpp compiles the REAL inject.hpp on
// Linux against this shim: exact PE struct layouts + declarations for the
// process APIs, which are never called by the tested functions and are
// stubbed to fail if anything ever does call them.
//
// Layout fidelity is not taken on faith: run-tests.sh also compiles
// tests/win32_layout_probe.cpp with the real llvm-mingw windows.h, and both
// files static_assert the same sizes/offsets. If this shim ever drifts from
// the real headers, one of the two builds stops compiling.
//
// Never put this directory on the product include path.

#pragma once

#include <cstddef>
#include <cstdint>

typedef uint32_t DWORD;
typedef uint16_t WORD;
typedef uint8_t  BYTE;
typedef int32_t  LONG;
typedef int      BOOL;
typedef unsigned int UINT;
typedef void*    HANDLE;
typedef void*    HMODULE;
typedef void*    LPVOID;
typedef const void* LPCVOID;
typedef char*    LPSTR;
typedef const char* LPCSTR;
typedef std::size_t SIZE_T;

#define FALSE 0
#define TRUE 1
#define MAX_PATH 260
#define INFINITE 0xFFFFFFFFu
#define CREATE_SUSPENDED 0x00000004u
#define CONTEXT_INTEGER 0x00010002u
#define MEM_COMMIT 0x00001000u
#define MEM_RESERVE 0x00002000u
#define PAGE_READWRITE 0x04u

#define IMAGE_DOS_SIGNATURE 0x5A4D
#define IMAGE_NT_SIGNATURE 0x00004550u
#define IMAGE_FILE_MACHINE_I386 0x014c
#define IMAGE_NT_OPTIONAL_HDR32_MAGIC 0x10b
#define IMAGE_DIRECTORY_ENTRY_IMPORT 1
#define IMAGE_DIRECTORY_ENTRY_BOUND_IMPORT 11
#define IMAGE_DIRECTORY_ENTRY_TLS 9
#define IMAGE_DIRECTORY_ENTRY_BASERELOC 5
#define IMAGE_DIRECTORY_ENTRY_EXPORT 0
#define IMAGE_DIRECTORY_ENTRY_IAT 12
#define IMAGE_DIRECTORY_ENTRY_DELAY_IMPORT 13
#define MEM_RELEASE 0x00008000u
#define PAGE_EXECUTE_READ 0x20u
#define PAGE_EXECUTE_READWRITE 0x40u
#define PAGE_NOACCESS 0x01u
#define PAGE_READONLY 0x02u
#define ERROR_SUCCESS 0u
#define IMAGE_ORDINAL_FLAG32 0x80000000u

struct IMAGE_DATA_DIRECTORY { DWORD VirtualAddress; DWORD Size; };

struct IMAGE_DOS_HEADER {
    WORD e_magic;
    BYTE _pad[0x3c - 2];
    LONG e_lfanew;
};

struct IMAGE_FILE_HEADER {
    WORD Machine;
    WORD NumberOfSections;
    DWORD TimeDateStamp;
    DWORD PointerToSymbolTable;
    DWORD NumberOfSymbols;
    WORD SizeOfOptionalHeader;
    WORD Characteristics;
};

struct IMAGE_OPTIONAL_HEADER32 {
    WORD Magic;
    BYTE MajorLinkerVersion;
    BYTE MinorLinkerVersion;
    DWORD SizeOfCode;
    DWORD SizeOfInitializedData;
    DWORD SizeOfUninitializedData;
    DWORD AddressOfEntryPoint;
    DWORD BaseOfCode;
    DWORD BaseOfData;
    DWORD ImageBase;
    DWORD SectionAlignment;
    DWORD FileAlignment;
    WORD MajorOperatingSystemVersion;
    WORD MinorOperatingSystemVersion;
    WORD MajorImageVersion;
    WORD MinorImageVersion;
    WORD MajorSubsystemVersion;
    WORD MinorSubsystemVersion;
    DWORD Win32VersionValue;
    DWORD SizeOfImage;
    DWORD SizeOfHeaders;
    DWORD CheckSum;
    WORD Subsystem;
    WORD DllCharacteristics;
    DWORD SizeOfStackReserve;
    DWORD SizeOfStackCommit;
    DWORD SizeOfHeapReserve;
    DWORD SizeOfHeapCommit;
    DWORD LoaderFlags;
    DWORD NumberOfRvaAndSizes;
    IMAGE_DATA_DIRECTORY DataDirectory[16];
};

struct IMAGE_SECTION_HEADER {
    BYTE Name[8];
    DWORD VirtualSize;            // union { DWORD PhysicalAddr; DWORD VirtualSize; }
    DWORD VirtualAddress;
    DWORD SizeOfRawData;
    DWORD PointerToRawData;
    DWORD PointerToRelocations;
    DWORD PointerToLinenumbers;
    WORD NumberOfRelocations;
    WORD NumberOfLinenumbers;
    DWORD Characteristics;
};

struct IMAGE_IMPORT_DESCRIPTOR {
    DWORD OriginalFirstThunk;     // union { DWORD Characteristics; DWORD OriginalFirstThunk; }
    DWORD TimeDateStamp;
    DWORD ForwarderChain;
    DWORD Name;
    DWORD FirstThunk;
};

// Only the fields inject.hpp touches. Layout of these does not matter: no
// process is ever created in the host tests.
struct STARTUPINFOA { DWORD cb; char _pad[100]; };
struct PROCESS_INFORMATION {
    HANDLE hProcess; HANDLE hThread; DWORD dwProcessId; DWORD dwThreadId;
};
struct CONTEXT { DWORD ContextFlags; DWORD _pad[40]; DWORD Ebx; };

// Process APIs: present so inject.hpp compiles, failing so a test can never
// silently "launch" anything on the host.
inline DWORD GetLastError() { return 0; }
inline void SetLastError(DWORD) {}
inline DWORD GetCurrentProcessId() { return 0; }
inline HANDLE GetCurrentProcess() { return nullptr; }
inline BOOL VirtualFreeEx(HANDLE, LPVOID, SIZE_T, DWORD) { return FALSE; }
inline BOOL FlushInstructionCache(HANDLE, LPCVOID, SIZE_T) { return FALSE; }
inline void Sleep(DWORD) {}
inline BOOL CloseHandle(HANDLE) { return FALSE; }
inline DWORD GetShortPathNameA(LPCSTR, LPSTR, DWORD) { return 0; }
inline char* GetEnvironmentStringsA() { return nullptr; }
inline BOOL FreeEnvironmentStringsA(char*) { return FALSE; }
inline BOOL CreateProcessA(LPCSTR, LPSTR, void*, void*, BOOL, DWORD, LPVOID,
                           LPCSTR, STARTUPINFOA*, PROCESS_INFORMATION*) { return FALSE; }
inline BOOL GetThreadContext(HANDLE, CONTEXT*) { return FALSE; }
inline BOOL ReadProcessMemory(HANDLE, LPCVOID, LPVOID, SIZE_T, SIZE_T*) { return FALSE; }
inline BOOL WriteProcessMemory(HANDLE, LPVOID, LPCVOID, SIZE_T, SIZE_T*) { return FALSE; }
inline LPVOID VirtualAllocEx(HANDLE, LPVOID, SIZE_T, DWORD, DWORD) { return nullptr; }
inline BOOL VirtualProtectEx(HANDLE, LPVOID, SIZE_T, DWORD, DWORD*) { return FALSE; }
inline DWORD ResumeThread(HANDLE) { return (DWORD)-1; }
inline DWORD WaitForSingleObject(HANDLE, DWORD) { return 0; }
inline BOOL TerminateProcess(HANDLE, UINT) { return FALSE; }
inline BOOL GetExitCodeProcess(HANDLE, DWORD*) { return FALSE; }
