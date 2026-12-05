"""EldoUI_LootData/Gold.lua: what a kill is worth and how fast a camp can be
farmed, for the gold farm guide (tools/goldguide/BAUPLAN.md, package 1).

  LD.goldFormat = 1
  LD.goldMobs    npc  = "minLevel:maxLevel:rank|coins|map:x:y:spawns:respawn:walk|sides|drops"
  LD.goldRefs    ref  = "drops"
  LD.goldItems   item = "sell:quality:itemLevel:kind:bound"
  LD.goldNames   npc  = "name"                    (only creatures LD.mobs lacks)
  LD.goldSpawns  npc  = "map|x,y,z,count;..."     (only creatures LD.spawns lacks)

Which creatures (SELECTION): every creature with a spawn (creatures.spawn_guids)
that one side can attack and that gives something: rank 0 (normal) or 1
(elite); no NpcFlags (vendors, quest givers, trainers ...); not a critter
(CreatureType 8); not unattackable or unselectable (UnitFlags 0x2, 0x100,
0x2000000); not a member of the Alliance or the Horde (FactionTemplate
FactionGroup & 6: guards, towns); not friendly to both sides; and with coins
(MaxLootGold) or at least one drop that counts (below). Rares and bosses
(rank 2, 3, 4) never rank: one spawn, long and often random respawns.

minLevel, maxLevel, rank: creature_template. coins: the mean of MinLootGold
and MaxLootGold in copper (the server rolls evenly between them).

The camp (the time model of the guide, BAUPLAN 1.2): the open world counts
when at least half of the creature's spawns are on map 0 or 1; then only
those spawns, else all of them. Of these, the spawns on the map with the most
(camps.pick_map) form camps by the rule of Spawns.lua (camps.kmeans, merge);
the camp is the largest (the first of the largest in camp order). map, x, y:
its map and centre (whole yards); spawns: how many it has; respawn: the mean
of (spawntimesecsmin + spawntimesecsmax) / 2 over them, whole seconds; walk:
the mean distance (whole yards, in the plane) from each spawn to the nearest
other one of the camp, 0 for a camp of one.

sides: how a player of the Horde, then of the Alliance sees the creature,
one letter each: h hostile, n neutral (yellow, can be attacked), f friendly.
The client's rule with the table FactionTemplate (snapshot client table,
Classic Era): hostile when the player template's faction (Horde: template 2,
Alliance: template 1) is among Enemies or its FactionGroup in EnemyGroup;
friendly when among Friend or in FriendGroup; else neutral. Reputation can
change this in the game.

drops: comma-separated, each "<what>:<numbers>", the expected amount per
kill (not the chance of at least one: gold counts every copy):

  <item>:<ev>                 an item, ev copies per kill (or per roll of
                              the reference table it is in)
  r<ref>:<times>              reference table <ref>, rolled <times> per kill
                              in the mean (chance x maxcount)
  q<quality><kind><band>:<ev>:<copper>
                              a lump of items: ev copies per kill, worth
                              <copper> at the vendor; kind a armor, w weapon,
                              o other (capital A W O when bound on pickup or
                              a quest item); band the disenchant band of the
                              item level (BANDS; 0 for anything that cannot
                              be disenchanted)

Expected amount: group 0: chance x mean count ((max(1, mincount) +
max(1, maxcount)) / 2). Group n > 0: one row per roll; a row with a chance of
its own keeps it, the rows with chance 0 share what is left of 100 (as rule 2
of gen/loot.py: the own chances counted with their sign dropped). A reference
row with chance p and maxcount n: p x max(1, n) rolls of the table. A quest
drop (negative chance) and a row that needs a game event or holiday
(loot.Conditions.is_event) count nothing. A table already being walked (a
loop) adds nothing.

Which drops are single and which lumped: in a creature's own table an item
with ev >= SINGLE (0.1 % per kill) is single, anything below goes into the
lump of its kind. A reference table outside 60000-60999 lists its items
singly; a world drop table (60000-60999, loot.WORLD_REFS) is lumps only.
Left out: an item worth nothing (sell price 0 and no disenchant) and the
items of overrides/gold.json notOnForever (named, with the reason).

goldItems: every item a drop names singly or that sits in a lump (so the
addon can work out the auction factor of a lump from your scan, and later
skinning or fishing loot can name its items too). sell: SellPrice in copper;
quality, itemLevel; kind a armor (class 4), w weapon (class 2), o other;
bound 1 when bonding is 1 (on pickup) or 4 (quest item), else 0.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import math
import os

from . import camps, common, creatures, loot, luaread, overrides as overrides_

NAME = "gold"
OUTPUTS = ["Gold.lua"]
TABLES = ["creature_template", "creature", "creature_loot_template", "reference_loot_template", "conditions",
          "item_template", "client.FactionTemplate", "de.locales_creature", "creature_spawn_entry", "spawn_group",
          "spawn_group_entry", "spawn_group_spawn"]
OVERRIDES = os.path.join(overrides_.FOLDER, "gold.json")
FORMAT = 1

SINGLE = 0.001                # expected copies per kill from which an item of a creature's own table is single
OPEN_WORLD = (0, 1)           # Eastern Kingdoms, Kalimdor
RANKS = (0, 1)                # normal, elite
CRITTER = 8                   # CreatureType
NOT_ATTACKABLE = 0x2 | 0x100 | 0x2000000   # UNIT_FLAG_NON_ATTACKABLE, _IMMUNE_TO_PLAYER, _NOT_SELECTABLE
PLAYER_SIDE = 2 | 4           # FactionGroup: Alliance, Horde
HORDE, ALLIANCE = 2, 1        # FactionTemplate of a Horde (orc) and an Alliance (human) player
ARMOR, WEAPON = 4, 2          # item class
# Upper item level of each disenchant band: the bands of EldoUI/Modules/Auction.lua (UNCOMMON, RARE, EPIC) and
# of Forever's ItemDisenchantLoot (epic armor and weapons from item level 40) all end on one of these.
BANDS = (15, 20, 25, 30, 35, 39, 40, 45, 50, 55, 60, 65, 80)
NO_BAND = 0

int_ = common.int_


def number(value):
    """A number as Gold.lua writes it: 4 significant digits, no leading 0
    before the point (.27), integers without a point."""
    if value == int(value) and abs(value) < 1e9:
        return str(int(value))
    text = "%.4g" % value
    if "e" in text:
        mantissa, exp = text.split("e")
        text = "%se%d" % (mantissa, int(exp))
    if text.startswith("0."):
        text = text[1:]
    elif text.startswith("-0."):
        text = "-" + text[2:]
    return text


def band(level):
    """The disenchant band of an item level (BANDS), NO_BAND below 5 or above them all."""
    if level < 5:
        return NO_BAND
    for top in BANDS:
        if level <= top:
            return top
    return NO_BAND


def item_kind(row):
    """("a" | "w" | "o", bound) of an item_template row."""
    cls = int_(row, "class")
    kind = "a" if cls == ARMOR else "w" if cls == WEAPON else "o"
    return kind, int_(row, "bonding") in (1, 4)


def disenchantable(row):
    kind, _bound = item_kind(row)
    return kind != "o" and 2 <= int_(row, "Quality") <= 4 and band(int_(row, "ItemLevel")) != NO_BAND


def lump_key(row):
    """q<quality><kind><band> of an item: the lump it joins."""
    quality = int_(row, "Quality")
    kind, bound = item_kind(row)
    if not disenchantable(row):
        kind, level_band = "o", NO_BAND
    else:
        level_band = band(int_(row, "ItemLevel"))
    return "q%d%s%d" % (quality, kind.upper() if bound else kind, level_band)


# ----------------------------------------------------------------------
# Factions
# ----------------------------------------------------------------------
class Factions:
    """sides(template) -> "hh"/"nf"/... (Horde, Alliance) or None for a
    member of a player faction."""

    def __init__(self, snap):
        self.rows = {int_(r, "ID"): {k: int_(r, k) for k in r} for r in snap.rows("client.FactionTemplate")}
        for player in (HORDE, ALLIANCE):
            if player not in self.rows:
                raise common.InputError("client.FactionTemplate has no player template %d" % player)

    def known(self, template):
        return template in self.rows

    def reaction(self, template, player):
        t, me = self.rows[template], self.rows[player]
        enemies = {t["Enemies_%d" % i] for i in range(8)} - {0}
        friends = {t["Friend_%d" % i] for i in range(8)} - {0}
        if me["Faction"] in enemies or t["EnemyGroup"] & me["FactionGroup"]:
            return "h"
        if me["Faction"] in friends or t["FriendGroup"] & me["FactionGroup"]:
            return "f"
        return "n"

    def sides(self, template):
        t = self.rows.get(template)
        if t is None or t["FactionGroup"] & PLAYER_SIDE:
            return None
        return self.reaction(template, HORDE) + self.reaction(template, ALLIANCE)


# ----------------------------------------------------------------------
# Expected drops
# ----------------------------------------------------------------------
class Drops:
    """The expected amount per kill of the loot tables, unflattened:
    table(kind, entry) -> ({item: ev}, {ref: times}) of its own rows."""

    def __init__(self, snap, skip=()):
        self.tables = {"creature": loot._rows_by_entry(snap, "creature_loot_template"),
                       "reference": loot._rows_by_entry(snap, "reference_loot_template")}
        self.conditions = loot.Conditions(snap)
        self.skip = set(skip)
        self._cache = {}

    def table(self, kind, entry):
        key = (kind, entry)
        if key not in self._cache:
            self._cache[key] = self._walk(self.tables[kind].get(entry, []))
        return self._cache[key]

    def _walk(self, rows):
        items, refs = {}, {}
        groups = {}
        for row in rows:
            groups.setdefault(int_(row, "groupid"), []).append(row)
        for group in sorted(groups):
            rows_ = groups[group]
            share = 0.0
            if group:
                own = sum(abs(float(r["ChanceOrQuestChance"])) for r in rows_)
                zero = [r for r in rows_ if float(r["ChanceOrQuestChance"]) == 0]
                share = max(0.0, 100 - own) / len(zero) if zero else 0.0
            for row in rows_:
                chance = float(row["ChanceOrQuestChance"])
                if chance < 0:
                    continue  # a quest drop: only on the quest, not for sale
                if chance == 0 and group:
                    chance = share
                if self.conditions.is_event(int_(row, "condition_id")):
                    continue  # only while a game event or holiday is on
                p = chance / 100
                if p <= 0:
                    continue
                low = int_(row, "mincountOrRef")
                if low < 0:
                    refs[-low] = refs.get(-low, 0.0) + p * max(1, int_(row, "maxcount"))
                else:
                    item = int_(row, "item")
                    if item in self.skip:
                        continue
                    count = (max(1, low) + max(1, int_(row, "maxcount"))) / 2
                    items[item] = items.get(item, 0.0) + p * count
        return items, refs

    def value(self, kind, entry, sell, busy=None):
        """Vendor copper per kill (or per roll) of a table, references
        included: a check for the tests and the README's numbers."""
        busy = set() if busy is None else busy
        if (kind, entry) in busy:
            return 0.0
        busy.add((kind, entry))
        items, refs = self.table(kind, entry)
        total = sum(ev * sell.get(item, 0) for item, ev in items.items())
        total += sum(times * self.value("reference", ref, sell, busy) for ref, times in refs.items())
        busy.discard((kind, entry))
        return total


# ----------------------------------------------------------------------
# Camps
# ----------------------------------------------------------------------
def open_world(guids, maps):
    """At least half of the spawns on map 0 or 1."""
    on = sum(1 for g in guids if maps.get(g) in OPEN_WORLD)
    return on > 0 and on * 2 >= len(guids)


def camp(guids, where, respawn, world):
    """(map, x, y, spawns, respawn, walk) of the largest camp, or None."""
    spawns = [(g,) + where[g] for g in sorted(guids) if g in where and (not world or where[g][0] in OPEN_WORLD)]
    if not spawns:
        return None
    on = camps.pick_map([s[1:] for s in spawns])
    points = [s[2:] for s in spawns if s[1] == on]
    ids = [s[0] for s in spawns if s[1] == on]
    groups = camps.merge(camps.kmeans(points, camps.starts(points, min(camps.MAX_CAMPS, len(points)))))
    best = max(groups, key=len)
    n = len(best)
    members = set(map(id, best))
    chosen = [g for g, p in zip(ids, points) if id(p) in members]
    if n > 1:
        walk = sum(min(math.dist(a[:2], b[:2]) for b in best if b is not a) for a in best) / n
    else:
        walk = 0.0
    seconds = sum(respawn[g] for g in chosen) / len(chosen)
    cx, cy = (sum(p[0] for p in best) / n, sum(p[1] for p in best) / n)
    return on, round(cx), round(cy), n, round(seconds), round(walk)


# ----------------------------------------------------------------------
# The file
# ----------------------------------------------------------------------
def load_overrides(path=None):
    """{item: why} of overrides/gold.json (notOnForever)."""
    raw = overrides_.load(path or OVERRIDES, overrides_.GOLD)
    return {int(k): v["why"] for k, v in raw["notOnForever"].items()}


class Gold:
    """Everything Gold.lua holds, worked out once."""

    def __init__(self, snap, data, overrides_path=None):
        self.snap = snap
        self.skip = load_overrides(overrides_path)
        self.items = {int_(r, "entry"): r for r in snap.rows("item_template")}
        self.sell = {i: int_(r, "SellPrice") for i, r in self.items.items()}
        self.factions = Factions(snap)
        self.drops = Drops(snap, self.skip)
        self.templates = {int_(r, "Entry"): r for r in snap.rows("creature_template")}
        self.guids, self.maps = creatures.spawn_guids(snap)
        self.where = camps.positions(snap, "creature")
        self.respawn = {int_(r, "guid"): (int_(r, "spawntimesecsmin") + int_(r, "spawntimesecsmax")) / 2
                        for r in snap.rows("creature")}
        self.mobs, self.refs, self.used = {}, {}, set()
        self.unknown_factions = set()
        self._build()
        self.known_mobs = set(luaread.assignment(data("Creatures.lua"), "mobs"))
        self.known_spawns = set(luaread.assignment(data("Spawns.lua"), "spawns"))

    def counts(self, row):
        """Does an item count at all (worth something at the vendor or as disenchant)?"""
        return row is not None and (int_(row, "SellPrice") > 0 or disenchantable(row))

    def entries(self, items, refs, lump_all, used):
        """The drops text parts of one table; the items it names go into used."""
        parts, lumps = [], {}
        for item in sorted(items):
            row = self.items.get(item)
            if not self.counts(row):
                continue
            ev = items[item]
            used.add(item)
            if lump_all or ev < SINGLE:
                key = lump_key(row)
                had = lumps.get(key, (0.0, 0.0))
                lumps[key] = (had[0] + ev, had[1] + ev * int_(row, "SellPrice"))
            else:
                parts.append("%d:%s" % (item, number(ev)))
        for ref in sorted(refs):
            parts.append("r%d:%s" % (ref, number(refs[ref])))
        for key in sorted(lumps):
            ev, copper = lumps[key]
            parts.append("%s:%s:%s" % (key, number(ev), number(copper)))
        return parts

    def walk_ref(self, ref):
        if ref in self.refs:
            return
        self.refs[ref] = None  # a loop adds nothing more
        items, refs = self.drops.table("reference", ref)
        self.refs[ref] = ",".join(self.entries(items, refs, ref in loot.WORLD_REFS, self.used))
        for inner in sorted(refs):
            self.walk_ref(inner)

    def selected(self, npc, row):
        if int_(row, "Rank") not in RANKS:
            return None
        if int_(row, "NpcFlags") or int_(row, "CreatureType") == CRITTER or int_(row, "UnitFlags") & NOT_ATTACKABLE:
            return None
        if not self.guids.get(npc):
            return None
        template = int_(row, "Faction")
        if not self.factions.known(template):
            self.unknown_factions.add(template)
            return None
        sides = self.factions.sides(template)
        if sides is None or sides == "ff":
            return None
        return sides

    def _build(self):
        for npc in sorted(self.templates):
            row = self.templates[npc]
            sides = self.selected(npc, row)
            if sides is None:
                continue
            loot_id = int_(row, "LootId")
            items, refs = self.drops.table("creature", loot_id) if loot_id else ({}, {})
            used = set()
            parts = self.entries(items, refs, False, used)
            coins = (int_(row, "MinLootGold") + int_(row, "MaxLootGold")) / 2
            if not parts and not coins:
                continue
            guids = self.guids[npc]
            where = camp(guids, self.where, self.respawn, open_world(guids, self.maps))
            if where is None:
                continue
            self.used |= used
            for ref in sorted(refs):
                self.walk_ref(ref)
            self.mobs[npc] = "%d:%d:%d|%s|%s|%s|%s" % (
                int_(row, "MinLevel"), int_(row, "MaxLevel"), int_(row, "Rank"), common.lua_number(coins),
                ":".join(str(v) for v in where), sides, ",".join(parts))

    def item_text(self, item):
        row = self.items[item]
        kind, bound = item_kind(row)
        return "%d:%d:%d:%s:%d" % (int_(row, "SellPrice"), int_(row, "Quality"), int_(row, "ItemLevel"), kind,
                                   1 if bound else 0)

    def names(self):
        return {npc: self.templates[npc]["Name"] for npc in self.mobs if npc not in self.known_mobs}

    def spawns(self):
        out = {}
        for npc in sorted(self.mobs):
            if npc in self.known_spawns:
                continue
            text = camps.text(self.guids[npc], self.where)
            if text:
                out[npc] = text
        return out


_CACHE = {}


def gold(snap, data, overrides_path=None):
    """The Gold of a snapshot (worked out once per run; locale reads it too)."""
    key = (id(snap), overrides_path)
    if key not in _CACHE or _CACHE[key][0] is not snap:
        _CACHE.clear()
        _CACHE[key] = (snap, Gold(snap, data, overrides_path))
    return _CACHE[key][1]


HEADS = {
    "goldMobs": '-- npc = "minLevel:maxLevel:rank|coins|map:x:y:spawns:respawn:walk|sides|drops"; sides: Horde then '
                'Alliance, h hostile, n neutral, f friendly; drops: <item>:<ev>, r<ref>:<times>, '
                'q<quality><kind><band>:<ev>:<copper> (tools/lootdata/gen/gold.py)',
    "goldRefs": '-- ref = "drops" (60000-60999: lumps only)',
    "goldItems": '-- item = "sell:quality:itemLevel:kind:bound"; kind a armor, w weapon, o other; bound 1 on pickup '
                 'or quest item',
    "goldNames": '-- npc = "name" of the creatures LD.mobs does not have',
    "goldSpawns": '-- npc = "map|x,y,z,count;..." of the creatures LD.spawns does not have',
}


def _block(name, entries):
    lines = [HEADS[name], "LD.%s = {" % name]
    lines += ["[%d]=%s," % (key, common.lua_string(value)) for key, value in sorted(entries.items())]
    return lines + ["}"]


def generate(snap, data, overrides_path=None):
    g = gold(snap, data, overrides_path)
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end",
             common.lua_assign("goldFormat", FORMAT)]
    lines += _block("goldMobs", g.mobs)
    lines += _block("goldRefs", {ref: text for ref, text in g.refs.items() if text is not None})
    lines += _block("goldItems", {item: g.item_text(item) for item in g.used})
    lines += _block("goldNames", g.names())
    lines += _block("goldSpawns", g.spawns())
    lines.append("")
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """An override item that no creature drops any more; a creature whose
    faction template the client table lacks."""
    g = gold(snap, data, overrides_path)
    out = []
    droppers = set()
    for kind in ("creature", "reference"):
        for rows in g.drops.tables[kind].values():
            droppers.update(int_(r, "item") for r in rows if int_(r, "mincountOrRef") >= 0)
    for item in sorted(g.skip):
        if item not in droppers:
            out.append("overrides/gold.json: notOnForever: item %d drops nowhere any more; the entry is no longer "
                       "needed" % item)
    for template in sorted(g.unknown_factions):
        out.append("gold: faction template %d is not in client.FactionTemplate; its creatures are left out" % template)
    return out
