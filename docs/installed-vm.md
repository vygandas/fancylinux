# FancyLinux on a persistent virtual disk

[Overview](../README.md) · [Live desktop](live-test.md) · [Harness](harness.md)

In VirtualBox Manager on the development PC, select **FancyLinux-Installed-v3**
and click **Show** if it is running or **Start** if it is off. Leave the
default boot entry selected. The guest may briefly show a `vmwgfx` warning
and a black screen before Plasma appears. The top bar and dock load last.

The VM boots directly from a writable virtual hard disk. Use it for test
data only. It automatically signs in as `fancy`, a non-admin account with a
locked password. Automatic screen locking is disabled. Anyone with access
to the VM can read the unencrypted disk. There is no network adapter,
shared folder, host clipboard or drag and drop. Use **Restart** or
**Shut Down** inside Plasma to finish a session. Avoid manually locking it.

## Start a conversation

[Harness Chat](agents.md) opens at login. Ask a question, attach a note
or use **Agents** to configure who can delegate to whom. Use **Models**
to see which hardware and local models this guest can use.
The earlier v2 guest keeps its own disk and opens the previous interface.

## Try a daily summary

1. Select **Harness** in the top bar, then **Routine**. Click **Run now** with the sample
   [Studio handoff.md](../live/Studio%20handoff.md), or use **Choose note…**
   to pick a UTF-8 `.txt` or `.md` file of up to 1,600 bytes.
2. Click **Open summary**. Check the decision, names and deadlines in Kate.
   The guest uses Qwen3 0.6B on one CPU thread. Harness checks that the note
   stayed unchanged and the saved text matches the model response.
   You still need to check accuracy.
3. Enter a local time in 24-hour format and press **Enter**. Daily runs
   start paused. Turn on the switch to enable them. The VM uses
   `Europe/Vilnius`. If today's time has already passed, the routine is due
   at the next minute check, even when the window is closed.
4. Open **History** to see manual and scheduled runs. Click **Open** beside
   a successful run. Identical results reuse a file. If you edit a summary,
   a later run preserves it and saves a separate copy when needed.
5. Pause the schedule, restart the VM and reopen **Harness**. Confirm that
   the schedule is still paused and the saved result opens from History.

The [user timer](../live/fancy-routine.timer) checks each minute during the
user session. A late login can catch up today's job. It never replays a
backlog of prior days. A failed or interrupted attempt consumes today's
scheduled slot. **Run now** can retry and does not change the daily slot.
Pausing stops future scheduled runs. The timer can remain active while the
routine is paused.

The [runner](../live/routine.py) keeps the selection, schedule, last
scheduled day and up to 15 completed attempts in
`~/.config/fancylinux/routine.json`. This includes file paths, timestamps,
trigger and errors. The actual summaries live in
`~/Documents/Harness/Summaries/`. Removing entries from the history by
running more jobs leaves those files intact. The launcher's separate
**Summarize a note** action uses the same folder and has its own interface.

## Build a clean guest

Use the project root in Ubuntu on WSL2. Put the
[Kubuntu base ISO](live-test.md#rebuild-on-a-fresh-checkout) under
`.local/iso/` as `kubuntu-26.04.1-desktop-amd64.iso`. The live image build
is optional. The required tools include `curl`, `tar`, `unzip`, `coreutils`,
`xorriso`, `squashfs-tools`, `fakeroot`, `mtools`, `uuid-runtime`, `fdisk`
and `e2fsprogs`. Allow space for the extracted system and temporary disk
files in WSL, plus the 20 GiB image and a growing VDI on Windows.

```bash
bash scripts/prepare-assistant.sh
bash scripts/prepare-deepagents.sh
bash scripts/build-installed.sh FancyLinux-Test
```

Only the initial downloads need the network. The [builder](../scripts/build-installed.sh)
verifies the base filesystem and model checksums, stages the
[shared desktop](../scripts/stage-desktop.sh), then creates an EFI partition
and [ext4 root](../scripts/install-root.sh) inside a new file. It runs
without sudo or loop mounts. The output is `.local/iso/FancyLinux-Test.raw`
with a SHA-256 file. This is a VM development image. USB installation,
physical disk selection, account setup and hardware drivers need separate tests.

In Windows PowerShell, from the project root, run

```powershell
.\scripts\start-installed.ps1 -Name FancyLinux-Test -Image FancyLinux-Test
```

The [launcher](../scripts/start-installed.ps1) checks the hash, converts the
base image to a dynamic VDI under `.local/vm/FancyLinux-Test/` and starts
a headless EFI guest with one CPU, HPET, 8 GiB of RAM and no DVD. These
settings let us keep Hyper-V enabled on the development PC. Changes are
written to the VDI. Starting another guest from the raw image gives it a
fresh home directory. Choose an unused build name and VM name for each
iteration. Start an existing guest directly from VirtualBox Manager.

## Research guest

The default launcher leaves networking disabled. To test a public search,
use a new guest with its own VDI. The switch below enables VirtualBox NAT
for that guest, so applications in it can access the network. The VM has
no shared folders, shared clipboard or host drag-and-drop.

```powershell
.\scripts\start-installed.ps1 -Name FancyLinux-Research -Image FancyLinux-Test -ResearchNetwork
```

In Harness, follow the [research test](agents.md#public-research).
For desktop testing the [guest pointer script](../scripts/guest-pointer.ps1)
accepts only a separate, headless research VM by name and UUID. It refuses
interactive windows. It uses the guest's virtual tablet and saves a PNG
under `.local/`. Harness itself does not depend on VirtualBox.

## Verify persistence

After running the sample, enter these commands in the VM's terminal before
and after a normal reboot.

```bash
findmnt -no SOURCE,FSTYPE /
cat /proc/sys/kernel/random/boot_id
sha256sum ~/Documents/"Studio handoff.md" ~/Documents/Harness/Summaries/*.md ~/.config/fancylinux/routine.json
systemctl --user is-active fancy-routine.timer
```

With the schedule paused, expect an ext4 root, a different boot ID, the same
three checksums and an active timer. Check **History** as well. If a scheduled run is missing, use
`systemctl --user list-timers fancy-routine.timer` and
`journalctl --user -u fancy-routine.service -b` in the guest.

On 15 December 2026 the v2 guest passed this test on the Windows development
PC. The [manual and scheduled runs](images/harness-history.png) produced
one identical summary. The scheduled job ran with the Control Center closed.
After a restart, the [desktop](images/harness-control.png) kept Midnight,
both history entries and the paused schedule.
