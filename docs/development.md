# Development and releases

[FancyLinux](../README.md) · [Build on FancyLinux](self-hosting.md) · [Recovery](recovery.md)

The [dev8 installer](../scripts/build-installer.sh) builds a KDE Plasma
desktop, adds local model tools and stages [OBS](obs.md) and WebKitGTK for
offline installation. [Workstation](workstation.md) also includes developer
tools. Both editions provide [ArtCraft setup](artcraft.md) to fetch the
creative apps from the official signed APT repository when online.
The earlier [live ISO](live-test.md#rebuild-on-a-fresh-checkout) and
[persistent VM](installed-vm.md) share the same [desktop sources](../scripts/stage-desktop.sh).
Keep home directories, credentials and VM state out of release images.

## Where the work happens

| Environment | Role |
| --- | --- |
| Windows development PC · 128 GB RAM, RTX 5080 with 16 GB VRAM | Edit the project and benchmark local models on the GPU. |
| WSL2 · Ubuntu 24.04 | Run quick Linux checks and packaging tests. Build release packages in a clean environment matching Kubuntu 26.04. |
| VirtualBox · Kubuntu 26.04 live VM | Test the full Plasma session, login and shortcuts. The [live test](live-test.md) runs with one virtual CPU, 8 GB RAM and no disk. |
| VirtualBox · FancyLinux-Installed-v3 | Test chat, agent profiles, saved settings and routines on a 20 GiB virtual disk. |
| VirtualBox · FancyLinux-Installer | Test [installation](developer-preview.md), account creation, LUKS2, Btrfs and offline upgrades on a fresh 64 GiB virtual disk. |
| FancyLinux PC · Ryzen 7 2700X, 32 GB RAM, RTX 2070 SUPER | Test NVIDIA Vulkan inference on real hardware and [build new versions locally](self-hosting.md). |

The development PC already has WSL2 and Hyper-V. We built and unpacked a
temporary test package in WSL and verified its contents. The Windows build
of `llama.cpp` detected the RTX 5080. We have yet to measure model performance
or test GPU access inside a Linux VM.

## Package workflow

1. Keep desktop defaults, artwork, assistant code and build scripts in Git.
   Start with Plasma configuration and use Qt 6 and QML for custom UI.
2. Run `make test` as a regular Linux user, including the
   [ArtCraft checks](../tests/test_artcraft.py).
   Run `make prepare` once online to cache the
   starter model, runners, SDK and OBS Source Record filter. Use `make packages`
   for the five [core packages](packages.md) or `make repo` for a signed test
   archive. Full installer builds require the additional steps below.
3. Check both an existing account and a new one. An update should preserve
   personal settings while a new account should get the intended defaults.
4. Try [recording a demo](obs.md) and [a local agent handoff](agents.md#try-a-handoff)
   offline. On Workstation, run the [Node.js example](../README.md#try-a-local-coding-experiment)
   and `fancy-code --check` to test the local OpenCode connection.

Use `make help` for the [targets](../Makefile) and `make -n installer` to
inspect the build command. Follow the [native Linux walkthrough](self-hosting.md)
for prerequisites, paths, versioning and first-boot checks.

## Testing the offline assistant

From the project root, run `make test` on Linux for Bash syntax and Python
unit tests. After `make prepare`, run `make smoke` for the offscreen Qt
interfaces and local model. On a stock Kubuntu desktop, install the Qt
bindings and modules if missing.

```bash
sudo apt install python3-pyqt6.qtquick python3-pil qml6-module-qtcore \
  qml6-module-qt-labs-folderlistmodel qml6-module-qtquick-controls \
  qml6-module-qtquick-layouts qml6-module-qtquick-window qml6-module-qtwebengine
make smoke
```

The [updater test](../tests/smoke-updates.py) checks action handoffs with a
fixture. The [browser test](../tests/smoke-browser.py) renders synthetic
search, post and verification pages offline in Qt WebEngine. The
[desktop tests](../tests/test_desktop_session.py) simulate the Wayland
portal and PipeWire. For a live check, use a fresh [research VM](installed-vm.md#research-guest).
Try dragging the Harness title bar between two nearby points. Confirm the
position changes and that chat shows the screen after releasing the button.
Avoid controls, personal files or sensitive content during input tests.

For the [Deep Agents integration test](../tests/smoke-agents.py), use a
Linux x86-64 CPython 3.14 interpreter and the pinned offline wheels. Set
`HARNESS_PYTHON` to an absolute path. The Qt test driver can use a separate
system Python. Run the following in a fresh shell from the project root.

```bash
bash scripts/prepare-deepagents.sh
work=$(mktemp -d)
export HARNESS_SDK="$work/sdk"
export HARNESS_PYTHON=$(command -v python3.14)
bash scripts/prepare-deepagents.sh --stage "$HARNESS_SDK"
PYTHONPATH="$HARNESS_SDK" "$HARNESS_PYTHON" -B -S tests/smoke-agents.py
python3 -B tests/smoke-control.py
```

The SDK tests use a deterministic decoder. With these environment variables,
the Qt test also invokes the real Qwen3 worker to check the delegated answer,
disk lookup and cancellation. The temporary directory contains only unpacked
Python dependencies and can be removed after the tests.

The [smoke test](../tests/smoke-launcher.py) searches the note picker with
the keyboard, cancels a summary, retries and checks that the saved file
contains the response and the source is unchanged. The [Control Center test](../tests/smoke-control.py)
changes the time, enables a schedule, runs two checks, verifies a single
saved result and pauses the schedule. Follow them with a
[fresh VM boot](live-test.md#try-the-offline-assistant) to check first-login
paths, compositor behavior and shortcuts.

## From packages to USB

Use a fresh version and a clean checkout. Review the [ArtCraft catalog](artcraft.md#check-before-every-iso-and-update-release)
and [package list](../live/artcraft/packages.txt) before updating the image.
The [build guide](self-hosting.md#make-the-installer) includes the prerequisites,
disk budget and exact verification commands.

1. Run `make prepare-base` online to verify the Kubuntu ISO and cache the
   stock filesystem. For Desktop, run `make prepare prepare-obs prepare-artcraft`.
   For Workstation, run `make prepare-workstation`, which includes those steps.
2. Disconnect the network and run `make installer` for Desktop or
   `make workstation` for Workstation. Both check the hybrid boot layout
   and [ArtCraft setup files](../tests/smoke-artcraft.sh). Verify
   the ISO checksum in `.local/iso/`. Record the edition, commit, version,
   digest and exact package inputs.
3. For Desktop run `bash tests/smoke-packages.sh` to check package installs
   and upgrades. For Workstation run `make smoke-workstation` to test the
   ISO and its developer binaries.
4. Use [`make preview` and `make boot`](self-hosting.md#test-installation-and-first-boot)
   to install in a new offline VM. Pass the ISO version to `make preview`.
   Verify the offline tools and **Install ArtCraft** menu entry after reboot.
   Test the [online ArtCraft download](artcraft.md#install-the-apps) separately.
   Record any features that need a network connection or sign-in.
5. Before [writing a USB](boot-usb.md), back up the test PC and check the
   [recovery plan](recovery.md). Check display, input and storage in the
   live desktop. Verify GPU acceleration on the installed system.

## Publishing a preview

1. Build both editions in [GitHub Actions](self-hosting.md#build-with-github-actions).
   Confirm that the artifacts contain the expected edition and version.
   Each artifact contains a `.pyz` application, a `.sha256` file with hashes
   for the application and final ISO, and a `-sources.tsv` package source list.
2. Check the [redistribution terms](packages.md#future-release-channel).
   Keep ArtCraft vendor packages off the release media. Include the
   [catalog check](artcraft.md#check-before-every-iso-and-update-release)
   in the review.
3. Review the [draft prerelease](https://github.com/vygandas/fancylinux/releases).
   Confirm its tag, commit and assets. Add release notes with the changes,
   edition choices, download instructions, SHA-256 values, test results and
   known limitations. Publish the prerelease when the review is complete.
4. Download the published files for each edition and [verify them](boot-usb.md#get-an-installer-iso).
   Confirm the reconstructed ISO matches the release checksum.

Keep Ubuntu’s normal update sources enabled. `make repo` and
`make workstation-repo` produce [local update archives](offline-updates.md).
A public update service also needs a [persistent release
key and a trusted APT source](packages.md#future-release-channel).

## Open decisions

**Which model should ship?** Start with Qwen3 4B Q4 on the secondary PC.
Measure time to first response, peak VRAM use and accuracy on a set of
desktop tasks with [llama.cpp](https://github.com/ggml-org/llama.cpp).
If memory allows, repeat with four-bit versions of
[Qwen3 8B](https://huggingface.co/Qwen/Qwen3-8B-GGUF/tree/main) and
[Qwen3 14B](https://huggingface.co/Qwen/Qwen3-14B-GGUF/tree/main).
Use the secondary PC's results to choose the default.

**How will the first offline boot work?** The Harness preview bundles a
small model with CPU and Vulkan runners. Test the bundled Mesa NVK driver
on a fresh offline install and compare bundling larger models with supplying
a separate offline model pack.

**Do we want Kali tools?** Keep the lab optional. If needed, use a separate
Kali VM with its own repositories and no shared home folder by default.
