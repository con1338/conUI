#!/usr/bin/env python3
"""classic-db watcher: is there a newer classic-db than the one the loot data
is made from, and what does it change that the generators read?

  python3 tools/lootdata/watch_lootdata.py                    # dry run: print the issue text
  python3 tools/lootdata/watch_lootdata.py --build            # also build the new commit and compare
  python3 tools/lootdata/watch_lootdata.py --report r.json    # write the report for --from-report
  python3 tools/lootdata/watch_lootdata.py --status           # new? build? anything for the issue job?
  python3 tools/lootdata/watch_lootdata.py --issues --from-report r.json   # the issue job (GitHub Actions)

1. `git ls-remote <remote> HEAD` against LD.commit in EldoUI_LootData/Core.lua.
2. Another HEAD: both commits are fetched into a work folder (--work, default a
   temporary one), with history back to a day before the older one, so
   `git rev-list` tells whether HEAD is newer (a descendant), older (an
   ancestor: an error) or apart from LD.commit (diverged, e.g. a force push:
   said plainly in the report). `git diff --name-status -M` lists the update
   files (Updates/[0-9]*.sql, Updates/Instances/[0-9]*.sql) that are new,
   renamed (their load order changed), changed or gone, and the other
   sources of the loot data (Full_DB/, the German and Chinese locales,
   OtherLocales_cmangos_fixes.sql). Every new, changed or renamed update file
   is read whole as HEAD has it, a removed one as LD.commit had it: a changed
   line in the middle of a long INSERT has no keyword of its own. Each UPDATE,
   INSERT, REPLACE, DELETE, TRUNCATE, ALTER, CREATE, DROP and RENAME TABLE
   names a table; the report lists the tables the generators read (TABLES of
   tools/lootdata/gen/*.py) and only counts the others. So the counts are of
   statements in those files, not of changed statements.
3. --build: tools/lootdata/build_db.sh builds the new commit (MariaDB, network
   to wago.tools) and `generate.py --check` gives the changed lines per data
   file. A failed build or generator is in the report and makes the run red.

Every subprocess (git, build_db.sh, generate.py) runs without GITHUB_TOKEN
and the other GITHUB_*/ACTIONS_* variables and secrets: classic-db's SQL and
files are not ours.

Issues (label LABEL): one issue per LD.commit. Open, it follows the newest
HEAD; closed, it stays closed and its text is updated quietly; no second
issue for the same LD.commit. Open issues of an older LD.commit are closed
with a short comment once LD.commit has moved on. In GitHub Actions this is
two jobs: --status and --report (no issue rights; the build runs classic-db's
SQL) and then --issues --from-report (issue rights; it reads only the report,
no git and no SQL). Without --issues nothing is written to GitHub; with
--from-report the run prints what it would do.

Exit codes: 0 done; 1 a problem (classic-db or GitHub not reachable, HEAD
older than LD.commit, the build or the generator failed, a broken report).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import argparse
import collections
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools", "ci"))
sys.dont_write_bytecode = True

import generate  # noqa: E402  tools/lootdata/generate.py: GENERATORS and their TABLES
import gh_issues  # noqa: E402  tools/ci/gh_issues.py: shared with the Forever watcher

REMOTE = "https://github.com/cmangos/classic-db"
WEB = "https://github.com/cmangos/classic-db"
LABEL = "classic-db"
LABEL_COLOR = "1d76db"
LABEL_TEXT = "Neuer Stand von cmangos/classic-db für die Loot-Daten (classic-db-Wächter)"
MARKER = "lootdata-watch"
UPDATE_DIRS = ("Updates", "Updates/Instances")
# The other files build_db.sh loads (a prefix or a file).
OTHER_SOURCES = ("Full_DB/", "locales/German/", "locales/Chinese/", "locales/OtherLocales_cmangos_fixes.sql")
MAX_LIST = 40
BODY_LIMIT = 60000
TITLE_LIMIT = 250
GIT_ENV = {"GIT_LFS_SKIP_SMUDGE": "1", "GIT_TERMINAL_PROMPT": "0"}
SHA = re.compile(r"[0-9a-f]{40}$")


class WatchError(Exception):
    """classic-db could not be read (network, git); the message says why."""


# ----------------------------------------------------------------------
# What we read
# ----------------------------------------------------------------------
def read_tables():
    """The world tables the generators read: the TABLES of every module in
    tools/lootdata/gen/ (generate.py imports them all). Locale and client
    tables (de., zh., client.) are not in the update files."""
    found = set()
    for name, module in list(sys.modules.items()):
        if name.startswith("gen.") and hasattr(module, "TABLES"):
            found.update(t for t in module.TABLES if "." not in t)
    return found


def data_commit(folder):
    """LD.commit in <folder>/Core.lua."""
    path = os.path.join(folder, "Core.lua")
    with open(path, encoding="utf-8") as fh:
        match = re.search(r'^LD\.commit\s*=\s*"([0-9a-f]{40})"', fh.read(), re.M)
    if not match:
        raise WatchError("%s has no LD.commit" % path)
    return match.group(1)


def is_new(base, head):
    """Is head another commit than base? (A full sha, any case.)"""
    return head.strip().lower() != base.strip().lower()


# ----------------------------------------------------------------------
# Subprocesses
# ----------------------------------------------------------------------
SECRET_NAME = re.compile(r"TOKEN|SECRET|PASSWORD|CREDENTIAL", re.I)


def safe_env(extra=None):
    """os.environ without GITHUB_TOKEN, GH_TOKEN, every GITHUB_* and ACTIONS_*
    variable and anything named like a secret: what classic-db's SQL and
    files may run next to."""
    env = {k: v for k, v in os.environ.items()
           if not (k.startswith(("GITHUB_", "ACTIONS_", "RUNNER_TOKEN")) or k == "GH_TOKEN" or SECRET_NAME.search(k))}
    env.update(extra or {})
    return env


def git(*args, cwd=None):
    try:
        result = subprocess.run(["git"] + list(args), cwd=cwd, env=safe_env(GIT_ENV), capture_output=True,
                                timeout=900)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise WatchError("git %s: %s" % (args[0], exc))
    if result.returncode != 0:
        raise WatchError("git %s: %s" % (" ".join(args[:2]), result.stderr.decode("utf-8", "replace").strip()[-400:]))
    return result.stdout.decode("utf-8", "replace")


def run(cmd, timeout=1800):
    try:
        result = subprocess.run(cmd, capture_output=True, timeout=timeout, env=safe_env())
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 2, str(exc)
    return result.returncode, (result.stdout + result.stderr).decode("utf-8", "replace")


# ----------------------------------------------------------------------
# git
# ----------------------------------------------------------------------
def remote_head(remote):
    out = git("ls-remote", remote, "HEAD")
    match = re.match(r"([0-9a-f]{40})\tHEAD$", out.strip(), re.M)
    if not match:
        raise WatchError("git ls-remote %s HEAD: no HEAD in %r" % (remote, out[:200]))
    return match.group(1)


def fetch_pair(work, remote, base, head):
    """Both commits into the repository in work (made if needed), with
    history back to a day before the older one; HEAD is checked out and
    clean, so build_db.sh can build it. -> {sha: (date, subject)}."""
    if not os.path.isdir(os.path.join(work, ".git")):
        os.makedirs(work, exist_ok=True)
        git("init", "-q", work)
    git("fetch", "-q", "--depth", "1", "--no-tags", remote, base, head, cwd=work)
    stamps = [int(git("log", "-1", "--format=%ct", sha, cwd=work).strip()) for sha in (base, head)]
    since = time.strftime("%Y-%m-%d %H:%M:%S +0000", time.gmtime(min(stamps) - 86400))
    git("fetch", "-q", "--shallow-since=" + since, "--no-tags", remote, base, head, cwd=work)
    git("checkout", "-q", "--detach", "--force", head, cwd=work)
    git("clean", "-q", "-d", "-f", "-x", cwd=work)
    info = {}
    for sha in (base, head):
        date, _, subject = git("log", "-1", "--format=%cs%x09%s", sha, cwd=work).strip().partition("\t")
        info[sha] = (date, subject)
    return info


def relation(work, base, head):
    """("ahead", commits) when HEAD descends from base, ("behind", commits)
    when it is an ancestor of base, ("diverged", None) otherwise, after
    fetch_pair() fetched enough history."""
    if not is_new(base, head):
        return ("same", 0)
    if base in git("rev-list", head, cwd=work).split():
        return ("ahead", int(git("rev-list", "--count", "%s..%s" % (base, head), cwd=work)))
    if head in git("rev-list", base, cwd=work).split():
        return ("behind", int(git("rev-list", "--count", "%s..%s" % (head, base), cwd=work)))
    return ("diverged", None)


def update_dir(path):
    """The folder of UPDATE_DIRS an update file ([0-9]*.sql) sits in directly, or None."""
    folder, name = os.path.split(path)
    if folder in UPDATE_DIRS and re.match(r"[0-9][^/]*\.sql$", name):
        return folder
    return None


def other_source(path):
    return any(path == s or (s.endswith("/") and path.startswith(s)) for s in OTHER_SOURCES)


def classify(name_status):
    """`git diff --name-status -M` lines -> (files, sources).
    files: {folder: {"added": [path], "renamed": [(old, new, score)],
    "changed": [path], "removed": [path]}} for the update files; a rename
    into the folder from elsewhere counts as new, one out of it as removed.
    sources: [(status letter, path)] of OTHER_SOURCES."""
    files = {d: {"added": [], "renamed": [], "changed": [], "removed": []} for d in UPDATE_DIRS}
    sources = []
    for line in name_status.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        status = parts[0]
        if status.startswith("R") and len(parts) == 3:
            old, new = parts[1], parts[2]
            score = int(status[1:] or 0)
            if other_source(new) or other_source(old):
                sources.append(("R", new if other_source(new) else old))
            to, frm = update_dir(new), update_dir(old)
            if to and frm:
                files[to]["renamed"].append((old, new, score))
            elif to:
                files[to]["added"].append(new)
            elif frm:
                files[frm]["removed"].append(old)
            continue
        path = parts[-1]
        if other_source(path):
            sources.append((status[:1], path))
        folder = update_dir(path)
        key = {"A": "added", "M": "changed", "D": "removed"}.get(status[:1])
        if folder and key:
            files[folder][key].append(path)
    return files, sources


def sql_texts(work, base, head, files):
    """{path: SQL text} of the update files: new, changed and renamed ones as
    HEAD has them, removed ones as base had them."""
    texts = {}
    for folder in UPDATE_DIRS:
        f = files[folder]
        for path in f["added"] + f["changed"] + [new for _old, new, _s in f["renamed"]]:
            texts[path] = git("show", "%s:%s" % (head, path), cwd=work)
        for path in f["removed"]:
            texts["%s (entfernt)" % path] = git("show", "%s:%s" % (base, path), cwd=work)
    return texts


# ----------------------------------------------------------------------
# SQL
# ----------------------------------------------------------------------
STATEMENT = re.compile(
    r"\b(?:UPDATE(?:\s+LOW_PRIORITY)?(?:\s+IGNORE)?|INSERT(?:\s+IGNORE)?(?:\s+INTO)?|REPLACE(?:\s+INTO)?"
    r"|DELETE(?:\s+IGNORE)?\s+FROM|TRUNCATE(?:\s+TABLE)?|ALTER\s+TABLE"
    r"|CREATE(?:\s+TEMPORARY)?\s+TABLE(?:\s+IF\s+NOT\s+EXISTS)?|DROP(?:\s+TEMPORARY)?\s+TABLE(?:\s+IF\s+EXISTS)?"
    r"|RENAME\s+TABLE)\s+`?([A-Za-z_][A-Za-z0-9_]*)`?",
    re.I)
RENAMED_TO = re.compile(r"\bRENAME\s+TABLE\s+`?\w+`?\s+TO\s+`?([A-Za-z_][A-Za-z0-9_]*)`?", re.I)
DUPLICATE_KEY = re.compile(r"\bKEY\s*$", re.I)
# One pass from left to right: a quote inside a comment or "--" inside a
# string is no start of anything.
NOISE = re.compile(r"'(?:[^'\\]|\\.|'')*'|\"(?:[^\"\\]|\\.)*\"|/\*.*?\*/|--[^\n]*|#[^\n]*", re.S)
REQUIRED = re.compile(r"\brequired_(\w+)`?\s+(?:bit|tinyint|int)\b", re.I)
KEYWORDS = {"into", "from", "table", "ignore", "low_priority", "set", "select", "values", "if"}


def touched_tables(text):
    """Counter {table: statements} of the SQL text; strings and comments
    do not count (a quest text that says "update the ..." is no table), nor
    does ON DUPLICATE KEY UPDATE <column>."""
    text = NOISE.sub(lambda m: "''" if m.group(0)[:1] in "'\"" else " ", text)
    found = collections.Counter()
    for match in STATEMENT.finditer(text):
        if match.group(0)[:6].upper() == "UPDATE" and DUPLICATE_KEY.search(text, max(0, match.start() - 30),
                                                                           match.start()):
            continue
        table = match.group(1).lower()
        if table not in KEYWORDS:
            found[table] += 1
    for match in RENAMED_TO.finditer(text):
        found[match.group(1).lower()] += 1
    return found


def required_core(text):
    """The core update a db_version change requires (the last one named)."""
    names = REQUIRED.findall(text)
    return names[-1] if names else None


def tables_report(texts, ours):
    """-> (ours: {table: (statements, files)}, others: {table: (statements, files)})."""
    statements, files = collections.Counter(), collections.Counter()
    for _path, text in sorted(texts.items()):
        counts = touched_tables(text)
        statements.update(counts)
        files.update(counts.keys())
    mine = {t: (statements[t], files[t]) for t in statements if t in ours}
    other = {t: (statements[t], files[t]) for t in statements if t not in ours}
    return mine, other


# ----------------------------------------------------------------------
# The build of the new commit
# ----------------------------------------------------------------------
CHECK_TOTAL = re.compile(r"^classic-db (\w+): (\d+) of (\d+) files differ\.$", re.M)
CHECK_FILE = re.compile(r"^  (\S+) \((\w+|None)\): \+(\d+) -(\d+) lines(, only the first line)?$", re.M)
CHECK_WARNING = re.compile(r"^WARNING: (.*)$", re.M)


def parse_check(text):
    """generate.py --check output -> {"total": (differ, files) or None,
    "files": {path: (added, removed, only_the_first_line)}, "warnings": [text]}."""
    total = CHECK_TOTAL.search(text)
    return {
        "total": (int(total.group(2)), int(total.group(3))) if total else None,
        "files": {m.group(1): (int(m.group(3)), int(m.group(4)), bool(m.group(5)))
                  for m in CHECK_FILE.finditer(text)},
        "warnings": CHECK_WARNING.findall(text),
    }


def build_and_check(checkout, snap):
    """Build the checkout into snap and compare. -> {"check": parse_check(),
    "code": generate's exit code} or {"error": text}. Exit code 1 of
    generate.py is a difference or a warning, what a new commit brings; only
    2 (or anything else) is an error."""
    code, out = run(["bash", os.path.join(HERE, "build_db.sh"), checkout, snap])
    if code != 0:
        return {"error": "build_db.sh, exit code %d:\n%s" % (code, tail(out))}
    code, out = run([sys.executable, "-I", os.path.join(HERE, "generate.py"), "--db", snap, "--check",
                     "--lines", "0"])
    if code not in (0, 1):
        return {"error": "generate.py --check, exit code %d:\n%s" % (code, tail(out))}
    return {"check": parse_check(out), "code": code}


def tail(text, lines=15):
    return "\n".join(text.rstrip().splitlines()[-lines:])


# ----------------------------------------------------------------------
# Report
# ----------------------------------------------------------------------
def short(sha):
    return sha[:7]


def clean(text, limit=80):
    """Text from classic-db (a commit subject) for the issue."""
    return gh_issues.defang(text, limit)


def code(text, limit=120):
    """Text from classic-db (a file name) for inside backticks."""
    return gh_issues.code(text, limit)


def listing(items, limit):
    if len(items) > limit:
        return ", ".join(items[:limit]) + ", … (%d weitere)" % (len(items) - limit)
    return ", ".join(items)


SOURCE_STATUS = {"A": "neu", "M": "geändert", "D": "entfernt", "R": "umbenannt"}


def render(report, limit=MAX_LIST):
    """-> (title, body) of the issue; the body stays under BODY_LIMIT."""
    base, head = report["base"], report["head"]
    bdate, hdate = report["info"][base][0], report["info"][head][0]
    files = report["files"]
    kind, commits = report["relation"]
    title = "classic-db: neuer Stand %s (%s), Loot-Daten bei %s (%s)" % (short(head), hdate, short(base), bdate)
    lines = [
        "cmangos/classic-db hat einen neueren Stand als die Loot-Daten (`LD.commit` in "
        "`EldoUI_LootData/Core.lua`).",
        "",
        "| | Commit | Datum | Betreff |",
        "|---|---|---|---|",
        "| Loot-Daten | [`%s`](%s/commit/%s) | %s | %s |" % (short(base), WEB, base, bdate,
                                                       clean(report["info"][base][1])),
        "| classic-db HEAD | [`%s`](%s/commit/%s) | %s | %s |" % (short(head), WEB, head, hdate,
                                                            clean(report["info"][head][1])),
        "",
    ]
    if kind == "ahead":
        lines.append("HEAD ist %d Commits neuer. Alle Änderungen: %s/compare/%s...%s"
                     % (commits, WEB, short(base), short(head)))
    else:
        title = "classic-db: HEAD %s ist auseinandergelaufen mit den Loot-Daten (%s)" % (short(head), short(base))
        lines += ["**Auseinandergelaufen:** HEAD ist kein Nachfahre von `%s` (ein Force-Push oder ein "
                  "umgeschriebener Verlauf?). Der Vergleich unten ist der zwischen den beiden Ständen, nicht eine "
                  "Liste neuer Commits. Erst klären, welcher Stand gilt." % short(base),
                  "", "Unterschied: %s/compare/%s...%s" % (WEB, short(base), short(head))]
    lines += ["", "**Update-Dateien**", "",
              "| Ordner | neu | umbenannt | geändert | entfernt |", "|---|---|---|---|---|"]
    for folder in UPDATE_DIRS:
        f = files[folder]
        lines.append("| `%s/` | %d | %d | %d | %d |" % (folder, len(f["added"]), len(f["renamed"]),
                                                       len(f["changed"]), len(f["removed"])))
    for key, label in (("added", "Neu"), ("changed", "Geändert"), ("removed", "Entfernt")):
        paths = [p for folder in UPDATE_DIRS for p in files[folder][key]]
        if paths:
            lines += ["", "%s: %s" % (label, listing(["`%s`" % code(os.path.basename(p)) for p in paths],
                                                   limit))]
    renamed = [(o, n) for folder in UPDATE_DIRS for o, n, _s in files[folder]["renamed"]]
    if renamed:
        lines += ["", "Umbenannt, **Ladereihenfolge geändert**: " + listing(
            ["`%s` → `%s`" % (code(os.path.basename(o)), code(os.path.basename(n)))
             for o, n in renamed], limit)]
    if report["sources"]:
        lines += ["", "**Weitere Quellen**, die `build_db.sh` lädt (nicht nach Tabellen ausgewertet):", "",
                  "| Datei | Änderung |", "|---|---|"]
        for status, path in report["sources"][:limit]:
            lines.append("| `%s` | %s |" % (code(path), SOURCE_STATUS.get(status, status)))
        if len(report["sources"]) > limit:
            lines.append("| … %d weitere | |" % (len(report["sources"]) - limit))
    lines += ["", "**Tabellen, die die Loot-Daten lesen** (Anweisungen UPDATE, INSERT, REPLACE, DELETE, TRUNCATE, "
              "ALTER, CREATE, DROP, RENAME TABLE in den neuen, geänderten und umbenannten Update-Dateien, ganz "
              "gelesen, und in den entfernten)", ""]
    ours, other = report["ours"], report["other"]
    if ours:
        lines += ["| Tabelle | Anweisungen | Dateien |", "|---|---|---|"]
        ordered = sorted(ours.items(), key=lambda kv: (-kv[1][0], kv[0]))
        for table, (n, k) in ordered[:limit]:
            lines.append("| `%s` | %d | %d |" % (code(table), n, k))
        if len(ordered) > limit:
            lines.append("| … %d weitere | | |" % (len(ordered) - limit))
    else:
        lines.append("Keine erkannt.")
    if other:
        lines += ["", "Andere Tabellen (lesen wir nicht): " + listing(
            ["`%s` (%d)" % (code(t), n) for t, (n, _k) in sorted(other.items(), key=lambda kv: (-kv[1][0], kv[0]))],
            limit)]
    if report.get("required"):
        lines += ["", "**db_version** verlangt jetzt `required_%s`: Core-Updates aus mangos-classic ansehen "
                  "(BAUPLAN, „Befunde aus P0“)." % code(report["required"])]
    build = report.get("build")
    if build is not None:
        lines += ["", "**Neubau mit `%s`** (`build_db.sh`, `generate.py --check`)" % short(head), ""]
        if "error" in build:
            lines += ["Gescheitert:", "", "```", build["error"][-3000:].replace("```", "'''"), "```"]
        else:
            check = build["check"]
            changed = check["files"]
            total = check["total"]
            header_only = sorted(p for p, (_a, _r, first) in changed.items() if first)
            content = {p: v for p, v in changed.items() if not v[2]}
            lines.append("%d von %d Dateien ändern sich im Inhalt, %d nur in der ersten Zeile (dem Commit)."
                         % (len(content), total[1] if total else len(changed), len(header_only)))
            if content:
                lines += ["", "| Datei | + Zeilen | − Zeilen |", "|---|---|---|"]
                for path, (added, removed, _first) in sorted(content.items()):
                    lines.append("| `%s` | %d | %d |" % (code(path), added, removed))
            if header_only:
                lines += ["", "Nur die erste Zeile: " + listing(["`%s`" % code(p) for p in header_only], limit)]
            if check["warnings"]:
                lines += ["", "Warnungen des Generators (beim Wechsel erwartet, z. B. `overrides/version.json` oder "
                          "`snapshotCount`; die anderen ansehen):"]
                lines += ["- %s" % clean(w, 300) for w in check["warnings"][:limit]]
                if len(check["warnings"]) > limit:
                    lines.append("- … %d weitere" % (len(check["warnings"]) - limit))
    lines += [
        "",
        "**Was tun**",
        "- Nicht automatisch übernehmen: Ein neuer Stand braucht einen Blick ins Spiel. Der Wechsel ist ein eigenes "
        "Paket (`tools/lootdata/BAUPLAN.md`, „Offene Punkte für das Update-Paket“).",
        "- Lokal: classic-db am neuen Commit holen, `tools/lootdata/build_db.sh <checkout> <snap>`, dann "
        "`python3 tools/lootdata/generate.py --db <snap> --check --lines 50`.",
        "- Danach (neues `Items.lua`): `python3 tools/forever/generate.py --only item_overlay`.",
        "",
        "_Gemeldet von `tools/lootdata/watch_lootdata.py` (`.github/workflows/lootdata.yml`). Dieses Issue folgt "
        "dem neuesten HEAD, auch geschlossen; nach einem Wechsel von `LD.commit` schließt der Wächter es._",
        gh_issues.marker(MARKER, "%s..%s" % (base, head)),
    ]
    body = "\n".join(lines)
    if len(body) > BODY_LIMIT:
        if limit > 5:
            return render(report, limit=max(5, limit // 3))
        # Even short lists too long (a huge build error): cut, keep the marker.
        marker = lines[-1]
        body = body[:BODY_LIMIT - len(marker) - 40] + "\n\n… (gekürzt)\n" + marker
    return title, body


# ----------------------------------------------------------------------
# Issues
# ----------------------------------------------------------------------
def issue_state(issue):
    """(base, head) of the issue's marker, or None."""
    for value in gh_issues.markers(issue, MARKER):
        base, sep, head = value.partition("..")
        if sep and base and head:
            return base.lower(), head.lower()
    return None


def plan_issues(issues, base, head, new):
    """[(action, issue)] for the issues of LABEL: ("close", issue) for each
    open one of another LD.commit; for this one, when HEAD is new: ("create",
    None) without an issue, ("none", issue) when its HEAD is the same,
    ("update", issue) when it is open, ("update_closed", issue) when it is
    closed (the text only; it stays closed). One issue per LD.commit: an open
    one wins, else the newest."""
    base, head = base.lower(), head.lower()
    marked = [(issue, issue_state(issue)) for issue in issues]
    marked = [(issue, state) for issue, state in marked if state]
    actions = [("close", issue) for issue, state in marked if state[0] != base and issue.get("state") == "open"]
    if new:
        mine = [(issue, state) for issue, state in marked if state[0] == base]
        mine.sort(key=lambda m: (m[0].get("state") != "open", -int(m[0].get("number") or 0)))
        if not mine:
            actions.append(("create", None))
        else:
            issue, state = mine[0]
            if state[1] == head:
                actions.append(("none", issue))
            else:
                actions.append(("update" if issue.get("state") == "open" else "update_closed", issue))
    return actions


def close_comment(base):
    return ("Die Loot-Daten sind jetzt bei classic-db `%s` (`LD.commit`); dieses Issue gehört zu einem älteren Stand. "
            "Geschlossen vom classic-db-Wächter." % short(base))


# ----------------------------------------------------------------------
# Report file (job A -> job B)
# ----------------------------------------------------------------------
def write_report(path, data):
    os.makedirs(os.path.dirname(os.path.abspath(path)), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        json.dump(data, fh, indent=1, sort_keys=True, ensure_ascii=False)
        fh.write("\n")
    if data.get("body"):
        with open(os.path.splitext(path)[0] + ".md", "w", encoding="utf-8", newline="\n") as fh:
            fh.write("# %s\n\n%s\n" % (data["title"], data["body"]))


def read_report(path):
    """The report of --report, checked: it comes from the job that ran
    classic-db's SQL. ValueError for anything that does not fit."""
    with open(path, encoding="utf-8") as fh:
        data = json.load(fh)
    if not isinstance(data, dict) or data.get("format") != 1:
        raise ValueError("%s: not a report (format 1)" % path)
    for key in ("base", "head"):
        if not isinstance(data.get(key), str) or not SHA.match(data[key]):
            raise ValueError("%s: %s is not a commit" % (path, key))
    if not isinstance(data.get("new"), bool):
        raise ValueError("%s: new is not true or false" % path)
    if data["new"]:
        title, body = data.get("title"), data.get("body")
        if not (isinstance(title, str) and isinstance(body, str) and title and body):
            raise ValueError("%s: a new HEAD without title and body" % path)
        if len(title) > TITLE_LIMIT or len(body) > BODY_LIMIT + 100:
            raise ValueError("%s: title or body too long" % path)
        if gh_issues.marker(MARKER, "%s..%s" % (data["base"], data["head"])) not in body:
            raise ValueError("%s: the body has no marker for %s..%s" % (path, short(data["base"]), short(data["head"])))
    return data


# ----------------------------------------------------------------------
def main(argv=None):
    parser = argparse.ArgumentParser(description="Is there a newer classic-db than the loot data's?")
    parser.add_argument("--issues", action="store_true", help="open, update or close issues (needs GITHUB_TOKEN, "
                        "GITHUB_REPOSITORY); with --from-report")
    parser.add_argument("--from-report", metavar="FILE", help="take base, HEAD and the issue text from a report")
    parser.add_argument("--report", metavar="FILE", help="write the report (JSON, and the text as .md)")
    parser.add_argument("--status", action="store_true", help="only: is HEAD new, is a build needed, is there "
                        "anything for the issue job (GITHUB_OUTPUT: new, build, todo); reads issues if it can")
    parser.add_argument("--build", action="store_true", help="build the new commit (build_db.sh) and compare")
    parser.add_argument("--work", help="folder for the classic-db clone and the snapshot (default: temporary)")
    parser.add_argument("--remote", default=REMOTE, help="classic-db repository (default: %(default)s)")
    parser.add_argument("--data", default=os.path.join(ROOT, "EldoUI_LootData"), help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    if args.issues and not args.from_report:
        parser.error("--issues needs --from-report (the issue job runs no git and no SQL)")

    token = os.environ.get("GITHUB_TOKEN") or None
    repo = os.environ.get("GITHUB_REPOSITORY")
    if args.issues and not (token and repo):
        sys.exit("--issues needs GITHUB_TOKEN and GITHUB_REPOSITORY")
    problems, summary = [], []
    if args.from_report:
        file_issues(args, token, repo, problems, summary)
    elif args.status:
        status(args, token, repo, problems, summary)
    else:
        work = args.work or tempfile.mkdtemp(prefix="lootdata-watch.")
        try:
            watch(args, work, problems, summary)
        finally:
            if not args.work:
                shutil.rmtree(work, ignore_errors=True)
    print("\n".join(summary))
    step_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if step_summary:
        with open(step_summary, "a", encoding="utf-8") as fh:
            fh.write("### classic-db-Wächter\n\n" + "\n".join(summary) + "\n\n")
            for problem in problems:
                fh.write("- **Fehler:** %s\n" % problem.replace("\n", " "))
    for problem in problems:
        print("::error title=classic-db-Wächter::%s" % problem.replace("\n", " "))
    return 1 if problems else 0


def set_output(**values):
    path = os.environ.get("GITHUB_OUTPUT")
    for key, value in values.items():
        print("%s=%s" % (key, value))
    if path:
        with open(path, "a", encoding="utf-8") as fh:
            for key, value in values.items():
                fh.write("%s=%s\n" % (key, value))


def status(args, token, repo, problems, summary):
    """--status: new = HEAD is another commit; build = new and the issue
    needs a (new) text; todo = the issue job has something to do."""
    try:
        base = data_commit(args.data)
        head = remote_head(args.remote)
    except (OSError, WatchError) as exc:
        problems.append(str(exc))
        return
    new = is_new(base, head)
    summary.append("Loot-Daten: classic-db `%s`; HEAD: `%s`%s." % (short(base), short(head),
                                                                   "" if new else " (derselbe)"))
    actions = None
    if token and repo:
        try:
            actions = plan_issues(gh_issues.list_issues(repo, token, LABEL), base, head, new)
        except RuntimeError as exc:
            problems.append(str(exc))
            return
    if actions is None:
        # Issues not readable here: build whenever HEAD is new.
        build, todo = new, new
    else:
        build = any(a in ("create", "update", "update_closed") for a, _i in actions)
        todo = build or any(a == "close" for a, _i in actions)
        for action, issue in actions:
            summary.append("- geplant: %s%s" % (action, " #%s" % issue.get("number") if issue else ""))
    set_output(new=str(new).lower(), build=str(build).lower(), todo=str(todo).lower())


def watch(args, work, problems, summary):
    try:
        base = data_commit(args.data)
        head = remote_head(args.remote)
    except (OSError, WatchError) as exc:
        problems.append(str(exc))
        return
    summary.append("Loot-Daten: classic-db `%s`; HEAD von %s: `%s`." % (short(base), args.remote, short(head)))
    data = {"format": 1, "base": base, "head": head, "new": False, "title": None, "body": None}
    if not is_new(base, head):
        summary.append("Nichts Neues: die Loot-Daten sind auf dem neuesten Stand.")
        if args.report:
            write_report(args.report, data)
        return
    clone = os.path.join(work, "classic-db")
    try:
        info = fetch_pair(clone, args.remote, base, head)
        rel = relation(clone, base, head)
        if rel[0] == "behind":
            problems.append("classic-db HEAD %s is older than LD.commit %s (%d commits behind)"
                            % (short(head), short(base), rel[1]))
            return
        files, sources = classify(git("diff", "--name-status", "-M", "--no-color", base, head, cwd=clone))
        texts = sql_texts(clone, base, head, files)
    except WatchError as exc:
        problems.append(str(exc))
        return
    ours, other = tables_report(texts, read_tables())
    report = {"base": base, "head": head, "info": info, "relation": rel, "files": files, "sources": sources,
              "ours": ours, "other": other, "required": required_core("\n".join(texts.values()))}
    if args.build:
        report["build"] = build_and_check(clone, os.path.join(work, "snap"))
        if "error" in report["build"]:
            problems.append("Neubau von %s gescheitert (siehe Bericht)" % short(head))
    title, body = render(report)
    data.update(new=True, title=title, body=body, relation=list(rel))
    if args.report:
        write_report(args.report, data)
        summary.append("- Bericht: %s (%s)" % (args.report, title))
    else:
        print("# %s\n\n%s\n" % (title, body))
        summary.append("- %s (Trockenlauf, kein Issue)" % title)


def file_issues(args, token, repo, problems, summary):
    """--from-report: the issue job. No git, no SQL: the report and GitHub."""
    try:
        data = read_report(args.from_report)
        base = data_commit(args.data)
    except (OSError, ValueError, WatchError) as exc:
        problems.append(str(exc))
        return
    if data["base"] != base:
        problems.append("the report is for LD.commit %s, Core.lua names %s" % (short(data["base"]), short(base)))
        return
    head = data["head"]
    # Defence in depth: the text came from the job that ran classic-db's SQL.
    title = gh_issues.neutralize(data["title"] or "")
    body = gh_issues.neutralize(data["body"] or "")
    summary.append("Bericht: classic-db `%s` → HEAD `%s`%s." % (short(base), short(head),
                                                                "" if data["new"] else " (derselbe)"))
    if not args.issues:
        summary.append("- Trockenlauf: Issues nicht gelesen und nicht geschrieben.")
        if data["new"]:
            print("# %s\n\n%s\n" % (title, body))
        return
    try:
        actions = plan_issues(gh_issues.list_issues(repo, token, LABEL), base, head, data["new"])
        if any(a in ("create", "update", "update_closed") for a, _i in actions):
            gh_issues.ensure_label(repo, token, LABEL, LABEL_COLOR, LABEL_TEXT)
        for action, issue in actions:
            if action == "close":
                url = gh_issues.close_issue(repo, token, issue["number"], close_comment(base))
                summary.append("- geschlossen (älterer Stand): %s" % url)
            elif action == "create":
                url = gh_issues.create_issue(repo, token, title, body, LABEL)
                summary.append("- neu: [%s](%s)" % (title, url))
            elif action in ("update", "update_closed"):
                url = gh_issues.update_issue(repo, token, issue["number"], title, body)
                summary.append("- aktualisiert%s: [%s](%s)" % (" (bleibt geschlossen)" if action == "update_closed"
                                                               else "", title, url))
            else:
                summary.append("- schon gemeldet: #%s (%s)" % (issue.get("number"), issue.get("state")))
    except RuntimeError as exc:
        problems.append("issues: %s" % exc)


if __name__ == "__main__":
    sys.exit(main())
