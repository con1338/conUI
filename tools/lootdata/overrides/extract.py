#!/usr/bin/env python3
"""Pull the hand-kept parts of EldoUI_LootData/ out of the Lua files into
JSON, once (BAUPLAN.md, section 3). After that the JSON in this folder is
the source and the generators read it; this script is not run again.

  python3 tools/lootdata/overrides/extract.py --only notes          # writes overrides/notes.json
  python3 tools/lootdata/overrides/extract.py --out /tmp/ov         # every file, elsewhere
  python3 tools/lootdata/overrides/extract.py --only notes --force  # overwrite an existing JSON

SPECS names each JSON file and the LD tables it takes, as they are in the Lua
files today. The packages that add a generator narrow its entry to what the
generator cannot derive (e.g. instances: names and boss order, not the loot)
and then write the file. An existing JSON is not overwritten without --force.

Licensed Apache-2.0 like the rest of conUI; the JSON it writes is data
from the Lua files, GPL-3.0-or-later (overrides/README.md).
"""
import argparse
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
LOOTDATA = os.path.dirname(HERE)
ROOT = os.path.dirname(os.path.dirname(LOOTDATA))
sys.path.insert(0, LOOTDATA)
sys.dont_write_bytecode = True

from gen import common, luaread  # noqa: E402


def event_phases(data):
    """{eventID: phase} of the events that name a content phase."""
    events = luaread.assignment(data("Events.lua"), "events")
    return {eid: event["phase"] for eid, event in events.items() if "phase" in event}


def tables(*specs):
    """A SPECS entry: the LD tables (file, name) as they are."""
    def pick(data):
        return {name: luaread.assignment(data(path), name) for path, name in specs}
    return pick


def attune_goal(text):
    """An LD.attunes record as the object overrides/attunements.json keeps;
    doorQuest (field 11) is left out, gen/attunements.py derives it."""
    f = (text.split("|") + [""] * 11)[:11]
    low, high = f[4].split("-")
    goal = {"kind": f[0], "group": f[1], "side": f[2], "instance": f[3], "minLevel": int(low), "maxLevel": int(high)}
    if f[5]:
        goal["goalQuests"] = [int(q) for q in f[5].split(",")]
    if f[6]:
        goal["goalItems"] = [int(i) for i in f[6].split(",")]
    if f[7]:
        faction, standing = f[7].split(":")
        goal["reputation"] = {"faction": int(faction), "standing": int(standing)}
    if f[8]:
        goal["links"] = f[8].split(",")
    if f[9]:
        goal["flags"] = f[9]
    return goal


def attunements(data):
    """The goals, their order and attuneForever; attuneSteps and classChains
    are derived (gen/attunements.py). notClassChain starts empty: its
    entries came by hand, each with why."""
    text = data("Attunements.lua")
    return {"attunes": {k: attune_goal(v) for k, v in luaread.assignment(text, "attunes").items()},
            "attuneOrder": luaread.assignment(text, "attuneOrder"),
            "attuneForever": luaread.assignment(text, "attuneForever") or {},
            "notClassChain": {}}


INSTANCE_KEPT = ["name", "map", "kind", "min", "max", "size", "status", "aliases", "area", "parent", "phase"]


def instances(data):
    """What gen/instances.py cannot derive: the hand fields, the bosses
    without their loot, and the quest lists as they are. The zone rule puts
    most of those quests there itself; generate.py names each such entry
    ("no longer needed") and they were taken out after this ran.
    trashWing starts empty: its entry came by hand, with why."""
    text = data("Instances.lua")
    out = {}
    for key, inst in luaread.assignment(text, "instances").items():
        entry = {k: inst[k] for k in INSTANCE_KEPT if k in inst}
        entry["area"] = inst.get("area", [])
        entry["bosses"] = [{k: v for k, v in boss.items() if k != "loot"} for boss in inst["bosses"]]
        entry["quests"] = [int(q) for q in inst["quests"].split(",") if q]
        out[key] = entry
    groups = {k: {"name": g["name"], "aliases": g["aliases"], "wings": g["wings"],
                  "quests": [int(q) for q in g["quests"].split(",") if q]}
              for k, g in luaread.assignment(text, "groups").items()}
    return {"instances": out, "instanceOrder": luaread.assignment(text, "instanceOrder"), "groups": groups,
            "trashWing": {}}


# JSON file -> function(data) -> the object to write. data(path) reads a data file.
SPECS = {
    "attunements.json": attunements,
    "notes.json": tables(("Items.lua", "itemNotes"), ("Events.lua", "roleNotes")),
    "phases.json": lambda data: dict(tables(("Events.lua", "phases"), ("Events.lua", "phaseByFaction"),
                                            ("Events.lua", "phaseHonor"))(data), eventPhase=event_phases(data)),
    "instances.json": instances,
    "routes.json": tables(("Routes.lua", "routeShipped")),
}

# JSON files in this folder that never were part of the Lua files: written by
# hand from the start (a named exception to a rule with its reason, the
# version and the commit it is for).
HAND_KEPT = ["creatures.json", "events.json", "quests.json", "services.json", "spawns.json", "version.json", "world.json"]


def jsonable(value):
    """Lua tables with number keys become JSON objects with text keys."""
    if isinstance(value, dict):
        return {str(k): jsonable(v) for k, v in value.items()}
    if isinstance(value, list):
        return [jsonable(v) for v in value]
    return value


def dump(value):
    return json.dumps(jsonable(value), indent=1, ensure_ascii=False) + "\n"


def main(argv=None):
    parser = argparse.ArgumentParser(description="Pull the hand-kept parts of the loot data into JSON, once.")
    parser.add_argument("--data", default=os.path.join(ROOT, "EldoUI_LootData"), help="the Lua files")
    parser.add_argument("--out", default=HERE, help="folder for the JSON files (default: this folder)")
    parser.add_argument("--only", help="comma-separated: %s" % ", ".join(n[:-5] for n in SPECS))
    parser.add_argument("--force", action="store_true", help="overwrite existing JSON files")
    args = parser.parse_args(argv)
    names = list(SPECS) if not args.only else [n.strip() + ".json" for n in args.only.split(",") if n.strip()]
    unknown = [n for n in names if n not in SPECS]
    if unknown:
        parser.error("unknown: %s" % ", ".join(unknown))

    def data(path):
        return common.read(args.data, path)

    made = {}
    try:
        for name in names:
            made[name] = dump(SPECS[name](data))
    except (OSError, luaread.LuaError) as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2
    os.makedirs(args.out, exist_ok=True)
    for name, text in made.items():
        path = os.path.join(args.out, name)
        if os.path.exists(path) and not args.force:
            print("kept %s (exists; --force overwrites)" % path)
            continue
        with open(path, "w", encoding="utf-8", newline="\n") as fh:
            fh.write(text)
        print("wrote %s" % path)
    return 0


if __name__ == "__main__":
    sys.exit(main())
