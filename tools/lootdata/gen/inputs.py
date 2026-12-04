"""What the generators read from the other data files (data(path)): the
fields of LD.quests, LD.journey and LD.attunes that name creatures,
objects and items. One reader, so items and creatures cannot drift apart.

  LD.quests    questID = "...|starts|ends|reqItems|reqTargets|...|providedItem|..."
               fields 12 (starts: n<npc>, o<object>, i<item>), 13 (ends),
               14 (reqItems: item:count,...), 15 (reqTargets: n<npc>:count,
               o<object>:count), 16 (choiceRewards: item:count,...),
               17 (rewards: item:count,...), 24 (providedItem); the numbers
               are 0-based indexes of the "|" fields
  LD.journey   fields 6 (starts) and 7 (ends), like LD.quests
  LD.attunes   field 6 (goal items: item,...)

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import re

from . import luaread

QUEST_FIELDS = 28
STARTS, ENDS, REQ_ITEMS, REQ_TARGETS, CHOICE_REWARDS, REWARDS, PROVIDED = 12, 13, 14, 15, 16, 17, 24
JOURNEY_FIELDS = 18
JOURNEY_STARTS, JOURNEY_ENDS = 6, 7
ATTUNE_FIELDS = 7
ATTUNE_GOALS = 6


def fields(text, n):
    """The "|" fields of a record, padded or cut to n."""
    return (text.split("|") + [""] * n)[:n]


def first_ids(text):
    """The leading numbers of "id:x,id:y" or "id,id"."""
    return [int(m.group(1)) for m in (re.match(r"(\d+)", part) for part in text.split(",")) if m]


def prefixed(text, prefix):
    """The ids of "n12,o34,i56" (or "n12:10", an id with a count) with one prefix."""
    out = []
    for part in text.split(","):
        m = re.match(r"%s(\d+)(?::\d+)?$" % prefix, part)
        if m:
            out.append(int(m.group(1)))
    return out


class Quests:
    """What LD.quests and LD.journey say about creatures, objects and items:
    npcs and objects (starters, enders, kill or use targets of LD.quests;
    starters and enders of LD.journey), the items LD.quests asks for
    (required), starts from (starters) and hands out (provided)."""

    def __init__(self, data):
        self.npcs, self.objects = set(), set()
        self.required, self.starters, self.provided = set(), set(), set()
        for text in luaread.assignment(data("Quests.lua"), "quests").values():
            f = fields(text, QUEST_FIELDS)
            for field in (f[STARTS], f[ENDS], f[REQ_TARGETS]):
                self.npcs.update(prefixed(field, "n"))
                self.objects.update(prefixed(field, "o"))
            self.required.update(first_ids(f[REQ_ITEMS]))
            self.provided.update(first_ids(f[PROVIDED]))
            self.starters.update(prefixed(f[STARTS], "i"))
        for text in luaread.assignment(data("Journey.lua"), "journey").values():
            f = fields(text, JOURNEY_FIELDS)
            for field in (f[JOURNEY_STARTS], f[JOURNEY_ENDS]):
                self.npcs.update(prefixed(field, "n"))
                self.objects.update(prefixed(field, "o"))


def quest_items(data):
    """Items LD.quests names: required, provided and i<item> starters."""
    out = set()
    for text in luaread.assignment(data("Quests.lua"), "quests").values():
        f = fields(text, QUEST_FIELDS)
        out.update(first_ids(f[REQ_ITEMS]))
        out.update(first_ids(f[PROVIDED]))
        out.update(prefixed(f[STARTS], "i"))
    return out


def attune_goals(data):
    """The goal items of LD.attunes."""
    out = set()
    for text in luaread.assignment(data("Attunements.lua"), "attunes").values():
        out.update(first_ids(fields(text, ATTUNE_FIELDS)[ATTUNE_GOALS]))
    return out


def named_items(data):
    """Items LD.quests (required, provided, starters) or LD.attunes (goals) name."""
    return quest_items(data) | attune_goals(data)
