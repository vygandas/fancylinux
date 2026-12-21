# Working on FancyLinux

FancyLinux is a KDE Plasma desktop for quick experiments. Show what a user
can do with a local LLM agent, a development toolchain, tests and creative
apps. Use a real desktop screenshot and a short example in the README.
Harness is an unfinished experiment. Keep its details in the developer docs.

## Packaging

- Describe the live session, offline installation, online setup and optional
  model downloads separately. Check the actual installer, never just the
  applications already installed on a developer machine.
- Both editions offer Studio, Launcher and all the Craft apps. Fetch current
  versions from the official signed ArtCraft feed during OS installation.
  Keep the offline retry in the application menu. Keep vendor app binaries
  out of the installer and public downloads. Check the [catalog](docs/artcraft.md#check-before-every-iso-and-update-release)
  for new apps and verify the signing key before changing it.
- Build from a clean commit. Keep personal installer additions, credentials,
  caches and unrelated working changes out of public commits and releases.
  Run `make test` before pushing. Exercise both images for installer changes.

## Releases

A release needs a durable [GitHub Releases page](https://github.com/vygandas/fancylinux/releases)
with working downloads and useful notes. A green build by itself only shows
that the selected checks passed.

1. For a requested preview, choose a new version, build **both** editions
   from the same commit and [stage a prerelease](docs/development.md#publishing-a-preview).
   Keep full images out of Git. Publish the verified installer downloads,
   checksums and source inventories for each edition.
2. Write release notes for users. Lead with what changed and which edition
   to choose. Link the downloads and USB guide. Explain network requirements,
   disk space, verification, known issues and what was actually tested.
3. Verify both reconstructed ISO digests. Check that the release links work
   without signing in and that the downloaded files match their checksums.
   Point the README at the current release and give the user that direct URL.
4. Distinguish a local file, an expiring Actions artifact, a draft and a
   published release in status updates. Report failed or skipped checks.
   Never describe a boot-menu check or APT simulation as a finished install.
