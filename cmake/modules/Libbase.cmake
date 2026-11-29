# system/logging liblog (headers + the device's liblog.so), external/fmtlib, system/libbase.

# liblog: adb is linked against the system liblog.so through the NDK. The AOSP headers
# are still needed for <log/log.h> and <log/log_properties.h>.
set(_liblog "${AOSP_DIR}/logging/liblog")
aosp_require_dirs("${_liblog}/include")
add_library(aosp_liblog INTERFACE)
target_include_directories(aosp_liblog INTERFACE "${_liblog}/include")
target_link_libraries(aosp_liblog INTERFACE log)

# Platform-only liblog symbols that AOSP code calls but the NDK stub lacks (see the file).
add_library(aosp_liblog_compat OBJECT "${COMPAT_DIR}/liblog_safetynet.cpp")
target_link_libraries(aosp_liblog_compat PRIVATE aosp_liblog)

# external/fmtlib — Android.bp "fmtlib": src/format.cc, cflags -fno-exceptions -UNDEBUG
set(_fmt "${AOSP_DIR}/fmtlib")
aosp_sources(FMTLIB_SRCS "${_fmt}" src/format.cc)
add_library(aosp_fmtlib STATIC ${FMTLIB_SRCS})
target_include_directories(aosp_fmtlib PUBLIC "${_fmt}/include")
target_compile_options(aosp_fmtlib PRIVATE -UNDEBUG)

# system/libbase — Android.bp "libbase" (libbase_defaults, target linux), gnu++23.
# test_utils.cpp is left out: it only serves unit tests.
set(_base "${AOSP_DIR}/libbase")
aosp_sources(LIBBASE_SRCS "${_base}"
  chrono_utils.cpp
  cmsg.cpp
  errors_unix.cpp
  file.cpp
  hex.cpp
  logging.cpp
  mapped_file.cpp
  parsebool.cpp
  parsenetaddress.cpp
  posix_strerror_r.cpp
  process.cpp
  properties.cpp
  result.cpp
  stringprintf.cpp
  strings.cpp
  threads.cpp
)
add_library(aosp_libbase STATIC ${LIBBASE_SRCS})
target_include_directories(aosp_libbase PUBLIC "${_base}/include")
target_compile_definitions(aosp_libbase PRIVATE _FILE_OFFSET_BITS=64)
set_target_properties(aosp_libbase PROPERTIES CXX_STANDARD 23 CXX_EXTENSIONS ON)
target_link_libraries(aosp_libbase PUBLIC aosp_fmtlib aosp_liblog)
