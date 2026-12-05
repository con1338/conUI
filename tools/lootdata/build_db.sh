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
# The client tables (export.py CLIENT_TABLES) come first, before the server
# starts: from wago.tools, or with LOOTDATA_CLIENT_CSV=<folder> from
# <folder>/<table>.csv (no network). export.py checks them (header, numbers,
# sha256), so a network or content error ends the build at once.
#
# The checkout must be clean (git status shows nothing, untracked files
# included): the snapshot names its commit, and a changed or added file in
# Updates/ would load without being part of that commit.
#
# Exit codes: 0 done; 2 any error (a wrong call, a checkout that is not
# clean, a file that fails to load, no server, an export error).
#
# MariaDB: by default the script starts a private server (mariadb-install-db
# and mariadbd, Ubuntu: apt-get install mariadb-server) in a temporary folder
# and stops it at the end. To use a running server instead (a CI service
# container), set LOOTDATA_MYSQL to the client command, e.g.
#   LOOTDATA_MYSQL="mariadb -h127.0.0.1 -P3306 -uroot -proot"
# The script drops and recreates the databases lootdata_world, lootdata_de
# and lootdata_zh there (prefix: LOOTDATA_DB_PREFIX).
#
# The SQL comes from classic-db, so the private server may not touch files:
# --secure-file-priv points at an empty folder of its own (no SELECT ... INTO
# OUTFILE/DUMPFILE elsewhere, LOAD_FILE() gives NULL) and LOAD DATA LOCAL is
# off in server and client. Nothing here needs them (classic-db's files at
# ec4f596 and be949c5 use none of them). With LOOTDATA_MYSQL the running
# server's own settings apply.
#
# Licensed Apache-2.0 like the rest of conUI (tools/lootdata/README.md). The
# data it builds is from classic-db, GPL-3.0.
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
# "<file>|<what fails>|<error line, grep -E>": locale files that fail as
# they do for EldoUI. Every ERROR line of the file must match; another error
# in the same file stops the build.
KNOWN_LOCALE_ERRORS=(
	"locales/Chinese/locales_quest.sql|Unknown column 'CompletedText_loc4' (no Chinese quests)|^ERROR 1054 \(42S22\) at line [0-9]+: Unknown column 'CompletedText_loc4' in '[A-Za-z ]+'$"
	"locales/German/locales_page_text_german.sql|Duplicate entry (page texts are not used)|^ERROR 1062 \(23000\) at line [0-9]+: Duplicate entry '[0-9]+' for key 'PRIMARY'$"
)

[ -f "$SRC/InstallFullDB.sh" ] && [ -d "$SRC/Updates" ] || {
	echo "error: $SRC is not a classic-db checkout" >&2
	exit 2
}
dirty=$(git -C "$SRC" status --porcelain 2>&1) || { echo "error: $SRC: git status failed: $dirty" >&2; exit 2; }
if [ -n "$dirty" ]; then
	echo "error: $SRC is not clean (git status); the snapshot would name a commit it does not match:" >&2
	echo "$dirty" | head -n 10 >&2
	exit 2
fi
COMMIT=$(git -C "$SRC" rev-parse HEAD)
DATE=$(git -C "$SRC" log -1 --format=%cs HEAD)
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

echo "== Client tables"
CLIENT_SOURCE=()
[ -n "${LOOTDATA_CLIENT_CSV:-}" ] && CLIENT_SOURCE=(--client-csv "$LOOTDATA_CLIENT_CSV")
python3 -I "$HERE/export.py" --fetch-client "$WORK/client" "${CLIENT_SOURCE[@]}" || exit 2

if [ -n "${LOOTDATA_MYSQL:-}" ]; then
	read -r -a CLIENT <<<"$LOOTDATA_MYSQL"
else
	echo "== Starting a private MariaDB server in $WORK"
	mkdir -m 700 "$WORK/files"
	mariadb-install-db --no-defaults --datadir="$WORK/data" --auth-root-authentication-method=normal \
		--skip-test-db >"$WORK/install.log" 2>&1 || { cat "$WORK/install.log" >&2; exit 2; }
	mariadbd --no-defaults --user="$(id -un)" --datadir="$WORK/data" --socket="$WORK/sock" \
		--skip-networking --pid-file="$WORK/pid" --log-error="$WORK/server.log" \
		--character-set-server=utf8mb4 --collation-server=utf8mb4_general_ci \
		--innodb-buffer-pool-size=1G --innodb-flush-log-at-trx-commit=0 --innodb-doublewrite=0 \
		--skip-log-bin --secure-file-priv="$WORK/files" --local-infile=0 &
	SERVER_PID=$!
	CLIENT=(mariadb --no-defaults --socket="$WORK/sock" -uroot --local-infile=0)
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
		exit 2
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
	exit 2
fi
# load_folder <dir>: every <dir>/[0-9]*.sql in order; none at all is an error
# (a moved folder would otherwise build a database without its updates).
load_folder() {
	local count=0 f
	# LC_ALL=C: the same file order as InstallFullDB.sh's glob in any locale.
	for f in $(cd "$SRC" && LC_ALL=C ls "$1"/[0-9]*.sql 2>/dev/null); do
		load "$WORLD" "$SRC/$f"
		count=$((count + 1))
	done
	if [ "$count" -eq 0 ]; then
		echo "error: no $1/[0-9]*.sql in $SRC" >&2
		exit 2
	fi
	echo "  $count files from $1/"
}
load_folder Updates
load_folder Updates/Instances

# load_locales <db> <file>...: utf8mb4 and --force; every error is named,
# only the known ones are let through.
load_locales() {
	local db=$1 f rel errors known pattern entry rest other
	shift
	for f in "$@"; do
		[ -f "$f" ] || { echo "error: ${f#"$SRC"/} is missing" >&2; exit 2; }
		rel=${f#"$SRC"/}
		errors=$(sql --default-character-set=utf8mb4 --force -s -N -D "$db" <"$f" 2>&1 >/dev/null || true)
		[ -z "$errors" ] && continue
		known="" pattern=""
		for entry in "${KNOWN_LOCALE_ERRORS[@]}"; do
			if [ "${entry%%|*}" = "$rel" ]; then
				rest=${entry#*|}
				known=${rest%%|*}
				pattern=${rest#*|}
			fi
		done
		# With --force the client also echoes the failed statements; the
		# ERROR lines are what failed.
		other=$(echo "$errors" | grep '^ERROR' || true)
		[ -z "$other" ] && other=$errors
		[ -n "$pattern" ] && other=$(echo "$other" | grep -v -E -e "$pattern" || true)
		if [ -z "$known" ] || [ -n "$other" ]; then
			echo "error: $rel failed:" >&2
			if [ -n "$other" ]; then
				echo "(besides the known failure: $known)" >&2
				echo "$other" | head -n 5 >&2
			else
				echo "$errors" | head -n 5 >&2
			fi
			exit 2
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
LOOTDATA_MYSQL_ARGV=$(printf '%s\n' "${CLIENT[@]}") python3 -I "$HERE/export.py" --commit "$COMMIT" --date "$DATE" \
	--world "$WORLD" --de "$DE" --zh "$ZH" --client-csv "$WORK/client" "$SNAP" || exit 2
echo "Done in $(($(date +%s) - start)) s."
