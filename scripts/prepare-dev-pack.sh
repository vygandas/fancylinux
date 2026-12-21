#!/usr/bin/env bash
# Only the explicit preparation step fetches Ubuntu packages. Never install them here.
set -euo pipefail
export LC_ALL=C TZ=UTC
umask 022
fail() { echo "$*" >&2; exit 1; }
project=$(cd "$(dirname "$0")/.." && pwd -P)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
pack_name=dev-pack
case ${1-} in
    --obs) pack_name=obs-pack; shift ;;
    --artcraft) pack_name=artcraft-runtime; shift ;;
esac
out="$project/.local/$pack_name"
mode=prepare
if [[ ${1-} == --check ]]; then mode=check; shift; fi
[[ $# -le 1 && ${1-} != -* ]] || fail "Usage: $0 [--obs | --artcraft] [--check] [BASE_SQUASHFS]"
[[ $EUID != 0 && $(uname -sm) == 'Linux x86_64' ]] || fail 'Use an unprivileged Linux amd64 account.'
if [[ $mode == check ]]; then
    [[ -d "$out/debs" && ! -L "$out" && ! -L "$out/debs" ]] || fail "Prepare $pack_name first. See docs/self-hosting.md."
else
    [[ ! -e $out && ! -L $out ]] || fail 'Pack exists. Use --check or move it aside before preparing a new one.'
fi

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
base=${1:-"$cache/filesystem.squashfs"}
if [[ $# == 0 && ! -e $base ]]; then
    iso="$project/.local/iso/kubuntu-26.04.1-desktop-amd64.iso"
    echo "831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8  $iso" | sha256sum --check
    if ! command -v xorriso >/dev/null && [[ -x "$cache/tools/usr/bin/xorriso" ]]; then
        export PATH="$cache/tools/usr/bin:$PATH"
        export LD_LIBRARY_PATH="$cache/tools/usr/lib/x86_64-linux-gnu${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
    fi
    base="$work/filesystem.squashfs"
    xorriso -report_about WARNING -osirrox on -indev "$iso" -extract /casper/filesystem.squashfs "$base"
fi
echo "a03245935d78ef2fe755d504e6a4000d14100193dd4724150d8bdf340d0d05f7  $base" | sha256sum --check
unsquashfs -quiet -no-progress -no-xattrs -d "$work/base" "$base" \
    var/lib/dpkg/status usr/share/keyrings/ubuntu-archive-keyring.gpg
cd "$work"
key="$work/base/usr/share/keyrings/ubuntu-archive-keyring.gpg"
mkdir -p etc/{apt.conf.d,preferences.d,sources.list.d} state/lists/partial cache/archives/partial \
    empty/partial log pack/debs
touch etc/main
export APT_CONFIG="$work/apt.conf"
cat > "$APT_CONFIG" <<EOF
Dir::Etc "$work/etc";
Dir::Etc::parts "$work/etc/apt.conf.d";
Dir::Etc::main "$work/etc/main";
Dir::Etc::sourcelist "$work/etc/ubuntu.sources";
Dir::State "$work/state";
Dir::State::status "$work/base/var/lib/dpkg/status";
Dir::Cache "$work/cache";
Dir::Log "$work/log";
APT::Architecture "amd64";
APT::Get::Always-Include-Phased-Updates "true";
Acquire::Languages "none";
Acquire::By-Hash "no";
APT::Update::Error-Mode "any";
EOF
cat > etc/ubuntu.sources <<EOF
Types: deb
URIs: file:$work/pack
Suites: resolute resolute-updates resolute-security
Components: main universe
Architectures: amd64
Signed-By: $key
EOF

# Preserve Ubuntu's signed indices. Offline rechecks reconstruct the candidate
# set from these, never from a checksum list supplied alongside the .debs.
fetch() {
    curl --disable -fsSL --proto '=https' --retry 3 --connect-timeout 20 "$1" -o "$2"
}
for suite in resolute resolute-updates resolute-security; do
    host=archive.ubuntu.com
    if [[ $suite == resolute-security ]]; then host=security.ubuntu.com; fi
    dist="dists/$suite"
    url="https://$host/ubuntu/$dist"
    mkdir -p "pack/$dist"
    if [[ $mode == check ]]; then
        cp -- "$out/$dist/InRelease" "pack/$dist/InRelease"
    else
        fetch "$url/InRelease" "pack/$dist/InRelease"
    fi
    gpgv --keyring "$key" --output - "pack/$dist/InRelease" > release
    grep -Fxq "Suite: $suite" release
    grep -Fxq 'Codename: resolute' release
    for component in main universe; do
        path="$component/binary-amd64"
        mkdir -p "pack/$dist/$path"
        digest=$(awk -v file="$path/Packages.xz" '$3==file && length($1)==64 {print $1}' release)
        [[ $digest =~ ^[0-9a-f]{64}$ ]] || fail "No signed SHA-256 for $dist/$path."
        index="$dist/$path/Packages.xz"
        if [[ $mode == check ]]; then
            cp -- "$out/$index" "pack/$index"
        else
            fetch "$url/$path/by-hash/SHA256/$digest" "pack/$index"
        fi
        echo "$digest  pack/$index" | sha256sum --check --quiet
    done
done
apt-get -qq update
if [[ $pack_name == artcraft-runtime ]]; then
    # Studio uses GTK WebKit. Kubuntu already provides the other direct dependencies.
    requested=(libwebkit2gtk-4.1-0)
elif [[ $pack_name == obs-pack ]]; then
    # obs-plugins is only a recommendation and the installer skips recommends.
    requested=(obs-studio obs-plugins obs-stroke-glow-shadow obs-advanced-masks)
else
    requested=(git git-lfs gh python3 build-essential docker.io docker-compose-v2)
    mapfile -t extras < "$project/live/workstation/packages.txt"
    requested+=("${extras[@]}")
    # docker.io provides the virtual docker-cli package itself on this base.
    if apt-cache show docker-buildx 2>/dev/null | grep -Fx 'Package: docker-buildx' >/dev/null; then
        requested+=(docker-buildx)
    fi
fi
printf '%s\n' "${requested[@]}" > pack/packages.txt
apt-get -s --no-install-recommends --no-remove install "${requested[@]}" > plan
grep '^Inst ' plan

# Select exact versions, including any needed upgrades of packages in the ISO.
# apt-cache returns authenticated fields from the three local signed indices.
python3 - <<'PY' > downloads
import re
import subprocess

selected = []
for line in open("plan"):
    if not line.startswith("Inst "):
        continue
    match = re.match(r"Inst ([a-z0-9.+-]+)(?::amd64)? (?:\[\S+\] )?\((\S+)", line)
    if not match:
        raise SystemExit(f"Unexpected APT plan line: {line}")
    selected.append(match.groups())

args = [f"{package}={version}" for package, version in selected]
data = subprocess.check_output(["apt-cache", "show", *args], text=True)
records = {}
for record in data.split("\n\n"):
    fields = dict(re.findall(r"^([A-Za-z0-9-]+): (.*)$", record, re.M))
    if "Filename" in fields:
        records[fields["Package"], fields["Version"]] = fields
for package, version in selected:
    fields = records.get((package, version))
    if not fields:
        raise SystemExit(f"Missing signed record for {package}={version}")
    path, digest = fields["Filename"], fields["SHA256"]
    if not (re.fullmatch(r"pool/(main|universe)/[a-zA-Z0-9.+~-]+/[a-zA-Z0-9.+~-]+/[a-zA-Z0-9.+~_-]+\.deb", path)
            and ".." not in path and re.fullmatch("[a-f0-9]{64}", digest)
            and fields["Architecture"] in ("amd64", "all")):
        raise SystemExit(f"Unexpected archive metadata for {package}")
    print(digest, path)
PY
[[ -s downloads ]] || fail 'APT selected no packages.'
debs=$work/pack/debs
if [[ $mode == check ]]; then
    cmp pack/packages.txt "$out/packages.txt"
    debs=$out/debs
fi
while read -r digest path; do
    name=${path##*/}
    if [[ $mode == prepare ]]; then
        fetch "https://archive.ubuntu.com/ubuntu/$path" "$debs/$name"
    fi
    [[ -f "$debs/$name" && ! -L "$debs/$name" ]] || fail "Missing or invalid $name"
    echo "$digest  debs/$name" >> pack/SHA256SUMS
done < downloads
if [[ $mode == check ]]; then cmp <(sort pack/SHA256SUMS) <(sort "$out/SHA256SUMS"); fi
(cd "$debs/.." && sha256sum --check --quiet "$work/pack/SHA256SUMS")
[[ $(find "$debs" -mindepth 1 -maxdepth 1 -printf . | wc -c) == "$(wc -l < downloads)" ]] ||
    fail "Unexpected file in $pack_name."

# Empty lists, no sources, no host cache and no execution of maintainer scripts.
apt-get -s -o "Dir::Etc::sourcelist=$work/etc/main" -o "Dir::Etc::sourceparts=$work/etc/sources.list.d" \
    -o "Dir::State::lists=$work/empty" \
    -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= --no-install-recommends --no-remove \
    install "${requested[@]}" "$debs"/*.deb > offline-plan
[[ $(grep -c '^Inst ' offline-plan) == "$(wc -l < downloads)" ]] || fail 'Incomplete offline install plan.'
if [[ $mode == prepare ]]; then
    mkdir -p "$project/.local"
    mv -nT pack "$out"
    [[ ! -e pack ]] || fail 'Output changed during preparation.'
fi
echo "Verified $(wc -l < downloads) Ubuntu packages for offline installation in $out/debs"
