# MTG Restoration v1 - MagicRestoration.exe + mtgfix.dll
#
# Two ways to build, both 32-bit (the game is 32-bit, and a 32-bit launcher is
# what lets the same inject.hpp serve the launcher and the DLL's child hooks):
#
#   Linux cross-compile (what build.sh does, no CMake needed):
#       ./build.sh
#     or with CMake:
#       cmake -B build-cmake -DCMAKE_TOOLCHAIN_FILE=toolchain-mingw.cmake
#       cmake --build build-cmake
#
#   Windows / Visual Studio, x86 - the "Win32" platform, not x64:
#       cmake -B build-vs -A Win32
#       cmake --build build-vs --config Release
#     MSVC notes: static CRT (/MT) so there is no redistributable to hunt for
#     on the target PC, C++17, no exceptions or RTTI requirements in the DLL hot
#     paths (the flags below leave them enabled because std::string wants
#     them; our own code throws nothing), and src/mtgfix.def, when present, is
#     what pins mtgfix_bootstrap to export ordinal 1 under both linkers.
#
# Nothing here downloads anything, and no game files are involved in a build.

cmake_minimum_required(VERSION 3.16)
project(MTGRestoration VERSION 1.0.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)
if(NOT CMAKE_BUILD_TYPE AND NOT CMAKE_CONFIGURATION_TYPES)
  set(CMAKE_BUILD_TYPE Release CACHE STRING "" FORCE)
endif()

# /MT under MSVC: one self-contained exe and dll.
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

if(CMAKE_SIZEOF_VOID_P EQUAL 8 AND WIN32)
  message(FATAL_ERROR
    "This must be a 32-bit build. The game is 32-bit and inject.hpp is x86 only.\n"
    "  Visual Studio:  cmake -B build-vs -A Win32\n"
    "  MinGW:          cmake -B build-cmake -DCMAKE_TOOLCHAIN_FILE=toolchain-mingw.cmake")
endif()

set(MTG_DEFINES WIN32_LEAN_AND_MEAN NOMINMAX _WIN32_WINNT=0x0A00
                _CRT_SECURE_NO_WARNINGS)

function(mtg_target_defaults target)
  target_include_directories(${target} PRIVATE src)
  target_compile_definitions(${target} PRIVATE ${MTG_DEFINES})
  if(MSVC)
    target_compile_options(${target} PRIVATE /W4 /utf-8 /EHsc)
  else()
    target_compile_options(${target} PRIVATE -Wall -Wextra -Wno-unused-parameter)
    # Static everything: an unsigned mod that also needs libstdc++-6.dll next
    # to it is a support call waiting to happen.
    target_link_options(${target} PRIVATE -static -static-libgcc -static-libstdc++)
  endif()
endfunction()

if(WIN32)
  # ------------------------------------------------------------- launcher --
  # Console subsystem on purpose: readable menu, scriptable command line, no
  # dialog resources. The desktop shortcut passes "campaign --mode fullscreen --yes".
  add_executable(MagicRestoration src/launcher.cpp src/common.hpp src/inject.hpp)
  mtg_target_defaults(MagicRestoration)
  target_link_libraries(MagicRestoration PRIVATE
    user32 gdi32 advapi32 shell32 ole32 uuid)

  # ------------------------------------------------------------------ DLL --
  # src/fixdll.cpp is owned by the DLL half of the project. If it is not there
  # yet we say so plainly and still build the launcher, rather than failing a
  # whole build over a file that is being written in parallel.
  if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/src/fixdll.cpp")
    set(MTG_FIX_SOURCES src/fixdll.cpp src/common.hpp src/inject.hpp)
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/src/patches.hpp")
      list(APPEND MTG_FIX_SOURCES src/patches.hpp)
    endif()
    # The .def is what guarantees export ordinal 1 (the dummy import the
    # prepend-import bootstrap resolves). Use it when the DLL provides one.
    if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/src/mtgfix.def")
      list(APPEND MTG_FIX_SOURCES src/mtgfix.def)
      message(STATUS "mtgfix: using src/mtgfix.def for export ordinal 1")
    else()
      message(WARNING
        "src/mtgfix.def not found. mtgfix.dll will build, but nothing pins "
        "mtgfix_bootstrap to export ordinal 1, and the loader import the "
        "launcher prepends is by ordinal. Add the .def before shipping.")
    endif()
    add_library(mtgfix SHARED ${MTG_FIX_SOURCES})
    mtg_target_defaults(mtgfix)
    set_target_properties(mtgfix PROPERTIES PREFIX "" OUTPUT_NAME "mtgfix")
    # Link the ordinary Win32 set; unused import libraries cost nothing (the
    # linker only records what is referenced) and this keeps the DLL half from
    # having to edit the build to call one more API.
    target_link_libraries(mtgfix PRIVATE
      user32 gdi32 advapi32 shell32 ole32 winmm comdlg32 psapi)
  else()
    message(WARNING "src/fixdll.cpp not present yet - building the launcher only.")
  endif()

  # Config next to the binaries, where the launcher looks for it.
  if(EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/mtg-restoration.ini")
    add_custom_command(TARGET MagicRestoration POST_BUILD
      COMMAND ${CMAKE_COMMAND} -E copy_if_different
              "${CMAKE_CURRENT_SOURCE_DIR}/mtg-restoration.ini"
              "$<TARGET_FILE_DIR:MagicRestoration>/mtg-restoration.ini")
  endif()
else()
  message(STATUS
    "Not a Windows target: only the host unit tests can build here. "
    "Use -DCMAKE_TOOLCHAIN_FILE=toolchain-mingw.cmake for the product.")
endif()

# ------------------------------------------------------------ host tests ---
# Pure logic only (common.hpp without windows.h), so these run on Linux.
option(MTG_BUILD_TESTS "Build host unit tests" OFF)
if(MTG_BUILD_TESTS AND EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/tests/test_main.cpp")
  add_executable(mtg_tests tests/test_main.cpp)
  target_include_directories(mtg_tests PRIVATE src)
  enable_testing()
  add_test(NAME mtg_tests COMMAND mtg_tests)
endif()
