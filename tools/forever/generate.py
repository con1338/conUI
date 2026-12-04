#!/usr/bin/env python3
"""Rebuild conUI's data files that come from WoW: Forever's client tables.

  python3 tools/forever/generate.py                          # every file, from the build the files name
  python3 tools/forever/generate.py --build latest           # from the newest build wago.tools has
  python3 tools/forever/generate.py --build 1.60.1.71139 --only factions,pvp
  python3 tools/forever/generate.py --check                  # compare only; exit 1 on a difference
  python3 tools/forever/generate.py --cache /tmp/wago        # keep the downloaded tables

Exit code 1 also when a hand-kept list of a generator (pvp.EXCLUDE,
item_overlay.TRADE_ITEMS, item_overlay.FULL_ROWS) names an item the build no
longer has or has renamed; the files are still written.

The tables come from wago.tools (tools/forever/wago.py); each generator is a
module in tools/forever/gen/ (GENERATORS). Without --build, the build is the
newest one the generated files name in their first lines.
"""
import argparse
import difflib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True

import refs  # noqa: E402
import wago  # noqa: E402
from gen import common, dungeons, factions, item_overlay, pvp, quest_starters, world_places  # noqa: E402

GENERATORS = [factions, dungeons, pvp, world_places, item_overlay, quest_starters]


def generator_for(path):
    """The generator's NAME that writes a repository file, or None."""
    for module in GENERATORS:
        if path in module.OUTPUTS:
            return module.NAME
    return None


def pick(only):
    if not only:
        return list(GENERATORS)
    names = [n.strip() for n in only.split(",") if n.strip()]
    known = {m.NAME: m for m in GENERATORS}
    unknown = [n for n in names if n not in known]
    if unknown:
        raise SystemExit("unknown generator: %s (known: %s)" % (", ".join(unknown), ", ".join(known)))
    return [known[n] for n in names]


def default_build(root, modules):
    """The newest build the chosen generators' files name."""
    named = refs.data_builds(root)
    builds = [named[p] for m in modules for p in m.OUTPUTS if p in named]
    if not builds:
        raise SystemExit("no build named in %s; pass --build" % ", ".join(p for m in modules for p in m.OUTPUTS))
    return max(builds, key=wago.build_key)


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

    modules = pick(args.only)
    client = client or wago.Client(cache=args.cache)
    build = args.build or default_build(root, modules)
    try:
        if build == "latest":
            build = client.builds()[-1]["version"]
        tables = common.Tables(build, client.table)
        files = run(tables, root, modules)
        notes = warnings(tables, modules)
    except (wago.WagoError, common.MissingTable, ValueError, OSError) as exc:
        print("error: %s" % exc, file=sys.stderr)
        return 2

    changed = differences(root, files)
    print("Build %s: %d of %d files %s." % (build, len(changed), len(files),
                                            "differ" if args.check else "changed"))
    for path, diff in changed:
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
        print("A hand-kept list no longer matches build %s; see \"Bekannte Eigenheiten\" in tools/forever/README.md."
              % build)
    return 1 if (notes or (args.check and changed)) else 0


if __name__ == "__main__":
    sys.exit(main())
