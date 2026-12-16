#!/usr/bin/env bash
# Internal step run inside fakeroot, in a fresh private staging directory.
set -euo pipefail
[[ -n ${FAKEROOTKEY:-} && $# == 3 && -d layer/usr/share/fancylinux && ! -e root && ! -e system.ext4 ]] ||
    { echo 'Use scripts/build-installed.sh' >&2; exit 1; }
base=$1
root_id=$2
esp_id=$3
unsquashfs -processors 6 -no-progress -quiet -d root "$base"
cp -a layer/. root/
cd root
[[ -s boot/vmlinuz && -s boot/initrd.img && -f usr/libexec/start-kubuntu-live-env ]]

# The DVD initrd defaults to Casper. Select normal disk boot explicitly.
cat > boot/grub/grub.cfg <<EOF
set timeout=1
set default=0
menuentry 'FancyLinux' {
    search --no-floppy --fs-uuid --set=root $root_id
    linux /boot/vmlinuz boot=local root=UUID=$root_id ro quiet
    initrd /boot/initrd.img
}
EOF
echo 'GRUB_CMDLINE_LINUX="boot=local"' > etc/default/grub.d/fancylinux.cfg
mkdir -p boot/efi
cat > etc/fstab <<EOF
UUID=$root_id / ext4 defaults,errors=remount-ro 0 1
PARTUUID=$esp_id /boot/efi vfat umask=0077 0 2
EOF
rm -f etc/systemd/system/final.target.wants/casper.service \
      etc/systemd/system/multi-user.target.wants/casper-md5check.service \
      etc/apt/sources.list.d/cdrom.sources \
      usr/share/applications/{kubuntu-calamares,calamares-launch-oem,calamares}.desktop \
      usr/share/wayland-sessions/kubuntu-live-environment.desktop
echo fancylinux > etc/hostname
printf '127.0.0.1 localhost\n127.0.1.1 fancylinux\n::1 localhost ip6-localhost\n' > etc/hosts
# systemd fills the empty, read-only template on the VM's first boot.
[[ -f etc/machine-id && ! -s etc/machine-id ]]
ln -sfn ../usr/share/zoneinfo/Europe/Vilnius etc/localtime

# Disposable VM profile only. No password, root access or sudo membership.
if grep -qE '^(fancy:|[^:]+:[^:]*:1000:)' etc/passwd etc/group; then
    echo 'Unexpected user or group in the base' >&2; exit 1
fi
echo 'fancy:x:1000:1000:FancyLinux:/home/fancy:/bin/bash' >> etc/passwd
echo 'fancy:x:1000:' >> etc/group
echo "fancy:!:$(( $(date +%s) / 86400 )):0:99999:7:::" >> etc/shadow
echo 'fancy:!::' >> etc/gshadow
mkdir -p home/fancy/{Documents,.config}
cp -a etc/skel/. home/fancy/
printf '[Daemon]\nAutolock=false\nLockOnResume=false\n' > home/fancy/.config/kscreenlockerrc
chmod 700 home/fancy
chown -hR 1000:1000 home/fancy
cat > etc/sddm.conf.d/90-fancylinux.conf <<'EOF'
[Autologin]
User=fancy
Session=fancylinux.desktop
Relogin=false
EOF
mv usr/libexec/start-kubuntu-live-env usr/libexec/fancylinux-session
cat > usr/share/wayland-sessions/fancylinux.desktop <<'EOF'
[Desktop Entry]
Name=FancyLinux
Type=Application
DesktopNames=KDE
Exec=/usr/lib/x86_64-linux-gnu/libexec/plasma-dbus-run-session-if-needed /usr/libexec/fancylinux-session
EOF
cd ..
mke2fs -q -t ext4 -F -m 1 -U "$root_id" -L FancyLinux -d root system.ext4 "$((20480 - 130))M"
