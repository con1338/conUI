#!/usr/bin/env python3
"""German language pack (EldoUI_Locale_deDE): status, work chunks, import, checks.

The key list says which texts the pack has, in four files (Core, ModulesAL,
ModulesMZ, LootGuide). It comes from one of two places (--keys):

  daDK  EldoUI's Danish pack (EldoUI_Locale_daDK): every key it has, in the
        same four files. The default while the fork takes EldoUI's releases.
  code  the code itself (tools/locale/keys.py, EldoUI's written rules for
        texts): for a fork without EldoUI. A key keeps its file; a new one
        goes where the code uses it. A German text whose key the rules miss
        stays while its English text is still in the code.

The German pack's
Lua files are the source of truth for the translations; this tool reads them
back through tools/locale/dump.lua (Lua 5.1), so it sees exactly what the game
loads.

A fifth file, Fork.lua, holds the texts that are not in the Danish list: the
ones this fork added to EldoUI's code, and EldoUI's own texts its Danish pack
lacks. Each of its keys must be a string in EldoUI's code and must not be a
Danish key (that one belongs in its section). `check` also wants every
L["..."] key of the code in one of the two lists, so a new text without a
German translation fails the checks. Texts the code translates where it shows
them (option labels and descriptions, "-- no-L (translated where shown)"
lines) can't be found that way: add those to Fork.lua by hand (`apply`).

  python3 tools/locale/deDE.py status
  python3 tools/locale/deDE.py export --section Core --size 350 --out DIR
  python3 tools/locale/deDE.py validate FILE.out.json [...]   # check answers, write nothing
  python3 tools/locale/deDE.py import FILE.out.json [...]
  python3 tools/locale/deDE.py seed-lootguide   # take the Loot Guide's deDE table
  python3 tools/locale/deDE.py check            # placeholders, Fork.lua, untranslated L["..."] keys
  python3 tools/locale/deDE.py xref             # quoted labels match their translation
  python3 tools/locale/deDE.py apply FIXES.json # {English key: German text}, checked (Fork.lua
                                                # for keys that are not Danish keys)
  python3 tools/locale/deDE.py build            # rewrite the Lua files as they are
  python3 tools/locale/deDE.py prune            # drop texts whose key left the key list
  python3 tools/locale/deDE.py --keys code check   # the same with the key list from the code

A chunk (export) is a JSON list of {"id", "key", "plural", "where"}. Its answer
(import) is a JSON list of {"id", "de"}: "de" is a string, or {"one", "other"}
for a plural key. The ids belong to the chunk file the answer is named after:
Core-03.json -> Core-03.out.json.
"""
import argparse
import collections
import json
import os
import re
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
DUMP = os.path.join(ROOT, "tools", "locale", "dump.lua")
DA = os.path.join(ROOT, "EldoUI_Locale_daDK")
DE = os.path.join(ROOT, "EldoUI_Locale_deDE")
LOOTGUIDE_DE = os.path.join(ROOT, "EldoUI", "Modules", "LootGuide", "Locale", "deDE.lua")
SECTIONS = ["Core", "ModulesAL", "ModulesMZ", "LootGuide"]
FORK = "Fork"

HEADERS = {
    "Core": "the core: options window, installer, layouts, move mode, profiles, saved data and chat messages",
    "ModulesAL": "the modules A to L: action bars, bags, chat, combat text, Fanfare, frames, info bar, instances and the rest",
    "ModulesMZ": "the modules M to Z: maps, nameplates, quests, raid tools, tooltips, unit frames and the rest",
    "LootGuide": "the Loot Guide, My Adventure and the Journal",
    "Fork": "the texts that are not in EldoUI's Danish list (this fork's own, and EldoUI's own that the Danish pack lacks)",
}


# --------------------------------------------------------------------------
# Reading and writing the Lua tables
# --------------------------------------------------------------------------
def dump(paths):
    paths = [p for p in paths if os.path.exists(p)]
    if not paths:
        return {}
    out = subprocess.run(["lua5.1", DUMP, *paths], check=True, capture_output=True, text=True).stdout
    return json.loads(out)


def section_path(base, section):
    return os.path.join(base, section + ".lua")


def danish_sections():
    data = dump([section_path(DA, s) for s in SECTIONS])
    return {s: data[section_path(DA, s)]["daDK"] for s in SECTIONS}


KEY_SOURCES = ("daDK", "code")
# Without EldoUI's Danish pack, set this to "code" (or pass --keys code).
DEFAULT_KEYS = "daDK"
key_source = DEFAULT_KEYS


class Sections(dict):
    """{section: {key: template}}; a template is a dict for a plural key.
    optional: keys whose German text may be missing without the pack
    counting as incomplete (code keys found only by the loose rules)."""
    optional = frozenset()


def key_sections(source=None):
    """The key list by section, from the Danish pack or from the code."""
    source = source or key_source
    if source == "daDK":
        return Sections(danish_sections())
    import keys as code_scan  # tools/locale/keys.py
    scan = code_scan.code_keys(ROOT)
    de, fork = german_sections(), fork_texts()
    current = {k: s for s in SECTIONS for k in de[s]}
    out = Sections({s: {} for s in SECTIONS})
    optional = set()
    loose = {"values", "no-L"}

    def template(key):
        plural = (scan.get(key, {}).get("plural")
                  or isinstance(de.get(current.get(key), {}).get(key), dict))
        return {"one": "", "other": ""} if plural else ""

    for key, entry in scan.items():
        if key in fork and key not in current:
            continue  # Fork.lua keeps its texts
        out[current.get(key) or code_scan.section_of(entry["files"])][key] = template(key)
        if set(entry["rules"]) <= loose:
            optional.add(key)
    used = None
    for key, section in current.items():
        if key in scan:
            continue
        if used is None:
            used = usage_index()
        if key in used:  # a text the rules miss, still in the code
            out[section][key] = template(key)
            optional.add(key)
    out.optional = frozenset(optional)
    return out


def german_sections():
    data = dump([section_path(DE, s) for s in SECTIONS])
    return {s: data.get(section_path(DE, s), {}).get("deDE", {}) for s in SECTIONS}


def fork_texts():
    """Fork.lua: {English key: German text}."""
    path = section_path(DE, FORK)
    return dump([path]).get(path, {}).get("deDE", {})


def lua_string(text):
    out = []
    for ch in text:
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\r":
            out.append("\\r")
        elif ch == "\t":
            out.append("\\t")
        elif ord(ch) < 32 or ord(ch) == 127:
            out.append("\\%03d" % ord(ch))
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def lua_value(value):
    if isinstance(value, dict):
        return "{ one = %s, other = %s }" % (lua_string(value["one"]), lua_string(value["other"]))
    return lua_string(value)


def write_all(de):
    """Writes every section; the core marks German complete once each
    key of the key list has a German text."""
    ref = key_sections()
    missing = missing_keys(de, ref)
    complete = not missing
    if not complete and was_complete():
        # Not an error (a new EldoUI release brings new keys, the chunks come
        # in one by one), but never a quiet one.
        print("WARNING: German is no longer complete, so General > EldoUI language won't offer it until "
              "these %d keys have a German text: %s" % (len(missing), ", ".join(repr(k[:50]) for k in missing[:10])),
              file=sys.stderr)
    for s in SECTIONS:
        write_section(s, de[s], complete)


def missing_keys(de, ref=None):
    """The keys of the key list without a German text (optional ones aside)."""
    ref = ref or key_sections()
    return [k for s in SECTIONS for k in ref[s] if k not in de[s] and k not in ref.optional]


def was_complete():
    try:
        with open(os.path.join(DE, "Core.lua"), encoding="utf-8") as fh:
            return "E.completeLanguages.deDE = true" in fh.read()
    except OSError:
        return False


def write_section(section, entries, complete=False):
    os.makedirs(DE, exist_ok=True)
    lines = [
        "-- EldoUI's texts in German (deDE): %s." % HEADERS[section],
        "-- English is the key; a text missing here shows in English. The player is",
        "-- addressed with \"Ihr/Euch\" and game terms are the ones the deDE client",
        "-- uses, as in the Loot Guide's German table. Keep every %s, %d, {token} and",
        "-- |c...|r code exactly as it is. Built with tools/locale/deDE.py.",
        "-- This folder loads only when Deutsch is picked under General > EldoUI language",
        "-- (or on a German client), and the table is built then. It is its own addon,",
        "-- so EldoUI comes from its global.",
        "local E = EldoUI",
        "if not E then return end",
    ]
    if section == "Core" and complete:
        lines += [
            "-- German is complete: General > EldoUI language offers it.",
            "E.completeLanguages = E.completeLanguages or {}",
            "E.completeLanguages.deDE = true",
        ]
    if section == "Core":
        lines += [
            "-- German writes decimals with a comma: 1,5 Sekunden, 0,40 bis 1,20.",
            "E.decimalCommas = E.decimalCommas or {}",
            "E.decimalCommas.deDE = true",
        ]
    if section == FORK:
        lines += [
            "-- Later tables for the same language add keys (E:RegisterLocale), so these",
            "-- join the four files before it. `check` keeps every key here a string of",
            "-- EldoUI's code that is not in the Danish list.",
        ]
    lines.append('E:RegisterLocale("deDE", function() return {')
    for key in sorted(entries, key=lambda k: k.encode("utf-8")):
        lines.append("\t[%s] = %s," % (lua_string(key), lua_value(entries[key])))
    lines.append("} end)")
    with open(section_path(DE, section), "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines) + "\n")


# --------------------------------------------------------------------------
# Placeholder check
# --------------------------------------------------------------------------
# No space flag: "20 % slower" is text, and no format string here uses it.
FMT = re.compile(r"%(?:\d+\$)?[-+#0]*\d*(?:\.\d+)?[cdiouxXeEfgGqs]|%%")
TOKEN = re.compile(r"\{[A-Za-z_]\w*\}")
ESCAPE = re.compile(r"\|c[0-9a-fA-F]{8}|\|r|\|T[^|]*\|t|\|A[^|]*\|a|\|H[^|]*\|h|\|h|\|n|\|\|")


def strip_positions(spec):
    return re.sub(r"^%\d+\$", "%", spec)


def problems(key, text):
    """Why `text` can't stand in for `key` (empty list: fine)."""
    found = []
    want, got = FMT.findall(key), FMT.findall(text)
    positional = any("$" in g for g in got)
    if positional:
        if sorted(want) != sorted(strip_positions(g) for g in got):
            found.append("format %s -> %s" % (want, got))
    elif want != got:
        found.append("format %s -> %s" % (want, got))
    if collections.Counter(TOKEN.findall(key)) != collections.Counter(TOKEN.findall(text)):
        found.append("tokens %s -> %s" % (TOKEN.findall(key), TOKEN.findall(text)))
    if collections.Counter(ESCAPE.findall(key)) != collections.Counter(ESCAPE.findall(text)):
        found.append("codes %s -> %s" % (ESCAPE.findall(key), ESCAPE.findall(text)))
    if key.count("\n") != text.count("\n"):
        found.append("line breaks %d -> %d" % (key.count("\n"), text.count("\n")))
    if text.strip() == "":
        found.append("empty")
    return found


def entry_problems(key, value):
    if isinstance(value, dict):
        if set(value) != {"one", "other"} or not all(isinstance(v, str) for v in value.values()):
            return ["plural needs one and other"]
        found = ["other: " + p for p in problems(key, value["other"])]
        # The one form may spell the number out ("Ein Gegenstand"), so only
        # its codes and tokens must match.
        found += ["one: " + p for p in problems(key, value["one"]) if not p.startswith("format")]
        return found
    if not isinstance(value, str):
        return ["not a string"]
    return problems(key, value)


# --------------------------------------------------------------------------
# Where a key is used (context for translators)
# --------------------------------------------------------------------------
LUA_STRING = re.compile(r'"((?:\\.|[^"\\\n])*)"')
L_KEY = re.compile(r'\bL\["((?:\\.|[^"\\\n])*)"\]')
LUA_ESC = re.compile(rb"\\(\d{1,3}|.)", re.S)
LUA_ESC_CHARS = {b"n": b"\n", b"t": b"\t", b"r": b"\r", b"a": b"\a", b"b": b"\b", b"f": b"\f", b"v": b"\v"}


def lua_unescape(body):
    """A Lua string literal's text. Lua strings are bytes: "\\226\\128\\147"
    is one UTF-8 dash, so the escapes are read as bytes and decoded once."""
    def repl(m):
        e = m.group(1)
        if e.isdigit():
            return bytes([int(e) & 255])
        return LUA_ESC_CHARS.get(e, e)
    return LUA_ESC.sub(repl, body.encode("utf-8")).decode("utf-8", errors="replace")


def code_files():
    """EldoUI's Lua files, without the libraries and the language tables."""
    base = os.path.join(ROOT, "EldoUI")
    for folder, _, files in os.walk(base):
        if "Libs" in folder.split(os.sep) or os.sep + "Locale" in folder:
            continue
        for name in sorted(files):
            if name.endswith(".lua"):
                path = os.path.join(folder, name)
                yield path, os.path.relpath(path, base)


def code_keys():
    """Every L["..."] key of EldoUI's code that reads as text (two letters
    or more): {key: [files]}."""
    keys = collections.defaultdict(list)
    for path, rel in code_files():
        with open(path, encoding="utf-8", errors="replace") as fh:
            for literal in L_KEY.findall(fh.read()):
                key = lua_unescape(literal)
                if re.search(r"[A-Za-z]{2}", key) and rel not in keys[key]:
                    keys[key].append(rel)
    return keys


def usage_index():
    """Every string literal of EldoUI's code: {text: [files]}."""
    index = collections.defaultdict(list)
    for path, rel in code_files():
        with open(path, encoding="utf-8", errors="replace") as fh:
            for literal in LUA_STRING.findall(fh.read()):
                text = lua_unescape(literal)
                if rel not in index[text]:
                    index[text].append(rel)
    return index


# --------------------------------------------------------------------------
# Commands
# --------------------------------------------------------------------------
def cmd_status(_):
    ref, de = key_sections(), german_sections()
    total = done = 0
    for s in SECTIONS:
        have = sum(1 for k in ref[s] if k in de[s])
        total += len(ref[s])
        done += have
        print("%-10s %5d / %5d  (%3d %%)" % (s, have, len(ref[s]), 100 * have // max(1, len(ref[s]))))
    print("%-10s %5d texts not in the %s (Fork.lua)" % (FORK, len(fork_texts()), "Danish list" if key_source == "daDK"
                                                           else "key list from the code (tools/locale/keys.py)"))
    print("%-10s %5d / %5d  (%3d %%)" % ("total", done, total, 100 * done // max(1, total)))


def cmd_export(args):
    ref, de = key_sections(), german_sections()
    keys = sorted((k for k in ref[args.section] if k not in de[args.section]), key=lambda k: k.encode("utf-8"))
    index = usage_index()
    os.makedirs(args.out, exist_ok=True)
    count = 0
    for start in range(0, len(keys), args.size):
        count += 1
        chunk = []
        for offset, key in enumerate(keys[start:start + args.size]):
            chunk.append({
                "id": offset + 1,
                "key": key,
                "plural": isinstance(ref[args.section][key], dict),
                "where": index.get(key, [])[:3],
            })
        path = os.path.join(args.out, "%s-%02d.json" % (args.section, count))
        with open(path, "w", encoding="utf-8") as fh:
            json.dump(chunk, fh, ensure_ascii=False, indent=1)
    print("%d keys in %d chunks -> %s" % (len(keys), count, args.out))


def read_answers(files):
    """(key, value) pairs that pass the check; prints every problem. Returns
    (accepted, problem count, unanswered count)."""
    accepted, bad, unanswered = [], 0, 0
    for answer in files:
        source = re.sub(r"\.out\.json$", ".json", answer)
        name = os.path.basename(answer)
        try:
            chunk = {item["id"]: item for item in json.load(open(source, encoding="utf-8"))}
            items = json.load(open(answer, encoding="utf-8"))
        except (OSError, ValueError) as err:
            print("%s: can't read (%s)" % (name, err))
            bad += 1
            continue
        seen = set()
        for item in items:
            entry = chunk.get(item.get("id")) if isinstance(item, dict) else None
            if not entry:
                print("%s: unknown id %r" % (name, item.get("id") if isinstance(item, dict) else item))
                bad += 1
                continue
            seen.add(entry["id"])
            key, value = entry["key"], item.get("de")
            if entry["plural"] and isinstance(value, str):
                value = {"one": value, "other": value}
            if not entry["plural"] and isinstance(value, dict):
                print("%s #%d %r: not a plural key, give one text" % (name, entry["id"], key[:60]))
                bad += 1
                continue
            found = entry_problems(key, value)
            if found:
                print("%s #%d %r: %s" % (name, entry["id"], key[:60], "; ".join(found)))
                bad += 1
                continue
            accepted.append((key, value))
        missing = sorted(set(chunk) - seen)
        if missing:
            print("%s: %d ids without an answer: %s" % (name, len(missing), missing[:20]))
            unanswered += len(missing)
    return accepted, bad, unanswered


def cmd_validate(args):
    accepted, bad, unanswered = read_answers(args.files)
    print("ok %d, problems %d, unanswered %d" % (len(accepted), bad, unanswered))
    return 1 if bad or unanswered else 0


def cmd_import(args):
    ref, de = key_sections(), german_sections()
    section_of = {k: s for s in SECTIONS for k in ref[s]}
    accepted, bad, unanswered = read_answers(args.files)
    for key, value in accepted:
        de[section_of[key]][key] = value
    write_all(de)
    print("imported %d, rejected %d, unanswered %d" % (len(accepted), bad, unanswered))


def cmd_seed_lootguide(_):
    ref, de = key_sections(), german_sections()
    section_of = {k: s for s in SECTIONS for k in ref[s]}
    table = dump([LOOTGUIDE_DE])[LOOTGUIDE_DE]["deDE"]
    added = 0
    for key, value in table.items():
        if key in section_of and key not in de[section_of[key]]:
            de[section_of[key]][key] = value
            added += 1
    write_all(de)
    print("seeded %d of %d Loot Guide texts" % (added, len(table)))


def cmd_check(_):
    ref, de = key_sections(), german_sections()
    bad = 0
    for s in SECTIONS:
        for key, value in de[s].items():
            if key not in ref[s]:
                print("%s: key not in the %s: %r" % (s, "Danish list" if key_source == "daDK"
                                                      else "code (or in another file)", key[:70]))
                bad += 1
            found = entry_problems(key, value)
            if found:
                print("%s %r: %s" % (s, key[:70], "; ".join(found)))
                bad += 1
    # Fork.lua: texts outside the key list, each one a string of the code.
    danish = {k for s in SECTIONS for k in ref[s]}
    fork = fork_texts()
    used = usage_index()
    for key, value in fork.items():
        if key in danish:
            print("%s: a %s, it belongs in its section: %r" % (FORK, "Danish key" if key_source == "daDK"
                                                                else "key of the code's key list", key[:70]))
            bad += 1
        elif key not in used:
            print("%s: not a string in EldoUI's code (gone or changed?): %r" % (FORK, key[:70]))
            bad += 1
        found = entry_problems(key, value)
        if found:
            print("%s %r: %s" % (FORK, key[:70], "; ".join(found)))
            bad += 1
    # Every L["..."] key of the code has a German text somewhere.
    for key, files in sorted(code_keys().items()):
        if key not in danish and key not in fork:
            print("no German text: %r (%s); add it to Fork.lua with apply" % (key[:70], ", ".join(files[:2])))
            bad += 1
    print("%d problems" % bad)
    return 1 if bad else 0


QUOTED = re.compile(r'"([^"%{}|]{3,80})"')
# Quoted names that stay English on purpose: the code uses them as they are
# (Professions Planner's shopping list, M.LIST_NAME, is saved under this name).
XREF_KEEP = {"Profession Planner"}


def plain(value):
    return value["other"] if isinstance(value, dict) else value


def cmd_xref(_):
    """A text that quotes another one ("Turn on \"Show the clock\" first.")
    must quote that text's German translation."""
    de = german_sections()
    de[FORK] = fork_texts()
    german = {}
    for s in SECTIONS + [FORK]:
        german.update(de[s])
    bad = 0
    for s in SECTIONS + [FORK]:
        for key, value in sorted(de[s].items()):
            for label in QUOTED.findall(key):
                if label in XREF_KEEP:
                    continue
                target = german.get(label)
                if not isinstance(target, str) or target == label:
                    continue
                if target not in plain(value):
                    print("%s: %r\n    quotes %r = %r\n    but says %r" % (s, key[:90], label, target, plain(value)[:140]))
                    bad += 1
    print("%d texts quote a label differently" % bad)
    return 1 if bad else 0


def cmd_apply(args):
    """Set translations from a JSON object {English key: German text}. A key
    that is not a Danish key but a string of EldoUI's code goes to Fork.lua."""
    ref, de = key_sections(), german_sections()
    fork = fork_texts()
    section_of = {k: s for s in SECTIONS for k in ref[s]}
    fixes = json.load(open(args.file, encoding="utf-8"))
    used = None
    applied = bad = 0
    for key, value in fixes.items():
        if key not in section_of:
            if used is None:
                used = usage_index()
            if key not in used:
                print("unknown key (neither Danish nor a string of the code) %r" % key[:80])
                bad += 1
                continue
        elif isinstance(ref[section_of[key]][key], dict) and isinstance(value, str):
            value = {"one": value, "other": value}
        found = entry_problems(key, value)
        if found:
            print("%r: %s" % (key[:80], "; ".join(found)))
            bad += 1
            continue
        if key in section_of:
            de[section_of[key]][key] = value
        else:
            fork[key] = value
        applied += 1
    write_all(de)
    write_section(FORK, fork)
    print("applied %d, rejected %d" % (applied, bad))
    return 1 if bad else 0


def cmd_prune(_):
    """Drop German texts whose key is no longer in the key list (after an
    EldoUI update, or with --keys code once the code changed a text)."""
    ref, de = key_sections(), german_sections()
    gone = 0
    for s in SECTIONS:
        for key in [k for k in de[s] if k not in ref[s]]:
            print("%s: dropped %r" % (s, key[:70]))
            del de[s][key]
            gone += 1
    if gone:
        write_all(de)
    print("dropped %d texts" % gone)


def cmd_build(_):
    de = german_sections()
    write_all(de)
    write_section(FORK, fork_texts())
    print("rewrote %d files" % (len(SECTIONS) + 1))


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--keys", choices=KEY_SOURCES, default=DEFAULT_KEYS,
                        help="where the key list comes from (default: %(default)s)")
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("status")
    export = sub.add_parser("export")
    export.add_argument("--section", choices=SECTIONS, required=True)
    export.add_argument("--size", type=int, default=350)
    export.add_argument("--out", required=True)
    imp = sub.add_parser("import")
    imp.add_argument("files", nargs="+")
    val = sub.add_parser("validate")
    val.add_argument("files", nargs="+")
    sub.add_parser("seed-lootguide")
    sub.add_parser("check")
    sub.add_parser("xref")
    app = sub.add_parser("apply")
    app.add_argument("file")
    sub.add_parser("build")
    sub.add_parser("prune")
    args = parser.parse_args()
    global key_source
    key_source = args.keys
    handler = {"status": cmd_status, "export": cmd_export, "import": cmd_import, "validate": cmd_validate,
               "seed-lootguide": cmd_seed_lootguide, "check": cmd_check, "build": cmd_build,
               "xref": cmd_xref, "apply": cmd_apply, "prune": cmd_prune}[args.command]
    sys.exit(handler(args) or 0)


if __name__ == "__main__":
    main()
