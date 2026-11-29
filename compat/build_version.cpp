// Original source for adb-for-arm64-official (not copied from AOSP).
// See compat/include/build/version.h for why this exists.
#include <build/version.h>

#ifndef ADB_OFFICIAL_BUILD_NUMBER
#define ADB_OFFICIAL_BUILD_NUMBER "unknown"
#endif

namespace android {
namespace build {

std::string GetBuildNumber() {
    // Set by CMake to "<AOSP tag>-<first 12 hex digits of the adb commit>".
    return ADB_OFFICIAL_BUILD_NUMBER;
}

}  // namespace build
}  // namespace android
