# Local audio studio

Run `make audio-studio` from the checkout as your desktop user. The first
install needs internet access. This optional setup lives in your home directory
and adds no models to the FancyLinux ISO. It runs alongside WhisperX and
[dictation](dictation.md) in separate environments.

## Requirements

The tested machine runs amd64 Ubuntu with an RTX 5080 (16 GB), the NVIDIA
driver, Node 24, npm, Git, curl, Python 3.14 and FFmpeg with the `arnndn`
filter. Use Python 3.12 or later for the command line tools. Install a C++
toolchain and make for the SQLite binding if a prebuilt module is unavailable.
Allow about 22 GB for the installation plus space for download caches, temporary
audio and generated tracks. The installer uses uv to provide a separate
Python 3.12 environment for ACE-Step.

Close ACE-Step before rerunning the installer. It reinstalls npm dependencies
and preserves the local database and session secret. It stops if a different
skill already occupies either global skill path. Start a new Codex or Claude
Code session to discover `podcast-audio` and `ace-music`.

## Clean a microphone recording

Use `ffprobe recording.mkv` to identify the microphone. Count only audio streams
starting from zero. For example, when desktop sound is first and the microphone
is second, run

```bash
~/.local/bin/podcast-clean recording.mkv voice.wav --track 1
```

The default uses [DeepFilterNet](https://github.com/Rikorose/DeepFilterNet)
with delay compensation, a 70 Hz high-pass filter, gentle compression and
two-pass normalization targeting −19 LUFS and −1.5 dBTP. Output is a new
48 kHz mono 24-bit WAV. Use `--denoise-only` for a stem to mix later.
Try `--model rnnoise` for the [alternative noise filter](https://github.com/GregorR/rnnoise-models)
or `--model none` for leveling alone. Preserve the original and check sync
and intelligibility before replacing the microphone track in an edit.
Keep music and desktop audio separate.

## Generate a cue

Open **ACE-Step UI** from the application menu or start
`~/.local/bin/ace-step-ui` in a terminal. The default model is Turbo.
Wait for the models to load, then visit [ACE-Step UI](http://127.0.0.1:3000)
or use another terminal to run

```bash
~/.local/bin/ace-music "Instrumental jazz trio, brushed drums, quiet ending" intro.wav --seconds 12 --seed 41
```

Add `--lyrics lyrics.txt` for vocals or `--thinking` for 5Hz 1.7B language
model planning. For SFT, stop the server with Ctrl+C, restart with
`~/.local/bin/ace-step-ui sft` and use `--steps 32`. The two models share
the same ports and GPU. Stop the server to release GPU memory for WhisperX.

The [UI](https://github.com/fspecii/ace-step-ui) uses ports 3000 and 3001.
The [ACE-Step 1.5](https://github.com/ACE-Music/ACE-Step-1.5) Gradio server
and API use port 8001. All three bind to loopback. The UI patch maps the
text-to-music controls to the pinned Gradio version and uses local CSS.
Use [native Gradio](http://127.0.0.1:8001) for advanced tasks such as repainting.
Prompts, outputs and the UI library can persist under
`~/.local/share/audio-studio`. Keep that directory private.

## Verify the install

With the servers stopped, run `make smoke-audio`. This checks the shared
skills, audio format and duration, loudness and a short local generation
on each checkpoint. The test removes its temporary exports. The server
may retain its own copies of the test tracks.

The [installer](../scripts/install-audio-studio.sh) pins source commits,
model revisions and binary checksums. The launchers, UI patch, desktop
entry and skill sources live under [live/audio-studio](../live/audio-studio).
Downloads, credentials, the SQLite library and generated WAVs stay outside Git.
