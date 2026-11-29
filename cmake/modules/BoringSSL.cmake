# external/boringssl — Android.bp modules libcrypto / libssl.
# The source lists come from android-sources.cmake, which AOSP generates next to Android.bp.
# The generated assembly files guard themselves by architecture and object format, so the
# whole crypto_sources_asm list can be compiled for any ABI.

set(_bssl "${AOSP_DIR}/boringssl")
aosp_require_dirs("${_bssl}/src/include")
if(NOT EXISTS "${_bssl}/android-sources.cmake")
  message(FATAL_ERROR "${_bssl}/android-sources.cmake not found")
endif()

set(BORINGSSL_ROOT "${_bssl}/")
include("${_bssl}/android-sources.cmake")
foreach(var crypto_sources crypto_sources_asm ssl_sources)
  if(NOT ${var})
    message(FATAL_ERROR "android-sources.cmake did not define ${var}")
  endif()
endforeach()

add_library(aosp_crypto STATIC ${crypto_sources} ${crypto_sources_asm})
target_include_directories(aosp_crypto PUBLIC "${_bssl}/src/include")
target_compile_definitions(aosp_crypto PRIVATE BORINGSSL_IMPLEMENTATION)
target_compile_options(aosp_crypto PRIVATE -fvisibility=hidden)

add_library(aosp_ssl STATIC ${ssl_sources})
target_compile_definitions(aosp_ssl PRIVATE BORINGSSL_IMPLEMENTATION)
target_compile_options(aosp_ssl PRIVATE -fvisibility=hidden)
target_link_libraries(aosp_ssl PUBLIC aosp_crypto)
