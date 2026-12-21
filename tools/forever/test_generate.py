#!/usr/bin/env python3
"""Offline tests of the Forever data generators (tools/forever/generate.py,
tools/forever/gen/): no network.

  python3 tools/forever/test_generate.py

Small stand-in client tables go through each generator; a stand-in
repository in a temporary folder takes --check and the writing run.
"""
import contextlib
import io
import os
import re
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import generate as G  # noqa: E402
import refs  # noqa: E402
import watch_forever as F  # noqa: E402
from gen import (common, dungeons, factions, gold_overlay, item_limit_groups, item_overlay, pvp, quest_lines,  # noqa: E402
                 quest_starters, world_places)

failures = 0
count = 0


def check(name, got, want):
    global failures, count
    count += 1
    if got != want:
        failures += 1
        print("FAIL %s\n  got:  %r\n  want: %r" % (name, got, want))


def ok(name, cond):
    check(name, bool(cond), True)


BUILD = "1.60.1.90001"
ALLIANCE_MASK = "-1321907123"   # Human (bit 0) and the other Alliance races
HORDE_MASK = "1309324210"       # Orc (bit 1) and the other Horde races


def table(rows):
    """(header, rows) as wago.Client.table gives them; missing cells are "0"."""
    header = []
    for row in rows:
        for key in row:
            if key not in header:
                header.append(key)
    return header, [[str(row.get(key, "0")) for key in header] for row in rows]


def item(iid, name, **cells):
    sparse = {"ID": iid, "Display_lang": name, "OverallQualityID": 3, "InventoryType": 0, "ItemLevel": 1,
              "RequiredLevel": 0, "AllowableClass": -1, "ItemSet": 0, "MinFactionID": 0, "MinReputation": 0,
              "Flags_1": 8192, "Bonding": 1, "SellPrice": 0, "StartQuestID": 0, "ItemDelay": 0,
              "LimitCategory": 0}
    for i in range(10):
        sparse["StatModifier_bonusStat_%d" % i] = -1
    sparse.update(cells)
    return sparse


def faction(fid, name, index, side="", parent=0, flags=0, top=42999):
    row = {"ID": fid, "Name_lang": name, "ReputationIndex": index, "ParentFactionID": parent, "Flags": flags,
           "ReputationRaceMasks0_0": -1, "ReputationRaceMasks0_1": -1, "ReputationMax_0": top}
    if side:
        row.update({"ReputationRaceMasks0_0": ALLIANCE_MASK if side == "A" else HORDE_MASK,
                    "ReputationRaceMasks1_0": HORDE_MASK if side == "A" else ALLIANCE_MASK,
                    "ReputationBase_1": common.HATED, "ReputationMax_1": common.HATED})
    return row


def tables(data, build=BUILD):
    data = {name: table(rows) for name, rows in data.items()}
    return common.Tables(build, lambda name, b: data.get(name))


FACTIONS = [
    faction(72, "Stormwind", 19, "A"),                              # Classic: left out
    faction(2600, "Kirin Tor", 58, "A"),
    faction(2601, "Earthen Ring", 65, "H", top=12500),
    faction(2602, "Watchers", 56),
    faction(2603, "Hidden Track", 64, flags=78),                  # Flags 8: hidden
    faction(2604, "DNT Test Reputation", 66),
    faction(2605, "Darkspear Raiders", 67, "H", parent=892),       # battleground reputation
    faction(2606, "Theramore Force", 68, "A", parent=891),
    faction(2607, "No Bar", -1),
]
ITEM_ROWS = [
    item(270001, "Kirin Tor Tabard", OverallQualityID=1, InventoryType=19, ItemLevel=20, MinFactionID=2600,
         MinReputation=7),
    item(270002, "Plans: Helm", OverallQualityID=2, MinFactionID=2601, MinReputation=4),
    item(270003, "Signet", InventoryType=11, ItemLevel=63, RequiredLevel=60, MinFactionID=2602, MinReputation=4,
         Flags_1=24577),                                                     # flag 1: Horde only
    item(270004, "Hidden Reward", MinFactionID=2603, MinReputation=5),
    item(271903, "Enriched Seal", InventoryType=12, MinFactionID=2606, MinReputation=4),
    item(272001, "Premier Warlord's Magus Raiment", OverallQualityID=4, InventoryType=20, AllowableClass=128,
         ItemSet=387),
    item(272002, "Premier Magus Cuffs", InventoryType=9, AllowableClass=128),
    item(272003, "Premier Marshal's Silk Spaulders", OverallQualityID=4, AllowableClass=128),
    item(272004, "Premier Silk Sash", AllowableClass=128),
    item(272005, "Premier Sergeant's Cloak", InventoryType=16),
    item(272006, "Premier Emboldened Chest Seal", OverallQualityID=4),
    item(272007, "Greater Insignia of the Horde", InventoryType=12),
    item(272008, "Premier Tome", OverallQualityID=4),
    item(272580, "First Sergeant's Plate Bracers"),                          # pvp.EXCLUDE
    item(250598, "Champion's Legplates"),                                    # below PVP_MIN_ID
    item(272009, "Darkspear Battle Tabard", OverallQualityID=1, MinFactionID=2605, MinReputation=7),
    item(1307, "Gold Pickup Schedule", StartQuestID=123),
    item(1357, "Captain Sander's Treasure Map", StartQuestID=136),
    item(1358, "A Clue to Sander's Treasure", StartQuestID=99999),           # no such quest
]
GLOBAL_STRINGS = [{"ID": 1, "BaseTag": tag, "TagText_lang": text, "Flags": 1} for tag, text in [
    ("PVP_RANK_1_0", "Pariah"), ("PVP_RANK_7_0", "Sergeant"), ("PVP_RANK_7_1", "Sergeant"),
    ("PVP_RANK_16_0", "General"), ("PVP_RANK_16_1", "Marshal"), ("PVP_RANK_16_1_FEMALE", "Marshal"),
    ("PVP_RANK_17_0", "Warlord"), ("PVP_RANK_18_1", "Grand Marshal"), ("PVP_RANK_10_1", "Knight"),
    ("PVP_RANK_9_0", "First Sergeant"), ("PVP_RANK_14_0", "Champion")]]


def items_of(text):
    return dict((int(k), v) for k, v in re.findall(r'\[(\d+)\] = "([^"]*)"', text))


# ----------------------------------------------------------------------
# Factions
# ----------------------------------------------------------------------
data = {"Faction": FACTIONS, "ItemSparse": ITEM_ROWS,
        "Item": [{"ID": r["ID"], "ClassID": 4, "SubclassID": 0} for r in ITEM_ROWS],
        "GlobalStrings": GLOBAL_STRINGS}
text = factions.generate(tables(data), ROOT)["EldoUI/Data/ForeverFactions.lua"]
check("factions: first line", text.split("\n")[0],
      "-- Generated by tools/forever/generate.py (factions); do not edit by hand.")
ok("factions: build", '\tbuild = "%s",' % BUILD in text and "Client tables of WoW: Forever %s." % BUILD in text)
check("factions: list, order, side, cap", re.findall(r"\{ (\d+), \"(\w*)\", (\w+), \"([^\"]+)\" \}", text), [
    ("2602", "", "nil", "Watchers"), ("2600", "A", "nil", "Kirin Tor"), ("2601", "H", "12500", "Earthen Ring"),
    ("2605", "H", "nil", "Darkspear Raiders"), ("2606", "A", "nil", "Theramore Force")])
check("factions: items", items_of(text), {
    270001: "Kirin Tor Tabard|1|4|0|19|20|0||A||2600:7",
    270002: "Plans: Helm|2|4|0|0|1|0||H||2601:4",
    270003: "Signet|3|4|0|11|63|60||H||2602:4",
})
ok("factions: ends with a newline", text.endswith("\n}\n"))
brood = dict(faction(2610, "Brood of Nozdormu", 70), ReputationBase_0=common.HATED)  # Hated for every race
check("faction side: Hated for every race is both sides' faction", common.faction_side(brood), "")
check("faction side: Alliance races Hated", common.faction_side(faction(1, "x", 1, "H")), "H")
check("faction side: Horde races Hated", common.faction_side(faction(1, "x", 1, "A")), "A")
check("class mask", [common.class_mask(v) for v in ("-1", "0", "", "128", "-1136")],
      ["", "", "", "128", "261008"])                      # -1136: Priest, Mage, Warlock as the loot data writes it

# ----------------------------------------------------------------------
# PvP rewards
# ----------------------------------------------------------------------
PVP_DATA = dict(data)
text = pvp.generate(tables(data), ROOT)["EldoUI/Data/PvPRewards.lua"]
check("pvp: items and sides", items_of(text), {
    271903: "Enriched Seal|3|4|0|12|1|0||A||2606:4",                       # the faction's side
    272001: "Premier Warlord's Magus Raiment|4|4|0|20|1|0|128|H|387",      # Warlord: Horde
    272002: "Premier Magus Cuffs|3|4|0|9|1|0|128|H|",                      # Magus: like the Warlord's
    272003: "Premier Marshal's Silk Spaulders|4|4|0|0|1|0|128|A|",
    272004: "Premier Silk Sash|3|4|0|0|1|0|128|A|",
    272005: "Premier Sergeant's Cloak|3|4|0|16|1|0|||",                    # both sides have Sergeant
    272006: "Premier Emboldened Chest Seal|4|4|0|0|1|0|||",
    272007: "Greater Insignia of the Horde|3|4|0|12|1|0||H|",
    272008: "Premier Tome|4|4|0|0|1|0|||",
    272009: "Darkspear Battle Tabard|1|4|0|0|1|0||H||2605:7",
})
check("pvp: no warnings", pvp.warnings(tables(data)), [
    "pvp.EXCLUDE: 272581 (First Sergeant's Mail Wristguards) is not in ItemSparse any more",
    "pvp.EXCLUDE: 281296 (Knight's Lance) is not in ItemSparse any more"])


def pvp_with(rows, classes=None):
    """PvPRewards items and warnings with rows added to the data above."""
    more = dict(data, ItemSparse=ITEM_ROWS + rows,
                Item=[{"ID": r["ID"], "ClassID": (classes or {}).get(r["ID"], 4), "SubclassID": 0}
                      for r in ITEM_ROWS + rows])
    return items_of(pvp.generate(tables(more), ROOT)["EldoUI/Data/PvPRewards.lua"]), pvp.warnings(tables(more)), more


got, notes, _ = pvp_with([item(272010, "Premier General's Silk Gloves")])      # Silk: now both sides' word
check("pvp: a word both sides use leaves the side empty", got[272004], "Premier Silk Sash|3|4|0|0|1|0|128||")
check("pvp: ... and says so", notes[-1], "pvp: 1 \"Premier Silk ...\" items (272004) get no side: rank items of "
      "both sides use 'Silk'")
got, notes, _ = pvp_with([item(272011, "Champion's Writ of Passage"), item(272012, "Premier Fishing Lure")],
                         classes={272011: 12, 272012: 0})
check("pvp: only weapons and armour by name", [i for i in (272011, 272012) if i in got], [])
got, notes, more = pvp_with([item(272013, "Champion's Signet of the Watch", MinFactionID=2602, MinReputation=5)])
check("pvp: an item of Forever's own factions is not a rank reward", 272013 in got, False)
ok("pvp: ... it is the faction's", "[272013] = " in factions.generate(tables(more), ROOT)["EldoUI/Data/ForeverFactions.lua"])
got, notes, _ = pvp_with([item(19505, "Warsong Battle Tabard", MinFactionID=2605, MinReputation=5)])
check("pvp: a battleground reward below PVP_MIN_ID", got.get(19505), "Warsong Battle Tabard|3|4|0|0|1|0||H||2605:5")
check("pvp: ranks", dict(pvp.ranks(tables(data))), {
    "Sergeant": {"H", "A"}, "General": {"H"}, "Marshal": {"A"}, "Warlord": {"H"}, "Grand Marshal": {"A"},
    "Knight": {"A"}, "First Sergeant": {"H"}, "Champion": {"H"}})

# ----------------------------------------------------------------------
# Quest starters, world places
# ----------------------------------------------------------------------
data["QuestV2"] = [{"ID": 123}, {"ID": 136}]
text = quest_starters.generate(tables(data), ROOT)["EldoUI/Data/ForeverQuestStarters.lua"]
check("quest starters", re.findall(r"\[(\d+)\] = (\d+),", text), [("1307", "123"), ("1357", "136")])

text = world_places.generate(tables({"FactionTemplate": [
    {"ID": 1, "FactionGroup": 3}, {"ID": 2, "FactionGroup": 5}, {"ID": 7, "FactionGroup": 7},
    {"ID": 9, "FactionGroup": 8}, {"ID": 12, "FactionGroup": 2}]}), ROOT)["EldoUI/Data/WorldPlaceFactions.lua"]
check("world places", re.findall(r"\[(\d+)\] = \"(\w+)\"", text),
      [("1", "Alliance"), ("2", "Horde"), ("12", "Alliance")])
ok("world places: source line", "-- Source: WoW: Forever %s FactionTemplate." % BUILD in text)

# ----------------------------------------------------------------------
# Item limit groups, quest lines
# ----------------------------------------------------------------------
LIMIT_ROWS = [item(21196 + i, "Signet %d" % i, InventoryType=11, LimitCategory=475) for i in range(9)] + [
    item(18706, "Arena Master", InventoryType=12, LimitCategory=718),
    item(21115, "Battle Talisman", InventoryType=13, LimitCategory=716),
    item(21116, "Battle Talisman II", InventoryType=13, LimitCategory=716),
    item(20071, "Talisman of Arathor", InventoryType=13, LimitCategory=716),
    item(22001, "Artisan's Helm", InventoryType=1, LimitCategory=708),         # different slots, one group
    item(22002, "Artisan's Ring", InventoryType=11, LimitCategory=708),
    item(22003, "Waylaid Shipment", LimitCategory=602),                        # not worn: no warning either
    item(22004, "Carried Ring", InventoryType=11, LimitCategory=601),          # one carried: never two worn
    item(22005, "Pair of Rings", InventoryType=11, LimitCategory=720),         # two may be worn: warned
    item(22006, "Lost Ring", InventoryType=11, LimitCategory=999),             # group not in the table
    item(22007, "Plain Ring", InventoryType=11),                               # no group
]
LIMITS = [{"ID": 475, "Quantity": 1, "Flags": 1}, {"ID": 601, "Quantity": 1, "Flags": 0},
          {"ID": 602, "Quantity": 12, "Flags": 0}, {"ID": 708, "Quantity": 1, "Flags": 1},
          {"ID": 716, "Quantity": 1, "Flags": 1}, {"ID": 718, "Quantity": 1, "Flags": 3},
          {"ID": 720, "Quantity": 2, "Flags": 1}, {"ID": 730, "Quantity": 0, "Flags": 1}]
limit_tables = tables({"ItemSparse": LIMIT_ROWS, "ItemLimitCategory": LIMITS})
text = item_limit_groups.generate(limit_tables, ROOT)["EldoUI/Data/ItemLimitGroups.lua"]
body = text.split("E.ItemLimitGroups = {\n")[1]
check("item limit groups", body, "\n".join([
    "\t-- group 475: 9 items",
    "\t" + " ".join("[%d] = 475," % (21196 + i) for i in range(8)),
    "\t[21204] = 475,",
    "\t-- group 601: 1 item",
    "\t[22004] = 601,",
    "\t-- group 708: 2 items",
    "\t[22001] = 708, [22002] = 708,",
    "\t-- group 716: 3 items",
    "\t[20071] = 716, [21115] = 716, [21116] = 716,",
    "\t-- group 718: 1 item",
    "\t[18706] = 718,",
    "}", ""]))
ok("item limit groups: build line",
   "-- Client tables: ItemSparse and ItemLimitCategory of WoW: Forever %s." % BUILD in text)
check("item limit groups: groups the file can't hold", item_limit_groups.warnings(limit_tables), [
    "item_limit_groups: group 720 (items 22005) allows 2, the file only \"one of these\"; left out",
    "item_limit_groups: group 999 (items 22006) is not in ItemLimitCategory"])
SLOTS = (2, 14, 21, 22, 23, 5, 7, 16)   # neck, shield, main hand, off hand, held in off hand, chest, legs, back
slot_tables = tables({
    "ItemSparse": [item(31000 + slot, "Slot %d" % slot, InventoryType=slot, LimitCategory=740) for slot in SLOTS]
    + [item(31100, "Rare Gem", InventoryType=0, LimitCategory=740),
       item(31101, "Zero Ring", InventoryType=11, LimitCategory=730), item(31102, "Zero Gem", LimitCategory=730)],
    "ItemLimitCategory": LIMITS + [{"ID": 740, "Quantity": 1, "Flags": 1}]})
check("item limit groups: every slot, nothing that can't be worn",
      item_limit_groups.groups(slot_tables), [(740, sorted(31000 + slot for slot in SLOTS))])
check("item limit groups: a group that allows none", item_limit_groups.warnings(slot_tables),
      ['item_limit_groups: group 730 (items 31101) allows 0, the file only "one of these"; left out'])
check("item limit groups: at most five items named", item_limit_groups.warnings(tables({
    "ItemSparse": [item(32000 + i, "R", InventoryType=11, LimitCategory=999) for i in range(7)],
    "ItemLimitCategory": LIMITS})),
    ["item_limit_groups: group 999 (items 32000, 32001, 32002, 32003, 32004, ...) is not in ItemLimitCategory"])
check("item limit groups: eight to a line", item_limit_groups.generate(tables({
    "ItemSparse": [item(30000 + i, "R", InventoryType=11, LimitCategory=475) for i in range(8)],
    "ItemLimitCategory": LIMITS}), ROOT)["EldoUI/Data/ItemLimitGroups.lua"].count("\n\t["), 1)
check("item limit groups: none", item_limit_groups.generate(tables({"ItemSparse": [item(1, "x")],
      "ItemLimitCategory": LIMITS}), ROOT)["EldoUI/Data/ItemLimitGroups.lua"].endswith("E.ItemLimitGroups = {\n}\n"),
      True)

line_tables = tables({
    "QuestLine": [{"ID": 6026, "Name_lang": "Toxic Soil"}, {"ID": 5963, "Name_lang": 'The "Lost" Line'},
                  {"ID": 7000, "Name_lang": "Empty Line"}],
    "QuestLineXQuest": [
        {"ID": 49382, "QuestLineID": 6026, "QuestID": 92745, "OrderIndex": 2},
        {"ID": 49380, "QuestLineID": 6026, "QuestID": 92742, "OrderIndex": 0},
        {"ID": 49390, "QuestLineID": 6026, "QuestID": 92819, "OrderIndex": 10},
        {"ID": 49381, "QuestLineID": 6026, "QuestID": 92744, "OrderIndex": 1},
        # shares index 1: the lower row ID first, though its quest ID is higher
        {"ID": 49379, "QuestLineID": 6026, "QuestID": 92800, "OrderIndex": 1},
        {"ID": 48224, "QuestLineID": 5963, "QuestID": 91564, "OrderIndex": 0},
        {"ID": 50000, "QuestLineID": 8000, "QuestID": 99999, "OrderIndex": 0},   # no such line
    ]})
text = quest_lines.generate(line_tables, ROOT)["EldoUI/Data/QuestLines.lua"]
check("quest lines", text.split("E.QuestLines = {\n")[1], "\n".join([
    '\t[5963] = { name = "The \\"Lost\\" Line", quests = { 91564 } },',
    '\t[6026] = { name = "Toxic Soil", quests = { 92742, 92800, 92744, 92745, 92819 } },',
    "}", ""]))
ok("quest lines: build line", "-- Client tables: QuestLine and QuestLineXQuest of WoW: Forever %s." % BUILD in text)
check("quest lines: a line QuestLine lacks", quest_lines.warnings(line_tables),
      ["quest_lines: QuestLineXQuest names line 8000 (quests 99999), which QuestLine doesn't have"])
twice = tables({"QuestLine": [{"ID": 6026, "Name_lang": "Toxic Soil"}], "QuestLineXQuest": [
    {"ID": 1, "QuestLineID": 6026, "QuestID": 92742, "OrderIndex": 0},
    {"ID": 2, "QuestLineID": 6026, "QuestID": 92744, "OrderIndex": 1},
    {"ID": 3, "QuestLineID": 6026, "QuestID": 92742, "OrderIndex": 2}]})
check("quest lines: a quest listed twice", (quest_lines.lines(twice), quest_lines.warnings(twice)),
      ([(6026, "Toxic Soil", [92742, 92744])], ["quest_lines: line 6026 lists quest 92742 more than once"]))

# ----------------------------------------------------------------------
# Dungeons
# ----------------------------------------------------------------------
maps = [
    {"ID": 13, "MapName_lang": "Test Dungeon", "InstanceType": 1},
    {"ID": 36, "MapName_lang": "Deadmines", "InstanceType": 1},
    {"ID": 249, "MapName_lang": "Onyxia's Lair", "InstanceType": 2},
    {"ID": 489, "MapName_lang": "Warsong Gulch", "InstanceType": 3},
    {"ID": 2784, "MapName_lang": "Demon Fall Canyon", "InstanceType": 1, "Flags_2": 4322},
    {"ID": 2959, "MapName_lang": "City of Dalaran", "InstanceType": 1, "Flags_2": 119008},
    {"ID": 2980, "MapName_lang": "Dalaran City", "InstanceType": 0, "Flags_2": 2244832},
]
encounters = [
    {"ID": 2741, "Name_lang": "Rhahk'Zor", "MapID": 36, "OrderIndex": 0},
    {"ID": 3676, "Name_lang": "Miner Johnson", "MapID": 36, "OrderIndex": 1500},
    {"ID": 2742, "Name_lang": "Sneed", "MapID": 36, "OrderIndex": 1000},
    {"ID": 2999, "Name_lang": "Heroic Sneed", "MapID": 36, "OrderIndex": 500, "DifficultyID": 1},
    {"ID": 1084, "Name_lang": "Onyxia", "MapID": 249, "Flags": 1028},
    {"ID": 3078, "Name_lang": "Rahuz", "MapID": 13},
    {"ID": 3023, "Name_lang": "Grimroot", "MapID": 2784},
    {"ID": 3303, "Name_lang": "Shade of the Archmage", "MapID": 2959, "OrderIndex": 9000},
    {"ID": 3298, "Name_lang": "Arcane Anomaly", "MapID": 2959, "OrderIndex": 0, "Flags": 1028},
    {"ID": 9, "Name_lang": "Battle", "MapID": 489},
]
out = dungeons.generate(tables({"Map": maps, "DungeonEncounter": encounters}), ROOT)
check("dungeons: Forever's", out["EldoUI/Data/ForeverDungeons.lua"].split("\n")[7],
      '\t[2959] = { name = "City of Dalaran", bosses = { { id = 3298, name = "Arcane Anomaly" }, '
      '{ id = 3303, name = "Shade of the Archmage" } } },')
check("dungeons: only one of Forever's", out["EldoUI/Data/ForeverDungeons.lua"].count("name = \"City"), 1)
classic = out["EldoUI/Data/ClassicDungeonEncounters.lua"]
check("dungeons: Classic maps", re.findall(r"^\t\[(\d+)\] = \{$", classic, re.M), ["36", "249"])
check("dungeons: Classic order, base difficulty", re.findall(r"id = (\d+)", classic),
      ["2741", "2742", "3676", "1084"])

# ----------------------------------------------------------------------
# Item overlay
# ----------------------------------------------------------------------
loot = "\n".join([
    "-- Generated by tools/lootdata/generate.py",
    "local LD = EldoUI_LootData",
    "LD.items = {",
    '[744]="Thunderbrew Lager|1|0|5|0|5|0|||0||spi=1",',
    '[1913]="Studded Blackjack|1|2|4|21|10|5|||0|||5-10@1800",',
    '[2000]="Same Thing|2|4|1|7|20|15|||2||sta=3,arm=20",',
    '[2001]="A \\"Quoted\\" Name|2|4|1|7|20|15|||2",',
    '[2002]="Plain Weapon|2|2|4|21|10|5|||2|||5-10@1800",',
    '[12400]="Gone From The Client|2|4|1|7|20|15|||2",',
    '[17204]="Eye of Sulfuras|5|7|0|0|60|0|||1",',
    "}",
    "LD.itemNotes = {",
    '[17204]="Part of the recipe for Sulfuras.",',
    "}",
    "",
])
root = tempfile.mkdtemp(prefix="conui-gen-")
os.makedirs(os.path.join(root, "EldoUI_LootData"))
os.makedirs(os.path.join(root, "EldoUI", "Data"))
with open(os.path.join(root, "EldoUI_LootData", "Items.lua"), "w", encoding="utf-8") as fh:
    fh.write(loot)
check("overlay: loot data parsing", item_overlay.loot_items(loot)[2001], 'A "Quoted" Name|2|4|1|7|20|15|||2')
sparse = [
    item(744, "Keg of Thunderbrew", OverallQualityID=1, ItemLevel=5, Bonding=0, StatModifier_bonusStat_0=6),
    item(1913, "Studded Blackjack", OverallQualityID=2, InventoryType=21, ItemLevel=12, RequiredLevel=7, Bonding=2,
         ItemDelay=2200, StatModifier_bonusStat_0=4),
    item(2000, "Same Thing", OverallQualityID=2, InventoryType=7, ItemLevel=20, RequiredLevel=15, Bonding=2,
         StatModifier_bonusStat_0=7),
    item(2001, 'A "Quoted" Name', OverallQualityID=2, InventoryType=7, ItemLevel=20, RequiredLevel=15, Bonding=2,
         ItemSet=99),
    item(2002, "Plain Weapon", OverallQualityID=2, InventoryType=21, ItemLevel=10, RequiredLevel=5, Bonding=2),
    item(17204, "Eye of Sulfuras", OverallQualityID=5, ItemLevel=60, Bonding=1),
    item(5530, "Blinding Powder", Bonding=1, SellPrice=125),
]
data = {"ItemSparse": sparse, "Item": [{"ID": r["ID"], "ClassID": 4} for r in sparse]}
text = item_overlay.generate(tables(data), root)["EldoUI/Data/ItemOverlay.lua"]
check("overlay: items", items_of(text), {
    744: "Keg of Thunderbrew",                    # same stat (spi), other name
    1913: "|2|12|7|2|||str|2200",
    2001: '|||||99',
    17204: "Eye of Sulfuras|5|60||1",             # a note in the loot data: against an empty record
})
ok("overlay: a quote in a name", '[2001] = "|||||99",' in text)
ok("overlay: missing", "\tmissing = { [12400] = true }," in text)
check("overlay: trade", re.findall(r"\[(\d+)\] = \{ (\d+), (\d+) \}", text), [("5530", "1", "125")])
check("overlay: first line", text.split("\n")[0], "-- Generated by tools/forever/generate.py (item_overlay) from "
      "the WoW: Forever client tables ItemSparse and Item, build %s. Do not edit by hand." % BUILD)
check("overlay: the same item without a note", item_overlay.overlay_row(sparse[5], 'Eye of Sulfuras|5|7|0|0|60|0|||1'),
      "")
check("overlay: the noted items", item_overlay.noted_items(loot), {17204})
check("overlay: no notes block", item_overlay.noted_items(loot.split("LD.itemNotes")[0]), set())
ok("overlay: a comment line in the block", 744 in item_overlay.loot_items(loot.replace("LD.items = {\n",
                                                                                      "LD.items = {\n-- note\n\n")))
for name, broken, want in [
        ("a changed format", loot.replace('[744]="', '[744] = "'), "Items.lua:4: not an entry of LD.items"),
        ("an empty block", "LD.items = {\n}\n", "LD.items has no entries"),
        ("no block", "local LD = {}\n", "no LD.items"),
        ("a block not closed", "LD.items = {\n[1]=\"x\",\n", "LD.items is not closed")]:
    try:
        item_overlay.loot_items(broken)
        check("overlay: %s fails" % name, "no error", want)
    except ValueError as exc:
        ok("overlay: %s fails (%s)" % (name, exc), want in str(exc))


# ----------------------------------------------------------------------
# gold_overlay: Forever's sell price and binding against Gold.lua, the disenchant bands
# ----------------------------------------------------------------------
gold_text = "\n".join([
    "-- Generated by tools/lootdata/generate.py from cmangos/classic-db @ x.",
    "LD.goldMobs = {",
    '[1]="40:41:0|0|0:0:0:4:300:10|hh|10:1",',
    "}",
    "LD.goldItems = {",
    '[10]="25:1:30:o:0",',        # Forever: the same
    '[11]="100:2:40:a:0",',       # Forever: another sell price
    '[12]="50:2:40:w:0",',        # Forever: bound on pickup
    '[13]="7:1:30:o:1",',         # Forever: a quest item (bonding 4) is bound too: the same
    '[14]="9:0:10:o:0",',         # not in ItemSparse: keeps Gold.lua's values
    '[15]="9:0:10:o:0",',         # in neither table: a warning
    '[16]="5:2:20:a:0",',         # Forever: grey
    "}",
    "LD.goldNames = {",
    "}",
    "",
])
with open(os.path.join(root, "EldoUI_LootData", "Gold.lua"), "w", encoding="utf-8") as fh:
    fh.write(gold_text)
check("gold overlay: Gold.lua's items", gold_overlay.gold_items(gold_text),
      {10: (25, 0, 1), 11: (100, 0, 2), 12: (50, 0, 2), 13: (7, 1, 1), 14: (9, 0, 0), 15: (9, 0, 0), 16: (5, 0, 2)})
gold_sparse = [item(10, "Same", SellPrice=25, Bonding=0, OverallQualityID=1),
               item(11, "Dearer", SellPrice=80, Bonding=2, OverallQualityID=2),
               item(12, "Now bound", SellPrice=50, Bonding=1, OverallQualityID=2),
               item(13, "Quest", SellPrice=7, Bonding=4, OverallQualityID=1),
               item(16, "Now grey", SellPrice=5, Bonding=0, OverallQualityID=0)]
gold_data = {"ItemSparse": gold_sparse, "Item": [{"ID": i} for i in (10, 11, 12, 13, 14, 16)],
             "ItemDisenchantLoot": [
                 {"ID": 4, "Subclass": -1, "Quality": 2, "MinLevel": 5, "MaxLevel": 15, "SkillRequired": 0,
                  "ExpansionID": -2, "Class": 4},
                 {"ID": 38, "Subclass": -1, "Quality": 4, "MinLevel": 40, "MaxLevel": 45, "SkillRequired": 225,
                  "ExpansionID": -2, "Class": 2}]}
gold_file = gold_overlay.generate(tables(gold_data), root)["EldoUI/Data/ForeverGold.lua"]
check("gold overlay: only the items whose sell price, binding or quality differs",
      re.findall(r'\[(\d+)\] = "(\d+):(\d):(\d)"', gold_file),
      [("11", "80", "0", "2"), ("12", "50", "1", "2"), ("16", "5", "0", "0")])
check("gold overlay: the disenchant bands, by class, quality and level",
      re.findall(r"\{ (\d+), (\d+), (\d+), (\d+), (\d+) \}", gold_file),
      [("2", "4", "40", "45", "225"), ("4", "2", "5", "15", "0")])
check("gold overlay: first line", gold_file.split("\n")[0], "-- Generated by tools/forever/generate.py "
      "(gold_overlay) from the WoW: Forever client tables ItemSparse, Item and ItemDisenchantLoot, build %s. "
      "Do not edit by hand." % BUILD)
check("gold overlay: warnings: an item of Gold.lua Forever's Item lacks",
      gold_overlay.warnings(tables(gold_data), root),
      ["gold_overlay: 1 item(s) of EldoUI_LootData/Gold.lua are not in Forever's Item table (15): add them to "
       "tools/lootdata/overrides/gold.json notOnForever"])
gold_data["ItemDisenchantLoot"].append({"ID": 99, "Subclass": 7, "Quality": 2, "MinLevel": 5, "MaxLevel": 15,
                                        "SkillRequired": 0, "ExpansionID": -2, "Class": 2})
ok("gold overlay: warnings: a band for one subclass", "gold_overlay: ItemDisenchantLoot 99 is for subclass 7 only; "
   "ForeverGold.lua has no field for it" in gold_overlay.warnings(tables(gold_data), root))
for name, broken, want in [("no block", "LD.goldMobs = {\n}\n", "no LD.goldItems"),
                           ("a changed format", gold_text.replace('[10]="25:1:30:o:0"', '[10]="25|1"'),
                            "is not an item"),
                           ("a block not closed", gold_text.split("LD.goldNames")[0].rstrip("}\n"),
                            "not closed")]:
    try:
        gold_overlay.gold_items(broken)
        check("gold overlay: %s fails" % name, "no error", want)
    except ValueError as exc:
        ok("gold overlay: %s fails (%s)" % (name, exc), want in str(exc))
# con-5: the items only fishing gives count too (an older Gold.lua has no such block)
fish_text = gold_text.replace("LD.goldNames = {", 'LD.goldFishItems = {\n[20]="4:1:35:o:0",\n}\nLD.goldNames = {')
check("gold overlay: the items only fishing gives are read too", gold_overlay.gold_items(fish_text).get(20), (4, 0, 1))
try:
    gold_overlay.gold_items(fish_text.replace('[20]="4:1:35:o:0"', '[20]="4"'))
    check("gold overlay: a broken fishing item fails", "no error", "is not an item")
except ValueError as exc:
    ok("gold overlay: a broken fishing item fails (%s)" % exc, "LD.goldFishItems line" in str(exc))
# con-8: the items only veins give count too
mine_text = fish_text.replace("LD.goldNames = {", 'LD.goldMineItems = {\n[21]="250:1:40:o:0",\n}\nLD.goldNames = {')
check("gold overlay: the items only veins give are read too", gold_overlay.gold_items(mine_text).get(21), (250, 0, 1))

# ----------------------------------------------------------------------
# generate.py: --check, writing, the default build
# ----------------------------------------------------------------------
class Client:
    def __init__(self, data):
        self.data = {name: table(rows) for name, rows in data.items()}
        self.asked = []

    def table(self, name, build):
        self.asked.append((name, build))
        return self.data.get(name)

    def builds(self):
        return [{"version": "1.60.1.90000"}, {"version": BUILD}]


def main(args, client):
    out = io.StringIO()
    with contextlib.redirect_stdout(out), contextlib.redirect_stderr(out):
        code = G.main(args, root=root, client=client)
    return code, out.getvalue()


partial = tables(data)
notes = item_overlay.warnings(partial)
check("warnings: trade items the build lacks", sum(1 for n in notes if n.startswith("item_overlay.TRADE_ITEMS")),
      len(item_overlay.TRADE_ITEMS) - 1)
renamed = [dict(r, Display_lang="Blinding Dust") if r["ID"] == 5530 else r for r in sparse]
ok("warnings: a renamed trade item", "item_overlay.TRADE_ITEMS: 5530 is now 'Blinding Dust', not "
   "'Blinding Powder'" in item_overlay.warnings(tables({"ItemSparse": renamed})))
excluded = dict(PVP_DATA, ItemSparse=[item(272580, "First Sergeant's Plate Bracers"), item(272581, "Something Else")])
check("warnings: pvp.EXCLUDE", pvp.warnings(tables(excluded)),
      ["pvp.EXCLUDE: 272581 is now 'Something Else', not \"First Sergeant's Mail Wristguards\"",
       "pvp.EXCLUDE: 281296 (Knight's Lance) is not in ItemSparse any more"])

# The writing runs get a build that has every item of the hand-kept list.
known = {r["ID"] for r in sparse}
sparse += [item(i, name) for i, name in sorted(item_overlay.TRADE_ITEMS.items()) if i not in known]
data = {"ItemSparse": sparse, "Item": [{"ID": r["ID"], "ClassID": 4} for r in sparse]}
text = item_overlay.generate(tables(data), root)["EldoUI/Data/ItemOverlay.lua"]
check("warnings: none with every listed item", G.warnings(tables(data), [item_overlay]), [])
client = Client(data)
path = os.path.join(root, "EldoUI", "Data", "ItemOverlay.lua")
code, out = main(["--only", "item_overlay", "--build", "latest", "--check"], client)
check("check: a missing file differs", code, 1)
ok("check: names the generator", "EldoUI/Data/ItemOverlay.lua (item_overlay)" in out)
ok("check: writes nothing", not os.path.exists(path))
code, out = main(["--only", "item_overlay", "--build", "latest"], client)
check("write: exit code", code, 0)
check("write: the build", client.asked[-1], ("Item", BUILD))
with open(path, encoding="utf-8") as fh:
    check("write: the file", fh.read(), text)
client.asked.clear()
code, out = main(["--only", "item_overlay", "--check"], client)
check("check: same again", (code, "0 of 1 files differ" in out), (0, True))
check("check: default build from the file", client.asked[0][1], BUILD)
code, out = main(["--only", "item_overlay", "--check"], Client({"Item": data["Item"]}))
check("check: a table wago.tools lacks", (code, "ItemSparse: no such table" in out), (2, True))
code, out = main(["--only", "item_overlay", "--check"], Client({"ItemSparse": sparse[:7], "Item": data["Item"]}))
check("check: a hand-kept list out of date fails", code, 1)
ok("check: says which", "WARNING: item_overlay.TRADE_ITEMS: 2892 (Deadly Poison) is not in ItemSparse any more" in out
   and "Bekannte Eigenheiten" in out)
try:
    G.pick("factions,nope")
    ok("pick: unknown name fails", False)
except ValueError as exc:
    ok("pick: unknown name fails", "nope" in str(exc))
try:
    main(["--only", "nope", "--check"], client)
    check("an unknown generator: exit 2", "no exit", 2)
except SystemExit as exc:
    check("an unknown generator: exit 2", exc.code, 2)
no_column = {"ItemSparse": [{k: v for k, v in r.items() if k != "Bonding"} for r in sparse], "Item": data["Item"]}
code, out = main(["--only", "item_overlay", "--check"], Client(no_column))
check("check: a column the build lacks", (code, "error: KeyError 'Bonding'" in out), (2, True))


class NoBuilds(Client):
    def builds(self):
        return []


code, out = main(["--only", "item_overlay", "--build", "latest", "--check"], NoBuilds(data))
check("latest: wago.tools lists no build", (code, "lists no wowf builds" in out), (2, True))
with open(os.path.join(root, "EldoUI_LootData", "Items.lua"), "w", encoding="utf-8") as fh:
    fh.write(loot.replace('[744]="', '[744] = "'))
code, out = main(["--only", "item_overlay", "--build", BUILD], client)
check("write: Items.lua in a format the generator can't read", (code, "not an entry of LD.items" in out), (2, True))
with open(path, encoding="utf-8") as fh:
    check("write: ... writes nothing", fh.read(), text)
with open(os.path.join(root, "EldoUI_LootData", "Items.lua"), "w", encoding="utf-8") as fh:
    fh.write(loot)

# Without --build each generator reads the build its own files name: one
# file left on an older build is compared with that build's tables.
OLDER = "1.60.1.90000"
data["Map"], data["DungeonEncounter"] = maps, encounters
older = dungeons.generate(tables(data, OLDER), root)
for rel, body in older.items():
    with open(os.path.join(root, rel), "w", encoding="utf-8") as fh:
        fh.write(body)
client = Client(data)
code, out = main(["--only", "item_overlay,dungeons", "--check"], client)
check("check: each file against its own build", (code, sorted(set(client.asked))), (0, sorted({
    ("ItemSparse", BUILD), ("Item", BUILD), ("Map", OLDER), ("DungeonEncounter", OLDER)})))
ok("check: one line per build", "Build %s: 0 of 1 files differ." % BUILD in out
   and "Build %s: 0 of 2 files differ." % OLDER in out)
os.remove(os.path.join(root, "EldoUI", "Data", "ClassicDungeonEncounters.lua"))
with open(os.path.join(root, "EldoUI", "Data", "ForeverDungeons.lua"), "w", encoding="utf-8") as fh:
    fh.write("-- no build named here\n")
code, out = main(["--only", "dungeons", "--check"], client)
check("check: a file that names no build", (code, "pass --build" in out), (2, True))

# The watcher: what the generators would change with a new build.
NEWER = "1.60.1.90002"
check("watcher: unchanged data, newer build", F.regenerated(client, NEWER, None, root, [item_overlay]),
      {"files": [], "warnings": [], "error": None})
check("watcher: none of the generators' tables changed",
      F.regenerated(client, NEWER, {"soundkit"}, root, [item_overlay]), None)
client.asked.clear()
check("watcher: only the generators whose tables changed run",
      (F.regenerated(client, NEWER, {"itemsparse"}, root, [item_overlay, dungeons]),
       sorted({name for name, _build in client.asked})),
      ({"files": [], "warnings": [], "error": None}, ["Item", "ItemSparse"]))
changed = Client(dict(data, ItemSparse=[dict(r, ItemLevel=13) if r["ID"] == 1913 else r for r in sparse]))
check("watcher: a changed item", F.regenerated(changed, NEWER, {"itemsparse"}, root, [item_overlay]),
      {"files": [("EldoUI/Data/ItemOverlay.lua", "item_overlay", 1, 1)], "warnings": [], "error": None})
check("watcher: a table the build lacks", F.regenerated(Client({}), NEWER, None, root, [item_overlay]),
      {"files": [], "warnings": [],
       "error": "MissingTable: ItemSparse: no such table in build %s" % NEWER})
report = {"new": NEWER, "tables": [], "interface": {"ours": []},
          "generated": {"files": [("EldoUI/Data/ItemOverlay.lua", "item_overlay", 1, 1)],
                        "warnings": ["pvp.EXCLUDE: 1 is now 'x', not 'y'"], "error": None}}
check("watcher: the lines", [text for _s, text, _f in F.concerns(report)], [
    "Aus diesem Build neu erzeugt, ändern sich `EldoUI/Data/ItemOverlay.lua` (+1 −1 Zeilen); neu erzeugen: "
    "`python3 tools/forever/generate.py --build %s --only item_overlay`" % NEWER,
    "`tools/forever/generate.py` warnt: `pvp.EXCLUDE: 1 is now 'x', not 'y'`"])
shutil.rmtree(root)

# ----------------------------------------------------------------------
# The repository: each file names its generator, refs and the watcher know it
# ----------------------------------------------------------------------
names = [m.NAME for m in G.GENERATORS]
check("generators: distinct names", len(names), len(set(names)))
data_files = {path for specs in refs.DATA.values() for path, _how in specs}
builds = refs.data_builds(ROOT)
for module in G.GENERATORS:
    for path in module.OUTPUTS:
        with open(os.path.join(ROOT, path), encoding="utf-8") as fh:
            first = fh.readline()
        ok("%s: first line names %s" % (path, common.generated_by(module.NAME)),
           first.startswith("-- Generated by %s" % common.generated_by(module.NAME)))
        ok("%s: names its build" % path, path in builds)
        ok("%s: read by refs.DATA" % path, path in data_files)
        check("%s: generator_for" % path, G.generator_for(path), module.NAME)
check("generator_for: other files", G.generator_for("EldoUI/Data/Forever.lua"), None)
check("watcher: regenerate hint", F.regenerate(["EldoUI/Data/PvPRewards.lua", "EldoUI_LootData/Items.lua",
                                                "EldoUI/Data/ForeverFactions.lua"], "1.60.1.90002"),
      "python3 tools/forever/generate.py --build 1.60.1.90002 --only pvp,factions")
check("watcher: nothing to regenerate", F.regenerate(["EldoUI_LootData/Items.lua"], "1.60.1.90002"), None)

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
