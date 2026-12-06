#!/usr/bin/env python3
"""Export the tables the loot data generators read from a classic-db built
in MariaDB (tools/lootdata/build_db.sh) into a snapshot folder:

  <snap>/<db>.<table>.tsv.gz    one file per table (db: world, de)
  <snap>/client.<table>.tsv.gz  client tables classic-db lacks (CLIENT_TABLES),
                                from wago.tools (wow_classic_era, CLIENT_BUILD)
  <snap>/meta.json              commit, date, server, client build and the
                                sha256 of each client table, tables with
                                columns and rows

  python3 tools/lootdata/export.py --commit <sha> --date <yyyy-mm-dd> \\
      --world lootdata_world --de lootdata_de <snap>

--client-csv <folder> reads <folder>/<table>.csv instead of wago.tools (no
network; the CSV as wago.tools gives it). --fetch-client <folder> only gets
the client tables, checks them and writes <folder>/<table>.csv plus
client.json (the build); build_db.sh runs it first, so a network or content
error comes before the long database build, and passes the folder on with
--client-csv. A --client-csv folder with a client.json must name the same
build.

Every client table is checked before it is used: the exact header
(CLIENT_HEADERS), at least one row, every cell a whole number (a table with
text columns keeps only the CLIENT_KEEP ones, read as CSV), no ID twice,
and the sha256 of its rows (CLIENT_SHA256, per table and build; the text
with \\n line ends, without a BOM and empty lines). The hash goes into
meta.json. Another hash is an error: wago.tools re-exported the table or
the build changed. Look at the rows, and if they are right, set the new
hash in CLIENT_SHA256 on purpose.

Exit codes: 0 written; 2 any error (the snapshot folder is left as it was:
the tables are written to a temporary folder next to it and moved in only
when every one of them is done).

The client command comes from LOOTDATA_MYSQL_ARGV (one argument per line,
as build_db.sh passes it) or LOOTDATA_MYSQL (split like a shell would),
default "mariadb -uroot".

TSV: a header line with the column names, then one line per row, ordered by
the primary key and then every other column, so the same database gives the
same bytes. In a cell, NULL is \\N and a backslash, tab, line feed, carriage
return or NUL is written \\\\, \\t, \\n, \\r, \\0 (tools/lootdata/gen/common.py
reads them back). Numbers stay as the server writes them (FLOAT 7.5472). The
gzip files carry no name and no time.

Licensed Apache-2.0 like the rest of conUI; the snapshot it writes is
classic-db's data, GPL-3.0 (tools/lootdata/README.md).
"""
import argparse
import csv
import gzip
import hashlib
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import traceback
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), "forever"))
import wago  # noqa: E402  tools/forever/wago.py: retries and a pause between requests

# The tables the generators read or may read (BAUPLAN.md); rather one too many.
WORLD_TABLES = [
    "areatrigger_involvedrelation", "areatrigger_teleport", "conditions",
    "creature", "creature_addon", "creature_battleground", "creature_conditional_spawn",
    "creature_involvedrelation", "creature_linking", "creature_linking_template", "creature_loot_template",
    "creature_movement", "creature_movement_template", "creature_onkill_reputation", "creature_questrelation",
    "creature_spawn_data", "creature_spawn_data_template", "creature_spawn_entry", "creature_spell_list",
    "creature_spell_list_entry", "creature_template", "creature_template_addon", "creature_template_spells",
    "creature_zone",
    "db_version", "disenchant_loot_template", "fishing_loot_template",
    "game_event", "game_event_creature", "game_event_creature_data", "game_event_gameobject", "game_event_mail",
    "game_event_quest", "game_event_time",
    "gameobject", "gameobject_addon", "gameobject_battleground", "gameobject_involvedrelation",
    "gameobject_loot_template", "gameobject_questrelation", "gameobject_spawn_entry", "gameobject_template",
    "gameobject_zone",
    "instance_dungeon_encounters", "instance_encounters", "instance_template",
    "item_enchantment_template", "item_loot_template", "item_required_target", "item_template",
    "mail_loot_template", "npc_trainer", "npc_trainer_template", "npc_vendor", "npc_vendor_template",
    "pickpocketing_loot_template",
    "pool_creature", "pool_creature_template", "pool_gameobject", "pool_gameobject_template", "pool_pool",
    "pool_template",
    "quest_template", "reference_loot_template", "reference_loot_template_names",
    "skill_fishing_base_level", "skinning_loot_template",
    "spawn_group", "spawn_group_entry", "spawn_group_formation", "spawn_group_linked_group", "spawn_group_spawn",
    "spawn_group_squad",
    "spell_chain", "spell_learn_spell", "spell_loot_template", "spell_template",
    "waypoint_path", "waypoint_path_name", "world_template",
]
LOCALE_TABLES = ["locales_creature", "locales_gameobject", "locales_item", "locales_quest"]
DATABASES = {"world": WORLD_TABLES, "de": LOCALE_TABLES}

# Client tables (DBC/DB2) the loot data needs and classic-db does not have:
# CreatureSpellData (a tamed beast's pet spells, LD.tameSpells) and
# FactionTemplate (how each side's players see a creature's faction,
# LD.goldMobs; creature_template.Faction is a FactionTemplate ID). The Classic
# Era client; any build since 1.13 has the same rows for classic-db's beasts.
# For FactionTemplate, WoW: Forever 1.60.1.71309 has all 264 IDs classic-db's
# creatures use; 4 of them differ from Classic Era (Forever adds enemies of
# its own factions and the centaur clans to each other), and none of the 4
# changes how Horde or Alliance see a creature (tools/lootdata/README.md).
# AreaTable (the zone of a subzone, LD.goldFish: the core falls back from a
# subzone to its zone for the fishing skill and loot; only ID, ContinentID
# and ParentAreaID are kept, CLIENT_KEEP). WoW: Forever 1.60.1.71309 has
# every area classic-db's fishing tables name, with the same ContinentID and
# ParentAreaID.
CLIENT_TABLES = ["CreatureSpellData", "FactionTemplate", "AreaTable"]
CLIENT_PRODUCT = "wow_classic_era"
CLIENT_BUILD = "1.15.9.70576"
CLIENT_HEADERS = {
    "CreatureSpellData": "ID,Spells_0,Spells_1,Spells_2,Spells_3,Availability_0,Availability_1,Availability_2,"
                         "Availability_3",
    "FactionTemplate": "ID,Faction,Flags,FactionGroup,FriendGroup,EnemyGroup,Enemies_0,Enemies_1,Enemies_2,Enemies_3,"
                       "Enemies_4,Enemies_5,Enemies_6,Enemies_7,Friend_0,Friend_1,Friend_2,Friend_3,Friend_4,Friend_5,"
                       "Friend_6,Friend_7",
    "AreaTable": "ID,ZoneName,AreaName_lang,ContinentID,ParentAreaID,AreaBit,SoundProviderPref,"
                 "SoundProviderPrefUnderwater,AmbienceID,UwAmbience,ZoneMusic,UwZoneMusic,ExplorationLevel,IntroSound,"
                 "UwIntroSound,FactionGroupMask,Ambient_multiplier,MountFlags,PvpCombatWorldStateID,"
                 "WildBattlePetLevelMin,WildBattlePetLevelMax,WindSettingsID,Flags_0,Flags_1,LiquidTypeID_0,"
                 "LiquidTypeID_1,LiquidTypeID_2,LiquidTypeID_3",
}
# The columns a client table with text in it keeps (the others are checked
# by the header and the hash only). A table not named here keeps every
# column, and every cell must be a whole number.
CLIENT_KEEP = {"AreaTable": ["ID", "ContinentID", "ParentAreaID"]}
# sha256 of client_rows_text() per (table, build). Change it only after
# looking at the new rows (module docstring).
CLIENT_SHA256 = {
    ("CreatureSpellData", "1.15.9.70576"): "2d8bbbc2476251e97cbbc7a245d32da6ffb3f93a2ca63d6143a5ba12a40a4ed1",
    ("FactionTemplate", "1.15.9.70576"): "9dfeedd9b266ff0fd900af7e2974b48cbec545b55a3692d317aeba3511c81151",
    ("AreaTable", "1.15.9.70576"): "2d7dbadd2f9dc005cd2b8139b50db18bb26cecb61ee2551edcc755d63e01ec41",
}
NUMBER = re.compile(r"-?[0-9]+")

STRING_TYPES = {"char", "varchar", "tinytext", "text", "mediumtext", "longtext", "enum", "set",
                "binary", "varbinary", "tinyblob", "blob", "mediumblob", "longblob"}


def client():
    argv = os.environ.get("LOOTDATA_MYSQL_ARGV")
    if argv:
        return [a for a in argv.split("\n") if a]
    return shlex.split(os.environ.get("LOOTDATA_MYSQL", "mariadb -uroot"))


def query(base, sql):
    """The rows of a query as lists of cells (text as the client gives it with
    --raw: no escaping, so the query must escape tabs and line ends itself)."""
    proc = subprocess.Popen(base + ["--default-character-set=utf8mb4", "--raw", "-B", "-N", "-e", sql],
                            stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    for line in proc.stdout:
        yield line.rstrip(b"\n").decode("utf-8", "surrogateescape").split("\t")
    err = proc.stderr.read().decode("utf-8", "replace")
    if proc.wait() != 0:
        raise RuntimeError("query failed: %s\n%s" % (sql[:200], err))


def sql_text(value):
    return "'%s'" % value.replace("\\", "\\\\").replace("'", "\\'")


def columns(base, db, table):
    """[(name, type)] in table order, and the primary key's columns."""
    cols = list(query(base, "SELECT COLUMN_NAME, DATA_TYPE FROM information_schema.COLUMNS WHERE TABLE_SCHEMA=%s "
                            "AND TABLE_NAME=%s ORDER BY ORDINAL_POSITION" % (sql_text(db), sql_text(table))))
    key = [r[0] for r in query(base, "SELECT COLUMN_NAME FROM information_schema.STATISTICS WHERE TABLE_SCHEMA=%s "
                                     "AND TABLE_NAME=%s AND INDEX_NAME='PRIMARY' ORDER BY SEQ_IN_INDEX"
                               % (sql_text(db), sql_text(table)))]
    return [(name, typ.lower()) for name, typ in cols], key


def select(db, table, cols, key):
    """The query for one table: strings escaped by the server, rows in a fixed order."""
    exprs, order = [], []
    kinds = dict(cols)
    for name, typ in cols:
        q = "`%s`" % name
        if typ in STRING_TYPES:
            exprs.append("IF(%s IS NULL,'\\\\N',REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(%s,'\\\\','\\\\\\\\'),"
                         "'\\t','\\\\t'),'\\n','\\\\n'),'\\r','\\\\r'),CHAR(0),'\\\\0'))" % (q, q))
        else:
            exprs.append(q)
    for name in key + [n for n, _t in cols if n not in key]:
        order.append("BINARY `%s`" % name if kinds[name] in STRING_TYPES else "`%s`" % name)
    return "SELECT %s FROM `%s`.`%s` ORDER BY %s" % (",".join(exprs), db, table, ",".join(order))


def export_table(base, db, table, path):
    cols, key = columns(base, db, table)
    if not cols:
        raise RuntimeError("%s.%s: no such table" % (db, table))
    numeric = [typ not in STRING_TYPES for _n, typ in cols]
    rows = 0
    with open(path, "wb") as raw, gzip.GzipFile(filename="", mode="wb", fileobj=raw, mtime=0, compresslevel=9) as gz:
        gz.write(("\t".join(n for n, _t in cols) + "\n").encode("utf-8"))
        for cells in query(base, select(db, table, cols, key)):
            if len(cells) != len(cols):
                raise RuntimeError("%s.%s: %d cells for %d columns" % (db, table, len(cells), len(cols)))
            cells = ["\\N" if num and cell == "NULL" else cell for num, cell in zip(numeric, cells)]
            gz.write(("\t".join(cells) + "\n").encode("utf-8", "surrogateescape"))
            rows += 1
    return {"columns": [n for n, _t in cols], "key": key, "rows": rows}


class ExportError(RuntimeError):
    pass


def client_csv(table, build, folder=None, client=None):
    """The CSV text of a client table: from folder/<table>.csv, else from
    wago.tools for the build."""
    if folder:
        path = os.path.join(folder, table + ".csv")
        try:
            with open(path, encoding="utf-8-sig", newline="") as fh:
                return fh.read()
        except OSError as exc:
            raise ExportError("%s: cannot be read (%s); --client-csv needs <folder>/<table>.csv"
                              % (path, exc.strerror or exc))
        except UnicodeDecodeError as exc:
            raise ExportError("%s: not UTF-8 (%s)" % (path, exc))
    path = "/db2/%s/csv?%s" % (urllib.parse.quote(table), urllib.parse.urlencode({"build": build}))
    try:
        body = (client or wago.Client()).get(path)
    except wago.WagoError as exc:
        raise ExportError("%s (%s). Without wago.tools: put the table of build %s in <folder>/%s.csv and run "
                          "build_db.sh with LOOTDATA_CLIENT_CSV=<folder> (export.py: --client-csv <folder>); "
                          "tools/lootdata/README.md" % (wago_problem(exc), exc, build, table))
    if body is None:
        raise ExportError("wago.tools%s: not found (build %s has no table %s?)" % (path, build, table))
    try:
        return body.decode("utf-8-sig")
    except UnicodeDecodeError as exc:
        raise ExportError("wago.tools%s: not UTF-8 (%s)" % (path, exc))


def wago_problem(exc):
    """What a wago.WagoError means, in words: refused (HTTP 4xx such as 403),
    rate limit (429), the server's own error (5xx), or not reachable."""
    status = getattr(exc, "status", None)
    match = re.search(r"HTTP (\d{3})$", str(exc))
    code = status or (int(match.group(1)) if match else None)
    if code == 429:
        return "wago.tools answers HTTP 429: too many requests, try again later"
    if code and code >= 500:
        return "wago.tools answers HTTP %d: an error on its side, try again later" % code
    if code:
        return "wago.tools refuses the request with HTTP %d" % code
    return "wago.tools is not reachable or does not answer"


def client_lines(text):
    """The non-empty lines of a client CSV, with \n or \r\n line ends."""
    return [line for line in text.replace("\r\n", "\n").split("\n") if line]


def client_rows_text(text):
    """The text the hash covers: the lines joined with \n, one at the end."""
    return "".join(line + "\n" for line in client_lines(text))


def client_sha256(text):
    return hashlib.sha256(client_rows_text(text).encode("utf-8")).hexdigest()


def check_client(table, build, text):
    """[header, rows] of a client table's CSV after every check (module
    docstring); ExportError for the first one that fails."""
    lines = client_lines(text)
    want = CLIENT_HEADERS.get(table)
    if want is None:
        raise ExportError("%s: no expected header in CLIENT_HEADERS (export.py)" % table)
    if not lines or lines[0] != want:
        raise ExportError("%s: header %r, expected %r" % (table, lines[0][:200] if lines else "", want))
    header = want.split(",")
    keep = CLIENT_KEEP.get(table)
    if keep:
        # Text columns may hold commas in quotes: read as CSV, keep the number columns.
        at = [header.index(name) for name in keep]
        rows = []
        for cells in csv.reader(lines[1:]):
            if len(cells) != len(header):
                raise ExportError("%s: a row that is not %d columns: %s" % (table, len(header), ",".join(cells)))
            rows.append([cells[i] for i in at])
        header = list(keep)
    else:
        rows = [line.split(",") for line in lines[1:]]
    if not rows:
        raise ExportError("%s: no rows (only the header)" % table)
    seen = set()
    for cells in rows:
        if len(cells) != len(header) or not all(NUMBER.fullmatch(c) for c in cells):
            raise ExportError("%s: a row that is not %d whole numbers: %s" % (table, len(header), ",".join(cells)))
        if cells[0] in seen:
            raise ExportError("%s: ID %s twice" % (table, cells[0]))
        seen.add(cells[0])
    digest = client_sha256(text)
    expected = CLIENT_SHA256.get((table, build))
    if expected is None:
        raise ExportError("%s: no sha256 for build %s in CLIENT_SHA256 (export.py); the rows hash to %s. Check them "
                          "and add that hash on purpose." % (table, build, digest))
    if digest != expected:
        raise ExportError("%s (build %s): sha256 %s, expected %s. wago.tools re-exported the table or it is not "
                          "the one for this build. Look at the rows; if they are right, set CLIENT_SHA256[(%r, %r)] "
                          "in tools/lootdata/export.py to the new hash on purpose. Until then, a CSV with the old "
                          "rows goes in with LOOTDATA_CLIENT_CSV=<folder> (build_db.sh)."
                          % (table, build, digest, expected, table, build))
    return header, rows


def export_client(table, build, text, path):
    """A checked client table as a snapshot table, rows by ID."""
    header, rows = check_client(table, build, text)
    rows.sort(key=lambda cells: int(cells[0]))
    with open(path, "wb") as raw, gzip.GzipFile(filename="", mode="wb", fileobj=raw, mtime=0, compresslevel=9) as gz:
        for cells in [header] + rows:
            gz.write(("\t".join(cells) + "\n").encode("utf-8"))
    return {"columns": header, "key": [header[0]], "rows": len(rows)}


def read_client_build(folder):
    """The build a --client-csv folder's client.json names, or None without one."""
    path = os.path.join(folder, "client.json")
    if not os.path.exists(path):
        return None
    try:
        with open(path, encoding="utf-8") as fh:
            info = json.load(fh)
        return str(info["build"])
    except (OSError, ValueError, KeyError, TypeError) as exc:
        raise ExportError("%s: not a client.json with a build (%s)" % (path, exc))


def client_tables(build, folder=None):
    """{table: checked CSV text} of every client table."""
    if folder:
        named = read_client_build(folder)
        if named is not None and named != build:
            raise ExportError("%s/client.json is for build %s, the export for %s (--client-build)"
                              % (folder, named, build))
    connection = None if folder else wago.Client()
    out = {}
    for table in CLIENT_TABLES:
        text = client_csv(table, build, folder, connection)
        check_client(table, build, text)
        out[table] = text
    return out


def fetch_client(folder, build, source=None):
    """--fetch-client: the checked client tables to folder/<table>.csv and client.json."""
    tables = client_tables(build, source)
    os.makedirs(folder, exist_ok=True)
    for table, text in tables.items():
        with open(os.path.join(folder, table + ".csv"), "w", encoding="utf-8", newline="") as fh:
            fh.write(text)
        print("  client.%s: %d rows, sha256 %s" % (table, len(client_lines(text)) - 1, client_sha256(text)))
    with open(os.path.join(folder, "client.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump({"build": build, "product": CLIENT_PRODUCT}, fh, indent=1, sort_keys=True)
        fh.write("\n")


def replace_into(work, target):
    """Move the finished export from work into target: every file of it
    replaces its namesake, meta.json last; *.tsv.gz files target has and the
    export does not are removed."""
    os.makedirs(target, exist_ok=True)
    names = sorted(os.listdir(work))
    for name in os.listdir(target):
        if name.endswith(".tsv.gz") and name not in names:
            os.remove(os.path.join(target, name))
    for name in [n for n in names if n != "meta.json"] + ["meta.json"]:
        os.replace(os.path.join(work, name), os.path.join(target, name))


def main(argv=None):
    parser = argparse.ArgumentParser(description="Export classic-db tables to a loot data snapshot.")
    parser.add_argument("snapshot", nargs="?", help="folder to write (created; its .tsv.gz files and meta.json are "
                                                    "replaced once the export is done)")
    parser.add_argument("--commit", help="classic-db commit the database was built from")
    parser.add_argument("--date", help="that commit's date, YYYY-MM-DD (LD.build)")
    parser.add_argument("--world", default="lootdata_world")
    parser.add_argument("--de", default="lootdata_de")
    parser.add_argument("--client-build", default=CLIENT_BUILD, help="wow_classic_era build of the client tables")
    parser.add_argument("--client-csv", help="folder with <table>.csv for the client tables (instead of wago.tools)")
    parser.add_argument("--fetch-client", metavar="FOLDER",
                        help="only get and check the client tables, write them to FOLDER (no database)")
    args = parser.parse_args(argv)
    if args.fetch_client:
        fetch_client(args.fetch_client, args.client_build, args.client_csv)
        return 0
    if not (args.snapshot and args.commit and args.date):
        parser.error("the snapshot folder, --commit and --date are needed (or --fetch-client)")
    clients = client_tables(args.client_build, args.client_csv)
    base = client()
    names = {"world": args.world, "de": args.de}
    target = os.path.abspath(args.snapshot)
    os.makedirs(os.path.dirname(target), exist_ok=True)
    work = tempfile.mkdtemp(prefix=".%s.export-" % os.path.basename(target), dir=os.path.dirname(target))
    try:
        server = next(query(base, "SELECT VERSION()"))[0]
        meta = {"format": 1, "source": "cmangos/classic-db", "commit": args.commit, "date": args.date,
                "server": server, "client": {"product": CLIENT_PRODUCT, "build": args.client_build, "sha256": {}},
                "tables": {}}
        for short, tables in DATABASES.items():
            for table in tables:
                path = os.path.join(work, "%s.%s.tsv.gz" % (short, table))
                meta["tables"]["%s.%s" % (short, table)] = info = export_table(base, names[short], table, path)
                print("  %s.%s: %d rows" % (short, table, info["rows"]))
        for table, text in clients.items():
            path = os.path.join(work, "client.%s.tsv.gz" % table)
            meta["tables"]["client.%s" % table] = info = export_client(table, args.client_build, text, path)
            meta["client"]["sha256"][table] = client_sha256(text)
            print("  client.%s: %d rows" % (table, info["rows"]))
        with open(os.path.join(work, "meta.json"), "w", encoding="utf-8", newline="\n") as fh:
            json.dump(meta, fh, indent=1, sort_keys=True, ensure_ascii=False)
            fh.write("\n")
        replace_into(work, target)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    print("%d tables, %d rows" % (len(meta["tables"]), sum(t["rows"] for t in meta["tables"].values())))
    return 0


def run(argv=None):
    """main() with the exit codes: 2 for every error, the message alone for
    the ones export.py names, with the traceback for anything else."""
    try:
        return main(argv)
    except RuntimeError as exc:  # ExportError, query failures, wago.WagoError
        print("error: %s" % exc, file=sys.stderr)
        return 2
    except Exception as exc:  # noqa: BLE001
        traceback.print_exc()
        print("error: unexpected %s: %s; the snapshot folder is unchanged" % (type(exc).__name__, exc),
              file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(run())
