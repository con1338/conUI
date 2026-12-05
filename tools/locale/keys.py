#!/usr/bin/env python3
"""The texts of conUI's code that a language pack translates, read from the
code itself: the key list of the German pack (tools/locale/deDE.py).

  python3 tools/locale/keys.py            # how many, by rule
  python3 tools/locale/keys.py --list     # every key, one per line (JSON strings)

EldoUI's rules for texts (EldoUI/Core/Locale.lua) say where a key stands:

* L["..."], E:Translate("..."), Key("...") / E.Key("...");
* the help text of a slash command: E:AddCommand("name", "help text", ...),
  and a config page's title: E:RegisterConfigPage("key", "Title", ...);
* title = "...", desc = "...", label = "...", and the other option fields
  Core/Config.lua shows through L: zeroText (a range at 0), emptyText (an
  empty list), tip (a sentence; a one-word tip is a row kind, as in
  Training.lua), unit (a range's unit; unit tokens such as "player" are
  not). Tables built while the files load keep English; the code
  translates them where it shows them;
* the choices of a select: values = { key = "...", ... }, also through a
  local table (values = MODES with local MODES = { ... });
* E:Plural(n, "%d item", "%d items"): the second text is the key, a plural;
* every text on a line marked "-- no-L (translated where shown)";
* the Loot Guide's own language tables (Modules/LootGuide/Locale/deDE.lua);
* SHOWN below: a few texts the rules miss, kept by hand while the file
  still has them.

EldoUI's own key tools (tools/locale_keys.py, tools/locale_scan.py) are not
published; this one follows the same written rules. When it still followed
EldoUI's Danish pack (removed since), it found 21,944 of that pack's 21,965
keys; tools/locale/test_keys.py guards what it finds now.
"""
import argparse
import collections
import json
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FOLDERS = ("EldoUI", "EldoUI_LootSim")
LOOTGUIDE_TABLE = os.path.join("EldoUI", "Modules", "LootGuide", "Locale", "deDE.lua")

# A Lua string literal in double or single quotes: two groups, one of them set.
S = r"""(?:"((?:\\.|[^"\\\n])*)"|'((?:\\.|[^'\\\n])*)')"""
LUA_STRING = re.compile(S)
SIMPLE = {
    "L": re.compile(r"\bL\[\s*" + S + r"\s*\]"),
    "Translate": re.compile(r":Translate\(\s*" + S + r"\s*\)"),
    # Key("...") and E.Key("..."), not other tables' Key methods (J:Key("player") names a unit)
    "Key": re.compile(r"(?:(?<![\w.:])|(?<=\bE\.))Key\(\s*" + S + r"\s*\)"),
    "field": re.compile(r"\b(?:title|desc|label)\s*=\s*" + S),
    "AddCommand": re.compile(r":AddCommand\(\s*" + S + r"\s*,\s*" + S),
    "ConfigPage": re.compile(r":RegisterConfigPage\(\s*" + S + r"\s*,\s*" + S),
}
# The count may hold calls two deep: E:Plural(math.floor(Seconds() / 60), ...)
# The other option fields count only as table fields ({ zeroText = "..." }),
# not as assignments (R.emptyText = "..." in the Story book stays English).
FIELD = r"(?<![\w.])"
OPTION_FIELDS = [re.compile(FIELD + r"(?:zeroText|emptyText)\s*=\s*" + S)]
TIP = re.compile(FIELD + r"tip\s*=\s*" + S)
UNIT = re.compile(FIELD + r"unit\s*=\s*" + S)
# unit = "..." names other things too, which are no texts: a unit token
# (auras, portraits, plates), the share string's schema ("profile"), and a
# flight game's score kind (Modules/FlightGames/Core.lua turns def.unit into
# its own plural text).
UNIT_TOKENS = {"player", "target", "focus", "pet", "party", "raid", "raidtarget", "nameplate", "mouseover",
               "targettarget", "vehicle", "boss", "arena", "none", "profile",
               "points", "seconds", "moves", "guesses", "shots"}
PLURAL = re.compile(r":Plural\((?:[^,()]|\((?:[^()]|\([^()]*\))*\))*,\s*" + S + r"\s*,\s*" + S + r"\s*\)")
VALUES = re.compile(r"\bvalues\s*=\s*(\{|[A-Za-z_][A-Za-z0-9_]*\b)")
VALUE_TEXT = re.compile(r"=\s*" + S + r"|[{,;]\s*" + S + r"\s*(?=[,;}])")
NO_L = "-- no-L (translated where shown)"
TABLE_KEY = re.compile(r"^\s*\[\s*" + S + r"\s*\]\s*=", re.M)
LUA_ESC = re.compile(rb"\\(\d{1,3}|.)", re.S)
ESC = {b"n": b"\n", b"t": b"\t", b"r": b"\r", b"a": b"\a", b"b": b"\b", b"f": b"\f", b"v": b"\v"}


def literal(match, n=0):
    """The n-th string literal (from 0) of a match of a pattern built from S."""
    first = match.group(2 * n + 1)
    return unescape(first if first is not None else match.group(2 * n + 2) or "")


def unescape(body):
    """A Lua string literal's text (escapes are bytes: "\\226\\128\\147" is one dash)."""
    def repl(m):
        e = m.group(1)
        if e.isdigit():
            return bytes([int(e) & 255])
        return ESC.get(e, e)
    return LUA_ESC.sub(repl, body.encode("utf-8")).decode("utf-8", errors="replace")


def is_text(key):
    """A key reads as text: two letters in a row (not "%d", "+%d" or an empty string)."""
    return bool(re.search(r"[A-Za-z]{2}", key))


# Rules that name a key on purpose: a format such as "%d h", "(%d)" or
# "10 x 10" is a key there too (German writes "%d Std."), and so is a single
# letter (the compass's E.Key("E") is "O" in German, the X and Y of a
# position slider); a lone "!" or "12" is not. The looser rules (values,
# no-L) keep to texts with words.
EXACT = {"L", "Translate", "Key", "field", "AddCommand", "ConfigPage", "Plural"}
FORMAT = re.compile(r"%[-+ #0-9.]*[sdfgixXc%]")


def is_format(key):
    return bool(FORMAT.search(key) or re.search(r"\d.*[A-Za-z]|[A-Za-z].*\d", key))


# Texts the code shows that the rules miss, each with the file that must
# still hold it as a string (else it is left out):
# * the choices of QoL > Screenshot format (values = { png = "PNG", ... }):
#   the rules take all-caps words for names;
# * the WoW Forever skin's short line, shown by the setup's look cards as
#   L[info.short or info.desc] (Core/Installer.lua); "short" is no field
#   rule, as other tables use it for a word (Data/StoryWorld.lua) or a value.
SHOWN = {"JPG": "EldoUI/Modules/QoL/Tweaks.lua", "PNG": "EldoUI/Modules/QoL/Tweaks.lua",
         "TGA": "EldoUI/Modules/QoL/Tweaks.lua",
         "Warm dark panels in the bronze frame line of the WoW: Forever bars.": "EldoUI/Core/Media.lua"}

NAME_LIKE = re.compile(r"^[\w\\/.:-]+$")


def looks_like_name(text):
    """A function, frame, CVar or file name rather than words: ToggleTimeManager,
    COLLECTIONS_JOURNAL_TAB_INDEX_TOYS, statusText, Interface\\Icons\\X."""
    return bool(NAME_LIKE.match(text)) and bool(re.search(r"[_\\/]|[a-z][A-Z]|^[A-Z0-9]+$", text))


def braces(text, start):
    """The text from text[start] == "{" to its closing brace (strings skipped)."""
    depth, i, quote = 0, start, None
    while i < len(text):
        ch = text[i]
        if quote:
            if ch == "\\":
                i += 1
            elif ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
        elif ch == "-" and text.startswith("--", i):
            end = text.find("\n", i)
            i = len(text) if end < 0 else end
            continue
        elif ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start:i + 1]
        i += 1
    return text[start:]


def code_files(root=ROOT):
    """(path, path relative to the root) of the code: no libraries, no language tables."""
    for top in FOLDERS:
        base = os.path.join(root, top)
        for folder, dirs, files in os.walk(base):
            dirs[:] = sorted(d for d in dirs if d not in ("Libs", "Locale"))
            for name in sorted(files):
                if name.endswith(".lua"):
                    path = os.path.join(folder, name)
                    yield path, os.path.relpath(path, root).replace(os.sep, "/")


def shown_in(path, key):
    """The file still holds the text as a string literal."""
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    except OSError:
        return False
    return any(literal(m) == key for m in LUA_STRING.finditer(text))


def scan_text(text):
    """[(key, plural, rule)] of one file's text."""
    found = []
    for rule, rx in SIMPLE.items():
        for m in rx.finditer(text):
            found.append((literal(m, rx.groups // 2 - 1), False, rule))
    for rx in OPTION_FIELDS:
        for m in rx.finditer(text):
            found.append((literal(m), False, "field"))
    for m in TIP.finditer(text):
        if " " in literal(m):
            found.append((literal(m), False, "field"))
    for m in UNIT.finditer(text):
        if literal(m) not in UNIT_TOKENS:
            found.append((literal(m), False, "field"))
    for m in PLURAL.finditer(text):
        found.append((literal(m, 1), True, "Plural"))
    locals_ = None
    for m in VALUES.finditer(text):
        if m.group(1) == "{":
            block = braces(text, m.start(1))
        else:
            if locals_ is None:
                locals_ = {}
                for lm in re.finditer(r"\blocal\s+([A-Za-z_][A-Za-z0-9_]*)\s*=\s*\{", text):
                    locals_.setdefault(lm.group(1), lm.end() - 1)
            if m.group(1) not in locals_:
                continue
            block = braces(text, locals_[m.group(1)])
        for vm in VALUE_TEXT.finditer(block):
            value = literal(vm, 0) if (vm.group(1) is not None or vm.group(2) is not None) else literal(vm, 1)
            if not looks_like_name(value):
                found.append((value, False, "values"))
    for line in text.splitlines():
        if NO_L in line:
            for m in LUA_STRING.finditer(line.split("--", 1)[0]):
                value = literal(m)
                if not looks_like_name(value):
                    found.append((value, False, "no-L"))
    return found


def code_keys(root=ROOT):
    """{key: {"plural": bool, "files": [...], "rules": [...]}} of the code."""
    keys = {}
    for path, rel in code_files(root):
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
        for key, plural, rule in scan_text(text):
            if not (is_text(key) or (rule in EXACT and (is_format(key) or re.search(r"[A-Za-z]", key)))):
                continue
            entry = keys.setdefault(key, {"plural": False, "files": [], "rules": []})
            entry["plural"] = entry["plural"] or plural
            if rel not in entry["files"]:
                entry["files"].append(rel)
            if rule not in entry["rules"]:
                entry["rules"].append(rule)
    for key, rel in SHOWN.items():
        if shown_in(os.path.join(root, rel), key):
            entry = keys.setdefault(key, {"plural": False, "files": [], "rules": []})
            if rel not in entry["files"]:
                entry["files"].append(rel)
            if "shown" not in entry["rules"]:
                entry["rules"].append("shown")
    table = os.path.join(root, LOOTGUIDE_TABLE)
    if os.path.exists(table):
        with open(table, encoding="utf-8", errors="replace") as fh:
            for m in TABLE_KEY.finditer(fh.read()):
                key = literal(m)
                if is_text(key):
                    entry = keys.setdefault(key, {"plural": False, "files": [], "rules": []})
                    if LOOTGUIDE_TABLE.replace(os.sep, "/") not in entry["files"]:
                        entry["files"].append(LOOTGUIDE_TABLE.replace(os.sep, "/"))
                    if "lootguide-table" not in entry["rules"]:
                        entry["rules"].append("lootguide-table")
    return keys


def section_of(files):
    """Which German file a new key belongs in, from where the code uses it."""
    for rel in files:
        parts = rel.split("/")
        if parts[0] == "EldoUI_LootSim" or (len(parts) > 2 and parts[1] == "Modules" and parts[2] == "LootGuide"):
            return "LootGuide"
    for rel in files:
        parts = rel.split("/")
        if len(parts) > 2 and parts[1] == "Modules":
            return "ModulesAL" if parts[2][:1].upper() <= "L" else "ModulesMZ"
    return "Core"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--list", action="store_true", help="print every key")
    args = parser.parse_args()
    keys = code_keys()
    if args.list:
        for key in sorted(keys, key=lambda k: k.encode("utf-8")):
            print(json.dumps(key, ensure_ascii=False))
        return 0
    rules = collections.Counter(r for e in keys.values() for r in e["rules"])
    print("%d keys in the code (%d plural)" % (len(keys), sum(1 for e in keys.values() if e["plural"])))
    print("  by rule: " + ", ".join("%s %d" % kv for kv in rules.most_common()))
    return 0


if __name__ == "__main__":
    sys.exit(main())
