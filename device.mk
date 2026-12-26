LOCAL_PATH := device/huawei/dby_w09

PRODUCT_SOONG_NAMESPACES += $(LOCAL_PATH)

# Kernel is built and flashed separately on the `recovery` (sda19) partition.
PRODUCT_BUILD_RECOVERY_IMAGE := true
PRODUCT_OTA_ENFORCE_VINTF_KERNEL_REQUIREMENTS := false

# Shared libs needed by stock QTI qseecomd / keymaster@4.0 / libdrmfs / libspcom
PRODUCT_PACKAGES += \
    libion \
    libxml2
