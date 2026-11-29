# system/libziparchive — Android.bp "libziparchive" (INCFS_SUPPORT_DISABLED=1).
# zip_archive.h includes <gtest/gtest_prod.h>; compat/include provides FRIEND_TEST.

set(_zip "${AOSP_DIR}/libziparchive")
aosp_require_dirs("${_zip}/include" "${_zip}/incfs_support/include")
aosp_sources(ZIPARCHIVE_SRCS "${_zip}"
  zip_archive.cc
  zip_archive_stream_entry.cc
  zip_cd_entry_map.cc
  zip_error.cpp
  zip_writer.cc
)
add_library(aosp_ziparchive STATIC ${ZIPARCHIVE_SRCS})
target_include_directories(aosp_ziparchive
  PUBLIC "${_zip}/include" "${COMPAT_DIR}/include"
  PRIVATE "${_zip}/incfs_support/include"
)
target_compile_definitions(aosp_ziparchive PRIVATE
  ZLIB_CONST
  _FILE_OFFSET_BITS=64
  INCFS_SUPPORT_DISABLED=1
)
target_link_libraries(aosp_ziparchive PUBLIC aosp_libbase aosp_liblog z)
