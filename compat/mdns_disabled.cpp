// Original source for adb-for-arm64-official (not copied from AOSP).
//
// Why: the host adb in AOSP discovers devices over mDNS through
//   * client/adbmdns/adbmdns.cpp  needs the Rust crate libadbmdns_bridge (simple_dns, mio, ...)
// That dependency is not on this project's allowlist, so that file is not compiled.
// client/transport_mdns.cpp still calls StartAdbMdnsDiscovery() when the server starts;
// it is provided here and does nothing. Pairing and connecting with an explicit address
// (`adb pair 127.0.0.1:PORT`, `adb connect 127.0.0.1:PORT`) does not use mDNS.

#include "adb_trace.h"
#include "client/adbmdns/adbmdns.h"

void StartAdbMdnsDiscovery() {
    DLOG(MDNS) << "mDNS discovery is not part of this build (libadbmdns excluded)";
}
