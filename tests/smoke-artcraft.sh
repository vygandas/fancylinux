#!/usr/bin/env bash
# Verify the extracted ISO against the stock package database. Never run app code.
set -euo pipefail
export LC_ALL=C
[[ $# == 2 && $EUID != 0 && -d $1 && -s $2 ]] || {
    echo 'Usage as a regular user: bash tests/smoke-artcraft.sh MEDIA_DIR STOCK_STATUS' >&2
    exit 1
}
project=$(cd "$(dirname "$0")/.." && pwd)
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
requested=(fancylinux-harness fancylinux-obs libwebkit2gtk-4.1-0)
if [[ -f media/workstation ]]; then requested+=(fancylinux-devtools); fi
apt-get -qq update
apt-get -s --no-install-recommends --no-remove install "${requested[@]}" > plan
grep -E '^Inst libwebkit2gtk-4\.1-0(:amd64)? ' plan
[[ ! -e media/pool/artcraft && ! -e media/artcraft.lock ]]
dpkg-deb -x media/pool/main/fancylinux-desktop_*_amd64.deb root
src="$project/live/artcraft"
dir="$work/root/usr/share/fancylinux/artcraft"
for file in packages.txt artcraft.gpg artcraft.sources; do cmp "$src/$file" "$dir/$file"; done
cmp "$src/InstallArtCraft.desktop" root/usr/share/applications/InstallArtCraft.desktop
cmp "$src/fancy-install-artcraft" root/usr/bin/fancy-install-artcraft
test -x root/usr/bin/fancy-install-artcraft
mapfile -t apps < "$dir/packages.txt"
[[ ${#apps[@]} == 19 ]]
for app in "${apps[@]}"; do
    if grep -Fxq "Package: $app" media/dists/resolute/main/binary-amd64/Packages; then
        echo "Unexpected vendor package on the ISO: $app" >&2
        exit 1
    fi
done
echo 'PASS: offline install plan, ArtCraft setup and WebKit runtime, no bundled ArtCraft apps'

# Only CI opts into the live feed. Never install vendor code on the builder.
if [[ ${FANCY_CHECK_ARTCRAFT_FEED:-0} == 1 ]]; then
    sed "s@/usr/share/fancylinux/artcraft/@$dir/@" "$dir/artcraft.sources" > etc/sources.list.d/artcraft.sources
    apt-get -qq update
    apt-get -s --no-install-recommends --no-remove install "${requested[@]}" "${apps[@]}" > online
    for app in "${apps[@]}"; do grep -E "^Inst $app(:amd64)? " online; done
    echo 'PASS: signed upstream APT feed resolves all 19 apps with this edition'
fi
