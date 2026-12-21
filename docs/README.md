# FancyLinux documentation

[Project overview](../README.md) · [Contributor guide](../CONTRIBUTING.md) · [Roadmap](../TODO.md)

## Start here

| I want to… | Read |
| --- | --- |
| Try the live desktop or install on a spare PC | [Get an ISO, verify it and boot from USB](boot-usb.md) |
| Test an installation in a virtual machine | [QEMU on Linux](self-hosting.md#test-installation-and-first-boot) or [VirtualBox on Windows](developer-preview.md#test-in-virtualbox-first) |
| Check a new installation | [First boot, GPU checks and updates](developer-preview.md#first-boot-and-updates) |
| Understand what has been tested | [Developer Preview build and hardware results](developer-preview.md) |
| Protect an installed system | [Btrfs snapshots and recovery](recovery.md) and [offline upgrades](offline-updates.md) |

## Use the desktop

- **Harness** · [Chat, agents and permissions](agents.md), [daily summaries](installed-vm.md#try-a-daily-summary) and [model packs](model-packs.md).
- **Creativity** · [OBS recording](obs.md), [audio tools](audio-studio.md), [image tools](image-studio.md) and [voice typing](dictation.md).
- **Development** · [Workstation defaults](workstation.md), [OpenCode](opencode.md) and [project toolchains](project-toolchains.md).
- **Communication** · [Slack and Discord packages](communications.md).

## Build and test

Start with [building an installer on Linux](self-hosting.md) or
[GitHub Actions](self-hosting.md#build-with-github-actions). For the underlying
steps, see [packaging and signing](packages.md), [offline Ubuntu dependencies](dev-pack.md)
and [development tests](development.md).

The [disposable live ISO](live-test.md) and [persistent VM](installed-vm.md)
describe earlier development environments. Use the [versioned installer](boot-usb.md)
for a USB or a fresh installation.

## Project direction

[Harness design](harness.md), [desktop design](desktop.md) and the
[ArtCraft checklist](artcraft.md) describe planned capabilities alongside
the current implementation. Check the [backlog](../TODO.md) for progress.
