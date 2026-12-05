#!/usr/bin/env python3
"""Rebuild EldoUI_LootData/ from a classic-db snapshot (stage 3).

  tools/lootdata/build_db.sh <classic-db-checkout> /tmp/lootsnap      # once per classic-db commit
  python3 tools/lootdata/generate.py --db /tmp/lootsnap               # every file
  python3 tools/lootdata/generate.py --db /tmp/lootsnap --check       # compare only; exit 1 on a difference
  python3 tools/lootdata/generate.py --db /tmp/lootsnap --check --lines 50  # more diff lines per file
  python3 tools/lootdata/generate.py --db /tmp/lootsnap --only core --out /tmp/out
  python3 tools/lootdata/generate.py --db /tmp/lootsnap --check --summary "$GITHUB_STEP_SUMMARY"

--data is the folder the other files are read from (default
EldoUI_LootData), --out the one written to and compared with (default: the
--data folder). So --out /tmp/out writes there and reads the rest from
EldoUI_LootData. --summary <file> appends the result as Markdown to the file
(a table with every file, the warnings or the error; the lootdata workflow
passes its job summary).

Exit codes: 0 nothing differs or the files are written; 1 a file differs
(--check) or a generator warns (the files are still written): a hand-kept
input in tools/lootdata/overrides/ no longer fits the snapshot, a data file
read from the folder names another classic-db commit than the snapshot, a
loot condition is unclear; 2 an error, then nothing is written: no snapshot,
a table, column or data file missing or unreadable, an override that does
not fit its schema, a generator that reads the output of one that runs
after it, an unknown generator, and any other exception (with its
traceback).

Each generator is a module in tools/lootdata/gen/ (GENERATORS, core last:
it counts the other files' tables). Without the generator of a file, the
file in the data folder stays as it is and core counts what it holds.

Licensed Apache-2.0 like the rest of conUI; the files it writes and the
JSON in tools/lootdata/overrides/ are GPL-3.0-or-later (tools/lootdata/README.md).
"""
import argparse
import difflib
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
DATA = os.path.join(ROOT, "EldoUI_LootData")
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

from gen import (attunements, common, core, creatures, events, gold, instances, items, locale, quests,  # noqa: E402
                 recipes, routes, services, sources, spawns, vendors, world)

# A generator reads other files through data(path): what this run made of
# them, else the file in the data folder. So a generator whose file another
# one reads comes first, and the two must not read each other (checked with
# a logging reader at ec4f596):
#   attunements reads no other file (overrides/instances.json and the
#     snapshot for the doors): it is first;
#   instances reads Attunements (quests.Selection: class chains and goal
#     quests; what it needs of Quests and World it works out from the
#     snapshot): it comes after attunements, and attunements does not read
#     Instances.lua;
#   quests reads Attunements and Instances (seeds, instanceKey), not Events
#     (the event quests come from events.event_quests() on the snapshot):
#     attunements and instances come before it and do not read Quests.lua or
#     Journey.lua;
#   vendors reads Quests and Attunements (items a quest names), recipes reads
#     no other file, world reads Quests, Attunements and Instances (through
#     creatures.LootRule, with the world drops it makes itself); none of them
#     reads Creatures.lua, Sources.lua or Items.lua (Sources.lua lists the
#     vendor items and world drops, Items.lua the items of Sources);
#   creatures reads Quests, Journey, Attunements, Instances, World, Vendors
#     and Recipes (LD.mobs, LD.loot): quests, attunements, instances, world,
#     vendors and recipes come before it and do not read Creatures.lua;
#   events reads Vendors and Creatures (LD.vendors, LD.loot of the event's
#     creatures): it comes after both; only core reads Events.lua;
#   spawns reads Creatures (which ids: LD.mobs, LD.objects; instanceKey) and
#     Instances (the map of an instance): it comes after creatures;
#   services reads no other file (all from the snapshot);
#   sources reads Creatures (LD.loot; the object drops through
#     creatures.object_loot(), which reads what creatures reads), World,
#     Vendors, Recipes, Quests (LD.questByItem, LD.tokens) and Attunements: it comes
#     after all of them, and none of them reads Sources.lua; it does not read
#     Items.lua (the rule for k is items.with_source() on the snapshot);
#   items reads Sources, Quests and Attunements: their generators come before
#     it and do not read Items.lua;
#   routes reads Instances (dungeons, maps, bosses) and Creatures (LD.mobs,
#     for routeMobs), not Spawns.lua (it clusters the snapshot's spawns
#     itself): it comes after instances and creatures; no file reads
#     Routes.lua (core counts nothing in it);
#   locale reads Items, Creatures, Services, Quests and Journey (which ids to
#     name): their generators come before it and do not read Locale/deDE.lua
#     (no file does);
#   core counts every file, so it is last.
GENERATORS = [attunements, instances, quests, vendors, recipes, world, creatures, events, spawns, services, sources,
              items, routes, gold, locale, core]


def generator_for(path):
    """The NAME of the generator that writes a data file, or None."""
    for module in GENERATORS:
        if path in module.OUTPUTS:
            return module.NAME
    return None


def pick(only):
    """The generator modules --only names (all without it), in GENERATORS
    order. ValueError for a name no generator has."""
    if not only:
        return list(GENERATORS)
    names = [n.strip() for n in only.split(",") if n.strip()]
    known = {m.NAME: m for m in GENERATORS}
    unknown = [n for n in names if n not in known]
    if unknown:
        raise ValueError("unknown generator: %s (known: %s)" % (", ".join(unknown), ", ".join(known)))
    return [m for m in GENERATORS if m.NAME in names]


class Reader:
    """data(path): what this run made of a file, else the file in the data
    folder. Reading the file of a chosen generator that has not run yet
    (pending) is an InputError: GENERATORS has them in the wrong order. A
    file read from the folder whose first line names another classic-db
    commit than the snapshot adds a note (a warning)."""

    def __init__(self, folder, made, commit=None):
        self.folder = folder
        self.made = made
        self.commit = commit
        self.pending = {}   # path -> NAME of the chosen generator that writes it later
        self.current = None
        self.notes = []

    def __call__(self, path):
        if path in self.made:
            return self.made[path]
        if path in self.pending:
            raise common.InputError(
                "generator %s reads %s, which generator %s writes later in this run; it would read the old file. "
                "Put %s before %s in GENERATORS (tools/lootdata/generate.py)"
                % (self.current, path, self.pending[path], self.pending[path], self.current))
        text = common.read(self.folder, path)
        named = common.header_commit(text)
        if self.commit and named and not common.same_commit(named, self.commit):
            note = ("%s names classic-db %s, the snapshot is %s: this run reads it as it is (its generator did "
                    "not run)" % (path, named[:7], self.commit[:7]))
            if note not in self.notes:
                self.notes.append(note)
        return text


def reader(out, made, commit=None):
    return Reader(out, made, commit)


def run(snap, out, modules, data=None):
    """{path: text} of every chosen generator; each sees what the ones before
    it made, and the data folder for the rest."""
    data = data or Reader(out, {}, snap.commit)
    made = data.made
    for i, module in enumerate(modules):
        data.current = module.NAME
        data.pending = {path: m.NAME for m in modules[i:] for path in m.OUTPUTS}
        made.update(module.generate(snap, data))
    data.current, data.pending = None, {}
    return made


def warnings(snap, modules, data):
    out = []
    for module in modules:
        if hasattr(module, "warnings"):
            out += module.warnings(snap, data)
    return out


def differences(out, files):
    """[(path, unified diff lines, header_only)] for each file whose text
    differs; header_only when only the first line does."""
    found = []
    for path, text in files.items():
        try:
            old = common.read(out, path)
        except OSError:
            old = ""
        if old == text:
            continue
        a, b = old.split("\n"), text.split("\n")
        diff = list(difflib.unified_diff(a, b, "a/" + path, "b/" + path, lineterm="", n=0))
        found.append((path, diff, len(a) == len(b) and a[1:] == b[1:]))
    return found


def summary_text(commit, files, changed, notes, check):
    """The result as Markdown (--summary): every file with its result."""
    differ = {path: (diff, header_only) for path, diff, header_only in changed}
    lines = ["classic-db `%s`: %d von %d Dateien %s." % (commit[:7], len(changed), len(files),
                                                        "weichen ab" if check else "geschrieben"),
             "", "| Datei | Generator | Ergebnis |", "|---|---|---|"]
    for path in sorted(files):
        if path not in differ:
            result = "gleich"
        else:
            diff, header_only = differ[path]
            added = sum(1 for line in diff[2:] if line.startswith("+"))
            removed = sum(1 for line in diff[2:] if line.startswith("-"))
            result = "**+%d −%d Zeilen**%s" % (added, removed, ", nur die erste Zeile" if header_only else "")
        lines.append("| `%s` | %s | %s |" % (path, generator_for(path), result))
    if notes:
        lines += ["", "**Warnungen:**"] + ["- %s" % note for note in notes]
    return "\n".join(lines) + "\n\n"


def append_summary(path, text):
    """Append text to the --summary file. -> False when that fails (the run
    then ends with exit code 2: the summary is part of what was asked)."""
    if not path:
        return True
    try:
        with open(path, "a", encoding="utf-8") as fh:
            fh.write(text)
    except OSError as exc:
        print("error: --summary %s: %s" % (path, exc), file=sys.stderr)
        return False
    return True


def main(argv=None, root=ROOT):
    parser = argparse.ArgumentParser(description="Rebuild EldoUI_LootData/ from a classic-db snapshot.")
    parser.add_argument("--db", required=True, help="snapshot folder (tools/lootdata/build_db.sh)")
    parser.add_argument("--only", help="comma-separated generators: %s" % ", ".join(m.NAME for m in GENERATORS))
    parser.add_argument("--check", action="store_true", help="write nothing; exit 1 when a file would change")
    parser.add_argument("--data", help="data folder the other files are read from (default: EldoUI_LootData)")
    parser.add_argument("--out", help="folder to write to and compare with (default: the --data folder)")
    parser.add_argument("--lines", type=int, default=20, help="with --check: diff lines shown per file")
    parser.add_argument("--summary", help="append the result as Markdown to this file (a job summary)")
    args = parser.parse_args(argv)
    try:
        modules = pick(args.only)
    except ValueError as exc:
        parser.error(str(exc))
    folder = args.data or os.path.join(root, "EldoUI_LootData")
    out = args.out or folder

    try:
        snap = common.Snapshot(args.db)
        data = Reader(folder, {}, snap.commit)
        files = run(snap, folder, modules, data)
        notes = warnings(snap, modules, data)
        notes = data.notes + notes
        changed = differences(out, files)
    except (common.LootDataError, ValueError) as exc:
        # The generators' own errors (luaread.LuaError is a ValueError too).
        print("error: %s" % exc, file=sys.stderr)
        print("Nothing written.", file=sys.stderr)
        append_summary(args.summary, "**Fehler (Exit-Code 2):** %s\n\n" % exc)
        return 2
    except OSError as exc:
        print("error: %s: %s" % (type(exc).__name__, exc), file=sys.stderr)
        print("Nothing written.", file=sys.stderr)
        append_summary(args.summary, "**Fehler (Exit-Code 2):** %s: %s\n\n" % (type(exc).__name__, exc))
        return 2
    except Exception as exc:  # noqa: BLE001 - anything else is a bug or a broken input: exit 2, not 1
        traceback.print_exc()
        print("error: unexpected %s: %s. Nothing written; exit code 2 (an error, not a difference)."
              % (type(exc).__name__, exc), file=sys.stderr)
        append_summary(args.summary, "**Fehler (Exit-Code 2):** unerwartet %s: %s\n\n" % (type(exc).__name__, exc))
        return 2

    print("classic-db %s: %d of %d files %s." % (snap.commit[:7], len(changed), len(files),
                                                "differ" if args.check else "changed"))
    for path, diff, header_only in changed:
        added = sum(1 for line in diff[2:] if line.startswith("+"))
        removed = sum(1 for line in diff[2:] if line.startswith("-"))
        print("  %s (%s): +%d -%d lines%s" % (path, generator_for(path), added, removed,
                                             ", only the first line" if header_only else ""))
        if args.check:
            for line in diff[2:2 + args.lines]:
                print("    " + line)
            if len(diff) > 2 + args.lines:
                print("    …")
        else:
            target = os.path.join(out, path)
            try:
                os.makedirs(os.path.dirname(target), exist_ok=True)
                with open(target, "w", encoding="utf-8", newline="\n") as fh:
                    fh.write(files[path])
            except OSError as exc:
                print("error: %s: %s" % (target, exc), file=sys.stderr)
                append_summary(args.summary, "**Fehler (Exit-Code 2):** %s: %s\n\n" % (target, exc))
                return 2
    for note in notes:
        print("WARNING: %s" % note)
    if notes:
        print("An input no longer fits the snapshot; see tools/lootdata/README.md.")
    # After writing: the summary says what is in the folder now.
    if not append_summary(args.summary, summary_text(snap.commit, files, changed, notes, args.check)):
        return 2
    return 1 if (notes or (args.check and changed)) else 0


if __name__ == "__main__":
    sys.exit(main())
