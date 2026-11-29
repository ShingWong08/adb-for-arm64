#!/usr/bin/env bash
# Build the host `protoc` (runs on the build machine) from the AOSP checkout of
# external/protobuf + external/abseil-cpp, using the host C/C++ compiler.
# Result: $OUT_DIR/host-tools/protoc
. "$(dirname "$0")/lib/common.sh"

build_dir="$OUT_DIR/host-protoc"
log_dir="$OUT_DIR/logs"
mkdir -p "$log_dir" "$OUT_DIR/host-tools"

launcher=()
if command -v ccache >/dev/null; then
  launcher=(-DCMAKE_C_COMPILER_LAUNCHER=ccache -DCMAKE_CXX_COMPILER_LAUNCHER=ccache)
fi

{
  cmake -S "$REPO_ROOT/cmake/host-protoc" -B "$build_dir" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DAOSP_DIR="$AOSP_DIR" \
    "${launcher[@]}"
  cmake --build "$build_dir" --target protoc -- -k 0
} 2>&1 | tee "$log_dir/host-protoc.log"

install -m 0755 "$build_dir/bin/protoc" "$OUT_DIR/host-tools/protoc"
"$OUT_DIR/host-tools/protoc" --version
