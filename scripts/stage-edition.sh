#!/usr/bin/env bash
# Usage: stage-edition.sh <bin-dir> <device> lite|full <dist-dir>
# Copies one edition's images into dist as <edition>-<name>: release assets share one flat
# namespace, and the prefixed names still match the flash script's *g7615av5* globs.
set -euo pipefail

out=$1
device=$2
edition=$3
dist=$4

files=("$out"/*-"$device"-squashfs-sysupgrade.bin "$out"/*-"$device".manifest)
[ "$edition" = lite ] && files+=("$out"/*-"$device"-initramfs*.itb)

mkdir -p "$dist"
for f in "${files[@]}"; do
  [ -f "$f" ] || { echo "::error::$edition: no $f" >&2; exit 1; }
  cp "$f" "$dist/${edition}-$(basename "$f")"
done
ls -l "$dist"
