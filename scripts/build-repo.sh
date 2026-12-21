#!/usr/bin/env bash
# Build a signed, self-contained APT archive in a new directory. No publication.
set -euo pipefail
umask 022
export LC_ALL=C TZ=UTC
key=${3-}
media=${FANCY_INSTALL_MEDIA:-0}
project=$(cd "$(dirname "$0")/.." && pwd -P)
workstation=${FANCY_WORKSTATION:-0}
[[ $workstation == 0 || $workstation == 1 ]] || exit 1
[[ "$media" == 0 || "$media" == 1 ]] || { echo "Use FANCY_INSTALL_MEDIA=0 or 1." >&2; exit 1; }
if [[ $# -lt 2 || $# -gt 3 || ! -d "$1" || -z "$2" || ( $# == 3 && ! "$key" =~ ^[[:xdigit:]]{40}$ ) ]]; then
    echo "Usage: $0 PACKAGE_DIRECTORY NEW_REPOSITORY_DIRECTORY [SIGNING_KEY_FINGERPRINT]" >&2
    exit 1
fi
[[ $(id -u) != 0 ]] || { echo "Run the archive build as a regular user." >&2; exit 1; }
input=$(cd -- "$1" && pwd -P)
output=$(realpath -m -s -- "$2")
[[ ! -e "$output" && ! -L "$output" ]] || { echo "Choose a new repository path." >&2; exit 1; }
work=$(mktemp -d)
cleanup() {
    if [[ -d "$work/gnupg" ]]; then
        GNUPGHOME="$work/gnupg" gpgconf --kill gpg-agent || true
    fi
    rm -rf -- "$work"
}
trap cleanup EXIT
mkdir -p "$work/archive"
cd "$work/archive"

# Only our own named packages enter the archive. Keep past versions in the
# input for rollback, publishing each package version just once.
pool=pool/main
series=dists/resolute
index="$series/main/binary-amd64"
mkdir -p "$pool" "$index"
components=(desktop harness sdk model obs)
if [[ $workstation == 1 ]]; then components+=(devtools); fi
for component in "${components[@]}"; do
    for package in "$input"/fancylinux-"$component"_*_amd64.deb; do
        [[ -f "$package" && ! -L "$package" ]] || { echo "Missing or invalid package: $package" >&2; exit 1; }
        name=$(dpkg-deb -f "$package" Package)
        version=$(dpkg-deb -f "$package" Version)
        arch=$(dpkg-deb -f "$package" Architecture)
        [[ "$name" == "fancylinux-$component" && "$arch" == amd64 &&
           "$version" =~ ^[0-9][a-zA-Z0-9.~+-]*$ && "${package##*/}" == "${name}_${version}_amd64.deb" ]] ||
            { echo "Package identity mismatch: $package" >&2; exit 1; }
        cp "$package" "$pool/"
    done
done
include_pack() {
    # Verify the exact offline dependency set against signed Ubuntu indexes.
    # Include it only in install media. Ubuntu owns ongoing base updates.
    local pack="$project/.local/$1" hash file dest
    shift
    bash "$project/scripts/prepare-dev-pack.sh" "$@" --check "${FANCY_BASE:?missing installer base}"
    mkdir -p pool/ubuntu
    while read -r hash file; do
        [[ $file =~ ^debs/[A-Za-z0-9._+~-]+\.deb$ && $hash =~ ^[0-9a-f]{64}$ ]]
        dest="pool/ubuntu/${file##*/}"
        if [[ ! -e $dest ]]; then cp -- "$pack/$file" "$dest"; fi
        echo "$hash  $dest" | sha256sum --check --quiet
    done < "$pack/SHA256SUMS"
}
if [[ $media == 1 ]]; then
    include_pack obs-pack --obs
    include_pack artcraft-runtime --artcraft
    bash "$project/scripts/prepare-artcraft.sh" --stage pool/artcraft
    install -m644 "$project/scripts/artcraft.lock" .
    if [[ $workstation == 1 ]]; then include_pack dev-pack; fi
fi
dpkg-scanpackages --multiversion --hash sha256 pool > "$index/Packages"
gzip -n -9 -c "$index/Packages" > "$index/Packages.gz"
apt-ftparchive -o APT::FTPArchive::Release::Origin=FancyLinux \
    -o APT::FTPArchive::Release::Label=FancyLinux \
    -o APT::FTPArchive::Release::Suite=resolute \
    -o APT::FTPArchive::Release::Codename=resolute \
    -o APT::FTPArchive::Release::Components=main \
    -o APT::FTPArchive::Release::Architectures=amd64 \
    release "$series" > "$work/Release"
if [[ "$media" == 0 ]]; then
    # Older apt-ftparchive versions ignore the Valid-Until option.
    sed -i "/^Date:/aValid-Until: $(date -Ru -d '+14 days')" "$work/Release"
    grep -q '^Valid-Until:' "$work/Release"
fi
mv "$work/Release" "$series/Release"

if [[ -z "$key" ]]; then
    echo "Disposable test signature. This archive cannot be used to publish future updates." >&2
    lifetime=30d
    if [[ "$media" == 1 ]]; then lifetime=0; fi
    export GNUPGHOME="$work/gnupg"
    mkdir -m 0700 "$GNUPGHOME"
    gpg --batch --pinentry-mode loopback --passphrase '' --quick-generate-key \
        'FancyLinux local test only <testing@fancylinux.invalid>' rsa3072 sign "$lifetime"
    key=$(gpg --batch --with-colons --list-secret-keys | awk -F: '$1=="fpr" && !found { print $10; found=1 }')
    [[ "$key" =~ ^[[:xdigit:]]{40}$ ]]
fi
key=${key^^}
gpg --batch --export-options export-minimal --export "$key" > fancylinux-archive-keyring.gpg
test -s fancylinux-archive-keyring.gpg
# The exclamation mark selects only the exact signing key supplied by the
# operator, including if a dedicated signing subkey is used.
sign=(gpg --batch --local-user "$key!" --digest-algo SHA256)
"${sign[@]}" --clearsign --output "$series/InRelease" "$series/Release"
"${sign[@]}" --armor --detach-sign --output "$series/Release.gpg" "$series/Release"
gpgv --keyring "$PWD/fancylinux-archive-keyring.gpg" "$series/InRelease"
gpgv --keyring "$PWD/fancylinux-archive-keyring.gpg" "$series/Release.gpg" "$series/Release"
printf '%s\n' "$key" > signing-fingerprint.txt
mkdir -p -- "$(dirname "$output")"
mv -nT "$work/archive" "$output"
[[ ! -e "$work/archive" ]] || { echo "Repository path changed during build." >&2; exit 1; }
echo "Archive $output"
echo "Signing fingerprint $key"
