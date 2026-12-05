"""Fishing data in a snapshot: tables per area, skill per area, value per cast
at vendor prices, fishing pools (tools/goldguide/BAUPLAN.md, section 4)."""
import os, sys, csv, collections
SNAP = os.environ.get("GOLD_SNAP") or sys.exit("GOLD_SNAP=<snapshot folder>")
WAGO = os.environ.get("GOLD_WAGO") or sys.exit("GOLD_WAGO=<folder from fetch_client.py>")
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv = ["x", SNAP, WAGO, os.path.normpath(os.path.join(HERE, "..", "..", "lootdata"))]
exec(open(os.path.join(HERE, "gold_proto.py")).read().split("if __name__")[0])
area = {int(r["ID"]): r for r in csv.DictReader(open(WAGO + "/AreaTable.csv"))}
FLT = collections.defaultdict(list)
for r in snap.rows("fishing_loot_template"):
    FLT[int_(r, "entry")].append(r)
skill = {int_(r, "entry"): int_(r, "skill") for r in snap.rows("skill_fishing_base_level")}
print("fishing_loot_template: %d areas, %d rows; skill_fishing_base_level: %d areas" % (len(FLT), sum(map(len, FLT.values())), len(skill)))


def fev(entry):
    out = collections.defaultdict(float)
    groups = collections.defaultdict(list)
    for r in FLT.get(entry, []):
        groups[int_(r, "groupid")].append(r)
    for g, rs in groups.items():
        own = sum(abs(float(r["ChanceOrQuestChance"])) for r in rs)
        zero = [r for r in rs if float(r["ChanceOrQuestChance"]) == 0]
        share = max(0, 100 - own) / len(zero) if (g and zero) else 0
        for r in rs:
            c = float(r["ChanceOrQuestChance"])
            if c < 0 or cond.is_event(int_(r, "condition_id")):
                continue
            c = c or share
            m = int_(r, "mincountOrRef")
            if m < 0:
                for it, (e, w) in ev("r", -m).items():
                    out[it] += c / 100 * max(1, int_(r, "maxcount")) * e
            else:
                out[int_(r, "item")] += c / 100 * (max(1, m) + max(1, int_(r, "maxcount"))) / 2
    return out


rows = []
for e in sorted(FLT):
    o = fev(e)
    v = sum(x * value(i, "A") for i, x in o.items())
    a = area.get(e, {})
    top = sorted(((x * value(i, "A"), items[i]["name"]) for i, x in o.items()), reverse=True)[:3]
    rows.append((v, e, a.get("AreaName_lang", "?"), skill.get(e), top))
rows.sort(reverse=True)
for v, e, name, sk, top in rows[:25]:
    print("%6.1f copper/cast  area %5d %-26s skill %-4s | %s" % (v, e, name, sk, ", ".join("%s %.1f" % (n, x) for x, n in top)))
pools = [r for r in snap.rows("gameobject_template") if int_(r, "type") == 25]
og, _ = C.object_guids(snap)
print("fishing pools (type 25): %d, with spawn %d, spawns %d" % (len(pools), sum(1 for r in pools if og.get(int_(r, "entry"))),
      sum(len(og.get(int_(r, "entry"), ())) for r in pools)))
