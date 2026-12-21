#!/bin/bash

if [ -f "$ROOTFS/etc/os-version" ]; then
cat <<EOF | sudo tee "$ROOTFS/etc/product-info" > /dev/null
$(grep "SystemName=" "$ROOTFS/etc/os-version")
$(grep "EditionName=" "$ROOTFS/etc/os-version")
$(grep "MajorVersion=" "$ROOTFS/etc/os-version")
$(grep "MinorVersion=" "$ROOTFS/etc/os-version")
ProductName=Community
BuildTime=$(TZ="Asia/Shanghai" date +%Y%m%d%H%M%S)
Arch=$TARGET_ARCH
OEM=
EOF
fi
