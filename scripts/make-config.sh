#!/usr/bin/env bash
# Usage: make-config.sh <source-tree> <device> <packages.txt>
# Selects the one device plus the initramfs image the first flash boots from, adds
# packages.txt and fails if kconfig drops anything the board needs.
set -euo pipefail

src=$1
device=$2
packages=$(realpath "$3")
device_symbol="CONFIG_TARGET_zte_zx279133_DEVICE_${device}"

cd "$src"
{
  echo "CONFIG_TARGET_zte=y"
  echo "CONFIG_TARGET_zte_zx279133=y"
  echo "${device_symbol}=y"
  echo "CONFIG_TARGET_ROOTFS_INITRAMFS=y"
  grep -vE '^\s*(#|$)' "$packages" | sed -E 's/^(.*)$/CONFIG_PACKAGE_\1=y/' || true
} > .config

make defconfig >/dev/null

required=(
  "${device_symbol}=y"
  "CONFIG_TARGET_ROOTFS_INITRAMFS=y"
  "CONFIG_PACKAGE_kmod-zte-npu=y"
  "CONFIG_PACKAGE_kmod-zte-fnoffload=y"
  "CONFIG_PACKAGE_kmod-zte-npu-pon=y"
  "CONFIG_PACKAGE_kmod-zte-zx279201=y"
  "CONFIG_PACKAGE_kmod-mt7915e=y"
  "CONFIG_PACKAGE_zte-wlan-caldata=y"
  "CONFIG_PACKAGE_zte-pon-tools=y"
)
missing=0
for line in "${required[@]}"; do
  if ! grep -qx "$line" .config; then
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
