"""The size of the hardcover cover, as KDP named it for the print interior.

KDP publishes no formula for the size of a hardcover cover; "Create a
Hardcover Cover" sends to its cover calculator, and the upload check names
the size it expects. Both name it for the page count of the interior, so
config/metadata.yaml keeps the size together with that page count:

    hardcover_cover:
      size: "14.336x10.417"   # WIDTHxHEIGHT in inches
      pages: 254              # the interior KDP named it for

`make hardcover` asks this tool for the size of its interior. It prints the
size, or stops when the interior has another page count, since a cover for
another page count does not fit the book.

Usage, from the repository root:

    python3 -I tools/cover/hardcover_size.py config/metadata.yaml PAGES
"""

from __future__ import annotations

import re
import sys

import yaml

SIZE = re.compile(r"\d+(\.\d+)?x\d+(\.\d+)?")


def hardcover_size(metadata_path: str, pages: int) -> str:
    """The size KDP named for an interior of this page count."""
    with open(metadata_path, encoding="utf-8") as handle:
        metadata = yaml.safe_load(handle) or {}
    entry = metadata.get("hardcover_cover")
    if not isinstance(entry, dict) or not entry.get("size") or not entry.get("pages"):
        raise SystemExit(
            f"{metadata_path} has no hardcover_cover with size and pages: take the size "
            "from KDP's cover calculator or upload check and write it there with the "
            "page count of the interior it is for"
        )
    size, named_for = str(entry["size"]), int(entry["pages"])
    if not SIZE.fullmatch(size):
        raise SystemExit(
            f"hardcover_cover size in {metadata_path} must be WIDTHxHEIGHT in inches, "
            f"got {size!r}"
        )
    if named_for != pages:
        raise SystemExit(
            f"KDP named {size} for {named_for} pages, the interior has {pages}: take "
            f"the size for {pages} pages from KDP and write it with that page count "
            f"into {metadata_path} (hardcover_cover)"
        )
    return size


def main(argv: list[str]) -> int:
    if len(argv) != 2:
        raise SystemExit("usage: hardcover_size.py METADATA.yaml PAGES")
    print(hardcover_size(argv[0], int(argv[1])))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
