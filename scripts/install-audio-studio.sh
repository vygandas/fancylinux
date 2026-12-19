#!/usr/bin/env bash
# Install the optional workstation audio tools as the desktop user.
set -euo pipefail
umask 077
cd "$(dirname "$0")/.."
src=$PWD/live/audio-studio
root=$HOME/.local/share/audio-studio
tools=$root/tools
bin=$HOME/.local/bin
cache=$PWD/.local/audio-studio
export PATH="/opt/fancylinux/toolchain/bin:$PATH"

fail() { echo "$*" >&2; exit 1; }
[[ $(uname -sm) == 'Linux x86_64' && $EUID != 0 ]] || fail "Run as a regular Linux amd64 user."
for cmd in git curl python3 ffmpeg ffprobe node npm npx setsid xdg-open; do
    command -v "$cmd" >/dev/null || fail "Missing command: $cmd"
done
ffmpeg -filters 2>/dev/null | grep -w arnndn >/dev/null || fail "FFmpeg needs the arnndn filter."
mkdir -p "$tools" "$cache" "$bin" "$HOME/.local/share/applications" "$HOME"/.{agents,claude}/skills
for name in ace-music podcast-audio; do
    target=$HOME/.claude/skills/$name
    skill=$HOME/.agents/skills/$name
    if [[ -e $target || -L $target ]]; then
        [[ -L $target && $(readlink -f "$target") == "$skill" ]] || fail "Existing Claude skill at $target"
    fi
    if [[ -e $skill/SKILL.md ]] && ! cmp -s "$src/skills/$name/SKILL.md" "$skill/SKILL.md"; then
        fail "Existing skill differs at $skill/SKILL.md"
    fi
done

fetch() {
    local file=$1 digest=$2 url=$3
    if ! echo "$digest  $file" | sha256sum --check --status 2>/dev/null; then
        curl -fLSs --retry 3 "$url" -o "$file.part"
        echo "$digest  $file.part" | sha256sum --check
        mv "$file.part" "$file"
    fi
}
fetch "$tools/deep-filter" 70775e251eee44c0f2451a1e833326cf8bcbbe304d3e7cd12851e6fce72ef7da \
    https://github.com/Rikorose/DeepFilterNet/releases/download/v0.5.6/deep-filter-0.5.6-x86_64-unknown-linux-musl
chmod 755 "$tools/deep-filter"
fetch "$tools/bd.rnnn" ae3f7411e1e6a884f839a4a145c394408398f09854dbc1216ee02faafc98a17b \
    https://raw.githubusercontent.com/GregorR/rnnoise-models/3eee541a283fd3b8f81b85b1748e3b9ccbefa04d/beguiling-drafter-2018-08-30/bd.rnnn
fetch "$cache/uv.whl" db600d1278ae358b79cad74f956e1e147a9d234303dbf67c2749bb9f0446bb66 \
    https://files.pythonhosted.org/packages/82/2e/71128f4d8235d7d82560f0c9ab305f26880a2122e4402f464dff7aae14f1/uv-0.14.0-py3-none-manylinux2014_x86_64.manylinux_2_17_x86_64.whl
python3 - "$cache/uv.whl" "$tools/uv" <<'PY'
from pathlib import Path
import sys, zipfile
with zipfile.ZipFile(sys.argv[1]) as wheel:
    dest = Path(sys.argv[2])
    dest.write_bytes(wheel.read("uv-0.14.0.data/scripts/uv"))
    dest.chmod(0o755)
PY

checkout() {
    local dir=$root/$1 url=$2 revision=$3
    if [[ ! -e $dir ]]; then
        git init -q "$dir"
        git -C "$dir" remote add origin "$url"
    fi
    [[ -d $dir/.git && $(git -C "$dir" remote get-url origin) == "$url" ]] || fail "Unexpected checkout at $dir"
    if ! git -C "$dir" rev-parse --verify HEAD >/dev/null 2>&1; then
        git -C "$dir" fetch --depth 1 origin "$revision"
        git -C "$dir" checkout --detach "$revision"
    fi
    [[ $(git -C "$dir" rev-parse HEAD) == "$revision" ]] || fail "Unexpected revision in $dir"
}
checkout ace https://github.com/ACE-Music/ACE-Step-1.5.git 2e59c9d00d62c86ddb3d3b779203a20663f001f7
checkout ui https://github.com/fspecii/ace-step-ui.git a1fdf91829ec6f7b98844f80e323529cd155dbf2
(
    cd "$root/ui"
    if ! git apply --unidiff-zero --reverse --check "$src/ui.patch" 2>/dev/null; then
        git apply --unidiff-zero "$src/ui.patch"
    fi
    npm ci --no-audit --no-fund
    (cd server && npm ci --no-audit --no-fund && node -e "new (require('better-sqlite3'))(':memory:').close()")
    install -m644 "$src/tailwind.config.cjs" .
    npx --yes tailwindcss@3.4.17 -c tailwind.config.cjs -o local.css --minify
    npm run build
    if [[ ! -e server/.env ]]; then
        printf 'JWT_SECRET=%s\nFRONTEND_URL=http://127.0.0.1:3000\nACESTEP_API_URL=http://127.0.0.1:8001\n' \
            "$(python3 -c 'import secrets; print(secrets.token_hex(32))')" >server/.env
    fi
)
(
    cd "$root/ace"
    "$tools/uv" sync --frozen --python 3.12
    export HF_HUB_DISABLE_XET=1
    .venv/bin/hf download ACE-Step/Ace-Step1.5 --revision 19671f406d603126926c1b7e2adc169acbcade22 --local-dir checkpoints
    .venv/bin/hf download ACE-Step/acestep-v15-sft --revision c410d249e71ea9385a7b586865e65b1473e1098d --local-dir checkpoints/acestep-v15-sft
)

install -m755 "$src"/bin/* "$bin/"
install -m755 "$src/studio-start" "$tools/"
python3 - "$src/ace-step-ui.desktop" <<'PY'
from pathlib import Path
import sys
home = Path.home()
output = home / ".local/share/applications/ace-step-ui.desktop"
output.write_text(Path(sys.argv[1]).read_text().replace("@HOME@", str(home).replace("%", "%%")))
PY
for name in ace-music podcast-audio; do
    skill=$HOME/.agents/skills/$name
    install -Dm644 "$src/skills/$name/SKILL.md" "$skill/SKILL.md"
    [[ -L $HOME/.claude/skills/$name ]] || ln -sT "$skill" "$HOME/.claude/skills/$name"
done
echo "Installed audio tools. Open ACE-Step UI from the application menu or run $bin/ace-step-ui."
