# Local dictation on Plasma

From a FancyLinux checkout on Kubuntu 26.04 amd64 with Plasma Wayland and
system Python 3.14, run `make dictation` as your desktop user. The installer
downloads about 180 MB on first use and verifies SHA-256 checksums. It
caches the downloads under `.local/dictation/` in the checkout. The installed
files live in your home directory and work independently of the checkout.
This is an optional install, separate from the ISO build.

1. Click in a blank Kate document.
2. Tap and release **Ctrl + Super**. Speak after the recording cue.
3. Tap **Ctrl + Super** again and keep the field focused. Plasma may ask
   for remote control permission when eitype requests keyboard access.
   That permission lets the local helper send **Ctrl + V**. If declined,
   try pasting manually.
4. To discard an active recording, run `voxtype record cancel` or use the
   tray controls. Change the binding in **System Settings → Shortcuts →
   FancyLinux Dictation**.

[Voxtype](https://github.com/peteonrails/voxtype) uses the default microphone
and Whisper base.en on the CPU. Dictation works offline in English. Plasma
handles the shortcut. The service uses private copies of wl-clipboard and
the [eitype](https://github.com/Adam-D-Lewis/eitype) Python library.
The service starts at login. To stop it and disable automatic startup, run
`systemctl --user disable --now fancy-dictation.service`. To restart it,
run `systemctl --user enable --now fancy-dictation.service`.

## Limits

The paste goes to the focused field when transcription finishes. Avoid
password fields and switching windows during dictation. Apps that use a
different paste shortcut, including some terminals, may need manual paste.
Voxtype tries to restore the previous clipboard after 350 ms. Plasma's
clipboard history may retain the transcript. Voxtype history, failed audio
retention, undelivered text storage and transcript notifications are off.

Check `voxtype status` and `systemctl --user status fancy-dictation.service`
for problems. Re-running the installer refreshes the managed config and
restarts the service. Edit `live/dictation/config.toml` before reinstalling
to change the defaults.
