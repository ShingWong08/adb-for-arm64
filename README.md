# adb-for-arm64-official

在 GitHub Actions 上從 Google 官方 AOSP 原始碼，用官方 Android NDK 編譯出可以直接在
ARM64（arm64-v8a）Android 裝置上執行的 `adb`。主要用途是 Android 11+ 的無線偵錯自我調試，
例如在手機上執行 `adb pair 127.0.0.1:<port>` 和 `adb connect 127.0.0.1:<port>`。

## 來源規範

- C/C++ 原始碼只來自 `https://android.googlesource.com`，所有 repo 用同一個
  `android-X.Y.Z_rN` tag，清單在 [config/repos.txt](config/repos.txt)。
- 工具鏈只從 `https://dl.google.com/android/repository/` 下載（NDK、cmdline-tools、
  emulator、system image），SHA-1 釘在 [config/versions.env](config/versions.env)。
- GitHub Actions 只用官方 `actions/*`。發佈 Release 用 runner 內建的 GitHub CLI（`gh`）。
- 不用任何第三方打包配方或 patch repo，也不從 apt 之類的地方取得要連結進 `adb` 的函式庫。
  apt 只裝 host 工具（`ninja-build`、`ccache`）。
- [scripts/audit-sources.sh](scripts/audit-sources.sh) 每次 CI 都會檢查上述規則。

本機不編譯：AOSP 原始碼、NDK/SDK 和模擬器只存在於 CI runner 上。

## CI 流程（[.github/workflows/build.yml](.github/workflows/build.yml)）

| Job | 內容 |
|---|---|
| resolve | 稽核來源規範；用 `git ls-remote` 找出所有 repo 都有的最新 release tag；排程執行時如果該 adb commit 已有 Release 就跳過 |
| host-protoc | 用 host 編譯器從 AOSP 的 protobuf + abseil-cpp 編出 `protoc` |
| build（arm64-v8a、x86_64） | NDK r30、`android-30`、`c++_static`、`cmake --build -- -k 0`；`llvm-readelf` 檢查架構、PIE、`/system/bin/linker64` 和 NEEDED 白名單 |
| smoke-test | 用官方 `sdkmanager` / `avdmanager` / `emulator` 開無頭模擬器，把 adb 推進去，在裝置上跑 `start-server`、`connect 127.0.0.1:5555`、`shell`、`push`/`pull` |
| release | 打包 `adb`、`BUILD-INFO.txt`、從 AOSP checkout 收集的授權條款和 `SHA256SUMS`，發佈 GitHub Release |

觸發方式：push 到 `main`、pull request、每日排程（有新 tag 才會發佈），以及手動
`workflow_dispatch`（可以指定 tag，或用 `force` 重新發佈）。

## 動態依賴

最終的 `adb` 只允許動態連結 `libc.so`、`libm.so`、`libdl.so`、`libz.so`、`liblog.so`。
其餘依賴（BoringSSL、protobuf、abseil、libbase、libcutils、libziparchive、libusb、brotli、
lz4、zstd、fmtlib、libc++）全部靜態連結。

## 沒有包含的功能

這兩個功能的依賴不在 AOSP 白名單裡，所以用 `compat/` 裡的原創替代檔停用：

- **mDNS 自動發現**（需要 `external/openscreen` 或 Rust 的 libadbmdns）。
  `adb mdns services` 不會列出裝置，但用明確位址的 `adb pair` 和 `adb connect` 不受影響。
- **`adb install --fastdeploy`**（需要 `frameworks/base` 的 libandroidfw 和 Java deploy
  agent）。指定 `--fastdeploy` 時會自動改用一般安裝。

## 在手機上使用

```sh
# 例如在終端機 app 裡，HOME 要可寫入，adb 的金鑰會放在 $HOME/.android/
export HOME=/data/local/tmp      # 或終端機 app 自己的 HOME
./adb pair 127.0.0.1:<配對埠> <配對碼>
./adb connect 127.0.0.1:<偵錯埠>
./adb shell
```

## 專案結構

```
config/       repos.txt（AOSP 白名單）、versions.env（NDK、SDK 版本與 SHA-1）
scripts/      CI 每一步各一支 bash 腳本
cmake/        原創 CMake：CMakeLists.txt + modules/*.cmake（對照各 Android.bp 模組）
compat/       原創替代檔（build/version.h、gtest_prod.h、mDNS 與 fastdeploy 停用）
patches/      只在 CI 實際失敗時才加入的極簡補丁（目前沒有）
docs/         DESIGN.md：讀 Android.bp 得到的結論與設計理由
```

## 授權

每個 Release 的 zip 都附有 `licenses/`，內容逐字複製自編譯時用到的 AOSP checkout。
注意 libusb 採 LGPL-2.1，以靜態方式連結（與 AOSP 官方 platform-tools 的做法相同）。
