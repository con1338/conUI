"""Drop chances: what a creature, an object or a reference table drops, and
with what chance per kill or per opening. Shared by every generator that
writes chances (creatures, world; later instances, sources).

The rule (it gives every one of the 9 197 chances in EldoUI's LD.loot):

  1. A reference into a random world drop table (WORLD_REFS, entries
     60000-60999: "NPC LOOT (Grey/White/Green/... World Drop)") is left out,
     also where it sits in a group.
  2. Group 0: each row drops on its own, with its ChanceOrQuestChance.
     Group n > 0: one roll picks one row; a row with a chance of its own
     keeps it, the rows with chance 0 share what is left of 100 equally
     ((100 - sum of the own chances) / their number, at least 0).
  3. A row with mincountOrRef < 0 and chance p (rule 2) is rolled once;
     when it hits, reference table -mincountOrRef is processed maxcount (n)
     times. An item the table drops with chance v comes out at least once
     with p * (1 - (1 - v)^n) (the server's LootTemplate::Process in
     mangos-classic src/game/Loot/LootMgr.cpp: `if (!Entrie.Roll(rate))
     continue;`, then `for (loop < Entrie.maxcount) Referenced->Process`).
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
whose condition can only be met while a game event or holiday is active
makes every item through it an event drop (Chance.event), which the file
generators leave out like EldoUI does (the winter hats, the rose bouquets).
Conditions (Conditions): "game event active" (12) and "holiday active" (26)
are the event conditions; NOT (-3), OR (-2) and AND (-1, -2 with the
optional value3 and value4) combine others; flag 1 reverses any result
(as in mangos-classic src/game/Globals/Conditions.cpp). A condition is an
event drop when, whatever the other conditions in it say, it can be met
with some event active and never without one; it is a normal drop when it
can be met without any event ("event NOT active" is one). Anything else (it
depends on another condition whether an event is needed, it can never be
met, it names a condition that does not exist) is unclear: the row counts
by its own type as before (12 or 26: event) and condition_warnings() names
it.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import itertools
from fractions import Fraction

TABLES = ["conditions", "creature_loot_template", "gameobject_loot_template", "reference_loot_template"]
WORLD_REFS = range(60000, 61000)
MIN_PERCENT = Fraction(5, 100)
EVENT_CONDITIONS = {12, 26}  # CONDITION_ACTIVE_GAME_EVENT, CONDITION_ACTIVE_HOLIDAY
NOT, OR, AND = -3, -2, -1     # CONDITION_NOT, CONDITION_OR, CONDITION_AND
REVERSE = 1                   # CONDITION_FLAG_REVERSE_RESULT
MAX_ATOMS = 12                # more plain conditions in one tree: unclear (2^12 cases)
LOOT_TABLES = ["creature_loot_template", "gameobject_loot_template", "reference_loot_template"]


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


class Unclear(Exception):
    pass


class Conditions:
    """The conditions table: event(entry) -> (is it an event drop, why it is
    unclear or None). Entry 0 is no condition."""

    def __init__(self, snap):
        self.rows = {int(r["condition_entry"]): r for r in snap.rows("conditions")}
        self._cache = {}

    def _tree(self, entry, atoms, depth=0):
        """A function {atom: bool} -> bool for the condition; atoms gets
        {atom: (is an event condition, entry)} of its plain conditions. An
        atom is a plain condition's type and values: two entries that ask
        the same (event 8 active, event 8 NOT active) are one atom."""
        row = self.rows.get(entry)
        if row is None:
            raise Unclear("names condition %d, which does not exist" % entry)
        if depth > 50:
            raise Unclear("nests too deep (a loop?)")
        kind = _int(row["type"])
        reverse = _int(row["flags"]) & REVERSE
        if kind in (NOT, OR, AND):
            values = [_int(row["value%d" % i]) for i in (1, 2, 3, 4)]
            if kind == NOT:
                parts = [self._tree(values[0], atoms, depth + 1)]
            else:
                parts = [self._tree(v, atoms, depth + 1) for v in values[:2]]
                parts += [self._tree(v, atoms, depth + 1) for v in values[2:] if v]
            if kind == NOT:
                def test(a, part=parts[0]):
                    return not part(a)
            elif kind == OR:
                def test(a, parts=parts):
                    return any(part(a) for part in parts)
            else:
                def test(a, parts=parts):
                    return all(part(a) for part in parts)
        else:
            atom = (kind,) + tuple(_int(row["value%d" % i]) for i in (1, 2, 3, 4))
            atoms.setdefault(atom, (kind in EVENT_CONDITIONS, entry))

            def test(a, atom=atom):
                return a[atom]
        if reverse:
            return lambda a, test=test: not test(a)
        return test

    def classify(self, entry):
        """("event" | "normal", None) or (fallback, why it is unclear)."""
        if not entry:
            return "normal", None
        if entry in self._cache:
            return self._cache[entry]
        row = self.rows.get(entry)
        fallback = "event" if row is not None and _int(row["type"]) in EVENT_CONDITIONS else "normal"
        try:
            atoms = {}
            test = self._tree(entry, atoms)
            events = sorted(a for a, (is_event, _e) in atoms.items() if is_event)
            others = sorted(a for a, (is_event, _e) in atoms.items() if not is_event)
            if not events:
                result = ("normal", None)
            elif len(atoms) > MAX_ATOMS:
                raise Unclear("combines %d conditions" % len(atoms))
            else:
                kinds = set()
                for values in itertools.product((False, True), repeat=len(others)):
                    base = dict(zip(others, values))
                    if test({**base, **{e: False for e in events}}):
                        kinds.add("normal")
                    elif any(test({**base, **dict(zip(events, on))})
                             for on in itertools.product((False, True), repeat=len(events))):
                        kinds.add("event")
                if len(kinds) == 1:
                    result = (kinds.pop(), None)
                elif not kinds:
                    raise Unclear("can never be met")
                else:
                    raise Unclear("needs an event active only in some cases (conditions %s decide)"
                                  % ", ".join(str(n) for n in sorted(atoms[a][1] for a in others)))
        except Unclear as exc:
            result = (fallback, "condition %d %s" % (entry, exc))
        self._cache[entry] = result
        return result

    def is_event(self, entry):
        return self.classify(entry)[0] == "event"


def condition_warnings(snap):
    """A line for every loot row whose condition is unclear (Conditions)."""
    conditions = Conditions(snap)
    out = []
    for table in LOOT_TABLES:
        for row in snap.rows(table):
            entry = _int(row["condition_id"])
            if not entry:
                continue
            kind, why = conditions.classify(entry)
            if why:
                ref = -_int(row["mincountOrRef"])
                what = "reference %d" % ref if ref > 0 else "item %d" % _int(row["item"])
                out.append("%s entry %d, %s: %s; counted as %s by its own type"
                           % (table, _int(row["entry"]), what, why,
                              "an event drop" if kind == "event" else "a normal drop"))
    return out


class Loot:
    """The loot tables of a snapshot. chances(kind, entry) -> {item: Chance}
    for kind "creature" (creature_loot_template), "object"
    (gameobject_loot_template) or "reference" (reference_loot_template).
    With world_refs, rule 1 is off: the world drop tables 60000-60999 count
    like any other reference (gen/world.py, LD.worldDrops). With only (a
    set of item ids), the tables give just those items, with the same
    chances (a group still shares what is left by all its rows); it saves
    the time of the many grey and white world drops."""

    KINDS = {"creature": "creature_loot_template", "object": "gameobject_loot_template",
             "reference": "reference_loot_template"}

    def __init__(self, snap, world_refs=False, only=None):
        self.world_refs = world_refs
        self.only = only
        self._tables = {kind: _rows_by_entry(snap, table) for kind, table in self.KINDS.items()}
        self.conditions = Conditions(snap)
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
            if ref > 0 and ref in WORLD_REFS and not self.world_refs:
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
                p = c.p
                miss = Fraction(1)
                quest, event = c.quest, c.event
                for chance, rolls, row_quest, row_event in refs[ref]:
                    miss *= 1 - chance * (1 - (1 - p) ** rolls)
                    quest, event = quest or row_quest, event or row_event
                _merge(out, item, ref=1 - miss, quest=quest, event=event)
        return out

    def _add(self, out, refs, row, chance):
        quest = chance < 0
        chance = abs(chance)
        event = self.conditions.is_event(_int(row["condition_id"]))
        ref = -_int(row["mincountOrRef"])
        if ref <= 0:
            if self.only is None or _int(row["item"]) in self.only:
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
