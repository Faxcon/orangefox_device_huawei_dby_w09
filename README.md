# OrangeFox Recovery (`fox_16.0`) Device Tree for Huawei MatePad 11 (DBY-W09)

> **Status:** Work in progress (unofficial port — **not yet built or tested on device**).  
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

> A standard `mka recoveryimage` output exceeds the 32 MB `recovery_ramdisk` partition. Only the ramdisk is repacked as header `v0` with an empty kernel using [`scripts/repack_recovery_ramdisk.sh`](scripts/repack_recovery_ramdisk.sh).

## Target Build Environment (`fox_16.0`)

```bash
mkdir -p ~/fox_16.0 && cd ~/fox_16.0
repo init --depth=1 -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0
repo sync -c -j4 --no-clone-bundle --no-tags
```

Build variables follow OrangeFox `R12.0` rules (do **not** set the obsolete `FOX_VERSION` variable):

- `FOX_BUILD_DEVICE=dby_w09`
- `OF_MAINTAINER=<maintainer>`
- `FOX_BUILD_TYPE=Alpha` *(valid case-sensitive values: `Alpha`, `Beta`, `Stable`)*
- `FOX_MAINTAINER_PATCH_VERSION=<number>` *(optional numeric patch version)*
- Lunch target: `twrp_dby_w09-bp2a-eng` *(to be updated and verified once `fox_16.0` adaptation finishes)*
- Privacy / reproducible build env: `KBUILD_BUILD_USER=dby KBUILD_BUILD_HOST=lineage BUILD_USERNAME=dby BUILD_HOSTNAME=lineage`

## Feature Status

Items marked *Pending* have **not** yet been verified on OrangeFox `fox_16.0`; *Inherited* refers to behavior previously verified on the TWRP 11 `v39` base.

| Feature | OrangeFox `fox_16.0` | TWRP 11 (`v39` base) |
| :--- | :---: | :---: |
| Build & fit within 32 MB `recovery_ramdisk` | Pending | Working |
| Full-screen `1600×2560` GUI & backlight | Pending | Working (kernel dual-plane split) |
| Touch input (`aptouch_daemon` + watchdog) | Pending | Working |
| ADB (`recovery`) & USB watchdog | Pending | Working |
| MTP + ADB (`18d1:4ee2`) & `adb sideload` | Pending | Working |
| USB-OTG (`FAT32` / `exFAT`) & MicroSD (`/external_sd`) | Pending | Working (OTG verified; MicroSD configured) |
| Dynamic `super` partitions (`erofs` / `ext4`) & FastbootD | Pending | Working |
| `/data` decryption — LineageOS 19.1 (A12.1, no lock) | Pending | Working |
| `/data` decryption — LineageOS 22.2 (A15) | Pending | Not supported (missing `stretching` / synthetic password) |
| `/data` decryption — LineageOS 24.0 (A17) | Pending | Not tested |
| `/data` decryption — PIN / Pattern / Password (`keystore2`) | Pending | Not supported |
| Full backup / restore & ROM ZIP install | Pending | OTA verified; `/data` restore untested |

## Repository Structure

- `AndroidProducts.mk`, `BoardConfig.mk`, `device.mk`, `twrp_dby_w09.mk` — device configuration (currently TWRP 11 baseline; being adapted to `fox_16.0`)
- `recovery.fstab` / `twrp.fstab` — AOSP v2 and recovery partition tables
- `ramdisk_overlay/` — init `.rc` overrides (`binderfs` service manager ordering), `dby_prepdecrypt.sh`, `dby_twrp_usb.sh`, `prop_additions.txt`
- `patches/` — inherited TWRP 11 source patches (`bootable_recovery` key safety guards `0002`/`0003`, `pKMblob` strip `0004`, key reload `0005`, `system_core`, `system_hwservicemanager`, `kernel`) — each must be audited against `fox_16.0` before applying
- `scripts/` — kernel builder, header `v0` ramdisk repacker, ramdisk checker, proprietary crypto blob stager, `recovery_vbmeta` re-signer

No proprietary dumps, stock images, prebuilt binaries, or personal keys are stored in this repository.

## Safety Notes

- Keep `KEY_REQUIRES_UPGRADE` key-overwrite refusals and read-only ROM key handling (`patches/bootable_recovery/0002` & `0003`) intact so recovery never corrupts Android's TEE-bound FBE keys.
- Never flash the recovery kernel to `boot`.
- Never lock/relock the bootloader (`oem relock` / `flashing lock`).
- `recovery_vbmeta` re-signing (`scripts/make_recovery_vbmeta.py`) changes only the `recovery` mode Root-of-Trust to match Android's empty RoT; it does not affect normal Android boot, and stock `recovery_vbmeta.img` restores it.

## Credits

- [OrangeFox Recovery](https://gitlab.com/OrangeFox)
- [TeamWin Recovery Project (TWRP)](https://github.com/TeamWin)
- Base DBY-W09 TWRP 11 tree & kernel: [`Faxcon/twrp_device_huawei_dby_w09`](https://github.com/Faxcon/twrp_device_huawei_dby_w09), [`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0)

## License

Device tree configuration and scripts are intended for open-source distribution under the **GPLv3** license (required for OrangeFox Recovery official submissions). This repository is currently **private** during initial porting and will be made public with complete matching source before any official release or application.
