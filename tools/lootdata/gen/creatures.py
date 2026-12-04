"""EldoUI_LootData/Creatures.lua, part one: LD.loot, what each creature drops.

  npcID = "itemID:chance,..."   percent per kill (gen/loot.py), "-" = quest
                                drop; best chance first, then by item id

Not yet wired into generate.py: the other sections of the file (mobs,
tameSpells, objects, objectLoot) have no rule yet (BAUPLAN.md, "Creatures.lua").
loot_section() gives the LD.loot block; test_generate.py and
`generate.py --db <snap> --check` (once the file is complete) compare it.

Which items a creature's entry lists ("world drops excluded"; it gives all
9 197 entries of EldoUI's LD.loot and no other):

  1. Every item gen/loot.py finds in the creature's loot table, with its
     chance. Items through an event or holiday row are left out.
  2. A quest drop (negative chance) stays when LD.quests or LD.attunes name
     the item (NAMED: required, provided, quest-starting or goal items).
  3. Quality 0 never. Quality 1 needs a chance of at least 1 % (Q1_MIN) and
     either a quest or key item (class 12, 13) that NAMED holds, or gear
     (a slot other than shirt, tabard, bag, ammo) from a rare, elite rare or
     boss (rank 2, 3, 4) or from an instance boss (LD.instances: npc and
     also).
  4. Weapons, armor and recipes (class 2, 4, 9) of quality 2 and up stay,
     unless the chance is below 2 % (LOW) and LD.worldDrops lists the item.
  5. Anything else of quality 2 and up needs quality 3 or a key (class 13)
     or NAMED; below 2 % it also needs quality 4 or fewer than 3 (OPEN_WORLD)
     creatures in the open world (a spawn on map 0 or 1) that drop it.

Inputs from other files (data(path), like items.py): LD.worldDrops
(World.lua), LD.quests (Quests.lua), LD.attunes (Attunements.lua),
LD.instances (Instances.lua). Their generators have to come before this one
and must not read Creatures.lua.
"""
import re
from fractions import Fraction

from . import common, loot, luaread

NAME = "creatures"
OUTPUTS = ["Creatures.lua"]
TABLES = ["creature_template", "creature", "creature_spawn_entry", "spawn_group", "spawn_group_entry",
          "spawn_group_spawn", "item_template"] + loot.TABLES

LOW = Fraction(2, 100)
Q1_MIN = Fraction(1, 100)  # the data allow anything above 0.06 % up to 1 %
OPEN_WORLD = 3             # the data allow 3 or 4
OPEN_WORLD_MAPS = {0, 1}
RARE_RANKS = {2, 3, 4}
NOT_GEAR = {0, 4, 18, 19, 24}  # no slot, shirt, bag, tabard, ammo
GEAR_CLASSES = {2, 4, 9}       # weapon, armor, recipe
QUEST_CLASSES = {12, 13}       # quest item, key
KEY = 13
LOOT_HEAD = "-- npcID = \"itemID:chance,...\" (percent per kill, world drops excluded, '-' = quest-only drop)"


def int_(row, column):
    return int(common.num(row[column]))


# ----------------------------------------------------------------------
# Spawns
# ----------------------------------------------------------------------
def spawn_guids(snap):
    """{npc: set of creature guids}: the rows of `creature` with the npc as
    id, the guids creature_spawn_entry gives it and the guids of creature
    spawn groups (spawn_group type 0) that name it. A guid counts once and
    only if `creature` has it. Also returns {guid: map}."""
    maps = {}
    out = {}
    for row in snap.rows("creature"):
        guid = int_(row, "guid")
        maps[guid] = int_(row, "map")
        if int_(row, "id"):
            out.setdefault(int_(row, "id"), set()).add(guid)
    for row in snap.rows("creature_spawn_entry"):
        if int_(row, "guid") in maps:
            out.setdefault(int_(row, "entry"), set()).add(int_(row, "guid"))
    creature_groups = {int_(r, "Id") for r in snap.rows("spawn_group") if int_(r, "Type") == 0}
    members = {}
    for row in snap.rows("spawn_group_spawn"):
        members.setdefault(int_(row, "Id"), []).append(int_(row, "Guid"))
    for row in snap.rows("spawn_group_entry"):
        if int_(row, "Id") in creature_groups:
            for guid in members.get(int_(row, "Id"), []):
                if guid in maps:
                    out.setdefault(int_(row, "Entry"), set()).add(guid)
    return out, maps


# ----------------------------------------------------------------------
# Inputs from the other files
# ----------------------------------------------------------------------
def _first_ids(text):
    return [int(m.group(1)) for m in (re.match(r"(\d+)", part) for part in text.split(",")) if m]


def named_items(data):
    """Items LD.quests names (required, provided, i<item> starters) and the
    goal items of LD.attunes."""
    out = set()
    for text in luaread.assignment(data("Quests.lua"), "quests").values():
        fields = text.split("|") + [""] * 28
        out.update(_first_ids(fields[14]))
        out.update(_first_ids(fields[24]))
        out.update(int(s[1:]) for s in fields[12].split(",") if s.startswith("i") and s[1:].isdigit())
    for text in luaread.assignment(data("Attunements.lua"), "attunes").values():
        out.update(_first_ids((text.split("|") + [""] * 7)[6]))
    return out


def instance_bosses(data):
    """Every npc and also of LD.instances' bosses."""
    out = set()
    for inst in luaread.assignment(data("Instances.lua"), "instances").values():
        for boss in inst.get("bosses", []):
            out.add(boss["npc"])
            out.update(boss.get("also", []))
    return out


# ----------------------------------------------------------------------
# LD.loot
# ----------------------------------------------------------------------
class LootRule:
    """The item rule of LD.loot (module docstring)."""

    def __init__(self, snap, data, tables=None):
        self.items = snap.by_key("item_template")
        self.templates = snap.by_key("creature_template", "Entry")
        self.loot = tables or loot.Loot(snap)
        self.world_drops = set(luaread.assignment(data("World.lua"), "worldDrops"))
        self.named = named_items(data)
        self.bosses = instance_bosses(data)
        guids, maps = spawn_guids(snap)
        outside = {npc for npc, gs in guids.items() if any(maps[g] in OPEN_WORLD_MAPS for g in gs)}
        self.open_world = {}
        for npc, row in self.templates.items():
            if npc in outside and int_(row, "LootId"):
                for item in self.loot.chances("creature", int_(row, "LootId")):
                    self.open_world[item] = self.open_world.get(item, 0) + 1

    def keep(self, npc, item, chance):
        row = self.items.get(item)
        if row is None or chance.event:
            return False
        if chance.quest:
            return item in self.named
        quality, cls = int_(row, "Quality"), int_(row, "class")
        if quality == 0:
            return False
        if quality == 1:
            if chance.p < Q1_MIN:
                return False
            if cls in QUEST_CLASSES:
                return item in self.named
            gear = int_(row, "InventoryType") not in NOT_GEAR
            return gear and (int_(self.templates[npc], "Rank") in RARE_RANKS or npc in self.bosses)
        if cls in GEAR_CLASSES:
            return not (chance.p < LOW and item in self.world_drops)
        if not (quality >= 3 or cls == KEY or item in self.named):
            return False
        if chance.p < LOW:
            return quality >= 4 or self.open_world.get(item, 0) < OPEN_WORLD
        return True

    def entry(self, npc):
        """[(item, Chance)] the creature's LD.loot entry lists, in order."""
        loot_id = int_(self.templates[npc], "LootId")
        if not loot_id:
            return []
        kept = [(item, c) for item, c in self.loot.chances("creature", loot_id).items() if self.keep(npc, item, c)]
        return sorted(kept, key=lambda ic: (-loot.round_percent(ic[1]), ic[0]))


def loot_text(entries):
    return ",".join("%d:%s" % (item, loot.format_chance(c)) for item, c in entries)


def loot_section(snap, data, npcs):
    """The LD.loot block for the given creatures (those with nothing to list
    are left out)."""
    rule = LootRule(snap, data)
    lines = [LOOT_HEAD, "LD.loot = {"]
    for npc in sorted(npcs):
        entries = rule.entry(npc)
        if entries:
            lines.append("[%d]=%s," % (npc, common.lua_string(loot_text(entries))))
    lines.append("}")
    return lines
