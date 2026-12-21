#!/usr/bin/env bash
# Run only against your own trusted build. Extracted executables run as you.
set -euo pipefail
export LC_ALL=C
project=$(cd "$(dirname "$0")/.." && pwd)
iso=${1:-$project/.local/iso/FancyLinux-0.1.0~dev8.iso}
[[ $# -le 1 && -f "$iso" && $(id -u) != 0 ]] || {
    echo 'Usage as a regular user: bash tests/smoke-workstation.sh [LOCAL_ISO]' >&2
    exit 1
}
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
base="$cache/filesystem.squashfs"
echo "a03245935d78ef2fe755d504e6a4000d14100193dd4724150d8bdf340d0d05f7  $base" | sha256sum --check
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
(
    if ! command -v xorriso >/dev/null; then
        export PATH="$cache/tools/usr/bin:$PATH"
        export LD_LIBRARY_PATH="$cache/tools/usr/lib/x86_64-linux-gnu"
    fi
    xorriso -report_about WARNING -osirrox on -indev "$iso" -extract /fancylinux "$work/media"
)
cd "$work"
unsquashfs -quiet -no-progress -no-xattrs -d base "$base" var/lib/dpkg/status
mkdir -p etc/{apt.conf.d,sources.list.d,preferences.d} state/lists/partial cache/archives/partial log debs home
touch etc/main
export APT_CONFIG="$work/apt.conf"
cat > "$APT_CONFIG" <<EOF
Dir::Etc "$work/etc";
Dir::Etc::parts "$work/etc/apt.conf.d";
Dir::Etc::main "$work/etc/main";
Dir::Etc::sourcelist "$work/etc/media.sources";
Dir::State "$work/state";
Dir::State::status "$work/base/var/lib/dpkg/status";
Dir::Cache "$work/cache";
Dir::Log "$work/log";
APT::Architecture "amd64";
Acquire::Languages "none";
APT::Update::Error-Mode "any";
EOF
cat > etc/media.sources <<EOF
Types: deb
URIs: file:$work/media
Suites: resolute
Components: main
Architectures: amd64
Signed-By: $work/media/fancylinux-archive-keyring.gpg
EOF
apt-get update
requested=(fancylinux-harness fancylinux-devtools)
obs=()
# Retain the ability to verify the original dev3 and dev4 USB images.
if dpkg --compare-versions "$(cat media/workstation)" ge 0.1.0~dev5; then
    requested+=(fancylinux-obs)
    obs=(fancylinux-obs obs-studio obs-plugins obs-stroke-glow-shadow obs-advanced-masks)
fi
extras=()
if dpkg --compare-versions "$(cat media/workstation)" ge 0.1.0~dev6; then
    mapfile -t extras < "$project/live/workstation/packages.txt"
fi
if dpkg --compare-versions "$(cat media/workstation)" ge 0.1.0~dev8; then
    requested+=(libwebkit2gtk-4.1-0)
elif dpkg --compare-versions "$(cat media/workstation)" ge 0.1.0~dev7; then
    requested+=(fancylinux-artcraft)
fi
apt-get --simulate --no-install-recommends --no-remove install "${requested[@]}" > plan
mapfile -t packages < <(awk '/^Inst / {print $2}' plan)
for package in fancylinux-{desktop,harness,sdk,model,devtools} libvulkan1 mesa-vulkan-drivers \
               linux-firmware-nvidia-graphics git git-lfs gh python3 build-essential \
               docker.io docker-compose-v2 docker-buildx "${obs[@]}" "${extras[@]}"; do
    if ! grep -E "^Inst $package(:amd64)? " plan; then
        [[ $(dpkg-query --admindir="$work/base/var/lib/dpkg" -W -f='${Status}' "$package") == "install ok installed" ]] ||
            { echo "Missing from the install plan: $package" >&2; exit 1; }
    fi
done
# Read from the signed file: source via APT to validate payload hashes as well.
(cd debs && apt-get -qq download "${packages[@]}")
for deb in debs/fancylinux-*.deb; do dpkg-deb -x "$deb" root; done
if (( ${#obs[@]} )); then
    for deb in debs/obs-*.deb; do dpkg-deb -x "$deb" root; done
    test -x root/usr/bin/obs
    test -s root/usr/share/applications/com.obsproject.Studio.desktop
    test -s root/usr/share/fancylinux/obs-studio.json
    for module in advanced-masks stroke-glow-shadow source-record linux-pipewire linux-v4l2; do
        test -s "root/usr/lib/x86_64-linux-gnu/obs-plugins/$module.so"
        test -s "root/usr/share/obs/obs-plugins/$module/locale/en-US.ini"
    done
fi
if (( ${#extras[@]} )); then
    test -s root/usr/share/fancylinux/obs-projects.lua
    cmp root/etc/skel/.zshrc "$project/live/workstation/zshrc"
    cmp root/etc/skel/.config/kitty/kitty.conf "$project/live/workstation/kitty.conf"
    test -s root/usr/share/konsole/FancyLinuxZsh.profile
    test -x root/usr/bin/fancy-doctor
fi
test -x root/usr/bin/fancy-code
test -x root/usr/bin/fancy-get-communications
test -x root/usr/bin/fancy-gpu-test
test -s root/usr/share/fancylinux/assistant/vulkan/libggml-vulkan.so
unsquashfs -cat "$base" usr/share/vulkan/icd.d/nouveau_icd.json | grep -F 'libvulkan_nouveau.so'
test -s root/usr/share/applications/org.fancylinux.Code.desktop

# Never use the caller's project, shell initialization, credentials or tools.
bin="$work/root/opt/fancylinux/toolchain/bin"
offline=(env -i HOME="$work/home" TMPDIR="$work/home" PATH="$bin:/usr/bin:/bin"
         npm_config_offline=true COREPACK_ENABLE_NETWORK=0 OPENCODE_DISABLE_AUTOUPDATE=1
         OPENCODE_DISABLE_MODELS_FETCH=1 OPENCODE_PURE=1 DO_NOT_TRACK=1
         HTTP_PROXY=http://127.0.0.1:1 HTTPS_PROXY=http://127.0.0.1:1)
"${offline[@]}" "$bin/node" --version | grep -Fx v24.24.0
"${offline[@]}" "$bin/npm" --version | grep -Fx 11.21.3
"${offline[@]}" "$bin/corepack" --version | grep -Fx 0.37.0
"${offline[@]}" "$bin/pnpm" --version | grep -Fx 10.33.0
"${offline[@]}" "$bin/yarn" --version | grep -Fx 1.22.22
"${offline[@]}" "$work/root/usr/bin/opencode" --version | grep -Fx 1.19.6
for backend in runner vulkan; do
    echo "$backend"
    (cd "root/usr/share/fancylinux/assistant/$backend"
     "${offline[@]}" VK_DRIVER_FILES=/dev/null ./llama-completion --version 2>&1 | grep -F 'build 13331'
     "${offline[@]}" VK_DRIVER_FILES=/dev/null ./llama-server --version 2>&1 | grep -F 'build 13331')
done
echo "PASS: signed offline install plan (${#packages[@]} packages), archive checksums, developer binaries"
