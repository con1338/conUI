"""EldoUI_LootData/Creatures.lua: the creatures and objects the addon knows,
what they drop, and what a tamed beast brings along.

  LD.mobs         npcID = "name|minLevel|maxLevel|rank|instanceKey|displayID|
                           spawnCount|creatureType|tameFamily"
  LD.tameSpells   npcID = "spellID,..."
  LD.loot         npcID = "itemID:chance,..."   percent per kill (gen/loot.py),
                                                "-" = quest drop
  LD.objects      objectID = "name|type"
  LD.objectLoot   objectID = "itemID:chance,..."

Which creatures (LD.mobs; it gives all 4 864 of EldoUI's and no other):

  1. Quest givers and enders (n...) of LD.quests and LD.journey, and the
     creatures LD.quests asks to kill (reqTargets).
  2. Every npc and also of LD.instances' bosses and every npc of their
     trash; LD.rares and LD.worldMobs (World.lua); the vendors of
     LD.vendors; the trainers of LD.trainerSets (Recipes.lua).
  3. Beasts a hunter can tame (CreatureTypeFlags bit 1) that have a spawn
     and no NPC flags (this leaves out only Crag Stalker 4126, which has the
     quest giver flag).
  4. Farming spots: for every item LD.quests asks for (reqItems) or starts
     from (i<item> starters), the FARM_TOP (6) creatures that drop it with
     the best chance (gen/loot.py, quest drops included; ties: lower id
     first), counting only chances of at least LOW (2 %), unless fewer than
     FARM_FEW (30) creatures drop the item at all.
  A creature with loot that none of these name has no LD.loot entry either.

Fields: name, MinLevel, MaxLevel, Rank, DisplayId1, CreatureType from
creature_template. spawnCount: the creature's spawns (spawn_guids), or the
count overrides/creatures.json gives (Balnazzar). tameFamily: Family of a
tameable beast. instanceKey:
  1. the instance whose bosses (npc, also) or trash name the creature;
  2. else the instance on a map the creature spawns on; where several share
     the map (Scarlet Monastery, Dire Maul, Stratholme, Blackrock Spire),
     the one whose boss spawn is nearest (in 3D) to the middle of the
     creature's spawns on it. Spawns on two instance maps are an error.

LD.tameSpells: for a tameable beast in LD.mobs, the spells of its
PetSpellDataId in the client table CreatureSpellData (classic-db does not
have it; export.py takes it from wago.tools, wow_classic_era, into the
snapshot as client.CreatureSpellData).

Which items a creature's LD.loot entry lists ("world drops excluded"; it
gives all 9 197 entries of EldoUI's LD.loot and no other):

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

Which objects (LD.objects; all 651, no other): the quest givers and enders
(o...) of LD.quests and LD.journey, the objects LD.quests asks to use
(reqTargets o...), and for every item LD.quests asks for (reqItems; not the
quest-starting items) the FARM_TOP (6) chests (gameobject type 3) with a
spawn that give it with the best chance, without a lower limit. Field 2 is
gameobject_template.type.

LD.objectLoot: the objects of LD.objects that have something to list, by
the rule above with three differences: quality 1 gear never (no object is a
rare or a boss), the world drop exception of 4 only for items that come
through a reference table alone (a Battered Chest's recipe table), and no
second condition below 2 % in 5.

Inputs from other files (data(path), like items.py): LD.quests (Quests.lua),
LD.journey (Journey.lua), LD.attunes (Attunements.lua), LD.instances
(Instances.lua), LD.worldDrops, LD.rares, LD.worldMobs (World.lua),
LD.vendors (Vendors.lua), LD.trainerSets (Recipes.lua). Their generators
have to come before this one and must not read Creatures.lua.

overrides/creatures.json (schema in gen/overrides.py) holds the named
exceptions: spawnCount {npc: {count, snapshotCount, why}}. snapshotCount is
what classic-db said when the exception was made; once the snapshot says
something else, warnings() names it.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import collections
import math
import os
from fractions import Fraction

from . import common, inputs, loot, luaread, overrides as overrides_

NAME = "creatures"
OUTPUTS = ["Creatures.lua"]
TABLES = ["creature_template", "creature", "creature_spawn_entry", "spawn_group", "spawn_group_entry",
          "spawn_group_spawn", "item_template", "gameobject_template", "gameobject", "gameobject_spawn_entry",
          "client.CreatureSpellData"] + loot.TABLES
OVERRIDES = os.path.join(overrides_.FOLDER, "creatures.json")

LOW = Fraction(2, 100)
Q1_MIN = Fraction(1, 100)  # the data allow anything above 0.06 % up to 1 %
OPEN_WORLD = 3             # the data allow 3 or 4
OPEN_WORLD_MAPS = {0, 1}
RARE_RANKS = {2, 3, 4}
NOT_GEAR = common.NOT_GEAR
GEAR_CLASSES = {2, 4, 9}       # weapon, armor, recipe
QUEST_CLASSES = {12, 13}       # quest item, key
KEY = 13
TAMEABLE = 1                   # CreatureTypeFlags: CREATURE_TYPEFLAGS_TAMEABLE
FARM_TOP = 6                   # the data allow exactly 6 (5 or 7: 59 or 41 creatures off)
FARM_FEW = 30                  # the data allow 25 to 45
CHEST = common.CHEST

MOBS_FIELDS = "name|minLevel|maxLevel|rank|instanceKey|displayID|spawnCount|creatureType|tameFamily"
MOBS_HEAD = ("-- npcID = \"%s\" (tameFamily: the pet family of a beast a Hunter can tame)" % MOBS_FIELDS)
TAME_HEAD = ("-- npcID = \"spellID,...\" (the pet abilities a tameable beast knows when tamed; "
             "Beast Training learns them from it)")
LOOT_HEAD = "-- npcID = \"itemID:chance,...\" (percent per kill, world drops excluded, '-' = quest-only drop)"
OBJECTS_HEAD = "-- objectID = \"name|type\""
OBJECT_LOOT_HEAD = "-- objectID = \"itemID:chance,...\""


int_ = common.int_


# ----------------------------------------------------------------------
# Spawns
# ----------------------------------------------------------------------
def spawn_guids(snap):
    """{npc: set of creature guids}: the rows of `creature` with the npc as
    id, the guids creature_spawn_entry gives it and the guids of creature
    spawn groups (spawn_group type 0) that name it. A guid counts once and
    only if `creature` has it. Also returns {guid: map}."""
    return _spawns(snap, "creature", "creature_spawn_entry", 0)


def object_guids(snap):
    """The same for objects: `gameobject`, gameobject_spawn_entry and spawn
    groups of type 1."""
    return _spawns(snap, "gameobject", "gameobject_spawn_entry", 1)


def _spawns(snap, table, entry_table, group_type):
    maps = {}
    out = {}
    for row in snap.rows(table):
        guid = int_(row, "guid")
        maps[guid] = int_(row, "map")
        if int_(row, "id"):
            out.setdefault(int_(row, "id"), set()).add(guid)
    for row in snap.rows(entry_table):
        if int_(row, "guid") in maps:
            out.setdefault(int_(row, "entry"), set()).add(int_(row, "guid"))
    groups = {int_(r, "Id") for r in snap.rows("spawn_group") if int_(r, "Type") == group_type}
    members = {}
    for row in snap.rows("spawn_group_spawn"):
        members.setdefault(int_(row, "Id"), []).append(int_(row, "Guid"))
    for row in snap.rows("spawn_group_entry"):
        if int_(row, "Id") in groups:
            for guid in members.get(int_(row, "Id"), []):
                if guid in maps:
                    out.setdefault(int_(row, "Entry"), set()).add(guid)
    return out, maps


def positions(snap):
    """{guid: (x, y, z)} of every creature spawn."""
    return {int_(r, "guid"): (float(r["position_x"]), float(r["position_y"]), float(r["position_z"]))
            for r in snap.rows("creature")}


# ----------------------------------------------------------------------
# Inputs from the other files
# ----------------------------------------------------------------------
named_items = inputs.named_items
Quests = inputs.Quests


def instance_bosses(data):
    """Every npc and also of LD.instances' bosses."""
    out = set()
    for inst in luaread.assignment(data("Instances.lua"), "instances").values():
        for boss in inst.get("bosses", []):
            out.add(boss["npc"])
            out.update(boss.get("also", []))
    return out


def listed_npcs(data):
    """Rule 2 of LD.mobs: the creatures Instances, World, Vendors and Recipes name."""
    out = set()
    for inst in luaread.assignment(data("Instances.lua"), "instances").values():
        for boss in inst.get("bosses", []):
            out.add(boss["npc"])
            out.update(boss.get("also", []))
        out.update(int(part.split(":")[2]) for part in inst.get("trash", "").split(",") if part)
    world = data("World.lua")
    out.update(luaread.assignment(world, "rares"))
    out.update(luaread.assignment(world, "worldMobs"))
    out.update(luaread.assignment(data("Vendors.lua"), "vendors"))
    sets = luaread.assignment(data("Recipes.lua"), "trainerSets")
    for text in (sets.values() if isinstance(sets, dict) else sets):
        out.update(inputs.first_ids(text))
    return out


SpawnOverride = collections.namedtuple("SpawnOverride", "count snapshot")


def overrides(path=None):
    """overrides/creatures.json: {npc: SpawnOverride(count, snapshot)}: the
    count to write and the count classic-db had when the override was made
    (the "why" of each entry is for people)."""
    path = path or OVERRIDES
    raw = overrides_.load(path, overrides_.CREATURES)
    out = {}
    for npc, entry in raw["spawnCount"].items():
        if entry["count"] == entry["snapshotCount"]:
            raise common.OverrideError("overrides/%s: spawnCount.%s: count and snapshotCount are both %d; an "
                                       "override that changes nothing is not needed"
                                       % (os.path.basename(path), npc, entry["count"]))
        out[int(npc)] = SpawnOverride(entry["count"], entry["snapshotCount"])
    return out


# ----------------------------------------------------------------------
# LD.loot and LD.objectLoot
# ----------------------------------------------------------------------
class LootRule:
    """The item rule of LD.loot and LD.objectLoot (module docstring)."""

    def __init__(self, snap, data, tables=None, world_drops=None, named=None, bosses=None):
        """world_drops: the items of LD.worldDrops; without it, read from
        World.lua (gen/world.py passes the ones it is making). named (NAMED)
        and bosses (the npc and also of LD.instances' bosses): without
        them, read from Quests.lua, Attunements.lua and Instances.lua
        (gen/instances.py passes the ones it works out before them)."""
        self.items = snap.by_key("item_template")
        self.templates = snap.by_key("creature_template", "Entry")
        self.loot = tables or loot.Loot(snap)
        if world_drops is None:
            world_drops = luaread.assignment(data("World.lua"), "worldDrops")
        self.world_drops = set(world_drops)
        self.named = named_items(data) if named is None else set(named)
        self.bosses = instance_bosses(data) if bosses is None else set(bosses)
        guids, maps = spawn_guids(snap)
        outside = {npc for npc, gs in guids.items() if any(maps[g] in OPEN_WORLD_MAPS for g in gs)}
        self.open_world = {}
        for npc, row in self.templates.items():
            if npc in outside and int_(row, "LootId"):
                for item in self.loot.chances("creature", int_(row, "LootId")):
                    self.open_world[item] = self.open_world.get(item, 0) + 1

    def keep(self, npc, item, chance, obj=False):
        """Does the entry of creature npc (or, with obj, of an object) list
        the item?"""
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
            if obj:
                return False
            gear = int_(row, "InventoryType") not in NOT_GEAR
            return gear and (int_(self.templates[npc], "Rank") in RARE_RANKS or npc in self.bosses)
        if cls in GEAR_CLASSES:
            world = chance.p < LOW and item in self.world_drops
            return not (world and not (obj and chance.direct))
        if not (quality >= 3 or cls == KEY or item in self.named):
            return False
        if chance.p < LOW and not obj:
            return quality >= 4 or self.open_world.get(item, 0) < OPEN_WORLD
        return True

    def entry(self, npc):
        """[(item, Chance)] the creature's LD.loot entry lists, in order."""
        return self._entry(npc, "creature", int_(self.templates[npc], "LootId"), False)

    def object_entry(self, obj, loot_id):
        """[(item, Chance)] an object's LD.objectLoot entry lists, in order."""
        return self._entry(obj, "object", loot_id, True)

    def _entry(self, key, kind, loot_id, obj):
        if not loot_id:
            return []
        kept = [(item, c) for item, c in self.loot.chances(kind, loot_id).items() if self.keep(key, item, c, obj)]
        return sorted(kept, key=lambda ic: (-loot.round_percent(ic[1]), ic[0]))


def loot_text(entries):
    return ",".join("%d:%s" % (item, loot.format_chance(c)) for item, c in entries)


def loot_section(snap, data, npcs, rule=None):
    """The LD.loot block for the given creatures (those with nothing to list
    are left out)."""
    rule = rule or LootRule(snap, data)
    lines = [LOOT_HEAD, "LD.loot = {"]
    for npc in sorted(npcs):
        entries = rule.entry(npc)
        if entries:
            lines.append("[%d]=%s," % (npc, common.lua_string(loot_text(entries))))
    lines.append("}")
    return lines


# ----------------------------------------------------------------------
# Farming spots
# ----------------------------------------------------------------------
def best_sources(droppers, items, top=FARM_TOP, few=None, low=LOW):
    """The sources among the best `top` of each item: droppers is {item:
    [(chance, source)]}. With few, a chance below low counts only for an
    item fewer than `few` sources drop."""
    out = set()
    for item in items:
        sources = droppers.get(item, [])
        if few is not None and len(sources) >= few:
            sources = [s for s in sources if s[0] >= low]
        out.update(source for _chance, source in sorted(sources, key=lambda s: (-s[0], s[1]))[:top])
    return out


def creature_droppers(snap, tables):
    """{item: [(chance, npc)]} over every creature with a loot table."""
    out = {}
    for npc, row in snap.by_key("creature_template", "Entry").items():
        if int_(row, "LootId"):
            for item, c in tables.chances("creature", int_(row, "LootId")).items():
                out.setdefault(item, []).append((c.p, npc))
    return out


def chests(snap):
    """{object: loot id} of the chests (type 3) with a loot table."""
    return {obj: int_(row, "data1") for obj, row in snap.by_key("gameobject_template").items()
            if int_(row, "type") == CHEST and int_(row, "data1")}


def chest_droppers(snap, tables, spawned):
    """{item: [(chance, object)]} over the chests that have a spawn."""
    out = {}
    for obj, loot_id in chests(snap).items():
        if obj in spawned:
            for item, c in tables.chances("object", loot_id).items():
                out.setdefault(item, []).append((c.p, obj))
    return out


# ----------------------------------------------------------------------
# LD.mobs
# ----------------------------------------------------------------------
def tameable(row):
    return bool(int_(row, "CreatureTypeFlags") & TAMEABLE)


def select_mobs(snap, data, tables, quests, guids):
    templates = snap.by_key("creature_template", "Entry")
    chosen = set(quests.npcs) | listed_npcs(data)
    chosen.update(npc for npc, row in templates.items()
                  if tameable(row) and guids.get(npc) and int_(row, "NpcFlags") == 0)
    chosen |= best_sources(creature_droppers(snap, tables), quests.required | quests.starters, few=FARM_FEW)
    return {npc for npc in chosen if npc in templates}


def instance_keys(snap, data, guids, maps, npcs):
    """{npc: instanceKey} (module docstring); "" for the open world."""
    instances = luaread.assignment(data("Instances.lua"), "instances")
    order = luaread.assignment(data("Instances.lua"), "instanceOrder")
    by_map = {}
    for key in order:
        by_map.setdefault(instances[key]["map"], []).append(key)
    named = {}
    for key in order:
        inst = instances[key]
        for boss in inst.get("bosses", []):
            for npc in [boss["npc"]] + list(boss.get("also", [])):
                named.setdefault(npc, key)
        for part in inst.get("trash", "").split(","):
            if part:
                named.setdefault(int(part.split(":")[2]), key)
    pos = positions(snap)
    boss_spawns = {}  # map -> [(key, (x, y, z))]
    for key in order:
        for boss in instances[key].get("bosses", []):
            for npc in [boss["npc"]] + list(boss.get("also", [])):
                for guid in sorted(guids.get(npc, ())):
                    boss_spawns.setdefault(maps[guid], []).append((key, pos[guid]))
    out = {}
    for npc in npcs:
        if npc in named:
            out[npc] = named[npc]
            continue
        spawns = sorted(guids.get(npc, ()))
        on = sorted({maps[g] for g in spawns} & set(by_map))
        if not on:
            out[npc] = ""
        elif len(on) > 1:
            raise ValueError("creature %d spawns on two instance maps %s; instanceKey needs a rule" % (npc, on))
        elif len(by_map[on[0]]) == 1:
            out[npc] = by_map[on[0]][0]
        else:
            points = [pos[g] for g in spawns if maps[g] == on[0]]
            middle = tuple(sum(c) / len(points) for c in zip(*points))
            if on[0] not in boss_spawns:
                raise common.InputError("creature %d spawns on map %d, which %s share, but no boss of theirs has a "
                                        "spawn there; instanceKey needs one (Instances.lua, LD.instances)"
                                        % (npc, on[0], ", ".join(by_map[on[0]])))
            out[npc] = min(boss_spawns[on[0]], key=lambda kp: math.dist(middle, kp[1]))[0]
    return out


def mob_record(row, key, spawns, tame):
    fields = [row["Name"], str(int_(row, "MinLevel")), str(int_(row, "MaxLevel")), str(int_(row, "Rank")), key,
              str(int_(row, "DisplayId1")), str(spawns), str(int_(row, "CreatureType")),
              str(int_(row, "Family")) if tame else ""]
    while fields and fields[-1] == "":
        fields.pop()
    return "|".join(fields)


def tame_spells(snap, npcs):
    """{npc: "spell,..."} of the tameable beasts among npcs."""
    data = {int_(r, "ID"): r for r in snap.rows("client.CreatureSpellData")}
    out = {}
    for npc, row in snap.by_key("creature_template", "Entry").items():
        if npc in npcs and tameable(row) and int_(row, "PetSpellDataId") in data:
            spells = [str(int_(data[int_(row, "PetSpellDataId")], "Spells_%d" % i)) for i in range(4)]
            spells = [s for s in spells if s != "0"]
            if spells:
                out[npc] = ",".join(spells)
    return out


# ----------------------------------------------------------------------
# LD.objects
# ----------------------------------------------------------------------
def select_objects(snap, tables, quests):
    templates = snap.by_key("gameobject_template")
    guids, _maps = object_guids(snap)
    spawned = {obj for obj, gs in guids.items() if gs}
    chosen = set(quests.objects) | best_sources(chest_droppers(snap, tables, spawned), quests.required)
    return {obj for obj in chosen if obj in templates}


# ----------------------------------------------------------------------
# The file
# ----------------------------------------------------------------------
def _block(head, name, entries):
    return [head, "LD.%s = {" % name] + ["[%d]=%s," % (k, common.lua_string(v)) for k, v in entries] + ["}"]


def generate(snap, data, overrides_path=None):
    tables = loot.Loot(snap)
    quests = Quests(data)
    guids, maps = spawn_guids(snap)
    templates = snap.by_key("creature_template", "Entry")
    counts = overrides(overrides_path)
    npcs = select_mobs(snap, data, tables, quests, guids)
    keys = instance_keys(snap, data, guids, maps, npcs)
    counts = {npc: o.count for npc, o in counts.items()}
    mobs = [(npc, mob_record(templates[npc], keys[npc], counts.get(npc, len(guids.get(npc, ()))),
                             tameable(templates[npc]))) for npc in sorted(npcs)]
    rule = LootRule(snap, data, tables)
    objects = select_objects(snap, tables, quests)
    otemplates = snap.by_key("gameobject_template")
    loot_ids = chests(snap)
    object_loot = []
    for obj in sorted(objects):
        entries = rule.object_entry(obj, loot_ids.get(obj))
        if entries:
            object_loot.append((obj, loot_text(entries)))
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end"]
    lines += _block(MOBS_HEAD, "mobs", mobs)
    lines += _block(TAME_HEAD, "tameSpells", sorted(tame_spells(snap, npcs).items()))
    lines += loot_section(snap, data, npcs, rule)
    lines += _block(OBJECTS_HEAD, "objects",
                    [(obj, "%s|%d" % (otemplates[obj]["name"], int_(otemplates[obj], "type"))) for obj in sorted(objects)])
    lines += _block(OBJECT_LOOT_HEAD, "objectLoot", object_loot)
    lines.append("")
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """An override for a creature LD.mobs does not list, or one whose
    premise no longer holds (the snapshot has another spawn count than the
    override was made for); and loot rows whose condition is neither
    clearly an event drop nor clearly not one (gen/loot.py)."""
    listed = set(luaread.assignment(data(OUTPUTS[0]), "mobs"))
    guids, _maps = spawn_guids(snap)
    out = []
    for npc, o in sorted(overrides(overrides_path).items()):
        have = len(guids.get(npc, ()))
        if npc not in listed:
            out.append("overrides/creatures.json: creature %d has a spawnCount but is not in LD.mobs" % npc)
        if have != o.snapshot:
            out.append("overrides/creatures.json: creature %d: the override (spawnCount %d) was made for %d spawns "
                       "in classic-db, the snapshot has %d; %s" % (
                           npc, o.count, o.snapshot, have,
                           "the override is no longer needed" if have == o.count else
                           "check the override and set snapshotCount"))
    return out + loot.condition_warnings(snap)
