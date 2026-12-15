# FancyLinux

FancyLinux is a personal Linux distribution and part of [Harness](docs/harness.md).
The aim is to install it on a regular computer and give it a one-time job
or a daily routine. Harness will use local models and desktop applications
to do the work, check the result and show what it completed. Everyday tasks
should keep working with the network disconnected.

**Status · 15 December 2026**

The [live desktop preview](docs/live-test.md) boots Kubuntu with FancyLinux
artwork, Plasma panels and a local app launcher. You can try it in VirtualBox
without installing Linux. The offline AI assistant and a permanent installer
are planned for later builds.

![Silver wallpaper picker with Midnight selected and a floating dock](docs/images/silver-glass.png)

The [Silver file manager](docs/images/silver-files.png) shows the new window
controls and spacing. Compare it with the earlier Dusk [file manager](docs/images/dusk-files.png)
and [terminal](docs/images/dusk-terminal.png). All screenshots come from VirtualBox.

## What we decided

| Decision | Why |
| --- | --- |
| Make the whole operating system part of Harness. | Tasks can span apps, run on a schedule and produce results the user can inspect on the desktop. |
| Start with [Kubuntu 26.04 LTS](https://kubuntu.org/download/) and [KDE Plasma](https://kde.org/plasma-desktop/). | Keep Ubuntu's package ecosystem and updates while giving us control over the desktop. |
| Make the assistant local and available across apps. | Asking about a document should work without an account, internet access or a second computer. |
| Keep everyday tasks easy with or without AI. | Opening an app, browsing files and changing settings should work even while the model is unloaded. |
| Develop on Windows and test Linux in a virtual machine. | We can try a new desktop or a clean install without disturbing the other PC. |
| Build an installable ISO from versioned packages and configuration. | The same changes can go into a fresh installation or an update to an existing one. |

## Next milestone

Boot a clean Kubuntu virtual machine, install the FancyLinux desktop and
assistant packages, then disconnect the network. Press **Super + Space**,
select a local note and ask for a summary. Open the source from the result.
Stop the model and confirm the same shortcut still launches ordinary apps.

Once that works, test the same experience after a fresh installation from
`FancyLinux-0.1.iso`.

## Project notes

- [Harness design](docs/harness.md) describes how the OS will see and use
  applications, select local models and verify a scheduled task.
- [Feature backlog](TODO.md) tracks preinstalled apps, local models and chat,
  the Deep Agents CLI evaluation and system-wide dictation.
- [Desktop and assistant](docs/desktop.md) covers the original design, what
  to keep, and how Fancy should handle a request that changes files.
- [Development and releases](docs/development.md) covers the two PCs, the
  daily workflow, the USB installer and the decisions that still need testing.
