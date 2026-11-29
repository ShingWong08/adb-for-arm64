// Original header for adb-for-arm64-official (not copied from AOSP).
//
// Why: adb's Android.bp sets `use_version_lib: true`, which makes Soong link its internal
// libbuildversion (from build/soong, not on this project's allowlist). adb.cpp only needs
// android::build::GetBuildNumber() for `adb version`. compat/build_version.cpp implements
// it with the AOSP tag and adb commit this binary was built from.
#pragma once

#include <string>

namespace android {
namespace build {

std::string GetBuildNumber();

}  // namespace build
}  // namespace android
