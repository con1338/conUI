#!/usr/bin/env python3
"""Export the tables the loot data generators read from a classic-db built
in MariaDB (tools/lootdata/build_db.sh) into a snapshot folder:

  <snap>/<db>.<table>.tsv.gz    one file per table (db: world, de, zh)
  <snap>/meta.json              commit, date, server, tables with columns and rows

  python3 tools/lootdata/export.py --commit <sha> --date <yyyy-mm-dd> \\
      --world lootdata_world --de lootdata_de --zh lootdata_zh <snap>

The client command comes from LOOTDATA_MYSQL_ARGV (one argument per line,
as build_db.sh passes it) or LOOTDATA_MYSQL (split like a shell would),
default "mariadb -uroot".

TSV: a header line with the column names, then one line per row, ordered by
the primary key and then every other column, so the same database gives the
same bytes. In a cell, NULL is \\N and a backslash, tab, line feed, carriage
return or NUL is written \\\\, \\t, \\n, \\r, \\0 (tools/lootdata/gen/common.py
reads them back). Numbers stay as the server writes them (FLOAT 7.5472). The
gzip files carry no name and no time.
"""
import argparse
import gzip
import json
import os
import shlex
import subprocess
import sys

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
DATABASES = {"world": WORLD_TABLES, "de": LOCALE_TABLES, "zh": LOCALE_TABLES}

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


def main(argv=None):
    parser = argparse.ArgumentParser(description="Export classic-db tables to a loot data snapshot.")
    parser.add_argument("snapshot", help="folder to write (created; old .tsv.gz files in it are replaced)")
    parser.add_argument("--commit", required=True, help="classic-db commit the database was built from")
    parser.add_argument("--date", required=True, help="that commit's date, YYYY-MM-DD (LD.build)")
    parser.add_argument("--world", default="lootdata_world")
    parser.add_argument("--de", default="lootdata_de")
    parser.add_argument("--zh", default="lootdata_zh")
    args = parser.parse_args(argv)
    base = client()
    names = {"world": args.world, "de": args.de, "zh": args.zh}
    os.makedirs(args.snapshot, exist_ok=True)
    for name in os.listdir(args.snapshot):
        if name.endswith(".tsv.gz") or name == "meta.json":
            os.remove(os.path.join(args.snapshot, name))
    server = next(query(base, "SELECT VERSION()"))[0]
    meta = {"format": 1, "source": "cmangos/classic-db", "commit": args.commit, "date": args.date,
            "server": server, "tables": {}}
    for short, tables in DATABASES.items():
        for table in tables:
            path = os.path.join(args.snapshot, "%s.%s.tsv.gz" % (short, table))
            meta["tables"]["%s.%s" % (short, table)] = info = export_table(base, names[short], table, path)
            print("  %s.%s: %d rows" % (short, table, info["rows"]))
    with open(os.path.join(args.snapshot, "meta.json"), "w", encoding="utf-8", newline="\n") as fh:
        json.dump(meta, fh, indent=1, sort_keys=True, ensure_ascii=False)
        fh.write("\n")
    print("%d tables, %d rows" % (len(meta["tables"]), sum(t["rows"] for t in meta["tables"].values())))
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except RuntimeError as exc:
        print("error: %s" % exc, file=sys.stderr)
        sys.exit(2)
