"""Fail when an addon file uses more than 180 local variables at its top level (#60).

    python .github/scripts/check_locals.py [--limit 180] [Addon ...]

Lua 5.1 (the WoW 3.3.5a client) allows at most 200 local variables alive at once in one
function, and a file's top level counts as one function: a 201st local makes the file fail
to compile. Every .lua file of the addons (RaidLedger, RaidWishlist and RaidRecorder by
default; specs under tests/ are not counted) must stay at or below the limit, so each keeps room for new
code. The count comes from compiling the file with Lua 5.1 (lupa, which Addon Forge
installs) and adding top-level locals at its end until Lua refuses.
"""
import argparse
import sys
from pathlib import Path

from lupa import lua51

LUA_LIMIT = 200

parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
parser.add_argument("addons", nargs="*", default=["RaidLedger", "RaidWishlist", "RaidRecorder"])
parser.add_argument("--limit", type=int, default=180)
args = parser.parse_args()

compile_error = lua51.LuaRuntime().eval("function(s) local f, e = loadstring(s) return e end")


def top_level_locals(source):
    """The number of locals alive at the end of the file's main chunk, or an error text."""
    error = compile_error(source)
    if error:
        return error
    for extra in range(1, LUA_LIMIT + 2):
        probe = source + "\n" + "\n".join(f"local _forge_probe{i}" for i in range(extra))
        if compile_error(probe):
            return LUA_LIMIT - extra + 1
    return "could not be counted"


failed = []
counts = []
for addon in args.addons:
    files = sorted(p for p in Path(addon).rglob("*.lua") if "tests" not in p.relative_to(addon).parts)
    if not files:
        failed.append(f"{addon}: no .lua files found")
    for path in files:
        result = top_level_locals(path.read_bytes().decode("utf-8-sig"))
        if isinstance(result, str):
            failed.append(f"{path.as_posix()}: {result}")
        else:
            counts.append((result, path.as_posix()))
            if result > args.limit:
                failed.append(f"{path.as_posix()}: {result} top-level locals, more than {args.limit}"
                              " (move a part into its own file, #60)")

for line in failed:
    print(line)
if counts:
    most, where = max(counts)
    print(f"{len(counts)} files checked; the most top-level locals: {most} in {where} (limit {args.limit})")
sys.exit(1 if failed else 0)
