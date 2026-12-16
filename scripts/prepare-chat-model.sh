#!/usr/bin/env bash
# Optional user models only. No installer or first-login hook invokes this.
set -euo pipefail
umask 077

usage() {
    echo "Usage: $0 [--check] {4b|8b} OUTPUT_DIRECTORY" >&2
    exit 2
}

check=0
if [[ ${1-} == --check ]]; then
    check=1
    shift
fi
[[ $# == 2 && -n "$2" ]] || usage
case "$1" in
    4b|4B)
        model=Qwen3-4B
        revision=bc640142c66e1fdd12af0bd68f40445458f3869b
        sha=7485fe6f11af29433bc51cab58009521f205840f5b4ae3a32fa7f92e8534fdf5
        size="2.5 GB" ;;
    8b|8B)
        model=Qwen3-8B
        revision=7c41481f57cb95916b40956ab2f0b139b296d974
        sha=d98cdcbd03e17ce47681435b5150e34c1417f50b5c0019dd560e4882c5745785
        size="5.03 GB" ;;
    *) usage ;;
esac
file="$model-Q4_K_M.gguf"
if [[ $check == 0 ]]; then mkdir -p -- "$2"; fi
cd -- "$2"

verify() {
    printf '%s  %s\n' "$sha" "$1" | sha256sum --check --quiet
}

if [[ -e "$file" || -L "$file" ]]; then
    [[ -f "$file" && ! -L "$file" ]] || { echo "Expected a regular file: $file" >&2; exit 1; }
    verify "$file"
elif [[ $check == 1 ]]; then
    echo "Missing model: $file" >&2
    exit 1
else
    part=$(mktemp ".$file.part.XXXXXXXX")
    trap 'rm -f -- "$part"' EXIT
    echo "Downloading $file ($size) from Qwen on Hugging Face."
    curl --disable --fail --location --proto '=https' --proto-redir '=https' --retry 3 \
        --output "$part" "https://huggingface.co/Qwen/$model-GGUF/resolve/$revision/$file"
    verify "$part"
    mv -nT -- "$part" "$file"
    [[ ! -e "$part" ]] || { echo "Destination appeared during download: $file" >&2; exit 1; }
    trap - EXIT
fi
echo "Verified $PWD/$file"
