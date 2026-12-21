# Custom Counter (WoW Forever)

**Follows how much you have of something (items, gold, currencies, skills, reputations) and keeps your progress towards a goal on the screen, like the quest tracker.**

Custom Counter is a World of Warcraft addon for the Forever client. Collecting 20 Frozen Orbs, saving up 500 gold, levelling Tailoring to 300, grinding to Exalted? You pick what to follow and how much of it you want, and the progress stays on the screen, in the same style as your quest list:

```
Frozen Orb
  - 12/20 (60%)
```

It looks and works like its sibling addon Kill Counter, which counts kills instead.

![Custom Counter: the counts on the screen (left) and the /cc list](../docs/CustomCounter/screenshot.png)

---

**Project status:** Early version (0.1).

**Transparency:** Custom Counter is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](LICENSE)

---

## Contents

- [The idea in one minute](#the-idea-in-one-minute)
- [Install](#install)
- [First setup, step by step](#first-setup-step-by-step)
- [What it can follow](#what-it-can-follow)
- [How to add things](#how-to-add-things)
- [The counts on the screen](#the-counts-on-the-screen)
- [The /cc window, piece by piece](#the-cc-window-piece-by-piece)
- [Chat commands and macros](#chat-commands-and-macros)
- [New version notice](#new-version-notice)
- [Questions and problems](#questions-and-problems)
- [Requirements](#requirements)

---

## The idea in one minute

1. A quest wants 20 Frozen Orbs. You type `/cc`, click into the **Add** field, Shift + click a Frozen Orb in your bags and press **Add**.
2. You type `20` into its **goal** box.
3. The screen now shows `Frozen Orb - 12/20 (60%)` and updates by itself every time an orb enters or leaves your bags.
4. At 20 it turns grey with a green tick, like a finished quest objective.

**Custom Counter does not count anything itself.** It reads the real amounts from the game whenever they change. If you sell, use or bank something, the number goes down. There is nothing to reset and nothing that can get out of step.

## Install

1. Download the [Petynk Addons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `CustomCounter` (the one with `CustomCounter.toc` inside) into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game, or log out to the character select screen and back in.
4. On the character screen, under **AddOns**, check that Custom Counter is enabled.

The list is stored by the game in `WTF/Account/<account>/SavedVariables/CustomCounter.lua`, not in the addon folder. You can replace the addon folder with a newer version and keep your list. To move it to another computer, copy that file (with the game closed).

## First setup, step by step

1. Type **`/cc`** in chat. The Custom Counter window opens.
2. Add what you want to follow (see [How to add things](#how-to-add-things)). The easiest is: click into the **Add** field, **Shift + click** an item in your bags, press **Add**.
3. Optional: type a number into the **goal** box of the line and press Enter.
4. Hold **Alt** and drag the counts on the screen to where you want them.
5. Close the window (Esc, the X, or a middle click on the window).

Every character has **its own list**.

## What it can follow

| Kind | What "have" means | Example |
|---|---|---|
| **Item** | How many you have **in your bags** (the reagent bag counts, the bank does not). | `Frozen Orb 12/20` |
| **Gold** | Your money, in whole gold coins. | `Gold 347/500` |
| **Currency** | Anything from the Currency tab of the character window: emblems, tokens, marks... | `Emblem of Heroism 41/60` |
| **Skill** | The level of anything from the Skills tab: professions, Cooking, Fishing, First Aid, Riding, weapon skills... | `Tailoring 287/300` |
| **Reputation** | Your standing with a faction and the way to the next standing, as the game shows it. | `Honored 11,931/12,000 (99%)` |

For a reputation the goal is the next standing, set by the game. You do not type one.

## How to add things

There are several ways. Use whichever is handiest.

**Shift + click into the Add field.** Click into the **Add** field (first line of the list), then **Shift + click** an item in your bags, a currency in the Currency tab or a profession, and press **Add**. This is the easiest way.

**Drag an item** from your bags onto the **Add** field, then press **Add**.

**Type it** into the **Add** field:

- an item ID, the number in the Wowhead link of the item (`wowhead.com/classic/item=43102` → `43102`);
- the name of an item that is in your bags;
- the name of a currency (its header in the Currency tab must be open, not folded up);
- the name of a skill, for example `Tailoring` (its header in the Skills tab must be open);
- `gold`.

**The buttons:**

- **Add gold** adds your gold.
- **Add rep** opens a menu of all factions in your Reputation tab.
- **Add skill** opens a menu of all skills in your Skills tab.

Factions and skills under a **folded** header in the Reputation or Skills tab are not in these menus and cannot be found by name. Open the header in the game's window first.

## The counts on the screen

```
Custom Counter              [-]
  Items                     [-]
    Frozen Orb
      - 12/20 (60%)
  Professions               [-]
    Tailoring
      - 287/300 (95%)
  Reputation                [-]
    Argent Dawn
      - Honored 11,931/12,000 (99%)
```

- **Custom Counter** is the top bar. Its button on the right folds everything up and opens it again. A **middle click** (pressing the mouse wheel) on it opens the `/cc` window.
- Under it are the sections, each folding up on its own: **Items**, **Currencies** (gold is here too), **Professions** (the skills under the Professions header of the Skills tab, plus Cooking, First Aid and Fishing), **Skills** (all other skills) and **Reputation**. A section with nothing to show is left out.
- Only lines with the **show** box ticked are on the screen.
- With a goal the line shows `have/goal (percent)`. With the **left** box ticked it shows how many are still missing instead: `707/900 (193 left)`.
- A reached goal turns grey with a green tick.
- **Compact** (in the window) puts the count on the same line as the name, at its right end. The button left of the - on the tracker's bar switches it too.
- **Frame** (in the window) puts a window frame around the counts, with a gear button (opens `/cc`) and an X (hides the counts).
- **Move** the counts with **Alt + drag**.

## The /cc window, piece by piece

Open it with **`/cc`** (also `/customcounter`) or with a middle click on the **Custom Counter** bar. Esc, the X or a middle click anywhere over the window closes it. With [petynkaddons](../PetynkAddons/README.md) installed, the list is the **Counters** tab of the petynkaddons window instead of a window of its own.

**Top line:** **Add gold**, **Add rep** and **Add skill** (see [How to add things](#how-to-add-things)), and **Search** (top right), which shows only the lines whose name contains the typed text. The X in it clears it. The arrows and dragging are off while you search.

**The list.** The first line, **Add:**, is the field for adding. Every other line is one thing you follow, from left to right:

| Part | What it does |
|---|---|
| show | Ticked = on the screen. Unticked = stays in the list, not on the screen. Ticked lines are always at the top of the list, unticked ones under them. |
| Icon | Hover over it for the game's own tooltip of the item or currency. |
| Name | What is followed. |
| have | How much you have now. |
| goal | Optional. With a goal the count shows as `have/goal (percent)`. Empty it to show just the count. |
| left | Needs a goal. Shows how many are still missing instead of the percent. |
| Arrows | Move the line up or down (also on the screen). They move a line only among the ticked lines, or among the unticked ones. |
| Name (drag) | Drag the name of a line up or down to move it there: a gold line shows where it goes, near the top or the bottom the list scrolls. The same rules as the arrows. |
| Remove | Takes the line out of the list. Nothing is lost, the amounts are always read from the game. |

**Bottom line**

- **Frame**, **Compact**: see [The counts on the screen](#the-counts-on-the-screen).
- **Hide** hides the counts on the screen. The lines keep their show ticks, so unticking Hide brings everything back as it was.
- **Sort A-Z** puts the list in alphabetical order (ticked and unticked lines each on their own). The arrows can change it afterwards.

## Chat commands and macros

| Command | What it does |
|---|---|
| `/cc` | Opens or closes the window. |
| `/cc add 43102` | Adds an item by ID. Also `/cc add gold`, `/cc add <item name>` or a Shift + clicked item link. |
| `/cc hide` / `/cc show` | Hides or shows the counts on the screen, like the **Hide** box. |

All of them work from a macro.

## New version notice

When someone in your guild or in your group has a newer Custom Counter than you, you get one line in the chat, once per session:

```
Custom Counter: a newer version 0.3 is out (you have 0.2). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, Custom Counter tells its version number to the other copies of Custom Counter in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group, and only from version 0.2 on (in a group from version 0.3 on): older versions do not take part.

## Questions and problems

**The number went down although I did not use anything.**
Items are counted in your **bags only**. Did you put some into the bank or send them by mail?

**I cannot find a skill, currency or faction.**
Its header in the game's Skills, Currency or Reputation tab is probably folded up. Open it there and try again.

**The counts are not on the screen.**
Is at least one line ticked? Is **Hide** ticked? Is the top bar folded up (click its button)?

**Can I follow the same item on two characters together?**
No. Every character has its own list and its own amounts.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries.
