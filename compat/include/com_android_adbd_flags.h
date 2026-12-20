// Original header for adb-for-arm64-official (not copied from AOSP).
//
// Why: transport.cpp guards an adbd-only aconfig flag (Soong's adbd_flags_c_lib, generated
// from adbd_flags.aconfig) with `#if defined(__ANDROID__) && !defined(__ANDROID_RECOVERY__)`
// instead of `#if !ADB_HOST`. Host adb on desktop never defines __ANDROID__, so AOSP does
// not link adbd_flags_c_lib into adb, but cross-compiling host adb for Android hits the
// include. Returning false matches desktop host adb (which never advertises this adbd flag).
#pragma once

#include <stdbool.h>

static inline bool com_android_adbd_flags_support_auto_setup_adb_over_wifi(void) {
    return false;
}
