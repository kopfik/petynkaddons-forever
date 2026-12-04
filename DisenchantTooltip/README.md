# DisenchantTooltip (WoW Forever)

**Remembers what your disenchanted items turned into, and shows it in their tooltip.**

DisenchantTooltip is a World of Warcraft addon for the Forever client. Every time you disenchant an item, it writes down what came out. Later, when you hover over the same item, its tooltip tells you what it will probably turn into:

```
Disenchants to (8x):
  1-3 Strange Dust          88%
  1 Lesser Magic Essence    12%
```

So before you disenchant, sell or keep an item, you know what you can expect from it, based on your own experience.

---

**Project status:** Early version (0.1).

**Transparency:** DisenchantTooltip is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](LICENSE)

---

## How to read the tooltip

```
Disenchants to (8x):
  1-3 Strange Dust          88%
  1 Lesser Magic Essence    12%
```

| Part | Meaning |
|---|---|
| `(8x)` | You have disenchanted this item 8 times. Everything below is based on these 8. |
| `1-3 Strange Dust` | Strange Dust came out, at least 1 and at most 3 at once. A single number (`1`) means it was always the same amount. |
| `88%` | In 88 % of the disenchants (7 of the 8) Strange Dust came out. |

The percentages do not have to add up to 100 %. One disenchant can give two different materials, and then both count.

The more often you have disenchanted an item, the more you can trust the numbers. After 1 or 2 disenchants it is just a hint.

## What it does

- Notices when **you** disenchant an item and records what came out of it.
- Remembers it **per kind of item** (by item ID). Every copy of the same item shows the same line, also in your bank, at a vendor or in a chat link.
- Learns **only from your own disenchants**. An item you never disenchanted shows nothing. There is no built-in database of what items give.
- The records are **shared by all your characters** on the account. What your enchanter learns, your other characters see too.

There is nothing to set up. Install it and disenchant as usual.

## Install

1. Download the [Petynk Addons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `DisenchantTooltip` (the one with `DisenchantTooltip.toc` inside) into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game, or log out to the character select screen and back in.
4. On the character screen, under **AddOns**, check that DisenchantTooltip is enabled.

The records are stored by the game in `WTF/Account/<account>/SavedVariables/DisenchantTooltip.lua`, not in the addon folder. You can replace the addon folder with a newer version and keep them. To move them to another computer, copy that file (with the game closed).

## Chat commands

| Command | What it does |
|---|---|
| `/detip` | Tells how many items it remembers. |
| `/detip debug` | Writes into the chat what the addon sees while you disenchant. For finding out why something was not recorded. Again to switch it off. |

## How it knows which item it was

You do not need this to use the addon, but it explains the rare case when a disenchant is not recorded.

1. When you start the Disenchant cast, the game tells the addon the name of the item, and the addon notes what is in your bags.
2. When the loot window opens, what is in it is what the item turned into.
3. The item is found in your bags by its name. If that is not clear (two different items with the same name), it is the one that is gone from your bags.

A disenchant may therefore not be recorded when:

- you cancel the cast, or it fails;
- something else leaves your bags at the same moment (you sell or destroy an item while disenchanting) and the name did not help;
- the loot does not come within 10 seconds of the cast.

Nothing is recorded wrongly in these cases, it is just skipped. Loot from mobs and chests is never mistaken for a disenchant.

## New version notice

When someone in your guild or in your group has a newer DisenchantTooltip than you, you get one line in the chat, once per session:

```
DisenchantTooltip: a newer version 0.3 is out (you have 0.2). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, DisenchantTooltip tells its version number to the other copies of DisenchantTooltip in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group, and only from version 0.2 on (in a group from version 0.3 on): older versions do not take part.

## Questions and problems

**An item shows nothing in its tooltip.**
You have not disenchanted that item yet (on any of your characters).

**I disenchanted something and it was not recorded.**
Type `/detip debug`, disenchant another one and read what the chat says. See also [How it knows which item it was](#how-it-knows-which-item-it-was).

**How do I start over?**
Close the game and delete `WTF/Account/<account>/SavedVariables/DisenchantTooltip.lua`. All records are gone then, for all characters.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries.
