#!/usr/bin/env bash
# Fetch only when explicitly preparing dependencies. Keep a separate CPU runner.
set -euo pipefail
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/runner"
version=b13331
name=llama-$version-bin-ubuntu-vulkan-x64.tar.gz
sha=e57c35533160f5f231a4b4041a66e1f2b9a15c26fd78a3eedff205256502e461
[[ $# == 1 && -n "$1" ]] || { echo "Usage: $0 --prepare | HARNESS_PACKAGE_ROOT" >&2; exit 1; }
mkdir -p "$cache"
work=$(mktemp -d "$cache/vulkan.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
if [[ $1 == --prepare && ! -f "$cache/$name" ]]; then
    curl -fsSL --retry 3 "https://github.com/ggml-org/llama.cpp/releases/download/$version/$name" -o "$work/archive"
    echo "$sha  $work/archive" | sha256sum --check
    mv "$work/archive" "$cache/$name"
fi
[[ -f "$cache/$name" ]] || { echo 'Run bash scripts/stage-gpu.sh --prepare first.' >&2; exit 1; }
echo "$sha  $cache/$name" | sha256sum --check --quiet
[[ $1 != --prepare ]] || exit 0
[[ -d "$1/usr/share/fancylinux/assistant/runner" && "$1" != / ]] || exit 1
tar -xzf "$cache/$name" -C "$work"
source_dir="$work/llama-$version"
dest="$1/usr/share/fancylinux/assistant/vulkan"
mkdir -p "$dest"
install -m 0644 "$source_dir"/{LICENSE,libllama-completion-impl.so,libllama.so.1,libllama-common.so.1,libggml.so.1,libggml-base.so.1,libggml-vulkan.so,libggml-cpu-*.so} "$dest/"
install -m 0755 "$source_dir/llama-completion" "$dest/"
install -Dm755 "$(dirname "$0")/../live/fancy-gpu-test" "$1/usr/bin/fancy-gpu-test"
