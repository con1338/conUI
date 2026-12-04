"""EldoUI_LootData/Items.lua: one record per item the loot data knows
(LD.items) and our own short notes on a few of them (LD.itemNotes).

  itemID = "name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|
            raceMask|bind|skill:rank|stats|weapon|set|spells|flags|
            startsQuest|faction:rank|honorRank|teaches"

Empty fields at the end are left out. Fields 1-7, 10, 14, 17 and 19 are
item_template as it is (name without trailing blanks); the others:

  classMask, raceMask  empty when the item allows every class (all of 1503)
                       or race (all of 255), or the mask is 0 or -1
  skill:rank           RequiredSkill:RequiredSkillRank, empty without a skill
  faction:rank         RequiredReputationFaction:RequiredReputationRank
  stats                key=value, keys sorted: the item's own stats, armor,
                       resistances and block value, plus what its equip
                       spells give (STAT_AURAS); a key whose sum is 0 is left
                       out
  weapon               min-max[+min-max:school...]@delay; every damage range
                       with a maximum above 0, the first without its school;
                       the values rounded half to even (20.5 -> 20)
  spells               u<id> use, p<id> chance on hit, e<id> an equip spell
                       with an effect the stats do not show; slot order
  flags                U unique (maxcount 1), M mount (a spell with aura 78),
                       P companion (a spell with effect 97), B<n> bag slots
  teaches              the craft a recipe teaches: a use spell's effect 36
                       (learn spell) whose spell creates an item (24) or
                       enchants one (53)

Which items (tools/lootdata/README.md, "Items.lua"): gear (a slot other than
shirt, tabard, bag, ammo) of quality 2 and up, gear of quality 1 that a
creature or a chest drops, recipes that teach a craft, other items of
quality 3 and up that a creature drops; items named like EldoUI's leftovers
(JUNK_NAME) only through the next rule. And every item the other files
name: the keys of LD.sources, the required, provided and quest-starting
items of LD.quests and the goal items of LD.attunes.

Unlike gen/loot.py (rule 1 there), droppers() follows every reference
table, the random world drop tables 60000-60999 included: white gear that
only a world drop table gives is still in LD.items (14086 Beaded Sandals).

LD.itemNotes comes from tools/lootdata/overrides/notes.json (schema in
gen/overrides.py); a note on an item LD.items lacks is a warning. So is a
reward of LD.quests that LD.items lists but LD.questByItem (Quests.lua)
does not (unlisted_rewards()).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import os
import re

from . import common, inputs, luaread, overrides

NAME = "items"
OUTPUTS = ["Items.lua"]
TABLES = ["item_template", "spell_template", "creature_template", "creature_loot_template",
          "gameobject_template", "gameobject_loot_template", "reference_loot_template"]
NOTES = os.path.join(overrides.FOLDER, "notes.json")

FIELDS = ("name|quality|class|subclass|slot|itemLevel|reqLevel|classMask|raceMask|bind|skill:rank|stats|weapon|"
          "set|spells|flags|startsQuest|faction:rank|honorRank|teaches")

ALL_CLASSES = 1503  # warrior, paladin, hunter, rogue, priest, shaman, mage, warlock, druid
ALL_RACES = 255     # the eight Classic races

# item_template stat_type -> key. Classic items use only these; another type
# is an error rather than a guessed key.
STAT_TYPES = {3: "agi", 4: "str", 5: "int", 6: "spi", 7: "sta"}
ITEM_COLUMNS = [("armor", "arm"), ("holy_res", "holy"), ("fire_res", "fire"), ("nature_res", "nature"),
                ("frost_res", "frost"), ("shadow_res", "shadow"), ("arcane_res", "arcane"), ("block", "blk")]

# Equip spells: SPELL_EFFECT_APPLY_AURA (6) with these auras add to the stats.
STAT_AURAS = {
    47: "parry", 49: "dodge", 51: "block", 52: "crit", 54: "hit", 55: "shit", 57: "scrit", 99: "ap",
    124: "rap", 135: "heal", 158: "blk", 161: "hp5",
}
# Aura 13 (spell damage) and 71 (spell crit) take a school mask; 22
# (resistance) a mask with armor in bit 0.
SCHOOLS = {1: "holy", 2: "fire", 3: "nature", 4: "frost", 5: "shadow", 6: "arcane"}
ALL_MAGIC = 126
RESISTANCES = {0: "arm", 1: "holy", 2: "fire", 3: "nature", 4: "frost", 5: "shadow", 6: "arcane"}
# Aura 30 (skill): defense is "def", weapon skills "ws<skill>", others nothing.
DEFENSE = 95
WEAPON_SKILLS = {43, 44, 45, 46, 54, 55, 136, 160, 162, 172, 173, 176, 226, 228, 229, 473}

TRIGGERS = {0: "u", 1: "e", 2: "p"}
NOT_GEAR = common.NOT_GEAR
# EldoUI's leftovers: "Deprecated ...", "Test ...", "ZZZZZ sword", "Monster - ...".
JUNK_NAME = re.compile(r"(Deprecated|Test\b|TEST\b|ZZ|Monster - )")
CHEST = common.CHEST
int_ = common.int_


# ----------------------------------------------------------------------
# Stats
# ----------------------------------------------------------------------
def aura_keys(aura, misc):
    """The stat keys an equip aura adds to, [] for one the stats leave out."""
    if aura in STAT_AURAS:
        return [STAT_AURAS[aura]]
    if aura == 13:
        if misc & ALL_MAGIC == ALL_MAGIC:
            return ["spd"]
        return ["spd_" + SCHOOLS[bit] for bit in sorted(SCHOOLS) if misc & (1 << bit)]
    if aura == 71:
        return ["scrit"] if misc & ALL_MAGIC == ALL_MAGIC else []
    if aura == 22:
        return [RESISTANCES[bit] for bit in sorted(RESISTANCES) if misc & (1 << bit)]
    if aura == 30:
        if misc == DEFENSE:
            return ["def"]
        return ["ws%d" % misc] if misc in WEAPON_SKILLS else []
    if aura == 85:
        return ["mp5"] if misc == 0 else []
    if aura == 123:
        return ["spen"]
    return []


def spell_stats(spell, stats):
    """Add an equip spell's stats; True when every effect it has shows."""
    if spell is None:
        return False
    shown = True
    for e in (1, 2, 3):
        effect = int_(spell, "Effect%d" % e)
        if not effect:
            continue
        aura = int_(spell, "EffectApplyAuraName%d" % e) if effect == 6 else 0
        misc = int_(spell, "EffectMiscValue%d" % e)
        keys = aura_keys(aura, misc) if effect == 6 else []
        if aura == 99 and int_(spell, "Stances"):
            keys = ["apferal"]  # attack power in cat, bear and moonkin form only
        if not keys:
            shown = False
            continue
        value = int_(spell, "EffectBasePoints%d" % e) + int_(spell, "EffectBaseDice%d" % e)
        if aura == 123:
            value = -value  # spell penetration lowers the target's resistance
        for key in keys:
            stats[key] = stats.get(key, 0) + value
    return shown


def slots(row):
    """[(spell id, trigger)] of the item's spell slots in order."""
    return [(int_(row, "spellid_%d" % i), int_(row, "spelltrigger_%d" % i)) for i in range(1, 6)
            if int_(row, "spellid_%d" % i)]


def stats_and_spells(entry, row, spells):
    stats = {}
    for i in range(1, 11):
        value = int_(row, "stat_value%d" % i)
        if value:
            kind = int_(row, "stat_type%d" % i)
            if kind not in STAT_TYPES:
                raise ValueError("item %d: stat_type%d %d has no key in gen/items.py" % (entry, i, kind))
            stats[STAT_TYPES[kind]] = stats.get(STAT_TYPES[kind], 0) + value
    for column, key in ITEM_COLUMNS:
        value = int_(row, column)
        if value:
            stats[key] = stats.get(key, 0) + value
    listed = []
    for spell_id, trigger in slots(row):
        if trigger not in TRIGGERS:
            raise ValueError("item %d: spell %d has trigger %d, which gen/items.py does not know"
                             % (entry, spell_id, trigger))
        if trigger == 1 and spell_stats(spells.get(spell_id), stats):
            continue
        listed.append("%s%d" % (TRIGGERS[trigger], spell_id))
    text = ",".join("%s=%d" % (k, stats[k]) for k in sorted(stats) if stats[k])
    return text, ",".join(listed)


# ----------------------------------------------------------------------
# The other fields
# ----------------------------------------------------------------------
def mask(value, everyone):
    return "" if value <= 0 or value & everyone == everyone else str(value)


def pair(row, a, b):
    return "%d:%d" % (int_(row, a), int_(row, b)) if int_(row, a) else ""


def nonzero(row, column):
    return str(int_(row, column)) if int_(row, column) else ""


def damage(value):
    return str(round(float(value)))


def weapon(row):
    if float(row["dmg_max1"]) <= 0:
        return ""
    text = "%s-%s" % (damage(row["dmg_min1"]), damage(row["dmg_max1"]))
    for n in range(2, 6):
        if float(row["dmg_max%d" % n]) > 0:
            text += "+%s-%s:%d" % (damage(row["dmg_min%d" % n]), damage(row["dmg_max%d" % n]),
                                   int_(row, "dmg_type%d" % n))
    return "%s@%d" % (text, int_(row, "delay"))


def effects(spell):
    return [] if spell is None else [int_(spell, "Effect%d" % e) for e in (1, 2, 3)]


def flags(row, spells):
    out = "U" if int_(row, "maxcount") == 1 else ""
    used = [spells.get(spell_id) for spell_id, _ in slots(row)]
    if any(spell and 78 in [int_(spell, "EffectApplyAuraName%d" % e) for e in (1, 2, 3)] for spell in used):
        out += "M"
    if any(97 in effects(spell) for spell in used):
        out += "P"
    if int_(row, "ContainerSlots"):
        out += "B%d" % int_(row, "ContainerSlots")
    return out


def teaches(row, spells):
    out = []
    for spell_id, trigger in slots(row):
        spell = spells.get(spell_id)
        if trigger != 0 or spell is None:
            continue
        for e in (1, 2, 3):
            if int_(spell, "Effect%d" % e) == 36:
                taught = int_(spell, "EffectTriggerSpell%d" % e)
                if set(effects(spells.get(taught))) & {24, 53}:
                    out.append(str(taught))
    return ",".join(out)


def record(entry, row, spells):
    stats, spell_text = stats_and_spells(entry, row, spells)
    fields = [
        row["name"].rstrip(), str(int_(row, "Quality")), str(int_(row, "class")), str(int_(row, "subclass")),
        str(int_(row, "InventoryType")), str(int_(row, "ItemLevel")), str(int_(row, "RequiredLevel")),
        mask(int_(row, "AllowableClass"), ALL_CLASSES), mask(int_(row, "AllowableRace"), ALL_RACES),
        str(int_(row, "bonding")), pair(row, "RequiredSkill", "RequiredSkillRank"), stats, weapon(row),
        nonzero(row, "itemset"), spell_text, flags(row, spells), nonzero(row, "startquest"),
        pair(row, "RequiredReputationFaction", "RequiredReputationRank"), nonzero(row, "requiredhonorrank"),
        teaches(row, spells),
    ]
    while fields and fields[-1] == "":
        fields.pop()
    return "|".join(fields)


# ----------------------------------------------------------------------
# Which items
# ----------------------------------------------------------------------
def droppers(snap):
    """{item: {"c", "o"}}: items a creature ("c", creature_template.LootId)
    or a chest ("o", gameobject_template.data1 of type 3) can drop,
    every reference table followed (the world drop tables 60000-60999 too,
    unlike gen/loot.py)."""
    refs = {}
    for row in snap.rows("reference_loot_template"):
        refs.setdefault(int_(row, "entry"), []).append(row)

    def walk(rows, kind, out, seen):
        for row in rows:
            ref = -int_(row, "mincountOrRef")
            if ref > 0:
                if ref not in seen:
                    walk(refs.get(ref, []), kind, out, seen | {ref})
            else:
                out.setdefault(int_(row, "item"), set()).add(kind)

    def by_entry(table):
        rows = {}
        for row in snap.rows(table):
            rows.setdefault(int_(row, "entry"), []).append(row)
        return rows

    out = {}
    creature_loot = by_entry("creature_loot_template")
    for row in snap.rows("creature_template"):
        if int_(row, "LootId"):
            walk(creature_loot.get(int_(row, "LootId"), []), "c", out, frozenset())
    object_loot = by_entry("gameobject_loot_template")
    for row in snap.rows("gameobject_template"):
        if int_(row, "type") == CHEST and int_(row, "data1"):
            walk(object_loot.get(int_(row, "data1"), []), "o", out, frozenset())
    return out


def kept(row, spells, dropped_by):
    """The rule for items no other file names."""
    if JUNK_NAME.match(row["name"]):
        return False
    quality = int_(row, "Quality")
    gear = int_(row, "InventoryType") not in NOT_GEAR
    if gear and (quality >= 2 or (quality == 1 and dropped_by)):
        return True
    return bool(teaches(row, spells)) or (quality >= 3 and "c" in dropped_by)


def with_source(entry, row, spells, dropped_by, named):
    """Does LD.items list an item that a quest of LD.quests rewards or a craft
    makes? Sources.lua names it (q, c, k) exactly then, so LD.items lists it
    through named_elsewhere(): kept() or named by LD.quests or LD.attunes
    (`named`), gear of quality 1 and up, or quality 3 and up. quests
    (LD.questByItem) and sources (k) share this rule."""
    quality = int_(row, "Quality")
    return (entry in named or (int_(row, "InventoryType") not in NOT_GEAR and quality >= 1) or quality >= 3
            or kept(row, spells, dropped_by))


def named_elsewhere(data):
    """Items the other files name: LD.sources keys; reqItems, providedItem and
    the i<item> starters of LD.quests; the goal items of LD.attunes."""
    return set(luaread.assignment(data("Sources.lua"), "sources")) | inputs.named_items(data)


def select(snap, data, templates, spells):
    dropped = droppers(snap)
    chosen = {entry for entry, row in templates.items() if kept(row, spells, dropped.get(entry, set()))}
    return chosen | (named_elsewhere(data) & set(templates))


# ----------------------------------------------------------------------
# Notes and the file
# ----------------------------------------------------------------------
def notes(path=None):
    """{item: note} of overrides/notes.json."""
    raw = overrides.load(path or NOTES, overrides.NOTES)
    return {int(k): v for k, v in raw["itemNotes"].items()}


def generate(snap, data, notes_path=None):
    templates = snap.by_key("item_template")
    spells = snap.by_key("spell_template", "Id")
    chosen = select(snap, data, templates, spells)
    lines = [
        common.header(snap.commit),
        "",
        "local LD = EldoUI_LootData",
        "if not LD then return end",
        '-- itemID = "%s"' % FIELDS,
        "LD.items = {",
    ]
    lines += ["[%d]=%s," % (entry, common.lua_string(record(entry, templates[entry], spells)))
              for entry in sorted(chosen)]
    lines += ["}", "-- our own short notes (tools/lootdata/overrides/notes.json)", "LD.itemNotes = {"]
    lines += ["[%d]=%s," % (entry, common.lua_string(text)) for entry, text in sorted(notes(notes_path).items())]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}


def unlisted_rewards(data, listed, left_out):
    """The reward items of LD.quests that LD.items (`listed`) lists but
    LD.questByItem does not, apart from `left_out` (overrides/quests.json
    notQuestByItem). quests works out LD.questByItem with with_source(),
    which comes close to "LD.items lists it" but misses an item that only
    Sources.lua brings in (v, w, n/o); this finds such an item."""
    text = data("Quests.lua")
    by_item = luaread.assignment(text, "questByItem")
    rewarded = set()
    for record_ in luaread.assignment(text, "quests").values():
        f = inputs.fields(record_, inputs.QUEST_FIELDS)
        rewarded.update(inputs.first_ids(f[inputs.CHOICE_REWARDS]) + inputs.first_ids(f[inputs.REWARDS]))
    return sorted(i for i in rewarded & listed if i not in by_item and i not in left_out)


def warnings(snap, data, notes_path=None):
    """A note on an item LD.items does not list; a reward of LD.quests that
    LD.items lists and LD.questByItem lacks (unlisted_rewards())."""
    from . import quests  # quests imports this module
    listed = set(luaread.assignment(data(OUTPUTS[0]), "items"))
    out = ["overrides/notes.json: item %d has a note but is not in LD.items" % entry
           for entry in sorted(notes(notes_path)) if entry not in listed]
    out += ["Quests.lua: item %d is a reward of LD.quests and in LD.items, but not in LD.questByItem (the rule of "
            "quests.listed_items() no longer matches LD.items)" % entry
            for entry in unlisted_rewards(data, listed, quests.load_overrides()["notQuestByItem"])]
    return out
