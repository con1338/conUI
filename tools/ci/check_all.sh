#!/usr/bin/env bash
# Every offline check of the repository, the same ones GitHub runs on each
# push and pull request (.github/workflows/ci.yml).
#
#   tools/ci/check_all.sh              # all checks
#   tools/ci/check_all.sh toc luacheck # only these
#
# Checks: syntax, toc, luacheck, tests, load, locale. Needs lua5.1, luac5.1,
# luacheck and python3 (Ubuntu: apt-get install lua5.1 lua-check python3).
# Exit code 1 when a check fails; all chosen checks run either way.
set -u
cd "$(dirname "$0")/../.." || exit 2

ADDONS=(EldoUI EldoUI_*/)
ADDONS=("${ADDONS[@]%/}")
failed=()

step() { printf '\n== %s\n' "$1"; }

check_syntax() {
	step "Lua syntax (luac5.1 -p)"
	local count
	count=$(find "${ADDONS[@]}" tools -name '*.lua' | wc -l)
	find "${ADDONS[@]}" tools -name '*.lua' -print0 | xargs -0 -n 100 luac5.1 -p || return 1
	echo "$count Lua files parse"
	step "Python syntax"
	python3 - <<'EOF' || return 1
import ast, pathlib, sys
files = sorted(pathlib.Path("tools").rglob("*.py"))
bad = 0
for path in files:
    try:
        ast.parse(path.read_text(encoding="utf-8"), str(path))
    except SyntaxError as exc:
        print(exc); bad += 1
print("%d Python files parse" % (len(files) - bad))
sys.exit(1 if bad else 0)
EOF
}

check_toc() {
	local result=0
	step ".toc files"
	python3 tools/ci/check_toc.py || result=1
	# The release ZIP holds the addon folders only, so EldoUI/CHANGELOG.md is
	# the changelog players get; it is a copy of CHANGELOG.md.
	step "CHANGELOG.md and its copy EldoUI/CHANGELOG.md"
	if cmp -s CHANGELOG.md EldoUI/CHANGELOG.md; then echo "the same"
	else echo "EldoUI/CHANGELOG.md differs from CHANGELOG.md: cp CHANGELOG.md EldoUI/CHANGELOG.md"; result=1; fi
	return $result
}

check_luacheck() {
	step "luacheck: globals in the addon folders"
	luacheck -q --codes --no-color "${ADDONS[@]}" || return 1
	step "luacheck: group board (stricter)"
	luacheck -q --codes --no-color --config tools/groupboard/luacheckrc.lua \
		EldoUI_GroupBoard tools/groupboard/test_parse.lua tools/groupboard/test_board.lua
}

check_tests() {
	# Every test runs; the ones that fail are named at the end.
	local bad=() name
	name="Group board: parser"; step "$name"
	lua5.1 tools/groupboard/test_parse.lua | tail -n 1
	[ "${PIPESTATUS[0]}" -eq 0 ] || bad+=("$name")
	name="Group board: plugin"; step "$name"
	lua5.1 tools/groupboard/test_board.lua | tail -n 1
	[ "${PIPESTATUS[0]}" -eq 0 ] || bad+=("$name")
	name="Share strings from other versions"; step "$name"
	lua5.1 tools/share/test_import_versions.lua || bad+=("$name")
	name="Unpacked size before unpacking"; step "$name"
	lua5.1 tools/share/test_inflate.lua || bad+=("$name")
	name="Profiles page: New profile, Rename and the picks reach the page"; step "$name"
	lua5.1 tools/config/test_profile_page.lua || bad+=("$name")
	name="Hidden Blizzard action bars: the game's own update in combat"; step "$name"
	lua5.1 tools/actionbars/test_hidden_blizzard_bars.lua || bad+=("$name")
	name="Click-cast keys on hover after a roster change"; step "$name"
	lua5.1 tools/clickcast/test_hover_unit.lua || bad+=("$name")
	name="Click-cast bindings for compact frames made in combat"; step "$name"
	lua5.1 tools/clickcast/test_compact_combat.lua || bad+=("$name")
	name="Nameplate driver hook after Blizzard_NamePlates loads"; step "$name"
	lua5.1 tools/nameplates/test_driver_hook.lua || bad+=("$name")
	name="Info Bar blocks for other addons (LibDataBroker)"; step "$name"
	lua5.1 tools/infobar/test_broker.lua || bad+=("$name")
	name="Info Bar memory block: rare readings, fresh on hover"; step "$name"
	lua5.1 tools/infobar/test_memory_poll.lua || bad+=("$name")
	name="Info Bar guild tooltip: no guild message in combat"; step "$name"
	lua5.1 tools/infobar/test_guild_motd.lua || bad+=("$name")
	name="Masque on the Consumable Bar, totem bars and Quickdraw"; step "$name"
	lua5.1 tools/masque/test_masque.lua || bad+=("$name")
	name="DKP and EPGP standings from the guild notes"; step "$name"
	lua5.1 tools/raidloot/test_points.lua || bad+=("$name")
	name="Timing per module (/eui perf)"; step "$name"
	lua5.1 tools/perf/test_perf.lua || bad+=("$name")
	name="Combat Text: the Punchy style and the leaner updater"; step "$name"
	lua5.1 tools/combattext/test_punchy.lua || bad+=("$name")
	name="Cast bars on the party and raid frames"; step "$name"
	lua5.1 tools/groupframes/test_cast.lua || bad+=("$name")
	name="World buffs"; step "$name"
	lua5.1 tools/worldbuffs/test_world_buffs.lua || bad+=("$name")
	name="Fishing: soft interact reaches the bobber, only the splash, catches from LOOT_READY"; step "$name"
	lua5.1 tools/fishing/test_fishing.lua || bad+=("$name")
	name="RestedXP on a client in another language: target names, guide chain, group names"; step "$name"
	lua5.1 tools/integrations/test_rxp_locale.lua || bad+=("$name")
	name="RestedXP's step list on a click: the minimap button and the key"; step "$name"
	lua5.1 tools/integrations/test_rxp_steplist.lua || bad+=("$name")
	name="RestedXP: sizes to fit EldoUI, the arrow and windows on layout spots"; step "$name"
	lua5.1 tools/integrations/test_rxp_parts.lua || bad+=("$name")
	name="ForeverLFG: whispers in other words and in the reader's language, its settings untouched"; step "$name"
	lua5.1 tools/integrations/test_foreverlfg.lua || bad+=("$name")
	name="Quality of Life: Wowhead links in the game's language"; step "$name"
	lua5.1 tools/qol/test_wowhead.lua || bad+=("$name")
	name="Quality of Life: XP after each title in the quest log"; step "$name"
	lua5.1 tools/qol/test_quest_xp.lua || bad+=("$name")
	name="Quality of Life: a signal when eating and drinking are done"; step "$name"
	lua5.1 tools/qol/test_meal_done.lua || bad+=("$name")
	name="Quality of Life: a hint when the bags are almost full"; step "$name"
	lua5.1 tools/qol/test_bag_space.lua || bad+=("$name")
	name="Character: a gear set clicked in combat goes on after combat"; step "$name"
	lua5.1 tools/character/test_gear_after_combat.lua || bad+=("$name")
	name="Quest Item Bar: the quest items you can use, out of combat only"; step "$name"
	lua5.1 tools/questbar/test_quest_bar.lua || bad+=("$name")
	name="Consumable Bar: buttons work with Shift, Ctrl or Alt held, a collection mount by its name"; step "$name"
	lua5.1 tools/consumablebar/test_modifier_clicks.lua || bad+=("$name")
	name="Lists show every row they are sized for (the Consumable Bar's picker)"; step "$name"
	lua5.1 tools/consumablebar/test_picker_rows.lua || bad+=("$name")
	name="Bar Snapshots: which action bars are on"; step "$name"
	lua5.1 tools/snapshots/test_bar_toggles.lua | tail -n 1
	[ "${PIPESTATUS[0]}" -eq 0 ] || bad+=("$name")
	name="Loot Sim: Judgement rolls as a ranged attack"; step "$name"
	lua5.1 tools/lootsim/test_judgement.lua || bad+=("$name")
	name="Loot Sim: WoW: Forever values of builds 1.60.1.71346, 1.60.1.71427 and 1.60.1.71542 (Hemorrhage, Lone Wolf, Call of Thunder, Life Tap, Mortal Strike)"; step "$name"
	lua5.1 tools/lootsim/test_forever_values.lua || bad+=("$name")
	name="Auction House: Blizzard's screens come back under EldoUI's pages (F22)"; step "$name"
	lua5.1 tools/auction/test_native_screens.lua || bad+=("$name")
	name="Auction House: the Sniper (limits, throttle, stop on close, one step per press, price check, posting again)"; step "$name"
	lua5.1 tools/auction/test_sniper.lua || bad+=("$name")
	name="Auction House: Crafting Profit (row-by-row costs, own stock, smelting, vendor, sale price, thresholds, buy list, session limit, no auction action)"; step "$name"
	lua5.1 tools/auction/test_crafting_profit.lua || bad+=("$name")
	name="Auction House: AH Comparison (both houses' prices, careful sale price, maxUnit, not-current data, check and stop, buy list, bought for the other house, no auction action)"; step "$name"
	lua5.1 tools/auction/test_arbitrage.lua || bad+=("$name")
	name="Auction House: the full scan button on the Shopping List, Sniper and AH Comparison tabs (one click, the lock, not during a Sniper purchase)"; step "$name"
	lua5.1 tools/auction/test_full_scan_button.lua || bad+=("$name")
	name="Auction House: full scans for a website (off by default, one JSON text per house, whole scans only, the reload question)"; step "$name"
	lua5.1 tools/auction/test_scan_export.lua || bad+=("$name")
	name="Auction House: the house of a visit (a goblin auctioneer's nil faction is the neutral house)"; step "$name"
	lua5.1 tools/auction/test_read_house.lua || bad+=("$name")
	name="Auction House: prices from the server (EldoUI_MarketData: the placeholder, the file format, merging with your own prices, bargains, a full-size file)"; step "$name"
	lua5.1 tools/marketdata/test_market_data.lua || bad+=("$name")
	name="Bags: EldoUI's bag window never runs the game's bag code (F24)"; step "$name"
	lua5.1 tools/bags/test_game_bag_code.lua || bad+=("$name")
	name="Bags: the bag window's box in Combat mode, under the other boxes"; step "$name"
	lua5.1 tools/bags/test_bags_mover.lua || bad+=("$name")
	name="Bags: the search box no longer redraws the window in every frame (F31)"; step "$name"
	lua5.1 tools/bags/test_search_redraw_loop.lua || bad+=("$name")
	name="Maps: EldoUI never opens the map or the quest log with the game's map code (F29)"; step "$name"
	lua5.1 tools/maps/test_map_open_code.lua || bad+=("$name")
	name="Blizzard's windows on client 1.60.1 and 1.60.2: group finder rows, taxi window, bank, hidden error messages"; step "$name"
	lua5.1 tools/forever/test_client_layouts.lua 1.60.1 || bad+=("$name (1.60.1)")
	lua5.1 tools/forever/test_client_layouts.lua 1.60.2 || bad+=("$name (1.60.2)")
	name="Tooltip: the mover in Combat mode, the tooltip grows away from the edge"; step "$name"
	lua5.1 tools/tooltip/test_tooltip_mover.lua || bad+=("$name")
	name="Mail: the address book's alts with their surname (F27)"; step "$name"
	lua5.1 tools/mail/test_alt_recipient.lua || bad+=("$name")
	name="Mail: Open all waits for each answer and goes on past a refusal, Open (n) keeps to the ticks (F33)"; step "$name"
	lua5.1 tools/mail/test_open_all.lua || bad+=("$name")
	name="Guild crafters: lists and whispers with the surname (F28)"; step "$name"
	lua5.1 tools/characters/test_guild_crafter_names.lua || bad+=("$name")
	name="Loot Guide: \"Reagent for\" in item tooltips"; step "$name"
	lua5.1 tools/lootguide/test_reagent_tooltip.lua || bad+=("$name")
	name="Loot data format 2: the Loot Guide reads the moved fields, format 1 is old"; step "$name"
	lua5.1 tools/lootguide/test_lootdata_format.lua || bad+=("$name")
	name="Loot Guide: the gold farm guide's sums (prices, lumps, disenchanting, kills per hour, the prototype)"; step "$name"
	lua5.1 tools/lootguide/test_gold.lua | tail -n 4
	[ "${PIPESTATUS[0]}" -eq 0 ] || bad+=("$name")
	name="Loot Guide: the mining routes (the opens of a vein, its worth, GatherMate2 and your finds, loops across zones, the respawn, the arrow, the maps)"; step "$name"
	lua5.1 tools/lootguide/test_mining.lua | tail -n 2
	[ "${PIPESTATUS[0]}" -eq 0 ] || bad+=("$name")
	name="Loot Guide: the item page's line about the sources it does not list is true"; step "$name"
	lua5.1 tools/lootguide/test_more_sources.lua || bad+=("$name")
	name="Loot Guide: the Gold farming page (scan or not, groups, filters, tooltip, Map, creature page, combat)"; step "$name"
	lua5.1 tools/lootguide/test_gold_page.lua | tail -n 2
	[ "${PIPESTATUS[0]}" -eq 0 ] || bad+=("$name")
	name="Loot Guide: Forever dungeon loot from the guides, unconfirmed (data, Journal and dungeon map with your seen counts, tooltip, item page)"; step "$name"
	lua5.1 tools/lootguide/test_forever_guide_loot.lua || bad+=("$name")
	name="Trade Board and Group Board: German chat words, English lines unchanged"; step "$name"
	lua5.1 tools/chat/test_board_words.lua || bad+=("$name")
	name="Party Quests: the panel steps aside in combat, a minimap button shows or hides it"; step "$name"
	lua5.1 tools/partyquests/test_combat_hide.lua || bad+=("$name")
	name="Loot: every open roll gets a visible bar, also the next time (F32) and near the edge, and its own winner"; step "$name"
	lua5.1 tools/loot/test_roll_bars.lua || bad+=("$name")
	name="Windows: opened again while they close, they stay open"; step "$name"
	lua5.1 tools/windows/test_reopen_while_closing.lua || bad+=("$name")
	name="Names: what the group sends finds its member with the surname"; step "$name"
	lua5.1 tools/names/test_group_senders.lua || bad+=("$name")
	name="Farming bar: all of its text, Combat mode, away at the login"; step "$name"
	lua5.1 tools/farming/test_farm_bar.lua || bad+=("$name")
	name="Small fixes from EldoUI 0.7.4005 to 0.8.0003"; step "$name"
	lua5.1 tools/qol/test_eldoui_080_fixes.lua || bad+=("$name")
	name="Small fixes from EldoUI 0.8.0004 to 0.8.2000"; step "$name"
	lua5.1 tools/qol/test_eldoui_082_fixes.lua || bad+=("$name")
	name="Setup, styles and move mode from EldoUI 0.8.0004 to 0.8.2000"; step "$name"
	lua5.1 tools/qol/test_eldoui_082_setup.lua || bad+=("$name")
	name="Windows, menus and cards with Large text and long names"; step "$name"
	lua5.1 tools/qol/test_eldoui_082_windows.lua || bad+=("$name")
	name="Layouts: frames that share a part of the screen keep clear of each other"; step "$name"
	lua5.1 tools/qol/test_eldoui_082_layouts.lua || bad+=("$name")
	name="Loot filter: clams open by themselves, listed items stay behind"; step "$name"
	lua5.1 tools/loot/test_loot_filter.lua || bad+=("$name")
	name="Eldostar: the guides' points on the four zone maps Forever shows differently land on the thing they name"; step "$name"
	lua5.1 tools/eldostar/test_guide_points.lua || bad+=("$name")
	name="Training: class trainers of your own side, riding free for Paladins and Warlocks"; step "$name"
	lua5.1 tools/training/test_class_trainers.lua || bad+=("$name")
	name="Loot Guide: recipes Forever moved, replaced or took out"; step "$name"
	lua5.1 tools/lootguide/test_recipe_changes.lua || bad+=("$name")
	name="Dungeon levels: the four tables match the game's group finder"; step "$name"
	lua5.1 tools/lootguide/test_dungeon_levels.lua || bad+=("$name")
	name="Loot Guide: the lists hold what you can get in Forever"; step "$name"
	lua5.1 tools/lootguide/test_only_forever.lua || bad+=("$name")
	name="My Adventure: standings and skills, professions under a closed header"; step "$name"
	lua5.1 tools/lootguide/test_chronicle.lua || bad+=("$name")
	name="Fishing: what is remembered as a fishing pool"; step "$name"
	lua5.1 tools/fishing/test_pool_names.lua || bad+=("$name")
	name="Trivia, My Adventure sounds and XP bonuses for Forever"; step "$name"
	lua5.1 tools/qol/test_forever_facts.lua || bad+=("$name")
	name="conUI name: prose is renamed, names stay"; step "$name"
	lua5.1 tools/brand/test_brand.lua || bad+=("$name")
	name="Version notice: conUI's own prefix and version, plugins checked against the EldoUI base"; step "$name"
	lua5.1 tools/plugins/test_version_notice.lua || bad+=("$name")
	name="Talent tree with the most points: spec, role and names from it"; step "$name"
	lua5.1 tools/character/test_talent_tree.lua || bad+=("$name")
	name="Spells named per class: every rank, the right IDs, ticks and schools"; step "$name"
	lua5.1 tools/classdata/test_class_spells.lua || bad+=("$name")
	name="Click-casting: a lower rank stays, target and menu on any click"; step "$name"
	lua5.1 tools/clickcast/test_rank_and_target.lua || bad+=("$name")
	name="Unit frames: order of auras, name side, pet happiness, Classic rows, effects, Feign Death"; step "$name"
	lua5.1 tools/unitframes/test_unit_frames.lua || bad+=("$name")
	name="Group frames: another member on the same unit, missing buff out of view, Feign Death"; step "$name"
	lua5.1 tools/groupframes/test_members.lua || bad+=("$name")
	name="Nameplates: a name or a fight known late"; step "$name"
	lua5.1 tools/nameplates/test_late_state.lua || bad+=("$name")
	name="German pack: Fork.lua rules"; step "$name"
	python3 tools/locale/test_fork.py || bad+=("$name")
	name="German pack: the key list from the code, the pack complete against it"; step "$name"
	python3 tools/locale/test_keys.py || bad+=("$name")
	name="Language: a saved language without its pack (Dansk) falls back to English"; step "$name"
	lua5.1 tools/locale/test_saved_language.lua || bad+=("$name")
	name="Language: German and English rules (dates, keyboard, plurals, fonts, Wowhead, word games)"; step "$name"
	lua5.1 tools/locale/test_language_rules.lua || bad+=("$name")
	name="Version watcher (offline)"; step "$name"
	python3 tools/ci/test_watch_versions.py || bad+=("$name")
	name="Forever watcher: client tables, API and interface code against conUI (offline)"; step "$name"
	python3 tools/forever/test_watch_forever.py || bad+=("$name")
	name="Forever data generators: the client tables to conUI's data files (offline)"; step "$name"
	python3 tools/forever/test_generate.py || bad+=("$name")
	name="Loot data generators: a classic-db snapshot to EldoUI_LootData (offline, no MariaDB)"; step "$name"
	python3 tools/lootdata/test_generate.py || bad+=("$name")
	name="classic-db watcher: new update files, the tables we read, one open issue per state (offline)"; step "$name"
	python3 tools/lootdata/test_watch_lootdata.py || bad+=("$name")
	name="Journal data reports: the bot reads the addon's block (offline)"; step "$name"
	python3 tools/journal/test_journal_intake.py || bad+=("$name")
	if [ "${#bad[@]}" -gt 0 ]; then
		printf '\nFailed tests:\n'
		printf '  %s\n' "${bad[@]}"
		return 1
	fi
}

check_load() {
	local result=0
	step "All of EldoUI loaded offline, first log-in, English client (tools/harness)"
	lua5.1 tools/harness/load_eldoui.lua || result=1
	step "The same with a German client (EldoUI loads the German pack)"
	lua5.1 tools/harness/load_eldoui.lua --locale deDE || result=1
	step "Auction House: the Crafting Profit tab drawn offline (ranking, materials, tooltips, buy list)"
	lua5.1 tools/harness/load_eldoui.lua --extra tools/auction/crafting_page_smoke.lua | tail -n 1
	[ "${PIPESTATUS[0]}" -eq 0 ] || result=1
	step "Auction House: the AH Comparison tab drawn offline (overview, ranking, scan, buy list, Sell here)"
	lua5.1 tools/harness/load_eldoui.lua --extra tools/auction/compare_page_smoke.lua | grep "page smoke"
	[ "${PIPESTATUS[0]}" -eq 0 ] || result=1
	step "Auction House: prices from the server in the module (readers, own prices kept, nothing saved, option off, Sniper bargains)"
	lua5.1 tools/harness/load_eldoui.lua --extra tools/marketdata/auction_smoke.lua | grep "market data smoke"
	[ "${PIPESTATUS[0]}" -eq 0 ] || result=1
	step "The offline start catches a broken module"
	lua5.1 tools/harness/test_harness.lua || result=1
	return $result
}

check_locale() {
	local result=0
	step "German pack: placeholders and text codes"
	python3 tools/locale/deDE.py check || result=1
	step "German pack: quoted labels"
	python3 tools/locale/deDE.py xref || result=1
	step "German pack: how much is translated"
	# Not a failure: an upstream update brings new English texts first,
	# and a text without a translation shows in English.
	python3 tools/locale/deDE.py status | tail -n 1
	step "Group board: German texts"
	python3 tools/groupboard/check_locale.py || result=1
	return $result
}

checks=("$@")
[ ${#checks[@]} -eq 0 ] && checks=(syntax toc luacheck tests load locale)
for name in "${checks[@]}"; do
	if ! declare -F "check_$name" >/dev/null; then
		echo "unknown check: $name (syntax, toc, luacheck, tests, load, locale)"
		exit 2
	fi
	"check_$name" || failed+=("$name")
done

echo
if [ ${#failed[@]} -gt 0 ]; then
	echo "FAILED: ${failed[*]}"
	exit 1
fi
echo "All checks passed: ${checks[*]}"
