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

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "overrides"))
sys.dont_write_bytecode = True
import export  # noqa: E402
import extract  # noqa: E402
import generate as G  # noqa: E402
from gen import common, core, luaread  # noqa: E402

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
check("generate: generator_for", (G.generator_for("Core.lua"), G.generator_for("Items.lua")), ("core", None))

argv = ["--db", FIXTURE, "--out", out]
result, text = quiet(G.main, argv + ["--check"])
check("--check: a new file differs", result, 1)
ok("--check: names it", "Core.lua (core)" in text)
check("--check: writes nothing", os.path.exists(os.path.join(out, "Core.lua")), False)
result, text = quiet(G.main, argv + ["--only", "core"])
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
result, text = quiet(G.main, argv + ["--only", "nope"])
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
