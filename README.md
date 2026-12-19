# FancyLinux

FancyLinux is a personal Linux distribution and part of [Harness](docs/harness.md).
The aim is to install it on a regular computer and give it a one-time job
or a daily routine. Harness will use local models and desktop applications
to do the work, check the result and show what it completed. Everyday tasks
should keep working with the network disconnected.

**Development · dev6**

On Plasma Wayland, run `make dictation` for [offline voice typing](docs/dictation.md).
Tap **Ctrl + Super** to start and again to paste into the focused field.

Run `make audio-studio` for [podcast cleanup and local music generation](docs/audio-studio.md)
with ACE-Step UI and global Codex and Claude skills.

Use `make image-studio` for [local thumbnail generation, reference edits,
transparent cutouts and upscaling](docs/image-studio.md) with ComfyUI.

The [Workstation defaults](docs/workstation.md#workstation-defaults-in-dev6)
now include Kitty, Zsh, extra OBS plugins and a read-only `fancy-doctor` check.
Both editions use lighter window effects. A fresh dev6 installation still needs testing.

**Previous builds · 16 December 2026**

Both dev5 installers now preinstall [OBS Studio](docs/obs.md) with
Stroke Glow Shadow, Advanced Masks and Source Record. The optional
scene collection records separate desktop and webcam files alongside
the composite.

The [dev4 workstation](docs/developer-preview.md) now runs on a dedicated
Ryzen 7 2700X PC with a GeForce RTX 2070 SUPER. The Harness test ran
all 29 layers of the bundled Qwen3 0.6B model on that card using Mesa NVK.
Both installer editions include the Vulkan runner, driver and firmware.
Open **Updates → Test GPU** or run `fancy-gpu-test` to verify local inference.
The [workstation edition](docs/workstation.md) also includes Git, Git LFS,
GitHub CLI, Docker, Node 24 and OpenCode with a local model.

On the [persistent VM](docs/installed-vm.md), **Harness** opens to
[private local chat](docs/agents.md). Talk to Fancy, the OS orchestrator,
or address a specialist directly. Choose **Agents** to give a specialist
its own system prompt, tools and team. **Models** checks the hardware and
available local models. Chat runs locally. The optional [research browser](docs/agents.md#public-research)
needs a network connection. [Desktop commands](docs/agents.md#desktop-commands)
use the Linux session's own permissions.

![Fancy and the Notes agent in the offline chat](docs/images/harness-chat.png)

Press **Super + Space** and choose **Chat with Fancy** to return. For the
existing [daily summary](docs/images/harness-control.png), choose **Routine**
in Harness. Chat messages clear on quit. Agent profiles, model preferences,
routine history and saved Markdown files survive a reboot.
The [Developer Preview](docs/developer-preview.md) adds an installer,
signed offline packages and a native Updates window. Keep the
[disposable live ISO](docs/live-test.md) for quick UI experiments.

See the [run history](docs/images/harness-history.png), [note picker](docs/images/harness-picker.png),
[note list](docs/images/harness-documents.png) and [offline summary](docs/images/harness-summary.png).
Earlier VirtualBox captures show the Silver [wallpaper picker](docs/images/silver-glass.png)
and [file manager](docs/images/silver-files.png) and the Dusk [terminal](docs/images/dusk-terminal.png).

## What we decided

| Decision | Why |
| --- | --- |
| Make the whole operating system part of Harness. | Tasks can span apps, run on a schedule and produce results the user can inspect on the desktop. |
| Start with [Kubuntu 26.04 LTS](https://kubuntu.org/download/) and [KDE Plasma](https://kde.org/plasma-desktop/). | Keep Ubuntu's package ecosystem and updates while giving us control over the desktop. |
| Make the assistant local and available across apps. | Asking about a document should work without an account, internet access or a second computer. |
| Preinstall the [entire ArtCraft suite](docs/artcraft.md) and check for additions every release. | Describe a project to Harness, then open and refine its work in the same creative and coding tools. |
| Keep everyday tasks easy with or without AI. | Opening an app, browsing files and changing settings should work even while the model is unloaded. |
| Develop on Windows and test Linux in a virtual machine. | We can try a new desktop or a clean install without disturbing the other PC. |
| Build an installable ISO from versioned packages and configuration. | The same changes can go into a fresh installation or an update to an existing one. |

## Next milestone

Verify GPU inference on a fresh [dev4 installation](docs/developer-preview.md)
with networking disconnected. Test [automatic model selection](docs/agents.md#how-automatic-chooses)
under load on the RTX 2070 SUPER. Start with the [4B pack](docs/model-packs.md)
before trying 8B.
Track new creative tools using the [ArtCraft release checklist](docs/artcraft.md).

## Project notes

- [Workstation tools](docs/workstation.md) and [project setup](docs/project-toolchains.md)
  cover the development environment. The [Slack and Discord helper](docs/communications.md)
  downloads and verifies packages for optional installation.
- [Build on FancyLinux](docs/self-hosting.md), [package updates](docs/packages.md)
  and [snapshot recovery](docs/recovery.md) cover the release workflow.
- [Persistent VM](docs/installed-vm.md) covers the disk build, the offline
  routine and the reboot test.
- [Chat and agent teams](docs/agents.md) explains how to build a specialist
  with subagents, control tool access and select a local model.
- [Harness design](docs/harness.md) describes how the OS will see and use
  applications, select local models and verify a scheduled task.
- [Feature backlog](TODO.md) tracks preinstalled apps, local models and chat,
  the optional Deep Agents CLI evaluation and system-wide dictation.
- [Desktop and assistant](docs/desktop.md) covers the original design, what
  to keep, and how Fancy should handle a request that changes files.
- [Development and releases](docs/development.md) covers the two PCs, the
  daily workflow, the USB installer and the decisions that still need testing.
