#!/usr/bin/env bash
# Called for the desktop package only. The installer creates its user afterwards.
set -euo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
root=${1:?package root}
theme="$root/usr/share/plasma/look-and-feel/org.fancylinux.desktop"
[[ "$root" != / && -s "$theme/contents/layouts/org.kde.plasma.desktop-layout.js" ]] || exit 1
cat > "$theme/metadata.json" <<EOF
{
  "KPackageStructure": "Plasma/LookAndFeel",
  "KPlugin": {
    "Id": "org.fancylinux.desktop",
    "Name": "FancyLinux",
    "Description": "FancyLinux desktop with the Dusk window theme and glass dock",
    "Version": "$2"
  }
}
EOF
cat > "$theme/contents/defaults" <<'EOF'
[kdeglobals][KDE]
widgetStyle=Breeze
[kdeglobals][General]
ColorScheme=FancyDusk
[kdeglobals][Icons]
Theme=FancyDusk
[plasmarc][Theme]
name=breeze-dark
[kwinrc][org.kde.kdecoration2]
library=org.kde.kwin.aurorae
theme=__aurorae__qml__org.fancylinux.dusk
ButtonsOnLeft=XIA
ButtonsOnRight=M
EOF

# This affects only newly created accounts. Do not copy machine-specific state,
# the live login account, disabled screen lock or the special live SDDM session.
config="$root/etc/skel/.config"
mkdir -p "$config/plasma-workspace/env"
cat > "$config/kdeglobals" <<'EOF'
[KDE]
LookAndFeelPackage=org.fancylinux.desktop
[General]
ColorScheme=FancyDusk
[Icons]
Theme=FancyDusk
EOF
cat > "$config/plasma-workspace/env/fancylinux.sh" <<'EOF'
if [ ! -e "${XDG_CONFIG_HOME:-$HOME/.config}/fancylinux-initialized" ] && [ -x /usr/libexec/fancylinux/defaults ]; then
    /usr/libexec/fancylinux/defaults --defaults
fi
EOF
install -Dm755 "$project/live/start-session.sh" "$root/usr/libexec/fancylinux/defaults"
install -Dm755 "$project/live/fancy-snapshot" "$root/usr/bin/fancy-snapshot"
install -Dm755 "$project/live/fancy-check" "$root/usr/bin/fancy-check"
install -Dm755 "$project/scripts/update-offline.sh" "$root/usr/bin/fancy-update-offline"
install -m 0644 "$project"/live/{updates.py,Updates.qml} "$root/usr/share/fancylinux/"
install -m 0644 "$project/live/org.fancylinux.Updates.desktop" "$root/usr/share/applications/"
menu="$root/usr/share/plasma/plasmoids/org.fancylinux.menu/contents/ui/main.qml"
sed -i '/label: "Settings"/i\                { label: "Updates", app: "org.fancylinux.Updates" },' "$menu"
grep -q 'org.fancylinux.Updates' "$menu"
printf '%s\n' "$2" > "$root/usr/share/fancylinux/version"

# Keep the scoped vendor key and the installer in the desktop package.
craft="$project/live/artcraft"
install -Dm755 "$craft/fancy-install-artcraft" "$root/usr/bin/fancy-install-artcraft"
install -Dm644 "$craft/InstallArtCraft.desktop" "$root/usr/share/applications/InstallArtCraft.desktop"
install -Dm644 -t "$root/usr/share/fancylinux/artcraft" "$craft"/{packages.txt,artcraft.sources,artcraft.gpg}
