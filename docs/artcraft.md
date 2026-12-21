# ArtCraft on FancyLinux

[Overview](../README.md) · [Build an ISO](self-hosting.md#make-the-installer) · [Recording with OBS](obs.md)

Both **Desktop and Workstation dev7** install ArtCraft Studio, ArtCraft
Launcher and all 17 Crafting Apps from the signed archive on the USB.
The live session leaves the packages on the media. After installing to disk,
press **Super + Space** and search for an app by name. You can open each
editor directly without downloading it through Launcher. Studio appears
in the menu as **ArtCraft**.

## What you can try

| Task | Apps |
| --- | --- |
| Edit photos, develop raw images and draw vectors | PhotoCraft, LightCraft, VectorCraft |
| Edit footage, add effects, animate and mix sound | FilmCraft, EffectCraft, AniCraft, SoundCraft |
| Lay out pages, prototype interfaces and edit PDFs | DesignCraft, FigCraft, PdfCraft |
| Paint textures, design materials and draft in CAD | TextureCraft, MaterialCraft, CADCraft |
| Write documents, prepare slides and analyze data | WordCraft, DeckCraft, GridCraft |
| Explore and prototype software | Craft Anything |
| Compose scenes and generate images or video | ArtCraft Studio |
| Browse and manage apps | ArtCraft Launcher |

For an offline experiment, record a short [OBS demo](obs.md#record-a-desktop-and-camera-separately),
open the desktop recording in FilmCraft and make a title card in PhotoCraft.
Save and reopen a small project before relying on an editor for a longer
session. Many of the [Crafting Apps](https://getartcraft.com/apps) are still
in development.

The USB contains the packages needed for offline installation.
[Studio's quick start](https://getartcraft.com/download) includes sign-in.
Generation may require internet access and credits. The ISO includes no
local video generation model. For local image and audio models, see the
separate [Image Studio](image-studio.md) and [audio tools](audio-studio.md)
setups.

## Add the suite to an older installation

On an installed amd64 FancyLinux system based on Kubuntu 26.04, open a
terminal in a trusted dev7 or newer checkout. Close the apps and back up
your projects. The dev7 packages take about 2.1 GiB to download, another
2.1 GiB for staging and 4.4 GiB installed, plus Ubuntu dependencies.

Use your regular account for preparation. The [helper](../scripts/prepare-artcraft.sh)
checks the SHA-256 digest, size, package name, version and architecture
against [the lock file](../scripts/artcraft.lock). It stages the 19 verified
packages and the `fancylinux-artcraft` metapackage in a new directory.
Keep the network connected so APT can resolve any missing Ubuntu libraries.

```bash
bash scripts/prepare-artcraft.sh --prepare &&
stage=$(mktemp -d "$PWD/.local/artcraft-install.XXXXXXXX") &&
bash scripts/prepare-artcraft.sh --stage "$stage/debs" &&
sudo apt-get update &&
apt-get --simulate --no-remove --no-allow-downgrades --no-install-recommends install "$stage"/debs/*.deb
```

Check the proposed versions, dependencies and disk space. **Stop if any
command failed or APT proposes a downgrade, removal or unexpected change.**
If you already have newer apps, keep them and wait for an updated lock file.
When the plan looks right, run the following in the same terminal. Review
APT's final prompt before accepting.

```bash
sudo apt-get --no-remove --no-allow-downgrades --no-install-recommends install "${stage:?}"/debs/*.deb
```

Check the installed versions with the manifest from the metapackage.

```bash
cut -d' ' -f1 /usr/share/doc/fancylinux-artcraft/artcraft.lock | xargs dpkg-query -W
```

Expect 19 entries. Studio's package is `art-craft` and its command is
`artcraft`. After installation you can discard the temporary staging
directory printed by `echo "$stage"`. The verified downloads remain in
`.local/artcraft/` for reuse.

## Updates and redistribution

The metapackage sets minimum versions. To update the suite, repeat the
procedure above with a newer reviewed checkout and a fresh staging directory.
The installer adds no permanent ArtCraft repository. The regular
[FancyLinux offline update](offline-updates.md) covers a separate set of
packages. If you choose the [upstream APT repository](https://getartcraft.com/linux),
use APT to manage those installations and avoid installing a second copy
through Launcher.

The apps keep their upstream licenses and notices. Studio's
[release notice](https://github.com/storytold/artcraft/blob/artcraft-v0.41.1/NOTICE)
and MIT and Apache 2.0 license texts are installed under
`/usr/share/doc/fancylinux-artcraft/`. Launcher and the individual apps
carry their own notices under `/usr/share/doc/<package>/`.

**Keep ISO uploads off until redistribution rights are clear.** Studio's
notice explicitly excludes several third-party assets, including sound
effects, textures and motion data, from its code licenses. The
[brand terms](https://github.com/storytold/filmcraft/blob/v0.21.1/docs/brand/LICENSE-brand.txt)
also restrict how the marks may be used. Keep the official packages intact
and review the terms for each component before sharing an image.

## Check before every ISO and update release

1. Compare the [Studio downloads](https://getartcraft.com/download),
   [app catalog](https://getartcraft.com/apps) and
   [Linux packages](https://getartcraft.com/linux) with the lock file and
   table above. The dev7 inventory was checked on 21 December 2026.
2. Review new releases and license changes. Update package versions, hashes,
   sizes, URLs and Studio notices together. Bump the metapackage version
   and adjust the expected count if the catalog changes. Track any missing
   builds or permissions in the [backlog](../TODO.md#preinstalled-apps).
3. Run `make prepare-base` and `make prepare-artcraft` online to cache the
   apps and their Ubuntu dependencies. [Build both editions](self-hosting.md#make-the-installer).
   The [media check](../tests/smoke-artcraft.sh) verifies the signed offline
   install plan, package digests, executables and desktop entries.
4. Test a clean installation in an offline VM and an upgrade from an earlier
   installation. Launch each app, test saving and reopening a project where
   applicable, and check that preferences and existing work survive upgrades.
   Record any sign-in, model download or online-only feature separately.
