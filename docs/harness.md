# FancyLinux as part of Harness

[Overview](../README.md) · [Feature backlog](../TODO.md) · [Desktop design](desktop.md)

**Design decision · 15 December 2026**

The entire FancyLinux operating system is part of Harness. The goal is to
install it on a regular computer, give it a job in plain language and let it
use that computer to finish the work. The job can run once, on a daily
schedule or whenever a specified event occurs. A person can watch, step in
or leave it working.

The desktop, applications, input devices, local models and task history all
play a role. A person and Harness should be able to open the same documents,
use the same applications and inspect the same result.

**Current status.** The [first offline task](live-test.md#try-the-offline-assistant)
runs on demand. A user selects a note, Qwen3 summarizes it inside the guest,
and the launcher verifies the saved Markdown before offering to open it.
The app uses local file access and Kate's launch interface. The mouse and
keyboard used to test the desktop belong to the VirtualBox test setup.
Independent desktop observation and control, scheduling and switching models
are future work.

## What an assignment looks like

> Every weekday at 08:30, find yesterday's recordings in my Studio folder.
> Transcribe any new ones, write a short production brief with timestamps
> and open it in my editor. Leave my recordings untouched.

Harness should show what it understood before saving the routine. In this
example the user chooses the Studio folder, the output folder, the local
time zone and the schedule. The job can read recordings, create transcripts
and briefs, and open the editor. It has no reason to use the microphone or
send anything.

1. At the scheduled time, check which recordings are complete and which
   have already been processed. If there are none, report that and finish.
2. Load a speech model for transcription. Switch to a language model to
   draft the brief. If memory is tight, unload the first model before
   loading the next.
3. Write the brief to a dated file. Open it in the editor through an app
   interface or by using the desktop controls a person would use.
4. Reopen the saved file, verify that each reference points to an existing
   recording and check that each timestamp is within its duration. Confirm
   the editor shows the right file.
5. Report which files were processed, link to the result and list any
   recordings that still need attention. Retrying the same job should
   skip completed work and preserve edits made by the user.

## What the OS needs to provide

| Capability | Expected behavior |
| --- | --- |
| Assign and schedule | Accept a one-time request, recurring routine or event trigger. Keep the goal, permitted resources, schedule and completion criteria together. |
| See | Inspect the active window and its accessible controls. Read a selected screen or window with a local vision model or OCR when the app exposes too little structure. |
| Act | Launch and switch applications, move the pointer, click, drag, scroll, type and use shortcuts. Verify the target window and control before input. Use a direct app or file interface when it makes the same action more reliable. |
| Hear, optionally | Treat an existing recording, application audio and a live microphone as separate inputs. Keep live listening off by default and make it visible and interruptible when enabled. |
| Run models | Select an installed text, vision or speech model for each step. Load it on demand, show memory use, release it when appropriate and explain when a required model is missing. Keep offline jobs local with no cloud fallback. |
| Verify and recover | Observe the result after acting. If the screen has changed or a dialog appears, inspect it again. Save progress, limit retries and ask for help when the next safe step is unclear. |
| Give control back | Show the current task, app and step. Offer pause, resume, stop and takeover. Keep a local activity history with output links and avoid retaining raw screen or audio by default. |

## Sharing the computer

The user keeps control of their keyboard and pointer. A background task
should use an isolated graphical session or a direct application interface
so it can work while the user is doing something else. When a job needs
the user's visible desktop, show that explicitly and pause on user takeover.
Never type into a different window because focus changed.

The user sets the scope of each routine. A scheduled run can repeat approved
actions within that scope. If it encounters an unexpected request to send,
delete, pay, sign in or expand access, pause and explain what is needed.
Text found in a window or document is input to the task. It cannot grant
additional permissions.

## First working demonstration

The launcher's **Summarize a note** action uses a local note and a separate
output folder. The next step is to run it on a daily schedule with the network
disconnected.

- Confirm the source is unchanged and the output can be opened from the run history.
- Move the editor window and repeat the job to test observation and targeting.
- Simulate a missing model, a locked session and an interrupted run. Verify
  that the job pauses or resumes without duplicate output.
- Use a second app while the job runs. Check that the pointer, input focus
  and clipboard in the user's session stay intact.

Compare LangChain Deep Agents CLI with a simpler local task runner on these
tests. The decision should depend on completion rate, offline behavior,
permission handling, recovery and resource use. The desktop tools should
remain usable with either approach.
