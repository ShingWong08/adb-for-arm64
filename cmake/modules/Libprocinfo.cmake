# platform/system/libprocinfo — Android.bp "libprocinfo" (used by adb's client/blame_kill.cpp).

set(_procinfo "${AOSP_DIR}/libprocinfo")
aosp_require_dirs("${_procinfo}/include")
aosp_sources(PROCINFO_SRCS "${_procinfo}" process.cpp)
add_library(aosp_procinfo STATIC ${PROCINFO_SRCS})
target_include_directories(aosp_procinfo PUBLIC "${_procinfo}/include")
target_link_libraries(aosp_procinfo PUBLIC aosp_libbase)
