#!/usr/bin/env bash
# Export values from config/versions.env that workflow expressions (cache keys) need.
. "$(dirname "$0")/lib/common.sh"

set_env NDK_VERSION "$NDK_VERSION"
# The SDK cache holds cmdline-tools, platform-tools, the emulator and the system image.
set_env SDK_CACHE_KEY "android-sdk-${CMDLINE_TOOLS_ZIP%.zip}-$(tr ';' '-' <<<"$EMULATOR_IMAGE")"
