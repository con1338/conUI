"""EldoUI_LootData/Locale/deDE.lua and Locale/zhCN.lua: the German and
Chinese names of what the English files list.

  LD.L.items      itemID = "name"      locales_item.name_loc<n>
  LD.L.mobs       npcID = "name"       locales_creature.name_loc<n>
  LD.L.objects    objectID = "name"    locales_gameobject.name_loc<n>
  LD.L.quests     questID = "title"    locales_quest.Title_loc<n>
  LD.L.questText  questID = "text"     locales_quest.Objectives_loc<n>

<n> is 3 for German, 4 for Chinese (the snapshot's de.* and zh.* tables,
tools/lootdata/build_db.sh). Which ids: those the English files list, when
the locale table has a text for them (not NULL, not empty; the text as it
is):

  items      the keys of LD.items (Items.lua)
  mobs       the keys of LD.mobs (Creatures.lua) and of LD.services
             (Services.lua): the city services are named too
  objects    the keys of LD.objects (Creatures.lua)
  quests     the keys of LD.quests (Quests.lua) and LD.journey (Journey.lua)
  questText  the keys of LD.quests only (as LD.questText; two quests have a
             German text but no English one, 9339 and 9365)

Each block by id. The German quest titles include the four corrections of
locales/OtherLocales_cmangos_fixes.sql (build_db.sh applies it after the
German files). The Chinese quest file does not load (a missing column), so
zh.locales_quest is empty and LD.L.quests/questText of zhCN.lua are empty
blocks; Chinese quests are a later package (BAUPLAN.md, Entscheidungen 7).

Inputs from other files (data(path)): Items.lua, Creatures.lua,
Services.lua, Quests.lua, Journey.lua. Their generators come before this
one; no file reads the locale files.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
from . import common, luaread

NAME = "locale"
OUTPUTS = ["Locale/deDE.lua", "Locale/zhCN.lua"]
TABLES = ["de.locales_item", "de.locales_creature", "de.locales_gameobject", "de.locales_quest",
          "zh.locales_item", "zh.locales_creature", "zh.locales_gameobject", "zh.locales_quest"]

# output -> (client locale, snapshot database, locale column number)
LOCALES = {"Locale/deDE.lua": ("deDE", "de", 3), "Locale/zhCN.lua": ("zhCN", "zh", 4)}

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
        "mobs": set(luaread.assignment(creatures, "mobs")) | set(luaread.assignment(data("Services.lua"), "services")),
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


def locale_text(snap, ids, path):
    client, db, number = LOCALES[path]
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
        lines.append("LD.L.%s = {" % block)
        lines += ["[%d]=%s," % (entry, common.lua_string(table_names[entry])) for entry in sorted(table_names)]
        lines.append("}")
    lines.append("")
    return "\n".join(lines)


def generate(snap, data):
    ids = listed(data)
    return {path: locale_text(snap, ids, path) for path in OUTPUTS}
