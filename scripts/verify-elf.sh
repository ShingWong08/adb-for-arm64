#!/usr/bin/env bash
# Check a built adb with the NDK's llvm-readelf:
#   * ELF machine matches the ABI, PIE executable, Android's 64-bit linker
#   * DT_NEEDED contains nothing but Android system libraries
#
#   verify-elf.sh <path/to/adb> <arm64-v8a|x86_64>
. "$(dirname "$0")/lib/common.sh"

bin="${1:?usage: verify-elf.sh <adb> <abi>}"
abi="${2:?usage: verify-elf.sh <adb> <abi>}"
readelf="$NDK_BIN/llvm-readelf"
[ -x "$readelf" ] || die "llvm-readelf not found (run scripts/setup-ndk.sh)"
[ -f "$bin" ] || die "no such file: $bin"

case "$abi" in
  arm64-v8a) want_machine="AArch64" ;;
  x86_64) want_machine="Advanced Micro Devices X86-64" ;;
  *) die "unsupported ABI: $abi" ;;
esac

header="$("$readelf" -h "$bin")"
machine="$(sed -n 's/^ *Machine: *//p' <<<"$header")"
type="$(sed -n 's/^ *Type: *//p' <<<"$header")"
interp="$("$readelf" -l "$bin" | sed -n 's/.*Requesting program interpreter: \(.*\)\]/\1/p')"
needed="$("$readelf" -d "$bin" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')"

[ "$machine" = "$want_machine" ] || die "machine is '$machine', expected '$want_machine'"
[[ "$type" == DYN* ]] || die "ELF type is '$type', expected a PIE (DYN) executable"
[ "$interp" = "/system/bin/linker64" ] || die "interpreter is '$interp', expected /system/bin/linker64"

allowed=" libc.so libm.so libdl.so libz.so liblog.so "
bad=""
for lib in $needed; do
  case "$allowed" in *" $lib "*) ;; *) bad="$bad $lib" ;; esac
done
[ -z "$bad" ] || die "disallowed dynamic dependencies:$bad (allowed:$allowed)"

needed_list="$(echo $needed)"
log "machine=$machine type=$type interp=$interp"
log "NEEDED: $needed_list"
step_summary "### $abi"
step_summary ""
step_summary "- Machine: \`$machine\`"
step_summary "- Interpreter: \`$interp\`"
step_summary "- NEEDED: \`$needed_list\`"
step_summary "- Size: $(stat -c %s "$bin") bytes, SHA-256 \`$(sha256sum "$bin" | cut -d' ' -f1)\`"
