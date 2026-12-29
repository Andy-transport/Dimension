#!/usr/bin/env python3
"""Retag arm64 objects inside libidevice_ffi.a as arm64e (cpusubtype 0 -> 2).

Facet 0.4.x Terminus kernel read/write requires an arm64e process, but the
idevice FFI static library only ships arm64 objects, which ld refuses to
link into an arm64e binary. The code itself is plain arm64 and runs in an
arm64e process; only the Mach-O subtype tag blocks the link.
"""
import struct
import sys

path = sys.argv[1]
data = bytearray(open(path, "rb").read())
assert data[:8] == b"!<arch>\n", "not an ar archive"
off = 8
patched = 0
while off + 60 <= len(data):
    header = data[off:off + 60]
    name = header[:16].decode(errors="replace").strip()
    try:
        size = int(header[48:58].decode().strip() or 0)
    except ValueError:
        break
    body = off + 60
    # BSD-style long names: "#1/<len>" prefix inside the member body.
    name_len = 0
    if name.startswith("#1/"):
        name_len = int(name[3:])
    obj = body + name_len
    if data[obj:obj + 4] == b"\xcf\xfa\xed\xfe":  # MH_MAGIC_64 little-endian
        cputype, cpusubtype = struct.unpack_from("<II", data, obj + 4)
        if cputype == 0x0100000C and cpusubtype == 0:  # arm64, subtype ALL
            struct.pack_into("<I", data, obj + 8, 0x80000002)  # arm64e (ptrauth ABI)
            patched += 1
    off = body + size + (size % 2)
open(path, "wb").write(data)
print(f"patched {patched} objects to arm64e in {path}")
