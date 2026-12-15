# Development and releases

[FancyLinux](../README.md) · Initial plan, 15 December 2026

Today we [build a live ISO](live-test.md#rebuild-on-a-fresh-checkout) with
the desktop files layered over Kubuntu. The plan is to package those files
as Debian packages (`.deb`) for daily updates and put the same packages on
the installable image (`.iso`). A clean build should never need a copy of
a developer's home directory or a snapshot of the development VM.

## Where the work happens

| Environment | Role |
| --- | --- |
| Windows development PC · 128 GB RAM, RTX 5080 with 16 GB VRAM | Edit the project and benchmark local models on the GPU. |
| WSL2 · Ubuntu 24.04 | Run quick Linux checks and packaging tests. Build release packages in a clean environment matching Kubuntu 26.04. |
| VirtualBox · Kubuntu 26.04 live VM | Test the full Plasma session, login and shortcuts. The [live test](live-test.md) runs with one virtual CPU, 8 GB RAM and no disk. |
| Second PC · 32 GB RAM, probably a desktop RTX 4080 | Verify the GPU model and video memory, then test the Linux driver and offline assistant on the intended hardware. |

The development PC already has WSL2 and Hyper-V. We built and unpacked a
temporary test package in WSL and verified its contents. The Windows build
of `llama.cpp` detected the RTX 5080. We have yet to measure model performance
or test GPU access inside a Linux VM.

## Planned package workflow

1. Keep desktop defaults, artwork, assistant code and build scripts in Git.
   Start with Plasma configuration and use Qt 6 and QML for custom UI.
2. Package the desktop and assistant separately. Install the changed package
   in the development VM and restart the affected component.
3. Check both an existing account and a new one. An update should preserve
   personal settings while a new account should get the intended defaults.
4. Test the assistant and the [first Harness assignment](harness.md#first-working-demonstration)
   with the network disconnected. The [preinstalled developer tools](../TODO.md#developer-tools)
   include Codex and Claude Code. Using them and signing in remain optional.

The proposed Make targets are `make dev` for deploying changes to the VM,
`make test` for automated checks, `make iso` for assembling the image and
`make preview` for booting it in a fresh VM. None are implemented yet.

## From packages to USB

1. Start with a verified [Kubuntu installation image](https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/). Record the input image, checksum and package versions.
2. Unpack its live filesystem, add the FancyLinux packages and defaults,
   configure the installer and rebuild the bootable image.
3. Boot the new ISO in a **second, empty VM**. Install to a blank virtual
   disk, eject the ISO and reboot. Repeat the [assistant test](../README.md#next-milestone)
   without network access.
4. Write the tested ISO to a USB stick. Boot the target PC into the live
   session and check the display, input devices and storage before installing.
   Verify GPU acceleration again on the installed system.

Keep the base distribution's normal update path. A signed package repository
for FancyLinux updates is a later option.

## Open decisions

**Which model should ship?** Compare four-bit versions of
[Qwen3 14B](https://huggingface.co/Qwen/Qwen3-14B-GGUF/tree/main) and
[Qwen3 8B](https://huggingface.co/Qwen/Qwen3-8B-GGUF/tree/main) with
[llama.cpp](https://github.com/ggml-org/llama.cpp). Measure time to first
response, peak VRAM use and accuracy on the same desktop tasks. Use the
second PC's results to choose the default.

**How will the first offline boot work?** Compare bundling the model in the
ISO with supplying a separate offline model pack. Test whether the installer
can set up the model and required drivers without a download.

**Do we want Kali tools?** Keep the lab optional. If needed, use a separate
Kali VM with its own repositories and no shared home folder by default.
