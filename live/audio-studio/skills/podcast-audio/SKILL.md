---
name: podcast-audio
description: Clean noisy speech, podcast dialogue, OBS microphone tracks and voiceovers locally with DeepFilterNet or RNNoise. Level speech, measure loudness and prepare synchronized WAV files for video editing.
---

Inspect streams with ffprobe. Use a single microphone stream per pass. The command downmixes that stream to mono. Split independent speakers on separate channels first. Preserve original media and timestamps. Avoid speech filters on music, desktop audio or the full mix.

Run `~/.local/bin/podcast-clean recording.mkv voice.wav --track 0` with the zero-based audio stream index. Default DeepFilterNet attenuation is limited to 15 dB. It applies a 70 Hz high-pass, gentle compression and two-pass loudness normalization targeting -19 LUFS mono and -1.5 dBTP. Output is 48 kHz mono 24-bit PCM.
Use --denoise-only for a stem to mix later. Try --model rnnoise for a different noise profile or --model none for mastering clean dialogue. Use --lufs for an explicit mono target. Compare a short representative section first. Listen for chopped consonants, metallic tails, pumping and room echo. Denoising cannot reliably repair clipped speech.

Check duration and sync against the original stream. Measure the result with `ffmpeg -hide_banner -i voice.wav -af loudnorm=print_format=json -f null -` and report input_i and input_tp. Keep music separate until mixdown. Measure the final mix independently. Use the whisperx skill for captions and speaker labels.
