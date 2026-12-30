#!/usr/bin/env python3
#
# Copyright (C) 2026 Faxcon
#
# SPDX-License-Identifier: Apache-2.0
#

"""Take all stock files an OrangeFox build needs out of Huawei's full OTA package, without a tablet.

Writes to <output dir>: recovery.img, recovery_vbmeta.img, recovery_dtb.img (the device trees of
recovery.img) and vendor/ (the stock vendor partition). recovery_dtb.img and recovery_vbmeta.img are
the two files that prebuilt/ of the vendor tree has for recovery builds.
The package is update_full_base.zip of HarmonyOS 4.2.0.208 (C00E100), no other version is accepted.
Needs lpunpack (LPUNPACK or PATH), fsck.erofs (erofs-utils) and about 14 GB of free space.

UPDATE.APP is a list of records: header (its length differs per record), data, padding to 4 bytes.
The size field has 32 bits, so super comes as several sparse images. Each of them describes the whole
partition and leaves the parts of the others out: write them over each other, not one after the other.
usage: extract_from_ota.py <update_full_base.zip> <output dir>
"""
import hashlib, os, shutil, struct, subprocess, sys, zipfile

OTA_SHA256 = "65c6039f24f9ba9c040e1ba9cf050e1720bf37f9ab293de7b16e7d004bc02213"
MAGIC = b"\x55\xaa\x5a\xa5"
BUF = 4 << 20
WANTED = {"RECOVERY": "recovery.img", "RECOVERY_VBMETA": "recovery_vbmeta.img"}


class Limited:
    """Forward-only view of the next `size` bytes of a stream."""
    def __init__(self, stream, size):
        self.stream, self.left = stream, size

    def read(self, size):
        if size > self.left:
            sys.exit("Error: a record of UPDATE.APP ends too early")
        data = b""
        while len(data) < size:
            part = self.stream.read(size - len(data))
            if not part:
                sys.exit("Error: UPDATE.APP ends too early")
            data += part
        self.left -= size
        return data

    def pieces(self, size):
        while size:
            data = self.read(min(size, BUF))
            size -= len(data)
            yield data


def write_sparse(src, out):
    magic, major, _, header, chunk_header, block, blocks, chunks, _ = struct.unpack("<IHHHHIIII", src.read(28))
    if magic != 0xED26FF3A or major != 1:
        sys.exit("Error: SUPER is not a sparse image")
    src.read(header - 28)
    pos = written = 0
    for _ in range(chunks):
        kind, _, count, total = struct.unpack("<HHII", src.read(12))
        src.read(chunk_header - 12)
        body, size = total - chunk_header, count * block
        out.seek(pos)
        if kind == 0xCAC1:                                     # raw
            if body != size:
                sys.exit("Error: bad raw chunk")
            for data in src.pieces(body):
                out.write(data)
            written += size
        elif kind == 0xCAC2:                                   # fill
            data = src.read(body) * (block // 4)
            for _ in range(count):
                out.write(data)
            written += size
        else:                                                  # don't care, CRC
            src.read(body)
        pos += size
    if pos != blocks * block:
        sys.exit("Error: chunks do not add up to the image size")
    return pos, written


def unpack(ota, target, super_image):
    supers, found = set(), set()
    with zipfile.ZipFile(ota) as z, z.open("UPDATE.APP") as app, open(super_image, "wb") as out:
        rest = Limited(app, z.getinfo("UPDATE.APP").file_size)
        rest.read(92)
        while rest.left >= 98:
            head = rest.read(98)
            if head[:4] != MAGIC:
                sys.exit("Error: no record header where one was expected")
            length, = struct.unpack_from("<I", head, 4)
            size, = struct.unpack_from("<I", head, 24)
            name = head[60:76].split(b"\0")[0].decode()
            rest.read(length - 98)
            if name == "SUPER":
                body = Limited(rest, size)
                supers.add(write_sparse(body, out)[0])
                for _ in body.pieces(body.left):
                    pass
            elif name in WANTED:
                with open(os.path.join(target, WANTED[name]), "wb") as image:
                    for data in rest.pieces(size):
                        image.write(data)
                found.add(name)
            else:
                for _ in rest.pieces(size):
                    pass
            rest.read(min(-(length + size) % 4, rest.left))
        if len(supers) != 1 or found != set(WANTED):
            sys.exit("Error: a partition is missing in UPDATE.APP")
        out.truncate(supers.pop())


def write_dtb(target):
    """The dtb part of the stock recovery image (header version 2)."""
    with open(os.path.join(target, "recovery.img"), "rb") as f:
        data = f.read()
    kernel, _, ramdisk, _, second, _, _, page = struct.unpack_from("<8I", data, 8)
    dtbo, = struct.unpack_from("<I", data, 1632)
    dtb, = struct.unpack_from("<I", data, 1648)
    pos = page
    for size in (kernel, ramdisk, second, dtbo):
        pos += (size + page - 1) // page * page
    with open(os.path.join(target, "recovery_dtb.img"), "wb") as f:
        f.write(data[pos:pos + dtb])


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__.strip())
    ota, target = sys.argv[1:]
    lpunpack = os.environ.get("LPUNPACK") or shutil.which("lpunpack")
    if not lpunpack or not shutil.which("fsck.erofs"):
        sys.exit("Error: lpunpack (set LPUNPACK) and fsck.erofs (erofs-utils) are needed")
    vendor = os.path.join(target, "vendor")
    if os.path.exists(vendor):
        sys.exit(f"Error: {vendor} exists, choose another output directory")

    print("[1/3] Checking the package", flush=True)
    digest = hashlib.sha256()
    with open(ota, "rb") as f:
        for block in iter(lambda: f.read(BUF), b""):
            digest.update(block)
    if digest.hexdigest() != OTA_SHA256:
        sys.exit("Error: this is not the full OTA of HarmonyOS 4.2.0.208 (C00E100) for DBY-W09")

    os.makedirs(target, exist_ok=True)
    super_image = os.path.join(target, "super.img")
    vendor_image = os.path.join(target, "vendor.img")
    try:
        print("[2/3] Unpacking the recovery images and super", flush=True)
        unpack(ota, target, super_image)
        write_dtb(target)
        print("[3/3] Unpacking vendor", flush=True)
        subprocess.run([lpunpack, "-p", "vendor", super_image, target], check=True)
        subprocess.run(["fsck.erofs", f"--extract={vendor}", vendor_image], check=True, stdout=subprocess.DEVNULL)
    finally:
        for path in (super_image, vendor_image):
            if os.path.exists(path):
                os.remove(path)
    print(f"Done: {target}")


main()
