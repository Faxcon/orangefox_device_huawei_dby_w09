# OrangeFox Recovery (`fox_16.0`) Device Tree for Huawei MatePad 11 (DBY-W09)

> **Status:** Working unofficial Alpha port — verified on hardware with LineageOS 22.2 (Android 15), including full `/data` decryption (both unlocked and PIN/pattern locked; Android 17 `/data` decryption also verified, see below), all 5 dynamic `super` partitions, FastbootD, MTP, real `adb sideload`, backup, USB-OTG, MicroSD, and theme persistence.  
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
| **Kernel (live-tested)** | Custom Linux **`4.19.157-perf+`** (`v13`) and **`4.19.325`** builds, both with a permissive SELinux patch for recovery — [`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0) |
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
> Measured `fox_16.0` `recovery_ramdisk` size (A-only): **`gzip -9` ≈ 27.8 MB**, **`lzma -9` ≈ 16.2 MB** (DBY-W09 kernel supports `CONFIG_RD_GZIP=y` and `CONFIG_RD_LZMA=y`).

## Build Instructions

A working OrangeFox on this tablet is made of up to three images, built separately:

| Image | Partition | Built from | Section |
| :--- | :--- | :--- | :---: |
| Recovery ramdisk (OrangeFox itself) | `recovery_ramdisk` | `fox_16.0` + this tree | 1–4 |
| Recovery kernel | `recovery` | [`Faxcon/dby-w09-4.0`](https://github.com/Faxcon/dby-w09-4.0) | 5 |
| Re-signed AVB metadata | `recovery_vbmeta` | the stock `recovery_vbmeta.img` | 6 |

The kernel is **not** built by the `fox_16.0` tree.

### 0. Prerequisites

- Linux x86_64 host with the usual Android build dependencies, `repo`, `python3`, `lzma` and `openssl`.
- About 100 GB of free disk space (about 81 GB of source, 15 GB of `out/`), plus a few GB for the kernel.
- For the kernel: `flex`, `bison`, `bc`, and a toolchain. For 4.19.325 use the Android one (see step 5); for 4.19.157 the host `clang` and `aarch64-linux-gnu` binutils are enough.
- **No tablet is needed to build.** All stock files come from public repositories (step 2b); none of them are in this one.

### 1. Sync the OrangeFox `fox_16.0` source

```bash
mkdir -p ~/fox_16.0 && cd ~/fox_16.0
repo init --depth=1 -u https://gitlab.com/OrangeFox/Manifest.git -b fox_16.0
repo sync -c -j4 --no-clone-bundle --no-tags
```

All following commands run in `~/fox_16.0`.

### 2. Clone this device tree and apply the source patches

```bash
git clone -b fox_16.0 https://github.com/Faxcon/orangefox_device_huawei_dby_w09.git device/huawei/dby_w09
P="$PWD/device/huawei/dby_w09/patches"

git -C system/core             apply "$P"/system_core/*.patch
git -C system/hwservicemanager apply "$P"/system_hwservicemanager/*.patch
git -C system/vold             apply "$P"/system_vold/*.patch
git -C system/security         apply "$P"/system_security_keystore2/*.patch
git -C frameworks/native       apply "$P"/frameworks_native/*.patch
git -C bootable/recovery       apply \
    "$P"/bootable_recovery/0001-fscrypt-reload-keys-after-data-mount.patch \
    "$P"/bootable_recovery/0002-gui-battery-fix-retainaspect-scaling.patch \
    "$P"/bootable_recovery/0003-gui-slidervalue-fix-retainaspect-scaling.patch
```

Do not apply `bootable_recovery/*.patch` as a whole: the other files in that directory are TWRP 11 patches kept for reference. `patches/kernel/` is used in step 5.

### 2b. Get the stock files

Nothing has to be taken from a tablet. There are two independent sources; pick one and set `VENDOR` and `STOCK` for the following steps. All stock files are from HarmonyOS 4.2.0.208 (C00E100).

The third file, the VNDK 30 `libxml2.so`, is already in the `fox_16.0` tree (`prebuilts/vndk/v30`).

**Option A: from the vendor tree** (small and quick)

```bash
git clone --depth=1 -b lineage-24.0 https://gitlab.com/Faxcon/proprietary_vendor_huawei_dby_w09.git ~/dby-stock/vendor-tree
VENDOR=~/dby-stock/vendor-tree/proprietary/vendor
STOCK=~/dby-stock/vendor-tree/prebuilt
```

**Option B: from Huawei's full OTA package** (4.8 GB download, about 14 GB of free space)

Run this **after step 3**, which builds `lpunpack`. It also needs `fsck.erofs` of erofs-utils (tested with 1.9).

```bash
mkdir -p ~/dby-stock
curl --fail --location --continue-at - -o ~/dby-stock/update_full_base.zip \
    https://update.dbankcdn.com/download/data/pub_13/HWHOTA_hota_900_9/77/v3/v9yZI3GeRSCCVYPPG7T_5A/full/update_full_base.zip
LPUNPACK="$PWD/out/host/linux-x86/bin/lpunpack" \
    python3 device/huawei/dby_w09/scripts/extract_from_ota.py ~/dby-stock/update_full_base.zip ~/dby-stock/ota
VENDOR=~/dby-stock/ota/vendor
STOCK=~/dby-stock/ota/recovery.img
```

The script checks the SHA-256 of the package (`65c6039f24f9ba9c040e1ba9cf050e1720bf37f9ab293de7b16e7d004bc02213`), so a copy of the file from anywhere else is just as good. In step 6 use `~/dby-stock/ota/recovery_vbmeta.img`.

### 3. Build OrangeFox

OrangeFox `R12.0` no longer uses `FOX_VERSION`; do not set it.

```bash
export OUT_DIR=out
export SOONG_INCREMENTAL_ANALYSIS=false SOONG_NINJA=ninja GOGC=40
export FOX_BUILD_DEVICE=dby_w09
export OF_MAINTAINER=Faxcon
export FOX_BUILD_TYPE=Beta           # case-sensitive: Alpha, Beta, Stable
export FOX_MAINTAINER_PATCH_VERSION=1   # release number: shown as R12.0_1
# keeps your user and host name out of the images
export KBUILD_BUILD_USER=dby KBUILD_BUILD_HOST=lineage BUILD_USERNAME=dby BUILD_HOSTNAME=lineage

source build/envsetup.sh
lunch twrp_dby_w09-bp2a-eng
m recoveryimage
m lptools_static hwservicemanager servicemanager.recovery keystore2 libion
m lpunpack                           # only for option B of step 2b
```

> **An error at the end of `m recoveryimage` is expected:** `mkbootimg --header_version 2` fails on `out/target/product/dby_w09/recovery.img` because there is no DTB. That combined image is never flashed; the recovery root filesystem is already complete at this point. Any earlier error is a real one.

### 4. Pack the `recovery_ramdisk` image

```bash
bash device/huawei/dby_w09/scripts/build_ramdisk.sh \
    "$VENDOR" \
    prebuilts/vndk/v30/arm64/arch-arm64-armv8-a/shared/vndk-core/libxml2.so \
    dby_fox_ramdisk.img
```

The script adds the overlay, properties and the stock crypto files to the finished build, packs a header `v0` image with an empty kernel and checks it (size, file modes, missing programs). Prefix the command with `REPACK_OPTS=--lzma` for a smaller LZMA image (about 16 MB instead of 28 MB).

### 5. Recovery kernel (`recovery` partition)

The script clones a kernel branch into its own directory, makes SELinux permissive **in that copy only** (`patches/kernel/0001-selinux-permissive-for-recovery.patch`), builds it with `vendor/dby_w09_defconfig` and packs it with the ramdisk, `recovery_dtbo` and device tree of the stock recovery.

```bash
export PATH="$PWD/out/host/linux-x86/bin:$PATH"          # mkbootimg
bash device/huawei/dby_w09/scripts/fetch_toolchain.sh ~/dby-toolchain      # once, for 4.19.325
T=~/dby-toolchain
CLANG_DIR=$T/clang-r416183b1 GCC_DIR=$T/gcc KERNEL_BRANCH=master \
    bash device/huawei/dby_w09/scripts/build_recovery_kernel.sh "$STOCK" dby_recovery_kernel.img
```

`KERNEL_BRANCH` selects the branch, `KERNEL_DIR` the clone (default `~/dby-w09-twrp-kernel`), `KERNEL_URL` the repository, `JOBS` the parallel jobs.

`CLANG_DIR` and `GCC_DIR` select the Android toolchain: AOSP clang `r416183b1` (12.0.7) and the GCC 4.9 binutils of LineageOS 19.1 (`aarch64` and `arm`). `fetch_toolchain.sh` downloads exactly these, pinned to a commit (about 2 GB on disk); a LineageOS 19.1 source tree already has them in `prebuilts/`, then pass those paths instead. Without the two variables the script uses the host `clang` and GNU `ld`, which does not work for 4.19.325.

#### Which kernel branch?

| Branch of `Faxcon/dby-w09-4.0` | What it is | As a recovery kernel |
| :--- | :--- | :--- |
| `master` | 4.19.325, LineageOS 24.0 (Android 17) kernel | **Tested** (commit `c3f318772`, `R12.0_1`): boots, screen and touch work, Android 17 `/data` decrypts. **Use this one if unsure.** |
| `lineage-19.1-4.19.157` | LineageOS 19.1 kernel, **script default** | Tested, built with the host toolchain (commit `482dfa414`, clang 21.1.8, binutils 2.46) |

Give each branch its own directory (`KERNEL_DIR`). Kernels based on `lineage-24.0` must contain commit `737b6759f` (`sde_fence: set timestamp after signaling`), otherwise they crash at the first screen draw; `master` does.

**Never flash a permissive recovery kernel to `boot`.** Android would run without SELinux protection.

### 6. Re-sign `recovery_vbmeta`

Without this step `/data` cannot be decrypted.

```bash
python3 device/huawei/dby_w09/scripts/make_recovery_vbmeta.py ~/dby-stock/vendor-tree/prebuilt/recovery_vbmeta.img   # option A dby_recovery_vbmeta.img
```

### 7. Flash

Needs an unlocked bootloader. Keep the stock `recovery`, `recovery_ramdisk` and `recovery_vbmeta` images to go back (Huawei's full OTA package of 4.2.0.208 contains all three).

```bash
fastboot flash recovery dby_recovery_kernel.img
fastboot flash recovery_ramdisk dby_fox_ramdisk.img
fastboot flash recovery_vbmeta dby_recovery_vbmeta.img
```

After a change to OrangeFox only, flashing `recovery_ramdisk` is enough.

## If a Source Disappears

| Source | Used for | Fallback |
| :--- | :--- | :--- |
| GitLab vendor tree | stock files (option A) | option B, which only needs the OTA package |
| Huawei download server | OTA package (option B) | option A, or your own copy of the ZIP (checked by SHA-256) |
| `Faxcon/dby-w09-4.0` on GitHub | recovery kernel | your own clone, passed as `KERNEL_URL` |
| AOSP and LineageOS repositories | kernel toolchain | the downloaded `~/dby-toolchain` directory |
| OrangeFox and AOSP repositories | `fox_16.0` source | your own copy of the synced tree |

To be independent of all of them, keep these while they are online:

```bash
git clone --mirror https://github.com/Faxcon/orangefox_device_huawei_dby_w09.git
git clone --mirror https://github.com/Faxcon/dby-w09-4.0.git
git clone --mirror https://gitlab.com/Faxcon/proprietary_vendor_huawei_dby_w09.git
```

plus `update_full_base.zip`, the toolchain directory and the synced `~/fox_16.0` directory.

`fox_16.0_pinned.xml` records the exact commit of every source project of a tree that built. If a newer upstream `fox_16.0` no longer builds or the patches no longer apply, go back to it:

```bash
cp device/huawei/dby_w09/fox_16.0_pinned.xml .repo/manifests/
repo init -m fox_16.0_pinned.xml && repo sync -c -j4 --no-tags
```

## Feature Status (Hardware Verified)

| Feature | OrangeFox `fox_16.0` (R12.0) |
| :--- | :---: |
| Fits within 32 MB `recovery_ramdisk` | Working (`gzip -9`: ~27.8 MB, `lzma -9`: ~16.2 MB) |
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
| `/data` decryption — LineageOS 24.0 (Android 17) | Working (tested with a `4.19.325` recovery kernel and a locally modified ramdisk, neither built exactly as described here; the kernel must include `737b6759f`) |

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
  - **Also works with `4.19.325`.** *(For `lineage-24.0` based kernels see the `sde_fence` note in the build instructions.)*

## Repository Structure

- `AndroidProducts.mk`, `BoardConfig.mk`, `device.mk`, `twrp_dby_w09.mk`, `vendorsetup.sh` — OrangeFox `fox_16.0` (`R12.0`) device configuration
- `recovery.fstab` / `twrp.fstab` — AOSP v2 and recovery partition tables
- `ramdisk_overlay/` — init `.rc` overrides (`binderfs` ordering, `keystore2.rc`, `health-hal-2-1`), base framework VINTF `manifest.xml`, `dby_prepdecrypt.sh`, `dby_twrp_usb.sh`, `prop_additions.txt`
- `patches/` — minimal source patches for `fox_16.0` (plus legacy TWRP 11 reference patches under `bootable_recovery/0002..0005` — note `0002-gui-battery-fix-retainaspect-scaling.patch` is for `fox_16.0`)
- `scripts/` — OTA extractor, toolchain downloader, kernel builder, header `v0` ramdisk repacker, ramdisk checker, proprietary crypto blob stager, `recovery_vbmeta` re-signer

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

Device tree configuration and scripts are intended for open-source distribution under the **GPLv3** license (required for OrangeFox Recovery official submissions).
