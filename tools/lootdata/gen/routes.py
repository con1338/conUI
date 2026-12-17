"""EldoUI_LootData/Routes.lua: the packs of every dungeon, one suggested
route through each, and the pack creatures LD.mobs leaves out. Only
EldoUI/Modules/DungeonRoutes reads it.

  LD.routePacks    key    = {"id|x,y,z|npc*count,...|flags|x,y;...", ...}
  LD.routeShipped  key    = "pack,pack,..." (1-based indices into routePacks[key])
  LD.routeMobs     npcID  = "name|minLevel|maxLevel|rank"

All 2 545 packs, the 26 routes and the 177 extra creatures of EldoUI's file
at classic-db ec4f596, without a named exception; since con-7 the spawns a
spawn group fills stand in packs too (Which spawns). The rules:

Which dungeons: every instance of LD.instances (Instances.lua) whose kind is
"dungeon" (the raids have no routes); keys in alphabetical order.

Which spawns: the rows of `creature` on the dungeon's map; the creature is
`creature.id`, else the lowest entry creature_spawn_entry gives the guid,
else, for a guid a spawn group of type 0 without a WorldState or a
WorldStateExpression fills from its spawn_group_entry rows, the share of the group's make-up that
group_entries() gives it (a guid with none of these, or only in a group
that a quest or script spawns, is left out). A
creature counts if it is a boss (npc or also of any instance in
LD.instances) or has no NpcFlags, is no critter (CreatureType 8), is
selectable (UnitFlags without 0x2000000) and its Faction is not 35 (friendly
to all). Each creature id of a map is then either in every pack or in none.

Wings (maps several dungeons share: SM, DM, Stratholme, Blackrock Spire): a
spawn belongs to the dungeon with the nearest boss spawn (npc or also, rare
bosses too; spawns as creatures.spawn_guids), distance common.weighted(),
sqrt(dx^2 + dy^2 + (2 dz)^2), the measure instances uses for the wing of a
creature. The weight 2 is sharp: 1.9 and 2.1 each put spawns of Blackrock
Spire in the other wing. Each wing is clustered alone
(a pack never spans two wings).

Packs (per dungeon or wing): single linkage of spawns within RADIUS yards in
the plane whose heights differ by at most ZGATE yards. Only at the top level
two more kinds of link join spawns at any distance: creature_linking (a
spawn and its master, if their 3D distance is at most LINK_RANGE) and the
members of a spawn group of type 0 without a spawn_group_formation (each
member to the lowest guid). A group of more than MAX_PACK spawns is split
again with FACTOR times the radius (links no longer count), at most
SPLITS times (14, 9.8, 6.86, 4.802 yards); what still hangs together at
4.802 stays one pack (patrols with their followers, up to 13 spawns).

A pack's record: id = its lowest guid; x,y,z = the mean position of its
spawns, each rounded (Python round, half to even); members = npc*count by
count descending, then npc (count 1 without "*1"); flags: b<n> for the first
boss of the dungeon's kill order whose npc (not also) is in the pack (a
boss with random spawns flags each pack it can stand in), r if that boss is
rare, p if the pack has a path; the path: of the pack's spawns with
MovementType 2, by guid, the first with at least two waypoints
(creature_movement by guid, else creature_movement_template of the creature
with PathId 0), the points by Point, rounded, repeated neighbours dropped;
more than PATH_POINTS points are thinned with Ramer-Douglas-Peucker
(distance to the infinite line through the end points; epsilon 2, times 1.5
until at most PATH_POINTS remain). Packs in order of the rounded x, then y,
z and id.

routeShipped, one full clear in boss order: the skeleton is, per boss of the
kill order, the first pack (in routePacks order) flagged b<n> with it.
Every other pack belongs to the skeleton pack nearest to it (rounded
positions, the same weighted distance as the wings; a tie goes to the
earlier boss). The route walks the segments in kill order: nearest
neighbour from where it stands over the segment's packs (a tie: the lower
index), then the boss; the first segment starts at its pack farthest from
the first boss (a tie: the lower index; the data do not decide it). So the
route ends with the last boss.

routeMobs: every creature of a pack that LD.mobs lacks, with Name,
MinLevel, MaxLevel and Rank of creature_template.

Inputs from other files (data(path)): Instances.lua (kind, map, bosses with
npc/also/rare) and Creatures.lua (LD.mobs). It comes after instances and
creatures; no generator reads Routes.lua.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import collections
import math
import weakref

from . import common, creatures, luaread
from .common import int_, weighted  # weighted: height counts twice (common.Z_WEIGHT)

NAME = "routes"
OUTPUTS = ["Routes.lua"]
TABLES = ["creature", "creature_spawn_entry", "creature_template", "creature_linking", "spawn_group",
          "spawn_group_entry", "spawn_group_spawn", "spawn_group_formation", "creature_movement",
          "creature_movement_template"]

RADIUS = 14.0        # yards in the plane
ZGATE = 6.0          # at most this height difference for a link by distance
LINK_RANGE = 35.0    # creature_linking joins a spawn and its master up to this 3D distance
MAX_PACK = 8         # a bigger group is split again ...
FACTOR = 0.7         # ... with this times the radius ...
SPLITS = 3           # ... at most this often
PATH_POINTS = 8
PATH_EPSILON = 2.0
PATH_GROWTH = 1.5

NOT_SELECTABLE = 0x2000000
CRITTER = 8
FRIENDLY = 35
PATROL = 2

PACKS_HEAD = ('-- key = {"id|x,y,z|npc*count,...|flags|x,y;...", ...} (id: lowest spawn guid; world yards; flags: '
              'b<n> boss n of the kill order, r rare boss, p patrol with its path)')
SHIPPED_HEAD = '-- key = "pack,pack,..." (indices into routePacks[key]: one full clear in boss order)'
MOBS_HEAD = '-- npcID = "name|minLevel|maxLevel|rank" for pack creatures LD.mobs leaves out'


# ----------------------------------------------------------------------
# Spawns
# ----------------------------------------------------------------------
def boss_npcs(instances):
    """Every npc and also of every boss of LD.instances."""
    return {n for inst in instances.values() for boss in inst.get("bosses", [])
            for n in [boss.get("npc")] + list(boss.get("also") or []) if n}


def counts(row, bosses):
    """Does a creature (its creature_template row) stand in packs?"""
    if int_(row, "Entry") in bosses:
        return True
    return not (int_(row, "NpcFlags") or int_(row, "CreatureType") == CRITTER
                or int_(row, "UnitFlags") & NOT_SELECTABLE or int_(row, "Faction") == FRIENDLY)


class Spawn:
    __slots__ = ("guid", "npc", "pos", "movement")

    def __init__(self, guid, npc, pos, movement):
        self.guid, self.npc, self.pos, self.movement = guid, npc, pos, movement


def group_entries(snap, filled):
    """{guid: npc} for the guids in `filled` (no creature.id, no
    creature_spawn_entry) that a spawn group of type 0 without a WorldState
    or WorldStateExpression (SpawnGroup::IsWorldstateConditionSatisfied)
    fills from its spawn_group_entry rows. The group's make-up is the
    expected copies of common.group_fill for the points it fills (MaxCount;
    0: all its points, or the sum of the entries' MaxCount when every entry
    has a Chance), rounded to whole spawns by the largest remainder (a tie:
    the lower entry); the entries, the most first (a tie: the lower entry),
    go to the guids in order. Points past the ones it fills (by guid) stay
    out."""
    groups = {int_(r, "Id"): r for r in snap.rows("spawn_group")
              if int_(r, "Type") == 0 and not int_(r, "WorldState") and not int_(r, "WorldStateExpression")}
    members = {}
    for r in snap.rows("spawn_group_spawn"):
        if int_(r, "Id") in groups and int_(r, "Guid") in filled:
            members.setdefault(int_(r, "Id"), []).append(int_(r, "Guid"))
    entries = {}
    for r in snap.rows("spawn_group_entry"):
        if int_(r, "Id") in members:
            entries.setdefault(int_(r, "Id"), []).append(
                (int_(r, "Entry"), int_(r, "MinCount"), int_(r, "MaxCount"), int_(r, "Chance")))
    out = {}
    for gid in sorted(members):
        listed = entries.get(gid)
        if not listed:
            continue
        guids = sorted(members[gid])
        most = int_(groups[gid], "MaxCount")
        if most == 0:
            most = (min(sum(e[2] for e in listed), len(guids)) if all(e[3] for e in listed) else len(guids))
        copies = common.group_fill(listed, min(most, len(guids)))
        whole = {npc: int(n) for npc, n in copies.items()}
        left = round(sum(copies.values())) - sum(whole.values())
        for npc in sorted(copies, key=lambda e: (-(copies[e] - whole[e]), e))[:left]:
            whole[npc] += 1
        order = [npc for npc in sorted(whole, key=lambda e: (-whole[e], e)) for _ in range(whole[npc])]
        out.update(zip(guids, order))
    return out


def spawns_by_map(snap, maps, instances):
    """{map: {guid: Spawn}} of the creatures that stand in packs."""
    templates = snap.by_key("creature_template", "Entry")
    bosses = boss_npcs(instances)
    entries = {}
    for row in snap.rows("creature_spawn_entry"):
        guid = int_(row, "guid")
        entries[guid] = min(entries.get(guid, int_(row, "entry")), int_(row, "entry"))
    filled = {int_(r, "guid") for r in snap.rows("creature")
              if int_(r, "map") in maps and not int_(r, "id") and int_(r, "guid") not in entries}
    grouped = group_entries(snap, filled)
    out = {m: {} for m in maps}
    for row in snap.rows("creature"):
        m = int_(row, "map")
        if m not in out:
            continue
        guid = int_(row, "guid")
        npc = int_(row, "id") or entries.get(guid, 0) or grouped.get(guid, 0)
        if not npc:
            continue
        if npc not in templates:
            raise common.InputError("creature %d: no creature_template %d" % (guid, npc))
        if counts(templates[npc], bosses):
            pos = (float(row["position_x"]), float(row["position_y"]), float(row["position_z"]))
            out[m][guid] = Spawn(guid, npc, pos, int_(row, "MovementType"))
    return out


# snapshot -> (creatures.spawn_guids, {guid: (x, y, z)}), worked out once
_SPAWNS = weakref.WeakKeyDictionary()


def boss_points(snap, inst):
    """The spawn positions of a dungeon's bosses (npc and also) on its map
    (like spawns_by_map: a boss's spawn elsewhere, General Rajaxx's in
    Silithus, is no point of the dungeon)."""
    if snap not in _SPAWNS:
        guids, maps = creatures.spawn_guids(snap)
        _SPAWNS[snap] = (guids, maps, {int_(r, "guid"): (float(r["position_x"]), float(r["position_y"]),
                                                        float(r["position_z"])) for r in snap.rows("creature")})
    guids, maps, where = _SPAWNS[snap]
    points = []
    for boss in inst.get("bosses", []):
        for npc in [boss.get("npc")] + list(boss.get("also") or []):
            points += [where[g] for g in sorted(guids.get(npc, ())) if npc and g in where and maps[g] == inst["map"]]
    return points


def wings(snap, keys, spawns, instances):
    """{guid: key}: on a shared map the dungeon with the nearest boss spawn."""
    if len(keys) == 1:
        return {g: keys[0] for g in spawns}
    points = {}
    for key in keys:
        points[key] = boss_points(snap, instances[key])
        if not points[key]:
            raise common.InputError("%s: no boss has a spawn on map %d; the wing of a spawn needs one"
                                    % (key, instances[key]["map"]))
    return {g: min(keys, key=lambda k: (min(weighted(s.pos, p) for p in points[k]), keys.index(k)))
            for g, s in spawns.items()}


# ----------------------------------------------------------------------
# Packs
# ----------------------------------------------------------------------
def link_rows(snap):
    """([(guid, master)], {group: [guid]}) of creature_linking and of the
    spawn groups of type 0 without a formation."""
    pairs = [(int_(r, "guid"), int_(r, "master_guid")) for r in snap.rows("creature_linking")]
    formations = {int_(r, "Id") for r in snap.rows("spawn_group_formation")}
    plain = {int_(r, "Id") for r in snap.rows("spawn_group") if int_(r, "Type") == 0} - formations
    groups = collections.defaultdict(list)
    for row in snap.rows("spawn_group_spawn"):
        if int_(row, "Id") in plain:
            groups[int_(row, "Id")].append(int_(row, "Guid"))
    return pairs, groups


def top_links(rows, spawns):
    """{guid: set of guids} the top level joins at any distance (rows:
    link_rows())."""
    pairs, groups = rows
    links = collections.defaultdict(set)
    for a, b in pairs:
        if a in spawns and b in spawns and math.dist(spawns[a].pos, spawns[b].pos) <= LINK_RANGE:
            links[a].add(b)
            links[b].add(a)
    members = {i: [g for g in gs if g in spawns] for i, gs in groups.items()}
    for group in (g for g in members.values() if g):
        first = min(group)
        for g in group:
            if g != first:
                links[g].add(first)
                links[first].add(g)
    return links


def near(spawns):
    """{guid: {guid: distance in the plane}} within RADIUS and ZGATE."""
    order = sorted(spawns, key=lambda g: (spawns[g].pos[0], g))
    edges = collections.defaultdict(dict)
    for i, a in enumerate(order):
        pa = spawns[a].pos
        for b in order[i + 1:]:
            pb = spawns[b].pos
            if pb[0] - pa[0] > RADIUS:
                break
            if abs(pa[2] - pb[2]) > ZGATE:
                continue
            d = math.dist(pa[:2], pb[:2])
            if d <= RADIUS:
                edges[a][b] = d
                edges[b][a] = d
    return edges


def packs(spawns, links):
    """[[guid, ...] sorted] of one dungeon or wing."""
    edges = near(spawns)
    out = []

    def groups(nodes, radius, top):
        inside = set(nodes)
        seen = set()
        found = []
        for start in sorted(nodes):
            if start in seen:
                continue
            seen.add(start)
            stack, group = [start], []
            while stack:
                a = stack.pop()
                group.append(a)
                nexts = [b for b, d in edges[a].items() if d <= radius]
                if top:
                    nexts += links.get(a, ())
                for b in nexts:
                    if b in inside and b not in seen:
                        seen.add(b)
                        stack.append(b)
            found.append(sorted(group))
        return found

    def split(nodes, radius, depth):
        for group in groups(nodes, radius, depth == 0):
            if len(group) > MAX_PACK and depth < SPLITS:
                split(group, radius * FACTOR, depth + 1)
            else:
                out.append(group)

    split(list(spawns), RADIUS, 0)
    return out


# ----------------------------------------------------------------------
# Paths
# ----------------------------------------------------------------------
def line_distance(p, a, b):
    """Distance of p to the infinite line through a and b (to a if a == b)."""
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    if not length:
        return math.hypot(p[0] - a[0], p[1] - a[1])
    return abs(dx * (p[1] - a[1]) - dy * (p[0] - a[0])) / length


def rdp(points, epsilon):
    """Ramer-Douglas-Peucker; on a tie the first point."""
    if len(points) < 3:
        return list(points)
    a, b = points[0], points[-1]
    best, far = 0, -1.0
    for i in range(1, len(points) - 1):
        d = line_distance(points[i], a, b)
        if d > far:
            best, far = i, d
    if far > epsilon:
        return rdp(points[:best + 1], epsilon)[:-1] + rdp(points[best:], epsilon)
    return [a, b]


def thin(points):
    """At most PATH_POINTS points: RDP with a growing epsilon."""
    epsilon = PATH_EPSILON
    while len(points) > PATH_POINTS:
        points = rdp(points, epsilon)
        epsilon *= PATH_GROWTH
    return points


def waypoints(snap):
    """({guid: [(x, y)]}, {npc: [(x, y)]}) of creature_movement and of
    creature_movement_template with PathId 0, by Point."""
    by_guid = collections.defaultdict(list)
    for row in snap.rows("creature_movement"):
        by_guid[int_(row, "Id")].append((int_(row, "Point"), float(row["PositionX"]), float(row["PositionY"])))
    by_npc = collections.defaultdict(list)
    for row in snap.rows("creature_movement_template"):
        if int_(row, "PathId") == 0:
            by_npc[int_(row, "Entry")].append((int_(row, "Point"), float(row["PositionX"]),
                                               float(row["PositionY"])))
    return ({g: [(x, y) for _p, x, y in sorted(v)] for g, v in by_guid.items()},
            {n: [(x, y) for _p, x, y in sorted(v)] for n, v in by_npc.items()})


def path(spawn, paths):
    """The thinned path of a patrol, or None (fewer than two waypoints)."""
    by_guid, by_npc = paths
    raw = by_guid.get(spawn.guid) or by_npc.get(spawn.npc)
    if not raw or len(raw) < 2:
        return None
    points = []
    for x, y in raw:
        point = (int(round(x)), int(round(y)))
        if not points or points[-1] != point:
            points.append(point)
    return thin(points)


# ----------------------------------------------------------------------
# Records
# ----------------------------------------------------------------------
class Pack:
    __slots__ = ("id", "pos", "members", "flags", "path", "boss")

    def text(self):
        out = "%d|%d,%d,%d|%s" % (self.id, self.pos[0], self.pos[1], self.pos[2],
                                  ",".join("%d*%d" % (n, c) if c > 1 else "%d" % n for n, c in self.members))
        if self.flags:
            out += "|" + self.flags
        if self.path:
            out += "|" + ";".join("%d,%d" % p for p in self.path)
        return out


def kill_order(inst):
    """{npc: (index, rare)} of the bosses' npc (not also), 1-based."""
    out = {}
    for i, boss in enumerate(inst.get("bosses", []), 1):
        npc = boss.get("npc")
        if npc and npc not in out:
            out[npc] = (i, bool(boss.get("rare")))
    return out


def record(group, spawns, order, paths):
    pack = Pack()
    pack.id = group[0]
    n = len(group)
    pack.pos = tuple(int(round(sum(spawns[g].pos[i] for g in group) / n)) for i in range(3))
    tally = collections.Counter(spawns[g].npc for g in group)
    pack.members = sorted(tally.items(), key=lambda t: (-t[1], t[0]))
    bosses = sorted(order[spawns[g].npc] for g in group if spawns[g].npc in order)
    pack.boss = bosses[0][0] if bosses else None
    pack.path = None
    for g in group:
        if spawns[g].movement == PATROL:
            pack.path = path(spawns[g], paths)
            if pack.path:
                break
    pack.flags = ("b%d%s" % (pack.boss, "r" if bosses[0][1] else "") if bosses else "") + ("p" if pack.path else "")
    return pack


def by_position(records):
    """routePacks order: rounded x, then y, z, then id."""
    return sorted(records, key=lambda p: (p.pos, p.id))


def shipped(packs_):
    """The route: 1-based indices into packs_ (in routePacks order)."""
    skeleton = []
    seen = set()
    for i, pack in enumerate(packs_, 1):
        if pack.boss is not None and pack.boss not in seen:
            seen.add(pack.boss)
            skeleton.append((pack.boss, i))
    skeleton = [i for _b, i in sorted(skeleton)]
    if not skeleton:
        raise common.InputError("no pack holds a boss; the route needs one")
    where = {i: packs_[i - 1].pos for i in range(1, len(packs_) + 1)}
    segments = collections.defaultdict(list)
    for i in where:
        if i not in skeleton:
            boss = min(skeleton, key=lambda s: (weighted(where[i], where[s]), skeleton.index(s)))
            segments[boss].append(i)
    route = []
    current = None
    for boss in skeleton:
        rest = segments[boss]
        while rest:
            if current is None:
                step = max(rest, key=lambda i: (weighted(where[i], where[boss]), -i))
            else:
                step = min(rest, key=lambda i: (weighted(where[current], where[i]), i))
            route.append(step)
            rest.remove(step)
            current = step
        route.append(boss)
        current = boss
    return route


def build(snap, data):
    """({key: [Pack] in routePacks order}, {key: route}, {npc: text})."""
    instances = luaread.assignment(data("Instances.lua"), "instances")
    mobs = luaread.assignment(data("Creatures.lua"), "mobs")
    dungeons = sorted(k for k, v in instances.items() if v.get("kind") == "dungeon")
    by_map = collections.defaultdict(list)
    for key in dungeons:
        by_map[instances[key]["map"]].append(key)
    spawns = spawns_by_map(snap, by_map, instances)
    paths = waypoints(snap)
    rows = link_rows(snap)
    out = {}
    for m, keys in sorted(by_map.items()):
        on_map = spawns[m]
        wing = wings(snap, keys, on_map, instances)
        for key in keys:
            mine = {g: s for g, s in on_map.items() if wing[g] == key}
            links = top_links(rows, mine)
            order = kill_order(instances[key])
            records = by_position(record(group, mine, order, paths) for group in packs(mine, links))
            out[key] = (records, {s.npc for s in mine.values()})
    routes = {key: shipped(records) for key, (records, _npcs) in out.items()}
    templates = snap.by_key("creature_template", "Entry")
    extra = {}
    for _records, npcs in out.values():
        for npc in npcs:
            if npc not in mobs:
                t = templates[npc]
                extra[npc] = "%s|%d|%d|%d" % (t["Name"], int_(t, "MinLevel"), int_(t, "MaxLevel"), int_(t, "Rank"))
    return {k: v[0] for k, v in out.items()}, routes, extra


def generate(snap, data):
    records, routes, extra = build(snap, data)
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end", PACKS_HEAD,
             "LD.routePacks = {"]
    lines += ["%s={%s}," % (key, ",".join(common.lua_string(p.text()) for p in records[key])) for key in sorted(records)]
    lines += ["}", SHIPPED_HEAD, "LD.routeShipped = {"]
    lines += ["%s=%s," % (key, common.lua_string(",".join(str(i) for i in routes[key]))) for key in sorted(routes)]
    lines += ["}", MOBS_HEAD, "LD.routeMobs = {"]
    lines += ["[%d]=%s," % (npc, common.lua_string(text)) for npc, text in sorted(extra.items())]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}
