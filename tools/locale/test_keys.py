#!/usr/bin/env python3
"""Tests of the key list from the code (tools/locale/keys.py) and of
tools/locale/deDE.py --keys code. Needs lua5.1 (the language files are read
the way the game reads them).

  python3 tools/locale/test_keys.py
"""
import os
import sys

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

# The real code: the scan finds nearly every key of EldoUI's Danish list. A
# drop means EldoUI writes texts in a new way: teach keys.py that way.
code = K.code_keys()
danish = {k for s, keys in deDE.danish_sections().items() for k in keys}
share = 100.0 * len(danish & set(code)) / len(danish)
check("Danish keys found in the code (%.2f %%) >= 99.5 %%" % share, share >= 99.5, True)
plural_da = {k for s, keys in deDE.danish_sections().items() for k, v in keys.items() if isinstance(v, dict)}
plural_code = {k for k, e in code.items() if e["plural"]}
check("plural keys agree (all but 3)", len(plural_da ^ plural_code) <= 3, True)

# deDE.py with the key list from the code keeps the German texts.
ref = deDE.key_sections("code")
german = deDE.german_sections()
kept = sum(1 for s in deDE.SECTIONS for k in german[s] if k in ref[s])
total = sum(len(german[s]) for s in deDE.SECTIONS)
# Today 12 German texts have no key in the code (texts the fork changed, or
# only in the Danish pack). More means the scan lost a rule.
check("German texts kept with --keys code (%d of %d)" % (kept, total), total - kept <= 15, True)
listed = [k for s in deDE.SECTIONS for k in ref[s]]
check("every key in one file only", len(listed) == len(set(listed)), True)
fork = deDE.fork_texts()
check("Fork.lua keys are not in a section", sorted(k for k in fork if k in set(listed)), [])
# The German pack stays complete in code mode: else writing would take German
# out of General > EldoUI language.
check("German complete with --keys code", deDE.missing_keys(german, ref), [])
check("German complete with the Danish list", deDE.missing_keys(german, deDE.key_sections("daDK")), [])

print("%d of %d checks passed" % (count - failures, count))
sys.exit(1 if failures else 0)
