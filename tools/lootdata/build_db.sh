#!/usr/bin/env bash
# Build cmangos/classic-db in MariaDB and export the snapshot the loot data
# generators read (tools/lootdata/generate.py --db <snapshot-dir>).
#
#   tools/lootdata/build_db.sh <classic-db-checkout> <snapshot-dir>
#
# Load order (what EldoUI_LootData was made from, see BAUPLAN.md):
#   1. Full_DB/*.sql.gz, Updates/[0-9]*.sql, Updates/Instances/[0-9]*.sql
#      into the world database; the first error stops the build.
#   2. locales/German/*.sql into its own database, then
#      locales/OtherLocales_cmangos_fixes.sql; locales/Chinese/*.sql into a
#      third one (German and Chinese insert the same keys). Both with
#      utf8mb4 and --force; the known failures (KNOWN_LOCALE_ERRORS) are
#      named, any other error stops the build.
#   3. export.py writes the tables to <snapshot-dir>.
#
# MariaDB: by default the script starts a private server (mariadb-install-db
# and mariadbd, Ubuntu: apt-get install mariadb-server) in a temporary folder
# and stops it at the end. To use a running server instead (a CI service
# container), set LOOTDATA_MYSQL to the client command, e.g.
#   LOOTDATA_MYSQL="mariadb -h127.0.0.1 -P3306 -uroot -proot"
# The script drops and recreates the databases lootdata_world, lootdata_de
# and lootdata_zh there (prefix: LOOTDATA_DB_PREFIX).
#
# Licensed Apache-2.0 like the rest of conUI. The data it builds is from
# classic-db, GPL-3.0; see tools/lootdata/README.md.
set -euo pipefail

if [ $# -ne 2 ]; then
	echo "usage: $0 <classic-db-checkout> <snapshot-dir>" >&2
	exit 2
fi
SRC=$(cd "$1" && pwd)
SNAP=$2
HERE=$(cd "$(dirname "$0")" && pwd)
PREFIX=${LOOTDATA_DB_PREFIX:-lootdata}
WORLD=${PREFIX}_world
DE=${PREFIX}_de
ZH=${PREFIX}_zh
# The server's compiled default, set per session so an external server with
# another configuration loads the same way.
SQL_MODE="STRICT_TRANS_TABLES,ERROR_FOR_DIVISION_BY_ZERO,NO_AUTO_CREATE_USER,NO_ENGINE_SUBSTITUTION"
LOCALE_TABLES=(locales_item locales_creature locales_gameobject locales_quest locales_page_text
	locales_trainer_greeting)
# "<file>|<what fails>": locale files that fail as they do for EldoUI.
KNOWN_LOCALE_ERRORS=(
	"locales/Chinese/locales_quest.sql|Unknown column 'CompletedText_loc4' (no Chinese quests)"
	"locales/German/locales_page_text_german.sql|Duplicate entry (page texts are not used)"
)

[ -f "$SRC/InstallFullDB.sh" ] && [ -d "$SRC/Updates" ] || {
	echo "error: $SRC is not a classic-db checkout" >&2
	exit 2
}
start=$(date +%s)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/lootdata-db.XXXXXX")
SERVER_PID=""
cleanup() {
	if [ -n "$SERVER_PID" ]; then
		kill "$SERVER_PID" 2>/dev/null || true
		wait "$SERVER_PID" 2>/dev/null || true
	fi
	rm -rf "$WORK"
}
trap cleanup EXIT

if [ -n "${LOOTDATA_MYSQL:-}" ]; then
	read -r -a CLIENT <<<"$LOOTDATA_MYSQL"
else
	echo "== Starting a private MariaDB server in $WORK"
	mariadb-install-db --no-defaults --datadir="$WORK/data" --auth-root-authentication-method=normal \
		--skip-test-db >"$WORK/install.log" 2>&1 || { cat "$WORK/install.log" >&2; exit 2; }
	mariadbd --no-defaults --user="$(id -un)" --datadir="$WORK/data" --socket="$WORK/sock" \
		--skip-networking --pid-file="$WORK/pid" --log-error="$WORK/server.log" \
		--character-set-server=utf8mb4 --collation-server=utf8mb4_general_ci \
		--innodb-buffer-pool-size=1G --innodb-flush-log-at-trx-commit=0 --innodb-doublewrite=0 \
		--skip-log-bin &
	SERVER_PID=$!
	CLIENT=(mariadb --no-defaults --socket="$WORK/sock" -uroot)
fi
for _ in $(seq 60); do
	"${CLIENT[@]}" -e 'select 1' >/dev/null 2>&1 && break
	sleep 1
done
"${CLIENT[@]}" -e 'select 1' >/dev/null || {
	echo "error: no MariaDB server answers" >&2
	[ -f "$WORK/server.log" ] && cat "$WORK/server.log" >&2
	exit 2
}
echo "MariaDB $("${CLIENT[@]}" -N -B -e 'select version()')"

sql() { "${CLIENT[@]}" --init-command="SET SESSION sql_mode='$SQL_MODE'" "$@"; }

# load <db> <file>: one file, stop on the first error.
load() {
	local out
	if ! out=$(sql -s -N -D "$1" <"$2" 2>&1); then
		echo "error: ${2#"$SRC"/} failed:" >&2
		echo "$out" >&2
		exit 1
	fi
}

echo "== World database $WORLD"
sql -e "DROP DATABASE IF EXISTS \`$WORLD\`; CREATE DATABASE \`$WORLD\`;"
dumps=("$SRC"/Full_DB/*.sql.gz)
[ ${#dumps[@]} -eq 1 ] && [ -f "${dumps[0]}" ] || { echo "error: expected one Full_DB/*.sql.gz" >&2; exit 2; }
echo "  ${dumps[0]#"$SRC"/}"
if ! out=$(gzip -dc "${dumps[0]}" | sql -s -N -D "$WORLD" 2>&1); then
	echo "error: the dump failed:" >&2
	echo "$out" >&2
	exit 1
fi
count=0
# LC_ALL=C: the same file order as InstallFullDB.sh's glob in any locale.
for f in $(cd "$SRC" && LC_ALL=C ls Updates/[0-9]*.sql); do
	load "$WORLD" "$SRC/$f"
	count=$((count + 1))
done
echo "  $count files from Updates/"
count=0
for f in $(cd "$SRC" && LC_ALL=C ls Updates/Instances/[0-9]*.sql); do
	load "$WORLD" "$SRC/$f"
	count=$((count + 1))
done
echo "  $count files from Updates/Instances/"

# load_locales <db> <file>...: utf8mb4 and --force; every error is named,
# only the known ones are let through.
load_locales() {
	local db=$1 f rel errors known entry
	shift
	for f in "$@"; do
		rel=${f#"$SRC"/}
		errors=$(sql --default-character-set=utf8mb4 --force -s -N -D "$db" <"$f" 2>&1 >/dev/null || true)
		[ -z "$errors" ] && continue
		known=""
		for entry in "${KNOWN_LOCALE_ERRORS[@]}"; do
			[ "${entry%%|*}" = "$rel" ] && known=${entry#*|}
		done
		if [ -z "$known" ]; then
			echo "error: $rel failed:" >&2
			echo "$errors" | head -n 5 >&2
			exit 1
		fi
		echo "  known failure: $rel, $(echo "$errors" | grep -c '^ERROR') errors: $known"
		echo "    $(echo "$errors" | grep -m 1 '^ERROR' | cut -c1-160)"
	done
}

for db in "$DE" "$ZH"; do
	sql -e "DROP DATABASE IF EXISTS \`$db\`; CREATE DATABASE \`$db\`;"
	for t in "${LOCALE_TABLES[@]}"; do
		sql -e "CREATE TABLE \`$db\`.\`$t\` LIKE \`$WORLD\`.\`$t\`;"
	done
done
echo "== German locales $DE"
load_locales "$DE" "$SRC"/locales/German/*.sql
load_locales "$DE" "$SRC"/locales/OtherLocales_cmangos_fixes.sql
echo "== Chinese locales $ZH"
load_locales "$ZH" "$SRC"/locales/Chinese/*.sql

echo "== Export to $SNAP"
COMMIT=$(git -C "$SRC" rev-parse HEAD)
DATE=$(git -C "$SRC" log -1 --format=%cs HEAD)
LOOTDATA_MYSQL_ARGV=$(printf '%s\n' "${CLIENT[@]}") python3 "$HERE/export.py" --commit "$COMMIT" --date "$DATE" \
	--world "$WORLD" --de "$DE" --zh "$ZH" "$SNAP"
echo "Done in $(($(date +%s) - start)) s."
