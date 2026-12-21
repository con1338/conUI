#!/usr/bin/env python3
"""Offline tests of the loot data generators (tools/lootdata/generate.py,
tools/lootdata/gen/, export.py, overrides/extract.py): no MariaDB, no network.

  python3 tools/lootdata/test_generate.py

The snapshot is tools/lootdata/fixtures/snapshot/ (small TSVs and meta.json,
the format export.py writes); a stand-in data folder in a temporary folder
takes --check and the writing run.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import contextlib
import gzip
import io
import math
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
from gen import common, core, creatures as creatures_gen, items as items_gen, locale as locale_gen  # noqa: E402
from gen import loot as loot_gen, luaread, overrides as overrides_gen  # noqa: E402
from gen import quests as quests_gen, recipes as recipes_gen, sources as sources_gen, vendors as vendors_gen  # noqa: E402
from gen import camps as camps_gen, services as services_gen, spawns as spawns_gen, world as world_gen  # noqa: E402
from gen import attunements as attunements_gen, events as events_gen, instances as instances_gen  # noqa: E402
from gen import gold as gold_gen, inputs as inputs_gen, routes as routes_gen  # noqa: E402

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
check("lua_string: carriage return and tab", common.lua_string("a\rb\tc"), '"a\\rb\tc"')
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

check("header_commit: ours and EldoUI's first line",
      (common.header_commit(common.header(COMMIT) + "\nx"),
       common.header_commit(common.header(COMMIT).replace("generate.py", "gen_lootdata.py")),
       common.header_commit("-- old header\n"), common.header_commit("x\n" + common.header(COMMIT))),
      (COMMIT, COMMIT, None, None))
check("same_commit: short and full", (common.same_commit("0123456", COMMIT), common.same_commit("0123457", COMMIT),
                                      common.same_commit(None, COMMIT)), (True, False, False))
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
COUNTS = {"crafts": 1, "events": 2, "goldMobs": 1, "instances": 1, "items": 3, "journey": 1, "mobs": 2, "quests": 1,
          "vendors": 1}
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
        "LD.format = 2",
        'LD.commit = "%s"' % commit,
        'LD.build = "%s"' % date,
        'LD.source = "cmangos/classic-db"',
        "LD.counts = {%s}" % ",".join("%s=%d" % (k, counts[k]) for k in sorted(counts)),
        ""])


out = os.path.join(tmp, "data")
data_folder(out, COUNTS)
# overrides/version.json for the fixture's commit (the repository's names another)
VERSION_JSON = os.path.join(tmp, "version.json")
with open(VERSION_JSON, "w", encoding="utf-8") as fh:
    fh.write('{"version": "1.8.0", "attuneVersion": "1.8.0-x", "commit": "%s", "why": "test"}\n' % COMMIT)
REPO_VERSION_FILE = core.VERSION_FILE
core.VERSION_FILE = VERSION_JSON
made = core.generate(snap, lambda p: common.read(out, p))
check("core: the file", made, {"Core.lua": expected_core(COUNTS)})
check("generate: core last", G.GENERATORS[-1], core)
check("generate: pick", [m.NAME for m in G.pick("core")], ["core"])
raises("generate: unknown generator", ValueError, G.pick, "core,nope")
check("generate: generator_for", (G.generator_for("Core.lua"), G.generator_for("Items.lua"),
                                  G.generator_for("Journey.lua"), G.generator_for("Sources.lua"),
                                  G.generator_for("Spawns.lua"), G.generator_for("Locale/deDE.lua"),
                                  G.generator_for("Routes.lua")),
      ("core", "items", "quests", "sources", "spawns", "locale", "routes"))
check("generate: the order of GENERATORS", [m.NAME for m in G.GENERATORS],
      ["attunements", "instances", "quests", "vendors", "recipes", "world", "creatures", "events", "spawns",
       "services", "sources", "items", "routes", "gold", "locale", "core"])

# The core fixture has only item_template; items has its own tests below.
argv = ["--db", FIXTURE, "--data", out, "--only", "core"]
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
summary = os.path.join(tmp, "summary.md")
result, text = quiet(G.main, argv + ["--check", "--summary", summary])
with open(summary, encoding="utf-8") as fh:
    summary_text = fh.read()
check("--summary: the result", (result, summary_text.splitlines()[:5]), (1, [
    "classic-db `0123456`: 1 von 1 Dateien weichen ab.", "", "| Datei | Generator | Ergebnis |", "|---|---|---|",
    "| `Core.lua` | core | **+1 −1 Zeilen**, nur die erste Zeile |"]))
result, text = quiet(G.main, ["--db", os.path.join(tmp, "nope"), "--data", out, "--check", "--summary", summary])
with open(summary, encoding="utf-8") as fh:
    ok("--summary: an error is appended", "**Fehler (Exit-Code 2):**" in fh.read().split(summary_text, 1)[1])
check("--summary: the files in order", [line.split("`")[1] for line in G.summary_text(
    COMMIT, {"b.lua": "", "Core.lua": "", "a/z.lua": ""}, [], [], True).splitlines() if line.startswith("| `")],
    ["Core.lua", "a/z.lua", "b.lua"])
check("--summary: the warnings", G.summary_text(COMMIT, {"Core.lua": ""}, [], ["x is off"], True).split("\n\n")[2],
      "**Warnungen:**\n- x is off")
saved_run = G.run
for exc, want in ((OSError("disk"), "**Fehler (Exit-Code 2):** OSError: disk"),
                  (ZeroDivisionError("odd"), "**Fehler (Exit-Code 2):** unerwartet ZeroDivisionError: odd")):
    def failing(*_a, _exc=exc, **_k):
        raise _exc
    G.run = failing
    s2 = os.path.join(tmp, "summary-%s.md" % type(exc).__name__)
    result, text = quiet(G.main, argv + ["--check", "--summary", s2])
    with open(s2, encoding="utf-8") as fh:
        check("--summary: %s" % type(exc).__name__, (result, fh.read().strip()), (2, want))
G.run = saved_run
wout = os.path.join(tmp, "write-out")
s3 = os.path.join(tmp, "summary-write.md")
result, text = quiet(G.main, argv + ["--out", wout, "--summary", s3])
with open(s3, encoding="utf-8") as fh:
    check("--summary: writing says written", (result, fh.read().splitlines()[0]),
          (0, "classic-db `0123456`: 1 von 1 Dateien geschrieben."))
result, text = quiet(G.main, argv + ["--check", "--summary", tmp])
check("--summary: a summary that cannot be written is exit 2", (result, "error: --summary" in text), (2, True))
result, text = quiet(G.main, argv + ["--check", "--lines", "0"])
ok("--check --lines 0: no diff lines", "@@" not in text and "…" in text)
check("--check: file untouched", common.read(out, "Core.lua"), before)

with open(VERSION_JSON, "w", encoding="utf-8") as fh:
    fh.write('{"version": "1.8.0", "attuneVersion": "1.8.0-x", "commit": "fedcba9876", "why": "test"}\n')
result, text = quiet(G.main, argv + ["--check"])
check("version: a snapshot of another commit than version.json is a warning",
      (result, "WARNING: overrides/version.json: LD.version 1.8.0 and attuneVersion 1.8.0-x were set for classic-db "
               "fedcba9, the snapshot is 0123456: check LD.version and attuneVersion" in text), (1, True))
with open(VERSION_JSON, "w", encoding="utf-8") as fh:
    fh.write('{"version": "1.8.0", "attuneVersion": "1.8.0-x", "commit": "%s", "why": "test"}\n' % COMMIT)
with open(os.path.join(out, "Attunements.lua"), "w", encoding="utf-8") as fh:
    fh.write('LD.attuneVersion = "1.8.0-y"\n')
result, text = quiet(G.main, argv + ["--check"])
check("version: Attunements.lua with another attuneVersion is a warning",
      (result, "WARNING: overrides/version.json: attuneVersion 1.8.0-x, Attunements.lua has 1.8.0-y" in text), (1, True))
with open(os.path.join(out, "Attunements.lua"), "w", encoding="utf-8") as fh:
    fh.write('LD.attuneVersion = "1.8.0-x"\n')
result, text = quiet(G.main, argv + ["--check"])
check("version: the same attuneVersion: no warning", "WARNING" in text, False)
os.remove(os.path.join(out, "Attunements.lua"))
with open(VERSION_JSON, "w", encoding="utf-8") as fh:
    fh.write('{"version": "1.8.0", "attuneVersion": "1.8.0-x", "commit": "%s"}\n' % COMMIT)
result, text = quiet(G.main, argv + ["--check"])
check("version: version.json without why is exit 2", (result, "overrides/version.json: key 'why' missing" in text),
      (2, True))
with open(VERSION_JSON, "w", encoding="utf-8") as fh:
    fh.write('{"version": "1.8.0", "attuneVersion": "1.8.0-x", "commit": "%s", "why": "test"}\n' % COMMIT)
check("version: the repository's version.json is for LD.commit of Core.lua",
      common.same_commit(core.version(REPO_VERSION_FILE)["commit"],
                         luaread.assignment(common.read(os.path.join(ROOT, "EldoUI_LootData"), "Core.lua"), "commit")),
      True)

os.rename(os.path.join(out, "Items.lua"), os.path.join(out, "Items.bak"))
result, text = quiet(G.main, argv)
check("error: a file core counts is missing", result, 2)
check("error: nothing written", common.read(out, "Core.lua"), before)
os.rename(os.path.join(out, "Items.bak"), os.path.join(out, "Items.lua"))
result, text = quiet(G.main, ["--db", os.path.join(tmp, "nope"), "--data", out])
check("error: no snapshot", (result, "no meta.json" in text), (2, True))
check("error: nothing written either", common.read(out, "Core.lua"), before)
result, text = quiet(G.main, argv[:-2] + ["--only", "nope"])
check("error: unknown --only", result, "exit 2")

# ----------------------------------------------------------------------
# overrides/extract.py
# ----------------------------------------------------------------------
with open(os.path.join(out, "Items.lua"), "a", encoding="utf-8", newline="\n") as fh:
    fh.write('LD.itemNotes = {\n[19019]="A \\"note\\"."\n}\n')
ov = os.path.join(tmp, "overrides")
result, text = quiet(extract.main, ["--data", out, "--out", ov, "--only", "notes"])
check("extract: exit 0", result, 0)
check("extract: notes.json", common.read(ov, "notes.json"), '{\n "itemNotes": {\n  "19019": "A \\"note\\"."\n }\n}\n')
check("extract: no phases.json any more (format 2)", "phases.json" in extract.SPECS, False)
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
core.VERSION_FILE = REPO_VERSION_FILE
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


def quest_templates(folder, provided=None):
    """world.quest_template with only SrcItemId ({quest: item}): what
    inputs.quest_items() reads for the quests of a stand-in Quests.lua."""
    write_table(folder, "world.quest_template", ["entry", "SrcItemId"],
                [{"entry": q, "SrcItemId": i} for q, i in sorted((provided or {}).items())])


def has_quest_templates(folder):
    """A stand-in snapshot without world.quest_template gets an empty one."""
    if not os.path.exists(os.path.join(folder, "world.quest_template.tsv")):
        quest_templates(folder)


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
    item(1017, "Use Ring", **dict(GEAR, InventoryType=11, **equip((501, 0), (513, 2)))),  # use and hit: no stats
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
    item(1086, "White Vest World Drop", **dict(GEAR, Quality=1)),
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
    {"entry": 10, "item": 0, "ChanceOrQuestChance": "100", "mincountOrRef": -60010},  # a world drop table
    {"entry": 20, "item": 1073, "ChanceOrQuestChance": "5", "mincountOrRef": 1},  # no creature has LootId 20
]
REFERENCES = [
    {"entry": 900, "item": 1061, "ChanceOrQuestChance": "0", "mincountOrRef": 1},
    {"entry": 900, "item": 0, "ChanceOrQuestChance": "100", "mincountOrRef": -901},
    {"entry": 901, "item": 1070, "ChanceOrQuestChance": "0", "mincountOrRef": 1},
    {"entry": 901, "item": 0, "ChanceOrQuestChance": "100", "mincountOrRef": -900},  # a loop ends
    {"entry": 60010, "item": 1086, "ChanceOrQuestChance": "0.1", "mincountOrRef": 1},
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
    write_table(folder, "world.quest_template", ["entry", "SrcItemId"], [{"entry": 1, "SrcItemId": 0},
                                                                         {"entry": 2, "SrcItemId": 1082}])
    with open(os.path.join(folder, "meta.json"), "w", encoding="utf-8") as fh:
        fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)


def quest(starts="", req="", choice="", fixed=""):
    """An LD.quests record (25 fields); the item a quest hands out is in
    quest_template (SrcItemId), not in the record."""
    fields = ["Q", "1", "1"] + [""] * 22
    fields[11], fields[13], fields[15], fields[16] = starts, req, choice, fixed
    return "|".join(fields)


OTHER_FILES = {
    "Sources.lua": ('LD.sources = {\n[1030]="v",\n[1031]="v",\n[1032]="q9",\n[1080]="n1:5",\n[1085]="v",\n'
                    '[7777]="v",\n}\n'),
    "Quests.lua": ('LD.quests = {\n[1]="%s",\n[2]="%s",\n}\nLD.questByItem = {\n[1001]="2",\n}\n'
                   % (quest("i1083,n5", "1081:3,1080:1"), quest("n5", "", "1001:1", "1063:1"))),
    "Attunements.lua": 'LD.attunes = {\nkey="key|keys|both|x|1-60|1|1084,1081",\n}\n',
}
NOTES_JSON = '{"itemNotes": {"1001": "A \\"robe\\".", "1010": "Shield."}}\n'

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
has_quest_templates(isnap_dir)
isnap = common.Snapshot(isnap_dir)
text = items_gen.generate(isnap, lambda p: common.read(idata, p), notes_path)["Items.lua"]
records = luaread.assignment(text, "items")


def rec(entry):
    return records.get(entry)


check("items: every field", rec(1001), "Plain Robe|2|4|1|5|10|5|||1|165:200|||1||4000|529:5|7")
check("items: quotes in a name", rec(1002), 'The "Masked" One|2|4|1|5|10|5|||0')
ok("items: quotes written escaped", '[1002]="The \\"Masked\\" One|' in text)
check("items: masks kept", rec(1003), "Masks|2|4|1|5|10|5|8|77|0")
check("items: mask 0 is empty", rec(1004), "Mask Zero|2|4|1|5|10|5|||0")
check("items: a mask without a needed bit stays", rec(1005), "Masks Without Bit|2|4|1|5|10|5|1502|254|0")
check("items: own stats, armor, resistance, block", rec(1010),
      "Stat Shield|2|4|1|5|10|5|||0||arm=100,blk=6,fire=10,sta=7,str=3")
check("items: equip spells add up", rec(1011),
      "Spell Ring|2|4|1|11|10|5|||0||arm=50,crit=1,def=7,heal=37,hit=2,mp5=5,scrit=1,spd=20,spd_fire=10,spd_frost=3")
check("items: equip spells the stats show only in part: what they show", rec(1012),
      "Odd Ring|2|4|1|11|10|5|||0||arcane=10,fire=10,frost=10,holy=10,nature=10,shadow=10,ws173=3")
check("items: a mixed equip spell: its known part", rec(1013),
      "Mixed Blade|2|4|1|13|10|5|||0||crit=1")
check("items: feral attack power", rec(1014), "Feral Staff|2|4|1|17|10|5|||0||ap=20,apferal=154,rap=20")
check("items: spell penetration; a spell the table lacks adds nothing", rec(1015),
      "Penetrating Cowl|2|4|1|1|10|5|||0||spen=10")
check("items: an unknown aura adds nothing, the stat kept", rec(1016), "Zero Sum|2|4|1|5|10|5|||0||sta=-4")
check("items: use and chance-on-hit spells add no stats, even with stat auras", rec(1017),
      "Use Ring|2|4|1|11|10|5|||0")
check("items: damage rounded half to even", rec(1020), "Halves|2|4|1|13|10|5|||0|||20-34@3000")
check("items: more damage ranges with their school", rec(1021),
      "Twin Blades|2|4|1|13|10|5|||0|||162-169+60-40:5+1-2:6@1500")
check("items: no maximum, no weapon", rec(1022), "No Damage|2|4|1|13|10|5|||0")
check("items: unique bag", rec(1030), "Unique Bag|3|15|0|18|10|5|||0|||||UB18|1")
check("items: mount", rec(1031), "Mount|3|15|0|0|10|5|||0|||||UM")
check("items: companion", rec(1032), "Whistle|3|15|0|0|10|5|||0|||||P")
check("items: recipe teaches a craft", rec(1040), "Recipe: Stew|1|9|5|0|10|5|||0|||||||||540")
check("items: recipe teaches an enchant", rec(1041), "Formula: Shine|1|9|8|0|10|5|||0|||||||||541")
check("items: a class book is left out", rec(1042), None)
check("items: leftovers by name", [rec(e) is not None for e in (1043, 1050, 1051, 1052, 1053, 1054, 1067)],
      [False, False, True, False, False, True, False])
check("items: shirt, tabard, bag and ammo are no gear",
      [rec(e) is not None for e in (1055, 1056, 1057, 1058, 1059)], [False, False, False, False, True])
check("items: white gear that drops",
      [rec(e) is not None for e in (1060, 1061, 1062, 1063, 1064, 1065, 1066)],
      [True, True, True, False, False, False, False])
check("items: white gear through a world drop table 60000-60999 counts (unlike LD.loot)", rec(1086) is not None, True)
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


def idata_with(items_text, quests_text=OTHER_FILES["Quests.lua"]):
    """The data of the items fixture with this Items.lua and Quests.lua."""
    return lambda p: {"Items.lua": items_text, "Quests.lua": quests_text}.get(p) or common.read(idata, p)


check("items: notes fit; the rewards of LD.quests in LD.items are in LD.questByItem (1063 is not in LD.items)",
      items_gen.warnings(isnap, idata_with(text), notes_path), [])
# a reward that LD.items lists and LD.questByItem lacks (quests' rule no longer matches LD.items) is a warning,
# unless overrides/quests.json notQuestByItem leaves it out
no_by_item = OTHER_FILES["Quests.lua"].replace('[1001]="2",\n', "")
check("items: a reward of LD.quests in LD.items but not in LD.questByItem",
      items_gen.warnings(isnap, idata_with(text, no_by_item), notes_path),
      ["Quests.lua: item 1001 is a reward of LD.quests and in LD.items, but not in LD.questByItem (the rule of "
       "quests.listed_items() no longer matches LD.items)"])
check("items: unlisted_rewards(): choice and fixed rewards; one left out by notQuestByItem", (
    items_gen.unlisted_rewards(idata_with(text, no_by_item), {1001, 1063}, set()),
    items_gen.unlisted_rewards(idata_with(text, no_by_item), {1001, 1063}, {1001})), ([1001, 1063], [1063]))

with open(notes_path, "w", encoding="utf-8") as fh:
    fh.write('{"itemNotes": {"1001": "x", "1063": "y", "9": "z"}}\n')
check("items: a note on an item LD.items lacks", items_gen.warnings(isnap, idata_with(text), notes_path),
      ["overrides/notes.json: item 9 has a note but is not in LD.items",
       "overrides/notes.json: item 1063 has a note but is not in LD.items"])

# through generate.py: warning exit 1 (written anyway), errors exit 2
items_gen.NOTES = notes_path
iargv = ["--db", isnap_dir, "--data", idata, "--only", "items"]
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
for label, bad in [("an unknown stat type", item(1099, "Mana Gear", stat_type1=0, stat_value1=5, **GEAR))]:
    bad_dir = os.path.join(itmp, "bad%d" % len(label))
    item_snapshot(bad_dir, ITEMS + [bad])
    result, out_text = quiet(G.main, ["--db", bad_dir, "--data", idata, "--only", "items"])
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
COND_COLUMNS = ["condition_entry", "type", "value1", "value2", "value3", "value4", "flags"]


def cond(entry, kind, v1=0, v2=0, v3=0, v4=0, flags=0):
    return {"condition_entry": entry, "type": kind, "value1": v1, "value2": v2, "value3": v3, "value4": v4,
            "flags": flags}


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
    # three rows on one idol table (8 idols): 1 - (7/8)(31/32)(7/8) = 25.8 %, not the best row's 12.5 %
    lrow(102, 0, "100", ref=210), lrow(102, 0, "25", ref=210), lrow(102, 0, "100", ref=210),
    lrow(103, 0, "25", ref=210), lrow(103, 0, "-100", ref=210),
    # the reference row rolls once, then its table maxcount times: p * (1 - (1 - v)^n) = 0.5 * 0.75 = 37.5 %
    # (not 1 - (1 - p*v)^n = 43.75 %)
    lrow(104, 0, "50", ref=211, maxcount=2),
]
RLOOT = ([lrow(200, i, "0", 1) for i in (8, 9, 10, 11)] + [lrow(201, 12, "10"), lrow(202, 13, "0", 1),
         lrow(203, 13, "2.5")] + [lrow(204, i, "0", 1) for i in range(14, 32)]
         + [lrow(205, 0, "50", ref=206), lrow(206, 34, "100"), lrow(207, 0, "100", ref=208),
            lrow(208, 35, "100"), lrow(208, 0, "100", ref=207), lrow(209, 37, "-50", condition=10),
            lrow(60001, 99, "100")] + [lrow(210, i, "0", 1) for i in range(60, 68)] + [lrow(211, 70, "50")])
OLOOT = [lrow(300, 40, "-100")]
ltmp = tempfile.mkdtemp(prefix="lootdata-loot-")
write_table(ltmp, "world.creature_loot_template", LOOT_ROWS, CLOOT)
write_table(ltmp, "world.reference_loot_template", LOOT_ROWS, RLOOT)
write_table(ltmp, "world.gameobject_loot_template", LOOT_ROWS, OLOOT)
write_table(ltmp, "world.conditions", COND_COLUMNS, [cond(9, 12, 8), cond(10, 26, 141), cond(11, 7, 333)])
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
check("loot: rows on the same reference table roll it each on their own (Scarab Coffer)",
      {i: loot_gen.format_chance(c) for i, c in lt.chances("creature", 102).items()},
      {i: "25.8" for i in range(60, 68)})
check("loot: ... a quest row among them makes it a quest drop",
      {i: loot_gen.format_chance(c) for i, c in lt.chances("creature", 103).items()}, {60: "-15.2", 61: "-15.2",
                                                                                     62: "-15.2", 63: "-15.2",
                                                                                     64: "-15.2", 65: "-15.2",
                                                                                     66: "-15.2", 67: "-15.2"})
check("loot: a reference row rolls once, its table maxcount times",
      {i: loot_gen.format_chance(c) for i, c in lt.chances("creature", 104).items()}, {70: "37.5"})
check("loot: round_percent", [loot_gen.round_percent(loot_gen.Chance(direct=common_f)) for common_f in
                              (Fraction(1, 2), Fraction(1, 1000), Fraction(0), Fraction(1, 8))], [50.0, 0.1, 0.0, 12.5])
lw = {i: loot_gen.format_chance(c) for i, c in loot_gen.Loot(common.Snapshot(ltmp), world_refs=True)
      .chances("creature", 100).items()}
check("loot: world_refs follows the world drop table, also in its group", (lw[99], lw[3], lw[4], lw[5]),
      ("10", "20", "35", "35"))
lo = loot_gen.Loot(common.Snapshot(ltmp), only={4, 12, 34})
check("loot: only gives just those items, with the same chances (a group still shares what all its rows leave)",
      {i: loot_gen.format_chance(c) for i, c in lo.chances("creature", 100).items()},
      {4: "40", 12: "30.7", 34: "25"})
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
CTEMPLATES = ([{"Entry": 1, "LootId": 1, "Rank": 0}, {"Entry": 2, "LootId": 1, "Rank": 4},
               {"Entry": 3, "LootId": 1, "Rank": 1}] + [{"Entry": e, "LootId": 9, "Rank": 0} for e in (10, 11, 12)]
              # rare (2), elite rare (3) and an elite that is no instance boss (1)
              + [{"Entry": 4, "LootId": 1, "Rank": 2}, {"Entry": 5, "LootId": 1, "Rank": 3},
                 {"Entry": 6, "LootId": 1, "Rank": 1}])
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
write_table(ctmp, "world.conditions", COND_COLUMNS, [cond(9, 12)])
# creature 1 has its spawn on map 0, 10-12 in the open world as well (3 droppers of 13, 12 and 17), 2 in a dungeon
write_table(ctmp, "world.creature", ["guid", "id", "map"],
            [{"guid": 1, "id": 1, "map": 0}, {"guid": 2, "id": 2, "map": 36}, {"guid": 3, "id": 3, "map": 36},
             {"guid": 10, "id": 10, "map": 1}, {"guid": 11, "id": 11, "map": 1}, {"guid": 12, "id": 0, "map": 1},
             {"guid": 13, "id": 12, "map": 1}])
write_table(ctmp, "world.creature_spawn_entry", ["guid", "entry"], [{"guid": 12, "entry": 12}, {"guid": 99, "entry": 12}])
write_table(ctmp, "world.spawn_group", ["Id", "Type"], [{"Id": 1, "Type": 0}, {"Id": 2, "Type": 1}])
write_table(ctmp, "world.spawn_group_entry", ["Id", "Entry"], [{"Id": 1, "Entry": 3}, {"Id": 2, "Entry": 3}])
write_table(ctmp, "world.spawn_group_spawn", ["Id", "Guid"], [{"Id": 1, "Guid": 2}, {"Id": 2, "Guid": 1}])
quest_templates(ctmp)
with open(os.path.join(ctmp, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
CDATA = {
    "World.lua": 'LD.worldDrops = {\n[10]="1-10:0.05",\n}\n',
    "Quests.lua": 'LD.quests = {\n[1]="%s",\n}\n' % quest("i4", "1:1,2:5,12:1,16:1,18:1"),
    "Attunements.lua": 'LD.attunes = {\nkey="key|keys|both|x|1-60|1|6",\n}\n',
    "Instances.lua": 'LD.instances = {\nx={bosses={{npc=3}},name="X"},\n}\n',
}
has_quest_templates(ctmp)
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
check("creatures: white gear from rank 2, 3 and 4, not from an elite (1) that is no instance boss",
      [7 in dict(crule.entry(npc)) for npc in (4, 5, 2, 6, 1)], [True, True, True, False, False])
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
# gen/creatures.py: the whole file - LD.mobs, LD.tameSpells, LD.objects,
# LD.objectLoot (and LD.loot through it)
# ----------------------------------------------------------------------
mtmp = tempfile.mkdtemp(prefix="lootdata-mobs-")
MT_COLUMNS = ["Entry", "Name", "MinLevel", "MaxLevel", "Rank", "DisplayId1", "CreatureType", "Family",
              "CreatureTypeFlags", "NpcFlags", "PetSpellDataId", "LootId"]


def mob(entry, loot_id=0, **kw):
    row = {"Entry": entry, "Name": "Mob %d" % entry, "MinLevel": 10, "MaxLevel": 11, "Rank": 0,
           "DisplayId1": 1000 + entry, "CreatureType": 7, "LootId": loot_id}
    row.update(kw)
    return row


def item_row(entry, name, **kw):
    """item() of the items tests (the name item is taken by a loop there)."""
    row = {"entry": entry, "name": name, "Quality": 1, "class": 15}
    row.update(kw)
    return row


BEAST = {"CreatureType": 1, "Family": 2, "CreatureTypeFlags": 1}
MOB_ROWS = (
    [mob(1), mob(2), mob(3), mob(4), mob(5), mob(6), mob(7), mob(8), mob(9), mob(99)]
    # item 50 (8 droppers, fewer than FARM_FEW): the best 6, also below 2 %; a tie at the edge goes to the lower id
    + [mob(e, e) for e in range(101, 109)]
    # item 51 (30 droppers, FARM_FEW): below 2 % does not count
    + [mob(e, e) for e in range(300, 330)]
    # item 55 (29 droppers, one fewer): below 2 % counts
    + [mob(e, e) for e in range(340, 369)]
    + [mob(120, 120), mob(121, 121), mob(130, 130), mob(140, 140)]
    # 109: an Engineering device summons it (no farming spot, even as the best dropper of item 50);
    # item 52 (few droppers, all count): 111 a quest item summons (Dig Rat), 113 an explosive (7/2), 116 a
    # device but it has a spawn: they stay; 114 a device through spellid_2 and Effect2 (97): left out
    + [mob(109, 109, Name="Practice Dummy"), mob(111, 111, Name="Revived Rat"), mob(113, 113, Name="Sheep"),
       mob(114, 114, Name="Squirrel"), mob(116, 116, Name="Spawned Dummy")]
    + [mob(600, PetSpellDataId=7, **BEAST), mob(601, PetSpellDataId=7, **BEAST),
       mob(602, PetSpellDataId=7, NpcFlags=2, **BEAST), mob(603, PetSpellDataId=7),
       mob(604, PetSpellDataId=8, **dict(BEAST, Family=1)), mob(605, PetSpellDataId=99, **BEAST)]
    + [mob(e) for e in (500, 501, 502, 503, 510, 511, 512, 513, 514, 515, 516, 517, 518)]
    + [mob(10813, Name="Balnazzar")]
    # three open-world creatures drop the named gem 64: a creature lists it only from 2 %, a chest always
    + [mob(e, 700) for e in (701, 702, 703)])
FARM_CHANCES = {101: "30", 102: "30", 103: "20", 104: "10", 105: "5", 106: "1.5", 107: "1.5", 108: "1"}
FARM_LOOT = ([lrow(e, 50, c) for e, c in FARM_CHANCES.items()]
             + [lrow(e, 51, "1") for e in range(300, 305)] + [lrow(e, 51, "3") for e in range(305, 309)]
             + [lrow(309, 51, "1.5"), lrow(310, 51, "2")] + [lrow(e, 51, "1.5") for e in range(311, 330)]
             + [lrow(e, 55, "1") for e in range(340, 369)]
             + [lrow(120, 52, "0.5"), lrow(121, 52, "0.5"), lrow(130, 53, "1"), lrow(140, 54, "50")]
             + [lrow(109, 50, "100")] + [lrow(e, 52, "0.5") for e in (111, 113, 114, 116)]
             + [lrow(120, 60, "0.5"), lrow(120, 61, "0.5"), lrow(120, 62, "50"), lrow(700, 64, "1")])
M_ITEMS = [item_row(50, "Wanted Cloth", **{"class": 7}), item_row(51, "Common Wanted Thing", **{"class": 7}),
           item_row(52, "Rare Wanted Thing", **{"class": 7}), item_row(53, "Quest Letter", **{"class": 12}),
           item_row(54, "Nobody Wants This", **{"class": 7}), item_row(55, "Less Common Wanted Thing", **{"class": 7}),
           item_row(60, "Chest Robe", **GEAR), item_row(61, "Chest World Robe", **GEAR),
           item_row(62, "Chest White Vest", **dict(GEAR, Quality=1)), item_row(63, "Chest Green Gem", Quality=2,
                                                                          **{"class": 7}),
           item_row(64, "Chest Named Gem", Quality=2, **{"class": 7}), item_row(65, "Chest Ref Robe", **GEAR),
           item_row(66, "Practice Dummy", spellid_1=901, **{"class": 7, "subclass": 3}),
           item_row(67, "Sleepy Rat", spellid_1=902, **{"class": 15}),
           item_row(68, "Toy Chest", spellid_1=903, **{"class": 7, "subclass": 3}),
           item_row(69, "Explosive Sheep", spellid_1=905, **{"class": 7, "subclass": 2}),
           item_row(70, "Squirrel Box", spellid_2=906, **{"class": 7, "subclass": 3}),
           item_row(71, "Placed Dummy", spellid_1=907, spellid_3=908, **{"class": 7, "subclass": 3})]
# 901 summons 109 as a guardian, 902 summons 111 (wild), 903 summons the object 111 (effect 104, not a creature),
# 905 summons 113 (from an explosive), 906 summons 114 as a critter in its second effect, 907 has a summon
# effect without a creature (EffectMiscValue 0), 908 summons 116 in its third effect
M_SPELLS = [{"Id": 901, "Effect1": 42, "EffectMiscValue1": 109}, {"Id": 902, "Effect1": 41, "EffectMiscValue1": 111},
            {"Id": 903, "Effect1": 104, "EffectMiscValue1": 111}, {"Id": 905, "Effect1": 42, "EffectMiscValue1": 113},
            {"Id": 906, "Effect1": 24, "EffectMiscValue1": 0, "Effect2": 97, "EffectMiscValue2": 114},
            {"Id": 907, "Effect1": 42, "EffectMiscValue1": 0}, {"Id": 908, "Effect3": 28, "EffectMiscValue3": 116}]
# chests: 400 gives the quest letter, 401-408 item 50, 409 item 50 best but has no spawn
GO_ROWS = ([{"entry": 400, "name": "Letter Box", "type": 3, "data1": 400}]
           + [{"entry": e, "name": "Chest %d" % e, "type": 3, "data1": e} for e in range(401, 410)]
           + [{"entry": 420, "name": "Quest Stone", "type": 2, "data1": 0},
              {"entry": 421, "name": "Unwanted Chest", "type": 3, "data1": 421}])
GO_LOOT = ([lrow(400, 53, "100")] + [lrow(e, 50, str(10 + e - 401)) for e in range(401, 409)]
           + [lrow(409, 50, "100"), lrow(421, 54, "100")]
           + [lrow(408, i, c) for i, c in [(60, "0.5"), (61, "0.5"), (62, "50"), (63, "1"), (64, "1")]]
           + [lrow(408, 0, "6", ref=700)])
write_table(mtmp, "world.item_template", ITEM_COLUMNS, M_ITEMS)
write_table(mtmp, "world.spell_template", SPELL_COLUMNS, M_SPELLS)
write_table(mtmp, "world.creature_template", MT_COLUMNS, MOB_ROWS)
write_table(mtmp, "world.creature_loot_template", LOOT_ROWS, FARM_LOOT)
write_table(mtmp, "world.reference_loot_template", LOOT_ROWS, [lrow(700, 65, "10")])
write_table(mtmp, "world.gameobject_loot_template", LOOT_ROWS, GO_LOOT)
write_table(mtmp, "world.conditions", COND_COLUMNS, [])
write_table(mtmp, "world.gameobject_template", ["entry", "name", "type", "data1"], GO_ROWS)
GO_SPAWNS = [{"guid": e, "id": e, "map": 0} for e in list(range(400, 409)) + [420, 421]]
write_table(mtmp, "world.gameobject", ["guid", "id", "map"], GO_SPAWNS)
write_table(mtmp, "world.gameobject_spawn_entry", ["guid", "entry"], [])


def spawn(guid, npc, map_, x=0, y=0, z=0):
    return {"guid": guid, "id": npc, "map": map_, "position_x": x, "position_y": y, "position_z": z}


C_SPAWNS = ([spawn(1000 + e, e, 0) for e in (600, 602, 603, 604, 605)]
            # boss 510 at (0, 0, 60), boss 511 at (100, 0, 0): 516 at (55, 0, 60) is nearer to 510 in 3D
            # (55 against 75), to 511 on the map (2D: 45 against 55); 518 is as near to both
            + [spawn(1500, 500, 33, 5), spawn(1501, 503, 33, 9), spawn(1510, 510, 189, 0, 0, 60),
               spawn(1511, 511, 189, 100), spawn(1520, 516, 189, 55, 0, 60), spawn(1521, 518, 189, 50, 0, 30),
               spawn(1512, 512, 189, 10), spawn(1513, 512, 189, 30), spawn(1514, 513, 189, 80),
               spawn(1515, 513, 189, 90), spawn(1516, 502, 189, 95), spawn(1517, 514, 0, 1),
               spawn(1518, 515, 33, 1), spawn(1519, 515, 189, 1)]
            + [spawn(1700 + e, e, 1) for e in (701, 702, 703)] + [spawn(1116, 116, 0, 500)])
write_table(mtmp, "world.creature", ["guid", "id", "map", "position_x", "position_y", "position_z"], C_SPAWNS)
write_table(mtmp, "world.creature_spawn_entry", ["guid", "entry"], [])
write_table(mtmp, "world.spawn_group", ["Id", "Type"], [])
write_table(mtmp, "world.spawn_group_entry", ["Id", "Entry"], [])
write_table(mtmp, "world.spawn_group_spawn", ["Id", "Guid"], [])
quest_templates(mtmp)
write_table(mtmp, "client.CreatureSpellData", ["ID", "Spells_0", "Spells_1", "Spells_2", "Spells_3"],
            [{"ID": 7, "Spells_0": 17253, "Spells_1": 23099}, {"ID": 8}])
with open(os.path.join(mtmp, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
QFIELDS = ["Q", "1", "1"] + [""] * 22
QFIELDS[11], QFIELDS[12], QFIELDS[13], QFIELDS[14] = "n1,o420,i53", "n2", "50:5,51:1,52:1,55:1", "n3:10,o421:1"
JFIELDS = ["J", "1", "1"] + [""] * 15
JFIELDS[6], JFIELDS[7], JFIELDS[17] = "n4", "n5,o404", "54:1"
MDATA = {
    "Quests.lua": 'LD.quests = {\n[1]="%s",\n}\n' % "|".join(QFIELDS),
    "Journey.lua": 'LD.journey = {\n[2]="%s",\n}\n' % "|".join(JFIELDS),
    "Attunements.lua": 'LD.attunes = {\nk="key|g|both|x|1-60|1|64",\n}\n',
    "Instances.lua": ('LD.instances = {\na={bosses={{also={501},npc=500}},map=33,trash="1:5:502"},\n'
                      'b1={bosses={{also={8},npc=510}},map=189,trash="1:5:517"},\n'
                      'b2={bosses={{also={8},npc=511}},map=189,trash="1:5:517"},\n}\n'
                      'LD.instanceOrder = {"a","b1","b2"}\n'),
    "World.lua": 'LD.worldDrops = {\n[61]="1-10:0.05",\n[65]="1-10:0.05",\n}\nLD.rares = {6}\nLD.worldMobs = {7}\n',
    "Vendors.lua": 'LD.vendors = {\n[8]="1",\n[603]="1",\n}\n',
    "Recipes.lua": 'LD.trainerSets = {\n[1]="9,99",\n}\n',
}
has_quest_templates(mtmp)
msnap = common.Snapshot(mtmp)
mquests = creatures_gen.Quests(MDATA.get)
check("creatures: quest npcs (starters, enders, kill targets, journey)", sorted(mquests.npcs), [1, 2, 3, 4, 5])
check("creatures: quest objects", sorted(mquests.objects), [404, 420, 421])
check("creatures: items quests ask for, items that start one", (sorted(mquests.required), sorted(mquests.starters)),
      ([50, 51, 52, 55], [53]))
mtables = loot_gen.Loot(msnap)
mguids, mmaps = creatures_gen.spawn_guids(msnap)
mnpcs = creatures_gen.select_mobs(msnap, MDATA.get, mtables, mquests, mguids)
FARMED = {101, 102, 103, 104, 105, 106, 305, 306, 307, 308, 310, 120, 121, 111, 113, 116, 130, 340, 341, 342, 343,
          344, 345}
check("creatures: LD.mobs", sorted(mnpcs),
      sorted({1, 2, 3, 4, 5, 6, 7, 8, 9, 99, 500, 501, 502, 510, 511, 517, 603, 600, 604, 605} | FARMED))
for label, npc in [("a tie at the edge goes to the lower id", 107), ("the 8th dropper", 108),
                   ("below 2 % for an item 30 or more drop", 309), ("... even with the lowest ids", 300),
                   ("the 7th of an item 29 drop", 346),
                   ("an item no quest asks for (only journey)", 140), ("a tameable beast without spawn", 601),
                   ("a tameable beast with NPC flags", 602), ("a creature nobody names", 503),
                   ("the best dropper, but an Engineering device summons it", 109),
                   ("a device summons it through spellid_2 and Effect2 (critter, 97)", 114)]:
    check("creatures: not in LD.mobs: %s" % label, npc in mnpcs, False)
check("creatures: devices: creatures a device (7/3) summons, any spellid_n and effect, a creature named",
      creatures_gen.devices(msnap), {109, 114, 116})
# Every summon effect counts (the list written out, so a missing one fails), the object summons do not.
for effect in (28, 41, 42, 56, 73, 74, 87, 88, 89, 90, 93, 97, 112):
    for slot in (1, 2, 3):
        spell = {"%s%d" % (k, e): 0 for e in (1, 2, 3) for k in ("Effect", "EffectMiscValue")}
        spell.update({"Effect%d" % slot: effect, "EffectMiscValue%d" % slot: 5})
        check("creatures: summons: effect %d in slot %d" % (effect, slot), creatures_gen.summons(spell), {5})
for effect in (104, 105, 106, 107, 24, 0):
    spell = {"%s%d" % (k, e): 0 for e in (1, 2, 3) for k in ("Effect", "EffectMiscValue")}
    spell.update({"Effect1": effect, "EffectMiscValue1": 5})
    check("creatures: summons: effect %d summons no creature" % effect, creatures_gen.summons(spell), set())
check("creatures: best_sources without few: every chance counts",
      creatures_gen.best_sources({1: [(Fraction(1, 100), 5), (Fraction(3, 100), 6)]}, [1], top=1), {6})
check("creatures: best_sources with few: below low only for rare items",
      (creatures_gen.best_sources({1: [(Fraction(1, 100), 5)]}, [1], few=2),
       creatures_gen.best_sources({1: [(Fraction(1, 100), 5), (Fraction(1, 100), 6)]}, [1], few=2)), ({5}, set()))
mkeys = creatures_gen.instance_keys(msnap, MDATA.get, mguids, mmaps, [500, 501, 502, 503, 512, 513, 514, 1])
check("creatures: instanceKey", mkeys,
      {500: "a", 501: "a", 502: "a", 503: "a", 512: "b1", 513: "b2", 514: "", 1: ""})
check("creatures: instanceKey: the nearest boss in 3D, the first instance on a tie, the first that names it",
      creatures_gen.instance_keys(msnap, MDATA.get, mguids, mmaps, [516, 518, 517, 8]),
      {516: "b1", 518: "b1", 517: "b1", 8: "b1"})
no_boss = dict(MDATA, **{"Instances.lua": MDATA["Instances.lua"].replace("npc=510", "npc=9").replace("npc=511", "npc=8")})
try:
    creatures_gen.instance_keys(msnap, no_boss.get, mguids, mmaps, [512])
    check("creatures: instanceKey without a boss spawn on the map", "no error", "InputError")
except common.InputError as exc:
    ok("creatures: instanceKey without a boss spawn on the map names the map (%s)" % exc, "map 189" in str(exc))
raises("creatures: instanceKey for spawns on two instance maps is an error", ValueError,
       creatures_gen.instance_keys, msnap, MDATA.get, mguids, mmaps, [515])
mtemplates = msnap.by_key("creature_template", "Entry")
check("creatures: a mob record drops empty fields at the end", creatures_gen.mob_record(mtemplates[1], "", False),
      "Mob 1|10|11|0||1001")
check("creatures: a mob record with a key and a pet family",
      creatures_gen.mob_record(mtemplates[600], "a", True), "Mob 600|10|11|0|a|1600|2")
check("creatures: LD.tameSpells (tameable beasts in LD.mobs with spells)",
      creatures_gen.tame_spells(msnap, mnpcs | {601}), {600: "17253,23099", 601: "17253,23099"})
mobjects = creatures_gen.select_objects(msnap, mtables, mquests)
check("creatures: LD.objects: quest objects and the 6 best spawned chests of each required item",
      sorted(mobjects), [403, 404, 405, 406, 407, 408, 420, 421])
mrule = creatures_gen.LootRule(msnap, MDATA.get, mtables)
check("creatures: object_loot: gear also from a world drop, no white gear, no unnamed green gem, a named one "
      "also below 2 %; a world drop through a reference only is left out",
      creatures_gen.loot_text(mrule.object_entry(408, 408)), "64:1,60:0.5,61:0.5")
check("creatures: ... for a creature the world drop is left out (and white gear from a normal one)",
      creatures_gen.loot_text(mrule.entry(120)), "60:0.5")
check("creatures: ... and a named gem below 2 % that 3 open-world creatures drop",
      (mrule.open_world.get(64), creatures_gen.loot_text(mrule.entry(701))), (3, ""))
mfile = creatures_gen.generate(msnap, MDATA.get)["Creatures.lua"]
mlines = mfile.split("\n")
check("creatures: the file starts with our header", mlines[:4],
      [common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end"])
check("creatures: the sections in order (format 2: no LD.objectLoot)", [line for line in mlines if line.startswith("LD.")],
      ["LD.mobs = {", "LD.tameSpells = {", "LD.loot = {", "LD.objects = {"])
ok("creatures: mobs line (no spawnCount, no creatureType)", '[600]="Mob 600|10|11|0||1600|2",' in mlines)
ok("creatures: a creature with spawns and no family", '[7]="Mob 7|10|11|0||1007",' in mlines)
ok("creatures: objects line (only the name)", '[420]="Quest Stone",' in mlines)
check("creatures: object_loot() (none for chests with nothing to list), for Sources.lua",
      creatures_gen.object_loot(msnap, MDATA.get), [(408, "64:1,60:0.5,61:0.5")])
check("creatures: warnings: none without unclear conditions", creatures_gen.warnings(msnap, lambda p: mfile), [])

# ----------------------------------------------------------------------
# gen/loot.py: which conditions make an event drop
# ----------------------------------------------------------------------
qtmp = tempfile.mkdtemp(prefix="lootdata-conditions-")
CONDS = [
    cond(1, 12, 8), cond(2, 12, 8, flags=1), cond(3, 7, 333), cond(4, -1, 1, 3), cond(5, -2, 1, 3),
    cond(6, -3, 1), cond(7, -3, 2), cond(8, -1, 1, 2), cond(9, -2, 1, 10), cond(10, 26, 141),
    cond(13, 8, 5), cond(11, -1, 3, 13, 1), cond(12, -2, 1, 10, 0, 3), cond(14, -1, 1, 3, flags=1),
    cond(15, -3, 99), cond(16, 26, 141, flags=1), cond(17, -1, 3, 13),
    # a tree with 13 plain conditions (one an event) is unclear; with 9 it is not
    cond(40, -2, 20, 21, 22, 23), cond(41, -2, 24, 25, 26, 27), cond(42, -2, 28, 29, 30, 31),
    cond(43, -1, 40, 41, 42, 1), cond(44, -1, 40, 41, 1),
] + [cond(e, 7, e) for e in range(20, 32)]
write_table(qtmp, "world.conditions", COND_COLUMNS, CONDS)
write_table(qtmp, "world.creature_loot_template", LOOT_ROWS,
            [lrow(1, 1, "50", condition=4), lrow(1, 2, "50", condition=5), lrow(1, 3, "50", condition=2),
             lrow(1, 0, "50", ref=2, condition=15), lrow(1, 4, "50")])
write_table(qtmp, "world.reference_loot_template", LOOT_ROWS, [lrow(2, 5, "100", condition=8)])
write_table(qtmp, "world.gameobject_loot_template", LOOT_ROWS, [lrow(3, 6, "100", condition=12)])
with open(os.path.join(qtmp, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(qtmp)
qsnap = common.Snapshot(qtmp)
qc = loot_gen.Conditions(qsnap)
for label, entry, want in [
        ("no condition", 0, ("normal", None)),
        ("event active (12)", 1, ("event", None)),
        ("holiday active (26)", 10, ("event", None)),
        ("event NOT active (12, flag 1)", 2, ("normal", None)),
        ("holiday NOT active (26, flag 1)", 16, ("normal", None)),
        ("another condition", 3, ("normal", None)),
        ("event AND another", 4, ("event", None)),
        ("NOT event", 6, ("normal", None)),
        ("NOT (event NOT active)", 7, ("event", None)),
        ("event OR holiday", 9, ("event", None)),
        ("AND with value3: two others and an event", 11, ("event", None)),
        ("AND of two others", 17, ("normal", None)),
        ("NOT (event AND another) (flag 1 on AND)", 14, ("normal", None)),
        ("an AND of nine plain conditions", 44, ("event", None))]:
    check("conditions: %s" % label, qc.classify(entry), want)
for label, entry, fallback, why in [
        ("event OR another: depends on the other", 5, "normal", "only in some cases"),
        ("event AND event NOT active: never met", 8, "normal", "never be met"),
        ("OR with value4: event, holiday or another", 12, "normal", "only in some cases"),
        ("NOT of a condition that does not exist", 15, "normal", "names condition 99, which does not exist"),
        ("thirteen plain conditions", 43, "normal", "combines 13")]:
    kind, note = qc.classify(entry)
    ok("conditions: unclear: %s (%s, %s)" % (label, kind, note), kind == fallback and note and why in note)
check("conditions: an unclear plain event condition counts as an event drop (its own type)",
      loot_gen.Conditions.classify(type("C", (), {"rows": {1: cond(1, 12)}, "_cache": {},
                                                 "_tree": lambda self, e, a: (_ for _ in ()).throw(
                                                     loot_gen.Unclear("x"))})(), 1), ("event", "condition 1 x"))
ql = loot_gen.Loot(qsnap)
check("conditions: event drops in the loot", {i: c.event for i, c in ql.chances("creature", 1).items()},
      {1: True, 2: False, 3: False, 4: False, 5: False})
check("conditions: the warnings name table, entry, item or reference and the reason",
      loot_gen.condition_warnings(qsnap),
      ["creature_loot_template entry 1, item 2: condition 5 needs an event active only in some cases (conditions 3 "
       "decide); counted as a normal drop by its own type",
       "creature_loot_template entry 1, reference 2: condition 15 names condition 99, which does not exist; counted "
       "as a normal drop by its own type",
       "gameobject_loot_template entry 3, item 6: condition 12 needs an event active only in some cases (conditions "
       "3 decide); counted as a normal drop by its own type",
       "reference_loot_template entry 2, item 5: condition 8 can never be met; counted as a normal drop by its own "
       "type"])
shutil.rmtree(qtmp)

# ----------------------------------------------------------------------
# generate.py: what ends with which exit code (warnings 1, errors 2)
# ----------------------------------------------------------------------
gtmp = tempfile.mkdtemp(prefix="lootdata-main-")
gsnap = os.path.join(gtmp, "snap")
shutil.copytree(mtmp, gsnap)
gdata = os.path.join(gtmp, "data")
os.makedirs(gdata)
for name, text in MDATA.items():
    with open(os.path.join(gdata, name), "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)
gov = os.path.join(gtmp, "services.json")


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


gargv = ["--db", gsnap, "--data", gdata, "--only", "creatures"]
result, text = quiet(G.main, gargv)
check("main: creatures on the fixture", (result, "WARNING" in text), (0, False))
gfile = common.read(gdata, "Creatures.lua")
ok("main: Creatures.lua written", gfile.startswith(common.header(COMMIT)))

# a data file of another classic-db commit (EldoUI's first line or ours)
write(os.path.join(gdata, "Quests.lua"), common.header("fedcba9876543210").replace("generate.py", "gen_lootdata.py")
      + "\n" + MDATA["Quests.lua"])
result, text = quiet(G.main, gargv + ["--check"])
check("main: a data file of another commit is a warning",
      (result, "WARNING: Quests.lua names classic-db fedcba9, the snapshot is 0123456" in text), (1, True))
check("main: ... once, though two readers read it", text.count("WARNING: Quests.lua"), 1)
write(os.path.join(gdata, "Quests.lua"), common.header(COMMIT) + "\n" + MDATA["Quests.lua"])
result, text = quiet(G.main, gargv + ["--check"])
check("main: ... not for the same commit", (result, "WARNING" in text), (0, False))

# The override schema (gen/overrides.py), on services.json; generate.py
# turns an OverrideError into exit 2 (quests.json and world.json below).
for label, ov, want in [
        ("a typo in a key", '{"names": {}}', "overrides/services.json: unknown key 'names'"),
        ("a list for an object", '{"name": [1]}', "overrides/services.json.name: [1] is not an object"),
        ("a missing key", '{"name": {"7": {"name": "a", "snapshotName": "b"}}}',
         "overrides/services.json.name.7: key 'why' missing"),
        ("a text for a number", '{"name": {"7": {"name": 3, "snapshotName": "b", "why": "z"}}}',
         "overrides/services.json.name.7.name: 3 is not a text"),
        ("an id that is no number", '{"name": {"x7": {"name": "a", "snapshotName": "b", "why": "z"}}}',
         "key 'x7' is not a creature id"),
        ("no JSON", '{"name": ', "overrides/services.json: not JSON")]:
    write(gov, ov)
    try:
        overrides_gen.load(gov, overrides_gen.SERVICES)
        check("overrides: services.json with %s is an error" % label, "no error", want)
    except common.OverrideError as exc:
        check("overrides: services.json with %s is an error naming the place" % label, want in str(exc), True)
os.remove(gov)
try:
    overrides_gen.load(gov, overrides_gen.SERVICES)
    check("overrides: a missing file is an error", "no error", "OverrideError")
except common.OverrideError as exc:
    check("overrides: a missing file is an error", "overrides/services.json: cannot be read" in str(exc), True)

# the snapshot: a missing column, a cut .tsv.gz
with open(os.path.join(gsnap, "world.creature_loot_template.tsv"), encoding="utf-8") as fh:
    loot_tsv = fh.read()
write(os.path.join(gsnap, "world.creature_loot_template.tsv"),
      "\n".join("\t".join(line.split("\t")[:-1]) for line in loot_tsv.rstrip("\n").split("\n")) + "\n")
result, text = quiet(G.main, gargv)
check("main: a missing column is exit 2 and names it",
      (result, "world.creature_loot_template has no column condition_id" in text), (2, True))
raises("loot: a loot table without condition_id is an error, not a normal drop", common.MissingColumn,
       loot_gen.Loot(common.Snapshot(gsnap)).chances, "creature", 101)
write(os.path.join(gsnap, "world.creature_loot_template.tsv"), loot_tsv)
with open(os.path.join(gsnap, "world.creature_template.tsv"), "rb") as fh:
    packed = gzip.compress(fh.read(), mtime=0)
os.remove(os.path.join(gsnap, "world.creature_template.tsv"))
with open(os.path.join(gsnap, "world.creature_template.tsv.gz"), "wb") as fh:
    fh.write(packed[:len(packed) // 2])
result, text = quiet(G.main, gargv)
check("main: a cut .tsv.gz is exit 2", (result, "world.creature_template cannot be read (EOFError" in text), (2, True))
with open(os.path.join(gsnap, "world.creature_template.tsv.gz"), "wb") as fh:
    fh.write(packed)
write(os.path.join(gsnap, "meta.json"), "{")
result, text = quiet(G.main, gargv)
check("main: a broken meta.json is exit 2", (result, "meta.json is not JSON" in text), (2, True))
write(os.path.join(gsnap, "meta.json"), '{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)

# anything unexpected: exit 2 with the traceback, nothing written
saved_tame = creatures_gen.tame_spells


def broken_tame_spells(*args):
    raise AttributeError("'list' object has no attribute 'items'")


creatures_gen.tame_spells = broken_tame_spells
result, text = quiet(G.main, gargv)
creatures_gen.tame_spells = saved_tame
check("main: an unexpected exception is exit 2 with its traceback",
      (result, "Traceback" in text, "unexpected AttributeError" in text), (2, True, True))
check("main: ... nothing written", common.read(gdata, "Creatures.lua"), gfile)

# an unclear loot condition is a warning
write(os.path.join(gsnap, "world.conditions.tsv"), "\t".join(COND_COLUMNS) + "\n5\t-2\t1\t3\t0\t0\t0\n"
      "1\t12\t0\t0\t0\t0\t0\n3\t7\t0\t0\t0\t0\t0\n")
write(os.path.join(gsnap, "world.creature_loot_template.tsv"), loot_tsv + "140\t54\t5\t0\t1\t1\t5\n")
result, text = quiet(G.main, gargv + ["--check"])
check("main: an unclear loot condition is a warning",
      (result, "WARNING: creature_loot_template entry 140, item 54: condition 5 needs an event" in text), (1, True))
write(os.path.join(gsnap, "world.creature_loot_template.tsv"), loot_tsv)

# the order of the generators: reading what a later one writes is an error
class _First:
    NAME, OUTPUTS = "first", ["First.lua"]

    @staticmethod
    def generate(snap, data):
        return {"First.lua": "-- first\n" + data("Second.lua")}


class _Second:
    NAME, OUTPUTS = "second", ["Second.lua"]

    @staticmethod
    def generate(snap, data):
        return {"Second.lua": "-- second\n"}


class _Self:
    NAME, OUTPUTS = "self", ["Self.lua"]

    @staticmethod
    def generate(snap, data):
        return {"Self.lua": data("Self.lua")}


write(os.path.join(gdata, "Second.lua"), "-- old second\n")
write(os.path.join(gdata, "Self.lua"), "-- old self\n")
saved_generators = G.GENERATORS
G.GENERATORS = [_First, _Second, _Self]
result, text = quiet(G.main, ["--db", gsnap, "--data", gdata, "--only", "first,second"])
check("main: a generator that reads a later one's file is exit 2",
      (result, "generator first reads Second.lua, which generator second writes later" in text), (2, True))
result, text = quiet(G.main, ["--db", gsnap, "--data", gdata, "--only", "first"])
check("main: ... without the later one it reads the folder", (result, common.read(gdata, "First.lua")),
      (0, "-- first\n-- old second\n"))
result, text = quiet(G.main, ["--db", gsnap, "--data", gdata, "--only", "self"])
check("main: a generator that reads its own file is exit 2", (result, "generator self reads Self.lua" in text), (2, True))
G.GENERATORS = [_Second, _First]
result, text = quiet(G.main, ["--db", gsnap, "--data", gdata])
check("main: in the right order it reads this run's file", (result, common.read(gdata, "First.lua")),
      (0, "-- first\n-- second\n"))
G.GENERATORS = saved_generators

# --data and --out apart: read from one folder, write to another
gout = os.path.join(gtmp, "out")
result, text = quiet(G.main, ["--db", gsnap, "--data", gdata, "--out", gout, "--only", "creatures"])
check("main: --out writes there, --data is read", (result, sorted(os.listdir(gout))), (0, ["Creatures.lua"]))
result, text = quiet(G.main, ["--db", gsnap, "--data", gdata, "--out", gout, "--only", "creatures", "--check"])
check("main: --check compares with --out", (result, "0 of 1 files differ" in text), (0, True))
shutil.rmtree(gtmp)
shutil.rmtree(mtmp)

# ----------------------------------------------------------------------
# export.py: client tables
# ----------------------------------------------------------------------
etmp = tempfile.mkdtemp(prefix="lootdata-export-")
epath = os.path.join(etmp, "client.T.tsv.gz")
GOOD_CSV = "ID,Spells_0,Spells_1\r\n9,3,0\r\n2,17253,-1\r\n"
saved_client = (export.CLIENT_TABLES, dict(export.CLIENT_HEADERS), dict(export.CLIENT_SHA256))
export.CLIENT_TABLES = ["T"]
export.CLIENT_HEADERS["T"] = "ID,Spells_0,Spells_1"
export.CLIENT_SHA256[("T", "1.0")] = export.client_sha256(GOOD_CSV)
check("export: the hash covers the rows, not BOM or line ends",
      (export.client_sha256("\ufeffID,Spells_0,Spells_1\n9,3,0\n2,17253,-1\n".lstrip("\ufeff")),
       export.client_sha256(GOOD_CSV)), (export.client_sha256(GOOD_CSV), export.client_sha256(GOOD_CSV.replace("\r", ""))))
info = export.export_client("T", "1.0", GOOD_CSV, epath)
with gzip.open(epath, "rt", encoding="utf-8") as fh:
    check("export: a client table, rows by ID", fh.read(), "ID\tSpells_0\tSpells_1\n2\t17253\t-1\n9\t3\t0\n")
check("export: its meta", info, {"columns": ["ID", "Spells_0", "Spells_1"], "key": ["ID"], "rows": 2})


def client_error(text, build="1.0"):
    """The message check_client gives, or None."""
    try:
        export.check_client("T", build, text)
    except export.ExportError as exc:
        return str(exc)
    return None


for label, text, want in [
        ("another header", "ID,Spells_0,Spells_2\n1,2,3\n", "header"),
        ("a header with a column more", "ID,Spells_0,Spells_1,X\n1,2,3,4\n", "header"),
        ("only the header", "ID,Spells_0,Spells_1\n", "no rows"),
        ("nothing", "", "header"),
        ("not a number", "ID,Spells_0,Spells_1\n1,x,3\n", "whole numbers"),
        ("two minus signs", "ID,Spells_0,Spells_1\n1,--5,3\n", "whole numbers"),
        ("a digit that is not 0-9", "ID,Spells_0,Spells_1\n1,\uff15,3\n", "whole numbers"),
        ("a cell too few", "ID,Spells_0,Spells_1\n1,2\n", "whole numbers"),
        ("an ID twice", "ID,Spells_0,Spells_1\n1,2,3\n1,2,4\n", "ID 1 twice"),
        ("rows that hash differently", "ID,Spells_0,Spells_1\n9,3,0\n2,17253,-2\n", "set CLIENT_SHA256"),
        ("a build without a hash", GOOD_CSV, "no sha256 for build 2.0")]:
    got = client_error(text, "2.0" if "build" in label else "1.0")
    ok("export: a client table with %s is an error (%s)" % (label, got), got and want in got)
check("export: the good table passes", client_error(GOOD_CSV), None)
# A table with text columns (AreaTable): read as CSV, only the CLIENT_KEEP columns go on
AREA_CSV = 'ID,Name,Parent\n5,"Booty Bay, the port",33\n33,Stranglethorn,0\n'
export.CLIENT_HEADERS["A"] = "ID,Name,Parent"
export.CLIENT_KEEP["A"] = ["ID", "Parent"]
export.CLIENT_SHA256[("A", "1.0")] = export.client_sha256(AREA_CSV)
apath = os.path.join(etmp, "client.A.tsv.gz")
check("export: a table with text: its kept columns", export.export_client("A", "1.0", AREA_CSV, apath),
      {"columns": ["ID", "Parent"], "key": ["ID"], "rows": 2})
with gzip.open(apath, "rt", encoding="utf-8") as fh:
    check("export: a table with text: rows by ID, the text gone", fh.read(), "ID\tParent\n5\t33\n33\t0\n")
os.remove(apath)
for label, text, want in [
        ("a kept column that is no number", 'ID,Name,Parent\n5,x,y\n', "whole numbers"),
        ("a row with a column too few", 'ID,Name,Parent\n5,x\n', "not 3 columns"),
        ("another header", 'ID,Name,Zone\n5,x,1\n', "header")]:
    try:
        export.check_client("A", "1.0", text)
        got = None
    except export.ExportError as exc:
        got = str(exc)
    ok("export: a table with text and %s is an error (%s)" % (label, got), got and want in got)
del export.CLIENT_KEEP["A"]
with open(os.path.join(etmp, "T.csv"), "w", encoding="utf-8", newline="") as fh:
    fh.write("\ufeff" + GOOD_CSV)
check("export: --client-csv reads the folder (without a BOM)", export.client_csv("T", "1.0", etmp), GOOD_CSV)
raises("export: --client-csv without the file", export.ExportError, export.client_csv, "T", "1.0",
       os.path.join(etmp, "nope"))


class FakeWago:
    def __init__(self, body):
        self.body, self.paths = body, []

    def get(self, path):
        self.paths.append(path)
        return self.body


fake = FakeWago(b"\xef\xbb\xbf" + GOOD_CSV.encode())
check("export: from wago.tools, BOM dropped", export.client_csv("T", "1.0", client=fake), GOOD_CSV)
check("export: the build in the request", fake.paths, ["/db2/T/csv?build=1.0"])
raises("export: a table wago.tools does not have", export.ExportError, export.client_csv, "T", "1.0", None,
       FakeWago(None))


class DownWago:
    def get(self, path):
        raise export.wago.WagoError("https://wago.tools%s: [Errno 111] Connection refused" % path)


try:
    export.client_csv("T", "1.0", None, DownWago())
    down = None
except export.ExportError as exc:
    down = str(exc)
ok("export: wago.tools not reachable names the way out (%s)" % down,
   down and "not reachable" in down and "LOOTDATA_CLIENT_CSV=<folder>" in down and "T.csv" in down)
ok("export: the wago.tools message names the build", down and "table of build 1.0 in" in down)
for error, want in ((export.wago.WagoError("https://wago.tools/x: HTTP 403", 403), "refuses the request with HTTP 403"),
                    (export.wago.WagoError("https://wago.tools/x: HTTP 429"), "HTTP 429: too many requests"),
                    (export.wago.WagoError("https://wago.tools/x: HTTP 503"), "HTTP 503: an error on its side"),
                    (export.wago.WagoError("https://wago.tools/x: timed out"), "not reachable")):
    check("export: wago.tools %s" % want, export.wago_problem(error).endswith(want) or want in export.wago_problem(error),
          True)
fetched = os.path.join(etmp, "fetched")
result, text = quiet(export.run, ["--fetch-client", fetched, "--client-csv", etmp, "--client-build", "1.0"])
check("export: --fetch-client writes the checked CSV and its build",
      (result, common.read(fetched, "T.csv"), extract.json.loads(common.read(fetched, "client.json"))["build"]),
      (0, GOOD_CSV, "1.0"))
result, text = quiet(export.run, ["--fetch-client", os.path.join(etmp, "f2"), "--client-csv", fetched,
                                  "--client-build", "2.0"])
check("export: a --client-csv folder for another build", (result, "is for build 1.0" in text), (2, True))
with open(os.path.join(etmp, "T.csv"), "w", encoding="utf-8") as fh:
    fh.write("ID,Spells_0,Spells_1\n1,2,3\n")
result, text = quiet(export.run, ["--fetch-client", os.path.join(etmp, "f3"), "--client-csv", etmp,
                                  "--client-build", "1.0"])
check("export: another hash is exit 2 with what to do", (result, "set CLIENT_SHA256" in text), (2, True))
ok("export: another hash names the way out for now", "LOOTDATA_CLIENT_CSV=<folder> (build_db.sh)" in text)
result, text = quiet(export.run, ["--fetch-client", os.path.join(etmp, "f4"), "--client-csv",
                                  os.path.join(etmp, "nope"), "--client-build", "1.0"])
check("export: --client-csv with a missing file is exit 2", (result, "cannot be read" in text), (2, True))

# the snapshot folder stays as it was when the export fails
esnap = os.path.join(etmp, "snap")
os.makedirs(esnap)
with open(os.path.join(esnap, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write("old")
with open(os.path.join(esnap, "world.x.tsv.gz"), "w", encoding="utf-8") as fh:
    fh.write("old")
os.environ["LOOTDATA_MYSQL"] = "false"
result, text = quiet(export.run, [esnap, "--commit", "c", "--date", "d", "--client-csv", fetched,
                                  "--client-build", "1.0"])
del os.environ["LOOTDATA_MYSQL"]
check("export: a database error is exit 2", (result, "query failed" in text), (2, True))
check("export: ... and the snapshot folder is unchanged", sorted(os.listdir(etmp)),
      ["T.csv", "client.T.tsv.gz", "fetched", "snap"])
check("export: ... its files too", (common.read(esnap, "meta.json"), common.read(esnap, "world.x.tsv.gz")),
      ("old", "old"))
work = os.path.join(etmp, "work")
os.makedirs(work)
for name in ("world.a.tsv.gz", "meta.json"):
    with open(os.path.join(work, name), "w", encoding="utf-8") as fh:
        fh.write("new")
with open(os.path.join(esnap, "notes.txt"), "w", encoding="utf-8") as fh:
    fh.write("mine")
export.replace_into(work, esnap)
check("export: a finished export replaces the tables, keeps other files",
      (sorted(os.listdir(esnap)), common.read(esnap, "meta.json")), (["meta.json", "notes.txt", "world.a.tsv.gz"], "new"))
result, text = quiet(export.run, [esnap])
check("export: no --commit is a usage error", result, "exit 2")
export.CLIENT_TABLES, export.CLIENT_HEADERS, export.CLIENT_SHA256 = saved_client
for table in export.CLIENT_TABLES:
    ok("export: %s has its header and a hash for CLIENT_BUILD" % table,
       table in export.CLIENT_HEADERS and (table, export.CLIENT_BUILD) in export.CLIENT_SHA256)
shutil.rmtree(etmp)

# ----------------------------------------------------------------------
# gen/quests.py: Quests.lua and Journey.lua from a small snapshot
# ----------------------------------------------------------------------
QT_COLUMNS = (["entry", "Method", "ZoneOrSort", "MinLevel", "MaxLevel", "QuestLevel", "Type", "RequiredClasses",
               "RequiredRaces", "RequiredSkill", "RequiredSkillValue", "RequiredCondition", "RequiredMinRepFaction",
               "RequiredMinRepValue", "RequiredMaxRepFaction", "RequiredMaxRepValue", "SuggestedPlayers",
               "SpecialFlags", "PrevQuestId", "NextQuestId", "ExclusiveGroup", "BreadcrumbForQuestId",
               "NextQuestInChain", "SrcItemId", "Title", "Objectives", "RewOrReqMoney", "RewMoneyMaxLevel"]
              + ["%s%d" % (k, i) for i in range(1, 5) for k in ("ReqItemId", "ReqItemCount", "ReqCreatureOrGOId",
                                                                 "ReqCreatureOrGOCount", "RewItemId", "RewItemCount")]
              + ["%s%d" % (k, i) for i in range(1, 7) for k in ("RewChoiceItemId", "RewChoiceItemCount")]
              + ["%s%d" % (k, i) for i in range(1, 6) for k in ("RewRepFaction", "RewRepValue")])


def qrow(entry, title=None, **kw):
    """A quest_template row: Method 2, level 10, nothing else unless given."""
    row = {"entry": entry, "Title": title or "Quest %d" % entry, "Objectives": "", "Method": 2, "QuestLevel": 10,
           "MinLevel": 5, "MaxLevel": 255, "ZoneOrSort": 12}
    row.update(kw)
    return row


def rewards(*choice, **kw):
    """Choice rewards (count 1) and fixed rewards (fixed=[...])."""
    out = {}
    for i, entry in enumerate(choice, 1):
        out.update({"RewChoiceItemId%d" % i: entry, "RewChoiceItemCount%d" % i: 1})
    for i, entry in enumerate(kw.get("fixed", ()), 1):
        out.update({"RewItemId%d" % i: entry, "RewItemCount%d" % i: 1})
    return out


def needs(*req):
    return {k: v for i, (entry, n) in enumerate(req, 1) for k, v in (("ReqItemId%d" % i, entry),
                                                                      ("ReqItemCount%d" % i, n))}


Q_ITEMS = [
    item_row(900, "Choice Cloak", **dict(GEAR, InventoryType=16, Quality=1)),
    item_row(901, "Rusty Belt", **dict(GEAR, InventoryType=6, Quality=0)),
    item_row(902, "Small Bag", **dict(GEAR, InventoryType=18)),
    item_row(903, "Epic Helm", **dict(GEAR, InventoryType=1, Quality=4)),
    item_row(904, "Blue Ring", **dict(GEAR, InventoryType=11, Quality=3)),
    item_row(905, "Green Boots", **dict(GEAR, InventoryType=8)),
    item_row(910, "Insignia", Quality=2), item_row(911, "Thorium Bar", Quality=2, **{"class": 7}),
    item_row(912, "Quest Letter", **{"class": 12}), item_row(913, "Shiny Trinket", **dict(GEAR, InventoryType=12)),
    item_row(914, "Head", Quality=2, **{"class": 12}), item_row(920, "Starter Note", startquest=60, **{"class": 12}),
    item_row(921, "Big Gem", Quality=3, **{"class": 7}), item_row(922, "Potion", **{"class": 0}),
    item_row(923, "Named Potion", **{"class": 0}), item_row(924, "Odd Belt", **dict(GEAR, InventoryType=6, Quality=1)),
    item_row(925, "Seed Note", startquest=1, **{"class": 12}), item_row(926, "Green Gem", Quality=2, **{"class": 7}),
    # 927 only provided (SrcItemId) and 928 only a starter (i928) of LD.quests, both rewards of 45: in LD.questByItem
    # only because LD.quests names them; 929 only required
    item_row(927, "Provided Potion", **{"class": 0}), item_row(928, "Starter Potion", startquest=45, **{"class": 0}),
    item_row(929, "Full Req", **{"class": 12}),
]
GIVE = {1: "n100,o200", 2: "n100", 3: "n100", 4: "n100", 5: "n100", 6: "n100", 7: "n100", 8: "n100", 12: "n100",
        13: "n100", 25: "n100", 26: "n100", 28: "n100", 30: "n100", 31: "n100", 32: "n100", 33: "n100",
        34: "n100", 40: "n100", 41: "n100", 42: "n100", 43: "n100", 45: "n100", 50: "n100", 61: "n101", 62: "n102",
        63: "o200", 64: "n100"}
Q_ROWS = [
    # 1, a seed (gear as a choice reward), with its chain: 2 before (PrevQuestId), 3 before (NextQuestId), 7 next
    # in the chain, 4 a breadcrumb; 5 comes before the breadcrumb and 6 is its breadcrumb: both stay out, like 8,
    # which follows 1 (PrevQuestId 1) without a chain link
    qrow(1, "Seed  ", Objectives="Do it.  ", PrevQuestId=2, NextQuestInChain=7, RequiredRaces=77,
         **rewards(900, fixed=[923])),
    qrow(2), qrow(3, NextQuestId=1), qrow(4, BreadcrumbForQuestId=1, PrevQuestId=5), qrow(5),
    qrow(6, BreadcrumbForQuestId=4), qrow(7), qrow(8, PrevQuestId=1),
    # 12: gear as a fixed reward of quality 0; 13 must be active (PrevQuestId < 0) and stays out; targets
    qrow(12, PrevQuestId=-13, ReqCreatureOrGOId1=-200, ReqCreatureOrGOCount1=1, ReqCreatureOrGOId2=101,
         ReqCreatureOrGOCount2=5, **rewards(fixed=[901, 922])),
    qrow(13),
    # 20, 21 through Instances.lua (no giver: still in LD.quests), 22 an event quest (game_event_quest, not
    # Events.lua), 23 LD.classChains, 24 a goal
    qrow(20), qrow(21), qrow(22), qrow(23), qrow(24),
    # 25 gives a bag only (journey), 26 disabled with a giver (neither), 27 no giver (neither), 28 disabled seed
    qrow(25, **rewards(902)), qrow(26, Method=1), qrow(27), qrow(28, Method=1, **rewards(905)),
    # 30 and 31 in an exclusive group < 0 before 32: all of them
    qrow(30, ExclusiveGroup=-30, NextQuestId=32), qrow(31, ExclusiveGroup=-30, NextQuestId=32),
    qrow(32, **rewards(905)),
    # 33 and 34: an exclusive group > 0
    qrow(33, ExclusiveGroup=33, **rewards(904)), qrow(34, ExclusiveGroup=33, **rewards(904)),
    # tokens: 910 for 903 (quality 4, class mask 8) and 904 (any class); 911 a trade good, 912 quality 1, 913
    # gear, 914 only for green gear
    qrow(40, RequiredClasses=8, **dict(needs((910, 1), (911, 2), (912, 1), (913, 1)), **rewards(903, 905))),
    qrow(41, **dict(needs((910, 2), (923, 1)), **rewards(904, fixed=[921, 924]))),
    # 42 gives 905 twice (choice and fixed: listed once) and a green gem (not in LD.items, so not listed)
    qrow(42, **dict(needs((914, 1)), **rewards(905, fixed=[905, 926]))),
    qrow(43, SrcItemId=912, **rewards(905)),
    # 45 sets every field of LD.quests (an instance quest): 46 and 47 (exclusive group > 0) and 48 (group < 0)
    # come before it; 49 must be active (no giver: neither list); 51 is next in the chain (ZoneOrSort 0 and
    # MinLevel 0 are written); the max reputation has value 0
    qrow(45, "Full", QuestLevel=30, MinLevel=25, RequiredRaces=178, RequiredClasses=1, ZoneOrSort=-101,
         PrevQuestId=-49, ExclusiveGroup=45, NextQuestInChain=51, ReqCreatureOrGOId1=101, ReqCreatureOrGOCount1=3,
         RewOrReqMoney=1500, RewMoneyMaxLevel=900, RewRepFaction1=72, RewRepValue1=250, RewRepFaction2=76,
         RewRepValue2=-25, Type=81, SuggestedPlayers=5, RequiredSkill=164, RequiredSkillValue=50, SrcItemId=927,
         RequiredMinRepFaction=72, RequiredMinRepValue=3000, RequiredMaxRepFaction=76, RequiredMaxRepValue=0,
         BreadcrumbForQuestId=20, **dict(needs((929, 2)), **rewards(900, fixed=[927, 928]))),
    qrow(46, ExclusiveGroup=46, NextQuestId=45), qrow(47, ExclusiveGroup=46, NextQuestId=45),
    qrow(48, ExclusiveGroup=-48, NextQuestId=45), qrow(49), qrow(51, MinLevel=0, ZoneOrSort=0),
    # what the addon cannot check yet, in its order; MaxLevel 255 is no limit
    qrow(50, RequiredCondition=3, RequiredSkill=164, RequiredSkillValue=50, RequiredMinRepFaction=72,
         RequiredMinRepValue=3000, RequiredMaxRepFaction=76, RequiredMaxRepValue=100, MaxLevel=29),
    # journey flags: 60 an item gives it, 61 a giver without spawn (u), 62 one with a spawn through
    # creature_spawn_entry, 63 an object with a spawn, 64 repeatable
    qrow(60), qrow(61), qrow(62), qrow(63), qrow(64, SpecialFlags=1),
]
QDATA = {
    "Instances.lua": 'LD.instances = {\nx={quests="20,45"},\n}\nLD.groups = {\ng={quests="21"},\n}\n',
    "Attunements.lua": 'LD.attunes = {\nk="raid|raids|both|x|1-60|24",\n}\nLD.classChains = {\nMAGE={"23"},\n}\n',
}
qtmp = tempfile.mkdtemp(prefix="lootdata-quests-")
qsnap_dir = os.path.join(qtmp, "snap")
item_snapshot(qsnap_dir, Q_ITEMS, [])
write_table(qsnap_dir, "world.quest_template", QT_COLUMNS, Q_ROWS)
relations = [(code, q) for q, codes in GIVE.items() for code in codes.split(",")]
write_table(qsnap_dir, "world.creature_questrelation", ["id", "quest"],
            [{"id": c[1:], "quest": q} for c, q in relations if c[0] == "n"])
write_table(qsnap_dir, "world.gameobject_questrelation", ["id", "quest"],
            [{"id": c[1:], "quest": q} for c, q in relations if c[0] == "o"])
write_table(qsnap_dir, "world.creature_involvedrelation", ["id", "quest"],
            [{"id": 101, "quest": 1}, {"id": 100, "quest": 1}, {"id": 101, "quest": 45}])
write_table(qsnap_dir, "world.gameobject_involvedrelation", ["id", "quest"], [{"id": 200, "quest": 2}])
write_table(qsnap_dir, "world.creature", ["guid", "id", "map"], [{"guid": 1, "id": 100, "map": 0},
                                                                 {"guid": 2, "id": 0, "map": 0}])
write_table(qsnap_dir, "world.creature_spawn_entry", ["guid", "entry"], [{"guid": 2, "entry": 102}])
write_table(qsnap_dir, "world.gameobject", ["guid", "id", "map"], [{"guid": 1, "id": 200, "map": 0}])
write_table(qsnap_dir, "world.gameobject_spawn_entry", ["guid", "entry"], [])
write_table(qsnap_dir, "world.spawn_group", ["Id", "Type"], [])
write_table(qsnap_dir, "world.spawn_group_entry", ["Id", "Entry"], [])
write_table(qsnap_dir, "world.spawn_group_spawn", ["Id", "Guid"], [])
write_table(qsnap_dir, "world.game_event", ["entry"], [{"entry": 1}])
write_table(qsnap_dir, "world.game_event_quest", ["quest", "event"], [{"quest": 22, "event": 1}])
write_table(qsnap_dir, "world.game_event_creature", ["guid", "event"], [])
qov = os.path.join(qtmp, "quests.json")
write(qov, '{"toQuests": {}, "toJourney": {}, "notQuestByItem": {}}\n')
has_quest_templates(qsnap_dir)
qsnap = common.Snapshot(qsnap_dir)
qsel = quests_gen.Selection(qsnap, QDATA.get, qov)
check("quests: LD.quests (seeds and their chains)", sorted(qsel.quests),
      [1, 2, 3, 4, 7, 12, 20, 21, 22, 23, 24, 28, 30, 31, 32, 33, 34, 40, 41, 42, 43, 45, 46, 47, 48, 51])
check("quests: LD.journey (a giver, not disabled)", sorted(qsel.journey), [5, 6, 8, 13, 25, 50, 60, 61, 62, 63, 64])
check("quests: neither (no giver, or disabled)", sorted(set(r["entry"] for r in Q_ROWS) - qsel.quests - qsel.journey),
      [26, 27, 49])
qfiles = quests_gen.generate(qsnap, QDATA.get, qov)
qtext, jtext = qfiles["Quests.lua"], qfiles["Journey.lua"]
qrec = luaread.assignment(qtext, "quests")
_named = quests_gen.named_items(qsel, QDATA.get)
check("quests: named_items (from the selection, for instances) is inputs.named_items of the Quests.lua it writes "
      "(two readings of one rule must stay the same)",
      (_named == inputs_gen.named_items(dict(QDATA, **{"Quests.lua": qtext}).get, qsnap), bool(_named)), (True, True))
jrec = luaread.assignment(jtext, "journey")
check("quests: a record: title without trailing blanks, race mask, anyOf of two, next in chain, givers by kind "
      "(i, n, o), enders, rewards", qrec[1], "Seed|10|5|77||12|||2,3||7|i925,n100,o200|n100,n101|||900:1|923:1")
check("quests: activeQuest and targets in slot order (o for a negative id)", qrec[12],
      "Quest 12|10|5|||12||||13||n100|||o200:1,n101:5||901:1,922:1")
check("quests: instanceKey from LD.instances and LD.groups", (qrec[20], qrec[21]),
      ("Quest 20|10|5|||12|x", "Quest 21|10|5|||12|g"))
check("quests: a single quest before is allOf; an exclusive group < 0 is allOf",
      (quests_gen.record(quests_gen.quest_fields(7, qsel.rows[7], qsel))[:30],
       luaread.assignment(qtext, "quests")[32].split("|")[7:9]), ("Quest 7|10|5|||12||||||n100", ["30,31", ""]))
check("quests: format 2 writes no exclusiveGroup (it still closes quests: LD.questClosedBy below)",
      (qrec[33].split("|")[10:12], qrec[34].split("|")[10:12]), (["", "n100"], ["", "n100"]))
check("quests: format 2 writes no providedItem; inputs.quest_items() takes it from the snapshot",
      ("912" in qrec[43].split("|"), 912 in inputs_gen.quest_items(dict(QDATA, **{"Quests.lua": qtext}).get, qsnap)),
      (False, True))
check("quests: a record with every field (25): allOf an exclusive group < 0, anyOf one > 0, activeQuest, money, "
      "reputation, type, suggestedPlayers, skill, minRep, breadcrumbFor (no exclusiveGroup, providedItem, maxRep)",
      qrec[45], "Full|30|25|178|1|-101|x|48|46,47|49|51|i928,n100|n101|929:2|n101:3|900:1|927:1,928:1|1500|900|"
      "72:250,76:-25|81|5|164:50|72:3000|20")
check("quests: zoneOrSort 0 and minLevel 0 are written", qrec[51], "Quest 51|10|0|||0")
ok("quests: the file layout", qtext.startswith("\n".join([common.header(COMMIT), "", "local LD = EldoUI_LootData",
                                                           "if not LD then return end", quests_gen.QUESTS_HEAD,
                                                           "LD.quests = {"])))
check("quests: the sections in order", [line for line in qtext.split("\n") if line.startswith("LD.")],
      ["LD.quests = {", "LD.questText = {", "LD.questByItem = {", "LD.tokens = {", "LD.questClosedBy = {",
       "LD.questEligibilityUnknown = {", "LD.questEligibilityVersion = 1"])
ok("quests: ends with the version and a line end", qtext.endswith("}\nLD.questEligibilityVersion = 1\n"))
check("quests: LD.questText (without trailing blanks; quests without objectives have none)",
      luaread.assignment(qtext, "questText"), {1: "Do it."})
check("quests: LD.questByItem: gear of quality 1 and up, quality 3 and up, named items; not quality 0 gear, a bag or "
      "an unnamed potion or green gem", luaread.assignment(qtext, "questByItem"),
      {900: "1,45", 903: "40", 904: "33,34,41", 905: "28,32,40,42,43", 921: "41", 923: "1", 924: "41", 927: "45",
       928: "45"})
check("quests: LD.tokens: by class mask and item, only gear of quality 3 and up",
      luaread.assignment(qtext, "tokens"), {910: "0:904,8:903"})
check("quests: LD.questClosedBy: next in chain, breadcrumb target, exclusive group > 0 (every quest)",
      luaread.assignment(qtext, "questClosedBy"),
      {1: "7", 4: "1", 6: "4", 33: "34", 34: "33", 45: "20,51", 46: "47", 47: "46"})
check("quests: LD.questEligibilityUnknown in its order (every quest)",
      luaread.assignment(qtext, "questEligibilityUnknown"),
      {45: "requiredskill,requiredminrepfaction,requiredmaxrepfaction",
       50: "requiredcondition,requiredskill,requiredminrepfaction,requiredmaxrepfaction,maxlevel"})
_ptmp = tempfile.mkdtemp(prefix="lootdata-provided-")
quest_templates(_ptmp, {1: "", 2: 0, 3: 912})
with open(os.path.join(_ptmp, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
check("inputs: provided(): an empty or 0 SrcItemId and a quest the table lacks give nothing",
      inputs_gen.provided(common.Snapshot(_ptmp), [1, 2, 3, 4]), {912})
shutil.rmtree(_ptmp)
_jrow = dict(qsel.rows[5], ReqItemId1="930", ReqItemCount1="3")
_jfields = quests_gen.journey_fields(5, _jrow, qsel, quests_gen.spawn_check(qsnap))
check("quests: journey reqItems is the 18th field (from LD.quests' reqItems, field 14)",
      (len(_jfields), _jfields[17], quests_gen.record(_jfields)), (18, "930:3", "Quest 5|10|5|||12|n100|||||||||||930:3"))
check("quests: journey records and flags (u: no item and no spawned giver; r: repeatable)",
      {q: jrec[q] for q in (5, 50, 60, 61, 62, 63, 64)},
      {5: "Quest 5|10|5|||12|n100", 50: "Quest 50|10|5|||12|n100|||||||||164:50",
       60: "Quest 60|10|5|||12|i920", 61: "Quest 61|10|5|||12|n101||||||||||u",
       62: "Quest 62|10|5|||12|n102", 63: "Quest 63|10|5|||12|o200", 64: "Quest 64|10|5|||12|n100||||||||||r"})
check("quests: journey: the allOf, nextInChain and breadcrumb fields", (jrec[8], jrec[6]),
      ("Quest 8|10|5|||12|n100||1", "Quest 6|10|5|||12|n100||||||4"))
ok("quests: Journey.lua layout", jtext == "\n".join([common.header(COMMIT), "", "local LD = EldoUI_LootData",
                                                      "if not LD then return end", quests_gen.JOURNEY_HEAD,
                                                      "LD.journey = {"] + ["[%d]=%s," % (q, common.lua_string(jrec[q]))
                                                                           for q in sorted(jrec)] + ["}", ""]))
check("quests: no warnings without overrides", quests_gen.warnings(qsnap, QDATA.get, qov), [])


def chain_rows(*rows):
    """{quest: quest_template row with every column} for Chains."""
    return {r["entry"]: dict({c: 0 for c in QT_COLUMNS}, **r) for r in rows}


# closure does not depend on the visiting order: 70 is a breadcrumb of the seed 72 and, through 71's PrevQuestId,
# a chain member, so its own chain (69) and its breadcrumb (68) come in; for a quest that is only a breadcrumb (67)
# neither its chain (66) nor its breadcrumb (65) does
CHAIN = chain_rows(qrow(65, BreadcrumbForQuestId=67), qrow(66), qrow(67, BreadcrumbForQuestId=72, PrevQuestId=66),
                   qrow(68, BreadcrumbForQuestId=70), qrow(69), qrow(70, BreadcrumbForQuestId=72, PrevQuestId=69),
                   qrow(71, PrevQuestId=70), qrow(72))
check("quests: closure: a quest reached as a breadcrumb first and then through a chain gets its chain",
      [sorted(quests_gen.Chains(CHAIN).closure(seeds)) for seeds in ({71, 72}, {72, 71}, {72}, {71})],
      [[67, 68, 69, 70, 71, 72]] * 2 + [[67, 70, 72], [68, 69, 70, 71]])

# a link to a quest quest_template lacks is written as it is, with a warning
dangle_dir = os.path.join(qtmp, "dangle")
shutil.copytree(qsnap_dir, dangle_dir)
write_table(dangle_dir, "world.quest_template", QT_COLUMNS,
            Q_ROWS + [qrow(80, PrevQuestId=-998, NextQuestInChain=997, BreadcrumbForQuestId=996),
                      qrow(81, PrevQuestId=995, **rewards(905))])
has_quest_templates(dangle_dir)
dangle = common.Snapshot(dangle_dir)
check("quests: a dangling PrevQuestId is still written (allOf)",
      luaread.assignment(quests_gen.generate(dangle, QDATA.get, qov)["Quests.lua"], "quests")[81].split("|")[7], "995")
check("quests: warnings for PrevQuestId, NextQuestInChain, BreadcrumbForQuestId that name no quest",
      quests_gen.warnings(dangle, QDATA.get, qov),
      ["quest_template: quest 80: PrevQuestId -998 is no quest; it is written as it is (allOf/anyOf or activeQuest)",
       "quest_template: quest 80: NextQuestInChain 997 is no quest; it is written as it is (nextInChain, "
       "LD.questClosedBy)",
       "quest_template: quest 80: BreadcrumbForQuestId 996 is no quest; it is written as it is (breadcrumbFor, "
       "LD.questClosedBy)",
       "quest_template: quest 81: PrevQuestId 995 is no quest; it is written as it is (allOf/anyOf or activeQuest)"])

# the overrides: moves and an item left out; a move the rule no longer needs is a warning
write(qov, '{"toQuests": {"6": {"why": "a"}}, "toJourney": {"7": {"why": "b"}}, '
      '"notQuestByItem": {"924": {"why": "c"}}}\n')
qsel = quests_gen.Selection(qsnap, QDATA.get, qov)
check("quests: overrides move quests", (6 in qsel.quests, 7 in qsel.journey, 7 in qsel.quests), (True, True, False))
check("quests: overrides leave out an item of LD.questByItem",
      924 in luaread.assignment(quests_gen.generate(qsnap, QDATA.get, qov)["Quests.lua"], "questByItem"), False)
check("quests: needed overrides give no warning", quests_gen.warnings(qsnap, QDATA.get, qov), [])
write(qov, '{"toQuests": {"1": {"why": "a"}, "999": {"why": "a"}}, "toJourney": {"27": {"why": "b"}, '
      '"20": {"why": "b"}}, "notQuestByItem": {"922": {"why": "c"}}}\n')
check("quests: warnings for overrides that are not needed or cannot work",
      quests_gen.warnings(qsnap, QDATA.get, qov),
      ["overrides/quests.json: toQuests: quest 1 is in LD.quests by the rule; the override is no longer needed",
       "overrides/quests.json: toQuests: quest 999 is not in quest_template",
       "overrides/quests.json: toJourney: quest 20 has no giver or is disabled; LD.journey cannot list it",
       "overrides/quests.json: toJourney: quest 27 is not in LD.quests by the rule; the override is no longer needed",
       "overrides/quests.json: notQuestByItem: item 922 would not be in LD.questByItem anyway; the override is no "
       "longer needed"])
write(qov, '{"toQuests": {"6": {"why": "a"}}, "toJourney": {"6": {"why": "b"}}, "notQuestByItem": {}}\n')
raises("quests: a quest in both toQuests and toJourney is an error", common.OverrideError, quests_gen.load_overrides,
       qov)
two = dict(QDATA, **{"Instances.lua": QDATA["Instances.lua"].replace('quests="21"', 'quests="20,21"')})
raises("quests: a quest two instances list is an error", common.InputError, quests_gen.Selection, qsnap, two.get, None)
check("quests: the repository's overrides", quests_gen.load_overrides(),
      {"toQuests": {2299}, "toJourney": {151}, "notQuestByItem": {2173}})

# through main: a warning is exit 1, a broken override or input exit 2 (nothing written)
qdata_dir = os.path.join(qtmp, "data")
os.makedirs(qdata_dir)
for name, body in QDATA.items():
    write(os.path.join(qdata_dir, name), body)
quests_gen.OVERRIDES = qov
qargv = ["--db", qsnap_dir, "--data", qdata_dir, "--only", "quests"]
write(qov, '{"toQuests": {}, "toJourney": {}, "notQuestByItem": {}}\n')
result, out_text = quiet(G.main, qargv)
check("main: quests on the fixture", (result, sorted(f for f in os.listdir(qdata_dir) if f.endswith(".lua"))),
      (0, ["Attunements.lua", "Instances.lua", "Journey.lua", "Quests.lua"]))
qwritten = common.read(qdata_dir, "Quests.lua")
write(qov, '{"toQuests": {"1": {"why": "a"}}, "toJourney": {}, "notQuestByItem": {}}\n')
result, out_text = quiet(G.main, qargv + ["--check"])
check("main: an override the rule no longer needs is exit 1",
      (result, "WARNING: overrides/quests.json: toQuests: quest 1" in out_text), (1, True))
for label, ov, want in [
        ("a typo in a key", '{"toQuest": {}, "toJourney": {}, "notQuestByItem": {}}', "unknown key 'toQuest'"),
        ("no why", '{"toQuests": {"1": {}}, "toJourney": {}, "notQuestByItem": {}}',
         "overrides/quests.json.toQuests.1: key 'why' missing"),
        ("an id that is no number", '{"toQuests": {"q1": {"why": "a"}}, "toJourney": {}, "notQuestByItem": {}}',
         "key 'q1' is not a quest id"),
        ("a quest moved both ways", '{"toQuests": {"6": {"why": "a"}}, "toJourney": {"6": {"why": "b"}}, '
         '"notQuestByItem": {}}', "quest 6 is in both toQuests and toJourney")]:
    write(qov, ov)
    result, out_text = quiet(G.main, qargv)
    check("main: overrides/quests.json with %s is exit 2" % label, (result, want in out_text, "Traceback" in out_text),
          (2, True, False))
write(qov, '{"toQuests": {}, "toJourney": {}, "notQuestByItem": {}}\n')
write(os.path.join(qdata_dir, "Instances.lua"), two["Instances.lua"])
result, out_text = quiet(G.main, qargv)
check("main: a quest two instances list is exit 2",
      (result, "Instances.lua: quest 20 is in the quests of both x and g" in out_text), (2, True))
os.remove(os.path.join(qdata_dir, "Attunements.lua"))
result, out_text = quiet(G.main, qargv)
check("main: Attunements.lua missing is exit 2", (result, "Traceback" in out_text), (2, False))
check("main: ... nothing written", common.read(qdata_dir, "Quests.lua"), qwritten)
quests_gen.OVERRIDES = os.path.join(HERE, "overrides", "quests.json")
shutil.rmtree(qtmp)

# ----------------------------------------------------------------------
# vendors: Vendors.lua from a small snapshot built here
# ----------------------------------------------------------------------
VR_ITEM_COLUMNS = (["entry", "name", "Quality", "class", "InventoryType", "RequiredSkill", "RequiredSkillRank",
                    "RequiredReputationFaction", "BuyPrice"]
                   + ["spell%s_%d" % (k, i) for i in range(1, 6) for k in ("id", "trigger")])
VR_SPELL_COLUMNS = (["Id"] + ["%s%d" % (k, e) for e in (1, 2, 3) for k in (
    "Effect", "EffectTriggerSpell", "EffectItemType", "EffectBasePoints", "EffectBaseDice", "EffectApplyAuraName")]
    + ["Reagent%d" % k for k in range(1, 9)] + ["ReagentCount%d" % k for k in range(1, 9)])


def vitem(entry, name, quality=1, cls=15, slot=0, price=100, **kw):
    row = {"entry": entry, "name": name, "Quality": quality, "class": cls, "InventoryType": slot, "BuyPrice": price}
    row.update(kw)
    return row


def learns(spell_id, *taught, **kw):
    """A learn spell: effect 36 with the taught spells in effects 1, 2, ..."""
    row = {"Id": spell_id}
    for e, t in enumerate(taught, 1):
        row.update({"Effect%d" % e: 36, "EffectTriggerSpell%d" % e: t})
    row.update(kw)
    return row


def makes(spell_id, item_id=0, base=0, dice=1, effect=24, reagents=()):
    row = {"Id": spell_id, "Effect1": effect, "EffectItemType1": item_id, "EffectBasePoints1": base,
           "EffectBaseDice1": dice}
    for k, (reagent, n) in enumerate(reagents, 1):
        row.update({"Reagent%d" % k: reagent, "ReagentCount%d" % k: n})
    return row


V_ITEMS = [
    vitem(2001, "Green Sword", 2, 2, 13), vitem(2002, "White Sword", 1, 2, 13),
    vitem(2003, "Blue Bridle", 3, 15), vitem(2004, "Recipe: Stew", 1, 9, spellid_1=701),
    vitem(2005, "Expert Cookbook", 1, 9), vitem(2006, "Tome of Shot", 2, 9, price=0),
    vitem(2007, "Lesser Essence", 2, 7), vitem(2008, "Manna Biscuit", 1, 0, RequiredReputationFaction=529),
    vitem(2009, "Sunfruit", 1, 0, RequiredReputationFaction=529), vitem(2010, "Coarse Thread", 1, 7),
    vitem(2011, "Deprecated Green Sword", 2, 2, 13), vitem(2012, "Green Pouch", 2, 1, 18),
    vitem(2014, "Mantle of the Dawn", 2, 12, RequiredReputationFaction=529),
    vitem(2015, "Test Bridle", 3, 15),
]
V_SPELLS = [learns(701, 601), makes(601, 3001)]
V_VENDOR = ([{"entry": 10, "item": i} for i in (2001, 2002, 2005, 2010, 2099)]
            + [{"entry": 12, "item": i} for i in (2002, 2007, 2009, 2010, 2011, 2012, 2014, 2015)]
            + [{"entry": n, "item": 2003} for n in range(20, 30)]
            + [{"entry": 14, "item": i} for i in (2004, 2006, 2008)]
            + [{"entry": 11, "item": 2004, "maxcount": 2}])  # limited here, not in the template
V_TEMPLATE = [{"entry": 100, "item": 2001, "maxcount": 1}, {"entry": 100, "item": 2004}]
V_MOBS = [{"Entry": 10, "VendorTemplateId": 100}, {"Entry": 11, "VendorTemplateId": 100},
          {"Entry": 13, "VendorTemplateId": 101}]
vtmp = tempfile.mkdtemp(prefix="lootdata-vendors-")
vsnap_dir = os.path.join(vtmp, "snap")
os.makedirs(vsnap_dir)
write_table(vsnap_dir, "world.item_template", VR_ITEM_COLUMNS, V_ITEMS)
write_table(vsnap_dir, "world.spell_template", VR_SPELL_COLUMNS, V_SPELLS)
write_table(vsnap_dir, "world.npc_vendor", ["entry", "item", "maxcount"], V_VENDOR)
write_table(vsnap_dir, "world.npc_vendor_template", ["entry", "item", "maxcount"], V_TEMPLATE)
write_table(vsnap_dir, "world.creature_template", ["Entry", "VendorTemplateId", "TrainerTemplateId"], V_MOBS)
with open(os.path.join(vsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
VDATA = {"Quests.lua": 'LD.quests = {\n[1]="%s",\n}\n' % quest("", "2008:1,2010:5"),
         "Attunements.lua": 'LD.attunes = {\nk="raid|raids|both|x|1-60|24|9999",\n}\n'}
has_quest_templates(vsnap_dir)
vsnap = common.Snapshot(vsnap_dir)
vtext = vendors_gen.generate(vsnap, VDATA.get)["Vendors.lua"]
check("vendors: LD.vendors: kept items by id, * when a row has a limited supply (own rows and the template's); "
      "vendors without a kept item and an empty template left out", luaread.assignment(vtext, "vendors"),
      {**{10: "2001*,2004", 11: "2001*,2004*", 14: "2004,2006,2008"}, **{n: "2003" for n in range(20, 30)}})
vkeep = {e: vendors_gen.keep(r, vsnap.by_key("spell_template", "Id"), {2008, 2010})
         for e, r in vsnap.by_key("item_template").items()}
check("vendors: keep(): green gear, quality 3, a recipe that teaches a craft, a recipe of quality 2, a reputation "
      "item a quest names", sorted(e for e, k in vkeep.items() if k), [2001, 2003, 2004, 2006, 2008])
check("vendors: keep() leaves out white gear, a book without a craft, a green trade good, a reputation item no quest "
      "names, a quest item without reputation, leftovers, a green bag, a green reputation item no quest names",
      sorted(e for e, k in vkeep.items() if not k), [2002, 2005, 2007, 2009, 2010, 2011, 2012, 2014, 2015])
check("vendors: LD.vendorByItem: by npc, the first 8, then +<more>", luaread.assignment(vtext, "vendorByItem"),
      {2001: "10,11", 2003: "20,21,22,23,24,25,26,27,+2", 2004: "10,11,14", 2006: "14", 2008: "14"})
check("vendors: LD.price: BuyPrice, none without one", luaread.assignment(vtext, "price"),
      {2001: 100, 2003: 100, 2004: 100, 2008: 100})
check("vendors: by_item_text at the edge", (vendors_gen.by_item_text(list(range(1, 9))),
                                            vendors_gen.by_item_text(list(range(1, 10)))),
      ("1,2,3,4,5,6,7,8", "1,2,3,4,5,6,7,8,+1"))
ok("vendors: the file layout", vtext.startswith("\n".join([
    common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end", vendors_gen.VENDORS_HEAD,
    "LD.vendors = {", '[10]="2001*,2004",'])) and vtext.endswith('[2008]=100,\n}\n'))
check("vendors: the sections in order", [line for line in vtext.split("\n") if line.startswith(("LD.", "--"))][1:],
      [vendors_gen.VENDORS_HEAD, "LD.vendors = {", vendors_gen.BY_ITEM_HEAD, "LD.vendorByItem = {",
       vendors_gen.PRICE_HEAD, "LD.price = {"])

# through main: written; a missing input file or table is exit 2, nothing written
vdata_dir = os.path.join(vtmp, "data")
os.makedirs(vdata_dir)
for name, body in VDATA.items():
    write(os.path.join(vdata_dir, name), body)
vargv = ["--db", vsnap_dir, "--data", vdata_dir, "--only", "vendors"]
result, out_text = quiet(G.main, vargv)
check("main: vendors on the fixture", (result, common.read(vdata_dir, "Vendors.lua") == vtext), (0, True))
os.remove(os.path.join(vdata_dir, "Quests.lua"))
result, out_text = quiet(G.main, vargv)
check("main: vendors without Quests.lua is exit 2", (result, "Traceback" in out_text), (2, False))
write(os.path.join(vdata_dir, "Quests.lua"), VDATA["Quests.lua"])
os.remove(os.path.join(vsnap_dir, "world.npc_vendor_template.tsv"))
result, out_text = quiet(G.main, vargv)
check("main: vendors without npc_vendor_template is exit 2",
      (result, "no table world.npc_vendor_template" in out_text, common.read(vdata_dir, "Vendors.lua") == vtext),
      (2, True, True))
shutil.rmtree(vtmp)

# ----------------------------------------------------------------------
# recipes: Recipes.lua from a small snapshot built here
# ----------------------------------------------------------------------
R_SPELLS = [
    makes(601, 3001, reagents=[(3101, 2), (3102, 1), (3103, 4)]),  # count 0 + 1
    makes(602, 3002, base=1, dice=2,                     # rolls 3-..: the least, 3; all 8 reagent slots
          reagents=[(3110 + k, k) for k in range(1, 9)]),
    makes(603, 3003, dice=0),                            # 0: makes 1
    makes(604, 99, effect=53),                           # an enchant: 0:0
    {"Id": 605, "Effect1": 2},                           # no craft
    makes(606, 3006), makes(607, 3007, base=1), makes(608, 3008), makes(609, 3009),
    learns(701, 601), learns(702, 602), learns(703, 603), learns(704, 604), learns(705, 605),
    learns(706, 612, 606),                               # 606 only in effect 2: not a trainer craft
    learns(707, 607), learns(708, 608), learns(709, 609),
    {"Id": 710, "Effect1": 6, "EffectTriggerSpell1": 601},  # not a learn spell
]
R_ITEMS = [
    vitem(3201, "Recipe: One", 1, 9, RequiredSkill=165, RequiredSkillRank=50, spellid_1=701),
    vitem(3202, "Recipe: One Again", 1, 9, RequiredSkill=165, RequiredSkillRank=75, spellid_1=701),
    vitem(3203, "Deprecated Recipe: Nine", 1, 9, RequiredSkill=165, RequiredSkillRank=1, spellid_1=709),
    vitem(3204, "Book: Conjure", 1, 9, spellid_1=707),
    vitem(3205, "Formula: Shine", 1, 9, RequiredSkill=333, RequiredSkillRank=10, spellid_1=704),
]


def trow(entry, spell, skill=165, value=40, cost=100, level=0):
    return {"entry": entry, "spell": spell, "reqskill": skill, "reqskillvalue": value, "spellcost": cost,
            "reqlevel": level}


R_TRAINER = [trow(40, 701, level=5), trow(40, 708, value=90, cost=200), trow(60, 702, 164, 10, 50),
             trow(60, 705, 164), trow(60, 706, 164), trow(70, 707, 0, 0), trow(41, 710),
             trow(42, 703, 186, 1, 10), trow(42, 704, 333, 1, 10)]
R_TEMPLATE = [trow(900, 701, level=5), trow(900, 702, 164, 10, 50), trow(900, 708, value=90, cost=100)]
rtmp = tempfile.mkdtemp(prefix="lootdata-recipes-")
rsnap_dir = os.path.join(rtmp, "snap")
os.makedirs(rsnap_dir)
write_table(rsnap_dir, "world.item_template", VR_ITEM_COLUMNS, R_ITEMS)
write_table(rsnap_dir, "world.spell_template", VR_SPELL_COLUMNS, R_SPELLS)
T_COLUMNS = ["entry", "spell", "reqskill", "reqskillvalue", "spellcost", "reqlevel"]
write_table(rsnap_dir, "world.npc_trainer", T_COLUMNS, R_TRAINER)
write_table(rsnap_dir, "world.npc_trainer_template", T_COLUMNS, R_TEMPLATE)
write_table(rsnap_dir, "world.creature_template", ["Entry", "VendorTemplateId", "TrainerTemplateId"],
            [{"Entry": 50, "TrainerTemplateId": 900}, {"Entry": 51, "TrainerTemplateId": 901}])
with open(os.path.join(rsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(rsnap_dir)
rsnap = common.Snapshot(rsnap_dir)
rtext = recipes_gen.generate(rsnap, {}.get)["Recipes.lua"]
check("recipes: LD.crafts: result and least count (at least 1), reagents in slot order (all 8 slots), the highest "
      "skill rank of the recipes before the trainer's, recipe items by id, an enchant 0:0, no skill for a class "
      "conjure, no leftover recipes, nothing that is no craft or only taught in effect 2",
      luaread.assignment(rtext, "crafts"),
      {601: "3001:1|3101:2,3102:1,3103:4|165:75|3201,3202",
       602: "3002:3|%s|164:10" % ",".join("%d:%d" % (3110 + k, k) for k in range(1, 9)), 603: "3003:1||186:1",
       604: "0:0||333:10|3205", 607: "3007:2|||3204", 608: "3008:1||165:90"})
check("recipes: LD.trainer: only rows with a profession, the values of the trainer with the lowest id (40 asks 200, "
      "the template of 50 asks 100), the set", luaread.assignment(rtext, "trainer"),
      {601: "165:40|100|5|1", 602: "164:10|50|0|3", 603: "186:1|10|0|2", 604: "333:1|10|0|2",
       608: "165:90|200|0|1"})
check("recipes: LD.trainerSets numbered by their sorted id lists (own rows and TrainerTemplateId)",
      luaread.assignment(rtext, "trainerSets"), {1: "40,50", 2: "42", 3: "50,60"})
ok("recipes: the file layout", rtext.startswith("\n".join([
    common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end", recipes_gen.CRAFTS_HEAD,
    "LD.crafts = {", '[601]="3001:1|3101:2,3102:1,3103:4|165:75|3201,3202",'])) and rtext.endswith('[3]="50,60",\n}\n'))
check("recipes: the sections in order", [line for line in rtext.split("\n") if line.startswith(("LD.", "--"))][1:],
      [recipes_gen.CRAFTS_HEAD, "LD.crafts = {", recipes_gen.TRAINER_HEAD, "LD.trainer = {", recipes_gen.SETS_HEAD,
       "LD.trainerSets = {"])
rargv = ["--db", rsnap_dir, "--data", rtmp, "--only", "recipes"]
result, out_text = quiet(G.main, rargv)
check("main: recipes on the fixture", (result, common.read(rtmp, "Recipes.lua") == rtext), (0, True))
write_table(rsnap_dir, "world.npc_trainer", ["entry", "spell"], R_TRAINER)
result, out_text = quiet(G.main, rargv)
check("main: recipes with a column missing is exit 2",
      (result, "world.npc_trainer has no column reqskill" in out_text, "Traceback" in out_text), (2, True, False))
shutil.rmtree(rtmp)

# ----------------------------------------------------------------------
# world: World.lua from a small snapshot built here
# ----------------------------------------------------------------------
W_ITEMS = [
    item_row(4001, "World Sword", **dict(GEAR, **{"class": 2}, InventoryType=13)),
    item_row(4002, "Zone Axe", **dict(GEAR, **{"class": 2}, InventoryType=17)),
    item_row(4003, "Inside Axe", **dict(GEAR, **{"class": 2}, InventoryType=17)),
    item_row(4004, "Rare Blade", **dict(GEAR, **{"class": 2}, InventoryType=13)),
    item_row(4005, "Recipe: Common", Quality=2, **{"class": 9}),
    item_row(4006, "Recipe: Fewer", Quality=2, **{"class": 9}),
    item_row(4007, "Formula: Boss", Quality=3, **{"class": 9}),
    item_row(4008, "Formula: Boss Inside", Quality=3, **{"class": 9}),
    item_row(4009, "Likely Sword", **dict(GEAR, **{"class": 2}, InventoryType=13)),
    item_row(4010, "White World Vest", **dict(GEAR, Quality=1)),
    item_row(4011, "World Gem", Quality=2, **{"class": 7}),
    item_row(4012, "Winter Hat", **dict(GEAR, InventoryType=1)),
    item_row(4013, "Green Helm", **dict(GEAR, InventoryType=1)),
    item_row(4014, "Green Gem", Quality=2, **{"class": 7}),
    item_row(4015, "Blue Card", Quality=3),
    item_row(4016, "Boss Helm", **dict(GEAR, InventoryType=1)),
]


def wmob(entry, loot_id=0, lo=10, hi=11, rank=0):
    return mob(entry, loot_id, MinLevel=lo, MaxLevel=hi, Rank=rank)


# levels: 4001 has low droppers 1-5 (6 has no spawn; 7 is above 2 %); 4005 has 21-28
W_MOBS = ([wmob(1, 1, 10, 11), wmob(2, 2, 11, 12), wmob(3, 3, 12, 13), wmob(4, 4, 13, 14), wmob(5, 5, 30, 31),
           wmob(6, 6, 50, 51), wmob(7, 7, 60, 60)]
          + [wmob(10, 10), wmob(11, 11), wmob(12, 12), wmob(13, 13), wmob(20, 20)]
          + [wmob(21, 21, 5, 6)] + [wmob(e, e, 10, 12) for e in range(22, 28)] + [wmob(28, 28, 20, 40)]
          + [wmob(e, e) for e in range(29, 36)]
          + [wmob(40, 40, rank=3), wmob(41, 41, rank=3), wmob(42, 42, rank=3), wmob(43, 43, rank=3), wmob(44, 44)]
          + [wmob(50, 50, rank=4), wmob(51, 51, rank=2), wmob(52, 52, rank=3), wmob(53, 0, rank=3),
             wmob(54, 54, rank=4), wmob(55, 55, rank=4), wmob(56, 56, rank=1)]
          + [wmob(60, 60), wmob(61, 61), wmob(63, 63), wmob(65, 65), wmob(66, 66), wmob(67, 67)])
W_SPAWNS = ([spawn(2000 + e, e, 0) for e in (1, 2, 3, 4, 7, 11, 20, 50, 51, 52, 53, 54, 56, 60, 61, 65, 40, 44)]
            + [spawn(2000 + e, e, 0) for e in list(range(21, 36)) + [66, 67]] + [spawn(2166, 66, 36)]
            + [spawn(2005, 5, 36), spawn(2010, 10, 33), spawn(2012, 12, 209), spawn(2013, 13, 209),
               spawn(2041, 41, 531), spawn(2042, 42, 509), spawn(2043, 43, 531), spawn(2154, 54, 509),
               spawn(2063, 63, 36)])
W_REF_LOOT = [lrow(60100, 4001, "1"), lrow(60100, 4010, "1"), lrow(60100, 4011, "1"),
              lrow(30001, 4002, "1"), lrow(30008, 4003, "1"), lrow(34023, 4007, "1"), lrow(34024, 4008, "1"),
              lrow(60101, 4012, "1"), lrow(34023, 4016, "50")]
W_LOOT = ([lrow(e, 0, "100", ref=60100) for e in (1, 2, 3, 4, 5, 6)] + [lrow(7, 4001, "2")]  # 2 %: not low
          + [lrow(e, 0, "100", ref=30001) for e in (10, 11)] + [lrow(e, 0, "100", ref=30008) for e in (12, 13)]
          + [lrow(20, 4004, "1")]
          + [lrow(e, 4005, "0.4") for e in range(21, 25)] + [lrow(e, 4005, "0.6") for e in range(25, 29)]
          + [lrow(e, 4006, "0.5") for e in range(29, 36)]
          + [lrow(40, 0, "100", ref=34023), lrow(41, 0, "100", ref=34023), lrow(42, 0, "100", ref=34024),
             lrow(43, 0, "100", ref=34024), lrow(44, 0, "100", ref=60101, condition=9)]
          + [lrow(e, 0, "100", ref=r) for e, r in ((40, 34023), (42, 34024)) for _n in (1, 2)]  # 1 - 0.99^3
          + [lrow(e, 4009, "2.5") for e in (1, 2)] + [lrow(e, 4016, "0.5") for e in (29, 30)]
          + [lrow(e, 4013, "30") for e in (50, 60, 63, 66)] + [lrow(61, 4014, "30"), lrow(65, 4013, "1"),
                                                                 lrow(67, 4015, "30")]
          + [lrow(e, 4014, "5") for e in (51, 52, 54, 55)])
wtmp = tempfile.mkdtemp(prefix="lootdata-world-")
wsnap_dir = os.path.join(wtmp, "snap")
os.makedirs(wsnap_dir)
write_table(wsnap_dir, "world.item_template", ITEM_COLUMNS, W_ITEMS)
write_table(wsnap_dir, "world.creature_template", MT_COLUMNS, W_MOBS)
write_table(wsnap_dir, "world.creature", ["guid", "id", "map", "position_x", "position_y", "position_z"], W_SPAWNS)
write_table(wsnap_dir, "world.creature_spawn_entry", ["guid", "entry"], [{"guid": 2041, "entry": 41}])
write_table(wsnap_dir, "world.spawn_group", ["Id", "Type"], [])
write_table(wsnap_dir, "world.spawn_group_entry", ["Id", "Entry"], [])
write_table(wsnap_dir, "world.spawn_group_spawn", ["Id", "Guid"], [])
write_table(wsnap_dir, "world.creature_loot_template", LOOT_ROWS, W_LOOT)
write_table(wsnap_dir, "world.reference_loot_template", LOOT_ROWS, W_REF_LOOT)
write_table(wsnap_dir, "world.gameobject_loot_template", LOOT_ROWS, [])
write_table(wsnap_dir, "world.conditions", COND_COLUMNS, [cond(9, 12, 2)])
with open(os.path.join(wsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
WDATA = {"Quests.lua": 'LD.quests = {\n[1]="%s",\n}\n' % quest("n60"),
         "Attunements.lua": 'LD.attunes = {\nk="raid|raids|both|x|1-60|24|9999",\n}\n',
         "Instances.lua": 'LD.instances = {\nx={bosses={{npc=63}},map=36},\n}\n'}
wov = os.path.join(wtmp, "world.json")
write(wov, '{"notWorldDrop": {}}\n')
has_quest_templates(wsnap_dir)
wsnap = common.Snapshot(wsnap_dir)
wruled = world_gen.ruled_world_drops(wsnap)
wtext = world_gen.generate(wsnap, WDATA.get, wov)["World.lua"]
check("world: LD.worldDrops: band of the low droppers (spawned, under 2 %), their median chance; a zone drop with a "
      "creature outside; a recipe 8 creatures drop directly; a formula whose dropper outside drops it above 2 %",
      luaread.assignment(wtext, "worldDrops"),
      {4001: "10-31:1", 4002: "10-11:1", 4005: "6-20:0.5", 4007: "10-11:1"})
check("world: not a world drop: a zone drop only inside, gear one creature drops directly, a recipe only 7 drop, a "
      "formula with no dropper outside, above 2 % only, white, a gem, only through an event row, gear few drop, a "
      "card, gear 2 drop directly under 2 % and a boss through a reference above (rule 3 looks at the low droppers only)",
      sorted(set(i["entry"] for i in W_ITEMS) - set(wruled)),
      [4003, 4004, 4006, 4008, 4009, 4010, 4011, 4012, 4013, 4014, 4015, 4016])
check("world: percentile: xs[round(p * (len - 1))]",
      [world_gen.percentile(list(range(21)), p) for p in world_gen.BAND], [1, 19])
check("world: LD.rares: rank 2, 3, 4 with a loot table and only open-world spawns",
      luaread.assignment(wtext, "rares"), [40, 50, 51, 52])
check("world: format 2 writes no LD.rareFlags", "rareFlags" in wtext, False)
W_MOBS_LISTED = [1, 2, 7, 20, 29, 30, 31, 32, 33, 34, 35, 60, 65]
check("world: LD.worldMobs: only outside, not rare, its LD.loot lists green gear (also a world drop from 2 % (7); "
      "not one under 2 % (21-28), not a gem (61) or a blue card (67), not a creature with a spawn inside (63, 66), "
      "not an event drop (44))",
      luaread.assignment(wtext, "worldMobs"), W_MOBS_LISTED)
ok("world: the file layout", wtext == "\n".join(
    [common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end", world_gen.DROPS_HEAD,
     "LD.worldDrops = {", '[4001]="10-31:1",', '[4002]="10-11:1",', '[4005]="6-20:0.5",', '[4007]="10-11:1",', "}",
     world_gen.RARES_HEAD, "LD.rares = {40,50,51,52}", world_gen.MOBS_HEAD, "LD.worldMobs = {1,2,7,20,29,30,31,32,33,34,35,60,65}", ""]))
check("world: no warnings without overrides", world_gen.warnings(wsnap, WDATA.get, wov), [])
write(wov, '{"notWorldDrop": {"4005": {"why": "a"}}}\n')
wlater = luaread.assignment(world_gen.generate(wsnap, WDATA.get, wov)["World.lua"], "worldDrops")
check("world: notWorldDrop leaves an item out", sorted(wlater), [4001, 4002, 4007])
check("world: ... and LD.loot lists it again (its droppers become world mobs)",
      luaread.assignment(world_gen.generate(wsnap, WDATA.get, wov)["World.lua"], "worldMobs"),
      sorted(W_MOBS_LISTED + list(range(21, 29))))
check("world: a needed override gives no warning", world_gen.warnings(wsnap, WDATA.get, wov), [])
write(wov, '{"notWorldDrop": {"4003": {"why": "a"}, "9999": {"why": "b"}}}\n')
check("world: warnings for an override the rule no longer needs and for an unknown item",
      world_gen.warnings(wsnap, WDATA.get, wov),
      ["overrides/world.json: notWorldDrop: item 4003 is not a world drop by the rule; the override is no longer "
       "needed", "overrides/world.json: notWorldDrop: item 9999 is not in item_template"])
check("world: the repository's overrides", sorted(world_gen.load_overrides()),
      [12698, 12716, 12717, 14509, 14510, 14511, 16253, 22388, 22389, 22390, 22890])

# through main: written; a broken override, a missing input or table is exit 2 and writes nothing
wdata_dir = os.path.join(wtmp, "data")
os.makedirs(wdata_dir)
for name, body in WDATA.items():
    write(os.path.join(wdata_dir, name), body)
world_gen.OVERRIDES = wov
write(wov, '{"notWorldDrop": {}}\n')
wargv = ["--db", wsnap_dir, "--data", wdata_dir, "--only", "world"]
result, out_text = quiet(G.main, wargv)
check("main: world on the fixture", (result, common.read(wdata_dir, "World.lua") == wtext), (0, True))
write(wov, '{"notWorldDrop": {"4003": {"why": "a"}}}\n')
result, out_text = quiet(G.main, wargv + ["--check"])
check("main: an override the rule no longer needs is exit 1",
      (result, "WARNING: overrides/world.json: notWorldDrop: item 4003" in out_text), (1, True))
for label, ov, want in [("a typo", '{"notWorldDrops": {}}', "unknown key 'notWorldDrops'"),
                        ("no why", '{"notWorldDrop": {"4005": {}}}', "key 'why' missing"),
                        ("not JSON", '{"notWorldDrop": ', "not JSON")]:
    write(wov, ov)
    result, out_text = quiet(G.main, wargv)
    check("main: overrides/world.json with %s is exit 2" % label, (result, want in out_text, "Traceback" in out_text),
          (2, True, False))
write(wov, '{"notWorldDrop": {}}\n')
os.remove(os.path.join(wdata_dir, "Instances.lua"))
result, out_text = quiet(G.main, wargv)
check("main: world without Instances.lua is exit 2", (result, "Traceback" in out_text), (2, False))
write(os.path.join(wdata_dir, "Instances.lua"), WDATA["Instances.lua"])
os.remove(os.path.join(wsnap_dir, "world.spawn_group_spawn.tsv"))
result, out_text = quiet(G.main, wargv)
check("main: world without spawn_group_spawn is exit 2",
      (result, "no table world.spawn_group_spawn" in out_text, common.read(wdata_dir, "World.lua") == wtext),
      (2, True, True))
world_gen.OVERRIDES = os.path.join(HERE, "overrides", "world.json")
shutil.rmtree(wtmp)

# ----------------------------------------------------------------------
# sources: Sources.lua from the other files and a small snapshot built here
# ----------------------------------------------------------------------
S_ITEMS = [
    item_row(5001, "White Vest", InventoryType=5),          # gear of quality 1: k
    item_row(5002, "Bread", **{"class": 0}),                # white food nothing names: no k
    item_row(5003, "Blue Gem", Quality=3, **{"class": 7}),  # quality 3: k
    item_row(5004, "Thread", **{"class": 7}),               # a quest asks for it: k
    item_row(5005, "Green Bag", Quality=2, InventoryType=18),  # a bag is no gear: no k
    item_row(5006, "Attuned Shirt", InventoryType=4),       # a shirt, but an attunement goal: k
    item_row(5008, "Recipe: Bread", **{"class": 9}, spellid_1=801),  # teaches a craft (items.kept): k
    item_row(5011, "Linen Shirt", InventoryType=4),         # a shirt nothing names: no k
    item_row(5012, "Green Thread", Quality=2, **{"class": 7}),  # quality 2, not gear: no k
    item_row(7004, "Epic Vest", Quality=4, InventoryType=5),  # a token gives it and a craft makes it
]
S_SPELLS = [{"Id": 801, "Effect1": 36, "EffectTriggerSpell1": 802}, {"Id": 802, "Effect1": 24}]


def srecord(choice="", fixed="", req=""):
    fields = ["Q", "1", "1"] + [""] * 22
    fields[13], fields[15], fields[16] = req, choice, fixed
    return "|".join(fields)


SDATA = {
    "Creatures.lua": ('LD.loot = {\n[1]="6001:50",\n[2]="6001:-60,6003:2",\n[3]="6001:50,7002:5",\n'
                      + "".join('[%d]="6001:1",\n' % n for n in range(4, 10)) + "}\n"),
    "Quests.lua": ('LD.quests = {\n[10]="%s",\n[11]="%s",\n[12]="%s",\n[13]="%s",\n}\n'
                   % (srecord("7001:1", "7002:1,7003:1"), srecord("", "7001:1"), srecord("7001:1,7002:1", "7002:2"),
                      srecord(req="5004:2"))
                   + 'LD.questByItem = {\n[7001]="10,11,12",\n[7002]="12,10",\n}\n'
                   + 'LD.tokens = {\n[8001]="0:7002,8:7004",\n[8000]="0:7004",\n}\n'),
    "Attunements.lua": 'LD.attunes = {\nk="raid|raids|both|x|1-60|24|5006",\n}\n',
    "World.lua": 'LD.worldDrops = {\n[6001]="10-20:1",\n[7005]="1-2:1",\n}\n',
    "Vendors.lua": 'LD.vendorByItem = {\n[7005]="5",\n[5001]="7,8",\n}\n',
    "Recipes.lua": ('LD.crafts = {\n' + "".join('[%d]="%s",\n' % c for c in (
        (910, "5001:2|5004:1|165:1"), (901, "5001:1"), (902, "5002:1"), (903, "5003:1"), (904, "5004:1"),
        (905, "5005:1"), (906, "5006:1"), (907, "5008:1"), (908, "5099:1"), (909, "0:0||333:1"), (911, "5011:1"),
        (912, "5012:1"), (913, "7004:1"))) + "}\n"),
}
SOURCES = {
    5001: "v,k901,k910", 5003: "k903", 5004: "k904", 5006: "k906", 5008: "k907",
    6001: "n2:-60,n1:50,n3:50,o1:50,n4:1,n5:1,n6:1,n7:1,+3,w", 6003: "n2:2,o7:2",
    7001: "c10,c12,q11", 7002: "n3:5,c12,q10,q12,t8001", 7004: "k913,t8000,t8001", 7005: "w,v",
}
stmp = tempfile.mkdtemp(prefix="lootdata-sources-")
ssnap_dir = os.path.join(stmp, "snap")
os.makedirs(ssnap_dir)
write_table(ssnap_dir, "world.item_template", ITEM_COLUMNS, S_ITEMS)
write_table(ssnap_dir, "world.spell_template", SPELL_COLUMNS, S_SPELLS)
write_table(ssnap_dir, "world.creature_template", ["Entry", "LootId"], [])
write_table(ssnap_dir, "world.gameobject_template", ["entry", "type", "data1"], [])
for table in ("creature_loot_template", "gameobject_loot_template", "reference_loot_template"):
    write_table(ssnap_dir, "world." + table, LOOT_COLUMNS, [])
with open(os.path.join(ssnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(ssnap_dir)
# The object drops come from creatures.object_loot() (tested with creatures);
# a stand-in here, so the sources fixture needs no objects of its own.
S_OBJECT_LOOT = [(1, "6001:50"), (2, "6001:0.05"), (7, "6003:2")]
REPO_OBJECT_LOOT = creatures_gen.object_loot
creatures_gen.object_loot = lambda snap, data: list(S_OBJECT_LOOT)
ssnap = common.Snapshot(ssnap_dir)
stext = sources_gen.generate(ssnap, SDATA.get)["Sources.lua"]
sgot = luaread.assignment(stext, "sources")
check("sources: LD.sources (drops best |chance| first, creatures before objects on a tie, then by id, 8 and +<n>; "
      "drops before c, then q from LD.questByItem; w; v; k by spell for the items with_source() keeps; t by token)",
      sgot, SOURCES)
check("sources: no k for white food, a bag, a shirt or a green trade good nothing names, an item item_template lacks, "
      "an enchant; no q for a reward LD.questByItem leaves out (7003)",
      [i for i in (5002, 5005, 5011, 5012, 5099, 0, 7003) if i in sgot], [])
check("sources: drop_parts at the edge of the cap", (
    sources_gen.drop_parts([("n", n, "1") for n in range(1, 9)]),
    sources_gen.drop_parts([("n", n, "1") for n in range(1, 10)])),
    (["n%d:1" % n for n in range(1, 9)], ["n%d:1" % n for n in range(1, 9)] + ["+1"]))
check("sources: drop_parts: a tie of the same kind is by id, whatever the input order",
      sources_gen.drop_parts([("n", 9, "5"), ("o", 7, "5"), ("n", 2, "5"), ("o", 3, "5")]),
      ["n2:5", "n9:5", "o3:5", "o7:5"])
check("sources: drop_parts: a tie between a creature and an object of a lower id",
      sources_gen.drop_parts([("o", 1, "5"), ("n", 9, "5"), ("o", 2, "-5.5")]), ["o2:-5.5", "n9:5", "o1:5"])
ok("sources: the file layout", stext == "\n".join(
    [common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end", sources_gen.HEAD,
     "LD.sources = {"] + ["[%d]=%s," % (i, common.lua_string(SOURCES[i])) for i in sorted(SOURCES)] + ["}", ""]))
srows = ssnap.by_key("item_template")
sspells = ssnap.by_key("spell_template", "Id")
check("sources: items.with_source(): named, gear from quality 1, quality 3, kept",
      [e for e in sorted(srows) if items_gen.with_source(e, srows[e], sspells, set(), {5004, 5006})],
      [5001, 5003, 5004, 5006, 5008, 7004])
check("sources: the order in GENERATORS: after creatures, world, vendors, recipes and quests, before items",
      [G.GENERATORS.index(m) < G.GENERATORS.index(sources_gen) for m in (creatures_gen, world_gen, vendors_gen,
                                                                          recipes_gen, quests_gen)]
      + [G.GENERATORS.index(sources_gen) < G.GENERATORS.index(items_gen)], [True] * 6)

# through main: written; an inconsistent or missing input, a missing table is exit 2, nothing written
sdata_dir = os.path.join(stmp, "data")
os.makedirs(sdata_dir)
for name, body in SDATA.items():
    write(os.path.join(sdata_dir, name), body)
sargv = ["--db", ssnap_dir, "--data", sdata_dir, "--only", "sources"]
result, out_text = quiet(G.main, sargv)
check("main: sources on the fixture", (result, common.read(sdata_dir, "Sources.lua") == stext), (0, True))
result, out_text = quiet(G.main, sargv + ["--check"])
check("main: sources --check after writing", (result, "0 of 1 files differ" in out_text), (0, True))
write(os.path.join(sdata_dir, "Quests.lua"), SDATA["Quests.lua"].replace('[7002]="12,10"', '[7002]="12,11"'))
result, out_text = quiet(G.main, sargv)
check("main: LD.questByItem names a quest that does not reward the item: exit 2",
      (result, "lists quest 11 for item 7002" in out_text, "Traceback" in out_text), (2, True, False))
write(os.path.join(sdata_dir, "Quests.lua"), SDATA["Quests.lua"])
os.remove(os.path.join(sdata_dir, "Recipes.lua"))
result, out_text = quiet(G.main, sargv)
check("main: sources without Recipes.lua is exit 2", (result, "Traceback" in out_text), (2, False))
write(os.path.join(sdata_dir, "Recipes.lua"), SDATA["Recipes.lua"])
os.remove(os.path.join(ssnap_dir, "world.reference_loot_template.tsv"))
result, out_text = quiet(G.main, sargv)
check("main: sources without reference_loot_template is exit 2",
      (result, "no table world.reference_loot_template" in out_text, common.read(sdata_dir, "Sources.lua") == stext),
      (2, True, True))
creatures_gen.object_loot = REPO_OBJECT_LOOT
shutil.rmtree(stmp)

# ----------------------------------------------------------------------
# locale: Locale/deDE.lua from a small snapshot built here (no zhCN in format 2)
# ----------------------------------------------------------------------
LDATA = {
    "Items.lua": 'LD.items = {\n[1]="a",\n[2]="b",\n[3]="c",\n}\n',
    "Creatures.lua": 'LD.mobs = {\n[10]="a",\n}\nLD.objects = {\n[20]="a|3",\n}\n',
    "Services.lua": 'LD.services = {\n[11]="t|1|0|1,2,3,1|N|S",\n}\n',
    "Quests.lua": 'LD.quests = {\n[30]="Q",\n}\n',
    "Journey.lua": 'LD.journey = {\n[31]="J",\n}\n',
    "Gold.lua": 'LD.goldNames = {\n[12]="Gold mob",\n}\n',
}
ltmp = tempfile.mkdtemp(prefix="lootdata-locale-")
lsnap_dir = os.path.join(ltmp, "snap")
os.makedirs(lsnap_dir)
write_table(lsnap_dir, "de.locales_item", ["entry", "name_loc3"],
            [{"entry": 1, "name_loc3": "Eins"}, {"entry": 2, "name_loc3": ""}, {"entry": 3, "name_loc3": None},
             {"entry": 4, "name_loc3": "Vier"}])
for db, n in (("de", 3),):
    write_table(lsnap_dir, db + ".locales_creature", ["entry", "name_loc%d" % n],
                [{"entry": e, "name_loc%d" % n: "%s %d" % (db, e)} for e in (10, 11, 12)])
    write_table(lsnap_dir, db + ".locales_gameobject", ["entry", "name_loc%d" % n],
                [{"entry": e, "name_loc%d" % n: "%s %d" % (db, e)} for e in (20, 21)])
write_table(lsnap_dir, "de.locales_quest", ["entry", "Title_loc3", "Objectives_loc3"],
            [{"entry": 30, "Title_loc3": "Dreißig", "Objectives_loc3": 'Sagt "Hallo"\nund geht. '},
             {"entry": 31, "Title_loc3": "Einunddreißig", "Objectives_loc3": "Nur Journey"},
             {"entry": 32, "Title_loc3": "Nicht gelistet", "Objectives_loc3": "x"}])
with open(os.path.join(lsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(lsnap_dir)
lsnap = common.Snapshot(lsnap_dir)
lov = os.path.join(ltmp, "names_de.json")
write(lov, '{"items": {}, "mobs": {}, "objects": {}, "quests": {}}\n')
locale_gen.OVERRIDES = lov
lfiles = locale_gen.generate(lsnap, LDATA.get)
check("locale: deDE.lua: the ids the English files list (LD.items; LD.mobs, LD.services and LD.goldNames; LD.objects; "
      "LD.quests and LD.journey; questText only LD.quests) with a text; no NULL or empty text; the text as it is",
      lfiles["Locale/deDE.lua"], "\n".join([
          common.header(COMMIT), "", 'if GetLocale() ~= "deDE" then return end', "local LD = EldoUI_LootData",
          "if not LD then return end", "LD.L = {}",
          "LD.L.items = {", '[1]="Eins",', "}",
          "LD.L.mobs = {", '[10]="de 10",', '[11]="de 11",', '[12]="de 12",', "}",
          "LD.L.objects = {", '[20]="de 20",', "}",
          "LD.L.quests = {", '[30]="Dreißig",', '[31]="Einunddreißig",', "}",
          "LD.L.questText = {", '[30]="Sagt \\"Hallo\\"\\nund geht. ",', "}", ""]))
check("locale: only German (format 2: no Locale/zhCN.lua); the snapshot needs no zh tables",
      (locale_gen.OUTPUTS, [t for t in locale_gen.TABLES if not t.startswith("de.")]), (["Locale/deDE.lua"], []))
check("locale: the order in GENERATORS: after items and gold (and every file it reads), before core",
      [G.GENERATORS.index(m) < G.GENERATORS.index(locale_gen) for m in (items_gen, creatures_gen, quests_gen, gold_gen)]
      + [G.GENERATORS.index(locale_gen) < G.GENERATORS.index(core)], [True] * 5)

# through main: the file written (Locale/ made); a missing input or table is exit 2, nothing written
ldata_dir = os.path.join(ltmp, "data")
os.makedirs(ldata_dir)
for name, body in LDATA.items():
    write(os.path.join(ldata_dir, name), body)
largv = ["--db", lsnap_dir, "--data", ldata_dir, "--only", "locale"]
result, out_text = quiet(G.main, largv)
check("main: locale on the fixture", (result, [common.read(ldata_dir, p) == lfiles[p] for p in locale_gen.OUTPUTS]),
      (0, [True]))
os.remove(os.path.join(ldata_dir, "Services.lua"))
result, out_text = quiet(G.main, largv)
check("main: locale without Services.lua is exit 2", (result, "Traceback" in out_text), (2, False))
write(os.path.join(ldata_dir, "Services.lua"), LDATA["Services.lua"])
os.remove(os.path.join(lsnap_dir, "de.locales_quest.tsv"))
write(os.path.join(ldata_dir, "Locale", "deDE.lua"), "old\n")
result, out_text = quiet(G.main, largv)
check("main: locale without de.locales_quest is exit 2, nothing written",
      (result, "no table de.locales_quest" in out_text, common.read(ldata_dir, "Locale/deDE.lua")), (2, True, "old\n"))

# overrides/names_de.json: a named correction of a broken German name
# (the classic-db text it was made for in classicdb)
check("locale: no correction, no warning", locale_gen.warnings(lsnap, LDATA.get), [])
write(lov, '{"items": {"1": {"name": "Eins!", "classicdb": "Eins", "why": "a"}}, "mobs": {"10": {"name": "Zehn", '
           '"classicdb": "de 10", "why": "b"}}, "objects": {}, "quests": {"31": {"name": "J31", "classicdb": '
           '"Einunddreißig", "why": "c"}}}\n')
ltext = locale_gen.generate(lsnap, LDATA.get)["Locale/deDE.lua"]
check("locale: the corrections are written instead of the snapshot's texts (items, mobs, quests)",
      [line in ltext.split("\n") for line in ('[1]="Eins!",', '[10]="Zehn",', '[31]="J31",', '[11]="de 11",')]
      + ['[10]="de 10",' in ltext], [True] * 4 + [False])
check("locale: no warning while classic-db has the texts the corrections were made for",
      locale_gen.warnings(lsnap, LDATA.get), [])
write(lov, '{"items": {"4": {"name": "x", "classicdb": "Vier", "why": "a"}}, "mobs": {"10": {"name": "Zehn", '
           '"classicdb": "de  10", "why": "b"}}, "objects": {}, "quests": {}}\n')
ltext = locale_gen.generate(lsnap, LDATA.get)["Locale/deDE.lua"]
check("locale: a correction of an id the English files do not list writes nothing; one made for another "
      "classic-db text is still applied", ('[4]=' in ltext, '[10]="Zehn",' in ltext.split("\n")), (False, True))
check("locale: warnings: classic-db changed the text, the id is not listed",
      locale_gen.warnings(lsnap, LDATA.get),
      ["overrides/names_de.json: items: 4 is not listed by the English files; the correction is no longer needed",
       "overrides/names_de.json: mobs: 10 is 'de 10' in classic-db, the correction was made for 'de  10': check "
       "whether it is still needed"])
write(lov, '{"items": {}, "mobs": {"10": {"name": "Zehn", "classicdb": "alt", "why": "b"}}, "objects": {}, '
           '"quests": {}}\n')
check("locale: the warning goes through generate.warnings()",
      G.warnings(lsnap, [locale_gen], LDATA.get),
      ["overrides/names_de.json: mobs: 10 is 'de 10' in classic-db, the correction was made for 'alt': check "
       "whether it is still needed"])
write(lov, '{"items": {}, "mobs": {"10": {"name": "Zehn", "classicdb": "de 10"}}, "objects": {}, "quests": {}}\n')
try:
    locale_gen.generate(lsnap, LDATA.get)
    check("locale: names_de.json without why is an error", "no error", "error")
except common.OverrideError as exc:
    check("locale: names_de.json without why is an error naming the place",
          "overrides/names_de.json.mobs.10: key 'why' missing" in str(exc), True)
locale_gen.OVERRIDES = os.path.join(HERE, "overrides", "names_de.json")
shutil.rmtree(ltmp)

# ----------------------------------------------------------------------
# camps: spawns folded into camps (gen/camps.py), shared by spawns and services
# ----------------------------------------------------------------------
check("camps: float32: the shortest decimal of the 32-bit float, as the dump writes it",
      [camps_gen.float32(t) for t in ("-11111.29980468750000000000", "229.77099609375000000000", "3415.84", "0",
                                      "-0.5", "12.6503")],
      [-11111.3, 229.771, 3415.84, 0.0, -0.5, 12.6503])
ok("camps: float32: not the float's exact value", camps_gen.float32("229.77099609375") != 229.77099609375)
check("camps: pick_map: the most spawns", camps_gen.pick_map([(1, 0, 0, 0), (0, 0, 0, 0), (1, 0, 0, 0)]), 1)
check("camps: pick_map: a tie takes the lowest map", camps_gen.pick_map([(1, 0, 0, 0), (0, 0, 0, 0)]), 0)
check("camps: pick_map: a tie takes the preferred map", camps_gen.pick_map([(1, 0, 0, 0), (509, 0, 0, 0)], 509), 509)
check("camps: pick_map: the preferred map only on a tie",
      camps_gen.pick_map([(1, 0, 0, 0), (1, 0, 0, 0), (509, 0, 0, 0)], 509), 1)
check("camps: pick_map: a preferred map without spawns is no choice", camps_gen.pick_map([(1, 0, 0, 0)], 509), 1)
check("camps: starts: the smallest x (on a tie the first), then the farthest from the nearest start",
      camps_gen.starts([(5, 0, 0), (0, 0, 1), (0, 0, 2), (4, 5, 0), (10, 0, 0)], 3),
      [(0, 0, 1), (10, 0, 0), (4, 5, 0)])
check("camps: starts: on a tie of the farthest the first", camps_gen.starts([(0, 0, 0), (0, 5, 0), (0, -5, 0)], 2),
      [(0, 0, 0), (0, 5, 0)])
check("camps: starts: distance in the plane (z does not count)",
      camps_gen.starts([(0, 0, 0), (3, 0, 0), (2, 0, 500)], 2), [(0, 0, 0), (3, 0, 0)])
check("camps: nearest: on a tie the first centre", camps_gen.nearest((5, 0, 0), [(0, 0, 0), (10, 0, 0)]), 0)
check("camps: merge: closer than 80 yards", len(camps_gen.merge([[(0, 0, 0)], [(79.9, 0, 0)]])), 1)
check("camps: merge: 80 yards apart stay two", len(camps_gen.merge([[(0, 0, 0)], [(80, 0, 0)]])), 2)
check("camps: merge: 79.5 merge at 80 (not at 79), 80.5 do not (they would at 81)",
      [len(camps_gen.merge([[(0, 0, 0)], [(d, 0, 0)]], m)) for d, m in ((79.5, 80), (79.5, 79), (80.5, 80), (80.5, 81))],
      [1, 2, 2, 1])
check("camps: merge: the centre distance in the plane (z does not count)",
      len(camps_gen.merge([[(0, 0, 0)], [(60, 0, 900)]])), 1)
# A at 0, B at 70, C at 130: A-B (70) is the first close pair in order, though B-C (60) is closer; A+B at 35 is
# then 95 from C: two camps
check("camps: merge: the first close pair in order, the later joining the earlier, not the closest pair",
      camps_gen.merge([[(0, 0, 0)], [(70, 0, 0)], [(130, 0, 0)]]), [[(0, 0, 0), (70, 0, 0)], [(130, 0, 0)]])
check("camps: merge: again until no pair is close (A+B at 35 is 55 from C at 90)",
      camps_gen.merge([[(0, 0, 0)], [(70, 0, 0)], [(90, 0, 0)]]), [[(0, 0, 0), (70, 0, 0), (90, 0, 0)]])
check("camps: camps: one spawn", camps_gen.camps([(1.4, 2.6, -3.5)]), [(1, 3, -4, 1)])
check("camps: camps: none", camps_gen.camps([]), [])
check("camps: camps: the mean rounded half to even (1.5 -> 2, 2.5 -> 2, -2.5 -> -2)",
      camps_gen.camps([(1, 2, -2), (2, 3, -3)]), [(2, 2, -2, 2)])
check("camps: camps: the same spot three times is one camp (empty groups dropped)",
      camps_gen.camps([(5, 5, 5)] * 3), [(5, 5, 5, 3)])
check("camps: camps: two spawns far apart are two camps", camps_gen.camps([(0, 0, 0), (500, 0, 0)]),
      [(0, 0, 0, 1), (500, 0, 0, 1)])
check("camps: camps: largest first, on a tie by x, then y",
      camps_gen.camps([(900, 0, 0), (0, 500, 0), (0, 501, 0), (0, 0, 0)]),
      [(0, 500, 0, 2), (0, 0, 0, 1), (900, 0, 0, 1)])
check("camps: camps: on a tie of size by x before y", camps_gen.camps([(500, 0, 0), (0, 900, 0)]),
      [(0, 900, 0, 1), (500, 0, 0, 1)])
check("camps: camps: on a tie of size and x, by y", camps_gen.camps([(0, 900, 0), (0, 0, 0), (0, 400, 0)]),
      [(0, 0, 0, 1), (0, 400, 0, 1), (0, 900, 0, 1)])
check("camps: camps: the same spots up to 300 yards high are one camp (z only averaged)",
      camps_gen.camps([(0, 0, 0), (0, 0, 300), (10, 0, 600)]), [(3, 0, 300, 3)])
# Real spawns at ec4f596 (x, y; z left at 0): Flesh Eater (3), Forest Spider (30), Kobold Vermin (6).
FLESH_EATER = [(-10404.2, 156.617), (-10365.4, 148.422), (-10336.7, 139.678), (-10422.5, 190.394),
               (-10420.2, 217.386), (-10303.8, 238.125), (-10406.0, 247.344), (-10381.9, 234.047),
               (-10419.2, 148.395)]
FOREST_SPIDER = [(-9233.27, 271.076), (-9259.6, 444.417), (-9390.82, 286.729), (-9383.82, 200.188),
                 (-9483.68, 547.621), (-9524.25, 426.606), (-9538.36, 294.275), (-9559.39, 217.842),
                 (-9625.72, 209.416), (-9646.86, 371.204), (-9760.26, 162.948), (-9714.55, 12.6503),
                 (-9678.46, 120.61), (-9609.84, 82.4616), (-9636.07, 188.916), (-9588.36, -12.2227)]
KOBOLD_VERMIN = [(-8783.05, -161.565), (-8774.13, -184.494), (-8797.12, -174.593), (-8794.96, -134.15),
                 (-8786.59, -143.458), (-8768.46, -176.434), (-8752.95, -160.776), (-8779.8, -195.355),
                 (-8775.9, -148.466), (-8785.46, -171.229), (-8765.28, -93.41), (-8771.45, -115.916),
                 (-8794.01, -118.5), (-8778.78, -125.732), (-8781.3, -115.552), (-8766.97, -117.391),
                 (-8747.94, -119.267), (-8772.89, -103.59), (-8759.01, -128.905), (-8753.58, -192.765),
                 (-8757.55, -180.684), (-8768.17, -190.502), (-8760.26, -201.47), (-8784.33, -245.049),
                 (-8765.42, -256.049), (-8810.02, -217.027), (-8809.45, -233.871), (-8805.95, -244.942),
                 (-8806.91, -226.327), (-8796.38, -247.373), (-8794.48, -262.874)]


def real(points):
    return [(x, y, 0) for x, y in points]


check("camps: Flesh Eater: 8 + 1, though the one stands 78 yards from the next spawn",
      camps_gen.camps(real(FLESH_EATER)), [(-10395, 185, 0, 8), (-10304, 238, 0, 1)])
check("camps: Forest Spider: 9/4/3", camps_gen.camps(real(FOREST_SPIDER)),
      [(-9647, 150, 0, 9), (-9387, 263, 0, 4), (-9423, 473, 0, 3)])
check("camps: Kobold Vermin: 19 + 12 (groups 1 and 3 merged in start order, no new k-means after it)",
      camps_gen.camps(real(KOBOLD_VERMIN)), [(-8782, -206, 0, 19), (-8775, -122, 0, 12)])
# Mutations: the first spawn in guid order as the start, the closest pair merged first, a new k-means after a merge
saved_starts, saved_merge, saved_kmeans = camps_gen.starts, camps_gen.merge, camps_gen.kmeans
camps_gen.starts = lambda points, k: [points[0]] + saved_starts(points, k)[1:]
ok("camps: mutation: the first spawn as the start changes Forest Spider",
   camps_gen.camps(real(FOREST_SPIDER)) != [(-9647, 150, 0, 9), (-9387, 263, 0, 4), (-9423, 473, 0, 3)])
camps_gen.starts = saved_starts


def closest_first(groups, distance=camps_gen.MERGE):
    groups = [list(g) for g in groups]
    while True:
        cs = [camps_gen._mean(g) for g in groups]
        pairs = sorted((camps_gen._flat(cs[i], cs[j]), i, j) for i in range(len(groups))
                       for j in range(i + 1, len(groups)))
        if not pairs or pairs[0][0] >= distance * distance:
            return groups
        _d, i, j = pairs[0]
        groups[i] += groups.pop(j)


camps_gen.merge = closest_first
ok("camps: mutation: the closest pair first changes Kobold Vermin",
   camps_gen.camps(real(KOBOLD_VERMIN)) != [(-8782, -206, 0, 19), (-8775, -122, 0, 12)])
camps_gen.merge = lambda groups, distance=camps_gen.MERGE: saved_kmeans(
    [p for g in saved_merge(groups, distance) for p in g], [camps_gen._mean(g) for g in saved_merge(groups, distance)])
ok("camps: mutation: a new k-means after the merge changes Kobold Vermin",
   camps_gen.camps(real(KOBOLD_VERMIN)) != [(-8782, -206, 0, 19), (-8775, -122, 0, 12)])
camps_gen.merge = saved_merge
check("camps: text: the map with the most spawns, the others left out, guids in order",
      camps_gen.text({3, 1, 2}, {1: (1, 0, 0, 0), 2: (0, 100, 0, 0), 3: (0, 104, 0, 0)}), "0|102,0,0,2")
seen = []
saved_camps = camps_gen.camps
camps_gen.camps = lambda points: seen.append(points) or saved_camps(points)
camps_gen.text({30, 4, 200}, {4: (0, 1, 0, 0), 30: (0, 2, 0, 0), 200: (0, 3, 0, 0)})
camps_gen.camps = saved_camps
check("camps: text: the spawns in guid order (numeric, not as text)", seen, [[(1, 0, 0), (2, 0, 0), (3, 0, 0)]])
check("camps: text: a guid without a position is left out; none at all is None",
      (camps_gen.text({1, 9}, {1: (0, 1, 2, 3)}), camps_gen.text({9}, {})), ("0|1,2,3,1", None))
check("camps: text: a tie takes the preferred map",
      camps_gen.text({1, 2}, {1: (1, 0, 0, 0), 2: (509, 5, 5, 5)}, 509), "509|5,5,5,1")

# ----------------------------------------------------------------------
# spawns: Spawns.lua from Creatures.lua and a small snapshot built here
# ----------------------------------------------------------------------
ptmp = tempfile.mkdtemp(prefix="lootdata-spawns-")
psnap_dir = os.path.join(ptmp, "snap")
os.makedirs(psnap_dir)
POS = ["guid", "id", "map", "position_x", "position_y", "position_z"]
P_SPAWNS = [spawn(1, 10, 0, "-11111.29980468750000000000", 2, 3), spawn(2, 10, 0, "-11111.29980468750000000000", 4, 5),
            spawn(3, 11, 1, 50, 50, 50),                      # 11 is not in LD.mobs
            spawn(4, 12, 1, 1, 1, 1), spawn(5, 12, 509, 9, 9, 9),  # a tie: 12's instance is on 509
            spawn(6, 13, 1, 1, 1, 1), spawn(7, 13, 0, 7, 7, 7),    # a tie without an instance: map 0
            spawn(8, 0, 0, 20, 20, 20),                       # 14 through creature_spawn_entry
            spawn(9, 15, 36, 1, 2, 3), spawn(10, 15, 36, 3, 2, 1), spawn(11, 15, 0, 9, 9, 9),  # more on 36
            spawn(12, 17, 329, 3415.84, -3044.54, 136.814)]   # 16 borrows 17's spawn
write_table(psnap_dir, "world.creature", POS, P_SPAWNS)
write_table(psnap_dir, "world.creature_spawn_entry", ["guid", "entry"], [{"guid": 8, "entry": 14}])
write_table(psnap_dir, "world.spawn_group", ["Id", "Type"], [])
write_table(psnap_dir, "world.spawn_group_entry", ["Id", "Entry"], [])
write_table(psnap_dir, "world.spawn_group_spawn", ["Id", "Guid"], [])
write_table(psnap_dir, "world.gameobject", POS, [spawn(100, 400, 1, 10, 20, 30), spawn(101, 400, 1, 600, 20, 30),
                                                 spawn(102, 402, 0, 1, 1, 1)])
write_table(psnap_dir, "world.gameobject_spawn_entry", ["guid", "entry"], [])
with open(os.path.join(psnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
PDATA = {"Creatures.lua": ('LD.mobs = {\n[10]="A|1|1|0||1|2|7",\n[12]="B|1|1|0|aq20|1|2|7",\n[13]="C|1|1|0||1|2|7",\n'
                           '[14]="D|1|1|0||1|1|7",\n[15]="E|1|1|0|x|1|3|7",\n[16]="F|1|1|0|y|1|1|7",\n'
                           '[18]="G|1|1|0||1|0|7",\n}\nLD.objects = {\n[400]="Box|3",\n[401]="Lost Box|3",\n}\n'),
         "Instances.lua": 'LD.instances = {\naq20={map=509},\nx={map=36},\ny={map=329},\n}\n'}
pov = os.path.join(ptmp, "spawns.json")
write(pov, '{"spawnsOf": {"16": {"npc": 17, "why": "turns into"}}}\n')
has_quest_templates(psnap_dir)
psnap = common.Snapshot(psnap_dir)
ptext = spawns_gen.generate(psnap, PDATA.get, pov)["Spawns.lua"]
check("spawns: LD.spawns: the creatures of LD.mobs with a spawn (14 through creature_spawn_entry), positions as the "
      "dump writes them, a tie on the instance's map (12) or the lowest (13), the map with most spawns (15), 16 with "
      "17's spawn (spawnsOf); not 11 (not in LD.mobs) or 18 (no spawn)",
      luaread.assignment(ptext, "spawns"),
      {10: "0|-11111,3,4,2", 12: "509|9,9,9,1", 13: "0|7,7,7,1", 14: "0|20,20,20,1", 15: "36|2,2,2,2",
       16: "329|3416,-3045,137,1"})
check("spawns: LD.objectSpawns: the objects of LD.objects with a spawn, 600 yards apart are two camps",
      luaread.assignment(ptext, "objectSpawns"), {400: "1|10,20,30,1;600,20,30,1"})
ok("spawns: the file layout", ptext == "\n".join(
    [common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end", spawns_gen.SPAWNS_HEAD,
     "LD.spawns = {", '[10]="0|-11111,3,4,2",', '[12]="509|9,9,9,1",', '[13]="0|7,7,7,1",', '[14]="0|20,20,20,1",',
     '[15]="36|2,2,2,2",', '[16]="329|3416,-3045,137,1",', "}", spawns_gen.OBJECTS_HEAD, "LD.objectSpawns = {",
     '[400]="1|10,20,30,1;600,20,30,1",', "}", ""]))
check("spawns: no warning for a needed override", spawns_gen.warnings(psnap, PDATA.get, pov), [])
write(pov, '{"spawnsOf": {}}\n')
check("spawns: without the override 16 has no entry",
      16 in luaread.assignment(spawns_gen.generate(psnap, PDATA.get, pov)["Spawns.lua"], "spawns"), False)
write(pov, '{"spawnsOf": {"10": {"npc": 17, "why": "a"}, "11": {"npc": 17, "why": "b"}, '
           '"18": {"npc": 19, "why": "c"}}}\n')
check("spawns: a creature with spawns of its own keeps them",
      luaread.assignment(spawns_gen.generate(psnap, PDATA.get, pov)["Spawns.lua"], "spawns")[10], "0|-11111,3,4,2")
check("spawns: warnings: own spawns, not in LD.mobs, nothing to lend",
      spawns_gen.warnings(psnap, PDATA.get, pov),
      ["overrides/spawns.json: spawnsOf: creature 10 has 2 spawns of its own now; the override is no longer needed",
       "overrides/spawns.json: spawnsOf: creature 11 is not in LD.mobs; the override is no longer needed",
       "overrides/spawns.json: spawnsOf: creature 18: creature 19 has no spawn to lend"])
check("spawns: the repository's overrides", {k: v[0] for k, v in spawns_gen.load_overrides().items()},
      {10813: 10812})
check("spawns: the order in GENERATORS: after creatures (it reads LD.mobs, LD.objects)",
      G.GENERATORS.index(creatures_gen) < G.GENERATORS.index(spawns_gen), True)

# through main: written; a broken override, a missing input or table is exit 2 and writes nothing
pdata_dir = os.path.join(ptmp, "data")
os.makedirs(pdata_dir)
for name, body in PDATA.items():
    write(os.path.join(pdata_dir, name), body)
spawns_gen.OVERRIDES = pov
write(pov, '{"spawnsOf": {"16": {"npc": 17, "why": "turns into"}}}\n')
pargv = ["--db", psnap_dir, "--data", pdata_dir, "--only", "spawns"]
result, out_text = quiet(G.main, pargv)
check("main: spawns on the fixture", (result, common.read(pdata_dir, "Spawns.lua") == ptext), (0, True))
write(pov, '{"spawnsOf": {"10": {"npc": 17, "why": "a"}}}\n')
result, out_text = quiet(G.main, pargv + ["--check"])
check("main: a spawnsOf override no longer needed is exit 1",
      (result, "WARNING: overrides/spawns.json: spawnsOf: creature 10" in out_text), (1, True))
for label, ov, want in [("a typo", '{"spawnOf": {}}', "unknown key 'spawnOf'"),
                        ("no npc", '{"spawnsOf": {"16": {"why": "a"}}}', "key 'npc' missing"),
                        ("a text npc", '{"spawnsOf": {"16": {"npc": "17", "why": "a"}}}', "is not a whole number")]:
    write(pov, ov)
    result, out_text = quiet(G.main, pargv)
    check("main: overrides/spawns.json with %s is exit 2" % label, (result, want in out_text, "Traceback" in out_text),
          (2, True, False))
write(pov, '{"spawnsOf": {}}\n')
os.remove(os.path.join(pdata_dir, "Instances.lua"))
result, out_text = quiet(G.main, pargv)
check("main: spawns without Instances.lua is exit 2", (result, "Traceback" in out_text), (2, False))
write(os.path.join(pdata_dir, "Instances.lua"), PDATA["Instances.lua"])
os.remove(os.path.join(psnap_dir, "world.gameobject_spawn_entry.tsv"))
result, out_text = quiet(G.main, pargv)
check("main: spawns without gameobject_spawn_entry is exit 2, nothing written",
      (result, "no table world.gameobject_spawn_entry" in out_text, common.read(pdata_dir, "Spawns.lua") == ptext),
      (2, True, True))
spawns_gen.OVERRIDES = os.path.join(HERE, "overrides", "spawns.json")
shutil.rmtree(ptmp)

# ----------------------------------------------------------------------
# services: Services.lua from a small snapshot built here
# ----------------------------------------------------------------------
vtmp = tempfile.mkdtemp(prefix="lootdata-services-")
vsnap_dir = os.path.join(vtmp, "snap")
os.makedirs(vsnap_dir)
SV_COLUMNS = ["Entry", "Name", "SubName", "Faction", "NpcFlags", "TrainerType", "TrainerClass"]


def npc(entry, flags, sub=None, tt=0, tc=0, name=None):
    return {"Entry": entry, "Name": name or "Npc %d" % entry, "SubName": sub, "Faction": 12, "NpcFlags": flags,
            "TrainerType": tt, "TrainerClass": tc}


SV_NPCS = [npc(1, 19, "Mage Trainer", 0, 8),                # c: a class trainer
           npc(2, 16, "Pet Trainer", 3),                    # c: a pet trainer
           npc(3, 16, "Weapon Master", 2),                  # w
           npc(4, 16, "Journeyman Tailor", 2),              # p
           npc(5, 16, None, 2),                             # p without a subname
           npc(6, 17, "Horse Riding Instructor", 1),        # riding: none
           npc(7, 21, None, 0, 0),                          # TrainerType 0 without a class: none
           npc(8, 11, "Gryphon Master"),                    # f
           npc(9, 135, "Innkeeper"),                        # i
           npc(10, 135, "Horse Breeder"),                   # innkeeper flag, no "Innkeeper": none
           npc(11, 256, "Banker"),                          # b
           npc(12, 4096),                                   # a
           npc(13, 16388, "Weaponsmith"),                   # r
           npc(14, 8193, "Stable Master"),                  # s
           npc(15, 256 | 16384, "Banker"),                  # b and r: in both tables
           npc(16, 256, "Banker"),                          # on map 30: left out
           npc(17, 256, "Banker"),                          # no spawn: left out
           npc(18, 8192, "Stable Master", name="Michael"),  # the name override
           npc(19, 2, "Quest Giver"),                       # no kind
           npc(20, 4096)]                                   # most spawns on map 1, others on 0 and 451
write_table(vsnap_dir, "world.creature_template", SV_COLUMNS, SV_NPCS)
V_SPAWNS = ([spawn(100 + e, e, 0, 10 * e, 1, 2) for e in range(1, 16) if e != 2] + [spawn(102, 2, 1, -5, -6, -7)]
            + [spawn(116, 16, 30, 1, 1, 1), spawn(118, 18, 1, 3, 3, 3), spawn(119, 19, 0, 1, 1, 1)]
            + [spawn(120, 20, 451, 1, 1, 1), spawn(121, 20, 1, 1, 1, 1), spawn(122, 20, 1, 3, 3, 3),
               spawn(123, 20, 0, 4, 4, 4)])
write_table(vsnap_dir, "world.creature", POS, V_SPAWNS)
write_table(vsnap_dir, "world.creature_spawn_entry", ["guid", "entry"], [])
write_table(vsnap_dir, "world.spawn_group", ["Id", "Type"], [])
write_table(vsnap_dir, "world.spawn_group_entry", ["Id", "Entry"], [])
write_table(vsnap_dir, "world.spawn_group_spawn", ["Id", "Guid"], [])
with open(os.path.join(vsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
vov = os.path.join(vtmp, "services.json")
write(vov, '{"name": {"18": {"name": "", "snapshotName": "Michael", "why": "empty"}}}\n')
has_quest_templates(vsnap_dir)
vsnap = common.Snapshot(vsnap_dir)
vtext = services_gen.generate(vsnap, None, vov)["Services.lua"]
check("services: LD.services: c (class, pet), w, p, f, i, b, a; not riding, not a trainer without a class, not an "
      "innkeeper-flagged vendor, not off map 0/1, not without a spawn or kind",
      luaread.assignment(vtext, "services"),
      {1: "c|12|0|10,1,2,1|Npc 1|Mage Trainer", 2: "c|12|1|-5,-6,-7,1|Npc 2|Pet Trainer",
       3: "w|12|0|30,1,2,1|Npc 3|Weapon Master", 4: "p|12|0|40,1,2,1|Npc 4|Journeyman Tailor",
       5: "p|12|0|50,1,2,1|Npc 5|", 8: "f|12|0|80,1,2,1|Npc 8|Gryphon Master", 9: "i|12|0|90,1,2,1|Npc 9|Innkeeper",
       11: "b|12|0|110,1,2,1|Npc 11|Banker", 12: "a|12|0|120,1,2,1|Npc 12|",
       15: "b|12|0|150,1,2,1|Npc 15|Banker", 20: "a|12|1|2,2,2,2|Npc 20|"})
check("services: LD.serviceExtras: r, s, without a subname; the name override",
      luaread.assignment(vtext, "serviceExtras"),
      {13: "r|12|0|130,1,2,1|Npc 13|", 14: "s|12|0|140,1,2,1|Npc 14|", 15: "r|12|0|150,1,2,1|Npc 15|",
       18: "s|12|1|3,3,3,1||"})
ok("services: the file layout", vtext.split("\n")[:6] == [common.header(COMMIT), "", "local LD = EldoUI_LootData",
                                                          "if not LD then return end", services_gen.SERVICES_HEAD,
                                                          "LD.services = {"]
   and vtext.endswith('}\n%s\nLD.serviceExtras = {\n[13]="r|12|0|130,1,2,1|Npc 13|",\n[14]="s|12|0|140,1,2,1|Npc 14|",'
                      '\n[15]="r|12|0|150,1,2,1|Npc 15|",\n[18]="s|12|1|3,3,3,1||",\n}\n' % services_gen.EXTRAS_HEAD))
check("services: no warning for a needed override", services_gen.warnings(vsnap, None, vov), [])
check("services: kinds of a row", [services_gen.service_kinds(r) for r in SV_NPCS[:12]],
      [["c"], ["c"], ["w"], ["p"], ["p"], [], [], ["f"], ["i"], [], ["b"], ["a"]])
check("services: a trainer of TrainerType 0 with a class and the flight master flag has two kinds",
      services_gen.service_kinds(npc(1, 16 | 8, "x", 0, 8)), ["c", "f"])
raises("services: two kinds of a table are an error", common.InputError, services_gen.one_kind, 1, ["c", "f"], "x")
write(vov, '{"name": {"18": {"name": "", "snapshotName": "Mike", "why": "a"}, "19": {"name": "", '
           '"snapshotName": "Npc 19", "why": "b"}}}\n')
check("services: warnings: another snapshot name, a creature in neither table",
      services_gen.warnings(vsnap, None, vov),
      ["overrides/services.json: name: creature 18 is called 'Michael' in the snapshot, the override was made for "
       "'Mike': check it",
       "overrides/services.json: name: creature 19 is in neither LD.services nor LD.serviceExtras; the override is "
       "no longer needed"])
check("services: the repository's overrides", sorted(services_gen.load_overrides()), [10047])
check("services: the order in GENERATORS: before locale (it reads Services.lua)",
      G.GENERATORS.index(services_gen) < G.GENERATORS.index(locale_gen), True)

# through main: written; two kinds, a broken override or a missing table is exit 2 and writes nothing
vdata_dir = os.path.join(vtmp, "data")
os.makedirs(vdata_dir)
services_gen.OVERRIDES = vov
write(vov, '{"name": {"18": {"name": "", "snapshotName": "Michael", "why": "empty"}}}\n')
vargv = ["--db", vsnap_dir, "--data", vdata_dir, "--only", "services"]
result, out_text = quiet(G.main, vargv)
check("main: services on the fixture", (result, common.read(vdata_dir, "Services.lua") == vtext), (0, True))
write(vov, '{"name": {"19": {"name": "", "snapshotName": "Npc 19", "why": "b"}}}\n')
result, out_text = quiet(G.main, vargv + ["--check"])
check("main: a name override no longer needed is exit 1",
      (result, "WARNING: overrides/services.json: name: creature 19" in out_text), (1, True))
write(vov, '{"name": {"18": {"name": "", "why": "a"}}}\n')
result, out_text = quiet(G.main, vargv)
check("main: overrides/services.json without snapshotName is exit 2",
      (result, "key 'snapshotName' missing" in out_text, "Traceback" in out_text), (2, True, False))
write(vov, '{"name": {}}\n')
write_table(vsnap_dir, "world.creature_template", SV_COLUMNS, SV_NPCS + [npc(21, 16 | 8, "x", 0, 8)])
write_table(vsnap_dir, "world.creature", POS, V_SPAWNS + [spawn(121, 21, 0)])
result, out_text = quiet(G.main, vargv)
check("main: a creature with two kinds is exit 2, nothing written",
      (result, "creature 21 has the kinds c,f" in out_text, "Traceback" in out_text,
       common.read(vdata_dir, "Services.lua") == vtext), (2, True, False, True))
os.remove(os.path.join(vsnap_dir, "world.creature_template.tsv"))
result, out_text = quiet(G.main, vargv)
check("main: services without creature_template is exit 2", (result, "no table world.creature_template" in out_text),
      (2, True))
services_gen.OVERRIDES = os.path.join(HERE, "overrides", "services.json")
shutil.rmtree(vtmp)

# ----------------------------------------------------------------------
# events: Events.lua from a small snapshot built here (P7)
# ----------------------------------------------------------------------
etmp = tempfile.mkdtemp(prefix="lootdata-events-")
esnap_dir = os.path.join(etmp, "snap")
os.makedirs(esnap_dir)
GE_COLUMNS = ["entry", "schedule_type", "occurence", "length", "holiday", "linkedTo", "description"]


def gevent(entry, description, every=100, length=10, holiday=0):
    return {"entry": entry, "schedule_type": 1, "occurence": every, "length": length, "holiday": holiday,
            "description": description}


E_EVENTS = [
    gevent(1, "Fair (Town) - July 2020 - Fair Open", 86400, 8640, 374),  # last part repeats the name; quests ...
    gevent(2, "Fair (Town) - June 2020 - Building Stage 1  ", 86400, 4320),  # dated part out, trailing blanks
    gevent(3, "Objects Only"),                    # only an object and a creature that brings nothing: left out
    gevent(4, "Winter Gifts - December 2019"),    # the dated part at the end
    gevent(5, "Long Ago - March 20201 - Still Here"),  # five digits: no date
    gevent(6, "Despawned"),                       # its creature only leaves (event -6): nothing
    gevent(7, "Fair - Faire Open"),               # "Faire" starts with "Fair": the part goes (no "(" needed)
    gevent(8, "Show (Town) - Fair Open"),         # "Fair" does not start with "Show": kept
    gevent(9, "Fair (Town) - Fair Open - Late"),  # only the last part is looked at
]
write_table(esnap_dir, "world.game_event", GE_COLUMNS, E_EVENTS)
write_table(esnap_dir, "world.game_event_quest", ["quest", "event"],
            [{"quest": 11, "event": 1}, {"quest": 15, "event": 2}, {"quest": 16, "event": 4},
             {"quest": 17, "event": 5}, {"quest": 11, "event": 5}, {"quest": 19, "event": 77}])  # 77: no event
# guid 1: creature 501 (gives 12), 2: vendor 502, 3: mob 503, 4: 504 through creature_spawn_entry (gives 13),
# 5: 505 only leaves with event 6 (gives 14), 6: 506 brings nothing, 7: 507 through a spawn group (gives 18)
write_table(esnap_dir, "world.game_event_creature", ["guid", "event"],
            [{"guid": g, "event": 1} for g in (1, 2, 3, 4, 7)] + [{"guid": 5, "event": -6}, {"guid": 6, "event": 3},
                                                                   {"guid": 1, "event": 78}])  # 78: no event
write_table(esnap_dir, "world.creature", POS, [spawn(1, 501, 0), spawn(2, 502, 0), spawn(3, 503, 0),
                                               spawn(4, 0, 0), spawn(5, 505, 0), spawn(6, 506, 0), spawn(7, 0, 0)])
write_table(esnap_dir, "world.creature_spawn_entry", ["guid", "entry"], [{"guid": 4, "entry": 504}])
write_table(esnap_dir, "world.spawn_group", ["Id", "Type"], [{"Id": 1, "Type": 0}])
write_table(esnap_dir, "world.spawn_group_entry", ["Id", "Entry"], [{"Id": 1, "Entry": 507}])
write_table(esnap_dir, "world.spawn_group_spawn", ["Id", "Guid"], [{"Id": 1, "Guid": 7}])
write_table(esnap_dir, "world.creature_questrelation", ["id", "quest"],
            [{"id": 501, "quest": 12}, {"id": 504, "quest": 13}, {"id": 505, "quest": 14}, {"id": 507, "quest": 18}])
write_table(esnap_dir, "world.quest_template", ["entry"] + ["RewRepFaction%d" % i for i in range(1, 6)],
            [{"entry": 1, "RewRepFaction3": 72}])
write_table(esnap_dir, "world.creature_onkill_reputation",
            ["creature_id", "RewOnKillRepFaction1", "RewOnKillRepFaction2"],
            [{"creature_id": 1, "RewOnKillRepFaction1": 0, "RewOnKillRepFaction2": 81}])
with open(os.path.join(esnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(esnap_dir)
esnap = common.Snapshot(esnap_dir)
EDATA = {"Vendors.lua": 'LD.vendors = {\n[502]="1",\n[600]="2",\n}\n',
         "Creatures.lua": 'LD.loot = {\n[503]="1:5",\n[508]="2:5",\n}\n'}
check("events: rule_name", [events_gen.rule_name(r["description"]) for r in E_EVENTS],
      ["Fair (Town)", "Fair (Town) - Building Stage 1", "Objects Only", "Winter Gifts",
       "Long Ago - March 20201 - Still Here", "Despawned", "Fair", "Show (Town) - Fair Open",
       "Fair (Town) - Fair Open - Late"])
check("events: rule_name: the dated part only as a whole part (lookahead)",
      [events_gen.rule_name(d) for d in ("Fair - June 2020x - Open", "Fair - June 2020 - Open")],
      ["Fair - June 2020x - Open", "Fair - Open"])
check("events: event_creatures: positive events of game_event, every way to a guid",
      events_gen.event_creatures(esnap), {1: {501, 502, 503, 504, 507}, 3: {506}})
check("events: event_quests: game_event_quest and the givers among the event's creatures (not the one that "
      "leaves), events of game_event only", events_gen.event_quests(esnap), {1: {11, 12, 13, 18}, 2: {15}, 4: {16}, 5: {11, 17}})
etext = events_gen.generate(esnap, EDATA.get)["Events.lua"]
check("events: the file (format 2: no every, length, phase; no phases, phaseByFaction, phaseHonor, roleNotes)",
      etext.split("\n")[1:], [
          "", "local LD = EldoUI_LootData", "if not LD then return end", events_gen.EVENTS_HEAD, "LD.events = {",
          '[1]={holiday=374,mobs="503",name="Fair (Town)",quests="11,12,13,18",vendors="502"},',
          '[2]={name="Fair (Town) - Building Stage 1",quests="15"},',
          '[4]={name="Winter Gifts",quests="16"},',
          '[5]={name="Long Ago - March 20201 - Still Here",quests="11,17"},',
          "}", ""])
check("events: the first line", etext.split("\n")[0], common.header(COMMIT))
check("events: factions of quests and kill reputation (attunements' check)", attunements_gen.factions(esnap), {72, 81})
ok("events: no overrides/events.json (the names are a rule) and no phases.json (format 2)",
   not os.path.exists(os.path.join(HERE, "overrides", "events.json"))
   and not os.path.exists(os.path.join(HERE, "overrides", "phases.json")))
check("events: the order in GENERATORS: after vendors and creatures (it reads LD.vendors, LD.loot), before core",
      [G.GENERATORS.index(m) < G.GENERATORS.index(events_gen) for m in (vendors_gen, creatures_gen)]
      + [G.GENERATORS.index(events_gen) < G.GENERATORS.index(core)], [True] * 3)
with open(quests_gen.__file__, encoding="utf-8") as fh:
    ok("events: quests does not read Events.lua (it runs before events)", 'data("Events.lua")' not in fh.read())

# through main: written; a missing input is exit 2 (nothing written)
edata_dir = os.path.join(etmp, "data")
os.makedirs(edata_dir)
for name, body in EDATA.items():
    write(os.path.join(edata_dir, name), body)
eargv = ["--db", esnap_dir, "--data", edata_dir, "--only", "events"]
result, out_text = quiet(G.main, eargv)
check("main: events on the fixture", (result, common.read(edata_dir, "Events.lua") == etext), (0, True))
result, out_text = quiet(G.main, eargv + ["--check"])
check("main: events --check after writing", (result, "WARNING" in out_text), (0, False))
os.remove(os.path.join(edata_dir, "Vendors.lua"))
result, out_text = quiet(G.main, eargv)
check("main: events without Vendors.lua is exit 2, nothing written",
      (result, common.read(edata_dir, "Events.lua") == etext), (2, True))
shutil.rmtree(etmp)

# ----------------------------------------------------------------------
# attunements: Attunements.lua from a small snapshot built here (P7)
# ----------------------------------------------------------------------
atmp = tempfile.mkdtemp(prefix="lootdata-attune-")
asnap_dir = os.path.join(atmp, "snap")
os.makedirs(asnap_dir)
MAGE, WARRIOR = 128, 1
A_QUESTS = [
    # raidx: goal 30 needs 20 (PrevQuestId), 21 and 12 (their NextQuestId); 20 needs 10. 11 must only be active
    # (PrevQuestId < 0) and 22 is a breadcrumb: neither is a step
    qrow(10), qrow(20, PrevQuestId=10), qrow(21, NextQuestId=30, PrevQuestId=-11), qrow(11), qrow(12, NextQuestId=30),
    qrow(22, BreadcrumbForQuestId=30), qrow(30, PrevQuestId=20, RewRepFaction1=72), qrow(31),
    # keyx (items only, Alliance): 40 (Alliance) and 42 (any race) reward item 900, 41 is Horde, 43 rewards it as a
    # choice only
    qrow(40, RequiredRaces=77, **rewards(fixed=[900])), qrow(41, RequiredRaces=178, **rewards(fixed=[900])),
    qrow(42, RequiredRaces=0, PrevQuestId=39, **rewards(fixed=[5, 900])), qrow(39), qrow(43, **rewards(900)),
    # class chains of the mage: A (last quest level 20, first 120), C (level 20, first 130), B (level 30: last
    # although its first quest is the lowest; 112 links by NextQuestInChain only and is of stage 0), 170 with a
    # breadcrumb that does not link
    qrow(120, QuestLevel=20, RequiredClasses=MAGE), qrow(121, QuestLevel=20, RequiredClasses=MAGE, PrevQuestId=120),
    qrow(122, QuestLevel=20, RequiredClasses=MAGE, PrevQuestId=-121),
    qrow(130, QuestLevel=20, RequiredClasses=MAGE), qrow(131, QuestLevel=20, RequiredClasses=MAGE, PrevQuestId=130),
    qrow(110, QuestLevel=10, RequiredClasses=MAGE), qrow(111, QuestLevel=30, RequiredClasses=MAGE, PrevQuestId=110),
    qrow(112, QuestLevel=10, RequiredClasses=MAGE, NextQuestInChain=110),
    qrow(170, QuestLevel=40, RequiredClasses=MAGE, NextQuestId=171), qrow(171, QuestLevel=40, RequiredClasses=MAGE),
    qrow(172, QuestLevel=40, RequiredClasses=MAGE, BreadcrumbForQuestId=171),
    # two breadcrumbs linked to each other (NextQuestInChain): no chain; one breadcrumb with a quest: a chain (175)
    qrow(173, RequiredClasses=MAGE, BreadcrumbForQuestId=171, NextQuestInChain=174),
    qrow(174, RequiredClasses=MAGE, BreadcrumbForQuestId=171),
    qrow(175, QuestLevel=50, RequiredClasses=MAGE, BreadcrumbForQuestId=171, NextQuestInChain=176),
    qrow(176, QuestLevel=50, RequiredClasses=MAGE),
    # not chains: two classes in one group, a link to a quest any class can do, a single quest, a mask of two classes
    qrow(140, RequiredClasses=MAGE, NextQuestInChain=141), qrow(141, RequiredClasses=WARRIOR),
    qrow(150, RequiredClasses=MAGE, NextQuestId=151), qrow(151),
    qrow(160, RequiredClasses=MAGE),
    qrow(180, RequiredClasses=3), qrow(181, RequiredClasses=3, PrevQuestId=180),
    # the warrior: 190 is left out by notClassChain, 195 stays
    qrow(190, RequiredClasses=WARRIOR), qrow(191, RequiredClasses=WARRIOR, PrevQuestId=190),
    qrow(195, RequiredClasses=WARRIOR), qrow(196, RequiredClasses=WARRIOR, PrevQuestId=195),
]
write_table(asnap_dir, "world.quest_template", QT_COLUMNS, A_QUESTS)
write_table(asnap_dir, "world.item_template", ["entry"], [{"entry": 900}, {"entry": 901}, {"entry": 5}])
AT_COLUMNS = ["id", "required_level", "required_item", "required_item2", "required_quest_done", "target_map"]
write_table(asnap_dir, "world.areatrigger_teleport", AT_COLUMNS,
            [{"id": 1, "required_level": 50, "required_quest_done": 50, "target_map": 100},
             {"id": 2, "required_level": 45, "required_quest_done": 30, "target_map": 100}])
write_table(asnap_dir, "world.creature_onkill_reputation",
            ["creature_id", "RewOnKillRepFaction1", "RewOnKillRepFaction2"], [])
with open(os.path.join(asnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(asnap_dir)
asnap = common.Snapshot(asnap_dir)
saved_version = core.VERSION_FILE
core.VERSION_FILE = os.path.join(atmp, "version.json")
write(core.VERSION_FILE, '{"version": "1.8.0", "attuneVersion": "1.8.0-x", "commit": "%s", "why": "test"}\n' % COMMIT)
ainst = os.path.join(atmp, "instances.json")
write(ainst, '{"instances": {"inst1": {"name": "One", "map": 100, "kind": "raid", "min": 60, "max": 60, "size": 40, '
             '"status": "classic", "aliases": ["one"], "area": [], "bosses": [], "quests": []}}, '
             '"instanceOrder": ["inst1"], "groups": {}}\n')
aov = os.path.join(atmp, "attunements.json")
A_GOALS = {
    "raidx": {"kind": "raid", "group": "raids", "side": "both", "instance": "inst1", "minLevel": 50, "maxLevel": 60,
              "goalQuests": [30], "reputation": {"faction": 72, "standing": 6}, "links": ["keyx"], "flags": "a"},
    "keyx": {"kind": "key", "group": "keys", "side": "Alliance", "instance": "inst1", "minLevel": 45,
             "maxLevel": 60, "goalItems": [900]},
    "dropx": {"kind": "key", "group": "keys", "side": "both", "instance": "inst1", "minLevel": 45, "maxLevel": 45,
              "goalItems": [901], "flags": "d"},
    "miscx": {"kind": "misc", "group": "misc", "side": "both", "instance": "inst1", "minLevel": 55, "maxLevel": 60,
              "goalQuests": [31]},
}
A_JSON = {"attunes": A_GOALS, "attuneOrder": ["raidx", "keyx", "dropx", "miscx"],
          "attuneForever": {"zz": "1:2+3"}, "notClassChain": {"190": {"why": "test"}}}


def write_attunes(**changes):
    import json
    body = dict(A_JSON, **changes)
    write(aov, json.dumps(body) + "\n")


write_attunes()
atext = attunements_gen.generate(asnap, None, aov, ainst)["Attunements.lua"]
check("attunements: the file", atext.split("\n")[1:], [
    "", "local LD = EldoUI_LootData", "if not LD then return end", 'LD.attuneVersion = "1.8.0-x"',
    attunements_gen.ATTUNES_HEAD, "LD.attunes = {",
    'dropx="key|keys|both|inst1|45-45||901|||d",',
    'keyx="key|keys|Alliance|inst1|45-60||900",',
    'miscx="misc|misc|both|inst1|55-60|31",',
    'raidx="raid|raids|both|inst1|50-60|30||72:6|keyx|a|50",',
    "}", 'LD.attuneOrder = {"raidx","keyx","dropx","miscx"}', attunements_gen.STEPS_HEAD, "LD.attuneSteps = {",
    'keyx="39,40,42",', 'miscx="31",', 'raidx="10,12,21,20,30",', "}",
    attunements_gen.CHAINS_HEAD, "LD.classChains = {",
    'MAGE={"120,121,122","130,131","110,112,111","170,171","175,176"},', 'WARRIOR={"195,196"},', "}",
    attunements_gen.FOREVER_HEAD, "LD.attuneForever = {", 'zz="1:2+3",', "}", ""])
check("attunements: the first line", atext.split("\n")[0], common.header(COMMIT))
rows = asnap.by_key("quest_template")
check("attunements: staged: the longest way back, then id",
      attunements_gen.staged([1, 2, 3, 4], {3: {1}, 4: {3, 2}, 2: set()}), [1, 2, 3, 4])
check("attunements: staged: links from outside do not count", attunements_gen.staged([3, 4], {4: {3}, 3: {1}}), [3, 4])
check("attunements: goal_quests: the side, RewItemId only", attunements_gen.goal_quests(rows, A_GOALS["keyx"]),
      [40, 42])
check("attunements: goal_quests: Horde", attunements_gen.goal_quests(rows, dict(A_GOALS["keyx"], side="Horde")),
      [41, 42])
check("attunements: goal_quests: goal quests first",
      attunements_gen.goal_quests(rows, dict(A_GOALS["keyx"], goalQuests=[31])), [31])
check("attunements: record: empty fields at the end left out, the inner ones kept",
      attunements_gen.record({"kind": "k", "group": "g", "side": "both", "instance": "i", "minLevel": 1,
                              "maxLevel": 2, "flags": "d"}, []), "k|g|both|i|1-2|||||d")
check("attunements: door quests only for a raid goal and only the ones that are not goal quests",
      [attunements_gen.door_quests(asnap, g, {"inst1": 100}) for g in
       (A_GOALS["raidx"], dict(A_GOALS["raidx"], goalQuests=[50, 30]), A_GOALS["miscx"],
        dict(A_GOALS["miscx"], kind="raid"), dict(A_GOALS["raidx"], instance="nowhere"))],
      [[50], [], [], [30, 50], []])
chains, dropped = attunements_gen.class_chains(rows)


def crow(level, prev=0):
    return {"PrevQuestId": prev, "NextQuestId": 0, "NextQuestInChain": 0, "RequiredClasses": WARRIOR,
            "BreadcrumbForQuestId": 0, "QuestLevel": level}


check("attunements: class_chains: a negative NextQuestId links like a positive one (abs)",
      attunements_gen.class_chains({300: dict(crow(10), NextQuestId=-301), 301: crow(10)})[0],
      {"WARRIOR": [[300, 301]]})
check("attunements: class_chains: chains of a class at the same last level by their first quest (the last would "
      "give 150,160 first)",
      attunements_gen.class_chains({100: crow(10), 205: crow(20, 100), 150: crow(10), 160: crow(20, 150)})[0],
      {"WARRIOR": [[100, 205], [150, 160]]})
check("attunements: class_chains without notClassChain", (chains["WARRIOR"], dropped), ([[190, 191], [195, 196]], set()))
check("attunements: no warning", attunements_gen.warnings(asnap, None, aov, ainst), [])
write_attunes(attunes=dict(A_GOALS, raidx=dict(A_GOALS["raidx"], goalQuests=[30, 9999], goalItems=[9998],
                                               instance="gone", reputation={"faction": 99, "standing": 6})),
              notClassChain={"190": {"why": "a"}, "120": {"why": "b"}, "999": {"why": "c"}})
check("attunements: warnings: goal quest and item missing, an instance that is not in instances.json, a faction "
      "classic-db does not name, notClassChain the rule does not give", attunements_gen.warnings(asnap, None, aov, ainst),
      ["overrides/attunements.json: attunes.raidx: quest 9999 is not in quest_template",
       "overrides/attunements.json: attunes.raidx: item 9998 is not in item_template",
       "overrides/attunements.json: attunes.raidx: instance 'gone' is not in overrides/instances.json",
       "overrides/attunements.json: attunes.raidx: faction 99 is in no quest or kill reputation of classic-db",
       "overrides/attunements.json: notClassChain: no chain of the rule starts with quest 999; the override is no "
       "longer needed"])
for label, changes, want in [
        ("a goal missing in attuneOrder", {"attuneOrder": ["raidx", "keyx", "dropx"]}, "missing: miscx"),
        ("a goal twice in attuneOrder", {"attuneOrder": ["raidx", "keyx", "dropx", "miscx", "keyx"]},
         "twice: keyx"),
        ("an unknown side", {"attunes": dict(A_GOALS, keyx=dict(A_GOALS["keyx"], side="Neutral"))}, "'Neutral'"),
        ("a kind with a capital", {"attunes": dict(A_GOALS, keyx=dict(A_GOALS["keyx"], kind="Key"))},
         "attunes.keyx.kind: 'Key' is not one of 'raid', 'key', 'misc'"),
        ("an unknown group", {"attunes": dict(A_GOALS, keyx=dict(A_GOALS["keyx"], group="key"))},
         "attunes.keyx.group: 'key' is not one of"),
        ("unknown flags", {"attunes": dict(A_GOALS, keyx=dict(A_GOALS["keyx"], flags="x"))},
         "attunes.keyx.flags: 'x' is not one of"),
        ("a link to no goal", {"attunes": dict(A_GOALS, raidx=dict(A_GOALS["raidx"], links=["nope"]))}, "'nope'"),
        ("a level as text", {"attunes": dict(A_GOALS, keyx=dict(A_GOALS["keyx"], minLevel="45"))},
         "is not a whole number"),
        ("goal quests not a list", {"attunes": dict(A_GOALS, raidx=dict(A_GOALS["raidx"], goalQuests=30))},
         "is not a list")]:
    write_attunes(**changes)
    try:
        attunements_gen.load_overrides(aov)
        check("attunements: attunements.json with %s is an OverrideError" % label, "no error", "OverrideError")
    except common.OverrideError as exc:
        ok("attunements: attunements.json with %s is an OverrideError naming it" % label, want in str(exc))
repo_attunes = attunements_gen.load_overrides()
check("attunements: the repository's overrides", (len(repo_attunes["attunes"]), sorted(repo_attunes["notClassChain"])),
      (13, [1998, 6681, 7667, 9362]))
check("attunements: the order in GENERATORS: before instances' readers (quests, vendors, world, creatures, items)",
      [G.GENERATORS.index(attunements_gen) < G.GENERATORS.index(m)
       for m in (instances_gen, quests_gen, vendors_gen, world_gen, creatures_gen, items_gen)], [True] * 6)

# through main: written; a stale entry is exit 1, a broken JSON exit 2 (nothing written)
adata_dir = os.path.join(atmp, "data")
os.makedirs(adata_dir)
saved_attune = (attunements_gen.OVERRIDES, instances_gen.OVERRIDES)
attunements_gen.OVERRIDES, instances_gen.OVERRIDES = aov, ainst
write_attunes()
aargv = ["--db", asnap_dir, "--data", adata_dir, "--only", "attunements"]
result, out_text = quiet(G.main, aargv)
check("main: attunements on the fixture", (result, common.read(adata_dir, "Attunements.lua") == atext), (0, True))
write_attunes(notClassChain={"999": {"why": "c"}})
result, out_text = quiet(G.main, aargv + ["--check"])
check("main: a notClassChain the rule no longer gives is exit 1",
      (result, "WARNING: overrides/attunements.json: notClassChain: no chain" in out_text), (1, True))
write_attunes(attunes=dict(A_GOALS, raidx=dict(A_GOALS["raidx"], kind="Raid")))
result, out_text = quiet(G.main, aargv)
check("main: an attunement kind with a typo (Raid) is exit 2, nothing written",
      (result, "attunes.raidx.kind: 'Raid' is not one of" in out_text, "Traceback" in out_text,
       common.read(adata_dir, "Attunements.lua") == atext), (2, True, False, True))
write_attunes(attuneOrder=["raidx"])
result, out_text = quiet(G.main, aargv)
check("main: attunements.json whose attuneOrder lacks goals is exit 2, nothing written",
      (result, "attuneOrder must name every goal" in out_text, "Traceback" in out_text,
       common.read(adata_dir, "Attunements.lua") == atext), (2, True, False, True))
attunements_gen.OVERRIDES, instances_gen.OVERRIDES = saved_attune
core.VERSION_FILE = saved_version
shutil.rmtree(atmp)

# ----------------------------------------------------------------------
# instances: Instances.lua from a small snapshot built here (P7)
# ----------------------------------------------------------------------
itmp = tempfile.mkdtemp(prefix="lootdata-instances-")
isnap_dir = os.path.join(itmp, "snap")
os.makedirs(isnap_dir)
I_ITEMS = ([item_row(e, "Gear %d" % e, **GEAR) for e in (1001, 1002, 1003, 1004, 1005, 1006, 1010, 1011)]
           + [item_row(1007, "Quest Bit", **{"class": 12}), item_row(1009, "Grey Junk", Quality=0)]
           + [item_row(e, "Gear %d" % e, **GEAR) for e in range(1140, 1149)])
I_MOBS = ([mob(1, 1), mob(2, 2), mob(3, 3), mob(4, Rank=1), mob(10), mob(20), mob(21)]
          + [mob(e, e) for e in (30, 31, 33, 34)] + [mob(50, 50), mob(51, 51), mob(52, Rank=3)]
          + [mob(e, e) for e in range(40, 49)])
I_LOOT = ([lrow(1, 1001, "50"), lrow(1, 1002, "10"), lrow(2, 1001, "30"), lrow(3, 1001, "60"), lrow(3, 1003, "20"),
           lrow(30, 1005, "10"), lrow(31, 1005, "10"), lrow(31, 1006, "3"), lrow(33, 1007, "-50"),
           lrow(34, 1009, "50"), lrow(50, 1010, "10"), lrow(51, 1011, "10")]
          + [lrow(e, 1100 + e, "10") for e in range(40, 49)])
# map 100 (solo): bosses 1, 2 (with also 3), 4; trash 30-34, 50-52. Map 200, two wings: wa's boss 10 at (0, 0, 0),
# wb's boss 20 at (100, 0, 0) and its also 21 at (40, 0, 100). Creature 48 is on both maps
I_SPAWNS = ([spawn(g, n, 100, g, 0, 0) for g, n in ((1, 1), (2, 2), (3, 3), (4, 4), (30, 30), (31, 31), (33, 33),
                                                      (34, 34), (50, 50), (51, 51), (52, 52))]
            + [spawn(10, 10, 200, 0, 0, 0), spawn(20, 20, 200, 100, 0, 0), spawn(21, 21, 200, 40, 0, 100),
               spawn(40, 40, 200, 10, 0, 0),                                  # wa
               spawn(41, 41, 200, 90, 0, 0), spawn(141, 41, 200, 40, 0, 0),   # sums 130 against 70: wb
               # wb is nearer to two of three spawns (majority), the sum (310 against 350) says wa
               spawn(42, 42, 200, 55, 0, 0), spawn(142, 42, 200, 55, 0, 0), spawn(242, 42, 200, -200, 0, 0),
               # the middle (53.3, 0, 0) is nearer to wb, the sum (160 against 260) says wa
               spawn(43, 43, 200, 0, 0, 0), spawn(143, 43, 200, 0, 0, 0), spawn(243, 43, 200, 160, 0, 0),
               spawn(44, 44, 200, 40, 0, -100),   # height counts: wa (204 against 209); on the map wb's also would be at 0
               spawn(45, 45, 200, 40, 0, 95),     # wb through its also (10 against 194)
               spawn(46, 46, 200, 50, 0, 0),      # 50 to both: the first in instanceOrder (wa)
               # height counts twice: wa (98.5 against 108.2 to wb's boss, 110 to its also); plain 3D says wb (55 to
               # the also against 60.2)
               spawn(47, 47, 200, 40, 0, 45),
               spawn(48, 48, 100, 5, 5, 5)])
write_table(isnap_dir, "world.item_template", ITEM_COLUMNS, I_ITEMS)
write_table(isnap_dir, "world.creature_template", MT_COLUMNS, I_MOBS)
write_table(isnap_dir, "world.creature_loot_template", LOOT_ROWS, I_LOOT)
write_table(isnap_dir, "world.reference_loot_template", LOOT_ROWS, [])
write_table(isnap_dir, "world.gameobject_loot_template", LOOT_ROWS, [lrow(700, 1003, "20"), lrow(700, 1004, "5")])
write_table(isnap_dir, "world.conditions", COND_COLUMNS, [])
write_table(isnap_dir, "world.gameobject_template", ["entry", "name", "type", "data1"],
            [{"entry": 700, "name": "Boss Chest", "type": 3, "data1": 700}])
write_table(isnap_dir, "world.gameobject", ["guid", "id", "map"], [])
write_table(isnap_dir, "world.gameobject_spawn_entry", ["guid", "entry"], [])
write_table(isnap_dir, "world.creature", POS, I_SPAWNS)
for name, cols in (("creature_spawn_entry", ["guid", "entry"]), ("spawn_group", ["Id", "Type"]),
                   ("spawn_group_entry", ["Id", "Entry"]), ("spawn_group_spawn", ["Id", "Guid"]),
                   ("creature_questrelation", ["id", "quest"]), ("gameobject_questrelation", ["id", "quest"]),
                   ("creature_involvedrelation", ["id", "quest"]), ("gameobject_involvedrelation", ["id", "quest"]),
                   ("game_event", ["entry"]), ("game_event_quest", ["quest", "event"]),
                   ("game_event_creature", ["guid", "event"])):
    write_table(isnap_dir, "world." + name, cols, [])
write_table(isnap_dir, "world.quest_template", QT_COLUMNS, [
    qrow(60, QuestLevel=12, ZoneOrSort=999), qrow(61, QuestLevel=12, ZoneOrSort=500, **needs((1007, 1))),
    qrow(62, QuestLevel=5, ZoneOrSort=500), qrow(63, ZoneOrSort=600), qrow(64, ZoneOrSort=600),
    qrow(65, ZoneOrSort=500), qrow(66, QuestLevel=20, ZoneOrSort=500), qrow(67, ZoneOrSort=700)])
write_table(isnap_dir, "world.areatrigger_teleport", AT_COLUMNS,
            [{"id": 1, "required_level": 10, "target_map": 100},
             {"id": 2, "required_level": 15, "required_item": 900, "target_map": 100},
             {"id": 3, "required_quest_done": 61, "required_item2": 901, "target_map": 100},
             {"id": 4, "required_level": 45, "target_map": 200}, {"id": 5, "required_level": 30, "target_map": 0}])
write_table(isnap_dir, "world.instance_template", ["map"], [{"map": 100}, {"map": 200}, {"map": 300}])
write_table(isnap_dir, "world.instance_encounters", ["entry", "creditType", "creditEntry"],
            [{"entry": 2, "creditType": 1, "creditEntry": 34}])
with open(os.path.join(isnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
has_quest_templates(isnap_dir)
isnap = common.Snapshot(isnap_dir)
IDATA = {"Attunements.lua": 'LD.attunes = {\nk="raid|raids|both|solo|1-60|61",\n}\nLD.classChains = {\nMAGE={"999"},\n}\n'}


def inst(map_, aliases, area, bosses, quests, **kw):
    out = {"name": kw.pop("name", aliases[0].title()), "map": map_, "kind": "dungeon", "min": 10, "max": 20,
           "size": 5, "status": "classic", "aliases": aliases, "area": area, "bosses": bosses, "quests": quests}
    out.update(kw)
    return out


I_JSON = {"instances": {
    "solo": inst(100, ["solo", "s"], [500], [{"npc": 1}, {"npc": 2, "also": [3], "object": 700},
                                             {"npc": 4, "rare": True}], [60]),
    "lone": inst(300, ["lone"], [], [], []),
    "wa": inst(200, ["wa"], [600], [{"npc": 10}], [65], parent="grp"),
    "wb": inst(200, ["wb"], [600], [{"npc": 20, "also": [21]}], [64], parent="grp")},
    "instanceOrder": ["solo", "lone", "wa", "wb"],
    "groups": {"grp": {"name": "Group", "aliases": ["grp", "s"], "wings": ["wa", "wb"], "quests": []}}}
iov = os.path.join(itmp, "instances.json")


def write_instances(**changes):
    import copy
    import json
    body = copy.deepcopy(I_JSON)
    for key, value in changes.items():
        if key.startswith("i_"):
            body["instances"][key[2:]].update(value)
        else:
            body[key] = value
    write(iov, json.dumps(body) + "\n")


write_instances()
itext = instances_gen.generate(isnap, IDATA.get, iov)["Instances.lua"]
irec = luaread.assignment(itext, "instances")
check("instances: solo: access (highest level, every item and quest), no area or phase (format 2), the bosses "
      "with their loot "
      "(the best of npc, also and object; a boss without loot), quests by level then id", irec["solo"], {
          "access": {"items": [900, 901], "level": 15, "quests": [61]}, "aliases": ["solo", "s"],
          "bosses": [{"loot": "1001:50,1002:10", "npc": 1},
                     {"also": [3], "loot": "1001:60,1003:20,1004:5", "npc": 2, "object": 700},
                     {"loot": "", "npc": 4, "rare": True}],
          "kind": "dungeon", "map": 100, "max": 20, "min": 10, "name": "Solo", "quests": "62,60,61,66",
          "size": 5, "status": "classic",
          "trash": "1007:-50:33,1005:10:30,1010:10:50,1011:10:51,1148:10:48,1006:3:31"})
check("instances: lone: no trigger (no access), no area, no boss, no quest", irec["lone"], {
    "aliases": ["lone"], "bosses": [], "kind": "dungeon", "map": 300, "max": 20, "min": 10, "name": "Lone",
    "quests": "", "size": 5, "status": "classic", "trash": ""})
check("instances: the wings: the sum of distances (not the majority, not the middle), height counted twice (not "
      "3D), the also counts, a tie goes to the first wing",
      (irec["wa"]["trash"], irec["wb"]["trash"]),
      ("1140:10:40,1142:10:42,1143:10:43,1144:10:44,1146:10:46,1147:10:47", "1141:10:41,1145:10:45"))
saved_zw = common.Z_WEIGHT
common.Z_WEIGHT = 1
check("instances: mutation: with plain 3D (Z_WEIGHT 1) creature 47 goes to wb",
      instances_gen.instance_of(I_JSON, *creatures_gen.spawn_guids(isnap), creatures_gen.positions(isnap))[0][47],
      "wb")
common.Z_WEIGHT = saved_zw
check("instances: wing quests: the hand list moves a zone quest", (irec["wa"]["quests"], irec["wb"]["quests"],
                                                                  irec["wa"]["parent"], irec["wa"]["access"]),
      ("65", "64", "grp", {"level": 45}))
check("instances: LD.groups: a zone quest of the wings' area; an alias also an instance's",
      luaread.assignment(itext, "groups"),
      {"grp": {"aliases": ["grp", "s"], "name": "Group", "quests": "63", "wings": ["wa", "wb"]}})
check("instances: the layout", (itext.split("\n")[:6], itext.split("\n")[-7:]), (
    [common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end",
     instances_gen.INSTANCES_HEAD, "LD.instances = {"],
    ["}", 'LD.instanceOrder = {"solo","lone","wa","wb"}', instances_gen.GROUPS_HEAD, "LD.groups = {",
     'grp={aliases={"grp","s"},name="Group",quests="63",wings={"wa","wb"}},', "}", ""]))
check("instances: the file ends with a line end", itext.endswith("}\n"), True)
ok("instances: lone's record on one line, keys sorted",
   'lone={aliases={"lone"},bosses={},kind="dungeon",map=300,max=20,min=10,name="Lone",quests="",size=5,'
   'status="classic",trash=""},' in itext.split("\n"))
check("instances: best: the best chance, the first source at a tie",
      {i: (float(c.percent), s) for i, (c, s) in instances_gen.best(
          [(1, [(5, loot_gen.Chance(Fraction(1, 10)))]), (2, [(5, loot_gen.Chance(Fraction(1, 10))),
                                                             (6, loot_gen.Chance(Fraction(1, 5)))]),
           (3, [(5, loot_gen.Chance(Fraction(11, 100)))])]).items()}, {5: (11.0, 3), 6: (20.0, 2)})
check("instances: ordered: rounded chance down, then item (a quest drop by its size)",
      [i for i, _v in instances_gen.ordered({7: (loot_gen.Chance(Fraction(1, 10)), 1),
                                            3: (loot_gen.Chance(Fraction(1, 10)), 1),
                                            9: (loot_gen.Chance(Fraction(1, 2), quest=True), 1),
                                            1: (loot_gen.Chance(Fraction(1, 1000)), 1)})], [9, 3, 7, 1])
check("instances: ordered: the rounded chance, not the exact one (10.01 and 10.04 are both 10: by item)",
      [i for i, _v in instances_gen.ordered({7: (loot_gen.Chance(Fraction(1004, 10000)), 1),
                                            3: (loot_gen.Chance(Fraction(1001, 10000)), 1)})], [3, 7])
check("instances: access(): the highest level of every trigger into the map, open world maps too",
      instances_gen.access(isnap)[0], {"level": 30})
check("instances: zone_quests: an instance's area, the group of the wings' area",
      instances_gen.zone_quests(isnap.by_key("quest_template"), I_JSON), {61: "solo", 62: "solo", 63: "grp",
                                                                          64: "grp", 65: "solo", 66: "solo"})
check("instances: no warning", instances_gen.warnings(isnap, IDATA.get, iov), [])

# the same snapshot with three more troubles: 50 a boss by rank, 51 an encounter credit (both with loot, no
# instance names them), 48 also on map 200 (on two instance maps: its trash counts for none)
isnap2_dir = os.path.join(itmp, "snap2")
shutil.copytree(isnap_dir, isnap2_dir)
write_table(isnap2_dir, "world.creature_template", MT_COLUMNS,
            [dict(m, Rank=3) if m["Entry"] == 50 else m for m in I_MOBS])
write_table(isnap2_dir, "world.creature", POS, I_SPAWNS + [spawn(148, 48, 200, 5, 5, 5)])
write_table(isnap2_dir, "world.instance_encounters", ["entry", "creditType", "creditEntry"],
            [{"entry": 1, "creditType": 0, "creditEntry": 51}, {"entry": 2, "creditType": 1, "creditEntry": 34}])
has_quest_templates(isnap2_dir)
isnap2 = common.Snapshot(isnap2_dir)
check("instances: a creature on two instance maps counts for none",
      luaread.assignment(instances_gen.generate(isnap2, IDATA.get, iov)["Instances.lua"], "instances")["solo"]["trash"],
      "1007:-50:33,1005:10:30,1010:10:50,1011:10:51,1006:3:31")
write_instances(instances=dict(I_JSON["instances"], ghost=inst(999, ["ghost"], [], [{"npc": 9999},
                                                                                     {"npc": 4, "object": 9998}], [])),
                instanceOrder=["solo", "lone", "wa", "wb", "ghost"])
import json as _json  # noqa: E402
_ijson = _json.loads(common.read(itmp, "instances.json"))
_ijson["instances"]["solo"]["quests"] = [60, 66, 9999]
write(iov, _json.dumps(_ijson) + "\n")
check("instances: warnings: map, boss and object missing, a boss with loot (Rank 3, an encounter credit) that no "
      "instance names, a listed quest the zone rule gives or that is missing, a creature with loot on two maps",
      instances_gen.warnings(isnap2, IDATA.get, iov),
      ["overrides/instances.json: instances.ghost: map 999 is not in instance_template",
       "overrides/instances.json: instances.ghost: boss 9999 is not in creature_template",
       "overrides/instances.json: instances.ghost: object 9998 is not in gameobject_template",
       "overrides/instances.json: creature 50 (Mob 50) on the map of solo is a boss with loot that no instance names",
       "overrides/instances.json: creature 51 (Mob 51) on the map of solo is a boss with loot that no instance names",
       "overrides/instances.json: solo: quest 66 is there by the zone rule; the entry is no longer needed",
       "overrides/instances.json: solo: quest 9999 is not in quest_template",
       "overrides/instances.json: creature 48 has spawns on two instance maps and loot; its trash counts for none"])
for label, changes, want in [
        ("an instance missing in instanceOrder", {"instanceOrder": ["solo", "wa", "wb"]}, "instanceOrder must name"),
        ("an instance twice in instanceOrder", {"instanceOrder": ["solo", "lone", "wa", "wb", "wa"]},
         "instanceOrder must name"),
        ("a wing whose parent is another group", {"i_wb": {"parent": "other"}}, "groups.grp.wings: 'wb'"),
        ("a parent that is no group", {"i_lone": {"parent": "grp"}}, "instances.lone.parent: 'grp'"),
        ("two instances with one alias", {"i_lone": {"aliases": ["solo"]}}, "alias 'solo' of solo is also one of lone"),
        ("a quest listed twice", {"i_lone": {"quests": [64]}}, "quest 64 is listed for"),
        ("an area of two instances that are no wings of one group", {"i_lone": {"area": [500]}},
         "area 500 belongs to lone, solo"),
        ("the old trashWing", {"trashWing": {}}, "unknown key 'trashWing'"),
        ("a boss without npc", {"i_lone": {"bosses": [{"rare": True}]}}, "key 'npc' missing"),
        ("rare as a number", {"i_lone": {"bosses": [{"npc": 4, "rare": 1}]}}, "is not true or false"),
        ("an alias that is no text", {"i_lone": {"aliases": [7]}}, "is not a text"),
        ("a kind with a capital", {"i_lone": {"kind": "Dungeon"}},
         "instances.lone.kind: 'Dungeon' is not one of 'dungeon', 'raid'"),
        ("an unknown status", {"i_lone": {"status": "clasic"}}, "instances.lone.status: 'clasic' is not one of"),
        ("a kind that is no text", {"i_lone": {"kind": 1}}, "instances.lone.kind: 1 is not one of"),
        ("a phase (format 2 has none)", {"i_lone": {"phase": 1}}, "unknown key 'phase'")]:
    write_instances(**changes)
    try:
        instances_gen.load_overrides(iov)
        check("instances: instances.json with %s is an OverrideError" % label, "no error", "OverrideError")
    except common.OverrideError as exc:
        ok("instances: instances.json with %s is an OverrideError naming it (%s)" % (label, exc), want in str(exc))
write_instances(groups={"grp": dict(I_JSON["groups"]["grp"]), "solo": dict(I_JSON["groups"]["grp"], wings=[])})
raises("instances: a group with an instance's key is an OverrideError", common.OverrideError,
       instances_gen.load_overrides, iov)
repo_inst = instances_gen.load_overrides()
check("instances: the repository's overrides", (len(repo_inst["instances"]), len(repo_inst["groups"]),
                                                sum(len(e["quests"]) for e in list(repo_inst["instances"].values())
                                                    + list(repo_inst["groups"].values()))),
      (33, 4, 229))
check("instances: the order in GENERATORS: after attunements (it reads Attunements.lua), before quests, vendors, "
      "world, creatures, spawns (they read Instances.lua)",
      [G.GENERATORS.index(attunements_gen) < G.GENERATORS.index(instances_gen)]
      + [G.GENERATORS.index(instances_gen) < G.GENERATORS.index(m)
         for m in (quests_gen, vendors_gen, world_gen, creatures_gen, spawns_gen)], [True] * 6)

# through main: written; a stale entry is exit 1, a broken JSON or a wing without a boss spawn exit 2
idata_dir = os.path.join(itmp, "data")
os.makedirs(idata_dir)
for name, body in IDATA.items():
    write(os.path.join(idata_dir, name), body)
saved_inst = instances_gen.OVERRIDES
instances_gen.OVERRIDES = iov
write_instances()
iargv = ["--db", isnap_dir, "--data", idata_dir, "--only", "instances"]
result, out_text = quiet(G.main, iargv)
check("main: instances on the fixture", (result, common.read(idata_dir, "Instances.lua") == itext), (0, True))
_ijson = _json.loads(common.read(itmp, "instances.json"))
_ijson["instances"]["solo"]["quests"] = [60, 66]
write(iov, _json.dumps(_ijson) + "\n")
result, out_text = quiet(G.main, iargv + ["--check"])
check("main: a hand quest the zone rule gives too is exit 1",
      (result, "WARNING: overrides/instances.json: solo: quest 66" in out_text), (1, True))
write_instances(i_solo={"kind": "Dungeon"})
result, out_text = quiet(G.main, iargv)
check("main: a kind with a typo (Dungeon) is exit 2, nothing written",
      (result, "instances.solo.kind: 'Dungeon' is not one of 'dungeon', 'raid'" in out_text, "Traceback" in out_text,
       common.read(idata_dir, "Instances.lua") == itext), (2, True, False, True))
write_instances(i_wb={"bosses": [{"npc": 4}]})
result, out_text = quiet(G.main, iargv)
check("main: a wing without a boss spawn on its map is exit 2, nothing written",
      (result, "map 200: no boss of wb has a spawn there" in out_text, "Traceback" in out_text,
       common.read(idata_dir, "Instances.lua") == itext), (2, True, False, True))
write(iov, '{"instances": {}}\n')
result, out_text = quiet(G.main, iargv)
check("main: instances.json without instanceOrder is exit 2",
      (result, "key 'groups', 'instanceOrder' missing" in out_text), (2, True))
instances_gen.OVERRIDES = saved_inst
shutil.rmtree(itmp)

# ----------------------------------------------------------------------
# routes: Routes.lua (packs, paths, the shipped route, routeMobs)
# ----------------------------------------------------------------------
RS = routes_gen.Spawn


def rspawns(*rows):
    """{guid: Spawn} of (guid, npc, x, y, z[, movement])."""
    return {r[0]: RS(r[0], r[1], tuple(float(v) for v in r[2:5]), r[5] if len(r) > 5 else 0) for r in rows}


def rpacks(spawns, links=None):
    return sorted(routes_gen.packs(spawns, links or {}))


def tmpl(entry, flags=0, ctype=7, unit=0, faction=14):
    return {"Entry": entry, "NpcFlags": flags, "CreatureType": ctype, "UnitFlags": unit, "Faction": faction}


BOSSES = {50, 52}
check("routes: counts: a hostile creature", routes_gen.counts(tmpl(10), BOSSES), True)
check("routes: counts: NpcFlags, a critter, not selectable, faction 35 do not count",
      [routes_gen.counts(t, BOSSES) for t in (tmpl(10, flags=1), tmpl(10, ctype=8), tmpl(10, unit=0x2000000),
                                              tmpl(10, faction=35))], [False] * 4)
check("routes: counts: other unit flags and factions count",
      [routes_gen.counts(t, BOSSES) for t in (tmpl(10, unit=0x1000000 | 0x40), tmpl(10, faction=34),
                                              tmpl(10, ctype=10))], [True] * 3)
check("routes: counts: a boss (npc or also) counts whatever its flags",
      [routes_gen.counts(tmpl(n, flags=3, faction=35, ctype=8), BOSSES) for n in (50, 52)], [True, True])
check("routes: boss_npcs: npc and also of every instance",
      routes_gen.boss_npcs({"a": {"bosses": [{"npc": 1, "also": [2, 3]}, {"object": 9}]}, "b": {"bosses": [{"npc": 4}]},
                            "c": {}}), {1, 2, 3, 4})

# near(): 14 yards in the plane, heights at most 6 apart, z not in the distance
check("routes: near: 14 yards in the plane link, 14.01 not; the height does not lengthen the distance",
      [sorted(routes_gen.near(rspawns((1, 1, 0, 0, 0), (2, 1, 14, 0, 6))).get(1, {})),
       sorted(routes_gen.near(rspawns((1, 1, 0, 0, 0), (2, 1, 14.01, 0, 0))).get(1, {}))], [[2], []])
check("routes: near: a height difference over 6 yards does not link, 6 does",
      [sorted(routes_gen.near(rspawns((1, 1, 0, 0, 0), (2, 1, 1, 0, 6.01))).get(1, {})),
       sorted(routes_gen.near(rspawns((1, 1, 0, 0, 0), (2, 1, 1, 0, -6))).get(1, {}))], [[], [2]])
check("routes: near: diagonal in the plane (y counts too)",
      sorted(routes_gen.near(rspawns((1, 1, 0, 0, 0), (2, 1, 9, 10.5, 0), (3, 1, 0, 14.5, 0))).get(1, {})), [2])

# packs(): single linkage, split again with 0.7 times the radius when over 8
check("routes: packs: a chain links (single linkage)",
      rpacks(rspawns((1, 1, 0, 0, 0), (2, 1, 13, 0, 0), (3, 1, 26, 0, 0), (4, 1, 60, 0, 0))), [[1, 2, 3], [4]])
EIGHT = [(g, 1, g * 13.9, 0, 0) for g in range(1, 9)]
check("routes: packs: 8 spawns 13.9 yards apart stay one pack", rpacks(rspawns(*EIGHT)), [list(range(1, 9))])
NINE = [(g, 1, (g - 1) * 9.5 + (0.5 if g > 4 else 0), 0, 0) for g in range(1, 10)]
check("routes: packs: 9 chained spawns are split again with 9.8 yards (a 10 yard gap breaks, 9.5 holds)",
      rpacks(rspawns(*NINE)), [[1, 2, 3, 4], [5, 6, 7, 8, 9]])
NINE_TIGHT = [(g, 1, g * 4.8, 0, 0) for g in range(1, 10)]
check("routes: packs: after three splits (4.802 yards) a group stays whole, even 9 strong",
      rpacks(rspawns(*NINE_TIGHT)), [list(range(1, 10))])
NINE_TIGHTER = [(g, 1, g * 4.81, 0, 0) for g in range(1, 10)]
check("routes: packs: 4.81 yards apart breaks at the third split", rpacks(rspawns(*NINE_TIGHTER)),
      [[g] for g in range(1, 10)])
LINKED = rspawns((1, 1, 0, 0, 0), (2, 1, 30, 0, 0), (3, 1, 100, 0, 0))
check("routes: packs: a top-level link joins at any distance", rpacks(LINKED, {1: {2}, 2: {1}}), [[1, 2], [3]])
TEN = rspawns(*[(g, 1, (g - 1) * 2, 0, 0) for g in range(1, 6)] + [(g, 1, 100 + g * 2, 0, 0) for g in range(6, 11)])
check("routes: packs: links count at the top level only (10 linked spawns split by distance at 9.8)",
      rpacks(TEN, {1: {6}, 6: {1}}), [[1, 2, 3, 4, 5], [6, 7, 8, 9, 10]])
check("routes: packs: 8 linked spawns stay one pack", rpacks(
    rspawns(*[(g, 1, (g - 1) * 2, 0, 0) for g in range(1, 5)] + [(g, 1, 100 + g * 2, 0, 0) for g in range(5, 9)]),
    {1: {5}, 5: {1}}), [list(range(1, 9))])

# top_links(): creature_linking up to 35 yards (3D), plain spawn groups
LS = rspawns((1, 1, 0, 0, 0), (2, 1, 35, 0, 0), (3, 1, 0, 30, 19), (4, 1, 500, 0, 0), (5, 1, 900, 0, 0),
             (6, 1, 950, 0, 0), (7, 1, 0, 0, 900))
links = routes_gen.top_links(([(2, 1), (3, 1), (7, 1), (9, 1)], {10: [5, 4], 11: [6, 99]}), LS)
check("routes: top_links: a master up to 35 yards (3D: 35 in the plane, not 30 off and 19 up), a spawn group to its "
      "lowest guid, guids outside the dungeon left out",
      {k: sorted(v) for k, v in links.items()}, {1: [2], 2: [1], 4: [5], 5: [4]})
LINK_ROWS = [{"guid": 2, "master_guid": 1}]
SG_ROWS = [{"Id": 10, "Type": 0}, {"Id": 11, "Type": 0}, {"Id": 12, "Type": 1}]


def link_rows_of(groups, formation):
    tmp = tempfile.mkdtemp(prefix="lootdata-links-")
    write_table(tmp, "world.creature_linking", ["guid", "master_guid"], LINK_ROWS)
    write_table(tmp, "world.spawn_group", ["Id", "Type"], SG_ROWS)
    write_table(tmp, "world.spawn_group_spawn", ["Id", "Guid"], [{"Id": i, "Guid": g} for i, g in groups])
    write_table(tmp, "world.spawn_group_formation", ["Id"], [{"Id": f} for f in formation])
    with open(os.path.join(tmp, "meta.json"), "w", encoding="utf-8") as fh:
        fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
    rows = routes_gen.link_rows(common.Snapshot(tmp))
    shutil.rmtree(tmp)
    return rows[0], {k: sorted(v) for k, v in rows[1].items()}


check("routes: link_rows: creature_linking, spawn groups of type 0 without a formation",
      link_rows_of([(10, 3), (10, 4), (11, 5), (12, 6)], [11]), ([(2, 1)], {10: [3, 4]}))

# paths: at least two waypoints, rounded, repeats dropped, more than 8 thinned (RDP, epsilon 2 * 1.5^n)
PATHS = ({1: [(0.4, 0.4)], 2: [(0, 0), (0.4, 0.2), (10, 0)], 3: [(5, 5), (5, 5)]},
         {20: [(1, 1), (2, 2)], 21: [(3, 3), (4, 4)]})
check("routes: path: one waypoint is none; rounded, repeats dropped; two that round alike are one point",
      [routes_gen.path(RS(1, 9, (0, 0, 0), 2), PATHS), routes_gen.path(RS(2, 9, (0, 0, 0), 2), PATHS),
       routes_gen.path(RS(3, 9, (0, 0, 0), 2), PATHS)], [None, [(0, 0), (10, 0)], [(5, 5)]])
check("routes: path: without creature_movement the template of the creature (PathId 0)",
      [routes_gen.path(RS(4, 20, (0, 0, 0), 2), PATHS), routes_gen.path(RS(4, 22, (0, 0, 0), 2), PATHS)],
      [[(1, 1), (2, 2)], None])
check("routes: path: creature_movement before the template", routes_gen.path(RS(2, 21, (0, 0, 0), 2), PATHS),
      [(0, 0), (10, 0)])
EIGHT_PTS = [(i * 10, (i % 2) * 1) for i in range(8)]
check("routes: thin: 8 points stay as they are (even collinear ones)", routes_gen.thin(EIGHT_PTS), EIGHT_PTS)
NINE_PTS = [(0, 0), (10, 2), (20, 0), (30, 5), (40, 0), (50, 9), (60, 0), (70, 14), (80, 0)]
check("routes: thin: 9 points thinned with epsilon 2 (a point 2 off its line is dropped)",
      routes_gen.thin(NINE_PTS), [(0, 0), (20, 0), (30, 5), (40, 0), (50, 9), (60, 0), (70, 14), (80, 0)])
BACK = [(0, 0), (1, 10), (0, 20), (1, 30), (0, 40), (1, 30), (0, 20), (1, 10), (0, -3)]
check("routes: thin: distance to the infinite line, not the segment (there and back collapses to its ends)",
      routes_gen.thin(BACK), [(0, 0), (0, -3)])
GROW = [(i * 10, [0, 3, 0, 4, 0, 6, 0, 3.2, 0, 2.5, 0][i]) for i in range(11)]
check("routes: thin: epsilon grows by 1.5 until 8 points or fewer (2: 11 points, 3: 7, 4.5 would give 5)",
      [len(routes_gen.rdp(GROW, 2)), len(routes_gen.rdp(GROW, 4.5)), routes_gen.thin(GROW)],
      [11, 5, [(0, 0), (30, 4), (40, 0), (50, 6), (60, 0), (70, 3.2), (100, 0)]])
GROW2 = [(i * 10, y) for i, y in enumerate([0, 3, 0, 5, 0, 3.5, 0, 2.5, 0])]
check("routes: thin: the second round uses epsilon 3 (2 * 1.5; 2.8 would keep 10,3)", routes_gen.thin(GROW2),
      [(0, 0), (20, 0), (30, 5), (40, 0), (50, 3.5), (80, 0)])
check("routes: rdp: a point exactly epsilon off is dropped, a bit more is kept",
      [routes_gen.rdp([(0, 0), (5, 2), (10, 0)], 2), routes_gen.rdp([(0, 0), (5, 2), (10, 0)], 1.99)],
      [[(0, 0), (10, 0)], [(0, 0), (5, 2), (10, 0)]])
check("routes: rdp: a tie takes the first point", routes_gen.rdp([(0, 0), (5, 5), (10, 0), (15, 5), (20, 0)], 6),
      [(0, 0), (20, 0)])
check("routes: rdp: on a tie the first far point splits (the last would give 0,0;15,5;20,0)",
      routes_gen.rdp([(0, 0), (5, 5), (10, 0), (15, 5), (20, 0)], 4), [(0, 0), (5, 5), (20, 0)])
check("routes: line_distance: both ends on one point: the distance to it",
      routes_gen.line_distance((3, 4), (0, 0), (0, 0)), 5.0)

# record(): centre, members, flags
ORDER = routes_gen.kill_order({"bosses": [{"npc": 50}, {"npc": 51, "rare": True, "also": [52]}, {"object": 7},
                                          {"npc": 50}]})
check("routes: kill_order: npc only (not also), 1-based, the first place of a repeated npc",
      ORDER, {50: (1, False), 51: (2, True)})
RSP = rspawns((1, 10, 0.5, 1.5, 2.5), (2, 10, 0.5, 1.5, 2.5), (3, 9, 2.5, -0.5, 0), (4, 11, 0.5, 1.5, 2.5),
              (5, 51, 0, 0, 0), (6, 52, 0, 0, 0), (7, 50, 0, 0, 0), (8, 9, 0, 0, 0, 2), (9, 9, 0, 0, 0, 2))
rp = routes_gen.record([1, 2, 3], RSP, ORDER, ({}, {}))
check("routes: record: the mean rounded half to even (0.5 -> 0, 1.5 -> 2, 2.5 -> 2, -0.5 -> 0 ... as Python)",
      (rp.id, rp.pos, rp.text()), (1, (1, 1, 2), "1|1,1,2|10*2,9"))
check("routes: record: members by count, then npc", routes_gen.record([1, 2, 3, 4], RSP, ORDER, ({}, {})).members,
      [(10, 2), (9, 1), (11, 1)])
check("routes: record: b<n> of the first boss in kill order, r for a rare one; also is no boss flag",
      [routes_gen.record(g, RSP, ORDER, ({}, {})).flags for g in ([5, 6], [6], [5, 7])], ["b2r", "", "b1"])
check("routes: record: p with the path of the first patrol (by guid) that has one",
      routes_gen.record([1, 8, 9], RSP, ORDER, ({8: [(0, 0)], 9: [(1, 1), (5, 5)]}, {})).text(),
      "1|0,0,1|9*2,10|p|1,1;5,5")
check("routes: record: a patrol without waypoints gets no p", routes_gen.record([8], RSP, ORDER, ({}, {})).text(),
      "8|0,0,0|9")
check("routes: record: a boss with a path: b<n> before p",
      routes_gen.record([5, 8], RSP, ORDER, ({8: [(0, 0), (9, 9)]}, {})).flags, "b2rp")


def rpack(i, x, y=0, z=0, boss=None):
    p = routes_gen.Pack()
    p.id, p.pos, p.boss = i, (x, y, z), boss
    return p


# shipped(): skeleton, segments by the nearest skeleton boss (z twice), nearest neighbour
PK = [rpack(1, 0, boss=1), rpack(2, 60), rpack(3, 105), rpack(4, 200, boss=2), rpack(5, 300), rpack(6, 400),
      rpack(7, 150, boss=1)]
check("routes: shipped: segments by the nearest boss of the skeleton (the first pack of each boss), nearest "
      "neighbour from where the route stands, the last boss at the end",
      routes_gen.shipped(PK), [2, 1, 3, 7, 5, 6, 4])
check("routes: shipped: the first segment starts at its pack farthest from the first boss",
      routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 10), rpack(3, 0, 30), rpack(4, 100, boss=2)]),
      [3, 2, 1, 4])
check("routes: shipped: a tie for the farthest pack of the first segment goes to the lower index (the higher "
      "would give 3,2,1,4)",
      routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 0, 10), rpack(3, 0, -10), rpack(4, 200, boss=2)]),
      [2, 3, 1, 4])
check("routes: shipped: kill order, not pack order, makes the skeleton",
      routes_gen.shipped([rpack(1, 0, boss=2), rpack(2, 100, boss=1)]), [2, 1])
check("routes: shipped: the height counts twice (a pack 22 off the first boss, 19.7 off the second in 3D, but "
      "8 below it, goes to the first)",
      routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 22), rpack(3, 40, 0, 8, boss=2)]), [2, 1, 3])
check("routes: shipped: in 3D the second boss would be nearer", math.dist((22, 0, 0), (40, 0, 8)) < 22, True)
check("routes: shipped: a tie between bosses goes to the earlier one; a tie of neighbours to the lower index",
      [routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 50), rpack(3, 100, boss=2)]),
       routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 200, boss=2), rpack(3, 160, 30), rpack(4, 160, -30)])],
      [[2, 1, 3], [1, 3, 4, 2]])
raises("routes: shipped: no boss pack is an InputError", common.InputError, routes_gen.shipped, [rpack(1, 0)])
check("routes: shipped: the skeleton takes the first pack of a boss, not the last (the last would give 1,4,2,3)",
      routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 100, boss=1), rpack(3, 300, boss=2), rpack(4, 200)]),
      [2, 1, 4, 3])
check("routes: by_position: x, then y, then z, then id (y first would give 1,3,5,2)",
      [p.id for p in routes_gen.by_position([rpack(1, 10, 0), rpack(2, 0, 5), rpack(5, 0, 1, 2), rpack(3, 0, 1, 2)])],
      [3, 5, 2, 1])
check("common: weighted: height twice", common.weighted((0, 0, 0), (3, 0, 2)), 5.0)
check("routes and instances: one distance (common.weighted)", routes_gen.weighted is common.weighted, True)

# wings(): the nearest boss spawn with z twice
saved_bp = routes_gen.boss_points
routes_gen.boss_points = lambda snap, inst: inst["points"]
WSP = rspawns((1, 1, 0, 0, 0), (2, 1, 100, 0, 0), (3, 1, 50, 0, 0), (4, 1, 40, 0, 20))
WINST = {"a": {"points": [(0, 0, 0)]}, "b": {"points": [(100, 0, 0), (60, 0, 40)]}}
check("routes: wings: the nearest boss spawn, a tie to the first key, the height twice (4: 20 up, 40 off a, 45 off b "
      "in 3D, yet b)", routes_gen.wings(None, ["a", "b"], WSP, WINST), {1: "a", 2: "b", 3: "a", 4: "b"})
check("routes: wings: one dungeon on its map takes every spawn", routes_gen.wings(None, ["a"], WSP, WINST),
      {1: "a", 2: "a", 3: "a", 4: "a"})
raises("routes: wings: a wing without a boss spawn is an InputError", common.InputError, routes_gen.wings, None,
       ["a", "b"], WSP, {"a": {"points": [(0, 0, 0)]}, "b": {"points": [], "map": 7}})
routes_gen.boss_points = saved_bp

# Mutations of the constants: each changes a case above
for name, value, case in [("RADIUS", 13.9, lambda: rpacks(rspawns(*EIGHT))),
                          ("RADIUS", 14.1, lambda: rpacks(rspawns((1, 1, 0, 0, 0), (2, 1, 14.05, 0, 0)))),
                          ("ZGATE", 5.9, lambda: rpacks(rspawns((1, 1, 0, 0, 0), (2, 1, 1, 0, -6)))),
                          ("FACTOR", 0.69, lambda: rpacks(rspawns(*NINE_TIGHT))),
                          ("FACTOR", 0.75, lambda: rpacks(rspawns(*NINE))),
                          ("MAX_PACK", 9, lambda: rpacks(rspawns(*NINE))),
                          ("MAX_PACK", 7, lambda: rpacks(rspawns(*EIGHT))),
                          ("SPLITS", 4, lambda: rpacks(rspawns(*NINE_TIGHT))),
                          ("SPLITS", 2, lambda: rpacks(rspawns(*NINE_TIGHTER))),
                          ("LINK_RANGE", 34, lambda: routes_gen.top_links(([(2, 1)], {}), LS)),
                          ("Z_WEIGHT", 1, lambda: routes_gen.shipped([rpack(1, 0, boss=1), rpack(2, 22),
                                                                      rpack(3, 40, 0, 8, boss=2)])),
                          ("PATH_POINTS", 9, lambda: routes_gen.thin(NINE_PTS)),
                          ("PATH_EPSILON", 4, lambda: routes_gen.thin(GROW)),
                          ("PATH_GROWTH", 2, lambda: routes_gen.thin(GROW)),
                          ("PATH_GROWTH", 1.4, lambda: routes_gen.thin(GROW2))]:
    module = common if name == "Z_WEIGHT" else routes_gen
    before = case()
    saved = getattr(module, name)
    setattr(module, name, value)
    after = case()
    setattr(module, name, saved)
    ok("routes: mutation: %s = %s changes a case" % (name, value), before != after)

# generate(): a small snapshot
rtmp = tempfile.mkdtemp(prefix="lootdata-routes-")
rsnap_dir = os.path.join(rtmp, "snap")
os.makedirs(rsnap_dir)
R_POS = ["guid", "id", "map", "position_x", "position_y", "position_z", "MovementType"]


def rspawn(guid, npc, map_, x, y=0, z=0, mt=0):
    return {"guid": guid, "id": npc, "map": map_, "position_x": x, "position_y": y, "position_z": z,
            "MovementType": mt}


R_CREATURES = [rspawn(1, 50, 100, 0), rspawn(2, 10, 100, 10),          # boss 1 with a guard
               rspawn(3, 10, 100, 100), rspawn(4, 11, 100, 110),        # a pair at 105
               rspawn(5, 51, 100, 200, mt=2),                           # the rare boss 2, a patrol
               rspawn(6, 12, 100, 60),                                  # alone, nearer boss 1
               rspawn(7, 13, 100, 11),                                  # faction 35: no pack
               rspawn(8, 0, 100, 300),                                  # 14 by creature_spawn_entry (lowest)
               rspawn(9, 0, 100, 350),                                  # no entry: no pack
               rspawn(10, 52, 100, 400),                                # also of boss 2: counts, no flag
               rspawn(11, 60, 300, 0),                                  # a raid: no route
               rspawn(12, 70, 200, 0), rspawn(13, 71, 200, 100),        # two wings on map 200
               rspawn(14, 10, 200, 10, 0, 0), rspawn(15, 10, 200, 90, 0, 4),
               rspawn(16, 71, 999, 10, 0, 0)]                           # w2's boss elsewhere: no point of w2
write_table(rsnap_dir, "world.creature", R_POS, R_CREATURES)
write_table(rsnap_dir, "world.creature_spawn_entry", ["guid", "entry"],
            [{"guid": 8, "entry": 15}, {"guid": 8, "entry": 14}])
R_TEMPLATES = [dict(tmpl(n), Name="Npc %d" % n, MinLevel=n % 7, MaxLevel=n % 7 + 1, Rank=1)
               for n in (10, 11, 12, 14, 15, 50, 51, 52, 60, 70, 71)] + [dict(tmpl(13, faction=35), Name="Friend")]
write_table(rsnap_dir, "world.creature_template",
            ["Entry", "Name", "MinLevel", "MaxLevel", "Rank", "NpcFlags", "CreatureType", "UnitFlags", "Faction"],
            R_TEMPLATES)
write_table(rsnap_dir, "world.creature_linking", ["guid", "master_guid"], [])
write_table(rsnap_dir, "world.spawn_group", ["Id", "Type"], [])
write_table(rsnap_dir, "world.spawn_group_entry", ["Id", "Entry"], [])
write_table(rsnap_dir, "world.spawn_group_spawn", ["Id", "Guid"], [])
write_table(rsnap_dir, "world.spawn_group_formation", ["Id"], [])
write_table(rsnap_dir, "world.creature_movement", ["Id", "Point", "PositionX", "PositionY"],
            [{"Id": 5, "Point": 2, "PositionX": 210, "PositionY": 5}, {"Id": 5, "Point": 1, "PositionX": 200,
                                                                         "PositionY": 0}])
write_table(rsnap_dir, "world.creature_movement_template", ["Entry", "PathId", "Point", "PositionX", "PositionY"],
            [{"Entry": 11, "PathId": 0, "Point": 2, "PositionX": 3, "PositionY": 4},
             {"Entry": 11, "PathId": 0, "Point": 1, "PositionX": 1, "PositionY": 2},
             {"Entry": 11, "PathId": 1, "Point": 1, "PositionX": 9, "PositionY": 9},
             {"Entry": 12, "PathId": 2, "Point": 1, "PositionX": 7, "PositionY": 7},
             {"Entry": 12, "PathId": 2, "Point": 2, "PositionX": 8, "PositionY": 8}])
with open(os.path.join(rsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
RDATA = {"Instances.lua": ('LD.instances = {\nd1={bosses={{npc=50},{also={52},npc=51,rare=true}},kind="dungeon",'
                           'map=100},\nr1={bosses={{npc=60}},kind="raid",map=300},\n'
                           'w1={bosses={{npc=70}},kind="dungeon",map=200},\nw2={bosses={{npc=71}},kind="dungeon",'
                           'map=200},\n}\n'),
         "Creatures.lua": 'LD.mobs = {\n[10]="Ten|1|2|0||1|1|7",\n[50]="Boss|1|2|3||1|1|7",\n}\n'}
has_quest_templates(rsnap_dir)
rsnap = common.Snapshot(rsnap_dir)
check("routes: waypoints: creature_movement_template with PathId 0 only, by Point",
      routes_gen.waypoints(rsnap)[1], {11: [(1.0, 2.0), (3.0, 4.0)]})
check("routes: boss_points: npc and also, only the spawns on the dungeon's map",
      [routes_gen.boss_points(rsnap, {"map": 200, "bosses": [{"npc": 71}, {"npc": 70, "also": [10]}]}),
       routes_gen.boss_points(rsnap, {"map": 999, "bosses": [{"npc": 71}]})],
      [[(100.0, 0.0, 0.0), (0.0, 0.0, 0.0), (10.0, 0.0, 0.0), (90.0, 0.0, 4.0)], [(10.0, 0.0, 0.0)]])

# common.group_fill: the make-up a spawn group's random entries give (mangos-classic SpawnGroup.cpp)
F = Fraction
check("group_fill: Stratholme's undead packs: MinCount first, then the 4 % roll, then the rest alike",
      common.group_fill([(10381, 0, 3, 0), (10382, 0, 3, 0), (10390, 2, 3, 4), (10391, 2, 2, 0)], 7),
      {10381: (3 - (1 - F(24, 25) ** 3)) / 2, 10382: (3 - (1 - F(24, 25) ** 3)) / 2, 10390: 3 - F(24, 25) ** 3,
       10391: 2})
check("group_fill: an entry without room is skipped (Sunken Temple: 8318 full at its MinCount)",
      common.group_fill([(5259, 1, 2, 0), (5267, 0, 1, 0), (8318, 2, 2, 0)], 4), {5259: F(3, 2), 5267: F(1, 2), 8318: 2})
check("group_fill: without MinCount and MaxCount the chances alone (30 %, the other 70 %)",
      common.group_fill([(15, 0, 0, 30), (16, 0, 0, 0)], 3), {15: F(9, 10), 16: F(21, 10)})
check("group_fill: no room left: the point stays empty", common.group_fill([(1, 0, 1, 0), (2, 0, 1, 0)], 3),
      {1: 1, 2: 1})
check("group_fill: chances over 100 end at 100 (the roll goes from 1 to 100)",
      common.group_fill([(1, 0, 0, 80), (2, 0, 0, 80), (3, 0, 0, 0)], 1), {1: F(4, 5), 2: F(1, 5), 3: 0})
check("group_fill: an entry with a chance and no room left gives its share to the next",
      common.group_fill([(1, 1, 1, 50), (2, 0, 0, 50), (3, 0, 0, 0)], 2), {1: 1, 2: F(1, 2), 3: F(1, 2)})
check("group_fill: a point the roll leaves empty: the next point rolls again (50 % on each of 3 points)",
      common.group_fill([(1, 0, 0, 50)], 3), {1: F(3, 2)})
check("group_fill: after an empty point the next one still fills (entry 2 with 50 %, entry 1 full after one)",
      common.group_fill([(1, 0, 1, 50), (2, 0, 0, 50)], 3)[2], F(3, 2))

# routes: group_entries(), the spawns only a spawn group fills
gsnap_dir = os.path.join(rtmp, "gsnap")
os.makedirs(gsnap_dir)
write_table(gsnap_dir, "world.spawn_group", ["Id", "Type", "MaxCount", "WorldState", "WorldStateExpression"],
            [{"Id": 1, "Type": 0, "MaxCount": 0}, {"Id": 2, "Type": 0, "MaxCount": 0, "WorldState": 7},
             {"Id": 6, "Type": 0, "MaxCount": 0, "WorldStateExpression": 3},
             {"Id": 3, "Type": 1, "MaxCount": 0}, {"Id": 4, "Type": 0, "MaxCount": 2},
             {"Id": 5, "Type": 0, "MaxCount": 0}])
write_table(gsnap_dir, "world.spawn_group_spawn", ["Id", "Guid"],
            [{"Id": 1, "Guid": g} for g in (24, 21, 22, 23)] + [{"Id": 2, "Guid": 30}] + [{"Id": 3, "Guid": 31}]
            + [{"Id": 4, "Guid": g} for g in (40, 41, 42)] + [{"Id": 1, "Guid": 50}]
            + [{"Id": 5, "Guid": g} for g in (63, 61, 60, 62)] + [{"Id": 6, "Guid": 64}])
write_table(gsnap_dir, "world.spawn_group_entry", ["Id", "Entry", "MinCount", "MaxCount", "Chance"],
            [{"Id": 1, "Entry": 12, "MinCount": 1, "MaxCount": 2}, {"Id": 1, "Entry": 11, "MinCount": 2,
                                                                     "MaxCount": 2},
             {"Id": 2, "Entry": 13}, {"Id": 3, "Entry": 14}, {"Id": 4, "Entry": 15},
             {"Id": 5, "Entry": 17}, {"Id": 5, "Entry": 16}, {"Id": 5, "Entry": 18}, {"Id": 6, "Entry": 19}])
with open(os.path.join(gsnap_dir, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
gsnap_r = common.Snapshot(gsnap_dir)
# group 1: 4 points, 11 twice and 12 once by MinCount, the fourth 12 (11 is full): 12, 12, 11, 11 by guid (the most
# first, a tie the lower entry); 50 is not in `filled` (it has its own id); group 2 waits for a world state, group 3
# holds objects (group 6 waits for a world state expression); group 4 fills 2 of its 3 points; group 5: 4 points, three entries without limits, 4/3 each: one
# each and the fourth to the lowest entry (a tie when rounding), then the others by entry
check("routes: group_entries: the group's make-up to its guids, scripted and object groups left out",
      routes_gen.group_entries(gsnap_r, {21, 22, 23, 24, 30, 31, 40, 41, 42, 60, 61, 62, 63, 64}),
      {21: 11, 22: 11, 23: 12, 24: 12, 40: 15, 41: 15, 60: 16, 61: 16, 62: 17, 63: 18})
write_table(gsnap_dir, "world.creature", R_POS,
            [rspawn(g, 0, 100, 500 + g) for g in (21, 22, 23, 24, 30)] + [rspawn(50, 10, 100, 550)])
write_table(gsnap_dir, "world.creature_spawn_entry", ["guid", "entry"], [])
write_table(gsnap_dir, "world.creature_template",
            ["Entry", "Name", "MinLevel", "MaxLevel", "Rank", "NpcFlags", "CreatureType", "UnitFlags", "Faction"],
            [tmpl(n) for n in (10, 11, 12, 13)])
gsnap_r = common.Snapshot(gsnap_dir)
check("routes: spawns_by_map: the spawns a spawn group fills stand in packs, not those of a scripted group",
      sorted((g, sp.npc) for g, sp in routes_gen.spawns_by_map(gsnap_r, {100: ["d"]}, {})[100].items()),
      [(21, 11), (22, 11), (23, 12), (24, 12), (50, 10)])
rtext = routes_gen.generate(rsnap, RDATA.get)["Routes.lua"]
check("routes: routePacks: dungeons only, packs by x; boss flags, a path, also without a flag; the two wings of "
      "map 200 each with their spawns",
      luaread.assignment(rtext, "routePacks"),
      {"d1": ["1|5,0,0|10,50|b1", "6|60,0,0|12", "3|105,0,0|10,11", "5|200,0,0|51|b2rp|200,0;210,5",
              "8|300,0,0|14", "10|400,0,0|52"],
       "w1": ["12|5,0,0|10,70|b1"], "w2": ["13|95,0,2|10,71|b1"]})
check("routes: routeShipped: one route per dungeon, ending at its last boss",
      luaread.assignment(rtext, "routeShipped"), {"d1": "2,1,3,5,6,4", "w1": "1", "w2": "1"})
check("routes: routeMobs: pack creatures LD.mobs lacks (not 13, 15, 60)", luaread.assignment(rtext, "routeMobs"),
      {11: "Npc 11|4|5|1", 12: "Npc 12|5|6|1", 14: "Npc 14|0|1|1", 51: "Npc 51|2|3|1", 52: "Npc 52|3|4|1",
       70: "Npc 70|0|1|1", 71: "Npc 71|1|2|1"})
ok("routes: the file layout", rtext.startswith("\n".join(
    [common.header(COMMIT), "", "local LD = EldoUI_LootData", "if not LD then return end", routes_gen.PACKS_HEAD,
     "LD.routePacks = {", 'd1={"1|5,0,0|10,50|b1","6|60,0,0|12",'])) and rtext.endswith(
    '}\n%s\nLD.routeMobs = {\n[11]="Npc 11|4|5|1",\n' % routes_gen.MOBS_HEAD
    + "".join('[%d]="Npc %d|%d|%d|1",\n' % (n, n, n % 7, n % 7 + 1) for n in (12, 14, 51, 52, 70, 71)) + "}\n"))
check("routes: the order in GENERATORS: after instances and creatures (it reads Instances.lua, LD.mobs), before "
      "locale and core",
      [G.GENERATORS.index(m) < G.GENERATORS.index(routes_gen) for m in (instances_gen, creatures_gen)]
      + [G.GENERATORS.index(routes_gen) < G.GENERATORS.index(m) for m in (locale_gen, core)], [True] * 4)

# through main: written; a missing table, a missing input or a dungeon without a boss pack is exit 2
rdata_dir = os.path.join(rtmp, "data")
os.makedirs(rdata_dir)
for name, body in RDATA.items():
    write(os.path.join(rdata_dir, name), body)
rargv = ["--db", rsnap_dir, "--data", rdata_dir, "--only", "routes"]
result, out_text = quiet(G.main, rargv)
check("main: routes on the fixture", (result, common.read(rdata_dir, "Routes.lua") == rtext), (0, True))
result, out_text = quiet(G.main, rargv + ["--check"])
check("main: routes --check on what it wrote", (result, "0 of 1 files differ" in out_text), (0, True))
write(os.path.join(rdata_dir, "Instances.lua"), RDATA["Instances.lua"].replace("{npc=70}", "{npc=79}"))
result, out_text = quiet(G.main, rargv)
check("main: a wing without a boss spawn is exit 2, nothing written",
      (result, "w1: no boss has a spawn on map 200" in out_text, "Traceback" in out_text,
       common.read(rdata_dir, "Routes.lua") == rtext), (2, True, False, True))
write(os.path.join(rdata_dir, "Instances.lua"), RDATA["Instances.lua"].replace(
    "d1={bosses={{npc=50},{also={52},npc=51,rare=true}}", "d1={bosses={{npc=60}}"))
result, out_text = quiet(G.main, rargv)
check("main: a dungeon whose bosses stand in no pack of it is exit 2",
      (result, "no pack holds a boss" in out_text, "Traceback" in out_text), (2, True, False))
write(os.path.join(rdata_dir, "Instances.lua"), RDATA["Instances.lua"])
os.remove(os.path.join(rdata_dir, "Creatures.lua"))
result, out_text = quiet(G.main, rargv)
check("main: routes without Creatures.lua is exit 2", (result, "Traceback" in out_text), (2, False))
write(os.path.join(rdata_dir, "Creatures.lua"), RDATA["Creatures.lua"])
os.remove(os.path.join(rsnap_dir, "world.creature_movement.tsv"))
result, out_text = quiet(G.main, rargv)
check("main: routes without creature_movement is exit 2, nothing written",
      (result, "no table world.creature_movement" in out_text, common.read(rdata_dir, "Routes.lua") == rtext),
      (2, True, True))
shutil.rmtree(rtmp)

# ----------------------------------------------------------------------
# gold: Gold.lua from a small snapshot built here (the gold farm guide)
# ----------------------------------------------------------------------
GT_COLUMNS = ["Entry", "Name", "MinLevel", "MaxLevel", "Rank", "NpcFlags", "CreatureType", "UnitFlags", "Faction",
              "LootId", "MinLootGold", "MaxLootGold"]
FT_COLUMNS = (["ID", "Faction", "Flags", "FactionGroup", "FriendGroup", "EnemyGroup"]
              + ["Enemies_%d" % i for i in range(8)] + ["Friend_%d" % i for i in range(8)])
GI_COLUMNS = ["entry", "name", "class", "Quality", "ItemLevel", "SellPrice", "bonding"]
GS_COLUMNS = ["guid", "id", "map", "position_x", "position_y", "position_z", "spawntimesecsmin", "spawntimesecsmax",
              "spawnMask"]


def gmob(entry, faction=14, loot=0, gold=(0, 0), rank=0, **kw):
    row = {"Entry": entry, "Name": "Mob %d" % entry, "MinLevel": 40, "MaxLevel": 41, "Rank": rank, "Faction": faction,
           "LootId": loot, "MinLootGold": gold[0], "MaxLootGold": gold[1]}
    row.update(kw)
    return row


def gitem(entry, cls=7, quality=1, level=30, sell=10, bonding=0):
    return {"entry": entry, "name": "Item %d" % entry, "class": cls, "Quality": quality, "ItemLevel": level,
            "SellPrice": sell, "bonding": bonding}


def gspawn(guid, npc, map_, x, y, respawn=(300, 300), z=0, mask=1):
    return {"guid": guid, "id": npc, "map": map_, "position_x": x, "position_y": y, "position_z": z,
            "spawntimesecsmin": respawn[0], "spawntimesecsmax": respawn[1], "spawnMask": mask}


def faction(entry, fid=0, group=0, friend_group=0, enemy_group=0, enemies=(), friends=()):
    row = {"ID": entry, "Faction": fid, "FactionGroup": group, "FriendGroup": friend_group, "EnemyGroup": enemy_group}
    for i, f in enumerate(enemies):
        row["Enemies_%d" % i] = f
    for i, f in enumerate(friends):
        row["Friend_%d" % i] = f
    return row


def square(first, npc, map_=0, x=0, y=0, n=4, respawn=(300, 300)):
    """n spawns 10 yards apart in a row (one camp)."""
    return [gspawn(first + i, npc, map_, x + 10 * i, y, respawn) for i in range(n)]


GOLD_MOBS = [
    gmob(1, loot=1001, gold=(10, 21)),                   # hostile to both, coins 15.5, the loot cases
    gmob(2, faction=11, loot=1002),                      # a Stormwind guard: player side, left out
    gmob(3, faction=35, loot=1002),                      # friendly to both: left out
    gmob(4, faction=100, loot=1002, MinLevel=30, MaxLevel=30, Name='Half "Friend"'),  # hostile to Horde only
    gmob(5, faction=7, gold=(50, 50), rank=1),           # neutral, coins only, elite
    gmob(6, loot=1002, NpcFlags=2),                      # a quest giver
    gmob(7, loot=1002, rank=3),                          # a boss
    gmob(8, loot=1002),                                  # no spawn
    gmob(9, loot=1003),                                  # nothing worth anything
    gmob(10, loot=1002, CreatureType=8),                 # a critter
    gmob(11, loot=1002, UnitFlags=0x2000000),            # not selectable
    gmob(12, loot=1002),                                 # exactly half its spawns in the open world
    gmob(13, loot=1002), gmob(14, loot=1002),            # share their spawn points (creature_spawn_entry)
    gmob(15, loot=1002), gmob(16, loot=1002),            # a spawn group with two random entries
    gmob(17, loot=1002),                                 # only in a spawn group with a world state (a quest wave)
    gmob(18, loot=1002),                                 # a pool keeping 1 of 4
    gmob(19, loot=1002),                                 # a pool with max_limit 0: never spawns
    gmob(20, loot=1002),                                 # only during a holiday
    gmob(21, loot=1002),                                 # only at night (a daily event, half the time)
    gmob(22, loot=1002),                                 # gone at night
    gmob(23, loot=1002),                                 # gone during a holiday: always counts
    gmob(24, loot=1002),                                 # a child pool in a mother pool
    # the chance of at least one copy (c<item>) and of any loot (goldLoot)
    gmob(25, loot=1010),                                 # one copy at 30 %: chance = ev, loot 0.3
    gmob(26, loot=1011),                                 # 1 to 2 copies at 50 %: ev 0.75, chance 0.5
    gmob(27, loot=1012),                                 # one item in two sure groups: ev 0.5, chance 0.44
    gmob(28, loot=1013),                                 # a reference rolled twice: ev 0.5, chance 0.4375
    gmob(29, loot=1014),                                 # a group with a sure drop: loot 1 (no goldLoot)
    gmob(30, loot=1015),                                 # quest rows: invisible, but they take their share
    gmob(31, gold=(0, 9)),                               # coins from 0: no coins 1 in 10
    gmob(32, loot=1002), gmob(33, loot=1002),            # a spawn group with MinCount and MaxCount (group_fill)
    gmob(34, loot=1002),                                 # only a spawnMask 0 point (a script spawns it): left out
    gmob(35, loot=1002),                                 # a spawn group with a spawnMask 0 member, off: left out
    gmob(36, loot=1002),                                 # a spawn group with a WorldStateExpression: left out
]
GOLD_LOOT = [
    lrow(1001, 10, "50", maxcount=3),                    # 1 to 3: 0.5 x 2 = 1
    lrow(1001, 11, "-100"),                              # a quest drop counts nothing
    lrow(1001, 12, "30", condition=9),                   # only with an event: nothing
    lrow(1001, 13, "20", 1), lrow(1001, 14, "0", 1), lrow(1001, 15, "0", 1),
    lrow(1001, 16, "-40", 1),                            # group 1: 100 - 20 - 40 = 40 shared: 20 each
    lrow(1001, 0, "50", ref=500, maxcount=2),            # rolled 0.5 x 2 = 1 time per kill
    lrow(1001, 0, "10", ref=60001),                      # the world drop table, 0.1 per kill
    lrow(1001, 17, "0.05"),                              # below 0.1 % per kill: a lump
    lrow(1001, 29, "0.1"),                               # exactly 0.1 % per kill: single
    lrow(1001, 18, "10"),                                # grey without a sell price: worth nothing
    lrow(1001, 19, "50"),                                # white, unbound, sell price 0: kept (auction)
    lrow(1001, 26, "50"),                                # green armor, sell price 0: kept (disenchant)
    lrow(1001, 27, "50"),                                # a quest item without a sell price: worth nothing
    lrow(1001, 30, "50"),                                # bound green armor, sell price 0: kept (disenchant on hand)
    lrow(1001, 0, "100", ref=502),                       # a reference that gives nothing: left out
    lrow(1002, 10, "100"),
    lrow(1003, 18, "100"),
    lrow(1010, 40, "30"),
    lrow(1011, 41, "50", maxcount=2),
    lrow(1012, 42, "20", 1), lrow(1012, 43, "80", 1), lrow(1012, 42, "30", 2), lrow(1012, 44, "70", 2),
    lrow(1013, 0, "100", ref=510, maxcount=2),
    lrow(1014, 46, "0", 1), lrow(1014, 47, "0", 1),
    lrow(1015, 48, "-100"), lrow(1015, 49, "10"), lrow(1015, 50, "-60", 1), lrow(1015, 51, "40", 1),
    lrow(1015, 53, "-60", 2), lrow(1015, 52, "0", 2),    # the quest row's 60 % are not the zero row's
]
GOLD_REFS = [
    lrow(500, 20, "25"), lrow(500, 0, "100", ref=501),   # a reference that rolls another one
    lrow(501, 28, "50"),
    lrow(502, 18, "100"),
    lrow(510, 45, "25"),
    lrow(60001, 21, "0", 1), lrow(60001, 22, "0", 1), lrow(60001, 23, "0", 1), lrow(60001, 24, "0", 1),
    lrow(60001, 25, "0", 1),
]
GOLD_ITEMS = [
    gitem(10, sell=25), gitem(11, cls=12, sell=0, bonding=4), gitem(12, sell=99), gitem(13, sell=5),
    gitem(14, sell=6), gitem(15, sell=7), gitem(16, sell=8), gitem(17, cls=4, quality=2, level=30, sell=100),
    gitem(18, cls=15, quality=0, sell=0), gitem(19, sell=0), gitem(20, quality=1, sell=40),
    gitem(21, cls=2, quality=2, level=42, sell=400),                 # green weapon, can be disenchanted
    gitem(22, cls=4, quality=2, level=42, sell=300, bonding=1),      # green armor, bound on pickup
    gitem(23, cls=4, quality=3, level=40, sell=1000),                # blue armor
    gitem(24, cls=4, quality=4, level=38, sell=5000),                # epic armor below 40: its own band (39)
    gitem(25, cls=7, quality=0, level=40, sell=9),                   # grey trade goods: no band
    gitem(26, cls=4, quality=2, level=30, sell=0),                   # green armor without a sell price
    gitem(27, cls=12, quality=1, sell=0, bonding=4),                 # a quest item
    gitem(28, sell=3), gitem(29, sell=2),
    gitem(30, cls=4, quality=2, level=30, sell=0, bonding=1),        # bound green armor without a sell price
] + [gitem(i, sell=i) for i in range(40, 54)] + [gitem(i, sell=i) for i in range(60, 67)] + [
    gitem(i, sell=i) for i in range(70, 76)]
# Fishing (goldFish): areas of AreaTable (ID, ContinentID, ParentAreaID), their tables and skills
GOLD_AREAS = [
    {"ID": 100, "ContinentID": 0, "ParentAreaID": 0},     # a zone with a table and a skill
    {"ID": 101, "ContinentID": 0, "ParentAreaID": 100},   # its subzone with a table of its own, the zone's skill
    {"ID": 102, "ContinentID": 0, "ParentAreaID": 100},   # its subzone with a skill of its own, the zone's table
    {"ID": 103, "ContinentID": 0, "ParentAreaID": 100},   # neither: the zone covers it
    {"ID": 110, "ContinentID": 1, "ParentAreaID": 0},     # a table, no skill anywhere: the core takes 0
    {"ID": 120, "ContinentID": 0, "ParentAreaID": 0},     # a skill without any table: catches nothing
    {"ID": 130, "ContinentID": 36, "ParentAreaID": 0},    # a dungeon
    {"ID": 150, "ContinentID": 0, "ParentAreaID": 0},     # a zone with a skill of 200
    {"ID": 151, "ContinentID": 0, "ParentAreaID": 150},   # skill 0 counts as none: the zone's 200
    {"ID": 160, "ContinentID": 0, "ParentAreaID": 0},     # a table with nothing worth anything: written, empty
    {"ID": 170, "ContinentID": 0, "ParentAreaID": 0},     # a negative skill; a rare fish; a seasonal reference
    {"ID": 171, "ContinentID": 0, "ParentAreaID": 170},   # its subzone: a table of only a quest fish (written, empty)
]
GOLD_FISH_LOOT = [
    lrow(100, 0, "100", ref=700),
    lrow(101, 62, "50"), lrow(101, 63, "-100"), lrow(101, 64, "20", condition=9),
    lrow(110, 65, "50", maxcount=2),
    lrow(130, 62, "100"), lrow(140, 62, "100"), lrow(150, 62, "100"), lrow(160, 18, "100"),
    lrow(170, 66, "0.05"),                               # 0.05 % per catch: single all the same (fishing)
    lrow(170, 0, "10", ref=710),                         # the seasonal reference
    lrow(170, 62, "100", condition=15),                  # "not during the event": a normal row (loot.Conditions)
    lrow(171, 63, "-100"),                               # a quest fish only
]
GOLD_FISH_REFS = [lrow(700, 60, "30", 1), lrow(700, 61, "0", 1), lrow(700, 10, "10"),
                  lrow(710, 60, "100", condition=12),    # a yearly event, half the year: 0.5
                  lrow(710, 61, "100", condition=14)]    # a daily event: not yearly, nothing
GOLD_FISH_SKILLS = [{"entry": 100, "skill": 150}, {"entry": 102, "skill": 300}, {"entry": 120, "skill": 50},
                    {"entry": 130, "skill": 1}, {"entry": 150, "skill": 200}, {"entry": 151, "skill": 0},
                    {"entry": 170, "skill": -70}]
# Mining (goldMine): veins (type 3 with minSuccessOpens above 0 and maxSuccessOpens above it), their loot and spawns
GO_COLUMNS = ["entry", "type", "name", "data1", "data4", "data5"]


def gobject(entry, name, loot_id, low, high, kind=3):
    return {"entry": entry, "type": kind, "name": name, "data1": loot_id, "data4": low, "data5": high}


GOLD_OBJECTS = [
    gobject(900, "Copper Vein", 1900, 2, 4),          # two spawns: it gives the name's record
    gobject(901, "Copper Vein", 1901, 2, 4),          # one spawn (a spawn entry): not taken
    gobject(902, "Tin Vein", 1902, 1, 2),             # no spawn at all: written all the same
    gobject(903, "Peacebloom", 1903, 0, 0),           # a herb: no success opens, no vein
    gobject(904, "Locked Chest", 1904, 2, 2),         # max not above min: no vein
    gobject(905, "School of Fish", 1905, 2, 4, kind=25),   # a fishing hole: no vein
    gobject(906, "Iron Deposit", 1906, 2, 4),         # a tie of one spawn each: the lower entry
    gobject(907, "Iron Deposit", 1907, 2, 4),
    gobject(908, "Odd Deposit", 1908, 0, 2),          # no min opens (data4 0): no vein
]
GOLD_OBJECT_LOOT = [
    lrow(1900, 10, "100"),                               # a creature's item too: it stays in goldItems alone
    lrow(1900, 60, "100"),                               # a fish too: it stays in goldFishItems alone
    lrow(1900, 70, "100"), lrow(1900, 71, "44", maxcount=2),
    lrow(1900, 72, "100", condition=20),                 # a row with a condition (a place): nothing
    lrow(1900, 73, "1", 1), lrow(1900, 74, "1", 1),      # a group of gems
    lrow(1901, 75, "100"), lrow(1902, 75, "100"), lrow(1903, 70, "100"), lrow(1904, 70, "100"), lrow(1905, 70, "100"),
    lrow(1906, 70, "100"), lrow(1907, 71, "100"),
]


def ospawn(guid, entry, m=0, x=0, y=0, mask=1):
    return {"guid": guid, "id": entry, "map": m, "position_x": x, "position_y": y, "position_z": 0, "spawnMask": mask}


# goldMineFill: cells of 200 yards by north (position_x) and west (position_y), map 0 and 1 only
GOLD_OBJECT_SPAWNS = [
    ospawn(1, 900, 0, 10, 10), ospawn(2, 900, 0, 11, 11),     # pool 10 (one of two): 1.4 yards apart, one place, full
    ospawn(3, 0, 0, 500, 500),                                # a spawn entry (901), no pool: full
    ospawn(4, 906, 1, 100, -100), ospawn(5, 907, 1, 150, -100),   # pool 11 (one, 20 % and the rest) in mother 12 (half)
    ospawn(6, 903, 0, 700, 700), ospawn(7, 903, 0, 700, 700),     # herbs: no vein places
    ospawn(8, 900, 1, 5000, 5000, mask=0),                    # never spawned: left out
    ospawn(9, 900, 36, 0, 0),                                 # a dungeon: left out
    ospawn(10, 900, 0, 210, 10),                              # pool 14 with max_limit 0: a place that holds nothing
    ospawn(11, 900, 0, -10, -10),                             # a negative cell
    ospawn(12, 902, 1, -300, 400), ospawn(13, 902, 1, -300, 800),   # pool 15 by template (902): half each
    ospawn(14, 900, 1, 3000, 3000), ospawn(15, 900, 1, 3001, 3000),  # two spawns on one place, no pool: one vein
    ospawn(16, 0, 1, -1000, -1000),                           # a spawn entry of two kinds (900, 902): half each
    ospawn(17, 908, 0, 900, 900),                             # not a vein: no place
]
GOLD_FACTIONS = [
    faction(1, fid=1, group=3),                          # Alliance player (human)
    faction(2, fid=2, group=5),                          # Horde player (orc)
    faction(14, fid=16, group=8, enemy_group=7),         # monster: hostile to every player
    faction(11, fid=72, group=3, friend_group=2, enemy_group=8),   # Stormwind: player side
    faction(35, fid=35, friend_group=7),                 # friendly to all
    faction(7, fid=28),                                  # neutral creature
    faction(100, fid=500, enemies=(2,), friends=(1,)),   # the Horde's enemy, the Alliance's friend
]
GOLD_SPAWNS = (
    # creature 1: four spawns, one 50 yards higher (the walk is in the plane: 10 yards), and a far one with 7200 s
    [gspawn(1, 1, 0, 0, 0), gspawn(2, 1, 0, 10, 0, (200, 400), z=50), gspawn(3, 1, 0, 0, 20),
     gspawn(4, 1, 0, 10, 20), gspawn(5, 1, 0, 1000, 1000, (7200, 7200))]
    + [gspawn(10 + i, 4, 36, 30 * i, 0, (600, 600)) for i in range(3)] + [gspawn(20, 4, 0, 5, 5)]
    + [gspawn(30, 5, 1, 7, 9)] + [gspawn(40 + n, n, 0, 0, 0) for n in (2, 3, 6, 7, 9, 10, 11)]
    # creature 12: 2 spawns on map 1 and 4 shared points (half each) on map 36: exactly half its copies in the open
    # world (by points, map 36 would have more)
    + square(60, 12, 1, 2000, 0, 2) + square(62, 0, 36, 2000, 0, 4)
    + square(100, 0, 0, 3000, 0, 8) + [gspawn(108, 13, 0, 3080, 0)]        # id 0: 13 or 14; 108 is 13's own
    + square(120, 0, 0, 4000, 0, 6) + square(130, 0, 0, 5000, 0, 2)
    + square(140, 18, 0, 6000, 0, 4) + square(150, 19, 0, 7000, 0, 4)
    + square(160, 20, 0, 8000, 0, 4) + square(170, 21, 0, 9000, 0, 4) + square(180, 22, 0, 10000, 0, 4)
    + square(190, 23, 0, 11000, 0, 4) + square(200, 24, 0, 12000, 0, 4)
    + [g for n in range(25, 32) for g in square(300 + 10 * (n - 25), n, 0, 13000 + 1000 * (n - 25), 0, 4)]
    + square(400, 0, 0, 21000, 0, 4)
    + [gspawn(410, 34, 0, 22000, 0, mask=0)]
    + [gspawn(420 + i, 35, 0, 23000 + 10 * i, 0, mask=0 if i == 2 else 1) for i in range(3)]
    + square(430, 36, 0, 24000, 0, 2))
gtmp = tempfile.mkdtemp(prefix="lootdata-gold-")
gold_snap = os.path.join(gtmp, "snap")
os.makedirs(gold_snap)
write_table(gold_snap, "world.creature_template", GT_COLUMNS, GOLD_MOBS)
write_table(gold_snap, "world.creature_loot_template", LOOT_ROWS, GOLD_LOOT)
write_table(gold_snap, "world.reference_loot_template", LOOT_ROWS, GOLD_REFS + GOLD_FISH_REFS)
write_table(gold_snap, "world.fishing_loot_template", LOOT_ROWS, GOLD_FISH_LOOT)
write_table(gold_snap, "world.skill_fishing_base_level", ["entry", "skill"], GOLD_FISH_SKILLS)
write_table(gold_snap, "client.AreaTable", ["ID", "ContinentID", "ParentAreaID"], GOLD_AREAS)
write_table(gold_snap, "world.conditions", COND_COLUMNS,
            [cond(9, 12, 8), cond(12, 12, 40), cond(14, 12, 27), cond(15, 12, 40, flags=1), cond(20, 4, 17)])
write_table(gold_snap, "world.gameobject_template", GO_COLUMNS, GOLD_OBJECTS)
write_table(gold_snap, "world.gameobject_loot_template", LOOT_ROWS, GOLD_OBJECT_LOOT)
write_table(gold_snap, "world.gameobject", ["guid", "id", "map", "position_x", "position_y", "position_z", "spawnMask"],
            GOLD_OBJECT_SPAWNS)
write_table(gold_snap, "world.pool_gameobject", ["guid", "pool_entry", "chance"],
            [{"guid": 1, "pool_entry": 10, "chance": 0}, {"guid": 2, "pool_entry": 10, "chance": 0},
             {"guid": 4, "pool_entry": 11, "chance": 20}, {"guid": 5, "pool_entry": 11, "chance": 0},
             {"guid": 10, "pool_entry": 14, "chance": 0}])
write_table(gold_snap, "world.pool_gameobject_template", ["id", "pool_entry", "chance"],
            [{"id": 902, "pool_entry": 15, "chance": 0}])
write_table(gold_snap, "world.gameobject_spawn_entry", ["guid", "entry"],
            [{"guid": 3, "entry": 901}, {"guid": 16, "entry": 900}, {"guid": 16, "entry": 902}])
write_table(gold_snap, "world.item_template", GI_COLUMNS, GOLD_ITEMS)
write_table(gold_snap, "client.FactionTemplate", FT_COLUMNS, GOLD_FACTIONS)
write_table(gold_snap, "world.creature", GS_COLUMNS, GOLD_SPAWNS)
write_table(gold_snap, "world.creature_spawn_entry", ["guid", "entry"],
            [{"guid": g, "entry": e} for g in range(100, 108) for e in (13, 14)] + [{"guid": 108, "entry": 14}]
            + [{"guid": g, "entry": e} for g in range(62, 66) for e in (12, 23)])
write_table(gold_snap, "world.spawn_group", ["Id", "Type", "MaxCount", "WorldState", "WorldStateExpression",
                                             "RespawnOverrideMin", "RespawnOverrideMax"],
            [{"Id": 1, "Type": 0, "MaxCount": 3, "RespawnOverrideMin": 500, "RespawnOverrideMax": 700},
             {"Id": 2, "Type": 0, "MaxCount": 0, "WorldState": 9901}, {"Id": 3, "Type": 1, "MaxCount": 0},
             {"Id": 4, "Type": 0, "MaxCount": 0}, {"Id": 5, "Type": 0, "MaxCount": 0},
             {"Id": 6, "Type": 0, "MaxCount": 0, "WorldStateExpression": 12}])
write_table(gold_snap, "world.spawn_group_spawn", ["Id", "Guid", "Chance"],
            [{"Id": 1, "Guid": g} for g in range(120, 126)] + [{"Id": 2, "Guid": g} for g in (130, 131)]
            + [{"Id": 4, "Guid": g} for g in range(400, 404)] + [{"Id": 5, "Guid": g} for g in range(420, 423)]
            + [{"Id": 6, "Guid": g} for g in (430, 431)])
write_table(gold_snap, "world.spawn_group_entry", ["Id", "Entry", "MinCount", "MaxCount", "Chance"],
            [{"Id": 1, "Entry": 15, "Chance": 30}, {"Id": 1, "Entry": 16}, {"Id": 2, "Entry": 17},
             {"Id": 4, "Entry": 32, "MinCount": 3, "MaxCount": 3}, {"Id": 4, "Entry": 33, "MaxCount": 2}])
write_table(gold_snap, "world.pool_template", ["entry", "max_limit"],
            [{"entry": 1, "max_limit": 1}, {"entry": 2, "max_limit": 0}, {"entry": 3, "max_limit": 2},
             {"entry": 4, "max_limit": 1}, {"entry": 5, "max_limit": 1},
             {"entry": 10, "max_limit": 1}, {"entry": 11, "max_limit": 1}, {"entry": 12, "max_limit": 1},
             {"entry": 13, "max_limit": 1}, {"entry": 14, "max_limit": 0}, {"entry": 15, "max_limit": 1}])
write_table(gold_snap, "world.pool_creature", ["guid", "pool_entry", "chance"],
            [{"guid": g, "pool_entry": 3, "chance": 0} for g in range(200, 204)])
write_table(gold_snap, "world.pool_creature_template", ["id", "pool_entry", "chance"],
            [{"id": 18, "pool_entry": 1, "chance": 0}, {"id": 19, "pool_entry": 2, "chance": 0}])
# pool 3 (2 of its 4 members) sits in mother pool 4 with pool 5: pool 4 keeps one of them, pool 3 with chance 25
write_table(gold_snap, "world.pool_pool", ["pool_id", "mother_pool", "chance"],
            [{"pool_id": 3, "mother_pool": 4, "chance": 25}, {"pool_id": 5, "mother_pool": 4, "chance": 0},
             {"pool_id": 11, "mother_pool": 12, "chance": 0}, {"pool_id": 13, "mother_pool": 12, "chance": 0}])
write_table(gold_snap, "world.game_event", ["entry", "schedule_type", "occurence", "length", "holiday", "linkedTo"],
            [{"entry": 2, "schedule_type": 1, "occurence": 525600, "length": 27360, "holiday": 141},
             {"entry": 27, "schedule_type": 1, "occurence": 1440, "length": 720},
             {"entry": 40, "schedule_type": 1, "occurence": 525600, "length": 262800}])
write_table(gold_snap, "world.game_event_creature", ["guid", "event"],
            [{"guid": g, "event": 2} for g in range(160, 164)] + [{"guid": g, "event": 27} for g in range(170, 174)]
            + [{"guid": g, "event": -27} for g in range(180, 184)] + [{"guid": g, "event": -2} for g in range(190, 194)])
with open(os.path.join(gold_snap, "meta.json"), "w", encoding="utf-8") as fh:
    fh.write('{"commit": "%s", "date": "2026-01-02", "source": "cmangos/classic-db"}\n' % COMMIT)
GOLD_DATA = {"Creatures.lua": 'LD.mobs = {\n[1]="a",\n}\n', "Spawns.lua": 'LD.spawns = {\n[1]="0|5,10,0,4",\n}\n'}
gold_override = os.path.join(gtmp, "gold.json")
write(gold_override, '{"notOnForever": {"15": {"why": "test"}}}\n')
gsnap_obj = common.Snapshot(gold_snap)
gold_gen._CACHE.clear()
gfile = gold_gen.generate(gsnap_obj, GOLD_DATA.get, gold_override)["Gold.lua"]
gold_lines = gfile.split("\n")
mob_lines = gold_lines[gold_lines.index("LD.goldMobs = {") + 1:gold_lines.index(gold_gen.HEADS["goldRefs"]) - 1]
gm = {int(line[1:line.index("]")]): line for line in mob_lines}
# coins 15.5; camp: 4 spawns on map 0 around (5, 10), respawn 300 (the far one with 7200 is a camp of its own),
# walk 10 in the plane (in 3D the higher spawn would make it 20); drops: 10 (1 per kill), 13 and 14 (0.2: 15 is not on
# Forever), 19 (0.5, sell price 0, unbound), 26 (0.5, green armor with sell price 0), 29 (exactly 0.1 %: single), 30
# (bound green armor without a sell price: only disenchanting gives something),
# r500 (0.5 x maxcount 2), r60001 (0.1), the lump of 17 (0.0005 copies, 0.05 copper); no 11, 12, 18, 27, r502
check("gold: creature 1", gm.get(1),
      '[1]="40:41:0|15.5|0:5:10:4:300:10|hh|10:1,13:.2,14:.2,19:.5,26:.5,29:.001,30:.5,r500:1,r60001:.1,'
      'q2a30:.0005:.05,c10:.5,c20:.2188,c28:.375",')
# the chance of at least one copy where it is not ev: 10 comes 1-3 at 50 % (ev 1); 20 and 28 through reference 500,
# which hits at 50 % and then rolls twice: 0.5 x (1 - 0.75^2) and 0.5 x (1 - 0.5^2)
check("gold: one copy at 30 %: no chance entry (chance = ev)", gm.get(25, "").split("|")[4][:-2], "40:.3")
check("gold: 1 to 2 copies at 50 %: ev 0.75, chance 0.5", gm.get(26, "").split("|")[4][:-2], "41:.75,c41:.5")
check("gold: one item in two groups: ev 0.2 + 0.3, chance 1 - 0.8 x 0.7",
      gm.get(27, "").split("|")[4][:-2], "42:.5,43:.8,44:.7,c42:.44")
check("gold: a reference rolled twice: ev 2 x 0.25, chance 1 - 0.75^2", gm.get(28, "").split("|")[4][:-2], "r510:2,c45:.4375")
check("gold: quest rows give nothing visible (they still take their group's share)",
      gm.get(30, "").split("|")[4][:-2], "49:.1,51:.4,52:.4")
check("gold: coins only, from 0: 4.5, no drops", (gm.get(31, "").split("|")[1], gm.get(31, "").split("|")[4]),
      ("4.5", '",'))
check("gold: not in the open world (3 of 4 spawns in map 36): the camp in the instance", gm.get(4),
      '[4]="30:30:0|0|36:30:0:3:600:30|hf|10:1",')
check("gold: neutral, coins only, an elite", gm.get(5), '[5]="40:41:1|50|1:7:9:1:300:0|nn|",')
check("gold: exactly half the copies in the open world counts as open world", gm.get(12, "").split("|")[2],
      "1:2005:0:2:300:10")
check("gold: points with id 0 shared by two creatures count half for each; a point with its own id only for it",
      (gm.get(13, "").split("|")[2], gm.get(14, "").split("|")[2]), ("0:3040:0:5:300:10", "0:3035:0:4:300:10"))
# group 1: 6 points, at most 3 alive (0.5), entry 15 with chance 30, 16 the other 70: 6 x 0.5 x 0.3 = 0.9, 6 x 0.5 x 0.7
# = 2.1; the group's respawn override 600
check("gold: a spawn group: at most MaxCount alive, the entries by their chance; its respawn override",
      (gm.get(15, "").split("|")[2], gm.get(16, "").split("|")[2]), ("0:4025:0:0.9:600:10", "0:4025:0:2.1:600:10"))
check("gold: only in a spawn group with a world state (a quest wave): left out", 17 in gm, False)
# group 4: 4 points, all alive; 32 must come 3 times (MinCount 3, MaxCount 3), 33 takes the last point: 3 and 1 (by
# the chances alone it was 2 and 2)
check("gold: a spawn group with MinCount and MaxCount: the copies common.group_fill expects",
      (gm.get(32, "").split("|")[2], gm.get(33, "").split("|")[2]), ("0:21015:0:3:300:10", "0:21015:0:1:300:10"))
check("gold: a spawnMask 0 point (a script spawns it) and every point of its spawn group: left out",
      (34 in gm, 35 in gm), (False, False))
check("gold: a pool keeping 1 of 4: a quarter each", gm.get(18, "").split("|")[2], "0:6015:0:1:300:10")
check("gold: a pool with max_limit 0 never spawns: left out", 19 in gm, False)
check("gold: only during a holiday: left out", 20 in gm, False)
check("gold: a spawn group waiting for a world state expression (AQ20's waves): left out", 36 in gm, False)
check("gold: only at night (720 of 1440 minutes): half", gm.get(21, "").split("|")[2], "0:9015:0:2:300:10")
check("gold: gone at night: the other half", gm.get(22, "").split("|")[2], "0:10015:0:2:300:10")
check("gold: gone during a holiday: always counts", gm.get(23, "").split("|")[2], "0:11015:0:4:300:10")
# pool 3 keeps 2 of 4 (0.5 each); the mother keeps 1 of its 2 pools, pool 3 with chance 25: 4 x 0.5 x 0.25 = 0.5
check("gold: a child pool in a mother pool", gm.get(24, "").split("|")[2], "0:12015:0:0.5:300:10")
check("gold: the other creatures left out", sorted(set(gm) & {2, 3, 6, 7, 8, 9, 10, 11}), [])
check("gold: the rest of the file", gold_lines[gold_lines.index(gold_gen.HEADS["goldRefs"]):], [
    gold_gen.HEADS["goldRefs"], "LD.goldRefs = {",
    '[500]="20:.25,r501:1",',
    '[501]="28:.5",',
    '[510]="45:.25",',
    '[700]="10:.1,60:.3,61:.7",',
    '[710]="60:.5",',
    # the world drop table: lumps only, five items of a group at 0.2 each
    '[60001]="q0o0:.2:1.8,q2A45:.2:60,q2w45:.2:80,q3a40:.2:200,q4a39:.2:1000",',
    "}",
    gold_gen.HEADS["goldItems"], "LD.goldItems = {",
    '[10]="25:1:30:o:0",', '[13]="5:1:30:o:0",', '[14]="6:1:30:o:0",', '[17]="100:2:30:a:0",',
    '[19]="0:1:30:o:0",', '[20]="40:1:30:o:0",', '[21]="400:2:42:w:0",', '[22]="300:2:42:a:1",',
    '[23]="1000:3:40:a:0",', '[24]="5000:4:38:a:0",', '[25]="9:0:40:o:0",', '[26]="0:2:30:a:0",',
    '[28]="3:1:30:o:0",', '[29]="2:1:30:o:0",', '[30]="0:2:30:a:1",',
    '[40]="40:1:30:o:0",', '[41]="41:1:30:o:0",', '[42]="42:1:30:o:0",', '[43]="43:1:30:o:0",', '[44]="44:1:30:o:0",',
    '[45]="45:1:30:o:0",', '[46]="46:1:30:o:0",', '[47]="47:1:30:o:0",', '[49]="49:1:30:o:0",', '[51]="51:1:30:o:0",',
    '[52]="52:1:30:o:0",',
    "}",
    gold_gen.HEADS["goldNames"], "LD.goldNames = {", '[4]="Half \\"Friend\\"",', '[5]="Mob 5",', '[12]="Mob 12",',
    '[13]="Mob 13",', '[14]="Mob 14",', '[15]="Mob 15",', '[16]="Mob 16",', '[18]="Mob 18",', '[21]="Mob 21",',
    '[22]="Mob 22",', '[23]="Mob 23",', '[24]="Mob 24",', '[25]="Mob 25",', '[26]="Mob 26",', '[27]="Mob 27",',
    '[28]="Mob 28",', '[29]="Mob 29",', '[30]="Mob 30",', '[31]="Mob 31",', '[32]="Mob 32",',
    '[33]="Mob 33",', "}",
    # goldSpawns keep the rule of LD.spawns (every point that can show the creature, for the map)
    gold_gen.HEADS["goldSpawns"], "LD.goldSpawns = {", '[4]="36|30,0,0,3",', '[5]="1|7,9,0,1",',
    '[12]="36|2015,0,0,4",', '[13]="0|3040,0,0,9",', '[14]="0|3040,0,0,9",', '[15]="0|4025,0,0,6",',
    '[16]="0|4025,0,0,6",', '[18]="0|6015,0,0,4",', '[21]="0|9015,0,0,4",', '[22]="0|10015,0,0,4",',
    '[23]="0|11015,0,0,4",', '[24]="0|12015,0,0,4",', '[25]="0|13015,0,0,4",', '[26]="0|14015,0,0,4",',
    '[27]="0|15015,0,0,4",', '[28]="0|16015,0,0,4",', '[29]="0|17015,0,0,4",', '[30]="0|18015,0,0,4",',
    '[31]="0|19015,0,0,4",', '[32]="0|21015,0,0,4",', '[33]="0|21015,0,0,4",', "}",
    # the chance a corpse has any loot, below 1 only: 25 one row at 30 %; 26 at 50 %; 27 and 29 sure groups (none);
    # 28 the reference twice; 30 1 - 0.9 x 0.6 x 0.6 (the quest rows of groups 1 and 2 take 60 % of their rolls);
    # 31 coins from 0 to 9
    gold_gen.HEADS["goldLoot"], "LD.goldLoot = {", "[25]=.3,", "[26]=.5,", "[28]=.4375,", "[30]=.676,", "[31]=.9,", "}",
    # fishing: the zone (its skill, a reference with a group); the subzone's own table (no quest row, no event row) with
    # the zone's skill; the subzone with its own skill and the zone's table; a table without a skill; 1 to 2 copies at
    # 50 % (ev .75, chance .5); skill 0 counts as none; a table with nothing worth anything and one of a quest fish
    # only are written empty (the core takes them, the zone does not stand for them); a negative skill; a fish at
    # 0.05 % single; the seasonal reference at 10 % with its half-year row (not the daily one); a row with a reversed
    # event condition counts in full, as for creatures.
    # Not written: 103 (the zone covers it), 120 (a skill, no table), 130 (a dungeon), 140 (not in AreaTable)
    gold_gen.HEADS["goldFish"], "LD.goldFish = {", '[100]="0|150|r700:1",', '[101]="100|150|62:.5",',
    '[102]="100|300|r700:1",', '[110]="0||65:.75,c65:.5",', '[150]="0|200|62:1",', '[151]="150|200|62:1",',
    '[160]="0||",', '[170]="0|-70|62:1,66:.0005,r710:.1",', '[171]="170|-70|",', "}",
    # the items only fishing gives (10 is a creature's too: it stays in goldItems alone)
    gold_gen.HEADS["goldFishItems"], "LD.goldFishItems = {", '[60]="60:1:30:o:0",', '[61]="61:1:30:o:0",',
    '[62]="62:1:30:o:0",', '[65]="65:1:30:o:0",', '[66]="66:1:30:o:0",', "}",
    # veins by name: Copper Vein from 900 (two spawns, not 901 with one); 71 comes 1 to 2 at 44 % (ev .66, chance .44);
    # 72 needs a place: nothing; the gems of a group at 1 % each. Tin Vein without a spawn; Iron Deposit's tie: 906.
    # Not veins: 903 (a herb), 904 (max not above min), 905 (a fishing hole), 908 (no min)
    gold_gen.HEADS["goldMine"], "LD.goldMine = {", '["Copper Vein"]="2:4|10:1,60:1,70:1,71:.66,73:.01,74:.01,c71:.44",',
    '["Iron Deposit"]="2:4|70:1",', '["Tin Vein"]="1:2|75:1",', "}",
    # the items only veins give (10 is a creature's, 60 a fish: they stay where they were)
    gold_gen.HEADS["goldMineItems"], "LD.goldMineItems = {", '[70]="70:1:30:o:0",', '[71]="71:1:30:o:0",',
    '[73]="73:1:30:o:0",', '[74]="74:1:30:o:0",', '[75]="75:1:30:o:0",', "}",
    # the vein places by cell (by map, cx, cy) with their kinds (1 Copper, 2 Iron, 3 Tin): map 0 (-1,-1) guid 11;
    # (0,0) guids 1 and 2, one place filled by its pool; (1,0) guid 10 (max_limit 0: no kind); (2,2) guid 3. Map 1
    # (-5,-5) guid 16 (Copper or Tin); (-2,2) and (-2,4) guids 12 and 13 (pool 15 by template, .5 each); (0,-1)
    # guids 4 (.2 x .5) and 5 (.8 x .5): two places, .5 of a vein; (15,15) guids 14 and 15: one place, one vein at
    # a time. Not: herbs, spawnMask 0, a dungeon, 908
    gold_gen.HEADS["goldMineFill"], "LD.goldMineCell = 200", 'LD.goldMineKinds = {"Copper Vein","Iron Deposit","Tin Vein"}',
    "LD.goldMineFill = {", '["0:-1:-1"]="1:100|1:100",', '["0:0:0"]="1:100|1:100",', '["0:1:0"]="1:0",',
    '["0:2:2"]="1:100|1:100",', '["1:-5:-5"]="1:100|1:50,3:50",', '["1:-2:2"]="1:50|3:50",', '["1:-2:4"]="1:50|3:50",',
    '["1:0:-1"]="2:50|2:50",', '["1:15:15"]="1:100|1:100",', "}",
    ""])
check("gold: no coins 1 in max + 1 from 0, never with a minimum; a range of 32700 or more in steps of 256",
      [gold_gen.coins_miss(*v) for v in ((0, 9), (5, 9), (9, 9), (0, 0), (0, 70000))],
      [0.1, 0.0, 0.0, 1.0, 1 / 274])
gg = gold_gen.gold(gsnap_obj, GOLD_DATA.get, gold_override)
check("gold: sides of every faction template (Horde, Alliance; None for a player faction)",
      [gg.factions.sides(t) for t in (14, 11, 35, 7, 100, 1, 2)], ["hh", None, "ff", "nn", "hf", None, None])
check("gold: vendor copper per kill of creature 1 (coins apart), references and lumps included",
      round(gg.drops.value("creature", 1001, gg.sell), 6),
      round(1 * 25 + .2 * 5 + .2 * 6 + .001 * 2 + 1 * (.25 * 40 + .5 * 3)
            + .1 * (.2 * 9 + .2 * 400 + .2 * 300 + .2 * 1000 + .2 * 5000) + .0005 * 100, 6))
check("gold: event share", [gg.presence.event_share(e) for e in (2, 27, 99)], [0.0, 0.5, 0.0])
check("gold: disenchant bands", [gold_gen.band(v) for v in (4, 5, 15, 16, 36, 39, 40, 41, 65, 66, 80, 81)],
      [0, 15, 15, 20, 39, 39, 40, 45, 65, 80, 80, 0])
check("gold: disenchant fields: lump keys by quality, kind, binding and band; only armor and weapons of quality 2-4",
      [gold_gen.lump_key(gg.items[i]) for i in (17, 21, 22, 23, 24, 25, 10, 26)],
      ["q2a30", "q2w45", "q2A45", "q3a40", "q4a39", "q0o0", "q1o0", "q2a30"])
check("gold: numbers", [gold_gen.number(v) for v in (1, 0.2, 0.00012345, 1234.5678, 15.5, 2e-6)],
      ["1", ".2", ".0001234", "1235", "15.5", "2e-6"])
check("gold: warnings: a fishing area AreaTable lacks", gold_gen.warnings(gsnap_obj, GOLD_DATA.get, gold_override),
      ["gold: fishing area 140 is not in client.AreaTable; it is left out"])
check("gold: fishing: vendor copper per catch of the zone (its reference)",
      round(gg.fish_drops.value("fishing", 100, gg.sell), 6), round(.1 * 25 + .3 * 60 + .7 * 61, 6))
check("gold: mining: vendor copper per open of Copper Vein (the conditional row counts nothing)",
      round(gg.mine_drops.value("gameobject", 1900, gg.sell), 6), round(25 + 60 + 70 + .66 * 71 + .01 * 73 + .01 * 74, 6))
check("gold: mining: the veins by name, the most spawned template", sorted(
    (name, int(row["entry"])) for name, row in gg.vein_templates().items()),
    [("Copper Vein", 900), ("Iron Deposit", 906), ("Tin Vein", 902)])
check("gold: mining: veins count no row with a condition, creatures and fishing still do",
      (gg.mine_drops.plain, gg.drops.plain, gg.fish_drops.plain), (True, False, False))
check("gold: yearly events: the share of the year, only for a plain active-event condition of a yearly event",
      [gg.fish_drops.yearly(c) for c in (12, 13, 14, 15, 9)], [0.5, 0.0, 0.0, 0.0, 0.0])
check("gold: creatures never count an event row (their Drops have no yearly share)", gg.drops.yearly, None)
write(gold_override, '{"notOnForever": {"15": {"why": "test"}, "99": {"why": "gone"}}}\n')
gold_gen._CACHE.clear()
check("gold: warnings: an override item no creature drops",
      gold_gen.warnings(gsnap_obj, GOLD_DATA.get, gold_override),
      ["overrides/gold.json: notOnForever: item 99 drops nowhere any more; the entry is no longer needed",
       "gold: fishing area 140 is not in client.AreaTable; it is left out"])
write(gold_override, '{"notOnForever": {"15": {"why": "test"}}}\n')
# From here area 140 is a dungeon of AreaTable (left out the same way, without a warning: main stays at exit 0)
write_table(gold_snap, "client.AreaTable", ["ID", "ContinentID", "ParentAreaID"],
            GOLD_AREAS + [{"ID": 140, "ContinentID": 36, "ParentAreaID": 0}])
gsnap_obj = common.Snapshot(gold_snap)
gold_gen._CACHE.clear()
check("gold: warnings: none", gold_gen.warnings(gsnap_obj, GOLD_DATA.get, gold_override), [])
check("gold: area 140 in a dungeon: the same file", gold_gen.generate(gsnap_obj, GOLD_DATA.get, gold_override)["Gold.lua"],
      gfile)
gold_gen._CACHE.clear()
check("gold: the order in GENERATORS: after creatures and spawns, before locale and core",
      [G.GENERATORS.index(m) < G.GENERATORS.index(gold_gen) for m in (creatures_gen, spawns_gen)]
      + [G.GENERATORS.index(gold_gen) < G.GENERATORS.index(m) for m in (locale_gen, core)], [True] * 4)
ok("gold: reads the client table FactionTemplate (export.py fetches it)",
   "client.FactionTemplate" in gold_gen.TABLES and "FactionTemplate" in export.CLIENT_TABLES)
ok("gold: reads the client table AreaTable (export.py fetches it, keeping ID, ContinentID and ParentAreaID)",
   "client.AreaTable" in gold_gen.TABLES and "AreaTable" in export.CLIENT_TABLES
   and export.CLIENT_KEEP["AreaTable"] == ["ID", "ContinentID", "ParentAreaID"])
ok("gold: every snapshot table it reads is exported",
   all(t in export.WORLD_TABLES for t in gold_gen.TABLES if "." not in t))

# through main: written, then the same bytes again
gold_data = os.path.join(gtmp, "data")
os.makedirs(gold_data)
for name, body in GOLD_DATA.items():
    write(os.path.join(gold_data, name), body)
REPO_GOLD_OVERRIDES = gold_gen.OVERRIDES
gold_gen.OVERRIDES = gold_override
gold_gen._CACHE.clear()
result, out_text = quiet(G.main, ["--db", gold_snap, "--data", gold_data, "--only", "gold"])
check("main: gold on the fixture", (result, common.read(gold_data, "Gold.lua")), (0, gfile))
gold_gen._CACHE.clear()
result, out_text = quiet(G.main, ["--db", gold_snap, "--data", gold_data, "--only", "gold", "--check"])
check("main: gold a second time: the same bytes", (result, "0 of 1 files differ" in out_text), (0, True))
os.remove(os.path.join(gold_snap, "client.FactionTemplate.tsv"))
gold_gen._CACHE.clear()
result, out_text = quiet(G.main, ["--db", gold_snap, "--data", gold_data, "--only", "gold"])
check("main: gold without client.FactionTemplate is exit 2",
      (result, "no table client.FactionTemplate" in out_text), (2, True))
# A reference that creatures and fishing both roll and that their rules read differently (a yearly event row):
# goldRefs keeps the creatures' text, with a warning
write_table(gold_snap, "client.FactionTemplate", FT_COLUMNS, GOLD_FACTIONS)
write_table(gold_snap, "world.reference_loot_template", LOOT_ROWS,
            GOLD_REFS + GOLD_FISH_REFS + [lrow(501, 47, "10", condition=12)])
write_table(gold_snap, "world.fishing_loot_template", LOOT_ROWS, GOLD_FISH_LOOT + [lrow(172, 0, "100", ref=501)])
write_table(gold_snap, "client.AreaTable", ["ID", "ContinentID", "ParentAreaID"],
            GOLD_AREAS + [{"ID": 140, "ContinentID": 36, "ParentAreaID": 0},
                          {"ID": 172, "ContinentID": 0, "ParentAreaID": 0}])
gsnap_obj = common.Snapshot(gold_snap)
gold_gen._CACHE.clear()
shared = gold_gen.generate(gsnap_obj, GOLD_DATA.get, gold_override)["Gold.lua"]
check("gold: a reference both read differently: the creatures' text stays", '[501]="28:.5",' in shared.split("\n"), True)
check("gold: ... the fishing area rolls it", '[172]="0||r501:1",' in shared.split("\n"), True)
check("gold: ... with a warning", gold_gen.warnings(gsnap_obj, GOLD_DATA.get, gold_override),
      ["gold: reference 501 is rolled by creatures and fishing and differs by their rules; goldRefs keeps the "
       "creatures'"])
gold_gen.OVERRIDES = REPO_GOLD_OVERRIDES
gold_gen._CACHE.clear()
shutil.rmtree(gtmp)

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
for name in sorted(extract.SPECS) + extract.HAND_KEPT:
    ok("extract: %s is a file in overrides/ (a generator reads it)" % name,
       os.path.exists(os.path.join(HERE, "overrides", name)))
for name in sorted(os.listdir(os.path.join(HERE, "overrides"))):
    if name.endswith(".json"):
        ok("overrides/%s: named in extract.SPECS or HAND_KEPT" % name,
           name in extract.SPECS or name in extract.HAND_KEPT)

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
