#!/usr/bin/env bash
# Usage: make-config.sh <source-tree> <device> lite|full [packages.txt]
# lite: upstream's device package set plus the initramfs image the first flash boots from.
# full: the same set plus packages.txt, no initramfs.
# Fails if kconfig drops anything the board needs or any package asked for.
set -euo pipefail

src=$1
device=$2
edition=$3
packages=${4:+$(realpath "$4")}
device_symbol="CONFIG_TARGET_zte_zx279133_DEVICE_${device}"

case "$edition" in
  lite) initramfs="CONFIG_TARGET_ROOTFS_INITRAMFS=y" ;;
  full) initramfs="# CONFIG_TARGET_ROOTFS_INITRAMFS is not set" ;;
  *) echo "::error::edition must be lite or full, not $edition" >&2; exit 2 ;;
esac

wanted=()
if [ -n "$packages" ]; then
  mapfile -t wanted < <(grep -vE '^\s*(#|$)' "$packages")
fi

cd "$src"
{
  echo "CONFIG_TARGET_zte=y"
  echo "CONFIG_TARGET_zte_zx279133=y"
  echo "${device_symbol}=y"
  echo "$initramfs"
  for p in "${wanted[@]}"; do echo "CONFIG_PACKAGE_${p}=y"; done
} > .config

make defconfig >/dev/null

required=(
  "${device_symbol}=y"
  "$initramfs"
  "CONFIG_PACKAGE_kmod-zte-npu=y"
  "CONFIG_PACKAGE_kmod-zte-fnoffload=y"
  "CONFIG_PACKAGE_kmod-zte-npu-pon=y"
  "CONFIG_PACKAGE_kmod-zte-zx279201=y"
  "CONFIG_PACKAGE_kmod-mt7915e=y"
  "CONFIG_PACKAGE_zte-wlan-caldata=y"
  "CONFIG_PACKAGE_zte-pon-tools=y"
)
for p in "${wanted[@]}"; do required+=("CONFIG_PACKAGE_${p}=y"); done

missing=0
for line in "${required[@]}"; do
  if ! grep -qxF "$line" .config; then
    echo "::error::.config lost ${line}" >&2
    missing=1
  fi
done

other_devices=$(grep -E '^CONFIG_TARGET_zte_zx279133_DEVICE_[^=]+=y' .config | grep -vx "${device_symbol}=y" || true)
if [ -n "$other_devices" ]; then
  echo "::error::other devices are selected:" >&2
  echo "$other_devices" >&2
  missing=1
fi

exit "$missing"
