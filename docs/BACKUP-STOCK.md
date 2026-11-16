# Back up your stock firmware first

**Do this before anything else. Without your own backup there is no way back to stock.**
This repo does not host Moaan's firmware: it is Moaan's copyrighted software, and part of every
backup is unique to the device it came from (see "Never share" below).

## What to back up
| Partition | Why |
|---|---|
| `super` (5 GiB) | The stock system: `system`, `system_ext`, `vendor`, `product`, `odm` for both slots. This is what a revert flashes. |
| `boot_b`, `vbmeta_b`, `dtbo_b` | Kernel and boot chain. KompaktOS doesn't change them, but keep them in case. |
| `waveform` | Your panel's own calibration. Never flash another device's. |
| the rest (`uboot`, `trust`, `misc`, `security`, `logo`, ...) | Small; take them all, it costs nothing. |
| your files | `/sdcard` (incl. `Android/data`), app exports. Flashing erases `userdata`. |

## Steps
1. **Get a root shell without touching stock.** Moaan's loader blocks reads past 32 MiB, so the
   partitions are read from a booted test GSI with `adb root`, through Android's Dynamic System
   Updates (DSU): it runs from a file in userdata and leaves stock untouched (a reboot returns to
   stock). See [REVERT.md](REVERT.md), Route 1, and [gsi-scoping.md](gsi-scoping.md).
2. **Image the partitions** (read-only, nothing on the device is written):
   ```
   tools/backup_stock_partitions.sh ~/InkPalm-Backup/partitions-full
   tools/backup_super_chunked.sh    ~/InkPalm-Backup/partitions-full
   ```
   `backup_super_chunked.sh` reads `super` in 512 MiB chunks and checks each against the device.
   Both write `SHA256SUMS.txt` next to the images.
3. **Copy your files**: `adb pull /sdcard ...`, plus `tools/mtpdump.c` for `/sdcard/Android/data`.
4. **Check the backup**:
   - `shasum -a 256` each image and compare with its line in `SHA256SUMS.txt`.
   - `tools/stock_sums.py ~/InkPalm-Backup/partitions-full/super.img` and compare the slot-B
     partitions with the reference sums below.
5. **Keep two copies** (e.g. your computer and an external drive or cloud). It is the only way back.

## Reference checksums (stock V09)
Firmware `MAS_EPD305_L81B804_T44_V09`, build `eng.wangyu.20241216.181505`
(`rockchip/Moaan/rk3566_eink:11/RQ2A.210505.003`), taken from the maintainer's device before flashing.

Slot-B logical partitions inside `super` (output of `tools/stock_sums.py`):

| Partition | Bytes | SHA-256 |
|---|---|---|
| `system_b` | 892596224 | `14d549d2d62de679dded10f15e49951228262fe27ec5957c80e0342ef16c80ed` |
| `system_ext_b` | 116256768 | `661dad5e9c984925cd4ccb6d0bb23ee5d29a090af079ca2baf845000d596cb0f` |
| `vendor_b` | 182689792 | `bce24c31a0bf90bc8a7ca99392f9171f737004f74f3d0cfe0601c5bfc6b6b049` |
| `product_b` | 150642688 | `2e65562c5e3e614ab84e5154c15577c10d782fdb628df3bd0ad67ebbdf060af3` |
| `odm_b` | 993288192 | `20798d7f240d6e2e4ad5101b60f6bc469c9c3505c9859a6c60d4f0bf7292c54c` |

Boot chain (whole partition images):

| Partition | Bytes | SHA-256 |
|---|---|---|
| `boot_b` | 100663296 | `1306f2d7de8dd2ad918bd073ae5b3a45072deb2b1341a248fcc7aa04d4a4a4e7` |
| `vbmeta_b` | 1048576 | `76ff77959f2451ee3838de5b2d90a0e21017345cac4f7ce56c9da7a630edc752` |
| `dtbo_b` | 4194304 | `59b971b4300092de56164904d6a1747276eb569acfc31c09dda6569aa5c8e57d` |
| `uboot_b` | 4194304 | `ec46e20f04dab211b848ada8ad004aebe53e9deca48b77dc63f5091615ff78f2` |
| `trust_b` | 4194304 | `bb9f8df61474d25e71fa00722318cd387396ca1736605e1248821cc0de3d3af8` |

What a mismatch means:
- **Another stock version** (check `getprop ro.build.version.incremental` on stock): expected; your
  backup is still what you restore. Only the sums above are for V09.
- **Same version, different sum:** re-take the backup; a stream may have been cut short.
- The **whole-file** hash of `super.img` (and slot A's partitions) can differ between devices with the
  same firmware: slot A may hold an older stock build, and unused space isn't zeroed. Compare slot B.

## Never share
`waveform`, `security`, `misc`, `metadata`, `baseparameter` and `backup` hold your device's
calibration, keys and identifiers. Sharing the slot-B system checksums above is fine; sharing the
images themselves is not (and for `super`, the copyright point above applies).
