# Build FancyLinux on Linux

[Overview](../README.md) · [GitHub Actions](#build-with-github-actions) · [Boot from USB](boot-usb.md) · [Make targets](../Makefile)

Use FancyLinux or Kubuntu 26.04 on an amd64 machine. To build just the
installer, [set up the checkout](#set-up-the-checkout) and skip straight
to [Make the installer](#make-the-installer). The build uses versioned files
from this checkout and verified inputs. It leaves your installed desktop,
accounts and disks in place.

## Set up the checkout

Use your normal account and a Linux filesystem. Budget about **60 GiB free**
for an initial ISO build, including the checkout, `/tmp` and your user
cache. Check these separately if they live on different filesystems.
Allow extra space for each retained ISO, archive and preview disk.
The [QEMU test](#test-installation-and-first-boot) uses a separate sparse
disk that can grow to 64 GiB.

```bash
sudo apt update
sudo apt install git make curl ca-certificates python3 python3-yaml dpkg-dev apt-utils \
  gnupg gpgv unzip xorriso squashfs-tools libgomp1 libstdc++6 libssl3t64 libvulkan1
git clone https://github.com/vygandas/fancylinux.git
cd fancylinux
make test
```

Only the prerequisite installation needs administrative privileges.
The tests for Zsh startup also need `zsh`, `zsh-autosuggestions` and
`zsh-syntax-highlighting`. They skip automatically if these are missing.

## Build a change

`make prepare` downloads and verifies the Qwen3 0.6B model, CPU and Vulkan
builds of llama.cpp, pinned Deep Agents wheels and [Source Record](obs.md).
It uses `.local/` and `${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live`. Keep both for offline
builds. It does not install Python dependencies into the system interpreter.
Run it again when the pinned inputs change.

Edit `live/`, `artwork/` or the staging scripts, then run these commands
from the project root.

```bash
export VERSION=0.1.0~dev7
make test
make prepare
make packages
make repo
```

For UI changes, run the [offscreen tests](development.md#testing-the-offline-assistant)
with `make smoke` after installing the Qt bindings.

`make packages` builds five amd64 packages
in `.local/packages/`. Inspect the result with
`dpkg-deb --contents ".local/packages/fancylinux-desktop_${VERSION}_amd64.deb"`.
The desktop, Harness and OBS integration use `VERSION`. The SDK and model have independent
versions in [build-packages.sh](../scripts/build-packages.sh).

`make repo` builds and indexes the five packages, so you can skip the
separate `make packages` step. It creates `.local/repo-$VERSION/` with a
disposable signing key and metadata that expires in 14 days. This is a
[local update archive](offline-updates.md). The installer stages ArtCraft
and its Ubuntu dependencies separately when building the ISO.

Use a higher version such as `0.1.0~dev8` for the next change.
Package builds reject changed content under an existing filename, and archive
and ISO builds require fresh destinations. Keep the Git commit, version and
SHA-256 digest together in your test notes.

## Make the installer

Run `make prepare-base` while online to fetch the pinned
[Kubuntu 26.04.1 amd64 ISO](https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/)
into `.local/iso/`. It verifies the SHA-256 digest and extracts the stock
`filesystem.squashfs` to `${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/`
for offline package checks. Existing files are verified again. If a check
fails, move the failed file aside and try again.

Choose **one** edition below. Run the preparation commands while online.
Both editions cache [OBS Studio](obs.md) and [ArtCraft](artcraft.md).
The 19 pinned ArtCraft packages total about 2.1 GiB in downloads and
4.4 GiB installed, plus [Ubuntu dependencies](dev-pack.md). Keep
`.local/` and your user cache together for the offline build and checks.

After preparation you can disconnect the network. The installer places
OBS and ArtCraft on the target disk. The live desktop runs without them.
Some ArtCraft Studio features may require a connection, an account and
credits after installation.

### Desktop

```bash
export VERSION=0.1.0~dev7
make prepare-base
make prepare prepare-obs prepare-artcraft
make installer
(cd .local/iso && sha256sum --check "FancyLinux-$VERSION.iso.sha256")
```

### Workstation

`make prepare-workstation` runs all three Desktop preparation targets
after you have cached the base. It also prepares the [Ubuntu developer
packages](dev-pack.md) and pinned [Workstation tools](workstation.md).

```bash
export VERSION=0.1.0~dev7
make prepare-base
make prepare-workstation
make workstation
(cd .local/iso && sha256sum --check "FancyLinux-$VERSION.iso.sha256")
make smoke-workstation
```

Both editions write `.local/iso/FancyLinux-$VERSION.iso` and its matching
`.iso.sha256`. Pick a fresh version if that output already exists. Keep both
files for the [VM test](#test-installation-and-first-boot) or follow the
[USB guide](boot-usb.md). Use a stick larger than the ISO. Plan on 16 GB
for dev7. For [local Workstation updates](offline-updates.md) use
`make workstation-repo` with a higher version.

The [builder](../scripts/build-installer.sh) checks the base digest again,
builds its own packages and signed media archive from this checkout, then
checks the rebuilt ISO. It runs the [ArtCraft check](../tests/smoke-artcraft.sh)
on the extracted archive to verify the offline installation plan, package
digests, executables and desktop entries. Neither build target requires
`make repo`, host filesystem mounts or writes to a USB stick.
The output checksum detects corruption. Authenticate it separately
before distributing the image.

## Build with GitHub Actions

Pull requests and pushes to `main` run [CI](../.github/workflows/ci.yml)
without downloading an operating system or a model. Full ISO builds are manual.

1. With repository write access, open [Actions → Installer images](https://github.com/vygandas/fancylinux/actions/workflows/images.yml)
   and select **Run workflow**. Choose a trusted branch and either
   `desktop` or `workstation`. Run the workflow twice to test both editions.
2. **Leave uploads off** until you have confirmed redistribution rights
   for all bundled software, including [ArtCraft](artcraft.md#updates-and-redistribution).
   Each uploaded ISO uses several GB of [artifact storage](https://docs.github.com/en/billing/concepts/product-billing/github-actions)
   and expires after one day.
3. Check the commit and SHA-256 in the successful run summary. If you enabled
   uploads, download `FancyLinux-<edition>-<commit>`, extract the ZIP and
   [check its contents](boot-usb.md#verify-the-iso) before booting.
   For the VM launchers, put the extracted ISO and checksum together in
   `.local/iso/` in your checkout.

The [workflow](../.github/workflows/images.yml) builds on a fresh amd64
runner. The builder checks BIOS and UEFI boot entries, the hybrid partition
layout, the custom filesystem layer and the signed package archive.
Desktop also exercises package installation and upgrades in a temporary
directory. Workstation checks the ISO's offline installation plan and
packaged tools. Test an actual boot and installation separately.

## Test installation and first boot

Run this optional test on a Linux graphical desktop. Install the preview
tools while connected. The [preview script](../scripts/preview-installer.sh)
uses [QEMU](https://www.qemu.org/docs/master/system/invocation.html) with
[OVMF](https://documentation.ubuntu.com/core/how-to-guides/manage-ubuntu-core/test-on-qemu/)
UEFI firmware and prefers KVM. It falls back to slower CPU emulation if the
account lacks access to `/dev/kvm`.

```bash
sudo apt install qemu-system-x86 qemu-system-gui ovmf
make preview VERSION=0.1.0~dev7
```

1. Copy the `make boot SESSION=…` command printed in the terminal.
   The guest gets 8 GiB RAM, four virtual CPUs, read-only media and one
   **new 64 GiB virtual disk**. It has no network adapter or shared folders.
2. Inside QEMU, start the installer. Confirm that the only installation
   target is the empty 64 GiB virtual disk. Use a throwaway account. To test
   [snapshot recovery](recovery.md), choose Btrfs and no swap.
3. Finish the installation and shut down or restart the guest. The installer
   window exits. Run the exact `make boot SESSION=…` command you saved.
   This starts the same disk without installation media.
4. Log in and run `dpkg-query -W 'fancylinux-*'`. Check for
   `fancylinux-artcraft` and `fancylinux-obs` in both editions and
   `fancylinux-devtools` on Workstation. Open OBS and a few [ArtCraft
   apps](artcraft.md). Save a test project and check it reopens after a
   reboot. Test with a new account too.

Each `make preview` creates a separate private folder under `.local/previews/`.
The sparse disk grows with use, up to 64 GiB. Shut down the guest before
discarding its folder. Keep the session ID for repeat boots. The preview
doesn't validate Secure Boot, NVIDIA hardware or physical disk installation.
Check those on the secondary PC only after backing it up and testing recovery.
