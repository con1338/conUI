#!/usr/bin/env python3
"""Tests of the journal data intake (tools/journal/journal_intake.py): no network.

  python3 tools/journal/test_journal_intake.py

A block is made the way the addon makes it: the real serializer and Base64
encoder are cut out of EldoUI/Core/Share.lua and run with lua5.1.
"""
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import journal_intake as J  # noqa: E402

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


DATA = {
    "v": 1,
    "game": {"version": "1.60.1", "build": "71139", "interface": 16001},
    "eldoui": "0.7.4003-p1",
    "overlay": "2026-11-30",
    "faction": "Alliance",
    "locale": "enUS",
    "quests": {
        2: {"title": "Sharptalon's Claw", "level": 30, "minLevel": 20, "giverName": "Senani Thunderheart",
            "map": 1440, "x": 0.5, "y": 0.25},
        999999: {"title": "A new quest @everyone | `x`", "level": 12, "minLevel": 10, "giver": 1234},
    },
    "rares": {990001: {"name": "Gnashjaw", "level": 18, "map": 1437, "x": 0.4, "y": 0.6}},
    "instances": {2959: {"name": "City of Dalaran", "size": 5, "min": 58, "max": 60}},
    "zones": {1429: {"name": "Elwynn Forest", "min": 1, "max": 10}},
}
PAYLOAD = {"kind": "journaldata", "v": 1, "schema": {"unit": "journaldata", "version": 1}, "data": DATA}

# --- the serializer -----------------------------------------------------
check("serialize", J.serialize({"a": [1] and 1.5, "s": "äb", "t": True}), "{s1:an1.5;s1:ss3:äbs1:tT}")
check("round trip", J.deserialize(J.serialize(PAYLOAD)), PAYLOAD)
check("whole numbers stay whole", J.deserialize(b"n16001;"), 16001)
check("byte lengths", J.deserialize("s3:äb".encode("utf-8")), "äb")
for name, bad in (("cut short", b"{s1:a"), ("bad number", b"nabc;"), ("extra data", b"TT"),
                  ("table key", b"{{}T}"), ("unknown tag", b"x"), ("long text", b"s9:ab"),
                  ("deep", b"{n1;" * 30 + b"T" + b"}" * 30), ("not a number", b"nnan;")):
    try:
        J.deserialize(bad)
        check("bad: " + name, "no error", "ValueError")
    except ValueError:
        check("bad: " + name, "ValueError", "ValueError")

# --- blocks ---------------------------------------------------------------
for compressed in (True, False):
    block = J.encode(PAYLOAD, compressed)
    check("decode %s" % ("z" if compressed else "p"), J.decode(block), PAYLOAD)
check("find in a form", J.find_block("### Export block\n\n```text\n!EUJD1!zABCDEFGHIJKLMNOP\n"
                                     "QRSTUVWXYZabcdef==\n```\n"), "!EUJD1!zABCDEFGHIJKLMNOPQRSTUVWXYZabcdef==")
check("prose after a block stays out", J.find_block("!EUJD1!zABCD==\nSaw it at level 8\nThanks"), "!EUJD1!zABCD==")
check("a short word after a block stays out", J.find_block("!EUJD1!zABCD==\nThanks\n"), "!EUJD1!zABCD==")
check("no block", J.find_block("nothing here"), None)


def fails(name, block, words):
    try:
        J.decode(block)
        check(name, "no error", words)
    except J.ReportError as exc:
        check(name, words in str(exc), True)


fails("damaged base64", "!EUJD1!z@@@", "damaged")
fails("damaged deflate", "!EUJD1!zAAAA", "damaged")
fails("other kind", J.encode({"kind": "wishlist", "data": {}}), "not a journal data report")
bomb = J.encode({"kind": "journaldata", "data": {"x": "a" * (J.MAX_TEXT + 10)}})
fails("too long when unpacked", bomb, "too long")

# A block the addon never writes: the answer says so, the run doesn't fail.
for name, data in (("quests as text", dict(DATA, quests="lots")),
                   ("keys of mixed kinds", dict(DATA, quests={1: {"title": "a"}, "x": {"title": "b"}})),
                   ("5 and 5.5", dict(DATA, quests={5: {"title": "a"}, 5.5: {"title": "b"}})),
                   ("game as a number", dict(DATA, game=3))):
    try:
        text, needs = J.assess(J.encode(dict(PAYLOAD, data=data)), {"quests": set(), "rares": set(),
                                                                     "instances": set()})
        check("odd block, no crash: " + name, needs in (True, False) and text.startswith(J.MARKER), True)
    except Exception as exc:  # noqa: BLE001
        check("odd block, no crash: " + name, repr(exc), "no exception")

# A long line can't make the form reader slow (a regex that backtracks).
import time  # noqa: E402
started = time.time()
J.form_fields("### a" + " " * 60000 + "b\n")
ok("long heading line read fast", time.time() - started < 0.5)

# --- the addon's own code makes a block this script reads ---------------
LUA = r'''
local share = io.open(arg[1], "rb"):read("*a")
local function cut(first, last)
  local from = assert(share:find(first, 1, true), "marker: " .. first)
  local to = assert(share:find(last, from + #first, true), "marker: " .. last)
  return share:sub(from, to - 1)
end
local code = "local MAX_DEPTH = 20\nlocal function wipe(t) for k in pairs(t) do t[k] = nil end end\n"
  .. cut("local function Write(value, out, depth, yield)", "local function Read(text, pos, depth)")
  .. cut('local B64 = "', "local function Base64Decode(data)")
  .. "return Serialize, Base64Encode"
local Serialize, Base64Encode = assert(loadstring(code))()
local payload = { kind = "journaldata", v = 1, schema = { unit = "journaldata", version = 1 }, data = {
  v = 1, eldoui = "0.7.4003-p1", faction = "Horde", locale = "deDE",
  game = { version = "1.60.1", build = "71139", interface = 16001 },
  quests = { [999998] = { title = "Ärger im Brachland", level = 14, minLevel = 11, map = 1413, x = 0.52, y = 0.31 } },
  zones = { [1413] = { name = "Brachland", min = 10, max = 25 } },
} }
io.write("!EUJD1!p" .. Base64Encode(Serialize(payload)))
'''
try:
    made = subprocess.run(["lua5.1", "-", os.path.join(ROOT, "EldoUI", "Core", "Share.lua")], input=LUA,
                          capture_output=True, text=True, check=True).stdout
    real = J.decode(made)["data"]
    check("addon block: quest", real["quests"][999998]["title"], "Ärger im Brachland")
    check("addon block: numbers", (real["game"]["interface"], real["quests"][999998]["x"]), (16001, 0.52))
except (OSError, subprocess.CalledProcessError) as exc:
    check("addon block made by lua5.1", str(exc), "")

# --- the answer -------------------------------------------------------------
KNOWN = {"quests": {"2"}, "rares": set(), "instances": {"2959"}}
form = ("### What kind of data\n\nSeveral of these\n\n### Export block\n\n```text\n%s\n```\n\n"
        "### Quest, NPC, or map IDs (if you know them)\n\n_No response_\n" % J.encode(PAYLOAD))
check("form fields", J.form_fields(form)["What kind of data"], "Several of these")
check("no response is empty", J.form_fields(form)["Quest, NPC, or map IDs (if you know them)"], "")
text = J.handle(form, KNOWN)
ok("marker", text.startswith(J.MARKER))
ok("counts", "| Quests | 2 | 1 |" in text and "| Rares | 1 | 1 |" in text and "| Dungeons and raids | 1 | 0 |" in text)
ok("new quest marked", "| 999999 |" in text and "| 2 | `Sharptalon's Claw`" in text)
ok("no mention", "@everyone" not in text and "@​everyone" in text)
ok("no table break from the report", "A new quest @​everyone / 'x'" in text)
ok("coordinates", "map 1440 50.0, 25.0" in text)
ok("data versions", "overlay data `2026-11-30`" in text)
ok("JSON for the data tools", '"title": "Sharptalon\'s Claw"' in text)
ok("EldoUI's form linked", J.UPSTREAM_FORM in text)
ok("fits a comment", len(text) < 65536)

empty = J.handle("### What kind of data\n\nNew quest\n\n### Export block\n\n_No response_\n", KNOWN)
ok("no block: says how", "could not read" in empty and "Report new content" in empty)
gone = J.handle("### What kind of data\n\nQuest gone\n\n### Quest, NPC, or map IDs (if you know them)\n\n2, 77\n", KNOWN)
ok("quest gone", "**Quest gone**: 2 quest IDs" in gone and "1 of them are in conUI's data." in gone)
broken = J.handle("### Export block\n\n```text\n!EUJD1!zAAAA\n```", KNOWN)
ok("damaged block: says so", "damaged" in broken)
gone_broken, needs = J.assess("### What kind of data\n\nQuest gone\n\n### Export block\n\n```\n!EUJD1!zAAAA\n```\n\n"
                              "### Quest, NPC, or map IDs (if you know them)\n\n2, 77\n", KNOWN)
ok("quest gone with a damaged block: both said", "**Quest gone**" in gone_broken and "damaged" in gone_broken)
check("quest gone with a damaged block: needs info", needs, True)
german = dict(PAYLOAD, data=dict(DATA, locale="deDE"))
ok("other client language noted", "names are taken from English clients only" in J.handle(J.encode(german), KNOWN))
big = dict(PAYLOAD, data=dict(DATA, quests={i: {"title": "Q%d" % i, "level": 1} for i in range(5000)}))
ok("big report fits a comment", len(J.handle(J.encode(big), KNOWN)) <= J.COMMENT_LIMIT + 10)

# Wowhead and needs-info
CHECKBOX = ("\n\n### Where it comes from\n\n- [X] I saw this in the game myself and did not copy it from Wowhead "
            "or another addon.\n")
check("form: read, nothing needed", J.assess(form + CHECKBOX, KNOWN)[1], False)
ok("form: the checkbox is no Wowhead", "Journal data block read" in J.assess(form + CHECKBOX, KNOWN)[0])
copied = form.replace("_No response_", "1234") + "\n\n### What did the game show?\n\nSame as on WowHead.\n" + CHECKBOX
refused, needs = J.assess(copied, KNOWN)
check("Wowhead: needs info", needs, True)
ok("Wowhead: refused, nothing taken", "names Wowhead" in refused and "Journal data block read" not in refused)
check("no block: needs info", J.assess("### What kind of data\n\nNew quest\n", KNOWN)[1], True)
check("damaged: needs info", J.assess("```\n!EUJD1!zAAAA\n```", KNOWN)[1], True)
check("quest gone with IDs: nothing needed", J.assess(
    "### What kind of data\n\nQuest gone\n\n### Quest, NPC, or map IDs (if you know them)\n\n2, 77\n", KNOWN)[1], False)
check("quest gone without IDs: needs info", J.assess(
    "### What kind of data\n\nQuest gone\n\n### Quest, NPC, or map IDs (if you know them)\n\n_No response_\n",
    KNOWN)[1], True)

# --- GitHub: a stand-in for the API --------------------------------------
import contextlib  # noqa: E402
import http.server  # noqa: E402
import io  # noqa: E402
import tempfile  # noqa: E402
import threading  # noqa: E402

sys.path.insert(0, os.path.join(ROOT, "tools", "ci"))
import watch_versions as W  # noqa: E402


class Stand(http.server.BaseHTTPRequestHandler):
    comments = []
    calls = []
    labels = []  # the issue's labels now

    def log_message(self, *_):
        pass

    def answer(self, status, data):
        data = json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def body(self):
        length = int(self.headers.get("Content-Length") or 0)
        return json.loads(self.rfile.read(length)) if length else None

    def do_GET(self):
        Stand.calls.append(("GET", self.path.split("?")[0]))
        if self.path.startswith("/repos/me/fork/issues/7/comments?"):
            return self.answer(200, Stand.comments)
        if self.path.startswith("/repos/me/fork/issues/7/labels?"):
            return self.answer(200, [{"name": n} for n in Stand.labels])
        self.answer(404, {})

    def do_POST(self):
        data = self.body()
        Stand.calls.append(("POST", self.path, data))
        if self.path == "/repos/me/fork/labels":
            return self.answer(201, data)
        if self.path == "/repos/me/fork/issues/7/labels":
            Stand.labels += [n for n in data["labels"] if n not in Stand.labels]
            return self.answer(200, [{"name": n} for n in Stand.labels])
        if self.path == "/repos/me/fork/issues/7/comments":
            Stand.comments.append({"id": 50 + len(Stand.comments), "body": data["body"],
                                   "user": {"type": "Bot", "login": "github-actions[bot]"}})
            return self.answer(201, Stand.comments[-1])
        self.answer(404, {})

    def do_PATCH(self):
        data = self.body()
        Stand.calls.append(("PATCH", self.path, data))
        for comment in Stand.comments:
            if self.path == "/repos/me/fork/issues/comments/%d" % comment["id"]:
                comment["body"] = data["body"]
                return self.answer(200, comment)
        self.answer(404, {})

    def do_DELETE(self):
        Stand.calls.append(("DELETE", self.path))
        name = self.path.rsplit("/", 1)[1]
        if name not in Stand.labels:
            return self.answer(404, {})
        Stand.labels.remove(name)
        self.answer(200, [{"name": n} for n in Stand.labels])


os.environ["no_proxy"] = os.environ["NO_PROXY"] = "127.0.0.1,localhost"
server = http.server.HTTPServer(("127.0.0.1", 0), Stand)
threading.Thread(target=server.serve_forever, daemon=True).start()
W.API = "http://127.0.0.1:%d" % server.server_port
os.environ.update({"GITHUB_TOKEN": "test-token", "GITHUB_REPOSITORY": "me/fork"})
folder = tempfile.mkdtemp()


def run(body, labels):
    Stand.calls = []
    event = os.path.join(folder, "event.json")
    with open(event, "w", encoding="utf-8") as fh:
        json.dump({"action": "opened", "issue": {"number": 7, "body": body,
                                                 "labels": [{"name": n} for n in labels]}}, fh)
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = J.main(["--event", event, "--post"])
    return code, out.getvalue(), [c[:2] for c in Stand.calls if c[0] != "GET"]


# A user's comment quoting the bot is not the bot's, nor another app's.
Stand.comments = [{"id": 8, "body": "> " + J.MARKER + " quoted", "user": {"type": "Bot", "login": "other[bot]"}},
                  {"id": 9, "body": "> " + J.MARKER + " quoted", "user": {"type": "User", "login": "someone"}}]
Stand.labels = []
code, out, calls = run("### What kind of data\n\nNew quest\n", [])
check("no block: exit code", code, 0)
check("no block: labels made, set, one comment",
      calls, [("POST", "/repos/me/fork/labels"), ("POST", "/repos/me/fork/labels"),
              ("POST", "/repos/me/fork/issues/7/labels"), ("POST", "/repos/me/fork/issues/7/comments")])
check("no block: both labels", [c[2] for c in Stand.calls if c[:2] == ("POST", "/repos/me/fork/issues/7/labels")],
      [{"labels": [J.LABEL, J.NEEDS_INFO]}])
ok("no block: says so", "(needs info)" in out)
# The edit's event was made before the first run set needs-info: the issue's
# labels now count, not the event's.
code, out, calls = run(form + CHECKBOX, [J.LABEL])
check("edited with a block: the bot's comment updated, needs-info gone",
      calls, [("DELETE", "/repos/me/fork/issues/7/labels/needs-info"), ("PATCH", "/repos/me/fork/issues/comments/52")])
check("edited with a block: labels now", Stand.labels, [J.LABEL])
check("edited with a block: still one bot comment", len(Stand.comments), 3)
ok("edited with a block: the new answer", "Journal data block read" in Stand.comments[2]["body"])
check("others' comments untouched", [c["body"] for c in Stand.comments[:2]], ["> " + J.MARKER + " quoted"] * 2)
code, out, calls = run(form + CHECKBOX, [J.LABEL])
check("nothing new to set: only the comment", calls, [("PATCH", "/repos/me/fork/issues/comments/52")])
server.shutdown()

# conUI's real data
known = J.known_ids()
ok("real data: quests", len(known["quests"]) > 3000)
ok("real data: rares and creatures", len(known["rares"]) > 1000)

# The in-game link and the form point to this repository.
with open(os.path.join(ROOT, "EldoUI", "Modules", "LootGuide", "Quests.lua"), encoding="utf-8") as fh:
    ok("in-game link: this repository's form",
       'LG.JOURNAL_DATA_ISSUE_URL = "https://github.com/con1338/conUI/issues/new?template=journal-data.yml"' in fh.read())
ok("the form exists", os.path.exists(os.path.join(ROOT, ".github", "ISSUE_TEMPLATE", "journal-data.yml")))

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
