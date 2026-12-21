#!/bin/bash

if [ "$FSFMT" != "tarball" ]; then

if [ -z "$NOGROWROOT" ]; then
  cat <<EOF | sudo tee -a "$ROOTFS/etc/fstab" > /dev/null
LABEL=root / $FSFMT defaults,rw,errors=remount-ro,x-systemd.growfs 0 0
EOF
fi

if [ "$BOOTSIZE" -ne "0" ]; then
  cat <<EOF | sudo tee -a "$ROOTFS/etc/fstab" > /dev/null
LABEL=boot /boot auto defaults 0 0
EOF
fi

if [ "$EFISIZE" -ne "0" ]; then
  cat <<EOF | sudo tee -a "$ROOTFS/etc/fstab" > /dev/null
LABEL=efi /boot/efi vfat defaults 0 0
EOF
fi

cat <<EOF | sudo tee -a "$ROOTFS/etc/fstab" > /dev/null
PARTLABEL=swap swap swap defaults,nofail,x-systemd.makefs,x-systemd.device-timeout=3s 0 0
EOF

fi
