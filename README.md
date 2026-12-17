# petynkaddons (WoW Forever)

**A set of small World of Warcraft addons for the Forever client (interface 16001), in one download.**

Each addon is its own folder and works on its own: install all of them, or only those you want, and switch them on or off one by one on the character screen under **AddOns**.

| Addon | What it does |
|---|---|
| [Buff Checker](BuffChecker/README.md) | Your own action bar whose buttons know whether their buff is on. |
| [Cooldown Tracker](CooldownTracker/README.md) | Follows long cooldowns - Mooncloth, transmutes, any spell or item - on all your characters, and shows when they are ready, like the quest tracker. |
| [Craft Profit](CraftProfit/README.md) | Lists the recipes of your professions by the profit of crafting them: auction house price of the product minus the materials. |
| [Custom Counter](CustomCounter/README.md) | Follows how much you have of something (items, gold, currencies, skills, reputations) and keeps your progress towards a goal on the screen, like the quest tracker. |
| [DisenchantTooltip](DisenchantTooltip/README.md) | Remembers what your disenchanted items turned into, and shows it in their tooltip. |
| [FireBlast2IceLance](FireBlast2IceLance/README.md) | Shows the Ice Lance icon instead of Fire Blast in Blizzard's Cooldown Manager. |
| [Item Worth](ItemWorth/README.md) | What the items of all your characters are worth on the auction house, and where they lie (needs Syndicator). |
| [Kill Counter](KillCounter/README.md) | Counts how many of chosen mobs (or players) you have killed, and keeps the numbers on the screen like the quest tracker. |
| [Mail Bank](MailBank/README.md) | All items from your mailbox in one window, like one big bag. |
| [petynkaddons](PetynkAddons/README.md) | All the addons of the pack in one window (`/paf`) and in Options > AddOns: what each one does, whether it is on, and a button that opens it. |
| [Rested Tracker](RestedTracker/README.md) | How much rested experience each of your characters has, and in how many days it is full (also with the Legacy talent), like the quest tracker. |
| [Town FPS](TownFPS/README.md) | A lower frame rate limit in towns full of players (while resting), the normal one elsewhere. |
| [Writ Finder](WritFinder/README.md) | The cheapest Durotar Supply and Logistics reputation: Craftsman's Writs and Waylaid Crates on the auction house, with the price of 100 reputation. |

Click an addon's name for its full description, screenshot and how to use it.

---

**Transparency:** These addons are written entirely by AI. All of the code and the documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addons should do, testing them in the game and reporting what was wrong. Each addon is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](LICENSE)

---

## Install

1. Download this repository (on the web page: **Code / Download ZIP**, then unpack it).
2. Copy the addon folders you want (`BuffChecker`, `CooldownTracker`, `CraftProfit`, `CustomCounter`, `DisenchantTooltip`, `FireBlast2IceLance`, `ItemWorth`, `KillCounter`, `MailBank`, `PetynkAddons`, `RestedTracker`, `TownFPS`, `WritFinder`) into `World of Warcraft/_forever_/Interface/AddOns/`. The `docs` folder is not needed.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again (or log out to the character select screen and back in).
4. On the character screen, under **AddOns**, check that the addons are enabled.

## Update

Download the ZIP again and copy the folders over the old ones. Your settings and data are kept: the game stores them separately, in `WTF/Account/<account>/SavedVariables/`.

Each addon has its own version number. When someone in your guild or in your group has a newer version of an addon than you, that addon writes one line in the chat telling you so.

## History

Until December 2026 each addon had its own repository (`buffchecker-forever`, `cooldowntracker-forever`, ...). Their whole history was moved here, and they are no longer updated.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries, except Item Worth, which needs Syndicator (Auctionator for the prices).
