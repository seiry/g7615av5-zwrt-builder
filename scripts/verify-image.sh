#!/usr/bin/env bash
# Usage: verify-image.sh <bin-dir> <device> lite|full [packages.txt]
# Checks the files we would flash, not the build tree:
#   - the sysupgrade image carries this board's kernel and rootfs and names the board,
#     so sysupgrade takes it without -F
#   - the board's drivers and every package from packages.txt are in the rootfs
#   - lite only: the initramfs image the first flash boots from is a FIT image of at most 20 MiB
set -euo pipefail

out=$1
device=$2
edition=$3
packages=${4:-/dev/null}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
failed=0
fail() { echo "::error::$*" >&2; failed=1; }

one() {
  local matches
  mapfile -t matches < <(compgen -G "$out/$1" || true)
  [ "${#matches[@]}" -eq 1 ] || { echo "::error::expected one $1 in $out, found ${#matches[@]}" >&2; exit 1; }
  echo "${matches[0]}"
}
sysupgrade=$(one "*-${device}-squashfs-sysupgrade.bin")
initramfs=""
[ "$edition" = lite ] && initramfs=$(one "*-${device}-initramfs*.itb")

tar -xf "$sysupgrade" -C "$work" 2>/dev/null || true
board_dir="$work/sysupgrade-${device}"
for part in kernel root; do
  [ -s "$board_dir/$part" ] || fail "sysupgrade image has no sysupgrade-${device}/${part}"
done
[ "$failed" -eq 0 ] || { ls -R "$work" >&2; exit 1; }

grep -aq '"zte,g7615av5"' < <(tail -c 65536 "$sysupgrade") \
  || fail "sysupgrade metadata does not list zte,g7615av5 in supported_devices"

# FIT images are flattened device trees: magic d00dfeed.
for fit in "$board_dir/kernel" ${initramfs:+"$initramfs"}; do
  [ "$(head -c 4 "$fit" | xxd -p)" = "d00dfeed" ] || fail "$(basename "$fit") is not a FIT image"
done

# vhu231's flash_g7615av5.py: the first-flash bootcmd reads at most 20 MiB of initramfs.
max_initramfs=$((20 * 1024 * 1024))
if [ -n "$initramfs" ] && [ "$(stat -c %s "$initramfs")" -gt "$max_initramfs" ]; then
  fail "$(basename "$initramfs") is over 20 MiB"
fi

unsquashfs -no-xattrs -quiet -d "$work/rootfs" "$board_dir/root" \
  lib/apk/db/installed etc/openwrt_release >/dev/null
rootfs="$work/rootfs"

installed=$(sed -n 's/^P://p' "$rootfs/lib/apk/db/installed" | sort -u)
required=$(
  printf '%s\n' kmod-zte-npu kmod-zte-fnoffload kmod-zte-npu-pon kmod-zte-zx279201 \
    kmod-mt7915e kmod-mt7916-firmware zte-wlan-caldata zte-pon-tools zte-core
  grep -vE '^\s*(#|$)' "$packages" || true
)
missing=$(sort -u <<<"$required" | comm -23 - <(echo "$installed"))
[ -z "$missing" ] || fail "packages missing from the image: $(tr '\n' ' ' <<<"$missing")"

{
  echo "edition: $edition"
  echo "sysupgrade: $(basename "$sysupgrade") ($(stat -c %s "$sysupgrade") bytes)"
  [ -z "$initramfs" ] || echo "initramfs: $(basename "$initramfs") ($(stat -c %s "$initramfs") bytes)"
  echo "revision: $(sed -n "s/^DISTRIB_REVISION='\(.*\)'/\1/p" "$rootfs/etc/openwrt_release")"
  echo "packages in image: $(echo "$installed" | wc -l)"
}

exit "$failed"
