# Host build of `protoc` from the same AOSP checkout as the target libprotobuf, so the
# generated *.pb.cc/h match the runtime exactly. Built with the build machine's compiler.
cmake_minimum_required(VERSION 3.24)
project(adb_official_host_protoc LANGUAGES C CXX)

set(AOSP_DIR "" CACHE PATH "Directory holding the AOSP checkouts")
if(NOT IS_DIRECTORY "${AOSP_DIR}/protobuf")
  message(FATAL_ERROR "AOSP_DIR (${AOSP_DIR}) does not contain external/protobuf")
endif()

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_POSITION_INDEPENDENT_CODE ON)
set(BUILD_SHARED_LIBS OFF)
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_LIST_DIR}/../modules")
# Helpers only; the Android-specific flags in AospCommon.cmake don't apply to host tools.
include(AospHelpers)
include(Protobuf)
adb_add_abseil_and_protobuf(BUILD_PROTOC ON)
