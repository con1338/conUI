#!/usr/bin/env python3
"""Rebuild conUI's data files that come from WoW: Forever's client tables.

  python3 tools/forever/generate.py                          # every file, from the build the files name
  python3 tools/forever/generate.py --build latest           # from the newest build wago.tools has
  python3 tools/forever/generate.py --build 1.60.1.71139 --only factions,pvp
  python3 tools/forever/generate.py --check                  # compare only; exit 1 on a difference
  python3 tools/forever/generate.py --cache /tmp/wago        # keep the downloaded tables

Exit code 1 also when a generator warns (the files are still written): a
hand-kept list (pvp.EXCLUDE, item_overlay.TRADE_ITEMS) names an item the build
no longer has or has renamed, a rule can no longer tell an item's side, or
an item's limit group is not in ItemLimitCategory.
Exit code 2 on an error (a table or column missing, wago.tools failing, an
unknown generator); then nothing is written.

The tables come from wago.tools (tools/forever/wago.py); each generator is a
module in tools/forever/gen/ (GENERATORS). Without --build, each generator
reads the build its own files name in their headers, so --check compares
every file with the tables it was made from.
"""
import argparse
import collections
import difflib
import os
import sys
import traceback

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import refs  # noqa: E402
import wago  # noqa: E402
from gen import (common, dungeons, factions, gold_overlay, item_limit_groups, item_overlay, pvp,  # noqa: E402
                 quest_lines, quest_starters, world_places)

GENERATORS = [factions, dungeons, pvp, world_places, item_overlay, quest_starters, item_limit_groups, quest_lines,
              gold_overlay]


def generator_for(path):
    """The generator's NAME that writes a repository file, or None."""
    for module in GENERATORS:
        if path in module.OUTPUTS:
            return module.NAME
    return None


def pick(only):
    """The generator modules --only names (all without it). ValueError for
    a name no generator has."""
    if not only:
        return list(GENERATORS)
    names = [n.strip() for n in only.split(",") if n.strip()]
    known = {m.NAME: m for m in GENERATORS}
    unknown = [n for n in names if n not in known]
    if unknown:
        raise ValueError("unknown generator: %s (known: %s)" % (", ".join(unknown), ", ".join(known)))
    return [known[n] for n in names]


def default_builds(root, modules):
    """[(build, [modules])]: each chosen generator with the newest build its
    own files name, in GENERATORS order. ValueError when a file names none."""
    named = refs.data_builds(root)
    groups = collections.OrderedDict()
    for module in modules:
        builds = [named[p] for p in module.OUTPUTS if p in named]
        if not builds:
            raise ValueError("no build named in %s; pass --build" % ", ".join(module.OUTPUTS))
        groups.setdefault(max(builds, key=wago.build_key), []).append(module)
    return list(groups.items())


def run(tables, root, modules):
    """{path: text} of every chosen generator."""
    out = {}
    for module in modules:
        out.update(module.generate(tables, root))
    return out


def warnings(tables, modules):
    """What the chosen generators' hand-kept lists no longer match in this build."""
    out = []
    for module in modules:
        if hasattr(module, "warnings"):
            out += module.warnings(tables)
    return out


def differences(root, files):
    """[(path, unified diff lines)] for each file whose text differs."""
    out = []
    for path, text in files.items():
        try:
            old = common.read(root, path)
        except OSError:
            old = ""
        if old != text:
            diff = list(difflib.unified_diff(old.splitlines(), text.splitlines(), "a/" + path, "b/" + path,
                                             lineterm="", n=0))
            out.append((path, diff))
    return out


def main(argv=None, root=ROOT, client=None):
    parser = argparse.ArgumentParser(description="Rebuild conUI's data from WoW: Forever's client tables.")
    parser.add_argument("--build", help='a wowf build such as 1.60.1.71139, or "latest"')
    parser.add_argument("--only", help="comma-separated generators: %s" % ", ".join(m.NAME for m in GENERATORS))
    parser.add_argument("--check", action="store_true", help="write nothing; exit 1 when a file would change")
    parser.add_argument("--cache", help="folder for downloads, reused by the next run")
    parser.add_argument("--lines", type=int, default=20, help="diff lines shown per file with --check")
    args = parser.parse_args(argv)
    try:
        modules = pick(args.only)
    except ValueError as exc:
        parser.error(str(exc))

    client = client or wago.Client(cache=args.cache)
    files, notes, built = {}, [], {}
    try:
        if args.build == "latest":
            listed = client.builds()
            if not listed:
                raise ValueError("wago.tools lists no %s builds" % wago.PRODUCT)
            groups = [(listed[-1]["version"], modules)]
        elif args.build:
            groups = [(args.build, modules)]
        else:
            groups = default_builds(root, modules)
        for build, group in groups:
            tables = common.Tables(build, client.table)
            made = run(tables, root, group)
            built.update((path, build) for path in made)
            files.update(made)
            notes += warnings(tables, group)
    except (wago.WagoError, common.MissingTable, ValueError, OSError) as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2
    except (KeyError, IndexError) as exc:
        # A column or value a generator reads is not there: a changed table.
        traceback.print_exc()
        print("error: %s %s; a generator reads something this build's tables don't have"
              % (type(exc).__name__, exc), file=sys.stderr)
        return 2

    changed = differences(root, files)
    for build in dict.fromkeys(built.values()):
        mine = [p for p in files if built[p] == build]
        print("Build %s: %d of %d files %s." % (build, sum(1 for p, _d in changed if p in mine), len(mine),
                                                "differ" if args.check else "changed"))
        for path, diff in changed:
            if path not in mine:
                continue
            added = sum(1 for line in diff[2:] if line.startswith("+"))
            removed = sum(1 for line in diff[2:] if line.startswith("-"))
            print("  %s (%s): +%d -%d lines" % (path, generator_for(path), added, removed))
            if args.check:
                for line in diff[2:2 + args.lines]:
                    print("    " + line)
                if len(diff) > 2 + args.lines:
                    print("    …")
            else:
                with open(os.path.join(root, path), "w", encoding="utf-8", newline="\n") as fh:
                    fh.write(files[path])
    for note in notes:
        print("WARNING: %s" % note)
    if notes:
        print("A generator's rule or hand-kept list no longer fits; see \"Bekannte Eigenheiten\" in "
              "tools/forever/README.md.")
    return 1 if (notes or (args.check and changed)) else 0


if __name__ == "__main__":
    sys.exit(main())
