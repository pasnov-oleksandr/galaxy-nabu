# Build Pipeline Notes

Unlike monolithic single-workflow builds, `galaxy-nabu` splits image generation into modular scripts under `scripts/`.

## Key Kernel & Boot Constraints
- **Pinned `kernelrelease`:** `6.18.39-4k-g6031b6406af6` (must match `vendor_dlkm` / `vendor_boot` modules so they load cleanly).
- **Module signature & BTF:** `MODULE_SIG_PROTECT` disabled and `MODULE_ALLOW_BTF_MISMATCH` enabled when pairing a custom/prebuilt kernel with vendor modules signed by a different key and built against a different `vmlinux` BTF.
- **LTO & boot repacking:** Match target LTO mode and truncate repacked `boot.img` to the exact original partition size to avoid stale AVB footers.
- **Verification:** Checksums (`SHA256SUMS`) and basic layout/syntax checks run via `scripts/debug/check_artifacts.sh` and `.github/workflows/verify.yml`.
