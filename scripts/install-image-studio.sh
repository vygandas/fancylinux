#!/usr/bin/env bash
# Per-user ComfyUI, command-line tools and shared agent guidance.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
src=$PWD/live/image-studio
root=$HOME/.local/share/image-studio
bin=$HOME/.local/bin
cache=$PWD/.local/image-studio
revision=3345662d7ab15b79fad722a618152b8d3d4dc7a7
url=https://github.com/Comfy-Org/ComfyUI.git
skill=$HOME/.agents/skills/image-studio
claude=$HOME/.claude/skills/image-studio
fail() { echo "$*" >&2; exit 1; }
[[ $(uname -sm) == 'Linux x86_64' && $EUID != 0 ]] || fail "Run as a regular Linux amd64 user."
case ${1:-} in
    '') research=no ;;
    --research) research=yes ;;
    *) fail "Usage: $0 [--research]" ;;
esac
for cmd in git curl python3 sha256sum xdg-open; do
    command -v "$cmd" >/dev/null || fail "Missing command: $cmd"
done
if [[ -L $claude || -e $claude ]]; then
    [[ -L $claude && $(readlink -f "$claude") == "$skill" ]] || fail "Existing Claude skill at $claude"
fi
if [[ -e $skill/SKILL.md ]] && ! cmp -s "$src/skills/image-studio/SKILL.md" "$skill/SKILL.md"; then
    fail "Existing skill differs at $skill/SKILL.md"
fi
commands=(image-studio image-generate image-edit image-upscale image-cutout)
for command in "${commands[@]}"; do
    if [[ -e $bin/$command || -L $bin/$command ]]; then
        cmp -s "$src/launcher" "$bin/$command" || fail "Existing command at $bin/$command"
    fi
done
mkdir -p "$bin" "$root" "$cache" "$HOME/.local/share/applications" "$HOME/.claude/skills"

fetch() {
    local digest=$1 file=$2 source=$3
    if echo "$digest  $file" | sha256sum --check --status 2>/dev/null; then return; fi
    echo "Downloading ${file##*/}"
    curl -fsSL --retry 4 -C - "$source" -o "$file.part"
    if ! echo "$digest  $file.part" | sha256sum --check; then
        mv "$file.part" "$file.failed"
        return 1
    fi
    mv "$file.part" "$file"
}
fetch db600d1278ae358b79cad74f956e1e147a9d234303dbf67c2749bb9f0446bb66 "$cache/uv.whl" \
    https://files.pythonhosted.org/packages/82/2e/71128f4d8235d7d82560f0c9ab305f26880a2122e4402f464dff7aae14f1/uv-0.14.0-py3-none-manylinux2014_x86_64.manylinux_2_17_x86_64.whl
python3 - "$cache" <<'PY'
from pathlib import Path
import sys, zipfile
cache = Path(sys.argv[1])
with zipfile.ZipFile(cache / "uv.whl") as wheel:
    dest = cache / "uv"
    dest.write_bytes(wheel.read("uv-0.14.0.data/scripts/uv"))
    dest.chmod(0o755)
PY
if [[ ! -e $root/comfy ]]; then
    git init -q "$root/comfy"
    git -C "$root/comfy" remote add origin "$url"
fi
(
    cd "$root/comfy"
    [[ -d .git && $(git remote get-url origin) == "$url" ]] || fail "Unexpected ComfyUI checkout"
    if ! git rev-parse --verify HEAD >/dev/null 2>&1; then
        git fetch --depth 1 origin "$revision"
        git checkout --detach "$revision"
    fi
    [[ $(git rev-parse HEAD) == "$revision" ]] || fail "Unexpected ComfyUI revision"
)
if [[ ! -x $root/env/bin/python ]]; then "$cache/uv" venv --python 3.12 "$root/env"; fi
"$cache/uv" pip sync --torch-backend cu128 --python "$root/env/bin/python" "$src/requirements.lock"
"$cache/uv" pip check --python "$root/env/bin/python"
while read -r digest file source; do
    if [[ $source == *Comfy-Org/Qwen-Image-2.1/* && $research != yes ]]; then continue; fi
    fetch "$digest" "$root/comfy/models/$file" "$source"
done < "$src/models.lock"
install -m644 "$src"/{studio,workflows}.py "$root/"
"$root/env/bin/python" "$root/workflows.py"
for command in "${commands[@]}"; do install -m755 "$src/launcher" "$bin/$command"; done
install -Dm644 "$src/skills/image-studio/SKILL.md" "$skill/SKILL.md"
[[ -L $claude ]] || ln -sT "$skill" "$claude"
python3 - "$src/image-studio.desktop" <<'PY'
from pathlib import Path
import sys
home = Path.home()
out = home / ".local/share/applications/image-studio.desktop"
out.write_text(Path(sys.argv[1]).read_text().replace("@HOME@", str(home).replace("%", "%%")))
PY
echo "Installed FancyLinux Image Studio. Run $bin/image-studio open"
