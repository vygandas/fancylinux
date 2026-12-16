"""Discover local Qwen3 models and choose a tested fit for this computer."""

import json
import os
import re
import stat
import struct
import subprocess
import time
from pathlib import Path
from tempfile import NamedTemporaryFile

if __package__:
    from .inference import accelerator, command, completion, ram_budget
else:
    from inference import accelerator, command, completion, ram_budget


GIB = 1024 ** 3
AUTO_PROBE_LIMIT = 10  # Seconds for a cold start and a one-word offline answer.


def _file():
    root = Path(os.environ.get("XDG_CONFIG_HOME", ""))
    if not root.is_absolute():
        root = Path.home() / ".config"
    return root / "fancylinux" / "models.json"


def _read(path):
    try:
        return Path(path).read_text(errors="replace").strip()
    except OSError:
        return ""


def _hardware():
    cpuinfo = _read("/proc/cpuinfo")
    cpu = re.search(r"^model name\s*:\s*(.+)", cpuinfo, re.M)
    memory = {k: int(v) * 1024 for k, v in
              re.findall(r"^(MemTotal|MemAvailable):\s*(\d+) kB", _read("/proc/meminfo"), re.M)}
    product = _read("/sys/class/dmi/id/product_name")
    if "virtualbox" in product.casefold():
        device = "VirtualBox guest"
    elif "hypervisor" in cpuinfo or "microsoft" in _read("/proc/version").casefold():
        device = "Virtual machine"
    else:
        device = "This computer"
    return {
        "device": device,
        "cpu": cpu[1].strip() if cpu else "CPU",
        "cores": os.cpu_count() or 1,
        "available": memory.get("MemAvailable", 0),
        "total": memory.get("MemTotal", 0),
    }


def _metadata(path):
    """Read bounded metadata only. The runtime validates tensors during the test."""
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0)
    with os.fdopen(os.open(path, flags), "rb") as stream:
        info = os.fstat(stream.fileno())
        if not stat.S_ISREG(info.st_mode):
            raise ValueError
        data = stream.read(65536)
    magic, version, tensors, count = struct.unpack_from("<4sIQQ", data)
    if magic != b"GGUF" or version not in (2, 3) or not tensors:
        raise ValueError

    # Dense Qwen3 GGUFs store general metadata before the tokenizer arrays.
    pos = 24
    fields = {}
    sizes = {0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8}

    def string():
        nonlocal pos
        length, = struct.unpack_from("<Q", data, pos)
        pos += 8
        if length > len(data) - pos:
            raise ValueError
        pos += length
        return data[pos - length:pos]

    for _ in range(min(count, 256)):
        key = string()
        kind, = struct.unpack_from("<I", data, pos)
        pos += 4
        if kind == 8:
            fields[key] = string()
        elif kind in sizes:
            pos += sizes[kind]
        else:
            break
        if b"general.architecture" in fields and b"general.size_label" in fields:
            break
    if fields.get(b"general.architecture") != b"qwen3":
        raise ValueError
    label = fields.get(b"general.size_label", b"").decode("ascii", "ignore")
    if not re.fullmatch(r"[0-9]{1,3}(?:\.[0-9]{1,2})?B", label):
        label = ""
    stamp = f"{info.st_ino}:{info.st_size}:{info.st_mtime_ns}:{info.st_ctime_ns}"
    return info.st_size, label, stamp


def _preferences():
    try:
        data = json.loads(_file().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return "auto", {}
    if not (isinstance(data, dict) and isinstance(data.get("selected"), str)
            and isinstance(data.get("tested"), dict)):
        return "auto", {}
    return data["selected"], data["tested"]


def _paths(payload):
    yield "bundled", payload / "model.gguf"
    folder = Path.home() / "Documents" / "Harness" / "Models"
    if not folder.is_dir() or folder.resolve() != folder:
        return
    for path in sorted(folder.glob("*.gguf")):
        if path.is_file() and not path.is_symlink() and path.name.isprintable():
            yield path.name, path


def _scan(payload):
    selected, tested = _preferences()
    hw = _hardware()
    gpu = hw["accelerator"] = accelerator(payload)
    budget = ram_budget(hw["available"])
    # Leave space for the 8k context and working buffers on top of the desktop
    # reserve. llama.cpp decides the actual layer split when the model loads.
    vram = max(0, gpu.budget - GIB) if gpu else 0
    models = {}
    for key, path in _paths(payload):
        bundled = key == "bundled"
        row = dict(id=key, name="Qwen3 0.6B" if bundled else path.stem,
                   path=path, available=False, verified=False)
        models[key] = row
        try:
            size, label, stamp = _metadata(path)
        except (OSError, ValueError, struct.error):
            row["detail"] = ("Bundled model unavailable" if bundled else "Requires a dense Qwen3 GGUF")
            continue
        short = f"Qwen3 {label}".strip()
        # A GPU model must also fit in RAM if inference falls back to CPU.
        available = size <= budget
        engine = "GPU" if size <= vram else "Hybrid" if vram else "CPU"
        probe = tested.get(key)
        if not (isinstance(probe, dict) and probe.get("stamp") == stamp
                and isinstance(probe.get("seconds"), (float, int)) and 0 <= probe["seconds"] < 100):
            probe = None
        # A GPU test alone says little about CPU latency if the driver vanishes.
        verified = bundled or (probe is not None and (gpu is not None or not probe.get("gpu")))
        status = "Bundled" if bundled else "Needs test"
        responsive = not probe or probe["seconds"] <= AUTO_PROBE_LIMIT
        if probe and verified:
            status = f'Tested in {probe["seconds"]:.1f} s'
            if not responsive:
                status += " · Manual only"
        elif probe:
            status = "Needs CPU test"
        if not available:
            status = "Insufficient free RAM" if hw["total"] else "RAM unknown"
        row.update(available=available, verified=verified, stamp=stamp, short=short, probe=probe,
                   engine=engine, automatic=responsive and (gpu is None or vram >= size * 0.8),
                   rank=(float(label[:-1]) if label else 0, size),
                   detail=f"{engine}  ·  {size/GIB:.2f} GiB  ·  {status}")
    safe = [m for m in models.values() if m["available"] and m["verified"]]
    bundled = next((m for m in safe if m["id"] == "bundled"), None)
    best = max((m for m in safe if m["automatic"]), key=lambda row: row["rank"], default=bundled)
    active = models.get(selected)
    if active not in safe:
        active = best if selected == "auto" else bundled
    return hw, selected, models, active


def inventory(payload: Path) -> dict:
    hw, selected, models, active = _scan(payload)
    gpu = hw["accelerator"]
    rows = [{key: row[key] for key in ("id", "name", "detail", "available", "verified")}
            for row in models.values()]
    name = active["short"] if active else "No model"
    notice = ""
    if not active:
        notice = "No tested model fits the available RAM."
    elif selected not in ("auto", active["id"]):
        notice = "The selected model is unavailable. Using the bundled model."
    memory = (f'{hw["available"]/GIB:.1f} of {hw["total"]/GIB:.1f} GiB available'
              if hw["total"] else "Unknown")
    return dict(models=rows, selected=selected, active=active["id"] if active else "",
                name=name, short=name, notice=notice, device=hw["device"], cpu=hw["cpu"],
                cores=hw["cores"], memory=memory, accelerated=gpu is not None,
                gpu=(f"{gpu.name}  ·  {gpu.free/GIB:.1f} of {gpu.total/GIB:.1f} GiB VRAM free"
                     if gpu else "NVIDIA Vulkan unavailable"),
                engine=active["engine"] if active else "")


def resolve(payload: Path) -> Path:
    active = _scan(payload)[3]
    if not active:
        raise ValueError("No tested chat model is available. Check Models.")
    return active["path"]


def _probe(payload, path):
    args = command(payload)
    args[args.index("-m") + 1] = str(path)
    # Allocate the same context as agent_runtime.infer, even for this short test.
    args[args.index("-c") + 1] = "8192"
    args[args.index("-n") + 1] = "16"
    prompt = (b"<|im_start|>user\nReply with only the word Ready.<|im_end|>\n"
              b"<|im_start|>assistant\n<think>\n\n</think>\n\n")
    try:
        result = subprocess.run(args, cwd=Path(args[0]).parent, input=prompt, stdout=subprocess.PIPE,
                                stderr=subprocess.DEVNULL, check=True, timeout=90)
        if completion(result.stdout).casefold().rstrip(".!") != "ready":
            raise ValueError
        return "--device" in args
    except (OSError, ValueError, subprocess.SubprocessError):
        raise ValueError("The offline chat test failed. Model selection is unchanged.") from None


def select(payload: Path, model_id: str) -> None:
    _, _, models, _ = _scan(payload)
    tested = {key: m["probe"] for key, m in models.items() if m.get("probe")}
    if model_id != "auto":
        model = models.get(model_id)
        if not model or not model["available"]:
            raise ValueError("Model unavailable. Rescan and check available RAM.")
        if not model["verified"]:
            start = time.monotonic()
            used_gpu_runner = _probe(payload, model["path"])
            seconds = round(time.monotonic() - start, 1)
            current = _scan(payload)[2].get(model_id)
            if not current or current.get("stamp") != model["stamp"]:
                raise ValueError("Model changed during the test. Rescan and try again.")
            if not current["available"]:
                raise ValueError("Not enough free RAM after the test. Rescan and try again.")
            tested[model_id] = {"stamp": model["stamp"], "seconds": seconds, "gpu": used_gpu_runner}
    path = _file()
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    temp = NamedTemporaryFile(dir=path.parent, delete=False)
    try:
        with temp:
            temp.write(json.dumps(dict(selected=model_id, tested=tested)).encode("utf-8"))
            temp.flush()
            os.fsync(temp.fileno())
        os.replace(temp.name, path)
    finally:
        Path(temp.name).unlink(missing_ok=True)
