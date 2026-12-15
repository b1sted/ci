#!/bin/sh
# SPDX-License-Identifier: GPL-3.0
#
# Build, smoke test, and package a release as a Termux .deb inside
# termux/termux-docker.

set -eu

if [ -f /tmp/termux.env ]; then
    set -a
    . /tmp/termux.env
    set +a
fi

if [ -r /data/data/com.termux/files/usr/lib/libtermux-exec-ld-preload.so ]; then
    export LD_PRELOAD=/data/data/com.termux/files/usr/lib/libtermux-exec-ld-preload.so
fi

version=${1:-}
version=${version#v}
if [ -z "$version" ]; then
    echo "usage: $0 <version>" >&2
    exit 1
fi

: "${PKG_NAME:?PKG_NAME is required}"
: "${BIN_PATH:?BIN_PATH is required}"
: "${HOMEPAGE:?HOMEPAGE is required}"
: "${DESCRIPTION:?DESCRIPTION is required}"
: "${MAINTAINER:?MAINTAINER is required}"

version_flag=${VERSION_FLAG:--V}
artifact_dir=${ARTIFACT_DIR:-artifact}
deb_version=$(printf '%s' "$version" | sed 's/-/~/g')

man_base=""
man_section=""
if [ -n "${MAN_PAGE:-}" ]; then
    if [ ! -f "$MAN_PAGE" ]; then
        echo "termux-build: man_page is set but the file does not exist: $MAN_PAGE" >&2
        exit 1
    fi
    man_base=$(basename "$MAN_PAGE")
    man_section=${man_base##*.}
    case "$man_section" in
    [1-9] | [1-9][a-z]*) ;;
    *)
        echo "termux-build: cannot determine the man section from $MAN_PAGE (expected name.<section>)" >&2
        exit 1
        ;;
    esac
fi

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends clang make

make CC=clang VERSION="$version"
"$BIN_PATH" "$version_flag"

arch=$(dpkg --print-architecture)
pkg="${PKG_NAME}-termux_${deb_version}_${arch}.deb"
pkgroot=pkgroot

rm -rf "$pkgroot"
mkdir -p "$pkgroot/DEBIAN" "$pkgroot/data/data/com.termux/files/usr/bin"
cp "$BIN_PATH" "$pkgroot/data/data/com.termux/files/usr/bin/$PKG_NAME"
chmod 0755 "$pkgroot/data/data/com.termux/files/usr/bin/$PKG_NAME"

if [ -n "${MAN_PAGE:-}" ]; then
    man_dir="$pkgroot/data/data/com.termux/files/usr/share/man/man${man_section}"
    mkdir -p "$man_dir"
    cp "$MAN_PAGE" "$man_dir/$man_base"
    chmod 0644 "$man_dir/$man_base"
fi

printf '%s\n' \
    "Package: $PKG_NAME" \
    "Version: $deb_version" \
    "Architecture: $arch" \
    "Maintainer: $MAINTAINER" \
    "Homepage: $HOMEPAGE" \
    "Section: utils" \
    "Priority: optional" \
    "Description: $DESCRIPTION" \
    > "$pkgroot/DEBIAN/control"

dpkg-deb --root-owner-group --build "$pkgroot" "$pkg"

if [ "$(dpkg-deb -f "$pkg" Package)" != "$PKG_NAME" ]; then
    echo "termux-build: $pkg has an unexpected package name" >&2
    exit 1
fi

if [ -n "${MAN_PAGE:-}" ]; then
    man_rel="data/data/com.termux/files/usr/share/man/man${man_section}/${man_base}"
    if ! dpkg-deb -c "$pkg" | grep -F "./${man_rel}" >/dev/null; then
        echo "termux-build: $pkg is missing $man_rel" >&2
        exit 1
    fi
fi

dpkg -i "$pkg"
"$PKG_NAME" "$version_flag"

if [ -n "${MAN_PAGE:-}" ]; then
    man_rel="data/data/com.termux/files/usr/share/man/man${man_section}/${man_base}"
    test -f "/${man_rel}"
fi

mkdir -p "$artifact_dir"
cp "$pkg" "$artifact_dir/"
cp "$BIN_PATH" "$artifact_dir/$PKG_NAME"
chmod -R a+rwX "$artifact_dir"

echo "termux-build: packaged $pkg"
