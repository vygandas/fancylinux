# FancyLinux Image Studio

Use this optional per-user setup to produce backgrounds, reference edits,
transparent foregrounds and upscaled PNGs for thumbnails. The installer
downloads weights on the workstation. Git and the installer ISO stay small.

## Install

On Linux amd64 run the following from the repository as your desktop user.
Use Git, curl, Python 3, xdg-utils, a recent NVIDIA driver that supports CUDA
12.8 and an internet connection during setup. The tested host has a 16 GB
RTX 5080. Leave space for the models, the Python environment and download
caches. With the optional research models the installation uses about 46 GiB.

```bash
make image-studio
```

For non-commercial research or evaluation, review the
[Qwen Research License](https://huggingface.co/Qwen/Qwen-Image-2.1/blob/main/LICENSE)
first. Running `make image-studio-research` installs the complete set including
Qwen Image 2.1 Turbo. The license requires separate authorization for commercial
use. The normal target skips its weights. Reinstalling the normal target leaves
previously downloaded research weights in place.

The [installer](../scripts/install-image-studio.sh) pins ComfyUI, creates a
dedicated Python 3.12 environment, checks model SHA-256 digests and installs
the desktop entry and commands. See the [package versions](../live/image-studio/requirements.lock)
and [download manifest](../live/image-studio/models.lock). Stop ComfyUI before
rerunning the installer. Interrupted model transfers can resume.

## Choose a tool

| Tool | Purpose |
| --- | --- |
| [FLUX.2 Klein 4B](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B) | Default four-step generation and single-reference editing |
| [Z-Image Turbo](https://huggingface.co/Tongyi-MAI/Z-Image-Turbo) | Eight-step environment and photographic generation with INT8 weights |
| [BEN2](https://huggingface.co/PramaLLC/BEN2) | CPU cutouts with an alpha channel, preserving the original dimensions |
| [Real-ESRGAN x2plus](https://github.com/xinntao/Real-ESRGAN) | Double the image dimensions and resize any existing alpha channel |
| [Qwen Image 2.1 Turbo](https://huggingface.co/Comfy-Org/Qwen-Image-2.1) | Optional research-only INT8 generation, including RGBA experiments |

## Make a thumbnail

Open **FancyLinux Image Studio** in the application launcher, or run
`~/.local/bin/image-studio open`. For terminal-only use, run
`~/.local/bin/image-studio` and visit [ComfyUI](http://127.0.0.1:8188).
Drop an API graph from `~/.local/share/image-studio/workflows/` onto
the canvas. Select your own input for edit and upscale workflows.
The graphs come from [workflows.py](../live/image-studio/workflows.py).
Use the Qwen graph only for research. The graphical interface does not
enforce the CLI research switch.

The commands below also work with the UI closed. Each starts a temporary
server when needed and stops it afterward. Keep the UI running to reuse
loaded weights across variants. Add `~/.local/bin` to PATH for short names.

```bash
image-generate "Cinematic deep blue studio, emerald rim light on right, empty dark left, no words" background.png --model z --seed 41
image-generate "A single red enamel rocket, full silhouette against a clean white background" rocket.png --width 1024 --height 1024 --seed 42
image-edit rocket.png "Change red enamel to emerald green, preserve the silhouette" green.png --seed 43
image-cutout green.png foreground.png
image-upscale foreground.png foreground-2x.png
```

Start with 1280 × 720 for a 16:9 background. Use multiples of 16 for custom
dimensions. Editing fits the reference to about one megapixel at most and
rounds dimensions to multiples of 16. For a face or product that must remain
accurate, start with the actual photo and run `image-cutout` directly.
Keep generated elements separate and use editable text for names and titles.
In PhotoCraft, open the background, import the foreground as its own layer,
and check the composition at small size before exporting. Save the layered
project as well as a flattened thumbnail. The [global skill](../live/image-studio/skills/image-studio/SKILL.md)
explains the handoff. Start a new Claude Code or Codex session after installation.
Both dev8 editions download PhotoCraft during online [ArtCraft setup](artcraft.md).
If you installed offline, connect and choose **Install ArtCraft** in the
application menu or run `sudo fancy-install-artcraft`. Automated composition
also needs the agent bridge configured in your client.

For a non-commercial transparency experiment with Qwen installed, run

```bash
image-generate "RGBA image with transparency, single emerald sticker on a transparent background" experiment.png --model qwen --research --width 1024 --height 1024
```

## Verify and maintain

- Close any running ComfyUI server, then run `make smoke-image`. To include
  the Qwen research check, run `bash tests/smoke-image.sh --research`.
  `make test` checks graph structure and pinned assets without downloads.
- The server binds to loopback port 8188. Offline mode disables partner nodes,
  custom nodes are disabled, and generated PNGs omit prompt metadata. Keep a
  record of seeds, prompts and versions for reproducibility. ComfyUI can retain
  local prompt history, UI uploads and outputs under `~/.local/share/image-studio/comfy`.
- CLI commands refuse existing output paths. Temporary inputs are removed
  after processing. Check `~/.local/share/image-studio/server.log` if automatic
  startup fails, or run the server in a terminal to see live diagnostics.
- The CLI queues local GPU work. ComfyUI handles model offloading. Run
  `image-studio free` to unload idle models before using ACE-Step or WhisperX.
  Stop the foreground server with Ctrl+C. Independent applications do not
  automatically evict each other's models.
- When updating, change the revision, locks and graphs together. Test each
  graph against the new version before replacing an existing checkout.
