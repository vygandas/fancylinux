#!/usr/bin/env bash
# Run on an installed desktop with xvfb, xauth and ffmpeg. Never load a real
# profile or request a capture device. Decode each output to check isolation.
set -euo pipefail
sample=/usr/share/fancylinux/obs-studio.json
[[ $# == 0 && -f $sample && $EUID != 0 ]] || {
    echo 'Run as a regular user after installing fancylinux-obs.' >&2
    exit 1
}
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
mkdir -m 700 runtime Videos
config=.config/obs-studio
mkdir -p "$config/basic/"{scenes,profiles/Test}
cat > "$config/user.ini" <<'INI'
[General]
FirstRun=true

[Basic]
Profile=Test
ProfileDir=Test
SceneCollection=FancyLinux Studio
SceneCollectionFile=Test.json
ConfigOnNewProfile=false
INI
cat > "$config/basic/profiles/Test/basic.ini" <<INI
[General]
Name=Test
[SimpleOutput]
FilePath=$work/Videos
RecFormat2=mkv
StreamEncoder=x264
RecEncoder=x264
RecQuality=Small
[Video]
BaseCX=1920
BaseCY=1080
OutputCX=640
OutputCY=360
FPSCommon=20
INI
python3 - "$sample" "$config/basic/scenes/Test.json" <<'PY'
import json
from pathlib import Path
import sys

collection = json.loads(Path(sys.argv[1]).read_text())
desktop, camera, scene = collection["sources"]
assert [s["id"] for s in collection["sources"]] == ["pipewire-screen-capture-source", "v4l2_input", "scene"]
for source, color in [(desktop, 0xff0000ff), (camera, 0xffff0000)]:
    source.update(id="color_source", versioned_id="color_source_v3",
                  settings={"width": 320, "height": 180, "color": color})
collection["modules"]["output-timer"] = {
    "recordTimerHours": 0, "recordTimerMinutes": 0, "recordTimerSeconds": 4,
    "autoStartRecordTimer": True,
}
Path(sys.argv[2]).write_text(json.dumps(collection))
PY

# Let OBS's output timer finalize the recordings before closing the GUI.
status=0
env -i HOME="$work" PATH="$PATH" LANG=C.UTF-8 XDG_RUNTIME_DIR="$work/runtime" \
    QT_QPA_PLATFORM=xcb LIBGL_ALWAYS_SOFTWARE=1 \
    __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json \
    http_proxy=http://127.0.0.1:1 https_proxy=http://127.0.0.1:1 \
    xvfb-run -a timeout -k 5 -s TERM 14 /usr/bin/obs --multi --startrecording > obs.log 2>&1 || status=$?
if [[ $status != 124 && $status != 0 ]] || ! grep -Fq 'Recording Stop' obs.log; then
    echo "OBS test status $status" >&2
    tail -60 obs.log >&2
    exit 1
fi
for plugin in 'Source Record' 'Advanced Masks' 'Stroke Glow Shadow'; do
    grep -F "[$plugin] loaded version" obs.log
done
python3 - <<'PY'
from pathlib import Path
import re
import subprocess

project, = Path("Videos").iterdir()
assert project.is_dir() and re.fullmatch(r"\d{4}-\d{2}-\d{2}_\d{2}-\d{2}-\d{2}", project.name)
assert len(list(project.iterdir())) == 3

def frame(role):
    path = project / f"{role}-{project.name}.mkv"
    return subprocess.check_output([
        "ffmpeg", "-v", "error", "-ss", "2", "-i", path, "-frames:v", "1",
        "-vf", "scale=32:18", "-pix_fmt", "rgb24", "-f", "rawvideo", "-"
    ])

desktop = frame("desktop")
camera = frame("webcam")
combined = frame("composition")
assert len(desktop) == len(camera) == len(combined) == 32 * 18 * 3
assert min(desktop[0::3]) > 220 and max(desktop[2::3]) < 30
assert min(camera[2::3]) > 220 and max(camera[0::3]) < 30
assert max(combined[0::3]) > 220 and max(combined[2::3]) > 220
print("PASS: combined recording, clean desktop and isolated camera")
PY
