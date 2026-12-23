#!/usr/bin/env bash
# Exercise real APT verification, resolution, unpack and upgrade without root.
set -euo pipefail
export LC_ALL=C TZ=UTC
[[ $(id -u) != 0 ]] || { echo "Run the package test as a regular user." >&2; exit 1; }
project=$(cd "$(dirname "$0")/.." && pwd)
base=${1:-${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/filesystem.squashfs}
# Only execute the verifier from the pinned Kubuntu 26.04.1 filesystem.
echo "a03245935d78ef2fe755d504e6a4000d14100193dd4724150d8bdf340d0d05f7  $base" | sha256sum --check
base=$(realpath -- "$base")
work=$(mktemp -d)
export GNUPGHOME="$work/gnupg"
cleanup() {
    gpgconf --kill gpg-agent || true
    rm -rf -- "$work"
}
trap cleanup EXIT
mkdir -m 0700 "$GNUPGHOME"
target="$work/target"
# Keep the real package database to catch missing deps and conflicting files.
# Do not extract maintainer scripts, hooks or triggers from the base system.
unsquashfs -quiet -no-progress -no-xattrs -d "$target" "$base" \
    var/lib/dpkg/status 'var/lib/dpkg/info/*.list' usr/bin/gpgv \
    usr/lib/x86_64-linux-gnu/ld-linux-x86-64.so.2 \
    'usr/lib/x86_64-linux-gnu/libc.so*' 'usr/lib/x86_64-linux-gnu/libgcrypt.so*' \
    'usr/lib/x86_64-linux-gnu/libgpg-error.so*' 'usr/lib/x86_64-linux-gnu/libbz2.so*' \
    'usr/lib/x86_64-linux-gnu/libz.so*'
cd "$work"
mkdir -p etc/{apt.conf.d,preferences.d,sources.list.d} state/lists/partial cache/archives/partial log downloads
touch etc/main
export APT_CONFIG="$work/apt.conf"
cat > "$APT_CONFIG" <<EOF
Dir::Etc "$work/etc";
Dir::Etc::parts "$work/etc/apt.conf.d";
Dir::Etc::main "$work/etc/main";
Dir::Etc::sourcelist "$work/etc/fancy.sources";
Dir::State "$work/state";
Dir::State::status "$target/var/lib/dpkg/status";
Dir::Cache "$work/cache";
Dir::Log "$work/log";
Acquire::Languages "none";
APT::Update::Error-Mode "any";
EOF
gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key \
    'FancyLinux temporary package test <test@fancylinux.invalid>' rsa3072 sign 1d
key=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1=="fpr" && !found { print $10; found=1 }')
gpg --batch --export "$key" > test-key.gpg
use_repo() {
    cat > etc/fancy.sources <<EOF
Types: deb
URIs: file:$work/$1
Suites: resolute
Components: main
Architectures: amd64
Signed-By: $work/$2
EOF
}
install_version() {
    local version=$1 count=$2 pkg
    shift 2
    apt-get update
    apt-get -s --no-install-recommends --no-remove install fancylinux-harness > plan
    grep '^Inst ' plan
    [[ $(grep -c '^Inst ' plan) == "$count" ]]
    mkdir "downloads/$version"
    (cd "downloads/$version" && apt-get download "$@")
    if ! dpkg --root="$target" --log="$work/log/dpkg.log" --force-not-root \
         --no-triggers --install "downloads/$version"/*.deb >log/install 2>&1; then
        tail -40 log/install >&2
        exit 1
    fi
    for pkg in desktop harness; do
        [[ $(dpkg-query --admindir="$target/var/lib/dpkg" -W -f='${Status} ${Version}' "fancylinux-$pkg") == "install ok installed $version" ]]
    done
    [[ $(cat "$target/usr/share/fancylinux/version") == "$version" ]]
    for theme in "$target/usr/share/plasma/plasmoids/org.fancylinux."{dock,menu,notifications} \
                 "$target/usr/share/kwin/decorations/org.fancylinux.dusk"; do
        [[ -s "$theme/metadata.json" && -s "$theme/contents/ui/main.qml" ]]
        [[ -z $(find "$theme" -type f ! -perm 0644 -print -quit) ]]
    done
    (cd "$target" && md5sum --check --quiet var/lib/dpkg/info/fancylinux-*.md5sums)
}

v1=0.1.0~dev1
v2=0.1.0~dev2
bash "$project/scripts/build-packages.sh" debs "$v1"
FANCY_BASE="$base" FANCY_INSTALL_MEDIA=1 bash "$project/scripts/build-repo.sh" debs media
if grep -q '^Valid-Until:' media/dists/resolute/Release; then exit 1; fi
cp media/fancylinux-archive-keyring.gpg media-key.gpg
gpg --batch --with-colons --show-keys media-key.gpg | awk -F: '$1=="pub" && $7=="" { ok=1 } END { exit !ok }'
lib="$target/usr/lib/x86_64-linux-gnu"
"$lib/ld-linux-x86-64.so.2" --library-path "$lib" "$target/usr/bin/gpgv" \
    --keyring "$work/media-key.gpg" media/dists/resolute/InRelease
use_repo media media-key.gpg
# Check the complete desktop install against the untouched base before the
# separate Harness upgrade test. Never execute Ubuntu maintainer scripts here.
apt-get update
apt-get -s --no-install-recommends --no-remove install fancylinux-harness fancylinux-obs > obs-plan
for pkg in fancylinux-obs obs-studio obs-plugins obs-stroke-glow-shadow obs-advanced-masks; do
    grep -E "^Inst $pkg(:amd64)? " obs-plan
done
install_version "$v1" 4 fancylinux-{desktop,harness,sdk,model}
profile="$target/home/test/.config/fancylinux"
mkdir -p "$profile"
echo "user settings" > "$profile/settings"

# Reuse the same input directory so same-version changes fail the build.
bash "$project/scripts/build-packages.sh" debs "$v2"
FANCY_INSTALL_MEDIA=0 bash "$project/scripts/build-repo.sh" debs updates "$key"
grep -q '^Valid-Until:' updates/dists/resolute/Release
use_repo updates media-key.gpg
if apt-get update > log/wrong-key 2>&1; then
    echo "APT accepted an unrelated signer." >&2
    exit 1
fi
grep -Ei 'NO_PUBKEY|missing key|no public key' log/wrong-key
use_repo updates test-key.gpg
install_version "$v2" 2 fancylinux-{desktop,harness}
grep -qx 'user settings' "$profile/settings"
test -x "$target/usr/bin/fancy-gpu-test"
test -x "$target/usr/bin/fancy-snapshot"
test ! -e "$target/usr/local"

# Confirm APT independently rejects a changed payload and a changed signature.
printf X >> "updates/pool/main/fancylinux-desktop_${v2}_amd64.deb"
if apt-get download fancylinux-desktop > log/tampered-deb 2>&1; then
    echo "APT accepted a modified package." >&2
    exit 1
fi
grep -Ei 'Hash Sum mismatch|unexpected size' log/tampered-deb
mv updates tampered
sed -i 's/^Origin: FancyLinux$/Origin: Forged/' tampered/dists/resolute/InRelease
use_repo tampered test-key.gpg
if apt-get update > log/tampered-index 2>&1; then
    echo "APT accepted a modified index." >&2
    exit 1
fi
grep -Ei 'BADSIG|invalid signature|bad signature' log/tampered-index
echo "PASS: signed install, upgrade, package checksums, preserved settings and tamper rejection"
