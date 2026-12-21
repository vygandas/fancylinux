"""Run the downloaded .pyz with Python 3 to recreate the verified installer."""
import hashlib
import json
from pathlib import Path
import sys
import urllib.request
import zipfile


CHUNK = 4 << 20


def report(written, block, action):
    if written % (512 << 20) < len(block):
        print(f"{action} {written >> 20} MiB", flush=True)


def verify(path, expected):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(CHUNK), b""):
            digest.update(block)
    if digest.hexdigest() != expected:
        raise ValueError(f"SHA-256 mismatch: {path.name}")
    print(f"Verified {path.name}  {expected}", flush=True)


def get_base(path, plan):
    if path.is_symlink() or (path.exists() and not path.is_file()):
        raise ValueError(f"Expected a regular file: {path}")
    if path.exists():
        verify(path, plan["base_sha256"])
        return
    print(f"Downloading {plan['url']} to {path}", flush=True)
    file = path.open("xb")
    try:
        with file, urllib.request.urlopen(plan["url"], timeout=90) as response:
            for block in iter(lambda: response.read(CHUNK), b""):
                file.write(block)
                report(file.tell(), block, "Downloaded")
        verify(path, plan["base_sha256"])
    except BaseException:
        path.unlink()
        raise


def assemble(app):
    with zipfile.ZipFile(app) as archive:
        plan = json.loads(archive.read("image.json"))
        base, image = (app.with_name(plan[key]) for key in ("base", "image"))
        if image.exists() or image.is_symlink():
            raise ValueError(f"Refusing to overwrite {image}")
        get_base(base, plan)
        print(f"Writing {image}", flush=True)
        output = image.open("xb")
        try:
            with output, base.open("rb") as stock, archive.open("delta") as payload:
                written = 0
                for offset, length in plan["runs"]:
                    source = payload
                    if offset != -1:
                        stock.seek(offset)
                        source = stock
                    while length > 0:
                        chunk = source.read(min(length, CHUNK))
                        if not chunk:
                            raise ValueError("Truncated input.")
                        output.write(chunk)
                        written += len(chunk)
                        report(written, chunk, "Wrote")
                        length -= len(chunk)
            verify(image, plan["sha256"])
        except BaseException:
            image.unlink()
            raise


if __name__ == "__main__":
    if len(sys.argv) != 1:
        sys.exit(__doc__)
    try:
        assemble(Path(sys.argv[0]).resolve())
    except (OSError, ValueError, zipfile.BadZipFile) as exc:
        sys.exit(str(exc))
