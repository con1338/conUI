"""EldoUI_LootData/Core.lua: what the data is (version, format, source
commit and its date) and how many entries the main tables hold.

The counts are the lengths of the other files' tables, read from what this
run made of them or, until their generator exists, from the files as they
are. The commit and its date (LD.build) come from the snapshot's meta.json.
"""
from . import common

NAME = "core"
OUTPUTS = ["Core.lua"]
TABLES = []

# LD.version stays EldoUI's 1.8.0 while the content is unchanged (BAUPLAN.md,
# "Entscheidungen" 6). LD.format 1 is the only one the addon reads.
VERSION = "1.8.0"
FORMAT = 1
LICENSE = "GPL-3.0-or-later"

# counts key -> (file, LD table)
COUNTS = {
    "crafts": ("Recipes.lua", "crafts"),
    "events": ("Events.lua", "events"),
    "instances": ("Instances.lua", "instances"),
    "items": ("Items.lua", "items"),
    "journey": ("Journey.lua", "journey"),
    "mobs": ("Creatures.lua", "mobs"),
    "quests": ("Quests.lua", "quests"),
    "services": ("Services.lua", "services"),
    "vendors": ("Vendors.lua", "vendors"),
    "worldDrops": ("World.lua", "worldDrops"),
}


def counts(data):
    out = {}
    for key, (path, table) in COUNTS.items():
        try:
            out[key] = common.count_entries(data(path), table)
        except ValueError as exc:
            raise ValueError("%s: %s" % (path, exc))
    return out


def generate(snap, data):
    lines = [
        common.header(snap.commit),
        "",
        "EldoUI_LootData = EldoUI_LootData or {}",
        "local LD = EldoUI_LootData",
        common.lua_assign("version", VERSION),
        common.lua_assign("format", FORMAT),
        common.lua_assign("commit", snap.commit),
        common.lua_assign("build", snap.meta["date"]),
        common.lua_assign("source", snap.meta["source"]),
        common.lua_assign("license", LICENSE),
        common.lua_assign("counts", counts(data)),
        "",
    ]
    return {OUTPUTS[0]: "\n".join(lines)}
