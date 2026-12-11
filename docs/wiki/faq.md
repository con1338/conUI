# FAQ

## Is conUI really made with AI?

Yes. conUI is designed and written with AI assistance for WoW: Forever. It follows the same rules as any other addon: it only changes the interface and never plays for you.

## Does conUI work on Classic Era or Retail?

No. conUI is made for WoW: Forever (Interface 16001) and uses its API. It does not load on other game versions.

## Is conUI allowed under Blizzard's addon rules?

Yes. WoW: Forever limits what addons may do in combat, and conUI stays inside those limits: it changes how the UI looks and where things sit, and shows only what the game tells addons. It never plays for you (no automatic rolls, no automatic gear swaps) and never works out combat information the game hides. Where the game hides a value in combat, conUI shows the game's own display of it or nothing.

## The game says conUI is out of date

Tick **Load out of date AddOns** on the AddOns list of the character screen. This happens when Blizzard raises the interface number before a new conUI version is out.

## The Loot Guide says its data is not installed, or chat emoji do not show

The Loot Guide data (`EldoUI_LootData`), the guides (`EldoUI_GuideData`), the gear simulator (`EldoUI_LootSim`), the emoji pictures (`EldoUI_Emoji`), the German texts (`EldoUI_Locale_deDE`) and the server prices (`EldoUI_MarketData`) are separate addon folders. They must sit directly in `Interface\AddOns`, next to `EldoUI`, not inside it. A release zip already has them in the right place.

## Another addon already does this. Do they clash?

For recognized addons, conUI offers choices for supported overlapping jobs: Bags stays off while Bagnon, AdiBags or Baganator is loaded, Nameplates while Plater is loaded, and Action Bars while Bartender4 or Dominos is loaded. With addons that do many small things, such as Leatrix Plus, only the parts both do step back. You pick who handles each job on the Other addons page (`/eui addons`) or in the setup. See [Using conUI with other addons](other-addons.md).

## Where are my settings, and how do I start over?

Your settings live in `WTF\Account\<account>\SavedVariables\EldoUI.lua`. In game, `/eui profile reset` resets the profile you use, and `/eui install` runs the setup again. To keep your current setup safe first, `/eui export` gives you a share string you can import later.

## Can I use my setup on another character or share it?

Yes. Profiles can be shared by every character on the account (`/eui profile use <name>`), and `/eui export` makes a share string that someone else imports with `/eui import`. See [Layouts and presets](layouts.md#sharing-a-setup).

## Why do some changes ask for a reload?

A few settings only take effect after the UI reloads. Forever blocks addons from reloading on their own, so conUI shows a banner with a Reload button instead.

## A frame is in the wrong place

`/eui move`, then Shift-right-click the frame to put it back where the layout wants it. `/eui resetlayout` resets every frame.

## How do I report a problem?

1. Type `/eui errors` to open conUI's error log in its own window (the Errors tab in chat shows the same log).
2. Press **Report** on the error. Review the report for personal details before copying it. The preview includes the version and basic setup details.
3. Open the [bug form](https://github.com/con1338/conUI/issues/new?template=bug_report.yml), paste it in, and add a few words on what you were doing.

conUI never sends anything by itself: a report leaves the game only when you paste it.

For a problem without an error, `/eui diag copy` gives you the version and setup details as text. Screenshots help too.

## Who made conUI?

conUI is a fork of [EldoUI](https://github.com/Eldodeldo/EldoUI) by Eldodeldo. EldoUI is its own addon, written from scratch for WoW: Forever with AI assistance. The open-source code, data, fonts and sounds it builds on, and the work that inspired it, are credited in [Credits and third-party notices](../../THIRD_PARTY_NOTICES.md). In game, the Thanks page (`/eui thanks`, or the Thanks link at the foot of the options sidebar) names the people who helped build it.

## Which layouts can I choose?

conUI offers eleven built-in presets, listed in [Layouts and presets](layouts.md). Version 0.7.1000 begins with a fresh conUI profile; profile and preset updates are supported from that version onward.

## Can I play conUI in German?

Yes. A German client starts in German; otherwise pick **Deutsch** under General > **conUI language** in `/eui` and reload. conUI's own texts switch to German; the game's own texts keep the game's language. conUI has no other languages: Danish and the Loot Guide's other translations were removed. If you had picked Dansk, conUI shows English; delete the old `EldoUI_Locale_daDK` folder in `AddOns`.
