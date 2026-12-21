# Developer workstation

The workstation edition adds `fancylinux-devtools` to the installed system.
Boot from the installed drive to use these tools. The USB live desktop
and the core desktop edition omit the optional developer package.
The [dev8 Workstation installer](boot-usb.md#get-an-installer-iso) includes
the developer tools, [OBS Studio](obs.md) and Qwen3 for offline use.
Try the [first coding experiment](../README.md#try-a-local-coding-experiment)
to test the local Node.js and OpenCode setup.

Both editions install [ArtCraft](artcraft.md) automatically from the
official signed APT repository when online. After an offline installation,
connect and choose **Install ArtCraft** or run `sudo fancy-install-artcraft`
to download Studio, Launcher and all 17 Craft apps.

| Included | How to use it |
| --- | --- |
| Ubuntu Git, Git LFS, GitHub CLI, Python 3 and build-essential | Check `git --version`, `git lfs version`, `gh --version` and `python3 --version`. Authenticate GitHub separately when needed. |
| Ubuntu Docker Engine, Compose v2 and Buildx | Check `docker compose version` and `docker buildx version`. Inspect the daemon with `sudo docker info` when needed. |
| Node 24.24.0, npm 11.21.3, Corepack 0.37.0, pnpm 10.33.0 and Yarn 1.22.22 | A login shell or Plasma session adds `/opt/fancylinux/toolchain/bin` to PATH. Use the project's own package manager and lockfile. |
| OpenCode 1.19.6 with local llama.cpp | Start **OpenCode (local)** or run `fancy-code` in your project directory. |

On the [first offline boot](images/workstation-check.png) of dev3 in
VirtualBox, Docker was active. The new user ran the [version checks and
OpenCode test](images/workstation-tools.png) from Konsole. We have yet to
run the two project stacks or a container build on the secondary PC.

## Workstation defaults in dev6

New Workstation accounts get [Kitty](../live/workstation/kitty.conf) as
the KDE terminal. Kitty and Konsole start [Zsh](../live/workstation/zshrc)
with Git status, history search, completion, suggestions and highlighting.
The login shell stays unchanged. Use `Ctrl+Shift+T` for a tab, `Ctrl+Shift+N`
for a window and `Ctrl+Shift+D` or `Ctrl+Shift+E` for splits. Use `Ctrl+R` to
search command history. Both editions set 95% opacity while dragging and
the lowest wobble preset on first login.

Run `live/fancy-doctor` from the checkout or `fancy-doctor` on an installed
dev6 or later Workstation. It checks the [additional Ubuntu packages](../live/workstation/packages.txt),
compares selected settings locally and lists [optional commands](../live/workstation/optional.txt).
It returns 1 for missing required packages. Custom settings and absent optional
commands are informational. It does not launch the tools or print file contents.
Codex, Claude and the other optional tools need separate installation.

The [staging script](../scripts/stage-workstation.sh) uses an explicit list of
reviewed templates. Edit those files in Git. Keep account settings, CLI sign-ins,
shell history, device identifiers, screen sharing grants and OBS profiles private.
Use the [portable OBS sample](obs.md) and choose capture devices and encoders
on each machine. The extra plugins are installed without activating their filters.

Package upgrades leave existing home files in place. Compare your settings with
`/etc/skel/.zshrc` and `/etc/skel/.config/kitty/kitty.conf` before adopting changes.
The offline updater only upgrades installed packages. Older systems missing new
dependencies need the additional Ubuntu packages before upgrading devtools.

## Run a local coding session

1. Run `fancy-code --check` for a local reply in a temporary project.
   Start with the bundled Qwen3 0.6B or add [larger models](model-packs.md).
2. Open **OpenCode (local)** for the starter folder
   `~/Documents/Harness/Code`, or open a terminal in your own checkout
   and run `fancy-code`. The wrapper starts a private loopback model server
   and configures OpenCode for this session. Review proposed edits and
   shell commands before approving them.

The plain `opencode` command uses its own settings. The local profile comes
from `fancy-code`. See [project toolchains](project-toolchains.md) for
workspace setup, browser dependencies and optional Android tools.

## Communications

`fancy-get-communications both "$HOME/Downloads"` downloads and verifies
the official Slack and Discord packages. Substitute `slack` or `discord` for
one app. Review the [install and update behavior](communications.md) before
installing. The clients require an account and network access.

## Check the installer image

From a trusted checkout on Linux or WSL, run
`bash tests/smoke-workstation.sh /path/to/your.iso` as a regular user. The
test expects the cached Kubuntu filesystem used for the build. It checks
the signed offline install plan, verifies package downloads and runs
version probes on temporary copies of the packaged binaries. It does
not install software or start Docker, a model server or a desktop session.
