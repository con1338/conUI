#!/usr/bin/env python3
"""Rebuild EldoUI_LootData/ from a classic-db snapshot (stage 3).

  tools/lootdata/build_db.sh <classic-db-checkout> /tmp/lootsnap      # once per classic-db commit
  python3 tools/lootdata/generate.py --db /tmp/lootsnap               # every file
  python3 tools/lootdata/generate.py --db /tmp/lootsnap --check       # compare only; exit 1 on a difference
  python3 tools/lootdata/generate.py --db /tmp/lootsnap --only core --out /tmp/out

Exit code 1 also when a generator warns (the files are still written): a
hand-kept input in tools/lootdata/overrides/ no longer fits the snapshot.
Exit code 2 on an error (no snapshot, a table or column missing, an unknown
generator); then nothing is written.

Each generator is a module in tools/lootdata/gen/ (GENERATORS, core last:
it counts the other files' tables). Without the generator of a file, the
file in the data folder stays as it is and core counts what it holds.

Licensed Apache-2.0 like the rest of conUI; the files it writes are
GPL-3.0-or-later (tools/lootdata/README.md).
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

from gen import common, core, creatures, items  # noqa: E402

# A generator reads other files through data(path): what this run made of
# them, else the file in the data folder. So a generator whose file another
# one reads comes first, and the two must not read each other:
#   creatures reads Quests, Journey, Attunements, Instances, World, Vendors
#     and Recipes (LD.mobs, LD.loot): quests, attunements, instances, world,
#     vendors and recipes come before it and do not read Creatures.lua;
#     sources (it reads LD.loot and LD.objectLoot) comes after it;
#   items reads Sources, Quests and Attunements: their generators come before
#     it and do not read Items.lua;
#   core counts every file, so it is last.
GENERATORS = [creatures, items, core]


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


def reader(out, made):
    """data(path): what this run made of a file, else the file in the data folder."""
    def data(path):
        return made[path] if path in made else common.read(out, path)
    return data


def run(snap, out, modules):
    """{path: text} of every chosen generator; each sees what the ones before
    it made, and the data folder for the rest."""
    made = {}
    data = reader(out, made)
    for module in modules:
        made.update(module.generate(snap, data))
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


def main(argv=None, root=ROOT):
    parser = argparse.ArgumentParser(description="Rebuild EldoUI_LootData/ from a classic-db snapshot.")
    parser.add_argument("--db", required=True, help="snapshot folder (tools/lootdata/build_db.sh)")
    parser.add_argument("--only", help="comma-separated generators: %s" % ", ".join(m.NAME for m in GENERATORS))
    parser.add_argument("--check", action="store_true", help="write nothing; exit 1 when a file would change")
    parser.add_argument("--out", help="data folder to compare with and write to (default: EldoUI_LootData)")
    parser.add_argument("--lines", type=int, default=20, help="diff lines shown per file with --check")
    args = parser.parse_args(argv)
    try:
        modules = pick(args.only)
    except ValueError as exc:
        parser.error(str(exc))
    out = args.out or os.path.join(root, "EldoUI_LootData")

    try:
        snap = common.Snapshot(args.db)
        files = run(snap, out, modules)
        notes = warnings(snap, modules, reader(out, files))
    except (common.MissingTable, ValueError, OSError) as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2
    except (KeyError, IndexError, TypeError) as exc:
        # A column or value a generator reads is not there: a changed table.
        traceback.print_exc()
        print("error: %s %s; a generator reads something the snapshot doesn't have"
              % (type(exc).__name__, exc), file=sys.stderr)
        return 2

    changed = differences(out, files)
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
            os.makedirs(os.path.dirname(target), exist_ok=True)
            with open(target, "w", encoding="utf-8", newline="\n") as fh:
                fh.write(files[path])
    for note in notes:
        print("WARNING: %s" % note)
    if notes:
        print("A hand-kept input no longer fits; see tools/lootdata/README.md.")
    return 1 if (notes or (args.check and changed)) else 0


if __name__ == "__main__":
    sys.exit(main())
