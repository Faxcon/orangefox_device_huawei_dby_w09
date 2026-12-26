#
#	This file is part of the OrangeFox Recovery Project
# 	Copyright (C) 2020-2026 The OrangeFox Recovery Project
#
#	OrangeFox is free software: you can redistribute it and/or modify
#	it under the terms of the GNU General Public License as published by
#	the Free Software Foundation, either version 3 of the License, or
#	any later version.
#
#	OrangeFox is distributed in the hope that it will be useful,
#	but WITHOUT ANY WARRANTY; without even the implied warranty of
#	MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
#	GNU General Public License for more details.
#
# 	This software is released under GPL version 3 or any later version.
#	See <http://www.gnu.org/licenses/>.
#
# 	Please maintain this if you use this script or any part of it
#
FDEVICE="dby_w09"

fox_get_target_device() {
    local chkdev
    chkdev=$(echo "$BASH_SOURCE" | grep -w "$FDEVICE")
    if [ -n "$chkdev" ]; then
        FOX_BUILD_DEVICE="$FDEVICE"
    else
        chkdev=$(set | grep BASH_ARGV | grep -w "$FDEVICE")
        [ -n "$chkdev" ] && FOX_BUILD_DEVICE="$FDEVICE"
    fi
}

if [ -z "${1:-}" ] && [ -z "${FOX_BUILD_DEVICE:-}" ]; then
    fox_get_target_device
fi

if [ "${1:-}" = "$FDEVICE" ] || [ "${FOX_BUILD_DEVICE:-}" = "$FDEVICE" ]; then
    export OF_MAINTAINER="${OF_MAINTAINER:-Faxcon}"
    export FOX_BUILD_TYPE="${FOX_BUILD_TYPE:-Alpha}"

    # Non-A/B split recovery layout (recovery_ramdisk sda20 has a strict 32 MB cap)
    export FOX_AB_DEVICE=0
    export FOX_VIRTUAL_AB_DEVICE=0

    # Keep the ramdisk lean to fit inside Huawei's 32 MB recovery_ramdisk partition
    export FOX_DELETE_AROMAFM=1
    export FOX_DELETE_INITD_ADDON=1
    export FOX_DELETE_MAGISK_ADDON=1
    export FOX_REMOVE_BASH=1
    export FOX_REMOVE_AAPT=1
    export FOX_REMOVE_ZIP_BINARY=1
    export FOX_REMOVE_BUSYBOX_BINARY=0
else
    if [ -z "${FOX_BUILD_DEVICE:-}" ] && [ -z "${BASH_SOURCE:-}" ]; then
        echo "I: This script requires bash. Not processing the $FDEVICE $(basename "$0")"
    fi
fi
