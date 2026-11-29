# Pieces of platform/system/core that adb links.

set(_core "${AOSP_DIR}/core")

# libcutils/Android.bp "libcutils_sockets" (target android). adb only includes
# <cutils/sockets.h>, so the rest of libcutils (ashmem, trace, android_reboot, ... which
# need bionic-internal headers) is not built.
set(_cutils "${_core}/libcutils")
aosp_sources(CUTILS_SOCKETS_SRCS "${_cutils}"
  sockets.cpp
  android_get_control_file.cpp
  socket_inaddr_any_server_unix.cpp
  socket_local_client_unix.cpp
  socket_local_server_unix.cpp
  socket_network_client_unix.cpp
  sockets_utils.cpp
  sockets_unix.cpp
)
add_library(aosp_cutils_sockets STATIC ${CUTILS_SOCKETS_SRCS})
target_include_directories(aosp_cutils_sockets PUBLIC "${_cutils}/include" PRIVATE "${_cutils}")
target_link_libraries(aosp_cutils_sockets PUBLIC aosp_libbase aosp_liblog)

# libcrypto_utils/Android.bp "libcrypto_utils"
set(_cu "${_core}/libcrypto_utils")
aosp_sources(CRYPTO_UTILS_SRCS "${_cu}" android_pubkey.cpp)
add_library(aosp_crypto_utils STATIC ${CRYPTO_UTILS_SRCS})
target_include_directories(aosp_crypto_utils PUBLIC "${_cu}/include")
target_link_libraries(aosp_crypto_utils PUBLIC aosp_crypto)

# diagnose_usb/Android.bp "libdiagnose_usb"
set(_du "${_core}/diagnose_usb")
aosp_sources(DIAGNOSE_USB_SRCS "${_du}" diagnose_usb.cpp)
add_library(aosp_diagnose_usb STATIC ${DIAGNOSE_USB_SRCS})
target_include_directories(aosp_diagnose_usb PUBLIC "${_du}/include")
target_link_libraries(aosp_diagnose_usb PUBLIC aosp_libbase)
