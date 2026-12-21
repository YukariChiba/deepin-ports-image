#!/bin/bash

if [ -z "$WORKDIR" ] || [ ! -d "$WORKDIR" ]; then
  echo "error: WORKDIR not set or missing"
  exit 1
fi
if [ -z "$ROOTFS" ] || [ ! -d "$ROOTFS" ]; then
  echo "error: ROOTFS not set or missing"
  exit 1
fi

PARTS_DIR="$WORKDIR/parts"
GENIMAGE_DIR="$WORKDIR/genimage"
DISKIMG="$PARTS_DIR/$IMGPFX.root.$FSFMT"
BOOTIMG="$PARTS_DIR/$IMGPFX.boot.$BOOTFMT"
EFIIMG="$PARTS_DIR/$IMGPFX.efi.fat32"
BOOT_STAGE="$WORKDIR/boot"
EFI_STAGE="$WORKDIR/efi"

mkdir -p "$PARTS_DIR" "$GENIMAGE_DIR" || exit 1

# Match the metadata of a fresh ext4 root directory.
sudo chown root:root "$ROOTFS" || exit 1
sudo chmod 0755 "$ROOTFS" || exit 1

if [ "$BOOTSIZE" -ne "0" ] || [ "$EFISIZE" -ne "0" ]; then
  sudo install -d -m 0755 -o root -g root "$ROOTFS/boot" || exit 1
fi
if [ "$EFISIZE" -ne "0" ]; then
  sudo install -d -m 0755 -o root -g root "$ROOTFS/boot/efi" || exit 1
fi
