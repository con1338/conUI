# conStar

conStar is conUI's own guide window. It follows community leveling, class quest, profession, reputation and collection guides. The guide texts are in English; the window and settings follow conUI's language choice.

## Start a guide

Open `/eui`, select **conStar**, and use **Guide > Guide on the guide spot** to choose conStar if another guide is selected.

1. Use `/eui eldostar show` for the guide window, or `/eui eldostar guides` for the guide list in the Journal under **My Adventure: Guides**.
2. If the list is unavailable, turn on **Loot Guide** and **My Adventure** in the module list. Choose conStar as the guide provider on conStar's settings page.
3. Use **For this character** to find matching guides, **All guides** to browse the full list, or search by name. Click a guide to start or continue it.

The guide title in the window opens the list again. At the level cap, conStar waits until you start a guide. The `EldoUI_GuideData` companion folder must be installed; it loads when conStar needs the guides. Guide availability depends on that data and your character.

The **Class quests** section lists unfinished quests that have opened for your class and race. Select a quest to see its steps in the Journal.

## Follow the steps

- The window shows the step, its tip and its goals. Goals update from the information the game makes available, such as your quest log, bags, level, reputation and professions. Click to tick a goal the game cannot check.
- When a guide asks you to wait, the countdown starts after the required goals above it are complete.
- **Next** advances to the next step. **Skip** marks this step skipped. **Undo** takes back the last move, skip or check-off.
- **Move on by itself** in the Guide tab advances a step when its goals are complete; turn it off to advance with Next.
- A route can check an item's own cooldown when that item is on one of your action buttons. The global cooldown does not count toward it.
- **Waypoint to the goal** uses the Waypoints module. A guide's coordinates take priority, with quest locations from the Loot Guide where available. A missing location cannot supply an arrow.

conStar never accepts or turns in a quest, buys an item or moves your character. You perform the actions in the guide.

## Route choices

For guides with group-quest choices, the **Group quests** setting can ask for each quest, include group quests, or skip them. Answers belong to your character. **Saved group quests** lets you revisit an answer while its choice is still ahead on the route. **Dungeons in leveling guides** selects which dungeon routes you want to include.

**Use deathskips** is off by default and unavailable in Hardcore. When enabled for another character, a guide can offer a route through a graveyard. You perform every action yourself. Reaching the named graveyard alive completes that goal.

## Pick who uses the guide spot

On conStar's settings page, **Guide > Guide on the guide spot** offers Automatic, conStar, RestedXP, Guidelime and Off. Automatic selects RestedXP when installed and enabled, otherwise conStar. Guidelime is an explicit choice. A selected external guide still needs its own addon and guides installed.

Only the chosen provider is placed in the layout's guide spot. This choice does not disable another addon; the page reports unavailable providers and any reload needed for positioning. See [Using conUI with other addons](other-addons.md).

## Window and progress

The **Window** tab offers Standard or Compact view, text size, tips, goals along the way, transparency, a window lock and visibility rules. Standard has a resize grip unless locked; **Reset the size** restores its size. `/eui eldostar show` reopens a closed window and `/eui eldostar hide` closes it.

Progress is saved per character and guide. **Stop the guide** keeps your place. Starting that guide again continues it; **Start the guide over** asks before clearing its progress. The Journal's guide list also offers Start over when you right-click a guide with progress.

Money and arrival goals stay complete after you spend the money or leave the place. Undo can restore their earlier progress.

conStar's route progress is separate from [My Adventure](my-adventure.md), which records your character's story, runs, quests and notes. See [Saved data](saved-data.md) before moving or replacing saved files.
