#!/usr/bin/env python3
"""classic-db watcher: is there a newer classic-db than the one the loot data
is made from, and what does it change that the generators read?

  python3 tools/lootdata/watch_lootdata.py                   # dry run: print the issue text
  python3 tools/lootdata/watch_lootdata.py --build           # also build the new commit and compare
  python3 tools/lootdata/watch_lootdata.py --issues --build  # open or update the issue (GitHub Actions)

1. `git ls-remote <remote> HEAD` against LD.commit in EldoUI_LootData/Core.lua.
   The same commit: nothing to do (exit 0).
2. A newer HEAD: both commits are fetched with --depth 1 into a work folder
   (--work, default a temporary one), and `git diff --name-status` lists the
   update files (Updates/[0-9]*.sql, Updates/Instances/[0-9]*.sql) that are
   new, renamed, changed or gone. Only those files are read: new ones whole,
   changed ones by their added lines. Every UPDATE, INSERT, REPLACE, DELETE,
   TRUNCATE and ALTER names a table; the report lists the tables the
   generators read (TABLES of tools/lootdata/gen/*.py) and only counts the
   others.
3. With --build: tools/lootdata/build_db.sh builds the new commit (MariaDB,
   network to wago.tools for the client table) and
   `generate.py --db <new snapshot> --check` gives the changed lines per
   data file. A failed build or generator is in the issue and makes the run
   red (exit 1); differences and warnings are what a new commit brings.

--issues needs GITHUB_TOKEN and GITHUB_REPOSITORY. One open issue per state
(label LABEL): the marker names LD.commit (base) and the HEAD it reports.
An open issue of the same base is updated when HEAD moves on and left alone
when HEAD is the same; a closed one of the same base and HEAD stays closed
(the run files nothing); a closed one with an older HEAD gets a new issue.
Nothing is committed and no pull request opened: a new classic-db state
needs a look in the game (tools/lootdata/BAUPLAN.md, "Offene Punkte für das
Update-Paket").

Exit codes: 0 done (nothing new, the issue written, or the dry run's text
printed); 1 a problem (classic-db or GitHub not reachable, HEAD older than
LD.commit, the build or the generator failed).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import argparse
import collections
import os
import re
import shutil
import subprocess
import sys
import tempfile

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
MAX_LIST = 40
BODY_LIMIT = 60000
GIT_ENV = {"GIT_LFS_SKIP_SMUDGE": "1", "GIT_TERMINAL_PROMPT": "0"}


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
# git
# ----------------------------------------------------------------------
def git(*args, cwd=None):
    env = dict(os.environ, **GIT_ENV)
    try:
        result = subprocess.run(["git"] + list(args), cwd=cwd, env=env, capture_output=True, timeout=900)
    except (OSError, subprocess.TimeoutExpired) as exc:
        raise WatchError("git %s: %s" % (args[0], exc))
    if result.returncode != 0:
        raise WatchError("git %s: %s" % (" ".join(args[:2]), result.stderr.decode("utf-8", "replace").strip()[-400:]))
    return result.stdout.decode("utf-8", "replace")


def remote_head(remote):
    out = git("ls-remote", remote, "HEAD")
    match = re.match(r"([0-9a-f]{40})\tHEAD$", out.strip(), re.M)
    if not match:
        raise WatchError("git ls-remote %s HEAD: no HEAD in %r" % (remote, out[:200]))
    return match.group(1)


def fetch_pair(work, remote, base, head):
    """Both commits with --depth 1 into the repository in work (made if
    needed); HEAD is checked out, so build_db.sh can build it. -> {sha:
    (date, subject)}."""
    if not os.path.isdir(os.path.join(work, ".git")):
        os.makedirs(work, exist_ok=True)
        git("init", "-q", work)
    git("fetch", "-q", "--depth", "1", "--no-tags", remote, base, head, cwd=work)
    git("checkout", "-q", "--detach", "--force", head, cwd=work)
    git("clean", "-q", "-d", "-f", "-x", cwd=work)
    info = {}
    for sha in (base, head):
        date, _, subject = git("log", "-1", "--format=%cs%x09%s", sha, cwd=work).strip().partition("\t")
        info[sha] = (date, subject)
    return info


def update_dir(path):
    """The folder of UPDATE_DIRS an update file sits in directly, or None."""
    folder, name = os.path.split(path)
    if folder in UPDATE_DIRS and re.match(r"[0-9].*\.sql$", name):
        return folder
    return None


def classify(name_status):
    """`git diff --name-status -M` lines -> {folder: {"added": [path],
    "renamed": [(old, new, score)], "changed": [path], "removed": [path]}}
    for the update files. A rename into the folder from elsewhere counts as
    new; one with changed content (score < 100) also as changed."""
    out = {d: {"added": [], "renamed": [], "changed": [], "removed": []} for d in UPDATE_DIRS}
    for line in name_status.splitlines():
        parts = line.split("\t")
        if len(parts) < 2:
            continue
        status = parts[0]
        if status.startswith("R") and len(parts) == 3:
            old, new = parts[1], parts[2]
            score = int(status[1:] or 0)
            folder = update_dir(new)
            if folder is None:
                if update_dir(old):
                    out[update_dir(old)]["removed"].append(old)
                continue
            if update_dir(old) is None:
                out[folder]["added"].append(new)
                continue
            out[folder]["renamed"].append((old, new, score))
            continue
        path = parts[-1]
        folder = update_dir(path)
        if folder is None:
            continue
        key = {"A": "added", "M": "changed", "D": "removed"}.get(status[:1])
        if key:
            out[folder][key].append(path)
    return out


def changed_sql(work, base, head, files):
    """{path: SQL text to scan}: a new file whole, a changed or renamed one
    by its added lines."""
    texts = {}
    for folder in UPDATE_DIRS:
        for path in files[folder]["added"]:
            texts[path] = git("show", "%s:%s" % (head, path), cwd=work)
        changed = list(files[folder]["changed"])
        changed += [new for old, new, score in files[folder]["renamed"] if score < 100]
        for path in changed:
            olds = [old for old, new, _s in files[folder]["renamed"] if new == path]
            diff = git("diff", "-U0", "--no-color", "-M", base, head, "--", *(olds + [path]), cwd=work)
            texts[path] = "\n".join(line[1:] for line in diff.splitlines()
                                    if line.startswith("+") and not line.startswith("+++"))
    return texts


# ----------------------------------------------------------------------
# SQL
# ----------------------------------------------------------------------
STATEMENT = re.compile(
    r"\b(?:UPDATE(?:\s+IGNORE)?|INSERT(?:\s+IGNORE)?\s+INTO|INSERT(?:\s+IGNORE)?|REPLACE(?:\s+INTO)?"
    r"|DELETE(?:\s+IGNORE)?\s+FROM|TRUNCATE(?:\s+TABLE)?|ALTER\s+TABLE)\s+`?([A-Za-z_][A-Za-z0-9_]*)`?",
    re.I)
# One pass from left to right: a quote inside a comment or "--" inside a
# string is no start of anything.
NOISE = re.compile(r"'(?:[^'\\]|\\.|'')*'|\"(?:[^\"\\]|\\.)*\"|/\*.*?\*/|--[^\n]*|#[^\n]*", re.S)
REQUIRED = re.compile(r"\brequired_(\w+)`?\s+(?:bit|tinyint|int)\b", re.I)
KEYWORDS = {"into", "from", "table", "ignore", "low_priority", "set", "select"}


def touched_tables(text):
    """Counter {table: statements} of the SQL text; strings and comments
    do not count (a quest text that says "update the ..." is no table)."""
    text = NOISE.sub(lambda m: "''" if m.group(0)[:1] in "'\"" else " ", text)
    found = collections.Counter()
    for match in STATEMENT.finditer(text):
        table = match.group(1).lower()
        if table not in KEYWORDS:
            found[table] += 1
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


def run(cmd, timeout=1800):
    try:
        result = subprocess.run(cmd, capture_output=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired) as exc:
        return 2, str(exc)
    return result.returncode, (result.stdout + result.stderr).decode("utf-8", "replace")


def build_and_check(checkout, snap):
    """Build the checkout into snap and compare. -> {"check": parse_check(),
    "code": generate's exit code} or {"error": text}. A test replaces it."""
    code, out = run(["bash", os.path.join(HERE, "build_db.sh"), checkout, snap])
    if code != 0:
        return {"error": "build_db.sh, exit code %d:\n%s" % (code, tail(out))}
    code, out = run([sys.executable, os.path.join(HERE, "generate.py"), "--db", snap, "--check", "--lines", "0"])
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


def render(report, limit=MAX_LIST):
    """-> (title, body) of the issue."""
    base, head = report["base"], report["head"]
    bdate, hdate = report["info"][base][0], report["info"][head][0]
    files = report["files"]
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
        "Alle Änderungen: %s/compare/%s...%s" % (WEB, short(base), short(head)),
        "",
        "**Update-Dateien**",
        "",
        "| Ordner | neu | umbenannt | geändert | entfernt |",
        "|---|---|---|---|---|",
    ]
    for folder in UPDATE_DIRS:
        f = files[folder]
        lines.append("| `%s/` | %d | %d | %d | %d |" % (folder, len(f["added"]), len(f["renamed"]),
                                                       len(f["changed"]), len(f["removed"])))
    new = [p for folder in UPDATE_DIRS for p in files[folder]["added"]]
    if new:
        lines += ["", "Neu: " + listing(["`%s`" % os.path.basename(p) for p in new], limit)]
    renamed = [(o, n) for folder in UPDATE_DIRS for o, n, _s in files[folder]["renamed"]]
    if renamed:
        lines += ["", "Umbenannt: " + listing(["`%s` → `%s`" % (os.path.basename(o), os.path.basename(n))
                                               for o, n in renamed], limit)]
    lines += ["", "**Tabellen, die die Loot-Daten lesen** (Anweisungen in den neuen und geänderten "
              "Update-Dateien: UPDATE, INSERT, REPLACE, DELETE, TRUNCATE, ALTER)", ""]
    ours, other = report["ours"], report["other"]
    if ours:
        lines += ["| Tabelle | Anweisungen | Dateien |", "|---|---|---|"]
        ordered = sorted(ours.items(), key=lambda kv: (-kv[1][0], kv[0]))
        for table, (n, k) in ordered[:limit]:
            lines.append("| `%s` | %d | %d |" % (table, n, k))
        if len(ordered) > limit:
            lines.append("| … %d weitere | | |" % (len(ordered) - limit))
    else:
        lines.append("Keine: die neuen Update-Dateien ändern nichts, was die Generatoren lesen.")
    if other:
        lines += ["", "Andere Tabellen (lesen wir nicht): " + listing(
            ["`%s` (%d)" % (t, n) for t, (n, _k) in sorted(other.items(), key=lambda kv: (-kv[1][0], kv[0]))],
            limit)]
    if report.get("required"):
        lines += ["", "**db_version** verlangt jetzt `required_%s`: Core-Updates aus mangos-classic ansehen "
                  "(BAUPLAN, „Befunde aus P0“)." % report["required"]]
    build = report.get("build")
    if build is not None:
        lines += ["", "**Neubau mit `%s`** (`build_db.sh`, `generate.py --check`)" % short(head), ""]
        if "error" in build:
            lines += ["Gescheitert:", "", "```", build["error"][-3000:], "```"]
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
                    lines.append("| `%s` | %d | %d |" % (path, added, removed))
            if header_only:
                lines += ["", "Nur die erste Zeile: " + listing(["`%s`" % p for p in header_only], limit)]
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
        "_Gemeldet von `tools/lootdata/watch_lootdata.py` (`.github/workflows/lootdata.yml`). Ein neuerer HEAD "
        "aktualisiert dieses Issue, solange es offen ist._",
        gh_issues.marker(MARKER, "%s..%s" % (base, head)),
    ]
    body = "\n".join(lines)
    if len(body) > BODY_LIMIT and limit > 5:
        return render(report, limit=max(5, limit // 3))
    return title, body


def clean(text, limit=80):
    text = " ".join(str(text).split()).replace("|", "\\|")
    return text if len(text) <= limit else text[:limit - 1] + "…"


def listing(items, limit):
    if len(items) > limit:
        return ", ".join(items[:limit]) + ", … (%d weitere)" % (len(items) - limit)
    return ", ".join(items)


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


def plan_issue(issues, base, head):
    """What to do for (base, head): ("none", issue), ("update", issue) or
    ("create", None). One open issue per base: an open one with the same
    head is done, with another head it is updated. A closed one with the
    same base and head stays closed."""
    base, head = base.lower(), head.lower()
    mine = [(issue, issue_state(issue)) for issue in issues]
    mine = [(issue, state) for issue, state in mine if state and state[0] == base]
    for issue, state in mine:
        if issue.get("state") == "open":
            return ("none" if state[1] == head else "update"), issue
    for issue, state in mine:
        if state[1] == head:
            return "none", issue
    return "create", None


# ----------------------------------------------------------------------
def main(argv=None):
    parser = argparse.ArgumentParser(description="Is there a newer classic-db than the loot data's?")
    parser.add_argument("--issues", action="store_true", help="open or update the issue (needs GITHUB_TOKEN, "
                        "GITHUB_REPOSITORY)")
    parser.add_argument("--build", action="store_true", help="build the new commit (build_db.sh) and compare")
    parser.add_argument("--work", help="folder for the classic-db clone and the snapshot (default: temporary)")
    parser.add_argument("--remote", default=REMOTE, help="classic-db repository (default: %(default)s)")
    parser.add_argument("--data", default=os.path.join(ROOT, "EldoUI_LootData"), help=argparse.SUPPRESS)
    args = parser.parse_args(argv)

    token = os.environ.get("GITHUB_TOKEN") or None
    repo = os.environ.get("GITHUB_REPOSITORY")
    if args.issues and not (token and repo):
        sys.exit("--issues needs GITHUB_TOKEN and GITHUB_REPOSITORY")
    problems, summary = [], []
    work = args.work or tempfile.mkdtemp(prefix="lootdata-watch.")
    try:
        code = watch(args, token, repo, work, problems, summary)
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
    return 1 if problems or code else 0


def watch(args, token, repo, work, problems, summary):
    try:
        base = data_commit(args.data)
        head = remote_head(args.remote)
    except (OSError, WatchError) as exc:
        problems.append(str(exc))
        return 1
    summary.append("Loot-Daten: classic-db `%s`; HEAD von %s: `%s`." % (short(base), args.remote, short(head)))
    if not is_new(base, head):
        summary.append("Nichts Neues: die Loot-Daten sind auf dem neuesten Stand.")
        return 0

    issues = []
    if args.issues:
        try:
            issues = gh_issues.list_issues(repo, token, LABEL)
        except RuntimeError as exc:
            problems.append(str(exc))
            return 1
        action, issue = plan_issue(issues, base, head)
        if action == "none":
            summary.append("Schon gemeldet: #%s (%s) für `%s`." % (issue.get("number"), issue.get("state"),
                                                                 short(head)))
            return 0

    clone = os.path.join(work, "classic-db")
    try:
        info = fetch_pair(clone, args.remote, base, head)
        files = classify(git("diff", "--name-status", "-M", "--no-color", base, head, "--", *UPDATE_DIRS,
                             cwd=clone))
        texts = changed_sql(clone, base, head, files)
    except WatchError as exc:
        problems.append(str(exc))
        return 1
    if info[head][0] < info[base][0]:
        problems.append("classic-db HEAD %s (%s) is older than LD.commit %s (%s)"
                        % (short(head), info[head][0], short(base), info[base][0]))
        return 1
    ours, other = tables_report(texts, read_tables())
    report = {"base": base, "head": head, "info": info, "files": files, "ours": ours, "other": other,
              "required": required_core("\n".join(texts.values()))}
    if args.build:
        report["build"] = build_and_check(clone, os.path.join(work, "snap"))
        if "error" in report["build"]:
            problems.append("Neubau von %s gescheitert (siehe Issue)" % short(head))
    title, body = render(report)

    if not args.issues:
        print("# %s\n\n%s\n" % (title, body))
        summary.append("- %s (Trockenlauf, kein Issue)" % title)
        return 0
    try:
        gh_issues.ensure_label(repo, token, LABEL, LABEL_COLOR, LABEL_TEXT)
        if action == "update":
            url = gh_issues.update_issue(repo, token, issue["number"], title, body)
            summary.append("- aktualisiert: [%s](%s)" % (title, url))
        else:
            url = gh_issues.create_issue(repo, token, title, body, LABEL)
            summary.append("- neu: [%s](%s)" % (title, url))
    except RuntimeError as exc:
        problems.append("issue: %s" % exc)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
