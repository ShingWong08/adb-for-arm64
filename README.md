# adb-for-arm64-official

**English** · [繁體中文](README_zh_Hant.md)

Builds `adb` that runs directly on ARM64 (arm64-v8a) Android devices, on GitHub Actions, from Google's official AOSP source with the official Android NDK. The main use is Wireless debugging on Android 11+ against the phone itself, for example running `adb pair 127.0.0.1:<port>` and `adb connect 127.0.0.1:<port>` on the phone.

## Source rules

- C/C++ source comes only from `https://android.googlesource.com`, with every repo at the same `android-X.Y.Z_rN` tag. The list is in [config/repos.txt](config/repos.txt).
- Toolchains are downloaded only from `https://dl.google.com/android/repository/` (NDK, cmdline-tools, emulator, system image), with SHA-1 pinned in [config/versions.env](config/versions.env).
- GitHub Actions uses only official `actions/*`. Releases are published with the runner's built-in GitHub CLI (`gh`).
- No third-party build recipes or patch repos, and no libraries linked into `adb` from apt or similar. apt only installs host tools (`ninja-build`, `ccache`).
- [scripts/audit-sources.sh](scripts/audit-sources.sh) checks these rules on every CI run.

Nothing is built locally: the AOSP source, NDK/SDK and emulator exist only on the CI runner.

## CI pipeline ([.github/workflows/build.yml](.github/workflows/build.yml))

| Job | What it does |
|---|---|
| check | On a scheduled run, re-enables this workflow first (so GitHub does not disable the schedule); audits the source rules; uses `git ls-remote` to find the newest release tag that every repo has; compares with `gh release list` and skips if that tag or its adb commit is already released |
| build (arm64-v8a, x86_64) | Builds host `protoc` from AOSP protobuf + abseil-cpp; NDK r30, `android-30`, `c++_static`, `cmake --build -- -k 0`; `llvm-readelf` checks architecture, PIE, `/system/bin/linker64` and the NEEDED allow-list; packages the zip and `SHA256SUMS` |
| test | Starts a headless emulator with the official `sdkmanager` / `avdmanager` / `emulator`, pushes adb into it, and runs `start-server`, `connect 127.0.0.1:5555`, `shell`, `push`/`pull` and `kill-server` on the device |
| release | When everything above passes on a scheduled or manual run, creates or updates a release named after the AOSP tag (for example `android-17.0.0_r1`) |

| Trigger | Behaviour |
|---|---|
| `schedule` (Sundays 11:00 UTC: 19:00 Taiwan / 20:00 Japan) | Builds only when Google has a new tag or a new adb commit, and releases automatically after the tests pass |
| `workflow_dispatch` | Takes an optional `aosp_ref`; tick `force` to rebuild and update a version that is already released |
| `push` to `main`, `pull_request` (only for `scripts/`, `cmake/`, `compat/`, `config/`, `patches/` and the workflow) | Builds and tests only, uploads an artifact, does not release |

Cached with `actions/cache`: the NDK, AOSP source, host `protoc`, ccache (object files of the compiled dependencies), SDK / emulator components and the system image.

## Release contents

| File | Contents |
|---|---|
| `adb` | Stripped ARM64 executable |
| `adb-arm64-v8a.zip` | `adb`, `BUILD-INFO.txt` and `licenses/` collected from each AOSP source |
| `SHA256SUMS` | Checksums of the two files above |

The release notes list the platform-tools version, the AOSP tag and adb commit link, the NDK version and `SHA256SUMS`.

## Dynamic dependencies

The final `adb` may only link dynamically against `libc.so`, `libm.so`, `libdl.so`, `libz.so` and `liblog.so`. Every other dependency (BoringSSL, protobuf, abseil, libbase, libcutils, libziparchive, libusb, brotli, lz4, zstd, fmtlib, libc++) is linked statically.

## Not included

The dependencies of these two features are not on the AOSP allow-list, so original stand-in files in `compat/` turn them off:

- **mDNS discovery** (needs `external/openscreen` or the Rust libadbmdns). `adb mdns services` will not list devices, but `adb pair` and `adb connect` with an explicit address work as normal.
- **`adb install --fastdeploy`** (needs libandroidfw from `frameworks/base` and the Java deploy agent). With `--fastdeploy`, adb falls back to a normal install.

## Use on the phone

```sh
# e.g. in a terminal app; HOME must be writable, adb keeps its keys in $HOME/.android/
export HOME=/data/local/tmp      # or the terminal app's own HOME
./adb pair 127.0.0.1:<pairing port> <pairing code>
./adb connect 127.0.0.1:<debug port>
./adb shell
```

## Project layout

```
config/       repos.txt (AOSP allow-list), versions.env (NDK and SDK versions with SHA-1)
scripts/      One bash script per CI step
cmake/        Original CMake: CMakeLists.txt + modules/*.cmake (mirroring each Android.bp module)
compat/       Original stand-ins (build/version.h, gtest_prod.h, liblog platform symbols, mDNS and fastdeploy off)
patches/      Minimal patches, added only when CI actually fails (currently 1: the server log does not write to /tmp)
docs/         DESIGN.md: what reading Android.bp showed and the reasons behind the design
```

## Licence

`adb-arm64-v8a.zip` includes `licenses/`, copied word for word from the AOSP checkouts used in the build. Note that libusb is LGPL-2.1 and is linked statically (the same as Google's official platform-tools).
