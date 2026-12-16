#!/usr/bin/env bash
# Explicit private downloads only. Never invoke dpkg --install, APT or app code.
set -euo pipefail
umask 077

usage() {
    echo "Usage: $0 [--check] {slack|discord|both} OUTPUT_DIRECTORY" >&2
    exit 2
}

check=0
if [[ ${1-} == --check ]]; then
    check=1
    shift
fi
[[ $# == 2 && -n "$2" ]] || usage
case "$1" in
    slack|discord|both) ;;
    *) usage ;;
esac
command -v dpkg-deb >/dev/null || { echo "Install the dpkg build tools first." >&2; exit 1; }
if [[ $check == 0 ]]; then mkdir -p -- "$2"; fi
cd -- "$2"

verify() {
    local file=$1 package=$2 version=$3 digest=$4
    printf '%s  %s\n' "$digest" "$file" | sha256sum --check --quiet
    [[ $(dpkg-deb --field "$file" Package) == "$package" &&
       $(dpkg-deb --field "$file" Version) == "$version" &&
       $(dpkg-deb --field "$file" Architecture) == amd64 ]] ||
        { echo "Package identity mismatch: $file" >&2; exit 1; }
}

fetch() (
    local package=$1 version=$2 digest=$3 url=$4 part
    local name="${package}_${version}_amd64.deb"
    if [[ -e "$name" || -L "$name" ]]; then
        [[ -f "$name" && ! -L "$name" ]] || { echo "Expected a regular file: $name" >&2; exit 1; }
        verify "$name" "$package" "$version" "$digest"
    elif [[ $check == 1 ]]; then
        echo "Missing package: $name" >&2
        exit 1
    else
        part=$(mktemp ".$name.part.XXXXXXXX")
        trap 'rm -f -- "$part"' EXIT
        curl --disable --proto '=https' --fail --show-error --retry 3 \
            --max-filesize 120000000 --output "$part" "$url"
        verify "$part" "$package" "$version" "$digest"
        mv -nT -- "$part" "$name"
        [[ ! -e "$part" ]] || { echo "Destination appeared during download: $name" >&2; exit 1; }
        trap - EXIT
    fi
    echo "Verified $PWD/$name"
)

if [[ $1 == slack || $1 == both ]]; then
    fetch slack-desktop 4.53.304 \
        5a454a99a48f062bc54926a1e0316b5984846db43a0bb3c418d4427c5bf6d309 \
        'https://downloads.slack-edge.com/desktop-releases/linux/x64/4.53.304/slack-desktop-4.53.304-amd64.deb'
fi
if [[ $1 == discord || $1 == both ]]; then
    fetch discord 1.0.174 \
        be1690ce059aad06d765b3bbef77d45697e028a99cb0f77fbffce431cb129e90 \
        'https://stable.dl2.discordapp.net/distro/app/stable/linux/x64/1.0.174/Discord.deb'
fi
echo "Download verification complete. No software was installed."
