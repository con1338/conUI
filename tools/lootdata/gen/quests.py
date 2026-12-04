"""EldoUI_LootData/Quests.lua and Journey.lua: the quests of classic-db, split
in two. Quests.lua has the quests the loot guide works with (dungeon
quests, quests that give gear, and their chains) with everything about
them; Journey.lua has every other quest a player can pick up, shorter.

Quests.lua
  LD.quests        questID = "title|level|minLevel|raceMask|classMask|
                   zoneOrSort|instanceKey|allOf|anyOf|activeQuest|
                   exclusiveGroup|nextInChain|starts|ends|reqItems|
                   reqTargets|choiceRewards|rewards|money|moneyAtMax|
                   reputation|type|suggestedPlayers|skill:value|
                   providedItem|minRep|maxRep|breadcrumbFor"
  LD.questText     questID = Objectives (English)
  LD.questByItem   itemID = "questID,..." (LD.quests that reward the item)
  LD.tokens        tokenItemID = "classMask:itemID,..."
  LD.questClosedBy questID = "questID,..." (every quest of classic-db)
  LD.questEligibilityUnknown  questID = "requiredcondition,..." (every quest)
  LD.questEligibilityVersion = 1
Journey.lua
  LD.journey       questID = "title|level|minLevel|raceMask|classMask|
                   zoneOrSort|starts|ends|allOf|anyOf|activeQuest|
                   nextInChain|breadcrumbFor|suggestedPlayers|type|
                   skill:value|flags|reqItems"

Empty fields at the end are left out.

Which quests (every quest of classic-db is in LD.quests, in LD.journey or
in neither; tools/lootdata/README.md):

  LD.quests   1. Seeds: a quest that rewards gear (a choice or a fixed reward
                 with a slot other than shirt, tabard, bag, ammo; any
                 quality), a quest with an instanceKey, the quests of
                 LD.events (events.event_quests() on the snapshot: Events.lua
                 is written later), of LD.classChains and the goal
                 quests of LD.attunes (field 6; Attunements.lua).
              2. Their chains: a quest that comes before one of LD.quests
                 (its PrevQuestId > 0, or a quest whose NextQuestId names
                 it) and the next one in a chain (NextQuestInChain),
                 repeated. Then the breadcrumbs (BreadcrumbForQuestId) of
                 these quests, without following their own chains.
              Givers and Method do not matter here: 8 quests of LD.quests
              have no giver, 2 are Method 1.
  LD.journey  every other quest with a giver (creature_questrelation,
              gameobject_questrelation, item_template.startquest) that is
              not disabled (Method 1).
  neither     the rest: no giver, or Method 1.
  overrides/quests.json moves single quests from one list to the other
  (toQuests, toJourney), each with why; a move the rule no longer needs is
  a warning. So is a PrevQuestId, NextQuestInChain or BreadcrumbForQuestId
  that names a quest quest_template lacks (the fields write it as it is).

Fields as quest_template has them (title without trailing blanks; 0 is
empty for the masks, ids and amounts, not for levels and zoneOrSort), and:

  instanceKey   the instance (or wing group) of LD.instances or LD.groups
                (Instances.lua) whose quests list names the quest
  allOf, anyOf  the quests that must be done first: PrevQuestId > 0 and
                every quest whose NextQuestId names this one. One in an
                exclusive group < 0 (all of the group) goes to allOf, the
                others to anyOf; a single one alone is allOf
  activeQuest   -PrevQuestId when it is < 0
  exclusiveGroup  when > 0
  starts, ends  n<npc>, o<object>, i<item> (givers; enders have no items),
                sorted by kind (i, n, o) and id
  reqItems      ReqItemId:Count; reqTargets n<npc>:count or o<object>:count
                (ReqCreatureOrGOId < 0) in slot order; choiceRewards,
                rewards id:count; reputation faction:value; skill:value,
                minRep, maxRep faction:value
  providedItem  SrcItemId
  flags (Journey)  r repeatable (SpecialFlags bit 1), u no giver anywhere in
                the world: no item gives it and no giving creature or object
                has a spawn (gen/creatures.py spawn_guids, object_guids)

LD.questText: Objectives without trailing blanks, for the quests of
LD.quests that have any.

LD.questByItem: for the reward items of LD.quests that LD.items lists. The
rule is items.py's, computed here from the snapshot (Items.lua is written
after this file): kept by items.kept(), named by LD.quests (required,
provided, quest-starting) or LD.attunes (goal items), gear of quality 1 and
up, or quality 3 and up. That is close to, not the same as, "LD.items lists
the item": an item that only Sources.lua brings in through v, w or n/o
would be missing; items.py warns about every such reward. overrides/
quests.json notQuestByItem leaves out single items (Old Leather Belt).

LD.tokens: an item a quest of LD.quests asks for (reqItems) is a token when
it is not gear itself, not a trade good (class 7), of quality 2 and up, and
the quest gives gear of quality 3 and up; the token lists that gear with
the quest's RequiredClasses, sorted by class mask and item.

LD.questClosedBy: what closes a quest for good: the next one in its chain
(NextQuestInChain), the quest it is a breadcrumb for, and the other quests
of its exclusive group (> 0).

LD.questEligibilityUnknown: what the addon cannot check yet:
requiredcondition, requiredskill, requiredminrepfaction,
requiredmaxrepfaction, maxlevel (MaxLevel below 255), in this order.

Inputs from other files (data(path)): LD.classChains and LD.attunes
(Attunements.lua), LD.instances and LD.groups (Instances.lua). Their
generators have to come before this one and must not read Quests.lua or
Journey.lua. The quests of LD.events come from events.event_quests() on the
snapshot, not from Events.lua (events runs after this one).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import os
import re

from . import common, creatures, events, inputs, items, luaread, overrides as overrides_

NAME = "quests"
OUTPUTS = ["Quests.lua", "Journey.lua"]
TABLES = ["quest_template", "creature_questrelation", "gameobject_questrelation", "creature_involvedrelation",
          "gameobject_involvedrelation", "creature", "creature_spawn_entry", "gameobject", "gameobject_spawn_entry",
          "spawn_group", "spawn_group_entry", "spawn_group_spawn", "game_event",
          "game_event_quest", "game_event_creature"] + items.TABLES
OVERRIDES = os.path.join(overrides_.FOLDER, "quests.json")

DISABLED = 1          # quest_template.Method: QUEST_METHOD_DISABLED
REPEATABLE = 1        # SpecialFlags: QUEST_SPECIAL_FLAG_REPEATABLE
NO_MAX_LEVEL = 255
TRADE_GOODS = 7       # item class
TOKEN_MIN = 2         # a token is of quality 2 and up ...
TOKEN_GEAR_MIN = 3    # ... for gear of quality 3 and up
NOT_GEAR = common.NOT_GEAR
KIND_ORDER = "ino"

QUEST_FIELDS = ("title|level|minLevel|raceMask|classMask|zoneOrSort|instanceKey|allOf|anyOf|activeQuest|"
                "exclusiveGroup|nextInChain|starts|ends|reqItems|reqTargets|choiceRewards|rewards|money|moneyAtMax|"
                "reputation|type|suggestedPlayers|skill:value|providedItem|minRep|maxRep|breadcrumbFor")
JOURNEY_FIELDS = ("title|level|minLevel|raceMask|classMask|zoneOrSort|starts|ends|allOf|anyOf|activeQuest|"
                  "nextInChain|breadcrumbFor|suggestedPlayers|type|skill:value|flags|reqItems")
QUESTS_HEAD = '-- questID = "%s"' % QUEST_FIELDS
TEXT_HEAD = "-- questID = objectives text (English; $N/$C/$R are the game's placeholders)"
BY_ITEM_HEAD = '-- itemID = "questID,..." (quests that reward the item)'
TOKENS_HEAD = ('-- tokenItemID = "classMask:itemID,..." (gear a quest gives for the token; classMask 0 = any '
               'class)')
CLOSED_HEAD = "-- questID = quests whose acceptance or completion closes this quest"
ELIGIBILITY_HEAD = "-- questID = additional source requirements pending runtime support"
JOURNEY_HEAD = '-- questID = "%s" (flags: r repeatable, u no spawned giver)' % JOURNEY_FIELDS
ELIGIBILITY_VERSION = 1

# questEligibilityUnknown: (word, column) in the order the file has them
ELIGIBILITY = [("requiredcondition", "RequiredCondition"), ("requiredskill", "RequiredSkill"),
               ("requiredminrepfaction", "RequiredMinRepFaction"),
               ("requiredmaxrepfaction", "RequiredMaxRepFaction")]

# links to other quests that the files write as they are: (column, where)
LINKS = [("PrevQuestId", "allOf/anyOf or activeQuest"), ("NextQuestInChain", "nextInChain, LD.questClosedBy"),
         ("BreadcrumbForQuestId", "breadcrumbFor, LD.questClosedBy")]

int_ = common.int_


# ----------------------------------------------------------------------
# Small helpers on quest_template rows
# ----------------------------------------------------------------------
def slots(row, column, count, amount=None):
    """[(id, amount)] of the numbered columns column1..columnN with an id."""
    out = []
    for i in range(1, count + 1):
        value = int_(row, "%s%d" % (column, i))
        if value:
            out.append((value, int_(row, "%s%d" % (amount, i)) if amount else None))
    return out


def reward_items(row):
    """The ids of the choice rewards, then the fixed rewards."""
    return ([i for i, _ in slots(row, "RewChoiceItemId", 6)] + [i for i, _ in slots(row, "RewItemId", 4)])


def required_items(row):
    return [i for i, _ in slots(row, "ReqItemId", 4)]


def is_gear(item):
    return item is not None and int_(item, "InventoryType") not in NOT_GEAR


def pairs(values):
    return ",".join("%d:%d" % pair for pair in values)


def ids(text):
    return [int(x) for x in re.findall(r"\d+", text or "")]


def blank(value):
    """0 is an empty field."""
    return str(value) if value else ""


def code_key(code):
    return (KIND_ORDER.index(code[0]), int(code[1:]))


# ----------------------------------------------------------------------
# Givers, enders, chains
# ----------------------------------------------------------------------
def givers(snap, templates):
    """({quest: [n.., o.., i..]}, {quest: [n.., o..]}), each sorted by kind and id."""
    starts, ends = {}, {}
    for table, kind, out in (("creature_questrelation", "n", starts), ("gameobject_questrelation", "o", starts),
                             ("creature_involvedrelation", "n", ends), ("gameobject_involvedrelation", "o", ends)):
        for row in snap.rows(table):
            out.setdefault(int_(row, "quest"), set()).add("%s%d" % (kind, int_(row, "id")))
    for entry, row in templates.items():
        if int_(row, "startquest"):
            starts.setdefault(int_(row, "startquest"), set()).add("i%d" % entry)
    return ({q: sorted(v, key=code_key) for q, v in starts.items()},
            {q: sorted(v, key=code_key) for q, v in ends.items()})


class Chains:
    """The links between the quests of quest_template."""

    def __init__(self, rows):
        self.rows = rows
        self.before = {}      # quest -> quests that must be done first (PrevQuestId > 0, NextQuestId)
        self.active = {}      # quest -> quests that must be active (PrevQuestId < 0)
        self.breadcrumbs = {}  # quest -> its breadcrumbs
        self.groups = {}      # ExclusiveGroup -> quests
        for quest, row in sorted(rows.items()):
            prev = int_(row, "PrevQuestId")
            if prev > 0:
                self.before.setdefault(quest, set()).add(prev)
            elif prev < 0:
                self.active.setdefault(quest, set()).add(-prev)
            nxt = int_(row, "NextQuestId")
            if nxt > 0:
                self.before.setdefault(nxt, set()).add(quest)
            crumb = int_(row, "BreadcrumbForQuestId")
            if crumb:
                self.breadcrumbs.setdefault(crumb, set()).add(quest)
            group = int_(row, "ExclusiveGroup")
            if group:
                self.groups.setdefault(group, set()).add(quest)

    def closure(self, seeds):
        """The seeds with their chains (module docstring, rule 2): first every
        quest the chain links reach, then the breadcrumbs of that set, whose
        own links are not followed. Two steps, so the result does not depend
        on the order the quests are visited in (a quest that is a breadcrumb
        and a chain member gets its chain either way)."""
        chosen = set(seeds)
        todo = sorted(chosen)
        while todo:
            quest = todo.pop()
            links = list(self.before.get(quest, ()))
            if int_(self.rows[quest], "NextQuestInChain"):
                links.append(int_(self.rows[quest], "NextQuestInChain"))
            for other in links:
                if other in self.rows and other not in chosen:
                    chosen.add(other)
                    todo.append(other)
        crumbs = {c for q in chosen for c in self.breadcrumbs.get(q, ()) if c in self.rows}
        return chosen | crumbs

    def prerequisites(self, quest):
        """(allOf, anyOf, activeQuest) as text."""
        before = sorted(self.before.get(quest, ()))
        all_of = [q for q in before if q in self.rows and int_(self.rows[q], "ExclusiveGroup") < 0]
        any_of = [q for q in before if q not in all_of]
        if len(any_of) == 1 and not all_of:
            all_of, any_of = any_of, []
        join = lambda values: ",".join(str(v) for v in values)  # noqa: E731
        return join(all_of), join(any_of), join(sorted(self.active.get(quest, ())))

    def closed_by(self, quest):
        row = self.rows[quest]
        out = set()
        if int_(row, "NextQuestInChain"):
            out.add(int_(row, "NextQuestInChain"))
        if int_(row, "BreadcrumbForQuestId"):
            out.add(int_(row, "BreadcrumbForQuestId"))
        group = int_(row, "ExclusiveGroup")
        if group > 0:
            out |= self.groups[group] - {quest}
        return out


# ----------------------------------------------------------------------
# The other files
# ----------------------------------------------------------------------
def instance_keys(data):
    """{quest: instance key} from the quests lists of LD.instances and
    LD.groups (Instances.lua). A quest two of them list is an InputError."""
    text = data("Instances.lua")
    out = {}
    for name in ("instances", "groups"):
        for key, entry in sorted(luaread.assignment(text, name).items()):
            for quest in ids(entry.get("quests", "")):
                if quest in out and out[quest] != key:
                    raise common.InputError("Instances.lua: quest %d is in the quests of both %s and %s"
                                            % (quest, out[quest], key))
                out[quest] = key
    return out


def listed_quests(snap, data):
    """The quests of LD.events (gen/events.py event_quests(): Events.lua is
    written after this file), of LD.classChains and the goal quests of
    LD.attunes."""
    out = set()
    for quests_ in events.event_quests(snap).values():
        out.update(quests_)
    text = data("Attunements.lua")
    chains = luaread.assignment(text, "classChains")
    for chain in chains.values():
        for stage in chain:
            out.update(ids(stage))
    for record in luaread.assignment(text, "attunes").values():
        out.update(ids(inputs.fields(record, inputs.ATTUNE_FIELDS)[ATTUNE_GOAL_QUESTS]))
    return out


ATTUNE_GOAL_QUESTS = 5  # LD.attunes field 6: goal quests


# ----------------------------------------------------------------------
# Overrides
# ----------------------------------------------------------------------
def load_overrides(path=None):
    """overrides/quests.json: {"toQuests": {quest}, "toJourney": {quest},
    "notQuestByItem": {item}} (the "why" of each is for people)."""
    path = path or OVERRIDES
    raw = overrides_.load(path, overrides_.QUESTS)
    out = {key: {int(k) for k in raw[key]} for key in ("toQuests", "toJourney", "notQuestByItem")}
    both = out["toQuests"] & out["toJourney"]
    if both:
        raise common.OverrideError("overrides/%s: quest %s is in both toQuests and toJourney"
                                   % (os.path.basename(path), ", ".join(map(str, sorted(both)))))
    return out


# ----------------------------------------------------------------------
# The selection
# ----------------------------------------------------------------------
class Selection:
    """Which quest goes where, and what the records need."""

    def __init__(self, snap, data, overrides_path=None, keys=None):
        """keys: {quest: instanceKey}; without it, from Instances.lua
        (gen/instances.py passes the lists it is making)."""
        self.rows = snap.by_key("quest_template")
        self.items = snap.by_key("item_template")
        self.starts, self.ends = givers(snap, self.items)
        self.chains = Chains(self.rows)
        self.keys = instance_keys(data) if keys is None else keys
        self.overrides = load_overrides(overrides_path)
        self.ruled = self.chains.closure(self.seeds(snap, data))
        self.quests = (self.ruled - self.overrides["toJourney"]) | (self.overrides["toQuests"] & set(self.rows))
        self.journey = {q for q in self.rows if q not in self.quests and self.can_take(q)}

    def gives_gear(self, row):
        return any(is_gear(self.items.get(i)) for i in reward_items(row))

    def seeds(self, snap, data):
        listed = listed_quests(snap, data)
        return {q for q, row in self.rows.items() if self.gives_gear(row) or q in self.keys or q in listed}

    def can_take(self, quest):
        return bool(self.starts.get(quest)) and int_(self.rows[quest], "Method") != DISABLED


def named_items(sel, data):
    """The items LD.quests names (required, provided and quest-starting
    items, as inputs.quest_items() reads them from Quests.lua) and the goal
    items of LD.attunes: creatures.LootRule's NAMED, for a generator that
    runs before this one (gen/instances.py). The same rule as
    inputs.named_items(), which reads Quests.lua once it is written; that
    file does not exist yet when instances runs, so both stay, and a test
    holds them equal (1 983 items each at ec4f596 and 04bc476)."""
    out = set()
    for quest in sel.quests:
        row = sel.rows[quest]
        out.update(required_items(row))
        if int_(row, "SrcItemId"):
            out.add(int_(row, "SrcItemId"))
        out.update(int(code[1:]) for code in sel.starts.get(quest, ()) if code[0] == "i")
    return out | inputs.attune_goals(data)


# ----------------------------------------------------------------------
# Records
# ----------------------------------------------------------------------
def quest_fields(quest, row, sel):
    """The 28 fields of LD.quests."""
    all_of, any_of, active = sel.chains.prerequisites(quest)
    targets = ["%s%d:%d" % ("n" if t > 0 else "o", abs(t), n) for t, n in slots(row, "ReqCreatureOrGOId", 4,
                                                                                    "ReqCreatureOrGOCount")]
    group = int_(row, "ExclusiveGroup")
    return [
        row["Title"].rstrip(), str(int_(row, "QuestLevel")), str(int_(row, "MinLevel")),
        blank(int_(row, "RequiredRaces")), blank(int_(row, "RequiredClasses")), str(int_(row, "ZoneOrSort")),
        sel.keys.get(quest, ""), all_of, any_of, active, blank(group if group > 0 else 0),
        blank(int_(row, "NextQuestInChain")), ",".join(sel.starts.get(quest, [])), ",".join(sel.ends.get(quest, [])),
        pairs(slots(row, "ReqItemId", 4, "ReqItemCount")), ",".join(targets),
        pairs(slots(row, "RewChoiceItemId", 6, "RewChoiceItemCount")), pairs(slots(row, "RewItemId", 4, "RewItemCount")),
        blank(int_(row, "RewOrReqMoney")), blank(int_(row, "RewMoneyMaxLevel")),
        pairs(slots(row, "RewRepFaction", 5, "RewRepValue")), blank(int_(row, "Type")),
        blank(int_(row, "SuggestedPlayers")), skill(row), blank(int_(row, "SrcItemId")),
        rep(row, "RequiredMinRepFaction", "RequiredMinRepValue"),
        rep(row, "RequiredMaxRepFaction", "RequiredMaxRepValue"), blank(int_(row, "BreadcrumbForQuestId")),
    ]


def skill(row):
    return "%d:%d" % (int_(row, "RequiredSkill"), int_(row, "RequiredSkillValue")) if int_(row, "RequiredSkill") else ""


def rep(row, faction, value):
    return "%d:%d" % (int_(row, faction), int_(row, value)) if int_(row, faction) else ""


def journey_fields(quest, row, sel, spawned):
    f = quest_fields(quest, row, sel)
    flags = ""
    if int_(row, "SpecialFlags") & REPEATABLE:
        flags += "r"
    if not any(spawned(code) for code in sel.starts.get(quest, [])):
        flags += "u"
    return [f[0], f[1], f[2], f[3], f[4], f[5], f[12], f[13], f[7], f[8], f[9], f[11], f[27], f[22], f[21], f[23],
            flags, f[14]]


def record(fields):
    while fields and fields[-1] == "":
        fields.pop()
    return "|".join(fields)


def spawn_check(snap):
    """code -> True when an item gives the quest or the creature or object has a spawn."""
    npcs, _ = creatures.spawn_guids(snap)
    objects, _ = creatures.object_guids(snap)

    def spawned(code):
        kind, entry = code[0], int(code[1:])
        if kind == "i":
            return True
        return bool((npcs if kind == "n" else objects).get(entry))
    return spawned


def listed_items(snap, sel, data):
    """The reward items of LD.quests that LD.items lists (module docstring)."""
    spells = snap.by_key("spell_template", "Id")
    dropped = items.droppers(snap)
    named = inputs.attune_goals(data)
    for quest in sel.quests:
        row = sel.rows[quest]
        named.update(required_items(row))
        if int_(row, "SrcItemId"):
            named.add(int_(row, "SrcItemId"))
        named.update(int(code[1:]) for code in sel.starts.get(quest, []) if code[0] == "i")

    def listed(item):
        row = sel.items.get(item)
        return row is not None and items.with_source(item, row, spells, dropped.get(item, set()), named)
    return listed


def quest_by_item(snap, sel, data):
    listed = listed_items(snap, sel, data)
    out = {}
    for quest in sorted(sel.quests):
        for item in reward_items(sel.rows[quest]):
            if item in sel.overrides["notQuestByItem"] or not listed(item):
                continue
            quests = out.setdefault(item, [])
            if quest not in quests:
                quests.append(quest)
    return {item: ",".join(map(str, quests)) for item, quests in out.items()}


def is_token(row):
    return (row is not None and not is_gear(row) and int_(row, "class") != TRADE_GOODS
            and int_(row, "Quality") >= TOKEN_MIN)


def tokens(sel):
    out = {}
    for quest in sorted(sel.quests):
        row = sel.rows[quest]
        gear = [i for i in reward_items(row) if is_gear(sel.items.get(i))
                and int_(sel.items[i], "Quality") >= TOKEN_GEAR_MIN]
        if not gear:
            continue
        for token in required_items(row):
            if is_token(sel.items.get(token)):
                out.setdefault(token, set()).update((int_(row, "RequiredClasses"), item) for item in gear)
    return {token: pairs(sorted(values)) for token, values in out.items()}


def eligibility(row):
    words = [word for word, column in ELIGIBILITY if int_(row, column)]
    if 0 < int_(row, "MaxLevel") < NO_MAX_LEVEL:
        words.append("maxlevel")
    return ",".join(words)


def _block(head, name, entries):
    return [head, "LD.%s = {" % name] + ["[%d]=%s," % (key, common.lua_string(text)) for key, text in entries] + ["}"]


def generate(snap, data, overrides_path=None):
    sel = Selection(snap, data, overrides_path)
    rows = sel.rows
    quest_lines = [(q, record(quest_fields(q, rows[q], sel))) for q in sorted(sel.quests)]
    texts = [(q, rows[q]["Objectives"].rstrip()) for q in sorted(sel.quests) if (rows[q]["Objectives"] or "").rstrip()]
    closed = [(q, ",".join(map(str, sorted(sel.chains.closed_by(q))))) for q in sorted(rows)]
    unknown = [(q, eligibility(rows[q])) for q in sorted(rows)]
    head = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end"]
    lines = head + _block(QUESTS_HEAD, "quests", quest_lines)
    lines += _block(TEXT_HEAD, "questText", texts)
    lines += _block(BY_ITEM_HEAD, "questByItem", sorted(quest_by_item(snap, sel, data).items()))
    lines += _block(TOKENS_HEAD, "tokens", sorted(tokens(sel).items()))
    lines += _block(CLOSED_HEAD, "questClosedBy", [(q, t) for q, t in closed if t])
    lines += _block(ELIGIBILITY_HEAD, "questEligibilityUnknown", [(q, t) for q, t in unknown if t])
    lines += ["LD.questEligibilityVersion = %d" % ELIGIBILITY_VERSION, ""]
    spawned = spawn_check(snap)
    journey = [(q, record(journey_fields(q, rows[q], sel, spawned))) for q in sorted(sel.journey)]
    jlines = head + _block(JOURNEY_HEAD, "journey", journey) + [""]
    return {OUTPUTS[0]: "\n".join(lines), OUTPUTS[1]: "\n".join(jlines)}


def warnings(snap, data, overrides_path=None):
    """An override the rule no longer needs or that names a quest or item
    classic-db lacks; a PrevQuestId, NextQuestInChain or
    BreadcrumbForQuestId that names a quest quest_template lacks (LINKS)."""
    sel = Selection(snap, data, overrides_path)
    out = []
    name = "overrides/quests.json"
    for quest in sorted(sel.overrides["toQuests"]):
        if quest not in sel.rows:
            out.append("%s: toQuests: quest %d is not in quest_template" % (name, quest))
        elif quest in sel.ruled:
            out.append("%s: toQuests: quest %d is in LD.quests by the rule; the override is no longer needed"
                       % (name, quest))
    for quest in sorted(sel.overrides["toJourney"]):
        if quest not in sel.rows:
            out.append("%s: toJourney: quest %d is not in quest_template" % (name, quest))
        elif quest not in sel.ruled:
            out.append("%s: toJourney: quest %d is not in LD.quests by the rule; the override is no longer needed"
                       % (name, quest))
        elif not sel.can_take(quest):
            out.append("%s: toJourney: quest %d has no giver or is disabled; LD.journey cannot list it"
                       % (name, quest))
    for quest, row in sorted(sel.rows.items()):
        for column, where in LINKS:
            other = abs(int_(row, column))
            if other and other not in sel.rows:
                out.append("quest_template: quest %d: %s %d is no quest; it is written as it is (%s)"
                           % (quest, column, int_(row, column), where))
    listed = listed_items(snap, sel, data)
    rewarded = {i for q in sel.quests for i in reward_items(sel.rows[q])}
    for item in sorted(sel.overrides["notQuestByItem"]):
        if item not in rewarded or not listed(item):
            out.append("%s: notQuestByItem: item %d would not be in LD.questByItem anyway; the override is no "
                       "longer needed" % (name, item))
    return out
