# Cross-compile to 32-bit Windows from Linux with llvm-mingw (clang).
#   cmake -B build-cmake -DCMAKE_TOOLCHAIN_FILE=toolchain-mingw.cmake
# Override the location with -DMTG_MINGW_ROOT=/path/to/llvm-mingw or the
# MTG_MINGW_ROOT environment variable if the toolchain lives elsewhere.

set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_SYSTEM_PROCESSOR i686)

if(NOT MTG_MINGW_ROOT)
  if(DEFINED ENV{MTG_MINGW_ROOT})
    set(MTG_MINGW_ROOT "$ENV{MTG_MINGW_ROOT}")
  else()
    set(MTG_MINGW_ROOT "$ENV{HOME}/workspace/tools/llvm-mingw")
  endif()
endif()

set(MTG_TRIPLE i686-w64-mingw32)
set(CMAKE_C_COMPILER   "${MTG_MINGW_ROOT}/bin/${MTG_TRIPLE}-gcc")
set(CMAKE_CXX_COMPILER "${MTG_MINGW_ROOT}/bin/${MTG_TRIPLE}-g++")
set(CMAKE_RC_COMPILER  "${MTG_MINGW_ROOT}/bin/${MTG_TRIPLE}-windres")
set(CMAKE_AR           "${MTG_MINGW_ROOT}/bin/${MTG_TRIPLE}-ar")
set(CMAKE_RANLIB       "${MTG_MINGW_ROOT}/bin/${MTG_TRIPLE}-ranlib")

if(NOT EXISTS "${CMAKE_CXX_COMPILER}")
  message(FATAL_ERROR
    "No 32-bit MinGW compiler at ${CMAKE_CXX_COMPILER}.\n"
    "Point MTG_MINGW_ROOT at an llvm-mingw (or mingw-w64 i686) install.")
endif()

set(CMAKE_FIND_ROOT_PATH "${MTG_MINGW_ROOT}/${MTG_TRIPLE}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_TRY_COMPILE_TARGET_TYPE STATIC_LIBRARY)
