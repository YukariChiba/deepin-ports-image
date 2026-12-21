#!/bin/bash

if ls "$ROOTFS"/usr/lib/modules/*/extra > /dev/null 2>&1; then

  sudo mkdir -p "$ROOTFS/etc/depmod.d"

  cat <<EOF | sudo tee "$ROOTFS/etc/depmod.d/extra.conf" > /dev/null
search extra
EOF

fi
