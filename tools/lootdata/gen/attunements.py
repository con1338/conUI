"""EldoUI_LootData/Attunements.lua: what a player needs before a raid or a
dungeon lets them in, and the quest chains only one class can do.

  LD.attuneVersion  the version the guild sync compares (overrides/version.json)
  LD.attunes        key = "kind|group|side|instanceKey|minLevel-maxLevel|
                    goalQuests|goalItems|faction:standing|links|flags|doorQuest"
  LD.attuneOrder    the keys in the order the addon lists them
  LD.attuneSteps    key = "questID,..." every quest the goal needs
  LD.classChains    CLASS = {"questID,...", ...}
  LD.attuneForever  key = "questID[:after+after],..." (empty)

The goals are ours (overrides/attunements.json): kind, group, side,
instance, levels, goal quests and items, reputation, links to other goals,
flags (a = any goal quest, d = a boss drop), attuneOrder and attuneForever.
Empty fields at the end of a record are left out.

doorQuest: for a raid goal (kind "raid"), the quests the instance's door
asks for (areatrigger_teleport, gen/instances.py access()) that are not goal
quests: Naxxramas 9378 (Molten Core and Blackwing Lair ask for their goal
quest, Onyxia's Lair for an item). The Aqual Quintessence (kind "misc") is
for Molten Core too, but no door of its own: none.

LD.attuneSteps (it gives all 11 of EldoUI's, the 2 goals without one have
no quest): the goal quests, or, for a goal with items only, the quests that
reward a goal item (RewItemId) and that the side can take (RequiredRaces
0 or with a race of the side); then every quest that must be done before
one of them, again and again (a quest's PrevQuestId > 0 and the quests whose
NextQuestId names it, quests.Chains.before). Sorted by stage (the longest
way from a quest that needs none: 0, 1, ...), then by id.

LD.classChains (it gives all 83 of EldoUI's chains, letter for letter): the
quests of quest_template linked by PrevQuestId (either sign), NextQuestId or
NextQuestInChain, taken as groups that hang together; a group of two quests
or more whose quests all have the same RequiredClasses of one class is a
chain of that class. Within a chain by stage (as above, over PrevQuestId
of either sign and NextQuestId inside the chain), then by id; the chains of
a class by the QuestLevel of their last quest, then by their first quest.
Breadcrumbs (BreadcrumbForQuestId) do not link: with them three chains
would grow by a quest that EldoUI leaves out. A group whose quests are all
breadcrumbs is no chain (Rogue 2259/2260 and 2298/2299, which lead into
2281; no chain EldoUI lists is all breadcrumbs). overrides/attunements.json
notClassChain leaves out single chains by their first quest, each with
why (the rule gives 4 chains more than EldoUI has; nothing in classic-db
tells them apart).

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import functools
import os

from . import common, core, instances, overrides as overrides_, quests

NAME = "attunements"
OUTPUTS = ["Attunements.lua"]
TABLES = ["quest_template", "item_template", "areatrigger_teleport", "creature_onkill_reputation"]
OVERRIDES = os.path.join(overrides_.FOLDER, "attunements.json")

FIELDS = 11
RAID = "raid"   # the kind of goal that is the door of its raid (doorQuest)
SIDES = {"both": None, "Alliance": 77, "Horde": 178}   # RequiredRaces of each side
CLASSES = {1: "WARRIOR", 2: "PALADIN", 4: "HUNTER", 8: "ROGUE", 16: "PRIEST", 64: "SHAMAN", 128: "MAGE",
           256: "WARLOCK", 1024: "DRUID"}

ATTUNES_HEAD = ('-- key = "kind|group|side|instanceKey|minLevel-maxLevel|goalQuests|goalItems|faction:standing|'
                'links|flags (a = any goal quest, d = boss drop)|doorQuest" (tools/lootdata/overrides/attunements.json)')
STEPS_HEAD = '-- key = "questID,..." every quest the goal needs, in stage order (longest path first)'
CHAINS_HEAD = '-- CLASS = {"questID,...", ...} quest chains only that class can do, in stage order'
FOREVER_HEAD = '-- key = "questID[:after+after],..." hand-written chains of Forever-only dungeons'

int_ = common.int_


def load_overrides(path=None):
    """overrides/attunements.json, checked: every goal in attuneOrder once,
    links to goals that exist, a known side (else an OverrideError)."""
    path = path or OVERRIDES
    name = "overrides/" + os.path.basename(path)
    raw = overrides_.load(path, overrides_.ATTUNEMENTS)
    order = raw["attuneOrder"]
    if sorted(order) != sorted(raw["attunes"]) or len(set(order)) != len(order):
        raise common.OverrideError("%s: attuneOrder must name every goal of attunes once (missing: %s; extra or "
                                   "twice: %s)" % (name, ", ".join(sorted(set(raw["attunes"]) - set(order))) or "-",
                                                   ", ".join(sorted({k for k in order if order.count(k) > 1}
                                                                    | (set(order) - set(raw["attunes"])))) or "-"))
    for key, goal in sorted(raw["attunes"].items()):
        if goal["side"] not in SIDES:
            raise common.OverrideError("%s: attunes.%s.side: %r is not one of %s"
                                       % (name, key, goal["side"], ", ".join(SIDES)))
        for link in goal.get("links", []):
            if link not in raw["attunes"]:
                raise common.OverrideError("%s: attunes.%s.links: %r is not a goal of attunes" % (name, key, link))
    raw["notClassChain"] = {int(k): v["why"] for k, v in raw["notClassChain"].items()}
    return raw


def door_quests(snap, goal, instance_maps):
    """For a raid goal (kind "raid"): the quests the instance's door asks for
    that are not goal quests."""
    if goal["kind"] != RAID:
        return []
    access = instances.access(snap).get(instance_maps.get(goal["instance"]), {})
    return [q for q in access.get("quests", []) if q not in goal.get("goalQuests", [])]


def record(goal, door):
    reputation = goal.get("reputation")
    fields = [goal["kind"], goal["group"], goal["side"], goal["instance"],
              "%d-%d" % (goal["minLevel"], goal["maxLevel"]),
              ",".join(str(q) for q in goal.get("goalQuests", [])),
              ",".join(str(i) for i in goal.get("goalItems", [])),
              "%d:%d" % (reputation["faction"], reputation["standing"]) if reputation else "",
              ",".join(goal.get("links", [])), goal.get("flags", ""), ",".join(str(q) for q in door)]
    while fields and not fields[-1]:
        fields.pop()
    return "|".join(fields)


def can_take(row, side):
    races = int_(row, "RequiredRaces")
    return SIDES[side] is None or not races or bool(races & SIDES[side])


def goal_quests(rows, goal):
    """The goal quests, or for a goal with items only the quests that reward
    a goal item and that the side can take."""
    if goal.get("goalQuests"):
        return list(goal["goalQuests"])
    wanted = set(goal.get("goalItems", []))
    return [q for q, row in sorted(rows.items())
            if wanted & {int_(row, "RewItemId%d" % i) for i in range(1, 5)} and can_take(row, goal["side"])]


def staged(quests_, before):
    """quests_ by stage (the longest way back through before), then by id;
    only links inside quests_ count."""
    inside = set(quests_)

    @functools.lru_cache(maxsize=None)
    def stage(quest):
        return 1 + max((stage(p) for p in before.get(quest, ()) if p in inside), default=-1)
    return sorted(inside, key=lambda q: (stage(q), q))


def steps(rows, chains, goal):
    """LD.attuneSteps of a goal: [quest] (empty when it has no quest)."""
    todo = [q for q in goal_quests(rows, goal) if q in rows]
    needed = set()
    while todo:
        quest = todo.pop()
        if quest not in needed:
            needed.add(quest)
            todo += [q for q in chains.before.get(quest, ()) if q in rows]
    return staged(needed, chains.before)


def class_chains(rows, left_out=()):
    """{CLASS: [[quest, ...], ...]} (module docstring) and the first quests
    of the chains left out by notClassChain that the rule gives."""
    links = {}
    before = {}
    for quest, row in rows.items():
        prev, nxt, chain = abs(int_(row, "PrevQuestId")), int_(row, "NextQuestId"), int_(row, "NextQuestInChain")
        for other in (prev, abs(nxt), chain):
            if other in rows and other != quest:
                links.setdefault(quest, set()).add(other)
                links.setdefault(other, set()).add(quest)
        if prev in rows:
            before.setdefault(quest, set()).add(prev)
        if abs(nxt) in rows:
            before.setdefault(abs(nxt), set()).add(quest)
    seen = set()
    out, dropped = {}, set()
    for quest in sorted(rows):
        if quest in seen:
            continue
        group, todo = set(), [quest]
        while todo:
            q = todo.pop()
            if q not in group:
                group.add(q)
                todo += links.get(q, ())
        seen |= group
        classes = {int_(rows[q], "RequiredClasses") for q in group}
        if len(group) < 2 or len(classes) != 1 or next(iter(classes)) not in CLASSES:
            continue
        if all(int_(rows[q], "BreadcrumbForQuestId") for q in group):
            continue  # only breadcrumbs that lead into another chain: no chain of their own
        chain = staged(group, before)
        if chain[0] in left_out:
            dropped.add(chain[0])
            continue
        out.setdefault(CLASSES[next(iter(classes))], []).append(chain)
    for chains in out.values():
        chains.sort(key=lambda c: (int_(rows[c[-1]], "QuestLevel"), c[0]))
    return out, dropped


def ids(values):
    return ",".join(str(v) for v in values)


def generate(snap, data, overrides_path=None, instances_path=None):
    raw = load_overrides(overrides_path)
    rows = snap.by_key("quest_template")
    chains = quests.Chains(rows)
    maps = {key: inst["map"] for key, inst in instances.load_overrides(instances_path)["instances"].items()}
    lines = [common.header(snap.commit), "", "local LD = EldoUI_LootData", "if not LD then return end",
             common.lua_assign("attuneVersion", core.version()["attuneVersion"]), ATTUNES_HEAD, "LD.attunes = {"]
    lines += ["%s=%s," % (common.lua_key(key), common.lua_string(record(goal, door_quests(snap, goal, maps))))
              for key, goal in sorted(raw["attunes"].items())]
    lines += ["}", common.lua_assign("attuneOrder", raw["attuneOrder"]), STEPS_HEAD, "LD.attuneSteps = {"]
    for key, goal in sorted(raw["attunes"].items()):
        quest_steps = steps(rows, chains, goal)
        if quest_steps:
            lines.append("%s=%s," % (common.lua_key(key), common.lua_string(ids(quest_steps))))
    lines += ["}", CHAINS_HEAD, "LD.classChains = {"]
    by_class, _dropped = class_chains(rows, raw["notClassChain"])
    lines += ["%s=%s," % (name, common.lua_value([ids(c) for c in chains])) for name, chains in sorted(by_class.items())]
    lines += ["}", FOREVER_HEAD, "LD.attuneForever = {"]
    lines += ["%s=%s," % (common.lua_key(k), common.lua_string(v)) for k, v in sorted(raw["attuneForever"].items())]
    lines += ["}", ""]
    return {OUTPUTS[0]: "\n".join(lines)}


def factions(snap):
    """The factions classic-db names: quest reputation rewards and kill
    reputation (classic-db has no faction table)."""
    out = set()
    for row in snap.rows("quest_template"):
        for i in range(1, 6):
            out.add(common.int_(row, "RewRepFaction%d" % i))
    for row in snap.rows("creature_onkill_reputation"):
        out.add(common.int_(row, "RewOnKillRepFaction1"))
        out.add(common.int_(row, "RewOnKillRepFaction2"))
    out.discard(0)
    return out


def warnings(snap, data, overrides_path=None, instances_path=None):
    """A goal quest, goal item or instance that does not exist, a faction
    classic-db does not name, a notClassChain entry the rule no longer
    gives."""
    raw = load_overrides(overrides_path)
    rows = snap.by_key("quest_template")
    items_ = snap.by_key("item_template")
    known = set(instances.load_overrides(instances_path)["instances"])
    known_factions = factions(snap)
    out = []
    for key, goal in sorted(raw["attunes"].items()):
        where = "overrides/attunements.json: attunes.%s" % key
        out += ["%s: quest %d is not in quest_template" % (where, q) for q in goal.get("goalQuests", []) if q not in rows]
        out += ["%s: item %d is not in item_template" % (where, i) for i in goal.get("goalItems", []) if i not in items_]
        if goal["instance"] not in known:
            out.append("%s: instance %r is not in overrides/instances.json" % (where, goal["instance"]))
        if "reputation" in goal and goal["reputation"]["faction"] not in known_factions:
            out.append("%s: faction %d is in no quest or kill reputation of classic-db"
                       % (where, goal["reputation"]["faction"]))
    _chains, dropped = class_chains(rows, raw["notClassChain"])
    for quest in sorted(set(raw["notClassChain"]) - dropped):
        out.append("overrides/attunements.json: notClassChain: no chain of the rule starts with quest %d; the "
                   "override is no longer needed" % quest)
    return out
