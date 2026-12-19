#!/usr/bin/env bash
# Stage only reviewed files from the checkout. Never read the build user's home.
set -euo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
root=${1:?package root}
[[ -d $root && $root != / ]]
src="$project/live/workstation"
install -Dm644 "$src/zshrc" "$root/etc/skel/.zshrc"
install -Dm644 "$src/kitty.conf" "$root/etc/skel/.config/kitty/kitty.conf"
install -Dm755 "$project/live/fancy-doctor" "$root/usr/bin/fancy-doctor"
install -Dm644 -t "$root/usr/share/fancylinux/workstation" "$src"/{packages,optional}.txt
mkdir -p "$root/usr/share/konsole"
sed -e 's|^Command=.*|Command=/usr/bin/zsh|' -e 's/^Name=.*/Name=FancyLinux Zsh/' \
    "$project/live/konsole/FancyLinux.profile" > "$root/usr/share/konsole/FancyLinuxZsh.profile"
