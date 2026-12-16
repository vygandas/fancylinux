# Update FancyLinux from a local archive

Use this developer preview on an installed amd64 FancyLinux system. It can
upgrade the desktop, Harness, SDK, model, [OBS integration](obs.md) and
developer packages already present. Kubuntu
updates, drivers and other applications stay with Discover. A dependency that
needs a new package can leave an upgrade held back.

## Build on the development machine

From a [prepared checkout](packages.md), choose a version higher than the one
installed on the secondary PC. For the [workstation](dev-pack.md), run as
a regular user with the workstation inputs cached. For the core edition,
use `make repo` with the same version argument.

```bash
make workstation-repo VERSION=0.1.0~dev5
```

Record the **40-character signing fingerprint printed on the trusted build
machine**. Copy the entire `.local/repo-0.1.0~dev5` directory to the other PC
using removable storage. Verify the fingerprint separately, for example by
reading it from the build machine's screen. Anyone who replaces the archive
can also replace its bundled fingerprint file and keyring.

Each local build uses a disposable signer. The archive expires after
14 days. Check the target's clock and rebuild expired archives with a fresh
fingerprint. The installer USB carries a different kind of archive and cannot
serve as an update source.

## Review on the secondary PC

Put the copied archive in your home directory and use the update command
included in the installed desktop package.

```bash
repo="$HOME/repo-0.1.0~dev5"
read -r -p 'Trusted signing fingerprint from the build machine: ' signer
fancy-update-offline "$repo" "$signer"
```

Review the proposed versions. The simulation verifies the signed package
index and solves dependencies. APT verifies package payloads when fetching
them for installation. The script uses a temporary file source, a keyring
restricted to that exact signing fingerprint and private APT lists. It
leaves no system-wide repository or trusted key behind.

## Apply the reviewed update

Save work, close Harness and make a backup first. See
[system snapshots and recovery](recovery.md) for the optional Btrfs step.
Use the same terminal with the archive still available.

```bash
sudo fancy-update-offline --apply "$repo" "$signer"
```

The script repeats verification and the simulation before asking APT to
upgrade. Review APT's final prompt and decline if the plan changed. The
script requires an interactive installed session, respects package holds
and blocks removals. Check installed versions afterwards, then sign out
and back in to reload the desktop and Harness.

```bash
dpkg-query -W 'fancylinux-*'
```

For a developer test, run `bash tests/smoke-offline-update.sh` as a regular
user. It creates a temporary signing key and package database and runs only
simulated upgrades.
