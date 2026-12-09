"""Build RaidLedger's loot table (which boss drops which item) from AzerothCore SQL.

Usage:
  py -3.11 tools/generate_raidledger_loot_table.py PATH-TO-azerothcore-wotlk

Writes RaidLedger/LootTable.lua (FR-RL-064): per boss of the WotLK
raids, the epic or better items it can drop; and (FR-RL-074) every uncommon
or better item a boss or boss chest can drop and no raid trash drops. Items that trash can also drop
or that more than MAX_BOSSES bosses drop are left out (BoE trash epics,
tokens, Shadowfrost Shards). An item listed under two bosses (Gluth drops
other Naxxramas bosses' loot) narrows the boss down; RaidLedger takes the one
boss that all items of a loot window share.
The source checkout is the GPL-2.0 AzerothCore WotLK world database; only the
base world SQL is read, so the table is reproducible.
"""
# SPDX-License-Identifier: GPL-2.0-only

from __future__ import annotations

import importlib.util
import subprocess
import sys
from collections import defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
_spec = importlib.util.spec_from_file_location("catalogue", ROOT / "tools" / "generate_raidwishlist_catalogue.py")
_catalogue = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_catalogue)
rows, number, lua_string, RAIDS, WORLD = (_catalogue.rows, _catalogue.number, _catalogue.lua_string,
                                          _catalogue.RAIDS, _catalogue.WORLD)
OUTPUT = ROOT / "RaidLedger" / "LootTable.lua"
MIN_QUALITY = 4
# An item that more bosses drop (tokens, Shadowfrost Shards) is left out.
MAX_BOSSES = 3
# FR-RL-074: every item of at least this quality (uncommon, the lowest master
# loot threshold) that a boss or boss chest can drop and no raid trash drops.
MIN_BOSS_ITEM_QUALITY = 2

# One entry per encounter: (key creature, raid, English name or None, German
# name or None, member creatures, chest names). The key is the creature ID
# RaidLedger stores as `boss` (Bosses.lua uses the same IDs for Icecrown).
# A given name marks a boss of several creatures; None takes the creature's
# own name (German from creature_template_locale).
ENCOUNTERS = [
    # Icecrown Citadel
    (36612, "ICC", None, None, [36612], []),
    (36855, "ICC", None, None, [36855], []),
    (36948, "ICC", "Gunship Battle", "Kanonenschiffsschlacht", [], ["Gunship Armory"]),
    (37813, "ICC", None, None, [37813], ["Deathbringer's Cache"]),
    (36626, "ICC", None, None, [36626], []),
    (36627, "ICC", None, None, [36627], []),
    (36678, "ICC", None, None, [36678], []),
    (37970, "ICC", "Blood Prince Council", "Blutprinzenrat", [37970, 37972, 37973], []),
    (37955, "ICC", None, None, [37955], []),
    (36789, "ICC", None, None, [36789], ["Cache of the Dreamwalker"]),
    (36853, "ICC", None, None, [36853], []),
    (36597, "ICC", None, None, [36597], []),
    # Ruby Sanctum
    (39751, "RS", None, None, [39751], []),
    (39747, "RS", None, None, [39747], []),
    (39746, "RS", None, None, [39746], []),
    (39863, "RS", None, None, [39863, 40142], []),
    # Trial of the (Grand) Crusader
    (34796, "TOC", "Northrend Beasts", "Bestien von Nordend", [34796, 34797, 34799, 35144], []),
    (34780, "TOC", None, None, [34780], []),
    (34461, "TOC", "Faction Champions", "Fraktionschampions",
     [34441, 34444, 34445, 34447, 34448, 34449, 34450, 34451, 34453, 34454, 34455, 34456, 34458, 34459, 34460,
      34461, 34463, 34465, 34466, 34467, 34468, 34469, 34470, 34471, 34472, 34473, 34474, 34475],
     ["Champions' Cache"]),
    (34497, "TOC", "Twin Val'kyr", "Zwillingsval'kyr", [34497, 34496], []),
    (34564, "TOC", None, None, [34564], ["Argent Crusade Tribute Chest"]),
    # Ulduar
    (33113, "ULD", None, None, [33113], []),
    (33118, "ULD", None, None, [33118], []),
    (33186, "ULD", None, None, [33186], []),
    (33293, "ULD", None, None, [33293], []),
    (32867, "ULD", "Assembly of Iron", "Versammlung des Eisens", [32867, 32857, 32927], []),
    (32930, "ULD", None, None, [32930], ["Cache of Living Stone"]),
    (33515, "ULD", None, None, [33515], []),
    (32845, "ULD", None, None, [32845], ["Cache of Winter", "Rare Cache of Winter"]),
    (32865, "ULD", None, None, [32865], ["Cache of Storms"]),
    (32906, "ULD", None, None, [32906], ["Freya's Gift"]),
    (33350, "ULD", None, None, [33350, 33432, 33651, 33670], ["Cache of Innovation"]),
    (33271, "ULD", None, None, [33271], []),
    (33288, "ULD", None, None, [33288], []),
    (32871, "ULD", None, None, [32871], ["Gift of the Observer"]),
    # Naxxramas
    (15956, "NAXX", None, None, [15956], []),
    (15953, "NAXX", None, None, [15953], []),
    (15952, "NAXX", None, None, [15952], []),
    (15954, "NAXX", None, None, [15954], []),
    (15936, "NAXX", None, None, [15936], []),
    (16011, "NAXX", None, None, [16011], []),
    (16061, "NAXX", None, None, [16061], []),
    (16060, "NAXX", None, None, [16060], []),
    (16064, "NAXX", "The Four Horsemen", "Die Vier Reiter", [16063, 16064, 16065, 30549], ["Four Horsemen Chest"]),
    (16028, "NAXX", None, None, [16028], []),
    (15931, "NAXX", None, None, [15931], []),
    (15932, "NAXX", None, None, [15932], []),
    (15928, "NAXX", None, None, [15928], []),
    (15989, "NAXX", None, None, [15989], []),
    (15990, "NAXX", None, None, [15990], []),
    # Obsidian Sanctum, Eye of Eternity, Onyxia
    (28860, "OS", None, None, [28860, 30449, 30451, 30452], []),
    (28859, "EOE", None, None, [28859], ["Alexstrasza's Gift", "Heart of Magic"]),
    (10184, "ONY", None, None, [10184], []),
]


def build(source_root: Path):
    world = source_root / WORLD
    templates = {number(r, "entry"): r for r in rows(world / "creature_template.sql")}
    locale = {number(r, "entry"): r["Name"] for r in rows(world / "creature_template_locale.sql")
              if r["locale"] == "deDE" and r["Name"] not in ("", "NULL")}

    def family(entry: int) -> set[int]:
        """The creature with all its difficulty variants (10/25, normal/heroic)."""
        seen, todo = set(), [entry]
        while todo:
            current = todo.pop()
            if current in seen or current not in templates:
                continue
            seen.add(current)
            for key in ("difficulty_entry_1", "difficulty_entry_2", "difficulty_entry_3"):
                if number(templates[current], key):
                    todo.append(number(templates[current], key))
        return seen

    def loot_tables(path):
        out = defaultdict(list)
        for r in rows(path):
            out[number(r, "Entry")].append((number(r, "Item"), number(r, "Reference")))
        return out

    creature_loot = loot_tables(world / "creature_loot_template.sql")
    reference_loot = loot_tables(world / "reference_loot_template.sql")
    gameobject_loot = loot_tables(world / "gameobject_loot_template.sql")

    def items_of(table, entry, seen=None) -> set[int]:
        seen = seen if seen is not None else set()
        marker = (id(table), entry)
        if marker in seen:
            return set()
        seen.add(marker)
        found = set()
        for item, reference in table.get(entry, ()):
            if item:
                found.add(item)
            if reference:
                found |= items_of(reference_loot, abs(reference), seen)
        return found

    def creature_items(entry: int) -> set[int]:
        found = set()
        for member in family(entry):
            found |= items_of(creature_loot, number(templates[member], "lootid") or member)
        return found

    gameobjects = {number(r, "entry"): r for r in rows(world / "gameobject_template.sql")}
    go_locale = {number(r, "entry"): r["name"] for r in rows(world / "gameobject_template_locale.sql")
                 if r["locale"] == "deDE" and r["name"] not in ("", "NULL")}

    sources = defaultdict(set)   # item -> encounter keys, or "trash"
    chests = {}                  # chest name (enUS and deDE) -> encounter key
    members = set()
    for key, _raid, _en, _de, creatures, chest_names in ENCOUNTERS:
        for creature in creatures:
            members |= family(creature)
            for item in creature_items(creature):
                sources[item].add(key)
        for entry, template in gameobjects.items():
            if template["name"] in chest_names and number(template, "type") == 3 and number(template, "Data1"):
                chests[template["name"]] = key
                if entry in go_locale:
                    chests[go_locale[entry]] = key
                for item in items_of(gameobject_loot, number(template, "Data1")):
                    sources[item].add(key)
        missing = [n for n in chest_names if n not in chests]
        if missing:
            raise SystemExit(f"chest not found for {key}: {missing}")

    # Every other creature of the raid maps is trash: its loot proves nothing.
    for r in rows(world / "creature.sql"):
        if number(r, "map") in RAIDS:
            for col in ("id1", "id2", "id3"):
                entry = number(r, col)
                if entry and entry not in members:
                    for item in creature_items(entry):
                        sources[item].add("trash")

    quality = {number(r, "entry"): number(r, "Quality") for r in rows(world / "item_template.sql")}
    per_boss = defaultdict(list)
    for item, keys in sources.items():
        if "trash" not in keys and len(keys) <= MAX_BOSSES and quality.get(item, 0) >= MIN_QUALITY:
            for key in keys:
                per_boss[key].append(item)

    boss_only = sorted(item for item, keys in sources.items()
                       if "trash" not in keys and quality.get(item, 0) >= MIN_BOSS_ITEM_QUALITY)

    bosses = []
    for key, raid, en, de, creatures, _ in ENCOUNTERS:
        name_en = en or templates[key]["name"]
        name_de = de or locale.get(key, name_en)
        bosses.append((key, raid, name_en, name_de, bool(en), sorted(per_boss[key])))
    return bosses, chests, boss_only


def render(bosses, chests, boss_only, commit: str) -> str:
    out = [
        "-- SPDX-License-Identifier: GPL-2.0-only",
        "-- Generated by tools/generate_raidledger_loot_table.py; do not edit by hand.",
        f"-- Source: AzerothCore WotLK GPL-2.0 world database commit {commit}.",
        "-- FR-RL-064: per boss the epic items it drops (no trash drops, nothing more than 3 bosses share).",
        "local _, ns = ...",
        "ns.lootTable = {",
        "    -- [boss] = { raid, English name, German name, several creatures, { item IDs } }",
        "    bosses = {",
    ]
    for key, raid, en, de, fixed, items in bosses:
        ids = ", ".join(str(i) for i in items)
        out.append(f"        [{key}] = {{ \"{raid}\", {lua_string(en)}, {lua_string(de)}, {str(fixed).lower()}, {{ {ids} }} }},")
    out.append("    },")
    out.append("    -- creature of a boss of several creatures -> boss")
    out.append("    members = {")
    for key, _raid, _en, _de, creatures, _chests in ENCOUNTERS:
        for creature in creatures:
            if creature != key:
                out.append(f"        [{creature}] = {key},")
    out.append("    },")
    out.append("    -- chest name (English and German) -> boss")
    out.append("    chests = {")
    for name in sorted(chests):
        out.append(f"        [{lua_string(name)}] = {chests[name]},")
    out.append("    },")
    out.append("    -- FR-RL-074: every item (uncommon or better) a boss or boss chest can drop and no trash drops")
    out.append("    bossItems = {")
    for start in range(0, len(boss_only), 16):
        out.append("        " + ", ".join(str(i) for i in boss_only[start:start + 16]) + ",")
    out.append("    },")
    out.append("}")
    return "\n".join(out) + "\n"


def main(source_root: Path) -> None:
    commit = subprocess.run(["git", "-C", str(source_root), "rev-parse", "HEAD"], capture_output=True,
                            text=True).stdout.strip() or "unknown"
    bosses, chests, boss_only = build(source_root)
    OUTPUT.write_text(render(bosses, chests, boss_only, commit), encoding="utf-8", newline="\n")
    total = sum(len(b[5]) for b in bosses)
    print(f"{len(bosses)} bosses, {total} items, {len(chests)} chest names, {len(boss_only)} boss items -> {OUTPUT}")
    for key, raid, en, _, _, items in bosses:
        if not items:
            print(f"  no items: {raid} {en} ({key})")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    main(Path(sys.argv[1]))
