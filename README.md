# [ROM][UNOFFICIAL] One UI 9.0 for Xiaomi Pad 5 (`nabu`)

**One UI 9.0** ported from the **Galaxy Tab S9 Wi-Fi (`SM-X710` / `gts9wifi`)** to the **Xiaomi Pad 5 (`nabu`)**, running on the **`nabu`** platform (vendor, kernel modules, boot images) with the prebuilt **`nabu-ack` 6.18.39** kernel.

---

## Step-by-Step Build Architecture

1. **Kernel & Platform Base (`nabu`)**:
   - Uses prebuilt `nabu-ack` kernel (`6.18.39-4k-g6031b6406af6`) from `/git/nabu-ack/out`.
   - Uses `sm8150-xiaomi-nabu.dtb` and clean `nabu` `vendor`, `odm`, `boot`, `dtbo` partitions.
2. **System Port (`gts9wifi` → `nabu`)**:
   - Extracts and patches Samsung One UI 9.0 `system` / `product` / `system_ext` from `gts9wifi`.
   - Repacks dynamic partitions into `super.img` via `lpmake` (EROFS).
3. **Cloud Storage & Sync (`rclone` / Google Drive)**:
   - Lightweight repo synced as a single archive without build artifacts or toolchains.
   - Packages and versioned releases stored on `google:nabu-oneui`.

---

## Requirements

- **Xiaomi Pad 5 (`nabu`)** only, bootloader unlocked
- `vbmeta` verification disabled
- Custom recovery (`TWRP` / `OrangeFox` for `nabu`)

---

## Install (Clean)

1. Back up your data: **Format Data** wipes internal storage.
2. Boot into recovery (**Volume Up + Power**).
3. Flash the generated `OneUI9-nabu-<date>.zip` (writes `system`, `vendor`, `odm`, `boot`, `dtbo`, `vbmeta_system`; bootloader, EFS, modem and persist are never touched).
4. **Wipe → Format Data → yes**.
5. **Reboot → System**. First boot takes a few minutes.

---

## What Works / Known Issues

- **Target display:** Xiaomi Pad 5 (`2560x1600 @ 120 Hz`)
- **SELinux:** permissive during bring-up
- **Play Integrity:** device integrity fails on unlocked bootloader (standard for custom ROMs)

---

## Credits

- **Samsung** (One UI 9.0 / `gts9wifi` base)
- **Xiaomi / LineageOS `nabu` maintainers** (platform, vendor)
- **`nabu-ack` 6.18 kernel**
- **OrangeFox / TWRP Recovery Project**
