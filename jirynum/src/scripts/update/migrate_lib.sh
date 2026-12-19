#!/usr/bin/env bash

backup_file() {
    local src="$1"
    [ -n "${JIRYNUM_BACKUP_DIR:-}" ] || return 1
    [ -e "$src" ] || [ -L "$src" ] || return 0
    local rel="${src#/}"
    local dst="$JIRYNUM_BACKUP_DIR/$rel"
    [ -e "$dst" ] || [ -L "$dst" ] && return 0
    mkdir -p "$(dirname "$dst")"
    cp -a "$src" "$dst"
}
