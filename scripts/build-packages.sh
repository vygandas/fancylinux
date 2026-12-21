#!/usr/bin/env bash
# Build locally installable packages. No root, chroot or network access.
set -euo pipefail
umask 022
export LC_ALL=C TZ=UTC
# A fixed epoch also keeps the unchanged model/SDK packages byte-identical.
export SOURCE_DATE_EPOCH=1767225600
project=$(cd "$(dirname "$0")/.." && pwd)
version=${2-0.1.0~dev8}
if [[ $# -lt 1 || $# -gt 2 || -z "$1" || ! "$version" =~ ^[0-9][a-zA-Z0-9.~+-]*$ ]]; then
    echo "Usage: $0 OUTPUT_DIRECTORY [VERSION]" >&2
    exit 1
fi
[[ $(id -u) != 0 ]] || { echo "Run the package build as a regular user." >&2; exit 1; }
dpkg --validate-version "$version"
mkdir -p -- "$1"
output=$(cd -- "$1" && pwd -P)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
mkdir debs
bash "$project/scripts/prepare-assistant.sh" --check
bash "$project/scripts/stage-desktop.sh" --assistant

# The live-only overlay replaces a few Kubuntu files. Installed packages must
# instead coexist with Kubuntu and stay clear of administrator-owned paths.
rm layer/usr/libexec/start-kubuntu-live-env \
   layer/usr/share/dbus-1/services/org.kde.dolphin.FileManager1.service
mkdir -p layer/usr/libexec/fancylinux
mv layer/usr/local/bin/dolphin layer/usr/libexec/fancylinux/dolphin
rmdir layer/usr/local/bin layer/usr/local
sed -i 's|/usr/local/bin/dolphin|/usr/libexec/fancylinux/dolphin|g' \
    layer/usr/lib/systemd/user/plasma-dolphin.service.d/fancylinux.conf \
    layer/usr/share/fancylinux/desktop.py
sed -i 's|command = \["dolphin", folder\]|command = ["/usr/libexec/fancylinux/dolphin", folder]|' \
    layer/usr/share/fancylinux/welcome.py
themes=layer/usr/share/plasma/look-and-feel
mv "$themes/org.kubuntu.desktop" "$themes/org.fancylinux.desktop"

move_to() {
    local package=$1 path
    shift
    for path in "$@"; do
        mkdir -p "$package/$(dirname "$path")"
        mv "layer/$path" "$package/$path"
    done
}
share=usr/share/fancylinux
move_to sdk "$share/sdk"
move_to model "$share/assistant/"{model.gguf,LICENSE-Qwen3}
move_to harness "$share/assistant" "$share/"{control.py,routine.py,Harness.qml} \
    "$share/"{chat.py,profiles.py,local_models.py,agent_runtime.py,ChatPane.qml,AgentsPane.qml,ModelsPane.qml} \
    "$share/"{routing.py,research_query.py,research.py,research_browser.py,Research.qml,desktop.py,desktop_session.py} \
    usr/share/applications/org.fancylinux.Harness.desktop etc/xdg/autostart/org.fancylinux.Harness.desktop \
    usr/lib/systemd/user/fancy-routine.{service,timer} usr/lib/systemd/user/timers.target.wants/fancy-routine.timer
mv layer desktop
if [[ -f "$project/scripts/stage-preview.sh" ]]; then
    bash "$project/scripts/stage-preview.sh" "$work/desktop" "$version"
fi
if [[ -f "$project/scripts/stage-gpu.sh" ]]; then
    bash "$project/scripts/stage-gpu.sh" "$work/harness"
fi
mkdir obs
bash "$project/scripts/stage-obs.sh" "$work/obs"

build() {
    local package=$1 release=$2 dependencies=$3 description=$4 size
    (
        cd "$package"
        # Normalize mtimes, including those from the wheels and symlinks.
        find . -exec touch -h -d "@$SOURCE_DATE_EPOCH" {} +
        size=$(du -ks --apparent-size . | cut -f1)
        mkdir DEBIAN
        cat > DEBIAN/control <<EOF
Package: fancylinux-$package
Version: $release
Architecture: amd64
Section: misc
Priority: optional
Maintainer: FancyLinux Developers <developers@fancylinux.invalid>
Installed-Size: $size
Depends: $dependencies
Description: $description
EOF
        find . -path ./DEBIAN -prune -o -type f -printf '%P\0' | sort -z | xargs -0 md5sum > DEBIAN/md5sums
        if [[ -d etc ]]; then
            find etc -type f -printf '/%p\n' | sort > DEBIAN/conffiles
        fi
        dpkg-deb --root-owner-group -Zzstd -z3 --build . ../debs/
    )
}

# Version the heavy payloads separately. Bump these when changing their
# inputs so users get regular Harness/UI upgrades without another model download.
build model 0.6-1 'libc6' 'Qwen3 0.6B Q8_0 local model and license'
build sdk 0.7.53-1 'python3 (>= 3.14), python3 (<< 3.15), libgcc-s1, libc6' \
    'Pinned Python runtime dependencies for Harness agent teams'
build obs "$version" 'obs-studio (>= 32.1), obs-plugins, obs-stroke-glow-shadow, obs-advanced-masks, libobs0t64, libc6' \
    'OBS Studio with Source Record, Advanced Masks, Stroke Glow Shadow and a sample scene'
build desktop "$version" 'plasma-desktop, plasma-workspace, dolphin, konsole, python3-apt, python3-pil, python3-pyqt6.qtquick, qml6-module-qt-labs-folderlistmodel, qml6-module-qtcore, qml6-module-qtquick-controls, libglib2.0-bin, btrfs-progs, util-linux' \
    'FancyLinux Plasma desktop, launcher and system tools'
# The pinned Kubuntu base ships NVK and NVIDIA firmware on both editions.
build harness "$version" "fancylinux-desktop (>= $version), fancylinux-sdk (= 0.7.53-1), fancylinux-model (= 0.6-1), qml6-module-qtwebengine, python3-dbus, python3-gi, gir1.2-gstreamer-1.0, gstreamer1.0-pipewire, gstreamer1.0-plugins-good, xdg-desktop-portal-kde, tesseract-ocr, tesseract-ocr-eng, libgomp1, libstdc++6, libssl3t64, libvulkan1, mesa-vulkan-drivers, linux-firmware-nvidia-graphics" \
    'Harness chat, offline inference, desktop control and routines'

# Allow identical artifacts to be reused, never silently replace a version.
for file in debs/*.deb; do
    dest="$output/${file##*/}"
    if [[ -e "$dest" || -L "$dest" ]]; then
        [[ -f "$dest" && ! -L "$dest" ]] && cmp "$file" "$dest" || {
            echo "Package changed. Bump its version or use a fresh output directory." >&2
            exit 1
        }
    fi
done
for file in debs/*.deb; do
    dest="$output/${file##*/}"
    if [[ ! -e "$dest" ]]; then
        ( set -C; cat "$file" > "$dest" )
    fi
    echo "$dest"
done
