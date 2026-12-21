#!/usr/bin/env bash
# Verify the extracted ISO against the stock package database. Never run app code.
set -euo pipefail
export LC_ALL=C
[[ $# == 2 && $EUID != 0 && -d $1 && -s $2 ]] || {
    echo 'Usage as a regular user: bash tests/smoke-artcraft.sh MEDIA_DIR STOCK_STATUS' >&2
    exit 1
}
project=$(cd "$(dirname "$0")/.." && pwd)
cmp "$project/scripts/artcraft.lock" "$1/artcraft.lock"
work=$(mktemp -d /tmp/fancy-artcraft.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
ln -s "$(realpath "$1")" "$work/media"
cp "$2" "$work/status"
cd "$work"
mkdir -p etc/{apt.conf.d,sources.list.d,preferences.d} state/lists/partial cache/archives/partial log
touch etc/main
export APT_CONFIG="$work/apt.conf"
cat > "$APT_CONFIG" <<EOF_APT
Dir::Etc "$work/etc";
Dir::Etc::parts "$work/etc/apt.conf.d";
Dir::Etc::main "$work/etc/main";
Dir::Etc::sourcelist "$work/etc/media.sources";
Dir::State "$work/state";
Dir::State::status "$work/status";
Dir::Cache "$work/cache";
Dir::Log "$work/log";
APT::Architecture "amd64";
Acquire::Languages "none";
APT::Update::Error-Mode "any";
EOF_APT
cat > etc/media.sources <<EOF_APT
Types: deb
URIs: file:$work/media
Suites: resolute
Components: main
Architectures: amd64
Signed-By: $work/media/fancylinux-archive-keyring.gpg
EOF_APT
requested=(fancylinux-harness fancylinux-obs fancylinux-artcraft)
if [[ -f media/workstation ]]; then requested+=(fancylinux-devtools); fi
[[ $(wc -l < media/artcraft.lock) == 19 && $(cut -d' ' -f1 media/artcraft.lock | sort -u | wc -l) == 19 ]] || {
    echo 'Expected Studio, Launcher and all 17 Craft apps.' >&2; exit 1
}
apt-get -qq update
apt-get --simulate --no-install-recommends --no-remove install "${requested[@]}" > plan
awk '/^Inst / {sub(/:amd64$/, "", $2); sub(/^\(/, "", $3); print $2 "=" $3}' plan > selected

expect_file() {
    grep -Fxq "$1" files || { echo "Missing or incorrect permissions in $deb: $1" >&2; exit 1; }
}
while read -r name version digest size url; do
    grep -Fx "$name=$version" selected || { echo "Missing from offline plan: $name=$version" >&2; exit 1; }
    deb="media/pool/artcraft/${url##*/}"
    [[ -f $deb && ! -L $deb && $(stat -c %s "$deb") == "$size" ]] || {
        echo "Missing or unexpected file size: $deb" >&2; exit 1
    }
    printf '%s  %s\n' "$digest" "$deb" | sha256sum --check --quiet
    # Stream one listing at a time instead of unpacking another 4.4 GiB.
    dpkg-deb --contents "$deb" | awk '$1 ~ /^-/ && $3 > 0 {
        sub(/^\.\//, "", $6); print substr($1, 8, 3), $6
    }' > files
    bin=$name
    desktop=ai.storyteller.$name
    case $name in
        art-craft) bin=artcraft; desktop=ArtCraft ;;
        artcraft-launcher) expect_file 'r-x usr/bin/craft-ai-mcp' ;;
        *) expect_file "r-x usr/bin/$name-cli" ;;
    esac
    expect_file "r-x usr/bin/$bin"
    expect_file "r-- usr/share/applications/$desktop.desktop"
done < media/artcraft.lock
echo 'PASS: signed offline install plan, checksums and desktop entries for all 19 ArtCraft packages'
