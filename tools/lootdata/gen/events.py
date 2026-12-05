"""EldoUI_LootData/Events.lua: the game events (holidays, invasions, the AQ
war effort) with what they bring.

  LD.events          eventID = {name, holiday?, vendors?, quests?, mobs?}

Which events (it gives all 32 of EldoUI's and no other): every game_event
that has a quest, a vendor or a mob by the rules below; the other 35 have
none (Noblegarden only spawns objects, the Call to Arms and the Edge of
Madness rows nothing the loot guide shows).

Fields of an event (game_event):
  name      description without trailing blanks and without a dated
            part " - <Month> <Year>" ("Darkmoon Faire (Mulgore) - June 2020
            - Building Stage 1" -> "... - Building Stage 1"; the lookahead
            keeps it to a whole part between " - " or at the end); then a
            last part " - X" goes when X starts with the name before " ("
            of the first part ("Darkmoon Faire (Mulgore) - Darkmoon Faire
            Open" -> "Darkmoon Faire (Mulgore)", events 4 and 5; only those
            two at ec4f596 and 04bc476)
  holiday   holiday when not 0
  quests    the quests of game_event_quest for the event and every quest a
            creature the event spawns gives (creature_questrelation); the
            event's creatures are the ones of game_event_creature with a
            positive event (the guid through spawn_guids(): creature.id,
            creature_spawn_entry, spawn groups). Quests an event object
            gives do not count (the Winter Veil presents, the Love is in the
            Air cauldron). By quest id. Only events game_event has: an event
            with a quest is always in LD.events, so event_quests() is the
            quests of LD.events (rows of a game_event_quest or
            game_event_creature for an event game_event lacks: none at
            ec4f596 and 04bc476).
  vendors   the event's creatures that LD.vendors lists (Vendors.lua)
  mobs      the event's creatures that LD.loot lists (Creatures.lua)

No named exception: the names come from the rule alone. (Format 1 also
had the schedule, every and length, our own content phases and role notes;
the addon read none of them.)

Order: vendors and mobs come from Vendors.lua and Creatures.lua, so this
generator runs after vendors and creatures and none of them reads
Events.lua. quests takes the event quests from event_quests() (the
snapshot alone) instead of reading this file, so it can run before.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import re

from . import common, creatures, luaread

NAME = "events"
OUTPUTS = ["Events.lua"]
TABLES = ["game_event", "game_event_quest", "game_event_creature", "creature_questrelation", "creature",
          "creature_spawn_entry", "spawn_group", "spawn_group_entry", "spawn_group_spawn"]

MONTHS = ("January|February|March|April|May|June|July|August|September|October|November|December")
DATED = re.compile(r" - (?:%s) \d{4}(?= - |$)" % MONTHS)

EVENTS_HEAD = ("-- eventID = {name, holiday?, vendors?, quests?, mobs?} "
               "(Classic events; WoW: Forever runs its own calendar)")

int_ = common.int_


def rule_name(description):
    """The name the rule gives a description (module docstring)."""
    name = DATED.sub("", description.rstrip())
    parts = name.split(" - ")
    if len(parts) > 1 and parts[-1].startswith(parts[0].split(" (")[0]):
        name = " - ".join(parts[:-1])
    return name


def known_events(snap):
    """The entries of game_event."""
    return {int_(r, "entry") for r in snap.rows("game_event")}


def event_creatures(snap):
    """{event: set of creature ids} of game_event_creature (positive events
    of game_event: the creatures the event spawns)."""
    guids, _maps = creatures.spawn_guids(snap)
    by_guid = {}
    for npc, gs in guids.items():
        for guid in gs:
            by_guid.setdefault(guid, set()).add(npc)
    known = known_events(snap)
    out = {}
    for row in snap.rows("game_event_creature"):
        event = int_(row, "event")
        if event > 0 and event in known:
            out.setdefault(event, set()).update(by_guid.get(int_(row, "guid"), ()))
    return out


def event_quests(snap):
    """{event: set of quests}: game_event_quest and the quests the event's
    creatures give, events of game_event only (the quests of LD.events).
    quests.py seeds LD.quests with them."""
    gives = {}
    for row in snap.rows("creature_questrelation"):
        gives.setdefault(int_(row, "id"), set()).add(int_(row, "quest"))
    known = known_events(snap)
    out = {}
    for row in snap.rows("game_event_quest"):
        if int_(row, "event") in known:
            out.setdefault(int_(row, "event"), set()).add(int_(row, "quest"))
    for event, npcs in event_creatures(snap).items():
        for npc in npcs:
            if npc in gives:
                out.setdefault(event, set()).update(gives[npc])
    return out


def text(ids):
    return ",".join(str(i) for i in sorted(ids))


def events(snap, data):
    """{event: the LD.events record}."""
    vendors = set(luaread.assignment(data("Vendors.lua"), "vendors"))
    mobs = set(luaread.assignment(data("Creatures.lua"), "loot"))
    quests = event_quests(snap)
    npcs = event_creatures(snap)
    out = {}
    for row in snap.rows("game_event"):
        event = int_(row, "entry")
        record = {"quests": text(quests.get(event, ())), "vendors": text(npcs.get(event, set()) & vendors),
                  "mobs": text(npcs.get(event, set()) & mobs)}
        record = {k: v for k, v in record.items() if v}
        if not record:
            continue
        record["name"] = rule_name(row["description"] or "")
        if int_(row, "holiday"):
            record["holiday"] = int_(row, "holiday")
        out[event] = record
    return out


def generate(snap, data):
    records = events(snap, data)
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end",
             EVENTS_HEAD, "LD.events = {"]
    lines += ["[%d]=%s," % (event, common.lua_value(record)) for event, record in sorted(records.items())]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}
