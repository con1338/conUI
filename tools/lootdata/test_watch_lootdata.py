#!/usr/bin/env python3
"""Offline tests of the classic-db watcher (tools/lootdata/watch_lootdata.py)
and the shared issue functions (tools/ci/gh_issues.py): no network.

  python3 tools/lootdata/test_watch_lootdata.py

A small git repository in a temporary folder stands in for classic-db
(fetched over file://), a small data folder holds Core.lua with LD.commit,
and a stand-in for GitHub's API answers the issue requests. The build of the
new commit is replaced by a function that returns a generate.py --check
output.

Licensed Apache-2.0 like the rest of conUI.
"""
import contextlib
import http.server
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import watch_lootdata as L  # noqa: E402
import gh_issues  # noqa: E402  (tools/ci, on the path through watch_lootdata)
import watch_versions as W  # noqa: E402

failures = 0
count = 0
ZW = "​"


def check(name, got, want):
    global failures, count
    count += 1
    if got != want:
        failures += 1
        print("FAIL %s\n  got:  %r\n  want: %r" % (name, got, want))


def ok(name, cond):
    check(name, bool(cond), True)


def raises(name, exc_type, fn, *args):
    try:
        fn(*args)
    except exc_type as exc:
        check(name, True, True)
        return str(exc)
    check(name, "no %s" % exc_type.__name__, exc_type.__name__)
    return None


# ----------------------------------------------------------------------
# What we read
# ----------------------------------------------------------------------
ours = L.read_tables()
ok("read tables: creature_loot_template", "creature_loot_template" in ours)
ok("read tables: creature", "creature" in ours)
ok("read tables: no locale or client table", not any("." in t for t in ours))
ok("read tables: skinning_loot_template is not read", "skinning_loot_template" not in ours)
ok("read tables: db_version is not read", "db_version" not in ours)

A = "a" * 40
B = "b" * 40
C = "c" * 40
check("is_new: the same commit", L.is_new(A, A), False)
check("is_new: the same commit, other case and spaces", L.is_new(A, " " + A.upper() + "\n"), False)
check("is_new: another commit", L.is_new(A, B), True)

# ----------------------------------------------------------------------
# Subprocesses get no secrets (M1)
# ----------------------------------------------------------------------
saved_env = dict(os.environ)
os.environ.update({"GITHUB_TOKEN": "ghs_secret", "GH_TOKEN": "x", "ACTIONS_RUNTIME_TOKEN": "y",
                   "ACTIONS_ID_TOKEN_REQUEST_URL": "z", "GITHUB_STEP_SUMMARY": "/tmp/s", "MY_SECRET": "w",
                   "DB_PASSWORD": "v", "LOOTDATA_CLIENT_CSV": "/csv"})
env = L.safe_env({"EXTRA": "1"})
check("safe_env: no token, GITHUB_*, ACTIONS_* or secrets",
      sorted(k for k in env if k in os.environ and k not in saved_env), ["LOOTDATA_CLIENT_CSV"])
check("safe_env: keeps PATH and the extra", (env.get("PATH") == os.environ.get("PATH"), env["EXTRA"]), (True, "1"))
code, out = L.run([sys.executable, "-c", "import os; print(os.environ.get('GITHUB_TOKEN'), "
                   "os.environ.get('ACTIONS_RUNTIME_TOKEN'))"])
check("run: the subprocess sees no token", out.strip(), "None None")
os.environ.clear()
os.environ.update(saved_env)

# ----------------------------------------------------------------------
# build_db.sh's private server may not touch files (M1): a static check of
# the script, since the tests run no MariaDB
# ----------------------------------------------------------------------
with open(os.path.join(HERE, "build_db.sh"), encoding="utf-8") as fh:
    build_sh = fh.read()
server_cmd = re.search(r"^\s*mariadbd --no-defaults (?:.*\\\n)*.*&\s*$", build_sh, re.M)
client_cmd = re.search(r"^\s*CLIENT=\((mariadb [^)]*)\)\s*$", build_sh, re.M)
ok("build_db.sh: the mariadbd command is there", server_cmd)
ok("build_db.sh: the private server's client command is there", client_cmd)
server_text = server_cmd.group(0) if server_cmd else ""
priv = re.search(r'--secure-file-priv="?\$WORK/(\w+)"?', server_text)
ok("build_db.sh: mariadbd has --secure-file-priv on a folder of its own under $WORK", priv)
ok("build_db.sh: that folder is made empty before the server starts",
   priv and re.search(r'mkdir -m 700 "\$WORK/%s"' % priv.group(1), build_sh[:server_cmd.start()]))
ok("build_db.sh: mariadbd has --local-infile=0", re.search(r"(^|\s)--local-infile=0(\s|$)", server_text))
ok("build_db.sh: the client has --local-infile=0",
   client_cmd and "--local-infile=0" in client_cmd.group(1).split())

# ----------------------------------------------------------------------
# SQL
# ----------------------------------------------------------------------
SQL = """
-- UPDATE `quest_template` SET x=1;  (a comment, no table)
/* DELETE FROM npc_vendor WHERE 1; */
UPDATE `creature_template` SET `Name`='Don''t UPDATE `item_template` here' WHERE `Entry`=1;
update creature set position_x = 1 where guid = 2;
INSERT INTO `creature_loot_template` (entry, item) VALUES (1, 2);
INSERT IGNORE INTO creature_loot_template VALUES (3, 4);
INSERT gameobject VALUES (5);
INSERT INTO npc_vendor VALUES (1, 2) ON DUPLICATE KEY UPDATE maxcount = 3;
REPLACE INTO `npc_vendor` VALUES (1, 2);
DELETE FROM `skinning_loot_template` WHERE entry = 5;
UPDATE creature_template SET Name = REPLACE(Name, 'a', 'b') WHERE Entry = 7;
ALTER TABLE db_version CHANGE COLUMN required_z2835_01_a required_z2836_01_first bit;
ALTER TABLE db_version CHANGE COLUMN required_z2836_01_first required_z2839_01_mangos_immunity bit;
TRUNCATE TABLE `game_event_time`;
CREATE TABLE IF NOT EXISTS `spawn_group_formation` (id int);
DROP TABLE IF EXISTS creature_spawn_data_template;
RENAME TABLE old_table TO `conditions`;
# INSERT INTO gameobject_template VALUES (1);
"""
touched = L.touched_tables(SQL)
check("touched: tables and statements", dict(touched), {
    "creature_template": 2, "creature": 1, "creature_loot_template": 2, "gameobject": 1, "npc_vendor": 2,
    "skinning_loot_template": 1, "db_version": 2, "game_event_time": 1, "spawn_group_formation": 1,
    "creature_spawn_data_template": 1, "old_table": 1, "conditions": 1})
check("touched: REPLACE() in a SET is no table", touched.get("name"), None)
check("touched: ON DUPLICATE KEY UPDATE <column> is no table", touched.get("maxcount"), None)
check("required core update: the last one", L.required_core(SQL), "z2839_01_mangos_immunity")
check("required core update: none", L.required_core("UPDATE creature SET x=1;"), None)

mine, other = L.tables_report({"a.sql": SQL, "b.sql": "UPDATE creature SET x=1;"}, ours)
check("report: our tables with statements and files", mine, {
    "creature_template": (2, 1), "creature": (2, 2), "creature_loot_template": (2, 1), "gameobject": (1, 1),
    "npc_vendor": (2, 1), "spawn_group_formation": (1, 1), "conditions": (1, 1)})
check("report: the others", sorted(other), ["creature_spawn_data_template", "db_version", "game_event_time",
                                            "old_table", "skinning_loot_template"])

# ----------------------------------------------------------------------
# git diff --name-status
# ----------------------------------------------------------------------
files, sources = L.classify("\n".join([
    "A\tUpdates/0003_new.sql",
    "A\tUpdates/Instances/031_new_raid.sql",
    "M\tUpdates/Instances/030_alterac_valley.sql",
    "M\tUpdates/0001_old.sql",
    "D\tUpdates/0002_gone.sql",
    "R100\tUpdates/0004_a.sql\tUpdates/0004_b.sql",
    "R087\tUpdates/0005_a.sql\tUpdates/0005_b.sql",
    "R100\tdev/0006_x.sql\tUpdates/0006_x.sql",
    "R100\tUpdates/0008_y.sql\tdev/0008_y.sql",
    "A\tUpdates/README.md",
    "A\tUpdates/readme.sql",
    "A\tUpdates/sub/0007_deeper.sql",
    "M\tlocales/German/locales_item.sql",
    "A\tlocales/Chinese/locales_quest.sql",
    "M\tlocales/OtherLocales_cmangos_fixes.sql",
    "M\tlocales/Russian/locales_item.sql",
    "A\tFull_DB/ClassicDB_1_12_1_z2900.sql.gz",
    "D\tFull_DB/ClassicDB_1_12_1_z2815.sql.gz",
]))
check("classify: Updates", files["Updates"], {
    "added": ["Updates/0003_new.sql", "Updates/0006_x.sql"],
    "renamed": [("Updates/0004_a.sql", "Updates/0004_b.sql", 100), ("Updates/0005_a.sql", "Updates/0005_b.sql", 87)],
    "changed": ["Updates/0001_old.sql"], "removed": ["Updates/0002_gone.sql", "Updates/0008_y.sql"]})
check("classify: Instances", files["Updates/Instances"], {
    "added": ["Updates/Instances/031_new_raid.sql"], "renamed": [],
    "changed": ["Updates/Instances/030_alterac_valley.sql"], "removed": []})
check("classify: the other sources (not Russian, not Chinese since format 2)", sources, [
    ("M", "locales/German/locales_item.sql"),
    ("M", "locales/OtherLocales_cmangos_fixes.sql"), ("A", "Full_DB/ClassicDB_1_12_1_z2900.sql.gz"),
    ("D", "Full_DB/ClassicDB_1_12_1_z2815.sql.gz")])
check("update_dir: only [0-9]*.sql", [L.update_dir(p) for p in (
    "Updates/0001_a.sql", "Updates/readme.sql", "Updates/Instances/030_av.sql", "Updates/sub/0001.sql",
    "Updates/0001_a.txt")], ["Updates", None, "Updates/Instances", None, None])

# ----------------------------------------------------------------------
# generate.py --check output
# ----------------------------------------------------------------------
CHECK = """classic-db be949c5: 3 of 16 files differ.
  Core.lua (core): +4 -4 lines
    …
  Items.lua (items): +1 -1 lines, only the first line
  Locale/deDE.lua (locale): +4 -3 lines
WARNING: overrides/version.json: set for ec4f596, the snapshot is be949c5
An input no longer fits the snapshot; see tools/lootdata/README.md.
"""
parsed = L.parse_check(CHECK)
check("check: total", parsed["total"], (3, 16))
check("check: files", parsed["files"], {"Core.lua": (4, 4, False), "Items.lua": (1, 1, True),
                                        "Locale/deDE.lua": (4, 3, False)})
check("check: warnings", parsed["warnings"], ["overrides/version.json: set for ec4f596, the snapshot is be949c5"])
check("check: nothing", L.parse_check("classic-db be949c5: 0 of 16 files differ.\n")["files"], {})

# build_and_check: generate.py's exit 1 (a difference) is no error, 2 is.
saved_run = L.run
for gen_code, want in ((0, "check"), (1, "check"), (2, "error")):
    calls = []

    def fake_run(cmd, timeout=1800, _code=gen_code):
        calls.append(os.path.basename(cmd[1] if cmd[0] == "bash" else cmd[2]))
        return (0, "built") if cmd[0] == "bash" else (_code, CHECK)
    L.run = fake_run
    result = L.build_and_check("/x", "/y")
    check("build_and_check: generate exit %d -> %s" % (gen_code, want), (sorted(result)[0], calls),
          ("check" if want == "check" else "error", ["build_db.sh", "generate.py"]))
L.run = lambda cmd, timeout=1800: (2, "error: x.sql failed") if cmd[0] == "bash" else (0, "")
check("build_and_check: a failed build", "error: x.sql failed" in L.build_and_check("/x", "/y").get("error", ""), True)
L.run = saved_run

# ----------------------------------------------------------------------
# Text from classic-db in the issue (M3)
# ----------------------------------------------------------------------
NASTY = "Fix #12 and cmangos/issues#3456, thanks @octocat <b>x</b> `y` a|b GH-7"
cleaned = L.clean(NASTY, 200)
check("defang: no mention, no references, HTML as text, Markdown escaped", cleaned,
      "Fix #%s12 and cmangos/issues#%s3456, thanks @%soctocat &lt;b&gt;x&lt;/b&gt; \\`y\\` a\\|b GH-%s7"
      % (ZW, ZW, ZW, ZW))
check("defang: twice is the same as once for mentions", gh_issues.neutralize(cleaned), cleaned)
check("code: for inside backticks", L.code("x`y|z @me #3"), "x'y\\|z @%sme #%s3" % (ZW, ZW))
check("defang: cut", L.clean("x" * 100, 10), "x" * 9 + "…")

# ----------------------------------------------------------------------
# Issues: one per LD.commit (L4)
# ----------------------------------------------------------------------


def issue(number, state, base, head):
    return {"number": number, "state": state, "body": "text\n" + gh_issues.marker(L.MARKER, "%s..%s" % (base, head))}


check("plan: no issue", L.plan_issues([], A, B, True), [("create", None)])
check("plan: not new, no issue", L.plan_issues([], A, A, False), [])
i1 = issue(1, "open", A, B)
check("plan: open, same head -> nothing", L.plan_issues([i1], A, B, True), [("none", i1)])
check("plan: open, same head in upper case", L.plan_issues([i1], A.upper(), B.upper(), True), [("none", i1)])
check("plan: open, newer head -> update", L.plan_issues([i1], A, C, True), [("update", i1)])
i2 = issue(2, "closed", A, B)
check("plan: closed, same head -> nothing", L.plan_issues([i2], A, B, True), [("none", i2)])
check("plan: closed, newer head -> its text quietly, no new issue", L.plan_issues([i2], A, C, True),
      [("update_closed", i2)])
i3 = issue(3, "open", C, B)
check("plan: an open issue of an older LD.commit is closed", L.plan_issues([i3], A, B, True),
      [("close", i3), ("create", None)])
check("plan: closed also when HEAD is LD.commit", L.plan_issues([i3], A, A, False), [("close", i3)])
# The real case of issue #60: it names 0be6987..35b4933 (opened before con-7). With LD.commit 9f8848e (Core.lua
# since con-7), which was HEAD when con-7 was built and is newer than 35b4933, it is closed and nothing is created.
OBE6987, H35B4933 = "0be6987cc739e9e02d3c8558f8ba30d4c9fd8353", "35b4933e299f30c854d357c87782154b37070019"
H9F8848E = "9f8848e66d1abe778e21a3d2c190156613cdf63b"
i60 = issue(60, "open", OBE6987, H35B4933)
# Tied to the repository: Core.lua must name 9f8848e (the next update moves this test along with LD.commit).
check("plan: issue #60: the repository's LD.commit is 9f8848e",
      L.data_commit(os.path.join(HERE, "..", "..", "EldoUI_LootData")), H9F8848E)
check("plan: issue #60 of 0be6987 is closed once LD.commit is 9f8848e",
      L.plan_issues([i60], H9F8848E, H9F8848E, L.is_new(H9F8848E, H9F8848E)), [("close", i60)])
check("plan: issue #60, the close comment names the new LD.commit", "`9f8848e`" in L.close_comment(H9F8848E), True)
check("plan: a closed issue of an older LD.commit stays", L.plan_issues([issue(4, "closed", C, B)], A, B, True),
      [("create", None)])
i5 = issue(5, "open", A, C)
check("plan: the open one wins over a closed one", L.plan_issues([i2, i5], A, B, True), [("update", i5)])
i6, i7 = issue(6, "closed", A, B), issue(7, "closed", A, C)
check("plan: of two closed ones the newest", L.plan_issues([i6, i7], A, A.replace("a", "d"), True),
      [("update_closed", i7)])
check("plan: an issue without marker", L.plan_issues([{"number": 8, "state": "open", "body": "x"}], A, B, True),
      [("create", None)])

# ----------------------------------------------------------------------
# A stand-in classic-db and data folder
# ----------------------------------------------------------------------
tmp = tempfile.mkdtemp(prefix="test-watch-lootdata.")
remote = os.path.join(tmp, "classic-db")
data = os.path.join(tmp, "data")
os.makedirs(data)
genv = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid", GIT_COMMITTER_NAME="t",
            GIT_COMMITTER_EMAIL="t@example.invalid")


def sh(*args, date=None):
    e = dict(genv)
    if date:
        e["GIT_AUTHOR_DATE"] = e["GIT_COMMITTER_DATE"] = date
    return subprocess.run(["git", "-c", "commit.gpgsign=false"] + list(args), cwd=remote, env=e, check=True,
                          capture_output=True, text=True).stdout.strip()


def put(path, text):
    full = os.path.join(remote, path)
    os.makedirs(os.path.dirname(full), exist_ok=True)
    with open(full, "w", encoding="utf-8") as fh:
        fh.write(text)


def commit(message, date):
    sh("add", "-A")
    sh("commit", "-q", "--allow-empty", "-m", message, date=date)
    return sh("rev-parse", "HEAD")


def set_data(sha):
    with open(os.path.join(data, "Core.lua"), "w", encoding="utf-8") as fh:
        fh.write('local LD = EldoUI_LootData\nLD.version = "1.8.0"\nLD.commit = "%s"\nLD.build = "x"\n' % sha)


LOOT = ("INSERT INTO `creature_loot_template` (entry, item, chance) VALUES\n"
        "(1, 100, 5),\n(1, 101, %d),\n(1, 102, 5);\n")
os.makedirs(remote)
sh("init", "-q", "-b", "master")
sh("config", "uploadpack.allowAnySHA1InWant", "true")
put("InstallFullDB.sh", "#!/bin/sh\n")
put("Full_DB/ClassicDB_z1.sql.gz", "dump\n")
put("locales/German/locales_item.sql", "x\n")
put("Updates/0001_loot.sql", LOOT % 5)
put("Updates/0002_gone.sql", "UPDATE `gameobject_template` SET size = 2 WHERE entry = 1;\n")
put("Updates/0003_order.sql", "UPDATE `quest_template` SET MinLevel = 1 WHERE entry = 1;\n")
put("Updates/Instances/030_av.sql", "UPDATE creature SET x = 1;\n")
first = commit("[0000] first", "2026-09-20T10:00:00Z")
put("README.md", "base\n")
base = commit("[0001] base", "2026-09-22T10:00:00Z")
put("Updates/0001_loot.sql", LOOT % 7)                       # a changed line in the middle of an INSERT
os.remove(os.path.join(remote, "Updates/0002_gone.sql"))     # a removed file
os.rename(os.path.join(remote, "Updates/0003_order.sql"), os.path.join(remote, "Updates/9997_0003_order.sql"))
put("Updates/0004_new.sql", "DELETE FROM `skinning_loot_template` WHERE entry = 2;\n")
put("Updates/Instances/031_zg.sql", "UPDATE `creature_template` SET MinLevel = 60 WHERE Entry = 1;\n")
put("locales/German/locales_item.sql", "y\n")                # a locale change
put("Full_DB/ClassicDB_z2.sql.gz", "dump 2\n")               # a new dump
head = commit("[0002] Fix #12, thanks @octocat <b>", "2026-12-04T10:00:00Z")
url = "file://" + remote
set_data(base)

built = []


def fake_build(checkout, snap):
    built.append(subprocess.run(["git", "rev-parse", "HEAD"], cwd=checkout, capture_output=True,
                                text=True).stdout.strip())
    return {"check": L.parse_check(CHECK), "code": 1}


L.build_and_check = fake_build
summary_file = os.path.join(tmp, "step-summary.md")


def run(*args, work=None):
    argv = ["--remote", url, "--data", data] + list(args)
    if work:
        argv += ["--work", work]
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = L.main(argv)
    return code, out.getvalue()


os.environ["GITHUB_STEP_SUMMARY"] = summary_file
for key in ("GITHUB_TOKEN", "GITHUB_REPOSITORY", "GITHUB_OUTPUT"):
    os.environ.pop(key, None)

# The same commit: nothing new.
set_data(head)
code, out = run()
check("same commit: exit code", code, 0)
ok("same commit: nothing new", "Nichts Neues" in out)
ok("same commit: no issue text", "# classic-db" not in out)
with open(summary_file, encoding="utf-8") as fh:
    ok("job summary: written", "### classic-db-Wächter" in fh.read())
set_data(base)

# A newer HEAD: the dry run prints the issue text.
work = os.path.join(tmp, "work")
code, out = run("--build", work=work)
check("dry run: exit code", code, 0)
title = "classic-db: neuer Stand %s (2026-12-04), Loot-Daten bei %s (2026-09-22)" % (head[:7], base[:7])
ok("dry run: title with both commits and dates", "# " + title in out)
ok("dry run: one commit newer, the range", "HEAD ist 1 Commits neuer" in out
   and "/compare/%s...%s" % (base[:7], head[:7]) in out)
ok("dry run: the subject defanged", "Fix #%s12, thanks @%soctocat &lt;b&gt;" % (ZW, ZW) in out)
ok("dry run: no raw mention anywhere", "@octocat" not in out)
ok("dry run: Updates/ counts", "| `Updates/` | 1 | 1 | 1 | 1 |" in out)
ok("dry run: Instances counts", "| `Updates/Instances/` | 1 | 0 | 0 | 0 |" in out)
ok("dry run: the rename changes the load order", "**Ladereihenfolge geändert**: `0003_order.sql` → "
   "`9997_0003_order.sql`" in out)
ok("dry run: a changed loot line in the middle of an INSERT", "| `creature_loot_template` | 1 | 1 |" in out)
ok("dry run: the removed file read as it was", "| `gameobject_template` | 1 | 1 |" in out)
ok("dry run: the renamed file read", "| `quest_template` | 1 | 1 |" in out)
ok("dry run: the new instance file", "| `creature_template` | 1 | 1 |" in out)
ok("dry run: other tables only counted", "Andere Tabellen (lesen wir nicht): `skinning_loot_template` (1)" in out)
ok("dry run: skinning is not among ours", "| `skinning_loot_template`" not in out)
ok("dry run: the locale change", "| `locales/German/locales_item.sql` | geändert |" in out)
ok("dry run: the new dump", "| `Full_DB/ClassicDB_z2.sql.gz` | neu |" in out)
ok("dry run: the unchanged instance file is not read", "| `creature` |" not in out)
ok("dry run: the build of the new commit", built and built[-1] == head)
ok("dry run: changed lines per file", "| `Core.lua` | 4 | 4 |" in out and "| `Locale/deDE.lua` | 4 | 3 |" in out)
ok("dry run: header-only files apart", "Nur die erste Zeile: `Items.lua`" in out)
ok("dry run: the generator's warning", "overrides/version.json: set for ec4f596" in out)
ok("dry run: the marker", "<!-- lootdata-watch:%s..%s -->" % (base, head) in out)
ok("dry run: points to the update guide", "„So geht das nächste Update“" in out and "Offene Punkte" not in out)
ok("dry run: names only the warning a new commit always gives", "beim Wechsel erwartet: `overrides/version.json`" in out
   and "snapshotCount" not in out)

# A report without our tables: "keine erkannt", not "nothing changes".
report = {"base": base, "head": head, "info": {base: ("2026-09-22", "a"), head: ("2026-12-04", "b")},
          "relation": ("ahead", 1), "files": {d: {"added": [], "renamed": [], "changed": [], "removed": []}
                                              for d in L.UPDATE_DIRS},
          "sources": [], "ours": {}, "other": {}, "required": None}
ok("render: no table found", "Keine erkannt." in L.render(report)[1])
# A huge report stays under GitHub's limit, with the marker.
big = dict(report, ours={"t%04d_%s" % (i, "x" * 60): (i, 1) for i in range(3000)},
           other={"o%04d_%s" % (i, "y" * 60): (i, 1) for i in range(3000)},
           build={"check": {"total": (3000, 3000), "warnings": ["w" * 200] * 3000,
                            "files": {"F%04d.lua" % i: (1, 1, False) for i in range(3000)}}})
_t, big_body = L.render(big)
ok("render: a huge report fits (%d)" % len(big_body), len(big_body) <= L.BODY_LIMIT)
ok("render: shortened lists", "weitere" in big_body)
ok("render: the marker survives", big_body.rstrip().endswith("-->"))
huge = dict(report, build={"error": "e" * 200000}, sources=[("A", "s" * 400)] * 5)
_t, huge_body = L.render(huge)
ok("render: even a huge build error fits", len(huge_body) <= L.BODY_LIMIT and huge_body.rstrip().endswith("-->"))

# A failed build: in the text, and the run is red.
L.build_and_check = lambda checkout, snap: {"error": "build_db.sh, exit code 2:\nerror: x.sql failed"}
code, out = run("--build", work=work)
check("failed build: exit code", code, 1)
ok("failed build: in the issue text", "Gescheitert:" in out and "error: x.sql failed" in out)
L.build_and_check = fake_build

code, out = run(work=work)
check("no build: exit code", code, 0)
ok("no build: no build section", "Neubau" not in out)

# Ancestry (L1): an older HEAD of the same day, and a diverged one.
sh("checkout", "-q", "-b", "sameday", base)
child = commit("[0001b] same day", "2026-09-22T12:00:00Z")
set_data(child)
sh("symbolic-ref", "HEAD", "refs/heads/master")
sh("update-ref", "refs/heads/older", base)
sh("symbolic-ref", "HEAD", "refs/heads/older")
code, out = run(work=os.path.join(tmp, "w-older"))
check("older head of the same day: exit code", code, 1)
ok("older head of the same day: named", "is older than LD.commit" in out and "1 commits behind" in out)
sh("checkout", "-q", "-b", "other", first)
put("Updates/0005_other.sql", "UPDATE creature SET x = 2;\n")
other_head = commit("[0002x] rewritten", "2026-12-05T10:00:00Z")
sh("checkout", "-q", "master")
sh("symbolic-ref", "HEAD", "refs/heads/other")
set_data(base)
code, out = run(work=os.path.join(tmp, "w-diverged"))
check("diverged: exit code", code, 0)
ok("diverged: said plainly", "**Auseinandergelaufen:**" in out and "ist auseinandergelaufen" in out)
sh("symbolic-ref", "HEAD", "refs/heads/master")
check("relation: diverged", L.relation(os.path.join(tmp, "w-diverged", "classic-db"), base, other_head)[0], "diverged")

# classic-db not reachable.
with contextlib.redirect_stdout(io.StringIO()) as missing:
    code = L.main(["--remote", "file://" + os.path.join(tmp, "missing"), "--data", data])
check("no remote: exit code", code, 1)
ok("no remote: named", "git ls-remote" in missing.getvalue())

# --report and read_report
report_file = os.path.join(tmp, "report", "report.json")
code, out = run("--report", report_file, work=work)
check("report: exit code", code, 0)
saved = L.read_report(report_file)
check("report: the fields", (saved["base"], saved["head"], saved["new"], saved["title"]), (base, head, True, title))
ok("report: the text as .md too", os.path.exists(os.path.join(tmp, "report", "report.md")))


def bad_report(name, change):
    path = os.path.join(tmp, "bad.json")
    with open(path, "w", encoding="utf-8") as fh:
        json.dump(change(dict(saved)), fh)
    raises("read_report: %s" % name, ValueError, L.read_report, path)


bad_report("not format 1", lambda d: dict(d, format=2))
bad_report("base not a commit", lambda d: dict(d, base="ec4f596; rm -rf /"))
bad_report("new without a body", lambda d: dict(d, body=None))
bad_report("a body without the marker", lambda d: dict(d, body="hello"))
bad_report("a body too long", lambda d: dict(d, body=d["body"] + "x" * 70000))

# --from-report without --issues: prints, touches no GitHub.
code, out = run("--from-report", report_file)
check("from report, dry: exit code", code, 0)
ok("from report, dry: the text", "# " + title in out and "Trockenlauf" in out)
with contextlib.redirect_stderr(io.StringIO()):
    raises("--issues without --from-report", SystemExit, L.main, ["--issues", "--data", data])


# ----------------------------------------------------------------------
# Issues through a stand-in for GitHub
# ----------------------------------------------------------------------
class Stand(http.server.BaseHTTPRequestHandler):
    issues = []
    created = []
    patched = []
    comments = []
    create_status = 201
    patch_status = 200

    def log_message(self, *_):
        pass

    def answer(self, status, payload):
        body = json.dumps(payload).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def read(self):
        return json.loads(self.rfile.read(int(self.headers["Content-Length"])))

    def do_GET(self):
        if self.path.startswith("/repos/me/fork/issues?labels=%s&state=all" % L.LABEL):
            page = int(self.path.rsplit("page=", 1)[1])
            return self.answer(200, Stand.issues[(page - 1) * 100:page * 100])
        self.answer(404, {})

    def do_POST(self):
        body = self.read()
        if self.path == "/repos/me/fork/labels":
            return self.answer(422, {"message": "already_exists"})
        if self.path == "/repos/me/fork/issues":
            if Stand.create_status != 201:
                return self.answer(Stand.create_status, {"html_url": "https://example.invalid/x"})
            number = max([i["number"] for i in Stand.issues] + [0]) + 1
            Stand.created.append(body)
            Stand.issues.insert(0, {"number": number, "state": "open", "body": body["body"],
                                    "title": body["title"], "labels": body["labels"]})
            return self.answer(201, {"html_url": "https://example.invalid/issues/%d" % number})
        if self.path.endswith("/comments"):
            Stand.comments.append((int(self.path.split("/")[-2]), body["body"]))
            return self.answer(201, {})
        self.answer(404, {})

    def do_PATCH(self):
        body = self.read()
        number = int(self.path.rsplit("/", 1)[1])
        if Stand.patch_status != 200:
            return self.answer(Stand.patch_status, {"message": "nope"})
        for item in Stand.issues:
            if item["number"] == number:
                item.update(body)
                Stand.patched.append((number, body))
                return self.answer(200, {"html_url": "https://example.invalid/issues/%d" % number})
        self.answer(404, {})


os.environ["no_proxy"] = os.environ["NO_PROXY"] = "127.0.0.1,localhost"
server = http.server.HTTPServer(("127.0.0.1", 0), Stand)
threading.Thread(target=server.serve_forever, daemon=True).start()
W.API = "http://127.0.0.1:%d" % server.server_port
os.environ.update({"GITHUB_TOKEN": "test-token", "GITHUB_REPOSITORY": "me/fork"})

# gh_issues itself: pages, pull requests, status codes.
Stand.issues = [{"number": 1000 + i, "state": "closed", "body": "x"} for i in range(150)]
Stand.issues.append({"number": 2000, "state": "open", "body": "pr", "pull_request": {}})
check("gh_issues: every page, no pull requests", len(gh_issues.list_issues("me/fork", "t", L.LABEL)), 150)
Stand.issues = []
Stand.create_status = 200
raises("gh_issues: create needs 201, not any 2xx", RuntimeError, gh_issues.create_issue, "me/fork", "t", "x", "y",
       L.LABEL)
Stand.create_status = 201
Stand.issues = [{"number": 9, "state": "open", "body": "x"}]
Stand.patch_status = 500
raises("gh_issues: a failed update is an error", RuntimeError, gh_issues.update_issue, "me/fork", "t", 9, "x", "y")
raises("gh_issues: a failed close is an error", RuntimeError, gh_issues.close_issue, "me/fork", "t", 9, "c")
Stand.patch_status = 404
raises("gh_issues: an update of a missing issue is an error", RuntimeError, gh_issues.update_issue, "me/fork",
       "t", 10, "x", "y")
Stand.patch_status = 200
Stand.issues, Stand.comments, Stand.patched = [], [], []

# --status: what the jobs need to know.
output_file = os.path.join(tmp, "github-output")


def status():
    open(output_file, "w").close()
    os.environ["GITHUB_OUTPUT"] = output_file
    code, out = run("--status")
    os.environ.pop("GITHUB_OUTPUT")
    with open(output_file, encoding="utf-8") as fh:
        return code, dict(line.strip().split("=", 1) for line in fh if "=" in line)


check("status: new head, no issue", status(), (0, {"new": "true", "build": "true", "todo": "true"}))

# The issue job.
code, out = run("--issues", "--from-report", report_file)
check("issues: exit code", code, 0)
check("issues: one new issue", [c["title"] for c in Stand.created], [title])
check("issues: with the label", Stand.created[0]["labels"] if Stand.created else None, [L.LABEL])
ok("issues: the URL in the summary", "https://example.invalid/issues/1" in out)
check("status: reported -> no build, nothing to do", status(), (0, {"new": "true", "build": "false",
                                                                     "todo": "false"}))

code, out = run("--issues", "--from-report", report_file)
check("again: exit code", code, 0)
check("again: no new issue", len(Stand.created), 1)
check("again: nothing updated", Stand.patched, [])
ok("again: says so", "schon gemeldet: #1" in out)

# A newer HEAD: the open issue follows it.
put("Updates/0006_newer.sql", "INSERT INTO `npc_vendor` VALUES (1, 2);\n")
newer = commit("[0003] vendors", "2026-12-05T10:00:00Z")
code, out = run("--report", report_file, work=work)
code, out = run("--issues", "--from-report", report_file)
check("newer: exit code", code, 0)
check("newer: still one issue", len(Stand.created), 1)
check("newer: issue 1 updated", [n for n, _b in Stand.patched], [1])
ok("newer: the new head in the title", Stand.patched and newer[:7] in Stand.patched[0][1]["title"])
ok("newer: the new marker", Stand.patched and ("%s..%s" % (base, newer)) in Stand.patched[0][1]["body"])
ok("newer: the issue stays open", "state" not in Stand.patched[0][1])

# Closed by hand, then a newer HEAD: the text follows, it stays closed, no new issue.
Stand.issues[0]["state"] = "closed"
put("Updates/0007_newest.sql", "INSERT INTO `npc_vendor` VALUES (3, 4);\n")
newest = commit("[0004] more vendors", "2026-12-06T10:00:00Z")
check("status: closed, newer head -> build for its text", status()[1]["build"], "true")
run("--report", report_file, work=work)
code, out = run("--issues", "--from-report", report_file)
check("closed: exit code", code, 0)
check("closed: no new issue", len(Stand.created), 1)
check("closed: its text updated quietly", [(n, "state" in b, newest[:7] in b["title"]) for n, b in Stand.patched[1:]],
      [(1, False, True)])
ok("closed: says so", "bleibt geschlossen" in out)
check("closed: still closed", Stand.issues[0]["state"], "closed")

# LD.commit moves on: the open issue of the old one is closed with a comment.
Stand.issues[0]["state"] = "open"
set_data(newest)
code, out = run("--report", report_file, work=work)
check("moved on: the report says nothing new", L.read_report(report_file)["new"], False)
check("status: moved on -> close, no build", status()[1], {"new": "false", "build": "false", "todo": "true"})
code, out = run("--issues", "--from-report", report_file)
check("moved on: exit code", code, 0)
check("moved on: closed", Stand.issues[0]["state"], "closed")
ok("moved on: with a comment naming the new LD.commit", Stand.comments and Stand.comments[-1][0] == 1
   and newest[:7] in Stand.comments[-1][1])
check("moved on: no new issue", len(Stand.created), 1)
set_data(base)

# A report for another LD.commit than Core.lua.
code, out = run("--issues", "--from-report", report_file)
check("report of another LD.commit: exit code", code, 1)
ok("report of another LD.commit: named", "the report is for LD.commit" in out)

# The issue job neutralizes mentions even if the report had some.
Stand.issues, Stand.created = [], []
run("--report", report_file, work=work)
with open(report_file, encoding="utf-8") as fh:
    raw = json.load(fh)
raw["body"] = "ping @octocat and #3\n" + raw["body"]
with open(report_file, "w", encoding="utf-8") as fh:
    json.dump(raw, fh)
run("--issues", "--from-report", report_file)
ok("defence: no mention in the filed body", Stand.created and "@octocat" not in Stand.created[0]["body"]
   and "#3" not in Stand.created[0]["body"])

# GitHub refuses: the run is red.
Stand.issues = []
Stand.create_status = 403
code, out = run("--issues", "--from-report", report_file)
check("create refused: exit code", code, 1)
Stand.create_status = 201
saved_get = Stand.do_GET
Stand.do_GET = lambda self: self.answer(410, {"message": "Issues are disabled"})
code, out = run("--issues", "--from-report", report_file)
check("issues off: exit code", code, 1)
ok("issues off: named", "issues are turned off" in out)
Stand.do_GET = saved_get

server.shutdown()
os.environ.pop("GITHUB_STEP_SUMMARY", None)
shutil.rmtree(tmp, ignore_errors=True)
print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
