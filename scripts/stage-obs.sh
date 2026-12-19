#!/usr/bin/env bash
# Ubuntu provides OBS, Advanced Masks and Stroke Glow Shadow. Pin Source Record separately.
set -euo pipefail
umask 022
[[ $# == 1 && ( $1 == --prepare || ( -d $1 && $1 != / ) ) ]] || {
    echo 'Usage: stage-obs.sh --prepare | EMPTY_PACKAGE_ROOT' >&2
    exit 1
}
project=$(cd "$(dirname "$0")/.." && pwd -P)
cache="$project/.local/obs"
version=0.5.0
archive="source-record-$version-ubuntu-22.04.tar.gz"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
asset() {
    local digest=$1 url=$2 path="$cache/$3"
    if [[ $mode == --prepare && ! -e $path ]]; then
        mkdir -p "$cache"
        curl --disable -fsSL --retry 3 --proto '=https' --proto-redir '=https' "$url" -o "$work/download"
        echo "$digest  $work/download" | sha256sum --check --quiet
        mv -n "$work/download" "$path"
    fi
    [[ -f $path && ! -L $path ]] || { echo "Missing $3. Run make prepare." >&2; exit 1; }
    echo "$digest  $path" | sha256sum --check
}
mode=$1
asset 1e9f60c2aab687fcb2d1fa6693870f9acbb64a4d4396050ae794d0dbf662b0a7 \
    "https://github.com/exeldro/obs-source-record/releases/download/$version/$archive" "$archive"
asset 8177f97513213526df2cf6184d8ff986c675afb514d4e68a404010521b880643 \
    "https://raw.githubusercontent.com/exeldro/obs-source-record/$version/LICENSE" LICENSE-Source-Record
[[ $mode != --prepare ]] || exit 0

tar -xzf "$cache/$archive" -C "$work" source-record/bin/64bit/source-record.so source-record/data
# Use the same multiarch module and resource directories as Ubuntu's plugins.
install -Dm644 "$work/source-record/bin/64bit/source-record.so" \
    "$1/usr/lib/x86_64-linux-gnu/obs-plugins/source-record.so"
data="$1/usr/share/obs/obs-plugins/source-record"
install -Dm644 "$work/source-record/data/manifest.json" "$data/manifest.json"
install -Dm644 -t "$data/locale" "$work"/source-record/data/locale/*.ini
install -Dm644 "$cache/LICENSE-Source-Record" "$1/usr/share/doc/fancylinux-obs/copyright"
install -Dm644 "$project/live/obs-studio.json" "$1/usr/share/fancylinux/obs-studio.json"
install -Dm644 "$project/live/obs-projects.lua" "$1/usr/share/fancylinux/obs-projects.lua"
