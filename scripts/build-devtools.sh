#!/usr/bin/env bash
# Explicitly prepare dependencies once. Subsequent builds work offline.
set -euo pipefail
export LC_ALL=C TZ=UTC SOURCE_DATE_EPOCH=1767225600
umask 022
project=$(cd "$(dirname "$0")/.." && pwd)
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live"
tools="$cache/dev-tools"
mkdir -p "$tools"
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
[[ $(id -u) != 0 ]] || { echo 'Build as a regular user.' >&2; exit 1; }
mode=${1-}
case "$mode" in
    --prepare|--check) [[ $# == 1 ]] ;;
    *) [[ $# == 2 && -n "$1" && "$2" =~ ^[0-9][a-zA-Z0-9.~+-]*$ ]] || {
        echo 'Usage: build-devtools.sh --prepare | --check | OUTPUT_DIRECTORY VERSION' >&2
        exit 1
    }
    version=$2
    mkdir -p "$1"
    output=$(cd "$1" && pwd -P)
    ;;
esac
asset() {
    local digest=$1 url=$2 path="$tools/$3"
    if [[ $mode == --prepare && ! -e $path ]]; then
        curl --disable -fsSL --retry 3 --proto '=https' --proto-redir '=https' "$url" -o "$work/download"
        echo "$digest  $work/download" | sha256sum --check --quiet
        mv -n "$work/download" "$path"
    fi
    [[ -f $path && ! -L $path ]] || { echo "Missing $3. Run bash scripts/build-devtools.sh --prepare" >&2; exit 1; }
    echo "$digest  $path" | sha256sum --check
}
npm=https://registry.npmjs.org
node=node-v24.24.0-linux-x64.tar.xz
pnpm=pnpm-10.33.0.tgz
yarn=yarn-1.22.22.tgz
oc=opencode-linux-x64-1.19.6.tgz
asset e18f625c59096773a08eabc889e41a9b44a265478ca3ad36441b66f8216dde17 "https://nodejs.org/dist/v24.24.0/$node" "$node"
asset bfcc1bcbad279b13a516c446a75b3c58b6904b45d57a1951411015e50b751a80 "$npm/pnpm/-/$pnpm" "$pnpm"
asset c17d3797fb9a9115bf375e31bfd30058cac6bc9c3b8807a3d8cb2094794b51ca "$npm/yarn/-/$yarn" "$yarn"
asset 378f7ba827c63e61390e35b9b26336c56b202bfe71a531cd10b488da771321ff "$npm/opencode-linux-x64/-/$oc" "$oc"
asset 625f0f619133f89bbbb2abe37369613dfa1885eba1e50d02170deb62bb42cb6b https://raw.githubusercontent.com/anomalyco/opencode/v1.19.6/LICENSE LICENSE-OpenCode
[[ $mode != --prepare && $mode != --check ]] || exit 0

cd "$work"
prefix=opt/fancylinux/toolchain
mkdir -p "root/$prefix"/{pnpm,yarn} root/usr/bin root/usr/share/{applications,doc/fancylinux-devtools}
tar -xJf "$tools/$node" --strip-components=1 -C "root/$prefix"
tar -xzf "$tools/$pnpm" --strip-components=1 -C "root/$prefix/pnpm"
tar -xzf "$tools/$yarn" --strip-components=1 -C "root/$prefix/yarn"
tar -xzf "$tools/$oc" package/bin/opencode
install -m 0755 package/bin/opencode root/usr/bin/opencode
install -m 0644 "$tools/LICENSE-OpenCode" root/usr/share/doc/fancylinux-devtools/
install -m 0755 "$project/live/fancy-code" root/usr/bin/fancy-code
install -m 0755 "$project/scripts/prepare-communications.sh" root/usr/bin/fancy-get-communications
ln -s ../pnpm/bin/pnpm.cjs "root/$prefix/bin/pnpm"
ln -s ../pnpm/bin/pnpx.cjs "root/$prefix/bin/pnpx"
ln -s ../yarn/bin/yarn.js "root/$prefix/bin/yarn"
ln -s yarn "root/$prefix/bin/yarnpkg"
# Keep packaged Node independent of versions installed later via Ubuntu APT.
install -d root/etc/profile.d root/etc/xdg/plasma-workspace/env
cat > root/etc/profile.d/fancylinux-toolchain.sh <<'EOF'
case ":$PATH:" in
    *:/opt/fancylinux/toolchain/bin:*) ;;
    *) export PATH="/opt/fancylinux/toolchain/bin:$PATH" ;;
esac
EOF
cp root/etc/profile.d/fancylinux-toolchain.sh root/etc/xdg/plasma-workspace/env/
cat > root/usr/share/applications/org.fancylinux.Code.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=OpenCode (local)
Comment=Start a coding session with the selected local Harness model
Icon=utilities-terminal
Exec=konsole --hold -e /usr/bin/fancy-code --workspace
Terminal=false
Categories=Development;
EOF
# The server and completion CLI share the same verified llama.cpp libraries.
for backend in runner vulkan; do
    suffix=ubuntu-x64
    digest=08fc96b1721f3ab3126757ed58be1ffee2761411e1b2e439040fad1b5098e3cf
    if [[ $backend == vulkan ]]; then
        suffix=ubuntu-vulkan-x64
        digest=e57c35533160f5f231a4b4041a66e1f2b9a15c26fd78a3eedff205256502e461
    fi
    archive="$cache/runner/llama-b13331-bin-$suffix.tar.gz"
    echo "$digest  $archive" | sha256sum --check --quiet
    mkdir "$backend"
    tar -xzf "$archive" -C "$backend" --strip-components=1
    dir="root/usr/share/fancylinux/assistant/$backend"
    mkdir -p "$dir"
    install -m 0755 "$backend/llama-server" "$dir/"
    install -m 0644 "$backend"/{libmtmd.so.1,libllama-server-impl.so} "$dir/"
done

# Check the actual binary entry points with an empty HOME. No project hooks.
export HOME="$work/home" PATH="$work/root/$prefix/bin:$PATH" npm_config_offline=true
mkdir "$HOME"
[[ $(node --version) == v24.24.0 && $(pnpm --version) == 10.33.0 && $(yarn --version) == 1.22.22 ]]
npm --version
OPENCODE_DISABLE_AUTOUPDATE=1 OPENCODE_DISABLE_MODELS_FETCH=1 root/usr/bin/opencode --version | grep -Fx 1.19.6
bash "$project/scripts/stage-workstation.sh" "$work/root"
extras=$(paste -sd, "$project/live/workstation/packages.txt")
cd root
mkdir DEBIAN
find etc -type f -printf '/%p\n' | sort > DEBIAN/conffiles
find . -path ./DEBIAN -prune -o -type f -printf '%P\0' | sort -z | xargs -0 md5sum > DEBIAN/md5sums
cat > DEBIAN/control <<EOF
Package: fancylinux-devtools
Version: $version
Architecture: amd64
Section: devel
Priority: optional
Maintainer: FancyLinux Developers <developers@fancylinux.invalid>
Installed-Size: $(du -ks --apparent-size . | cut -f1)
Depends: fancylinux-harness (>= $version), git, git-lfs, gh, python3, build-essential, docker.io, docker-compose-v2, docker-buildx, konsole, curl, $extras
Description: FancyLinux workstation terminal, OBS extensions and development tools
EOF
dest="$output/fancylinux-devtools_${version}_amd64.deb"
dpkg-deb --root-owner-group -Zzstd -z5 --build . "$work/devtools.deb"
if [[ -f "$dest" && ! -L "$dest" ]]; then cmp "$work/devtools.deb" "$dest"
else ( set -C; cat "$work/devtools.deb" > "$dest" ); fi
echo "$dest"
