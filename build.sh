#!/bin/bash

### Parse arguments

CACHE_ONLY="${CACHE_ONLY:-0}"

TARGET_DEVICE_CONF="${1:-generic}"

if [ ! -f "./devices/$TARGET_DEVICE_CONF" ]; then
  echo "error: device $TARGET_DEVICE_CONF config not found"
  exit 1
fi

### Read and set config

. ./utils/defaults.sh
. "./devices/$TARGET_DEVICE_CONF"

CACHE_DIR="${CACHE_DIR:-$(pwd)/cache}"
export CACHE_DIR
mkdir -p tmp "$CACHE_DIR"

if [ "$CACHE_ONLY" != "1" ]; then
  RESULTS_DIR="${RESULTS_DIR:-./results}"
  export RESULTS_DIR
  mkdir -p "$RESULTS_DIR"
fi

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

if [ "$CACHE_ONLY" = "1" ]; then
  echo "base cache is ready"
  exit 0
fi

. ./utils/install_device.sh
. ./utils/hooks.sh

### Collect results

if [ "$FSFMT" != "tarball" ]; then
  . ./utils/images.sh
  if [ -n "$IMGPROFILE" ] && command -v genimage &> /dev/null; then
    . ./utils/genimage.sh
  else
    mv "$PARTS_DIR"/"$IMGPFX".* "$RESULTS_DIR/" || exit 1
  fi
else
  sudo tar -C "$ROOTFS" -czvf "$RESULTS_DIR/$IMGPFX.tar.gz" . || exit 1
fi

echo "kept work directory: $WORKDIR"

### Generate checksums

(
  set -o pipefail
  cd "$RESULTS_DIR" || exit 1
  rhash --sha256 --md5 \
    --printf='MD5 %m %f\nSHA256 %{sha-256} %f\n' "$IMGPFX".* |
    awk \
      -v md5file="$IMGPFX.md5sum" \
      -v shafile="$IMGPFX.sha256sum" \
      '$1 == "MD5" {
        print $2 "  " $3 > md5file
        next
      }
      $1 == "SHA256" {
        print $2 "  " $3 > shafile
      }'
) || exit 1

### Compress files

if [ "$COMPRESS" = "1" ]; then
  export XZ_OPT="${XZ_OPT:--T0}"
  DATE_STAMP=$(date "+%Y%m%d")
  TIME_STAMP=$(date "+%H%M%S")
  archive="deepin-$REPOPROFILE-$COMPONENTS-preview-$TARGET_ARCH-$TARGET_DEVICE-$DATE_STAMP-$TIME_STAMP.tar.xz"
  (
    set -o pipefail
    cd "$RESULTS_DIR" || exit 1
    tar -cJf "$archive" "./$IMGPFX".*
  ) || exit 1
fi
