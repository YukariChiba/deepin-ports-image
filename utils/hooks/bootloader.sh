#!/bin/bash

if [ -d "$ROOTFS/etc/initramfs-tools/conf.d" ] && [ -n "$RESUME" ]; then
  echo "RESUME=$RESUME" | sudo tee "$ROOTFS/etc/initramfs-tools/conf.d/resume" > /dev/null
fi

if [ -d "./injectbin/kernelbin/$TARGET_DEVICE" ]; then
  echo "--- Found binary kernel/module/bootloader files"
  if [ -d "./injectbin/kernelbin/$TARGET_DEVICE/modules" ]; then
    echo "--- Found binary kernel modules"
    sudo mkdir -p "$ROOTFS/lib/modules"
    sudo cp -r "./injectbin/kernelbin/$TARGET_DEVICE/modules"/* "$ROOTFS/lib/modules/"
  fi
  if [ -d "./injectbin/kernelbin/$TARGET_DEVICE/boot" ]; then
    echo "--- Found binary kernel/bootloader"
    sudo mkdir -p "$ROOTFS/boot"
    sudo cp -r "./injectbin/kernelbin/$TARGET_DEVICE/boot"/* "$ROOTFS/boot/"
  fi
fi

if [ -d "./injectbin/firmware/$TARGET_DEVICE" ]; then
  echo "--- extra firmware detected"
  sudo mkdir -p "$ROOTFS/lib/firmware"
  sudo cp -r "./injectbin/firmware/$TARGET_DEVICE"/* "$ROOTFS/lib/firmware/"
fi

if [ -n "$(ls -A "$ROOTFS/lib/modules/" 2>/dev/null)" ]
then
  for d in "$ROOTFS"/lib/modules/* ; do
    module_kernel=$(basename "$d")
    sudo systemd-nspawn -D "$ROOTFS" bash -c "depmod -a $module_kernel"
  done
fi

if [ -f "$ROOTFS/sbin/update-initramfs" ]; then
  echo "--- Update initramfs"
  sudo systemd-nspawn -D "$ROOTFS" bash -c "update-initramfs -k all -c || true"
fi

if [ "$BOOTLOADER" == "extlinux" ]; then
  echo "--- Use extlinux bootloader"
  DTBP=$(find "$ROOTFS/usr/lib" -maxdepth 1 -name 'linux-image-*' -printf '%f\n' | head -n 1)
  if [ "$DTBP" != "" ] && [ "$BOOTSIZE" -ne "0" ]; then
    echo "--- Detected dtb with kernel in /usr/lib"
    sudo mkdir -p "$ROOTFS/boot/dtbs"
    sudo cp -r "$ROOTFS/usr/lib/$DTBP" "$ROOTFS/boot/dtbs/$DTBP"
  fi
  if [ -f "$ROOTFS/sbin/u-boot-update" ]; then
    echo "--- u-boot-menu installed, update config"
    if [ -f "./bootconfig/uboot/$TARGET_DEVICE" ]; then
      sudo mkdir -p "$ROOTFS/usr/share/u-boot-menu/conf.d"
      sudo cp "./bootconfig/uboot/$TARGET_DEVICE" "$ROOTFS/usr/share/u-boot-menu/conf.d/99-custom.conf"
    fi
    sudo mkdir -p "$ROOTFS/boot/extlinux"
    sudo systemd-nspawn -D "$ROOTFS" bash -c "u-boot-update || true"
  fi
fi

if [ "$BOOTLOADER" == "grub" ]; then
  echo "--- Use grub bootloader"
  if [ -f "$ROOTFS/sbin/grub-install" ]; then
    # Do not run grub-install here: it needs block-device probing and would
    # require loop devices. Generate the EFI image directly and find the
    # filesystem by label at boot time.
    case "$TARGET_ARCH" in
      arm64)
        GRUB_TARGET="arm64-efi"
        GRUB_EFI_SUFFIX="aa64"
        ;;
      riscv64)
        GRUB_TARGET="riscv64-efi"
        GRUB_EFI_SUFFIX="riscv64"
        ;;
      amd64)
        GRUB_TARGET="x86_64-efi"
        GRUB_EFI_SUFFIX="x64"
        ;;
      loong64)
        GRUB_TARGET="loongarch64-efi"
        GRUB_EFI_SUFFIX="loongarch64"
        ;;
      *)
        echo "error: unsupported grub architecture: $TARGET_ARCH"
        exit 1
        ;;
    esac
    GRUB_EFI_FILE="BOOT${GRUB_EFI_SUFFIX^^}.EFI"

    GRUB_MODULE_DIR="/usr/lib/grub/$GRUB_TARGET"
    if [ ! -d "$ROOTFS$GRUB_MODULE_DIR" ]; then
      echo "error: grub modules not found: $GRUB_MODULE_DIR"
      exit 1
    fi

    GRUB_PREFIX_PATH="/boot/grub"
    GRUB_FS_LABEL="$ROOTLABEL"
    GRUB_KERNEL_PREFIX="/boot"
    if [ "$BOOTSIZE" -ne "0" ]; then
      GRUB_PREFIX_PATH="/grub"
      GRUB_FS_LABEL="$BOOTLABEL"
      GRUB_KERNEL_PREFIX=""
    fi
    GRUB_SEARCH_CMD="search --label --set=root $GRUB_FS_LABEL"

    sudo mkdir -p "$ROOTFS/boot/grub/$GRUB_TARGET"
    sudo cp -a "$ROOTFS$GRUB_MODULE_DIR/." "$ROOTFS/boot/grub/$GRUB_TARGET/" || exit 1
    cat <<EOF | sudo tee "$ROOTFS/boot/grub/$GRUB_TARGET/load.cfg" > /dev/null
$GRUB_SEARCH_CMD
set prefix=(\$root)'$GRUB_PREFIX_PATH'
EOF

    if [ "$EFISIZE" -ne "0" ]; then
      sudo mkdir -p "$ROOTFS/boot/efi/EFI/BOOT"
      GRUB_MKIMAGE="$ROOTFS/usr/bin/grub-mkimage"
      if [ ! -x "$GRUB_MKIMAGE" ]; then
        GRUB_MKIMAGE="$ROOTFS/sbin/grub-mkimage"
      fi
      if [ ! -x "$GRUB_MKIMAGE" ]; then
        echo "error: grub-mkimage not found in rootfs"
        exit 1
      fi
      if ! sudo systemd-nspawn -D "$ROOTFS" bash -c "grub-mkimage -O $GRUB_TARGET -d $GRUB_MODULE_DIR -p '$GRUB_PREFIX_PATH' -c /boot/grub/$GRUB_TARGET/load.cfg -o '/boot/efi/EFI/BOOT/$GRUB_EFI_FILE' part_gpt part_msdos ext2 fat search search_label search_fs_uuid search_fs_file configfile normal boot linux gzio"; then
        echo "error: grub-mkimage failed"
        exit 1
      fi
    fi

    sudo mkdir -p "$ROOTFS/boot/grub"
    cat << EOF | sudo tee "$ROOTFS/boot/grub/grub.cfg" > /dev/null
insmod part_gpt
insmod part_msdos
insmod all_video
terminal_input console
terminal_output console
if serial --unit=0 --speed=115200; then
	terminal_input --append console
	terminal_output --append console
fi
set timeout_style=menu
set timeout=3
set default=0
menuentry 'deepin Linux ($TARGET_DEVICE)' {
	echo 'Loading Kernel...'
	linux $GRUB_KERNEL_PREFIX/$(find "$ROOTFS/boot/" -name "vmlinuz-*" -printf '%f\n' | head -n 1) rw root=LABEL=root $GRUBKARGS
	echo 'Loading Initramfs...'
	initrd $GRUB_KERNEL_PREFIX/$(find "$ROOTFS/boot/" -name "initrd.img-*" -printf '%f\n' | head -n 1)
	echo 'Booting...'
}
EOF
  fi
fi

sudo systemd-nspawn -D "$ROOTFS" bash -c "apt list --installed linux-image-* | grep '/' | cut -d'/' -f1 | xargs -I @ dpkg-reconfigure @"
