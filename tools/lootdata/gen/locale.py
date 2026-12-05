"""EldoUI_LootData/Locale/deDE.lua: the German names of what the English
files list.

  LD.L.items      itemID = "name"      locales_item.name_loc<n>
  LD.L.mobs       npcID = "name"       locales_creature.name_loc<n>
  LD.L.objects    objectID = "name"    locales_gameobject.name_loc<n>
  LD.L.quests     questID = "title"    locales_quest.Title_loc<n>
  LD.L.questText  questID = "text"     locales_quest.Objectives_loc<n>

<n> is 3 for German (the snapshot's de.* tables, tools/lootdata/build_db.sh).
Which ids: those the English files list, when
the locale table has a text for them (not NULL, not empty; the text as it
is):

  items      the keys of LD.items (Items.lua)
  mobs       the keys of LD.mobs (Creatures.lua), of LD.services
             (Services.lua): the city services are named too, and of
             LD.goldNames (Gold.lua): the creatures of the gold farm guide
  objects    the keys of LD.objects (Creatures.lua)
  quests     the keys of LD.quests (Quests.lua) and LD.journey (Journey.lua)
  questText  the keys of LD.quests only (as LD.questText; two quests have a
             German text but no English one, 9339 and 9365)

overrides/names_de.json (schema in gen/overrides.py) holds named
corrections of German names that are broken in classic-db: per block
(items, mobs, objects, quests) {id: {name, classicdb, why}}. name is
written instead of the snapshot's text; classicdb is the text classic-db
had when the correction was made. warnings() names a correction whose
snapshot text is no longer classicdb (classic-db changed it, perhaps fixed
it: check whether the correction is still needed) or whose id the English
files no longer list. questText has no corrections.

Each block by id. The German quest titles include the four corrections of
locales/OtherLocales_cmangos_fixes.sql (build_db.sh applies it after the
German files). Only German and English are wanted (format 1 also had
Locale/zhCN.lua; the user plays with a German client): on any other client
the addon shows the English names of the data and the game's own quest
titles.

Inputs from other files (data(path)): Items.lua, Creatures.lua,
Services.lua, Quests.lua, Journey.lua, Gold.lua. Their generators come before this
one; no file reads the locale files.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import os

from . import common, luaread, overrides as overrides_

NAME = "locale"
OUTPUTS = ["Locale/deDE.lua"]
TABLES = ["de.locales_item", "de.locales_creature", "de.locales_gameobject", "de.locales_quest"]

OVERRIDES = os.path.join(overrides_.FOLDER, "names_de.json")
CORRECTED = ["items", "mobs", "objects", "quests"]   # the blocks names_de.json may correct

# output -> (client locale, snapshot database, locale column number)
LOCALES = {"Locale/deDE.lua": ("deDE", "de", 3)}

# block -> (locale table, column without _loc<n>)
BLOCKS = [
    ("items", "locales_item", "name"),
    ("mobs", "locales_creature", "name"),
    ("objects", "locales_gameobject", "name"),
    ("quests", "locales_quest", "Title"),
    ("questText", "locales_quest", "Objectives"),
]


def listed(data):
    """{block: set of ids} the English files list (module docstring)."""
    creatures = data("Creatures.lua")
    quests = set(luaread.assignment(data("Quests.lua"), "quests"))
    return {
        "items": set(luaread.assignment(data("Items.lua"), "items")),
        "mobs": (set(luaread.assignment(creatures, "mobs")) | set(luaread.assignment(data("Services.lua"), "services"))
                 | set(luaread.assignment(data("Gold.lua"), "goldNames"))),
        "objects": set(luaread.assignment(creatures, "objects")),
        "quests": quests | set(luaread.assignment(data("Journey.lua"), "journey")),
        "questText": quests,
    }


def names(snap, db, number, table, column, ids):
    """{id: text} of <db>.<table>.<column>_loc<number> for the given ids,
    without NULL and empty texts."""
    col = "%s_loc%d" % (column, number)
    out = {}
    for row in snap.rows("%s.%s" % (db, table)):
        entry = int(row["entry"])
        text = row[col]
        if entry in ids and text:
            out[entry] = text
    return out


def load_overrides(path=None):
    """{block: {id: (name, classicdb, why)}} of overrides/names_de.json."""
    raw = overrides_.load(path or OVERRIDES, overrides_.NAMES_DE)
    return {block: {int(k): (v["name"], v["classicdb"], v["why"]) for k, v in raw[block].items()}
            for block in CORRECTED}


def locale_text(snap, ids, path, overrides_path=None):
    client, db, number = LOCALES[path]
    corrections = load_overrides(overrides_path)
    lines = [
        common.header(snap.commit),
        "",
        'if GetLocale() ~= "%s" then return end' % client,
        "local LD = EldoUI_LootData",
        "if not LD then return end",
        "LD.L = {}",
    ]
    for block, table, column in BLOCKS:
        table_names = names(snap, db, number, table, column, ids[block])
        for entry, (name, _was, _why) in corrections.get(block, {}).items():
            if entry in ids[block]:
                table_names[entry] = name
        lines.append("LD.L.%s = {" % block)
        lines += ["[%d]=%s," % (entry, common.lua_string(table_names[entry])) for entry in sorted(table_names)]
        lines.append("}")
    lines.append("")
    return "\n".join(lines)


def generate(snap, data, overrides_path=None):
    ids = listed(data)
    return {path: locale_text(snap, ids, path, overrides_path) for path in OUTPUTS}


def warnings(snap, data, overrides_path=None):
    """A correction whose snapshot text is no longer the one it was made
    for, or whose id the English files no longer list."""
    ids = listed(data)
    tables = {block: (table, column) for block, table, column in BLOCKS}
    out = []
    for block, entries in sorted(load_overrides(overrides_path).items()):
        if not entries:
            continue
        table, column = tables[block]
        now = names(snap, "de", 3, table, column, set(entries))
        for entry, (_name, was, _why) in sorted(entries.items()):
            where = "overrides/names_de.json: %s: %d" % (block, entry)
            if entry not in ids[block]:
                out.append("%s is not listed by the English files; the correction is no longer needed" % where)
            elif now.get(entry, "") != was:
                out.append("%s is %r in classic-db, the correction was made for %r: check whether it is still "
                           "needed" % (where, now.get(entry, ""), was))
    return out
