#!/bin/bash

### Check arguments

TARGET_DEVICE_CONF="${1:-generic}"

if [ ! -f "./devices/$TARGET_DEVICE_CONF" ]; then
  echo "error: device $TARGET_DEVICE_CONF config not found"
  exit 1
fi

### Read and set config

. ./utils/defaults.sh
. "./devices/$TARGET_DEVICE_CONF"

### Setup binfmt

case "$TARGET_ARCH" in
  arm64)
    QEMU_ARCH="aarch64"
    ;;
  amd64)
    QEMU_ARCH="x86_64"
    ;;
  loong64)
    QEMU_ARCH="loongarch64"
    ;;
  *)
    QEMU_ARCH="$TARGET_ARCH"
    ;;
esac

if [ ! -e "/proc/sys/fs/binfmt_misc/qemu-$QEMU_ARCH" ]; then
  echo "warning: qemu-user-$QEMU_ARCH not available, trying to restart systemd-binfmt..."
  sudo systemctl restart systemd-binfmt
  sleep 1
fi

IMGPFX="deepin-$TARGET_DEVICE-$TARGET_ARCH-$REPOPROFILE-$PKGPROFILE"

WORKDIR=$(mktemp -d ./tmp/tmp.XXXXXX) || exit 1
ROOTFS="$WORKDIR/rootfs"
mkdir -m 0700 "$ROOTFS" || exit 1

### Install system

if [ "$FSFMT" != "tarball" ]; then
  . ./utils/prepare_img.sh
fi
. ./utils/install_base.sh
. ./utils/install_device.sh
. ./utils/hooks.sh

### Collect results

mkdir -p results-img
if [ "$FSFMT" != "tarball" ]; then
  . ./utils/images.sh
  if [ -n "$IMGPROFILE" ] && command -v genimage &> /dev/null; then
    . ./utils/genimage.sh
  else
    mv "$PARTS_DIR"/"$IMGPFX".* ./results-img/ || exit 1
  fi
else
  echo waiting for mounpoint release
  sleep 5
  sudo tar -C "$ROOTFS" -czvf "results-img/$IMGPFX.tar.gz" . || exit 1
fi

echo "kept work directory: $WORKDIR"

### Generate checksum

pushd results-img
for checksum in sha256sum md5sum; do
  "$checksum" "$IMGPFX".* > "$IMGPFX-$checksum"
done
for checksum in sha256sum md5sum; do
  mv "$IMGPFX-$checksum" "$IMGPFX.$checksum"
done
popd

### Compress files

echo "wait 10s for releasing image file"
sleep 10

if [ -n "$COMPRESS" ]; then
  export XZ_OPT='-T0'
  DATE_STAMP=$(date "+%Y%m%d")
  TIME_STAMP=$(date "+%H%M%S")
  pushd results-img
  tar cJvf \
    "deepin-$REPOPROFILE-$COMPONENTS-preview-$TARGET_ARCH-$TARGET_DEVICE-$DATE_STAMP-$TIME_STAMP.tar.xz" \
    "./$IMGPFX".*
  popd
fi
