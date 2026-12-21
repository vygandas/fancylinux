# FancyLinux documentation

[Project overview](../README.md) · [Contributor guide](../CONTRIBUTING.md) · [Roadmap](../TODO.md)

## Try FancyLinux

1. [Choose Desktop or Workstation](../README.md#choose-an-edition).
   Both installers let you explore the same live KDE Plasma desktop.
2. Download the `.pyz` and `.sha256` files for one edition from [GitHub Releases](https://github.com/vygandas/fancylinux/releases)
   and [prepare and verify the ISO](boot-usb.md#get-an-installer-iso).
3. [Boot from USB](boot-usb.md#write-the-usb-stick) or practice in
   [QEMU on Linux](self-hosting.md#test-installation-and-first-boot) or
   [VirtualBox on Windows](developer-preview.md#test-in-virtualbox-first).
4. [Check your installation](developer-preview.md#first-boot-and-updates)
   and see [which preview builds have been tested](developer-preview.md).

## Develop and test

- [Set up a Workstation](workstation.md) with Kitty, Zsh, Git, Docker and Node.js.
- [Run a first Node.js test](../README.md#try-a-local-coding-experiment)
  or [set up a project toolchain](project-toolchains.md).
- [Run OpenCode with a local model](opencode.md) and compare
  [Qwen3 model sizes](model-packs.md).

## Create content

| I want to… | Start here |
| --- | --- |
| Find an app for editing, design, animation, 3D or office work | [ArtCraft setup and app catalog](artcraft.md) |
| Save separate desktop and webcam recordings | [OBS scene setup and recording folders](obs.md) |
| Edit a thumbnail, remove a background or upscale an image | [Local image tools and ComfyUI](image-studio.md) |
| Clean up a microphone track or generate music | [Audio tools and ACE-Step](audio-studio.md) |
| Dictate into the focused app | [Voice typing on Plasma Wayland](dictation.md) |

Both dev8 editions install OBS from the USB. Online installation also
downloads all 19 ArtCraft apps from the official signed APT repository.
If you installed offline, connect and choose **Install ArtCraft** or run
`sudo fancy-install-artcraft`. The local image, audio and dictation tools
download their models separately.

## Customize and maintain the desktop

- [Desktop design](desktop.md), [wallpapers](../artwork/wallpapers/) and [Plasma components](../live/).
- [Slack and Discord packages](communications.md).
- [Btrfs snapshots and recovery](recovery.md) and [offline upgrades](offline-updates.md).

## Build and test the distribution

[Build an installer on Linux](self-hosting.md) or
[use GitHub Actions](self-hosting.md#build-with-github-actions). For the underlying
steps, see [packaging and signing](packages.md), [offline Ubuntu dependencies](dev-pack.md)
and [development tests](development.md).

The [disposable live ISO](live-test.md) and [persistent VM](installed-vm.md)
describe earlier development environments. Use the [versioned installer](boot-usb.md)
for a USB or a fresh installation.

The [Harness prototype](agents.md) and [its design notes](harness.md)
document an unfinished experiment with agent teams.
