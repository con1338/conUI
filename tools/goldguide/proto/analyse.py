import sys, collections, statistics, json, re, os
import os, sys
SNAP = os.environ.get("GOLD_SNAP") or sys.exit("GOLD_SNAP=<snapshot folder> (tools/lootdata/build_db.sh)")
WAGO = os.environ.get("GOLD_WAGO") or sys.exit("GOLD_WAGO=<folder from fetch_client.py>")
HERE = os.path.dirname(os.path.abspath(__file__))
GEN = os.path.normpath(os.path.join(HERE, "..", "..", "lootdata"))
sys.argv = ["x", SNAP, WAGO, GEN] + sys.argv[1:]
exec(open(os.path.join(HERE, 'gold_proto.py')).read().split('if __name__')[0])

def top(rows, n=15):
    return [r["npc"] for r in rows[:n]]

def overlap(a, b):
    return len(set(a) & set(b))

def spearman(base, other):
    # median absolute rank shift of the base top 15 in the other list
    pos = {r["npc"]: i for i, r in enumerate(other)}
    return statistics.median(abs(i - pos.get(n, len(other))) for i, n in enumerate(top(base)))

out = {}
for variant in ("A", "B"):
    base = ranking(variant)
    bt = top(base)
    res = []
    tests = [
        ("Kampfzeit 10 s statt 20", dict(fight=10)),
        ("Kampfzeit 30 s statt 20", dict(fight=30)),
        ("Stufeneffekt 0 statt 8 %/Stufe", dict(per_level=0)),
        ("Stufeneffekt 15 %/Stufe", dict(per_level=0.15)),
        ("Rast 0 statt 25 %", dict(rest=0)),
        ("Rast 50 %", dict(rest=0.5)),
        ("ohne Respawn-Grenze", dict(cap=False)),
        ("Lager ab 1 Spawn statt 4", dict(min_camp=1)),
        ("Lager ab 8 Spawns", dict(min_camp=8)),
    ]
    for name, change in tests:
        p = dict(BASE); p.update(change)
        o = ranking(variant, p)
        res.append((name, overlap(bt, top(o)), round(spearman(base, o), 2), o[0]["name"]))
    # value only per kill (no time model)
    pk = sorted(base, key=lambda x: -x["pk"])
    res.append(("nur Gold pro Kill (kein Zeitmodell)", overlap(bt, top(pk)), round(spearman(base, pk), 2), pk[0]["name"]))
    out[variant] = res
    print("\n== Empfindlichkeit, Variante", variant)
    for r in res:
        print("  %-38s Top15 gleich: %2d/15, Median-Rangverschiebung: %4.1f, neue Nr. 1: %s" % r)

# composition of the value per kill across candidates (variant A)
base = ranking("A")
comp = collections.Counter()
for x in base:
    comp["coins"] += x["gold"]
    for v, it, e, w in x["parts"]:
        q = int_(items[it], "Quality")
        comp[("world" if w else "direct", q)] += v
tot = sum(comp.values())
print("\n== Zusammensetzung Gold pro Kill (Variante A, %d Kandidaten, Summe)" % len(base))
for k, v in sorted(comp.items(), key=lambda kv: -kv[1]):
    print("  %-16s %5.1f %%" % (k, 100 * v / tot))
humanoid = [x for x in base if int_(ct[x["npc"]], "CreatureType") == 7]
print("  Humanoide:", len(humanoid), "Münzen-Anteil", round(100 * sum(x["gold"] for x in humanoid) / sum(x["pk"] for x in humanoid), 1), "%")
beasts = [x for x in base if int_(ct[x["npc"]], "CreatureType") == 1]
print("  Tiere:", len(beasts), "mit Münzen", sum(1 for x in beasts if x["gold"] > 0))

# elite on
e = ranking("A", elite=True)
print("\n== mit Elite (A): Elite in Top15:", sum(1 for x in e[:15] if x["rank"] == 1), [x["name"] for x in e[:15] if x["rank"] == 1][:5])
