// Original source for adb-for-arm64-official (not copied from AOSP).
//
// Why: libziparchive reports malformed/suspicious zip files through android_errorWriteLog()
// from <log/log_safetynet.h>, which expands to __android_log_error_write(). The device's
// liblog.so exports that function, but it is a platform-only symbol that the NDK's liblog
// stub does not provide, so linking adb with the NDK failed with
//   ld.lld: error: undefined symbol: __android_log_error_write
// This definition (checked against the AOSP declaration by including the header) writes the
// event to logcat as a warning instead of the platform's SafetyNet event log.

#include <android/log.h>
#include <log/log_safetynet.h>

int __android_log_error_write(int tag, const char* subTag, int32_t uid, const char* data,
                              uint32_t dataLen) {
    (void)data;
    __android_log_print(ANDROID_LOG_WARN, "adb", "safetynet event 0x%x %s uid=%d (%u bytes)", tag,
                        subTag != nullptr ? subTag : "", static_cast<int>(uid),
                        static_cast<unsigned>(dataLen));
    return 0;
}
