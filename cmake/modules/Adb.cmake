# packages/modules/adb — the host-side `adb` (Android.bp "adb" / adb_binary_host_defaults),
# compiled for Android with the NDK.
#
# adb's own modules are OBJECT libraries linked straight into the executable, so the
# order of adb's internal static libraries (which reference each other) doesn't matter.
#
# Left out on purpose (dependencies outside the AOSP allowlist), replaced by compat/:
#   client/adbmdns/adbmdns.cpp                          -> compat/mdns_disabled.cpp
#   client/fastdeploy.cpp, libfastdeploy_host           -> compat/fastdeploy_disabled.cpp
#   libbuildversion (use_version_lib)                   -> compat/build_version.cpp
#   genrule platform_tools_version                      -> compat/platform_tools_version.h.in
#   adbd_flags_c_lib (adbd-only aconfig header)         -> compat/include/com_android_adbd_flags.h

set(ADB "${AOSP_DIR}/adb")
set(ADB_GEN "${CMAKE_BINARY_DIR}/gen")
file(MAKE_DIRECTORY "${ADB_GEN}/proto" "${ADB_GEN}/include")

# adb_defaults (cflags that change behavior; AOSP's warning flags are not repeated).
set(ADB_DEFINES ADB_HOST=1 ANDROID_BASE_UNIQUE_FD_DISABLE_IMPLICIT_CONVERSION=1)
# cpp_std: "experimental" is gnu++2c in current Soong.
set(ADB_CXX_STANDARD 26)

# ---------------------------------------------------------------------------------------
# platform_tools_version.h from development/sdk/plat_tools_source.prop_template
set(_prop "${AOSP_DIR}/development/sdk/plat_tools_source.prop_template")
if(NOT EXISTS "${_prop}")
  message(FATAL_ERROR "${_prop} not found")
endif()
file(STRINGS "${_prop}" _rev_line REGEX "^Pkg\\.Revision=")
string(REGEX REPLACE "^Pkg\\.Revision=" "" PLATFORM_TOOLS_VERSION "${_rev_line}")
string(STRIP "${PLATFORM_TOOLS_VERSION}" PLATFORM_TOOLS_VERSION)
if(NOT PLATFORM_TOOLS_VERSION MATCHES "^[0-9]+\\.[0-9]+\\.[0-9]+")
  message(FATAL_ERROR "Unexpected Pkg.Revision in ${_prop}: '${PLATFORM_TOOLS_VERSION}'")
endif()
message(STATUS "PLATFORM_TOOLS_VERSION: ${PLATFORM_TOOLS_VERSION}")
configure_file("${COMPAT_DIR}/platform_tools_version.h.in"
               "${ADB_GEN}/include/platform_tools_version.h" @ONLY)

# ---------------------------------------------------------------------------------------
# Protocol buffers, generated with the host protoc into ${ADB_GEN}/proto using the same
# paths as Soong (relative to the declaring Android.bp's directory).
#
# adb_protoc(OUT <var> ROOT <dir> [LITE] PROTOS <relative .proto paths...>)
function(adb_protoc)
  cmake_parse_arguments(P "LITE" "OUT;ROOT" "PROTOS" ${ARGN})
  set(out_kind "")
  if(P_LITE)
    set(out_kind "lite:")
  endif()
  set(generated "")
  foreach(proto IN LISTS P_PROTOS)
    if(NOT EXISTS "${P_ROOT}/${proto}")
      message(FATAL_ERROR "proto not found: ${P_ROOT}/${proto}")
    endif()
    string(REGEX REPLACE "\\.proto$" "" stem "${proto}")
    set(cc "${ADB_GEN}/proto/${stem}.pb.cc")
    set(h "${ADB_GEN}/proto/${stem}.pb.h")
    add_custom_command(
      OUTPUT "${cc}" "${h}"
      COMMAND "${HOST_PROTOC}"
              "--proto_path=${P_ROOT}"
              "--proto_path=${AOSP_DIR}/protobuf/src"
              "--cpp_out=${out_kind}${ADB_GEN}/proto"
              "${P_ROOT}/${proto}"
      DEPENDS "${P_ROOT}/${proto}" "${HOST_PROTOC}"
      COMMENT "protoc ${proto}"
      VERBATIM)
    list(APPEND generated "${cc}" "${h}")
  endforeach()
  set(${P_OUT} "${generated}" PARENT_SCOPE)
endfunction()

# proto/Android.bp: libadb_protos (lite), libapp_processes_protos_full,
# libadb_host_protos (full); Android.bp: libfastdeploy_host's ApkEntry.proto (lite).
adb_protoc(OUT _protos_lite ROOT "${ADB}/proto" LITE PROTOS key_type.proto pairing.proto)
adb_protoc(OUT _protos_full ROOT "${ADB}/proto" PROTOS app_processes.proto adb_host.proto adb_known_hosts.proto)
adb_protoc(OUT _protos_fastdeploy ROOT "${ADB}" LITE PROTOS fastdeploy/proto/ApkEntry.proto)

add_library(adb_protos OBJECT ${_protos_lite} ${_protos_full} ${_protos_fastdeploy})
target_include_directories(adb_protos PUBLIC "${ADB_GEN}/proto")
target_link_libraries(adb_protos PUBLIC protobuf::libprotobuf)

# ---------------------------------------------------------------------------------------
# crypto/Android.bp "libadb_crypto"
aosp_sources(_srcs "${ADB}" crypto/key.cpp crypto/rsa_2048_key.cpp crypto/x509_generator.cpp)
add_library(adb_crypto OBJECT ${_srcs})
target_include_directories(adb_crypto PUBLIC "${ADB}/crypto/include" PRIVATE "${ADB}")
target_link_libraries(adb_crypto PUBLIC adb_protos aosp_libbase aosp_crypto aosp_crypto_utils)

# tls/Android.bp "libadb_tls_connection"
aosp_sources(_srcs "${ADB}" tls/adb_ca_list.cpp tls/tls_connection.cpp)
add_library(adb_tls_connection OBJECT ${_srcs})
target_include_directories(adb_tls_connection PUBLIC "${ADB}/tls/include")
target_link_libraries(adb_tls_connection PUBLIC aosp_libbase aosp_ssl)

# pairing_auth/Android.bp "libadb_pairing_auth"
aosp_sources(_srcs "${ADB}" pairing_auth/aes_128_gcm.cpp pairing_auth/pairing_auth.cpp)
add_library(adb_pairing_auth OBJECT ${_srcs})
target_include_directories(adb_pairing_auth PUBLIC "${ADB}/pairing_auth/include")
target_link_libraries(adb_pairing_auth PUBLIC aosp_libbase aosp_crypto)

# pairing_connection/Android.bp "libadb_pairing_connection"
aosp_sources(_srcs "${ADB}" pairing_connection/pairing_connection.cpp)
add_library(adb_pairing_connection OBJECT ${_srcs})
target_include_directories(adb_pairing_connection PUBLIC "${ADB}/pairing_connection/include")
target_link_libraries(adb_pairing_connection PUBLIC
  adb_pairing_auth adb_tls_connection adb_protos aosp_libbase aosp_ssl)

# Replacement for Soong's libbuildversion.
add_library(adb_buildversion OBJECT "${COMPAT_DIR}/build_version.cpp")
target_include_directories(adb_buildversion PUBLIC "${COMPAT_DIR}/include")
target_compile_definitions(adb_buildversion PRIVATE "ADB_OFFICIAL_BUILD_NUMBER=\"${ADB_BUILD_NUMBER}\"")

# ---------------------------------------------------------------------------------------
# Android.bp "libadb_host": libadb_srcs + client sources, target linux + not_windows.
aosp_sources(_libadb_srcs "${ADB}"
  adb.cpp
  adb_io.cpp
  adb_listeners.cpp
  adb_mdns.cpp
  adb_trace.cpp
  adb_unique_fd.cpp
  adb_utils.cpp
  apacket_reader.cpp
  fdevent/fdevent.cpp
  services.cpp
  sockets.cpp
  socket_spec.cpp
  sysdeps/env.cpp
  sysdeps/errno.cpp
  transport.cpp
  transport_fd.cpp
  types.cpp
)
aosp_sources(_libadb_host_srcs "${ADB}"
  client/blame_kill.cpp
  client/adbusb/adb_usb_connection.cpp
  client/adbusb/adb_usb_descriptors.cpp
  client/auth.cpp
  client/adb_wifi.cpp
  client/detach.cpp
  client/discovered_services.cpp
  client/mdns_tracker.cpp
  client/usb_libusb.cpp
  client/usb_libusb_device.cpp
  client/usb_libusb_hotplug.cpp
  client/usb_libusb_inhouse_hotplug.cpp
  client/transport_emulator.cpp
  client/mdns_utils.cpp
  client/transport_mdns.cpp
  client/transport_usb.cpp
  client/pairing/pairing_client.cpp
  # target linux
  client/usb_linux.cpp
  client/usb_linux_netlink.cpp
  client/adbusb/linux.cpp
  fdevent/fdevent_epoll.cpp
  # target not_windows
  sysdeps_unix.cpp
  sysdeps/posix/network.cpp
)
add_library(adb_host OBJECT ${_libadb_srcs} ${_libadb_host_srcs} "${COMPAT_DIR}/mdns_disabled.cpp")
target_include_directories(adb_host PUBLIC "${ADB}" "${ADB_GEN}/include")
target_compile_definitions(adb_host PUBLIC ${ADB_DEFINES})
target_link_libraries(adb_host PUBLIC
  adb_crypto
  adb_pairing_connection
  adb_tls_connection
  adb_protos
  adb_buildversion
  aosp_libbase
  aosp_liblog
  aosp_crypto
  aosp_crypto_utils
  aosp_cutils_sockets
  aosp_diagnose_usb
  aosp_procinfo
  aosp_utils_unicode
  aosp_libusb
)

# ---------------------------------------------------------------------------------------
# Android.bp "adb" (adb_binary_host_defaults), minus client/fastdeploy.cpp.
aosp_sources(_adb_bin_srcs "${ADB}"
  client/adb_client.cpp
  client/bugreport.cpp
  client/commandline.cpp
  client/file_sync_client.cpp
  client/main.cpp
  client/console.cpp
  client/adb_install.cpp
  client/line_printer.cpp
  client/incremental.cpp
  client/incremental_server.cpp
  client/incremental_utils.cpp
  shell_service_protocol.cpp
)
add_executable(adb ${_adb_bin_srcs} "${COMPAT_DIR}/fastdeploy_disabled.cpp")
set_target_properties(adb PROPERTIES RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")

foreach(t adb_host adb)
  set_target_properties(${t} PROPERTIES CXX_STANDARD ${ADB_CXX_STANDARD} CXX_EXTENSIONS ON)
endforeach()

# Every OBJECT library is listed explicitly: object files of an OBJECT library are only
# linked into targets that name it directly.
target_link_libraries(adb PRIVATE
  adb_host
  adb_crypto
  adb_tls_connection
  adb_pairing_auth
  adb_pairing_connection
  adb_protos
  adb_buildversion
  aosp_liblog_compat
  aosp_brotli
  aosp_lz4
  aosp_zstd
  aosp_ziparchive
  aosp_ssl
  aosp_crypto
  aosp_crypto_utils
  aosp_cutils_sockets
  aosp_diagnose_usb
  aosp_procinfo
  aosp_utils_unicode
  aosp_libusb
  aosp_libbase
  aosp_liblog
  protobuf::libprotobuf
  z
)
