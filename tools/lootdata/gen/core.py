"""EldoUI_LootData/Core.lua: what the data is (version, format, source
commit and its date) and how many entries the main tables hold.

The counts are the lengths of the other files' tables, read from what this
run made of them or, until their generator exists, from the files as they
are. The commit and its date (LD.build) come from the snapshot's meta.json.

LD.version comes from overrides/version.json, with the classic-db commit it
was set for (and attuneVersion, which gen/attunements.py writes into
Attunements.lua from there). A snapshot of another commit is a warning:
check LD.version and attuneVersion. So is an Attunements.lua with another
attuneVersion; that can only happen when attunements did not run (--only
core) and the file in the data folder is older than version.json.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import os

from . import common, luaread, overrides

NAME = "core"
OUTPUTS = ["Core.lua"]
TABLES = []

# LD.version stays EldoUI's 1.8.0 while the content is unchanged (BAUPLAN.md,
# "Entscheidungen" 6): overrides/version.json. LD.format 1 is the only one
# the addon reads.
VERSION_FILE = os.path.join(overrides.FOLDER, "version.json")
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


def version(path=None):
    """overrides/version.json: version, attuneVersion, the commit they are for."""
    return overrides.load(path or VERSION_FILE, overrides.VERSION)


def generate(snap, data):
    lines = [
        common.header(snap.commit),
        "",
        "EldoUI_LootData = EldoUI_LootData or {}",
        "local LD = EldoUI_LootData",
        common.lua_assign("version", version()["version"]),
        common.lua_assign("format", FORMAT),
        common.lua_assign("commit", snap.commit),
        common.lua_assign("build", snap.meta["date"]),
        common.lua_assign("source", snap.meta["source"]),
        common.lua_assign("license", LICENSE),
        common.lua_assign("counts", counts(data)),
        "",
    ]
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data):
    """The snapshot is of another commit than LD.version was set for, or
    Attunements.lua carries another attuneVersion than version.json."""
    v = version()
    out = []
    if not common.same_commit(snap.commit, v["commit"]):
        out.append("overrides/version.json: LD.version %s and attuneVersion %s were set for classic-db %s, the "
                   "snapshot is %s: check LD.version and attuneVersion (BAUPLAN.md, Entscheidungen 6), then set "
                   "the commit there" % (v["version"], v["attuneVersion"], v["commit"][:7], snap.commit[:7]))
    try:
        attune = luaread.assignment(data("Attunements.lua"), "attuneVersion")
    except OSError:
        attune = None  # no Attunements.lua in this data folder (a test's stand-in): nothing to compare
    except luaread.LuaError:
        attune = "none"
    if attune is not None and attune != v["attuneVersion"]:
        out.append("overrides/version.json: attuneVersion %s, Attunements.lua has %s" % (v["attuneVersion"], attune))
    return out
