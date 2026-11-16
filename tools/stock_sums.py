#!/usr/bin/env python3
"""SHA-256 of each logical partition inside a stock `super` backup, to compare with the
reference sums in docs/BACKUP-STOCK.md.

usage: tools/stock_sums.py <super.img>

The whole-file hash of super.img differs between devices (slot A may hold another stock build,
and free space isn't zeroed), so compare the slot-B partitions instead.
"""
import hashlib
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build_super import GEOM_OFF, SECTOR, read_meta  # noqa: E402

f = open(sys.argv[1], "rb")
f.seek(GEOM_OFF)
geom = f.read(4096)
assert struct.unpack("<I", geom[:4])[0] == 0x616C4467, "not a super image (no LP geometry)"
max_size, = struct.unpack("<I", geom[40:44])
seen = set()
for slot in (0, 1):  # metadata slot 0 = slot a's view, 1 = slot b's
    for name, _, _, ex in read_meta(f, slot, max_size)[1]:
        size = sum(e[0] for e in ex) * SECTOR
        if not size or name in seen:
            continue
        seen.add(name)
        h = hashlib.sha256()
        for nsec, _, start, _ in ex:
            f.seek(start * SECTOR)
            left = nsec * SECTOR
            while left:
                b = f.read(min(left, 1 << 24))
                h.update(b)
                left -= len(b)
        print(f"{name:14s} {size:12d}  {h.hexdigest()}")
