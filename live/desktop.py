"""Translate explicit chat commands to one user-approved Wayland portal session."""

import base64
import configparser
import os
import json
import re
import signal
import subprocess
import sys
from pathlib import Path


_APPS = {
    "files": ("/usr/local/bin/dolphin", "Files"),
    "dolphin": ("/usr/local/bin/dolphin", "Files"),
    "kitty": ("/usr/bin/kitty", "Terminal"),
    "konsole": ("/usr/bin/konsole", "Terminal"),
    "kate": ("/usr/bin/kate", "Kate"),
    "firefox": ("/usr/bin/firefox", "Firefox"),
    "browser": ("/usr/bin/firefox", "Firefox"),
    "text editor": ("/usr/bin/kate", "Kate"),
    "settings": ("/usr/bin/systemsettings", "System Settings"),
    "system settings": ("/usr/bin/systemsettings", "System Settings"),
    "calculator": ("/usr/bin/kcalc", "Calculator"),
}


def _terminal():
    # Keep launch targets fixed even when a user supplies a custom Exec string.
    config = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
    settings = configparser.ConfigParser(interpolation=None, strict=False)
    try:
        settings.read(config / "kdeglobals", encoding="utf-8")
        if settings.get("General", "TerminalApplication", fallback="") == "kitty" and Path("/usr/bin/kitty").is_file():
            return "kitty"
    except (configparser.Error, UnicodeError):
        pass
    return "konsole"


def command(text):
    """No coordinate inference. A browser page or a model response cannot request a click."""
    app = re.fullmatch(r"(?:please )?(?:open|launch|start) (?:the )?([a-z ]+)[.!?]?", text.casefold())
    if app and app[1] == "terminal":
        return "open", _APPS[_terminal()]
    if app and app[1] in _APPS:
        return "open", _APPS[app[1]]
    if re.fullmatch(r"/look(?: .+)?|(?:what(?:'s| is) on |read )(?:my|the) screen[.!?]?", text, re.I):
        return "look", ()
    if re.fullmatch(r"(?:please )?(?:show me (?:my|the) screen|(?:take|capture) a screenshot)[.!?]?", text, re.I):
        return "capture", ()
    match = re.fullmatch(r"/(screen|move|click|drag)(?:\s+(.*))?", text, re.I)
    if not match:
        return None
    action, rest = match.groups()
    action = action.lower()
    points = (rest or "").split()
    if (len(points) != {"screen": 0, "drag": 4}.get(action, 2)
            or not all(re.fullmatch(r"[0-9]{1,5}", n) for n in points)):
        raise ValueError("Use /screen, /move x y, /click x y or /drag x1 y1 x2 y2.")
    return ("capture" if action == "screen" else action), tuple(map(int, points))


def read_screen(png):
    """Local OCR only. Keep both image and recognized text off disk."""
    try:
        run = subprocess.run(["/usr/bin/tesseract", "stdin", "stdout", "-l", "eng", "--psm", "11"],
                             input=png, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL,
                             env={"OMP_THREAD_LIMIT": "1", "LANG": "C.UTF-8"}, timeout=30, check=True)
    except (OSError, subprocess.SubprocessError):
        raise RuntimeError("Could not read the screen with local English OCR.") from None
    lines = [" ".join(line.split()) for line in run.stdout.decode("utf-8", "replace").splitlines()]
    text = "\n".join(line for line in lines if line)
    if not text:
        raise ValueError("There was no readable text on this screen.")
    return text.encode("utf-8")[:2300].decode("utf-8", "ignore")


def perform_one(text, report, send):
    task = command(text)
    if not task:
        raise ValueError("Use an explicit desktop command.")
    action, points = task
    if action == "open":
        binary, name = points
        try:
            subprocess.Popen([binary], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)
        except OSError:
            raise RuntimeError(f"Could not launch {name}. Check the installed applications.") from None
        return f"Sent a launch request for {name}."
    report("Choose one screen in the Plasma permission dialog")
    with subprocess.Popen(["/usr/bin/python3", "-I", "-B", str(Path(__file__).resolve())],
                          stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                          stderr=subprocess.DEVNULL, text=True) as child:
        child.stdin.write(json.dumps(text) + "\n")
        child.stdin.close()
        result = {}
        for line in child.stdout:
            event = json.loads(line)
            if "status" in event:
                report(event["status"])
            else:
                result = event
        if child.wait() or not result:
            raise RuntimeError("The Plasma desktop session ended unexpectedly.")
    if "error" in result:
        raise ValueError(result["error"])
    send("frame", result["frame"])
    if action == "look":
        report("Reading screen text locally…")
        return read_screen(base64.b64decode(result["frame"]))
    label = {"capture": "Captured the selected screen.", "move": "Moved the pointer.",
             "click": "Sent one click.", "drag": "Sent one drag."}[action]
    return label + " The screenshot stays in this chat."


if __name__ == "__main__":
    def cancel(*_):
        raise SystemExit(1)

    signal.signal(signal.SIGTERM, cancel)
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    from desktop_session import perform
    try:
        action, points = command(json.loads(sys.stdin.readline()))
        if action == "look":
            action = "capture"
        data = perform(action, points, lambda text: print(json.dumps({"status": text}), flush=True))
        if not data.startswith(b"\x89PNG\r\n\x1a\n") or len(data) > 12 * 1024 * 1024:
            raise ValueError("Could not display the captured screen. Check the desktop before retrying.")
        print(json.dumps({"frame": base64.b64encode(data).decode("ascii")}))
    except (ValueError, RuntimeError) as error:
        print(json.dumps({"error": str(error)[:200]}))
