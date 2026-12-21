# Harness agent prototype

[Overview](../README.md) · [Installed VM](installed-vm.md) · [Harness design](harness.md)

Harness is an unfinished experiment with local agents. These examples
describe individual features under development. For a local coding
session on Workstation, start with [OpenCode](opencode.md).

**Fancy** routes requests inside the prototype. Open **Harness** from the top bar or
choose **Chat with Fancy** in the **Super + Space** launcher. Start with
an ordinary question. For example, try “How much disk space is free?”
The answer uses the guest's own storage reading.
Type `/help` for the tools available on the current delegation path.

## Try a handoff

1. In Chat, choose **Attach note** and open `Documents/Studio handoff.md`.
2. Ask “Who owns the captions and when are they due?”
3. Check the names above the reply. **Fancy → Notes · Attached note**
   means Fancy sent a task to Notes and Notes read the attached text.
   The answer should identify Leo and Friday. Check important facts
   against the original.
4. Choose **Agents → Editor → Chat** to talk to Editor privately.
   Try “Rewrite as a headline. The trailer is ready for Monday.”
   Use **Main chat** to return to Fancy's conversation.

Each agent has a separate in-memory conversation. **New chat** clears the
current one. Closing Harness clears all of them. Up to 30 turns display per
agent. Up to eight recent successful exchanges fit into a new request,
depending on their length. **Stop** cancels the worker and its model.
**History** records the separate daily routine.

## Build a specialist with a team

Open **Agents → New agent**. The development PC's v3 guest already has this
example saved. In that guest choose **Agents → Producer → Edit** to inspect
it. On a fresh image, follow the settings below.

![Configuring the Producer with two tools and two subagents](images/harness-producer.png)

| Field | Example |
| --- | --- |
| Name | Producer |
| When to use this agent | Prepare a recording checklist or a production plan. |
| System prompt | You are a video producer. Give three short, actionable steps in shoot order. Flag anything that needs a decision. |
| Tools | Attached note, Local time |
| Can delegate to | Notes, Editor |
| Let the OS agent delegate here | On |

Save, check the [team list](images/harness-agents.png) and try these requests
in the main conversation.

- “Prepare a recording checklist for a podcast.” Fancy matches the task
  against the specialists it can use.
- `@producer Give me a checklist for filming a product demo.` This requests
  Producer by its stable ID. **@ Delegate** can insert an ID for you.
- `@producer @editor Rewrite as a headline. We recorded the demo in one take.`
  Producer hands the request to Editor. Editor replies to Producer, which
  returns the answer to Fancy. Each agent can call only the children you
  chose for it. To make Editor reachable exclusively through Producer from
  the main chat, remove Editor from Fancy's direct children.

Edit **Fancy** to change its own prompt, tools or team. A profile can have
several possible children. Each turn follows one path, with at most three
handoffs and 12 profiles in total. Harness rejects loops. Removing a
specialist also removes references to it. Profiles persist in
`~/.config/fancylinux/agents.json`. Changing a profile resets its direct
conversation. The VM disk is unencrypted, so keep secrets out of prompts.

## What goes to a specialist

The [local runner](../live/agent_runtime.py) uses the Deep Agents SDK's
`SubAgentMiddleware` and [`CompiledSubAgent`](https://docs.langchain.com/oss/python/deepagents/subagents#compiledsubagent)
with LangChain's `create_agent`.
It builds the configured team for a turn. A specialist receives the current
task and its own instructions. The parent keeps its transcript private.
A reply goes back up the chain verbatim. Each inference uses the same
selected local model. The first implementation runs one branch at a time.

- For automatic routing, Harness recognizes a few English clock and
  storage questions, matches words in names and descriptions, and offers
  an attached note to Notes by default. When several specialists match,
  Qwen chooses among those candidates or answers directly. Use an explicit
  handle for predictable delegation, especially in other languages.
- Each step can only narrow the calling agent's tool permissions. For
  example, if Producer has no disk access, its children cannot check disk
  space on that route. Opening a direct chat starts with that agent's
  own permissions.
- An attachment is one selected local UTF-8 text or Markdown file, up to
  1,600 bytes. Every agent on the chosen route needs the note permission.
  The attachment is sent for one turn. Facts in replies can remain in the
  conversation until cleared. An agent cannot choose other paths.
- Local clock and storage tools answer requests for a reading. The existing
  **Routine** is a separate, opt-in action that can save a summary. Agents
  cannot create schedules yet.

## Public research

Use the [network-enabled guest](installed-vm.md#research-guest). Try
“Find a complaint about buffer.com on Reddit” or type `/reddit` followed
by a short public topic. Check the exact search phrase and choose **Search
once**. Editing the message cancels the proposed search. Existing profiles
need **Reddit search** enabled on each agent in the delegation chain.

The [browser](../live/research_browser.py) uses a fresh off-the-record Qt
WebEngine profile. It tries Google first, with Brave Search and DuckDuckGo
as alternatives.
It looks for a public Reddit post, opens a matching permalink and quotes
an excerpt with its source. A preview is labeled when the full post cannot
be read. Use **Open thread in Firefox** to inspect the source in a private
window. A search result is a lead. It cannot establish how widespread an
issue is. The research window has no sign-in, voting or posting workflow.

Search engines and sites can see the network request. The browser receives
only the reviewed query. It never receives your chat, screenshot or note.
Search pages can load their own assets. Ordinary chat uses the local model.

## Desktop commands

With **Desktop** enabled, try “Open Files”, “Open Terminal”, “Open Firefox”, “Open Kate”,
“Open Settings” or “Open Calculator”. Harness sends a fixed application
launch request with no file, URL or shell arguments. Launching an application
does not verify that its window appeared.

| Message | What happens in Plasma |
| --- | --- |
| `/screen` or “Take a screenshot” | Request one image of a selected monitor |
| `/look` | Read the visible English text locally with Tesseract |
| `/look What is the active window title?` | Ask the local text model a question about the recognized text |
| `/move 200 150` | Move the pointer to pixel 200, 150 |
| `/click 200 150` | Press and release the left button once |
| `/drag 450 100 520 140` | Drag from the first point to the second |

Select one monitor in the system dialog. The [desktop session](../live/desktop_session.py)
uses Wayland portals and PipeWire. The origin is the upper left of the
selected monitor. Check the target before clicking or dragging. A coordinate
can activate any control underneath it. Chat accepts these actions only from
explicit commands, never from model output or text on a website. The most
recent screenshot is kept in memory and displayed in the chat. The bundled
text model cannot interpret pixels directly. OCR can miss small or stylized
labels. Screen turns are excluded from later model prompts.

## Choose a local model

[**Models**](images/harness-models.png) reports available system RAM and
the NVIDIA device and free VRAM seen by the Vulkan runner. Starting in dev4,
Harness detects NVIDIA cards through Vulkan with either Mesa NVK (Nouveau)
or NVIDIA's driver. A supported card can work offline on the first boot.
VirtualBox uses its own virtual display and the CPU path.

Run `fancy-gpu-test --status` for device discovery or **Updates → Test GPU**
for an offline Qwen3 check. The test uses the same 8,192-token context as
chat, checks the answer and reports the number of layers on the GPU.
If the test fails, close other GPU apps and check **Models → Rescan**.
Use **Updates → Driver Manager** if a driver change is needed, then restart
and test again. Driver downloads may need a network connection.

Plasma System Monitor can display 0% load, 0 MHz and 0°C on Nouveau even
during inference. On the RTX 2070 SUPER the kernel accepted GPU work while
all three readings stayed at zero. From the checkout, run `make benchmark-gpu`
on the installed system to compare Vulkan and CPU generation with the same
512-token workload. It reports verified layer placement, decoding speed and
wall time including startup. It uses the bundled model and a fixed prompt
without changing your preferences.

The bundled model is Qwen3 0.6B. Use the [optional 4B and 8B packs](model-packs.md)
or place trusted, single-file dense Qwen3
GGUFs in `~/Documents/Harness/Models/` and choose **Rescan**, then
**Test & use**. The test checks a short offline response. A changed
file needs another test. Model selection applies to chat and its agents.
Notes and the daily summary use the bundled model with the same automatic
layer placement.

### How Automatic chooses

- At each chat request, allow up to 80% of available RAM after leaving 2 GiB
  for other work. Each candidate must fit that budget even on a GPU system.
- Skip a model in Automatic if its one-word test took over ten seconds.
  You can still select it manually. After losing the GPU driver, retest a
  GPU-tested model on CPU before using it again.
- For an NVIDIA Vulkan device, target 1.5 GiB of free VRAM for desktop use.
  Allow another 1 GiB when estimating cache and working memory for chat.
  Prefer the largest tested parameter count with room for at least 80% of
  its weights on the card. Otherwise use the bundled model if it fits.
  A CPU-only machine ranks tested models by parameter count within the RAM budget.
- For example, 7 GiB free on an 8 GiB card leaves an estimated 4.5 GiB
  for weights. A 5 GiB GGUF is a candidate for hybrid mode. An 8 GiB file
  needs manual selection in that situation. Try a four-bit 4B model first
  and measure it with your usual apps open.
- **GPU**, **Hybrid** and **CPU** are estimates. The pinned
  [llama.cpp runner](https://github.com/ggml-org/llama.cpp/blob/b13331/common/arg.cpp)
  calculates the split at load time with `--fit on --fit-target 1536`.
  CPU layers use system RAM, which can slow generation. The margin is a
  target. It cannot prevent another app from taking memory. A failed GPU
  generation can retry once on CPU if the current RAM check passes.
  Set `FANCY_CPU_ONLY=1` before starting Harness to disable GPU use.

No automatic downloads, model quality scores or cloud fallback are involved.
