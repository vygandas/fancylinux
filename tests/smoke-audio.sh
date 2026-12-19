#!/usr/bin/env bash
# Exercise the installed tools with synthetic inputs and the actual local models.
set -euo pipefail
cd "$(dirname "$0")/.."
bin=$HOME/.local/bin
tmp=$(mktemp -d)
pid=
stop_server() {
    if [[ -n $pid ]]; then
        kill -TERM "$pid" 2>/dev/null || true
        wait "$pid" || true
        pid=
    fi
}
cleanup() {
    stop_server
    rm -rf -- "$tmp"
}
trap cleanup EXIT
for name in podcast-audio ace-music; do
    cmp "live/audio-studio/skills/$name/SKILL.md" "$HOME/.agents/skills/$name/SKILL.md"
    cmp "live/audio-studio/skills/$name/SKILL.md" "$HOME/.claude/skills/$name/SKILL.md"
done
ffmpeg -v error -f lavfi -i 'sine=frequency=300:sample_rate=48000:duration=4' "$tmp/input.wav"
for model in deep rnnoise none; do
    "$bin/podcast-clean" "$tmp/input.wav" "$tmp/$model.wav" --model "$model" --denoise-only
    python3 - "$tmp/$model.wav" <<'PY'
import sys, wave
with wave.open(sys.argv[1]) as f:
    assert (f.getframerate(), f.getnchannels(), f.getsampwidth(), f.getnframes()) == (48000, 1, 3, 192000)
PY
done
"$bin/podcast-clean" "$tmp/input.wav" "$tmp/level.wav" --model none
ffmpeg -hide_banner -i "$tmp/level.wav" -af loudnorm=print_format=json -f null - 2>"$tmp/level.log"
python3 - "$tmp/level.log" <<'PY'
from pathlib import Path
import json, sys
log = Path(sys.argv[1]).read_text()
stats = json.loads(log[log.rindex("{"):log.rindex("}")+1])
assert abs(float(stats["input_i"]) + 19) < 0.3, stats
PY
for model in turbo sft; do
    "$bin/ace-step-ui" "$model" >"$tmp/server.log" 2>&1 &
    pid=$!
    for attempt in {1..120}; do
        if ! kill -0 "$pid" || (( attempt == 120 )); then
            tail -40 "$tmp/server.log" >&2
            exit 1
        fi
        if curl -fs --max-time 3 http://127.0.0.1:8001/v1/models | grep -q "acestep-v15-$model"; then
            break
        fi
        sleep 2
    done
    curl -fsS http://127.0.0.1:3000/ -o /dev/null
    steps=8
    if [[ $model == sft ]]; then steps=32; fi
    "$bin/ace-music" "Gentle instrumental jazz trio" "$tmp/$model.wav" --seed 41 --seconds 12 --steps "$steps"
    python3 - "$tmp/$model.wav" <<'PY'
import sys, wave
with wave.open(sys.argv[1]) as f:
    assert (f.getframerate(), f.getnchannels()) == (48000, 2)
    assert abs(f.getnframes() / f.getframerate() - 12) < 0.2
    assert any(f.readframes(f.getnframes()))
PY
    if [[ $model == turbo ]]; then
        # The UI uses Gradio's positional API, separate from the CLI endpoints.
        (
            export ACESTEP_PATH=$HOME/.local/share/audio-studio/ace
            cd "$HOME/.local/share/audio-studio/ui/server"
            node --import tsx --input-type=module <<'JS'
import {generateMusicViaAPI, getJobStatus} from './src/services/acestep.ts'
const {jobId} = await generateMusicViaAPI({
  style: 'Warm piano trio', customMode: true, instrumental: true,
  duration: 10, batchSize: 1, audioFormat: 'wav'
})
for (let i = 0; i < 150; i++) {
  await new Promise(resolve => setTimeout(resolve, 2000))
  const job = await getJobStatus(jobId)
  if (job.status === 'failed') throw new Error(job.error)
  if (job.status !== 'succeeded') continue
  const url = job.result.audioUrls[0]
  if (!url.startsWith('/audio/')) throw new Error('Missing local audio')
  const response = await fetch('http://127.0.0.1:3000' + url)
  const data = Buffer.from(await response.arrayBuffer())
  if (!response.ok || data.toString('ascii', 0, 4) !== 'RIFF') throw new Error('Expected WAV')
  process.exit(0)
}
throw new Error('UI generation timed out')
JS
        )
    fi
    stop_server
done
echo "Audio smoke test passed."
