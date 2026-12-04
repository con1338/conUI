"""What the generators share: the client tables of one build, Lua quoting,
the factions' sides and the packed item rows ForeverFactions.lua and
PvPRewards.lua have in common.

A generator is a module with
  NAME      short name for --only (e.g. "factions")
  OUTPUTS   the files it writes, relative to the repository
  TABLES    the client tables it reads
  generate(tables, root) -> {path: text}
"""
import os
import re


class MissingTable(RuntimeError):
    pass


class Tables:
    """The client tables of one build, read once each. load(name, build)
    returns (header, rows) or None, like wago.Client.table."""

    def __init__(self, build, load):
        self.build = build
        self._load = load
        self._rows = {}

    def rows(self, name):
        if name not in self._rows:
            got = self._load(name, self.build)
            if got is None:
                raise MissingTable("%s: no such table in build %s" % (name, self.build))
            header, rows = got
            self._rows[name] = [dict(zip(header, row)) for row in rows]
        return self._rows[name]

    def by_id(self, name, key="ID"):
        return {int(row[key]): row for row in self.rows(name)}


def num(value):
    """A table cell as a number ("" counts as 0)."""
    try:
        return int(value or 0)
    except ValueError:
        return int(float(value))


def lua(text):
    """A Lua string literal."""
    return '"%s"' % text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "\\r")


def generated_by(name):
    """How the first line of every generated file names its generator."""
    return "tools/forever/generate.py (%s)" % name


def read(root, rel):
    with open(os.path.join(root, rel), encoding="utf-8") as fh:
        return fh.read()


# ----------------------------------------------------------------------
# Factions
# ----------------------------------------------------------------------
HATED = -42000
EXALTED = 42000
FOREVER_FACTION_MIN = 1000   # Classic's factions all have IDs below this
BATTLEGROUND_PARENTS = (891, 892)  # Alliance Forces, Horde Forces


def faction_side(row):
    """"H" when the Alliance races start at Hated (a slot with bit 0, Human,
    but not bit 1, Orc), "A" when the Horde races do, "" for both sides. A
    faction that starts at Hated for every race (Brood of Nozdormu) belongs
    to both."""
    side = ""
    for i in range(4):
        if num(row.get("ReputationBase_%d" % i)) != HATED:
            continue
        mask = num(row.get("ReputationRaceMasks%d_0" % i)) & 0xFFFFFFFF
        if mask & 3 == 1:
            side = "H"
        elif mask & 3 == 2:
            side = "A"
    return side


def faction_cap(row):
    """The most reputation the faction gives, when that is below Exalted."""
    top = max((num(row.get("ReputationMax_%d" % i)) for i in range(4)
               if num(row.get("ReputationBase_%d" % i)) != HATED
               and (num(row.get("ReputationRaceMasks%d_0" % i)) or num(row.get("ReputationRaceMasks%d_1" % i)))),
              default=0)
    return top if 0 < top < EXALTED else None


def forever_factions(tables):
    """WoW: Forever's own factions with a reputation bar, in the game's order:
    ReputationIndex set, an ID above Classic's, not hidden (Flags 8) and not a
    test faction ("DNT ..." is Blizzard's mark for "do not translate/test")."""
    out = []
    for fid, row in tables.by_id("Faction").items():
        if fid < FOREVER_FACTION_MIN or num(row["ReputationIndex"]) < 0:
            continue
        if num(row["Flags"]) & 8 or row["Name_lang"].startswith("DNT"):
            continue
        out.append(row)
    out.sort(key=lambda row: (num(row["ReputationIndex"]), num(row["ID"])))
    return out


def is_battleground(row):
    return num(row["ParentFactionID"]) in BATTLEGROUND_PARENTS


# ----------------------------------------------------------------------
# Items
# ----------------------------------------------------------------------
def item_flag_side(sparse):
    """The item's own faction flags (Flags_1: 1 Horde only, 2 Alliance only)."""
    flags = num(sparse["Flags_1"])
    return "H" if flags & 1 else "A" if flags & 2 else ""


def class_mask(value):
    """AllowableClass as the loot data writes it: "" for every class (0 or
    -1), else the class bits (a negative mask such as -1136, Priest, Mage
    and Warlock, as 261008)."""
    classes = num(value)
    return "" if classes in (0, -1) else str(classes & 0x3FFFF if classes < 0 else classes)


def pack_item(sparse, item, side):
    """"name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|side|set"
    and "|faction:standing" when a reputation is needed."""
    fields = [sparse["Display_lang"], sparse["OverallQualityID"], item["ClassID"], item["SubclassID"],
              sparse["InventoryType"], sparse["ItemLevel"], sparse["RequiredLevel"],
              class_mask(sparse["AllowableClass"]), side,
              sparse["ItemSet"] if num(sparse["ItemSet"]) else ""]
    if num(sparse["MinFactionID"]):
        fields.append("%d:%d" % (num(sparse["MinFactionID"]), num(sparse["MinReputation"])))
    return "|".join(fields)


def sorted_ids(rows):
    return sorted(rows, key=int)


BUILD_RE = re.compile(r"\b(1\.\d+\.\d+\.\d{5,})\b")
