// Original source for adb-for-arm64-official (not copied from AOSP).
//
// Why: the host adb in AOSP discovers devices over mDNS through one of two backends:
//   * client/openscreen/*         needs platform/external/openscreen
//   * client/adbmdns/adbmdns.cpp  needs the Rust crate libadbmdns_bridge (simple_dns, mio, ...)
// Neither dependency is on this project's allowlist, so those files are not compiled.
// client/transport_mdns.cpp still calls one of the two entry points when the server starts;
// both are provided here and do nothing. Pairing and connecting with an explicit address
// (`adb pair 127.0.0.1:PORT`, `adb connect 127.0.0.1:PORT`) does not use mDNS.

#define TRACE_TAG MDNS

#include "adb_trace.h"
#include "client/adbmdns/adbmdns.h"
#include "client/openscreen/mdns_service.h"

void StartOpenScreenDiscovery() {
    VLOG(MDNS) << "mDNS discovery is not part of this build (external/openscreen excluded)";
}

void StartAdbMdnsDiscovery() {
    VLOG(MDNS) << "mDNS discovery is not part of this build (libadbmdns excluded)";
}
