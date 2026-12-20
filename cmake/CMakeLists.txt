# adb for Android devices, built from official AOSP sources with the Android NDK.
#
# Configure with the NDK toolchain, e.g. (scripts/build-adb.sh does this):
#   cmake -S cmake -B out/build-arm64-v8a -G Ninja \
#     -DCMAKE_TOOLCHAIN_FILE=$ANDROID_NDK_HOME/build/cmake/android.toolchain.cmake \
#     -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-30 -DANDROID_STL=c++_static \
#     -DAOSP_DIR=$PWD/aosp -DHOST_PROTOC=$PWD/out/host-tools/protoc
#
# Source lists mirror the Android.bp modules at the AOSP tag being built; each module file
# under modules/ names the Android.bp module it corresponds to.

cmake_minimum_required(VERSION 3.24)
project(adb_for_arm64_official LANGUAGES C CXX ASM)

if(NOT ANDROID)
  message(FATAL_ERROR "This project targets Android; configure it with the NDK's android.toolchain.cmake.")
endif()

set(AOSP_DIR "" CACHE PATH "Directory holding the AOSP checkouts (see config/repos.txt)")
set(HOST_PROTOC "" CACHE FILEPATH "protoc built for the build machine (scripts/build-host-protoc.sh)")
set(ADB_BUILD_NUMBER "unknown" CACHE STRING "Build identifier reported by `adb version`")

if(NOT IS_DIRECTORY "${AOSP_DIR}/adb")
  message(FATAL_ERROR "AOSP_DIR (${AOSP_DIR}) does not contain the AOSP checkouts")
endif()
if(NOT EXISTS "${HOST_PROTOC}")
  message(FATAL_ERROR "HOST_PROTOC (${HOST_PROTOC}) does not exist")
endif()

get_filename_component(COMPAT_DIR "${CMAKE_CURRENT_LIST_DIR}/../compat" ABSOLUTE)
list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}/modules")

include(AospCommon)
include(Protobuf)
adb_add_abseil_and_protobuf(BUILD_PROTOC OFF)
include(BoringSSL)
include(Compression)
include(Libusb)
include(Libbase)
include(SystemCore)
include(Libziparchive)
include(Libprocinfo)
include(Adb)
