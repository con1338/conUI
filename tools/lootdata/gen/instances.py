"""EldoUI_LootData/Instances.lua: the dungeons and raids with their bosses,
what bosses and trash drop, what the door asks for and their quests.

  LD.instances     key = {name, map, kind, min, max, size, status, aliases,
                   parent?, area?, phase?, access? = {level, items?, quests?},
                   bosses = {{npc, also?, object?, rare?, loot}}, trash, quests}
  LD.instanceOrder the keys in the order the addon lists them
  LD.groups        key = {name, aliases, wings, quests} (Scarlet Monastery,
                   Dire Maul, Stratholme, Blackrock Spire: one map, several
                   wings)

Ours (overrides/instances.json): name, map, kind, levels, size, status,
aliases, parent, area, phase, the bosses in their order with also (more
creatures of one encounter), object (the chest it leaves) and rare,
instanceOrder, the groups, and the quests the zone rule below does not put
there. Nothing in classic-db orders the bosses this way (the client's
DungeonEncounter order differs) or names the wings.

From the snapshot:

  access   areatrigger_teleport: every trigger into the instance's map, the
           highest required_level, every required_item, required_item2 and
           required_quest_done (Molten Core's quest comes from its window
           entrance, 3528); left out without a trigger.
  loot     of a boss: the LD.loot entry (creatures.LootRule) of its npc and
           of each also, and the LD.objectLoot entry of its object; an item
           in several of them takes the best chance (the first of them at a
           tie). Sorted like LD.loot: rounded chance down, then item.
  trash    "item:chance:npc": for each item, the creature of the instance
           that is no boss (npc or also of any instance) and drops it with
           the best chance (LootRule, exact; the lower id at a tie). The
           creatures of an instance: those with a spawn on its map; on a
           map several instances share (the wings), the instance whose
           bosses are nearest: for each wing the sum over the creature's
           spawns there of the distance (3D) to the nearest spawn of a boss
           (npc or also) of the wing, the smallest sum (the first wing in
           instanceOrder at a tie). That gives 183 of the 184 creatures of
           LD.mobs on those maps; overrides/instances.json trashWing names
           the other (Rage Talon Fire Tongue, 4 spawns nearer to each wing).
           A creature with spawns on two instance maps counts for none (the
           critters); with an LD.loot entry that is a warning.
  quests   "questID,..." sorted by QuestLevel, then id. Which quests: a
           quest whose ZoneOrSort is an area of the instance (area), unless
           the area belongs to several wings of a group: then the group
           gets it. On top of that the quests overrides/instances.json
           lists for an instance or group (from other zones, or a zone quest
           of a wing); a quest listed there goes only there. 476 of the 705
           quests come from the zone rule; for the other 229 no rule was
           found (README, "Bekannte Eigenheiten").

The LootRule needs what LD.quests names (required, provided and
quest-starting items) and the world drops, before quests and world run:
quests.Selection on the quest lists made here (with the event quests from
gen/events.py and Attunements.lua) and world.world_drops() on the snapshot
(world reuses it). So this generator reads Attunements.lua only and comes
after attunements and before quests, world and creatures (they read
Instances.lua).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import math
import os
import weakref

from . import common, creatures, loot, overrides as overrides_, quests, world

NAME = "instances"
OUTPUTS = ["Instances.lua"]
TABLES = (["areatrigger_teleport", "instance_template", "instance_encounters", "quest_template",
           "gameobject_template"] + creatures.TABLES + quests.TABLES)
OVERRIDES = os.path.join(overrides_.FOLDER, "instances.json")

BOSS_RANK = 3  # creature_template.Rank: a boss

INSTANCES_HEAD = ("-- key = {name, map, kind, min, max, size, status, aliases, parent?, area?, phase?, access? = "
                  "{level, items?, quests?} (what the door asks, areatrigger_teleport), bosses = {{npc, also?, "
                  "object?, rare?, loot = \"itemID:chance,...\"}}, trash = \"itemID:chance:npcID,...\", quests = "
                  "\"questID,...\"}")
GROUPS_HEAD = ('-- wing groups: key = {name, aliases, wings = {instanceKey,...}, quests = "questID,..." (quests not '
               'tied to one wing)}')

int_ = common.int_


# ----------------------------------------------------------------------
# overrides/instances.json
# ----------------------------------------------------------------------
def load_overrides(path=None):
    """overrides/instances.json, checked (OverrideError): instanceOrder names
    every instance once; a group's wings are instances whose parent is the
    group, a parent is a group; aliases are unique among the instances and
    among the groups; a quest is listed once; an area belongs to one
    instance or to wings of one group; trashWing names an instance."""
    path = path or OVERRIDES
    name = "overrides/" + os.path.basename(path)
    raw = overrides_.load(path, overrides_.INSTANCES)
    insts, groups, order = raw["instances"], raw["groups"], raw["instanceOrder"]

    def fail(text):
        raise common.OverrideError("%s: %s" % (name, text))
    if sorted(order) != sorted(insts) or len(set(order)) != len(order):
        fail("instanceOrder must name every instance once")
    for key, group in sorted(groups.items()):
        if key in insts:
            fail("groups.%s: an instance has that key too" % key)
        for wing in group["wings"]:
            if insts.get(wing, {}).get("parent") != key:
                fail("groups.%s.wings: %r is no instance with parent %r" % (key, wing, key))
    for key, inst in sorted(insts.items()):
        if "parent" in inst and key not in groups.get(inst["parent"], {}).get("wings", []):
            fail("instances.%s.parent: %r is no group with this wing" % (key, inst["parent"]))
    for kind, table in (("instances", insts), ("groups", groups)):
        seen = {}
        for key, entry in sorted(table.items()):
            for alias in entry["aliases"]:
                if alias in seen:
                    fail("%s: alias %r of %s is also one of %s" % (kind, alias, key, seen[alias]))
                seen[alias] = key
    listed = {}
    for key, entry in sorted(list(insts.items()) + list(groups.items())):
        for quest in entry["quests"]:
            if quest in listed:
                fail("quest %d is listed for %s and %s" % (quest, listed[quest], key))
            listed[quest] = key
    for area, keys in sorted(area_keys(raw).items()):
        if len(keys) > 1 and len({insts[k].get("parent") for k in keys} - {None}) != 1:
            fail("area %d belongs to %s, which are not wings of one group" % (area, ", ".join(sorted(keys))))
    for npc, entry in sorted(raw["trashWing"].items()):
        if entry["instance"] not in insts:
            fail("trashWing.%s: %r is not an instance" % (npc, entry["instance"]))
    raw["trashWing"] = {int(k): v["instance"] for k, v in raw["trashWing"].items()}
    return raw


def area_keys(raw):
    out = {}
    for key, inst in raw["instances"].items():
        for area in inst["area"]:
            out.setdefault(area, set()).add(key)
    return out


# ----------------------------------------------------------------------
# access
# ----------------------------------------------------------------------
_ACCESS = weakref.WeakKeyDictionary()


def access(snap):
    """{map: {"level": n, "items": [...], "quests": [...]}} of
    areatrigger_teleport (module docstring); once per snapshot."""
    if snap not in _ACCESS:
        out = {}
        for row in snap.rows("areatrigger_teleport"):
            entry = out.setdefault(int_(row, "target_map"), {"level": 0})
            entry["level"] = max(entry["level"], int_(row, "required_level"))
            for column, key in (("required_item", "items"), ("required_item2", "items"),
                                ("required_quest_done", "quests")):
                if int_(row, column):
                    entry.setdefault(key, set()).add(int_(row, column))
        _ACCESS[snap] = {m: {k: sorted(v) if isinstance(v, set) else v for k, v in e.items()}
                         for m, e in out.items()}
    return _ACCESS[snap]


# ----------------------------------------------------------------------
# quests
# ----------------------------------------------------------------------
def quest_lists(rows, raw):
    """{instance or group key: [quest]} (module docstring), sorted."""
    insts, groups = raw["instances"], raw["groups"]
    hand = {q: key for key, entry in list(insts.items()) + list(groups.items()) for q in entry["quests"]}
    by_area = area_keys(raw)
    out = {key: [] for key in list(insts) + list(groups)}
    for quest, row in rows.items():
        key = hand.get(quest) or zone_key(by_area.get(int_(row, "ZoneOrSort"), ()), insts)
        if key:
            out[key].append(quest)
    for key in out:
        out[key] = sorted((q for q in out[key] if q in rows), key=lambda q: (int_(rows[q], "QuestLevel"), q))
    return out


def zone_key(keys, insts):
    """The instance an area belongs to, or the group of its wings."""
    if len(keys) == 1:
        return next(iter(keys))
    if keys:
        return insts[next(iter(keys))]["parent"]
    return None


def zone_quests(rows, raw):
    """{quest: key} the zone rule alone gives."""
    by_area = area_keys(raw)
    out = {}
    for quest, row in rows.items():
        key = zone_key(by_area.get(int_(row, "ZoneOrSort"), ()), raw["instances"])
        if key:
            out[quest] = key
    return out


# ----------------------------------------------------------------------
# Wings and trash
# ----------------------------------------------------------------------
def bosses_of(inst):
    """The npc and also creatures of an instance's bosses."""
    return [npc for boss in inst["bosses"] for npc in [boss["npc"]] + boss.get("also", [])]


def instance_of(raw, guids, maps, pos):
    """{npc: key} for every creature with a spawn on an instance map (wings
    by the distance rule, trashWing first) and the creatures with spawns on
    two instance maps."""
    insts, order = raw["instances"], raw["instanceOrder"]
    by_map = {}
    for key in order:
        by_map.setdefault(insts[key]["map"], []).append(key)
    boss_spawns = {}  # map -> {key: [(x, y, z)]}
    for key in order:
        for npc in bosses_of(insts[key]):
            for guid in sorted(guids.get(npc, ())):
                boss_spawns.setdefault(maps[guid], {}).setdefault(key, []).append(pos[guid])
    out, two = {}, set()
    for npc, spawns in sorted(guids.items()):
        on = sorted({maps[g] for g in spawns} & set(by_map))
        if len(on) > 1:
            two.add(npc)
            continue
        if not on:
            continue
        keys = by_map[on[0]]
        if npc in raw["trashWing"]:
            out[npc] = raw["trashWing"][npc]
        elif len(keys) == 1:
            out[npc] = keys[0]
        else:
            points = [pos[g] for g in sorted(spawns) if maps[g] == on[0]]
            near = boss_spawns.get(on[0], {})
            missing = [k for k in keys if k not in near]
            if missing:
                raise common.InputError("map %d: no boss of %s has a spawn there; the wing of a creature needs one "
                                        "(overrides/instances.json)" % (on[0], ", ".join(missing)))
            out[npc] = min(keys, key=lambda k: sum(min(math.dist(p, b) for b in near[k]) for p in points))
    return out, two


def wing_by_rule(raw, guids, maps, pos):
    """instance_of() without trashWing (warnings: is an override still needed?)."""
    return instance_of(dict(raw, trashWing={}), guids, maps, pos)[0]


def best(entries):
    """{item: (Chance, source)} of [(source, [(item, Chance)])]: the best
    chance per item, the first source at a tie."""
    out = {}
    for source, pairs in entries:
        for item, chance in pairs:
            if item not in out or chance.p > out[item][0].p:
                out[item] = (chance, source)
    return out


def ordered(found):
    """[(item, (Chance, source))] sorted like LD.loot."""
    return sorted(found.items(), key=lambda kv: (-loot.round_percent(kv[1][0]), kv[0]))


# ----------------------------------------------------------------------
# The whole
# ----------------------------------------------------------------------
class Instances:
    """What the file needs, worked out once per run (generate and warnings)."""

    def __init__(self, snap, data, overrides_path=None):
        self.raw = load_overrides(overrides_path)
        self.rows = snap.by_key("quest_template")
        self.quests = quest_lists(self.rows, self.raw)
        keys = {q: key for key, qs in self.quests.items() for q in qs}
        selection = quests.Selection(snap, data, keys=keys)
        all_bosses = {npc for inst in self.raw["instances"].values() for npc in bosses_of(inst)}
        self.tables = loot.Loot(snap)
        self.rule = creatures.LootRule(snap, data, self.tables, world_drops=world.world_drops(snap),
                                       named=quests.named_items(selection, data), bosses=all_bosses)
        self.all_bosses = all_bosses
        self.guids, self.maps = creatures.spawn_guids(snap)
        self.pos = creatures.positions(snap)
        self.templates = snap.by_key("creature_template", "Entry")
        self.where, self.two_maps = instance_of(self.raw, self.guids, self.maps, self.pos)
        self.chests = creatures.chests(snap)
        self.access = access(snap)

    def boss_loot(self, boss):
        entries = [(npc, self.rule.entry(npc)) for npc in [boss["npc"]] + boss.get("also", [])
                   if npc in self.templates]
        if "object" in boss:
            entries.append((boss["object"], self.rule.object_entry(boss["object"], self.chests.get(boss["object"]))))
        return ",".join("%d:%s" % (item, loot.format_chance(c)) for item, (c, _s) in ordered(best(entries)))

    def trash(self, key):
        npcs = sorted(n for n, k in self.where.items() if k == key and n not in self.all_bosses and n in self.templates)
        found = best((npc, self.rule.entry(npc)) for npc in npcs)
        return ",".join("%d:%s:%d" % (item, loot.format_chance(c), npc) for item, (c, npc) in ordered(found))

    def record(self, key):
        inst = self.raw["instances"][key]
        out = {k: inst[k] for k in ("name", "map", "kind", "min", "max", "size", "status", "aliases")}
        out.update({k: inst[k] for k in ("parent", "phase") if k in inst})
        if inst["area"]:
            out["area"] = inst["area"]
        if inst["map"] in self.access:
            out["access"] = self.access[inst["map"]]
        bosses = []
        for boss in inst["bosses"]:
            entry = {k: boss[k] for k in ("npc", "also", "object", "rare") if k in boss}
            entry["loot"] = self.boss_loot(boss)
            bosses.append(entry)
        out["bosses"] = bosses
        out["trash"] = self.trash(key)
        out["quests"] = ",".join(str(q) for q in self.quests[key])
        return out


_MADE = weakref.WeakKeyDictionary()  # snapshot -> (overrides path, its text, data, Instances)


def made_for(snap, data, overrides_path=None):
    """Instances for this run, worked out once: generate and warnings share
    it while the snapshot, the data reader and the override file stay the
    same."""
    path = overrides_path or OVERRIDES
    try:
        with open(path, encoding="utf-8") as fh:
            text = fh.read()
    except OSError:
        text = None  # load_overrides() names the error
    last = _MADE.get(snap)
    if last is None or last[0] != path or last[1] != text or last[2] is not data:
        last = (path, text, data, Instances(snap, data, overrides_path))
        _MADE[snap] = last
    return last[3]


def generate(snap, data, overrides_path=None):
    made = made_for(snap, data, overrides_path)
    raw = made.raw
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end",
             INSTANCES_HEAD, "LD.instances = {"]
    lines += ["%s=%s," % (common.lua_key(key), common.lua_value(made.record(key))) for key in sorted(raw["instances"])]
    lines += ["}", common.lua_assign("instanceOrder", raw["instanceOrder"]), GROUPS_HEAD, "LD.groups = {"]
    for key, group in sorted(raw["groups"].items()):
        record = {"name": group["name"], "aliases": group["aliases"], "wings": group["wings"],
                  "quests": ",".join(str(q) for q in made.quests[key])}
        lines.append("%s=%s," % (common.lua_key(key), common.lua_value(record)))
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """Hand data that no longer fits the snapshot: a map without
    instance_template row, a boss npc or object that does not exist, a boss
    (Rank 3 or an encounter credit of instance_encounters) with loot on an
    instance map that no instance names, a listed quest that does not exist
    or that the zone rule already puts there, a trashWing the rule no longer
    needs, a creature with loot on two instance maps."""
    made = made_for(snap, data, overrides_path)
    raw = made.raw
    out = []
    where = "overrides/instances.json"
    maps = {int_(r, "map") for r in snap.rows("instance_template")}
    objects = snap.by_key("gameobject_template")
    for key, inst in sorted(raw["instances"].items()):
        if inst["map"] not in maps:
            out.append("%s: instances.%s: map %d is not in instance_template" % (where, key, inst["map"]))
        for boss in inst["bosses"]:
            out += ["%s: instances.%s: boss %d is not in creature_template" % (where, key, npc)
                    for npc in [boss["npc"]] + boss.get("also", []) if npc not in made.templates]
            if "object" in boss and boss["object"] not in objects:
                out.append("%s: instances.%s: object %d is not in gameobject_template" % (where, key, boss["object"]))
    credits = {int_(r, "creditEntry") for r in snap.rows("instance_encounters") if int_(r, "creditType") == 0}
    for npc, key in sorted(made.where.items()):
        row = made.templates.get(npc)
        if (row is not None and npc not in made.all_bosses and (int_(row, "Rank") == BOSS_RANK or npc in credits)
                and made.rule.entry(npc)):
            out.append("%s: creature %d (%s) on the map of %s is a boss with loot that no instance names"
                       % (where, npc, row["Name"], key))
    zone = zone_quests(made.rows, raw)
    for key, entry in sorted(list(raw["instances"].items()) + list(raw["groups"].items())):
        for quest in entry["quests"]:
            if quest not in made.rows:
                out.append("%s: %s: quest %d is not in quest_template" % (where, key, quest))
            elif zone.get(quest) == key:
                out.append("%s: %s: quest %d is there by the zone rule; the entry is no longer needed"
                           % (where, key, quest))
    ruled = wing_by_rule(raw, made.guids, made.maps, made.pos)
    for npc, key in sorted(raw["trashWing"].items()):
        if npc not in ruled:
            out.append("%s: trashWing.%d: the creature has no spawn on an instance map" % (where, npc))
        elif ruled[npc] == key:
            out.append("%s: trashWing.%d: the rule gives %s too; the override is no longer needed" % (where, npc, key))
    for npc in sorted(made.two_maps):
        if npc in made.templates and made.rule.entry(npc):
            out.append("%s: creature %d has spawns on two instance maps and loot; its trash counts for none"
                       % (where, npc))
    return out
