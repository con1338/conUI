"""EldoUI_LootData/World.lua: the random world drops (LD.worldDrops), the
rare and boss-rank creatures of the open world (LD.rares, LD.rareFlags) and
the other open-world creatures with gear of their own (LD.worldMobs).

  LD.worldDrops  itemID = "minLevel-maxLevel:chance"
  LD.rares       {npcID, ...}
  LD.rareFlags   npcID = "letters"   e rank 2, r rank 4, b rank 3, l loot
  LD.worldMobs   {npcID, ...}

Chances are gen/loot.py's with the world drop tables 60000-60999 counted
(Loot(snap, world_refs=True)). A creature-item pair with an event drop
(Chance.event) is left out as a whole: gen/loot.py merges the ways of a
pair and sets event when any of them passes an event-only row, so a normal
way beside an event way would be lost too (at ec4f596 no pair has both;
skipping only the event ways gives the same chances). A creature counts as spawned when spawn_guids (gen/creatures.py)
gives it a spawn, as in the open world when one of its spawns is on map 0
or 1.

LD.worldDrops: weapons, armor and recipes (class 2, 4, 9) of quality 2 and
up. The "low droppers" of an item are the spawned creatures that drop it
with less than 2 % (LOW, the threshold of LD.loot). An item is a world drop
when

  1. it has a low dropper;
  2. a spawned creature that drops it (any chance) is in the open world;
  3. a low dropper gets it through a reference table, or it has at least
     MANY (8) low droppers;

except the items overrides/world.json lists (notWorldDrop). Rule 2 keeps
the zone drops of dungeons whose creatures are only inside (Zul'Farrak,
Razorfen Kraul, Scholomance, Stratholme) out and those with creatures also
outside (Scarlet Monastery, Uldaman, ...) in; rule 3 keeps the gear a few
open-world creatures drop directly out (7 at most) and the items 46 to 310
creatures drop directly in (Recipe: Wildvine Potion, Recipe: Savory Deviate
Delight, Pendant of Myzrael). Every item of the world drop tables
60000-60999 meets all three.

  minLevel-maxLevel  the 5th and the 95th percentile of the levels of the
                     low droppers, MinLevel and MaxLevel of each in one
                     sorted list xs: xs[round(p * (len - 1))] (the list has
                     an even length, so p * (len - 1) is never x.5)
  chance             the median chance of the low droppers, written like
                     every chance (gen/loot.py: percent, one decimal, at
                     least 0.05)

LD.rares: creatures of rank 2, 3 or 4 with a loot table and spawns only in
the open world (General Rajaxx, also spawned in Ahn'Qiraj, is not one; the
faction leaders have no loot table). LD.rareFlags: for each, e (rank 2), r
(rank 4) or b (rank 3), and l when it has a loot table.

LD.worldMobs: the other creatures (not in LD.rares) with spawns only in the
open world whose LD.loot entry (creatures.LootRule, with the world drops
made here) lists a weapon, armor or recipe of quality 2 and up.

Inputs from other files (data(path)): LD.quests (Quests.lua), LD.attunes
(Attunements.lua) and LD.instances (Instances.lua), through
creatures.LootRule for LD.worldMobs. world comes before creatures (it reads
LD.worldDrops, LD.rares, LD.worldMobs) and reads neither Creatures.lua nor
Items.lua.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import math
import os
import weakref
from fractions import Fraction

from . import common, creatures, loot, overrides as overrides_

NAME = "world"
OUTPUTS = ["World.lua"]
TABLES = ["creature_template", "creature", "creature_spawn_entry", "spawn_group", "spawn_group_entry",
          "spawn_group_spawn", "item_template"] + loot.TABLES
OVERRIDES = os.path.join(overrides_.FOLDER, "world.json")

DROP_CLASSES = creatures.GEAR_CLASSES  # weapon, armor, recipe
LOW = creatures.LOW                    # 2 %, as in LD.loot
MANY = 8                               # the data allow 8 to 46
BAND = (Fraction(5, 100), Fraction(95, 100))
OPEN_WORLD_MAPS = creatures.OPEN_WORLD_MAPS
RARE_FLAGS = {2: "e", 4: "r", 3: "b"}

DROPS_HEAD = ('-- itemID = "minLevel-maxLevel:chance" (random world drop: creature level band, median chance '
              "per kill)")
RARES_HEAD = "-- rare and boss-rank creatures in the open world"
FLAGS_HEAD = ('-- npcID = "letters" for every id in LD.rares: e rare elite (rank 2), r rare (rank 4), '
              "b world boss (rank 3), l has loot")
MOBS_HEAD = "-- other open-world creatures with uncommon or better drops of their own"

int_ = common.int_


def load_overrides(path=None):
    """{item: why} of overrides/world.json (notWorldDrop)."""
    raw = overrides_.load(path or OVERRIDES, overrides_.WORLD)
    return {int(k): v["why"] for k, v in raw["notWorldDrop"].items()}


def percentile(xs, p):
    """xs (sorted) at index p * (len - 1), rounded half up."""
    return xs[math.floor(p * (len(xs) - 1) + Fraction(1, 2))]


class Spawns:
    def __init__(self, snap):
        self.guids, self.maps = creatures.spawn_guids(snap)

    def spawned(self, npc):
        return bool(self.guids.get(npc))

    def outside(self, npc):
        """Has the creature a spawn in the open world?"""
        return any(self.maps[g] in OPEN_WORLD_MAPS for g in self.guids.get(npc, ()))

    def only_outside(self, npc):
        """Is every spawn of the creature in the open world (and has it one)?"""
        guids = self.guids.get(npc)
        return bool(guids) and all(self.maps[g] in OPEN_WORLD_MAPS for g in guids)


def candidates(snap):
    """The items LD.worldDrops can list: weapons, armor and recipes of
    quality 2 and up."""
    return {item for item, row in snap.by_key("item_template").items()
            if int_(row, "class") in DROP_CLASSES and int_(row, "Quality") >= 2}


def droppers(snap, templates, only=None):
    """{item: [(npc, Chance)]} over every creature with a loot table, the
    world drop tables counted; a pair with an event way left out (module
    docstring). only: the items to
    look at (all without it)."""
    tables = loot.Loot(snap, world_refs=True, only=only)
    out = {}
    for npc in sorted(templates):
        loot_id = int_(templates[npc], "LootId")
        if not loot_id:
            continue
        for item, chance in tables.chances("creature", loot_id).items():
            if not chance.event:
                out.setdefault(item, []).append((npc, chance))
    return out


_RULED = weakref.WeakKeyDictionary()  # snapshot -> ruled_world_drops (generate and warnings share it)


def ruled_world_drops(snap, templates=None, spawns=None):
    """{item: (minLevel, maxLevel, median chance)} by rules 1-3, before the
    overrides; worked out once per snapshot."""
    if snap not in _RULED:
        _RULED[snap] = _ruled(snap, templates, spawns)
    return _RULED[snap]


def _ruled(snap, templates, spawns):
    templates = templates or snap.by_key("creature_template", "Entry")
    spawns = spawns or Spawns(snap)
    out = {}
    for item, ways in droppers(snap, templates, candidates(snap)).items():
        spawned = [(npc, c, c.p) for npc, c in ways if spawns.spawned(npc)]
        low = [(npc, c, p) for npc, c, p in spawned if p < LOW]
        if not low or not any(spawns.outside(npc) for npc, _c, _p in spawned):
            continue
        if not (any(c.ref for _npc, c, _p in low) or len(low) >= MANY):
            continue
        levels = sorted(int_(templates[npc], column) for npc, _c, _p in low for column in ("MinLevel", "MaxLevel"))
        chances = sorted(p for _npc, _c, p in low)
        half = len(chances) // 2
        median = chances[half] if len(chances) % 2 else (chances[half - 1] + chances[half]) / 2
        out[item] = (percentile(levels, BAND[0]), percentile(levels, BAND[1]), median)
    return out


def world_drops(snap, templates=None, spawns=None, overrides_path=None):
    ruled = ruled_world_drops(snap, templates, spawns)
    left_out = load_overrides(overrides_path)
    return {item: v for item, v in ruled.items() if item not in left_out}


def rares(templates, spawns):
    return sorted(npc for npc, row in templates.items()
                  if int_(row, "Rank") in RARE_FLAGS and int_(row, "LootId") and spawns.only_outside(npc))


def rare_flags(row):
    return RARE_FLAGS[int_(row, "Rank")] + ("l" if int_(row, "LootId") else "")


def world_mobs(snap, data, templates, spawns, drops, rare_list):
    rule = creatures.LootRule(snap, data, world_drops=drops)
    items = snap.by_key("item_template")
    skip = set(rare_list)
    out = []
    for npc in sorted(templates):
        if npc in skip or not int_(templates[npc], "LootId") or not spawns.only_outside(npc):
            continue
        if any(int_(items[item], "class") in DROP_CLASSES and int_(items[item], "Quality") >= 2
               for item, _c in rule.entry(npc)):
            out.append(npc)
    return out


def generate(snap, data, overrides_path=None):
    templates = snap.by_key("creature_template", "Entry")
    spawns = Spawns(snap)
    drops = world_drops(snap, templates, spawns, overrides_path)
    rare_list = rares(templates, spawns)
    mobs = world_mobs(snap, data, templates, spawns, drops, rare_list)
    lines = [
        common.header(snap.commit),
        "",
        "local LD = EldoUI_LootData",
        "if not LD then return end",
        DROPS_HEAD,
        "LD.worldDrops = {",
    ]
    lines += ["[%d]=%s," % (item, common.lua_string("%d-%d:%s" % (lo, hi, common.lua_number(loot.round_percent(p)))))
              for item, (lo, hi, p) in sorted(drops.items())]
    lines += ["}", RARES_HEAD, common.lua_assign("rares", rare_list), FLAGS_HEAD, "LD.rareFlags = {"]
    lines += ["[%d]=%s," % (npc, common.lua_string(rare_flags(templates[npc]))) for npc in rare_list]
    lines += ["}", MOBS_HEAD, common.lua_assign("worldMobs", mobs), ""]
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """An override the rule no longer needs (or that names an item
    item_template lacks)."""
    ruled = ruled_world_drops(snap)
    items = snap.by_key("item_template")
    out = []
    for item in sorted(load_overrides(overrides_path)):
        if item not in items:
            out.append("overrides/world.json: notWorldDrop: item %d is not in item_template" % item)
        elif item not in ruled:
            out.append("overrides/world.json: notWorldDrop: item %d is not a world drop by the rule; the override "
                       "is no longer needed" % item)
    return out
