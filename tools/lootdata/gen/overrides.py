"""The hand-kept inputs in tools/lootdata/overrides/*.json, read through
load(): each file is checked against a small schema (the keys it may have
and the type of every value) before a generator uses it. A file that is
missing, not JSON or off the schema (an unknown key such as a typo, a key
that is missing, a value of the wrong type) is an OverrideError naming the
file and the place in it; generate.py ends with exit code 2.

  NOTES      notes.json      itemNotes {item: text}, roleNotes {role: text}
  CREATURES  creatures.json  spawnCount {npc: {count, snapshotCount, why}}
  VERSION    version.json    version, attuneVersion, commit, why
  QUESTS     quests.json     toQuests {quest: {why}}, toJourney {quest: {why}},
                             notQuestByItem {item: {why}}
  WORLD      world.json      notWorldDrop {item: {why}}
  SPAWNS     spawns.json     spawnsOf {npc: {npc, why}}
  SERVICES   services.json   name {npc: {name, snapshotName, why}}

An override that replaces what the snapshot says also records what the
snapshot said when it was made (creatures.json: snapshotCount,
services.json: snapshotName), so the
generator warns once classic-db says something else.

Licensed Apache-2.0 like the rest of conUI; the JSON files are data,
GPL-3.0-or-later (tools/lootdata/overrides/README.md).
"""
import json
import os
import re

from . import common

FOLDER = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "overrides")


class Fields:
    """A JSON object with these keys: all of required, any of optional."""

    def __init__(self, required, optional=None):
        self.required = required
        self.optional = optional or {}


class MapOf:
    """A JSON object whose keys match a pattern, every value the same spec."""

    def __init__(self, key, value, what):
        self.key = re.compile(key)
        self.value = value
        self.what = what


ID = r"[1-9][0-9]*"
NOTES = Fields({"itemNotes": MapOf(ID, str, "an item id"), "roleNotes": MapOf(r"[a-z]+", str, "a role")})
CREATURES = Fields({"spawnCount": MapOf(ID, Fields({"count": int, "snapshotCount": int, "why": str}),
                                        "a creature id")})
VERSION = Fields({"version": str, "attuneVersion": str, "commit": str, "why": str})
WHY = Fields({"why": str})
QUESTS = Fields({"toQuests": MapOf(ID, WHY, "a quest id"), "toJourney": MapOf(ID, WHY, "a quest id"),
                 "notQuestByItem": MapOf(ID, WHY, "an item id")})
WORLD = Fields({"notWorldDrop": MapOf(ID, WHY, "an item id")})
SPAWNS = Fields({"spawnsOf": MapOf(ID, Fields({"npc": int, "why": str}), "a creature id")})
SERVICES = Fields({"name": MapOf(ID, Fields({"name": str, "snapshotName": str, "why": str}), "a creature id")})


def _type_name(spec):
    if spec is int:
        return "a whole number"
    if spec is str:
        return "a text"
    return "an object"


def check(value, spec, where):
    """Raise OverrideError when value does not fit spec; where names the place."""
    if spec is int:
        if isinstance(value, bool) or not isinstance(value, int):
            raise common.OverrideError("%s: %r is not a whole number" % (where, value))
        return
    if spec is str:
        if not isinstance(value, str):
            raise common.OverrideError("%s: %r is not a text" % (where, value))
        return
    if not isinstance(value, dict):
        raise common.OverrideError("%s: %r is not %s" % (where, value, _type_name(spec)))
    if isinstance(spec, MapOf):
        for key, item in value.items():
            if not spec.key.fullmatch(key):
                raise common.OverrideError("%s: key %r is not %s" % (where, key, spec.what))
            check(item, spec.value, "%s.%s" % (where, key))
        return
    allowed = dict(spec.required, **spec.optional)
    unknown = sorted(set(value) - set(allowed))
    if unknown:
        raise common.OverrideError("%s: unknown key %s (allowed: %s)"
                                   % (where, ", ".join(map(repr, unknown)), ", ".join(sorted(allowed))))
    missing = sorted(set(spec.required) - set(value))
    if missing:
        raise common.OverrideError("%s: key %s missing" % (where, ", ".join(map(repr, missing))))
    for key, item in value.items():
        check(item, allowed[key], "%s.%s" % (where, key))


def load(path, schema):
    """The JSON of an override file, checked against its schema."""
    name = "overrides/" + os.path.basename(path)
    try:
        with open(path, encoding="utf-8") as fh:
            raw = json.load(fh)
    except OSError as exc:
        raise common.OverrideError("%s: cannot be read (%s: %s)" % (name, type(exc).__name__, exc.strerror or exc))
    except ValueError as exc:
        raise common.OverrideError("%s: not JSON (%s)" % (name, exc))
    check(raw, schema, name)
    return raw
