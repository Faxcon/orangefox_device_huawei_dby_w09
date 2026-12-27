#!/usr/bin/env bash
# Assemble the recovery_ramdisk image from a finished OrangeFox fox_16.0 build, the overlay and the
# closed files of your own tablet. Run it in the top directory of the fox_16.0 tree.
#
# usage: build_ramdisk.sh <extracted stock vendor dir> <libxml2.so of the VNDK 30> <output image>
set -euo pipefail

if [ $# -ne 3 ]; then
    sed -n '2,5s/^# \{0,1\}//p' "$0"
    exit 1
fi
VENDOR="$1"; LIBXML2="$2"; OUTPUT="$3"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
PRODUCT="${OUT:-$PWD/out/target/product/dby_w09}"
[ -d "$PRODUCT/recovery/root" ] || { echo "ERROR: no recovery build in $PRODUCT"; exit 1; }
# The stock QTI libdrmfs/keymaster stack expects VNDK 30 libxml2 without the 30 MB ICU dependency.
if grep -q libandroidicu "$LIBXML2"; then
    echo "ERROR: $LIBXML2 needs libandroidicu.so, take the one of the VNDK 30"
    exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
STAGE="$WORK/root"
cp -a "$PRODUCT/recovery/root" "$STAGE"
rm -f "$STAGE/Image.gz" "$STAGE/adb_keys"   # unused kernel copy, personal adb key

# Copy standalone/system outputs that are not always copied into recovery/root automatically.
for f in lib64/libion.so lib64/libsysutils.so bin/lptools_static bin/keystore2; do
    if [ -f "$PRODUCT/system/$f" ]; then
        cp "$PRODUCT/system/$f" "$STAGE/system/$f"
    fi
done
if [ -f "$PRODUCT/system/system_ext/bin/hwservicemanager" ] && [ ! -f "$STAGE/system/bin/hwservicemanager" ]; then
    cp "$PRODUCT/system/system_ext/bin/hwservicemanager" "$STAGE/system/bin/hwservicemanager"
fi
# Always use the recovery-built servicemanager.recovery (bypass SELinux in recovery);
# `m recovery` can overwrite recovery/root/system/bin/servicemanager with the non-recovery build.
if [ -f "$PRODUCT/obj/EXECUTABLES/servicemanager.recovery_intermediates/servicemanager" ]; then
    cp -f "$PRODUCT/obj/EXECUTABLES/servicemanager.recovery_intermediates/servicemanager" "$STAGE/system/bin/servicemanager"
fi
# Legacy TWRP 11 targets (not present separately in fox_16.0, kept optional for reference)
for f in lib64/libminuitwrp.so lib64/libtwrpfscrypt.so; do
    if [ -f "$PRODUCT/system/$f" ]; then
        cp "$PRODUCT/system/$f" "$STAGE/system/$f"
    fi
done
cp "$LIBXML2" "$STAGE/system/lib64/libxml2.so"

# Overlay DBY-W09 files WITHOUT replacing Android 16's system/etc/init/hw/init.rc
cp -a "$HERE/ramdisk_overlay/." "$STAGE/"
rm -f "$STAGE/prop_additions.txt"
mkdir -p "$STAGE/external_sd"

# Patch fox_16.0's own init.rc minimally so dby_twrp_usb.sh controls recovery launch
# (avoiding a double launch and waiting for keymaster@4.0/gatekeeper@1.0/keystore2 registration),
# and carry over the verified DBY-W09 USB/MTP/FastbootD/sideload configfs triggers from TWRP v39.
python3 - "$STAGE/system/etc/init/hw/init.rc" <<'PY'
import sys, re
p = sys.argv[1]
with open(p, "r") as f:
    s = f.read()

# 1. Disable auto-start of `service recovery` (dby_twrp_usb.sh starts /system/bin/recovery)
def add_disabled(m):
    block = m.group(0)
    if re.search(r"^\s+disabled\b", block, re.M):
        return block
    return block.rstrip("\n") + "\n    disabled\n"
s, n = re.subn(r"^service recovery /system/bin/recovery(?:\n[ \t]+[^\n]*)*", add_disabled, s, count=1, flags=re.M)
assert n == 1, "service recovery block not found in init.rc"

# 2. Replace incomplete AOSP configfs/fastboot triggers with verified DBY-W09 v39 triggers
#    (adds mtp/mtp,adb, clears UDC/f1/f2 on mode switches, stops adbd on fastboot).
idx = s.find("on property:sys.usb.config=adb\n")
assert idx >= 0, "USB trigger section not found in init.rc"
s = s[:idx] + """on property:sys.usb.config=adb
    start adbd

on property:sys.usb.config=mtp,adb
    start adbd

on property:sys.usb.config=fastboot
    stop adbd
    setprop sys.usb.ffs.ready 0
    write /config/usb_gadget/g1/UDC "none"
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    start fastbootd

on property:sys.usb.config=none && property:sys.usb.configfs=0
    stop fastbootd
    write /sys/class/android_usb/android0/enable 0
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=adb && property:sys.usb.configfs=0
    write /sys/class/android_usb/android0/idProduct ${ro.recovery.usb.adb.pid}
    write /sys/class/android_usb/android0/functions adb
    write /sys/class/android_usb/android0/enable 1
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=sideload && property:sys.usb.configfs=0
    write /sys/class/android_usb/android0/idProduct ${ro.recovery.usb.adb.pid}
    write /sys/class/android_usb/android0/functions adb
    write /sys/class/android_usb/android0/enable 1
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=fastboot && property:sys.usb.configfs=0
    write /sys/class/android_usb/android0/idProduct ${ro.recovery.usb.fastboot.pid}
    write /sys/class/android_usb/android0/functions fastboot
    write /sys/class/android_usb/android0/enable 1
    setprop sys.usb.state ${sys.usb.config}

# Configfs triggers (DBY-W09 v39 verified)
on property:sys.usb.config=none && property:sys.usb.configfs=1
    write /config/usb_gadget/g1/UDC "none"
    stop adbd
    stop fastbootd
    setprop sys.usb.ffs.ready 0
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=sideload && property:sys.usb.ffs.ready=1 && property:sys.usb.configfs=1
    write /config/usb_gadget/g1/UDC "none"
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    write /config/usb_gadget/g1/idVendor 0x18D1
    write /config/usb_gadget/g1/idProduct 0xD001
    write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "adb"
    symlink /config/usb_gadget/g1/functions/ffs.adb /config/usb_gadget/g1/configs/b.1/f1
    write /config/usb_gadget/g1/UDC ${sys.usb.controller}
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=adb && property:sys.usb.ffs.ready=1 && property:sys.usb.configfs=1
    write /config/usb_gadget/g1/UDC "none"
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    write /config/usb_gadget/g1/idVendor 0x18D1
    write /config/usb_gadget/g1/idProduct 0xD001
    write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "adb"
    symlink /config/usb_gadget/g1/functions/ffs.adb /config/usb_gadget/g1/configs/b.1/f1
    write /config/usb_gadget/g1/UDC ${sys.usb.controller}
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=mtp,adb && property:sys.usb.ffs.ready=1 && property:sys.usb.ffs.mtp.ready=1 && property:sys.usb.configfs=1
    write /config/usb_gadget/g1/UDC "none"
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    write /config/usb_gadget/g1/idVendor 0x18D1
    write /config/usb_gadget/g1/idProduct 0x4EE2
    write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "mtp_adb"
    symlink /config/usb_gadget/g1/functions/ffs.mtp /config/usb_gadget/g1/configs/b.1/f1
    symlink /config/usb_gadget/g1/functions/ffs.adb /config/usb_gadget/g1/configs/b.1/f2
    write /config/usb_gadget/g1/UDC ${sys.usb.controller}
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=mtp && property:sys.usb.ffs.mtp.ready=1 && property:sys.usb.configfs=1
    write /config/usb_gadget/g1/UDC "none"
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    write /config/usb_gadget/g1/idVendor 0x18D1
    write /config/usb_gadget/g1/idProduct 0x4EE1
    write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "mtp"
    symlink /config/usb_gadget/g1/functions/ffs.mtp /config/usb_gadget/g1/configs/b.1/f1
    write /config/usb_gadget/g1/UDC ${sys.usb.controller}
    setprop sys.usb.state ${sys.usb.config}

on property:sys.usb.config=fastboot && property:sys.usb.ffs.ready=1 && property:sys.usb.configfs=1
    write /config/usb_gadget/g1/UDC "none"
    rm /config/usb_gadget/g1/configs/b.1/f1
    rm /config/usb_gadget/g1/configs/b.1/f2
    write /config/usb_gadget/g1/idVendor 0x18D1
    write /config/usb_gadget/g1/idProduct 0x4EE0
    write /config/usb_gadget/g1/configs/b.1/strings/0x409/configuration "fastboot"
    symlink /config/usb_gadget/g1/functions/ffs.fastboot /config/usb_gadget/g1/configs/b.1/f1
    write /config/usb_gadget/g1/UDC ${sys.usb.controller}
    setprop sys.usb.state ${sys.usb.config}
"""

# 3. Ensure pstore mount and MTP functionfs exist in `on fs`
add_fs = []
if "mount pstore pstore /sys/fs/pstore" not in s:
    add_fs.append("    mount pstore pstore /sys/fs/pstore")
if "mkdir /config/usb_gadget/g1/functions/ffs.mtp" not in s:
    add_fs.append("    mkdir /config/usb_gadget/g1/functions/ffs.mtp")
if "mkdir /dev/usb-ffs/mtp" not in s:
    add_fs.append("    mkdir /dev/usb-ffs/mtp 0770 mtp mtp")
    add_fs.append("    mount functionfs mtp /dev/usb-ffs/mtp rmode=0770,fmode=0660,uid=1024,gid=1024,no_disconnect=1")
if add_fs:
    s += "\n# DBY-W09 additions\non fs\n" + "\n".join(add_fs) + "\n"
with open(p, "w") as f:
    f.write(s)
print("Patched init.rc cleanly (disabled auto-recovery, ported v39 USB/MTP/FastbootD triggers)")
PY

# Keep default.prop and prop.default synchronized (tested Huawei init layout)
rm -f "$STAGE/default.prop"
cp "$STAGE/prop.default" "$STAGE/default.prop"
for props in "$STAGE/prop.default" "$STAGE/default.prop"; do
    while IFS= read -r line; do
        case "$line" in ''|'#'*) continue ;; esac
        if grep -q "^${line%%=*}=" "$props"; then
            sed -i "s|^${line%%=*}=.*|$line|" "$props"
        else
            echo "$line" >> "$props"
        fi
    done < "$HERE/ramdisk_overlay/prop_additions.txt"
done

bash "$HERE/scripts/stage_crypto_blobs.sh" "$VENDOR" "$STAGE"
PATH="$PWD/out/host/linux-x86/bin:$PATH" bash "$HERE/scripts/repack_recovery_ramdisk.sh" ${REPACK_OPTS:-} "$STAGE" "$OUTPUT"
python3 "$HERE/scripts/check_ramdisk.py" "$OUTPUT"