---
name: official-aosp-adb-arm64
description: >-
  Build, test and weekly auto-release a standalone ARM64 (arm64-v8a) Android adb
  entirely inside GitHub Actions, using only official AOSP sources
  (android.googlesource.com) and Google's NDK/SDK (dl.google.com), with no
  third-party packages, recipes or Actions and no local builds. Use when creating,
  maintaining, debugging or auditing this repository's CMake recipes, scripts,
  patches, CI or release automation.
---

# 官方 AOSP adb for ARM64：只在 GitHub Actions 建置、測試與每週發佈

這份檔案合併了原本的 `SKILLS.md`、`SKILLS.new.md`、`Start.txt`、`Start.new.md`，並補上在
`ShingWong08/adb-for-arm64`（原名 `adb-for-arm64-claude`）實際把整條流程做到綠燈、發出第一個
Release 時確認過的作法和踩過的坑。

## 1. 目標

- 產出能直接在 ARM64 Android 裝置上執行的 `adb`，支援 Android 11+ 無線偵錯的自我調試，例如在手機上執行
  `adb pair 127.0.0.1:<port> <code>`、`adb connect 127.0.0.1:<port>`。
- 同一份原始碼與 CMake 編兩個架構：`arm64-v8a`（發佈用）和 `x86_64`（模擬器測試用）。
- GitHub Actions 每週檢查 Google 是否發佈了新的 AOSP release tag；有的話自動建置、模擬器測試、發佈 GitHub Release。

從零開始時的順序：先確認 `git remote -v` 和 `gh auth status`，用 HTTP 讀目標 tag 的 `Android.bp`，提出架構與
檔案清單並請使用者確認，再實作，最後在 GitHub Actions 上跑到全部通過。

## 2. 最高原則一：只在 GitHub Actions 建置

本機只做這些事：

- 編輯 `scripts/`、`cmake/`、`compat/`、`config/`、`patches/`、`.github/workflows/`、`README.md`、`docs/`。
- 靜態檢查（YAML、換行字元等）。
- `git commit` / `git push`；有安裝 `gh` 時用它操作遠端。

本機嚴禁：

- 下載 Android NDK / SDK、clone AOSP（整套或任何一個 repo）、執行 `cmake`、`ninja`、`build.sh` 或模擬器。
- 需要看 AOSP 內容時，只能用 HTTP 讀單一檔案，例如寫 CMake 前讀 `Android.bp`、寫補丁前讀要改的那個檔案：

  ```sh
  curl -sf "https://android.googlesource.com/<repo>/+/refs/tags/<tag>/<path>?format=TEXT" | base64 -d
  ```

  要看目錄有哪些檔案，把 `<path>` 換成目錄並改用 `?format=JSON`（回應開頭的 `)]}'` 要去掉）。

遠端迭代迴圈：

1. 本機修改 → `git commit` → `git push`（或 `gh workflow run build.yml`）。
2. 有 `gh` 時：`gh run list` / `gh run watch` 等結果，失敗時 `gh run view <run-id> --log-failed`。
3. 沒有 `gh` 時（這個專案的實際情況，使用者選擇不安裝 gh）：push 後結束這一輪，請使用者回報結果。收到回報後，
   讀一次該 run 的公開頁面 `https://github.com/<owner>/<repo>/actions/runs/<id>`，上面有狀態和 annotation。
   - 未登入的 GitHub REST API 每個 IP 每小時只有 60 次，共用網路很快用完，不能依賴。
   - 不要寫背景程式反覆抓 github.com 網頁輪詢（權限檢查會擋下），只在使用者回報後讀一次。
   - 完整 job log 要登入才看得到，所以 CI 必須把錯誤寫成 annotation（`scripts/report-errors.sh`）。
4. 修正後再 push，直到所有 job 綠燈。

`cmake --build` 一律加 `-- -k 0`，讓一次 CI 盡量列出所有編譯錯誤。

## 3. 最高原則二：只用官方來源

### 允許

1. **AOSP**（`https://android.googlesource.com`），全部用同一個 `android-X.Y.Z_rN` tag，清單在 `config/repos.txt`：

   | Repo | 用途 |
   |---|---|
   | `platform/packages/modules/adb` | adb 本體 |
   | `platform/system/core` | `libcutils`（只編 sockets 子集）、`libcrypto_utils`、`diagnose_usb` |
   | `platform/system/libbase` | libbase |
   | `platform/system/logging` | liblog 標頭；執行期用裝置的 `liblog.so` |
   | `platform/system/libziparchive` | libziparchive |
   | `platform/external/boringssl` | libcrypto / libssl |
   | `platform/external/fmtlib` | libbase 的依賴 |
   | `platform/external/libusb` | USB |
   | `platform/external/protobuf` | protobuf runtime 與 host `protoc`（`third_party/utf8_range` 在樹內） |
   | `platform/external/abseil-cpp` | 依目標 tag 的 protobuf `Android.bp` 判斷；v33 一定需要 |
   | `platform/external/brotli`、`lz4`、`zstd` | 壓縮 |
   | `platform/development` | 只讀 `sdk/plat_tools_source.prop_template` 取得 `PLATFORM_TOOLS_VERSION`（sparse checkout） |

2. **工具鏈**：只從 `https://dl.google.com/android/repository/` 下載 NDK（`android-ndk-<ver>-linux.zip`）和
   `commandlinetools-linux-<build>_latest.zip`（裝在 `$ANDROID_HOME/cmdline-tools/latest/`）。emulator、
   platform-tools、system image 用 Google 的 `sdkmanager` 安裝。版本與 SHA-1 釘在 `config/versions.env`，
   SHA-1 取自 `https://dl.google.com/android/repository/repository2-3.xml`。
3. **CI**：只用 GitHub 官方 `actions/*`（`checkout`、`cache`、`upload-artifact`、`download-artifact`）。
   發佈和查 Release 用 runner 內建的 GitHub CLI `gh`，它不是 Action。
4. **Host 工具**：runner 內建的 `git`、`curl`、`cmake`、`zip`、`unzip`、gcc/g++。`apt` 只裝 `ninja-build` 和
   `ccache`，兩者都不會連結進 adb。

### 禁止

- `nmeum/android-tools`、`termux/termux-packages` 或任何第三方打包配方、CMake、patch repo。
- 從 GitHub 或其他鏡像下載 protobuf、abseil、brotli、lz4、zstd、fmt、libusb、boringssl。protobuf 自帶的 CMake
  會在找不到 abseil 時從 GitHub 下載，這條路必須關掉（見 §5）。
- 第三方 GitHub Action（例如 `reactivecircus/android-emulator-runner`）；一律直接呼叫 `sdkmanager`、
  `avdmanager`、`emulator`。
- 用 `apt` / `vcpkg` / `conan` 等安裝的預編譯目標函式庫連結進 adb。
- **Runner 預裝的 NDK/SDK**。GitHub 的 ubuntu image 預裝 NDK（實測是 27.3），並 export `ANDROID_NDK_HOME`、
  `ANDROID_HOME`、`ANDROID_SDK_ROOT`、`ANDROID_NDK`、`ANDROID_NDK_LATEST_HOME`。`scripts/lib/common.sh`
  一律把它們覆寫成 `.tools/` 底下自己下載的版本；`setup-ndk.sh` 會檢查 `source.properties` 的 revision。

`scripts/audit-sources.sh` 在每次 CI 的 `check` job 執行：網址只能是上面兩個網域，`uses:` 只能是 `actions/*`，
不得出現禁用的配方、套件名稱或 `FetchContent_Declare` / `ExternalProject_Add`。

## 4. 專案結構

```
config/repos.txt              AOSP 白名單：checkout 目錄、project 路徑、sparse 路徑
config/versions.env           NDK / cmdline-tools 版本與 SHA-1、ANDROID_API、模擬器映像
scripts/lib/common.sh         共用：路徑、URL 白名單、download、覆寫 runner 的 ANDROID_* 變數
scripts/ci-env.sh             把快取 key 需要的版本寫進 GITHUB_ENV
scripts/audit-sources.sh      來源規範稽核
scripts/resolve-tag.sh        最新 tag 與 adb commit（peeled ^{}）
scripts/fetch-aosp.sh         同 tag 淺層 clone；快取命中時 reset/clean；寫 aosp/manifest.txt
scripts/apply-patches.sh      依檔名套用 patches/<repo>/*.patch
scripts/setup-ndk.sh          下載 NDK、驗 SHA-1 與 revision
scripts/build-host-protoc.sh  host protoc
scripts/build-adb.sh          configure + build（-- -k 0）+ llvm-strip
scripts/report-errors.sh      build log → ::error annotation + job summary
scripts/verify-elf.sh         llvm-readelf 檢查
scripts/write-build-info.sh   BUILD-INFO.txt
scripts/collect-licenses.sh   只從 AOSP checkout 收集授權條款
scripts/package.sh            adb、adb-<abi>.zip、SHA256SUMS、source-info.env、RELEASE-NOTES.md
scripts/setup-android-sdk.sh  cmdline-tools → sdkmanager
scripts/smoke-test-emulator.sh  開模擬器、推檔、跑裝置內測試
scripts/device-self-test.sh   在模擬器內（shell 使用者）執行的自我調試測試
cmake/CMakeLists.txt          頂層（只接受 NDK toolchain）
cmake/modules/*.cmake         AospHelpers、AospCommon、Protobuf、BoringSSL、Compression、Libusb、
                              Libbase、SystemCore、Libziparchive、Adb
cmake/host-protoc/CMakeLists.txt
compat/                       原創替代檔（§5）
patches/                      只在 CI 真的失敗後才加的極簡補丁（§6）
docs/DESIGN.md、README.md
.github/workflows/build.yml
.gitattributes                * text=auto eol=lf（本機是 Windows、core.autocrlf=true）
.gitignore                    aosp/ out/ dist/ artifacts/ .tools/ .ccache/
```

## 5. 建置設計（對照 Android.bp）

寫 CMake 前先用 HTTP 讀目標 tag 的 `Android.bp`，來源清單照抄，每個 `cmake/modules/*.cmake` 註明對應的
Android.bp module。`aosp_sources()` / `aosp_glob()` 在 configure 階段檢查每個檔案都存在，換 tag 後清單變了會直接報錯。

**工具鏈與全域設定**

- NDK 的 `build/cmake/android.toolchain.cmake`，`ANDROID_PLATFORM=android-30`、`ANDROID_STL=c++_static`、
  `BUILD_SHARED_LIBS=OFF`、Release、Ninja、ccache。
- 用 API 30 的原因：`adb pair` 需要 Android 11；libbase 用到的 `__android_log_set_logger`、
  `__android_log_write_log_message`、`__android_log_logd_logger` 等在 NDK 的 liblog 都是 API 30 才有。
  除非確認過需要，不要降 API。
- gnu17 / gnu++20；所有 C++ 都加 `-fno-exceptions`（Soong 的預設，讓 fmt、libc++、abseil 的標頭看到一致設定）；
  `-ffunction-sections -fdata-sections`、`-Wl,--gc-sections`。不沿用 AOSP 的 `-Werror`。

**各模組**

| 模組 | 作法 |
|---|---|
| libbase | `libbase_defaults` + linux 的 `errors_unix.cpp`，gnu++23；不編 `test_utils.cpp` |
| liblog | INTERFACE target：AOSP `logging/liblog/include` + NDK 的 `-llog` |
| libcutils | 只編 `libcutils_sockets`（`sockets.cpp`、`android_get_control_file.cpp`、`socket_*_unix.cpp`、`sockets_utils.cpp`、`sockets_unix.cpp`）；adb 只用 `<cutils/sockets.h>`，其餘檔案需要 bionic 私有標頭 |
| libcrypto_utils、diagnose_usb | 各一個檔案 |
| libziparchive | `INCFS_SUPPORT_DISABLED=1`、`ZLIB_CONST`、`_FILE_OFFSET_BITS=64`；連結系統 `libz.so` |
| BoringSSL | `include(android-sources.cmake)`（`BORINGSSL_ROOT` 結尾要有 `/`）；`crypto_sources` + 全部 `crypto_sources_asm`（組語檔自帶架構判斷）+ `ssl_sources`；`BORINGSSL_IMPLEMENTATION`、`-fvisibility=hidden` |
| libusb | `libusb_defaults` 的 linux 來源，AOSP 附的 `android/config.h`，`ENABLE_LOGGING=1` |
| brotli / lz4 / zstd / fmtlib | 照各自 Android.bp；zstd 在 x86_64 定義 `ZSTD_DISABLE_ASM`；fmtlib `-UNDEBUG` |
| abseil-cpp + protobuf | 用 checkout 內自帶的 CMakeLists（abseil 的 Android.bp 約 1.2 萬行）。先 `add_subdirectory(abseil-cpp)` 讓 `absl::strings` 存在，再加 protobuf；`protobuf_LOCAL_DEPENDENCIES_ONLY=ON`、`FETCHCONTENT_FULLY_DISCONNECTED=ON`，tests / conformance / examples / install 關閉，`protobuf_WITH_ZLIB=OFF`。target 只要 `protobuf::libprotobuf`（full） |
| host protoc | 另一個 CMake 專案 `cmake/host-protoc/`，同一份 AOSP protobuf + abseil，用 host 編譯器；必須 `protobuf_BUILD_LIBUPB=ON` |
| adb | `libadb_host`（`libadb_srcs` + client + linux + not_windows 來源）和 `adb_binary_host_defaults` 的來源；`ADB_HOST=1`、`ANDROID_BASE_UNIQUE_FD_DISABLE_IMPLICIT_CONVERSION=1`；C++26（`cpp_std: "experimental"` = gnu++2c） |
| libutils | 只有 libandroidfw 用到，不編 |

- adb 內部模組（crypto、tls、pairing_auth、pairing_connection、protos、host）是 OBJECT library，直接連進
  執行檔，避免它們互相引用時的靜態庫順序問題。OBJECT library 的目標檔只會連進「直接」列出它的 target，
  所以每一個都要寫在 `adb` 的 `target_link_libraries` 裡。
- `.proto` 用 host protoc 產生，`--proto_path=<宣告它的 Android.bp 目錄>` 加 `--proto_path=protobuf/src`，
  產生的 `.pb.h` 路徑相對於該 Android.bp 目錄（Soong 的規則）。lite（`--cpp_out=lite:`）：
  `proto/key_type.proto`、`proto/pairing.proto`、`fastdeploy/proto/ApkEntry.proto`；full：
  `proto/app_processes.proto`、`proto/adb_host.proto`、`proto/adb_known_hosts.proto`。
- 產物用 NDK 的 `llvm-strip --strip-unneeded`。

**白名單外的依賴：用 `compat/` 的原創檔取代，不改 AOSP**

| Android.bp 依賴 | 原本來源 | 處理 |
|---|---|---|
| `libopenscreen-*`、`libadbmdns_bridge` | `external/openscreen`、Rust crate | 不編 `client/openscreen/**`、`client/adbmdns/adbmdns.cpp`；`compat/mdns_disabled.cpp` 提供空的 `StartOpenScreenDiscovery()` / `StartAdbMdnsDiscovery()` |
| `libandroidfw`、`libfastdeploy_host`、`bin2c_fastdeployagent` | `frameworks/base`、Java deploy agent | 不編 `client/fastdeploy.cpp`、`fastdeploy/deploypatchgenerator/*`；`compat/fastdeploy_disabled.cpp` 讓 `get_device_api_level()` 回 0，`--fastdeploy` 自動改一般安裝 |
| `use_version_lib`（libbuildversion） | `build/soong` | `compat/include/build/version.h` + `compat/build_version.cpp`，回傳 `<tag>-<adb commit 前 12 碼>` |
| genrule `platform_tools_version` | Soong | CMake 從 `Pkg.Revision` 產生 `platform_tools_version.h`（`compat/platform_tools_version.h.in`） |
| `libgtest_prod_headers` | googletest | `compat/include/gtest/gtest_prod.h`，只定義 `FRIEND_TEST` |
| `__android_log_error_write` | 裝置 liblog.so 的平台私有符號，NDK stub 沒有 | `compat/liblog_safetynet.cpp`，改成寫 logcat 警告（CI 實際連結失敗後才加） |

影響：`adb mdns services` 不會列出裝置，`--fastdeploy` 改一般安裝；用明確位址的 `adb pair` / `adb connect` 不受影響。

**日誌**：`ADB_HOST=1` 時 `adb_trace.cpp` 的 `AdbLogger` 走 `StderrLogger`，CLI 訊息會寫到 stderr，不需要補丁。

## 6. 補丁規則

1. 先用未修補的 AOSP 原始碼在 CI 試編。只針對 CI 真的出現的 NDK/Bionic 編譯錯誤，或模擬器測試真的失敗的執行期問題修補。
2. 能在 `compat/` 加原創檔解決就不改 AOSP 檔案。
3. 補丁放 `patches/<checkout 目錄>/NNNN-*.patch`，由 `scripts/apply-patches.sh` 用 `git apply` 依檔名套用。
   `fetch-aosp.sh` 會先把每個 checkout 還原乾淨，所以從快取還原的原始碼也能重複套用。
4. 補丁開頭（第一個 `diff --git` 之前）寫明：哪個 CI 步驟失敗、錯誤訊息、為什麼這樣改在 Android 上是對的。
5. 寫補丁前用 HTTP 讀那一個檔案，在暫存目錄用 `git apply --check` 確認能套上。

目前唯一的補丁：`patches/adb/0001-adb-log-file-fallback-on-android.patch`（原因見 §9 第 5 點）。

## 7. CI workflow（`.github/workflows/build.yml`）

### 觸發

| 觸發 | 行為 |
|---|---|
| `schedule`：`cron: '0 11 * * 0'`（週日 11:00 UTC = 台灣 19:00 / 日本 20:00） | 有新 tag 或新 adb commit 才建置；測試通過後自動發佈 |
| `workflow_dispatch`：`aosp_ref`（空 = 最新）、`force`（boolean） | 已發佈過的版本要 `force=true` 才重建並更新 Release |
| `push` 到 `main`、`pull_request`，`paths` 只看 `scripts/**`、`cmake/**`、`compat/**`、`config/**`、`patches/**`、`.github/workflows/build.yml` | 只建置、測試、上傳 Artifact，**不發佈 Release** |

### 權限

- Workflow 預設 `contents: read`。
- `check` job：`actions: write`。`schedule` 觸發時執行
  `gh api -X PUT "repos/${GITHUB_REPOSITORY}/actions/workflows/build.yml/enable" || true`，
  避免長時間沒有 commit 時 GitHub 自動停用排程。
- `release` job：`contents: write`。
- `concurrency` 依 workflow + event + ref 分組；push / PR 會取消進行中的同組 run，排程和手動不取消。

### Jobs

1. **check**：keep-alive（僅 schedule）→ `audit-sources.sh` → `resolve-tag.sh`（`git ls-remote` 取最新 5 個
   `^android-[0-9]+\.[0-9]+\.[0-9]+_r[0-9]+$` tag，用 `sort -V` 排序，選第一個在 `repos.txt` 每個 repo 都存在的，
   commit 取 peeled `<tag>^{}`）→ 比對 Release：

   ```sh
   gh release list --limit 1000 --json tagName,name \
     --jq '.[] | select(.tagName == env.AOSP_TAG or (.name | contains(env.ADB_SHORT))) | .tagName'
   ```

   schedule / workflow_dispatch：已發佈且沒有 `force` → `build=false`；否則 `publish=true`。
   push / PR：`build=true`、`publish=false`。
2. **build**（matrix `arm64-v8a`、`x86_64`，`fail-fast: false`）：apt 裝 ninja、ccache → 設定 NDK → 抓 AOSP →
   套補丁 → host protoc（有快取就略過）→ `build-adb.sh` → 失敗時 `report-errors.sh` → `verify-elf.sh` →
   `write-build-info.sh` → `collect-licenses.sh` → `package.sh` → 上傳 `adb-<abi>` artifact（`adb`、
   `adb-<abi>.zip`、`SHA256SUMS`、`BUILD-INFO.txt`、`source-info.env`、`RELEASE-NOTES.md`）。
   `verify-elf.sh` 檢查：
   - `llvm-readelf -h`：`AArch64`（或 `Advanced Micro Devices X86-64`），PIE（DYN）。
   - `llvm-readelf -l`：interpreter 是 `/system/bin/linker64`。
   - `llvm-readelf -d`：NEEDED 只能是 `libc.so`、`libm.so`、`libdl.so`、`libz.so`、`liblog.so`；出現
     `libc++_shared.so` 或其他任何函式庫就失敗。
3. **test**：見 §8。
4. **release**：`needs: [check, build, test]` 全部成功且 `publish == 'true'`。下載 `adb-arm64-v8a` artifact，讀
   `source-info.env`，確認 tag 一致、`sha256sum -c SHA256SUMS`，然後 `gh release create <AOSP tag>
   --target $GITHUB_SHA`；Release 已存在時改用 `gh release upload --clobber` + `gh release edit`。

### 快取（`actions/cache`）

| 內容 | Key |
|---|---|
| NDK（`.tools/android-ndk-<ver>`） | `ndk-<NDK_VERSION>-linux` |
| AOSP 原始碼（`aosp/`） | `aosp-<tag>-<hash(config/repos.txt)>` |
| host protoc（`out/host-tools`） | `host-protoc-<tag>-<hash(host-protoc CMake、Protobuf.cmake、AospHelpers.cmake、build-host-protoc.sh)>` |
| ccache（編譯過的依賴庫目標檔） | `ccache-<abi>-<tag>-<run_id>-<attempt>`，restore-keys 退回同 abi |
| SDK、emulator、system image（`.tools/android-sdk`） | `scripts/ci-env.sh` 產生的 `SDK_CACHE_KEY` |

一律拆成 `actions/cache/restore` + `actions/cache/save`。ccache 的 save 用 `if: always()`，編譯失敗時也會保存，
下一輪只重編改過的檔案；只靠 `actions/cache` 的 post 步驟的話，失敗的 job 不會存快取。

### Release 格式

- Tag：AOSP tag，例如 `android-17.0.0_r1`。
- 標題：`adb <PLATFORM_TOOLS_VERSION> (<AOSP tag>, adb <adb commit 前 12 碼>)`。`check` 靠標題裡的 commit
  判斷「指向同一個 adb commit 的其他 tag」已經發佈過。
- 附檔：

  | 檔案 | 內容 |
  |---|---|
  | `adb` | 已 strip 的 ARM64 執行檔 |
  | `adb-arm64-v8a.zip` | `adb`、`BUILD-INFO.txt`、`licenses/` |
  | `SHA256SUMS` | 上面兩個檔案的校驗碼 |

- 說明：platform-tools 版本、AOSP tag 與 adb commit 的 `android.googlesource.com` 連結、NDK 版本與 revision、
  `c++_static` / `android-30`、未包含的功能、`SHA256SUMS` 內容。
- `licenses/` 只從 AOSP checkout 收集：每個 repo 頂層（`core` 另含 `libcutils`、`libcrypto_utils`、
  `diagnose_usb`；`logging` 另含 `liblog`；`protobuf` 另含 `third_party/utf8_range`）的 `NOTICE*`、`LICENSE*`、
  `COPYING*`、`MODULE_LICENSE_*`，symlink 用 `cp -L`。沒有授權檔、但 Android.bp 宣告 `Android-Apache-2.0` 的 repo
  （libziparchive）寫一份 `LICENSE-NOTE.txt`，指向另一個 checkout 收集到的 Apache 2.0 全文；兩者都沒有就失敗。
  `development` 沒有程式碼被連結，不收。libusb 是 LGPL-2.1，以靜態方式連結（與 AOSP 官方 platform-tools 相同）。

## 8. 模擬器自我調試冒煙測試

1. 啟用 KVM（udev 規則 `KERNEL=="kvm", GROUP="kvm", MODE="0666"`，再 `udevadm trigger --name-match=kvm`）。
2. `setup-android-sdk.sh`：cmdline-tools 解壓到 `$ANDROID_HOME/cmdline-tools/latest/`；`JAVA_HOME` 優先用 runner 的
   `JAVA_HOME_21_X64`；`sdkmanager --licenses < <(yes)`（`yes |` 在 pipefail 下會因 SIGPIPE 失敗）；
   `sdkmanager --install platform-tools emulator "system-images;android-34;google_apis;x86_64"`。
3. **先**執行 host 的 `adb start-server`，讓它產生 `~/.android/adbkey`。模擬器開機時會授權這把金鑰，裝置內的 adb
   之後沿用它。
4. `echo no | avdmanager create avd --force -n <name> -k <image>`；
   `emulator -avd <name> -no-window -no-audio -no-boot-anim -no-snapshot -gpu swiftshader_indirect
   -camera-back none -camera-front none -memory 3072 -port 5554`；等 `sys.boot_completed=1`。
5. Host 端 `adb -s emulator-5554 tcpip 5555`，讓 guest 的 adbd 也聽 TCP 5555。
6. 推 `adbkey`、`adbkey.pub` 到 `/data/local/tmp/.android/`，推 `device-self-test.sh` 和 adb。
7. 裝置內以 shell 使用者、`HOME=/data/local/tmp`、隔離的 server port `-P 5038` 執行：
   `adb version` → `start-server` → `connect 127.0.0.1:5555` → 最多等 30 秒到 `get-state` 是 `device` →
   `-s 127.0.0.1:5555 shell echo self-debug-ok` → 1 MiB 隨機檔 `push` 再 `pull`，用 `cmp` 比對 → `kill-server`。
8. x86_64 跑兩次：一次用 `adb shell` 給的環境，一次 `unset TMPDIR`（模擬由 app 啟動的程序）。兩次都必須通過。
9. arm64-v8a 盡力而為：x86_64 模擬器無法執行 ARM 指令列程式，失敗只會產生 warning。arm64 版要在實機上驗證。
10. 不論成敗都上傳 `out/logs`（emulator.log、logcat）。

## 9. 實際踩過的坑

1. **host protoc 缺 `descriptor.upb.h`**：protobuf v33 的 `libprotoc` 會編 upb / Rust generator，需要
   `protobuf_BUILD_LIBUPB=ON`（只對 host；target 只編 libprotobuf）。
2. **用到 runner 預裝的 NDK 27.3**：`common.sh` 原本沿用繼承來的 `ANDROID_NDK_HOME`，於是略過下載。現在一律覆寫，
   並檢查 revision。
3. **`undefined symbol: __android_log_error_write`**：libziparchive 用 `android_errorWriteLog()` 回報可疑 zip，
   這個符號裝置的 liblog.so 有、NDK stub 沒有 → `compat/liblog_safetynet.cpp`。lld 的 `>>> referenced by`
   也要放進錯誤報告，才看得出是誰引用。
4. **libziparchive 沒有授權檔**：見 §7 Release 格式的 `LICENSE-NOTE.txt`。
5. **`TMPDIR` 未設定時 server 起不來**：`GetLogFilePath()` 在沒有 `TMPDIR` 時用 `/tmp/adb.<uid>.log`，Android
   沒有 `/tmp`。補丁只在 `__ANDROID__` 下改成：`/data/local/tmp` 可寫就用它，否則用 adb 自己的 `~/.android`。
6. **看不到 CI 結果**：未登入的 GitHub API 配額被共用 IP 用光；背景輪詢網頁會被權限檢查擋下。改成請使用者回報後
   讀一次 run 頁面，CI 把錯誤寫成 annotation。
7. **本機是 Windows**：`core.autocrlf=true` 會把腳本變成 CRLF → `.gitattributes` 設 `* text=auto eol=lf`；
   執行權限用 `git update-index --chmod=+x`，workflow 一律用 `bash scripts/x.sh` 呼叫；PowerShell 的 here-string
   不會變成 stdin，commit 訊息要寫成檔案再 `git commit -F <file>`。
8. **artifact 會失去執行權限**：`download-artifact` 之後要 `chmod +x`。
9. **`actions/*` 的大版本要先查**：用不存在的大版本 tag workflow 會直接失敗。2026-11 時是 `checkout@v7`、
   `cache@v6`（含 `cache/restore`、`cache/save`）、`upload-artifact@v7`、`download-artifact@v8`。
10. **push 不會產生 Release**：這是規格要求。第一個 Release 要等週日排程，或手動 Run workflow。

## 10. 版本基準（2026-11-29）

| 項目 | 值 |
|---|---|
| AOSP tag | `android-17.0.0_r1`（14 個 repo 都有） |
| adb commit | `9084198a2d4b` |
| PLATFORM_TOOLS_VERSION | `37.0.0` |
| protobuf | v33.5（C++ 6.33.5），需要 abseil-cpp |
| NDK | r30，`30.0.16248370`，SHA-1 `5107f898313790e449e87eee2183d9a20602dee9` |
| cmdline-tools | `commandlinetools-linux-16111833_latest.zip`，SHA-1 `e025545c62a8e64c7559119566a569fb1dec5f60` |
| 模擬器映像 | `system-images;android-34;google_apis;x86_64` |
| 產物 | stripped arm64 `adb` 約 5.4 MB，zip 約 2.5 MB |
| 第一個 Release | `android-17.0.0_r1`，標題「adb 37.0.0 (android-17.0.0_r1, adb 9084198a2d4b)」，2026-11-29 由 workflow_dispatch 發佈 |

## 11. 完成前檢查清單

- [ ] `scripts/audit-sources.sh` 通過：沒有 `android.googlesource.com`、`dl.google.com` 以外的網址，只用官方 `actions/*`。
- [ ] `llvm-readelf -h` 是 `AArch64`；`llvm-readelf -d` 只有允許的五個系統 `.so`；interpreter 是 `/system/bin/linker64`。
- [ ] 冒煙測試在 Google 官方模擬器通過（x86_64，含 `TMPDIR` 未設定的情況）。
- [ ] 每週 cron（`0 11 * * 0` 或其他每週時段）與排程 keep-alive 步驟都已設定。
- [ ] `schedule` 只在 AOSP 有新 tag 或新 adb commit 時建置，且只在模擬器測試通過後發佈；push / PR 永遠不發佈。
- [ ] Release 有 `adb`、`adb-arm64-v8a.zip`（`adb`、`BUILD-INFO.txt`、只來自 AOSP checkout 的 `licenses/`）、`SHA256SUMS`。
- [ ] 每個 `compat/` 檔案和補丁都附有原因註解，對應到白名單外的依賴或一次真實的 CI 失敗。

## 12. 待處理

- arm64-v8a 版還沒在實機上執行過；需要在 Android 11+ 手機上跑一次 `adb pair` / `adb connect 127.0.0.1:<port>`。
- GitHub repo 已改名為 `ShingWong08/adb-for-arm64`，本機 `origin` 仍是舊網址（靠轉址可用），可以用
  `git remote set-url origin https://github.com/ShingWong08/adb-for-arm64.git` 更新。
