# FancyLinux backlog

[Project overview](README.md) · [Desktop design](docs/desktop.md) · [Development plan](docs/development.md)

The target is a fresh installation where chat and dictation work on the
first boot with the network disconnected. Checked items are working in the
[live desktop preview](docs/live-test.md).

## Harness

The [Harness design](docs/harness.md) covers the operating system, desktop
tools, local models and how a task moves from assignment to a verified result.

- [ ] Accept one-time tasks, recurring schedules such as every weekday and
  event triggers. Save the goal, scope and completion criteria for each job.
- [ ] Build local screen and window observation tools. Combine accessible
  UI elements with screenshots, OCR and vision models.
- [ ] Support mouse movement, clicking, dragging, scrolling, typing and
  shortcuts with a check that input goes to the intended app.
- [ ] Explore optional system audio and microphone input with separate
  controls, an active indicator and a stop action.
- [ ] Load and switch local models on demand for vision, speech and reasoning.
- [ ] Run background jobs in an isolated session while the user works. Add
  pause, takeover, recovery after interruption and a local history of results.
- [x] Run a one-time offline summary, verify the saved file and open it in
  Kate. Keep the original unchanged and preserve edits across retries.
- [ ] Demonstrate the offline daily note task, then the recording-to-brief
  routine. Verify saved output before reporting success.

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

- [ ] **WhisperX** — package the speech engine and model files for offline
  transcription. Test it on a recording made in OBS.
- [ ] **Google Chrome**, **Firefox**, **Chromium** and **Brave** — include all
  four browsers and let the user choose the default.
- [ ] **Visual Studio Code** — include the Microsoft build and test opening a
  local project from Dolphin.
- [ ] Record the source, version, update method and redistribution terms for
  each package and model before sharing an ISO. Measure the installed size.

### OBS Studio and filters

- [ ] Preinstall **OBS Studio** and test screen, window, webcam and microphone
  capture on Plasma Wayland.
- [ ] Include a **Shadow** filter for the camera overlay and floating windows.
- [ ] Include **Advanced Masks** for rounded camera corners and custom cutouts.
- [ ] Include **Source Record** and a sample scene with separate desktop and
  webcam sources. Record the clean desktop and camera to independent files
  during the same take so they can be edited separately.
- [ ] Verify all three plugins load with the packaged Linux build of OBS.
  Record a five-minute test, play both files back and check audio sync at
  the start and end. Confirm the camera overlay stays off the desktop track.

### Developer tools

- [ ] Preinstall Node.js LTS with **npm**, **pnpm** and **Yarn**.
- [ ] Include **OpenSpec** and **Beads** for specifications and task tracking.
- [ ] Include **OpenAI Codex CLI** and **Claude Code**. Keep sign-in optional
  and leave credentials out of the image. Keep the offline desktop assistant
  independent of these tools.
- [ ] Pin versions in the build manifest. On a clean account, verify every
  CLI starts from Konsole and the VS Code terminal with no first-run download.

## Local models and chat

- [ ] Preinstall multiple local LLMs. Start by comparing the four-bit Qwen3
  8B and 14B candidates in the [development plan](docs/development.md).
  Measure response time and peak VRAM on the 5080 and the target PC.
- [ ] Test a shared local model service with `llama.cpp`. Let chat and the
  launcher use the same loaded model. Check whether dictation still works
  while the larger model is running.
- [ ] Try existing open-source chat clients before building one. Compare
  candidates such as Jan and GPT4All for offline startup, local model
  switching, conversation privacy and integration with Plasma.
- [ ] Open chat from **Super + Space**. Show the selected model, provide a
  stop button and keep ordinary app search available when the model unloads.
- [ ] **Evaluate LangChain Deep Agents CLI** for multi-step tasks. Compare
  it with direct local model calls on the same note-summary and file-sorting
  tasks. Check local tool calling, latency, offline operation, file scope
  and approval before changes. Keep this choice open until tested.

## System-wide dictation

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
