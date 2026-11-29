# external/libusb — Android.bp "libusb" (libusb_defaults, target android/linux).
# AOSP ships the Android config.h in libusb/android/.

set(_usb "${AOSP_DIR}/libusb")
aosp_require_dirs("${_usb}/include" "${_usb}/android")
aosp_sources(LIBUSB_SRCS "${_usb}"
  libusb/core.c
  libusb/descriptor.c
  libusb/hotplug.c
  libusb/io.c
  libusb/sync.c
  libusb/strerror.c
  libusb/os/events_posix.c
  libusb/os/linux_usbfs.c
  libusb/os/threads_posix.c
  libusb/os/linux_netlink.c
)
add_library(aosp_libusb STATIC ${LIBUSB_SRCS})
target_include_directories(aosp_libusb
  PUBLIC "${_usb}/include"
  PRIVATE "${_usb}/android" "${_usb}/libusb" "${_usb}/libusb/os"
)
target_compile_definitions(aosp_libusb PRIVATE ENABLE_LOGGING=1)
target_link_libraries(aosp_libusb PUBLIC log)
