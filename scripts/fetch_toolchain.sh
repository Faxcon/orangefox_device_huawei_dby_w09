#!/usr/bin/env bash
# Download the Android toolchain of the 4.19.325 recovery kernel: AOSP clang r416183b1 (12.0.7) and the
# GCC 4.9 binutils of LineageOS 19.1. Each is pinned to a commit. A part that is already there is kept.
#
# usage: fetch_toolchain.sh <directory>     (needs curl and tar; about 2 GB of disk space)
set -euo pipefail

if [ $# -ne 1 ]; then
    sed -n '2,5s/^# \{0,1\}//p' "$0"
    exit 1
fi
DIR="$(realpath -m "$1")"
AOSP=https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86
LOS=https://github.com/LineageOS/android_prebuilts_gcc_linux-x86

# fetch <target directory> <url of a .tar.gz> <leading path components to drop>
fetch() {
    if [ -e "$1" ]; then
        echo "Kept: $1"
        return
    fi
    echo "Downloading: $1"
    rm -rf "$1.part"
    mkdir -p "$1.part"
    curl --fail --location --retry 3 "$2" | tar -xz -C "$1.part" --strip-components="$3"
    mv "$1.part" "$1"
}

fetch "$DIR/clang-r416183b1" \
    "$AOSP/+archive/2cddc8015b6a61bbcb8bb58e55d67e4e4b4db6d2/clang-r416183b1.tar.gz" 0
fetch "$DIR/gcc/aarch64/aarch64-linux-android-4.9" \
    "${LOS}_aarch64_aarch64-linux-android-4.9/archive/5e030eafe024784a73cdf47e6936ac0dbfc763dc.tar.gz" 1
fetch "$DIR/gcc/arm/arm-linux-androideabi-4.9" \
    "${LOS}_arm_arm-linux-androideabi-4.9/archive/111258a10e017f067b27e6cfcea7619d753f3309.tar.gz" 1

echo
echo "CLANG_DIR=$DIR/clang-r416183b1 GCC_DIR=$DIR/gcc"
