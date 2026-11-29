# external/abseil-cpp + external/protobuf, built with the CMake files that ship inside
# those AOSP checkouts (abseil's Android.bp alone is ~12k lines / 100+ modules, and
# protobuf's CMake keeps its own source lists in src/file_lists.cmake).
#
# protobuf's CMake can fall back to downloading Abseil from GitHub. That path is closed:
# Abseil is added first (so absl::strings already exists), local dependencies are
# required, and FetchContent is fully disconnected.
#
# Used by both the target build (BUILD_PROTOC OFF: libprotobuf only) and
# cmake/host-protoc (BUILD_PROTOC ON).

function(adb_add_abseil_and_protobuf)
  cmake_parse_arguments(ARG "" "BUILD_PROTOC" "" ${ARGN})
  if(NOT DEFINED ARG_BUILD_PROTOC)
    set(ARG_BUILD_PROTOC OFF)
  endif()

  aosp_require_dirs("${AOSP_DIR}/abseil-cpp" "${AOSP_DIR}/protobuf")

  set(FETCHCONTENT_FULLY_DISCONNECTED ON CACHE BOOL "" FORCE)
  set(BUILD_TESTING OFF CACHE BOOL "" FORCE)

  set(ABSL_PROPAGATE_CXX_STD ON CACHE BOOL "" FORCE)
  set(ABSL_ENABLE_INSTALL OFF CACHE BOOL "" FORCE)
  set(ABSL_BUILD_TESTING OFF CACHE BOOL "" FORCE)
  set(ABSL_BUILD_TEST_HELPERS OFF CACHE BOOL "" FORCE)
  add_subdirectory("${AOSP_DIR}/abseil-cpp" "${CMAKE_BINARY_DIR}/aosp/abseil-cpp" EXCLUDE_FROM_ALL)
  if(NOT TARGET absl::strings)
    message(FATAL_ERROR "abseil-cpp from ${AOSP_DIR}/abseil-cpp did not define absl::strings")
  endif()

  set(protobuf_LOCAL_DEPENDENCIES_ONLY ON CACHE BOOL "" FORCE)
  set(protobuf_FORCE_FETCH_DEPENDENCIES OFF CACHE BOOL "" FORCE)
  set(protobuf_ABSL_PROVIDER "module" CACHE STRING "" FORCE)
  set(protobuf_BUILD_TESTS OFF CACHE BOOL "" FORCE)
  set(protobuf_BUILD_CONFORMANCE OFF CACHE BOOL "" FORCE)
  set(protobuf_BUILD_EXAMPLES OFF CACHE BOOL "" FORCE)
  # libprotoc (v33) compiles the upb/Rust generators, which include upb's generated
  # descriptor headers, so libupb is needed whenever protoc is built.
  set(protobuf_BUILD_LIBUPB ${ARG_BUILD_PROTOC} CACHE BOOL "" FORCE)
  set(protobuf_BUILD_SHARED_LIBS OFF CACHE BOOL "" FORCE)
  set(protobuf_INSTALL OFF CACHE BOOL "" FORCE)
  set(protobuf_WITH_ZLIB OFF CACHE BOOL "" FORCE)
  set(protobuf_BUILD_LIBPROTOC ${ARG_BUILD_PROTOC} CACHE BOOL "" FORCE)
  set(protobuf_BUILD_PROTOC_BINARIES ${ARG_BUILD_PROTOC} CACHE BOOL "" FORCE)
  add_subdirectory("${AOSP_DIR}/protobuf" "${CMAKE_BINARY_DIR}/aosp/protobuf" EXCLUDE_FROM_ALL)
  if(NOT TARGET protobuf::libprotobuf)
    message(FATAL_ERROR "protobuf from ${AOSP_DIR}/protobuf did not define protobuf::libprotobuf")
  endif()
endfunction()
