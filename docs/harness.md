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

The [ArtCraft suite](artcraft.md) is part of that workflow. A person should
be able to describe an app, a design or a video to Harness, then open the
editable project, make changes and ask an agent to continue from there.

**Current status.** The [main chat](agents.md) can delegate tasks across
a user-configured team and show the route a reply took. Agents can read an
attached note, local time and free disk space when allowed. Chat supports
switching local Qwen3 models. The [daily routine](installed-vm.md#try-a-daily-summary)
independently checks the saved Markdown and keeps a history with links to
open the results in Kate. Harness has a dedicated read-only research browser
and [Plasma desktop tools](agents.md#desktop-commands), including local
English OCR from the selected screen. A separate VirtualBox
test driver can exercise the guest without moving the Windows pointer.

The goal is for agents to work across the whole OS within their granted
permissions. Let them complete routine, reversible steps. Pause before a
destructive step, show the target and consequence, and wait for the user.
Until Harness can identify the target reliably, the user supplies exact
pointer commands. There is no general shell or model-directed click loop.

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

Both **Summarize a note** in the launcher and **Daily summary** in Harness
use a local note and a separate output folder. The Control Center passes
the configured source to a [local runner](../live/routine.py) that can also
run without a window. The [persistence test](installed-vm.md#verify-persistence)
checks that the summary and its history survive a restart.

The next demonstration should open and verify the result in Kate using
desktop observation.

- Confirm the source is unchanged and the output can be opened from the run history.
- Move the editor window and repeat the job to test observation and targeting.
- Simulate a missing model, a locked session and an interrupted run. Verify
  that the job pauses or resumes without duplicate output.
- Use a second app while the job runs. Check that the pointer, input focus
  and clipboard in the user's session stay intact.

The [chat worker](../live/agent_runtime.py) embeds LangChain's Deep Agents
delegation middleware. Compare it with the simpler daily runner for offline
completion, recovery, resource use and permission handling before letting
chat create schedules. Keep any future terminal client optional.
