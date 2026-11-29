# Compiler settings shared by every target of the Android build.
include_guard(GLOBAL)
include(AospHelpers)

# Soong's defaults: gnu17 / gnu++20. Modules raise the C++ level where their Android.bp
# does (libbase: gnu++23, adb: "experimental").
set(CMAKE_C_STANDARD 17)
set(CMAKE_C_EXTENSIONS ON)
set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)

# AOSP compiles C++ without exceptions; do the same for every dependency so headers that
# switch on __cpp_exceptions (fmt, libc++, abseil) see one consistent setting.
add_compile_options(
  $<$<COMPILE_LANGUAGE:CXX>:-fno-exceptions>
  -ffunction-sections
  -fdata-sections
)
add_link_options(-Wl,--gc-sections)
