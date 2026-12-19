#!/usr/bin/env bash
# Per-user Kubuntu 26.04 install. All downloads are cached outside Git.
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -m) == x86_64 && $EUID != 0 && ${XDG_SESSION_TYPE:-} == wayland ]] ||
    { echo "Run from a regular user's Plasma Wayland session on amd64." >&2; exit 1; }
/usr/bin/python3 -c 'import sys; assert sys.version_info[:2] == (3, 14), "Requires Python 3.14"'
cache=.local/dictation
dest=$HOME/.local/share/fancylinux/dictation
vox=$HOME/.local/bin/voxtype
if [[ -e $vox && ! -f $dest/config.toml ]]; then
    echo "Existing Voxtype install at $vox. Refusing to replace it." >&2
    exit 1
fi
mkdir -p "$cache"
fetch() {
    local file=$cache/$1 hash=$2 url=$3
    if ! echo "$hash  $file" | sha256sum --check --status 2>/dev/null; then
        curl --fail --location --retry 3 --show-error --output "$file.part" "$url"
        echo "$hash  $file.part" | sha256sum --check
        mv "$file.part" "$file"
    fi
}
if grep -qw avx2 /proc/cpuinfo && grep -qw fma /proc/cpuinfo && grep -qw f16c /proc/cpuinfo; then
    binary=avx2
    fetch avx2 5f06d4236c01f43693db7b4a7e3827677d86d999b8080a1d2427688335e6702c \
        https://github.com/peteonrails/voxtype/releases/download/v1.3.2/voxtype-1.3.2-linux-x86_64-avx2
else
    binary=vox
    fetch vox 082adb127afce8a0da5bfcb2b94fde0f57e1366e9c475a59d5c1f9ae83abeebf \
        https://github.com/peteonrails/voxtype/releases/download/v1.3.2/voxtype-1.3.2-linux-x86_64-baseline
fi
fetch model a03779c86df3323075f5e796cb2ce5029f00ec8869eee3fdfb897afe36c6d002 \
    https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin
fetch wl.deb 20f0ff9480098bf55a7a76ae3a7b44773b6eb506a37728d03b4b26059592db5d \
    https://archive.ubuntu.com/ubuntu/pool/universe/w/wl-clipboard/wl-clipboard_2.2.1-2build1_amd64.deb
fetch ei.whl 96afc0cde45845c9b4be3673fdcd9e0c9d10c789efcbf34abcbab29aad41c5f8 \
    https://files.pythonhosted.org/packages/e2/2d/d1d33a83ccd6b00eeb6ed529e68b49073a06614d9b3662c8bcf00e5643bb/eitype-0.2.2-cp314-cp314-manylinux_2_28_x86_64.whl
fetch LICENSE-voxtype 31123c45b4ff9cb5fd9e01083350fea6ccaf14969013fd48e4c95fdf89e6eb4b \
    https://raw.githubusercontent.com/peteonrails/voxtype/v1.3.2/LICENSE
fetch LICENSE-whisper b5d65a59060e68c4ff940e1eddfa6f94b2d68fdf58ed7f4dd57721c997e35e9d \
    https://raw.githubusercontent.com/openai/whisper/main/LICENSE

dpkg-deb -x "$cache/wl.deb" "$cache/wl"
mkdir -p "$dest"
install -Dm755 "$cache/$binary" "$vox"
install -Dm644 "$cache/model" "$HOME/.local/share/voxtype/models/ggml-base.en.bin"
install -m644 "$cache"/LICENSE-* live/dictation/config.toml "$dest/"
install -m755 "$cache"/wl/usr/bin/wl-{copy,paste} live/dictation/eitype "$dest/"
/usr/bin/python3 -m zipfile -e "$cache/ei.whl" "$dest/py"
/usr/bin/python3 -c 'import runpy,sys; runpy.run_path(sys.argv[1])' "$dest/eitype"
install -Dm644 live/dictation/fancy-dictation.service "$HOME/.config/systemd/user/fancy-dictation.service"
systemctl --user daemon-reload
systemctl --user enable fancy-dictation.service
systemctl --user restart fancy-dictation.service

# Plasma discovers X-KDE-Shortcuts when the application cache refreshes.
entry=org.fancylinux.Dictation.desktop
shortcuts=$HOME/.local/share/applications
mkdir -p "$shortcuts"
/usr/bin/python3 - "$vox" "$shortcuts/$entry" <<'PY'
from pathlib import Path
import sys
exe = sys.argv[1].replace("%", "%%").replace("\\", "\\\\").replace('"', '\\"')
Path(sys.argv[2]).write_text(Path("live/dictation/org.fancylinux.Dictation.desktop").read_text()
                             .replace("@VOXTYPE@", exe))
PY
kbuildsycoca6
for attempt in {1..20}; do
    if [[ -f $XDG_RUNTIME_DIR/voxtype/state && ! -e $XDG_RUNTIME_DIR/voxtype/model_unavailable ]] &&
       [[ $(qdbus6 org.kde.kglobalaccel /component/org_fancylinux_Dictation_desktop \
        org.kde.kglobalaccel.Component.isActive 2>/dev/null) == true ]]; then
        systemctl --user is-active fancy-dictation.service
        exit 0
    fi
    sleep 0.5
done
echo "Check fancy-dictation.service and System Settings > Shortcuts. Dictation is not ready." >&2
exit 1
