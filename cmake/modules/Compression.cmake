# Compression libraries used by adb's file sync and incremental install.

# external/brotli — Android.bp "libbrotli": c/{common,dec,enc}/*.c, -O2
set(_brotli "${AOSP_DIR}/brotli")
aosp_glob(BROTLI_SRCS "${_brotli}" "c/common/*.c" "c/dec/*.c" "c/enc/*.c")
add_library(aosp_brotli STATIC ${BROTLI_SRCS})
target_include_directories(aosp_brotli PUBLIC "${_brotli}/c/include")
target_compile_options(aosp_brotli PRIVATE -O2)
target_link_libraries(aosp_brotli PUBLIC m)

# external/lz4 — lib/Android.bp "liblz4"
set(_lz4 "${AOSP_DIR}/lz4/lib")
aosp_sources(LZ4_SRCS "${_lz4}" lz4.c lz4hc.c lz4frame.c xxhash.c)
add_library(aosp_lz4 STATIC ${LZ4_SRCS})
target_include_directories(aosp_lz4 PUBLIC "${_lz4}")

# external/zstd — Android.bp "libzstd": lib/*/*.c
set(_zstd "${AOSP_DIR}/zstd")
aosp_glob(ZSTD_SRCS "${_zstd}" "lib/*/*.c")
add_library(aosp_zstd STATIC ${ZSTD_SRCS})
target_include_directories(aosp_zstd PUBLIC "${_zstd}/lib" PRIVATE "${_zstd}/lib/common")
target_compile_definitions(aosp_zstd PRIVATE ZSTD_HAVE_WEAK_SYMBOLS=0 ZSTD_TRACE=0)
if(ANDROID_ABI STREQUAL "x86_64")
  # As in Android.bp: the x86-64 Huffman decoder is a .S file that the *.c glob omits.
  target_compile_definitions(aosp_zstd PRIVATE ZSTD_DISABLE_ASM)
endif()
