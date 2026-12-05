"""Gold farm guide prototype (tools/goldguide/BAUPLAN.md, section 5).

  python3 gold_proto.py <snapshot> <client-csv folder> <repo>/tools/lootdata [player] [lo] [hi]

The snapshot comes from tools/lootdata/build_db.sh, the client tables from
fetch_client.py. Prints the top 15 open-world spots for variant A (coins and
vendor prices) and variant B (with the INVENTED example prices in FAKE).
A measuring tool for the plan, not the addon's rule; Apache-2.0.
"""
import csv, gzip, json, math, sys, statistics, collections
from fractions import Fraction

SNAP, WAGO, GEN = sys.argv[1], sys.argv[2], sys.argv[3]
PLAYER = int(sys.argv[4]) if len(sys.argv) > 4 else 42
LO = int(sys.argv[5]) if len(sys.argv) > 5 else 38
HI = int(sys.argv[6]) if len(sys.argv) > 6 else 48
sys.path.insert(0, GEN)
from gen.common import Snapshot, int_
from gen import creatures as C, camps as K
from gen.loot import Conditions, WORLD_REFS

snap = Snapshot(SNAP)
ct = {int_(r, "Entry"): r for r in snap.rows("creature_template")}
items = {int_(r, "entry"): r for r in snap.rows("item_template")}
de_mob = {int(r["entry"]): r["name_loc3"] for r in snap.rows("de.locales_creature") if r.get("name_loc3") not in (None, "")}
de_item = {int(r["entry"]): r["name_loc3"] for r in snap.rows("de.locales_item") if r.get("name_loc3") not in (None, "")}
cond = Conditions(snap)

def rows_by(table):
    out = collections.defaultdict(list)
    for r in snap.rows(table):
        out[int_(r, "entry")].append(r)
    return out
CLT, RLT = rows_by("creature_loot_template"), rows_by("reference_loot_template")

# ---- expected items per kill --------------------------------------------
# ev(table) -> {item: (expected count, via world ref?)}
_cache = {}
def ev(kind, entry, world=False, depth=0):
    key = (kind, entry, world)
    if key in _cache:
        return _cache[key]
    if depth > 20:
        return {}
    rows = (CLT if kind == "c" else RLT).get(entry, [])
    out = collections.defaultdict(float)
    groups = collections.defaultdict(list)
    for r in rows:
        groups[int_(r, "groupid")].append(r)
    for g, rs in groups.items():
        if g == 0:
            share = None
        else:
            own = sum(abs(float(r["ChanceOrQuestChance"])) for r in rs)
            zero = [r for r in rs if float(r["ChanceOrQuestChance"]) == 0]
            share = max(0.0, 100 - own) / len(zero) if zero else 0
        for r in rs:
            c = float(r["ChanceOrQuestChance"])
            if c < 0:
                continue  # quest drop: only on the quest, not counted
            if c == 0 and g:
                c = share
            if cond.is_event(int_(r, "condition_id")):
                continue
            p = c / 100
            m = int_(r, "mincountOrRef")
            if m < 0:
                ref = -m
                w = world or ref in WORLD_REFS
                n = max(1, int_(r, "maxcount"))
                for it, (e, ww) in ev("r", ref, w, depth + 1).items():
                    out[(it, ww)] += p * n * e
            else:
                cnt = (max(1, m) + max(1, int_(r, "maxcount"))) / 2
                out[(int_(r, "item"), world)] += p * cnt
    res = {}
    for (it, w), e in out.items():
        old = res.get(it)
        res[it] = (e + (old[0] if old else 0), w if not old else (old[1] and w))
    _cache[key] = res
    return res

# ---- Forever ItemSparse --------------------------------------------------
fsp = {}
with open(WAGO + "/ItemSparse.csv") as f:
    for r in csv.DictReader(f):
        fsp[int(r["ID"])] = r

# ---- invented auction prices (copper per unit), variant B -----------------
# ERFUNDEN. Only to show how auction prices move the ranking.
FAKE = {  # ERFUNDEN: copper per unit, no real market data
    4306: 300, 4338: 600, 14047: 1200, 10285: 2500, 4337: 2000,          # cloth, spider silk
    2772: 600, 3858: 1500, 7911: 5000,                                     # ore
    1710: 1500, 3928: 3000, 6149: 1500, 13443: 4000,                       # potions
    11137: 3000, 11176: 5000, 11135: 6000, 11174: 6000, 11139: 8000, 11177: 10000,  # enchanting
    7067: 2000, 7068: 3000, 7069: 2500, 7070: 2000,                        # elementals
    7075: 1500, 7077: 1500, 7079: 1500, 7081: 1500, 7972: 1500,
    7076: 15000, 7078: 15000, 7080: 15000, 7082: 15000,                    # essences
    7909: 4000, 7910: 10000, 3864: 3000,                                   # gems
    8151: 300, 8152: 600,                                                  # mojo
}
GREEN_X, BLUE_X = 3, 4   # ERFUNDEN: green/blue world drops = vendor price x 3 / x 4

def vendor(it):
    r = items.get(it)
    return int_(r, "SellPrice") if r else 0

def value(it, variant):
    r = items.get(it)
    if not r:
        return 0
    v = int_(r, "SellPrice")
    q, bond = int_(r, "Quality"), int_(r, "bonding")
    if variant == "A" or q == 0 or bond in (1, 4):
        return v
    if it in FAKE:
        return FAKE[it]
    if q == 2:
        return v * GREEN_X
    if q >= 3:
        return v * BLUE_X
    return v

# ---- faction (Forever FactionTemplate) ------------------------------------
ft = {}
with open(WAGO + "/FactionTemplate.csv") as f:
    for r in csv.DictReader(f):
        ft[int(r["ID"])] = {k: int(float(v)) for k, v in r.items()}
HORDE = ft[2]
def rel(cid):
    t = ft.get(cid)
    if not t:
        return "unknown"
    if t["FactionGroup"] & 6:
        return "player-side"   # Alliance or Horde member (guards, towns)
    enemies = {t["Enemies_%d" % i] for i in range(8)} - {0}
    friends = {t["Friend_%d" % i] for i in range(8)} - {0}
    if HORDE["Faction"] in enemies or t["EnemyGroup"] & HORDE["FactionGroup"]:
        return "hostile"
    if HORDE["Faction"] in friends or t["FriendGroup"] & HORDE["FactionGroup"]:
        return "friendly"
    return "neutral"

# ---- zones (Forever UiMapAssignment) ---------------------------------------
uimap = {}
with open(WAGO + "/UiMap.csv") as f:
    for r in csv.DictReader(f):
        uimap[int(r["ID"])] = (r["Name_lang"], int(r["Type"]))
assign = []
with open(WAGO + "/UiMapAssignment.csv") as f:
    for r in csv.DictReader(f):
        u = int(r["UiMapID"])
        if uimap.get(u, ("", 0))[1] != 3 or u > 2000:
            continue  # zones only; Forever's extra maps (Hyjal, Zephras Isle ...) overlap Classic zones as boxes
        assign.append((int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]), float(r["Region_3"]), float(r["Region_4"]), u))
def zone(m, x, y):
    best = None
    for mm, x0, y0, x1, y1, u in assign:
        if mm == m and x0 <= x <= x1 and y0 <= y <= y1:
            a = (x1 - x0) * (y1 - y0)
            if best is None or a < best[0]:
                best = (a, u)
    return uimap[best[1]][0] if best else "?"
DE_ZONE = {"Stranglethorn Vale": "Schlingendorntal", "Tanaris": "Tanaris", "Feralas": "Feralas", "Badlands": "Ödland",
           "Swamp of Sorrows": "Sümpfe des Elends", "The Hinterlands": "Hinterland", "Dustwallow Marsh": "Düstermarschen",
           "Desolace": "Desolace", "Arathi Highlands": "Arathihochland", "Alterac Mountains": "Alteracgebirge",
           "Thousand Needles": "Tausend Nadeln", "Searing Gorge": "Sengende Schlucht", "Azshara": "Azshara",
           "Blasted Lands": "Verwüstete Lande", "Un'Goro Crater": "Krater von Un'Goro", "Felwood": "Teufelswald",
           "Burning Steppes": "Brennende Steppe", "Western Plaguelands": "Westliche Pestländer",
           "Hillsbrad Foothills": "Vorgebirge des Hügellands", "Stonetalon Mountains": "Steinkrallengebirge",
           "Ashenvale": "Eschental", "Wetlands": "Sumpfland", "Duskwood": "Dämmerwald", "Silithus": "Silithus",
           "Eastern Plaguelands": "Östliche Pestländer", "Winterspring": "Winterquell", "Deadwind Pass": "Gebirgspass der Totenwinde",
           "Darkshore": "Dunkelküste", "The Barrens": "Brachland", "Redridge Mountains": "Rotkammgebirge"}

# ---- spawns -----------------------------------------------------------------
guids, gmap = C.spawn_guids(snap)
where = K.positions(snap, "creature")
resp = {int_(r, "guid"): ((int_(r, "spawntimesecsmin") + int_(r, "spawntimesecsmax")) / 2) for r in snap.rows("creature")}

RUN = 7.0  # yards per second, on foot (normal run speed)
def kills_per_hour(npc, lvl, rank, params):
    gs = [g for g in sorted(guids.get(npc, ())) if g in where and where[g][0] in (0, 1)]
    if not gs:
        return None
    on = K.pick_map([where[g] for g in gs])
    pts = [(where[g][1], where[g][2], where[g][3], g) for g in gs if where[g][0] == on]
    groups = K.merge(K.kmeans([p[:3] for p in pts], K.starts([p[:3] for p in pts], min(3, len(pts)))))
    camp = max(groups, key=len)
    n = len(camp)
    # nearest-neighbour distance inside the camp
    if n > 1:
        nn = statistics.mean(min(math.dist(a[:2], b[:2]) for b in camp if b is not a) for a in camp)
    else:
        nn = params["solo_walk"]
    camp_set = {tuple(p[:3]) for p in camp}
    rs = [resp[p[3]] for p in pts if tuple(p[:3]) in camp_set]
    R = statistics.mean(rs) if rs else 300
    d = (lvl - PLAYER)
    fight = params["fight"] * max(0.5, 1 + params["per_level"] * d)
    fight *= params["elite"] if rank in (1, 2) else 1
    cycle = fight * (1 + params["rest"]) + params["loot"] + max(10, nn) / RUN
    tempo = 3600 / cycle
    cap = n * 3600 / R if params["cap"] else 1e9
    cx, cy = statistics.mean(p[0] for p in camp), statistics.mean(p[1] for p in camp)
    return dict(kph=min(tempo, cap), tempo=tempo, cap=cap, n=n, R=R, nn=nn, zone=zone(on, cx, cy), map=on, total=len(gs))

BASE = dict(fight=20, per_level=0.08, elite=3.0, rest=0.25, loot=5, solo_walk=120, cap=True)

def candidates(lo=LO, hi=HI, elite=False):
    out = []
    for npc, r in ct.items():
        mn, mx, rank = int_(r, "MinLevel"), int_(r, "MaxLevel"), int_(r, "Rank")
        lvl = (mn + mx) / 2
        if not (lo <= lvl <= hi):
            continue
        if rank in (2, 3, 4):
            continue  # rares and bosses: own pages, respawn not modelled
        if rank == 1 and not elite:
            continue
        if int_(r, "NpcFlags") or int_(r, "CreatureType") == 8 or int_(r, "UnitFlags") & (0x2 | 0x2000000 | 0x100):
            continue
        if rel(int_(r, "Faction")) in ("friendly", "player-side", "unknown"):
            continue
        gs = guids.get(npc)
        if not gs or not any(gmap[g] in (0, 1) for g in gs):
            continue
        if any(gmap[g] not in (0, 1) for g in gs) and sum(gmap[g] in (0, 1) for g in gs) < len(gs) / 2:
            continue
        out.append((npc, r, lvl, rank))
    return out

def per_kill(npc, r, variant):
    gold = (int_(r, "MinLootGold") + int_(r, "MaxLootGold")) / 2
    loot = ev("c", int_(r, "LootId")) if int_(r, "LootId") else {}
    parts = []
    for it, (e, w) in loot.items():
        v = value(it, variant) * e
        if v > 0:
            parts.append((v, it, e, w))
    parts.sort(reverse=True)
    return gold, sum(p[0] for p in parts), parts

def money(c):
    c = int(round(c))
    g, s, k = c // 10000, c // 100 % 100, c % 100
    return ("%dg %02ds" % (g, s)) if g else ("%ds %02dc" % (s, k))

def ranking(variant, params=BASE, elite=False):
    rows = []
    for npc, r, lvl, rank in candidates(elite=elite):
        k = kills_per_hour(npc, lvl, rank, params)
        if not k or k["n"] < params.get("min_camp", 4):
            continue
        gold, items_v, parts = per_kill(npc, r, variant)
        pk = gold + items_v
        rows.append(dict(npc=npc, name=de_mob.get(npc, r["Name"]), en=r["Name"], lvl="%d-%d" % (int_(r, "MinLevel"), int_(r, "MaxLevel")),
                         rank=rank, gold=gold, items=items_v, pk=pk, ph=pk * k["kph"], parts=parts, **k))
    rows.sort(key=lambda x: -x["ph"])
    return rows

if __name__ == "__main__":
    mode = sys.argv[7] if len(sys.argv) > 7 else "top"
    if mode == "top":
        for variant in ("A", "B"):
            rows = ranking(variant)
            print("\n== Variante %s, Stufe %d-%d, Spieler %d, %d Kandidaten" % (variant, LO, HI, PLAYER, len(rows)))
            for i, x in enumerate(rows[:15], 1):
                top = ", ".join("%s %s" % (de_item.get(it, items[it]["name"]), money(v)) for v, it, e, w in x["parts"][:3])
                print("%2d %-28s %-22s %5s pk %-9s (Münzen %-8s) /h %-9s kph %4.0f (Tempo %3.0f, Cap %4.0f, n %d, R %3.0fs, nn %3.0fy) | %s" % (
                    i, x["name"][:28], DE_ZONE.get(x["zone"], x["zone"])[:22], x["lvl"], money(x["pk"]), money(x["gold"]), money(x["ph"]),
                    x["kph"], x["tempo"], min(x["cap"], 9999), x["n"], x["R"], x["nn"], top))
