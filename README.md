# OrangeFox Recovery (`fox_16.0`) Device Tree for Huawei MatePad 11 (DBY-W09)

> **Status:** Work in progress (unofficial port — **binaries compiled cleanly; final `Fox_Before_Recovery_Image` packaging and device boot test pending**).  
> **Default Branch:** `fox_16.0` (targets the official [`OrangeFox/Manifest`](https://gitlab.com/OrangeFox/Manifest) `fox_16.0` / Android 16 / `R12.0` manifest).  
> **Origin:** Forked from the decryption-capable TWRP 11 tree [`Faxcon/twrp_device_huawei_dby_w09`](https://github.com/Faxcon/twrp_device_huawei_dby_w09) (`twrp-11` @ `e0245da`).

## Device Specifications

| Component | Details |
| :--- | :--- |
| **Device** | Huawei MatePad 11 (2021) |
| **Model / Codename** | `DBY-W09` (`dby_w09`) |
| **SoC** | Qualcomm Snapdragon 865 (`SM8250` / `kona`) |
| **Architecture** | `arm64-v8a` / `armeabi-v7a` |
| **Display** | `1600×2560` 120 Hz Video Mode panel (dual-plane SDE split in kernel) |
| **Backlight** | `/sys/class/backlight/panel0-backlight/brightness` (hardware max `3932`) |
| **Kernel** | Custom Linux `4.19.x` ([`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0)) |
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

> A standard `mka recoveryimage` output cannot be flashed directly to `recovery_ramdisk` (`sda20`). Repack the ramdisk as header `v0` with an empty kernel using [`scripts/repack_recovery_ramdisk.sh`](scripts/repack_recovery_ramdisk.sh).  
> Measured `fox_16.0` `recovery/root` size (89 MB uncompressed): **`gzip -9` ≈ 27.8 MB**, **`lzma -9` ≈ 15.6 MB** (DBY-W09 kernel has `CONFIG_RD_GZIP=y` and `CONFIG_RD_LZMA=y`).

## Target Build Environment (`fox_16.0`)

```bash
mkdir -p ~/fox_16.0 && cd ~/fox_16.0
repo init --depth=1 -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0
repo sync -c -j4 --no-clone-bundle --no-tags
```

Apply the required source patches before building:

- `system/core`: `patches/system_core/0001-init-checkmacperms-bypass.patch`, `0002-init-reboot-normalize-shell.patch`
- `system/hwservicemanager`: `patches/system_hwservicemanager/0001-allow-all-in-recovery.patch`
- `system/vold`: `patches/system_vold/0001-fscrypt-leave-rom-keys-and-storage-alone.patch`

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
m -j8 recoveryimage lptools_static hwservicemanager
```

## Feature Status

Items marked *Pending* have **not** yet been verified on device with OrangeFox `fox_16.0`; *Inherited* refers to behavior previously verified on the TWRP 11 `v39` base.

| Feature | OrangeFox `fox_16.0` | TWRP 11 (`v39` base) |
| :--- | :---: | :---: |
| Source compile (`recovery`, `init`, `keystore2`, `libvold`, `lptools_static`, `hwservicemanager`, `sepolicy.recovery`) | Built (step `14802/14807` hit `root/vendor` symlink, fixed in `BoardConfig.mk`) | Working |
| Fit within 32 MB `recovery_ramdisk` | Measured (`gzip -9`: 27.8 MB, `lzma -9`: 15.6 MB, pre-overlay) | Working |
| Full-screen `1600×2560` GUI & backlight | Pending | Working (kernel dual-plane split) |
| Touch input (`aptouch_daemon` + watchdog) | Pending | Working |
| ADB (`recovery`) & USB watchdog | Pending | Working |
| MTP + ADB (`18d1:4ee2`) & `adb sideload` | Pending | Working |
| USB-OTG (`FAT32` / `exFAT`) & MicroSD (`/external_sd`) | Pending | Working (OTG verified; MicroSD configured) |
| Dynamic `super` partitions (`erofs` / `ext4`) & FastbootD | Pending | Working |
| `/data` decryption — LineageOS 19.1 (A12.1, no lock) | Pending | Working |
| `/data` decryption — LineageOS 22.2 (A15) | Pending (`system/vold` natively supports missing `stretching`) | Not supported |
| `/data` decryption — LineageOS 24.0 (A17) | Pending | Not tested |
| `/data` decryption — PIN / Pattern / Password (`keystore2`) | Pending (`keystore2` + `km_compat` built in) | Not supported |
| Full backup / restore & ROM ZIP install | Pending | OTA verified; `/data` restore untested |

## Repository Structure

- `AndroidProducts.mk`, `BoardConfig.mk`, `device.mk`, `twrp_dby_w09.mk`, `vendorsetup.sh` — OrangeFox `fox_16.0` (`R12.0`) device configuration
- `recovery.fstab` / `twrp.fstab` — AOSP v2 and recovery partition tables
- `ramdisk_overlay/` — init `.rc` overrides (`binderfs` service manager ordering), `dby_prepdecrypt.sh`, `dby_twrp_usb.sh`, `prop_additions.txt`
- `patches/`
  - `system_core/` — `CheckMacPerms` bypass & `reboot` (`shell`/`system`) normalization (updated for `fox_16.0`)
  - `system_hwservicemanager/` — allow keymaster registration in recovery (`fox_16.0`)
  - `system_vold/` — read-only ROM key / storage safety guards + `getUpgradedBlob()` null-optional guard (`fox_16.0`)
  - `kernel/` — permissive SELinux patch for recovery kernel
  - `bootable_recovery/` — legacy TWRP 11 reference patches (`0002`–`0005`; not applied on `fox_16.0`)
- `scripts/` — kernel builder, header `v0` ramdisk repacker, ramdisk checker, proprietary crypto blob stager, `recovery_vbmeta` re-signer

No proprietary dumps, stock images, prebuilt binaries, or personal keys are stored in this repository.

## Safety Notes

- `patches/system_vold/0001-fscrypt-leave-rom-keys-and-storage-alone.patch` ensures recovery never destroys/renames TEE-bound CE keys, never generates replacement device/user keys, never overwrites `mode`/`ref`/`per_boot_ref` or user storage labels, and fixes an unguarded `std::optional` dereference in `KeyStorage.cpp`.
- `fox_16.0`'s `system/security/keystore2/src/km_compat/km_compat.cpp` already strips the 8-byte `pKMblob` prefix and calls keymaster `exportKey`.
- Never flash the recovery kernel to `boot`.
- Never lock/relock the bootloader (`oem relock` / `flashing lock`).
- `recovery_vbmeta` re-signing (`scripts/make_recovery_vbmeta.py`) changes only the `recovery` mode Root-of-Trust to match Android's empty RoT; it does not affect normal Android boot, and stock `recovery_vbmeta.img` restores it.

## Credits

- [OrangeFox Recovery](https://gitlab.com/OrangeFox)
- [TeamWin Recovery Project (TWRP)](https://github.com/TeamWin)
- Base DBY-W09 TWRP 11 tree & kernel: [`Faxcon/twrp_device_huawei_dby_w09`](https://github.com/Faxcon/twrp_device_huawei_dby_w09), [`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0)

## License

Device tree configuration and scripts are intended for open-source distribution under the **GPLv3** license (required for OrangeFox Recovery official submissions). This repository is currently **private** during initial porting and will be made public with complete matching source before any official release or application.
