#!/bin/bash

. ./profiles/device_repo.sh

if [ -n "${INCREPOS_DEV:-}" ]; then
  INCREPOS+=("$INCREPOS_DEV")
fi

if [ -z "$INTERNAL_REPO" ]; then
  if [ -n "${INCREPOS_DEV:-}" ]; then
    echo "$INCREPOS_DEV" | sudo tee -a "$ROOTFS/etc/apt/sources.list" > /dev/null
  fi
else
  if [ -n "${INCREPOS_INTERNAL_DEV:-}" ]; then
    echo "$INCREPOS_INTERNAL_DEV" | sudo tee -a "$ROOTFS/etc/apt/sources.list" > /dev/null
  fi
fi

sudo systemd-nspawn -D "$ROOTFS" bash -c "export DEBIAN_FRONTEND=noninteractive && apt-get update && apt-get -o Dpkg::Options::=--force-unsafe-io -y full-upgrade"

if [ -n "$EXTRAPKGS" ]; then
  sudo systemd-nspawn -D "$ROOTFS" bash -c "export DEBIAN_FRONTEND=noninteractive && apt-get -o Dpkg::Options::=--force-unsafe-io -y install ${EXTRAPKGS//,/ }"
fi

sudo systemd-nspawn -D "$ROOTFS" bash -c "apt clean"
