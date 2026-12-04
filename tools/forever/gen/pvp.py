"""EldoUI/Data/PvPRewards.lua: WoW: Forever's PvP rank rewards and the
battleground reputations' rewards (ItemSparse, Item, GlobalStrings, Faction).

Which items: every item that needs a standing with a battleground reputation
(a Forever faction under Alliance or Horde Forces), and Forever's weapons and
armour (ID from PVP_MIN_ID, ClassID 2 or 4) whose name is a rank reward's:
"Premier ...", "<Rank>'s ..." (the ranks are the PVP_RANK_* texts of
GlobalStrings), "... Insignia of the Horde/Alliance". Not: EXCLUDE, and items
of Forever's own factions (those are in ForeverFactions.lua).

The side of an item: its battleground faction's side; else the rank in its
name (PVP_RANK_<n>_0 are the Horde's, _1 the Alliance's; a rank both sides
have, like Sergeant, gives none); else "of the Horde/Alliance"; else the
material word after "Premier" (Silken, Lunarhide, ...), when items of that
word with a rank in their name all belong to one side. When both sides' rank
items use the word, the side stays empty and warnings() says so: one new item
can change the side of a whole group.
"""
import collections
import re

from . import common
from .common import lua, num

NAME = "pvp"
OUTPUTS = ["EldoUI/Data/PvPRewards.lua"]
TABLES = ["ItemSparse", "Item", "GlobalStrings", "Faction"]
PVP_MIN_ID = 271000  # Forever's rank rewards start at 271903; below are Classic's and Season of Discovery's
# Items the rules above take that are not rank rewards. EldoUI's own list
# left them out, and nothing in the tables tells them apart: same flags,
# quality, binding and level band as the Sergeant's Cloak, which is one.
EXCLUDE = {
    272580: "First Sergeant's Plate Bracers",
    272581: "First Sergeant's Mail Wristguards",
    281296: "Knight's Lance",
}
SIDE_WORDS = {"Horde": "H", "Alliance": "A"}
GEAR_CLASSES = ("2", "4")  # Item.ClassID: weapon, armour


def ranks(tables):
    """{rank title: {"H", "A"}} from GlobalStrings PVP_RANK_<n>_<side>."""
    out = collections.defaultdict(set)
    for row in tables.rows("GlobalStrings"):
        match = re.match(r"^PVP_RANK_(\d+)_([01])(?:_FEMALE)?$", row["BaseTag"])
        if match and int(match.group(1)) >= 5:  # 1 to 4 are the dishonored ranks
            out[row["TagText_lang"]].add("H" if match.group(2) == "0" else "A")
    return out


def rewards(tables):
    """([itemID], side(row), {word: [itemID]}): the chosen items in ID order,
    how to read an item's side, and the "Premier <word>" items whose word
    both sides' rank items use."""
    titles = ranks(tables)
    by_length = sorted(titles, key=lambda t: (-len(t), t))
    title_re = re.compile(r"(?:^|\s)(%s)'s\s" % "|".join(re.escape(t) for t in by_length))
    forever = common.forever_factions(tables)
    factions = {num(row["ID"]): common.faction_side(row) for row in forever if common.is_battleground(row)}
    own = {num(row["ID"]) for row in forever if not common.is_battleground(row)}
    sparse, items = tables.by_id("ItemSparse"), tables.by_id("Item")

    def title(name):
        match = title_re.search(name)
        return match.group(1) if match else None

    def by_name(item_id, name):
        return (item_id >= PVP_MIN_ID and items[item_id]["ClassID"] in GEAR_CLASSES
                and (name.startswith("Premier ") or title(name)
                     or re.search(r"Insignia of the (Horde|Alliance)$", name)))

    chosen = []
    for item_id, row in sorted(sparse.items()):
        if item_id in EXCLUDE or item_id not in items:
            continue
        faction = num(row["MinFactionID"])
        if faction in factions or (faction not in own and by_name(item_id, row["Display_lang"])):
            chosen.append(item_id)

    words = collections.defaultdict(set)
    for item_id in chosen:
        name = sparse[item_id]["Display_lang"]
        rank = title(name)
        if rank:
            rest = name.split(rank + "'s ", 1)[1].split()
            if len(rest) > 1:
                words[rest[0]] |= titles[rank]

    def premier_word(row):
        """The word after "Premier" when nothing else gives the item a side."""
        name = row["Display_lang"]
        parts = name.split()
        if (num(row["MinFactionID"]) in factions or title(name) or re.search(r"of the (Horde|Alliance)$", name)
                or parts[0] != "Premier" or len(parts) < 3):
            return None
        return parts[1]

    def side(row):
        name = row["Display_lang"]
        faction = num(row["MinFactionID"])
        if faction in factions:
            return factions[faction]
        rank = title(name)
        if rank:
            return next(iter(titles[rank])) if len(titles[rank]) == 1 else ""
        match = re.search(r"of the (Horde|Alliance)$", name)
        if match:
            return SIDE_WORDS[match.group(1)]
        word = premier_word(row)
        return next(iter(words[word])) if len(words.get(word, ())) == 1 else ""

    unclear = collections.defaultdict(list)
    for item_id in chosen:
        word = premier_word(sparse[item_id])
        if len(words.get(word, ())) > 1:
            unclear[word].append(item_id)
    return chosen, side, unclear


def warnings(tables):
    """EXCLUDE entries a build no longer has or has renamed (check whether the
    list still means what it says), and "Premier <word>" items that lost
    their side because both sides' rank items now use the word."""
    sparse = tables.by_id("ItemSparse")
    out = []
    for item_id, name in sorted(EXCLUDE.items()):
        row = sparse.get(item_id)
        if row is None:
            out.append("pvp.EXCLUDE: %d (%s) is not in ItemSparse any more" % (item_id, name))
        elif row["Display_lang"] != name:
            out.append("pvp.EXCLUDE: %d is now %r, not %r" % (item_id, row["Display_lang"], name))
    for word, ids in sorted(rewards(tables)[2].items()):
        out.append("pvp: %d \"Premier %s ...\" items (%s) get no side: rank items of both sides use %r"
                   % (len(ids), word, ", ".join(str(i) for i in ids[:5]) + (", ..." if len(ids) > 5 else ""), word))
    return out


def generate(tables, root):
    chosen, side, _unclear = rewards(tables)
    sparse, items = tables.by_id("ItemSparse"), tables.by_id("Item")
    build = tables.build
    out = [
        "-- Generated by %s; do not edit by hand." % common.generated_by(NAME),
        "-- WoW: Forever's PvP rank rewards as the client lists them (ItemSparse, Item,",
        "-- GlobalStrings, Faction): \"name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|side|set|faction:standing\".",
        "-- side: H Horde, A Alliance, empty for both. faction:standing: a battleground",
        "-- reputation reward and the standing it needs (0 Hated .. 7 Exalted). The rank",
        "-- each rank reward needs comes from the game (C_MajorFactions.GetRenownRewardsForLevel),",
        "-- never from here.",
        "-- Client tables of WoW: Forever %s." % build,
        "local _, E = ...",
        "",
        "E.pvpRewards = {",
        "\tbuild = %s," % lua(build),
        "\titems = {",
    ]
    for item_id in chosen:
        row = sparse[item_id]
        out.append("\t\t[%d] = %s," % (item_id, lua(common.pack_item(row, items[item_id], side(row)))))
    out += ["\t},", "}", ""]
    return {OUTPUTS[0]: "\n".join(out)}
