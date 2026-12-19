---
name: image-studio
description: Generate local thumbnail backgrounds and standalone elements, edit a reference photo with FLUX.2 Klein, remove backgrounds with BEN2, upscale PNGs with Real-ESRGAN and prepare editable PhotoCraft compositions. Use for local image requests, YouTube thumbnails and transparent overlays.
---

Keep inputs local and work in a new project directory. Preserve originals. Use the user's approved reference photo or video frame for their likeness. Inspect source dimensions and alpha before starting. Avoid running heavy jobs alongside ACE-Step or WhisperX on the same GPU.

## Create assets

The commands use the installed local ComfyUI server or start a temporary one. Output must be a new PNG. Use absolute paths when handing assets to other apps.

```bash
~/.local/bin/image-generate "Cinematic cobalt workshop, silver robot on right, soft dark wall on left for headline, no lettering" background.png --model z --seed 41
~/.local/bin/image-generate "Single enamel rocket, full silhouette, white backdrop, no text" rocket.png --width 1024 --height 1024 --seed 42
~/.local/bin/image-edit rocket.png "Change red enamel to emerald green, keep shape and viewpoint" green.png --seed 43
~/.local/bin/image-cutout green.png element.png
~/.local/bin/image-upscale element.png element-2x.png
```

Choose FLUX.2 Klein 4B (default) for editing and general generation or Z-Image Turbo (--model z) for realistic environments. For thumbnail backgrounds start at 1280 × 720, with negative space for type. For accurate photos, use the original with image-cutout. Generative edits may change identity and text. Check cutout edges on light and dark backgrounds, missing details, and alpha. Keep the seed, model and prompt with each variant. Only use Qwen Image 2.1 Turbo when the user explicitly requests research or evaluation and understands the research-only license. Never use it by default for channel assets.

## Compose in PhotoCraft

If ArtCraft is available, discover PhotoCraft with craft_list_apps and craft_find_tools. Use doc_open for the background. Discover the installed layer import and typography commands with command_list before using command_run. Place each PNG on its own named layer, add short high-contrast editable text and leave the bottom right corner clear of important details. Inspect doc_inspect and render_preview. Check the headline at phone size. Save a layered project and export a separate flattened PNG. If the bridge is unavailable, deliver the separate PNGs and disclose that composition is pending.

Run ~/.local/bin/image-studio open for the interactive UI. Use ~/.local/bin/image-studio free to release an idle persistent server's model memory after a job when appropriate. Keep the server on loopback.
