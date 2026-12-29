"""Flatten a signed file cache for GitHub release assets.

The NAR URL is transport metadata, not part of the signed store object.
No signatures or binary hashes are changed.
"""
import pathlib
import re
import sys

cache = pathlib.Path(sys.argv[1])
for info in cache.glob("*.narinfo"):
    original = info.read_text()
    match = re.search(r"^URL: nar/([a-z0-9]+\.nar\.zst)$", original, re.M)
    if not match:
        raise SystemExit(f"Unexpected NAR URL in {info.name}")
    name = match.group(1)
    if not (cache / "nar" / name).is_file():
        raise SystemExit(f"Missing NAR: {name}")
    info.write_text(original.replace(match.group(0), f"URL: {name}", 1))
for nar in (cache / "nar").iterdir():
    if not nar.is_file() or not nar.name.endswith(".nar.zst"):
        raise SystemExit(f"Unexpected NAR file: {nar.name}")
    nar.rename(cache / nar.name)
(cache / "nar").rmdir()
