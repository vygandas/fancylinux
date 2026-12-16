"""One local, user-configured daily note summary. The timer only calls --due."""

import argparse
import fcntl
import json
import os
import re
import subprocess
from contextlib import contextmanager
from datetime import datetime
from pathlib import Path
from tempfile import NamedTemporaryFile

if __package__:
    from .inference import command, completion, prompt_for, cpu_fits
    from .notes import read_note, save_summary
else:
    from inference import command, completion, prompt_for, cpu_fits
    from notes import read_note, save_summary


PAYLOAD = Path("/usr/share/fancylinux/assistant")
CLOCK = re.compile(r"(?:[01][0-9]|2[0-3]):[0-5][0-9]")


def _config():
    root = Path(os.environ.get("XDG_CONFIG_HOME", ""))
    if not root.is_absolute():
        root = Path.home() / ".config"
    return root / "fancylinux" / "routine.json"


@contextmanager
def _locked():
    # Keep a stable lock inode while the JSON file is replaced atomically.
    path = _config().with_suffix(".lock")
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    with path.open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        yield


def _absolute(path):
    return isinstance(path, str) and "\0" not in path and Path(path).is_absolute()


def _valid_entry(entry):
    return (isinstance(entry, dict) and set(entry) - {"trigger"} == {"when", "source", "output", "error"}
            and entry.get("trigger", "") in ("", "Manual", "Scheduled")
            and all(isinstance(value, str) for value in entry.values())
            and _absolute(entry["source"])
            and (entry["output"] == "" if entry["error"] else _absolute(entry["output"])))


def _load():
    try:
        state = json.loads(_config().read_text(encoding="utf-8"))
    except FileNotFoundError:
        return {"source": str(Path.home() / "Documents" / "Studio handoff.md"),
                "time": "08:30", "enabled": False, "history": [], "last_day": ""}
    if not (isinstance(state, dict) and _absolute(state.get("source"))
            and isinstance(state.get("enabled"), bool)
            and isinstance(state.get("time"), str) and CLOCK.fullmatch(state["time"])
            and isinstance(state.get("last_day"), str)
            and isinstance(state.get("history"), list) and len(state["history"]) <= 15
            and all(_valid_entry(entry) for entry in state["history"])):
        raise ValueError("Could not read the saved routine.")
    return state


def _save(state):
    path = _config()
    tmp = NamedTemporaryFile(dir=path.parent, delete=False)
    try:
        with tmp:
            tmp.write(json.dumps(state).encode("utf-8"))
            tmp.flush()
            os.fsync(tmp.fileno())
        os.replace(tmp.name, path)
    finally:
        Path(tmp.name).unlink(missing_ok=True)


def configure(source: Path, time: str, enabled: bool) -> None:
    if not isinstance(time, str) or not CLOCK.fullmatch(time) or not isinstance(enabled, bool):
        raise ValueError("Choose a local time in HH:MM format.")
    source = source.expanduser().absolute()
    with _locked():
        state = _load()
        # A missing or unreadable note must never prevent pausing its routine.
        if enabled or str(source) != state["source"] or time != state["time"]:
            prompt_for(read_note(source))
        state.update(source=str(source), time=time, enabled=enabled)
        _save(state)


def snapshot() -> dict:
    try:
        with _locked():
            busy = False
    except BlockingIOError:
        busy = True
    state = _load()
    del state["last_day"]
    return dict(state, busy=busy)


def _summarize(source):
    note = read_note(source)
    prompt = prompt_for(note).encode("utf-8")
    def run(args):
        return subprocess.run(args, cwd=Path(args[0]).parent, input=prompt,
                                stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                                check=True, timeout=180)
    args = command(PAYLOAD)
    try:
        try:
            result = run(args)
        except (OSError, subprocess.CalledProcessError):
            if "--device" not in args or not cpu_fits(PAYLOAD / "model.gguf"):
                raise
            result = run(command(PAYLOAD, cpu_only=True))
    except subprocess.TimeoutExpired:
        raise ValueError("The model timed out.") from None
    except (OSError, subprocess.CalledProcessError):
        raise ValueError("The local model could not run.") from None
    return save_summary(source, note, completion(result.stdout),
                        Path.home() / "Documents" / "Harness" / "Summaries")


def _run(manual):
    state = _load()
    now = datetime.now()
    if not manual:
        today = now.date().isoformat()
        if not state["enabled"] or now.strftime("%H:%M") < state["time"] or state["last_day"] >= today:
            return 0
        # Claim today's slot before inference, even if the run fails or is interrupted.
        state["last_day"] = today
        _save(state)

    entry = {"when": now.strftime("%d %b %Y, %H:%M"), "source": state["source"],
             "trigger": "Manual" if manual else "Scheduled",
             "output": "", "error": ""}
    try:
        entry["output"] = str(_summarize(Path(state["source"])))
    except UnicodeError:
        entry["error"] = "Could not decode the summary."
    except ValueError as error:
        entry["error"] = str(error)
    except OSError:
        entry["error"] = "Could not read the note or save the summary."
    state["history"] = [entry, *state["history"][:14]]
    _save(state)
    return 1 if entry["error"] else 0


def main(argv=None):
    args = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    mode = args.add_mutually_exclusive_group(required=True)
    mode.add_argument("--due", action="store_true")
    mode.add_argument("--now", action="store_true")
    manual = args.parse_args(argv).now
    try:
        with _locked():
            return _run(manual)
    except BlockingIOError:
        return 3 if manual else 0
    except (OSError, ValueError):
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
