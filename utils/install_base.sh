#!/bin/bash

if [ ! -f "./profiles/repos/$REPOPROFILE.txt" ]; then
	echo "error: repo list of profile '$REPOPROFILE' not found"
	exit 1
fi

if [ ! -f "./profiles/packages/$PKGPROFILE.txt" ]; then
	echo "error: packages list of profile '$PKGPROFILE' not found"
	exit 1
fi

readarray -t INCREPOS < "./profiles/repos/$REPOPROFILE.txt"

if [ -n "$INTERNAL_REPO" ]; then
  if [ -f "./profiles/repos-internal/$REPOPROFILE.txt" ]; then
    readarray -t INCREPOS_INTERNAL < "./profiles/repos-internal/$REPOPROFILE.txt"
  else
    readarray -t INCREPOS_INTERNAL < "./profiles/repos/$REPOPROFILE.txt"
  fi
  INCREPOS_INSTALL=("${INCREPOS_INTERNAL[@]}")
else
  INCREPOS_INSTALL=("${INCREPOS[@]}")
fi

INCPKGS+="$(grep -v "^-" "./profiles/packages/$PKGPROFILE.txt" | grep -v "^#" | xargs | sed -e 's/ /,/g')"

CACHE_ROOT="${CACHE_DIR:-$(pwd)/cache}"
mkdir -p "$CACHE_ROOT"
BASE_CACHE="$CACHE_ROOT/base-$REPOPROFILE-$PKGPROFILE-$TARGET_ARCH.tar.zst"

save_base_cache() {
  local cache_tmp="${BASE_CACHE}.tmp.$$"
  if sudo tar -I 'zstd -T0 -3' -cf "$cache_tmp" -C "$ROOTFS" .; then
    sudo chown "$(id -u):$(id -g)" "$cache_tmp"
    mv -f "$cache_tmp" "$BASE_CACHE"
  else
    sudo rm -f "$cache_tmp"
    echo "error: failed to create base cache: $BASE_CACHE" >&2
    exit 1
  fi
}

if [ -f "$BASE_CACHE" ]; then

sudo tar -I 'zstd -d' -xf "$BASE_CACHE" -C "$ROOTFS" || exit 1

if [ "${CACHE_ONLY:-0}" = "1" ]; then
  echo "refreshing base cache: $BASE_CACHE"
  sudo systemd-nspawn -D "$ROOTFS" bash -c "$APT_PREFIX update && $APT_PREFIX -y full-upgrade" || exit 1
  sudo systemd-nspawn -D "$ROOTFS" bash -c "apt clean" || exit 1
  save_base_cache
fi

else

sudo mmdebstrap \
	--hook-dir=/usr/share/mmdebstrap/hooks/merged-usr \
	--include=ca-certificates,deepin-keyring,perl-openssl-defaults,deepin-ports-keyring \
	--skip=check/empty \
	--aptopt='APT::Get::AllowUnauthenticated "true"' \
	--aptopt='Acquire::AllowInsecureRepositories "true"' \
	--aptopt='Acquire::AllowDowngradeToInsecureRepositories "true"' \
	--architectures="$TARGET_ARCH" "" \
	--dpkgopt='force-unsafe-io' \
	--customize-hook='rm -f "$1/etc/dpkg/dpkg.cfg.d/99mmdebstrap"' \
	"$ROOTFS" \
	"${INCREPOS_INSTALL[@]}"

# fix: no immutable
cat <<EOF | sudo tee "$ROOTFS/etc/apt/preferences.d/99-disable-immutable"
Package: deepin-immutable-ctl
Pin: release *
Pin-Priority: -1

Package: deepin-immutable-eventd
Pin: release *
Pin-Priority: -1

Package: deepin-immutable-boot
Pin: release *
Pin-Priority: -1

Package: uos-recovery
Pin: release *
Pin-Priority: -1
EOF

# fix bug in deepin-installer
sudo touch "$ROOTFS/usr/share/locale/locale.alias"

sudo systemd-nspawn -D "$ROOTFS" bash -c "$APT_PREFIX update && $APT_PREFIX -y install ${INCPKGS//,/ }"

if [ -f "$ROOTFS/usr/bin/ll-cli" ]; then

cat "$ROOTFS"/etc/packages.linglong.* | grep -v '#' | sudo tee "$ROOTFS/etc/packages.linglong"

LINGLONG_PKGS=()
while IFS="" read -r p || [ -n "$p" ]
do
  _item=$(grep -m1 "^$p:" "./profiles/linglong-map.txt" || true)
  if [ -n "$_item" ]; then
    _conv=${_item#*:}
    if [ -n "$_conv" ]; then
      LINGLONG_PKGS+=("$_conv")
    else
      echo "warning: linglong package $p has no deb conversion"
    fi
  else
    echo "warning: linglong package $p not installed"
  fi
done < "$ROOTFS/etc/packages.linglong"

if [ "${#LINGLONG_PKGS[@]}" -gt 0 ]; then
  sudo systemd-nspawn -D "$ROOTFS" bash -c "$APT_PREFIX -y install ${LINGLONG_PKGS[*]}"
fi

fi

sudo systemd-nspawn -D "$ROOTFS" bash -c "apt clean"

save_base_cache

fi
