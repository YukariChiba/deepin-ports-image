#!/bin/bash

mkdir -p tmp cache

FSFMT=ext4
BOOTFMT=ext4
DISKSIZE=18000
BOOTSIZE=0
EFISIZE=0
PKGPROFILE=desktop
REPOPROFILE=main
ROOTLABEL=root
BOOTLABEL=boot
EFILABEL=efi
TAILSPACE=256M
RESUME=none

REPOPROFILE=27
COMPONENTS=crimson

if [ "$(curl -LI "http://10.20.64.70/deepin-community/" -o /dev/null -m 5 -w '%{http_code}\n' -s)" = "200" ]; then
  echo "deepin internal env detected, set INTERNAL_REPO=1"
  INTERNAL_REPO=1
fi
