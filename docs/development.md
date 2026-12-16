# Development and releases

[FancyLinux](../README.md) · [Build on FancyLinux](self-hosting.md) · [Recovery](recovery.md)

The [installer](../scripts/build-installer.sh) builds Debian packages for the
desktop, Harness, SDK, starter model and optional [workstation tools](workstation.md).
The same [desktop files](../scripts/stage-desktop.sh)
also power the earlier [live ISO](live-test.md#rebuild-on-a-fresh-checkout)
and [persistent VM](installed-vm.md). Build from a checkout and verified
inputs. Keep home directories, credentials and VM state out of release images.

## Where the work happens

| Environment | Role |
| --- | --- |
| Windows development PC · 128 GB RAM, RTX 5080 with 16 GB VRAM | Edit the project and benchmark local models on the GPU. |
| WSL2 · Ubuntu 24.04 | Run quick Linux checks and packaging tests. Build release packages in a clean environment matching Kubuntu 26.04. |
| VirtualBox · Kubuntu 26.04 live VM | Test the full Plasma session, login and shortcuts. The [live test](live-test.md) runs with one virtual CPU, 8 GB RAM and no disk. |
| VirtualBox · FancyLinux-Installed-v3 | Test chat, agent profiles, saved settings and routines on a 20 GiB virtual disk. |
| VirtualBox · FancyLinux-Installer | Test [installation](developer-preview.md), account creation, LUKS2, Btrfs and offline upgrades on a fresh 64 GiB virtual disk. |
| Second PC · 32 GB RAM, GPU unconfirmed, possibly 8 GiB VRAM | Verify the GPU model and video memory, test the driver and offline assistant, then [build and test new versions locally](self-hosting.md). |

The development PC already has WSL2 and Hyper-V. We built and unpacked a
temporary test package in WSL and verified its contents. The Windows build
of `llama.cpp` detected the RTX 5080. We have yet to measure model performance
or test GPU access inside a Linux VM.

## Package workflow

1. Keep desktop defaults, artwork, assistant code and build scripts in Git.
   Start with Plasma configuration and use Qt 6 and QML for custom UI.
2. Run `make test` as a regular Linux user. Run `make prepare` once online to
   cache the model, runners and SDK, then `make packages` for local packages
   or `make repo` for a signed test archive. Use a disposable guest when
   testing installs or upgrades.
3. Check both an existing account and a new one. An update should preserve
   personal settings while a new account should get the intended defaults.
4. Test the assistant and the [first Harness assignment](harness.md#first-working-demonstration)
   with the network disconnected. The [planned developer tools](../TODO.md#developer-tools)
   include Codex and Claude Code. Using them and signing in remain optional.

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

Every release starts with the [ArtCraft catalog check](artcraft.md#check-before-every-iso-and-update-release).
Add newly released apps to the default install and upgrade path.

1. Start with a verified [Kubuntu installation image](https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/). Record the input image, checksum and package versions.
2. For the secondary PC, run `make prepare-workstation` while online, then
   `make workstation` and `make smoke-workstation` offline. The core edition
   uses `make installer`. Each build writes its image and checksum under
   `.local/iso/`. Pass the same `VERSION` to all build and preview commands.
3. Use [`make preview` and `make boot`](self-hosting.md#test-installation-and-first-boot)
   for a new offline VM with a blank virtual disk, then repeat the
   [assistant test](installed-vm.md#try-a-daily-summary) after installation.
4. Before touching physical media, verify the ISO digest, back up the
   secondary PC and check the [recovery plan](recovery.md). Boot the target
   into the live session and check display, input and storage before
   installing. Verify GPU acceleration again on the installed system.

Keep the base distribution's normal update path. `make repo` and
`make workstation-repo` produce [local update archives](offline-updates.md).
Publishing updates requires a persistent release key
and a trusted APT source.

## Open decisions

**Which model should ship?** Start with Qwen3 4B Q4 on the secondary PC.
Measure time to first response, peak VRAM use and accuracy on a set of
desktop tasks with [llama.cpp](https://github.com/ggml-org/llama.cpp).
If memory allows, repeat with four-bit versions of
[Qwen3 8B](https://huggingface.co/Qwen/Qwen3-8B-GGUF/tree/main) and
[Qwen3 14B](https://huggingface.co/Qwen/Qwen3-14B-GGUF/tree/main).
Use the secondary PC's results to choose the default.

**How will the first offline boot work?** The Harness preview bundles a
small CPU model so the first task can run without a download. Compare
bundling larger models in the installer with a separate offline model pack.
Test whether the installer can also set up GPU drivers offline.

**Do we want Kali tools?** Keep the lab optional. If needed, use a separate
Kali VM with its own repositories and no shared home folder by default.
