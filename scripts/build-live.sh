#!/usr/bin/env bash
# Build the optical-only FancyLinux test image without root, loop mounts or a chroot.
set -euo pipefail
umask 022
project=$(cd "$(dirname "$0")/.." && pwd)
input="$project/.local/iso/kubuntu-26.04.1-desktop-amd64.iso"
variant="${1:-FancyLinux-Desktop}"
if [[ $# -gt 2 || ( $# -eq 2 && $2 != --assistant ) ]]; then
    echo "Usage: $0 [image-name [--assistant]]" >&2
    exit 1
fi
assistant=${2:-}
[[ "$variant" =~ ^[A-Za-z0-9_-]+$ ]] || { echo "Invalid build name" >&2; exit 1; }
output="$project/.local/iso/$variant.iso"
sha256=831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
mkdir -p "$cache"
if ! command -v xorriso >/dev/null && [[ -x "$cache/tools/usr/bin/xorriso" ]]; then
    export PATH="$cache/tools/usr/bin:$PATH"
    export LD_LIBRARY_PATH="$cache/tools/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
for tool in xorriso mksquashfs unsquashfs; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
[[ ! -e "$output" ]] || { echo "Output already exists. Keep it separate from an attached VM before rebuilding." >&2; exit 1; }
[[ -f "$input" ]] || { echo "Expected $input" >&2; exit 1; }
if [[ $assistant == --assistant ]]; then
    bash "$project/scripts/prepare-assistant.sh" --check
fi
work=$(mktemp -d "$cache/build.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"

# Stage on the Linux filesystem for large sequential reads and correct file modes.
echo "Checking Kubuntu 26.04.1 amd64"
cp "$input" base.iso
printf '%s  base.iso\n' "$sha256" | sha256sum --check
xorriso -report_about WARNING -osirrox on -indev base.iso \
    -extract /md5sum.txt stock-checksums \
    -extract /boot/grub/grub.cfg stock-grub.cfg \
    -extract /boot/grub/loopback.cfg stock-loopback.cfg

# Casper mounts filesystem.squashfs first and our small, read-only layer above it.
share=layer/usr/share
mkdir -p "$share"/{fancylinux/{icons,wallpapers},applications,kglobalaccel,plasma/plasmoids} layer/etc/xdg/autostart
install -m 0644 "$project/live/"{welcome.py,fancy-welcome.qml,glass.py,Frost.qml} "$share/fancylinux/"
install -m 0644 "$project/live/"{inference.py,notes.py,summary.py,note_browser.py,NotePane.qml,NotePicker.qml} "$share/fancylinux/"
if [[ $assistant == --assistant ]]; then
    payload="$project/.local/assistant"
    dest="$share/fancylinux/assistant"
    mkdir -p "$dest/runner"
    install -m 0644 "$payload"/{model.gguf,LICENSE-Qwen3} "$project/live/Studio handoff.md" "$dest/"
    install -m 0644 "$payload"/runner/{LICENSE,*.so,*.so.1} "$dest/runner/"
    install -m 0755 "$payload/runner/llama-completion" "$dest/runner/"
fi
install -m 0644 "$project/live/"{dolphin.qss,kwinrulesrc} "$share/fancylinux/"
install -Dm755 "$project/live/dolphin.sh" layer/usr/local/bin/dolphin
# Keep the same program and arguments when FileManager1 starts Dolphin.
install -Dm644 "$project/live/dolphin.conf" layer/usr/lib/systemd/user/plasma-dolphin.service.d/fancylinux.conf
install -Dm644 "$project/live/org.kde.dolphin.FileManager1.service" "$share/dbus-1/services/org.kde.dolphin.FileManager1.service"
install -m 0644 "$project/artwork/icons/"*.svg "$share/fancylinux/icons/"
install -m 0644 "$project/artwork/wallpapers/"*.jpg "$share/fancylinux/wallpapers/"
install -m 0644 "$project/live/"org.fancylinux.*.desktop "$share/applications/"
install -m 0644 "$project/live/org.fancylinux.Launcher.desktop" "$share/kglobalaccel/"
install -m 0644 "$project/live/org.fancylinux.Launcher.desktop" layer/etc/xdg/autostart/
install -Dm644 "$project/live/layout.js" \
    "$share/plasma/look-and-feel/org.kubuntu.desktop/contents/layouts/org.kde.plasma.desktop-layout.js"
cp -R "$project/live/menu" "$share/plasma/plasmoids/org.fancylinux.menu"
cp -R "$project/live/dock" "$share/plasma/plasmoids/org.fancylinux.dock"
install -m 0644 "$project/live/Frost.qml" "$share/plasma/plasmoids/org.fancylinux.dock/contents/ui/"
mkdir -p "$share/kwin/decorations" "$share/konsole" "$share/icons/FancyDusk/places/64"
cp -R "$project/live/window" "$share/kwin/decorations/org.fancylinux.dusk"
install -Dm644 "$project/live/FancyDusk.colors" "$share/color-schemes/FancyDusk.colors"
install -m 0644 "$project/live/konsole/"FancyLinux.{profile,colorscheme,bash} "$share/konsole/"
install -m 0644 "$project/live/konsole/konsolerc" "$share/fancylinux/"
install -m 0644 "$project/artwork/places/index.theme" "$share/icons/FancyDusk/"
install -m 0644 "$project/artwork/places/"*.svg "$share/icons/FancyDusk/places/64/"
ln -s ../icons/FancyDusk/places/64 "$share/fancylinux/places"
ln -s folder-download.svg "$share/icons/FancyDusk/places/64/folder-downloads.svg"
# Keep a little space between the small Places glyphs and their labels.
small="$share/icons/FancyDusk/places/22"
mkdir -p "$small"
for icon in "$project/artwork/places/"*.svg; do
    sed -e 's|</defs>|</defs><g transform="translate(2 5) scale(0.84)">|' \
        -e 's|</svg>|</g></svg>|' "$icon" > "$small/$(basename "$icon")"
done
ln -s folder-download.svg "$small/folder-downloads.svg"
# The Kubuntu live session normally shows an install prompt before Plasma.
# Go directly to the running desktop for this diskless test.
install -Dm755 "$project/live/start-session.sh" layer/usr/libexec/start-kubuntu-live-env
mkdir -p casper boot/grub
layer=casper/filesystem.fancy.squashfs
mksquashfs layer "$layer" -noappend -all-root -no-xattrs -quiet -no-progress -processors 6
unsquashfs -cat "$layer" usr/share/fancylinux/fancy-welcome.qml | cmp - "$project/live/fancy-welcome.qml"

# Keep Kubuntu's graphics options and bootloaders. Drop the OEM installer entry.
for config in grub.cfg loopback.cfg; do
    sed -e 's/^set timeout=.*/set timeout=3/' \
        -e '/^menuentry "OEM install/,/^}/d' \
        -e 's/Try or Install Kubuntu/FancyLinux Desktop (Kubuntu live session)/' \
        -e 's|/casper/vmlinuz |/casper/vmlinuz layerfs-path=filesystem.fancy.squashfs |' \
        "stock-$config" > "boot/grub/$config"
    grep -q 'layerfs-path=filesystem.fancy.squashfs' "boot/grub/$config"
done
grep -vE '  \./boot/grub/(grub|loopback)\.cfg$' stock-checksums > md5sum.txt
md5sum ./boot/grub/{grub,loopback}.cfg "./$layer" >> md5sum.txt
echo "Assembling the live ISO"
xorriso -report_about WARNING -indev base.iso -outdev live.iso \
    -map "$layer" "/$layer" \
    -map boot/grub/grub.cfg /boot/grub/grub.cfg \
    -map boot/grub/loopback.cfg /boot/grub/loopback.cfg \
    -map md5sum.txt /md5sum.txt \
    -boot_image any replay -commit -end
xorriso -report_about WARNING -osirrox on -indev live.iso -report_el_torito plain \
    -extract "/$layer" check.squashfs -extract /boot/grub/grub.cfg check.cfg
cmp "$layer" check.squashfs
cmp boot/grub/grub.cfg check.cfg
sha256sum live.iso | sed "s/  live.iso$/  $variant.iso/" > live.sha256
cp live.iso "$output.part"
mv "$output.part" "$output"
cp live.sha256 "$output.sha256"
echo "$output"
