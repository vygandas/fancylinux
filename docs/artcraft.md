# ArtCraft on FancyLinux

[Overview](../README.md) · [Harness](harness.md) · [Release workflow](development.md#from-packages-to-usb)

**Product decision · 16 December 2026**

FancyLinux will preinstall the entire ArtCraft catalog, including new apps as
they come out. The goal is to describe a project in chat, have Harness build
a first version in the right apps, then open the same files and keep editing
by hand. For example, ask Fancy to turn a sketch into a small website. You
should be able to refine the logo in VectorCraft, adjust the layout in
FigCraft and keep developing the result in Craft Anything.

**Packaging status**

This is a release requirement. The Developer Preview does not yet include
the ArtCraft binaries or Harness integrations. Installing the launcher alone
would still leave the individual apps to download.

## Catalog to preinstall

Reviewed on 16 December 2026 against the [download page](https://getartcraft.com/download),
[Crafting Apps catalog](https://getartcraft.com/apps) and
[Linux package repositories](https://getartcraft.com/linux). This inventory
is a starting point. Each new product joins the default set.

| Work | Apps |
| --- | --- |
| Generative images, video and scene composition | ArtCraft Studio |
| App management | ArtCraft Launcher |
| Images, raw photos and illustration | PhotoCraft, LightCraft, VectorCraft |
| Video, motion, animation and audio | FilmCraft, EffectCraft, AniCraft, SoundCraft |
| Page layout, interfaces and PDF editing | DesignCraft, FigCraft, PdfCraft |
| 3D assets and drafting | TextureCraft, MaterialCraft, CADCraft |
| Writing, presentations and spreadsheets | WordCraft, DeckCraft, GridCraft |
| Exploring and building software | Craft Anything |

## Check before every ISO and update release

1. Reopen all three upstream pages. Compare their products with the table
   and our packaged apps. Check for new names, releases, renames and retirements.
   Record the review date and any changes in the release notes.
2. Add every new app to this list and the preinstall package set. Include
   it in the upgrade path for existing machines as well. If a Linux build
   or redistribution permission is missing, track the specific blocker in
   [TODO](../TODO.md#preinstalled-apps) and check it again next release.
3. For each app, record its Linux amd64 source, pinned version, integrity
   check, license and update owner. Prefer native packages. Keep one update
   mechanism per app so the launcher and system updater cannot overwrite
   each other's files. Never have the offline build fetch a moving latest version.
4. Test a clean install with networking disabled. Search for each app by
   name in Plasma, launch it, and try creating, saving and reopening a
   small project wherever supported. Record any sign-in, online generation,
   paid feature or model download separately. Studio's quick start includes
   sign-in. Keep Harness chat usable offline and never send project files
   to a cloud feature without approval.
5. On the secondary PC, measure disk usage and test a creative app alongside
   Harness under GPU memory pressure. Verify that upgrading preserves work
   and preferences. Give Harness a tested way to launch each app and verify
   the resulting file before marking its integration complete.
