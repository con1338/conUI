# conUI

Ein Fork und Weiterentwicklung von [EldoUI](https://github.com/Eldodeldo/EldoUI).

> **Fork-Hinweis:** conUI ist ein Fork von EldoUI (Copyright 2026 Eldodeldo, Apache License 2.0).
> **Zum Namen:** Im Spiel heißt das Addon überall conUI (Addon-Liste, Fenster, Texte, Chat; `/conui` öffnet die
> Optionen wie `/eui`). Geändert ist nur der sichtbare Name (`EldoUI/Core/Brand.lua`): Die Ordner heißen weiter
> `EldoUI*`, ebenso die gespeicherten Einstellungen (`EldoUIDB`), Share-Strings und die Plugin-Schnittstelle. So
> bleiben Einstellungen aus EldoUI erhalten. EldoUI und conUI können deshalb nicht gleichzeitig installiert
> sein. Mit umbenannt sind die Kurzformen: die Layouts
> „Eldo-Classic (1440p)“ usw. heißen „con-Classic (1440p)“, das Aussehen „Eldo blue“ heißt „con blue“, das
> Guide-Modul Eldostar heißt conStar (interne Namen wie `EldoClassic` oder `/eui layout EldoZen1000` bleiben).
> Das gemeinsame Profil heißt bei einer neuen Installation „conUI 1440p“; wer schon ein „EldoUI 1440p“ hat,
> behält es. Icon und Logo sind eigene Grafiken des Forks (`tools/brand/gen_logo.py`).
> Es enthält die Git-Historie des Upstream-Repositorys sowie den Addon-Code aus dem Release
> [EldoUI 0.7.4003](https://github.com/Eldodeldo/EldoUI/releases/tag/v0.7.4003) (Ordner `EldoUI*/`). Die Releases
> bis dahin liegen unverändert in der Git-Historie, je ein Commit „Import EldoUI <Version> addon source from release
> zip“ (zuletzt `f568966` für 0.7.4003). Neuere EldoUI-Releases übernimmt conUI nicht mehr.
> Änderungen gegenüber dem Original sind in der Git-Historie dieses Repositorys nachvollziehbar.
> Eigene Ergänzungen des Forks: das vollständige deutsche Sprachpaket `EldoUI_Locale_deDE` (alle 21.965 Texte,
> Werkzeuge und Glossar in `tools/locale/`), das Plugin `EldoUI_GroupBoard` (Gruppen-Pinnwand: LFM/LFG-Beiträge
> aus dem Chat in einem Fenster, siehe [`EldoUI_GroupBoard/README.md`](EldoUI_GroupBoard/README.md), Tests in
> `tools/groupboard/`) und die Code-Review-Notizen in `review/`.
> Jeder Push wird automatisch geprüft (Syntax, luacheck, TOC-Dateien, Tests, ein Offline-Start des ganzen Addons,
> deutsche Texte). Ein Tag `conUI<Version>` (z. B. `conUI0.7.5`) baut
> das fertige ZIP auf der Releases-Seite dieses Repos, und ein täglicher Versionswächter meldet neue
> WoW: Forever-Patches und EldoUI-Versionen (diese nur zur Information) als Issue. Wie das alles läuft:
> [`tools/ci/README.md`](tools/ci/README.md).
> conUI hat ab 0.7.5 eigene Versionsnummern (bis dahin EldoUIs Version mit der Endung `-pN`, zuletzt
> `0.7.4003-p1`); `## X-EldoUI-Base` in `EldoUI/EldoUI.toc` nennt den EldoUI-Stand, auf dem conUI beruht
> (0.7.4003). Der Versionshinweis im Spiel vergleicht nur noch mit conUI-Spielern. Fehlerberichte aus dem Spiel
> führen zu diesem Repo.
> Das Original-README folgt. Das Wiki in `docs/wiki/` spricht noch vom „0.7.1000 setup“: 0.7.1000 ist EldoUIs
> Ausgangsstand für Profile und Presets. Was sich seitdem geändert hat, steht im [CHANGELOG](CHANGELOG.md) und in
> [`docs/wiki/current-release.md`](docs/wiki/current-release.md). Geändert sind im Original der Name (conUI
> statt EldoUI, auch im Wiki und im Showcase unter `docs/`), die Installationshinweise zum deutschen Paket und
> zum Plugin, die Sprachangaben (Deutsch) sowie die Links für Downloads und Fehlerberichte (zu diesem Repo, wie
> der Report-Knopf im Spiel).

---

# conUI

**An AI-made, deeply modular UI for WoW: Forever.**

conUI replaces and restyles the whole interface in one addon: unit frames, action bars, nameplates, bags, chat, maps, tooltips and the rest of the interface. Every part is a module you can turn on or off on its own. Pick one of eleven layouts and the role you play, move anything you like, and keep one consistent look across every window.

conUI is built with AI assistance, and it is designed and tested for WoW: Forever.

This README and the [player guide](docs/wiki/getting-started.md) describe conUI's setup. Get published downloads from the [releases page](https://github.com/con1338/conUI/releases). [Current release](docs/wiki/current-release.md) provides the release-note reference.

- **100 modules.** Choose the parts you want in the config window or with a command. Supported replacements restore Blizzard's interface when turned off; optional helpers simply stop.
- **Eleven current layouts, four roles.** Start with conUI Center or choose another layout, with automatic scaling from a 1440-unit reference canvas and screen-area controls for ultrawide displays. Melee, Ranged, Healer and Tank add role settings; Healer offers group-frame positions and Tank adds threat colors. Check the layout and style previews for your screen and settings.
- **Guided setup.** A step-by-step setup picks your scale, layout, look, role, modules, chat and keys on the first login, or sets up everything at once from a preset pack. A short tour explains new parts the first time you meet them.
- **Key sets.** A key set that belongs to your profile and knows US, UK, Nordic, German and French keyboards. The Keys and spells step shows your keys, class spells and macros first and changes nothing on your bars until you press Apply.
- **Your layout and look.** `/eui move` opens the available movers, with grid snap and pixel nudging. Fourteen skins set the art, module styles set details such as size and text, and preset packs combine a layout, look and settings. Your dragged positions stay unless you choose to reset them.
- **Undo when you change your mind.** Every layout or pack change can be undone from the alert after the change or with `/eui layout undo`, and a Recent changes list in the config window undoes single settings.
- **One config window.** Search finds any setting by name, description, or choice, and changed rows are marked.
- **[conStar](docs/wiki/eldostar.md) and [My Adventure](docs/wiki/my-adventure.md).** conUI's own guide window follows community guides, with step controls and a waypoint to the next goal. The Journal brings together your character's story, dungeon runs, quests, keepsakes and notes.
- **Profiles and sharing.** Account and character profiles, profiles per talent group, and share strings for a whole setup or a single module. Imports EllesmereUI, ElvUI, and Edit Mode strings.
- **Saved data and backups.** Settings and journals live separately from the addon files. `/eui data` lists copies kept before saved-data updates and lets you restore them; the journal also has backup and export controls.
- **English and German.** conUI's own texts can be shown in German with this fork's German pack, under General > conUI language.
- **Other addon choices.** Setup offers profiles for supported addons such as Details! and BigWigs. The Other addons page lets you choose who handles recognized overlapping jobs.
- **Fair play.** conUI only changes how the interface looks and where things sit, and shows only what the game gives addons. It never plays for you, and nothing acts without your click unless you turn it on. The Auction House Sniper searches by itself only after you click Start and only while the auction house is open; every purchase step and every post is still one click or key press of yours.

What changed in each release is in the [changelog](CHANGELOG.md). Version 0.7.1000 starts with a fresh conUI profile and eleven built-in presets. Profile and preset updates are supported from this version onward.

## What is inside

| Area | Modules |
|---|---|
| Frames | Unit Frames, Party and Raid with Click Casting, Class Resources, Buffs and Debuffs, Aura Groups, Nameplates, Action Bars |
| Combat | Combat HUD, Cooldown Manager, Combat Text, Encounter Timeline, Cast Bar Effects, Tracking Bars, Cooldown Pulse, Consumable Bar, Danger Alerts |
| Interface | Info Bar, Minimap, Maps, Quest Tracker, Tooltip, XP and Reputation Bars, Micro Menu and Bag Bar, Alerts and Banners, Edit Mode, skins for Blizzard's windows |
| Chat and social | Chat with history and search, Instant Messages, Chat Bubbles, Chat Input, Player Notes, Streamer Mode |
| Items and economy | Bags and bank across your characters, Upgrades, Auction House, Merchant, Mail, Trade, Appearances, Profession Planner, Alts |
| Guides | conStar, Loot Guide with Attunements, the My Adventure journal, Zone Quests, Training, Talent Planner, Legacy Planner, Dungeon Routes |
| Group | Raid Tools, Ready Check Report, Party Quests, Raid Loot, Blessing Plan, Battleground Timers, Instances |
| Quality of life | Waypoints, Map Notes, Rare Alerts, Gathering, Fishing, Farming, Finder, Macro Editor, Camp Helper, Mage Travel, Shaman Totems, and more |

The [module list](docs/wiki/modules.md) describes every module and shows which ones start on, and the [feature showcase](docs/showcase/overview.md) goes into detail.

## Install

1. Download `conUI-<version>.zip` from the [releases page](https://github.com/con1338/conUI/releases). It holds EldoUI's folders with this fork's changes, the German pack, the group board and the folder for the server prices.
2. Close the game and unzip the file into `World of Warcraft\_forever_\Interface\AddOns`. The WoW: Forever beta used the folder `_classic_beta_`; if you played the beta, install conUI again into `_forever_`.
3. Check that these folders sit directly in `AddOns`: `EldoUI`, `EldoUI_LootData`, `EldoUI_GuideData`, `EldoUI_LootSim`, `EldoUI_Emoji`, `EldoUI_Locale_deDE` and `EldoUI_MarketData`. The fork's group board plugin, `EldoUI_GroupBoard`, goes there too if you want it. `EldoUI_MarketData` holds the auction prices from your price server (see [Prices from the server](docs/wiki/auction-market-data.md)); without the uploader program it stays empty, which does no harm.
4. Start the game, make sure **conUI** is ticked in the AddOns list (this fork's name for EldoUI), and log in.

The six companion folders load only when you need them: the Loot Guide data, the guides, the gear simulator, the chat emoji, the German texts, and the server prices (with *Prices from the server* on).

### Updating

Close the game, delete the old conUI folders, and unzip the new version. Coming from a version with Danish texts, delete the `EldoUI_Locale_daDK` folder in `AddOns` too: conUI no longer ships it. Your settings live separately in the game's `WTF` folder. Keep a backup of that folder before updating. See [Updating](docs/wiki/updating.md) and [Starting with 0.7.1000](docs/wiki/updating-from-0-6.md).

## First start

The setup opens on your first login. Start with a preset pack (a whole UI in one click) or walk through the steps: UI scale, layout, look, accessibility, role, the addons you already use, modules, Blizzard's own UI, chat, game settings, other addons' profiles, convenience, and your keys and spells. Nothing changes until you click Apply or Finish, the last page puts back any part you change your mind about, and `/eui install` runs the setup again at any time.

New to conUI? Start with [Getting started](docs/wiki/getting-started.md).

## Commands

| Command | What it does |
|---|---|
| `/eui` | Open the config window |
| `/eui help` | Show every command in game |
| `/eui install` | Run the setup again |
| `/eui move` | Unlock frames to drag them; run it again to lock |
| `/eui layout <name>` | Apply a layout; `/eui layout` alone lists them, `/eui layout undo` puts back the last change |
| `/eui <module> on` or `off` | Turn a module on or off, for example `/eui nameplates off` |
| `/eui kb` | Keybind mode: hover a button and press a key |
| `/eui export` and `/eui import` | Share your setup as a string |
| `/eui data` | The Saved data page: copies from before each update, ready to put back |
| `/eui errors` | Show conUI's error log |
| `/eui fg` or `/eui games` | Open or close Flight Games |

The [command reference](docs/wiki/commands.md) lists all of them.

## Compatibility

- **Game:** WoW: Forever (Interface 16001). conUI does not run on Classic Era or Retail.
- **Languages:** conUI's own texts are in English (US) and, with this fork's pack, German: pick Deutsch under General > conUI language and reload (a German client starts in German). The Loot Guide is in English and German. Wowhead links (`/eui wowhead`) open the German page on a German client; the Flight Games' word games are in English. On other clients conUI shows English.
- **Other addons:** conUI works next to Details!, BigWigs, Deadly Boss Mods, Questie, RestedXP, Guidelime, HandyNotes, and Masque. For recognized addons, it offers ownership choices for supported jobs such as bags, bars, frames and chat: a whole module (Bags while Bagnon is loaded) or only the parts both do (selling gray items with Leatrix Plus). You pick who handles each job on the Other addons page, with `/eui addons`, or in the setup. See [Using conUI with other addons](docs/wiki/other-addons.md).

## Privacy and safety

conUI never connects to the internet and sends nothing to its author or to any website. It changes how the game looks and shows what the game already tells you; it never plays for you, and every chat line, invite, roll or purchase comes from your own click or key press. Some features exchange information with other players through addon messages. Examples include:

- **Version check** (on by default) tells guild and group members which conUI version you have, so you get one chat line when someone has a newer one. Never sent in combat, boss fights or PvP matches. Turn it off under Plugins > Notices.
- **Party Quests sync** (on by default) shares your quest progress with your group and shows theirs. Not in battlegrounds or arenas. Turn it off under Party Quests > Sync with group.

## Documentation

- [Getting started](docs/wiki/getting-started.md)
- [Updating](docs/wiki/updating.md) and [Starting with 0.7.1000](docs/wiki/updating-from-0-6.md)
- [Saved data](docs/wiki/saved-data.md)
- [Modules](docs/wiki/modules.md)
- [Layouts and presets](docs/wiki/layouts.md)
- [conStar](docs/wiki/eldostar.md)
- [My Adventure](docs/wiki/my-adventure.md)
- [Commands](docs/wiki/commands.md)
- [FAQ](docs/wiki/faq.md)
- [Plugins](docs/wiki/plugins.md) and the [plugin guide](docs/PLUGINS.md) for addon authors
- [Changelog](CHANGELOG.md)

## Reporting bugs

1. Type `/eui errors` to open conUI's error log.
2. Press Report on the error. Review the report for personal details before copying it. The preview includes the version and basic setup details.
3. Open the [bug form](https://github.com/con1338/conUI/issues/new?template=bug_report.yml) of this fork and paste it in, with a few words on what you were doing. A bug in EldoUI itself goes on from there to [EldoUI's tracker](https://github.com/Eldodeldo/EldoUI/issues).

conUI never sends anything by itself: a report leaves the game only when you paste it.

`/eui diag copy` gives you the version and setup details on their own. The [FAQ](docs/wiki/faq.md#how-do-i-report-a-problem) has more tips.

## For addon authors

Plugins add their own modules to conUI through the global `EldoUI` and get a settings page, a setup step, and the same look as the rest of the UI. See the [plugin guide](docs/PLUGINS.md).

## Credits

conUI is a fork of [EldoUI](https://github.com/Eldodeldo/EldoUI) by Eldodeldo. EldoUI is written from scratch for WoW: Forever, and it builds on the work of the WoW addon community:

- **Builds on** the embedded libraries LibStub, CallbackHandler-1.0, and LibActionButton-1.0; open-source code from What's Training?, Molinari, and Forever Journal; loot data from CMaNGOS classic-db; guides from the Polestar community guide project; and open fonts, sounds and emoji.
- **Inspired by** addons players already love, such as ElvUI, EllesmereUI, Plater, Details!, and Leatrix Plus, and by public community layout presets: seven of the eleven built-in layouts take their general idea from one.

Thank you to all of their authors. The full list, with every license, is in [Credits and third-party notices](THIRD_PARTY_NOTICES.md) and the [media credits](LICENSES/Media.md).

## License

EldoUI: Copyright 2026 Eldodeldo. conUI is a modified version of EldoUI and, like it, licensed under the [Apache License, Version 2.0](LICENSE) (see also [NOTICE](NOTICE)).

Bundled libraries, adapted code, data, fonts, and sounds keep their own licenses. The `EldoUI_LootData` folder is licensed under GPL-3.0-or-later because its data comes from CMaNGOS classic-db, and the `EldoUI_GuideData` folder under GPL-3.0 because its guides come from Polestar.
