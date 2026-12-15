"""Metadata for one folder of the local note picker."""

import os
import stat
from datetime import datetime
from pathlib import Path


def _size(count: int) -> str:
    for unit in ("B", "KiB", "MiB", "GiB", "TiB"):
        if count < 1024 or unit == "TiB":
            return f"{round(count, 1):g} {unit}"
        count /= 1024


def browse(folder: Path, show_hidden: bool = False) -> dict:
    """List accessible folders and notes without opening any file contents."""
    folder = Path(os.path.abspath(folder.expanduser()))
    if not stat.S_ISDIR(folder.lstat().st_mode):
        raise NotADirectoryError("Choose a folder on this computer.")
    if not os.access(folder, os.R_OK | os.X_OK):
        raise PermissionError("This folder is unavailable.")

    home = Path.home()
    crumbs = [
        {"name": "Home" if path == home else path.name or path.anchor, "path": str(path)}
        for path in [*reversed(folder.parents), folder]
    ]
    entries = []
    today = datetime.now().date()
    for child in folder.iterdir():
        if not show_hidden and child.name.startswith("."):
            continue
        try:
            info = child.lstat()
            is_folder = stat.S_ISDIR(info.st_mode)
            if not is_folder and not (
                stat.S_ISREG(info.st_mode) and child.suffix.casefold() in {".md", ".txt"}
            ):
                continue
            if not os.access(child, os.R_OK | os.X_OK if is_folder else os.R_OK):
                continue
            when = datetime.fromtimestamp(info.st_mtime)
        except (OSError, OverflowError, ValueError):
            continue  # An entry can disappear or have an invalid timestamp.
        modified = (when.strftime("Today, %H:%M") if when.date() == today
                    else f"{when.day} {when:%b %Y}")
        entries.append({
            "name": child.name,
            "path": str(child),
            "folder": is_folder,
            "modified": modified,
            "size": "" if is_folder else _size(info.st_size),
        })

    entries.sort(key=lambda item: (not item["folder"], item["name"].casefold(), item["name"]))
    return {"path": str(folder), "parent": str(folder.parent), "crumbs": crumbs, "entries": entries}
