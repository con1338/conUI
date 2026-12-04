#!/usr/bin/env python3
"""Offline tests of the loot data generators (tools/lootdata/generate.py,
tools/lootdata/gen/, export.py, overrides/extract.py): no MariaDB, no network.

  python3 tools/lootdata/test_generate.py

The snapshot is tools/lootdata/fixtures/snapshot/ (small TSVs and meta.json,
the format export.py writes); a stand-in data folder in a temporary folder
takes --check and the writing run.
"""
import contextlib
import gzip
import io
import os
import shutil
import sys
import tempfile
from fractions import Fraction

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "overrides"))
sys.dont_write_bytecode = True
import export  # noqa: E402
import extract  # noqa: E402
import generate as G  # noqa: E402
from gen import common, core, creatures as creatures_gen, items as items_gen, loot as loot_gen, luaread  # noqa: E402

FIXTURE = os.path.join(HERE, "fixtures", "snapshot")
COMMIT = "0123456789abcdef0123456789abcdef01234567"

failures = 0
count = 0


def check(name, got, want):
    global failures, count
    count += 1
    if got != want:
        failures += 1
        print("FAIL %s\n  got:  %r\n  want: %r" % (name, got, want))


def ok(name, cond):
    check(name, bool(cond), True)


def raises(name, exc, fn, *args):
    try:
        fn(*args)
    except exc:
        ok(name, True)
        return
    except Exception as other:  # noqa: BLE001
        check(name, type(other).__name__, exc.__name__)
        return
    check(name, "no exception", exc.__name__)


def quiet(fn, *args, **kw):
    """fn's result and what it printed (stdout and stderr together)."""
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(buf):
        try:
            result = fn(*args, **kw)
        except SystemExit as exc:
            result = "exit %s" % exc.code
    return result, buf.getvalue()


# ----------------------------------------------------------------------
# Snapshot cells: export.py's escapes and the reader
# ----------------------------------------------------------------------
for value in [None, "", "plain", "a\tb", "line\nbreak\r", "back\\slash", "\\N", "nul\0", "\\t literal"]:
    check("escape round trip %r" % value, common.unescape(common.escape(value)), value)
check("escape: NULL", common.escape(None), "\\N")
check("escape: the text \\N", common.escape("\\N"), "\\\\N")
check("escape: no tab or line end left", any(c in common.escape("a\tb\nc\rd") for c in "\t\n\r"), False)

snap = common.Snapshot(FIXTURE)
check("snapshot: commit", snap.commit, COMMIT)
check("snapshot: columns", snap.columns("item_template"), ["entry", "name", "Quality", "description"])
items = snap.by_key("item_template")
check("snapshot: rows by key", sorted(items), [25, 35, 2589, 9999])
check("snapshot: NULL", items[25]["description"], None)
check("snapshot: empty text", items[35]["description"], "")
check("snapshot: escapes", items[2589]["description"], "Tab\there, line\nthere, back\\slash")
check("snapshot: quotes stay", items[2589]["name"], 'Linen "Cloth"')
check("snapshot: the text \\N is not NULL", items[9999]["name"], "Not \\N")
check("snapshot: NUL", items[9999]["description"], "NUL\0end")
check("snapshot: other database", snap.rows("de.locales_item"), [{"entry": "25", "name_loc3": "Abgenutztes Kurzschwert"}])
check("snapshot: world. is the default", snap.rows("world.item_template") == snap.rows("item_template"), True)
raises("snapshot: missing table", common.MissingTable, snap.rows, "creature")
raises("snapshot: no meta.json", common.MissingTable, common.Snapshot, os.path.join(HERE, "fixtures"))
check("num", [common.num(v) for v in (None, "", "3", "-1", "7.5")], [0, 0, 3, -1, 7.5])

tmp = tempfile.mkdtemp(prefix="lootdata-test-")
gz_snap = os.path.join(tmp, "gz")
shutil.copytree(FIXTURE, gz_snap)
with open(os.path.join(gz_snap, "world.item_template.tsv"), "rb") as src:
    with gzip.GzipFile(os.path.join(gz_snap, "world.item_template.tsv.gz"), "wb", mtime=0) as dst:
        dst.write(src.read())
os.remove(os.path.join(gz_snap, "world.item_template.tsv"))
check("snapshot: .tsv.gz reads the same", common.Snapshot(gz_snap).rows("item_template"), snap.rows("item_template"))
with open(os.path.join(gz_snap, "world.broken.tsv"), "w", encoding="utf-8") as fh:
    fh.write("a\tb\n1\n")
raises("snapshot: a row with too few cells", common.MissingTable, common.Snapshot(gz_snap).rows, "broken")

# ----------------------------------------------------------------------
# export.py: the query it sends (MariaDB itself is not here)
# ----------------------------------------------------------------------
cols = [("entry", "mediumint"), ("name", "varchar"), ("chance", "float")]
sql = export.select("db", "t", cols, ["entry"])
check("export: order by key, then every column", sql.split(" ORDER BY ")[1], "`entry`,BINARY `name`,`chance`")
ok("export: text escaped by the server", "IF(`name` IS NULL,'\\\\N',REPLACE(" in sql)
ok("export: numbers as they are", ",`chance` FROM `db`.`t`" in sql)
check("export: no key orders by every column", export.select("db", "t", cols, []).split(" ORDER BY ")[1],
      "`entry`,BINARY `name`,`chance`")
check("export: quoting for information_schema", export.sql_text("it's\\"), "'it\\'s\\\\'")
for short, tables in export.DATABASES.items():
    check("export: %s tables once each" % short, len(tables), len(set(tables)))
for table in ["item_template", "creature", "creature_template", "creature_loot_template", "reference_loot_template",
              "gameobject", "gameobject_template", "quest_template", "spell_template", "npc_vendor", "npc_trainer",
              "game_event", "areatrigger_teleport"]:
    ok("export: %s" % table, table in export.WORLD_TABLES)

# ----------------------------------------------------------------------
# Lua output
# ----------------------------------------------------------------------
check("lua_string", common.lua_string('say "hi"\\\n'), '"say \\"hi\\"\\\\\\n"')
check("lua_string: UTF-8 stays", common.lua_string("Kühler Wind"), '"Kühler Wind"')
check("lua_number", [common.lua_number(v) for v in (0, -100, 2.9, 0.05, 20.0, 1e-7, 7.5472)],
      ["0", "-100", "2.9", "0.05", "20", "0.0000001", "7.5472"])
raises("lua_number: no bool", TypeError, common.lua_number, True)
raises("lua_number: no nan", ValueError, common.lua_number, float("nan"))
check("lua_value: sorted keys, nested", common.lua_value({"b": 2, "a": {"z": "x", "items": [16309]}}),
      '{a={items={16309},z="x"},b=2}')
check("lua_value: number keys first", common.lua_value({"n": 1, 10: "x", 2: True}), '{[2]=true,[10]="x",n=1}')
check("lua_value: keys that are not names", common.lua_value({"end": 1, "a b": 2}), '{["a b"]=2,["end"]=1}')
check("lua_assign", common.lua_assign("format", 1), "LD.format = 1")
check("header", common.header(COMMIT),
      "-- Generated by tools/lootdata/generate.py from cmangos/classic-db @ %s. Licensed GPL-3.0-or-later. "
      "Classic values; WoW: Forever may differ." % COMMIT)

block = "local LD = EldoUI_LootData\n-- id = \"x\"\nLD.mobs = {\n[1]=\"a\",\n-- note\n\n[2]=\"b\",\n}\nLD.x = {1}\n"
check("count_entries", common.count_entries(block, "mobs"), 2)
raises("count_entries: no block", ValueError, common.count_entries, block, "items")
raises("count_entries: one line", ValueError, common.count_entries, block, "x")

# ----------------------------------------------------------------------
# Reading Lua back (overrides/extract.py)
# ----------------------------------------------------------------------
check("luaread: values", luaread.value('{1,-2,3.5,"a\\"b\\\\c\\n",true,false,nil}'),
      [1, -2, 3.5, 'a"b\\c\n', True, False, None])
check("luaread: keys", luaread.value('{[2]="x",b={c=1},["d e"]=2}'), {2: "x", "b": {"c": 1}, "d e": 2})
check("luaread: [1]=, [2]= stays a dict", luaread.value('{[1]="a",[2]="b"}'), {1: "a", 2: "b"})
check("luaread: decimal escape", luaread.value('"\\195\\188"'), "\xc3\xbc")
check("luaread: comments", luaread.value("{ -- one\n1, -- two\n2 }"), [1, 2])
check("luaread: assignment", luaread.assignment(block, "x"), [1])
raises("luaread: no assignment", luaread.LuaError, luaread.assignment, block, "nope")
raises("luaread: broken", luaread.LuaError, luaread.value, "{1,")

# ----------------------------------------------------------------------
# core and generate.py on a stand-in data folder
# ----------------------------------------------------------------------
COUNTS = {"crafts": 1, "events": 2, "instances": 1, "items": 3, "journey": 1, "mobs": 2, "quests": 1,
          "services": 1, "vendors": 1, "worldDrops": 1}
ENTRY = {"instances": 'deadmines{n}={{name="The Deadmines"}},', "events": '[{n}]={{name="E{n}"}},'}


def data_folder(path, counts):
    os.makedirs(path)
    for key, (name, table) in core.COUNTS.items():
        lines = ["-- old header", "", "local LD = EldoUI_LootData", "if not LD then return end",
                 "-- id = \"...\"", "LD.%s = {" % table]
        lines += [ENTRY.get(key, '[{n}]="x",').format(n=n + 1) for n in range(counts[key])]
        lines += ["}", ""]
        with open(os.path.join(path, name), "a", encoding="utf-8", newline="\n") as fh:
            fh.write("\n".join(lines))


def expected_core(counts, commit=COMMIT, date="2026-01-02"):
    return "\n".join([
        common.header(commit), "",
        "EldoUI_LootData = EldoUI_LootData or {}",
        "local LD = EldoUI_LootData",
        'LD.version = "1.8.0"',
        "LD.format = 1",
        'LD.commit = "%s"' % commit,
        'LD.build = "%s"' % date,
        'LD.source = "cmangos/classic-db"',
        'LD.license = "GPL-3.0-or-later"',
        "LD.counts = {%s}" % ",".join("%s=%d" % (k, counts[k]) for k in sorted(counts)),
        ""])


out = os.path.join(tmp, "data")
data_folder(out, COUNTS)
made = core.generate(snap, lambda p: common.read(out, p))
check("core: the file", made, {"Core.lua": expected_core(COUNTS)})
check("generate: core last", G.GENERATORS[-1], core)
check("generate: pick", [m.NAME for m in G.pick("core")], ["core"])
raises("generate: unknown generator", ValueError, G.pick, "core,nope")
check("generate: generator_for", (G.generator_for("Core.lua"), G.generator_for("Items.lua"), G.generator_for("Quests.lua")),
      ("core", "items", None))
check("generate: items before core", [m.NAME for m in G.GENERATORS], ["items", "core"])

# The core fixture has only item_template; items has its own tests below.
argv = ["--db", FIXTURE, "--out", out, "--only", "core"]
result, text = quiet(G.main, argv + ["--check"])
check("--check: a new file differs", result, 1)
ok("--check: names it", "Core.lua (core)" in text)
check("--check: writes nothing", os.path.exists(os.path.join(out, "Core.lua")), False)
result, text = quiet(G.main, argv)
check("write: exit 0", result, 0)
check("write: the file", common.read(out, "Core.lua"), expected_core(COUNTS))
result, text = quiet(G.main, argv + ["--check"])
check("--check: nothing left", (result, "0 of 1 files differ" in text), (0, True))

with open(os.path.join(out, "Core.lua"), "w", encoding="utf-8", newline="\n") as fh:
    fh.write(expected_core(COUNTS).replace("tools/lootdata/generate.py", "tools/lootdata/gen_lootdata.py"))
result, text = quiet(G.main, argv + ["--check"])
check("--check: EldoUI's first line", result, 1)
ok("--check: says only the first line", "+1 -1 lines, only the first line" in text)
before = common.read(out, "Core.lua")
result, text = quiet(G.main, argv + ["--check", "--lines", "0"])
ok("--check --lines 0: no diff lines", "@@" not in text and "…" in text)
check("--check: file untouched", common.read(out, "Core.lua"), before)

os.rename(os.path.join(out, "Items.lua"), os.path.join(out, "Items.bak"))
result, text = quiet(G.main, argv)
check("error: a file core counts is missing", result, 2)
check("error: nothing written", common.read(out, "Core.lua"), before)
os.rename(os.path.join(out, "Items.bak"), os.path.join(out, "Items.lua"))
result, text = quiet(G.main, ["--db", os.path.join(tmp, "nope"), "--out", out])
check("error: no snapshot", (result, "no meta.json" in text), (2, True))
check("error: nothing written either", common.read(out, "Core.lua"), before)
result, text = quiet(G.main, argv[:-2] + ["--only", "nope"])
check("error: unknown --only", result, "exit 2")

# ----------------------------------------------------------------------
# overrides/extract.py
# ----------------------------------------------------------------------
with open(os.path.join(out, "Events.lua"), "a", encoding="utf-8", newline="\n") as fh:
    fh.write('LD.events2 = {}\nLD.phases = {\n[1]={name="Phase 1",note="x"},\n}\nLD.phaseByFaction = {\n[270]=4,\n}\n'
             'LD.phaseHonor = 2\nLD.roleNotes = {\ntank="Stamina."\n}\n')
with open(os.path.join(out, "Items.lua"), "a", encoding="utf-8", newline="\n") as fh:
    fh.write('LD.itemNotes = {\n[19019]="A \\"note\\"."\n}\n')
ov = os.path.join(tmp, "overrides")
result, text = quiet(extract.main, ["--data", out, "--out", ov, "--only", "notes,phases"])
check("extract: exit 0", result, 0)
check("extract: notes.json", common.read(ov, "notes.json"),
      '{\n "itemNotes": {\n  "19019": "A \\"note\\"."\n },\n "roleNotes": {\n  "tank": "Stamina."\n }\n}\n')
check("extract: phases.json", extract.json.loads(common.read(ov, "phases.json")),
      {"phases": {"1": {"name": "Phase 1", "note": "x"}}, "phaseByFaction": {"270": 4}, "phaseHonor": 2,
       "eventPhase": {}})
with open(os.path.join(ov, "notes.json"), "w", encoding="utf-8") as fh:
    fh.write("{}\n")
result, text = quiet(extract.main, ["--data", out, "--out", ov, "--only", "notes"])
check("extract: keeps an existing JSON", (result, common.read(ov, "notes.json")), (0, "{}\n"))
quiet(extract.main, ["--data", out, "--out", ov, "--only", "notes", "--force"])
ok("extract: --force overwrites", "itemNotes" in common.read(ov, "notes.json"))
result, text = quiet(extract.main, ["--data", out, "--out", ov, "--only", "attunements"])
check("extract: a file the folder lacks", (result, "Attunements.lua" in text), (2, True))
with open(os.path.join(out, "Attunements.lua"), "w", encoding="utf-8") as fh:
    fh.write("LD.attuneOrder = {}\n")
result, text = quiet(extract.main, ["--data", out, "--out", ov, "--only", "attunements"])
check("extract: a table the file lacks", (result, "no LD.attunes" in text), (2, True))
result, text = quiet(extract.main, ["--only", "nope"])
check("extract: unknown name", result, "exit 2")
shutil.rmtree(tmp)

# ----------------------------------------------------------------------
# items: Items.lua from a small snapshot built here (every column the
# generator reads; cells not given are 0)
# ----------------------------------------------------------------------
ITEM_COLUMNS = (["entry", "class", "subclass", "name", "Quality", "Flags", "InventoryType", "AllowableClass",
                 "AllowableRace", "ItemLevel", "RequiredLevel", "RequiredSkill", "RequiredSkillRank",
                 "requiredhonorrank", "RequiredReputationFaction", "RequiredReputationRank", "maxcount",
                 "ContainerSlots"]
                + ["stat_%s%d" % (k, i) for i in range(1, 11) for k in ("type", "value")]
                + ["dmg_%s%d" % (k, i) for i in range(1, 6) for k in ("min", "max", "type")]
                + ["armor", "holy_res", "fire_res", "nature_res", "frost_res", "shadow_res", "arcane_res", "delay"]
                + ["spell%s_%d" % (k, i) for i in range(1, 6) for k in ("id", "trigger")]
                + ["bonding", "startquest", "block", "itemset"])
SPELL_COLUMNS = (["Id", "Stances"] + ["%s%d" % (k, e) for e in (1, 2, 3) for k in (
    "Effect", "EffectApplyAuraName", "EffectMiscValue", "EffectBasePoints", "EffectBaseDice", "EffectTriggerSpell")])
LOOT_COLUMNS = ["entry", "item", "ChanceOrQuestChance", "groupid", "mincountOrRef", "maxcount"]


def write_table(folder, name, columns, rows):
    lines = ["\t".join(columns)]
    for row in rows:
        lines.append("\t".join(common.escape(None if row.get(c, "0") is None else str(row.get(c, "0")))
                               for c in columns))
    with open(os.path.join(folder, name + ".tsv"), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")


def item(entry, name, **kw):
    """An item_template row: quality 1, class 15, no slot, unless given."""
    row = {"entry": entry, "name": name, "Quality": 1, "class": 15, "AllowableClass": -1, "AllowableRace": -1,
           "ItemLevel": 10, "RequiredLevel": 5}
    row.update(kw)
    return row


def aura(spell_id, *effects, **kw):
    """A spell_template row; effects are (aura, misc, value) applied as auras
    or (effect,) for another effect."""
    row = {"Id": spell_id}
    row.update(kw)
    for e, eff in enumerate(effects, 1):
        if len(eff) == 1:
            row["Effect%d" % e] = eff[0]
            continue
        row.update({"Effect%d" % e: 6, "EffectApplyAuraName%d" % e: eff[0], "EffectMiscValue%d" % e: eff[1],
                    "EffectBasePoints%d" % e: eff[2] - 1, "EffectBaseDice%d" % e: 1})
    return row


def equip(*spells):
    """Item spell slots, trigger given per spell as (id, trigger)."""
    out = {}
    for i, (spell_id, trigger) in enumerate(spells, 1):
        out.update({"spellid_%d" % i: spell_id, "spelltrigger_%d" % i: trigger})
    return out


GEAR = {"class": 4, "subclass": 1, "InventoryType": 5, "Quality": 2}
ITEMS = [
    # gear of quality 2: every plain field
    item(1001, "Plain Robe ", AllowableClass=1503, AllowableRace=255, bonding=1, RequiredSkill=165,
         RequiredSkillRank=200, RequiredReputationFaction=529, RequiredReputationRank=5, requiredhonorrank=7,
         itemset=1, startquest=4000, **GEAR),
    item(1002, 'The "Masked" One', AllowableClass=262143, AllowableRace=32767, **GEAR),
    item(1003, "Masks", AllowableClass=8, AllowableRace=77, **GEAR),
    item(1004, "Mask Zero", AllowableClass=0, AllowableRace=0, **GEAR),
    item(1005, "Masks Without Bit", AllowableClass=1502, AllowableRace=254, **GEAR),
    # stats: own, armor, resistances, block, then equip spells
    item(1010, "Stat Shield", stat_type1=7, stat_value1=5, stat_type2=4, stat_value2=3, stat_type3=7,
         stat_value3=2, armor=100, fire_res=10, block=6, **GEAR),
    item(1011, "Spell Ring", **dict(GEAR, InventoryType=11, **equip((501, 1), (502, 1), (503, 1), (504, 1)))),
    item(1012, "Odd Ring", **dict(GEAR, InventoryType=11, **equip((505, 1), (506, 1), (507, 1), (508, 1)))),
    item(1013, "Mixed Blade", **dict(GEAR, InventoryType=13, **equip((509, 1), (510, 0), (511, 2)))),
    item(1014, "Feral Staff", **dict(GEAR, InventoryType=17, **equip((512, 1), (513, 1)))),
    item(1015, "Penetrating Cowl", **dict(GEAR, InventoryType=1, **equip((514, 1), (599, 1)))),
    item(1016, "Zero Sum", stat_type1=7, stat_value1=-4, **dict(GEAR, **equip((515, 1)))),
    # weapons
    item(1020, "Halves", dmg_min1="20.5", dmg_max1="33.5", delay=3000, **dict(GEAR, InventoryType=13)),
    item(1021, "Twin Blades", dmg_min1="162", dmg_max1="169", dmg_min2="60", dmg_max2="40", dmg_type2=5,
         dmg_min3="1", dmg_max3="2", dmg_type3=6, dmg_type1=2, delay=1500, **dict(GEAR, InventoryType=13)),
    item(1022, "No Damage", dmg_min1="5", dmg_max1="0", delay=2000, **dict(GEAR, InventoryType=13)),
    # flags
    item(1030, "Unique Bag", Quality=3, InventoryType=18, ContainerSlots=18, maxcount=1, startquest=1),
    item(1031, "Mount", Quality=3, maxcount=1, **equip((520, 0))),
    item(1032, "Whistle", Quality=3, maxcount=4, **equip((521, 0))),
    # recipes: a craft (in), an enchant (in), a class book (out)
    item(1040, "Recipe: Stew", **dict({"class": 9, "subclass": 5}, **equip((530, 0)))),
    item(1041, "Formula: Shine", **dict({"class": 9, "subclass": 8}, **equip((531, 0)))),
    item(1042, "Tome of Bolt", **dict({"class": 9, "subclass": 0}, **equip((532, 0)))),
    item(1043, "Deprecated Recipe: Old Stew", **dict({"class": 9, "subclass": 5}, **equip((530, 0)))),
    # which items
    item(1050, "Test Fire Res Cloth", **GEAR),
    item(1051, "Testament of Gear", **GEAR),
    item(1052, "ZZZ Sword", **GEAR),
    item(1053, "Monster - Staff", **GEAR),
    item(1054, "Gear Of Fury DEPRECATED", **GEAR),
    item(1055, "Shiny Shirt", **dict(GEAR, InventoryType=4, Quality=6)),
    item(1056, "Green Tabard", **dict(GEAR, InventoryType=19)),
    item(1057, "Green Bag", Quality=2, InventoryType=18, ContainerSlots=10),
    item(1058, "Green Arrow", Quality=2, InventoryType=24),
    item(1059, "Green Trinket", Quality=2, InventoryType=12),
    item(1060, "White Vest Dropped", **dict(GEAR, Quality=1)),
    item(1061, "White Vest By Reference", **dict(GEAR, Quality=1)),
    item(1062, "White Vest In A Chest", **dict(GEAR, Quality=1)),
    item(1063, "White Vest Of No One", **dict(GEAR, Quality=1)),
    item(1064, "White Shirt Dropped", **dict(GEAR, Quality=1, InventoryType=4)),
    item(1065, "White Vest Fished", **dict(GEAR, Quality=1)),
    item(1066, "Grey Vest Dropped", **dict(GEAR, Quality=0)),
    item(1067, "Test White Vest Dropped", **dict(GEAR, Quality=1)),
    item(1070, "Blue Card", Quality=3),
    item(1071, "Purple Blade Of A Chest", Quality=4, **{"class": 12}),
    item(1072, "Green Gem Dropped", Quality=2, **{"class": 7}),
    item(1073, "Blue Card Of No One", Quality=3),
    item(1080, "Linen Sources", **{"class": 7}),
    item(1081, "Quest Thing", **{"class": 12}),
    item(1082, "Provided Thing", **{"class": 12}),
    item(1083, "Starter Letter", **{"class": 12}),
    item(1084, "Attune Key", **{"class": 13}),
    item(1085, "White Vest Sold", **dict(GEAR, Quality=1)),
]
SPELLS = [
    aura(501, (13, 126, 20), (135, 0, 37)),           # spd, heal
    aura(502, (13, 4, 7), (13, 20, 3)),               # spd_fire 7+3, spd_frost 3
    aura(503, (52, 0, 1), (54, 0, 2), (71, 126, 1)),  # crit, hit, scrit
    aura(504, (85, 0, 5), (22, 1, 50), (30, 95, 7)),  # mp5, arm, def
    aura(505, (30, 356, 15)),                         # fishing: not a stat -> e505
    aura(506, (71, 32, 1)),                           # shadow crit only -> e506
    aura(507, (13, 1, 5)),                            # physical damage only -> e507
    aura(508, (30, 173, 3), (22, 126, 10)),           # ws173, every resistance
    aura(509, (52, 0, 1), (56, 0, 0)),                # crit + an aura the stats lack -> e509
    aura(510, (24,)), aura(511, (2,)),
    aura(512, (99, 0, 154), Stances=145),             # apferal
    aura(513, (99, 0, 20), (124, 0, 20)),             # ap, rap
    aura(514, (123, 0, -10)),                         # spen 10
    aura(515, (7, 0, 4)),                             # unknown aura 7 -> e515 and sta stays -4
    aura(520, (78, 0, 60)), aura(521, (97,)),
    aura(530, (36,), EffectTriggerSpell1=540), aura(531, (36,), EffectTriggerSpell1=541),
    aura(532, (36,), EffectTriggerSpell1=542),
    aura(540, (24,)), aura(541, (53,)), aura(542, (2,)),
]
CREATURES = [{"Entry": 1, "LootId": 10}, {"Entry": 2, "LootId": 0}, {"Entry": 3, "LootId": 30}]
CREATURE_LOOT = [
    {"entry": 10, "item": 1060, "ChanceOrQuestChance": "0.02", "mincountOrRef": 1},
    {"entry": 10, "item": 1064, "ChanceOrQuestChance": "2", "mincountOrRef": 1},
    {"entry": 10, "item": 1066, "ChanceOrQuestChance": "50", "mincountOrRef": 1},
    {"entry": 10, "item": 1067, "ChanceOrQuestChance": "5", "mincountOrRef": 1},
    {"entry": 10, "item": 1072, "ChanceOrQuestChance": "5", "mincountOrRef": 1},
    {"entry": 10, "item": 0, "ChanceOrQuestChance": "100", "mincountOrRef": -900},
    {"entry": 20, "item": 1073, "ChanceOrQuestChance": "5", "mincountOrRef": 1},  # no creature has LootId 20
]
REFERENCES = [
    {"entry": 900, "item": 1061, "ChanceOrQuestChance": "0", "mincountOrRef": 1},
    {"entry": 900, "item": 0, "ChanceOrQuestChance": "100", "mincountOrRef": -901},
    {"entry": 901, "item": 1070, "ChanceOrQuestChance": "0", "mincountOrRef": 1},
    {"entry": 901, "item": 0, "ChanceOrQuestChance": "100", "mincountOrRef": -900},  # a loop ends
]
OBJECTS = [{"entry": 5, "type": 3, "data1": 50}, {"entry": 6, "type": 25, "data1": 60},
           {"entry": 7, "type": 2, "data1": 50}]
OBJECT_LOOT = [
    {"entry": 50, "item": 1062, "ChanceOrQuestChance": "100", "mincountOrRef": 1},
    {"entry": 50, "item": 1071, "ChanceOrQuestChance": "100", "mincountOrRef": 1},
    {"entry": 60, "item": 1065, "ChanceOrQuestChance": "10", "mincountOrRef": 1},
]


def item_snapshot(folder, items=ITEMS, spells=SPELLS):
    os.makedirs(folder)
    write_table(folder, "world.item_template", ITEM_COLUMNS, items)
    write_table(folder, "world.spell_template", SPELL_COLUMNS, spells)
    write_table(folder, "world.creature_template", ["Entry", "LootId"], CREATURES)
    write_table(folder, "world.creature_loot_template", LOOT_COLUMNS, CREATURE_LOOT)
    write_table(folder, "world.reference_loot_template", LOOT_COLUMNS, REFERENCES)
    write_table(folder, "world.gameobject_template", ["entry", "type", "data1"], OBJECTS)
    write_table(folder, "world.gameobject_loot_template", LOOT_COLUMNS, OBJECT_LOOT)
    with open(os.path.join(folder, "meta.json"), "w", encoding="utf-8") as fh:
        fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)


def quest(starts="", req="", provided=""):
    fields = ["Q", "1", "1"] + [""] * 25
    fields[12], fields[14], fields[24] = starts, req, provided
    return "|".join(fields)


OTHER_FILES = {
    "Sources.lua": ('LD.sources = {\n[1030]="v",\n[1031]="v",\n[1032]="q9",\n[1080]="n1:5",\n[1085]="v",\n'
                    '[7777]="v",\n}\n'),
    "Quests.lua": 'LD.quests = {\n[1]="%s",\n[2]="%s",\n}\n' % (quest("i1083,n5", "1081:3,1080:1"),
                                                                 quest("n5", "", "1082")),
    "Attunements.lua": 'LD.attunes = {\nkey="key|keys|both|x|1-60|1|1084,1081",\n}\n',
}
NOTES_JSON = '{"itemNotes": {"1001": "A \\"robe\\".", "1010": "Shield."}, "roleNotes": {}}\n'

itmp = tempfile.mkdtemp(prefix="lootdata-items-")
isnap_dir = os.path.join(itmp, "snap")
item_snapshot(isnap_dir)
idata = os.path.join(itmp, "data")
os.makedirs(idata)
for name, text in OTHER_FILES.items():
    with open(os.path.join(idata, name), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
notes_path = os.path.join(itmp, "notes.json")
with open(notes_path, "w", encoding="utf-8") as fh:
    fh.write(NOTES_JSON)
isnap = common.Snapshot(isnap_dir)
text = items_gen.generate(isnap, lambda p: common.read(idata, p), notes_path)["Items.lua"]
records = luaread.assignment(text, "items")


def rec(entry):
    return records.get(entry)


check("items: every field", rec(1001), "Plain Robe|2|4|1|5|10|5|||1|165:200|||1|||4000|529:5|7")
check("items: quotes in a name", rec(1002), 'The "Masked" One|2|4|1|5|10|5|||0')
ok("items: quotes written escaped", '[1002]="The \\"Masked\\" One|' in text)
check("items: masks kept", rec(1003), "Masks|2|4|1|5|10|5|8|77|0")
check("items: mask 0 is empty", rec(1004), "Mask Zero|2|4|1|5|10|5|||0")
check("items: a mask without a needed bit stays", rec(1005), "Masks Without Bit|2|4|1|5|10|5|1502|254|0")
check("items: own stats, armor, resistance, block", rec(1010),
      "Stat Shield|2|4|1|5|10|5|||0||arm=100,blk=6,fire=10,sta=7,str=3")
check("items: equip spells add up", rec(1011),
      "Spell Ring|2|4|1|11|10|5|||0||arm=50,crit=1,def=7,heal=37,hit=2,mp5=5,scrit=1,spd=20,spd_fire=10,spd_frost=3")
check("items: equip spells the stats lack", rec(1012),
      "Odd Ring|2|4|1|11|10|5|||0||arcane=10,fire=10,frost=10,holy=10,nature=10,shadow=10,ws173=3|||e505,e506,e507")
check("items: spells in slot order, a mixed equip spell listed", rec(1013),
      "Mixed Blade|2|4|1|13|10|5|||0||crit=1|||e509,u510,p511")
check("items: feral attack power", rec(1014), "Feral Staff|2|4|1|17|10|5|||0||ap=20,apferal=154,rap=20")
check("items: spell penetration, a spell the table lacks", rec(1015),
      "Penetrating Cowl|2|4|1|1|10|5|||0||spen=10|||e599")
check("items: unknown aura listed, the stat kept", rec(1016), "Zero Sum|2|4|1|5|10|5|||0||sta=-4|||e515")
check("items: damage rounded half to even", rec(1020), "Halves|2|4|1|13|10|5|||0|||20-34@3000")
check("items: more damage ranges with their school", rec(1021),
      "Twin Blades|2|4|1|13|10|5|||0|||162-169+60-40:5+1-2:6@1500")
check("items: no maximum, no weapon", rec(1022), "No Damage|2|4|1|13|10|5|||0")
check("items: unique bag", rec(1030), "Unique Bag|3|15|0|18|10|5|||0||||||UB18|1")
check("items: mount", rec(1031), "Mount|3|15|0|0|10|5|||0|||||u520|UM")
check("items: companion", rec(1032), "Whistle|3|15|0|0|10|5|||0|||||u521|P")
check("items: recipe teaches a craft", rec(1040), "Recipe: Stew|1|9|5|0|10|5|||0|||||u530|||||540")
check("items: recipe teaches an enchant", rec(1041), "Formula: Shine|1|9|8|0|10|5|||0|||||u531|||||541")
check("items: a class book is left out", rec(1042), None)
check("items: leftovers by name", [rec(e) is not None for e in (1043, 1050, 1051, 1052, 1053, 1054, 1067)],
      [False, False, True, False, False, True, False])
check("items: shirt, tabard, bag and ammo are no gear",
      [rec(e) is not None for e in (1055, 1056, 1057, 1058, 1059)], [False, False, False, False, True])
check("items: white gear that drops",
      [rec(e) is not None for e in (1060, 1061, 1062, 1063, 1064, 1065, 1066)],
      [True, True, True, False, False, False, False])
check("items: blue and up from a creature only",
      [rec(e) is not None for e in (1070, 1071, 1072, 1073)], [True, False, False, False])
check("items: named by the other files",
      [rec(e) is not None for e in (1080, 1081, 1082, 1083, 1084, 1085)], [True] * 6)
check("items: a named item item_template lacks", rec(7777), None)
check("items: sorted by id", list(records), sorted(records))
check("items: notes", luaread.assignment(text, "itemNotes"), {1001: 'A "robe".', 1010: "Shield."})
lines = text.split("\n")
check("items: the head", lines[:6], [common.header(COMMIT), "", "local LD = EldoUI_LootData",
                                     "if not LD then return end", '-- itemID = "%s"' % items_gen.FIELDS,
                                     "LD.items = {"])
check("items: the tail", lines[-7:-4], ["}", "-- our own short notes (tools/lootdata/overrides/notes.json)",
                                         "LD.itemNotes = {"])
check("items: ends with a line break", lines[-2:], ["}", ""])
check("items: notes fit", items_gen.warnings(isnap, lambda p: text, notes_path), [])

with open(notes_path, "w", encoding="utf-8") as fh:
    fh.write('{"itemNotes": {"1001": "x", "1063": "y", "9": "z"}}\n')
check("items: a note on an item LD.items lacks", items_gen.warnings(isnap, lambda p: text, notes_path),
      ["overrides/notes.json: item 9 has a note but is not in LD.items",
       "overrides/notes.json: item 1063 has a note but is not in LD.items"])

# through generate.py: warning exit 1 (written anyway), errors exit 2
items_gen.NOTES = notes_path
iargv = ["--db", isnap_dir, "--out", idata, "--only", "items"]
result, out_text = quiet(G.main, iargv)
check("items: a warning is exit 1", (result, "WARNING: overrides/notes.json: item 1063" in out_text), (1, True))
ok("items: written anyway", os.path.exists(os.path.join(idata, "Items.lua")))
with open(notes_path, "w", encoding="utf-8") as fh:
    fh.write(NOTES_JSON)
result, out_text = quiet(G.main, iargv + ["--check"])
check("items: --check on what it wrote, notes changed", result, 1)
quiet(G.main, iargv)
result, out_text = quiet(G.main, iargv + ["--check"])
check("items: --check clean", (result, "0 of 1 files differ" in out_text), (0, True))
for label, bad in [("an unknown stat type", item(1099, "Mana Gear", stat_type1=0, stat_value1=5, **GEAR)),
                   ("an unknown trigger", item(1099, "Soul Gear", **dict(GEAR, **equip((501, 4)))))]:
    bad_dir = os.path.join(itmp, "bad%d" % len(label))
    item_snapshot(bad_dir, ITEMS + [bad])
    result, out_text = quiet(G.main, ["--db", bad_dir, "--out", idata, "--only", "items"])
    check("items: %s is an error" % label, (result, "item 1099" in out_text), (2, True))
os.remove(os.path.join(idata, "Sources.lua"))
result, out_text = quiet(G.main, iargv)
check("items: Sources.lua missing is an error", result, 2)
items_gen.NOTES = os.path.join(HERE, "overrides", "notes.json")
shutil.rmtree(itmp)

# ----------------------------------------------------------------------
# gen/loot.py: drop chances
# ----------------------------------------------------------------------
LOOT_ROWS = ["entry", "item", "ChanceOrQuestChance", "groupid", "mincountOrRef", "maxcount", "condition_id"]


def lrow(entry, item, chance, group=0, ref=0, maxcount=1, condition=0):
    return {"entry": entry, "item": 0 if ref else item, "ChanceOrQuestChance": chance, "groupid": group,
            "mincountOrRef": -ref if ref else 1, "maxcount": maxcount, "condition_id": condition}


CLOOT = [
    lrow(100, 1, "25"), lrow(100, 2, "-80"),
    # group 1: an own chance, two rows share the rest; the world drop reference does not count
    lrow(100, 3, "20", 1), lrow(100, 4, "0", 1), lrow(100, 5, "0", 1), lrow(100, 0, "10", 1, ref=60001),
    lrow(100, 6, "0", 2), lrow(100, 7, "0", 2),                      # group 2: two rows share 100
    lrow(100, 0, "100", ref=200, maxcount=2),                          # 4 items, 2 rolls
    lrow(100, 12, "5"), lrow(100, 0, "100", ref=201, maxcount=3),     # direct and reference
    lrow(100, 0, "5", ref=202), lrow(100, 0, "100", ref=203, maxcount=3),  # two references: the best
    lrow(100, 0, "13.5", ref=204),                                     # 13.5 / 18 = 0.75 exactly
    lrow(100, 32, "0.04"), lrow(100, 33, "0.06"), lrow(100, 38, "0.25"),
    lrow(100, 0, "50", ref=205), lrow(100, 0, "100", ref=207),
    lrow(100, 36, "100", condition=9), lrow(100, 0, "100", ref=209),
    lrow(101, 50, "0", 1), lrow(101, 51, "60", 1), lrow(101, 52, "50", 1),  # own chances over 100: nothing left
]
RLOOT = ([lrow(200, i, "0", 1) for i in (8, 9, 10, 11)] + [lrow(201, 12, "10"), lrow(202, 13, "0", 1),
         lrow(203, 13, "2.5")] + [lrow(204, i, "0", 1) for i in range(14, 32)]
         + [lrow(205, 0, "50", ref=206), lrow(206, 34, "100"), lrow(207, 0, "100", ref=208),
            lrow(208, 35, "100"), lrow(208, 0, "100", ref=207), lrow(209, 37, "-50", condition=10),
            lrow(60001, 99, "100")])
OLOOT = [lrow(300, 40, "-100")]
ltmp = tempfile.mkdtemp(prefix="lootdata-loot-")
write_table(ltmp, "world.creature_loot_template", LOOT_ROWS, CLOOT)
write_table(ltmp, "world.reference_loot_template", LOOT_ROWS, RLOOT)
write_table(ltmp, "world.gameobject_loot_template", LOOT_ROWS, OLOOT)
write_table(ltmp, "world.conditions", ["condition_entry", "type", "value1"],
            [{"condition_entry": 9, "type": 12, "value1": 8}, {"condition_entry": 10, "type": 26, "value1": 141},
             {"condition_entry": 11, "type": 7, "value1": 333}])
with open(os.path.join(ltmp, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
lt = loot_gen.Loot(common.Snapshot(ltmp))
lc = lt.chances("creature", 100)
lf = {item: loot_gen.format_chance(c) for item, c in lc.items()}
check("loot: group 0 as it is, quest negative", (lf[1], lf[2]), ("25", "-80"))
check("loot: group with an own chance; the rest shared; world reference left out",
      (lf[3], lf[4], lf[5]), ("20", "40", "40"))
check("loot: group without own chances", (lf[6], lf[7]), ("50", "50"))
check("loot: maxcount 2 is at least once in two rolls", [lf[i] for i in (8, 9, 10, 11)], ["43.8"] * 4)
check("loot: a direct row and a reference combine", lf[12], "30.7")
check("loot: two references, the better one", lf[13], "7.3")
check("loot: 0.75 rounds half up (exact fractions)", (lf[14], lf[31]), ("0.8", "0.8"))
check("loot: the least is 0.05, else one decimal, half up", (lf[32], lf[33], lf[38]), ("0.05", "0.1", "0.3"))
check("loot: nested references multiply", lf[34], "25")
check("loot: a reference loop ends", lf[35], "100")
check("loot: the world drop table is not followed", 99 in lc, False)
check("loot: event rows", (lc[36].event, lc[37].event, lc[37].quest, lc[1].event), (True, True, True, False))
check("loot: own chances over 100 leave the shared rows nothing",
      {i: loot_gen.format_chance(c) for i, c in lt.chances("creature", 101).items()},
      {50: "0", 51: "60", 52: "50"})
check("loot: objects", {i: loot_gen.format_chance(c) for i, c in lt.chances("object", 300).items()}, {40: "-100"})
check("loot: an empty table", lt.chances("creature", 999), {})
check("loot: round_percent", [loot_gen.round_percent(loot_gen.Chance(direct=common_f)) for common_f in
                              (Fraction(1, 2), Fraction(1, 1000), Fraction(0), Fraction(1, 8))], [50.0, 0.1, 0.0, 12.5])
shutil.rmtree(ltmp)

# ----------------------------------------------------------------------
# gen/creatures.py: which items LD.loot lists
# ----------------------------------------------------------------------
ctmp = tempfile.mkdtemp(prefix="lootdata-creatures-")
CITEMS = [
    item(1, "Grey Junk", Quality=0), item(2, "Quest Paw"), item(3, "Unnamed Quest Thing"),
    item(4, "Named Quest Item", **{"class": 12}), item(5, "Unnamed Quest Item", **{"class": 12}),
    item(6, "Named Key", **{"class": 13}), item(7, "White Vest", **dict(GEAR, Quality=1)),
    item(8, "Linen", **{"class": 7}), item(9, "Green Blade", **dict(GEAR, InventoryType=13)),
    item(10, "World Green", **GEAR), item(11, "Green Gem", Quality=2, **{"class": 7}),
    item(12, "Named Green Gem", Quality=2, **{"class": 7}), item(13, "Blue Card", Quality=3, **{"class": 15}),
    item(14, "Purple Card", Quality=4, **{"class": 15}), item(15, "Event Hat", **GEAR),
    item(16, "Low White Item", **{"class": 12}), item(17, "Green Key", Quality=2, **{"class": 13}),
    item(18, "Rare Gem", Quality=2, **{"class": 7}),
]
CTEMPLATES = [{"Entry": 1, "LootId": 1, "Rank": 0}, {"Entry": 2, "LootId": 1, "Rank": 4},
              {"Entry": 3, "LootId": 1, "Rank": 1}] + [{"Entry": e, "LootId": 9, "Rank": 0} for e in (10, 11, 12)]
CLROWS = ([lrow(1, i, c) for i, c in [(1, "50"), (2, "-80"), (3, "-50"), (4, "5"), (5, "5"), (6, "1"), (7, "5"),
                                      (8, "30"), (9, "1"), (10, "1"), (11, "1"), (12, "1.5"), (12, "1.5"),
                                      (13, "1"), (14, "0.5"), (16, "0.5"), (17, "1"), (18, "1")]]
          + [lrow(1, 15, "100", condition=9), lrow(1, 10, "1"), lrow(1, 11, "5"), lrow(9, 13, "0.1"),
             lrow(9, 12, "1"), lrow(9, 17, "1"), lrow(9, 14, "0.5"), lrow(1, 0, "100", ref=60001)])
write_table(ctmp, "world.item_template", ITEM_COLUMNS, CITEMS)
write_table(ctmp, "world.creature_template", ["Entry", "LootId", "Rank"], CTEMPLATES)
write_table(ctmp, "world.creature_loot_template", LOOT_ROWS, CLROWS)
write_table(ctmp, "world.reference_loot_template", LOOT_ROWS, [lrow(60001, 10, "100")])
write_table(ctmp, "world.gameobject_loot_template", LOOT_ROWS, [])
write_table(ctmp, "world.conditions", ["condition_entry", "type"], [{"condition_entry": 9, "type": 12}])
# creature 1 has its spawn on map 0, 10-12 in the open world as well (3 droppers of 13, 12 and 17), 2 in a dungeon
write_table(ctmp, "world.creature", ["guid", "id", "map"],
            [{"guid": 1, "id": 1, "map": 0}, {"guid": 2, "id": 2, "map": 36}, {"guid": 3, "id": 3, "map": 36},
             {"guid": 10, "id": 10, "map": 1}, {"guid": 11, "id": 11, "map": 1}, {"guid": 12, "id": 0, "map": 1},
             {"guid": 13, "id": 12, "map": 1}])
write_table(ctmp, "world.creature_spawn_entry", ["guid", "entry"], [{"guid": 12, "entry": 12}, {"guid": 99, "entry": 12}])
write_table(ctmp, "world.spawn_group", ["Id", "Type"], [{"Id": 1, "Type": 0}, {"Id": 2, "Type": 1}])
write_table(ctmp, "world.spawn_group_entry", ["Id", "Entry"], [{"Id": 1, "Entry": 3}, {"Id": 2, "Entry": 3}])
write_table(ctmp, "world.spawn_group_spawn", ["Id", "Guid"], [{"Id": 1, "Guid": 2}, {"Id": 2, "Guid": 1}])
with open(os.path.join(ctmp, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
CDATA = {
    "World.lua": 'LD.worldDrops = {\n[10]="1-10:0.05",\n}\n',
    "Quests.lua": 'LD.quests = {\n[1]="%s",\n}\n' % quest("i4", "1:1,2:5,12:1,16:1,18:1"),
    "Attunements.lua": 'LD.attunes = {\nkey="key|keys|both|x|1-60|1|6",\n}\n',
    "Instances.lua": 'LD.instances = {\nx={bosses={{npc=3}},name="X"},\n}\n',
}
csnap = common.Snapshot(ctmp)
guids, gmaps = creatures_gen.spawn_guids(csnap)
check("creatures: spawns are distinct guids from creature, spawn entries and creature groups",
      {npc: sorted(g) for npc, g in guids.items()}, {1: [1], 2: [2], 3: [2, 3], 10: [10], 11: [11], 12: [12, 13]})
crule = creatures_gen.LootRule(csnap, CDATA.get)
centry = {npc: creatures_gen.loot_text(crule.entry(npc)) for npc in (1, 2, 3, 10)}
check("creatures: a normal creature: quest drops and quest items named, gear, no world green, no junk",
      centry[1], "2:-80,4:5,6:1,9:1,18:1,14:0.5")
check("creatures: white gear from a rare and from an instance boss", (centry[2], centry[3]),
      ("2:-80,4:5,7:5,6:1,9:1,18:1,14:0.5",) * 2)
check("creatures: below 2 %, items 3 or more open-world creatures drop, unless epic", centry[10], "14:0.5")
check("creatures: the open-world droppers", [crule.open_world.get(i) for i in (12, 13, 14, 17, 18)], [4, 4, 4, 4, 1])
for label, npc, item, want in [("a grey item", 1, 1, False), ("an unnamed quest drop", 1, 3, False),
                               ("an unnamed quest item", 1, 5, False), ("linen", 1, 8, False),
                               ("a world drop below 2 %", 1, 10, False), ("a green gem nobody names", 1, 11, False),
                               ("an event row", 1, 15, False), ("white below 1 %", 1, 16, False),
                               ("white gear from a normal creature", 1, 7, False)]:
    check("creatures: not %s" % label, crule.keep(npc, item, crule.loot.chances("creature", 1)[item]), want)
csection = creatures_gen.loot_section(csnap, CDATA.get, [10, 3, 1])
check("creatures: the LD.loot block", csection,
      [creatures_gen.LOOT_HEAD, "LD.loot = {", '[1]="2:-80,4:5,6:1,9:1,18:1,14:0.5",',
       '[3]="2:-80,4:5,7:5,6:1,9:1,18:1,14:0.5",', '[10]="14:0.5",', "}"])
shutil.rmtree(ctmp)

# ----------------------------------------------------------------------
# The repository: Core.lua is what core makes of the other files
# ----------------------------------------------------------------------
data = os.path.join(ROOT, "EldoUI_LootData")
repo_core = common.read(data, "Core.lua")
commit = luaread.assignment(repo_core, "commit")
build = luaread.assignment(repo_core, "build")


class RepoSnapshot:
    meta = {"commit": commit, "date": build, "source": "cmangos/classic-db"}
    commit = meta["commit"]


check("repository: Core.lua", core.generate(RepoSnapshot, lambda p: common.read(data, p))["Core.lua"], repo_core)
for module in G.GENERATORS:
    for path in module.OUTPUTS:
        with open(os.path.join(data, path), encoding="utf-8") as fh:
            first = fh.readline().rstrip("\n")
        check("repository: %s names its generator" % path, first, common.header(commit))
for name in sorted(os.listdir(os.path.join(HERE, "overrides"))):
    if name.endswith(".json"):
        ok("overrides/%s: named in extract.SPECS" % name, name in extract.SPECS)

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
