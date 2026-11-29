#!/usr/bin/env bash
# Cross-compile adb for one Android ABI with the NDK and strip it.
#
#   build-adb.sh <arm64-v8a|x86_64>
#
# Needs: ANDROID_NDK_HOME (scripts/setup-ndk.sh), the host protoc
# ($OUT_DIR/host-tools/protoc or HOST_PROTOC), AOSP_TAG and ADB_COMMIT.
# Result: $OUT_DIR/dist/<abi>/adb
. "$(dirname "$0")/lib/common.sh"

abi="${1:?usage: build-adb.sh <arm64-v8a|x86_64>}"
case "$abi" in arm64-v8a | x86_64) ;; *) die "unsupported ABI: $abi" ;; esac
: "${AOSP_TAG:?AOSP_TAG is not set}"
: "${ADB_COMMIT:?ADB_COMMIT is not set}"
protoc="${HOST_PROTOC:-$OUT_DIR/host-tools/protoc}"
[ -x "$protoc" ] || die "host protoc not found at $protoc"
[ -x "$NDK_BIN/clang" ] || die "NDK not found at $ANDROID_NDK_HOME"

build_dir="$OUT_DIR/build-$abi"
dist_dir="$OUT_DIR/dist/$abi"
log_file="$OUT_DIR/logs/build-$abi.log"
mkdir -p "$dist_dir" "$(dirname "$log_file")"

launcher=()
if command -v ccache >/dev/null; then
  launcher=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi

{
  cmake -S "$REPO_ROOT/cmake" -B "$build_dir" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake" \
    -DANDROID_ABI="$abi" \
    -DANDROID_PLATFORM="android-$ANDROID_API" \
    -DANDROID_STL=c++_static \
    -DCMAKE_BUILD_TYPE=Release \
    -DBUILD_SHARED_LIBS=OFF \
    -DAOSP_DIR="$AOSP_DIR" \
    -DHOST_PROTOC="$protoc" \
    -DADB_BUILD_NUMBER="$AOSP_TAG-${ADB_COMMIT:0:12}" \
    "${launcher[@]}"
  # -k 0: keep going so a single CI run reports every compile error.
  cmake --build "$build_dir" --target adb -- -k 0
} 2>&1 | tee "$log_file"

"$NDK_BIN/llvm-strip" --strip-unneeded -o "$dist_dir/adb" "$build_dir/bin/adb"
chmod 0755 "$dist_dir/adb"
ls -l "$dist_dir/adb"
