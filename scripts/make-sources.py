"""Write a TSV of source locations for the Ubuntu additions and SDK wheels."""
import argparse
import csv
from email.parser import Parser
from pathlib import Path
import re
import subprocess
import sys
import tempfile


def ubuntu_rows(index):
    for record in index.strip().split("\n\n"):
        fields = Parser().parsestr(record, headersonly=True)
        if not fields["Filename"].startswith("pool/ubuntu/"):
            continue
        name, version = fields["Package"], fields["Version"]
        # Debian's optional Source field can override both name and version.
        source = fields.get("Source", name)
        match = re.fullmatch(r"([a-z0-9][a-z0-9+.-]*)(?: \(([^ )]+)\))?", source)
        if not match:
            raise ValueError(f"Unknown Source field for {name}: {source}")
        package, source_version = match.groups()
        source_version = source_version or version
        # Launchpad's directory includes the epoch. The .dsc filename omits it.
        filename = f"{package}_{source_version.split(':')[-1]}.dsc"
        path = f"{package}/{source_version}"
        yield ("Ubuntu", name, version, fields["SHA256"], package, source_version,
               f"https://launchpad.net/ubuntu/+source/{path}",
               f"https://launchpad.net/ubuntu/+archive/primary/+sourcefiles/{path}/{filename}")


def wheel_rows():
    for line in Path(__file__).with_name("deepagents-wheels.lock").read_text().splitlines():
        if not line.strip() or line.startswith("#"):
            continue
        digest, url = line.split()
        name, version, _ = url.rsplit("/", 1)[1].split("-", 2)
        name = name.replace("_", "-")
        yield ("PyPI", name, version, digest, name, version,
               f"https://pypi.org/project/{name}/{version}/#files", "")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("iso", type=Path, help="installer built from this checkout")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as work:
        index = Path(work) / "Packages"
        subprocess.run(["xorriso", "-report_about", "WARNING", "-osirrox", "on",
                        "-indev", args.iso.resolve(), "-extract",
                        "/fancylinux/dists/resolute/main/binary-amd64/Packages", index],
                       check=True, stdout=sys.stderr)
        rows = list(ubuntu_rows(index.read_text()))
    if not rows:
        parser.error("No Ubuntu packages in the installer archive")
    rows.extend(wheel_rows())
    writer = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    writer.writerow(("origin", "package", "version", "binary_sha256", "source_package",
                     "source_version", "source_page", "dsc_url"))
    writer.writerows(rows)


if __name__ == "__main__":
    main()
