"""Local note input and verified Markdown output for Harness."""

import os
import re
import stat
from pathlib import Path
from tempfile import NamedTemporaryFile, TemporaryDirectory

MAX_NOTE_BYTES = 64 * 1024


def _read_file(path: Path, limit: int) -> bytes:
    # Reject pipes before opening them. On Linux, also guard against a file
    # being swapped for a pipe or symlink between the check and open.
    if not stat.S_ISREG(path.lstat().st_mode):
        raise ValueError("Choose a regular file. Shortcuts and links are unsupported.")
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_NONBLOCK", 0)
    with os.fdopen(os.open(path, flags), "rb") as stream:
        if not stat.S_ISREG(os.fstat(stream.fileno()).st_mode):
            raise ValueError("Choose a regular file.")
        return stream.read(limit + 1)


def read_note(path: Path) -> str:
    """Read the whole note without silently truncating or normalizing it."""
    if path.suffix.casefold() not in {".txt", ".md"}:
        raise ValueError("Choose a .txt or .md note.")
    data = _read_file(path, MAX_NOTE_BYTES)
    if len(data) > MAX_NOTE_BYTES:
        raise ValueError(f"Choose a note up to {MAX_NOTE_BYTES // 1024} KiB.")
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError:
        raise ValueError("Save the note as UTF-8 text and try again.") from None
    if "\x00" in text:
        raise ValueError("Choose a plain text note.")
    if not text.strip():
        raise ValueError("The note is empty.")
    return text


def save_summary(source: Path, original: str, summary: str, directory: Path) -> Path:
    """Publish a complete file, reusing an identical result and preserving edits."""
    if not summary.strip() or "\x00" in summary:
        raise ValueError("The summary needs to contain readable text.")
    if read_note(source) != original:
        raise ValueError("The note changed. Select it again to summarize the latest version.")

    label = re.sub(r"([\\\[\]])", r"\\\1", " ".join(source.name.splitlines()))
    link = f"[Open {label}]({source.absolute().as_uri()})"
    content = f"# Summary\n\n{summary.strip()}\n\n---\n\n{link}\n".encode("utf-8")
    directory.mkdir(mode=0o700, parents=True, exist_ok=True)
    if directory.is_symlink():
        raise ValueError("Choose an output folder that is not a link.")

    # Publish atomically without overwriting existing entries, even on a
    # concurrent retry. Only Windows rename fails if the destination exists.
    publish = os.rename if os.name == "nt" else os.link
    with TemporaryDirectory(dir=directory, prefix=".harness-") as work:
        with NamedTemporaryFile(dir=work, delete=False) as staged:
            staged.write(content)
        for index in range(1, 1000):
            suffix = "" if index == 1 else f" ({index})"
            target = directory / f"{source.stem[:48]} - summary{suffix}.md"
            try:
                publish(staged.name, target)
            except FileExistsError:
                try:
                    if _read_file(target, len(content)) == content:
                        return target
                except (OSError, ValueError):
                    pass  # Leave unrelated files and links untouched.
                continue
            if _read_file(target, len(content)) != content:
                raise OSError("Could not verify the saved summary.")
            return target
    raise FileExistsError("Choose a new output folder for these summaries.")
