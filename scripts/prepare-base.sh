#!/usr/bin/env bash
# Fetch the installer input and cache the stock filesystem for offline APT tests.
set -euo pipefail
[[ $# == 0 && $EUID != 0 ]] || { echo "Run 'make prepare-base' as a regular user." >&2; exit 1; }
project=$(cd "$(dirname "$0")/.." && pwd)
dir="$project/.local/iso"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
name=kubuntu-26.04.1-desktop-amd64.iso
iso="$dir/$name"
mkdir -p "$dir" "$cache"

download() {
    curl --disable --fail --location --proto '=https' --retry 3 --connect-timeout 30 \
        "https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/$name" -o "$1"
}

extract() {
    xorriso -report_about WARNING -osirrox on -indev "$iso" \
        -extract /casper/filesystem.squashfs "$1"
}

# Verify before publishing new files. Recheck existing inputs without replacing them.
part=
trap 'if [[ -n $part ]]; then rm -f -- "$part"; fi' EXIT
prepare() {
    local dest=$1 digest=$2 action=$3 file=$1
    if [[ ! -e $dest && ! -L $dest ]]; then
        part=$(mktemp "$dest.XXXXXXXX")
        "$action" "$part"
        file=$part
    fi
    [[ -f $file && ! -L $file ]] || { echo "Expected a regular file: $file" >&2; exit 1; }
    printf '%s  %s\n' "$digest" "$file" | sha256sum --check
    if [[ -n $part ]]; then
        mv -nT "$part" "$dest"
        [[ ! -e $part ]]
        part=
    fi
}

prepare "$iso" 831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8 download
prepare "$cache/filesystem.squashfs" a03245935d78ef2fe755d504e6a4000d14100193dd4724150d8bdf340d0d05f7 extract
