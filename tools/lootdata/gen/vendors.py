"""EldoUI_LootData/Vendors.lua: what the vendors sell, as far as the loot
guide cares (LD.vendors), who sells an item (LD.vendorByItem) and its price
(LD.price).

  LD.vendors       npcID = "itemID,..."     the kept items (KEEP below) the
                                            vendor sells, by item id; "*"
                                            when a row of it has a limited
                                            supply (maxcount > 0)
  LD.vendorByItem  itemID = "npcID,...,+<more>"  the vendors of LD.vendors
                                            that sell it, by npc id; the
                                            first 8 (BY_ITEM), the rest as
                                            "+<n>"
  LD.price         itemID = copper           BuyPrice of every item of
                                            LD.vendorByItem that has one

What a vendor sells: its npc_vendor rows and the rows of its
VendorTemplateId (npc_vendor_template); a vendor without a kept item is
left out. Which items are kept (keep()): not named like EldoUI's leftovers
(items.JUNK_NAME), and one of

  1. gear (a slot other than shirt, tabard, bag, ammo) of quality 2 and up;
  2. a recipe that teaches a craft (items.teaches());
  3. quality 3 and up (mounts, quivers, battle standards);
  4. a recipe (class 9) of quality 2 and up (Tome of Tranquilizing Shot);
  5. an item that needs reputation and that a quest of LD.quests or an
     attunement goal of LD.attunes names (Enriched Manna Biscuit, Hallowed
     Brazier of the Argent Dawn quartermasters; Blessed Sunfruit, which no
     quest names, stays out).

So white gear (the weapon and armor vendors), trade goods, food and drink,
bags, ammo and reagents are left out, even where LD.items lists them.

Inputs from other files (data(path)): LD.quests (Quests.lua) and
LD.attunes (Attunements.lua) for rule 5, through gen/inputs.py. vendors
does not read Items.lua: Sources.lua lists the vendor items ("v") and
Items.lua lists the items of Sources.lua, so the rule works on the snapshot
alone. creatures (LD.mobs: the vendors of LD.vendors) and sources come
after it.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
from . import common, inputs, items

NAME = "vendors"
OUTPUTS = ["Vendors.lua"]
TABLES = ["npc_vendor", "npc_vendor_template", "creature_template", "item_template", "spell_template",
          "quest_template"]

BY_ITEM = 8        # vendors named per item in LD.vendorByItem, the rest as +<n>
RECIPE = 9         # item class: recipe

VENDORS_HEAD = '-- npcID = "itemID,..." (kept items the vendor sells; * = limited supply)'
BY_ITEM_HEAD = '-- itemID = "npcID,...,+<more>"'
PRICE_HEAD = "-- itemID = vendor price in copper (before reputation discounts)"

int_ = common.int_


def keep(row, spells, named):
    """Is the item one the loot data lists at a vendor (module docstring)?"""
    if items.JUNK_NAME.match(row["name"]):
        return False
    quality = int_(row, "Quality")
    gear = int_(row, "InventoryType") not in common.NOT_GEAR
    if (gear and quality >= 2) or quality >= 3 or bool(items.teaches(row, spells)):
        return True
    if int_(row, "class") == RECIPE and quality >= 2:
        return True
    return int_(row, "RequiredReputationFaction") > 0 and int_(row, "entry") in named


def sold(snap):
    """{npc: [(item, limited)]}: the npc_vendor rows of every vendor and the
    rows of its VendorTemplateId, in table order."""
    own, templates = {}, {}
    for row in snap.rows("npc_vendor"):
        own.setdefault(int_(row, "entry"), []).append(row)
    for row in snap.rows("npc_vendor_template"):
        templates.setdefault(int_(row, "entry"), []).append(row)
    template_of = {npc: int_(row, "VendorTemplateId")
                   for npc, row in snap.by_key("creature_template", "Entry").items()
                   if int_(row, "VendorTemplateId")}
    out = {}
    for npc in sorted(set(own) | set(template_of)):
        rows = own.get(npc, []) + templates.get(template_of.get(npc, 0), [])
        if rows:
            out[npc] = [(int_(r, "item"), int_(r, "maxcount") > 0) for r in rows]
    return out


def vendors(snap, data):
    """{npc: {item: limited}} of the kept items each vendor sells (vendors
    without one left out)."""
    templates = snap.by_key("item_template")
    spells = snap.by_key("spell_template", "Id")
    named = inputs.named_items(data, snap)
    verdict = {}
    out = {}
    for npc, rows in sold(snap).items():
        kept = {}
        for item, limited in rows:
            if item not in verdict:
                row = templates.get(item)
                verdict[item] = row is not None and keep(row, spells, named)
            if verdict[item]:
                kept[item] = kept.get(item, False) or limited
        if kept:
            out[npc] = kept
    return out


def by_item(table):
    """{item: [npc, ...]} sorted by npc."""
    out = {}
    for npc in sorted(table):
        for item in table[npc]:
            out.setdefault(item, []).append(npc)
    return out


def by_item_text(npcs, cap=BY_ITEM):
    text = ",".join(str(n) for n in npcs[:cap])
    return text + (",+%d" % (len(npcs) - cap) if len(npcs) > cap else "")


def generate(snap, data):
    table = vendors(snap, data)
    sellers = by_item(table)
    templates = snap.by_key("item_template")
    lines = [
        common.header(snap.commit),
        "",
        "local LD = EldoUI_LootData",
        "if not LD then return end",
        VENDORS_HEAD,
        "LD.vendors = {",
    ]
    lines += ["[%d]=%s," % (npc, common.lua_string(",".join("%d%s" % (item, "*" if table[npc][item] else "")
                                                           for item in sorted(table[npc]))))
              for npc in sorted(table)]
    lines += ["}", BY_ITEM_HEAD, "LD.vendorByItem = {"]
    lines += ["[%d]=%s," % (item, common.lua_string(by_item_text(sellers[item]))) for item in sorted(sellers)]
    lines += ["}", PRICE_HEAD, "LD.price = {"]
    lines += ["[%d]=%d," % (item, int_(templates[item], "BuyPrice")) for item in sorted(sellers)
              if int_(templates[item], "BuyPrice") > 0]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}
