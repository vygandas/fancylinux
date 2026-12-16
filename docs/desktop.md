# Desktop and assistant

[FancyLinux](../README.md) · Design direction recorded 15 December 2026

The first concept got the atmosphere right. The landscape, open space and
compact launcher made the desktop feel inviting. The combination of a full
menu bar, glossy icons and a centered dock came close to macOS. Keep the
calm layout and give FancyLinux a recognizable identity of its own.

## What to keep and what to explore

| Keep from the first concept | Explore in the next design |
| --- | --- |
| The illustrated lake, layered mountains and reflected light | Use the landscape's shapes and colors in original icons and selection highlights. |
| A small floating dock with clear running-app indicators | Try a distinct icon style and spacing. Keep the desktop recognizable when the wallpaper changes. |
| A quiet top bar with the time and essential controls | Put application menus inside their windows and use the panel for workspaces and system status. |
| One compact keyboard launcher | Show the selected file, what Fancy can access and the proposed action in the same place. |

## Silver desktop

The [live preview](live-test.md) starts with **Sunset**. The wallpaper
picker also offers **Alpine** and **Midnight**. Keep the controls legible
against all three, especially where the bright sky meets the mountains.

- Give windows a quiet silver tint, a shallow gradient and space around
  the controls. Keep the content area solid for reading. The red, amber
  and green buttons reveal their symbols together on hover.
- Reserve glass for the launcher, note picker and dock. Vary the blur across each
  surface so patches of the landscape show through more clearly than
  others. Keep the edge to a single faint hairline and let the shadow
  separate the surface from the desktop.
- Mark the applied wallpaper with a checkmark. A separate focus ring
  shows which wallpaper the keyboard will apply next.
- Keep the note picker's toolbar and content on one continuous surface.
  Use the folder artwork for navigation and show dates and file sizes in
  list view. Other apps still provide their own file dialogs.

## How Fancy should work

Fancy is the launcher's assistant. [Harness](harness.md) coordinates the
work across the operating system, including tasks that run on a schedule.

**Super + Space** opens the launcher from any app. **Chat with Fancy**
returns to [the OS chat](agents.md). Type “summarize” to find the original
one-off summary action. An app name should open
the app directly. A request such as “Summarize this note” should use the
selected note and link back to it. “What’s using my disk space?” should
explain measured storage usage and leave files untouched.

The assistant should show which files it can read. Keep inference local,
disable cloud fallback and leave chat history off by default. If a model is
missing, say so and keep ordinary search and app launching available.

### Example interaction

The first concept uses three sample files to show what happens when someone
asks Fancy to organize Downloads.

> **Move 3 files from Downloads?**
>
> - `Fjord.jpg` → Pictures
> - `Travel.pdf` → Documents
> - `Sketch.png` → Pictures
>
> **Cancel** or **Move 3 files**

Cancel leaves every file in place. After approval, show which moves succeeded
and offer **Undo**. If a destination already exists, flag the conflict before
overwriting anything.

The model proposes the moves. A separate component checks the allowed folders
and performs only the approved operations. The model gets no unrestricted
shell or administrator access.

## Design review

For the next concept, hide the logo and change the wallpaper. Can we still
recognize FancyLinux? Then use only the keyboard to open a note, request a
summary and return to the original. Both tests matter.
