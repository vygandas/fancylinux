#!/usr/bin/env bash
# Only the default invocation downloads files. --stage and --check work offline.
# The guest uses its own CPython 3.14. The build host needs no matching Python.
set -euo pipefail
umask 022
project=$(cd "$(dirname "$0")/.." && pwd)
cache="$project/.local/deepagents"
lock="$project/scripts/deepagents-wheels.lock"
mode=${1:-prepare}
case "$mode:$#" in
    prepare:0) mkdir -p "$cache" ;;
    --check:1) ;;
    --stage:2)
        [[ -n "$2" && ! -e "$2" && ! -L "$2" ]] || { echo 'Choose a new SDK directory.' >&2; exit 1; }
        mkdir -p "$2" ;;
    *) echo "Usage: $0 [--check | --stage NEW_DIRECTORY]" >&2; exit 1 ;;
esac

check() {
    printf '%s  %s\n' "$digest" "$1" | sha256sum --check --quiet
}

count=0
part=
trap 'if [[ -n "$part" ]]; then rm -f -- "$part"; fi' EXIT
while read -r digest url; do
    [[ -z "$digest" || "$digest" == '#'* ]] && continue
    url=${url%$'\r'}
    name=${url##*/}
    [[ "$digest" =~ ^[0-9a-f]{64}$ && "$url" == https://files.pythonhosted.org/packages/* &&
       "$name" =~ ^[A-Za-z0-9_.+-]+\.whl$ ]] || { echo 'Invalid SDK wheel lock.' >&2; exit 1; }
    wheel="$cache/$name"
    if [[ "$mode" == prepare && ! -e "$wheel" ]]; then
        part=$(mktemp "$cache/download.XXXXXXXX")
        curl --fail --silent --show-error --retry 3 "$url" -o "$part"
        check "$part"
        mv -T "$part" "$wheel"
        part=
    fi
    [[ -f "$wheel" && ! -L "$wheel" ]] || { echo "Missing $name. Run bash scripts/prepare-deepagents.sh first." >&2; exit 1; }
    check "$wheel"
    if [[ "$mode" == --stage ]]; then
        # These wheels place all runtime files at their root. Keep the
        # .dist-info trees intact for license notices and version lookup.
        unzip -qn "$wheel" -d "$2"
    fi
    ((count+=1))
done < "$lock"
[[ "$count" == 56 ]] || { echo 'Incomplete SDK wheel lock.' >&2; exit 1; }
echo "Verified $count Deep Agents runtime wheels (Linux x86_64, CPython 3.14)."
