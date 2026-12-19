#!/bin/sh
# Lay out an installed jirynum-gamma under $1 with the prefix /usr, from a release build.
# The release tarball is made from this tree.
set -eu
dest=${1:?usage: stage.sh DEST}
cd "$(dirname "$0")/.."

install -Dm755 target/release/jirynum-gamma "$dest/usr/bin/jirynum-gamma"
install -Dm644 assets/org.jirynum.Gamma.service "$dest/usr/share/dbus-1/services/org.jirynum.Gamma.service"
sed -i 's|@out@|/usr|' "$dest/usr/share/dbus-1/services/org.jirynum.Gamma.service"
install -Dm644 LICENSE "$dest/usr/share/licenses/jirynum-gamma/LICENSE"
