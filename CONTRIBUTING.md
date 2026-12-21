# Contributing to FancyLinux

Feedback from a first boot is especially useful. If you have a spare VM,
try the [installer](docs/boot-usb.md), disconnect networking and check
whether [PhotoCraft](docs/artcraft.md) can save and reopen a project.
On Workstation, try the [local coding experiment](README.md#try-a-local-coding-experiment).
You can also help by correcting a setup step or adding a regression test.

## Report a problem

[Search existing issues](https://github.com/vygandas/fancylinux/issues)
before opening a new one. Include the edition, commit or version, and
whether this happened on a live USB, in a VM or on an installed system.
For a boot failure, include the last message you saw and whether safe
graphics helped. For a build failure, include the failing command.

Remove usernames, file paths, device identifiers, private notes and tokens
from screenshots and logs. Follow [SECURITY.md](SECURITY.md) for sensitive
reports.

## Run the fast checks

Use a regular Linux amd64 account. On Ubuntu 24.04 or 26.04, start in
a checkout with the following tools.

```bash
sudo apt update
sudo apt install git make python3 python3-yaml xorriso squashfs-tools \
  zsh zsh-autosuggestions zsh-syntax-highlighting
make test
```

This checks shell syntax and runs the Python unit tests offline. The ISO
preparation tests use a tiny local fixture. No OS image or model download
is needed. To run one test file, use a command such as
`python3 -B -m unittest discover -s tests -p test_notes.py -v`.

## Find the right files

| Area | Source | Further checks |
| --- | --- | --- |
| Plasma, Harness, launchers and user defaults | [live/](live/) and [artwork/](artwork/) | [Qt and assistant tests](docs/development.md#testing-the-offline-assistant) |
| Packages and installer | [scripts/](scripts/) and [Makefile](Makefile) | [Build an ISO](docs/self-hosting.md#make-the-installer) and [test the offline package path](docs/packages.md#verify-the-install-and-update-path) |
| Functional and unit tests | [tests/](tests/) | [Test in an offline VM](docs/self-hosting.md#test-installation-and-first-boot) |
| Guides and screenshots | [docs/](docs/README.md) | Check links, command examples and visible labels against the current build |

## Licensing

Submit original code under the project's [GPL-3.0-only license](LICENSE).
When adding third-party material, identify its source and license and
preserve the original notices.

## Submit a change

1. Start a branch from `main`. Keep the change focused and explain what a
   user can do differently. For larger features, describe the use case in
   an issue so others can discuss the scope.
2. Follow the style of the files you touch. Add a test for changed behavior
   and update any affected guide. Use a disposable guest for install,
   upgrade and recovery tests.
3. Run `make test` and `git diff --check`. Inspect the files you are about to
   commit. Keep downloads, VM disks, signing keys, account data and generated
   packages out of Git. Build output goes under `.local/`.
4. Open a pull request against `main`. Include the checks you ran, known
   gaps and a screenshot for visible changes. Say which edition and boot
   environment you tested when relevant.

[CI](.github/workflows/ci.yml) runs the fast checks on pull requests.
Maintainers can run [installer builds](docs/self-hosting.md#build-with-github-actions)
separately. A successful build still needs a boot test before it can count
as a verified installation.
