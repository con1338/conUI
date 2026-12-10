#!/usr/bin/env python3
"""Forever watcher: what changed in a WoW: Forever build, and does it concern conUI?

  python3 tools/forever/watch_forever.py                     # newest build against the one before
  python3 tools/forever/watch_forever.py --from 1.60.1.70938 --to 1.60.1.71139
  python3 tools/forever/watch_forever.py --cache /tmp/wago   # keep downloads for the next run
  python3 tools/forever/watch_forever.py --issues            # one issue per new build (GitHub Actions)

The version watcher (tools/ci/watch_versions.py) only sees a new Interface
number. Most Forever builds keep it (1.60.1.70245 to 1.60.1.71139: 18 builds,
all Interface 16001) and still change items, quests, spells and Blizzard's
own interface code. This watcher reads every build from wago.tools:

1. which files differ from the build before (wago.tools' build diff);
2. the client tables (DB2) conUI's data comes from, row by row, and which
   of the changed rows are in conUI's data files (tools/forever/refs.py);
3. Blizzard's API documentation: functions, events and enums that are new,
   changed or gone, and whether conUI's code uses them;
4. Blizzard's interface code: global names that are new or gone, function
   bodies that changed, and whether conUI hooks into them.

--issues needs GITHUB_TOKEN and GITHUB_REPOSITORY. Each build gets one issue
(label LABEL), ever. Builds up to the newest one conUI's data names
("Client tables of WoW: Forever 1.60.1.71309") count as known.
"""
import argparse
import collections
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, "tools", "ci"))
sys.dont_write_bytecode = True

import apidoc  # noqa: E402
import generate  # noqa: E402
import refs  # noqa: E402
import wago  # noqa: E402
from gen import common as gen_common  # noqa: E402

LABEL = "Forever-Build"
MARKER = "forever-watch"
MAX_BUILDS_PER_RUN = 3
MAX_FILES = 300          # interface files read per build pair (two downloads each)
MAX_LIST = 40            # entries per list in a report
BODY_LIMIT = 60000       # GitHub allows 65536 characters
API_DOCS = "interface/addons/blizzard_apidocumentationgenerated/"

# The client tables conUI's data comes from. kind: which IDs in conUI's data
# (refs.DATA) the table's rows stand for; ref: the column holding that ID
# (default: the key); label: a column to name a row by ("Table:Column" looks
# it up in another table, by the ref when there is one: a SpellEffect row is
# named by its spell, "Hemorrhage (16511)"); key: the column rows are matched
# by (default ID); only: the data files that count for the table (the trainer
# lists name spells too, but hold no values a SpellEffect row could change).
TABLES = [
    {"name": "ItemSparse", "kind": "items", "label": "Display_lang",
     "why": "Items: Name, Qualität, Stufen, Bindung, Preise, Werte"},
    {"name": "Item", "kind": "items", "label": "ItemSparse:Display_lang",
     "why": "Items: Klasse, Unterklasse, Symbol"},
    {"name": "ItemSet", "label": "Name_lang", "why": "Ausrüstungssets"},
    {"name": "ItemLimitCategory", "kind": "limitGroups", "label": "Name_lang",
     "why": "Gruppen „nur eins davon angelegt“"},
    {"name": "ItemDisenchantLoot", "why": "Entzauberungs-Bänder und nötige Fertigkeit (Data/ForeverGold.lua)"},
    {"name": "QuestV2", "kind": "quests", "why": "Quests (der Client kennt nur ihre IDs)"},
    {"name": "QuestLine", "kind": "questLines", "label": "Name_lang", "why": "Questreihen"},
    {"name": "QuestLineXQuest", "kind": "quests", "ref": "QuestID", "why": "Quests in Questreihen"},
    {"name": "Faction", "kind": "factions", "label": "Name_lang", "why": "Fraktionen"},
    {"name": "FactionTemplate", "kind": "factionTemplates", "why": "Fraktionsvorlagen (Freund oder Feind)"},
    {"name": "Map", "kind": "maps", "label": "MapName_lang", "why": "Karten, Dungeons, Schlachtzüge"},
    {"name": "DungeonEncounter", "kind": "encounters", "label": "Name_lang", "why": "Bosse in Dungeons"},
    {"name": "AreaTable", "label": "AreaName_lang", "why": "Gebiete"},
    {"name": "UiMap", "kind": "uiMaps", "label": "Name_lang", "why": "Weltkarten"},
    {"name": "WorldMapOverlay", "why": "aufdeckbare Kartenteile (Data/MapOverlays.lua)"},
    {"name": "TaxiNodes", "kind": "taxiNodes", "label": "Name_lang", "why": "Flugpunkte"},
    {"name": "SpellName", "kind": "spells", "label": "Name_lang", "why": "Zaubernamen"},
    {"name": "Spell", "kind": "spells", "label": "SpellName:Name_lang",
     "why": "Zaubertexte (die Kampfsimulation liest Ränge und Werte daraus)"},
    {"name": "SpellReagents", "key": "SpellID", "kind": "spells", "label": "SpellName:Name_lang",
     "why": "Zutaten der Rezepte (Data/Forever.lua, crafts)"},
    {"name": "SpellEffect", "kind": "spells", "ref": "SpellID", "label": "SpellName:Name_lang",
     "only": ["EldoUI/Modules/Talents/Calc/ForeverData.lua", "EldoUI_LootSim/Data.lua"],
     "why": "Werte der Zauber (Schaden, Prozente; Talentplaner und Kampfsimulation)"},
    {"name": "GlobalStrings", "key": "BaseTag", "kind": "globals", "label": "BaseTag", "why": "Texte des Spiels"},
]
WATCHED = {t["name"].lower(): t for t in TABLES}


# ----------------------------------------------------------------------
# Client tables
# ----------------------------------------------------------------------
def index_rows(header, rows, key):
    if key not in header:
        return None
    k = header.index(key)
    return {row[k]: row for row in rows if len(row) > k}


def diff_table(header_old, rows_old, header_new, rows_new, key="ID"):
    """Rows matched by key, columns by name. -> dict or None (no key column)."""
    old = index_rows(header_old, rows_old, key)
    new = index_rows(header_new, rows_new, key)
    if old is None or new is None:
        return None
    common = [c for c in header_new if c in header_old]
    pos_old = {c: header_old.index(c) for c in common}
    pos_new = {c: header_new.index(c) for c in common}
    changed = {}
    for k, row in new.items():
        before = old.get(k)
        if before is None or before == row:
            continue
        cells = []
        for c in common:
            a = before[pos_old[c]] if pos_old[c] < len(before) else ""
            b = row[pos_new[c]] if pos_new[c] < len(row) else ""
            if a != b:
                cells.append((c, a, b))
        if cells:
            changed[k] = cells
    return {
        "added": sorted((k for k in new if k not in old), key=_id_order),
        "removed": sorted((k for k in old if k not in new), key=_id_order),
        "changed": dict(sorted(changed.items(), key=lambda kv: _id_order(kv[0]))),
        "columns_added": [c for c in header_new if c not in header_old],
        "columns_removed": [c for c in header_old if c not in header_new],
    }


def _id_order(key):
    return (0, int(key), "") if re.fullmatch(r"-?\d+", key or "") else (1, 0, key or "")


def compare_tables(client, old, new, names, ours, uses):
    """Diff each watched table that the build diff names. -> list of results."""
    out, problems = [], []
    label_cache = {}

    def labels_from(spec, build):
        table, column = spec.split(":", 1)
        cache_key = (table, column, build)
        if cache_key not in label_cache:
            got = client.table(table, build)
            label_cache[cache_key] = {}
            if got:
                header, rows = got
                if "ID" in header and column in header:
                    i, j = header.index("ID"), header.index(column)
                    label_cache[cache_key] = {r[i]: r[j] for r in rows if len(r) > max(i, j)}
        return label_cache[cache_key]

    for spec in TABLES:
        if spec["name"].lower() not in names:
            continue
        # A wago error stops the whole run (WagoError goes up): an issue with a
        # table missing would mark the build reported, and the table's changes
        # would never be read again.
        before = client.table(spec["name"], old)
        after = client.table(spec["name"], new)
        if not before and not after:
            continue
        before = before or ((after[0], []) if after else None)
        after = after or (before[0], [])
        result = diff_table(before[0], before[1], after[0], after[1], spec.get("key", "ID"))
        if result is None:
            problems.append("%s: no column %s" % (spec["name"], spec.get("key", "ID")))
            continue
        result["name"] = spec["name"]
        result["why"] = spec["why"]
        # the ID in conUI's data each row stands for (SpellEffect row -> its SpellID)
        ref = spec.get("ref")
        ref_of = {}
        if ref:
            for header, rows in (before, after):
                if ref in header and spec.get("key", "ID") in header:
                    i, j = header.index(spec.get("key", "ID")), header.index(ref)
                    for r in rows:
                        if len(r) > max(i, j):
                            ref_of[r[i]] = r[j]
        # labels
        labels = {}
        label = spec.get("label")
        if label and ":" in label:
            labels = dict(labels_from(label, old), **labels_from(label, new))
            if ref:
                labels = {k: "%s (%s)" % (labels[target], target)
                          for k, target in ref_of.items() if labels.get(target)}
        elif label:
            for header, rows in (before, after):
                if label in header and spec.get("key", "ID") in header:
                    i, j = header.index(spec.get("key", "ID")), header.index(label)
                    for r in rows:
                        if len(r) > max(i, j):
                            labels[r[i]] = r[j]
        touched = result["added"] + result["removed"] + list(result["changed"])
        result["labels"] = {k: labels[k] for k in touched if labels.get(k)}
        # which rows conUI's data or code knows
        result["ours"] = {}
        kind = spec.get("kind")
        if kind:
            known = uses.globals if kind == "globals" else ours.get(kind, {})
            for k in touched:
                target = ref_of.get(k, k) if ref else k
                files = known.get(target)
                if files and spec.get("only"):
                    files = [f for f in files if f in spec["only"]]
                if files:
                    result["ours"][k] = files
        out.append(result)
    return out, problems


# ----------------------------------------------------------------------
# Interface files
# ----------------------------------------------------------------------
def compare_interface(client, old, new, files, uses):
    """API documentation and UI code of the changed interface files."""
    docs = [f for f in files if f["path"].startswith(API_DOCS) and f["path"].endswith(".lua")]
    code = [f for f in files if f["path"].startswith("interface/") and not f["path"].startswith(API_DOCS)
            and f["path"].endswith((".lua", ".xml"))]
    problems, skipped = [], 0
    budget = MAX_FILES

    def read(entry, build):
        data = client.file(entry["fdid"], build)
        return None if data is None else data.decode("utf-8", "replace")

    def pair(entry):
        before = read(entry, old) if entry["action"] != "added" else None
        after = read(entry, new) if entry["action"] != "removed" else None
        return before, after

    # API documentation
    api_old, api_new = {}, {}
    for entry in docs:
        if budget <= 0:
            skipped += 1
            continue
        budget -= 1
        before, after = pair(entry)
        try:
            # Both sides first: one that can't be read must not make the
            # other side's entries look new or gone.
            old_entries = apidoc.doc_entries(before) if before else {}
            new_entries = apidoc.doc_entries(after) if after else {}
        except apidoc.LuaSyntaxError as exc:
            problems.append("%s: %s" % (entry["path"], exc))
            continue
        api_old.update(old_entries)
        api_new.update(new_entries)
    api = diff_entries(api_old, api_new)

    # UI code
    g_old, g_new, f_old, f_new = set(), set(), {}, {}
    for entry in code:
        if budget <= 0:
            skipped += 1
            continue
        budget -= 1
        before, after = pair(entry)
        if before:
            g, f = apidoc.code_entries(entry["path"], before)
            g_old |= g
            f_old.update(f)
        if after:
            g, f = apidoc.code_entries(entry["path"], after)
            g_new |= g
            f_new.update(f)
    ui = {
        "globals_added": sorted(g_new - g_old),
        "globals_removed": sorted(g_old - g_new),
        "functions_added": sorted(k for k in f_new if k not in f_old),
        "functions_removed": sorted(k for k in f_old if k not in f_new),
        "functions_changed": sorted(k for k in f_new if k in f_old and f_new[k] != f_old[k]),
    }
    return {"docs": len(docs), "code": len(code), "skipped": skipped, "api": api, "ui": ui,
            "ours": interface_ours(api, ui, uses)}, problems


def diff_entries(old, new):
    return {
        "added": sorted(k for k in new if k not in old),
        "removed": sorted(k for k in old if k not in new),
        "changed": sorted(k for k in new if k in old and new[k] != old[k]),
        "old": {k: old[k] for k in old if k not in new or new[k] != old[k]},
        "new": {k: new[k] for k in new if k not in old or new[k] != old[k]},
    }


def api_name(key):
    """"event:BAG_UPDATE" -> "BAG_UPDATE (Event)", "struct:ItemInfo" -> "ItemInfo"."""
    if key.startswith("event:"):
        return key[6:] + " (Event)"
    if key.startswith("struct:"):
        return key[7:]
    if key.startswith("widget:"):
        return key[7:] + " (Widget)"
    return key


def api_users(key, uses):
    """The files of conUI that use an API documentation entry."""
    if key.startswith("event:"):
        return uses.strings.get(key[6:], [])
    if key.startswith("Enum."):
        return uses.enums.get(key, [])
    if key.startswith("widget:"):
        return uses.methods.get(key.rsplit(":", 1)[1], [])
    if key.startswith("Constants:"):
        return uses.constants.get(key.split(":", 1)[1], [])
    if ":" in key:
        return []
    if "." in key:
        return uses.calls.get(key, [])
    return uses.globals.get(key, [])


def interface_ours(api, ui, uses):
    """[(severity, text, files)] for everything conUI uses. severity:
    "weg" (gone: will break), "anders" (changed: check)."""
    found = []
    for key in api["removed"]:
        files = api_users(key, uses)
        if files:
            found.append(("weg", "API `%s` gibt es nicht mehr" % api_name(key), files))
    for key in api["changed"]:
        files = api_users(key, uses)
        if files:
            found.append(("anders", "API `%s` geändert" % api_name(key), files))
    for name in ui["globals_removed"]:
        files = uses.globals.get(name, []) or uses.quoted.get(name, [])
        if files:
            found.append(("weg", "Blizzard-Name `%s` ist weg" % name, files))
    for severity, names, what in (("weg", ui["functions_removed"], "ist weg"),
                                  ("anders", ui["functions_changed"], "geändert")):
        for name in names:
            hooks = refs.hook_matches(uses.hooks, name)
            for hook in hooks:
                found.append((severity, "Blizzard-Funktion `%s` %s, conUI hängt sich in `%s` ein"
                              % (name, what, hook), uses.hooks[hook]))
            # A name in quotes: a hook through a loop (hooksecurefunc(name, …)),
            # a _G[name] read. Removed globals are already listed above.
            if not hooks and "." not in name and uses.quoted.get(name) and not (
                    severity == "weg" and name in ui["globals_removed"]):
                found.append((severity, "Blizzard-Funktion `%s` %s, conUI nennt sie als Text" % (name, what),
                              uses.quoted[name]))
    return found


# ----------------------------------------------------------------------
# conUI's generated data
# ----------------------------------------------------------------------
def regenerated(client, build, names, root=ROOT, modules=None):
    """What tools/forever/generate.py would change in conUI's data with this
    build: {"files": [(path, generator, added, removed)], "warnings": [...],
    "error": text or None}. Only the generators whose tables the build diff
    touches run (names: its tables, lower case; None for "unknown": all of
    them); None when that's none. The build itself (in each file's header)
    doesn't count as a change. A wago.tools error goes up, like every other."""
    modules = modules or generate.GENERATORS
    if names is not None:
        modules = [m for m in modules if {t.lower() for t in m.TABLES} & set(names)]
        if not modules:
            return None
    tables = gen_common.Tables(build, client.table)
    try:
        files = generate.run(tables, root, modules)
        notes = generate.warnings(tables, modules)
    except (gen_common.MissingTable, KeyError, IndexError, ValueError, OSError) as exc:
        return {"files": [], "warnings": [], "error": "%s: %s" % (type(exc).__name__, exc)}
    named = refs.data_builds(root)
    same_build = {path: text.replace(build, named[path]) if path in named else text for path, text in files.items()}
    changed = []
    for path, diff in generate.differences(root, same_build):
        added = sum(1 for line in diff[2:] if line.startswith("+"))
        removed = sum(1 for line in diff[2:] if line.startswith("-"))
        changed.append((path, generate.generator_for(path), added, removed))
    return {"files": changed, "warnings": notes, "error": None}


# ----------------------------------------------------------------------
# One build pair
# ----------------------------------------------------------------------
def compare(client, old, new, root=ROOT):
    """Everything that changed from build old to build new, as one report dict."""
    problems = []
    diff = client.build_diff(old, new)
    files = diff["files"]
    db2 = {os.path.splitext(os.path.basename(f["path"]))[0] for f in files if f["type"] == "db2"
           or f["path"].endswith(".db2")}
    if not diff["complete"]:
        db2 = set(WATCHED)  # no file list: every watched table, row by row
    ours = refs.data_ids(root)
    uses = refs.code_uses(root)
    tables, more = compare_tables(client, old, new, db2, ours, uses)
    problems += more
    interface, more = compare_interface(client, old, new, files, uses)
    problems += more
    generated = regenerated(client, new, db2 if diff["complete"] else None, root)
    types = collections.Counter(f["type"] or os.path.splitext(f["path"])[1].lstrip(".") for f in files)
    return {
        "old": old, "new": new, "counts": diff["counts"], "complete": diff["complete"], "types": dict(types),
        "tables": tables,
        "other_tables": sorted(t for t in db2 if t not in WATCHED),
        "interface": interface,
        "interface_files": sorted((f["action"], f["path"]) for f in files if f["path"].startswith("interface/")),
        "data_builds": refs.data_builds(root),
        "generated": generated,
        "problems": problems,
    }


# ----------------------------------------------------------------------
# Report
# ----------------------------------------------------------------------
def clean(text, limit=60):
    """Game text for Markdown: no mentions or issue references (tools/ci/gh_issues.py
    neutralize), no backticks, no line breaks, short."""
    import gh_issues
    text = gh_issues.neutralize(re.sub(r"[\x00-\x1f]+", " ", str(text)).replace("`", "'"))
    return text if len(text) <= limit else text[:limit - 1] + "…"


def code(text, limit=60):
    return "`%s`" % clean(text, limit) if text != "" else "–"


def snippets(a, b, width=40):
    """Two long texts cut to the part where they differ: "…a storm 10 yards…"."""
    a, b = str(a), str(b)
    if len(a) <= width and len(b) <= width:
        return a, b
    n = min(len(a), len(b))
    i = 0
    while i < n and a[i] == b[i]:
        i += 1
    j = 0
    while j < n - i and a[-1 - j] == b[-1 - j]:
        j += 1
    start = max(0, i - 20)
    out = []
    for text in (a, b):
        middle = text[start:len(text) - j]
        cut = middle[:width]
        tail = "…" if (len(middle) > width or j > 0) else ""
        out.append(("…" if start else "") + cut + tail)
    return out[0], out[1]


def regenerate(files, build):
    """The command that rebuilds those of the files a generator writes
    (tools/forever/generate.py), or None."""
    names = []
    for path in files:
        name = generate.generator_for(path)
        if name and name not in names:
            names.append(name)
    if not names:
        return None
    return "python3 tools/forever/generate.py --build %s --only %s" % (build, ",".join(names))


def where(files, limit=2):
    files = list(files)
    text = ", ".join("`%s`" % f for f in files[:limit])
    return text + (" (+%d)" % (len(files) - limit) if len(files) > limit else "")


def row_name(result, key):
    label = result["labels"].get(key)
    return "`%s` `%s`" % (clean(key, 40), clean(label, 50)) if label and label != key else "`%s`" % clean(key, 40)


def concerns(report):
    """[(severity, text, files)] for everything in the report that conUI uses."""
    found = list(report["interface"]["ours"])
    for result in report["tables"]:
        if not result["ours"]:
            continue
        columns = collections.Counter(c for k in result["ours"] if k in result["changed"]
                                      for c, _a, _b in result["changed"][k])
        new = sum(1 for k in result["ours"] if k in result["added"])
        gone = sum(1 for k in result["ours"] if k in result["removed"])
        bits = []
        if columns:
            bits.append("geändert: " + ", ".join("%s %d" % (c, n) for c, n in columns.most_common(5)))
        if new:
            bits.append("%d neu" % new)
        if gone:
            bits.append("%d weg" % gone)
        files = collections.Counter(f for fs in result["ours"].values() for f in fs)
        rows = len(result["ours"])
        found.append(("daten", "%s: %d %s in unseren Daten (%s)" % (result["name"], rows,
                                                                      "Zeile" if rows == 1 else "Zeilen",
                                                                      "; ".join(bits)),
                      [f for f, _n in files.most_common()]))
    generated = report.get("generated") or {}
    if generated.get("error"):
        found.append(("daten", "`tools/forever/generate.py` scheitert an diesem Build: %s"
                      % code(generated["error"], 200), []))
    if generated.get("files"):
        found.append(("daten", "Aus diesem Build neu erzeugt, ändern sich %s; neu erzeugen: `%s`" % (
            ", ".join("`%s` (+%d −%d Zeilen)" % (path, added, removed)
                      for path, _name, added, removed in generated["files"]),
            regenerate([path for path, _n, _a, _r in generated["files"]], report["new"])), []))
    for note in generated.get("warnings") or []:
        found.append(("daten", "`tools/forever/generate.py` warnt: %s" % code(note, 200), []))
    return found


def render(report, limit=MAX_LIST):
    """(title, body) of the issue for one build pair."""
    old, new = report["old"], report["new"]
    found = concerns(report)
    tables = [t for t in report["tables"] if t["added"] or t["removed"] or t["changed"]]
    api, ui = report["interface"]["api"], report["interface"]["ui"]
    count = report["counts"]
    lines = []
    builds = sorted(set(report["data_builds"].values()), key=wago.build_key)
    lines.append("Neuer WoW: Forever-Build **%s**, verglichen mit dem Build davor (**%s**). "
                 "Quelle: [wago.tools](https://wago.tools/builds-diff?from=%s&to=%s), %d Dateien geändert, "
                 "%d neu, %d weg." % (new, old, old, new, count.get("changed", 0), count.get("added", 0),
                                      count.get("removed", 0)))
    if builds:
        lines.append("")
        lines.append("Die Daten in conUI stammen aus Build %s." % ", ".join("`%s`" % b for b in builds[-3:]))
    lines += ["", "### Betrifft conUI", ""]
    if not found:
        lines.append("Nichts davon betrifft conUI direkt: keine benutzte API, kein Hook, keine Zeile aus unseren "
                     "Daten.")
    order = {"weg": 0, "anders": 1, "daten": 2}
    marks = {"weg": "🔴", "anders": "🟡", "daten": "🔵"}
    for severity, text, files in sorted(found, key=lambda f: order[f[0]])[:limit]:
        lines.append("- %s %s%s" % (marks[severity], text, " — " + where(files) if files else ""))
    if len(found) > limit:
        lines.append("- … und %d weitere" % (len(found) - limit))

    if tables:
        lines += ["", "### Clienttabellen", "",
                  "| Tabelle | neu | weg | geändert | Spalten | in unseren Daten |", "|---|---|---|---|---|---|"]
        for t in tables:
            columns = collections.Counter(c for cells in t["changed"].values() for c, _a, _b in cells)
            lines.append("| %s | %d | %d | %d | %s | %s |" % (
                t["name"], len(t["added"]), len(t["removed"]), len(t["changed"]),
                ", ".join("%s %d" % (clean(c, 30), n) for c, n in columns.most_common(4)) or "–",
                len(t["ours"]) or "–"))
        for t in tables:
            lines += ["", "<details><summary>%s: %s</summary>" % (t["name"], t["why"]), ""]
            entries = []
            for k in t["added"]:
                entries.append("- neu: %s%s" % (row_name(t, k), " ← unsere Daten" if k in t["ours"] else ""))
            for k in t["removed"]:
                entries.append("- weg: %s%s" % (row_name(t, k), " ← unsere Daten" if k in t["ours"] else ""))
            for k, cells in t["changed"].items():
                change = "; ".join("%s %s → %s" % ((clean(c, 30),) + tuple(code(x, 60) for x in snippets(a, b, 40)))
                                   for c, a, b in cells[:4])
                if len(cells) > 4:
                    change += "; +%d Spalten" % (len(cells) - 4)
                entries.append("- %s: %s%s" % (row_name(t, k), change, " ← unsere Daten" if k in t["ours"] else ""))
            entries.sort(key=lambda e: "← unsere Daten" not in e)  # ours first
            lines += entries[:limit]
            if len(entries) > limit:
                lines.append("- … und %d weitere" % (len(entries) - limit))
            if t["columns_added"] or t["columns_removed"]:
                lines.append("- Spalten neu: %s; weg: %s" % (", ".join(t["columns_added"]) or "–",
                                                            ", ".join(t["columns_removed"]) or "–"))
            lines += ["", "</details>"]
    if report["other_tables"]:
        lines += ["", "Weitere geänderte Tabellen (nicht beobachtet): %s." % ", ".join(
            "`%s`" % t for t in report["other_tables"][:80])]

    files = report["interface_files"]
    if not report["complete"]:
        lines += ["", "### Blizzards Interface", "",
                  "Dieser Build ändert zu viele Dateien für wago.tools' Dateiliste (%d Seiten wären es). Die "
                  "Tabellen oben sind direkt verglichen; das Interface nicht: im Spiel prüfen." % (
                      (count.get("changed", 0) + count.get("added", 0) + count.get("removed", 0)) // 25 + 1)]
    if files:
        lines += ["", "### Blizzards Interface", ""]
        lines.append("- API-Dokumentation: %d neu, %d geändert, %d weg." % (
            len(api["added"]), len(api["changed"]), len(api["removed"])))
        lines.append("- Interface-Code: %d Funktionen neu, %d geändert, %d weg; globale Namen %d neu, %d weg." % (
            len(ui["functions_added"]), len(ui["functions_changed"]), len(ui["functions_removed"]),
            len(ui["globals_added"]), len(ui["globals_removed"])))
        if report["interface"]["skipped"]:
            lines.append("- %d Dateien nicht gelesen (mehr als %d in einem Build)." % (
                report["interface"]["skipped"], MAX_FILES))
        if api["added"] or api["changed"] or api["removed"]:
            lines += ["", "<details><summary>API-Dokumentation</summary>", ""]
            for k in api["removed"][:limit]:
                lines.append("- weg: `%s`" % clean(api["old"][k], 200))
            for k in api["changed"][:limit]:
                before, after = snippets(api["old"][k], api["new"][k], 160)
                lines.append("- `%s` geändert" % clean(api_name(k), 100))
                lines.append("  vorher: `%s`" % clean(before, 200))
                lines.append("  jetzt: `%s`" % clean(after, 200))
            for k in api["added"][:limit]:
                lines.append("- neu: `%s`" % clean(api["new"][k], 200))
            lines += ["", "</details>"]
        if any(ui.values()):
            lines += ["", "<details><summary>Interface-Code</summary>", ""]
            for label, key in (("weg", "functions_removed"), ("geändert", "functions_changed"),
                               ("neu", "functions_added"), ("Name weg", "globals_removed"),
                               ("Name neu", "globals_added")):
                names = ui[key]
                if names:
                    shown = ", ".join("`%s`" % clean(n, 80) for n in names[:limit])
                    more = " (+%d)" % (len(names) - limit) if len(names) > limit else ""
                    lines.append("- %s: %s%s" % (label, shown, more))
            lines += ["", "</details>"]
        lines += ["", "<details><summary>Geänderte Interface-Dateien (%d)</summary>" % len(files), ""]
        actions = {"added": "neu", "removed": "weg", "modified": "geändert"}
        for action, path in files[:limit * 3]:
            lines.append("- %s `%s`" % (actions.get(action, action), clean(path, 120)))
        if len(files) > limit * 3:
            lines.append("- … und %d weitere" % (len(files) - limit * 3))
        lines += ["", "</details>"]
    other = {t: n for t, n in report["types"].items() if t not in ("db2", "lua", "xml", "toc")}
    if other:
        lines += ["", "Sonst geändert: %s." % ", ".join("%d × %s" % (n, t or "?") for t, n in sorted(other.items()))]
    if report["problems"]:
        lines += ["", "**Nicht vollständig gelesen:**"] + ["- %s" % clean(p, 200) for p in report["problems"][:20]]
    lines += ["", "**Was tun**",
              "- 🔴 und 🟡: die genannten Stellen ansehen und im Spiel prüfen (`/eui errors`). 🔴 bricht mit "
              "hoher Wahrscheinlichkeit.",
              "- 🔵: Die Daten in conUI zeigen hier den alten Stand. „Aus diesem Build neu erzeugt“ nennt, was "
              "`tools/forever/generate.py` mit dem neuen Build schreiben würde, und den Befehl dafür (Diff ansehen, "
              "dann committen). Warnt oder scheitert der Generator, zuerst „Bekannte Eigenheiten“ in "
              "`tools/forever/README.md` lesen. Die Loot-Daten sind Classic-Werte (`tools/lootdata/`); was "
              "Forever an Items ändert, steht in `ItemOverlay.lua`. `Forever.lua` hat noch keinen eigenen "
              "Generator.",
              "- Lokal mit allen Einzelheiten: `python3 tools/forever/watch_forever.py --from %s --to %s`" % (old, new)]
    body = "\n".join(lines)
    if len(body) > BODY_LIMIT and limit > 5:
        return render(report, limit=max(5, limit // 3))
    if len(body) > BODY_LIMIT:
        body = body[:BODY_LIMIT].rsplit("\n", 1)[0] + "\n\n[…]"
    body += "\n\n<!-- %s:%s -->\n_Gemeldet von `.github/workflows/watch.yml` (`tools/forever/watch_forever.py`)._" % (
        MARKER, new)
    worst = {f[0] for f in found}
    if "weg" in worst or "anders" in worst:
        api_count = sum(1 for f in found if f[0] in ("weg", "anders"))
        summary = "betrifft conUI: %d Stelle%s im Code" % (api_count, "" if api_count == 1 else "n")
        data = sum(1 for f in found if f[0] == "daten")
        if data:
            summary += ", Daten"
    elif found:
        summary = "betrifft conUIs Daten"
    else:
        summary = "nichts betrifft conUI direkt"
    title = "Forever-Build %s: %s" % (new, summary)
    return title, body


# ----------------------------------------------------------------------
# Which builds
# ----------------------------------------------------------------------
def known_floor(data_builds):
    """The newest build conUI's data names: builds up to it count as known."""
    numbers = [wago.build_number(v) for v in data_builds.values()]
    numbers = [n for n in numbers if n]
    return max(numbers) if numbers else 0


def plan(builds, reported, floor, limit=MAX_BUILDS_PER_RUN):
    """[(old, new)] for the builds to report, oldest first: newer than every
    build already reported. The data's build (floor) counts only before the
    first issue: data made later from a newer build must not hide the builds
    in between (their API and interface changes are not in the data)."""
    numbers = [n for n in (wago.build_number(v) for v in reported) if n]
    start = max(numbers) if numbers else floor
    out = []
    for i, build in enumerate(builds):
        if i == 0 or wago.build_number(build["version"]) <= start:
            continue
        out.append((builds[i - 1]["version"], build["version"]))
    return out[:limit]


# ----------------------------------------------------------------------
# Issues
# ----------------------------------------------------------------------
def reported_builds(repo, token):
    """The builds that already have an issue (open or closed)."""
    import gh_issues  # tools/ci: shared with tools/lootdata/watch_lootdata.py
    found = set()
    for issue in gh_issues.list_issues(repo, token, LABEL):
        found.update(gh_issues.markers(issue, MARKER))
    return found


def file_issue(repo, token, title, body):
    import gh_issues
    gh_issues.ensure_label(repo, token, LABEL, "0e8a16",
                           "Was ein neuer WoW: Forever-Build ändert (Forever-Wächter)")
    return gh_issues.create_issue(repo, token, title, body, LABEL)


# ----------------------------------------------------------------------
def main(argv=None):
    parser = argparse.ArgumentParser(description="What changed in a WoW: Forever build (wago.tools).")
    parser.add_argument("--from", dest="old", help="older build, e.g. 1.60.1.71091")
    parser.add_argument("--to", dest="new", help="newer build (default: the newest)")
    parser.add_argument("--issues", action="store_true", help="open one issue per new build")
    parser.add_argument("--cache", help="folder for downloads, reused by the next run")
    args = parser.parse_args(argv)

    client = wago.Client(cache=args.cache)
    problems, summary = [], []
    token = os.environ.get("GITHUB_TOKEN") or None
    repo = os.environ.get("GITHUB_REPOSITORY")
    if args.issues and not (token and repo):
        sys.exit("--issues needs GITHUB_TOKEN and GITHUB_REPOSITORY")

    try:
        builds = client.builds()
    except wago.WagoError as exc:
        print("::error title=Forever-Wächter::wago.tools, builds: %s" % exc)
        return 1
    if not builds:
        print("::error title=Forever-Wächter::wago.tools lists no %s builds" % wago.PRODUCT)
        return 1
    versions = [b["version"] for b in builds]
    floor = known_floor(refs.data_builds(ROOT))
    summary.append("Neuester Forever-Build bei wago.tools: **%s** (%s); conUIs Daten: Build …%d." % (
        builds[-1]["version"], builds[-1]["created"][:16] or "?", floor))

    if args.issues:
        try:
            reported = reported_builds(repo, token)
        except RuntimeError as exc:
            print("::error title=Forever-Wächter::%s" % exc)
            return 1
        pairs = plan(builds, reported, floor)
    else:
        new = args.new or versions[-1]
        if new not in versions:
            sys.exit("unknown build %s (wago.tools knows %s … %s)" % (new, versions[0], versions[-1]))
        old = args.old or (versions[versions.index(new) - 1] if versions.index(new) > 0 else None)
        if not old:
            sys.exit("no build before %s" % new)
        pairs = [(old, new)]

    for old, new in pairs:
        try:
            report = compare(client, old, new)
        except wago.WagoError as exc:
            # Stop here: a later build reported now would hide this one for good.
            problems.append("%s → %s: %s" % (old, new, exc))
            break
        title, body = render(report)
        problems += ["%s: %s" % (new, p) for p in report["problems"]]
        if args.issues:
            try:
                url = file_issue(repo, token, title, body)
            except RuntimeError as exc:
                problems.append("issue for %s: %s" % (new, exc))
                break
            summary.append("- [%s](%s)" % (title, url))
            print("Issue: %s\n  %s" % (title, url))
        else:
            summary.append("- %s" % title)
            print("# %s\n\n%s\n" % (title, body))
    if not pairs:
        summary.append("Nichts Neues: kein Build nach dem zuletzt gemeldeten.")
    print("\n".join(summary))
    print("(%d Anfragen an wago.tools)" % client.requests)

    step_summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if step_summary:
        with open(step_summary, "a", encoding="utf-8") as fh:
            fh.write("### Forever-Wächter\n\n" + "\n".join(summary) + "\n\n")
            for problem in problems:
                fh.write("- **Fehler:** %s\n" % problem)
    for problem in problems:
        print("::error title=Forever-Wächter::%s" % problem)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
