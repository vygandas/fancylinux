# Offline Ubuntu packages for the installer

[Workstation](workstation.md) · [Native builds](self-hosting.md) · [Preparation script](../scripts/prepare-dev-pack.sh)

The dev8 installers carry the Ubuntu packages needed to complete installation
without a network connection. Each pack contains the additional packages and
upgrades needed on the pinned Kubuntu 26.04.1 amd64 base.

| Cache directory | Editions | Ubuntu packages |
| --- | --- | --- |
| `.local/obs-pack/` | Both | OBS Studio, obs-plugins, Stroke Glow Shadow and Advanced Masks |
| `.local/artcraft-runtime/` | Both | WebKitGTK (`libwebkit2gtk-4.1-0`) for ArtCraft Studio and its dependencies |
| `.local/dev-pack/` | Workstation | Git, Git LFS, GitHub CLI, Python 3, build-essential, Docker Engine, Compose v2, Buildx, Kitty, Zsh, shell extensions and extra OBS plugins |

The [Workstation package list](../live/workstation/packages.txt) supplies the
terminal and plugin selections for the last pack. The package builder and
ISO checks read the same list. `make prepare-artcraft` caches only the
Ubuntu runtime in the table. Both editions include [ArtCraft setup](artcraft.md)
in `fancylinux-desktop`. Setup downloads the 19 applications from the vendor’s
signed APT repository during online installation or when you run it later.
The ISO and offline update archive contain no ArtCraft application binaries.

## Prepare once online

Start with the [build prerequisites](self-hosting.md#set-up-the-checkout).
From the checkout run these commands as a regular Linux amd64 user for
Workstation.

```bash
make prepare-base
make prepare-workstation
```

For Desktop, replace the second command with
`make prepare prepare-obs prepare-artcraft`. The Workstation target includes
those steps and also caches the developer pack, Node.js, package managers
and OpenCode. The model servers come from the standard CPU and Vulkan archives.

The [Ubuntu preparation script](../scripts/prepare-dev-pack.sh) prefers
`${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/filesystem.squashfs`.
If the file is absent, it verifies the ISO in `.local/iso/` and temporarily
extracts the base filesystem. It also accepts an explicit path to the
stock filesystem as the last argument.

The script uses a temporary APT configuration, the stock package database
and the Ubuntu keyring from that filesystem. It leaves the host's packages,
APT sources and user groups alone. It never starts Docker.

Ubuntu updates can change package versions, dependencies and download sizes.
The Make targets verify and reuse existing packs. Keep each complete pack
to reproduce its package selection. To refresh, move the old Ubuntu pack
directories aside and prepare all packs for the edition together. Choose
a fresh ISO version.

## Check and build offline

The [media archive builder](../scripts/build-repo.sh) rechecks each pack
before copying its packages to `pool/ubuntu/`. To diagnose a preparation
problem, run the checks individually. Use the first two for either edition.

```bash
bash scripts/prepare-dev-pack.sh --obs --check
bash scripts/prepare-dev-pack.sh --artcraft --check

# Workstation only
bash scripts/prepare-dev-pack.sh --check
bash scripts/build-devtools.sh --check
```

| Cached Ubuntu item | How it is checked |
| --- | --- |
| `dists/` | Verify Ubuntu's signatures on the release, updates and security indexes for Resolute. Check the SHA-256 values of the amd64 main and universe package lists. |
| `packages.txt` | Compare the requested package names against the script and resolve their versions using only the verified indexes. |
| `SHA256SUMS` and `debs/` | Reconstruct the expected package hashes from Ubuntu metadata, verify every file and reject extra files. |

The final APT simulation uses empty package lists, no repositories and the
stock image's installed package database. It checks dependency resolution
without running package scripts. For additional Workstation
[tamper checks](../tests/smoke-dev-pack.sh), run `bash tests/smoke-dev-pack.sh`.
They alter only a disposable copy.

Follow the [Desktop build steps](self-hosting.md#desktop) or build and
verify the Workstation ISO with an unused version.

```bash
export VERSION=0.1.0~dev8
make workstation
(cd .local/iso && sha256sum --check "FancyLinux-$VERSION.iso.sha256")
make smoke-workstation
```

Complete an [offline installation](self-hosting.md#test-installation-and-first-boot)
in a disposable guest. Verify the tool versions there. Keep Ubuntu's regular
update sources enabled. Ubuntu's Docker package can create the system group
and enable services on the target. The build does not enroll users in that
group. Treat Docker access as privileged, since membership grants
[root-level control](https://docs.docker.com/engine/install/linux-postinstall/).
Container images, project dependencies and GitHub credentials need separate
provisioning for offline use.
