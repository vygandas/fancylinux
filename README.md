# FancyLinux

[![CI](https://github.com/vygandas/fancylinux/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/vygandas/fancylinux/actions/workflows/ci.yml)

**Developer Preview · Kubuntu 26.04 LTS · KDE Plasma · amd64**

FancyLinux is a desktop for trying ideas quickly. Build a prototype, ask
a local LLM agent why a test failed, then record your screen in OBS and
cut a demo in FilmCraft. The custom Plasma desktop pairs illustrated wallpapers
with a floating dock and a keyboard launcher. Press **Super + Space** to
find an app.

**[Boot from USB](docs/boot-usb.md)** · **[Build an ISO](docs/self-hosting.md)** · **[Explore the docs](docs/README.md)** · **[Contribute](CONTRIBUTING.md)**

![Dolphin in the FancyLinux Dusk theme, with a floating dock and the Sunset lake wallpaper](docs/images/dusk-files.png)

## Choose an edition

| Edition | What you get after installation |
| --- | --- |
| **Desktop** | Plasma, [OBS Studio](docs/obs.md) with three recording plugins, the [ArtCraft suite](docs/artcraft.md) and a local Qwen3 model. |
| **[Workstation](docs/workstation.md)** | Everything in Desktop plus Kitty, Zsh, Git, Git LFS, GitHub CLI, Python 3, build-essential, Docker Engine and Compose, Node.js 24, pnpm, Yarn, OpenCode and extra OBS plugins. |

Choose **Workstation** to start coding with OpenCode and Docker. Both dev7
images boot the same live desktop. The signed package archive on the USB
provides OBS, all 19 ArtCraft packages and, on Workstation, the developer
tools for offline installation. These apps appear after you install to disk.

[Build an ISO locally](docs/self-hosting.md#make-the-installer). The
[GitHub Actions builds](docs/self-hosting.md#build-with-github-actions)
verify the images with uploads off by default. Test yours in
[QEMU](docs/self-hosting.md#test-installation-and-first-boot)
or [VirtualBox](docs/developer-preview.md#test-in-virtualbox-first) before
[flashing a USB stick](docs/boot-usb.md).

> [!WARNING]
> Flashing erases the selected USB stick. Installing can erase the target
> disk. Back up your data and use a spare drive. A fresh dev7 installation
> and Secure Boot still need testing. See the [preview results](docs/developer-preview.md).

## Try a local coding experiment

On an installed **Workstation**, open Kitty and paste this test. It uses
Node's built-in test runner and needs no package downloads.

```bash
node <<'JS'
const test = require('node:test')
const assert = require('node:assert/strict')
const frames = (seconds, fps) => Math.round(seconds * fps)
test('a 12-second intro at 30 fps', () => assert.equal(frames(12, 30), 360))
JS
```

Change `frames(12, 30)` to `frames(12, 24)` and run the test again. It should
report 288 frames against the expected 360. Open **OpenCode (local)**, paste
the JavaScript and test output, and ask why the test failed.

Run `fancy-code --check` to verify [OpenCode's local connection](docs/opencode.md).
The bundled Qwen3 0.6B runs offline through llama.cpp on the CPU or a supported
Vulkan GPU. Try the optional [Qwen3 4B and 8B packs](docs/model-packs.md) for
larger tasks. Review proposed edits and commands before approving them.

## Record and edit a demo

Import the [OBS scene collection](docs/obs.md#record-a-desktop-and-camera-separately)
to save the desktop, webcam and combined recording in one folder per take.
Edit the footage in **FilmCraft**, design a thumbnail in **PhotoCraft** or
draw a title in **VectorCraft**.

### Included ArtCraft apps

| Task | Apps |
| --- | --- |
| Generate images and video, compose scenes | ArtCraft Studio |
| Manage apps | ArtCraft Launcher |
| Edit photos and draw illustrations | PhotoCraft, LightCraft, VectorCraft |
| Edit video, motion graphics, animation and sound | FilmCraft, EffectCraft, AniCraft, SoundCraft |
| Design layouts, interfaces and PDFs | DesignCraft, FigCraft, PdfCraft |
| Create textures, materials and CAD drawings | TextureCraft, MaterialCraft, CADCraft |
| Write documents, prepare slides and work with spreadsheets | WordCraft, DeckCraft, GridCraft |
| Prototype software | Craft Anything |

[ArtCraft Studio](docs/artcraft.md) may require an internet connection, an account and credits
for generation. The ISO includes no offline video generation model.

### Optional local models

Install these tools from a checkout after booting the installed system.
The initial setup downloads models. Check each guide for GPU and disk requirements.

| Task | Local tools | Install |
| --- | --- | --- |
| [Generate and edit thumbnails](docs/image-studio.md) | ComfyUI, FLUX.2 Klein 4B, Z-Image Turbo, BEN2 and Real-ESRGAN | `make image-studio` |
| [Clean up speech and generate music](docs/audio-studio.md) | DeepFilterNet, RNNoise and ACE-Step 1.5 | `make audio-studio` |
| [Dictate in English](docs/dictation.md) | Voxtype and Whisper base.en | `make dictation` |

For research and evaluation, the [Image Studio guide](docs/image-studio.md#install)
also covers Qwen Image 2.1 Turbo and its license.

## Build from source

On a Linux amd64 machine with the [build dependencies and free space](docs/self-hosting.md#set-up-the-checkout),
run these commands as a regular user for Desktop.

```bash
git clone https://github.com/vygandas/fancylinux.git
cd fancylinux
make test
make prepare-base
make prepare prepare-obs prepare-artcraft
make installer
(cd .local/iso && sha256sum --check FancyLinux-*.iso.sha256)
```

Preparation downloads several gigabytes. The build then works offline.
For Workstation, use the [Workstation build steps](docs/self-hosting.md#workstation).
Both editions write `FancyLinux-<version>.iso` and `.iso.sha256` under
`.local/iso/`. Use a fresh version for each new build.

## Get involved

[Report a bug or suggest a feature](https://github.com/vygandas/fancylinux/issues/new/choose),
look through the [roadmap](TODO.md), or start with the
[contributor guide](CONTRIBUTING.md). For sensitive issues, follow the
[security reporting instructions](SECURITY.md).

## License

FancyLinux's original code is licensed under the
[GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`).

You may use and modify the code, including for commercial purposes.
If you distribute a modified version of the covered software, you must
license it under GPLv3 and make the corresponding source available to
recipients. Private changes can stay private. Contributions back to
FancyLinux are welcome and voluntary.

Third-party software, models and assets retain their respective licenses.
Review the [ArtCraft notices](docs/artcraft.md#updates-and-redistribution)
and [packaging notes](docs/packages.md#future-release-channel) before
redistributing an image.
