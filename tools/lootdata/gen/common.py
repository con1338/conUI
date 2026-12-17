"""What the loot data generators share: the snapshot reader, the first line
of every file and the Lua output.

A generator is a module with
  NAME      short name for --only (e.g. "core")
  OUTPUTS   the files it writes, relative to the data folder (EldoUI_LootData)
  TABLES    the snapshot tables it reads ("world.item_template", "de.locales_item")
  generate(snap, data) -> {path: text}
            data(path) is the text of another output: what this run made of
            it, else the file in the data folder
  warnings(snap, data) -> [text]
            optional: hand-kept input that no longer fits (data as above,
            with what this run made)

An error a generator can name (a table, a column or a data file it needs
is missing, an override is broken) is a LootDataError: generate.py prints
its message and ends with exit code 2.

Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md).
"""
import gzip
import json
import math
import os
import re
import zlib

GENERATOR = "tools/lootdata/generate.py"


class LootDataError(Exception):
    """An error generate.py reports with its message alone (exit code 2)."""


class MissingTable(LootDataError):
    """The snapshot lacks a table or a file of it cannot be read."""


class MissingColumn(MissingTable):
    """A table of the snapshot lacks a column a generator reads."""


class OverrideError(LootDataError):
    """A file in tools/lootdata/overrides/ is missing, not JSON or does not
    fit its schema (gen/overrides.py)."""


class InputError(LootDataError):
    """A data file this run reads is not usable (a generator reads the file
    of one that runs after it, a rule finds no data to work with)."""


# Shared by the generators: what counts as gear and which object is a chest.
NOT_GEAR = {0, 4, 18, 19, 24}  # InventoryType: no slot, shirt, bag, tabard, ammo
CHEST = 3                      # gameobject type GAMEOBJECT_TYPE_CHEST: data1 is the loot table

# Height counts twice when a spawn or a pack is matched to the nearest boss
# (instances: the wing of a creature; routes: the wing of a spawn and the
# segment of a pack). The routes need 2.0 to 2.0026; the instances alone
# would take 1.29 to 2.003 (README, Routes.lua and "Bekannte Eigenheiten").
Z_WEIGHT = 2.0


def weighted(a, b):
    """sqrt(dx^2 + dy^2 + (Z_WEIGHT dz)^2) of two (x, y, z)."""
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (Z_WEIGHT * (a[2] - b[2])) ** 2)


def group_fill(entries, picks):
    """Expected copies of each entry when a spawn group fills `picks` of its
    points from its random entries (spawn_group_entry), by the rules of the
    CMaNGOS classic core (mangos-classic Maps/SpawnGroup.cpp Spawn and
    GetEligibleEntry), one point after the other:

    - while an entry still lacks its MinCount, the point takes one of
      those entries, each alike;
    - else a roll of 1 to 100 goes over the entries with a Chance, in the
      group's order, that still have room (MaxCount, 0 = no limit): the
      first whose Chance covers the rest of the roll;
    - what the roll leaves goes to the entries without a Chance that still
      have room, each alike; with none, the point stays empty, and the
      next point rolls again from the same state (Spawn goes on with the
      next guid).

    entries: [(entry, MinCount, MaxCount, Chance)] in the group's order.
    Returns {entry: Fraction}; the values add up to `picks` unless points
    stay empty."""
    from fractions import Fraction
    n = len(entries)
    explicit = [i for i in range(n) if entries[i][3]]
    equal = [i for i in range(n) if not entries[i][3]]
    zero = (Fraction(0),) * n
    memo = {}

    def fill(room, short, left):
        if left == 0:
            return zero
        key = (room, short, left)
        if key in memo:
            return memo[key]
        outcomes = []
        lacking = [i for i in range(n) if short[i]]
        if lacking:
            outcomes = [(Fraction(1, len(lacking)), i) for i in lacking]
        else:
            used = 0
            for i in explicit:
                if room[i]:
                    share = max(0, min(used + entries[i][3], 100) - min(used, 100))
                    used += entries[i][3]
                    if share:
                        outcomes.append((Fraction(share, 100), i))
            rest = Fraction(1) - sum(p for p, _ in outcomes)
            open_ = [i for i in equal if room[i]]
            if rest > 0 and open_:
                outcomes += [(rest / len(open_), i) for i in open_]
        total = [Fraction(0)] * n
        empty = Fraction(1) - sum(p for p, _ in outcomes)
        if empty > 0 and outcomes:
            after = fill(room, short, left - 1)
            for j in range(n):
                total[j] += empty * after[j]
        for p, i in outcomes:
            after = fill(room[:i] + (max(0, room[i] - 1),) + room[i + 1:],
                         short[:i] + (max(0, short[i] - 1),) + short[i + 1:], left - 1)
            total[i] += p
            for j in range(n):
                total[j] += p * after[j]
        memo[key] = tuple(total)
        return memo[key]

    room = tuple(min(e[2], picks) if e[2] else picks for e in entries)
    short = tuple(e[1] for e in entries)
    result = {}
    for (entry, _lo, _hi, _chance), copies in zip(entries, fill(room, short, picks)):
        result[entry] = result.get(entry, Fraction(0)) + copies
    return result


def int_(row, column):
    """A cell as an int (None and "" count as 0, 7.0 is 7)."""
    return int(num(row[column]))


# ----------------------------------------------------------------------
# Snapshot (tools/lootdata/export.py writes it)
# ----------------------------------------------------------------------
_ESCAPES = {"\\": "\\", "t": "\t", "n": "\n", "r": "\r", "0": "\0"}
_ESCAPE_RE = re.compile(r"\\(.)")


def escape(value):
    """A cell as export.py writes it: None is \\N."""
    if value is None:
        return "\\N"
    return (value.replace("\\", "\\\\").replace("\t", "\\t").replace("\n", "\\n").replace("\r", "\\r")
            .replace("\0", "\\0"))


def unescape(cell):
    """A cell back to its value: \\N is None."""
    if cell == "\\N":
        return None
    if "\\" not in cell:
        return cell
    return _ESCAPE_RE.sub(lambda m: _ESCAPES.get(m.group(1), m.group(0)), cell)


class Row(dict):
    """A row of a table: {column: value}. A column the table lacks is a
    MissingColumn, not a KeyError (the snapshot is at fault, not the code)."""
    table = "?"

    def __missing__(self, column):
        raise MissingColumn("%s has no column %s; rebuild the snapshot (tools/lootdata/build_db.sh) or check "
                            "export.py and the generator that reads it" % (self.table, column))


class Snapshot:
    """The tables of one snapshot folder, read once each. A table is
    "<db>.<table>"; a bare name means "world.<name>". Cells are text, NULL
    is None. Reads <name>.tsv.gz, or <name>.tsv (the test fixtures)."""

    def __init__(self, path):
        self.path = path
        self._rows = {}
        try:
            with open(os.path.join(path, "meta.json"), encoding="utf-8") as fh:
                self.meta = json.load(fh)
        except OSError as exc:
            raise MissingTable("%s: no meta.json; build the snapshot with tools/lootdata/build_db.sh (%s)"
                               % (path, exc.strerror))
        except ValueError as exc:
            raise MissingTable("%s/meta.json is not JSON (%s); rebuild the snapshot" % (path, exc))
        if not isinstance(self.meta, dict):
            raise MissingTable("%s/meta.json is not an object; rebuild the snapshot" % path)
        for key in ("commit", "date", "source"):
            if not isinstance(self.meta.get(key), str) or not self.meta.get(key):
                raise MissingTable("%s/meta.json: no %s" % (path, key))

    @property
    def commit(self):
        return self.meta["commit"]

    @staticmethod
    def full_name(name):
        return name if "." in name else "world." + name

    def _open(self, name):
        base = os.path.join(self.path, name)
        if os.path.exists(base + ".tsv.gz"):
            return gzip.open(base + ".tsv.gz", "rt", encoding="utf-8", newline="\n")
        if os.path.exists(base + ".tsv"):
            return open(base + ".tsv", encoding="utf-8", newline="\n")
        raise MissingTable("%s: no table %s in the snapshot" % (self.path, name))

    def _read(self, name):
        name = self.full_name(name)
        if name not in self._rows:
            try:
                with self._open(name) as fh:
                    first = fh.readline()
                    if not first.endswith("\n"):
                        raise MissingTable("%s: %s has no header line" % (self.path, name))
                    header = first.rstrip("\n").split("\t")
                    rows = []
                    for number, line in enumerate(fh, 2):
                        cells = line.rstrip("\n").split("\t")
                        if len(cells) != len(header):
                            raise MissingTable("%s line %d: %d cells for %d columns"
                                               % (name, number, len(cells), len(header)))
                        rows.append([unescape(c) for c in cells])
            except (OSError, EOFError, UnicodeDecodeError, zlib.error) as exc:
                # A cut or broken .tsv.gz (gzip.BadGzipFile is an OSError).
                raise MissingTable("%s: %s cannot be read (%s: %s); rebuild the snapshot"
                                   % (self.path, name, type(exc).__name__, exc))
            row_type = type("Row", (Row,), {"table": name})
            self._rows[name] = (header, rows, row_type)
        return self._rows[name]

    def columns(self, name):
        return list(self._read(name)[0])

    def rows(self, name):
        """[{column: value}]"""
        header, rows, row_type = self._read(name)
        return [row_type(zip(header, row)) for row in rows]

    def by_key(self, name, key="entry"):
        return {int(row[key]): row for row in self.rows(name)}


def num(value):
    """A cell as a number (None and "" count as 0)."""
    if value is None or value == "":
        return 0
    try:
        return int(value)
    except ValueError:
        return float(value)


# ----------------------------------------------------------------------
# Output
# ----------------------------------------------------------------------
def header(commit):
    """The first line of every generated file. EldoUI's own files name
    tools/lootdata/gen_lootdata.py here; it is the one line that may differ."""
    return ("-- Generated by %s from cmangos/classic-db @ %s. Licensed GPL-3.0-or-later. "
            "Classic values; WoW: Forever may differ." % (GENERATOR, commit))


# The first line of our files and of EldoUI's (tools/lootdata/gen_lootdata.py):
# both name the classic-db commit after "@".
_HEADER_COMMIT = re.compile(r"-- Generated by \S+ from cmangos/classic-db @ ([0-9a-f]{7,40})\b")


def header_commit(text):
    """The classic-db commit the first line of a data file names, or None."""
    match = _HEADER_COMMIT.match(text.split("\n", 1)[0])
    return match.group(1) if match else None


def same_commit(a, b):
    """Do two commit ids (full or short) name the same commit?"""
    return bool(a) and bool(b) and (a.startswith(b) or b.startswith(a))


def lua_string(text):
    """A Lua string literal in double quotes."""
    return '"%s"' % (text.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "\\r"))


def lua_number(value):
    """A number as the data files write it: integers without a point, other
    values in the shortest form that reads back the same (2.9, 0.05)."""
    if isinstance(value, bool):
        raise TypeError("a bool is not a number")
    if isinstance(value, float):
        if value != value or value in (float("inf"), float("-inf")):
            raise ValueError("no Lua literal for %r" % value)
        if value.is_integer():
            return str(int(value))
        text = repr(value)
        if "e" in text or "E" in text:
            text = ("%.17f" % value).rstrip("0").rstrip(".")
        return text
    return str(int(value))


_LUA_KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local",
                 "nil", "not", "or", "repeat", "return", "then", "true", "until", "while"}
_NAME_RE = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")


def lua_key(key):
    if isinstance(key, str):
        return key if _NAME_RE.match(key) and key not in _LUA_KEYWORDS else "[%s]" % lua_string(key)
    return "[%s]" % lua_number(key)


def _sort_key(key):
    # Numbers before names, each in its own order.
    return (0, key, "") if isinstance(key, (int, float)) else (1, 0, key)


def lua_value(value):
    """A value as a Lua literal on one line: dicts with sorted keys
    ({a=1,b="x"}), lists in their order ({1,2}), no spaces."""
    if value is None:
        return "nil"
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, (int, float)):
        return lua_number(value)
    if isinstance(value, str):
        return lua_string(value)
    if isinstance(value, dict):
        return "{%s}" % ",".join("%s=%s" % (lua_key(k), lua_value(value[k])) for k in sorted(value, key=_sort_key))
    if isinstance(value, (list, tuple)):
        return "{%s}" % ",".join(lua_value(v) for v in value)
    raise TypeError("no Lua literal for %r" % (value,))


def lua_assign(name, value):
    """`LD.<name> = <value>` on one line."""
    return "LD.%s = %s" % (name, lua_value(value))


# ----------------------------------------------------------------------
# Reading the data files
# ----------------------------------------------------------------------
def read(folder, rel):
    with open(os.path.join(folder, rel), encoding="utf-8", newline="\n") as fh:
        return fh.read()


def count_entries(text, name):
    """How many entries the block `LD.<name> = {` ... `}` holds: the data
    files write one entry per line and close the block with `}` alone.
    ValueError when the file has no such block."""
    start = "LD.%s = {" % name
    lines = text.split("\n")
    for i, line in enumerate(lines):
        if line == start:
            count = 0
            for entry in lines[i + 1:]:
                if entry == "}":
                    return count
                if entry.strip() and not entry.startswith("--"):
                    count += 1
            break
        if line.startswith(start) and line.endswith("}"):
            raise ValueError("LD.%s is on one line; count_entries reads blocks" % name)
    raise ValueError("no block LD.%s" % name)
