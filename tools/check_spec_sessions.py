"""Find raid keys with a made-up time in the offline specs (NFR-RL-003, NFR-RW-002).

Usage:
  python tools/check_spec_sessions.py

A raid's key is "<name>-<time()>". "Alice-99" stands for a raid of 1970, so a
rule that compares raid times breaks the spec although the addon is right. Build
keys from the emulated time ("Alice-" .. (time() - 600), inside before_load or a
test: there is no time() at the top of a spec file) or write a 10-digit time. Roll keys ("Lead-1-1") are not raid keys and are not checked.
Exits 1 and names file and line for each key whose time has fewer than 10 digits.
"""
import re
import sys
from pathlib import Path

# Comments first, so that a key in a comment is skipped and "--" in a string is not a comment.
TOKEN = re.compile(r'''--\[(?P<c>=*)\[.*?\](?P=c)\]|--[^\n]*'''
                   r'''|(?P<text>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*'|\[(?P<s>=*)\[.*?\](?P=s)\])''', re.S)
# A name is at the start of the text or of a message field; the lower-case letter leaves out "AC-01".
NAME = r"(?:^|;)(?P<name>(?=[^\W\d_]*[a-zß-ÿ])[^\W\d_]{2,12})-"
KEY = re.compile(NAME + r"(?P<time>\d{1,9})(?![\w-])")
OPEN = re.compile(NAME + "$")
JOINED = re.compile(r"\s*\.\.\s*\(?\s*(?P<time>\d{1,9})(?![\w.])(?P<rest>[^\n,;]*?)(?:\.\.|[\n,;]|$)")


def bad_keys(source):
    """(line, key) of each raid key in Lua `source` whose time is a small literal number."""
    for token in TOKEN.finditer(source):
        text = token["text"]
        if text is None:
            continue
        inner = text[1:-1]
        line = source.count("\n", 0, token.start()) + 1
        for key in KEY.finditer(inner):
            yield line + inner.count("\n", 0, key.start("name")), f"{key['name']}-{key['time']}"
        name = OPEN.search(inner)
        joined = name and JOINED.match(source, token.end())
        if joined and "time()" not in joined["rest"]:
            yield line + inner.count("\n"), f"{name['name']}-{joined['time']}"


def main(root=Path(__file__).resolve().parent.parent):
    specs = sorted(Path(root).glob("*/tests/*.spec.lua"))
    if not specs:
        print("no specs found: nothing was checked")
        return 1
    bad = 0
    for spec in specs:
        for line, key in bad_keys(spec.read_text(encoding="utf-8")):
            bad += 1
            print(f"{spec.relative_to(root).as_posix()}:{line}: {key} has a made-up time; "
                  f'build the key from time(), e.g. "{key.split("-")[0]}-" .. (time() - 600)')
    print(f"{len(specs)} spec files checked, {bad} made-up raid keys")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
