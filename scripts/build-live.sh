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
bash "$project/scripts/stage-desktop.sh" "$assistant"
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
