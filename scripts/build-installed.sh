#!/usr/bin/env bash
# Assemble a fresh UEFI virtual disk as a regular file, without mounts or sudo.
set -euo pipefail
umask 022
project=$(cd "$(dirname "$0")/.." && pwd)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
name=${1:-FancyLinux-Installed}
[[ $# -le 1 && "$name" =~ ^[a-zA-Z0-9][a-zA-Z0-9_-]*$ ]] || { echo "Usage: $0 [image-name]" >&2; exit 1; }
[[ $(id -u) != 0 ]] || { echo 'Run as a regular Linux user.' >&2; exit 1; }
export PATH="$cache/disk-tools/usr/bin:$cache/tools/usr/bin:$PATH"
export LD_LIBRARY_PATH="$cache/tools/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
for tool in mformat mmd mcopy sfdisk fakeroot mke2fs e2fsck debugfs uuidgen unsquashfs; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
mkdir -p "$cache" "$project/.local/iso"
output="$project/.local/iso/$name.raw"
for path in "$output" "$output.sha256" "$output.part"; do
    [[ ! -e "$path" && ! -L "$path" ]] || { echo "Refusing to overwrite $path" >&2; exit 1; }
done
bash "$project/scripts/prepare-assistant.sh" --check
work=$(mktemp -d "$cache/disk.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"

# This exact filesystem comes from the same Kubuntu 26.04.1 Desktop DVD
# used by build-live.sh. Never copy a running PC's filesystem into the guest.
base="$cache/filesystem.squashfs"
if [[ ! -f "$base" ]]; then
    iso="$project/.local/iso/kubuntu-26.04.1-desktop-amd64.iso"
    printf '%s  %s\n' 831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8 "$iso" | sha256sum --check
    base="$work/filesystem.squashfs"
    xorriso -report_about WARNING -osirrox on -indev "$iso" -extract /casper/filesystem.squashfs "$base"
fi
printf '%s  %s\n' a03245935d78ef2fe755d504e6a4000d14100193dd4724150d8bdf340d0d05f7 "$base" | sha256sum --check
echo 'Preparing FancyLinux desktop and offline model'
bash "$project/scripts/stage-desktop.sh" --assistant
root_id=$(uuidgen)
esp_id=$(uuidgen)
echo 'Installing Kubuntu and FancyLinux to a new ext4 filesystem'
fakeroot -- bash "$project/scripts/install-root.sh" "$base" "$root_id" "$esp_id"
e2fsck -fn system.ext4
debugfs -R 'stat /home/fancy' system.ext4 2>/dev/null | grep -E 'User: +1000 +Group: +1000'
debugfs -R 'stat /etc/shadow' system.ext4 2>/dev/null | grep -E 'User: +0 +Group: +42'

echo 'Setting up the EFI system partition'
truncate -s 128M efi.fat
mformat -i efi.fat -F -v FANCYBOOT ::
mmd -i efi.fat ::/EFI ::/EFI/BOOT ::/EFI/ubuntu
mcopy -i efi.fat root/usr/lib/grub/x86_64-efi-signed/grubx64.efi.signed ::/EFI/BOOT/BOOTX64.EFI
cat > efi.cfg <<EOF
search --no-floppy --fs-uuid --set=root $root_id
set prefix=(\$root)/boot/grub
configfile \$prefix/grub.cfg
EOF
for directory in BOOT ubuntu; do mcopy -i efi.fat efi.cfg "::/EFI/$directory/grub.cfg"; done

# 1 MiB alignment, 128 MiB ESP, ext4 up to 1 MiB before the backup GPT.
truncate -s 20G "$name.raw"
sfdisk --no-reread --no-tell-kernel "$name.raw" <<EOF
label: gpt
start=2048, size=262144, type=U, uuid=$esp_id, name="EFI System"
start=264192, size=$(((20480 - 130) * 2048)), type=L, name="FancyLinux"
EOF
dd if=efi.fat of="$name.raw" bs=1M seek=1 conv=sparse,notrunc status=none
dd if=system.ext4 of="$name.raw" bs=1M seek=129 conv=sparse,notrunc status=none
sfdisk --verify "$name.raw"
echo 'Writing virtual disk and checksum'
sha256sum "$name.raw" > build.sha256
cp --sparse=always "$name.raw" "$output.part"
mv -nT "$output.part" "$output"
[[ ! -e "$output.part" ]] || { echo "Output appeared during build" >&2; exit 1; }
(set -C; cat build.sha256 > "$output.sha256")
echo "$output"
