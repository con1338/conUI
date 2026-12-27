"""What conUI itself uses: the IDs in its data files, and the WoW API names,
events and hooks in its code. watch_forever.py compares a game build's
changes with these, so a report can say "this concerns us".

  data_ids(root)   -> {kind: {id: [file, ...]}}  kinds: items, quests, ...
  data_builds(root)-> {file: build} the client build each generated file names
  code_uses(root)  -> Uses (api calls, globals, events, enums, hooks)
"""
import os
import re

ID_KEY = re.compile(r"\[(\d+)\]\s*=")

# kind -> [(file, how to read the IDs)]. "keys": every [123] = in the file;
# "keys:<field>": only inside `<field> = { … }`; "list:<field>": the numbers
# in each `<field> = { 1, 2, 3 }`; a regex: its first group.
DATA = {
    "items": [
        ("EldoUI_LootData/Items.lua", "keys"),
        ("EldoUI/Data/ItemOverlay.lua", "keys:items"),
        ("EldoUI/Data/ForeverFactions.lua", "keys:items"),
        ("EldoUI/Data/PvPRewards.lua", "keys:items"),
        ("EldoUI/Data/ItemLimitGroups.lua", "keys"),
        ("EldoUI/Data/ForeverQuestStarters.lua", "keys"),
        ("EldoUI/Data/Forever.lua", "keys:items"),
        ("EldoUI/Data/ForeverGold.lua", "keys:items"),
        # the guides' boss loot: { itemID, "letters" } (hand-kept, unconfirmed)
        ("EldoUI/Data/ForeverDungeonLoot.lua", r"\{\s*(\d+)\s*,\s*\"[a-z]+\"\s*\}"),
    ],
    "quests": [
        ("EldoUI_LootData/Quests.lua", "keys"),
        ("EldoUI_LootData/Journey.lua", "keys"),
        ("EldoUI/Data/ForeverQuestStarters.lua", r"\[\d+\]\s*=\s*(\d+)"),
        ("EldoUI/Data/Forever.lua", "keys:quests"),
        ("EldoUI/Data/QuestLines.lua", "list:quests"),
    ],
    "questLines": [
        ("EldoUI/Data/QuestLines.lua", "keys"),
    ],
    "factions": [
        ("EldoUI/Data/ForeverFactions.lua", r"\{\s*(\d+)\s*,\s*\""),
    ],
    "factionTemplates": [
        ("EldoUI/Data/WorldPlaceFactions.lua", "keys"),
    ],
    "maps": [
        ("EldoUI/Data/ForeverDungeons.lua", "keys"),
        ("EldoUI/Data/ClassicDungeonEncounters.lua", r"^\t\[(\d+)\]\s*="),
    ],
    "encounters": [
        ("EldoUI/Data/ForeverDungeons.lua", r"\bid\s*=\s*(\d+)"),
        ("EldoUI/Data/ClassicDungeonEncounters.lua", r"\bid\s*=\s*(\d+)"),
    ],
    "limitGroups": [
        ("EldoUI/Data/ItemLimitGroups.lua", r"--\s*group\s+(\d+)"),
    ],
    "spells": [
        ("EldoUI_LootData/Recipes.lua", "keys"),
        ("EldoUI/Data/Training/*.lua", r"\bid\s*=\s*(\d+)"),
        ("EldoUI/Data/CastFXSpells.lua", r"(?<![\w.])(\d{2,7})(?![\w.])"),
        # the recipe spells of crafts[spellID] (their rows start with acquire=;
        # the reagents' item IDs inside a row are not spells)
        ("EldoUI/Data/Forever.lua", r"^\t\t\[(\d+)\]\s*=\s*\{acquire="),
        # the Talent Planner's nodes ([nodeID] = {spellID, maxRank}) and the
        # combat simulation's abilities (id = spell ID of the first rank)
        ("EldoUI/Modules/Talents/Calc/ForeverData.lua", r"=\s*\{(\d+),\s*\d+\}"),
        ("EldoUI_LootSim/Data.lua", r"\bid\s*=\s*(\d+)"),
    ],
    "taxiNodes": [
        ("EldoUI/Data/Forever.lua", "keys:taxiNodes"),
    ],
    "uiMaps": [
        ("EldoUI/Data/Forever.lua", "keys:zones"),
    ],
}


def _read(root, rel):
    try:
        with open(os.path.join(root, rel), encoding="utf-8", errors="replace") as fh:
            return fh.read()
    except OSError:
        return None


def _expand(root, pattern):
    if "*" not in pattern:
        return [pattern]
    folder, mask = os.path.split(pattern)
    regex = re.compile("^" + re.escape(mask).replace(r"\*", ".*") + "$")
    try:
        names = sorted(os.listdir(os.path.join(root, folder)))
    except OSError:
        return []
    return [folder + "/" + name for name in names if regex.match(name)]


def lua_block(text, field):
    """The text inside `field = { … }` (the first one), braces in strings skipped."""
    match = re.search(r"(?<![\w.])%s\s*=\s*\{" % re.escape(field), text)
    if not match:
        return ""
    i, depth, quote = match.end(), 1, None
    start = i
    while i < len(text):
        ch = text[i]
        if quote:
            if ch == "\\":
                i += 1
            elif ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start:i]
        i += 1
    return text[start:]


def read_ids(text, how):
    if how == "keys":
        return set(ID_KEY.findall(text))
    if how.startswith("keys:"):
        return set(ID_KEY.findall(lua_block(text, how[5:])))
    if how.startswith("list:"):
        ids = set()
        for body in re.findall(r"\b%s\s*=\s*\{([^{}]*)\}" % re.escape(how[5:]), text):
            ids.update(re.findall(r"\d+", body))
        return ids
    return set(re.findall(how, text, re.M))


def data_ids(root):
    """{kind: {id (str): [file, ...]}} for every kind in DATA."""
    out = {}
    for kind, sources in DATA.items():
        ids = out.setdefault(kind, {})
        for pattern, how in sources:
            for rel in _expand(root, pattern):
                text = _read(root, rel)
                if text is None:
                    continue
                for value in read_ids(text, how):
                    ids.setdefault(str(int(value)), []).append(rel)
    return out


BUILD = re.compile(r"\b1\.\d+\.\d+\.(\d{5,})\b")


def data_builds(root):
    """{file: newest client build named in its first lines} for the generated files."""
    out = {}
    for folder in ("EldoUI/Data", "EldoUI_LootData", "EldoUI_GuideData"):
        try:
            names = sorted(os.listdir(os.path.join(root, folder)))
        except OSError:
            continue
        for name in names:
            if not name.endswith(".lua"):
                continue
            text = _read(root, folder + "/" + name) or ""
            head = text[:3000]
            builds = re.findall(r"\b(1\.\d+\.\d+\.\d{5,})\b", head)
            if builds:
                out[folder + "/" + name] = max(builds, key=lambda v: int(v.rsplit(".", 1)[1]))
    return out


# ----------------------------------------------------------------------
# The code
# ----------------------------------------------------------------------
class Uses:
    """Names the addon code uses, each with the files it is used in."""

    def __init__(self):
        self.calls = {}     # "C_Item.GetItemInfo"
        self.globals = {}   # names from tools/ci/globals.lua, plus _G["…"] and _G.… reads
        self.strings = {}   # "BAG_UPDATE" and other upper-case strings (events)
        self.enums = {}     # "Enum.ItemQuality"
        self.hooks = {}     # "QuestInfo_Display" or "GameTooltip.SetHyperlink"
        self.methods = {}   # "SetFont" from any :SetFont( call (widget methods)
        self.constants = {} # "CurrencyConsts" from Constants.CurrencyConsts
        self.quoted = {}    # names in quotes ("QuestLog_Update"): hooks through a
                            # loop, _G[name] reads, frame names

    @staticmethod
    def _add(table, name, rel):
        files = table.setdefault(name, [])
        if rel not in files:
            files.append(rel)


CALL = re.compile(r"\b(C_[A-Za-z0-9_]+)\s*\.\s*([A-Za-z_][A-Za-z0-9_]*)")
ENUM = re.compile(r"\bEnum\.([A-Za-z_][A-Za-z0-9_]*)")
UPPER = re.compile(r"[\"']([A-Z][A-Z0-9_]{2,})[\"']")
HOOK_GLOBAL = re.compile(r"hooksecurefunc\(\s*[\"']([A-Za-z_]\w*)[\"']")
HOOK_TABLE = re.compile(r"hooksecurefunc\(\s*([A-Za-z_][\w.]*)\s*,\s*[\"']([A-Za-z_]\w*)[\"']")
METHOD = re.compile(r":\s*([A-Z][A-Za-z0-9_]*)\s*\(")
CONSTANTS = re.compile(r"\bConstants\.([A-Za-z_][A-Za-z0-9_]*)")
QUOTED = re.compile(r"[\"']([A-Za-z_][A-Za-z0-9_]*(?:[A-Z_][A-Za-z0-9_]*))[\"']")
G_READ = re.compile(r"(?:_G\[\s*[\"']([A-Za-z_]\w*)[\"']\s*\]|rawget\(\s*_G\s*,\s*[\"']([A-Za-z_]\w*)[\"']\s*\)"
                    r"|\b_G\.([A-Za-z_]\w*))")
NAME = re.compile(r"\b([A-Za-z_][A-Za-z0-9_]*)\b")
SKIP_DIRS = ("EldoUI_LootData", "EldoUI_GuideData", "EldoUI_Locale_")


def listed_globals(root):
    text = _read(root, "tools/ci/globals.lua") or ""
    return set(re.findall(r'"([^"]+)"', text))


def code_files(root):
    for top in sorted(os.listdir(root)):
        if not top.startswith("EldoUI") or top.startswith(SKIP_DIRS):
            continue
        for folder, _dirs, files in os.walk(os.path.join(root, top)):
            for name in sorted(files):
                if name.endswith(".lua"):
                    path = os.path.join(folder, name)
                    yield os.path.relpath(path, root).replace(os.sep, "/"), path


def code_uses(root):
    uses = Uses()
    listed = listed_globals(root)
    for rel, path in code_files(root):
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        for ns, fn in CALL.findall(text):
            uses._add(uses.calls, "%s.%s" % (ns, fn), rel)
        for name in ENUM.findall(text):
            uses._add(uses.enums, "Enum." + name, rel)
        for name in UPPER.findall(text):
            uses._add(uses.strings, name, rel)
        for name in HOOK_GLOBAL.findall(text):
            uses._add(uses.hooks, name, rel)
        for table, method in HOOK_TABLE.findall(text):
            if table in listed or table.endswith("Mixin"):
                uses._add(uses.hooks, "%s.%s" % (table, method), rel)
        for a, b, c in G_READ.findall(text):
            uses._add(uses.globals, a or b or c, rel)
        for name in METHOD.findall(text):
            uses._add(uses.methods, name, rel)
        for name in CONSTANTS.findall(text):
            uses._add(uses.constants, name, rel)
        for name in QUOTED.findall(text):
            uses._add(uses.quoted, name, rel)
        if listed:
            for name in set(NAME.findall(text)) & listed:
                uses._add(uses.globals, name, rel)
    return uses


def hook_matches(hooks, function):
    """The hooks of ours that a Blizzard function ("WorldMapMixin.OnShow" or
    "QuestInfo_Display") stands behind: the same name, or the same method on
    a frame whose name starts like the mixin's (WorldMapFrame, WorldMapMixin)."""
    if function in hooks:
        return [function]
    if "." not in function:
        return []
    table, method = function.rsplit(".", 1)
    if not table.endswith("Mixin"):
        return []
    stem = table[:-5]
    return sorted(h for h in hooks if "." in h and h.rsplit(".", 1)[1] == method
                  and h.rsplit(".", 1)[0].startswith(stem) and stem)
