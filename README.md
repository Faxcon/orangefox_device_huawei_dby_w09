# OrangeFox Recovery (`fox_16.0`) Device Tree for Huawei MatePad 11 (DBY-W09)

> **Status:** Working unofficial Alpha port — verified on hardware with LineageOS 22.2 (Android 15), including full `/data` decryption (both unlocked and PIN/pattern locked), all 5 dynamic `super` partitions, FastbootD, MTP, real `adb sideload`, backup, USB-OTG, MicroSD, and theme persistence.  
> **Default Branch:** `fox_16.0` (targets the official [`OrangeFox/Manifest`](https://gitlab.com/OrangeFox/Manifest) `fox_16.0` / Android 16 / `R12.0` manifest).  
> **Origin:** Forked from the decryption-capable TWRP 11 tree [`Faxcon/twrp_device_huawei_dby_w09`](https://github.com/Faxcon/twrp_device_huawei_dby_w09) (`twrp-11` @ `e0245da`).

## Device Specifications

| Component | Details |
| :--- | :--- |
| **Device** | Huawei MatePad 11 (2021) |
| **Model / Codename** | `DBY-W09` (`dby_w09`) |
| **SoC** | Qualcomm Snapdragon 865 (`SM8250` / `kona`) |
| **Architecture** | `arm64-v8a` / `armeabi-v7a` (A-only, `AB_OTA_UPDATER := false`) |
| **Display** | `1600×2560` 120 Hz Video Mode panel (dual-plane SDE split in kernel) |
| **Backlight** | `/sys/class/backlight/panel0-backlight/brightness` (hardware max `3932`) |
| **Kernel (live-tested)** | Custom Linux **`4.19.157-perf+`** (`v13`, permissive SELinux patch for recovery) — [`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0) (`4.19.325` not yet live-tested as recovery kernel) |
| **Encryption** | FBE + hardware wrappedkey (`fileencryption=ice,wrappedkey`, `aes-256-cts`, `first_api_level=29` → fscrypt v1) |
| **Dynamic Partitions** | `super` (`system`, `vendor`, `odm`, `hw_product`, `cust`) |
| **Stock Base** | HarmonyOS 4.2 (Android 11 / SDK 30 base) |

## Split Recovery Architecture (Important)

Unlike standard Android devices, the Huawei MatePad 11 splits recovery into **4 separate partitions**:

| Partition | Block Device | Size | Header | Purpose |
| :--- | :--- | ---: | :--- | :--- |
| `recovery` | `sda19` | 96 MB | `v2` (`pagesize=4096`) | Kernel (`Image.gz`) + `recovery_dtbo` + DTB |
| `recovery_ramdisk` | `sda20` | **32 MB** | **`v0` (`pagesize=2048`, `kernel_size=0`)** | **Recovery rootfs (OrangeFox lives here)** |
| `recovery_vendor` | `sda21` | 24 MB | Vendor image | Stock touch daemon (`aptouch_daemon`), `qseecomd`, TEE libs |
| `recovery_vbmeta` | `sda24` | 1 MB | AVB metadata | Must use an empty-RoT re-signed image (`scripts/make_recovery_vbmeta.py`) for `/data` decryption |

> A standard `mka recoveryimage` output cannot be flashed directly to `recovery_ramdisk` (`sda20`). Repack the ramdisk as header `v0` with an empty kernel using [`scripts/build_ramdisk.sh`](scripts/build_ramdisk.sh) / [`scripts/repack_recovery_ramdisk.sh`](scripts/repack_recovery_ramdisk.sh).  
> Measured `fox_16.0` `recovery_ramdisk` size (A-only): **`gzip -9` ≈ 27.8 MB**, **`lzma -9` ≈ 15.6 MB** (DBY-W09 kernel supports `CONFIG_RD_GZIP=y` and `CONFIG_RD_LZMA=y`).

## Target Build Environment (`fox_16.0`)

```bash
mkdir -p ~/fox_16.0 && cd ~/fox_16.0
repo init --depth=1 -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0
repo sync -c -j4 --no-clone-bundle --no-tags
```

Apply the required source patches before building:

- `system/core`:
  - `patches/system_core/0001-init-checkmacperms-bypass.patch`
  - `patches/system_core/0002-init-reboot-normalize-shell.patch`
- `system/hwservicemanager`:
  - `patches/system_hwservicemanager/0001-allow-all-in-recovery.patch`
- `frameworks/native`:
  - `patches/frameworks_native/0001-servicemanager-allow-all-in-recovery.patch`
- `system/security/keystore2`:
  - `patches/system_security_keystore2/0001-allow-all-in-recovery.patch`
- `system/vold`:
  - `patches/system_vold/0001-fscrypt-leave-rom-keys-and-storage-alone.patch`
  - `patches/system_vold/0002-fscrypt-reload-keys-wrapper.patch`
- `bootable/recovery`:
  - `patches/bootable_recovery/0001-fscrypt-reload-keys-after-data-mount.patch`
  - `patches/bootable_recovery/0002-gui-battery-fix-retainaspect-scaling.patch`
  - `patches/bootable_recovery/0003-gui-slidervalue-fix-retainaspect-scaling.patch`

Build variables follow OrangeFox `R12.0` rules (do **not** set the obsolete `FOX_VERSION` variable):

```bash
export OUT_DIR=out
export SOONG_INCREMENTAL_ANALYSIS=false
export SOONG_NINJA=ninja
export GOGC=40
export FOX_BUILD_DEVICE=dby_w09
export OF_MAINTAINER=Faxcon
export FOX_BUILD_TYPE=Alpha          # valid case-sensitive values: Alpha, Beta, Stable
# export FOX_MAINTAINER_PATCH_VERSION=1   # optional numeric patch version
export KBUILD_BUILD_USER=dby KBUILD_BUILD_HOST=lineage BUILD_USERNAME=dby BUILD_HOSTNAME=lineage

source build/envsetup.sh
lunch twrp_dby_w09-bp2a-eng
m recoveryimage lptools_static hwservicemanager servicemanager.recovery keystore2 libion
```

Then assemble the header `v0` `recovery_ramdisk` image (use `REPACK_OPTS=--lzma` for LZMA compression):

```bash
bash device/huawei/dby_w09/scripts/build_ramdisk.sh \
    /path/to/extracted/vendor \
    /path/to/vndk30/libxml2.so \
    /path/to/out/dby_fox16_recovery_ramdisk.img
```

> **Note:** `scripts/build_ramdisk.sh` automatically stages the rebuilt `libion.so`, `libsysutils.so`, `lptools_static`, `keystore2`, and the recovery-patched `servicemanager.recovery` binary (preventing `m recovery` from overwriting it with the non-recovery `servicemanager`).

## Feature Status (Hardware Verified)

| Feature | OrangeFox `fox_16.0` (R12.0) |
| :--- | :---: |
| Fits within 32 MB `recovery_ramdisk` | Working (`gzip -9`: ~27.8 MB, `lzma -9`: ~15.6 MB) |
| Full-screen `1600×2560` GUI, backlight & sleep/wake | Working |
| Touch input (`aptouch_daemon` + watchdog) & swipe-to-unlock | Working |
| Battery percentage & charging icon scaling (`1600×2560`) | Working (`OF_USE_LEGACY_BATTERY_SERVICES := 1` + `0002` patch) |
| Slider thumb scaling (`1600×2560`, brightness / vibration) | Working (`0003` patch; visually verified) |
| Theme / Dark mode persistence (`/sdcard/Fox/.theme/`) | Working |
| A-only layout (no `Switch Slot` menu) | Working (`AB_OTA_UPDATER := false`) |
| Root ADB (`recovery`) & USB watchdog | Working |
| MTP + ADB (`18d1:4ee2`) | Working |
| `adb sideload` (`Total xfer: 1.00x`, `update-binary`) | Working (verified with harmless test ZIP) |
| FastbootD (`18d1:4ee0`, `is-userspace: yes`) | Working (`health-hal-2-1` started on `hwservicemanager.ready=true`) |
| Dynamic `super` partitions (`system`, `vendor`, `odm` ext4; `hw_product`, `cust` erofs) | Working (`5/5` via `twrp mount` / `unmount`) |
| MicroSD (`/external_sd`) & USB-OTG | Working |
| `/data` decryption — LineageOS 22.2 (A15, unlocked `spblob v3`) | Working (ROM keys verified untouched) |
| `/data` decryption — LineageOS 22.2 (A15, PIN / pattern locked) | Working |
| Backup (`/boot`, `96 MB`, `96 MB/sec`, `.sha2` verified) | Working (`/data` restore not yet tested) |
| Reboot (`Recovery`, `Fastboot`, `Bootloader`, `System`) & `Power Off` | Working |
| LineageOS 24.0 (Android 17) compatibility | Pending (not yet tested; A17 kernel must include `737b6759f`) |

## Key Technical Fixes for `fox_16.0` on DBY-W09

1. **Base framework VINTF manifest (`ramdisk_overlay/system/etc/vintf/manifest.xml`):** Android 16 `libvintf` only loads `/system/etc/vintf/manifest/*.xml` fragments (such as `android.system.keystore2-service.xml`) when a base `/system/etc/vintf/manifest.xml` exists.
2. **Userspace SELinux bypasses for recovery:** Huawei's recovery policy runs globally `Enforcing` while marking the `recovery` domain permissive, which causes userspace `selinux_check_access` calls to deny registration/access. Patched in `hwservicemanager`, `servicemanager.recovery` (`!defined(__ANDROID_RECOVERY__)`), and `keystore2`.
3. **Keyring preservation across `/data` remount:** Calls `android::vold::restoreCachedKeys("/data")` from `TWPartition::Mount()` so DE keys stay loaded after `Setup_Data_Media()` unmounts and remounts `/data`.
4. **FastbootD & `IHealth`:** Starts the already-present `health-hal-2-1` service once `hwservicemanager.ready=true`, unblocking `fastbootd`'s `get_health_service()` startup call and eliminating `charger` retry spam.
5. **A-only dynamic partitions:** Explicitly sets `AB_OTA_UPDATER := false` in `BoardConfig.mk` (Android 16 defaults it to `true`), removing the bogus `Switch Slot` menu and fixing `Prepare_Super_Volume()` for `system`, `vendor`, `odm`, `hw_product`, and `cust`.
6. **Tablet battery icon scaling:** Uses `scale_theme_min()` and `finalImage->GetWidth()/GetHeight()` in `gui/battery.cpp` so `retainaspect="1"` battery icons and dynamic fill bars align cleanly at `1600×2560`.
7. **Tablet slider thumb scaling:** Uses `scale_theme_min()`, `mHandleImage->GetWidth()/GetHeight()`, and `gr_get_width()/gr_get_height()` in `gui/slidervalue.cpp` so `retainaspect="1"` handle surfaces render without horizontal over-read or offset at `1600×2560`.

## Optional Charge Limit (Recovery Only, Default OFF)

A device-tree-only background daemon (`ramdisk_overlay/sbin/dby_charge_limit.sh`, no OrangeFox UI modifications) lets users cap battery charge while inside recovery. The config file is **not** created by default so charging is never restricted unless explicitly enabled.

- **Enable (example — 80% cap):** run in OrangeFox Terminal:
  ```sh
  echo 80 > /sdcard/Fox/charge_limit.conf
  ```
  (Also checks `/external_sd/Fox/charge_limit.conf`; accepts a plain integer `50`–`99` or `LIMIT=80`.)
- **Disable:**
  ```sh
  echo 0 > /sdcard/Fox/charge_limit.conf   # or delete the file
  ```
- **Check live log:**
  ```sh
  cat /tmp/charge_limit.log
  ```
- **Behavior:** polls every `30s`. At `capacity >= limit`, writes `0` to `/sys/class/power_supply/battery/charging_enabled`; at `capacity <= limit - 5` (hysteresis), resumes charging (`1`). When the config file is absent, `0`, or outside `50`–`99`, charging remains enabled. Automatically skipped in FastbootD.
- **Live test & kernel notes:**
  - **Live-tested on hardware** with recovery kernel **`4.19.157-perf+`** (`v13`, permissive SELinux patch): setting `80` at `92%` switched `charging_enabled=1->0`, `status=Not charging`, `current_now=-4`.
  - **Compatibility with `4.19.325` (LineageOS 22.2 / 24.0):** `POWER_SUPPLY_PROP_CHARGING_ENABLED` is present in `drivers/power/supply/qcom/qpnp-smb5.c` (`lines 1977, 2151, 2301, 2356`), so it is expected to work on `4.19.325` as well, though it has **not** yet been live-tested in recovery with `4.19.325`. *(If using a `4.19.325` kernel on `recovery` (`sda19`), ensure it includes the `sde_fence: set timestamp after signaling` fix.)*

## Repository Structure

- `AndroidProducts.mk`, `BoardConfig.mk`, `device.mk`, `twrp_dby_w09.mk`, `vendorsetup.sh` — OrangeFox `fox_16.0` (`R12.0`) device configuration
- `recovery.fstab` / `twrp.fstab` — AOSP v2 and recovery partition tables
- `ramdisk_overlay/` — init `.rc` overrides (`binderfs` ordering, `keystore2.rc`, `health-hal-2-1`), base framework VINTF `manifest.xml`, `dby_prepdecrypt.sh`, `dby_twrp_usb.sh`, `prop_additions.txt`
- `patches/` — minimal source patches for `fox_16.0` (plus legacy TWRP 11 reference patches under `bootable_recovery/0002..0005` — note `0002-gui-battery-fix-retainaspect-scaling.patch` is for `fox_16.0`)
- `scripts/` — kernel builder, header `v0` ramdisk repacker, ramdisk checker, proprietary crypto blob stager, `recovery_vbmeta` re-signer

No proprietary dumps, stock images, prebuilt binaries, or personal keys are stored in this repository.

## Safety Notes

- `patches/system_vold/0001-fscrypt-leave-rom-keys-and-storage-alone.patch` ensures recovery never destroys/renames TEE-bound CE keys, never generates replacement device/user keys, never overwrites `mode`/`ref`/`per_boot_ref` or user storage labels, and fixes an unguarded `std::optional` dereference in `KeyStorage.cpp`.
- Never flash the recovery kernel to `boot`.
- Never lock/relock the bootloader (`oem relock` / `flashing lock`).
- `recovery_vbmeta` re-signing (`scripts/make_recovery_vbmeta.py`) changes only the `recovery` mode Root-of-Trust to match Android's empty RoT; it does not affect normal Android boot, and stock `recovery_vbmeta.img` restores it.

## Credits

- [OrangeFox Recovery](https://gitlab.com/OrangeFox)
- [TeamWin Recovery Project (TWRP)](https://github.com/TeamWin)
- Base DBY-W09 TWRP 11 tree & kernel: [`Faxcon/twrp_device_huawei_dby_w09`](https://github.com/Faxcon/twrp_device_huawei_dby_w09), [`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0)

## License

Device tree configuration and scripts are intended for open-source distribution under the **GPLv3** license (required for OrangeFox Recovery official submissions). This repository is currently **private** during testing and will be made public with complete matching source before any official release or application.
