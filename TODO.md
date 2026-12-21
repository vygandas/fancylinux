# FancyLinux backlog

[Project overview](README.md) · [Desktop design](docs/desktop.md) · [Development plan](docs/development.md)

The goal is to go from a fresh install to a first experiment quickly.
Try a local agent, build and test some code, then record and edit a demo.
Checked items record completed builds, package checks or VM tests.
See [Developer Preview results](docs/developer-preview.md)
for the scope of each installer test.

## Installation

- [x] Boot FancyLinux from a writable EFI virtual disk with no DVD or network.
  Verify that the result, history and paused schedule survive a reboot.
- [x] Build a hybrid BIOS/UEFI [installer](docs/developer-preview.md) with
  Calamares, a password-protected user, optional LUKS2 and a Btrfs layout.
- [x] Build and test a signed offline [APT archive](docs/packages.md) and
  package the Updates app, Driver Manager shortcut and GPU check.
- [x] Verify encrypted boot without installation media, login, screen locking
  and offline chat on the installed guest.
- [x] Apply an authenticated offline upgrade to an existing account in the VM.
- [x] Restore an [encrypted Btrfs snapshot](docs/images/preview-recovery.png)
  on dev2. Confirm a later system marker disappears, a later home file
  survives, and reboot, unlock and login work.
- [ ] Exercise an interrupted update and a changed boot partition on a
  disposable disk using the [recovery checklist](docs/recovery.md#acceptance-test).
- [x] Verify the signed archive on the dev3 ISO and the 52-package offline install plan
  with the [workstation smoke test](tests/smoke-workstation.sh).
- [x] Complete a fresh dev3 VM installation, reboot without the ISO and
  [check the developer tools and local coding session](docs/images/workstation-tools.png)
  as the new user.
- [ ] Check the [release downloads](docs/boot-usb.md#get-an-installer-iso) for
  both editions on Linux, macOS and Windows. Test a new Kubuntu download
  and reuse of a verified base. Compare the final ISO hashes with the notes.
- [ ] Complete fresh dev8 installations of Desktop and Workstation in an
  offline VM. Check startup without the USB, local inference and OBS.
  Test Secure Boot separately on supported hardware.
- [ ] Set up a long-lived release signing process and publish verified
  updates and checksums under fancylinux.com.
- [x] Verify dev4 Qwen3 inference on the second PC's RTX 2070 SUPER using
  Mesa NVK. The bundled model ran 29/29 layers on the GPU.
- [ ] Repeat the GPU check after a fresh dev4 install with networking disconnected.

## Harness

[Harness](docs/harness.md) is an unfinished agent prototype. The items
below track individual experiments.

- [x] Make Fancy the main orchestrator. Let users [build specialists](docs/agents.md)
  with prompts, tool permissions and nested teams. Allow direct
  chats and named handoffs. Show the path and actual tools used.
- [ ] Allow a parent to review a specialist's result, ask follow-up questions
  and combine several independent answers. Keep a shared budget for each run.
- [ ] Preview file changes in chat, require approval for the specific change,
  verify the result and offer undo.
- [ ] Accept one-time tasks, recurring schedules such as every weekday and
  event triggers. Save the goal, scope and completion criteria for each job.
- [ ] Verify public browser research on the installed guest with a linked
  source. Keep a clear distinction between a thread and an indexed preview.
- [x] Move the pointer, click, drag and capture the screen from Harness
  inside Plasma through a temporary desktop portal session.
- [ ] Combine local screen OCR with accessible UI elements and a vision model.
- [ ] Read the active document name in Kate. Test focus changes, moved
  windows and a locked session.
- [ ] Verify pointer actions across applications. Add scrolling, typing and
  shortcuts with a check that input goes to the intended app. Require
  approval for destructive actions and stop when the target is uncertain.
- [ ] Explore optional system audio and microphone input with separate
  controls, an active indicator and a stop action.
- [ ] Load and switch local models on demand for vision, speech and reasoning.
- [ ] Run background jobs in an isolated session while the user works. Add
  pause, takeover, recovery after interruption and a local history of results.
- [x] Run a one-time offline summary, verify the saved file and open it in
  Kate. Keep the original unchanged and preserve edits across retries.
- [x] Schedule the offline note task in Harness, pause it and open results
  from the local history.
- [ ] Demonstrate the recording-to-brief routine. Verify saved output
  before reporting success.

## Window styling and terminal

- [x] Give floating windows more rounded, macOS-inspired corners and softer
  shadows. The frame uses a 21 px radius and square maximized windows.
- [x] Add colored window controls at the top left with symbols on hover.
  Verify red for close (×), amber for minimize (−) and green for maximize
  or restore (+).
- [x] Give Dolphin's sidebar, toolbar and window buttons more room. Keep
  the silver gradient subtle and vary the blur across the launcher and dock.
- [x] Give the note picker a glass sidebar, a grid and list view, and
  keyboard search. Keep folder rows free of file sizes.
- [ ] Bring the same design to the system file dialogs used by other apps.
- [ ] Check tiled and inactive windows and add a light theme.
- [ ] Check the window styling in browsers, VS Code and OBS. Identify
  apps that draw their own title bars and need separate settings.
- [x] Create a [Konsole profile](docs/images/dusk-terminal.png) with a navy
  palette, 16 px margins, IBM Plex Mono and a compact working-directory prompt.
- [ ] Try subtle terminal transparency, Git branch and last command status.
  Test tabs, splits, contrast and the coding CLIs in a long session before
  deciding whether to switch terminals.

## Preinstalled apps

- [x] Include [ArtCraft setup](docs/artcraft.md) in both dev8 editions.
  Fetch Studio, Launcher and all 17 Crafting Apps from the official signed
  APT repository. Keep vendor applications off the ISO.
- [ ] Test automatic downloads during a connected installation. Repeat
  after an offline installation using **Install ArtCraft**. Check retry
  after a network interruption and update an older system.
- [ ] Launch each app, save and reopen projects and verify that settings
  survive an update with `sudo fancy-install-artcraft`.
- [ ] Run the [catalog check](docs/artcraft.md#check-before-every-iso-and-update-release)
  before each release. Review new apps, signing key changes and licenses.
- [ ] Test driving the ArtCraft apps from Harness, opening the same editable
  project by hand and continuing where the agent left off.
- [ ] **WhisperX** — package the speech engine and model files for offline
  transcription. Test it on a recording made in OBS.
- [ ] **Google Chrome**, **Firefox**, **Chromium** and **Brave** — include all
  four browsers and let the user choose the default.
- [ ] **Visual Studio Code** — include the Microsoft build and test opening a
  local project from Dolphin.
- [x] Provide a [download and verification helper](docs/communications.md)
  for Slack and Discord. Leave installation and account sign-in to the user.
- [ ] Record the source, version, update method and redistribution terms for
  each package and model before sharing an ISO. Measure the installed size.

### OBS Studio and filters

- [x] Preinstall [OBS Studio](docs/obs.md) on both dev5 editions.
- [x] Include **Stroke Glow Shadow** for the camera overlay and floating windows.
- [x] Include **Advanced Masks** for rounded camera corners and custom cutouts.
- [x] Include **Source Record** and a [sample scene](live/obs-studio.json)
  with separate desktop and webcam sources.
- [x] Verify all three plugins load and check [independent recordings](tests/smoke-obs.sh)
  with synthetic sources. The five-minute test kept the overlay off the desktop file.
- [ ] On a fresh Plasma Wayland install, test screen, window, webcam and
  microphone capture. Play both real recordings back and check audio sync
  at the beginning and end of a five-minute take.

### Developer tools

- [x] Package [workstation tools](docs/workstation.md) for dev3, including
  Git, Git LFS, GitHub CLI, build-essential, Python 3 and Docker with
  Compose v2 and Buildx.
- [x] Package Node 24.24.0 with **npm**, **Corepack**, **pnpm 10.33.0**
  and **Yarn 1.22.22**. Check their versions offline.
- [x] Package OpenCode 1.19.6, the local `fancy-code` launcher and CPU
  and Vulkan model servers.
- [ ] Validate both [project toolchains](docs/project-toolchains.md)
  in a fresh installed account with disposable development data.
- [ ] Include **OpenSpec** and **Beads** for specifications and task tracking.
- [ ] Include **OpenAI Codex CLI** and **Claude Code**. Keep sign-in optional
  and leave credentials out of the image. Keep the offline desktop assistant
  independent of these tools.
- [ ] Pin versions in the build manifest. On a clean account, verify every
  CLI starts from Konsole and the VS Code terminal with no first-run download.

## Local models and chat

- [ ] Preinstall multiple local LLMs. Start with four-bit Qwen3 4B and
  compare 8B and 14B candidates in the [development plan](docs/development.md).
  Measure response time and peak VRAM on the 5080 and the target PC.
- [ ] Test a shared local model service with `llama.cpp`. Let chat and the
  launcher use the same loaded model. Check whether dictation still works
  while the larger model is running.
- [ ] Compare the native chat with open-source clients such as Jan and
  GPT4All for offline startup, local model
  switching, conversation privacy and integration with Plasma.
- [x] Open chat from **Super + Space**. Show the selected model, provide a
  stop button and keep ordinary app search available when the model unloads.
- [x] Choose among tested dense Qwen3 GGUFs using available RAM and VRAM.
  Enable automatic NVIDIA Vulkan layer placement with CPU fallback.
- [ ] Benchmark throughput, context size, tool accuracy and simultaneous OBS
  recording on the two physical GPUs before recommending a model.
- [ ] **Evaluate LangChain Deep Agents CLI** for multi-step tasks. Compare
  it with direct local model calls on the same note-summary and file-sorting
  tasks. Check local tool calling, latency, offline operation, file scope
  and approval before changes. Keep this choice open until tested.

## System-wide dictation

The [Voxtype prototype](docs/dictation.md) installs per user with `make dictation`.
Bundling it for offline first boot and the checks below remain open.

Build a free, local alternative to Wispr Flow. The user should be able to
dictate directly into the app they are already using.

- [ ] Prototype **Ctrl + Win** (**Ctrl + Super** in Plasma). Tap once to
  start recording and again to finish. Try hold-to-talk as an option.
  Check that other shortcuts using those modifiers still work.
- [ ] Show a small recording indicator without stealing focus. **Esc** cancels
  and discards the recording.
- [ ] Transcribe locally. Compare WhisperX with a lighter speech engine for
  short phrases and measure the delay between stopping and text appearing.
- [ ] Insert text at the original caret under Wayland. Preserve the clipboard.
  If focus changes, hold the transcript for review before inserting it.
- [ ] Skip password fields, keep audio and transcripts out of logs and
  discard temporary audio by default.
- [ ] Test dictation in Kate, VS Code, chat and a text field in each browser.
  Include two sentences, punctuation, cancellation and switching windows.

## End-to-end test

- [ ] Boot a clean installation offline. Record a clip, transcribe it,
  summarize it in chat with two different models, then dictate an edit into
  VS Code. Verify the whole sequence works without sign-in, downloads or
  paid API keys.
