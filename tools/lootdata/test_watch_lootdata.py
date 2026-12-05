#!/usr/bin/env python3
"""Offline tests of the classic-db watcher (tools/lootdata/watch_lootdata.py):
no network.

  python3 tools/lootdata/test_watch_lootdata.py

A small git repository in a temporary folder stands in for classic-db
(fetched over file://), a small data folder holds Core.lua with LD.commit,
and a stand-in for GitHub's API answers the issue requests
(tools/ci/gh_issues.py). The build of the new commit is replaced by a
function that returns a generate.py --check output.

Licensed Apache-2.0 like the rest of conUI.
"""
import contextlib
import http.server
import io
import json
import os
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


def check(name, got, want):
    global failures, count
    count += 1
    if got != want:
        failures += 1
        print("FAIL %s\n  got:  %r\n  want: %r" % (name, got, want))


def ok(name, cond):
    check(name, bool(cond), True)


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
check("is_new: the same commit", L.is_new(A, A), False)
check("is_new: the same commit, other case and spaces", L.is_new(A, " " + A.upper() + "\n"), False)
check("is_new: another commit", L.is_new(A, B), True)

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
REPLACE INTO `npc_vendor` VALUES (1, 2);
DELETE FROM `skinning_loot_template` WHERE entry = 5;
UPDATE creature_template SET Name = REPLACE(Name, 'a', 'b') WHERE Entry = 7;
ALTER TABLE db_version CHANGE COLUMN required_z2836_01_mangos_cls_rework required_z2839_01_mangos_immunity bit;
TRUNCATE TABLE `game_event_time`;
# INSERT INTO gameobject VALUES (1);
"""
touched = L.touched_tables(SQL)
check("touched: tables and statements", dict(touched), {
    "creature_template": 2, "creature": 1, "creature_loot_template": 2, "npc_vendor": 1,
    "skinning_loot_template": 1, "db_version": 1, "game_event_time": 1})
check("touched: REPLACE() in a SET is no table", touched.get("name"), None)
check("required core update", L.required_core(SQL), "z2839_01_mangos_immunity")
check("required core update: none", L.required_core("UPDATE creature SET x=1;"), None)

mine, other = L.tables_report({"a.sql": SQL, "b.sql": "UPDATE creature SET x=1;"}, ours)
check("report: our tables with statements and files", mine, {
    "creature_template": (2, 1), "creature": (2, 2), "creature_loot_template": (2, 1), "npc_vendor": (1, 1)})
check("report: the others", sorted(other), ["db_version", "game_event_time", "skinning_loot_template"])

# ----------------------------------------------------------------------
# git diff --name-status
# ----------------------------------------------------------------------
files = L.classify("\n".join([
    "A\tUpdates/0003_new.sql",
    "A\tUpdates/Instances/031_new_raid.sql",
    "M\tUpdates/Instances/030_alterac_valley.sql",
    "M\tUpdates/0001_old.sql",
    "D\tUpdates/0002_gone.sql",
    "R100\tUpdates/0004_a.sql\tUpdates/0004_b.sql",
    "R087\tUpdates/0005_a.sql\tUpdates/0005_b.sql",
    "R100\tdev/0006_x.sql\tUpdates/0006_x.sql",
    "A\tUpdates/README.md",
    "A\tUpdates/sub/0007_deeper.sql",
    "A\tlocales/German/locales_item.sql",
]))
check("classify: Updates", files["Updates"], {
    "added": ["Updates/0003_new.sql", "Updates/0006_x.sql"],
    "renamed": [("Updates/0004_a.sql", "Updates/0004_b.sql", 100), ("Updates/0005_a.sql", "Updates/0005_b.sql", 87)],
    "changed": ["Updates/0001_old.sql"], "removed": ["Updates/0002_gone.sql"]})
check("classify: Instances", files["Updates/Instances"], {
    "added": ["Updates/Instances/031_new_raid.sql"], "renamed": [],
    "changed": ["Updates/Instances/030_alterac_valley.sql"], "removed": []})

# ----------------------------------------------------------------------
# generate.py --check output
# ----------------------------------------------------------------------
CHECK = """classic-db be949c5: 3 of 17 files differ.
  Core.lua (core): +4 -4 lines
    …
  Items.lua (items): +1 -1 lines, only the first line
  Locale/deDE.lua (locale): +4 -3 lines
WARNING: overrides/version.json: set for ec4f596, the snapshot is be949c5
An input no longer fits the snapshot; see tools/lootdata/README.md.
"""
parsed = L.parse_check(CHECK)
check("check: total", parsed["total"], (3, 17))
check("check: files", parsed["files"], {"Core.lua": (4, 4, False), "Items.lua": (1, 1, True),
                                        "Locale/deDE.lua": (4, 3, False)})
check("check: warnings", parsed["warnings"], ["overrides/version.json: set for ec4f596, the snapshot is be949c5"])
check("check: nothing", L.parse_check("classic-db ec4f596: 0 of 17 files differ.\n")["files"], {})

# ----------------------------------------------------------------------
# Dedup: one open issue per state
# ----------------------------------------------------------------------
C = "c" * 40


def issue(number, state, base, head):
    return {"number": number, "state": state, "body": "text\n" + gh_issues.marker(L.MARKER, "%s..%s" % (base, head))}


check("plan: no issue", L.plan_issue([], A, B), ("create", None))
i1 = issue(1, "open", A, B)
check("plan: open, same head -> nothing", L.plan_issue([i1], A, B), ("none", i1))
check("plan: open, same head in upper case -> nothing", L.plan_issue([i1], A.upper(), B.upper()), ("none", i1))
check("plan: open, newer head -> update", L.plan_issue([i1], A, C), ("update", i1))
i2 = issue(2, "closed", A, B)
check("plan: closed, same head -> nothing", L.plan_issue([i2], A, B), ("none", i2))
check("plan: closed, newer head -> new issue", L.plan_issue([i2], A, C), ("create", None))
i3 = issue(3, "open", C, B)
check("plan: open issue of another base -> new issue", L.plan_issue([i3], A, B), ("create", None))
check("plan: the open one wins over a closed one", L.plan_issue([i2, issue(4, "open", A, C)], A, B)[0], "update")
check("plan: an issue without marker", L.plan_issue([{"number": 5, "state": "open", "body": "x"}], A, B),
      ("create", None))

# ----------------------------------------------------------------------
# A stand-in classic-db and data folder
# ----------------------------------------------------------------------
tmp = tempfile.mkdtemp(prefix="test-watch-lootdata.")
remote = os.path.join(tmp, "classic-db")
data = os.path.join(tmp, "data")
os.makedirs(data)
env = dict(os.environ, GIT_AUTHOR_NAME="t", GIT_AUTHOR_EMAIL="t@example.invalid", GIT_COMMITTER_NAME="t",
           GIT_COMMITTER_EMAIL="t@example.invalid")


def sh(*args, date=None):
    e = dict(env)
    if date:
        e["GIT_AUTHOR_DATE"] = e["GIT_COMMITTER_DATE"] = date
    return subprocess.run(["git", "-c", "commit.gpgsign=false"] + list(args), cwd=remote, env=e, check=True, capture_output=True,
                          text=True).stdout.strip()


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


os.makedirs(remote)
sh("init", "-q", "-b", "master")
sh("config", "uploadpack.allowAnySHA1InWant", "true")
put("InstallFullDB.sh", "#!/bin/sh\n")
put("Updates/0001_old.sql", "UPDATE creature SET x = 1;\n")
put("Updates/Instances/030_av.sql", "UPDATE creature SET x = 1;\n")
base = commit("[0001] base", "2026-09-22T10:00:00Z")
put("Updates/0002_new.sql", "UPDATE `creature_loot_template` SET ChanceOrQuestChance = 5 WHERE entry = 1;\n"
    "DELETE FROM `skinning_loot_template` WHERE entry = 2;\n")
put("Updates/Instances/030_av.sql", "UPDATE creature SET x = 1;\nINSERT INTO spawn_group VALUES (1);\n")
put("Updates/Instances/031_zg.sql", "UPDATE `creature_template` SET MinLevel = 60 WHERE Entry = 1;\n")
put("README.md", "changed\n")
head = commit("[0002] new spawns", "2026-12-04T10:00:00Z")
url = "file://" + remote
set_data(base)

# Building the new commit: a stand-in for build_db.sh and generate.py --check.
built = []


def fake_build(checkout, snap):
    built.append((sh("rev-parse", "HEAD"), subprocess.run(["git", "rev-parse", "HEAD"], cwd=checkout,
                                                         capture_output=True, text=True).stdout.strip()))
    return {"check": L.parse_check(CHECK), "code": 1}


L.build_and_check = fake_build


def run(*args, work=None):
    argv = ["--remote", url, "--data", data] + list(args)
    if work:
        argv += ["--work", work]
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = L.main(argv)
    return code, out.getvalue()


os.environ.pop("GITHUB_STEP_SUMMARY", None)

# The same commit: nothing new.
set_data(head)
code, out = run()
check("same commit: exit code", code, 0)
ok("same commit: nothing new", "Nichts Neues" in out)
ok("same commit: no issue text", "# classic-db" not in out)
set_data(base)

# A newer HEAD: the dry run prints the issue text.
work = os.path.join(tmp, "work")
code, out = run("--build", work=work)
check("dry run: exit code", code, 0)
title = "classic-db: neuer Stand %s (2026-12-04), Loot-Daten bei %s (2026-09-22)" % (head[:7], base[:7])
ok("dry run: title with both commits and dates", "# " + title in out)
ok("dry run: the range", "/compare/%s...%s" % (base[:7], head[:7]) in out)
ok("dry run: Updates/ counts", "| `Updates/` | 1 | 0 | 0 | 0 |" in out)
ok("dry run: Instances counts", "| `Updates/Instances/` | 1 | 0 | 1 | 0 |" in out)
ok("dry run: the new files", "`0002_new.sql`" in out and "`031_zg.sql`" in out)
ok("dry run: our table from a new file", "| `creature_loot_template` | 1 | 1 |" in out)
ok("dry run: our table from a new instance file", "| `creature_template` | 1 | 1 |" in out)
ok("dry run: our table from the added line of a changed file", "| `spawn_group` | 1 | 1 |" in out)
ok("dry run: unchanged lines of a changed file do not count", "| `creature` |" not in out)
ok("dry run: other tables only counted", "Andere Tabellen (lesen wir nicht): `skinning_loot_template` (1)" in out)
ok("dry run: skinning is not among ours", "| `skinning_loot_template`" not in out)
ok("dry run: the build of the new commit", built and built[-1][1] == head)
ok("dry run: changed lines per file", "| `Core.lua` | 4 | 4 |" in out and "| `Locale/deDE.lua` | 4 | 3 |" in out)
ok("dry run: header-only files apart", "Nur die erste Zeile: `Items.lua`" in out)
ok("dry run: the generator's warning", "overrides/version.json: set for ec4f596" in out)
ok("dry run: the marker", "<!-- lootdata-watch:%s..%s -->" % (base, head) in out)

# A failed build: in the text, and the run is red.
L.build_and_check = lambda checkout, snap: {"error": "build_db.sh, exit code 2:\nerror: x.sql failed"}
code, out = run("--build", work=work)
check("failed build: exit code", code, 1)
ok("failed build: in the issue text", "Gescheitert:" in out and "error: x.sql failed" in out)
L.build_and_check = fake_build

# Without --build: no build section.
code, out = run()
check("no build: exit code", code, 0)
ok("no build: no build section", "Neubau" not in out)

# HEAD older than the data's commit (dates): a problem.
set_data(head)
sh("checkout", "-q", "-b", "old", base)
older = commit("[0000] older", "2026-01-01T10:00:00Z")
sh("checkout", "-q", "master")
sh("symbolic-ref", "HEAD", "refs/heads/old")
code, out = run()
check("older head: exit code", code, 1)
ok("older head: named", "is older than LD.commit" in out)
sh("symbolic-ref", "HEAD", "refs/heads/master")
set_data(base)

# classic-db not reachable.
with contextlib.redirect_stdout(io.StringIO()) as missing:
    code = L.main(["--remote", "file://" + os.path.join(tmp, "missing"), "--data", data])
check("no remote: exit code", code, 1)
ok("no remote: named", "git ls-remote" in missing.getvalue())


# ----------------------------------------------------------------------
# Issues through a stand-in for GitHub
# ----------------------------------------------------------------------
class Stand(http.server.BaseHTTPRequestHandler):
    issues = []
    created = []
    patched = []
    labels = []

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
            Stand.labels.append(body["name"])
            return self.answer(422, {"message": "already_exists"})
        if self.path == "/repos/me/fork/issues":
            number = len(Stand.issues) + 1
            Stand.created.append(body)
            Stand.issues.insert(0, {"number": number, "state": "open", "body": body["body"],
                                    "title": body["title"], "labels": body["labels"]})
            return self.answer(201, {"html_url": "https://example.invalid/issues/%d" % number})
        self.answer(404, {})

    def do_PATCH(self):
        body = self.read()
        number = int(self.path.rsplit("/", 1)[1])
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

# gh_issues: pages and pull requests.
Stand.issues = [{"number": 1000 + i, "state": "closed", "body": "x"} for i in range(150)]
Stand.issues.append({"number": 2000, "state": "open", "body": "pr", "pull_request": {}})
check("gh_issues: every page", len(gh_issues.list_issues("me/fork", "t", L.LABEL)), 150)
Stand.issues = []

built.clear()
code, out = run("--issues", "--build", work=work)
check("issues: exit code", code, 0)
check("issues: one new issue", [c["title"] for c in Stand.created], [title])
check("issues: with the label", Stand.created[0]["labels"] if Stand.created else None, [L.LABEL])
check("issues: the label is made", Stand.labels[-1:], [L.LABEL])
ok("issues: the URL in the summary", "https://example.invalid/issues/1" in out)

# The same HEAD again: nothing, and no build.
built.clear()
code, out = run("--issues", "--build", work=work)
check("again: exit code", code, 0)
check("again: no new issue", len(Stand.created), 1)
check("again: nothing updated", Stand.patched, [])
check("again: no build", built, [])
ok("again: says so", "Schon gemeldet: #1" in out)

# A newer HEAD: the open issue is updated, no second one.
put("Updates/0003_newer.sql", "INSERT INTO `npc_vendor` VALUES (1, 2);\n")
newer = commit("[0003] vendors", "2026-12-05T10:00:00Z")
code, out = run("--issues", work=work)
check("newer: exit code", code, 0)
check("newer: still one issue", len(Stand.created), 1)
check("newer: issue 1 updated", [n for n, _b in Stand.patched], [1])
ok("newer: the new head in the title", Stand.patched and newer[:7] in Stand.patched[0][1]["title"])
ok("newer: the new marker", Stand.patched and ("%s..%s" % (base, newer)) in Stand.patched[0][1]["body"])
ok("newer: both new files", Stand.patched and "`0003_newer.sql`" in Stand.patched[0][1]["body"])
ok("newer: says so", "aktualisiert" in out)

# Closed by hand with that HEAD: it stays closed.
Stand.issues[0]["state"] = "closed"
code, out = run("--issues", work=work)
check("closed: exit code", code, 0)
check("closed: no new issue", len(Stand.created), 1)
check("closed: not updated again", len(Stand.patched), 1)

# GitHub without issues.
saved = Stand.do_GET
Stand.do_GET = lambda self: self.answer(410, {"message": "Issues are disabled"})
code, out = run("--issues", work=work)
check("issues off: exit code", code, 1)
ok("issues off: named", "issues are turned off" in out)
Stand.do_GET = saved

server.shutdown()
shutil.rmtree(tmp, ignore_errors=True)
print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
