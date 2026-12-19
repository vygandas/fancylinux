"""Local ComfyUI launcher and single-image tools for FancyLinux."""

import argparse
import contextlib
import fcntl
import json
import os
from pathlib import Path
import secrets
import subprocess
import sys
import tempfile
import time
from urllib.error import HTTPError, URLError
from urllib.request import build_opener, ProxyHandler, Request

from PIL import Image, ImageChops, ImageOps

from workflows import workflow

ROOT = Path(__file__).resolve().parent
COMFY = ROOT / "comfy"
BASE = "http://127.0.0.1:8188"
LOCAL = build_opener(ProxyHandler({}))


def request(path, data=None):
    req = Request(
        BASE + path,
        None if data is None else json.dumps(data).encode(),
        {"Content-Type": "application/json"},
    )
    try:
        with LOCAL.open(req, timeout=30) as response:
            raw = response.read()
            return json.loads(raw) if raw else {}
    except HTTPError as exc:
        raise SystemExit(exc.read().decode(errors="replace")[:2000]) from exc


def running():
    try:
        stats = request("/system_stats")
    except URLError:
        return False
    if str(COMFY / "main.py") not in stats.get("system", {}).get("argv", []):
        raise SystemExit("Port 8188 is occupied by a different server.")
    return True


def server_args():
    os.environ.update(HF_HUB_OFFLINE="1", HF_HUB_DISABLE_TELEMETRY="1")
    return [
        sys.executable,
        str(COMFY / "main.py"),
        "--listen",
        "127.0.0.1",
        "--port",
        "8188",
        "--offline",
        "--disable-all-custom-nodes",
        "--disable-metadata",
        "--reserve-vram",
        "1.5",
    ]


@contextlib.contextmanager
def temporary_server():
    if running():
        yield
        return
    log = ROOT / "server.log"
    with log.open("wb") as stream:
        proc = subprocess.Popen(
            server_args(), cwd=COMFY, stdout=stream, stderr=subprocess.STDOUT
        )
        try:
            for _ in range(180):
                if proc.poll() is not None:
                    raise SystemExit(f"ComfyUI failed to start. See {log}")
                if running():
                    yield
                    return
                time.sleep(1)
            raise SystemExit(f"ComfyUI startup timed out. See {log}")
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=15)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()


def cutout(image):
    import numpy as np
    import onnxruntime as ort

    opts = ort.SessionOptions()
    opts.intra_op_num_threads = min(8, os.cpu_count() or 1)
    model = ort.InferenceSession(
        str(COMFY / "models/BEN2_Base.onnx"), opts, providers=["CPUExecutionProvider"]
    )
    entry = model.get_inputs()[0]
    rgb = image.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    rgb = np.asarray(rgb, dtype=np.float32) / 255
    rgb = (rgb - [0.485, 0.456, 0.406]) / [0.229, 0.224, 0.225]
    dtype = np.float16 if "float16" in entry.type else np.float32
    tensor = rgb.transpose(2, 0, 1)[None].astype(dtype)
    mask = model.run(None, {entry.name: tensor})[0].squeeze()
    alpha = Image.fromarray((mask.clip(0, 1) * 255).round().astype("uint8"))
    alpha = alpha.resize(image.size, Image.Resampling.LANCZOS)
    result = image.convert("RGBA")
    result.putalpha(ImageChops.multiply(alpha, result.getchannel("A")))
    return result


def render(graph):
    # A unique name prevents a cached SaveImage result from pointing to a removed file.
    graph["20"]["inputs"]["filename_prefix"] = "FancyLinux/cli-" + secrets.token_hex(12)
    job = request("/prompt", {"prompt": graph})["prompt_id"]
    for _ in range(1800):
        record = request("/history/" + job).get(job)
        if record:
            if record["status"]["status_str"] != "success":
                for event, details in record["status"]["messages"]:
                    if event == "execution_error":
                        raise SystemExit(
                            details.get("exception_message", "ComfyUI failed")
                        )
                raise SystemExit("ComfyUI job failed or was interrupted")
            info = record["outputs"]["20"]["images"][0]
            root = (COMFY / "output" / "FancyLinux").resolve()
            path = (COMFY / "output" / info["subfolder"] / info["filename"]).resolve()
            if path.parent != root or not path.name.startswith(
                graph["20"]["inputs"]["filename_prefix"].split("/")[-1]
            ):
                raise SystemExit("Unexpected output path")
            with Image.open(path) as output:
                result = output.copy()
            path.unlink()
            return result
        time.sleep(1)
    raise SystemExit("Image generation timed out")


def process(args, model):
    if model == "qwen" and not args.research:
        raise SystemExit(
            "Qwen Image 2.1 requires --research for research or evaluation use."
        )
    if (
        model == "qwen"
        and not (
            COMFY
            / "models/diffusion_models/qwen_image_2.1_turbo_int8_convrot.safetensors"
        ).exists()
    ):
        raise SystemExit("Run make image-studio-research to install Qwen.")
    image = None
    if args.input:
        with Image.open(args.input) as source:
            image = ImageOps.exif_transpose(source)
    if model == "cutout":
        return cutout(image)
    width, height = args.width, args.height
    if args.command == "image-edit":
        w, h = image.size
        scale = min(1.0, (1048576 / (w * h)) ** 0.5)
        width, height = [max(16, round(side * scale / 16) * 16) for side in (w, h)]
        image = image.resize((width, height), Image.Resampling.LANCZOS)
    multiple = 16
    if min(width, height) < 16 or width % multiple or height % multiple:
        raise SystemExit(f"Use positive dimensions in multiples of {multiple}.")
    seed = args.seed if args.seed is not None else secrets.randbits(48)
    with (ROOT / "queue.lock").open("a") as lock, contextlib.ExitStack() as stack:
        fcntl.flock(lock, fcntl.LOCK_EX)
        name = None
        if image is not None:
            tmp = stack.enter_context(
                tempfile.NamedTemporaryFile(dir=COMFY / "input", suffix=".png")
            )
            image.convert("RGB").save(tmp, "PNG")
            tmp.flush()
            name = Path(tmp.name).name
        graph = workflow(model, args.prompt, seed, width, height, name)
        print(f"Running {model} with seed {seed}", flush=True)
        with temporary_server():
            result = render(graph)
        if model == "upscale" and "A" in image.getbands():
            result.putalpha(
                image.getchannel("A").resize(result.size, Image.Resampling.LANCZOS)
            )
        return result


def main():
    command = sys.argv[1]
    parser = argparse.ArgumentParser(prog=command)
    parser.set_defaults(
        command=command,
        input=None,
        prompt="",
        seed=None,
        model="flux",
        width=1280,
        height=720,
        research=False,
    )
    if command == "image-studio":
        parser.add_argument(
            "action", choices=["start", "open", "free"], nargs="?", default="start"
        )
        action = parser.parse_args(sys.argv[2:]).action
        if action == "free":
            if running():
                queue = request("/queue")
                if queue["queue_running"] or queue["queue_pending"]:
                    raise SystemExit("ComfyUI is busy.")
                request("/free", {"unload_models": True, "free_memory": True})
            return
        if running():
            if action == "open":
                subprocess.run(["xdg-open", BASE], check=True)
            print(BASE)
            return
        os.chdir(COMFY)
        os.execv(
            sys.executable,
            server_args()
            + ["--auto-launch" if action == "open" else "--disable-auto-launch"],
        )
    if command != "image-generate":
        parser.add_argument("input", type=Path)
    if command in ("image-generate", "image-edit"):
        parser.add_argument("prompt")
        parser.add_argument("--seed", type=int)
    if command == "image-generate":
        parser.add_argument("--model", choices=["flux", "z", "qwen"], default="flux")
        parser.add_argument("--research", action="store_true")
        parser.add_argument("--width", type=int, default=1280)
        parser.add_argument("--height", type=int, default=720)
    parser.add_argument("output", type=Path)
    args = parser.parse_args(sys.argv[2:])
    if (
        args.output.exists()
        or args.output.suffix.lower() != ".png"
        or not args.output.parent.is_dir()
    ):
        parser.error("Choose an unused PNG path in an existing directory")
    model = {"image-cutout": "cutout", "image-upscale": "upscale"}.get(
        command, args.model
    )
    result = process(args, model)
    with args.output.open("xb") as dest:
        result.save(dest, format="PNG")
    print(args.output, result.size, result.mode)


if __name__ == "__main__":
    main()
