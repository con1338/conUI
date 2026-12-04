"""EldoUI/Data/ItemOverlay.lua: WoW: Forever's own values for the items whose
Classic record in the loot data (EldoUI_LootData/Items.lua) differs
(ItemSparse, Item).

items: for every item of the loot data the client has, the fields that differ
from the Classic record: name, quality, item level, required level, binding,
set, slot, primary stats (the set of str/agi/sta/int/spi the item has, not
their amounts; "-" for none) and weapon speed (only for a weapon in both, when
the client gives one). Empty fields at the end are left out; an item with no
difference is not listed. An item with a note in the loot data (LD.itemNotes)
is compared with an empty record (see NOTES).
missing: items of the loot data the client does not have (no Item row).
trade: binding and sell price of TRADE_ITEMS, consumables the game often has
not cached when conUI asks.
"""
import re

from . import common
from .common import num

NAME = "item_overlay"
OUTPUTS = ["EldoUI/Data/ItemOverlay.lua"]
TABLES = ["ItemSparse", "Item"]
LOOT_ITEMS = "EldoUI_LootData/Items.lua"

STAT_TYPES = {4: "str", 3: "agi", 7: "sta", 5: "int", 6: "spi"}  # ItemSparse.StatModifier_bonusStat_*
STAT_ORDER = ["str", "agi", "sta", "int", "spi"]

# Rogue poisons, Blinding Powder and Gustberry Juice: the consumable bar and
# the tooltips ask for their binding and sell price before the game knows them.
TRADE_ITEMS = {
    2892: "Deadly Poison",
    2893: "Deadly Poison II",
    3775: "Crippling Poison",
    3776: "Crippling Poison II",
    5237: "Mind-numbing Poison",
    5530: "Blinding Powder",
    6947: "Instant Poison",
    6949: "Instant Poison II",
    6950: "Instant Poison III",
    6951: "Mind-numbing Poison II",
    8926: "Instant Poison IV",
    8927: "Instant Poison V",
    8928: "Instant Poison VI",
    8984: "Deadly Poison III",
    8985: "Deadly Poison IV",
    9186: "Mind-numbing Poison III",
    10918: "Wound Poison",
    10920: "Wound Poison II",
    10921: "Wound Poison III",
    10922: "Wound Poison IV",
    20844: "Deadly Poison V",
    226374: "Occult Poison I",
    234444: "Occult Poison II",
    252027: "Gustberry Juice",
}

# Items with a note in the loot data (LD.itemNotes in Items.lua) are written
# against an empty Classic record, so their row repeats values that equal the
# loot data's (name, quality, item level, required level, binding). EldoUI's
# generator read the notes into the item records and so compared these five
# with their note. Harmless: the Loot Guide applies values that are already
# there. Kept so the file stays as it is.
NOTES = "LD.itemNotes = {"

_ENTRY = re.compile(r'^\[(\d+)\]="((?:[^"\\]|\\.)*)",?\s*$')
_ESCAPES = {"n": "\n", "r": "\r", "t": "\t", "\\": "\\", '"': '"', "'": "'"}


def _block(text, opening, required=True):
    """{itemID: text} from a `LD.<name> = { [id]="...", ... }` block of
    Items.lua. A line that is no such entry stops with ValueError: a changed
    format must not give an empty overlay."""
    start = text.find(opening)
    if start < 0:
        if required:
            raise ValueError("%s: no %s" % (LOOT_ITEMS, opening.split(" ")[0]))
        return {}
    first = text.count("\n", 0, start) + 2
    out = {}
    for number, line in enumerate(text[start:].split("\n")[1:], first):
        if line.startswith("}"):
            break
        if not line.strip() or line.lstrip().startswith("--"):
            continue
        match = _ENTRY.match(line)
        if not match:
            raise ValueError("%s:%d: not an entry of %s: %r" % (LOOT_ITEMS, number, opening.split(" ")[0], line[:80]))
        out[int(match.group(1))] = re.sub(r"\\(.)", lambda m: _ESCAPES.get(m.group(1), m.group(1)),
                                          match.group(2))
    else:
        raise ValueError("%s: %s is not closed" % (LOOT_ITEMS, opening.split(" ")[0]))
    if required and not out:
        raise ValueError("%s: %s has no entries" % (LOOT_ITEMS, opening.split(" ")[0]))
    return out


def loot_items(text):
    """{itemID: packed} from the `LD.items = { ... }` block of Items.lua."""
    return _block(text, "LD.items = {")


def noted_items(text):
    """The item IDs of LD.itemNotes in Items.lua (none without the block)."""
    return set(_block(text, NOTES, required=False))


def warnings(tables):
    """TRADE_ITEMS entries a build no longer has or has renamed: check
    whether the list still means what it says."""
    sparse = tables.by_id("ItemSparse")
    out = []
    for item_id, name in sorted(TRADE_ITEMS.items()):
        row = sparse.get(item_id)
        if row is None:
            out.append("item_overlay.TRADE_ITEMS: %d (%s) is not in ItemSparse any more" % (item_id, name))
        elif row["Display_lang"] != name:
            out.append("item_overlay.TRADE_ITEMS: %d is now %r, not %r" % (item_id, row["Display_lang"], name))
    return out


def stats_of(sparse):
    have = {STAT_TYPES.get(num(sparse["StatModifier_bonusStat_%d" % i])) for i in range(10)}
    return [s for s in STAT_ORDER if s in have]


def classic_stats(fields):
    have = {pair.split("=", 1)[0] for pair in fields[11].split(",")}
    return [s for s in STAT_ORDER if s in have]


def overlay_row(sparse, classic):
    """The packed overlay row, "" when nothing differs."""
    c = (classic.split("|") if classic else []) + [""] * 20
    row = [""] * 9
    if sparse["Display_lang"] != c[0]:
        row[0] = sparse["Display_lang"]
    for i, column, field in ((1, "OverallQualityID", 1), (2, "ItemLevel", 5), (3, "RequiredLevel", 6),
                             (4, "Bonding", 9), (5, "ItemSet", 13), (6, "InventoryType", 4)):
        if num(sparse[column]) != num(c[field]):
            row[i] = str(num(sparse[column]))
    stats = stats_of(sparse)
    if stats != classic_stats(c):
        row[7] = ",".join(stats) or "-"
    speed = re.search(r"@(\d+)$", c[12])
    if speed and num(sparse["ItemDelay"]) and num(sparse["ItemDelay"]) != int(speed.group(1)):
        row[8] = str(num(sparse["ItemDelay"]))
    return "|".join(row).rstrip("|")


def generate(tables, root):
    text = common.read(root, LOOT_ITEMS)
    classic, noted = loot_items(text), noted_items(text)
    sparse, items = tables.by_id("ItemSparse"), tables.by_id("Item")
    build = tables.build
    out = [
        "-- Generated by %s from the WoW: Forever client tables ItemSparse and Item, build %s. "
        "Do not edit by hand." % (common.generated_by(NAME), build),
        "-- WoW: Forever's own values for items whose Classic record in the loot data differs.",
        "-- The Loot Guide applies them when it builds an item record (Modules/LootGuide/Data.lua).",
        "local _, E = ...",
        "",
        "E.ItemOverlay = {",
        "\tbuild = %s," % common.lua(build),
        "\t-- itemID = \"name|quality|itemLevel|reqLevel|bind|set|slot|stats|speed\": an empty field keeps the loot",
        "\t-- data's value. stats: the primary stats the item has (str, agi, sta, int, spi; \"-\" for none),",
        "\t-- speed: the weapon speed in milliseconds.",
        "\titems = {",
    ]
    for item_id in sorted(classic):
        if item_id not in sparse:
            continue
        packed = overlay_row(sparse[item_id], "" if item_id in noted else classic[item_id])
        if packed:
            out.append("\t\t[%d] = %s," % (item_id, common.lua(packed)))
    missing = sorted(i for i in classic if i not in items)
    out += [
        "\t},",
        "\t-- Items the loot data lists that the WoW: Forever client does not have.",
        "\tmissing = { %s }," % ", ".join("[%d] = true" % i for i in missing),
        "\t-- Trade values for selected consumables: itemID = { binding, sell price in copper }.",
        "\ttrade = {",
    ]
    for item_id in sorted(TRADE_ITEMS):
        if item_id in sparse:
            row = sparse[item_id]
            out.append("\t\t[%d] = { %d, %d }," % (item_id, num(row["Bonding"]), num(row["SellPrice"])))
    out += ["\t},", "}", ""]
    return {OUTPUTS[0]: "\n".join(out)}
