---
name: ace-music
description: Create local music, songs with lyrics, instrumental cues, podcast intros and background scores using ACE-Step 1.5 Turbo, SFT, the 5Hz 1.7B language model and ACE-Step UI.
---

Check `curl -fsS http://127.0.0.1:8001/health`. If absent, run `~/.local/bin/ace-step-ui` in a persistent terminal and wait for health. The browser UI is http://127.0.0.1:3000 and the native Gradio controls are on http://127.0.0.1:8001. Model startup can take a minute. Keep the servers local. Reuse an existing instance. Stop only a server you started with Ctrl+C when finished to release GPU memory.

For a quick instrumental use
```bash
~/.local/bin/ace-music "Instrumental, muted bass and brushed drums, 95 BPM, restrained under dialogue, clean ending" cue.wav --seconds 30 --seed 42
```
Specify instrumentation, mood, tempo, arc and ending. Use an unused WAV path. Add --lyrics song.txt for vocals with section tags and --thinking for language model planning. Use Turbo with 8 steps for drafts. For SFT start with `~/.local/bin/ace-step-ui sft` and use --steps 32. Run one model at a time. Avoid running WhisperX simultaneously if GPU memory is tight.

Check the WAV with ffprobe, verify actual duration and listen for unwanted vocals or abrupt endings when possible. Keep the full generation and make separate trims, fades or loops for editing. Record the model, prompt, seed and settings. Store music and dialogue as separate tracks.
