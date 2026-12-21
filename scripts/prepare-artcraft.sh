#!/usr/bin/env bash
# Download only in --prepare mode. The ISO and local upgrades use the same pins.
set -euo pipefail
export LC_ALL=C SOURCE_DATE_EPOCH=1767225600
umask 022
fail() { echo "$*" >&2; exit 1; }
project=$(cd "$(dirname "$0")/.." && pwd -P)
cache="$project/.local/artcraft"
lock="$project/scripts/artcraft.lock"
mode=${1-}
[[ $EUID != 0 ]] || fail "Prepare ArtCraft as a regular user."
case "$mode:$#" in
    --prepare:1) mkdir -p "$cache" ;;
    --check:1) ;;
    --stage:2) dest=$2; mkdir -- "$dest" ;;
    *) fail "Usage: $0 --prepare | --check | --stage NEW_DIRECTORY" ;;
esac
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

asset() {
    local digest=$1 url=$2 path=$3
    if [[ $mode == --prepare && ! -e $path && ! -L $path ]]; then
        curl --disable -fsSL --retry 3 --connect-timeout 30 --proto '=https' \
            --proto-redir '=https' "$url" -o "$work/download"
        echo "$digest  $work/download" | sha256sum --check --quiet
        mv -nT "$work/download" "$path"
        [[ ! -e $work/download ]] || fail "Cache changed during preparation."
    fi
    [[ -f $path && ! -L $path ]] || fail "Missing $path. Run make prepare-artcraft first."
    echo "$digest  $path" | sha256sum --check --quiet
}

# Upstream ships license files in every package except Studio.
studio=https://raw.githubusercontent.com/storytold/artcraft/artcraft-v0.41.1
asset f35bd05c87611fd20746f6c354cf4f2b2a415382421f8e021e438c472707f2ea "$studio/NOTICE" "$cache/NOTICE"
asset 8ce608753585920ec5b61e8f324b0b205ca345e663a92850f4ef0b4240c3f49c "$studio/LICENSE-MIT" "$cache/LICENSE-MIT"
asset 0d542e0c8804e39aa7f37eb00da5a762149dc682d7829451287e11b938e94594 "$studio/LICENSE-APACHE" "$cache/LICENSE-APACHE"

declare -A seen=()
depends=()
while read -r name version digest size url; do
    file=${url##*/}
    [[ $name =~ ^[a-z][a-z0-9-]+$ && $version =~ ^[0-9][0-9.-]*$ &&
       $digest =~ ^[a-f0-9]{64}$ && $size =~ ^[1-9][0-9]*$ &&
       $url =~ ^https://github\.com/storytold/[a-z0-9-]+/releases/download/[a-z0-9.-]+/[a-z0-9.-]+-linux-x86_64\.deb$ ]] ||
        fail "Invalid ArtCraft lock entry: $name"
    [[ ! -v seen[$name] ]] || fail "Duplicate ArtCraft package: $name"
    seen[$name]=1
    deb="$cache/$file"
    asset "$digest" "$url" "$deb"
    [[ $(stat -c %s "$deb") == "$size" && $(dpkg-deb -f "$deb" Package) == "$name" &&
       $(dpkg-deb -f "$deb" Version) == "$version" && $(dpkg-deb -f "$deb" Architecture) == amd64 ]] ||
        fail "Unexpected package identity or size: $file"
    depends+=("$name (>= $version)")
    if [[ $mode == --stage ]]; then
        cp -- "$deb" "$dest/"
        echo "$digest  $dest/$file" | sha256sum --check --quiet
    fi
    echo "Verified $name $version"
done < "$lock"
[[ ${#seen[@]} == 19 && -v seen[art-craft] && -v seen[artcraft-launcher] ]] || fail "Incomplete ArtCraft catalog."
[[ $mode == --stage ]] || exit 0

# A single APT request pulls the whole suite onto the installed disk. Allow
# subsequent updates from the vendor without replacing its packages or files.
root="$work/meta"
doc="$root/usr/share/doc/fancylinux-artcraft"
install -Dm644 -t "$doc" "$lock" "$cache"/{NOTICE,LICENSE-MIT,LICENSE-APACHE}
mkdir "$root/DEBIAN"
cat > "$root/DEBIAN/control" <<CONTROL
Package: fancylinux-artcraft
Version: 2026.12.21-1
Architecture: amd64
Section: graphics
Priority: optional
Maintainer: FancyLinux Developers <developers@fancylinux.invalid>
Depends: $(IFS=,; echo "${depends[*]}")
Description: ArtCraft Studio, Launcher and the complete Craft app collection
CONTROL
dpkg-deb --root-owner-group --build "$root" "$dest/"
