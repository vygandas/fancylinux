# Building and updating FancyLinux packages

The installed preview uses Kubuntu 26.04 LTS (amd64) as its base. Ubuntu
continues to supply the kernel, drivers, desktop libraries and security updates.
`make packages` builds the first five packages below. [Workstation](workstation.md)
adds a sixth FancyLinux package for developer tools.

| Package | Contents | Version policy |
| --- | --- | --- |
| `fancylinux-desktop` | Plasma theme, first-login defaults, launcher, notes, Updates, snapshot tool and [ArtCraft setup](artcraft.md) | Preview version |
| `fancylinux-harness` | Chat, agents, desktop tools, routines and CPU/Vulkan runners | Preview version |
| `fancylinux-sdk` | Pinned Deep Agents Python dependencies for CPython 3.14 | Separate version for the locked wheel set |
| `fancylinux-model` | Qwen3 0.6B Q8_0 and license | Separate version for model weights |
| `fancylinux-obs` | [Source Record and example scene](obs.md), with dependencies on Ubuntu's OBS Studio, obs-plugins, Stroke Glow Shadow and Advanced Masks | Preview version |
| `fancylinux-devtools` | Local OpenCode launcher, model servers, Node and package managers, with dependencies on Git and Docker | Workstation preview version |

[Calamares](../scripts/install-media-packages.sh) requests
`fancylinux-harness`, `fancylinux-obs` and Ubuntu’s `libwebkit2gtk-4.1-0`
on both editions. Harness brings in the desktop, SDK and model. The live
desktop uses those four packages. OBS, WebKitGTK and the Workstation
tools stay in the signed archive until installation. User settings remain
outside package ownership.

## What goes on the ISO

[The media builder](../scripts/build-repo.sh) creates an APT archive
under `/fancylinux/` on the ISO.

| Directory | Contents |
| --- | --- |
| `pool/main/` | The five core packages and, on Workstation, `fancylinux-devtools` |
| `pool/ubuntu/` | [Ubuntu dependencies](dev-pack.md) for OBS, WebKitGTK and the selected edition |

In dev8, `fancylinux-desktop` provides the **Install ArtCraft** menu
entry, `fancy-install-artcraft`, the [19 package names](../live/artcraft/packages.txt)
and the [scoped APT source](../live/artcraft/artcraft.sources) with its
signing key. The installer tries to fetch the apps from the official
signed repository over HTTPS. If the download is deferred, users can
[run setup later](artcraft.md#install-the-apps). No ArtCraft application
binaries are distributed on the ISO or in the update archive.

`make repo` and `make workstation-repo` create [offline update archives](offline-updates.md)
from `pool/main/` packages. They leave the ArtCraft suite and Ubuntu
dependencies in place. See [ArtCraft on existing systems](artcraft.md#add-the-suite-to-an-older-installation)
to install or update the suite separately. A routine desktop and Harness
update keeps the SDK and model when their versions are unchanged.

## Build from a checkout

Use a regular Linux amd64 account with the
[build prerequisites](self-hosting.md#set-up-the-checkout). Run these commands
from the repository root to create a disposable test archive. Only
`make prepare` needs a connection, and this workflow skips the Kubuntu
ISO and ArtCraft downloads.

```bash
make prepare
build=$(mktemp -d)
bash scripts/build-packages.sh "$build/debs" 0.1.0~dev8
bash scripts/build-repo.sh "$build/debs" "$build/repository"
```

Choose a new archive output directory for each build. Keep the existing
`debs` directory to include older versions in the next archive. The builder
refuses to overwrite a package if its bytes changed at the same version. For
example, after editing Harness, build `0.1.0~dev9`. When changing the SDK or
model, bump its package version and matching Harness dependency in
[scripts/build-packages.sh](../scripts/build-packages.sh) as well.

The archive contains `pool/main/*.deb`, SHA-256 package indexes, signed
`dists/resolute/InRelease` and `Release.gpg`, the public keyring
`fancylinux-archive-keyring.gpg` and `signing-fingerprint.txt`. The builder
checks both signatures before returning. It never publishes an archive,
enables a source or changes system trust.

## Verify the install and update path

To test installation and upgrades, prepare all Desktop inputs online.
If you have already prepared a dev8 Desktop or Workstation ISO, run just
the final command offline.

```bash
make prepare-base
make prepare prepare-obs prepare-artcraft
bash tests/smoke-packages.sh
```

The [package test](../tests/smoke-packages.sh) uses the verified
`filesystem.squashfs` cached by `make prepare-base`. It also accepts an
explicit path to that file. It extracts Kubuntu's package database,
file ownership lists and signature verifier into a temporary directory.
It verifies the media signature with Kubuntu's `gpgv` and checks the
OBS installation plan using a private APT configuration and file sources.

The test installs the desktop, Harness, SDK and model into a disposable
root with `dpkg --force-not-root`. A second build upgrades desktop and
Harness. It checks installed file digests, preservation of a user setting
and rejection of a wrong signer, a changed package and a changed `InRelease`.

Both ISO builds also run [the ArtCraft test](../tests/smoke-artcraft.sh)
on the archive extracted from the finished image. It checks the offline
install plan, WebKitGTK runtime and setup files and rejects bundled
ArtCraft applications. GitHub Actions sets `FANCY_CHECK_ARTCRAFT_FEED=1`
to verify that APT can also resolve all 19 applications from the signed
online feed. This test simulates installation. Use a
[disposable VM](self-hosting.md#test-installation-and-first-boot) to
test installation and login. Test downloading and launching ArtCraft
separately on a connected installation.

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
files available for clients with cached metadata. Before sharing an ISO
or uploading a workflow artifact, review licensing, source availability
and redistribution terms for all bundled components, including
[OBS plugins](obs.md) and model weights. If you include additional
applications such as [ArtCraft](artcraft.md#updates-and-redistribution)
in a custom build, review their licenses separately.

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
