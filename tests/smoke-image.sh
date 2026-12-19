#!/usr/bin/env bash
# Real local inference. Leave only the installed files and normal ComfyUI state.
set -euo pipefail
cd "$(dirname "$0")/.."
root=$HOME/.local/share/image-studio
bin=$HOME/.local/bin
tmp=$(mktemp -d)
pid=
cleanup() {
    if [[ -n $pid ]]; then
        kill -TERM "$pid" 2>/dev/null || true
        wait "$pid" || true
    fi
    rm -rf -- "$tmp"
}
trap cleanup EXIT
for app in .agents .claude; do
    cmp live/image-studio/skills/image-studio/SKILL.md "$HOME/$app/skills/image-studio/SKILL.md"
done
if curl -fs --max-time 2 http://127.0.0.1:8188/system_stats >/dev/null; then
    echo "Close the running ComfyUI server before testing." >&2
    exit 1
fi
"$bin/image-studio" >"$tmp/server.log" 2>&1 &
pid=$!
trap 'tail -45 "$tmp/server.log" >&2' ERR
for i in {1..120}; do
    kill -0 "$pid"
    if curl -fs --max-time 2 http://127.0.0.1:8188/system_stats >/dev/null; then break; fi
    sleep 1
done
curl -fsS http://127.0.0.1:8188/ -o /dev/null
"$bin/image-generate" "Single glossy red toy rocket on a white studio backdrop, full silhouette" "$tmp/rocket.png" --seed 41 --width 640 --height 640
"$bin/image-edit" "$tmp/rocket.png" "Change the red rocket to blue. Keep the white background." "$tmp/edit.png" --seed 43
"$bin/image-cutout" "$tmp/rocket.png" "$tmp/alpha.png"
"$bin/image-upscale" "$tmp/alpha.png" "$tmp/large.png"
"$bin/image-generate" "Moonlit alpine valley at dusk, blue sky and pine trees" "$tmp/z.png" --model z --seed 44
if [[ ${1:-} == --research ]]; then
    "$bin/image-generate" "An RGBA image with transparency. An isolated green gem sticker on a transparent background. Alpha channel." "$tmp/qwen.png" --model qwen --research --width 640 --height 640 --seed 45
fi
"$root/env/bin/python" - "$tmp" <<'PY'
from pathlib import Path
import sys
from PIL import Image, ImageChops
root = Path(sys.argv[1])
for path in root.glob("*.png"):
    with Image.open(path) as im:
        expected = {"large": (1280,1280), "z": (1280,720)}.get(path.stem, (640,640))
        assert im.size == expected, (path, im.size)
        low, high = im.convert("L").getextrema()
        assert high - low > 20, (path, low, high)
        if path.stem in ("alpha","large","qwen"):
            lo, hi = im.getchannel("A").getextrema()
            assert lo < 100 and hi > 150, (path,lo,hi)
with Image.open(root/"rocket.png") as original, Image.open(root/"edit.png") as edited:
    assert ImageChops.difference(original.convert("RGB"), edited.convert("RGB")).getbbox()
PY
"$bin/image-studio" free
echo "Image Studio smoke test passed."
