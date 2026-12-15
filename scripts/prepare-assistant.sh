#!/usr/bin/env bash
# Only this preparation step needs a network. Keep the payload out of Git.
set -euo pipefail
project=$(cd "$(dirname "$0")/.." && pwd)
stage="$project/.local/assistant"
revision=23749fefcc72300e3a2ad315e1317431b06b590a
base="https://huggingface.co/Qwen/Qwen3-0.6B-GGUF/resolve/$revision"
mkdir -p "$stage"
cd "$stage"

fetch() {
    local remote=$1 local_name=$2 digest=$3
    if [[ ! -e "$local_name" && $mode == prepare ]]; then
        curl --fail --location --retry 3 "$base/$remote" -o "$local_name.part"
        printf '%s  %s\n' "$digest" "$local_name.part" | sha256sum --check
        mv "$local_name.part" "$local_name"
    fi
    printf '%s  %s\n' "$digest" "$local_name" | sha256sum --check
}

mode=${1:-prepare}
case "$mode" in
    prepare) bash "$project/scripts/prepare-runner.sh" ;;
    --check) test -x runner/llama-completion && test -f runner/LICENSE || {
        echo 'Missing CPU runtime. Run bash scripts/prepare-assistant.sh first.' >&2
        exit 1
    } ;;
    *) echo "Usage: $0 [--check]" >&2; exit 1 ;;
esac
fetch LICENSE LICENSE-Qwen3 5de36594c10839788a8c589443a8ef9d8b8d17c65a1b5807206ae037fc36c6bd
fetch Qwen3-0.6B-Q8_0.gguf model.gguf 9465e63a22add5354d9bb4b99e90117043c7124007664907259bd16d043bb031
