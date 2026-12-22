#!/bin/bash

if [ -n "$IMGPROFILE" ]; then
  if [ -f "./genimage/$IMGPROFILE.cfg" ]; then
    GENIMAGE_DIR="$WORKDIR/genimage"
    mkdir -p "$GENIMAGE_DIR" || exit 1
    GENIMGCFG=$(mktemp "$GENIMAGE_DIR/config.XXXXXX") || exit 1
    GENIMGTMP=$(mktemp -d "$GENIMAGE_DIR/tmp.XXXXXX") || exit 1
    cp "./genimage/$IMGPROFILE.cfg" "$GENIMGCFG" || exit 1
    sed -i "s@%blpfx%@injectbin/bootloader/$TARGET_DEVICE@" "$GENIMGCFG"
    sed -i "s@%image%@$IMGPFX.img@" "$GENIMGCFG"
    sed -i "s@%boot%@$BOOTIMG@" "$GENIMGCFG"
    sed -i "s@%root%@$DISKIMG@" "$GENIMGCFG"
    sed -i "s@%efi%@$EFIIMG@" "$GENIMGCFG"
    GENIMAGE_RC=0
    genimage --config "$GENIMGCFG" \
      --inputpath . \
      --tmppath "$GENIMGTMP" \
      --outputpath "$RESULTS_DIR" || GENIMAGE_RC=$?
    rm -rf -- "$GENIMGCFG" "$GENIMGTMP"
    if [ "$GENIMAGE_RC" -ne 0 ]; then
      echo "error: genimage failed" >&2
      exit "$GENIMAGE_RC"
    fi
  else
    echo "err: genimage profile not found"
    exit 1
  fi
fi
