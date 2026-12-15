# FancyLinux

FancyLinux is a personal Linux distribution and part of [Harness](docs/harness.md).
The aim is to install it on a regular computer and give it a one-time job
or a daily routine. Harness will use local models and desktop applications
to do the work, check the result and show what it completed. Everyday tasks
should keep working with the network disconnected.

**Status · 15 December 2026**

The [Harness preview](docs/live-test.md#try-the-offline-assistant) runs an
offline note assistant on the FancyLinux desktop. Open the launcher with
**Super + Space**, choose **Summarize a note** and try the sample or pick
a short text file. You can open both the source and the saved summary in Kate.

The virtual machine has no network adapter. It boots from a live ISO, so
changes disappear at shutdown. A permanent installer is still planned.

![The Harness note picker with a translucent sidebar and the Home folder in grid view](docs/images/harness-picker.png)

See the [note list](docs/images/harness-documents.png) and the [offline summary](docs/images/harness-summary.png).
Earlier VirtualBox captures show the Silver [wallpaper picker](docs/images/silver-glass.png)
and [file manager](docs/images/silver-files.png) and the Dusk [terminal](docs/images/dusk-terminal.png).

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

Run the same note task on a schedule, with a history of saved results and a
way to pause it. Test recovery if the note changes, the session locks or the
model is missing. Then test the same experience after a clean installation.

## Project notes

- [Harness design](docs/harness.md) describes how the OS will see and use
  applications, select local models and verify a scheduled task.
- [Feature backlog](TODO.md) tracks preinstalled apps, local models and chat,
  the Deep Agents CLI evaluation and system-wide dictation.
- [Desktop and assistant](docs/desktop.md) covers the original design, what
  to keep, and how Fancy should handle a request that changes files.
- [Development and releases](docs/development.md) covers the two PCs, the
  daily workflow, the USB installer and the decisions that still need testing.
