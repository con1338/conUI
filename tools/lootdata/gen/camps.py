"""Spawns folded into camps: the shared rule of LD.spawns, LD.objectSpawns
(Spawns.lua) and LD.services, LD.serviceExtras (Services.lua).

  "map|x,y,z,count;..."   up to 3 camps, the largest first

It gives every entry of EldoUI's Spawns.lua (4 611 of 4 613 creatures, all
649 objects; the other two are named exceptions in overrides/spawns.json)
and every camp of Services.lua:

  1. Map: the map with the most spawns of the creature or object (all its
     spawns: creatures.spawn_guids, object_guids); on a tie the map the
     caller prefers (spawns: the map of the creature's instance), else the
     lowest map id (17 ties at ec4f596, all with map 0). Only the spawns on
     that map count; the others are left out.
  2. Positions: x, y, z as the shortest decimal that gives the same 32-bit
     float (FLOAT columns; the classic-db dump writes them so, -11111.3),
     not the float's exact value (-11111.2998046875). Four creatures have a
     camp whose mean is x.5 only so.
  3. k-means in the plane (x, y; z is only averaged), with k = min(3,
     spawns), the spawns in guid order. Start: the spawn with the smallest
     x (on a tie the first), then each time the spawn farthest from the
     starts chosen so far (squared distance to the nearest of them; on a tie
     the first). Then Lloyd's steps: every spawn goes to the nearest centre
     (on a tie the first), an empty group is dropped, each centre becomes
     the mean (x, y, z) of its group, until no centre changes (at most 13
     steps at ec4f596; MAX_STEPS is only a guard).
  4. Merge: the first pair of groups (in the order of their starts) whose
     centres are less than MERGE (80) yards apart becomes one group, the
     later joining the earlier; again until no pair is that close. No new
     k-means after a merge (so 43 of the 290 two-camp entries and one
     three-camp entry are no Voronoi split of their own centres).
  5. Camp: the mean x, y, z of a group, each rounded half to even, and its
     number of spawns. Largest first, on a tie by x, then y, then z (the
     rounded values).

How sure each step is: 80 yards is sharp (the farthest merged pair is
79.962 yards apart, the nearest kept one 80.003; 79.9 or 80.1 get 2 or 4
lines wrong), half to even against half up decides 69 lines (58 in
Spawns.lua, 11 in Services.lua), the float32 decimals 6 lines, the start at the smallest x is the only start that gives the
3-camp entries (1 337 of 1 339 against 863 for the first spawn in guid
order; the other two are the rounding of 2.), the merge in start order
against "closest pair first" decides 27 entries, x before y on a tie of
size 312 lines. Not told apart by the data: the guid order of the spawns
(reversed gives the same file). README, "Bekannte Eigenheiten".

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import struct
import weakref

from . import common

MAX_CAMPS = 3
MERGE = 80          # yards between two centres below which their groups merge
MAX_STEPS = 100     # guard for Lloyd's steps; 13 at most at ec4f596

int_ = common.int_


def float32(text):
    """A FLOAT cell as the shortest decimal that gives the same 32-bit
    float (what the classic-db dump writes): '-11111.2998046875' -> -11111.3."""
    value = float(text)
    try:
        target = struct.pack("<f", value)
    except OverflowError:
        return value
    for digits in range(1, 10):
        short = float("%.*g" % (digits, value))
        if struct.pack("<f", short) == target:
            return short
    return value


_POSITIONS = weakref.WeakKeyDictionary()  # snapshot -> {table: positions}; spawns and services share it


def positions(snap, table):
    """{guid: (map, x, y, z)} of every row of `creature` or `gameobject`
    (worked out once per snapshot)."""
    cache = _POSITIONS.setdefault(snap, {})
    if table not in cache:
        cache[table] = {int_(r, "guid"): (int_(r, "map"), float32(r["position_x"]), float32(r["position_y"]),
                                          float32(r["position_z"]))
                        for r in snap.rows(table)}
    return cache[table]


def pick_map(spawns, prefer=None):
    """The map with the most of the spawns [(map, x, y, z)]; on a tie
    `prefer` when it is among the tied, else the lowest map id."""
    counts = {}
    for spawn in spawns:
        counts[spawn[0]] = counts.get(spawn[0], 0) + 1
    most = max(counts.values())
    tied = sorted(m for m, n in counts.items() if n == most)
    return prefer if prefer in tied else tied[0]


def _flat(a, b):
    """Squared distance of two points (x, y, z) in the plane."""
    return (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2


def _mean(group):
    n = len(group)
    return (sum(p[0] for p in group) / n, sum(p[1] for p in group) / n, sum(p[2] for p in group) / n)


def starts(points, k):
    """The k starting centres: the point with the smallest x, then each time
    the point farthest from the nearest centre chosen so far."""
    chosen = [min(points, key=lambda p: p[0])]
    while len(chosen) < k:
        chosen.append(max(points, key=lambda p: min(_flat(p, c) for c in chosen)))
    return chosen


def nearest(point, centres):
    """Index of the nearest centre in the plane; on a tie the first."""
    best = 0
    for i in range(1, len(centres)):
        if _flat(point, centres[i]) < _flat(point, centres[best]):
            best = i
    return best


def kmeans(points, centres):
    """Lloyd's steps from `centres`: [group], in the order of the centres,
    empty groups dropped."""
    for _step in range(MAX_STEPS):
        groups = [[] for _c in centres]
        for p in points:
            groups[nearest(p, centres)].append(p)
        groups = [g for g in groups if g]
        moved = [_mean(g) for g in groups]
        if moved == centres:
            break
        centres = moved
    return groups


def merge(groups, distance=MERGE):
    """Join the first pair (in order) whose centres are closer than
    `distance` in the plane, the later into the earlier, until none is."""
    groups = [list(g) for g in groups]
    while True:
        centres = [_mean(g) for g in groups]
        pair = next(((i, j) for i in range(len(groups)) for j in range(i + 1, len(groups))
                     if _flat(centres[i], centres[j]) < distance * distance), None)
        if pair is None:
            return groups
        i, j = pair
        groups[i] += groups.pop(j)


def camps(points):
    """[(x, y, z, count)] for the points [(x, y, z)] (in guid order), the
    largest camp first."""
    if not points:
        return []
    groups = merge(kmeans(points, starts(points, min(MAX_CAMPS, len(points)))))
    out = [tuple(round(v) for v in _mean(g)) + (len(g),) for g in groups]
    return sorted(out, key=lambda c: (-c[3], c[0], c[1], c[2]))


def text(guids, where, prefer=None):
    """"map|x,y,z,count;..." of the spawns `guids` ({guid: (map, x, y, z)}
    in `where`), or None without a spawn."""
    spawns = [where[g] for g in sorted(guids) if g in where]
    if not spawns:
        return None
    on = pick_map(spawns, prefer)
    found = camps([s[1:] for s in spawns if s[0] == on])
    return "%d|%s" % (on, ";".join("%d,%d,%d,%d" % c for c in found))
