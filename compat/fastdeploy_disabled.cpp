// Original source for adb-for-arm64-official (not copied from AOSP).
//
// Why: client/fastdeploy.cpp needs frameworks/base's libandroidfw and an embedded Java
// "deployagent" jar produced by Soong's Java toolchain. Neither is on this project's
// allowlist, so that file is not compiled and this one implements client/fastdeploy.h.
//
// client/adb_install.cpp only uses this API when `--fastdeploy` is given, and it first
// checks get_device_api_level() against its minimum API level, falling back to a normal
// install below it. Reporting level 0 therefore turns --fastdeploy into a regular install.

#include "client/fastdeploy.h"

#include <stdio.h>

void fastdeploy_set_agent_update_strategy(FastDeploy_AgentUpdateStrategy) {}

int get_device_api_level() {
    static bool told = false;
    if (!told) {
        fprintf(stderr, "adb: --fastdeploy is not available in this build; doing a normal install\n");
        told = true;
    }
    return 0;
}

std::optional<com::android::fastdeploy::APKMetaData> extract_metadata(const char*) {
    return std::nullopt;
}

unique_fd install_patch(int, const char**) {
    return unique_fd();
}

unique_fd apply_patch_on_device(const char*) {
    return unique_fd();
}

int stream_patch(const char*, com::android::fastdeploy::APKMetaData, unique_fd) {
    fprintf(stderr, "adb: --fastdeploy is not available in this build\n");
    return 1;
}
