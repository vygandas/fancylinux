# Offline Ubuntu packages for the workstation

[Workstation](workstation.md) · [Native builds](self-hosting.md) · [Preparation script](../scripts/prepare-dev-pack.sh)

The optional workstation image carries Ubuntu's Docker Engine and CLI,
Compose v2, Buildx, Git, Git LFS, GitHub CLI, Python 3 and the
`build-essential` toolchain. Some components already ship in Kubuntu.
The pack contains the additional packages and upgrades needed to satisfy
the requested set on the pinned Kubuntu 26.04.1 amd64 base.

For dev6 the [Workstation package list](../live/workstation/packages.txt)
also supplies Kitty, Zsh, shell plugins and additional OBS plugins. The same
list drives the offline pack, package dependencies and ISO checks. Archive a
pre-dev6 `.local/dev-pack` before preparing the new pack. Prepare the OBS and
Workstation packs together to use matching Ubuntu package versions.

## Prepare once online

Use a regular Linux amd64 account in the checkout. Start with the
[build prerequisites](self-hosting.md#set-up-the-checkout) and
[verified Kubuntu image](self-hosting.md#make-the-installer). The script
prefers `${XDG_CACHE_HOME:-$HOME/.cache}/fancylinux-live/filesystem.squashfs`.
If that file is absent, it verifies the ISO in `.local/iso/` and temporarily
extracts the base filesystem. An explicit path to the exact stock
`filesystem.squashfs` is also accepted as the last argument.

```bash
bash scripts/prepare-dev-pack.sh
bash scripts/build-devtools.sh --prepare
```

The first command prepares Ubuntu dependencies in `.local/dev-pack/`.
The second separately caches the workstation's Node, package managers
and OpenCode. The model servers come from the standard CPU and Vulkan
archives. Run `make prepare-workstation` to prepare all these inputs and
the assistant together. The Ubuntu step uses a temporary APT
configuration, the target's package database and the archive keyring from
the verified base image. It leaves the host's installed packages, APT
sources and user groups alone. It never starts Docker.

The first preparation on 16 December 2026 selected 49 Ubuntu packages
occupying about 180 MiB plus 20 MiB of signed metadata and package indexes.
New Ubuntu updates can change the versions, dependencies and size. Keep the
entire pack for the exact build. To refresh, move the previous pack to a
separate archive first, then prepare again and use a new installer version.

## Check and build offline

After caching the assistant and [OBS inputs](obs.md) with `make prepare`
and `make prepare-obs`, the
following commands work without network access. Pick an unused version.

```bash
bash scripts/prepare-dev-pack.sh --check
bash scripts/build-devtools.sh --check
make workstation VERSION=0.1.0~dev6
make smoke-workstation VERSION=0.1.0~dev6
```

The [media archive builder](../scripts/build-repo.sh) runs the Ubuntu
check again before copying the verified packages into its signed archive.
The standard edition omits this pack. Keep Ubuntu's normal update sources
enabled on the installed machine.

| Cached item | How it is checked |
| --- | --- |
| `dists/` | Verify Ubuntu's signatures on the release, updates and security indexes for Resolute. Check the SHA-256 values of the amd64 main and universe package lists. |
| `packages.txt` | Compare the requested package names against the script and resolve their versions using only the verified indexes. |
| `SHA256SUMS` and `debs/` | Reconstruct the expected package hashes from Ubuntu metadata, verify every file and reject extra files. |

The final APT simulation uses empty package lists, no repositories and the
stock image's installed package database. It checks dependency resolution
without running package scripts. For an additional offline test, supply
the verified base filesystem to the [tamper checks](../tests/smoke-dev-pack.sh).
They alter only a disposable copy.

```bash
bash tests/smoke-dev-pack.sh /path/to/stock/filesystem.squashfs
```

Run the [workstation ISO check](workstation.md#check-the-installer-image)
and complete an offline installation in a disposable guest. Verify the
tool versions there. Ubuntu's Docker package can create the system group
and enable services on the installed target. The build does not enroll
users in that group. Treat Docker access as privileged, since membership
grants [root-level control](https://docs.docker.com/engine/install/linux-postinstall/).
Container images, project dependencies and GitHub credentials need separate
provisioning for offline use.
