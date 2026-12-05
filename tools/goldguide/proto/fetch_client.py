"""Fetch the client tables the gold guide prototype reads from wago.tools
(read-only, through tools/forever/wago.py) into a folder as CSV.

  python3 tools/goldguide/proto/fetch_client.py <folder>

WoW: Forever (latest build): ItemSparse, FactionTemplate, UiMap,
UiMapAssignment, AreaTable; Classic Era 1.15.9.70576 (the build of
tools/lootdata/export.py): ItemSparse as ItemSparse_era.csv.
Scratch tool for the plan in tools/goldguide/BAUPLAN.md. Apache-2.0.
"""
import csv, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "forever"))
import wago  # noqa: E402

ERA = "1.15.9.70576"


def main(out):
    os.makedirs(out, exist_ok=True)
    client = wago.Client()
    build = client.builds()[-1]["version"]
    jobs = [(t, build, t) for t in ("ItemSparse", "FactionTemplate", "UiMap", "UiMapAssignment", "AreaTable")]
    jobs.append(("ItemSparse", ERA, "ItemSparse_era"))
    for table, b, name in jobs:
        header, rows = client.table(table, b)
        with open(os.path.join(out, name + ".csv"), "w", newline="") as f:
            w = csv.writer(f)
            w.writerow(header)
            w.writerows(rows)
        print("%s %s: %d rows" % (name, b, len(rows)))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
