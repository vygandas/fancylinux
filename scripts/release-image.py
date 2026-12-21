"""Pack a verified installer as a zipapp containing only the changes to Kubuntu."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import sys
import zipfile


HERE = Path(__file__).resolve().parent
SECTOR = 2048
LIMIT = 2 ** 31  # GitHub requires each release asset to be smaller than 2 GiB.


def checksum(path):
    digest = hashlib.sha256()
    with path.open("rb") as stream:
        for chunk in iter(lambda: stream.read(4 << 20), b""):
            digest.update(chunk)
    return digest.hexdigest()


def sector_index(base):
    # xorriso moves files and boot partitions. Index physical sectors, including
    # those outside the ISO filesystem, so unchanged payloads stay upstream.
    index = {}
    with base.open("rb") as stream:
        for number, block in enumerate(iter(lambda: stream.read(SECTOR), b"")):
            index[hashlib.sha256(block).digest()[:16]] = number * SECTOR
    return index


def write_delta(archive, image, index):
    # Each run gives a byte offset in Kubuntu, or -1 for bytes in the delta.
    # Coalescing adjacent sectors keeps both the plan and the read count small.
    runs = []
    with image.open("rb") as source, archive.open("delta", "w") as payload:
        for chunk in iter(lambda: source.read(4 << 20), b""):
            changed = bytearray()
            for at in range(0, len(chunk), SECTOR):
                block = chunk[at:at + SECTOR]
                offset = index.get(hashlib.sha256(block).digest()[:16], -1)
                if offset == -1:
                    changed.extend(block)
                if runs and (runs[-1][0] == -1 == offset or
                             runs[-1][0] >= 0 and sum(runs[-1]) == offset):
                    runs[-1][1] += len(block)
                else:
                    runs.append([offset, len(block)])
            if changed:
                payload.write(changed)
    return runs


def package(edition, tag, base, image, out):
    if edition not in ("desktop", "workstation") or not re.fullmatch(
            r"v[0-9]+\.[0-9]+\.[0-9]+(?:-dev[0-9]+)?", tag):
        raise ValueError("Invalid edition or release tag.")
    version = tag[1:]
    if image.name != "FancyLinux-" + version.replace("-dev", "~dev") + ".iso":
        raise ValueError("ISO name does not match the release tag.")
    for path in (base, image, image.with_suffix(".iso.sha256")):
        if path.is_symlink() or not path.is_file() or not path.stat().st_size:
            raise ValueError(f"Expected a regular file: {path}")

    script = (HERE / "prepare-base.sh").read_text()
    stock = re.search(r"^name=(kubuntu-[0-9.]+-desktop-amd64\.iso)$", script, re.M)[1]
    pinned = re.search(r'^prepare "\$iso" ([a-f0-9]{64}) download$', script, re.M)[1]
    url = re.search(r'"(https://cdimage\.ubuntu\.com/kubuntu/releases/[0-9.]+/release/)\$name"', script)[1]
    if checksum(base) != pinned:
        raise ValueError("Kubuntu SHA-256 mismatch.")
    digest = checksum(image)
    if image.with_suffix(".iso.sha256").read_text() != f"{digest}  {image.name}\n":
        raise ValueError("Installer SHA-256 mismatch.")

    out.mkdir()
    stem = f"FancyLinux-{version}-{edition}-amd64"
    app = out / (stem + ".pyz")
    index = sector_index(base)
    with zipfile.ZipFile(app, "x", zipfile.ZIP_DEFLATED, compresslevel=1) as archive:
        archive.write(HERE / "assemble-iso.py", "__main__.py")
        runs = write_delta(archive, image, index)
        archive.writestr("image.json", json.dumps({
            "base": stock, "url": url + stock, "base_sha256": pinned,
            "image": stem + ".iso", "sha256": digest, "runs": runs,
        }))
    if app.stat().st_size >= LIMIT:
        raise ValueError("Zipapp exceeds GitHub's release asset limit.")
    (out / (stem + ".sha256")).write_text(
        f"{checksum(app)}  {app.name}\n{digest}  {stem}.iso\n", encoding="ascii")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("edition")
    parser.add_argument("tag")
    for arg in ("base", "image", "out"):
        parser.add_argument(arg, type=Path)
    try:
        package(**vars(parser.parse_args()))
    except (ValueError, OSError) as exc:
        sys.exit(str(exc))
