#!/usr/bin/env bash
# Stage the official Linux x86-64 CPU build for the offline live session.
set -euo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
output="$project/.local/assistant/runner"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/runner"
version=b13331
archive="llama-$version-bin-ubuntu-x64.tar.gz"
sha256=08fc96b1721f3ab3126757ed58be1ffee2761411e1b2e439040fad1b5098e3cf
mkdir -p "$cache"
work=$(mktemp -d "$cache/extract.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT

if [[ ! -f "$cache/$archive" ]]; then
    curl --fail --location --retry 3 --output "$work/$archive" \
        "https://github.com/ggml-org/llama.cpp/releases/download/$version/$archive"
    printf '%s  %s\n' "$sha256" "$work/$archive" | sha256sum --check
    mv "$work/$archive" "$cache/$archive"
else
    printf '%s  %s\n' "$sha256" "$cache/$archive" | sha256sum --check
fi

tar -xzf "$cache/$archive" -C "$work"
cd "$work/llama-$version"
# Keep the CPU variants for runtime dispatch, including baseline x64 for VMs.
# Copy sonames as regular files, since the staging directory may be on NTFS.
mkdir -p "$output"
install -m 0644 LICENSE libllama-completion-impl.so libllama{,-common}.so.1 \
    libggml{,-base}.so.1 libggml-cpu-*.so "$output/"
install -m 0755 llama-completion "$output/"
"$output/llama-completion" --version
