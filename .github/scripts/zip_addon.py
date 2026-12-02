"""Zip one released addon for a GitHub Release: the .toc, the files it lists, README.md and LICENSE.

    python .github/scripts/zip_addon.py <Addon>-<version>

The tag names the addon and its version; the .toc must carry the same version. Specs (tests/),
plans (forge/) and anything else the client does not load stay out of the zip.
"""
import re
import sys
import zipfile
from pathlib import Path

tag = sys.argv[1]
match = re.fullmatch(r"([A-Za-z][A-Za-z0-9]{2,39})-(\d+(?:\.\d+){1,3})", tag)
if not match:
    sys.exit(f"Tag {tag!r} is not <Addon>-<version>")
name, version = match.groups()
addon = Path(name)
toc = addon / f"{name}.toc"
text = toc.read_text(encoding="utf-8-sig")
found = re.search(r"(?im)^##\s*Version\s*:\s*(\S+)\s*$", text)
if not found or found.group(1) != version:
    sys.exit(f"{toc} says version {found.group(1) if found else 'none'}, the tag says {version}")
files = [toc.name] + [line.strip().replace("\\", "/") for line in text.splitlines()
                      if line.strip() and not line.lstrip().startswith("#")]
files += [extra for extra in ("README.md", "LICENSE") if (addon / extra).is_file()]
with zipfile.ZipFile(f"{tag}.zip", "w", zipfile.ZIP_DEFLATED) as out:
    for rel in dict.fromkeys(files):
        path = (addon / rel).resolve()
        if not path.is_relative_to(addon.resolve()) or not path.is_file():
            sys.exit(f"{name}: listed file {rel} is missing or outside the addon folder")
        out.write(path, f"{name}/{rel}")
print(f"{tag}.zip: {len(dict.fromkeys(files))} files")
