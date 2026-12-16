# Optional Slack and Discord downloads

Use [prepare-communications.sh](../scripts/prepare-communications.sh) on a
connected Linux or WSL machine with Bash, curl, coreutils and dpkg. It saves
the official amd64 Debian packages in a directory you choose. It never
installs packages, starts apps, schedules updates or signs anyone in.

```bash
out="$HOME/FancyLinux-communications"
bash scripts/prepare-communications.sh both "$out"
bash scripts/prepare-communications.sh --check both "$out"
```

Use `slack` or `discord` instead of `both` for one app. The second command
works offline, including after copying the files to the secondary PC.
The helper checks SHA-256, package identity, version and architecture. It
refuses to replace an existing file on mismatch. The hashes pin the bytes
retrieved from the vendor sites. They are local verification pins, separate
from vendor signatures.

| Vendor download | Pinned file | Size |
| --- | --- | --- |
| [Slack for Linux](https://slack.com/downloads/linux) | `slack-desktop_4.53.304_amd64.deb` | 97.2 MB |
| [Discord for Linux](https://discord.com/download) | `discord_1.0.174_amd64.deb` | 4.6 MB |

Keep these downloads private and separate from the public ISO and APT
archive. Verify redistribution permission before bundling either application.
When a pinned release expires, review the new vendor package, checksum and
install scripts before changing the helper.

## Review on the secondary computer

- **Slack** includes `/etc/cron.daily/slack`. This job can configure a
  vendor update source and add keys under `/etc/apt/trusted.gpg.d`, which
  is system-wide APT trust. Review that behavior before installing. Slack
  requires an online workspace sign-in. See the [Slack Linux guide](https://slack.com/intl/en-gb/help/articles/212924728-Download-Slack-for-Linux--beta-).
- **Discord** ships a launcher and `updater_bootstrap`. Plan for online
  setup, client updates and a [Discord account](https://support.discord.com/hc/en-us/articles/360034561191-Desktop-Installation-Guide).
  Its installation script reloads AppArmor, can stop running Discord
  processes, and clears Discord caches across local home directories.
  Close calls and quit the app for all users before installing or upgrading.

Both packages resolved against the cached Kubuntu 26.04.1 package database
in an isolated APT simulation with recommendations disabled. That check
did not run maintainer scripts, launch clients or test sign-in. To preview
the package transaction on the target, run these commands from the directory
containing the verified downloads.

```bash
apt-get --simulate --no-install-recommends --no-remove install ./slack-desktop_4.53.304_amd64.deb
apt-get --simulate --no-install-recommends --no-remove install ./discord_1.0.174_amd64.deb
```

For an actual install, open only the desired verified file in the desktop
package installer, review the proposed changes and confirm there. These apps
use their own online services and do not receive FancyLinux package updates.
