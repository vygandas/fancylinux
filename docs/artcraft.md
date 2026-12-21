# ArtCraft on FancyLinux

[Overview](../README.md) · [Build an ISO](self-hosting.md#make-the-installer) · [Recording with OBS](obs.md)

Both **Desktop and Workstation dev8** include an installer for ArtCraft
Studio, Launcher and all 17 Crafting Apps. The applications download
directly from [ArtCraft’s signed APT repository](https://getartcraft.com/linux).
The USB carries the setup tool and Ubuntu’s WebKitGTK runtime. It contains
no ArtCraft application binaries.

## Install the apps

- **Online installation** tries to download all 19 apps automatically.
  Allow about 2.2 GB for the first download. If the repository is unreachable
  or the download times out, you can retry after booting from disk.
- **Offline installation** leaves the desktop, Qwen3, OBS and your edition’s
  other local tools available. After booting the installed system, connect
  to the internet and choose **Install ArtCraft** in the application menu.
  You can also run the command below to finish setup or retry a failed download.

```bash
sudo fancy-install-artcraft
```

After setup, press **Super + Space** and search for an app by name.
Studio appears as **ArtCraft**. You can open each editor directly.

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

[Studio’s quick start](https://getartcraft.com/download) includes sign-in.
Generation may require internet access and credits. The ISO includes no
local video generation model. For local image and audio models, see the
separate [Image Studio](image-studio.md) and [audio tools](audio-studio.md)
setups.

## Check the installed versions

The [setup tool](../live/artcraft/fancy-install-artcraft) checks the
installation status, executable and menu entry for each app. To list
versions using the [package list](../live/artcraft/packages.txt) installed
with your desktop, run

```bash
xargs dpkg-query -W -f='${binary:Package}\t${db:Status-Status}\t${Version}\n' < /usr/share/fancylinux/artcraft/packages.txt
```

Expect 19 entries with status `installed`. Studio’s package is `art-craft`
and its command is `artcraft`. The catalog specifies names, so versions can
change when upstream publishes updates. Open the apps and test a small
project to check compatibility with your GPU.

## Add the suite to an older installation

On FancyLinux amd64 based on Kubuntu 26.04, back up your projects and
close the applications. Use Ubuntu’s regular package sources to install
the WebKitGTK runtime for Studio. Review APT’s plan before accepting.

```bash
sudo apt update
sudo apt install --no-install-recommends --no-remove libwebkit2gtk-4.1-0
```

Follow the [signed offline update guide](offline-updates.md) using an
archive built with `VERSION=0.1.0~dev8` or later. Confirm that the update
includes `fancylinux-desktop` and check its version with
`dpkg-query -W fancylinux-desktop`. Sign out and back in, then
[run ArtCraft setup](#install-the-apps) while connected.

## Updates and redistribution

To check for newer ArtCraft packages, run `sudo fancy-install-artcraft`
again while online. The setup tool uses HTTPS and a temporary APT
configuration. It reads `artcraft.sources` and `artcraft.gpg` from
`/usr/share/fancylinux/artcraft/`. The upstream signing key fingerprint is
`2B76741B414AAD6CD33E631213A005C0B9D7C3ED`. Setup leaves no permanent
ArtCraft source enabled. The [FancyLinux offline updater](offline-updates.md)
updates the desktop package that supplies the helper. ArtCraft app updates
are separate.

The apps keep their upstream licenses and notices. If you plan to share
a custom image containing vendor applications, check the terms for each
version. For example, [Studio’s 0.41.1 notice](https://github.com/storytold/artcraft/blob/artcraft-v0.41.1/NOTICE)
excludes third-party material such as textures and sound effects from the
code licenses. Review the [brand terms](https://github.com/storytold/filmcraft/blob/v0.21.1/docs/brand/LICENSE-brand.txt)
as well.

## Check before every ISO and update release

1. Compare the [Studio downloads](https://getartcraft.com/download),
   [app catalog](https://getartcraft.com/apps) and
   [Linux repository](https://getartcraft.com/linux) with the package
   list and table above. Review signing key changes before updating the
   bundled key. Record missing builds in the [backlog](../TODO.md#preinstalled-apps).
2. Run `make prepare-base` and `make prepare-artcraft` online to cache the
   Kubuntu base and Ubuntu runtime. [Build both editions](self-hosting.md#make-the-installer).
   Confirm that the ISOs carry the helper, package list, scoped signing key
   and WebKitGTK packages, with no vendor applications in the archive.
3. Test a new connected installation, an offline installation followed
   by **Install ArtCraft** and an upgrade from an earlier system. Check
   all 19 packages, launch each app and test saving and reopening a project
   where applicable. Record any sign-in, model download or online-only
   feature separately.
