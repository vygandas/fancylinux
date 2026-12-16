#!/usr/bin/env bash
# Only simulated upgrades, using a private dpkg status file and ephemeral signer.
set -euo pipefail
export LC_ALL=C TZ=UTC
(( EUID != 0 )) || { echo 'Run this test as a regular user.' >&2; exit 1; }
project=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
export GNUPGHOME="$work/gnupg" DPKG_ADMINDIR="$work/db"
cleanup() {
    gpgconf --kill gpg-agent || true
    rm -rf -- "$work"
}
trap cleanup EXIT
cd "$work"
mkdir -m 0700 "$GNUPGHOME"
mkdir -p db debs pkg/DEBIAN
for pkg in desktop harness sdk model obs devtools; do
    cat > pkg/DEBIAN/control <<EOF
Package: fancylinux-$pkg
Version: 2.0
Architecture: amd64
Maintainer: Test <test@fancylinux.invalid>
Description: Disposable update fixture
EOF
    dpkg-deb --build pkg debs >/dev/null
    case "$pkg" in
        desktop|obs|devtools) status=install; ver=1.0 ;;
        harness) status=hold; ver=1.0 ;;
        sdk) continue ;;
        model) status=install; ver=3.0 ;;
    esac
    statusfile=db/status
    if [[ $pkg == devtools || $pkg == obs ]]; then statusfile=workstation-status; fi
    sed -e "/^Package:/aStatus: $status ok installed" -e "s/^Version: .*/Version: $ver/" pkg/DEBIAN/control >> "$statusfile"
    echo >> "$statusfile"
done
cp db/status original
keygen=(gpg --batch --pinentry-mode loopback --passphrase '')
"${keygen[@]}" --quick-generate-key 'Test <test@fancylinux.invalid>' rsa2048 cert 1d
primary=$(gpg --batch --with-colons --list-keys | awk -F: '$1=="fpr" { print $10 }')
"${keygen[@]}" --quick-add-key "$primary" rsa2048 sign 1d
signer=$(gpg --batch --with-colons --list-keys | awk -F: '$1=="fpr" { key=$10 } END { print key }')
repo="$work/update archive"
FANCY_WORKSTATION=1 FANCY_INSTALL_MEDIA=0 bash "$project/scripts/build-repo.sh" debs "$repo" "$signer"
update=(bash "$project/scripts/update-offline.sh")
reject() {
    if "${update[@]}" "$@" > rejected 2>&1; then cat rejected; exit 1; fi
}
reject --apply "$repo" "$signer"
grep -q 'as root' rejected
reject "$repo" "$primary"
grep -Ei 'signature|key|signed' rejected
"${update[@]}" "$repo" "$signer" | tee plan
grep -q '^Inst fancylinux-desktop ' plan
[[ $(grep -c '^Inst ' plan) == 1 ]]
grep -q 'Simulation only' plan
cmp original db/status
# Older installations without OBS keep their existing set of applications.
mkdir workstation
cat original workstation-status > workstation/status
DPKG_ADMINDIR="$work/workstation" "${update[@]}" "$repo" "$signer" | tee workstation-plan
grep -q '^Inst fancylinux-desktop ' workstation-plan
grep -q '^Inst fancylinux-devtools ' workstation-plan
grep -q '^Inst fancylinux-obs ' workstation-plan
[[ $(grep -c '^Inst ' workstation-plan) == 3 ]]
cat original workstation-status | cmp - workstation/status
series="$repo/dists/resolute"
resign() {
    gpg --batch --yes --local-user "$signer!" --clearsign --output "$series/InRelease" "$series/Release"
}
sed -i "s/^Valid-Until:.*/Valid-Until: $(date -Ru -d yesterday)/" "$series/Release"
resign
reject "$repo" "$signer"
grep -i 'expired' rejected
sed -i '/^Valid-Until:/d' "$series/Release"
resign
reject "$repo" "$signer"
grep -q 'time-limited' rejected
cmp original db/status
echo 'PASS: core and workstation selection, exact signer, expiry, holds, missing packages and downgrade protection'
