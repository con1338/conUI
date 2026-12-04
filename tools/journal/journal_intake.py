#!/usr/bin/env python3
"""Journal data reports: read the !EUJD1! block of a journal-data issue and
answer with what it holds.

  python3 tools/journal/journal_intake.py report.txt              # a file with a block (or an issue body)
  python3 tools/journal/journal_intake.py --event "$GITHUB_EVENT_PATH" --post   # GitHub Actions

In the game, Journal > My Adventure > "Report new content" makes the block
(EldoUI/Modules/LootGuide/Quests.lua, LG:JourneyReport): what the player saw
that the Journal's data lacks (quests, dungeons, zone levels, rares), the
game build, the addon version, faction and client language, never a
character name. The player pastes it into the journal-data issue form.

The block is "!EUJD1!" + "z" + Base64 of raw Deflate (or "p" + Base64), and
inside it the addon's own serializer (EldoUI/Core/Share.lua: s<len>:<text>,
n<number>;, T, F, { key value ... }). This script reads all of it itself,
with limits: nothing in a report is ever run.

The answer says what the block holds and which of it conUI's data does not
know yet. Turning a report into data is a later step (Stage 2): the answer
keeps the decoded data as JSON for it. Until then the Journal's data still
comes from EldoUI, so the answer also links EldoUI's form.

A form that names Wowhead is refused (the Journal only takes what players
saw in the game themselves). An issue whose block is missing or can't be
read gets the label needs-info; the label goes once the block reads.

--post needs GITHUB_TOKEN and GITHUB_REPOSITORY; it writes one comment per
issue and updates it when the issue is edited.
"""
import argparse
import base64
import binascii
import json
import os
import re
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, "tools", "forever"))
sys.path.insert(0, os.path.join(ROOT, "tools", "ci"))
sys.dont_write_bytecode = True

PREFIX = "!EUJD1!"
MAX_TEXT = 1024 * 1024          # the addon's own limit (MAX_STRING in Core/Share.lua)
MAX_DEPTH = 20              # Core/Share.lua's own limit
LABEL = "journal-data"
BOT = "github-actions[bot]"  # who writes the comment (GITHUB_TOKEN)
NEEDS_INFO = "needs-info"
MARKER = "<!-- journal-intake -->"
UPSTREAM_FORM = "https://github.com/Eldodeldo/EldoUI/issues/new?template=journal-data.yml"
COMMENT_LIMIT = 60000
MAX_ROWS = 60
# The block, and lines of Base64 after it when the paste was wrapped: only
# whole lines of 16 or more Base64 characters, so prose after a block in the
# same field ("Saw it at level 8") stays out.
BLOCK = re.compile(re.escape(PREFIX) + r"[zp][A-Za-z0-9+/=]+"
                   r"(?:[ \t]*\r?\n[ \t]*[A-Za-z0-9+/=]{16,}(?=[ \t]*(?:\r?\n|$)))*")
IDS_FIELD = "Quest, NPC, or map IDs (if you know them)"
RULES_FIELD = "Where it comes from"
COPIED = re.compile(r"wowhead", re.I)


class ReportError(ValueError):
    """A block that can't be read; the text says why, for the player."""


# ----------------------------------------------------------------------
# The block
# ----------------------------------------------------------------------
def find_block(text):
    match = BLOCK.search(text or "")
    return re.sub(r"\s+", "", match.group(0)) if match else None


def decode(block):
    """The payload table of a block: {"kind", "v", "schema", "data"}."""
    if not block.startswith(PREFIX):
        raise ReportError("This is not a journal data block (it should start with %s)." % PREFIX)
    flag, body = block[len(PREFIX):len(PREFIX) + 1], block[len(PREFIX) + 1:]
    try:
        raw = base64.b64decode(body + "=" * (-len(body) % 4), validate=True)
    except (binascii.Error, ValueError):
        raise ReportError("The block is damaged or cut short. Copy it again in full.")
    if flag == "z":
        inflater = zlib.decompressobj(-15)
        try:
            text = inflater.decompress(raw, MAX_TEXT + 1)
        except zlib.error:
            raise ReportError("The block is damaged or cut short. Copy it again in full.")
        if len(text) > MAX_TEXT or inflater.unconsumed_tail:
            raise ReportError("The block is too long.")
    elif flag == "p":
        text = raw
    else:
        raise ReportError("Unknown block format.")
    try:
        value = deserialize(text)
    except ValueError:
        raise ReportError("The block is damaged or cut short. Copy it again in full.")
    if not isinstance(value, dict) or value.get("kind") != "journaldata" or not isinstance(value.get("data"), dict):
        raise ReportError("This block is not a journal data report.")
    return value


def deserialize(data):
    """The addon's serializer (Core/Share.lua Read) over bytes, as Lua sees
    them: s<len>:<text> (len in bytes), n<num>;, T, F, { key value ... }."""
    if isinstance(data, str):
        data = data.encode("utf-8")
    value, pos = _read(data, 0, 0)
    if pos != len(data):
        raise ValueError("extra data")
    return value


LENGTH = re.compile(rb"(\d+):")


def _read(data, pos, depth):
    if pos >= len(data):
        raise ValueError("cut short")
    tag = data[pos:pos + 1]
    if tag == b"s":
        match = LENGTH.match(data, pos + 1)
        if not match:
            raise ValueError("bad text")
        start, length = match.end(), int(match.group(1))
        if start + length > len(data):
            raise ValueError("text cut short")
        return data[start:start + length].decode("utf-8", "replace"), start + length
    if tag == b"n":
        end = data.find(b";", pos + 1)
        if end < 0:
            raise ValueError("bad number")
        try:
            number = float(data[pos + 1:end].decode("ascii"))
        except (ValueError, UnicodeDecodeError):
            raise ValueError("bad number")
        if number != number or number in (float("inf"), float("-inf")):
            raise ValueError("bad number")
        return (int(number) if number.is_integer() else number), end + 1
    if tag == b"T":
        return True, pos + 1
    if tag == b"F":
        return False, pos + 1
    if tag == b"{":
        if depth > MAX_DEPTH:
            raise ValueError("nested too deep")
        result, pos = {}, pos + 1
        while True:
            if pos >= len(data):
                raise ValueError("table cut short")
            if data[pos:pos + 1] == b"}":
                return result, pos + 1
            key, pos = _read(data, pos, depth + 1)
            if isinstance(key, (dict, bool)):
                raise ValueError("bad key")
            value, pos = _read(data, pos, depth + 1)
            result[key] = value
    raise ValueError("unknown tag")


def serialize(value):
    """The other way round (for tests and for writing fixtures)."""
    if isinstance(value, bool):
        return "T" if value else "F"
    if isinstance(value, str):
        return "s%d:%s" % (len(value.encode("utf-8")), value)
    if isinstance(value, (int, float)):
        return "n%s;" % (repr(float(value)) if isinstance(value, float) and not value.is_integer() else int(value))
    if isinstance(value, dict):
        return "{" + "".join(serialize(k) + serialize(v) for k, v in value.items()) + "}"
    raise TypeError(type(value))


def encode(payload, compressed=True):
    text = serialize(payload).encode("utf-8")
    if compressed:
        packer = zlib.compressobj(9, zlib.DEFLATED, -15)
        return PREFIX + "z" + base64.b64encode(packer.compress(text) + packer.flush()).decode()
    return PREFIX + "p" + base64.b64encode(text).decode()


# ----------------------------------------------------------------------
# The issue form
# ----------------------------------------------------------------------
def form_fields(body):
    """{heading: text} of an issue made from a form ("### What kind of data")."""
    fields, current = {}, None
    for line in (body or "").replace("\r\n", "\n").split("\n"):
        if line.startswith("###") and line[3:4].isspace() and line[3:].strip():
            current = line[3:].strip()
            fields[current] = []
        elif current:
            fields[current].append(line)
    out = {}
    for key, lines in fields.items():
        text = "\n".join(lines).strip()
        out[key] = "" if text == "_No response_" else text
    return out


# ----------------------------------------------------------------------
# What conUI's data knows
# ----------------------------------------------------------------------
def known_ids(root=ROOT):
    import refs  # tools/forever/refs.py
    data = refs.data_ids(root)
    rares = set()
    for rel, how in (("EldoUI_LootData/Creatures.lua", "keys"), ("EldoUI/Data/Forever.lua", "keys:rares")):
        try:
            with open(os.path.join(root, rel), encoding="utf-8", errors="replace") as fh:
                rares |= refs.read_ids(fh.read(), how)
        except OSError:
            pass
    return {"quests": set(data.get("quests", {})), "instances": set(data.get("maps", {})), "rares": rares}


# ----------------------------------------------------------------------
# The answer
# ----------------------------------------------------------------------
def clean(value, limit=60):
    """Report text for Markdown: no mentions, no markup, short."""
    text = re.sub(r"[\x00-\x1f]+", " ", str(value))
    text = text.replace("`", "'").replace("|", "/").replace("@", "@​").replace("<", "‹").replace(">", "›")
    return text if len(text) <= limit else text[:limit - 1] + "…"


def cell(value, limit=40):
    if value is None or value == "":
        return "–"
    return "`%s`" % clean(value, limit)


def number(value):
    return value if isinstance(value, (int, float)) and not isinstance(value, bool) else None


def rows_of(table):
    """[(id, row)] of a table of the block, by id: whole-number keys with a
    table as value; anything else in it is left out."""
    if not isinstance(table, dict):
        return []
    rows = {}
    for key, row in table.items():
        if isinstance(row, dict) and number(key) is not None and float(key).is_integer():
            rows.setdefault(int(key), row)
    return sorted(rows.items(), key=lambda pair: pair[0])


def jsonable(value):
    """The block's data for json.dumps: keys as text (a block can mix kinds of keys)."""
    if isinstance(value, dict):
        return {str(k): jsonable(v) for k, v in value.items()}
    return value


def where(row):
    x, y = number(row.get("x")), number(row.get("y"))
    place = "map %s" % row["map"] if number(row.get("map")) is not None else ""
    if x is not None and y is not None:
        scale = 100 if x <= 1 and y <= 1 else 1
        place += " %.1f, %.1f" % (x * scale, y * scale)
    return place.strip()


def answer(fields, known, error=None, payload=None):
    """The comment for an issue."""
    lines = [MARKER]
    kind = fields.get("What kind of data", "")
    if error or payload is None:
        if kind == "Quest gone" and fields.get(IDS_FIELD):
            ids = re.findall(r"\d+", fields[IDS_FIELD])
            known_ids_ = [i for i in ids if i in known["quests"]]
            lines += ["**Quest gone**: %d quest IDs (%s)." % (len(ids), ", ".join("`%s`" % i for i in ids[:30])),
                      "", "%d of them are in conUI's data." % len(known_ids_), ""]
            if error:
                lines += ["The block in this issue could not be read: %s A \"Quest gone\" report needs no block; "
                          "for anything else, copy it again in full." % error, ""]
        else:
            lines += ["**I could not read a journal data block in this issue.** %s" % (
                error or "There is no `%s` block in it." % PREFIX), "",
                "In the game: open the Journal, go to **My Adventure** and press **Report new content**. Copy the "
                "whole block from the box, then edit this issue and paste it under *Export block*. I read it again "
                "when the issue changes.", ""]
        lines += footer(None)
        return "\n".join(lines)

    data = payload["data"]
    game = data.get("game") if isinstance(data.get("game"), dict) else {}
    meta = []
    if data.get("eldoui"):
        meta.append("addon %s" % cell(data["eldoui"], 30))
    if game.get("version"):
        meta.append("game %s" % cell("%s.%s" % (game.get("version"), game.get("build") or "?"), 30))
    for key in ("journey", "overlay"):
        if data.get(key):
            meta.append("%s data %s" % (key, cell(data[key], 30)))
    for key in ("faction", "locale"):
        if data.get(key):
            meta.append(cell(data[key], 20))
    quests, rares = rows_of(data.get("quests")), rows_of(data.get("rares"))
    instances, zones = rows_of(data.get("instances")), rows_of(data.get("zones"))
    new_quests = [q for q, _r in quests if str(q) not in known["quests"]]
    new_rares = [r for r, _r in rares if str(r) not in known["rares"]]
    new_instances = [i for i, _r in instances if str(i) not in known["instances"]]
    lines += ["**Journal data block read** (%s)." % ", ".join(meta) if meta else "**Journal data block read.**", "",
              "| | in the block | not in conUI's data yet |", "|---|---|---|",
              "| Quests | %d | %d |" % (len(quests), len(new_quests)),
              "| Rares | %d | %d |" % (len(rares), len(new_rares)),
              "| Dungeons and raids | %d | %d |" % (len(instances), len(new_instances)),
              "| Zone levels | %d | – |" % len(zones)]
    locale = str(data.get("locale") or "")
    if locale and locale not in ("enUS", "enGB"):
        lines += ["", "The game client was %s: titles and names are in that language. IDs, levels and places "
                      "count; names are taken from English clients only." % cell(locale, 10)]

    def table(title, rows, columns, new):
        if not rows:
            return
        lines.extend(["", "<details><summary>%s (%d)</summary>" % (title, len(rows)), "",
                      "| ID | " + " | ".join(c[0] for c in columns) + " | new |",
                      "|---|" + "---|" * len(columns) + "---|"])
        for key, row in rows[:MAX_ROWS]:
            lines.append("| %d | %s | %s |" % (key, " | ".join(c[1](row) for c in columns), "✔" if key in new else ""))
        if len(rows) > MAX_ROWS:
            lines.append("| … | %d more | |" % (len(rows) - MAX_ROWS))
        lines.extend(["", "</details>"])

    table("Quests", quests, [
        ("Title", lambda r: cell(r.get("title"))),
        ("Level", lambda r: cell("%s (from %s)" % (r.get("level", "?"), r.get("minLevel", "?")))),
        ("Giver", lambda r: cell(r.get("giverName") or r.get("giver"))),
        ("Where", lambda r: cell(where(r))),
    ], set(new_quests))
    table("Rares", rares, [
        ("Name", lambda r: cell(r.get("name"))),
        ("Level", lambda r: cell(r.get("level"))),
        ("Where", lambda r: cell(where(r))),
    ], set(new_rares))
    table("Dungeons and raids", instances, [
        ("Name", lambda r: cell(r.get("name"))),
        ("Size", lambda r: cell(r.get("size"))),
        ("Levels", lambda r: cell("%s-%s" % (r.get("min", "?"), r.get("max", "?")))),
    ], set(new_instances))
    table("Zone levels", zones, [
        ("Zone", lambda r: cell(r.get("name"))),
        ("Levels", lambda r: cell("%s-%s" % (r.get("min", "?"), r.get("max", "?")))),
    ], set())
    lines += footer(data)
    text = "\n".join(lines)
    if len(text) > COMMENT_LIMIT:
        text = text[:COMMENT_LIMIT].rsplit("\n", 1)[0] + "\n\n[…]"
    return text


def footer(data):
    lines = ["", "**What happens next:** a maintainer checks the report against the game, and the data ships "
                 "with a later update. conUI's Journal data still builds on EldoUI's, so it helps if you paste the "
                 "same block into [EldoUI's journal data form](%s) too." % UPSTREAM_FORM]
    if data is not None:
        dump = json.dumps(jsonable(data), ensure_ascii=False, sort_keys=True, default=str)
        if len(dump) < 30000:
            lines += ["", "<details><summary>The data as JSON (for the data tools)</summary>", "", "```json",
                      dump.replace("`", "'").replace("@", "@​"), "```", "", "</details>"]
    lines += ["", "_Read by `.github/workflows/journal.yml` (`tools/journal/journal_intake.py`)._"]
    return lines


def refusal():
    return "\n".join([MARKER, "**This report names Wowhead.** The Journal can only use what you saw in the game "
                               "yourself, not data from Wowhead or from another addon. If you did see it in the game, "
                               "edit the issue: describe what the game showed and leave Wowhead out. I read it again "
                               "when the issue changes.", ""] + footer(None))


def assess(body, known):
    """(the answer for an issue body, whether it needs more from the player)."""
    fields = form_fields(body)
    block = find_block(body)
    # The free text only: the form's own checkbox says "did not copy it from Wowhead".
    words = [text for name, text in fields.items() if name != RULES_FIELD] if fields else [body or ""]
    if any(COPIED.search(BLOCK.sub(" ", text)) for text in words):
        return refusal(), True
    if not block:
        quest_gone = fields.get("What kind of data") == "Quest gone" and re.search(r"\d", fields.get(IDS_FIELD, ""))
        return answer(fields, known), not quest_gone
    try:
        payload = decode(block)
    except ReportError as exc:
        return answer(fields, known, error=str(exc)), True
    try:
        return answer(fields, known, payload=payload), False
    except Exception:  # noqa: BLE001 - a block the addon never writes: say so, don't fail the run
        return answer(fields, known, error="The block holds data in a form the addon never writes."), True


def handle(body, known):
    """The answer for an issue body."""
    return assess(body, known)[0]


# ----------------------------------------------------------------------
# GitHub
# ----------------------------------------------------------------------
def post(repo, token, number_, body, needs_info=False, labels=()):
    """Writes the answer as the bot's one comment on the issue and sets the labels.
    labels: the issue's labels from the event; the labels the issue has now
    are read again (another run may have changed them since)."""
    import watch_versions as W  # tools/ci: fetch() with retries and GitHub headers
    status, text = W.fetch("%s/repos/%s/issues/%d/labels?per_page=100" % (W.API, repo, number_), token)
    if status == 200:
        labels = tuple(label.get("name") for label in json.loads(text) if isinstance(label, dict))
    want = [LABEL] + ([NEEDS_INFO] if needs_info else [])
    for name, color, about in ((LABEL, "c5def5", "Journal data report (Report new content)"),
                               (NEEDS_INFO, "fbca04", "The report needs more from the player")):
        if name in want and name not in labels:
            W.fetch("%s/repos/%s/labels" % (W.API, repo), token, method="POST",
                    data={"name": name, "color": color, "description": about})
    missing = [name for name in want if name not in labels]
    if missing:
        status, text = W.fetch("%s/repos/%s/issues/%d/labels" % (W.API, repo, number_), token, method="POST",
                               data={"labels": missing})
        if status != 200:
            raise RuntimeError("GitHub, labels: HTTP %d %s" % (status, text[:200]))
    if not needs_info and NEEDS_INFO in labels:
        W.fetch("%s/repos/%s/issues/%d/labels/%s" % (W.API, repo, number_, NEEDS_INFO), token, method="DELETE")
    page, mine = 1, None
    while mine is None:
        status, text = W.fetch("%s/repos/%s/issues/%d/comments?per_page=100&page=%d" % (W.API, repo, number_, page),
                               token)
        if status != 200:
            raise RuntimeError("GitHub, comments: HTTP %d" % status)
        batch = json.loads(text)
        for comment in batch:
            user = comment.get("user") or {}
            if MARKER in (comment.get("body") or "") and user.get("type") == "Bot" and user.get("login") == BOT:
                mine = comment
                break
        if len(batch) < 100:
            break
        page += 1
    if mine:
        status, text = W.fetch("%s/repos/%s/issues/comments/%d" % (W.API, repo, mine["id"]), token, method="PATCH",
                               data={"body": body})
        ok = status == 200
    else:
        status, text = W.fetch("%s/repos/%s/issues/%d/comments" % (W.API, repo, number_), token, method="POST",
                               data={"body": body})
        ok = status == 201
    if not ok:
        raise RuntimeError("GitHub, comment: HTTP %d %s" % (status, text[:200]))


def main(argv=None):
    parser = argparse.ArgumentParser(description="Read a journal data report.")
    parser.add_argument("file", nargs="?", help="a file with the block or the issue body")
    parser.add_argument("--event", help="the GitHub event file (issues)")
    parser.add_argument("--post", action="store_true", help="write the answer as a comment on the issue")
    args = parser.parse_args(argv)
    labels = ()
    if args.event:
        with open(args.event, encoding="utf-8") as fh:
            issue = json.load(fh).get("issue") or {}
        body, number_ = issue.get("body") or "", issue.get("number")
        labels = tuple(label.get("name") for label in issue.get("labels") or () if isinstance(label, dict))
    elif args.file:
        with open(args.file, encoding="utf-8") as fh:
            body, number_ = fh.read(), None
    else:
        parser.error("give a file or --event")
    text, needs_info = assess(body, known_ids())
    if args.post:
        token, repo = os.environ.get("GITHUB_TOKEN"), os.environ.get("GITHUB_REPOSITORY")
        if not (token and repo and number_):
            sys.exit("--post needs GITHUB_TOKEN, GITHUB_REPOSITORY and an issue event")
        post(repo, token, int(number_), text, needs_info, labels)
        print("answered issue #%d%s" % (int(number_), " (needs info)" if needs_info else ""))
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main())
