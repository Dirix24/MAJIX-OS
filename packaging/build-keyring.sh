#!/bin/sh
set -eu

output=$(realpath -m -- "${1:?Indica el directorio de salida}")
version=${2:?Indica la versión}
key=${3:?Indica el archivo OpenPGP público binario verificado}
dpkg --validate-version "$version"
test -s "$key"
build=$(mktemp -d)
trap 'rm -rf -- "$build"' EXIT
mkdir -p "$build/DEBIAN" "$output"
cat > "$build/DEBIAN/control" <<CONTROL
Package: majix-keyring
Version: $version
Architecture: all
Maintainer: MAJIX OS <Dirix24@users.noreply.github.com>
Description: Claves públicas del archivo oficial APT de MAJIX OS
CONTROL
install -D -m 0644 "$key" "$build/usr/share/keyrings/majix-archive-keyring.gpg"
dpkg-deb --root-owner-group --build "$build" "$output"
