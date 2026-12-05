#!/usr/bin/env python3
"""Offline test for the German pack's Fork.lua rules in deDE.py (review A2).

  python3 tools/locale/test_fork.py

Builds a tiny repository in a temporary folder (a code file, a German pack
with Fork.lua; no other language pack) and runs deDE.py's own check, apply
and status on it, with the key list from that code (tools/locale/keys.py)
and the real tools/locale/dump.lua (needs lua5.1, as deDE.py does).
Checked: a text the code uses without a German text, a Fork.lua key the
code doesn't use and one that is also in a section all fail the check;
apply puts a new text into the file where the code uses it and keeps
Fork.lua's own, after which the check passes; prune keeps a text the rules
miss while it is a string of the code (in EldoUI_LootSim, in single
quotes) and drops one that is gone; Lua escapes are read as
bytes, so a UTF-8 dash written as escapes matches its key.
"""
import contextlib
import importlib.util
import io
import json
import os
import re
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location("deDE", os.path.join(HERE, "deDE.py"))
deDE = importlib.util.module_from_spec(spec)
spec.loader.exec_module(deDE)

passed = failed = 0


def check(ok, what):
    global passed, failed
    if ok:
        passed += 1
    else:
        failed += 1
        print("FAIL: " + what)


def write(path, text):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as fh:
        fh.write(text)


def pack(code, entries):
    rows = "".join("\t[%s] = %s,\n" % (deDE.lua_string(k), deDE.lua_string(v)) for k, v in entries.items())
    return "local E = EldoUI\nE:RegisterLocale(%s, function() return {\n%s} end)\n" % (deDE.lua_string(code), rows)


def run(command, *args):
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        result = command(*args)
    return result or 0, out.getvalue()


# Lua escapes are bytes.
check(deDE.lua_unescape("A \\226\\128\\147 B") == "A – B", "a UTF-8 dash written as escapes")
check(deDE.lua_unescape('say \\"hi\\"\\n') == 'say "hi"\n', "quote and line break escapes")

with tempfile.TemporaryDirectory() as root:
    deDE.ROOT = root
    deDE.DE = os.path.join(root, "EldoUI_Locale_deDE")
    write(os.path.join(root, "EldoUI", "Core", "Text.lua"), "\n".join([
        'local L = E.L',
        'print(L["Known text"])',
        'print(self.L["Fork text"])',
        'print(L["New text"])',
        'print(L["A \\226\\128\\147 dash"])',
        'local option = { label = "Option label" }',
        'local plain = "Plain string"',  # a string, no key
        'print(L["..."], L["12"])',  # no letters: not a text
    ]))
    # A text in a library doesn't count as code.
    write(os.path.join(root, "EldoUI", "Libs", "Lib.lua"), 'print(L["Library text"])\n')
    german = {"Known text": "Bekannter Text", "A – dash": "Ein Strich"}
    for section in deDE.SECTIONS:
        write(os.path.join(deDE.DE, section + ".lua"), pack("deDE", german if section == "Core" else {}))
    fork_path = os.path.join(deDE.DE, "Fork.lua")
    write(fork_path, pack("deDE", {
        "Fork text": "Fork-Text",
        "Option label": "Optionsbeschriftung",
        "Gone text": "Weg",              # not in the code
        "Known text": "Doppelt",         # also in a section
    }))

    result, out = run(deDE.cmd_check, None)
    check(result == 1, "check fails")
    check("no German text: 'New text'" in out, "a code text in neither list is named")
    check("Gone text" in out and "not a string in EldoUI's code" in out, "a Fork.lua key the code doesn't use is named")
    check("a key of the key list, it belongs in its section: 'Known text'" in out,
          "a Fork.lua key that is also in a section is named")
    check("Library text" not in out, "libraries are not code")
    check("'...'" not in out and "'12'" not in out, "keys without letters are not texts")
    check("Option label" not in out and "Fork text" not in out, "good Fork.lua keys pass")
    check("dash" not in out, "the escaped dash matches its key")
    check(out.strip().endswith("3 problems"), "exactly three problems (got: %s)" % out.strip().splitlines()[-1:])

    # Repair: apply the missing text (it goes to Core, where the code uses
    # it), drop the bad ones.
    write(fork_path, pack("deDE", {"Fork text": "Fork-Text", "Option label": "Optionsbeschriftung"}))
    fixes = os.path.join(root, "fixes.json")
    write(fixes, json.dumps({"New text": "Neuer Text", "Not anywhere": "Nirgends", "Plain string": "Schlicht",
                             "Fork text": "Neuer Fork-Text"}))
    result, out = run(deDE.cmd_apply, type("Args", (), {"file": fixes}))
    check(result == 1 and "unknown key (not a string of the code) 'Not anywhere'" in out,
          "apply rejects a key that is not in the code")
    check(deDE.german_sections()["Core"].get("New text") == "Neuer Text", "apply puts a new text into its section")
    check(deDE.fork_texts().get("New text") is None, "and not into Fork.lua")
    check("not in the key list (a rule in tools/locale/keys.py, or keys.SHOWN): 'Plain string'" in out
          and deDE.fork_texts().get("Plain string") is None, "apply refuses a string of the code outside the key list")
    check(deDE.fork_texts().get("Fork text") == "Neuer Fork-Text", "a Fork.lua key is changed in Fork.lua")
    result, out = run(deDE.cmd_check, None)
    check(result == 0 and out.strip().endswith("0 problems"), "check passes after the repair (got: %s)" % out.strip()[-200:])
    result, out = run(deDE.cmd_status, None)
    check(re.search(r"^Fork\s+2 texts outside the four files", out, re.M) is not None, "status counts Fork.lua")
    check(re.search(r"^total\s+3 /\s+3 ", out, re.M) is not None, "status: the three texts of the sections (got: %s)" % out)
    check(out.strip().splitlines()[-1].startswith("total"), "status still ends with the total (the CI reads that line)")

    # prune keeps a German text whose key the rules miss while its English
    # is a string of the code: also in EldoUI_LootSim and in single quotes.
    write(os.path.join(root, "EldoUI_LootSim", "Sim.lua"), 'local shown = "Sim text"\n')
    write(os.path.join(root, "EldoUI", "Core", "Quoted.lua"), "local shown = 'Quoted text'\n")
    core = dict(deDE.german_sections()["Core"])
    core.update({"Sim text": "Sim-Text", "Quoted text": "Zitierter Text", "Gone from the code": "Weg"})
    write(os.path.join(deDE.DE, "Core.lua"), pack("deDE", core))
    result, out = run(deDE.cmd_prune, None)
    after = deDE.german_sections()["Core"]
    check(after.get("Sim text") == "Sim-Text", "prune keeps a text that is a string of EldoUI_LootSim")
    check(after.get("Quoted text") == "Zitierter Text", "prune keeps a text in single quotes")
    check("Gone from the code" not in after and "dropped 1 texts" in out,
          "prune drops only the text that is gone (got: %s)" % out.strip()[-120:])
    check(after.get("Known text") == "Bekannter Text" and after.get("New text") == "Neuer Text", "prune keeps the listed texts")

print("%d checks passed, %d failed" % (passed, failed))
sys.exit(1 if failed else 0)
