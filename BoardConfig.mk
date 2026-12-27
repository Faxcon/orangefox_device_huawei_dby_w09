DEVICE_PATH := device/huawei/dby_w09

# Architecture
TARGET_ARCH := arm64
TARGET_ARCH_VARIANT := armv8-a
TARGET_CPU_ABI := arm64-v8a
TARGET_CPU_ABI2 :=
TARGET_CPU_VARIANT := generic
TARGET_CPU_VARIANT_RUNTIME := kryo300

TARGET_2ND_ARCH := arm
TARGET_2ND_ARCH_VARIANT := armv7-a-neon
TARGET_2ND_CPU_ABI := armeabi-v7a
TARGET_2ND_CPU_ABI2 := armeabi
TARGET_2ND_CPU_VARIANT := generic
TARGET_2ND_CPU_VARIANT_RUNTIME := kryo300

TARGET_BOARD_PLATFORM := kona
TARGET_BOARD_SUFFIX := _64

# Recovery-only split layout (DBY-W09):
#   recovery (sda19, 96 MB, header v2)         -> built separately via scripts/build_recovery_kernel.sh
#   recovery_ramdisk (sda20, 32 MB, header v0) -> repacked with empty kernel via scripts/repack_recovery_ramdisk.sh
#   recovery_vendor (sda21, 24 MB)             -> stock
#   recovery_vbmeta (sda24, 1 MB)              -> re-signed empty-RoT via scripts/make_recovery_vbmeta.py
TARGET_NO_BOOTLOADER := true
AB_OTA_UPDATER := false
TARGET_NO_KERNEL_OVERRIDE := true
BOARD_KERNEL_IMAGE_NAME := Image.gz
BOARD_EXCLUDE_KERNEL_FROM_RECOVERY_IMAGE := true
BOARD_BOOT_HEADER_VERSION := 2
BOARD_BOOTIMG_HEADER_VERSION := 2
BOARD_KERNEL_BASE := 0x00000000
BOARD_KERNEL_OFFSET := 0x00008000
BOARD_RAMDISK_OFFSET := 0x02000000
BOARD_KERNEL_TAGS_OFFSET := 0x00000100
BOARD_DTB_OFFSET := 0x01f00000
BOARD_KERNEL_PAGESIZE := 4096

BOARD_KERNEL_CMDLINE := earlycon=msm_geni_serial,0xa90000 androidboot.hardware=qcom androidboot.console=ttyMSM0 androidboot.memcg=1 lpm_levels.sleep_disabled=1 video=vfb:640x400,bpp=32,memsize=3072000 msm_rtb.filter=0x237 service_locator.enable=1 androidboot.usbcontroller=a600000.dwc3 swiotlb=2048 loop.max_part=7 cgroup.memory=nokmem,nosocket reboot=panic_warm unmovable_isolate1=2:256M,3:312M,4:348M buildvariant=user

BOARD_MKBOOTIMG_ARGS += --header_version $(BOARD_BOOTIMG_HEADER_VERSION)
BOARD_MKBOOTIMG_ARGS += --dtb_offset $(BOARD_DTB_OFFSET)

# Partitions
BOARD_FLASH_BLOCK_SIZE := 262144
BOARD_BOOTIMAGE_PARTITION_SIZE := 100663296
BOARD_RECOVERYIMAGE_PARTITION_SIZE := 100663296
BOARD_VENDORIMAGE_FILE_SYSTEM_TYPE := ext4
TARGET_COPY_OUT_VENDOR := vendor
BOARD_HAS_LARGE_FILESYSTEM := true
TARGET_USERIMAGES_USE_EXT4 := true
TARGET_USERIMAGES_USE_F2FS := true

# Dynamic partitions
BOARD_SUPER_PARTITION_GROUPS := qti_dynamic_partitions
BOARD_QTI_DYNAMIC_PARTITIONS_PARTITION_LIST := system vendor hw_product version odm cust

# Recovery / OrangeFox
TARGET_OTA_ASSERT_DEVICE := dby_w09
TARGET_RECOVERY_PIXEL_FORMAT := RGBX_8888
TARGET_RECOVERY_FSTAB := $(DEVICE_PATH)/recovery.fstab
TW_THEME := portrait_hdpi
TW_FRAMERATE := 60
TW_BRIGHTNESS_PATH := "/sys/class/backlight/panel0-backlight/brightness"
TW_MAX_BRIGHTNESS := 4095
TW_DEFAULT_BRIGHTNESS := 2000
TW_INPUT_BLACKLIST := "hbtp_vm"
TW_INCLUDE_FASTBOOTD := true
TW_INCLUDE_RESETPROP := true
TW_INCLUDE_LIBRESETPROP := true
TW_EXTRA_LANGUAGES := false
TW_NO_SCREEN_BLANK := true
ALLOW_MISSING_DEPENDENCIES := true

# OrangeFox Recovery (R12.0 / fox_16.0)
OF_SCREEN_H := 2560
OF_STATUS_H := 64
OF_STATUS_INDENT_LEFT := 32
OF_STATUS_INDENT_RIGHT := 32
OF_CLOCK_POS := 1
OF_HIDE_NOTCH := 1
OF_USE_DMCTL := 1
OF_USE_LEGACY_BATTERY_SERVICES := 1
OF_NO_TREBLE_COMPATIBILITY_CHECK := 1
OF_QUICK_BACKUP_LIST := /boot;/dtbo;/recovery;/recovery_ramdisk;

# FBE + hardware wrappedkey decryption (SM8250 kona, first_api_level=29 -> fscrypt v1)
TW_INCLUDE_CRYPTO := true
TW_INCLUDE_CRYPTO_FBE := true
TW_INCLUDE_FBE_METADATA_DECRYPT := true
TW_USE_FSCRYPT_POLICY := 1
