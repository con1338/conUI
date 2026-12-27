#!/usr/bin/env python3
"""Offline tests of the Forever watcher (tools/forever/): no network.

  python3 tools/forever/test_watch_forever.py

A stand-in for wago.tools answers with small tables and files; a small
stand-in addon in a temporary folder has the data, code and hooks the
report should find.
"""
import json
import os
import shutil
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import apidoc  # noqa: E402
import refs  # noqa: E402
import wago  # noqa: E402
import watch_forever as F  # noqa: E402

failures = 0
count = 0


def check(name, got, want):
    global failures, count
    count += 1
    if got != want:
        failures += 1
        print("FAIL %s\n  got:  %r\n  want: %r" % (name, got, want))


def ok(name, cond):
    check(name, bool(cond), True)


# ----------------------------------------------------------------------
# API documentation
# ----------------------------------------------------------------------
DOC_OLD = r'''
local Thing =
{
	Name = "Thing",
	Type = "System",
	Namespace = "C_Thing",

	Functions =
	{
		{
			Name = "GetThing",
			Type = "Function",
			SecretArguments = "AllowedWhenUntainted",

			Arguments =
			{
				{ Name = "thingID", Type = "number", Nilable = false },
				{ Name = "verbose", Type = "bool", Nilable = true, Default = false },
			},

			Returns =
			{
				{ Name = "info", Type = "ThingInfo", Nilable = true },
			},
		},
		{
			Name = "OldThing",
			Type = "Function",
		},
	},

	Events =
	{
		{
			Name = "ThingUpdate",
			Type = "Event",
			LiteralName = "THING_UPDATE",
			Payload =
			{
				{ Name = "thingID", Type = "number", Nilable = false },
			},
		},
	},

	Tables =
	{
		{
			Name = "ThingKind",
			Type = "Enumeration",
			NumValues = 2,
			MinValue = 0,
			MaxValue = 1,
			Fields =
			{
				{ Name = "Small", Type = "ThingKind", EnumValue = 0 },
				{ Name = "Big", Type = "ThingKind", EnumValue = 1 },
			},
		},
		{
			Name = "ThingInfo",
			Type = "Structure",
			Fields =
			{
				{ Name = "name", Type = "cstring", Nilable = false },
				{ Name = "size", Type = "number", Nilable = false, Default = -1 },
			},
		},
	},
};

APIDocumentation:AddDocumentationTable(Thing);
'''
DOC_NEW = (DOC_OLD
           .replace('{ Name = "thingID", Type = "number", Nilable = false },\n\t\t\t\t{ Name = "verbose"',
                    '{ Name = "thingID", Type = "number", Nilable = false },\n\t\t\t\t{ Name = "kind", '
                    'Type = "ThingKind", Nilable = false },\n\t\t\t\t{ Name = "verbose"')
           .replace('''		{
			Name = "OldThing",
			Type = "Function",
		},
''', '''		{
			Name = "NewThing",
			Type = "Function",
		},
''')
           .replace('{ Name = "Big", Type = "ThingKind", EnumValue = 1 },',
                    '{ Name = "Big", Type = "ThingKind", EnumValue = 1 },\n\t\t\t\t{ Name = "Huge", Type = "ThingKind", '
                    'EnumValue = 2 },'))

old_entries = apidoc.doc_entries(DOC_OLD)
check("doc keys", sorted(old_entries), ["C_Thing.GetThing", "C_Thing.OldThing", "Enum.ThingKind",
                                        "event:THING_UPDATE", "struct:ThingInfo"])
check("function signature", old_entries["C_Thing.GetThing"],
      "C_Thing.GetThing(thingID: number, verbose: bool? = false) -> info: ThingInfo? "
      "[SecretArguments=AllowedWhenUntainted]")
check("event signature", old_entries["event:THING_UPDATE"], "THING_UPDATE(thingID: number)")
check("enum signature", old_entries["Enum.ThingKind"].split(" [")[0], "Enum.ThingKind {Small=0, Big=1}")
check("negative default", old_entries["struct:ThingInfo"], "ThingInfo {name: cstring, size: number = -1}")
check("global function without namespace",
      sorted(apidoc.doc_entries('local T = { Name = "U", Type = "System", Functions = { '
                                '{ Name = "UnitThing", Type = "Function" } } };')),
      ["UnitThing"])
api = F.diff_entries(old_entries, apidoc.doc_entries(DOC_NEW))
check("api added", api["added"], ["C_Thing.NewThing"])
check("api removed", api["removed"], ["C_Thing.OldThing"])
check("api changed", api["changed"], ["C_Thing.GetThing", "Enum.ThingKind"])

check("lua strings and escapes", apidoc.parse_tables('x = { "a\\"b", \'c\\n\', [[long]], 0x10, 1.5, -2, '
                                                     'Enum.Foo.Bar, true, nil }'),
      [['a"b', "c\n", "long", 16, 1.5, -2, "Enum.Foo.Bar", True, None]])
check("lua keyed and mixed", apidoc.parse_tables('local t = { a = 1, ["b"] = { 2, 3 }; 4 }'),
      [{"a": 1, "b": [2, 3], 1: 4}])
check("lua comments", apidoc.parse_tables('-- x = { 1 }\n--[[ y = { 2 } ]]\nz = { 3 } -- { 4 }'), [[3]])
try:
    apidoc.parse_tables("t = { 1, 2")
    check("unclosed table raises", "no error", "LuaSyntaxError")
except apidoc.LuaSyntaxError:
    check("unclosed table raises", "LuaSyntaxError", "LuaSyntaxError")

# ----------------------------------------------------------------------
# UI code
# ----------------------------------------------------------------------
CODE_OLD = '''
FooMixin = {};
FOO_MAX = 3;
local helper = 1

function FooMixin:OnLoad()
	self:Show();
end

function FooFrame_Update(self)
	if self then
		return 1;
	end
end

function Foo_Gone()
end
'''
CODE_NEW = CODE_OLD.replace("return 1;", "return 2;").replace("function Foo_Gone()\nend\n",
                                                               "function Foo_New()\nend\n")
g_old, f_old = apidoc.code_entries("a.lua", CODE_OLD)
g_new, f_new = apidoc.code_entries("a.lua", CODE_NEW)
check("lua globals", sorted(g_old), ["FOO_MAX", "FooFrame_Update", "FooMixin", "Foo_Gone"])
check("lua functions", sorted(f_old), ["FooFrame_Update", "FooMixin.OnLoad", "Foo_Gone"])
check("body changed", [k for k in f_new if k in f_old and f_new[k] != f_old[k]], ["FooFrame_Update"])
check("body same", f_new["FooMixin.OnLoad"] == f_old["FooMixin.OnLoad"], True)
check("xml names", sorted(apidoc.code_entries("b.xml", '<Frame name="FooFrame" parent="UIParent">'
                                                       '<Button name="$parentClose"/></Frame>')[0]),
      ["FooFrame"])

# How Blizzard ends functions: "end;", "end)", a comment after "end", and
# comments between functions. A body must never run on into the next
# function (that one would be lost, and a hook on it never flagged).
ENDS = """-- file header
function A()
	if x then return end
	return 1
end;
-- a comment between
function QuestInfo_Display()
	QuestInfo_Show();
end
function One() return 1 end
function Two(x)
	return x
end -- trailing
function NoEnd()
	local y = 1
function Next()
	return 2
end
"""
g_ends, f_ends = apidoc.code_entries("e.lua", ENDS)
check("ends: every function found", sorted(f_ends), ["A", "Next", "NoEnd", "One", "QuestInfo_Display", "Two"])
check("ends: globals", sorted(g_ends), ["A", "Next", "NoEnd", "One", "QuestInfo_Display", "Two"])
check("ends: a comment between functions changes nothing",
      apidoc.code_entries("e.lua", ENDS.replace("a comment between", "another comment"))[1], f_ends)
check("ends: a changed body after \"end;\" is seen",
      apidoc.code_entries("e.lua", ENDS.replace("QuestInfo_Show", "QuestInfo_Hide"))[1]["QuestInfo_Display"]
      != f_ends["QuestInfo_Display"], True)
check("ends: a removed function after \"end;\" is seen",
      "QuestInfo_Display" in apidoc.code_entries("e.lua", ENDS.replace("function QuestInfo_Display()", "local function Q()"))[1],
      False)

# Values with operators (real: CurrencyConstants, PetConstants, GamePadUI).
check("lua expressions", apidoc.parse_tables(
    'X = { A = Enum.C.A + Enum.C.B, B = M - N + 1, C = 2 * 60, D = -5, E = (1 + 2) * 3, F = -X.Y, G = 1 }'),
    [{"A": "Enum.C.A + Enum.C.B", "B": "M - N + 1", "C": "2 * 60", "D": -5, "E": "(1 + 2) * 3", "F": "-X.Y",
      "G": 1}])

# Widgets share method names (SetFont on a FontString and an EditBox): each
# keeps its own key. Constants keep their value.
WIDGETS = """
local SimpleFontStringAPI = { Name = "SimpleFontStringAPI", Type = "ScriptObject",
	Functions = { { Name = "SetFont", Type = "Function", Arguments = { { Name = "size", Type = "number" } } } } };
local SimpleEditBoxAPI = { Name = "SimpleEditBoxAPI", Type = "ScriptObject",
	Functions = { { Name = "SetFont", Type = "Function", Arguments = { { Name = "path", Type = "string" } } } } };
local Consts = { Name = "C", Type = "System", Tables = { { Name = "CurrencyConsts", Type = "Constants", Values = {
	{ Name = "MAX", Type = "number", Value = 10 } } } } };
"""
widgets = apidoc.doc_entries(WIDGETS)
check("widget keys", sorted(widgets), ["Constants:CurrencyConsts", "widget:SimpleEditBoxAPI:SetFont",
                                       "widget:SimpleFontStringAPI:SetFont"])
check("widget signature", widgets["widget:SimpleFontStringAPI:SetFont"], "SimpleFontStringAPI:SetFont(size: number)")
check("constant value", widgets["Constants:CurrencyConsts"], "Constants CurrencyConsts {MAX: number = 10}")
check("constant value changed", apidoc.doc_entries(WIDGETS.replace("Value = 10", "Value = 20"))
      ["Constants:CurrencyConsts"] != widgets["Constants:CurrencyConsts"], True)
widget_uses = refs.Uses()
widget_uses.methods["SetFont"] = ["a.lua"]
widget_uses.constants["CurrencyConsts"] = ["b.lua"]
check("widget used through :SetFont(", F.api_users("widget:SimpleEditBoxAPI:SetFont", widget_uses), ["a.lua"])
check("widget name", F.api_name("widget:SimpleEditBoxAPI:SetFont"), "SimpleEditBoxAPI:SetFont (Widget)")
check("constants used", F.api_users("Constants:CurrencyConsts", widget_uses), ["b.lua"])

# ----------------------------------------------------------------------
# wago.tools answers
# ----------------------------------------------------------------------
check("build number", wago.build_number("1.60.1.71139"), 71139)
check("build number junk", wago.build_number("dev"), None)
check("build key order", sorted(["1.60.1.9999", "1.60.1.71139", "1.61.0.100"], key=wago.build_key),
      ["1.60.1.9999", "1.60.1.71139", "1.61.0.100"])
check("csv", wago.parse_csv(b'ID,Name_lang\n1,"A, b"\n2,"two\nlines"\n'),
      (["ID", "Name_lang"], [["1", "A, b"], ["2", "two\nlines"]]))
check("csv error answer", wago.parse_csv(b'{"errors":"Table not found."}'), None)


def page(props):
    return ('<div id="app" data-page="%s"></div>' % json.dumps({"props": props}).replace("&", "&amp;")
            .replace('"', "&quot;")).encode("utf-8")


class Opener:
    """Answers wago.tools URLs from a dict: path -> (status, bytes)."""

    def __init__(self, answers):
        self.answers = answers
        self.calls = []

    def __call__(self, url):
        path = url[len(wago.BASE):]
        self.calls.append(path)
        for prefix, answer in self.answers.items():
            if path.startswith(prefix):
                if isinstance(answer, Exception):
                    raise answer
                return answer
        return 404, b""


wago.PAUSE = 0
builds_json = json.dumps({"wowf": [
    {"version": "1.60.1.71139", "created_at": "2026-11-25 19:13:07"},
    {"version": "1.60.1.71091", "created_at": "2026-11-24 15:21:07"},
    {"version": "1.60.1.71091", "created_at": "2026-11-24 15:21:07"},
], "wow": [{"version": "12.0.0.1", "created_at": ""}]}).encode()


def diff_page(n, last, rows):
    return 200, page({"counts": {"added": 0, "removed": 0, "changed": 3},
                      "items": {"current_page": n, "last_page": last, "data": rows}})


client = wago.Client(opener=Opener({
    "/api/builds": (200, builds_json),
    "/builds-diff?from=a&to=b&page=1": diff_page(1, 2, [
        {"Action": "modified", "FDID": 1, "Filename": "DBFilesClient/ItemSparse.db2", "Type": "db2"}]),
    "/builds-diff?from=a&to=b&page=2": diff_page(2, 2, [
        {"Action": "added", "FDID": 2, "Filename": "Interface/AddOns/X/x.lua", "Type": "lua"}]),
    "/builds-diff?from=a&to=huge&page=1": diff_page(1, 9000, []),
}))
check("builds: product only, oldest first, once each", [b["version"] for b in client.builds()],
      ["1.60.1.71091", "1.60.1.71139"])
d = client.build_diff("a", "b")
check("build diff pages", [(f["action"], f["path"]) for f in d["files"]],
      [("modified", "dbfilesclient/itemsparse.db2"), ("added", "interface/addons/x/x.lua")])
check("build diff complete", d["complete"], True)
check("huge build diff", client.build_diff("a", "huge"), {"counts": {"added": 0, "removed": 0, "changed": 3},
                                                          "complete": False, "files": []})

import io  # noqa: E402
import urllib.error  # noqa: E402


def http_error(code, body):
    return urllib.error.HTTPError("u", code, "bad", {}, io.BytesIO(body))


missing = wago.Client(opener=Opener({"/db2/Nope/csv": http_error(400, b'{"errors":"Table not found."}')}))
check("table not found", missing.table("Nope", "1.60.1.1"), None)
# A 400 with anything else (wago's HTML page for a build whose tables it hasn't
# exported yet) is an error: as "no table", every row would look removed.
not_yet = wago.Client(opener=Opener({"/db2/ItemSparse/csv": http_error(400, b"<!DOCTYPE html><html>")}))
try:
    not_yet.table("ItemSparse", "1.60.1.99999")
    check("400 page raises", "no error", "WagoError")
except wago.WagoError:
    check("400 page raises", "WagoError", "WagoError")
try:
    wago.parse_csv(b"<!DOCTYPE html><html>")
    check("HTML instead of a table raises", "no error", "WagoError")
except wago.WagoError:
    check("HTML instead of a table raises", "WagoError", "WagoError")
broken = wago.Client(opener=Opener({"/api/builds": urllib.error.HTTPError("u", 403, "no", {}, None)}))
try:
    broken.builds()
    check("403 raises", "no error", "WagoError")
except wago.WagoError:
    check("403 raises", "WagoError", "WagoError")

cache = tempfile.mkdtemp()
try:
    opener = Opener({"/db2/T/csv": (200, b"ID,X\n1,a\n")})
    cached = wago.Client(cache=cache, opener=opener)
    cached.table("T", "1.60.1.1")
    cached.table("T", "1.60.1.1")
    check("cache: one download", len(opener.calls), 1)
finally:
    shutil.rmtree(cache)

# ----------------------------------------------------------------------
# Table diff
# ----------------------------------------------------------------------
t = F.diff_table(["ID", "Name", "Bonding"], [["1", "Sword", "0"], ["2", "Shield", "0"], ["3", "Gone", "0"]],
                 ["ID", "Bonding", "Name", "New"], [["1", "1", "Sword", "x"], ["2", "0", "Shield", ""],
                                                    ["10", "0", "Axe", ""]])
check("table added", t["added"], ["10"])
check("table removed", t["removed"], ["3"])
check("table changed by column name", t["changed"], {"1": [("Bonding", "0", "1")]})
check("table columns", (t["columns_added"], t["columns_removed"]), (["New"], []))
check("table without key", F.diff_table(["X"], [], ["X"], []), None)
g = F.diff_table(["ID", "BaseTag", "TagText_lang"], [["7", "OKAY", "Okay"]],
                 ["ID", "BaseTag", "TagText_lang"], [["9", "OKAY", "OK"]], key="BaseTag")
check("table by other key", (g["added"], g["removed"], g["changed"]),
      ([], [], {"OKAY": [("ID", "7", "9"), ("TagText_lang", "Okay", "OK")]}))
check("id order", F.diff_table(["ID"], [], ["ID"], [["10"], ["9"], ["x"]])["added"], ["9", "10", "x"])

check("snippets short", F.snippets("abc", "abd"), ("abc", "abd"))
a, b = F.snippets("Creates a storm. Lasts $d sec. " * 3, "Creates a storm. Lasts ${$d} sec. " * 3, 30)
ok("snippets show the difference", "$d" in a and "${$d}" in b and a.startswith("…"))

# ----------------------------------------------------------------------
# References: data and code
# ----------------------------------------------------------------------
check("lua block", refs.lua_block('t = {\n\titems = {\n\t\t[1] = "}{",\n\t\t[2] = { 3 },\n\t},\n'
                                  '\tquests = { [4] = 1 },\n}', "items").count("["), 2)
check("read keys in a block", refs.read_ids('x = { items = { [5] = 1 }, quests = { [6] = 2 } }', "keys:quests"),
      {"6"})
check("read list", refs.read_ids('[1] = { quests = { 7, 8 } }, [2] = { quests = { 9 } }', "list:quests"),
      {"7", "8", "9"})
check("read regex", refs.read_ids('{ 2586, "A", nil, "X" },', r"\{\s*(\d+)\s*,\s*\""), {"2586"})
hooks = {"QuestInfo_Display": ["a.lua"], "WorldMapFrame.OnShow": ["b.lua"], "GameTooltip.SetUnit": ["c.lua"]}
check("hook exact", refs.hook_matches(hooks, "QuestInfo_Display"), ["QuestInfo_Display"])
check("hook through mixin", refs.hook_matches(hooks, "WorldMapMixin.OnShow"), ["WorldMapFrame.OnShow"])
check("hook other mixin", refs.hook_matches(hooks, "QuestMapMixin.OnShow"), [])
check("hook other method", refs.hook_matches(hooks, "WorldMapMixin.OnHide"), [])

# Reads of a Blizzard name that luacheck does not see, so tools/ci/globals.lua does not list it: _G.Name too
# (1.60.2 renamed BLACK_LISTED_MESSAGE_TYPES, which the code reads that way, and the report said nothing).
reads = tempfile.mkdtemp()
os.makedirs(os.path.join(reads, "EldoUI"))
with open(os.path.join(reads, "EldoUI", "A.lua"), "w", encoding="utf-8") as fh:
    fh.write('local a = _G.LIST_A\nlocal b = _G["ListB"]\nlocal c = rawget(_G, "ListC")\nlocal d = MY_G.ListD\n')
try:
    uses = refs.code_uses(reads)
finally:
    shutil.rmtree(reads)
check("reads of _G, all three ways", sorted(uses.globals), ["LIST_A", "ListB", "ListC"])
check("a removed name read as _G.Name is reported",
      F.interface_ours({"removed": [], "changed": []}, {"globals_removed": ["LIST_A", "ListD"], "functions_removed": [],
                                                       "functions_changed": []}, uses),
      [("weg", "Blizzard-Name `LIST_A` ist weg", ["EldoUI/A.lua"])])

# The real repository: the data files are where refs.DATA expects them.
ROOT = os.path.dirname(os.path.dirname(HERE))
real = refs.data_ids(ROOT)
ok("real data: items", len(real["items"]) > 10000)
ok("real data: quests", len(real["quests"]) > 3000)
ok("real data: factions", len(real["factions"]) > 5)
ok("real data: dungeon bosses", len(real["encounters"]) > 100)
for kind, sources in refs.DATA.items():
    for pattern, _how in sources:
        ok("data file exists: " + pattern, refs._expand(ROOT, pattern)
           and all(os.path.exists(os.path.join(ROOT, rel)) for rel in refs._expand(ROOT, pattern)))
ok("real data build", F.known_floor(refs.data_builds(ROOT)) >= 71139)
ok("real data: a recipe spell of Forever.lua is ours", "EldoUI/Data/Forever.lua" in real["spells"].get("1270633", []))
ok("real data: a reagent of a recipe is no spell of Forever.lua",
   "EldoUI/Data/Forever.lua" not in real["spells"].get("10284", []))
# Talent Planner: [104760] = {16120, 1} is Call of Thunder (spell), not node 104760 or rank 1.
TALENTS = "EldoUI/Modules/Talents/Calc/ForeverData.lua"
ok("real data: a talent's spell is ours", TALENTS in real["spells"].get("16120", []))
ok("real data: a talent node is no spell", TALENTS not in real["spells"].get("104760", []))
ok("real data: every talent node gives one spell",
   sum(TALENTS in files for files in real["spells"].values()) > 400)
check("read talent nodes", refs.read_ids("\t[1100] = {\n\t\t[104760] = {16120, 1}, [104741] = {408498, 5},\n\t},",
                                         r"=\s*\{(\d+),\s*\d+\}"), {"16120", "408498"})
ok("real data: a combat simulation ability is ours", "EldoUI_LootSim/Data.lua" in real["spells"].get("403", []))

# SpellReagents: rows matched by SpellID, ours when Forever.lua has the recipe.
crafts = tempfile.mkdtemp()
os.makedirs(os.path.join(crafts, "EldoUI", "Data"))
with open(os.path.join(crafts, "EldoUI", "Data", "Forever.lua"), "w", encoding="utf-8") as fh:
    fh.write('E.foreverData = {\n\tcrafts = {\n\t\t[500] = {acquire="recipe",reagents={[600]=2,[700]=1},'
             'result=800},\n\t},\n\ttaxiNodes = {\n\t\t[2] = {map=0},\n\t},\n}\n')
reagents = wago.Client(opener=Opener({
    "/db2/SpellReagents/csv?build=1.60.1.200": (200, b"ID,SpellID,Reagent_0,Reagent_1,ReagentCount_0\n"
                                                     b"9,500,600,700,2\n10,501,1,0,1\n"),
    "/db2/SpellReagents/csv?build=1.60.1.300": (200, b"ID,SpellID,Reagent_0,Reagent_1,ReagentCount_0\n"
                                                     b"9,500,600,900,1\n10,501,1,0,2\n"),
    "/db2/SpellName/csv?build=1.60.1.200": (200, b"ID,Name_lang\n500,Stew\n501,Other\n"),
    "/db2/SpellName/csv?build=1.60.1.300": (200, b"ID,Name_lang\n500,Stew\n501,Other\n"),
}))
try:
    found, _problems = F.compare_tables(reagents, "1.60.1.200", "1.60.1.300", {"spellreagents"},
                                        refs.data_ids(crafts), None)
finally:
    shutil.rmtree(crafts)
check("reagents: changed by SpellID", sorted(found[0]["changed"]), ["500", "501"])
check("reagents: only the recipe in Forever.lua is ours", list(found[0]["ours"]), ["500"])
check("reagents: named by the spell", found[0]["labels"].get("500"), "Stew")

# SpellEffect: rows matched by their own ID, ours through SpellID when the Talent Planner names the spell
# (1.60.1.71346 changed Lone Wolf from 20 to 15 % in SpellEffect only; its description reads $s2%).
talents = tempfile.mkdtemp()
os.makedirs(os.path.join(talents, "EldoUI", "Modules", "Talents", "Calc"))
with open(os.path.join(talents, "EldoUI", "Modules", "Talents", "Calc", "ForeverData.lua"), "w", encoding="utf-8") as fh:
    fh.write('E.Talents.Calc.ForeverNodes = {\n\t[1091] = {\n\t\t[105007] = {415370, 1},\n\t},\n}\n')
# A trainer list names spell 999 too, but holds no values: its effect rows are not ours.
os.makedirs(os.path.join(talents, "EldoUI", "Data", "Training"))
with open(os.path.join(talents, "EldoUI", "Data", "Training", "Hunter.lua"), "w", encoding="utf-8") as fh:
    fh.write('spells = { [10] = { { id = 999, cost = 100 } } }\n')
effects = wago.Client(opener=Opener({
    "/db2/SpellEffect/csv?build=1.60.1.200": (200, b"ID,EffectIndex,EffectBasePointsF,SpellID\n"
                                                   b"1085262,0,20,415370\n1242020,1,20,415370\n77,0,5,999\n"),
    "/db2/SpellEffect/csv?build=1.60.1.300": (200, b"ID,EffectIndex,EffectBasePointsF,SpellID\n"
                                                   b"1085262,0,15,415370\n1242020,1,15,415370\n77,0,6,999\n"
                                                   b"78,1,3,999\n"),
    "/db2/SpellName/csv?build=1.60.1.200": (200, b"ID,Name_lang\n415370,Lone Wolf\n999,Other\n"),
    "/db2/SpellName/csv?build=1.60.1.300": (200, b"ID,Name_lang\n415370,Lone Wolf\n999,Other\n"),
}))
try:
    talent_ids = refs.data_ids(talents)
    found, _problems = F.compare_tables(effects, "1.60.1.200", "1.60.1.300", {"spelleffect"}, talent_ids, None)
finally:
    shutil.rmtree(talents)
check("effects: changed by row", sorted(found[0]["changed"]), ["1085262", "1242020", "77"])
check("effects: a new effect row", found[0]["added"], ["78"])
check("effects: the trainer list names spell 999", talent_ids["spells"].get("999"), ["EldoUI/Data/Training/Hunter.lua"])
check("effects: ours through the talent's spell, not the trainer list", sorted(found[0]["ours"]), ["1085262", "1242020"])
check("effects: ours names the talent file", found[0]["ours"].get("1242020"), ["EldoUI/Modules/Talents/Calc/ForeverData.lua"])
check("effects: named by the spell and its ID", found[0]["labels"].get("1242020"), "Lone Wolf (415370)")
check("effects: other spells named too", found[0]["labels"].get("78"), "Other (999)")
check("effects: the value change", found[0]["changed"]["1242020"], [("EffectBasePointsF", "20", "15")])

# ----------------------------------------------------------------------
# Which builds
# ----------------------------------------------------------------------
B = [{"version": "1.60.1.%d" % n, "created": ""} for n in (100, 200, 300, 400, 500, 600)]
check("plan: nothing after the data's build", F.plan(B, set(), 600), [])
check("plan: after the data's build", F.plan(B, set(), 400), [("1.60.1.400", "1.60.1.500"),
                                                              ("1.60.1.500", "1.60.1.600")])
check("plan: after the last report", F.plan(B, {"1.60.1.500"}, 100), [("1.60.1.500", "1.60.1.600")])
check("plan: newer data does not hide builds after the last report", F.plan(B, {"1.60.1.200"}, 500),
      [("1.60.1.200", "1.60.1.300"), ("1.60.1.300", "1.60.1.400"), ("1.60.1.400", "1.60.1.500")])
check("plan: oldest first, a few per run", F.plan(B, set(), 0, limit=2),
      [("1.60.1.100", "1.60.1.200"), ("1.60.1.200", "1.60.1.300")])

# ----------------------------------------------------------------------
# A whole build pair against a stand-in addon
# ----------------------------------------------------------------------
addon = tempfile.mkdtemp()


def write(rel, text):
    path = os.path.join(addon, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as fh:
        fh.write(text)


write("EldoUI/Data/ItemOverlay.lua", '-- Generated from the WoW: Forever client tables, build 1.60.1.200.\n'
      'E.ItemOverlay = {\n\tbuild = "1.60.1.200",\n\titems = {\n\t\t[100] = "Sword|2",\n\t},\n}\n')
write("EldoUI/Modules/Things.lua", 'local t = C_Thing.GetThing(1)\n'
      'f:RegisterEvent("THING_UPDATE")\n'
      'hooksecurefunc("FooFrame_Update", function() end)\n'
      'hooksecurefunc(FooFrame, "OnLoad", function() end)\n'
      'local x = Foo_Gone\n'
      'if FooFrame then print(OKAY) end\n'
      'for _, name in ipairs({ "FooLoop_Update" }) do hooksecurefunc(name, print) end\n')
write("tools/ci/globals.lua", 'return {\n\t"FooFrame",\n\t"Foo_Gone",\n\t"OKAY",\n}\n')

SPARSE_OLD = b'ID,Display_lang,Bonding\n100,"Sword",0\n101,"Mace",0\n'
SPARSE_NEW = b'ID,Display_lang,Bonding\n100,"Sword",1\n101,"Mace @someone",0\n102,"New `thing`",0\n'
DOCS = "interface/addons/blizzard_apidocumentationgenerated/thingdocumentation.lua"
fake = wago.Client(opener=Opener({
    "/builds-diff?from=1.60.1.200&to=1.60.1.300&page=1": diff_page(1, 1, [
        {"Action": "modified", "FDID": 11, "Filename": "DBFilesClient/ItemSparse.db2", "Type": "db2"},
        {"Action": "modified", "FDID": 12, "Filename": "DBFilesClient/SoundKit.db2", "Type": "db2"},
        {"Action": "modified", "FDID": 13, "Filename": DOCS, "Type": "lua"},
        {"Action": "modified", "FDID": 14, "Filename": "Interface/AddOns/Blizzard_Foo/Foo.lua", "Type": "lua"},
        {"Action": "modified", "FDID": 15, "Filename": "Wow.exe", "Type": "exe"},
        {"Action": "modified", "FDID": 16, "Filename": "Interface/AddOns/Blizzard_Foo/Loop.lua", "Type": "lua"},
        {"Action": "modified", "FDID": 17, "Filename": DOCS.replace("thing", "broken"), "Type": "lua"},
    ]),
    "/db2/ItemSparse/csv?build=1.60.1.200": (200, SPARSE_OLD),
    "/db2/ItemSparse/csv?build=1.60.1.300": (200, SPARSE_NEW),
    "/api/casc/13?version=1.60.1.200": (200, DOC_OLD.encode()),
    "/api/casc/13?version=1.60.1.300": (200, DOC_NEW.encode()),
    "/api/casc/14?version=1.60.1.200": (200, CODE_OLD.encode()),
    "/api/casc/14?version=1.60.1.300": (200, CODE_NEW.replace("self:Show()", "self:Hide()").encode()),
    "/api/casc/16?version=1.60.1.200": (200, b"function FooLoop_Update()\n\treturn 1\nend;\n"),
    "/api/casc/16?version=1.60.1.300": (200, b"function FooLoop_Update()\n\treturn 2\nend;\n"),
    # The new side can't be read: its entries must not all count as removed.
    "/api/casc/17?version=1.60.1.200": (200, DOC_OLD.replace("C_Thing", "C_Broken").encode()),
    "/api/casc/17?version=1.60.1.300": (200, DOC_OLD.replace("C_Thing", "C_Broken").replace("= false", "= = ").encode()),
}))
try:
    report = F.compare(fake, "1.60.1.200", "1.60.1.300", root=addon)
finally:
    shutil.rmtree(addon)
check("report: the unreadable file named", [p.split(":")[0] for p in report["problems"]],
      [DOCS.replace("thing", "broken")])
check("report: nothing of the unreadable file counts as removed",
      [k for k in report["interface"]["api"]["removed"] if "Broken" in k], [])
sparse = report["tables"][0]
check("report: table", (sparse["name"], sparse["added"], list(sparse["changed"])), ("ItemSparse", ["102"], ["100", "101"]))
check("report: our rows", list(sparse["ours"]), ["100"])
check("report: other tables", report["other_tables"], ["soundkit"])
kinds = sorted((s, text.split("`")[1]) for s, text, _files in report["interface"]["ours"])
check("report: what concerns conUI", kinds, [
    ("anders", "C_Thing.GetThing"),
    ("anders", "FooFrame_Update"),
    ("anders", "FooLoop_Update"),
    ("anders", "FooMixin.OnLoad"),
    ("weg", "Foo_Gone"),
])
ok("report: changed hook in the files", any("Things.lua" in files[0] for _s, _t, files in report["interface"]["ours"]))
title, body = F.render(report)
check("title", title, "Forever-Build 1.60.1.300: betrifft conUI: 5 Stellen im Code, Daten")
ok("body: names from the game in code spans", "`101` `Mace @​someone`" in body)
ok("body marker", "<!-- forever-watch:1.60.1.300 -->" in body)
ok("body: no mention", "@someone" not in body and "@​someone" in body)
ok("body: no backtick from the game", "`thing`" not in body)
ok("body: red first", body.index("🔴") < body.index("🟡") < body.index("🔵"))
ok("body: other files", "1 × exe" in body)
# ItemSparse changed, so the generators ran against the new build; the
# stand-in has no Faction table (tools/forever/test_generate.py has the rest).
check("report: generators ran", report["generated"],
      {"files": [], "warnings": [], "error": "MissingTable: Faction: no such table in build 1.60.1.300"})
ok("body: a generator that fails", "- 🔵 `tools/forever/generate.py` scheitert an diesem Build: "
   "`MissingTable: Faction: no such table in build 1.60.1.300`\n" in body)
ok("body: no rebuild hint on a table's rows", "neu erzeugen" not in body)

# A table wago.tools can't deliver stops the run: an issue without it would
# mark the build reported and the table would never be read again.
stopped = wago.Client(opener=Opener({
    "/builds-diff?from=1.60.1.200&to=1.60.1.300&page=1": diff_page(1, 1, [
        {"Action": "modified", "FDID": 11, "Filename": "DBFilesClient/ItemSparse.db2", "Type": "db2"}]),
    "/db2/ItemSparse/csv": http_error(403, b"no"),
}))
try:
    F.compare(stopped, "1.60.1.200", "1.60.1.300", root=ROOT)
    check("a table that fails stops the run", "no error", "WagoError")
except wago.WagoError:
    check("a table that fails stops the run", "WagoError", "WagoError")

quiet = dict(report, tables=[], interface=dict(report["interface"], ours=[]), generated=None)
check("quiet title", F.render(quiet)[0], "Forever-Build 1.60.1.300: nichts betrifft conUI direkt")
big = dict(report, tables=[dict(sparse, changed={str(i): [("Bonding", "0", "1" * 50)] for i in range(5000)},
                                ours={})])
ok("long report fits an issue", len(F.render(big)[1]) < 65536)
huge = dict(report, complete=False, interface_files=[])
ok("huge build note", "zu viele Dateien" in F.render(huge)[1])

# ----------------------------------------------------------------------
# A whole run with --issues against a stand-in for wago.tools and GitHub
# ----------------------------------------------------------------------
import contextlib  # noqa: E402
import http.server  # noqa: E402
import io  # noqa: E402
import threading  # noqa: E402

sys.path.insert(0, os.path.join(ROOT, "tools", "ci"))
import watch_versions as W  # noqa: E402

RUN_BUILDS = json.dumps({"wowf": [{"version": "1.60.1.%d" % n, "created_at": "2027-01-0%d 10:00:00" % (n - 89999)}
                                  for n in (90000, 90001, 90002)]}).encode()


class Stand(http.server.BaseHTTPRequestHandler):
    issues_status = 200
    filed = []

    def log_message(self, *_):
        pass

    def answer(self, status, data):
        data = data if isinstance(data, bytes) else json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        if self.path == "/api/builds":
            return self.answer(200, RUN_BUILDS)
        if self.path.startswith("/builds-diff?from=1.60.1.90001&to=1.60.1.90002"):
            return self.answer(200, page({"counts": {"added": 0, "removed": 0, "changed": 1}, "items": {
                "last_page": 1, "data": [{"Action": "modified", "FDID": 1, "Filename": "DBFilesClient/Faction.db2",
                                          "Type": "db2"}]}}))
        if self.path.startswith("/db2/Faction/csv?build=1.60.1.90001"):
            return self.answer(200, b"ID,Name_lang\n2586,Old name\n")
        if self.path.startswith("/db2/Faction/csv?build=1.60.1.90002"):
            return self.answer(200, b"ID,Name_lang\n2586,New name\n")
        if self.path.startswith("/repos/me/fork/issues?"):
            if Stand.issues_status != 200:
                return self.answer(Stand.issues_status, {"message": "Issues are disabled"})
            return self.answer(200, [{"body": "x\n<!-- forever-watch:1.60.1.90001 -->"}])
        self.answer(404, {})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        if self.path == "/repos/me/fork/labels":
            return self.answer(422, {"message": "already_exists"})
        if self.path == "/repos/me/fork/issues":
            Stand.filed.append(body)
            return self.answer(201, {"html_url": "https://example.invalid/issues/%d" % len(Stand.filed)})
        self.answer(404, {})


os.environ["no_proxy"] = os.environ["NO_PROXY"] = "127.0.0.1,localhost"
server = http.server.HTTPServer(("127.0.0.1", 0), Stand)
threading.Thread(target=server.serve_forever, daemon=True).start()
base = "http://127.0.0.1:%d" % server.server_port
wago.BASE = W.API = base
os.environ.update({"GITHUB_TOKEN": "test-token", "GITHUB_REPOSITORY": "me/fork"})
os.environ.pop("GITHUB_STEP_SUMMARY", None)


def run():
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        code = F.main(["--issues"])
    return code, out.getvalue()


code, out = run()
check("run: exit code", code, 0)
check("run: only the build after the last report", [i["title"] for i in Stand.filed],
      ["Forever-Build 1.60.1.90002: betrifft conUIs Daten"])
check("run: label", Stand.filed[0]["labels"] if Stand.filed else None, [F.LABEL])
ok("run: the faction change", Stand.filed and "`Old name` → `New name` ← unsere Daten" in Stand.filed[0]["body"])

Stand.filed.clear()
Stand.issues_status = 410
code, out = run()
check("issues off: run fails", code, 1)
check("issues off: says why", "issues are turned off for me/fork" in out, True)
check("issues off: nothing filed", Stand.filed, [])
server.shutdown()

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
