#!/usr/bin/env bash
# Build a USB-capable live installer as an ordinary user. No device writes.
set -euo pipefail
umask 022
export LC_ALL=C
project=$(cd "$(dirname "$0")/.." && pwd)
version=${1-0.1.0~dev8}
workstation=${FANCY_WORKSTATION:-0}
[[ $workstation == 0 || $workstation == 1 ]] || exit 1
[[ $# -le 1 && "$version" =~ ^[0-9][a-zA-Z0-9.~+-]*$ && $(id -u) != 0 ]] || {
    echo 'Usage as a regular user: bash scripts/build-installer.sh [VERSION]' >&2
    exit 1
}
dir="$project/.local/iso"
input="$dir/kubuntu-26.04.1-desktop-amd64.iso"
base_sha=831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8
name="FancyLinux-$version.iso"
out="$dir/$name"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
mkdir -p "$cache"
for suffix in '' .part .sha256; do
    [[ ! -e "$out$suffix" && ! -L "$out$suffix" ]] || { echo "Choose a new version. $out$suffix exists." >&2; exit 1; }
done
[[ -f "$input" ]] || { echo "Expected $input" >&2; exit 1; }
if ! command -v xorriso >/dev/null && [[ -x "$cache/tools/usr/bin/xorriso" ]]; then
    export PATH="$cache/tools/usr/bin:$PATH"
    export LD_LIBRARY_PATH="$cache/tools/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
fi
for tool in xorriso mksquashfs unsquashfs python3 gpgv apt-ftparchive; do
    command -v "$tool" >/dev/null || { echo "Missing $tool" >&2; exit 1; }
done
work=$(mktemp -d "$cache/installer.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
cd "$work"
echo "Checking Kubuntu 26.04.1 amd64"
cp "$input" base.iso
printf '%s  base.iso\n' "$base_sha" | sha256sum --check
xorriso -report_about WARNING -osirrox on -indev base.iso \
    -extract /md5sum.txt stock-checksums \
    -extract /casper/filesystem.squashfs stock.squashfs \
    -extract /boot/grub/grub.cfg stock-grub.cfg \
    -extract /boot/grub/loopback.cfg stock-loopback.cfg

bash "$project/scripts/build-packages.sh" "$work/debs" "$version"
if [[ $workstation == 1 ]]; then
    bash "$project/scripts/build-devtools.sh" "$work/debs" "$version"
fi
FANCY_INSTALL_MEDIA=1 FANCY_WORKSTATION="$workstation" FANCY_BASE="$work/stock.squashfs" \
    bash "$project/scripts/build-repo.sh" "$work/debs" "$work/fancylinux"
install -m 0644 "$project/scripts/install-media-packages.sh" fancylinux/
if [[ $workstation == 1 ]]; then
    # Calamares installs the workstation tools from the signed pool. Keep
    # them out of the volatile live session and avoid a second copy on USB.
    printf '%s\n' "$version" > fancylinux/workstation
fi
mkdir -p layer casper boot/grub
for deb in debs/fancylinux-{desktop,harness,model,sdk}_*.deb; do dpkg-deb -x "$deb" layer; done
install -Dm755 "$project/live/start-session.sh" layer/usr/libexec/start-kubuntu-live-env
rm layer/etc/xdg/autostart/org.fancylinux.Harness.desktop
python3 "$project/scripts/configure-installer.py" stock.squashfs "$version"
unsquashfs -cat stock.squashfs var/lib/dpkg/status > base.status
# Release intermediate copies before assembling the multi-gigabyte ISO.
rm -rf -- stock.squashfs debs
layer=casper/filesystem.fancy.squashfs
mksquashfs layer "$layer" -noappend -all-root -no-xattrs -quiet -no-progress -processors 6 -comp zstd
unsquashfs -cat "$layer" etc/calamares/settings.conf | cmp - layer/etc/calamares/settings.conf
rm -rf -- layer

# Keep upstream's signed EFI boot files, BIOS entry and safe graphics mode.
for config in grub.cfg loopback.cfg; do
    sed -e 's/^set timeout=.*/set timeout=6/' \
        -e '/^menuentry "OEM install/,/^}/d' \
        -e 's/Try or Install Kubuntu/Try or Install FancyLinux Developer Preview/' \
        -e 's/Kubuntu (safe graphics)/FancyLinux (safe graphics)/' \
        -e 's|/casper/vmlinuz |/casper/vmlinuz layerfs-path=filesystem.fancy.squashfs |' \
        "stock-$config" > "boot/grub/$config"
    grep -q 'layerfs-path=filesystem.fancy.squashfs' "boot/grub/$config"
done
grep -vE '  \./boot/grub/(grub|loopback)\.cfg$' stock-checksums > md5sum.txt
md5sum ./boot/grub/{grub,loopback}.cfg "./$layer" >> md5sum.txt
find ./fancylinux -type f -print0 | sort -z | xargs -0 md5sum >> md5sum.txt
echo "Assembling $name"
xorriso -report_about WARNING -indev base.iso -outdev "$name" \
    -map "$layer" "/$layer" \
    -map fancylinux /fancylinux \
    -map boot/grub/grub.cfg /boot/grub/grub.cfg \
    -map boot/grub/loopback.cfg /boot/grub/loopback.cfg \
    -map md5sum.txt /md5sum.txt \
    -boot_image any replay -commit -end
rm -- base.iso

# Re-open the image, check hybrid boot structures and all new content.
xorriso -report_about WARNING -osirrox on -indev "$name" \
    -report_el_torito plain -report_system_area plain \
    -extract "/$layer" check.squashfs -extract /fancylinux check-archive \
    -extract /boot/grub/grub.cfg check.cfg -extract /boot/grub/loopback.cfg check-loopback.cfg \
    -extract /md5sum.txt check-md5 > boot-report
grep -E 'El Torito boot img .*BIOS +y' boot-report
grep -E 'El Torito boot img .*UEFI +y' boot-report
grep -E 'System area summary: .*grub2-mbr .*GPT' boot-report
grep -E 'GPT type GUID .*28732ac11ff8d211ba4b00a0c93ec93b' boot-report
cmp "$layer" check.squashfs
cmp boot/grub/grub.cfg check.cfg
cmp boot/grub/loopback.cfg check-loopback.cfg
cmp md5sum.txt check-md5
diff -qr fancylinux check-archive
gpgv --keyring "$work/check-archive/fancylinux-archive-keyring.gpg" check-archive/dists/resolute/InRelease
# Both editions ship the tray widget in the live session and in the
# desktop package that Calamares installs. Check the files from the ISO.
banners=usr/share/plasma/plasmoids/org.fancylinux.notifications
dpkg-deb -x check-archive/pool/main/fancylinux-desktop_*_amd64.deb check-desktop
for file in metadata.json contents/ui/{main.qml,Banners.qml,banner.svg}; do
    cmp "$project/live/notifications/$file" "check-desktop/$banners/$file"
    unsquashfs -processors 1 -cat check.squashfs "$banners/$file" | cmp - "$project/live/notifications/$file"
done
echo "Verified FancyLinux Banners in the live session and desktop package"
bash "$project/tests/smoke-artcraft.sh" "$work/check-archive" "$work/base.status"
sha256sum "$name" > digest
mv -nT "$name" "$out.part"
[[ ! -e "$name" ]]
mv -nT "$out.part" "$out"
[[ ! -e "$out.part" ]]
( cd "$dir"; sha256sum --check "$work/digest" )
( set -C; cat digest > "$out.sha256" )
echo "$out"
