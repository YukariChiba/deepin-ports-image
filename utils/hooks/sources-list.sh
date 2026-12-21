#!/bin/bash

echo "# updated by deepin-ports-image" | sudo tee "$ROOTFS/etc/apt/sources.list" > /dev/null

for INCREPO in "${INCREPOS[@]}"
do
  echo "$INCREPO" | sudo tee -a "$ROOTFS/etc/apt/sources.list" > /dev/null
done

if [ -z "$INTERNAL_REPO" ]; then
  if [ -n "${INCREPOS_DEV:-}" ]; then
    echo "$INCREPOS_DEV" | sudo tee -a "$ROOTFS/etc/apt/sources.list" > /dev/null
  fi
else
  if [ -n "${INCREPOS_INTERNAL_DEV:-}" ]; then
    echo "$INCREPOS_INTERNAL_DEV" | sudo tee -a "$ROOTFS/etc/apt/sources.list" > /dev/null
  fi
fi
