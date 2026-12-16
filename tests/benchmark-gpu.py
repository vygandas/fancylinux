"""Compare installed Qwen3 runners on one fixed, offline 512-token workload."""

import re
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path("/usr/share/fancylinux")
if not (ROOT / "inference.py").is_file():
    sys.exit("Run this check on an installed FancyLinux system.")
sys.path.insert(0, str(ROOT))
from inference import command

PAYLOAD = ROOT / "assistant"
PROMPT = (b"<|im_start|>user\nWrite a long guide to sorting a list in Python with examples."
          b"<|im_end|>\n<|im_start|>assistant\n<think>\n\n</think>\n\n")


def measure(cpu):
    args = command(PAYLOAD, cpu_only=cpu)
    if not cpu and "--device" not in args:
        sys.exit("No usable NVIDIA device. Check fancy-gpu-test and free VRAM.")
    label = "CPU" if cpu else args[args.index("--device") + 1]
    args.remove("--no-perf")
    args.append("--ignore-eos")
    for flag, value in (("-c", "8192"), ("-n", "512"), ("-lv", "4")):
        args[args.index(flag) + 1] = value
    print(f"Running {label}…", flush=True)
    start = time.monotonic()
    result = subprocess.run(args, cwd=Path(args[0]).parent, input=PROMPT,
                            stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, timeout=180)
    elapsed = time.monotonic() - start
    if result.returncode:
        sys.exit(f"{label} failed. No fallback is used in this comparison.")
    log = result.stderr.decode(errors="replace")
    if not cpu:
        layers = re.search(r"offloaded (\d+)/(\d+) layers to GPU", log)
        if not layers or not 0 < int(layers[1]) <= int(layers[2]):
            sys.exit("No verified GPU offload.")
        print(f"{layers[1]}/{layers[2]} layers on GPU")
    # llama.cpp counts the first token in prompt evaluation.
    rate = re.search(r"eval time =[^\n]*? /\s+511 runs .*?([\d.]+) tokens per second", log)
    if not rate:
        sys.exit(f"{label} did not report a complete run.")
    print(f"{label} generated {rate[1]} tokens/s. Total wall time {elapsed:.2f} s.", flush=True)


try:
    measure(cpu=False)
    measure(cpu=True)
except (OSError, subprocess.TimeoutExpired) as error:
    sys.exit(f"Could not finish the local comparison. {error}")
