# Cooldown Tracker (WoW Forever)

**Follows long cooldowns - Mooncloth, transmutes, any spell or item - on all your characters, and shows when they are ready, like the quest tracker.**

Cooldown Tracker is a World of Warcraft addon for the Forever client. It remembers when the cooldowns of each of your characters end, so you see them all on any character:

```
Kopfik
  Mooncloth
    - 2d 14h
  Transmute: Arcanite
    - Ready
```

It looks and works like its sibling addons Kill Counter and Custom Counter.

![Cooldown Tracker: the cooldowns on the screen (left) and the /cdt list](../docs/CooldownTracker/screenshot.png)

---

**Project status:** Early version (0.1).

**Transparency:** Cooldown Tracker is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude); the maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that it can be inspected directly.

**License:** [MIT](LICENSE)

---

## What it does

- Finds profession cooldowns by itself: those of the open profession window, and a recipe you craft that gets a cooldown. Mooncloth and the transmutes are put in the list as soon as the profession window shows that the character knows them.
- Follows any spell or item you add (Hearthstone, a trinket...).
- Keeps the cooldowns of all your characters: each character saves the time when its cooldowns end, and every character shows them all, one section per character.
- Shows how long until each is ready (2d 14h, 14h 20m, 35m) or a green Ready, in the style of the quest tracker and optionally inside a window frame.
- Writes a line in the chat when a cooldown is ready - also the ones that got ready while you were away, after login.

## Install

1. Download the [Petynk Addons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `CooldownTracker` into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game, or log out to the character select screen and back in.

The cooldowns are stored by the game in `WTF/Account/<account>/SavedVariables/CooldownTracker.lua`.

## Use

Type `/cdt` or middle-click (mouse wheel) the **Cooldowns** bar on the screen to open the list; Esc or a middle click in the window closes it. With [petynkaddons](../PetynkAddons/README.md) installed, the list is the **Cooldowns** tab of the petynkaddons window instead of a window of its own.

- **Profession cooldowns:** open the profession window once on each character; its recipes that are on cooldown are added. A recipe crafted later with a cooldown is added too.
- **Add:** (first line of the list): click into the field, then **Shift + click** a spell in your spellbook, an item in your bags or a recipe in the profession window, and press **Add**. You can also drag an item or a spell onto the field, or type an item ID (from the Wowhead URL) or the name of a spell you know or of an item in your bags. It is added to the character you are logged in on.
- **show** (checkbox) says whether the line is on the screen.
- **The icon** shows the game's tooltip of the spell or item.
- **character** is whose cooldown it is; **ready in** is how long until it is ready.
- **Remove** stops following it (also for another character, e.g. a deleted one). A profession cooldown removed by hand is not found by itself again; add it by hand to have it back.
- **On the screen** the lines are split into one section per character (the one you are logged in on first, the soonest ready at the top), under a **Cooldowns** bar, as in the quest tracker. The button on the right of each bar folds that section, or with the top bar everything, up and opens it again. A **click** on a profession cooldown of the character you are logged in on (its icon or name) opens it in the profession window; on an item (Salt Shaker, Hearthstone...) it uses the item. Not in combat.
- **Compact** puts the time on the same line as the name, at its right end. The button left of the - on the tracker's bar switches it too.
- **Frame** puts a window frame around the cooldowns on the screen. Its X hides them, as **Hide** does.
- **Hide** hides the cooldowns on the screen; the lines keep their show ticks. `/cdt hide` and `/cdt show` do the same (also from a macro).
- **Chat when ready** turns the line in the chat on or off.
- **Alt + drag** moves the cooldowns on the screen.
- `/cdt add <item ID or name>` adds that (also from a macro, e.g. `/cdt add Hearthstone`).

The time of another character is the one it saved when it was last online. A cooldown reset early by the game is seen only when that character opens its profession window again.

## New version notice

When someone in your guild or in your group has a newer Cooldown Tracker than you, you get one line in the chat, once per session:

```
Cooldown Tracker: a newer version 0.2 is out (you have 0.1). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, Cooldown Tracker tells its version number to the other copies of Cooldown Tracker in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries.
