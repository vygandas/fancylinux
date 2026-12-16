"""Make live-only changes against the exact, verified Kubuntu base."""
from pathlib import Path
import subprocess
import sys


def stock(path):
    return subprocess.check_output(["unsquashfs", "-cat", sys.argv[1], path], text=True)


def edit(path, replacements):
    body = stock(path)
    for old, new in replacements:
        if body.count(old) != 1:
            raise ValueError(f"{path} expected one {old!r}")
        body = body.replace(old, new)
    write(path, body)


def write(path, body):
    target = Path("layer") / path
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(body, encoding="utf-8")


# Calamares unpacks the stock squashfs to disk. Install the same signed packages
# inside that target before users are created so /etc/skel applies once.
edit("etc/calamares/settings.conf", [
    ("instances:\n", """instances:
- id: fancylinux
  module: shellprocess
  config: shellprocess_fancylinux.conf
"""),
    ("  - luksbootkeyfile\n  - users\n", "  - luksbootkeyfile\n  - shellprocess@fancylinux\n  - users\n"),
])
write("etc/calamares/modules/shellprocess_fancylinux.conf", """---
dontChroot: false
timeout: 1800
script:
    - /bin/bash /cdrom/fancylinux/install-media-packages.sh
""")
edit("etc/calamares/modules/partition.conf", [
    ('defaultFileSystemType: "ext4"', 'defaultFileSystemType: "btrfs"'),
    # Calamares initially displays the first combo-box item even when
    # the proposed partition already uses defaultFileSystemType.
    ('availableFileSystemTypes: ["ext4","btrfs","xfs"]',
     'availableFileSystemTypes: ["btrfs","ext4","xfs"]'),
    ("showNotEncryptedBootMessage: false", "showNotEncryptedBootMessage: true"),
    ("initialSwapChoice: file", "initialSwapChoice: none"),
])
mount = "etc/calamares/modules/mount.conf"
body = stock(mount)
if "btrfsSubvolumes:" in body or "mountPoint: /cdrom" not in body:
    raise ValueError("Check upstream Calamares mount configuration")
write(mount, body + """
btrfsSubvolumes:
    - mountPoint: /
      subvolume: /@
    - mountPoint: /home
      subvolume: /@home
btrfsSwapSubvol: /@swap
""")
edit("etc/calamares/modules/welcome.conf", [
    ("requiredStorage:    8", "requiredStorage:    24"),
    ("requiredRam:        0.5", "requiredRam:        4"),
])
edit("etc/calamares/branding/kubuntu/branding.desc", [
    ("productName:         Kubuntu", "productName:         FancyLinux Developer Preview"),
    ("shortProductName:    Kubuntu", "shortProductName:    FancyLinux"),
    ("version:             26.04", 'version:             "' + sys.argv[2] + '"'),
    ("shortVersion:        questing", 'shortVersion:        "0.1"'),
    ("versionedName:       Kubuntu", "versionedName:       FancyLinux Developer Preview"),
    ("shortVersionedName:  Kubuntu 26.04", "shortVersionedName:  FancyLinux 0.1"),
])
write("usr/share/applications/kubuntu-calamares.desktop", """[Desktop Entry]
Type=Application
Name=Install FancyLinux
GenericName=System Installer
Exec=sudo /usr/bin/calamares-launch-normal
Icon=system-software-install
Terminal=false
StartupNotify=true
Categories=Qt;System;
""")
menu = Path("layer/usr/share/plasma/plasmoids/org.fancylinux.menu/contents/ui/main.qml")
item = '{ label: "FancyLinux", app: "org.fancylinux.Launcher" },'
if menu.read_text().count(item) != 1:
    raise ValueError("Live menu changed")
menu.write_text(menu.read_text().replace(item, item + '\n                { label: "Install", app: "kubuntu-calamares" },'))
