# patches/

Minimal, original patches against the AOSP checkouts. `scripts/apply-patches.sh` applies
`patches/<checkout dir>/*.patch` (for example `patches/adb/0001-....patch`) in name order
with `git apply`, after `scripts/fetch-aosp.sh` has reset every checkout to the pristine tag.

Rules:

1. A patch is only added after the unpatched AOSP source has actually failed on CI
   (an NDK/Bionic compile error, or a runtime failure in the emulator smoke test).
2. Keep it as small as possible and put the reason at the top of the patch file, in the
   free-text area before the first `diff --git` line: which CI step failed, the error
   message, and why the change is correct on Android.
3. Prefer adding a file under `compat/` (wired up in `cmake/`) over editing AOSP files.

Current patches:

| Patch | CI failure that required it |
|---|---|
| `adb/0001-adb-log-file-fallback-on-android.patch` | Emulator smoke test with `TMPDIR` unset: the adb server's log path defaulted to `/tmp`, which Android doesn't have, so `start-server` failed |
