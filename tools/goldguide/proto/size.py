"""Draft Gold.lua: how many creatures, entries and bytes."""
import os, sys
SNAP = os.environ.get("GOLD_SNAP") or sys.exit("GOLD_SNAP=<snapshot folder> (tools/lootdata/build_db.sh)")
WAGO = os.environ.get("GOLD_WAGO") or sys.exit("GOLD_WAGO=<folder from fetch_client.py>")
HERE = os.path.dirname(os.path.abspath(__file__))
GEN = os.path.normpath(os.path.join(HERE, "..", "..", "lootdata"))
sys.argv = ["x", SNAP, WAGO, GEN] + sys.argv[1:]
import sys, os, re, collections, time
exec(open(os.path.join(HERE, 'gold_proto.py')).read().split('if __name__')[0])
OUT = os.environ.get('GOLD_OUT', '/tmp/goldguide-out')
os.makedirs(OUT, exist_ok=True)
REPO = os.path.normpath(os.path.join(HERE, '..', '..', '..', 'EldoUI_LootData'))
mobs_have = set(int(m) for m in re.findall(r'^\s*\[(\d+)\]\s*=', open(REPO + '/Creatures.lua').read().split('LD.tameSpells')[0], re.M))
spawns_have = set(int(m) for m in re.findall(r'^\s*\[(\d+)\]\s*=', open(REPO + '/Spawns.lua').read().split('LD.objectSpawns')[0], re.M))
loot_have = set(int(m) for m in re.findall(r'^\s*\[(\d+)\]\s*=', open(REPO + '/Creatures.lua').read().split('LD.loot')[1].split('LD.objects')[0], re.M))
items_have = set(int(m) for m in re.findall(r'^\s*\[(\d+)\]\s*=', open(REPO + '/Items.lua').read(), re.M))
print("LD.mobs", len(mobs_have), "LD.spawns", len(spawns_have), "LD.loot", len(loot_have), "LD.items", len(items_have))

# raw table walk: direct rows and reference rows (no flattening)
def table_rows(kind, entry):
    rows = (CLT if kind == "c" else RLT).get(entry, [])
    direct, refs = collections.defaultdict(float), collections.defaultdict(float)
    groups = collections.defaultdict(list)
    for r in rows:
        groups[int_(r, "groupid")].append(r)
    for g, rs in groups.items():
        own = sum(abs(float(r["ChanceOrQuestChance"])) for r in rs)
        zero = [r for r in rs if float(r["ChanceOrQuestChance"]) == 0]
        share = max(0.0, 100 - own) / len(zero) if (g and zero) else 0
        for r in rs:
            c = float(r["ChanceOrQuestChance"])
            if c < 0 or cond.is_event(int_(r, "condition_id")):
                continue
            c = c or share
            m = int_(r, "mincountOrRef")
            if m < 0:
                refs[-m] += c / 100 * max(1, int_(r, "maxcount"))
            else:
                direct[int_(r, "item")] += c / 100 * (max(1, m) + max(1, int_(r, "maxcount"))) / 2
    return direct, refs

def sell(it):
    r = items.get(it)
    return int_(r, "SellPrice") if r else 0

def fmt(x):
    s = ("%.4g" % x)
    return s[1:] if s.startswith("0.") else s

# which creatures
sel = []
for npc, r in ct.items():
    gs = guids.get(npc)
    if not gs:
        continue
    if int_(r, "NpcFlags") or int_(r, "CreatureType") == 8 or int_(r, "UnitFlags") & (0x2 | 0x2000000 | 0x100):
        continue
    side = rel(int_(r, "Faction"))
    if side in ("friendly",):
        continue
    gold = int_(r, "MaxLootGold")
    if not int_(r, "LootId") and not gold:
        continue
    sel.append(npc)
print("Kreaturen mit Spawn, angreifbar (Horde-Sicht ohne 'friendly'), mit Loot oder Münzen:", len(sel),
      "davon in LD.mobs:", len(set(sel) & mobs_have), "neu:", len(set(sel) - mobs_have))
side_counts = collections.Counter(rel(int_(ct[n], "Faction")) for n in sel)
print("  Seiten:", dict(side_counts))
ow = [n for n in sel if any(gmap[g] in (0, 1) for g in guids[n])]
print("  davon mit Spawn in der offenen Welt:", len(ow))

def build(variant):
    """variant: 'full' every item; 'grey' grey/white without use summed to one vendor value."""
    lines_m, refs_needed, items_needed = [], set(), set()
    entries = 0
    for npc in sorted(sel):
        r = ct[npc]
        direct, refs = table_rows("c", int_(r, "LootId")) if int_(r, "LootId") else ({}, {})
        parts, greysum = [], 0.0
        bucket = collections.defaultdict(float)
        for it, e in sorted(direct.items()):
            q = int_(items[it], "Quality") if it in items else 0
            if variant == "grey" and q == 0:
                greysum += e * sell(it)
                continue
            if variant == "compact" and e < LOW_EV:
                bucket[q] += e * sell(it)
                continue
            if sell(it) == 0 and int_(items.get(it, {"bonding": 0}), "bonding") in (1, 4):
                continue  # worthless: soulbound/quest without vendor price
            if sell(it) == 0 and q < 2:
                continue
            parts.append("%d:%s" % (it, fmt(e)))
            items_needed.add(it)
        for q, v in sorted(bucket.items()):
            if v >= 0.01:
                parts.append("q%d:%s" % (q, fmt(v)))
        for ref, e in sorted(refs.items()):
            parts.append("r%d:%s" % (ref, fmt(e)))
            refs_needed.add(ref)
        entries += len(parts)
        gold = (int_(r, "MinLootGold") + int_(r, "MaxLootGold")) // 2
        gs = sorted(guids[npc])
        rs = [resp[g] for g in gs]
        respawn = int(statistics.median(rs))
        lines_m.append('\t[%d] = "%d|%d|%s%s",' % (npc, gold, respawn, ("g" + fmt(greysum) + ";") if greysum else "", ",".join(parts)))
    # reference tables, transitively
    todo, done, lines_r, ref_entries, world_entries = list(refs_needed), set(), [], 0, 0
    world_tables = 0
    while todo:
        ref = todo.pop()
        if ref in done:
            continue
        done.add(ref)
        direct, refs = table_rows("r", ref)
        parts, greysum = [], 0.0
        bucket = collections.defaultdict(float)
        for it, e in sorted(direct.items()):
            q = int_(items[it], "Quality") if it in items else 0
            if variant == "compact" and ref in WORLD_REFS:
                bucket[q] += e * sell(it)
                continue
            if variant == "grey" and q == 0:
                greysum += e * sell(it)
                continue
            if sell(it) == 0 and q < 2:
                continue
            parts.append("%d:%s" % (it, fmt(e)))
            items_needed.add(it)
        for q, v in sorted(bucket.items()):
            parts.append("q%d:%s" % (q, fmt(v)))
        for r2, e in sorted(refs.items()):
            parts.append("r%d:%s" % (r2, fmt(e)))
            todo.append(r2)
        ref_entries += len(parts)
        if ref in WORLD_REFS:
            world_tables += 1
            world_entries += len(parts)
        lines_r.append('\t[%d] = "%s%s",' % (ref, ("g" + fmt(greysum) + ";") if greysum else "", ",".join(parts)))
    lines_p = []
    for it in sorted(items_needed):
        b = int_(items[it], "bonding")
        lines_p.append('\t[%d] = %s,' % (it, ('"%db"' % sell(it)) if b in (1, 4) else str(sell(it))))
    # spawns of the new creatures
    where_all = K.positions(snap, "creature")
    lines_s = []
    for npc in sorted(set(sel) - spawns_have):
        t = K.text(guids[npc], where_all)
        if t:
            lines_s.append('\t[%d] = "%s",' % (npc, t))
    # names/levels of the new creatures
    lines_n, lines_de = [], []
    for npc in sorted(set(sel) - mobs_have):
        r = ct[npc]
        lines_n.append('\t[%d] = "%s|%d|%d|%d",' % (npc, r["Name"].replace('"', '\\"'), int_(r, "MinLevel"), int_(r, "MaxLevel"), int_(r, "Rank")))
        if npc in de_mob:
            lines_de.append('\t[%d] = "%s",' % (npc, de_mob[npc].replace('"', '\\"')))
    parts = {
        "goldMobs": lines_m, "goldRefs": lines_r, "sell": lines_p, "goldSpawns": lines_s, "goldNames": lines_n,
    }
    text = "local LD = EldoUI_LootData\n" + "".join("LD.%s = {\n%s\n}\n" % (k, "\n".join(v)) for k, v in parts.items())
    de = "LD.L.goldNames = {\n%s\n}\n" % "\n".join(lines_de)
    return text, de, dict(mobs=len(lines_m), mob_entries=entries, refs=len(lines_r), ref_entries=ref_entries,
                          world_tables=world_tables, world_entries=world_entries, prices=len(lines_p),
                          new_spawns=len(lines_s), new_names=len(lines_n),
                          bytes={k: len(("\n".join(v)).encode()) for k, v in parts.items()}, de_bytes=len(de.encode()))

LOW_EV = 0.001
for v in ("full", "compact"):
    text, de, info = build(v)
    open(OUT + "/Gold_%s.lua" % v, "w").write(text)
    open(OUT + "/Gold_%s_de.lua" % v, "w").write(de)
    print("\n==", v, "Gesamt %.0f KB (+ deDE %.0f KB)" % (len(text.encode()) / 1024, info["de_bytes"] / 1024))
    for k, val in info.items():
        print("  ", k, val)

# world drop tables alone
wt = [e for e in RLT if e in WORLD_REFS]
rows = sum(len(RLT[e]) for e in wt)
print("\nWelt-Drop-Tabellen 60000-60999 in classic-db:", len(wt), "Tabellen,", rows, "Zeilen")
q = collections.Counter()
for e in wt:
    for r in RLT[e]:
        it = int_(r, "item")
        if int_(r, "mincountOrRef") >= 0 and it in items:
            q[int_(items[it], "Quality")] += 1
print("  Zeilen nach Qualität:", dict(sorted(q.items())))
users = sum(1 for n in sel if any(-int_(r, "mincountOrRef") in WORLD_REFS for r in CLT.get(int_(ct[n], "LootId"), [])))
print("  Kreaturen der Auswahl mit Welt-Drop-Verweis:", users)
