"""EldoUI_LootData/Gold.lua: what a kill is worth and how fast a camp can be
farmed, for the gold farm guide (tools/goldguide/BAUPLAN.md, package 1).

  LD.goldFormat = 1
  LD.goldMobs    npc  = "minLevel:maxLevel:rank|coins|map:x:y:spawns:respawn:walk|sides|drops"
  LD.goldRefs    ref  = "drops"
  LD.goldItems   item = "sell:quality:itemLevel:kind:bound"
  LD.goldNames   npc  = "name"                    (only creatures LD.mobs lacks)
  LD.goldSpawns  npc  = "map|x,y,z,count;..."     (only creatures LD.spawns lacks)
  LD.goldLoot    npc  = chance                    (only below 1: the chance a corpse has any loot)
  LD.goldFish    area = "zone|skill|drops"        (fishing: what a catch brings in each area; con-5)
  LD.goldFishItems item = "sell:quality:itemLevel:kind:bound"   (the items only fishing gives)
  LD.goldMine    name = "opens|drops"             (mining: what one open of a vein brings, by its English name; con-8)
  LD.goldMineItems item = "sell:quality:itemLevel:kind:bound"   (the items only veins give)
  LD.goldMineCell = 200 (yards: the cells of goldMineFill)
  LD.goldMineKinds = { name, ... }  (the kinds of goldMineFill by index)
  LD.goldMineFill "map:cx:cy" = "places:held|kind:held,..."  (how often the vein places of a cell hold a vein; con-8)

Which creatures: every creature that lives somewhere in the mean (Presence:
expected copies above 0, so not one that only comes with an event or a quest
wave) that one side can attack and that gives something: rank 0 (normal) or 1
(elite); no NpcFlags (vendors, quest givers, trainers ...); not a critter
(CreatureType 8); not unattackable or unselectable (UnitFlags 0x2, 0x100,
0x2000000); not a member of the Alliance or the Horde (FactionTemplate
FactionGroup & 6: guards, towns); not friendly to both sides; and with coins
(MaxLootGold) or at least one drop that counts (below). Rank 2, 3 and 4
(rares, world bosses, most dungeon bosses) are left out: one spawn, long and
often random respawns; dungeon bosses of rank 1 stay (the guide drops them by
"elites off" or the camp size).

minLevel, maxLevel, rank: creature_template. coins: the mean of MinLootGold
and MaxLootGold in copper (the server rolls evenly between them).

The camp (the time model of the guide, BAUPLAN 1.2): the open world counts
when at least half of the creature's expected copies are on map 0 or 1; then
only those points, else all of them. Of these, the points on the map with
the most (camps.pick_map) form camps by the rule of Spawns.lua (camps.kmeans,
merge); the camp is the one with the most expected copies (the first of them
in camp order). map, x, y: its map and the centre of its points (whole
yards); spawns: the expected copies (two decimals); respawn: their weighted
mean of (spawntimesecsmin + spawntimesecsmax) / 2 (a spawn group's
RespawnOverride first), whole seconds; walk: the mean distance (whole yards,
in the plane: slopes are walked on paths anyway) from each point to the
nearest other one of the camp, 0 for a camp of one. goldSpawns keep the rule
of LD.spawns (every point that can show the creature, for the map).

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
  c<item>:<chance>            the chance of at least one copy per kill, for
                              an item the drops name singly (here or in a
                              reference they roll) whose chance differs from
                              its expected copies (the reader's sum of ev,
                              at most 1) by more than CHANCE_OFF; without it
                              the chance is that ev. A reader of goldFormat 1
                              that does not know the prefix skips it.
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
singly; a world drop table (60000-60999, loot.WORLD_REFS) is lumps only; a reference that gives nothing
is left out with every entry naming it.
Left out: a bound or grey item without a sell price that cannot be
disenchanted (unbound ones stay: the guide counts them with a scan price
only) and the items of overrides/gold.json notOnForever (named, with the
reason).

Chance and goldLoot (BAUPLAN 1.2, "Eichen"): what a player without the quest
sees at a kill, by the core's rules (mangos-classic src/game/Loot/LootMgr.cpp,
LootTemplate::Process and LootGroup::Roll): every group 0 row rolls on its
own; a group n > 0 gives one of its rows, with the shares of the expected
amount above (a row with a chance of its own keeps it, the rows with chance 0
share the rest of 100); a reference row with chance p is rolled maxcount times
when it hits. A quest drop (negative chance) is invisible without the quest
and an event row gives nothing while its event is off, but both still take
their share of a group's roll; an item of overrides/gold.json notOnForever
gives nothing (not on Forever). The chance of an item is 1 minus the product
of its misses over all these ways (world drop tables included). goldLoot: the
chance that a corpse has anything at all (an item through any row, world drop
tables included, or coins: Loot::GenerateMoneyLoot rolls MinLootGold to
MaxLootGold, so coins are sure with MinLootGold > 0 and miss 1 in
MaxLootGold + 1 with MinLootGold 0); written only below 1 (four decimals).
The Farming bar and Mob and Loot Info count a corpse only through its loot
window, which a corpse without loot does not fill.

goldItems: every item a drop names singly or that sits in a lump (so the
addon can work out the auction factor of a lump from your scan, and later
skinning or fishing loot can name its items too). sell: SellPrice in copper;
quality, itemLevel; kind a armor (class 4), w weapon (class 2), o other;
bound 1 when bonding is 1 (on pickup) or 4 (quest item), else 0.

goldFish (BAUPLAN 4, package 6): what one catch brings in each fishing area
of the open world, by the rules of the CMaNGOS classic core (mangos-classic
src/game): GameObject::Use (Entities/GameObject.cpp, GAMEOBJECT_TYPE_FISHINGNODE)
takes the area and its zone of the bobber (TerrainManager::
GetZoneAndAreaIdByAreaFlag, Maps/GridMap.cpp: the zone is AreaTable's
ParentAreaID, or the area itself without one) and the skill
skill_fishing_base_level has for the area, else for the zone (0 when neither
has one: the core logs an error and goes on with 0; an entry of 0 counts as
none); Loot::CreateLoot (Loot/LootMgr.cpp, LOOT_FISHING) fills the loot from
the area's fishing_loot_template, else from the zone's; there is no step
beyond the zone, and the area's table counts whenever it exists, also one
with nothing to sell (Loot::FillLoot returns false only without a
template). Written: every area on map 0 or 1 (AreaTable ContinentID) that
has a fishing table or a skill of its own and whose cast takes a table,
also with empty drops (quest fish only). zone: ParentAreaID (0 for a zone);
skill: the skill the core takes there, empty without one; drops: as in
goldMobs, the expected copies per catch and c<item> where the chance of at
least one copy differs, by the creatures' rules with two differences: every
item single (no SINGLE threshold, so a rare trophy fish keeps WoW: Forever's
sell price; world drop tables would still be lumps), and a row of a yearly
event counts with its share of the year (yearly_share: the seasonal fish).
The chance a cast catches anything at all is the core's formula on your
skill and is worked out by the addon. Dungeons and raids are left out
(nobody fishes there for gold), and so is a skill without any table (its
cast catches nothing). goldFishItems: the items of
goldFish that no creature gives (goldItems' format); goldItems stays the
creatures' alone, so the lump factors of the creatures do not change.

goldMine (the mining routes of the gold farm guide): what one open of a vein
brings, by the rules of the CMaNGOS classic core (mangos-classic src/game/
Loot/LootMgr.cpp, Loot::Release): a vein is a gameobject_template of type 3
(GAMEOBJECT_TYPE_CHEST) whose minSuccessOpens (data4) is above 0 and whose
maxSuccessOpens (data5) is above that ("only vein pass this check"); its
loot (data1, gameobject_loot_template) is filled again after each open until
the vein is used up, which the addon works out from opens and your skill.
The key is the English name, the way GatherMate2 and the Gathering module
know a vein; of the templates of one name the one with the most spawns
(gameobject rows of its id and gameobject_spawn_entry rows of it; the
lowest entry on a tie) gives the record. opens: "minSuccessOpens:
maxSuccessOpens". drops: per open, as in goldFish (every item single, c<item>
where the chance differs), with one difference: a row with a condition
counts nothing (in the vein tables these are a place or an item in the
bags: Blood Shard only in The Barrens, Tainted Vitriol only with the quest's
item in Felwood). goldMineItems: the items of goldMine that neither a
creature nor fishing gives (goldItems' format).

goldMineFill (the mining routes: how often a place holds a vein): every
spawn of a vein (a template of the rule above, by id or by
gameobject_spawn_entry) on map 0 or 1 with spawnMask above 0; spawns within
PLACE yards are one place (kinds often take turns there, each its own
guid). A spawn is there as often as its pool lets it by the creatures'
rule (pool_share_fn: pool_gameobject, pool_gameobject_template by id,
child pools by pool_pool); without a pool always. A place holds the sum of
its spawns, at most 1. The key: map, cx = floor(position_x / FILL_CELL)
(north), cy = floor(position_y / FILL_CELL) (west), the world axes
C_Map.GetWorldPosFromMapPos gives; places: how many, held: the veins they
hold at once, in hundredths, then the same by kind (kind: an index of
goldMineKinds, the sorted names; a spawn of several entries counts each
as likely; a place above 1 scaled down; kinds below a hundredth left out).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import math
import os

from . import camps, common, creatures, loot, luaread, overrides as overrides_

NAME = "gold"
OUTPUTS = ["Gold.lua"]
TABLES = ["creature_template", "creature", "creature_loot_template", "reference_loot_template", "conditions",
          "item_template", "client.FactionTemplate", "creature_spawn_entry", "spawn_group", "spawn_group_entry",
          "spawn_group_spawn", "pool_template", "pool_creature", "pool_creature_template", "pool_pool", "game_event",
          "game_event_creature", "fishing_loot_template", "skill_fishing_base_level", "client.AreaTable",
          "gameobject_template", "gameobject", "gameobject_spawn_entry", "gameobject_loot_template",
          "pool_gameobject", "pool_gameobject_template"]
OVERRIDES = os.path.join(overrides_.FOLDER, "gold.json")
FORMAT = 1

SINGLE = 0.001                # expected copies per kill from which an item of a creature's own table is single
CHANCE_OFF = 0.01             # a chance this much (relative) off the expected copies is written (c<item>)
OPEN_WORLD = (0, 1)           # Eastern Kingdoms, Kalimdor
RANKS = (0, 1)                # normal, elite
CRITTER = 8                   # CreatureType
CHEST = 3                     # GAMEOBJECT_TYPE_CHEST (veins and herbs)
FILL_CELL = 200               # yards: the cells of goldMineFill
PLACE = 3                     # yards: vein spawns this close are one place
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

    def __init__(self, snap, skip=(), yearly=None, plain=False):
        self.yearly = yearly      # condition id -> share of the year, or None (fishing only)
        self.plain = plain        # a row with any condition gives nothing (veins)
        self.tables = {"creature": loot._rows_by_entry(snap, "creature_loot_template"),
                       "reference": loot._rows_by_entry(snap, "reference_loot_template"),
                       "fishing": loot._rows_by_entry(snap, "fishing_loot_template"),
                       "gameobject": loot._rows_by_entry(snap, "gameobject_loot_template")}
        self.conditions = loot.Conditions(snap)
        self.skip = set(skip)
        self._cache = {}

    def row_share(self, row):
        """How much of the time a row can give: 1, 0 for a row that needs a
        game event or holiday (loot.Conditions.is_event), or with `yearly` the
        share of the year its event runs (yearly_share); with `plain` 0 for
        a row with any condition."""
        condition = int_(row, "condition_id")
        if self.plain and condition:
            return 0.0
        if not self.conditions.is_event(condition):
            return 1.0
        return self.yearly(condition) if self.yearly else 0.0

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
                p = chance / 100 * self.row_share(row)   # an event row: 0 (fishing: its share of the year)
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


class Chances:
    """What a kill shows a player without the quest, by the core's rules (the
    module docstring): misses(kind, entry) -> {item: chance of no copy} over
    every way to the item, empty(kind, entry) -> chance of no item at all."""

    def __init__(self, drops):
        self.drops = drops
        self._misses, self._empty = {}, {}

    def _rows(self, kind, entry):
        """(group, [(share, row)]) with each row's share of a roll (the
        expected-amount rule of Drops._walk)."""
        groups = {}
        for row in self.drops.tables[kind].get(entry, []):
            groups.setdefault(int_(row, "groupid"), []).append(row)
        for group in sorted(groups):
            rows = groups[group]
            share = 0.0
            if group:
                own = sum(abs(float(r["ChanceOrQuestChance"])) for r in rows)
                zero = [r for r in rows if float(r["ChanceOrQuestChance"]) == 0]
                share = max(0.0, 100 - own) / len(zero) if zero else 0.0
            out = []
            for row in rows:
                chance = abs(float(row["ChanceOrQuestChance"]))
                if chance == 0 and group:
                    chance = share
                out.append((min(1.0, chance / 100) * self.drops.row_share(row), row))
            yield group, out

    def _visible(self, row):
        """Does a hit of the row show anything (a reference: maybe)?"""
        if float(row["ChanceOrQuestChance"]) < 0 or self.drops.row_share(row) <= 0:
            return False
        low = int_(row, "mincountOrRef")
        return low < 0 or int_(row, "item") not in self.drops.skip

    def _hit(self, row, busy, item_misses):
        """{item: chance of at least one} for one hit of a visible row, or the
        chance it shows nothing at all (item_misses False)."""
        low = int_(row, "mincountOrRef")
        rolls = max(1, int_(row, "maxcount"))
        if low >= 0:
            return {int_(row, "item"): 1.0} if item_misses else 0.0
        if item_misses:
            return {i: 1 - m ** rolls for i, m in self.misses("reference", -low, busy).items()}
        return self.empty("reference", -low, busy) ** rolls

    def misses(self, kind, entry, busy=frozenset()):
        key = (kind, entry)
        if key in self._misses:
            return self._misses[key]
        if key in busy:
            return {}
        busy = busy | {key}
        out = {}
        for group, rows in self._rows(kind, entry):
            got = {}
            for share, row in rows:
                if share <= 0 or not self._visible(row):
                    continue
                for item, p in self._hit(row, busy, True).items():
                    if group:
                        got[item] = got.get(item, 0.0) + share * p
                    else:
                        out[item] = out.get(item, 1.0) * (1 - share * p)
            for item, p in got.items():
                out[item] = out.get(item, 1.0) * max(0.0, 1 - p)
        self._misses[key] = out
        return out

    def empty(self, kind, entry, busy=frozenset()):
        key = (kind, entry)
        if key in self._empty:
            return self._empty[key]
        if key in busy:
            return 1.0
        busy = busy | {key}
        total = 1.0
        for group, rows in self._rows(kind, entry):
            hit = 0.0
            for share, row in rows:
                if share <= 0 or not self._visible(row):
                    continue
                shows = share * (1 - self._hit(row, busy, False))
                if group:
                    hit += shows
                else:
                    total *= 1 - shows
            if group:
                total *= max(0.0, 1 - hit)
        self._empty[key] = total
        return total


YEAR = 525600                 # minutes


def yearly_share(snap, conditions):
    """condition id -> the share of the year its event runs, for fishing:
    a condition that is only CONDITION_ACTIVE_GAME_EVENT (type 12, no flags)
    of an event that comes back every year on its own (game_event
    schedule_type 1, occurence 525600 minutes, linkedTo 0) counts with
    length / occurence; anything else 0. The seasonal fish (reference
    13755: Winter Squid with event 35, Raw Summer Bass with event 36) are
    caught in their season, which together cover the year."""
    events = {int_(r, "entry"): r for r in snap.rows("game_event")}

    def share(entry):
        row = conditions.rows.get(entry)
        if row is None or int_(row, "type") != 12 or int_(row, "flags"):
            return 0.0
        event = events.get(int_(row, "value1"))
        if event is None or int_(event, "schedule_type") != 1 or int_(event, "linkedTo"):
            return 0.0
        every, length = int_(event, "occurence"), int_(event, "length")
        if every != YEAR or length <= 0:
            return 0.0
        return min(1.0, length / every)
    return share


def is_vein(row):
    """A gameobject_template row is a vein (the module docstring, goldMine)."""
    low, high = int_(row, "data4"), int_(row, "data5")
    return int_(row, "type") == CHEST and low > 0 and high > low


def pool_share_fn(limits, members, mothers):
    """share(pool, chance): the share of the time a member of `pool` with
    its own `chance` is spawned, by the core's pool rules (Presence's
    docstring): limits {pool: max_limit}, members {pool: [chance of each
    member, child pools too]}, mothers {pool: (mother pool, its chance)}."""
    def pool_share(pool, chance, busy=()):
        limit = limits.get(pool, 0)   # a pool pool_template lacks has no limit: the core spawns none of it
        share_list = members.get(pool, [])
        if limit <= 0:
            share = 0.0
        elif limit == 1:
            explicit = sum(c for c in share_list if c)
            equal = sum(1 for c in share_list if not c)
            share = chance / 100 if chance else max(0.0, 1 - explicit / 100) / equal if equal else 0.0
        else:
            share = min(1.0, limit / len(share_list)) if share_list else 0.0
        if pool in mothers and pool not in busy:
            mother, own_chance = mothers[pool]
            share *= pool_share(mother, own_chance, busy + (pool,))
        return share
    return pool_share


def coins_miss(low, high):
    """The chance a corpse gets no coins (Loot::GenerateMoneyLoot)."""
    if high <= 0:
        return 1.0
    if high <= low or low > 0:
        return 0.0
    if high - low < 32700:
        return 1.0 / (high + 1)
    return 1.0 / ((high >> 8) + 1)


# ----------------------------------------------------------------------
# Camps
# ----------------------------------------------------------------------
DAY = 1440                    # minutes: an event that comes back at least daily counts with its share of the time


class Presence:
    """How many of a creature live at each spawn point in the mean, from the
    rules of the CMaNGOS classic core (mangos-classic src/game):

    - which creature: a point with its own id (creature.id) is that creature
      (Globals/ObjectMgr.cpp LoadCreatures: creature_spawn_entry is read only
      for id 0); a point with id 0 takes one of its creature_spawn_entry rows
      evenly (ObjectMgr.h GetRandomEntry: irand(0, size - 1)), so each counts
      1/n; else, in a spawn group, one of the group's spawn_group_entry rows:
      the ones with a Chance their Chance, the others the rest of 100 evenly
      (Maps/SpawnGroup.cpp GetEligibleEntry). When an entry of the group has
      a MinCount or a MaxCount, the group's points share the copies
      common.group_fill expects for the points it fills (Stratholme's
      undead packs: 2 Skeletal Berserkers, 2 to 3 Skeletal Guardians, 2 to
      3 cadavers in each 7).
    - how often alive: a spawn group (type 0) keeps at most MaxCount of its
      points alive (0: the count of its points, or the sum of the entries'
      MaxCount when every entry has a Chance; ObjectMgr.cpp
      LoadSpawnGroups), so each point min(1, MaxCount / points), times
      spawn_group_spawn.Chance / 100 where set; a group with a WorldState
      or a WorldStateExpression (SpawnGroup::IsWorldstateConditionSatisfied)
      spawns only when a quest or script sets it: 0. A point with
      creature.spawnMask 0 never spawns on its own (ObjectMgr.cpp
      AddCreatureToGrid skips it, LoadSpawnGroups turns its group off by
      default; Verog the Dervish, the Hive'Ashi Drones of group 8001, the
      Defias reinforcements of the Deadmines): 0, and so is every point of
      its spawn group. A pool (pool_creature,
      pool_creature_template) keeps max_limit of its members: with
      max_limit 1 a member with a chance has that chance, the others share
      the rest evenly; with more, max_limit / members each, at most 1;
      max_limit 0 spawns nothing (Pools/PoolManager.cpp SpawnObject: limit
      minus spawned). A pool inside a mother pool (pool_pool) is alive only
      as often as the mother picks it.
    - events (game_event_creature): a point of a positive event lives only
      while the event runs. An event that comes back at least daily on its
      own (schedule_type 1, occurence <= 1440 minutes, not linked to another
      event) counts with length / occurence ("Nights": 720 / 1440); every
      other one (holidays, invasions every 3 days, manual events such as the
      AQ war or the Scourge invasion) counts 0. A negative event removes the
      point while it runs: 1 minus that share for a daily one, else 1.

    weights[npc] = {guid: expected copies of npc there}; respawn[guid] the
    mean respawn in seconds (a spawn group's RespawnOverride wins)."""

    def __init__(self, snap):
        rows = snap.rows("creature")
        self.maps = {int_(r, "guid"): int_(r, "map") for r in rows}
        scripted = {int_(r, "guid") for r in rows if not int_(r, "spawnMask")}
        own = {int_(r, "guid"): int_(r, "id") for r in rows}
        self.respawn = {int_(r, "guid"): (int_(r, "spawntimesecsmin") + int_(r, "spawntimesecsmax")) / 2
                        for r in rows}
        by_id = {}
        for guid, npc in own.items():
            by_id.setdefault(npc, []).append(guid)
        spawn_entry = {}
        for r in snap.rows("creature_spawn_entry"):
            spawn_entry.setdefault(int_(r, "guid"), []).append(int_(r, "entry"))
        # spawn groups of creatures
        groups = {int_(r, "Id"): r for r in snap.rows("spawn_group") if int_(r, "Type") == 0}
        members, member_chance = {}, {}
        for r in snap.rows("spawn_group_spawn"):
            gid = int_(r, "Id")
            if gid in groups and int_(r, "Guid") in own:
                members.setdefault(gid, []).append(int_(r, "Guid"))
                member_chance[int_(r, "Guid")] = int_(r, "Chance")
        entries = {}
        for r in snap.rows("spawn_group_entry"):
            if int_(r, "Id") in groups:
                entries.setdefault(int_(r, "Id"), []).append((int_(r, "Entry"), int_(r, "Chance"), int_(r, "MaxCount"),
                                                              int_(r, "MinCount")))
        # pools
        limits = {int_(r, "entry"): int_(r, "max_limit") for r in snap.rows("pool_template")}
        pool_members = {}
        guid_pool = {}
        for r in snap.rows("pool_creature"):
            guid_pool[int_(r, "guid")] = (int_(r, "pool_entry"), float(r["chance"]))
        for r in snap.rows("pool_creature_template"):
            for guid in by_id.get(int_(r, "id"), []):
                guid_pool[guid] = (int_(r, "pool_entry"), float(r["chance"]))
        for guid, (pool, chance) in guid_pool.items():
            pool_members.setdefault(pool, []).append(chance)
        mothers = {}
        for r in snap.rows("pool_pool"):
            mothers[int_(r, "pool_id")] = (int_(r, "mother_pool"), float(r["chance"]))
            pool_members.setdefault(int_(r, "mother_pool"), []).append(float(r["chance"]))
        events = {int_(r, "entry"): r for r in snap.rows("game_event")}
        guid_events = {}
        for r in snap.rows("game_event_creature"):
            guid_events.setdefault(int_(r, "guid"), []).append(int_(r, "event"))
        self.events = events

        pool_share = pool_share_fn(limits, pool_members, mothers)

        def group_most(gid):
            most = int_(groups[gid], "MaxCount")
            if most == 0:
                listed = entries.get(gid, [])
                if listed and all(c for _e, c, _m, _lo in listed):
                    most = min(sum(m for _e, _c, m, _lo in listed), len(members[gid]))
                else:
                    most = len(members[gid])
            return most

        fills = {}

        def fill_share(gid):
            """{npc: share of a point}: the copies the group's random entries
            fill its points with (common.group_fill), over the points it fills."""
            if gid not in fills:
                picks_ = min(group_most(gid), len(members[gid]))
                copies = common.group_fill([(e, lo, m, c) for e, c, m, lo in entries[gid]], picks_)
                fills[gid] = {npc: float(n / picks_) for npc, n in copies.items() if n} if picks_ else {}
            return dict(fills[gid])

        self.group_respawn = {}
        guid_group = {}
        for gid, guids in members.items():
            for guid in guids:
                guid_group[guid] = gid
        scripted_groups = {guid_group[guid] for guid in scripted if guid in guid_group}
        self.weights = {}
        for guid, npc_here in sorted(own.items()):
            picks = {}
            if npc_here:
                picks[npc_here] = 1.0
            elif guid in spawn_entry:
                listed = spawn_entry[guid]
                for npc in listed:
                    picks[npc] = picks.get(npc, 0.0) + 1.0 / len(listed)
            elif guid in guid_group and entries.get(guid_group[guid]):
                gid = guid_group[guid]
                listed = entries[gid]
                if any(m or lo for _e, _c, m, lo in listed):
                    picks = fill_share(gid)
                else:
                    explicit = sum(c for _e, c, _m, _lo in listed if c)
                    equal = [e for e, c, _m, _lo in listed if not c]
                    for npc, chance, _m, _lo in listed:
                        share = chance / 100 if chance else max(0.0, 1 - explicit / 100) / len(equal)
                        picks[npc] = picks.get(npc, 0.0) + share
            if not picks:
                continue
            alive = 1.0
            gid = guid_group.get(guid)
            if guid in scripted or gid in scripted_groups:
                continue
            if gid is not None:
                group = groups[gid]
                if int_(group, "WorldState") or int_(group, "WorldStateExpression"):
                    alive = 0.0
                else:
                    most = group_most(gid)
                    alive *= min(1.0, most / len(members[gid]))
                    if member_chance.get(guid):
                        alive *= member_chance[guid] / 100
                    if int_(group, "RespawnOverrideMin") or int_(group, "RespawnOverrideMax"):
                        self.group_respawn[guid] = (int_(group, "RespawnOverrideMin")
                                                    + int_(group, "RespawnOverrideMax")) / 2
            if guid in guid_pool:
                alive *= pool_share(*guid_pool[guid])
            for event in guid_events.get(guid, []):
                share = self.event_share(abs(event))
                alive *= share if event > 0 else 1 - share
            if alive <= 0:
                continue
            for npc, pick in picks.items():
                if pick > 0:
                    self.weights.setdefault(npc, {})[guid] = pick * alive
        self.respawn.update(self.group_respawn)

    def event_share(self, entry):
        """The share of the time an event runs, if it comes back at least daily on its own; else 0."""
        row = self.events.get(entry)
        if row is None or int_(row, "schedule_type") != 1 or int_(row, "linkedTo"):
            return 0.0
        every, length = int_(row, "occurence"), int_(row, "length")
        if every <= 0 or every > DAY or length <= 0:
            return 0.0
        return min(1.0, length / every)


def open_world(weights, maps):
    """At least half of the copies (expected) on map 0 or 1."""
    total = sum(weights.values())
    on = sum(w for g, w in weights.items() if maps.get(g) in OPEN_WORLD)
    return on > 0 and on * 2 >= total


def camp(weights, where, respawn, world):
    """(map, x, y, spawns, respawn, walk) of the largest camp, or None.
    spawns: the expected copies there (two decimals); respawn their mean."""
    spawns = [(g,) + where[g] for g in sorted(weights) if g in where and (not world or where[g][0] in OPEN_WORLD)]
    if not spawns:
        return None
    on = camps.pick_map([s[1:] for s in spawns])
    points = [s[2:] for s in spawns if s[1] == on]
    ids = [s[0] for s in spawns if s[1] == on]
    groups = camps.merge(camps.kmeans(points, camps.starts(points, min(camps.MAX_CAMPS, len(points)))))
    members_of = [set(map(id, g)) for g in groups]
    masses = [sum(weights[g] for g, p in zip(ids, points) if id(p) in m) for m in members_of]
    pick = max(range(len(groups)), key=lambda i: (masses[i], -i))
    best = groups[pick]
    n = len(best)
    chosen = [g for g, p in zip(ids, points) if id(p) in members_of[pick]]
    if n > 1:
        walk = sum(min(math.dist(a[:2], b[:2]) for b in best if b is not a) for a in best) / n
    else:
        walk = 0.0
    mass = masses[pick]
    seconds = sum(respawn[g] * weights[g] for g in chosen) / mass
    cx, cy = (sum(p[0] for p in best) / n, sum(p[1] for p in best) / n)
    return on, round(cx), round(cy), round(mass, 2), round(seconds), round(walk)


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
        self.chances = Chances(self.drops)
        self.single_all = False
        self.loot_chance = {}
        self.templates = {int_(r, "Entry"): r for r in snap.rows("creature_template")}
        self.guids, _maps = creatures.spawn_guids(snap)   # LD.spawns' rule, for goldSpawns
        self.presence = Presence(snap)
        self.where = camps.positions(snap, "creature")
        self.mobs, self.refs, self.used, self.ref_cache = {}, {}, set(), {}
        self.unknown_factions = set()
        self._build()
        self.fish, self.fish_used, self.unknown_areas, self.ref_conflicts = {}, set(), set(), set()
        self.fish_drops = Drops(snap, self.skip, yearly_share(snap, self.drops.conditions))
        self._build_fish()
        self.mine, self.mine_used, self.mine_conflicts = {}, set(), set()
        self.mine_drops = Drops(snap, self.skip, plain=True)
        self._build_mine()
        self.mine_fill = self._mine_fill()
        self.known_mobs = set(luaread.assignment(data("Creatures.lua"), "mobs"))
        self.known_spawns = set(luaread.assignment(data("Spawns.lua"), "spawns"))

    def counts(self, row):
        """Does an item count at all? Worth something at the vendor, or as
        disenchant, or unbound and not grey: at the auction house (the guide
        never values it below the vendor price, so without a scan price it
        adds nothing). Bound items and grey ones without a sell price go."""
        if row is None:
            return False
        if int_(row, "SellPrice") > 0 or disenchantable(row):
            return True
        _kind, bound = item_kind(row)
        return not bound and int_(row, "Quality") >= 1

    def entries(self, items, refs, lump_all, used, inner):
        """The drops text parts of one table; the items it names go into
        used, the references into inner. A reference that gives nothing (all
        its tables empty) is left out."""
        parts, lumps = [], {}
        for item in sorted(items):
            row = self.items.get(item)
            if not self.counts(row):
                continue
            ev = items[item]
            used.add(item)
            if lump_all or (ev < SINGLE and not self.single_all):
                key = lump_key(row)
                had = lumps.get(key, (0.0, 0.0))
                lumps[key] = (had[0] + ev, had[1] + ev * int_(row, "SellPrice"))
            else:
                parts.append("%d:%s" % (item, number(ev)))
        for ref in sorted(refs):
            if self.ref_text(ref):
                parts.append("r%d:%s" % (ref, number(refs[ref])))
                inner.add(ref)
        for key in sorted(lumps):
            ev, copper = lumps[key]
            parts.append("%s:%s:%s" % (key, number(ev), number(copper)))
        return parts

    def ref_text(self, ref):
        """The drops text of a reference table ("" when it gives nothing);
        worked out once, a loop gives nothing."""
        if ref in self.ref_cache:
            return self.ref_cache[ref][0]
        self.ref_cache[ref] = ("", set(), set())
        items, refs = self.drops.table("reference", ref)
        used, inner = set(), set()
        text = ",".join(self.entries(items, refs, ref in loot.WORLD_REFS, used, inner))
        self.ref_cache[ref] = (text, used, inner)
        return text

    def written_refs(self, roots, into):
        """Every reference the written records reach; the items in them go into `into`."""
        todo, seen = list(roots), set()
        while todo:
            ref = todo.pop()
            if ref in seen:
                continue
            seen.add(ref)
            text, used, inner = self.ref_cache[ref]
            if self.refs.get(ref, text) != text:
                self.ref_conflicts.add(ref)   # fishing's rules would write it otherwise: the creatures' text stays
                continue
            self.refs[ref] = text
            into |= used
            todo.extend(inner)
        return seen

    def selected(self, npc, row):
        if int_(row, "Rank") not in RANKS:
            return None
        if int_(row, "NpcFlags") or int_(row, "CreatureType") == CRITTER or int_(row, "UnitFlags") & NOT_ATTACKABLE:
            return None
        if not self.presence.weights.get(npc):
            return None   # no spawn, or one that only lives during an event or a quest
        template = int_(row, "Faction")
        if not self.factions.known(template):
            self.unknown_factions.add(template)
            return None
        sides = self.factions.sides(template)
        if sides is None or sides == "ff":
            return None
        return sides

    def _build(self):
        roots = set()
        for npc in sorted(self.templates):
            row = self.templates[npc]
            sides = self.selected(npc, row)
            if sides is None:
                continue
            loot_id = int_(row, "LootId")
            items, refs = self.drops.table("creature", loot_id) if loot_id else ({}, {})
            used, inner = set(), set()
            parts = self.entries(items, refs, False, used, inner)
            coins = (int_(row, "MinLootGold") + int_(row, "MaxLootGold")) / 2
            if not parts and not coins:
                continue
            weights = self.presence.weights[npc]
            where = camp(weights, self.where, self.presence.respawn, open_world(weights, self.presence.maps))
            if where is None:
                continue
            self.used |= used
            roots |= inner
            parts += self.chance_entries("creature", loot_id, parts)
            miss = (self.chances.empty("creature", loot_id) if loot_id else 1.0) * coins_miss(
                int_(row, "MinLootGold"), int_(row, "MaxLootGold"))
            if round(1 - miss, 4) < 1:
                self.loot_chance[npc] = 1 - miss
            self.mobs[npc] = "%d:%d:%d|%s|%s|%s|%s" % (
                int_(row, "MinLevel"), int_(row, "MaxLevel"), int_(row, "Rank"), common.lua_number(coins),
                ":".join(common.lua_number(v) for v in where), sides, ",".join(parts))
        self.written_refs(roots, self.used)

    def _build_fish(self):
        """goldFish (the module docstring), by fishing's rules: each item
        single (no SINGLE threshold: rare trophy fish keep WoW: Forever's
        sell price), and an event row of a yearly event with its share of
        the year (yearly_share). The references go through a cache of their
        own; the creatures' state comes back afterwards."""
        creature = (self.drops, self.chances, self.ref_cache)
        self.drops, self.chances, self.ref_cache, self.single_all = (
            self.fish_drops, Chances(self.fish_drops), {}, True)
        try:
            self._fish_areas()
        finally:
            self.drops, self.chances, self.ref_cache = creature
            self.single_all = False

    def _fish_areas(self):
        areas = {int_(r, "ID"): (int_(r, "ContinentID"), int_(r, "ParentAreaID"))
                 for r in self.snap.rows("client.AreaTable")}
        tables = self.drops.tables["fishing"]
        skills = {int_(r, "entry"): int_(r, "skill") for r in self.snap.rows("skill_fishing_base_level")}
        roots, used = set(), set()
        for area in sorted(set(tables) | set(skills)):
            if area not in areas:
                self.unknown_areas.add(area)
                continue
            continent, parent = areas[area]
            if continent not in OPEN_WORLD:
                continue
            zone = parent or area
            # The core takes the area's table whenever it has one, also one
            # without anything to sell (quest fish only): such an area is
            # written with empty drops, so the zone does not stand for it.
            table = area if area in tables else zone if zone in tables else None
            if table is None:
                continue   # a skill without any table: the cast catches nothing
            skill = skills.get(area) or skills.get(zone) or None
            items, refs = self.drops.table("fishing", table)
            inner = set()
            parts = self.entries(items, refs, False, used, inner)
            roots |= inner
            parts += self.chance_entries("fishing", table, parts)
            self.fish[area] = "%d|%s|%s" % (parent, "" if skill is None else skill, ",".join(parts))
        self.written_refs(roots, used)
        self.fish_used = used - self.used

    def _build_mine(self):
        """goldMine (the module docstring): the fishing rules (every item
        single) with Drops' plain rows; the references through a cache of
        their own, a conflict noted apart from fishing's."""
        creature = (self.drops, self.chances, self.ref_cache, self.ref_conflicts)
        self.drops, self.chances, self.ref_cache, self.single_all, self.ref_conflicts = (
            self.mine_drops, Chances(self.mine_drops), {}, True, set())
        try:
            self._veins()
        finally:
            self.mine_conflicts = self.ref_conflicts
            self.drops, self.chances, self.ref_cache, self.ref_conflicts = creature
            self.single_all = False

    def vein_templates(self):
        """{English name: template row} of every vein (the module
        docstring): the template of that name with the most spawns."""
        spawns = {}
        for row in self.snap.rows("gameobject"):
            entry = int_(row, "id")
            if entry:
                spawns[entry] = spawns.get(entry, 0) + 1
        for row in self.snap.rows("gameobject_spawn_entry"):
            entry = int_(row, "entry")
            spawns[entry] = spawns.get(entry, 0) + 1
        out = {}
        for row in sorted(self.snap.rows("gameobject_template"), key=lambda r: int_(r, "entry")):
            if not is_vein(row):
                continue
            name = row["name"] or ""
            if not name:
                continue
            had = out.get(name)
            if had is None or spawns.get(int_(row, "entry"), 0) > spawns.get(int_(had, "entry"), 0):
                out[name] = row
        return out

    def _veins(self):
        roots, used = set(), set()
        for name, row in sorted(self.vein_templates().items()):
            loot_id = int_(row, "data1")
            items, refs = self.drops.table("gameobject", loot_id) if loot_id else ({}, {})
            inner = set()
            parts = self.entries(items, refs, False, used, inner)
            roots |= inner
            parts += self.chance_entries("gameobject", loot_id, parts)
            self.mine[name] = "%d:%d|%s" % (int_(row, "data4"), int_(row, "data5"), ",".join(parts))
        self.written_refs(roots, used)
        self.mine_used = used - self.used - self.fish_used

    def _mine_fill(self):
        """goldMineFill (the module docstring): {(map, cx, cy): (places,
        hundredths of a vein held at once, {kind name: hundredths})}."""
        snap = self.snap
        veins = {int_(r, "entry"): r["name"] or "" for r in snap.rows("gameobject_template") if is_vein(r)}
        rows = sorted(snap.rows("gameobject"), key=lambda r: int_(r, "guid"))
        entries = {}
        for r in snap.rows("gameobject_spawn_entry"):
            entries.setdefault(int_(r, "guid"), []).append(int_(r, "entry"))
        by_id = {}
        for r in rows:
            by_id.setdefault(int_(r, "id"), []).append(int_(r, "guid"))
        limits = {int_(r, "entry"): int_(r, "max_limit") for r in snap.rows("pool_template")}
        guid_pool = {}
        for r in snap.rows("pool_gameobject"):
            guid_pool[int_(r, "guid")] = (int_(r, "pool_entry"), float(r["chance"]))
        for r in snap.rows("pool_gameobject_template"):
            for guid in by_id.get(int_(r, "id"), []):
                guid_pool[guid] = (int_(r, "pool_entry"), float(r["chance"]))
        members = {}
        for pool, chance in guid_pool.values():
            members.setdefault(pool, []).append(chance)
        mothers = {}
        for r in snap.rows("pool_pool"):
            mothers[int_(r, "pool_id")] = (int_(r, "mother_pool"), float(r["chance"]))
            members.setdefault(int_(r, "mother_pool"), []).append(float(r["chance"]))
        pool_share = pool_share_fn(limits, members, mothers)
        where = camps.positions(snap, "gameobject")
        places, grid = [], {}
        for r in rows:
            guid = int_(r, "guid")
            ids = [int_(r, "id")] if int_(r, "id") else entries.get(guid, [])
            if not any(i in veins for i in ids) or not int_(r, "spawnMask"):
                continue
            m, x, y, _z = where[guid]
            if m not in OPEN_WORLD:
                continue
            alive = pool_share(*guid_pool[guid]) if guid in guid_pool else 1.0
            kinds = [veins[i] for i in ids if i in veins]
            kx, ky = math.floor(x / PLACE), math.floor(y / PLACE)
            place = None
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    for other in grid.get((m, kx + dx, ky + dy), ()):
                        if place is None and (other[1] - x) ** 2 + (other[2] - y) ** 2 <= PLACE * PLACE:
                            place = other
            if place is None:
                place = [m, x, y, 0.0, {}]
                places.append(place)
                grid.setdefault((m, kx, ky), []).append(place)
            place[3] += alive
            # a spawn of several entries takes one of them, each as likely (only the veins among them count)
            for name in kinds:
                place[4][name] = place[4].get(name, 0.0) + alive / len(ids)
        cells = {}
        for m, x, y, alive, kinds in places:
            key = (m, math.floor(x / FILL_CELL), math.floor(y / FILL_CELL))
            n, held, by_kind = cells.get(key, (0, 0.0, {}))
            scale = min(1.0, 1.0 / alive) if alive > 0 else 0.0
            for name, share in kinds.items():
                by_kind[name] = by_kind.get(name, 0.0) + share * scale
            cells[key] = (n + 1, held + min(1.0, alive), by_kind)
        return {key: (n, int(round(held * 100)), {name: int(round(v * 100)) for name, v in by_kind.items()
                                                    if round(v * 100) > 0})
                for key, (n, held, by_kind) in cells.items()}

    def reader_items(self, parts, scale=1.0, out=None, busy=()):
        """{item: ev} as the reader sums them: the single items of the parts
        and of the references they roll, times the rolls."""
        out = {} if out is None else out
        for part in parts:
            what, _, rest = part.partition(":")
            if what.isdigit():
                out[int(what)] = out.get(int(what), 0.0) + float(rest.split(":")[0]) * scale
            elif what.startswith("r") and int(what[1:]) not in busy:
                ref = int(what[1:])
                text = self.ref_cache[ref][0]
                self.reader_items(text.split(",") if text else [], scale * float(rest), out, set(busy) | {ref})
        return out

    def chance_entries(self, kind, loot_id, parts):
        """The c<item>:<chance> parts: each single item whose chance of at
        least one copy per kill (or catch) is more than CHANCE_OFF off its ev
        (at most 1)."""
        if not loot_id:
            return []
        misses = self.chances.misses(kind, loot_id)
        out = []
        for item, ev in sorted(self.reader_items(parts).items()):
            chance = 1 - misses.get(item, 1.0)
            if abs(chance - min(1.0, ev)) > CHANCE_OFF * max(chance, 1e-9):
                out.append("c%d:%s" % (item, number(chance)))
        return out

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
                'q<quality><kind><band>:<ev>:<copper>, c<item>:<chance> (tools/lootdata/gen/gold.py)',
    "goldRefs": '-- ref = "drops" (60000-60999: lumps only)',
    "goldItems": '-- item = "sell:quality:itemLevel:kind:bound"; kind a armor, w weapon, o other; bound 1 on pickup '
                 'or quest item',
    "goldNames": '-- npc = "name" of the creatures LD.mobs does not have',
    "goldSpawns": '-- npc = "map|x,y,z,count;..." of the creatures LD.spawns does not have',
    "goldLoot": '-- npc = the chance a corpse has any loot, only where it is below 1',
    "goldFish": '-- area = "zone|skill|drops" of each fishing area of the open world: zone the AreaTable parent (0 for a '
                'zone), skill the fishing skill the core takes there (empty: none), drops per catch as in goldMobs',
    "goldFishItems": '-- item = "sell:quality:itemLevel:kind:bound" of the items only fishing gives',
    "goldMine": '-- name = "opens|drops" of each vein by its English name: opens minSuccessOpens:maxSuccessOpens (the '
                'core fills the loot again until the vein is used up), drops per open as in goldFish',
    "goldMineItems": '-- item = "sell:quality:itemLevel:kind:bound" of the items only veins give',
    "goldMineFill": '-- "map:cx:cy" = "places:held|kind:held,...": the vein places of the open world in cells of '
                    'goldMineCell yards (cx = floor(north / goldMineCell), cy = floor(west / goldMineCell)); held the '
                    'veins they hold at once by the pools, in hundredths, in all and by kind (an index of goldMineKinds)',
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
    lines += _block("goldRefs", g.refs)
    lines += _block("goldItems", {item: g.item_text(item) for item in g.used})
    lines += _block("goldNames", g.names())
    lines += _block("goldSpawns", g.spawns())
    lines += [HEADS["goldLoot"], "LD.goldLoot = {"]
    lines += ["[%d]=%s," % (npc, number(round(p, 4))) for npc, p in sorted(g.loot_chance.items())]
    lines.append("}")
    lines += _block("goldFish", g.fish)
    lines += _block("goldFishItems", {item: g.item_text(item) for item in g.fish_used})
    lines += [HEADS["goldMine"], "LD.goldMine = {"]
    lines += ["[%s]=%s," % (common.lua_string(name), common.lua_string(text)) for name, text in sorted(g.mine.items())]
    lines.append("}")
    lines += _block("goldMineItems", {item: g.item_text(item) for item in g.mine_used})
    kinds = sorted({name for _n, _h, by_kind in g.mine_fill.values() for name in by_kind})
    index = {name: i + 1 for i, name in enumerate(kinds)}
    lines += [HEADS["goldMineFill"], common.lua_assign("goldMineCell", FILL_CELL),
              "LD.goldMineKinds = {%s}" % ",".join(common.lua_string(name) for name in kinds), "LD.goldMineFill = {"]
    for key, (n, held, by_kind) in sorted(g.mine_fill.items()):
        parts = ",".join("%d:%d" % (index[name], v) for name, v in sorted(by_kind.items(), key=lambda kv: index[kv[0]]))
        lines.append('["%d:%d:%d"]="%d:%d%s",' % (key + (n, held, "|" + parts if parts else "")))
    lines.append("}")
    lines.append("")
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """An override item that no creature drops any more; a creature whose
    faction template the client table lacks."""
    g = gold(snap, data, overrides_path)
    out = []
    droppers = set()
    for kind in ("creature", "reference", "fishing", "gameobject"):
        for rows in g.drops.tables[kind].values():
            droppers.update(int_(r, "item") for r in rows if int_(r, "mincountOrRef") >= 0)
    for item in sorted(g.skip):
        if item not in droppers:
            out.append("overrides/gold.json: notOnForever: item %d drops nowhere any more; the entry is no longer "
                       "needed" % item)
    for template in sorted(g.unknown_factions):
        out.append("gold: faction template %d is not in client.FactionTemplate; its creatures are left out" % template)
    for area in sorted(g.unknown_areas):
        out.append("gold: fishing area %d is not in client.AreaTable; it is left out" % area)
    for ref in sorted(g.ref_conflicts):
        out.append("gold: reference %d is rolled by creatures and fishing and differs by their rules; goldRefs keeps "
                   "the creatures'" % ref)
    for ref in sorted(g.mine_conflicts):
        out.append("gold: reference %d is rolled by veins and differs by their rules from the creatures' or fishing's; "
                   "goldRefs keeps the first" % ref)
    return out
