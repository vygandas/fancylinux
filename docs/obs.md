# OBS Studio on FancyLinux

Both dev5 installers include OBS Studio and three filters for offline use
after installation. Press **Super + Space** and search for **OBS Studio**.
The live USB keeps these packages in its signed archive until installation.

## Record a desktop and camera separately

1. In **Scene Collection → Import**, choose
   `/usr/share/fancylinux/obs-studio.json`, then switch to **FancyLinux Studio**.
   The [sample](../live/obs-studio.json) uses a 1920 × 1080 canvas. Resize
   the two sources if your canvas differs. Importing is optional and the
   package leaves your existing scenes and profiles alone.
2. Select a screen or window in Plasma's sharing dialog for **Desktop**.
   Open **Camera → Properties** and choose your webcam. For the Insta360
   Link 2C Pro, use **Video Capture Device (V4L2)** with **MJPEG**,
   **1920 × 1080** and **30 fps**. Allow a couple of seconds for startup.
   If the PipeWire beta camera dialog has empty format and frame rate
   lists, switch the camera to V4L2. Keep PipeWire for screen sharing.
3. Choose the parent **Recording Path** in **Settings → Output**. Select
   the microphone and audio tracks you want. The sample leaves hardware,
   permissions and audio routing up to you.
4. Choose **Start Recording**, then **Stop Recording**. The dev6 sample
   creates one folder per take. Wait for recording to stop before exiting OBS.
5. For rounded corners or a shadow, add **Advanced Masks** or **Shadow**
   under **Filters → Effect Filters**. To keep the camera file clean,
   apply the effects to a group around the camera in the composite.

## Recording projects

The [OBS script](../live/obs-projects.lua) uses the local start time once for
all three outputs. For example, with a video folder and MP4 main recording,
a take produces the following files.

```text
~/Videos/2026-12-19_14-30-05/
    composition-2026-12-19_14-30-05.mp4
    desktop-2026-12-19_14-30-05.mkv
    webcam-2026-12-19_14-30-05.mkv
```

If the folder exists, the script adds `-2`, `-3` and so on to the shared
timestamp. It keeps the chosen codecs and extensions. Open the take folder
in a terminal to start an editing session there with Codex or Claude.

For an existing scene collection, use **Tools → Scripts** to add
`/usr/share/fancylinux/obs-projects.lua` once. Keep the two Source Record
filter names **Source Record - Clean Webcam** and **Source Record - Clean Desktop**
and use **Recording** mode. The script overrides their paths for the take,
then restores their settings. It supports Simple and standard Advanced
recording. Disable automatic file splitting to keep exactly three files.

## Package sources and updates

| Component | Tested dev5 version | Supplier |
| --- | --- | --- |
| OBS Studio and obs-plugins | 32.1.0-0ubuntu3 | Ubuntu Resolute |
| Stroke Glow Shadow | 1.5.3-1 | Ubuntu Resolute |
| Advanced Masks | 1.5.4-1build3 | Ubuntu Resolute |
| [Source Record](https://github.com/exeldro/obs-source-record/releases/tag/0.5.0) | 0.5.0 | Exeldro, bundled in fancylinux-obs |

For an older installed preview, build from a [prepared checkout](packages.md)
and install the package once with Ubuntu sources available.

```bash
make packages VERSION=0.1.0~dev6
sudo apt install --no-install-recommends --no-remove ./.local/packages/fancylinux-obs_0.1.0~dev6_amd64.deb
```

Ubuntu supplies subsequent OBS and distro plugin updates. The dev5
[offline updater](offline-updates.md) upgrades `fancylinux-obs` only when
already installed. To update Source Record, review the upstream release,
change the version and hashes in [stage-obs.sh](../scripts/stage-obs.sh),
refresh the cached archive and license, and bump the preview version.
The package includes the upstream GPLv2 text. Review each package's
copyright file and corresponding source requirements before redistribution.

For an [installer build](self-hosting.md#make-the-installer), `make prepare`
verifies Source Record and its license. After obtaining the base ISO, run
`make prepare-obs` to cache the Ubuntu dependencies in `.local/obs-pack`.
`make prepare-workstation` includes both steps. The same [signed index
checks](dev-pack.md) apply to both Ubuntu packs. To refresh Ubuntu packages,
move the old pack aside and repeat preparation.

## Verify the filters

With `xvfb`, `xauth` and `ffmpeg` available, run
`bash tests/smoke-obs.sh` as a regular user on the installed system.
The test uses a temporary profile, replaces both inputs with solid colors
and checks that OBS loads all three plugins. It decodes the three files to
check that the desktop stays free of the camera overlay. Test the actual
camera, window sharing and microphone separately, including audio sync
at both ends of a five-minute take.
