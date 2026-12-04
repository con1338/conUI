"""EldoUI_LootData/Services.lua: the trainers, flight masters, innkeepers,
bankers and auctioneers of the open world (LD.services), and the vendors
who repair and the stable masters (LD.serviceExtras).

  LD.services       npcID = "kind|factionTemplate|map|x,y,z,count;...|name|subname"
  LD.serviceExtras  npcID = "kind|factionTemplate|map|x,y,z,count;...|name|"

It gives all 640 entries of EldoUI's LD.services and all 340 of
LD.serviceExtras (one name by a named exception, below).

Which creatures: every creature_template entry with a spawn
(creatures.spawn_guids) whose camps (gen/camps.py) are in the open world
(map 0 or 1) and that has one of these kinds (NpcFlags, the 1.12 values):

  LD.services
    c  trainer (16) for a class: TrainerType 0 with a TrainerClass, or
       TrainerType 3 (pet trainers)
    w  trainer with TrainerType 2 and the subname "Weapon Master" (all 8)
    p  any other trainer with TrainerType 2 (professions)
    f  flight master (8)
    i  innkeeper (128) with the subname "Innkeeper" (9 mount vendors such as
       Katie Hunter, Horse Breeder, have the flag and are left out)
    b  banker (256)
    a  auctioneer (4096)
  LD.serviceExtras
    r  repairs (16384)
    s  stable master (8192)

Riding instructors (TrainerType 1) and trainers of TrainerType 0 without a
class (Hillsbrad Tailor, Faelyssa, Junder Brokk, Meilosh) have no kind. No
creature has two kinds of a table at ec4f596, so which would win is not
known: one with two is an error (exit code 2), not a guess. A creature can
be in both tables (one at ec4f596).

Fields: kind, Faction, the map and camps of gen/camps.py (all spawns of the
creature, the lowest map on a tie), Name, SubName (empty when there is
none; always empty in LD.serviceExtras). By npc id.

overrides/services.json (schema in gen/overrides.py) holds the named
exception name {npc: {name, snapshotName, why}}: the name written instead
of the snapshot's (Michael 10047, a stable master, has an empty name in
EldoUI's file). snapshotName is the name classic-db had when the exception
was made; warnings() names one the snapshot no longer fits or that names no
creature of either table.

Inputs from other files: none. locale (it names the creatures of
LD.services in German and Chinese) comes after this one; this one does not
read the Locale files.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import os

from . import camps, common, creatures, overrides as overrides_

NAME = "services"
OUTPUTS = ["Services.lua"]
TABLES = ["creature_template", "creature", "creature_spawn_entry", "spawn_group", "spawn_group_entry",
          "spawn_group_spawn"]
OVERRIDES = os.path.join(overrides_.FOLDER, "services.json")

OPEN_WORLD_MAPS = creatures.OPEN_WORLD_MAPS
TRAINER, FLIGHT, INNKEEPER, BANKER, AUCTIONEER, STABLE, REPAIR = 16, 8, 128, 256, 4096, 8192, 16384
CLASS_TRAINER, MOUNT_TRAINER, TRADESKILL_TRAINER, PET_TRAINER = 0, 1, 2, 3
WEAPON_MASTER = "Weapon Master"
INNKEEPER_NAME = "Innkeeper"

SERVICES_HEAD = ('-- npcID = "kinds|factionTemplate|map|x,y,z,count;...|name|subname" (kinds: c class trainer, '
                 "p profession trainer, w weapon master, b banker, a auctioneer, f flight master, i innkeeper)")
EXTRAS_HEAD = "-- additional service kinds: r repairs, s stable master"

int_ = common.int_


def load_overrides(path=None):
    """{npc: (name, snapshotName, why)} of overrides/services.json (name)."""
    raw = overrides_.load(path or OVERRIDES, overrides_.SERVICES)
    return {int(k): (v["name"], v["snapshotName"], v["why"]) for k, v in raw["name"].items()}


def service_kinds(row):
    """The LD.services kinds of a creature_template row."""
    flags = int_(row, "NpcFlags")
    out = []
    if flags & TRAINER:
        kind = int_(row, "TrainerType")
        if kind == CLASS_TRAINER and int_(row, "TrainerClass") or kind == PET_TRAINER:
            out.append("c")
        elif kind == TRADESKILL_TRAINER:
            out.append("w" if row["SubName"] == WEAPON_MASTER else "p")
    if flags & FLIGHT:
        out.append("f")
    if flags & INNKEEPER and row["SubName"] == INNKEEPER_NAME:
        out.append("i")
    if flags & BANKER:
        out.append("b")
    if flags & AUCTIONEER:
        out.append("a")
    return out


def extra_kinds(row):
    """The LD.serviceExtras kinds of a creature_template row."""
    flags = int_(row, "NpcFlags")
    return [kind for kind, flag in (("r", REPAIR), ("s", STABLE)) if flags & flag]


def one_kind(npc, kinds, table):
    if len(kinds) > 1:
        raise common.InputError("creature %d has the kinds %s for %s; which one it shows needs a rule "
                                "(tools/lootdata/gen/services.py)" % (npc, ",".join(kinds), table))
    return kinds[0] if kinds else None


def entries(snap, overrides_path=None):
    """({npc: text} of LD.services, {npc: text} of LD.serviceExtras)."""
    templates = snap.by_key("creature_template", "Entry")
    guids, _maps = creatures.spawn_guids(snap)
    where = camps.positions(snap, "creature")
    names = load_overrides(overrides_path)
    services, extras = {}, {}
    for npc in sorted(templates):
        row = templates[npc]
        service = one_kind(npc, service_kinds(row), "LD.services")
        extra = one_kind(npc, extra_kinds(row), "LD.serviceExtras")
        if not (service or extra) or not guids.get(npc):
            continue
        spot = camps.text(guids[npc], where)
        if int(spot.split("|", 1)[0]) not in OPEN_WORLD_MAPS:
            continue
        name = names[npc][0] if npc in names else row["Name"] or ""
        head = "|%s|%s|%s|" % (int_(row, "Faction"), spot, name)
        if service:
            services[npc] = service + head + (row["SubName"] or "")
        if extra:
            extras[npc] = extra + head
    return services, extras


def _block(name, rows):
    return ["LD.%s = {" % name] + ["[%d]=%s," % (k, common.lua_string(v)) for k, v in sorted(rows.items())] + ["}"]


def generate(snap, data, overrides_path=None):
    services, extras = entries(snap, overrides_path)
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end", SERVICES_HEAD]
    lines += _block("services", services) + [EXTRAS_HEAD] + _block("serviceExtras", extras) + [""]
    return {OUTPUTS[0]: "\n".join(lines)}


def warnings(snap, data, overrides_path=None):
    """A name override whose creature is in neither table or whose snapshot
    name changed."""
    services, extras = entries(snap, overrides_path)
    templates = snap.by_key("creature_template", "Entry")
    out = []
    for npc, (_name, was, _why) in sorted(load_overrides(overrides_path).items()):
        where = "overrides/services.json: name: creature %d" % npc
        if npc not in services and npc not in extras:
            out.append("%s is in neither LD.services nor LD.serviceExtras; the override is no longer needed" % where)
        elif (templates[npc]["Name"] or "") != was:
            out.append("%s is called %r in the snapshot, the override was made for %r: check it"
                       % (where, templates[npc]["Name"] or "", was))
    return out
