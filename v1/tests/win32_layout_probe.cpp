// tests/win32_layout_probe.cpp - compiled with the REAL llvm-mingw
// windows.h (never run on Linux). Two jobs:
//
//   1. Prove tests/win32_stub/windows.h has the same PE struct layouts as
//      the real headers, so the host tests that compile src/inject.hpp
//      against the stub are testing the product and not a fantasy ABI.
//      The numbers here and in test_main.cpp must stay identical.
//   2. Prove src/inject.hpp still compiles standalone for i686, in a TU
//      that is neither the launcher nor the DLL.

#include <windows.h>
#include <cstddef>
#include <cstdio>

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
static_assert(IMAGE_ORDINAL_FLAG32 == 0x80000000u, "ordinal flag");
static_assert(IMAGE_DIRECTORY_ENTRY_IMPORT == 1, "import dir");
static_assert(IMAGE_DIRECTORY_ENTRY_BOUND_IMPORT == 11, "bound import dir");
static_assert(IMAGE_DIRECTORY_ENTRY_TLS == 9, "tls dir");
static_assert(sizeof(void*) == 4, "this probe must be built for i686");

#include "inject.hpp"

int main() {
    std::printf("layout probe: PE structs match the host-test stub; "
                "inject.hpp compiles for i686 (quoteArg: %s)\n",
                mtg::quoteArg("C:\\Program Files\\magic.exe").c_str());
    return 0;
}
