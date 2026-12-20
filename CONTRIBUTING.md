# Contributing to `galaxy-nabu`

1. Keep commits focused on a single fix, script, or patch.
2. Validate shell syntax before pushing: `bash -n scripts/<path>.sh`.
3. If you touch `docs/known-issues.json`, verify it parses cleanly: `python3 -m json.tool docs/known-issues.json`.
4. Do not commit prebuilt images (`*.img`, `*.zip`, `*.tar.*`), proprietary ROM dumps, or tokens.
5. For bug reports, always attach `adb logcat -b all` (and `dmesg` for kernel/module issues).
