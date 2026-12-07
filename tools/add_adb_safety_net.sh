#!/usr/bin/env bash
# Add an adb "safety net" to a baked KompaktOS system image (raw ext4), in place:
#   - /adb_keys: your computer's adb public key (adbd trusts it with no prompt, even after -w)
#   - persist.sys.usb.config=adb in /system/build.prop: adbd starts at `on boot`, before the
#     framework, so adb works with a blank/dead display or a bootlooping framework.
# ro.adb.secure is untouched: only the key you add is trusted. See docs/ADB-SAFETY-NET.md.
#   usage: tools/add_adb_safety_net.sh <baked.img> [adbkey.pub]   (default ~/.android/adbkey.pub)
set -euo pipefail
[ $# -ge 1 ] || { echo "usage: $0 <baked.img> [adbkey.pub]" >&2; exit 1; }
IMG=$1; KEY=${2:-$HOME/.android/adbkey.pub}
LABEL=u:object_r:system_file:s0          # plat_file_contexts: /adb_keys -> system_file
if [ -z "${E2:-}" ]; then
  for d in /opt/homebrew/opt/e2fsprogs/sbin /usr/local/opt/e2fsprogs/sbin \
           "$(dirname "$(command -v debugfs 2>/dev/null || echo /x/x)")" /usr/sbin /sbin; do
    [ -x "$d/debugfs" ] && { E2=$d; break; }
  done
fi
[ -n "${E2:-}" ] || { echo "debugfs not found; set E2=<e2fsprogs sbin dir>"; exit 1; }
die() { echo "add_adb_safety_net: $*" >&2; exit 1; }
[ -f "$IMG" ] || die "no image: $IMG"
grep -q '^QAAAA' "$KEY" 2>/dev/null || die "not an adb public key: $KEY (run adb once to create it)"
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
Q() { "$E2/debugfs" -R "$1" "$IMG" 2>/dev/null; }

Q "dump /system/build.prop $W/build.prop"
[ -s "$W/build.prop" ] || die "no /system/build.prop in image"
grep -q '^persist\.sys\.usb\.config=' "$W/build.prop" && die "image already sets persist.sys.usb.config"
[ -z "$(tail -c1 "$W/build.prop")" ] || echo >> "$W/build.prop"
echo 'persist.sys.usb.config=adb' >> "$W/build.prop"
bmode=$(Q "stat /system/build.prop" | sed -n 's/.*Mode: *\(0[0-7]*\).*/\1/p')
[ -n "$bmode" ] || die "could not read the mode of /system/build.prop"
cp "$KEY" "$W/adb_keys"
printf '%s\0' "$LABEL" > "$W/label"      # NUL-terminated, like Android's build tools

"$E2/debugfs" -w -f - "$IMG" > "$W/log" 2>&1 <<CMDS
rm /adb_keys
write $W/adb_keys /adb_keys
set_inode_field /adb_keys mode 0100644
set_inode_field /adb_keys uid 0
set_inode_field /adb_keys gid 0
ea_set -f $W/label /adb_keys security.selinux
rm /system/build.prop
write $W/build.prop /system/build.prop
set_inode_field /system/build.prop mode 0100${bmode#0}
set_inode_field /system/build.prop uid 0
set_inode_field /system/build.prop gid 0
ea_set -f $W/label /system/build.prop security.selinux
CMDS
grep -iE 'error|not found|could not|invalid|cannot' "$W/log" && die "debugfs reported an error"

# verify
Q "cat /adb_keys" | cmp -s - "$KEY" || die "verify: /adb_keys content"
Q "cat /system/build.prop" | cmp -s - "$W/build.prop" || die "verify: build.prop content"
for f in /adb_keys /system/build.prop; do
  Q "stat $f" | grep -q 'Type: regular' || die "verify: $f not a regular file"
  Q "ea_get -f $W/got $f security.selinux" >/dev/null; cmp -s "$W/got" "$W/label" || die "verify: $f label"
done
"$E2/e2fsck" -fn "$IMG" >/dev/null 2>&1 || die "e2fsck reported problems"
echo "safety net added to $IMG (/adb_keys + persist.sys.usb.config=adb), fsck clean"
