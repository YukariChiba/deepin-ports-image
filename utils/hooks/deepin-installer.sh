#!/bin/bash

if [[ ",$INCPKGS," == *",deepin-installer,"* ]]; then
  echo "--- deepin-installer detected, update config"
  sudo install -D ./utils/hooks/deepin-installer/deepin-installer.conf "$ROOTFS/etc/deepin-installer/deepin-installer.conf"

  for increpo_var in apt_source_deb DI_APT_SOURCE_DEB; do
    printf '%s="' "$increpo_var" | sudo tee -a "$ROOTFS/etc/deepin-installer/deepin-installer.conf" > /dev/null
    for INCREPO in "${INCREPOS[@]}"
    do
      if [[ $INCREPO =~ "appstore" ]] && [ -f "$ROOTFS/etc/apt/sources.list.d/appstore.list" ]; then
        echo "SKIP $INCREPO for appstore"
      else
        # Qt INI keeps these newlines escaped inside the quoted value.
        printf '%s\\n\\n' "$INCREPO" | sudo tee -a "$ROOTFS/etc/deepin-installer/deepin-installer.conf" > /dev/null
      fi
    done
    printf '"' | sudo tee -a "$ROOTFS/etc/deepin-installer/deepin-installer.conf" > /dev/null
    printf '\n' | sudo tee -a "$ROOTFS/etc/deepin-installer/deepin-installer.conf" > /dev/null
  done

  sudo ln -s ../deepin-installer-first-boot.service "$ROOTFS/usr/lib/systemd/system/multi-user.target.wants/deepin-installer-first-boot.service"
  sudo rm "$ROOTFS/usr/lib/systemd/system/deepin-installer.service"
  sudo ln -sf /usr/lib/systemd/system/lightdm.service "$ROOTFS/etc/systemd/system/display-manager.service"

  if [ -d "$ROOTFS/usr/share/deepin-installer" ]; then
    sudo sed -i '/setup_kwin_blur$/d' "$ROOTFS/usr/share/deepin-installer/tools/functions/xrandr.sh"
    # kwin env
    sudo sed -i "/setup_kwin_env().*{/a export KWIN_COMPOSE=O2ES" "$ROOTFS/usr/share/deepin-installer/tools/functions/xrandr.sh"
  fi
else
  echo "--- no deepin-installer found, write apt/sources.list"
  echo "" | sudo tee "$ROOTFS/etc/apt/sources.list" > /dev/null
  for INCREPO in "${INCREPOS[@]}"
  do
    echo "$INCREPO" | sudo tee -a "$ROOTFS/etc/apt/sources.list" > /dev/null
  done
fi
