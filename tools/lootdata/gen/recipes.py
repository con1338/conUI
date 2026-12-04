"""EldoUI_LootData/Recipes.lua: the crafts of the professions (LD.crafts),
what a trainer asks for them (LD.trainer) and which trainers teach the same
crafts (LD.trainerSets).

  LD.crafts       craftSpellID = "resultItem:count|reagent:count,...|skill:rank|recipeItem,..."
  LD.trainer      craftSpellID = "skill:value|cost|reqLevel|trainerSet"
  LD.trainerSets  set = "npcID,..."

Empty fields at the end are left out.

Which crafts: every spell a recipe teaches (items.teaches(): a use spell's
effect 36 whose spell creates an item, 24, or enchants one, 53; recipes
named like EldoUI's leftovers, items.JUNK_NAME, do not count) and every
craft of LD.trainer.

LD.crafts, the fields (spell_template):
  resultItem:count  the item of the first effect 24 and its least count,
                    EffectBasePoints + EffectBaseDice, at least 1 (25 crafts
                    roll a range, e.g. 1-3; 18 have 0 and make 1); an
                    enchant (effect 53) is "0:0"
  reagents          Reagent1..8 with ReagentCount1..8, in slot order
  skill:rank        RequiredSkill:RequiredSkillRank of the recipe items (the
                    highest rank when several teach it: 7153 has 125 and
                    185), else the trainer's reqskill:reqskillvalue (as in
                    LD.trainer); empty without a skill (the mage and
                    warlock conjures a book teaches)
  recipeItems       the items that teach it, by id

LD.trainer: the crafts a trainer teaches, from npc_trainer (the trainer's
own rows) and npc_trainer_template (the rows of its TrainerTemplateId). A
trainer row teaches a learn spell: Effect1 is 36 and EffectTriggerSpell1 the
craft (the second effect of a learn spell does not count: Goblin Mortar
12768 teaches 13240 "The Mortar: Reloaded" in effect 2, which EldoUI does
not list). Only rows that need a profession (reqskill > 0) count; class
spells (Conjure Food, Create Soulstone) are not trainer crafts.
  skill:value|cost|reqLevel  reqskill, reqskillvalue, spellcost, reqlevel of
                    the row of the trainer with the lowest id (3 crafts
                    cost differently at different trainers: 10621, 10647,
                    13622)
  trainerSet        the number of the set of trainers that teach it

LD.trainerSets: each set of trainers (npc ids, sorted) that teach one craft
of LD.trainer, numbered from 1 in the order of their sorted id lists.

Only the snapshot: recipes reads no other file. creatures (LD.mobs: the
trainers of LD.trainerSets) comes after it.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
from . import common, items

NAME = "recipes"
OUTPUTS = ["Recipes.lua"]
TABLES = ["item_template", "spell_template", "npc_trainer", "npc_trainer_template", "creature_template"]

CREATE_ITEM, ENCHANT, LEARN = 24, 53, 36   # spell effects
CRAFT_EFFECTS = (CREATE_ITEM, ENCHANT)

CRAFTS_HEAD = ('-- craftSpellID = "resultItem:count|reagent:count,...|skill:rank|recipeItem,..." '
               "(result 0 = an enchant)")
TRAINER_HEAD = '-- craftSpellID = "skill:value|cost (copper)|reqLevel|trainerSet"'
SETS_HEAD = '-- set = "npcID,..." (trainers that teach the same crafts)'

int_ = common.int_


def is_craft(spell):
    return spell is not None and any(int_(spell, "Effect%d" % e) in CRAFT_EFFECTS for e in (1, 2, 3))


def recipe_items(templates, spells):
    """{craft: [item, ...]}: the items that teach each craft (items.teaches),
    leftovers (items.JUNK_NAME) left out."""
    out = {}
    for entry in sorted(templates):
        row = templates[entry]
        if items.JUNK_NAME.match(row["name"]):
            continue
        for spell in items.teaches(row, spells).split(","):
            if spell:
                out.setdefault(int(spell), []).append(entry)
    return out


def trainer_rows(snap, spells):
    """{craft: [(npc, row)]}: the trainer rows (reqskill > 0) whose learn
    spell teaches the craft in its first effect, by npc."""
    own, templates = {}, {}
    for row in snap.rows("npc_trainer"):
        own.setdefault(int_(row, "entry"), []).append(row)
    for row in snap.rows("npc_trainer_template"):
        templates.setdefault(int_(row, "entry"), []).append(row)
    template_of = {npc: int_(row, "TrainerTemplateId")
                   for npc, row in snap.by_key("creature_template", "Entry").items()
                   if int_(row, "TrainerTemplateId")}
    out = {}
    for npc in sorted(set(own) | set(template_of)):
        for row in own.get(npc, []) + templates.get(template_of.get(npc, 0), []):
            if int_(row, "reqskill") <= 0:
                continue
            learn = spells.get(int_(row, "spell"))
            if learn is None or int_(learn, "Effect1") != LEARN:
                continue
            craft = int_(learn, "EffectTriggerSpell1")
            if is_craft(spells.get(craft)):
                out.setdefault(craft, []).append((npc, row))
    return out


def trainer_sets(rows):
    """{tuple of npcs: set number}, numbered in sorted order."""
    sets = {tuple(sorted({npc for npc, _row in v})) for v in rows.values()}
    return {npcs: n for n, npcs in enumerate(sorted(sets), 1)}


def trainer_skill(rows):
    """(reqskill, reqskillvalue, spellcost, reqlevel) of the trainer with the
    lowest id."""
    _npc, row = min(rows, key=lambda nr: nr[0])
    return tuple(int_(row, c) for c in ("reqskill", "reqskillvalue", "spellcost", "reqlevel"))


def result(spell):
    for e in (1, 2, 3):
        effect = int_(spell, "Effect%d" % e)
        if effect == CREATE_ITEM:
            count = int_(spell, "EffectBasePoints%d" % e) + int_(spell, "EffectBaseDice%d" % e)
            return "%d:%d" % (int_(spell, "EffectItemType%d" % e), max(1, count))
        if effect == ENCHANT:
            return "0:0"
    raise ValueError("spell %d is no craft (no effect 24 or 53)" % int_(spell, "Id"))


def craft_record(spell, recipes, trainer, templates):
    reagents = ",".join("%d:%d" % (int_(spell, "Reagent%d" % k), int_(spell, "ReagentCount%d" % k))
                        for k in range(1, 9) if int_(spell, "Reagent%d" % k))
    if recipes:
        skill, rank = max(((int_(templates[i], "RequiredSkill"), int_(templates[i], "RequiredSkillRank"))
                           for i in recipes), key=lambda sr: (sr[1], sr[0]))
    elif trainer:
        skill, rank = trainer_skill(trainer)[:2]
    else:
        skill, rank = 0, 0
    fields = [result(spell), reagents, "%d:%d" % (skill, rank) if skill else "", ",".join(map(str, recipes))]
    while fields and fields[-1] == "":
        fields.pop()
    return "|".join(fields)


def generate(snap, data):
    templates = snap.by_key("item_template")
    spells = snap.by_key("spell_template", "Id")
    recipes = recipe_items(templates, spells)
    trainers = trainer_rows(snap, spells)
    sets = trainer_sets(trainers)
    crafts = sorted(set(recipes) | set(trainers))
    missing = [c for c in crafts if c not in spells]
    if missing:
        raise ValueError("crafts %s are not in spell_template" % ", ".join(map(str, missing)))
    lines = [
        common.header(snap.commit),
        "",
        "local LD = EldoUI_LootData",
        "if not LD then return end",
        CRAFTS_HEAD,
        "LD.crafts = {",
    ]
    lines += ["[%d]=%s," % (c, common.lua_string(craft_record(spells[c], recipes.get(c, []), trainers.get(c),
                                                                templates)))
              for c in crafts]
    lines += ["}", TRAINER_HEAD, "LD.trainer = {"]
    for c in sorted(trainers):
        skill, value, cost, level = trainer_skill(trainers[c])
        npcs = tuple(sorted({npc for npc, _row in trainers[c]}))
        lines.append("[%d]=%s," % (c, common.lua_string("%d:%d|%d|%d|%d" % (skill, value, cost, level, sets[npcs]))))
    lines += ["}", SETS_HEAD, "LD.trainerSets = {"]
    lines += ["[%d]=%s," % (n, common.lua_string(",".join(map(str, npcs))))
              for npcs, n in sorted(sets.items(), key=lambda kv: kv[1])]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}
