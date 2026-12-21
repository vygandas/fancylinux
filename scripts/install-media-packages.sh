#!/usr/bin/env bash
# Calamares runs this inside the target via its shellprocess module.
# Never add a development archive key to the target's global trust store.
set -euo pipefail
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
root=/cdrom/fancylinux
[[ $(id -u) == 0 && -f "$root/dists/resolute/InRelease" && -f /etc/fstab &&
   -f /etc/apt/sources.list.d/cdrom.sources && ! -e /run/casper ]] || {
    echo 'Only run from Calamares in the Kubuntu target filesystem.' >&2
    exit 1
}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
chmod 0755 "$work"
mkdir -p "$work/lists/partial"
cat > "$work/installer.sources" <<EOF
Types: deb
URIs: file:$root
Suites: resolute
Components: main
Architectures: amd64
Signed-By: $root/fancylinux-archive-keyring.gpg
EOF
apt=(apt-get -o "Dir::Etc::sourcelist=$work/installer.sources" -o Dir::Etc::sourceparts=-
    -o "Dir::State::lists=$work/lists" -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache=
    -o Acquire::Languages=none -o APT::Update::Error-Mode=any)
"${apt[@]}" update
packages=(fancylinux-harness fancylinux-obs fancylinux-artcraft)
if [[ -f $root/workstation ]]; then packages+=(fancylinux-devtools); fi
"${apt[@]}" -y --no-install-recommends --no-remove install "${packages[@]}"
for pkg in desktop harness sdk model obs artcraft; do
    [[ $(dpkg-query -W -f='${Status}' "fancylinux-$pkg") == "install ok installed" ]]
done
# Check the actual installed applications, including Studio's distinct Debian name.
cmp "$root/artcraft.lock" /usr/share/doc/fancylinux-artcraft/artcraft.lock
while read -r name version _; do
    [[ $(dpkg-query -W -f='${db:Status-Status} ${Version}' "$name") == "installed $version" ]]
    if [[ $name == art-craft ]]; then
        test -x /usr/bin/artcraft
        test -s /usr/share/applications/ArtCraft.desktop
    else
        test -x "/usr/bin/$name"
        test -s "/usr/share/applications/ai.storyteller.$name.desktop"
    fi
done < "$root/artcraft.lock"
test -s /etc/skel/.config/kdeglobals
test -x /usr/bin/fancy-snapshot
test -x /usr/bin/fancy-check
test -x /usr/bin/fancy-gpu-test
test -x /usr/bin/obs
for module in advanced-masks stroke-glow-shadow source-record linux-pipewire linux-v4l2; do
    test -s "/usr/lib/x86_64-linux-gnu/obs-plugins/$module.so"
done
test -s /usr/share/fancylinux/obs-studio.json
test -s /usr/share/fancylinux/obs-projects.lua
test -s /usr/share/fancylinux/assistant/model.gguf
if [[ -f $root/workstation ]]; then
    test -x /usr/bin/kitty
    test -x /usr/bin/zsh
    test -s /etc/skel/.zshrc
    test -s /etc/skel/.config/kitty/kitty.conf
    test -x /usr/bin/docker
    test -x /usr/bin/git
    test -x /usr/bin/opencode
    test -x /usr/bin/fancy-code
    test -x /opt/fancylinux/toolchain/bin/node
    test -x /opt/fancylinux/toolchain/bin/pnpm
fi
