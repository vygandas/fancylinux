#!/usr/bin/env bash
# Preview a signed local FancyLinux archive. Nothing here enrolls an APT source.
set -euo pipefail
export LC_ALL=C PATH=/usr/sbin:/usr/bin:/sbin:/bin
die() { echo "$*" >&2; exit 1; }
apply=0
if [[ ${1-} == --apply ]]; then apply=1; shift; fi
[[ $# == 2 && -d $1 && $2 =~ ^[[:xdigit:]]{40}$ ]] ||
    die "Usage: $0 [--apply] LOCAL_REPOSITORY TRUSTED_SIGNING_FINGERPRINT"
repo=$(realpath -e -- "$1")
fingerprint=${2^^}
[[ -f "$repo/dists/resolute/InRelease" && -s "$repo/fancylinux-archive-keyring.gpg" ]] ||
    die 'Expected a signed FancyLinux repository directory.'

# Non-root simulations may use a disposable dpkg database for testing.
if (( EUID == 0 )); then unset DPKG_ADMINDIR DPKG_ROOT; fi
admin=${DPKG_ADMINDIR:-/var/lib/dpkg}
if (( apply )); then
    (( EUID == 0 )) || die 'Run --apply as root on the installed system.'
    [[ -t 0 && -s /usr/share/fancylinux/version && ! -e /run/casper ]] &&
        ! grep -Eqi 'boot=casper|layerfs-path=|microsoft' /proc/cmdline /proc/sys/kernel/osrelease ||
        die 'Use an interactive terminal on an installed FancyLinux machine.'
fi
installed=()
for pkg in fancylinux-{desktop,harness,sdk,model,obs,devtools}; do
    status=$(dpkg-query --admindir="$admin" -W -f='${Status}' "$pkg:amd64" 2>/dev/null || true)
    if [[ "$status" == 'install ok installed' ]]; then installed+=("$pkg"); fi
done
[[ ${installed[0]-} == fancylinux-desktop ]] || die 'An installed FancyLinux desktop is required.'

work=$(mktemp -d /tmp/fancy-update.XXXXXXXX)
trap 'rm -rf -- "$work"' EXIT
chmod 0755 "$work"
mkdir -p "$work"/{etc/apt.conf.d,etc/preferences.d,state/lists/partial,cache/archives/partial,log}
install -m 0644 "$repo/fancylinux-archive-keyring.gpg" "$work/signing.gpg"
uri=$(python3 -I -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).as_uri())' "$repo")
cat > "$work/etc/fancy.sources" <<EOF
Types: deb
URIs: $uri
Suites: resolute
Components: main
Architectures: amd64
Signed-By: $work/signing.gpg $fingerprint!
Check-Valid-Until: yes
Valid-Until-Max: 1209600
EOF
# APT reads its configuration before command-line options. Give it a private
# tree from the start so the refresh cannot run system-wide update hooks.
export APT_CONFIG="$work/apt.conf"
cat > "$APT_CONFIG" <<EOF
Dir::Etc "$work/etc";
Dir::Etc::parts "$work/etc/apt.conf.d";
Dir::Etc::main "$work/etc/main";
Dir::Etc::sourcelist "$work/etc/fancy.sources";
Dir::Etc::sourceparts "-";
Dir::State "$work/state";
Dir::Cache "$work/cache";
Dir::Log "$work/log";
Acquire::Languages "none";
APT::Update::Error-Mode "any";
EOF
touch "$work/etc/main"
cat > "$work/etc/preferences" <<EOF
Package: ${installed[*]}
Pin: release o=FancyLinux
Pin-Priority: 500

Package: *
Pin: release *
Pin-Priority: -1
EOF
apt=(apt-get -o "Dir::State::status=$admin/status" -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache=)
"${apt[@]}" update
release=("$work"/state/lists/*_InRelease)
[[ -f ${release[0]} ]] && grep -qx 'Origin: FancyLinux' "${release[0]}" &&
    grep -q '^Valid-Until: .' "${release[0]}" ||
    die 'Expected a time-limited FancyLinux update archive. Installer media is unsupported.'

# Classic upgrade keeps held packages and asks interactively before applying.
# Check the complete plan, including pending configurations, before proceeding.
options=(--no-remove --no-install-recommends --only-upgrade upgrade)
"${apt[@]}" -s "${options[@]}" | tee "$work/plan"
while read -r action package _; do
    case "$action" in
        Inst|Conf) [[ " ${installed[*]} " == *" ${package%:amd64} "* ]] ||
            die "Unexpected package in the upgrade plan: $package" ;;
        Remv|Purg) die 'Package removal is forbidden.' ;;
    esac
done < "$work/plan"
if (( apply )); then
    "${apt[@]}" "${options[@]}"
else
    echo 'Simulation only. No packages changed.'
fi
