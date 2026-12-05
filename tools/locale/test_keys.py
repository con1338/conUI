#!/usr/bin/env python3
"""Tests of the key list from the code (tools/locale/keys.py) and of the
German pack against it (tools/locale/deDE.py). Needs lua5.1 (the language files are read
the way the game reads them).

  python3 tools/locale/test_keys.py
"""
import os
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
sys.dont_write_bytecode = True
import deDE  # noqa: E402
import keys as K  # noqa: E402

failures = 0
count = 0


def check(name, got, want):
    global failures, count
    count += 1
    if got != want:
        failures += 1
        print("FAIL %s\n  got:  %r\n  want: %r" % (name, got, want))


def found(text):
    return sorted((k, p, r) for k, p, r in K.scan_text(text))


# Each rule of EldoUI/Core/Locale.lua
check("L", found('print(L["Using profile %s."])'), [("Using profile %s.", False, "L")])
check("L single quotes", found("help = L['Required level. \"r:32\" means level 32.']"),
      [('Required level. "r:32" means level 32.', False, "L")])
check("escapes", found(r'L["Say \"hi\"\226\128\147now"]'), [('Say "hi"–now', False, "L")])
check("Key", found('local S = { { "name", Key("Name") }, E.Key("Level") }'),
      [("Level", False, "Key"), ("Name", False, "Key")])
check("other tables' Key methods are no texts", found('local mine = J:Key("player") M.Key("x") obj.Key("y")'), [])
check("Translate", found('E:Translate("Shown later")'), [("Shown later", False, "Translate")])
check("fields", found('{ type = "toggle", key = "x", label = "Show the clock", desc = "A clock.", title = "Clock" }'),
      [("A clock.", False, "field"), ("Clock", False, "field"), ("Show the clock", False, "field")])
check("plural: the second text, as a plural", found('E:Plural(#list, "%d item", "%d items"):format(#list)'),
      [("%d items", True, "Plural")])
check("plural with a call inside", found('E:Plural(math.floor(n / 60), "%d minute", "%d minutes")'),
      [("%d minutes", True, "Plural")])
check("command help", found('E:AddCommand("nemesis", "open the Nemesis history", function() end)'),
      [("open the Nemesis history", False, "AddCommand")])
check("config page title", found('self:RegisterConfigPage("windows", "Move windows", options)'),
      [("Move windows", False, "ConfigPage")])
check("select values", found('{ type = "select", values = { off = "Exact words only", [""] = "(none)",\n'
                             '  normal = "Close matches" } }'),
      [("(none)", False, "values"), ("Close matches", False, "values"), ("Exact words only", False, "values")])
check("select values through a local table",
      found('local MODES = { blizzard = "Blizzard\'s", hide = "Hidden" }\nAdd({ values = MODES })'),
      [("Blizzard's", False, "values"), ("Hidden", False, "values")])
check("select values: names are not texts", found('values = { a = "ToggleTimeManager", b = "Interface\\\\Icons\\\\X" }'),
      [])
check("no-L line", found('mail = { text = "Self-Found is on." }, -- no-L (translated where shown)\n'
                         'E:Print("debug") -- no-L'),
      [("Self-Found is on.", False, "no-L")])

check("text", (K.is_text("Hello"), K.is_text("%d"), K.is_text("")), (True, False, False))
check("formats", [K.is_format(t) for t in ("%d h", "(%d)", "10 x 10", "1h", "!", "12", "...")],
      [True, True, True, True, False, False, False])
check("names", [K.looks_like_name(t) for t in ("ToggleTimeManager", "statusText", "QUEST_LOG", "Deutsch", "Hidden (x)")],
      [True, True, True, False, False])
check("braces skip strings and comments", K.braces('{ a = "}", -- }\n b = { 1 } } tail', 0),
      '{ a = "}", -- }\n b = { 1 } }')

check("section: core", K.section_of(["EldoUI/Core/Options.lua"]), "Core")
check("section: A-L", K.section_of(["EldoUI/Modules/Bags/Core.lua"]), "ModulesAL")
check("section: M-Z", K.section_of(["EldoUI/Modules/Minimap.lua"]), "ModulesMZ")
check("section: Loot Guide wins", K.section_of(["EldoUI/Modules/Bags/Core.lua", "EldoUI/Modules/LootGuide/Ui.lua"]),
      "LootGuide")
check("section: Loot Sim", K.section_of(["EldoUI_LootSim/Jobs.lua"]), "LootGuide")

check("plural with calls two deep", found('E:Plural(math.floor(Seconds() / 60), "%d minute", "%d minutes")'),
      [("%d minutes", True, "Plural")])
check("option fields", found('{ zeroText = "No limit", emptyText = "Nothing yet.", tip = "Point at it.", unit = "px" }'),
      [("No limit", False, "field"), ("Nothing yet.", False, "field"), ("Point at it.", False, "field"),
       ("px", False, "field")])
check("no option fields: a unit token, a one-word tip, an assignment",
      found('{ unit = "player", tip = "loyalty" } R.emptyText = "Stays English." { unit = "moves" }'), [])


def tiny_code(files):
    """keys.code_keys of a small code tree in a temporary folder (the filters
    sit there, not in scan_text)."""
    with tempfile.TemporaryDirectory() as root:
        for rel, text in files.items():
            path = os.path.join(root, rel)
            os.makedirs(os.path.dirname(path), exist_ok=True)
            with open(path, "w", encoding="utf-8") as fh:
                fh.write(text)
        return K.code_keys(root)


tiny = tiny_code({
    "EldoUI/Modules/Minimap.lua": 'local c = { E.Key("N"), Key("E") }\nlocal o = { label = "X", unit = "s" }\n'
                                  'local v = { values = { a = "B" } }\nprint(L["12"], L["!"])\n',
    "EldoUI/Modules/QoL/Tweaks.lua": 'local values = { png = "PNG" }\n',
})
check("single letters where a key is named; none from the loose rules, no digits or marks",
      sorted(tiny), ["E", "N", "PNG", "X", "s"])
check("keys.SHOWN only while the file holds the text", ("PNG" in tiny, "JPG" in tiny), (True, False))

# The real code. The scan finds every rule's keys, at least as many as below
# (counted 05.12.2026, the floors a little lower): a drop means the code
# writes texts in a new way, and keys.py needs a rule for it.
code = K.code_keys()
check("keys in the code (%d) >= 21,900" % len(code), len(code) >= 21900, True)
FLOORS = {"L": 10500, "field": 8800, "lootguide-table": 3300, "Key": 2600, "values": 700, "Plural": 330,
          "AddCommand": 100, "no-L": 30, "ConfigPage": 20, "shown": 3}
by_rule = {}
for entry in code.values():
    for rule in entry["rules"]:
        by_rule[rule] = by_rule.get(rule, 0) + 1
for rule, floor in sorted(FLOORS.items()):
    check("rule %s finds %d >= %d keys" % (rule, by_rule.get(rule, 0), floor), by_rule.get(rule, 0) >= floor, True)
# Known hard cases of the real code, each found by its rule.
HARD = [
    ("under %d minutes together", "Plural", True),   # LootGuide/Adventure/UI/Fellowship.lua: calls two deep
    ("E", "Key", False),                              # Minimap.lua: the compass's E is O in German
    ("X", "field", False),                            # Core/Config.lua: a position slider
    ("Custom groups", "values", False),               # Core/Filters.lua: values = presetValues, a local table
    ("Quest log", "no-L", False),                     # Finder/Finder.lua: a no-L line
    ("Move windows", "ConfigPage", False),            # Core/WindowMover.lua
    ("JPG", "shown", False),                          # QoL/Tweaks.lua: kept by hand (keys.SHOWN)
    ("No limit", "field", False),                     # Core/Filters.lua: zeroText, shown as L[option.zeroText]
    ("yd", "field", False),                           # Modules/Camera.lua: unit, shown as L[option.unit]
    ("Point at an action button and press a key to bind it.", "field", False),  # Core/Config.lua: tip
]
for key, rule, plural in HARD:
    entry = code.get(key, {"rules": [], "plural": None})
    check("found: %r by %s" % (key, rule), (rule in entry["rules"], entry["plural"]), (True, plural))

# The German pack against the key list from the code.
ref = deDE.key_sections()
german = deDE.german_sections()
fork = deDE.fork_texts()
total = sum(len(german[s]) for s in deDE.SECTIONS)
# Every German text of the four files has its key found by the rules, not
# only kept because its English is still somewhere in the code: a key that
# falls out of the scan fails here.
unscanned = sorted(k for s in deDE.SECTIONS for k in german[s] if k not in code)
check("German texts whose key the scan misses (of %d)" % total, unscanned, [])
listed = [k for s in deDE.SECTIONS for k in ref[s]]
check("Fork.lua texts whose key the scan misses", sorted(k for k in fork if k not in code), [])
check("Fork.lua keys are not in a section", sorted(k for k in fork if k in set(listed)), [])
# Plural keys: the code's E:Plural texts are exactly the German plural forms.
plural_de = {k for table in [fork] + [german[s] for s in deDE.SECTIONS] for k, v in table.items() if isinstance(v, dict)}
plural_code = {k for k, e in code.items() if e["plural"]}
check("plural keys the code has, German not", sorted(plural_code - plural_de), [])
check("plural keys German has, the code not", sorted(plural_de - plural_code), [])
# The German pack is complete: else writing would take German out of
# General > EldoUI language. Every key needs a German text, also the select
# values and no-L texts, except deDE.NOT_TEXTS (strings nobody reads as a
# text). A German text missing fails here.
missing = deDE.missing_keys(german, ref)
check("German complete against the code's keys (%d missing)" % len(missing), missing, [])
has_german = {k for s in deDE.SECTIONS for k in german[s]}
check("only NOT_TEXTS may lack German", sorted(ref.optional - has_german), sorted(k for k in deDE.NOT_TEXTS if k in code))
check("NOT_TEXTS are still strings the scan finds (else the list is stale)",
      sorted(k for k in deDE.NOT_TEXTS if k not in code), [])

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
