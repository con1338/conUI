"""EldoUI_LootData/Spawns.lua: where the creatures and objects of
Creatures.lua stand, folded into camps.

  LD.spawns        npcID    = "map|x,y,z,count;..."
  LD.objectSpawns  objectID = "map|x,y,z,count;..."

World coordinates in yards, up to 3 camps, the largest first; the rule is
gen/camps.py. It gives all 4 613 entries of EldoUI's LD.spawns (two by the
named exceptions below) and all 649 of LD.objectSpawns.

Which ids: every creature of LD.mobs and every object of LD.objects
(Creatures.lua) that has a spawn (creatures.spawn_guids, object_guids: the
same spawns as spawnCount), by id. On a tie between maps (camps.pick_map)
a creature prefers the map of its instance (instanceKey of LD.mobs, its
map in LD.instances): General Rajaxx (15341) has one spawn in Silithus and
one in Ahn'Qiraj and stands in Ahn'Qiraj (the only tie with an instance at
ec4f596; the 17 other ties take map 0, the lowest).

overrides/spawns.json (schema in gen/overrides.py) holds the named
exception spawnsOf {npc: {npc, why}}: a creature without a spawn of its own
gets the spawns of another (Balnazzar 10813: Grand Crusader Dathrohan 10812
turns into him, as spawnCount in overrides/creatures.json). warnings()
names one that is no longer needed (the creature has spawns of its own, is
not in LD.mobs) or no longer works (the other has no spawn).

Inputs from other files (data(path)): Creatures.lua (LD.mobs, LD.objects)
and Instances.lua (the map of each instance). creatures comes before this
one; no file reads Spawns.lua (gen/routes.py clusters the snapshot's spawns itself).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import os

from . import camps, common, creatures, luaread, overrides as overrides_

NAME = "spawns"
OUTPUTS = ["Spawns.lua"]
TABLES = ["creature", "creature_spawn_entry", "spawn_group", "spawn_group_entry", "spawn_group_spawn",
          "gameobject", "gameobject_spawn_entry"]
OVERRIDES = os.path.join(overrides_.FOLDER, "spawns.json")

SPAWNS_HEAD = '-- npcID = "map|x,y,z,count;..." (world coordinates in yards, up to 3 camps, largest first)'
OBJECTS_HEAD = '-- objectID = "map|x,y,z,count;..."'
INSTANCE_KEY = 4  # field of LD.mobs


def load_overrides(path=None):
    """{npc: (other npc, why)} of overrides/spawns.json (spawnsOf)."""
    raw = overrides_.load(path or OVERRIDES, overrides_.SPAWNS)
    return {int(k): (v["npc"], v["why"]) for k, v in raw["spawnsOf"].items()}


def instance_maps(data):
    """{instanceKey: map} of LD.instances."""
    return {key: inst["map"] for key, inst in luaread.assignment(data("Instances.lua"), "instances").items()}


def creature_spawns(snap, data, overrides_path=None):
    """{npc: "map|camps"} for LD.mobs."""
    mobs = luaread.assignment(data("Creatures.lua"), "mobs")
    maps = instance_maps(data)
    guids, _maps = creatures.spawn_guids(snap)
    borrowed = load_overrides(overrides_path)
    where = camps.positions(snap, "creature")
    out = {}
    for npc in sorted(mobs):
        own = guids.get(npc)
        if not own and npc in borrowed:
            own = guids.get(borrowed[npc][0])
        if not own:
            continue
        key = mobs[npc].split("|")[INSTANCE_KEY]
        out[npc] = camps.text(own, where, maps.get(key))
    return out


def object_spawns(snap, data):
    """{object: "map|camps"} for LD.objects."""
    objects = luaread.assignment(data("Creatures.lua"), "objects")
    guids, _maps = creatures.object_guids(snap)
    where = camps.positions(snap, "gameobject")
    return {obj: camps.text(guids[obj], where) for obj in sorted(objects) if guids.get(obj)}


def _block(name, entries):
    lines = ["LD.%s = {" % name]
    lines += ["[%d]=%s," % (key, common.lua_string(value)) for key, value in sorted(entries.items())]
    return lines + ["}"]


def generate(snap, data, overrides_path=None):
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end", SPAWNS_HEAD]
    lines += _block("spawns", creature_spawns(snap, data, overrides_path))
    lines += [OBJECTS_HEAD] + _block("objectSpawns", object_spawns(snap, data)) + [""]
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """A spawnsOf override that is no longer needed or no longer works."""
    mobs = luaread.assignment(data("Creatures.lua"), "mobs")
    guids, _maps = creatures.spawn_guids(snap)
    out = []
    for npc, (other, _why) in sorted(load_overrides(overrides_path).items()):
        where = "overrides/spawns.json: spawnsOf: creature %d" % npc
        if npc not in mobs:
            out.append("%s is not in LD.mobs; the override is no longer needed" % where)
        elif guids.get(npc):
            out.append("%s has %d spawns of its own now; the override is no longer needed" % (where, len(guids[npc])))
        elif not guids.get(other):
            out.append("%s: creature %d has no spawn to lend" % (where, other))
    return out
