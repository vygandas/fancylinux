# Build FancyLinux on FancyLinux

[Development](development.md) · [Make targets](../Makefile) · [Recovery](recovery.md)

The secondary PC can be your development machine once it runs FancyLinux.
Keep a checkout in your home directory, make changes there, and try the
result in a disposable guest. The build reads the project and pinned inputs.
Your installed system, account, model library and running desktop stay in place.
The same workflow runs on a stock Kubuntu 26.04 amd64 desktop.

## Set up the checkout

Use your normal account and a Linux filesystem. Budget about 50 GiB of free
space for the initial build, including the project, `/tmp` and your user
cache. Check these separately if they live on different filesystems. Each
retained ISO, archive and preview disk takes additional space.

```bash
sudo apt update
sudo apt install git make curl ca-certificates python3 dpkg-dev apt-utils \
  gnupg gpgv unzip xorriso squashfs-tools libgomp1 libstdc++6 libssl3t64
git clone https://github.com/vygandas/fancylinux.git
cd fancylinux
make test
make prepare
```

Only the prerequisite installation needs administrative privileges.
`make prepare` downloads and verifies the Qwen3 0.6B model, CPU and Vulkan
builds of llama.cpp, pinned Deep Agents wheels and [Source Record](obs.md).
It uses `.local/`
and `${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live`. Keep both for offline
builds. It does not install Python dependencies into the system interpreter.
Run it again when the pinned inputs change.

## Build a change

Edit `live/`, `artwork/` or the staging scripts, then run these commands
from the project root.

```bash
export VERSION=0.1.0~dev5
make test
make smoke
make packages
make repo
```

The [offscreen tests](development.md#testing-the-offline-assistant) use the
installed desktop's Qt bindings. `make packages` builds five amd64 packages
in `.local/packages/`. Inspect the result with
`dpkg-deb --contents ".local/packages/fancylinux-desktop_${VERSION}_amd64.deb"`.
The desktop, Harness and OBS integration use `VERSION`. The SDK and model have independent
versions in [build-packages.sh](../scripts/build-packages.sh).

`make repo` also builds the packages, so you can skip the separate
`make packages` step. It indexes all versions in that directory and produces
`.local/repo-$VERSION/` with a disposable signing key. The metadata expires
in 14 days. The target neither publishes the archive nor registers an APT
source. A public update service needs a separately protected signing key,
verified client trust and a release process. The test key cannot sign the
next release. Keep Ubuntu's regular update sources enabled.

Use a new increasing version such as `0.1.0~dev6` for the next change.
Package builds reject changed content under an existing filename, and archive
and ISO builds require fresh destinations. Keep the Git commit, version and
SHA-256 digest together in your test notes.

## Make the installer

Fetch the pinned [Kubuntu 26.04.1 amd64 image](https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/)
once. Skip the download if the file is already there.

```bash
mkdir -p .local/iso
base=kubuntu-26.04.1-desktop-amd64.iso
curl -fL --retry 3 "https://cdimage.ubuntu.com/kubuntu/releases/26.04/release/$base" \
  -o ".local/iso/$base"
printf '%s  %s\n' 831e4d4bb85098339ba43d3502cd6619b27e76daf37246a084cd68a6413090b8 \
  ".local/iso/$base" | sha256sum --check
```

To build the [workstation](workstation.md) used for the secondary PC,
run `make prepare-workstation` while online after downloading the base ISO.
This caches the [OBS packages](obs.md), [Ubuntu developer packages](dev-pack.md) and pinned tools.
It checks an existing pack before reuse. Then disconnect the network to
build and check the image. Pick a fresh version for each new ISO.

```bash
export VERSION=0.1.0~dev5
make workstation
(cd .local/iso && sha256sum --check "FancyLinux-$VERSION.iso.sha256")
make smoke-workstation
```

For the core desktop, run `make prepare` and `make prepare-obs` while online.
Then use `make installer` followed by the checksum command. Both editions use the
same ISO filename pattern. For [local workstation updates](offline-updates.md)
use `make workstation-repo` with a higher version.

The [builder](../scripts/build-installer.sh) checks the base digest again,
builds its own packages and signed media archive from this checkout, then
checks the rebuilt ISO. You can run this target without `make repo`. There
are no host filesystem mounts or USB writes. The output checksum detects
corruption. For distribution, authenticate the checksum separately.

## Test installation and first boot

Run this optional test on a Linux graphical desktop. Install the preview
tools while connected. The [preview script](../scripts/preview-installer.sh)
uses [QEMU](https://www.qemu.org/docs/master/system/invocation.html) with
[OVMF](https://documentation.ubuntu.com/core/how-to-guides/manage-ubuntu-core/test-on-qemu/)
UEFI firmware and prefers KVM. It falls back to slower CPU emulation if the
account lacks access to `/dev/kvm`.

```bash
sudo apt install qemu-system-x86 qemu-system-gui ovmf
make preview VERSION=0.1.0~dev5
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
4. Log in and run `dpkg-query -W 'fancylinux-*'`. Verify the installed versions,
   launch Harness, ask a local question, change the wallpaper and reboot
   again. Confirm the settings survived. Test with a new account too.

Each `make preview` creates a separate private folder under `.local/previews/`.
The sparse disk grows with use, up to 64 GiB. Shut down the guest before
discarding its folder. Keep the session ID for repeat boots. The preview
doesn't validate Secure Boot, NVIDIA hardware or physical disk installation.
Check those on the secondary PC only after backing it up and testing recovery.
