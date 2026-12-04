"""Drop chances: what a creature, an object or a reference table drops, and
with what chance per kill or per opening. Shared by every generator that
writes chances (creatures; later instances, world, sources).

The rule (it gives every one of the 9 197 chances in EldoUI's LD.loot):

  1. A reference into a random world drop table (WORLD_REFS, entries
     60000-60999: "NPC LOOT (Grey/White/Green/... World Drop)") is left out,
     also where it sits in a group.
  2. Group 0: each row drops on its own, with its ChanceOrQuestChance.
     Group n > 0: one roll picks one row; a row with a chance of its own
     keeps it, the rows with chance 0 share what is left of 100 equally
     ((100 - sum of the own chances) / their number, at least 0).
  3. A row with mincountOrRef < 0 rolls reference table -mincountOrRef
     maxcount times, each roll with its own chance p (rule 2); an item the
     table drops with chance v comes out at least once with 1 - (1 - p*v)^n.
     Several rows of one table that point to the same reference table roll
     it each on their own: their misses multiply (the Scarab Coffers, three
     rows on one idol table: 1 - (7/8)(31/32)(7/8) = 25.8). References nest;
     a table already being walked (a loop) adds nothing.
  4. Several ways to the same item: the best direct row d and the best
     reference table r (rule 3), then 1 - (1 - d) * (1 - r).
  5. A negative chance is a quest drop (only for players on the quest); the
     item is a quest drop when any way to it is one.
  6. Chances are exact fractions until they are written: percent rounded
     half up to one decimal; anything above 0 that rounds below 0.05 is
     written 0.05 (format_chance).

The chances do not depend on condition_id. It only marks event drops: a row
whose condition is "game event active" or "holiday active" (EVENT_CONDITIONS)
makes every item through it an event drop (Chance.event), which the file
generators leave out like EldoUI does (the winter hats, the rose bouquets).
"""
from fractions import Fraction

TABLES = ["conditions", "creature_loot_template", "gameobject_loot_template", "reference_loot_template"]
WORLD_REFS = range(60000, 61000)
MIN_PERCENT = Fraction(5, 100)
EVENT_CONDITIONS = {12, 26}  # CONDITION_ACTIVE_GAME_EVENT, CONDITION_ACTIVE_HOLIDAY


class Chance:
    """A drop chance as an exact fraction of 1 (p) and whether it is a quest
    drop. direct and ref keep the best of each kind of way (rule 4); event
    is set when a way passes a row that needs a game event or holiday."""
    __slots__ = ("direct", "ref", "quest", "event")

    def __init__(self, direct=Fraction(0), ref=Fraction(0), quest=False, event=False):
        self.direct, self.ref, self.quest, self.event = direct, ref, quest, event

    @property
    def p(self):
        return 1 - (1 - self.direct) * (1 - self.ref)

    @property
    def percent(self):
        return self.p * 100

    def __repr__(self):
        return "Chance(%s%s)" % ("-" if self.quest else "", float(self.percent))


def _rows_by_entry(snap, table):
    out = {}
    for row in snap.rows(table):
        out.setdefault(int(row["entry"]), []).append(row)
    return out


def _int(value):
    return int(float(value)) if value not in (None, "") else 0


class Loot:
    """The loot tables of a snapshot. chances(kind, entry) -> {item: Chance}
    for kind "creature" (creature_loot_template), "object"
    (gameobject_loot_template) or "reference" (reference_loot_template)."""

    KINDS = {"creature": "creature_loot_template", "object": "gameobject_loot_template",
             "reference": "reference_loot_template"}

    def __init__(self, snap):
        self._tables = {kind: _rows_by_entry(snap, table) for kind, table in self.KINDS.items()}
        self._event_conditions = {int(r["condition_entry"]) for r in snap.rows("conditions")
                                  if _int(r["type"]) in EVENT_CONDITIONS}
        self._cache = {}
        self._busy = set()

    def rows(self, kind, entry):
        return self._tables[kind].get(entry, [])

    def chances(self, kind, entry):
        """{item: Chance} of one table; a reference table that is already
        being walked (a loop) drops nothing the second time."""
        key = (kind, entry)
        if key in self._cache:
            return self._cache[key]
        if key in self._busy:
            return {}
        self._busy.add(key)
        try:
            out = self._walk(self.rows(kind, entry))
        finally:
            self._busy.discard(key)
        self._cache[key] = out
        return out

    def _walk(self, rows):
        out = {}
        groups = {}
        for row in rows:
            ref = -_int(row["mincountOrRef"])
            if ref > 0 and ref in WORLD_REFS:
                continue  # rule 1
            groups.setdefault(_int(row["groupid"]), []).append(row)
        refs = {}  # reference table -> [(chance, rolls, quest, event)], rule 3
        for group in sorted(groups):
            rows_ = groups[group]
            if group == 0:
                for row in rows_:
                    self._add(out, refs, row, Fraction(row["ChanceOrQuestChance"]) / 100)
                continue
            own = sum(abs(Fraction(r["ChanceOrQuestChance"])) for r in rows_)
            shared = [r for r in rows_ if Fraction(r["ChanceOrQuestChance"]) == 0]
            share = Fraction(max(0, 100 - own)) / len(shared) if shared else 0
            for row in rows_:
                chance = Fraction(row["ChanceOrQuestChance"]) or share
                self._add(out, refs, row, chance / 100)
        for ref in sorted(refs):
            for item, c in self.chances("reference", ref).items():
                miss = Fraction(1)
                quest, event = c.quest, c.event
                for chance, rolls, row_quest, row_event in refs[ref]:
                    miss *= (1 - chance * c.p) ** rolls
                    quest, event = quest or row_quest, event or row_event
                _merge(out, item, ref=1 - miss, quest=quest, event=event)
        return out

    def _add(self, out, refs, row, chance):
        quest = chance < 0
        chance = abs(chance)
        event = _int(row.get("condition_id")) in self._event_conditions
        ref = -_int(row["mincountOrRef"])
        if ref <= 0:
            _merge(out, _int(row["item"]), direct=chance, quest=quest, event=event)
            return
        refs.setdefault(ref, []).append((chance, max(1, _int(row["maxcount"])), quest, event))


def _merge(out, item, direct=Fraction(0), ref=Fraction(0), quest=False, event=False):
    old = out.get(item)
    if old is None:
        out[item] = Chance(direct, ref, quest, event)
    else:
        old.direct = max(old.direct, direct)
        old.ref = max(old.ref, ref)
        old.quest = old.quest or quest
        old.event = old.event or event


def round_percent(chance):
    """Percent rounded half up to one decimal, as a float (2.9, 0.05):
    anything above 0 that rounds below 0.05 is 0.05."""
    percent = chance.percent if isinstance(chance, Chance) else Fraction(chance) * 100
    tenths = int(percent * 10 + Fraction(1, 2))
    value = Fraction(tenths, 10)
    if percent > 0 and value < MIN_PERCENT:
        value = MIN_PERCENT
    return float(value)


def format_chance(chance):
    """The chance as the data files write it: "2.9", "100", "-80" (quest)."""
    from .common import lua_number
    text = lua_number(round_percent(chance))
    return "-" + text if chance.quest else text
