# Building and updating FancyLinux packages

The installed preview uses Kubuntu 26.04 LTS (amd64) as its base. Ubuntu
continues to supply the kernel, drivers, desktop libraries and security updates.
Five locally built packages carry the core additions. The [workstation](workstation.md)
adds a sixth package.

| Package | Contents | Version policy |
| --- | --- | --- |
| `fancylinux-desktop` | Plasma theme, first-login defaults, launcher, notes, Updates and snapshot tool | Preview version |
| `fancylinux-harness` | Chat, agents, desktop tools, routines and CPU/Vulkan runners | Preview version |
| `fancylinux-sdk` | Pinned Deep Agents Python dependencies for CPython 3.14 | Separate version for the locked wheel set |
| `fancylinux-model` | Qwen3 0.6B Q8_0 and license | Separate version for model weights |
| `fancylinux-obs` | [Source Record and example scene](obs.md), with dependencies on Ubuntu's OBS Studio, obs-plugins, Stroke Glow Shadow and Advanced Masks | Preview version |
| `fancylinux-devtools` | Local OpenCode launcher, model servers, Node and package managers, with dependencies on Git and Docker | Workstation preview version |

The installer selects `fancylinux-obs` alongside `fancylinux-harness`,
which pulls in desktop, SDK and model. A routine desktop
and Harness update leaves the large model and SDK in place. The installed
packages use a private Dolphin wrapper and a distinct Plasma theme. The
Kubuntu live session replacements stay on live media. Settings under each
user's home directory stay outside package ownership.

## Build from a checkout

Use a normal account on a Linux x86-64 build machine, including FancyLinux
itself or Ubuntu under WSL. Use a Linux filesystem for temporary files and
output. Install the build tools once if needed.

```bash
sudo apt install apt-utils dpkg-dev gnupg gpgv curl unzip squashfs-tools
```

Run these commands from the repository root. The first four fetch and
verify the pinned payloads. After preparation, the build and tests run offline.

```bash
bash scripts/prepare-assistant.sh
bash scripts/prepare-deepagents.sh
bash scripts/stage-gpu.sh --prepare
bash scripts/stage-obs.sh --prepare

build=$(mktemp -d)
bash scripts/build-packages.sh "$build/debs" 0.1.0~dev5
bash scripts/build-repo.sh "$build/debs" "$build/repository"
```

Choose a new archive output directory for each build. Keep the existing
`debs` directory to include older versions in the next archive. The builder
refuses to overwrite a package if its bytes changed at the same version. For
example, after editing Harness, build `0.1.0~dev6`. When changing the SDK or
model, bump its package version and matching Harness dependency in
[scripts/build-packages.sh](../scripts/build-packages.sh) as well.

The archive contains `pool/main/*.deb`, SHA-256 package indexes, signed
`dists/resolute/InRelease` and `Release.gpg`, the public keyring
`fancylinux-archive-keyring.gpg` and `signing-fingerprint.txt`. The builder
checks both signatures before returning. It never publishes an archive,
enables a source or changes system trust.

## Verify the install and update path

Use the pinned `casper/filesystem.squashfs` from the Kubuntu 26.04.1 desktop
ISO. The test accepts an explicit path or uses the installer build cache
under `~/.cache/fancylinux-live/filesystem.squashfs`.

```bash
# Once online, or add --check after --obs for an existing pack.
bash scripts/prepare-dev-pack.sh --obs /path/to/filesystem.squashfs
bash tests/smoke-packages.sh /path/to/filesystem.squashfs
```

The test checks the base image digest and extracts the package database,
file ownership lists and signature verifier into a temporary directory.
It verifies the media signature with Kubuntu's `gpgv` and simulates
the full desktop install including OBS with private APT configuration
and file sources. It then installs the four Harness and desktop packages
into a disposable root using `dpkg --force-not-root`. A second release
upgrades only desktop and Harness. The test checks installed file digests,
a user settings fixture, rejection of the wrong signer, a modified package
and a modified `InRelease`. This checks package transactions. Boot, graphics
and login still require separate testing on a VM or the secondary PC.

## Keep media signing separate from release signing

For an existing machine without network access, follow the
[offline upgrade guide](offline-updates.md). The installed
`fancy-update-offline` command runs the same script from the desktop package.

By default, [build-repo.sh](../scripts/build-repo.sh) generates a disposable
RSA signing key in a temporary GnuPG home, then deletes the private key
after signing. Test keys expire in 30 days and the index expires in 14 days.

The [installer build](../scripts/build-installer.sh) sets
`FANCY_INSTALL_MEDIA=1`. Its disposable key and index have no expiry so an
offline USB remains usable. Calamares uses a temporary `file:/cdrom/fancylinux`
source with `Signed-By` pointing only at the bundled public key. The key
and source are never enabled for future updates. Verify the ISO against
an independently trusted checksum or signature before booting. Anyone who
can replace the entire image can replace both its archive and public key.

## Future release channel

The preview does not provision a public FancyLinux service. To stage a
repeatable release with an existing dedicated signing key, supply its full
40-hex-digit signing fingerprint. Keep the private key outside the checkout
and build output. Use a separate offline primary key and a dedicated
signing subkey for releases.

```bash
bash scripts/build-repo.sh "$build/debs" "$build/release" "$SIGNING_FINGERPRINT"
```

A release operator must verify the public key fingerprint independently,
distribute that keyring through a trusted channel, and publish the archive
atomically. Refresh the metadata before its 14-day expiry. Keep old package
files available for clients with cached metadata. Review licensing and
redistribution terms for all included artifacts before public distribution.

A possible future `/etc/apt/sources.list.d/fancylinux.sources` would look
like this. The domain and key are placeholders until release provisioning
and verification are complete.

```text
Enabled: no
Types: deb
URIs: https://packages.fancylinux.com
Suites: resolute
Components: main
Architectures: amd64
Signed-By: /etc/apt/keyrings/fancylinux-archive-keyring.gpg
```

Once the verified source is enabled, standard APT update and upgrade
operations can deliver new versions alongside Ubuntu updates. Until then,
building a newer package alone does not deliver it to another machine.
