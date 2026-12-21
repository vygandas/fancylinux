#!/usr/bin/env bash
# Only fixed local files are presented to the guest. No device or path arguments.
set -euo pipefail
umask 077
export LC_ALL=C
fail() { echo "$*" >&2; exit 1; }

session=
case "${1-}" in
    --boot)
        [[ $# == 2 && $2 =~ ^[A-Za-z0-9]{8}$ ]] || fail 'Use --boot with the eight-character preview ID.'
        session=$2 ;;
    *)
        version=${1-0.1.0~dev7}
        [[ $# -le 1 && $version =~ ^[0-9][a-zA-Z0-9.~+-]*$ ]] || fail 'Usage: preview-installer.sh [VERSION] | --boot SESSION'
        dpkg --validate-version "$version"
        image="FancyLinux-$version.iso" ;;
esac
[[ $EUID != 0 && $(uname -sm) == 'Linux x86_64' ]] || fail 'Use a regular account on amd64 Linux.'
cd -- "$(dirname "$0")/.."
[[ -d .local && ! -L .local && ! -L .local/previews ]] || fail 'Expected local build directories.'

if [[ -z $session ]]; then
    iso=".local/iso/$image"
    [[ ! -L .local/iso && -f $iso && ! -L $iso && -f $iso.sha256 && ! -L $iso.sha256 ]] ||
        fail 'Missing installer or checksum. Run make installer first.'
    # Compare one exact filename and digest. Never open paths from the checksum file.
    actual=$(cd .local/iso && sha256sum -- "$image")
    [[ $(<"$iso.sha256") == "$actual" ]] || fail 'Installer checksum mismatch.'
else
    dir=".local/previews/$session"
    [[ -d $dir && ! -L $dir && -O $dir && $(stat -c %a "$dir") == 700 ]] ||
        fail 'Expected a private preview directory owned by this user.'
fi

command -v qemu-system-x86_64 >/dev/null || fail 'Install qemu-system-x86 and qemu-system-gui.'
code=/usr/share/OVMF/OVMF_CODE_4M.fd
vars=/usr/share/OVMF/OVMF_VARS_4M.fd
[[ -f $code && -f $vars ]] || fail 'Install ovmf with the standard 4 MiB firmware pair.'
accel=(-accel kvm -cpu host)
if [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
    echo 'KVM is unavailable. CPU emulation will be slower.' >&2
    accel=(-accel tcg -cpu max)
fi

optical=()
if [[ -z $session ]]; then
    mkdir -p .local/previews
    dir=$(mktemp -d .local/previews/XXXXXXXX)
    session=${dir##*/}
    cp -- "$vars" "$dir/vars.fd"
    truncate -s 64G "$dir/system.raw"
    optical=(-drive "file=../../iso/$image,media=cdrom,format=raw,readonly=on" -boot order=d,menu=on -no-reboot)
    echo "Install only to the 64 GiB virtual disk. After guest shutdown or restart, run:"
    echo "  make boot SESSION=$session"
fi

# Use simple relative filenames even when the checkout path contains commas.
cd -- "$dir"
for file in system.raw vars.fd; do
    [[ -f $file && ! -L $file && -O $file && $(stat -c %h "$file") == 1 ]] ||
        fail "Expected an owned, unlinked regular preview file at $file."
done
[[ $(stat -c %s system.raw) == 68719476736 && $(stat -c %s vars.fd) == "$(stat -c %s "$vars")" ]] ||
    fail 'Unexpected preview disk or firmware size.'
exec qemu-system-x86_64 -name "FancyLinux $session" -no-user-config -nodefaults \
    -machine q35 "${accel[@]}" -m 8192 -smp 4 -display gtk -nic none -monitor none -serial none \
    -device virtio-vga -device qemu-xhci -device usb-tablet -device usb-kbd \
    -drive "if=pflash,unit=0,format=raw,readonly=on,file=$code" \
    -drive if=pflash,unit=1,format=raw,file=vars.fd \
    -drive if=virtio,format=raw,file=system.raw "${optical[@]}"
