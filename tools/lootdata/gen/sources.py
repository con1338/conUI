"""EldoUI_LootData/Sources.lua: where an item comes from (LD.sources), a
summary of the other tables.

  itemID = "n<npc>:<chance>,o<object>:<chance>,+<more>,c<quest>,q<quest>,w,v,k<spell>,t<token>"

The parts, in this order (each one only when it has something):

  n, o   the drops: every entry of LD.loot (n, a creature) and of
         creatures.object_loot() (o, an object of LD.objects; the table is
         not written to Creatures.lua) that lists the item, with the chance
         as written there (negative: a quest drop). Best first by the size
         of the chance as written (|chance|), on a tie creatures before
         objects, then by id. The first 8 (DROPS); the rest as "+<n>".
  c, q   the quests of LD.questByItem (Quests.lua) for the item: c for each
         that has it among its choice rewards, then q for each that has it
         among its fixed rewards, each by quest id. So Sources.lua names
         exactly the reward items LD.questByItem lists, and LD.items (which
         lists the keys of LD.sources) fits LD.questByItem.
  w      LD.worldDrops (World.lua) lists the item.
  v      LD.vendorByItem (Vendors.lua) lists the item.
  k      the crafts of LD.crafts (Recipes.lua) whose result is the item, by
         spell id; only for an item items.with_source() keeps (the rule of
         LD.questByItem: kept by items.kept(), named by LD.quests or
         LD.attunes, gear of quality 1 and up, or quality 3 and up). So
         no food, potions, trade goods or bags of quality 1 and 2 that
         nothing else names (388 crafts at ec4f596).
  t      the tokens of LD.tokens (Quests.lua) that give the item, by id.

An item without any part has no entry; the entries are sorted by item id.

Inputs from other files (data(path)): Creatures.lua (LD.loot), World.lua, Vendors.lua, Recipes.lua, Quests.lua (LD.quests,
LD.questByItem, LD.tokens) and Attunements.lua (LD.attunes, for
with_source()). Their generators come before this one; items (it lists the
keys of LD.sources) comes after it. sources does not read Items.lua: the
rule for k and the object drops are computed from the snapshot (the object
drops through gen/creatures.py, which reads Quests.lua, Journey.lua,
Attunements.lua, Instances.lua and World.lua).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
from . import common, creatures, inputs, items, luaread

NAME = "sources"
OUTPUTS = ["Sources.lua"]
TABLES = list(dict.fromkeys(["item_template", "spell_template", "creature_template", "creature_loot_template",
                             "gameobject_template", "gameobject_loot_template", "reference_loot_template"]
                            + creatures.TABLES))

DROPS = 8          # drops named per item, the rest as +<n>
KINDS = "no"       # on a tie: creatures (n) before objects (o)

HEAD = ('-- itemID = "n<npc>:<chance>,o<object>:<chance>,+<more>,q<quest>,c<quest>,w,v,k<spell>,t<token>" (drops '
        'best first; q = quest reward, c = quest choice reward, w = world drop, v = sold by a vendor, k = made by a '
        'craft spell, t = given for a token item)')


# ----------------------------------------------------------------------
# The parts
# ----------------------------------------------------------------------
def drops(snap, data):
    """{item: [(kind, id, chance text)]} of LD.loot (n) and
    creatures.object_loot() (o)."""
    tables = (("n", luaread.assignment(data("Creatures.lua"), "loot").items()),
              ("o", creatures.object_loot(snap, data)))
    out = {}
    for kind, entries in tables:
        for key, entry in entries:
            for part in entry.split(","):
                item, chance = part.split(":")
                out.setdefault(int(item), []).append((kind, key, chance))
    return out


def drop_parts(entries, cap=DROPS):
    """The n/o parts of one item: best |chance| first, creatures before
    objects, then by id; the first `cap`, the rest as +<n>."""
    ordered = sorted(entries, key=lambda e: (-abs(float(e[2])), KINDS.index(e[0]), e[1]))
    parts = ["%s%d:%s" % entry for entry in ordered[:cap]]
    if len(ordered) > cap:
        parts.append("+%d" % (len(ordered) - cap))
    return parts


def quest_parts(data):
    """{item: ["c<quest>", ..., "q<quest>", ...]} for the items of LD.questByItem.
    InputError when it names a quest that does not reward the item."""
    text = data("Quests.lua")
    quests = luaread.assignment(text, "quests")
    out = {}
    for item, listed in luaread.assignment(text, "questByItem").items():
        choice, fixed = [], []
        for quest in sorted(int(q) for q in listed.split(",")):
            f = inputs.fields(quests.get(quest, ""), inputs.QUEST_FIELDS)
            in_choice = item in inputs.first_ids(f[inputs.CHOICE_REWARDS])
            in_fixed = item in inputs.first_ids(f[inputs.REWARDS])
            if not (in_choice or in_fixed):
                raise common.InputError("Quests.lua: LD.questByItem lists quest %d for item %d, but LD.quests has "
                                        "no such quest or it does not reward the item" % (quest, item))
            if in_choice:
                choice.append(quest)
            if in_fixed:
                fixed.append(quest)
        out[item] = ["c%d" % q for q in choice] + ["q%d" % q for q in fixed]
    return out


def craft_parts(snap, data):
    """{item: ["k<spell>", ...]}: the crafts of LD.crafts by result item, for
    the items items.with_source() keeps."""
    templates = snap.by_key("item_template")
    spells = snap.by_key("spell_template", "Id")
    dropped = items.droppers(snap)
    named = inputs.named_items(data, snap)
    made = {}
    for spell, record in luaread.assignment(data("Recipes.lua"), "crafts").items():
        result = int(record.split("|")[0].split(":")[0])
        if result:
            made.setdefault(result, []).append(spell)
    out = {}
    for item, crafts in made.items():
        row = templates.get(item)
        if row is not None and items.with_source(item, row, spells, dropped.get(item, set()), named):
            out[item] = ["k%d" % spell for spell in sorted(crafts)]
    return out


def token_parts(data):
    """{item: ["t<token>", ...]} of LD.tokens ("classMask:item,...")."""
    out = {}
    for token, entry in luaread.assignment(data("Quests.lua"), "tokens").items():
        for part in entry.split(","):
            out.setdefault(int(part.split(":")[1]), set()).add(token)
    return {item: ["t%d" % t for t in sorted(tokens)] for item, tokens in out.items()}


def sources(snap, data):
    """{item: text} of LD.sources."""
    dropped = drops(snap, data)
    quests = quest_parts(data)
    world = set(luaread.assignment(data("World.lua"), "worldDrops"))
    vendors = set(luaread.assignment(data("Vendors.lua"), "vendorByItem"))
    crafts = craft_parts(snap, data)
    tokens = token_parts(data)
    out = {}
    for item in set(dropped) | set(quests) | world | vendors | set(crafts) | set(tokens):
        parts = drop_parts(dropped.get(item, [])) + quests.get(item, [])
        parts += (["w"] if item in world else []) + (["v"] if item in vendors else [])
        parts += crafts.get(item, []) + tokens.get(item, [])
        out[item] = ",".join(parts)
    return out


def generate(snap, data):
    table = sources(snap, data)
    lines = [
        common.header(snap.commit),
        "",
        "local LD = EldoUI_LootData",
        "if not LD then return end",
        HEAD,
        "LD.sources = {",
    ]
    lines += ["[%d]=%s," % (item, common.lua_string(table[item])) for item in sorted(table)]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}
