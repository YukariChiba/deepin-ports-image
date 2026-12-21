#!/bin/bash

move_dir_contents() {
  local src="$1"
  local dst="$2"

  [ -d "$src" ] || return 0
  sudo install -d -m 0755 -o root -g root "$dst" || return 1
  sudo find "$src" -mindepth 1 -maxdepth 1 -exec mv -t "$dst" -- {} + || return 1
}

create_ext_image() {
  local fstype="$1"
  local src="$2"
  local img="$3"
  local size_mb="$4"
  local label="$5"
  local -a mkfs_cmd=(sudo mke2fs -t "$fstype" -b 4096 -L "$label" -E root_owner=0:0 -d "$src")
  mkfs_cmd+=("$img")

  rm -f -- "$img" || return 1
  truncate -s "${size_mb}M" "$img" || return 1

  # mke2fs needs root to read the whole tree and preserve ownership/xattrs.
  "${mkfs_cmd[@]}"
}

copy_tree_to_fat() {
  local src="$1"
  local img="$2"
  local -a entries=()

  [ -d "$src" ] || return 0
  mapfile -d '' entries < <(find "$src" -mindepth 1 -maxdepth 1 -print0)

  local entry
  for entry in "${entries[@]}"; do
    mcopy -i "$img" -s "$entry" ::/ || return 1
  done
}

create_fat_image() {
  local fstype="$1"
  local src="$2"
  local img="$3"
  local size_mb="$4"
  local label="$5"
  local -a mkfs_args=(-S 4096)

  if ! command -v mkfs.fat > /dev/null 2>&1; then
    echo "error: mkfs.fat not found (install dosfstools)"
    return 1
  fi
  if ! command -v mcopy > /dev/null 2>&1; then
    echo "error: mcopy not found (install mtools)"
    return 1
  fi

  case "$fstype" in
    fat32)
      mkfs_args+=(-F 32)
      ;;
    fat)
      ;;
    *)
      echo "error: unsupported FAT filesystem type: $fstype"
      return 1
      ;;
  esac

  rm -f -- "$img" || return 1
  truncate -s "${size_mb}M" "$img" || return 1
  mkfs.fat "${mkfs_args[@]}" -n "$label" "$img" || return 1
  copy_tree_to_fat "$src" "$img" || return 1
}

create_filesystem_image() {
  local fstype="$1"
  local src="$2"
  local img="$3"
  local size_mb="$4"
  local label="$5"

  case "$fstype" in
    ext2|ext3|ext4)
      create_ext_image "$fstype" "$src" "$img" "$size_mb" "$label"
      ;;
    fat|fat32)
      create_fat_image "$fstype" "$src" "$img" "$size_mb" "$label"
      ;;
    *)
      echo "error: unsupported filesystem type: $fstype"
      return 1
      ;;
  esac
}

fsck_ext_image() {
  local img="$1"
  local rc

  e2fsck -a -f "$img"
  rc=$?
  if [ "$rc" -ge 4 ]; then
    echo "error: e2fsck failed for $img (exit status $rc)"
    return 1
  fi
  return 0
}

if [ -z "$ROOTFS" ] || [ ! -d "$ROOTFS" ]; then
  echo "error: ROOTFS not set or missing"
  exit 1
fi

# Detach /boot/efi contents from the root tree before creating root image.
if [ "$EFISIZE" -ne "0" ]; then
  move_dir_contents "$ROOTFS/boot/efi" "$EFI_STAGE" || exit 1
  # Keep an empty /boot/efi mount point in the containing filesystem.
  sudo install -d -m 0755 -o root -g root "$ROOTFS/boot/efi" || exit 1
fi

# Detach /boot contents when /boot is a separate partition.
if [ "$BOOTSIZE" -ne "0" ]; then
  move_dir_contents "$ROOTFS/boot" "$BOOT_STAGE" || exit 1
  # Keep an empty /boot mount point in the root filesystem.
  sudo install -d -m 0755 -o root -g root "$ROOTFS/boot" || exit 1
fi

if [ "$BOOTSIZE" -ne "0" ]; then
  create_filesystem_image "$BOOTFMT" "$BOOT_STAGE" "$BOOTIMG" "$BOOTSIZE" "$BOOTLABEL" || exit 1
fi

if [ "$EFISIZE" -ne "0" ]; then
  create_fat_image fat "$EFI_STAGE" "$EFIIMG" "$EFISIZE" "$EFILABEL" || exit 1
fi

create_filesystem_image "$FSFMT" "$ROOTFS" "$DISKIMG" "$DISKSIZE" "$ROOTLABEL" || exit 1

if [ "$FSFMT" = "ext4" ]; then
  fsck_ext_image "$DISKIMG" || exit 1
  resize2fs -M "$DISKIMG" || exit 1
  if [ -z "$NOTAILSPACE" ]; then
    fsck_ext_image "$DISKIMG" || exit 1
    dd if=/dev/zero of="$DISKIMG" bs="$TAILSPACE" count=1 oflag=append conv=notrunc || exit 1
    fsck_ext_image "$DISKIMG" || exit 1
    resize2fs "$DISKIMG" || exit 1
  fi
fi
