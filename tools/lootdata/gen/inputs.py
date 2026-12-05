"""What the generators read from the other data files (data(path)): the
fields of LD.quests, LD.journey and LD.attunes that name creatures,
objects and items. One reader, so items and creatures cannot drift apart.

  LD.quests    questID = "...|starts|ends|reqItems|reqTargets|..."
               fields 11 (starts: n<npc>, o<object>, i<item>), 12 (ends),
               13 (reqItems: item:count,...), 14 (reqTargets: n<npc>:count,
               o<object>:count), 15 (choiceRewards: item:count,...),
               16 (rewards: item:count,...); the numbers are 0-based
               indexes of the "|" fields. The item a quest hands out
               (quest_template.SrcItemId) is no field of the file (the
               addon does not read it): quest_items() takes it from the
               snapshot for the quests of LD.quests.
  LD.journey   fields 6 (starts) and 7 (ends), like LD.quests
  LD.attunes   field 6 (goal items: item,...)

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import re

from . import luaread

QUEST_FIELDS = 25
STARTS, ENDS, REQ_ITEMS, REQ_TARGETS, CHOICE_REWARDS, REWARDS = 11, 12, 13, 14, 15, 16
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
    (required) and starts from (starters)."""

    def __init__(self, data):
        self.npcs, self.objects = set(), set()
        self.required, self.starters = set(), set()
        for text in luaread.assignment(data("Quests.lua"), "quests").values():
            f = fields(text, QUEST_FIELDS)
            for field in (f[STARTS], f[ENDS], f[REQ_TARGETS]):
                self.npcs.update(prefixed(field, "n"))
                self.objects.update(prefixed(field, "o"))
            self.required.update(first_ids(f[REQ_ITEMS]))
            self.starters.update(prefixed(f[STARTS], "i"))
        for text in luaread.assignment(data("Journey.lua"), "journey").values():
            f = fields(text, JOURNEY_FIELDS)
            for field in (f[JOURNEY_STARTS], f[JOURNEY_ENDS]):
                self.npcs.update(prefixed(field, "n"))
                self.objects.update(prefixed(field, "o"))


def provided(snap, quests):
    """The items the quests hand out (quest_template.SrcItemId)."""
    rows = snap.by_key("quest_template")
    out = set()
    for quest in quests:
        item = int(rows[quest]["SrcItemId"] or 0) if quest in rows else 0
        if item:
            out.add(item)
    return out


def quest_items(data, snap):
    """Items LD.quests names: required, provided (from the snapshot) and
    i<item> starters."""
    out = set()
    quests = luaread.assignment(data("Quests.lua"), "quests")
    for text in quests.values():
        f = fields(text, QUEST_FIELDS)
        out.update(first_ids(f[REQ_ITEMS]))
        out.update(prefixed(f[STARTS], "i"))
    return out | provided(snap, quests)


def attune_goals(data):
    """The goal items of LD.attunes."""
    out = set()
    for text in luaread.assignment(data("Attunements.lua"), "attunes").values():
        out.update(first_ids(fields(text, ATTUNE_FIELDS)[ATTUNE_GOALS]))
    return out


def named_items(data, snap):
    """Items LD.quests (required, provided, starters) or LD.attunes (goals) name."""
    return quest_items(data, snap) | attune_goals(data)
