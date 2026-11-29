# 設計說明

依據 `android-17.0.0_r1`（adb commit `9084198a2d4b`）各 repo 的 `Android.bp` 整理。之後的
tag 若改動來源清單，`cmake/modules/AospHelpers.cmake` 的 `aosp_sources()` 會在 configure
階段直接指出缺少哪個檔案。

## adb 本體

對照 `packages/modules/adb/Android.bp` 的 `adb`（`adb_binary_host_defaults`）和
`libadb_host`。Soong 的 host 目標是 glibc Linux，這裡把同一份 host 端程式碼編成 Android
執行檔：`target: linux` 和 `not_windows` 的來源都納入，`ADB_HOST=1`。

| Android.bp 依賴 | 來源 | 處理方式 |
|---|---|---|
| `libopenscreen-discovery`、`libopenscreen-platform-impl` | `external/openscreen` | 不編 `client/openscreen/*`；`compat/mdns_disabled.cpp` |
| `libadbmdns_bridge` | Rust rlib | 不編 `client/adbmdns/adbmdns.cpp`；同上 |
| `libandroidfw`、`libfastdeploy_host`、`bin2c_fastdeployagent` | `frameworks/base` + Java | 不編 `client/fastdeploy.cpp`；`compat/fastdeploy_disabled.cpp` |
| `use_version_lib` | `build/soong` 的 libbuildversion | `compat/include/build/version.h` + `compat/build_version.cpp` |
| genrule `platform_tools_version` | Soong | CMake 從 `development/sdk/plat_tools_source.prop_template` 產生 |
| `libgtest_prod_headers` | googletest | `compat/include/gtest/gtest_prod.h`（只有 `FRIEND_TEST`） |
| `libutils` | `system/core` | 只有 libandroidfw 用到，不編 |
| `__android_log_error_write`（libziparchive 透過 `android_errorWriteLog` 呼叫） | 裝置 liblog.so 的平台私有符號，NDK stub 沒有 | `compat/liblog_safetynet.cpp`，改寫到 logcat（CI 實際連結失敗後加入） |

adb 內部模組（crypto、tls、pairing_auth、pairing_connection、protos、libadb_host）在 CMake
裡是 OBJECT library，直接連進執行檔，避免它們之間互相引用造成的靜態庫順序問題。

## Protocol Buffers

- `external/protobuf` 是 v33.5（C++ 6.33.5），必須搭配 `external/abseil-cpp`；`utf8_range`
  就在 protobuf 原始碼樹內。
- adb 需要 full runtime：`adb_host.proto`、`adb_known_hosts.proto`、`app_processes`（full）
  和 `text_format`。
- abseil 的 Android.bp 約 1.2 萬行、超過 100 個模組，所以這兩個 repo 改用它們 checkout 內
  自帶的 CMakeLists.txt（`add_subdirectory`）。protobuf 的 CMake 在找不到 abseil 時會從
  GitHub 下載，這條路被關掉：先加入 abseil、`protobuf_LOCAL_DEPENDENCIES_ONLY=ON`、
  `FETCHCONTENT_FULLY_DISCONNECTED=ON`。
- host `protoc` 由同一份原始碼用 host 編譯器另外編（`cmake/host-protoc/`）。
- 產生的 `.pb.h` 路徑沿用 Soong 的規則（相對於宣告它的 Android.bp 目錄），lite/full 也照
  Android.bp：`key_type`、`pairing`、`ApkEntry` 用 lite，其餘 full。

## 其他依賴

| 模組 | 對照 | 備註 |
|---|---|---|
| BoringSSL | `external/boringssl/android-sources.cmake` | AOSP 產生的來源清單；組合語言檔自帶架構判斷 |
| libbase | `libbase_defaults`，gnu++23 | 本身就有 `libbase_ndk` 變體；不編 `test_utils.cpp` |
| liblog | 系統 `liblog.so` | libbase 用到的 `__android_log_*` 在 NDK 都是 API 30，所以 `ANDROID_API=30` |
| libcutils | `libcutils_sockets` | adb 只用 `<cutils/sockets.h>`，避開 ashmem / trace 等需要 bionic 私有標頭的檔案 |
| libziparchive | `libziparchive` | `INCFS_SUPPORT_DISABLED=1`、`ZLIB_CONST`，連結系統 `libz.so` |
| libusb | `libusb_defaults` | 用 AOSP 附的 `android/config.h` |
| brotli / lz4 / zstd / fmtlib | 各自 Android.bp | zstd 在 x86_64 定義 `ZSTD_DISABLE_ASM`，與 Android.bp 相同 |

所有 C++ 都用 `-fno-exceptions` 編譯（Soong 的預設），讓 fmt、libc++、abseil 的標頭看到
一致的設定。

## 執行期

- `ADB_HOST=1` 時 `adb_trace.cpp` 的 `AdbLogger` 走 `StderrLogger`，CLI 訊息會寫到 stderr。
- 只有模擬器冒煙測試真的失敗才在 `patches/` 加補丁。冒煙測試會跑兩次：一次用 `adb shell`
  給的環境，一次刻意 `unset TMPDIR`（模擬由 app 啟動的程序）。
- 第二種情況在 CI 實際失敗：`GetLogFilePath()` 在沒有 `TMPDIR` 時用 `/tmp`，Android 沒有
  這個目錄，server 起不來。`patches/adb/0001-*.patch` 只在 Android 上改成
  `/data/local/tmp`（可寫時），否則用 adb 自己的 `~/.android`。
