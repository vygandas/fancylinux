# FancyLinux

[![CI](https://github.com/vygandas/fancylinux/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/vygandas/fancylinux/actions/workflows/ci.yml)
**Developer Preview · amd64 · KDE Plasma**

FancyLinux is a Kubuntu 26.04 LTS desktop with a local AI assistant called
**Fancy**. Open **Harness** to ask about a document, give a specialist its
own tools, or schedule a daily summary that you can edit in Kate. The
bundled Qwen3 0.6B model runs offline on the CPU or a supported Vulkan GPU.

**[Boot from USB](docs/boot-usb.md)** · **[Build an ISO](docs/self-hosting.md)** · **[Explore the docs](docs/README.md)** · **[Contribute](CONTRIBUTING.md)**

![FancyLinux running Harness offline, with a note attached and a reply from the Notes agent](docs/images/harness-chat.png)

## Try the preview

1. **Choose an edition.** Desktop includes Harness, the starter model and
   [OBS Studio with three filters](docs/obs.md). [Workstation](docs/workstation.md)
   adds Git, Docker, Node.js, Kitty, Zsh, OpenCode and extra OBS plugins.
   The live session is the same for both editions. OBS and the Workstation
   tools are installed to disk.
2. **Get the installer.** [Build locally](docs/self-hosting.md)
   or download the ISO and its checksum from a trusted
   [GitHub Actions build](docs/boot-usb.md#get-an-installer-iso) when available.
   These are development builds with disposable package signing keys.
3. **Start in a VM or on a spare PC.** Try [QEMU](docs/self-hosting.md#test-installation-and-first-boot)
   or [VirtualBox](docs/developer-preview.md#test-in-virtualbox-first), or
   [verify the ISO and write a bootable USB](docs/boot-usb.md). You can
   explore the live desktop without installing.

> [!WARNING]
> Flashing a USB erases the selected stick. Installing to a disk can erase
> its contents too. Back up your data and check the target drive at each
> step. A fresh dev6 installation and Secure Boot still need testing.
> See the [preview test results](docs/developer-preview.md).

## Ask Fancy about a note

Press **Super + Space** and choose **Chat with Fancy**. Attach
[`Documents/Studio handoff.md`](live/Studio%20handoff.md) and ask
*“Who owns the captions and when are they due?”* Check the answer against
the note. Leo is responsible for captions by Friday.

In **Harness → Routine**, use **Run now** to save a Markdown summary.
Open it from [History](docs/images/harness-history.png), edit it, and
run the routine again. Harness preserves your edits. Chat messages clear
when you quit. On an installed system, saved documents, preferences and
routine history survive a restart.

See [agent permissions and desktop controls](docs/agents.md), [larger local
models](docs/model-packs.md) and [scheduled summaries](docs/installed-vm.md#try-a-daily-summary).
Optional tools add [voice typing](docs/dictation.md), [audio production](docs/audio-studio.md)
and [image generation](docs/image-studio.md) after installation.

## Build from source

On a Linux amd64 machine with the [build dependencies](docs/self-hosting.md#set-up-the-checkout)
and about 50 GiB free, run these commands as a regular user for Desktop.

```bash
git clone https://github.com/vygandas/fancylinux.git
cd fancylinux
make test
make prepare-base prepare prepare-obs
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
Review the [packaging notes](docs/packages.md#future-release-channel)
before redistributing an image.
