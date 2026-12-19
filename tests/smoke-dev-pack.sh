#!/usr/bin/env bash
# Offline integration check. Only mutate a disposable copy of the pack.
set -euo pipefail
export LC_ALL=C
project=$(cd "$(dirname "$0")/.." && pwd -P)
base=${1:-${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/filesystem.squashfs}
[[ $# -le 1 && -f $base && -d "$project/.local/dev-pack/debs" ]] ||
    { echo "Prepare the pack first, then run $0 [BASE_SQUASHFS]" >&2; exit 1; }
base=$(realpath -- "$base")
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work"/{scripts,bin,.local}
mkdir -p "$work/live/workstation"
cp "$project/live/workstation/packages.txt" "$work/live/workstation/"
cp "$project/scripts/prepare-dev-pack.sh" "$work/scripts/"
cp -R --reflink=auto "$project/.local/dev-pack" "$work/.local/"
printf '#!/bin/sh\nexit 95\n' > "$work/bin/curl"
chmod 0755 "$work/bin/curl"
export PATH="$work/bin:$PATH"
cd "$work/.local/dev-pack"
check() {
    bash "$work/scripts/prepare-dev-pack.sh" --check "$base" > "$work/result" 2>&1
}
reject() {
    if check; then echo "Accepted $1" >&2; exit 1; fi
    grep -E "$2" "$work/result" || { cat "$work/result"; exit 1; }
}
check || { cat "$work/result"; exit 1; }
tail -1 "$work/result"
grep -Fxq docker.io packages.txt
grep -Fxq git packages.txt
file=dists/resolute/InRelease
cp "$file" "$work/original"
sed -i 's/^Suite: resolute$/Suite: forged/' "$file"
reject 'modified signed index' 'BAD signature'
cp "$work/original" "$file"
touch debs/unexpected.deb
reject 'unexpected package' 'Unexpected file'
mv debs/unexpected.deb "$work/"
printf x >> debs/docker.io_*.deb
reject 'modified Docker package' 'FAILED'
sha256sum debs/*.deb > SHA256SUMS
reject 'modified package with a forged checksum list' 'differ'
echo 'PASS: offline dependency simulation and signed index, payload and file-list tamper checks'
