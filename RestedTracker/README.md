# Rested Tracker (WoW Forever)

**How much rested experience each of your characters has, and in how many days it is full, like the quest tracker.**

Rested Tracker is a World of Warcraft addon for the Forever client. It remembers the rested experience of each of your characters, so you see them all on any character:

```
13 Kopfik
  - 36%, full in 7d 14h
```

It looks and works like its sibling addons Cooldown Tracker and Kill Counter.

![Rested Tracker: the rested experience of all characters on the screen](../docs/RestedTracker/screenshot.png)

---

**Project status:** Early version (0.1).

**Transparency:** Rested Tracker is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](../LICENSE)

---

## What it does

- Keeps the rested experience of all your characters that are still levelling. Each character is added when it logs in.
- Remembers whether a character logged out resting (in an inn or a city) or outside, and counts how its rested experience grows while you play others:
  - resting: 5% of a level for every 8 hours, full (150% of a level) in 10 days,
  - outside: 4 times slower.
- Counts with the **Legacy talent** of each character that has it: up to 180% of a level, gained 20% faster (the same 10 days from empty to full).
- Shows each character with its level, how much rested it has in % of a level and in how long it is full (or a green Full). A "zzz" icon marks the characters that rest in an inn or a city.
- Its **world buffs** (Rallying Cry of the Dragonslayer, Warchief's Blessing): their icons at the right end of the character, with the time left under them, as the game shows it at its buffs. The time stops while the character is logged out, as it does in the game. In an instance the game may hide the buffs from addons: the last time read stays. Not in **Compact**.
- Characters at the highest level are left out: rested experience is of no use to them. Characters below level 6 (bank alts) are left out too, unless you add them with **Add this character**. A character that reaches level 6 is in the list by itself.

## Install

1. Download the [petynkaddons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `RestedTracker` into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.
4. Log in once on each character you want to follow.

The numbers are stored by the game in `WTF/Account/<account>/SavedVariables/RestedTracker.lua`.

## Use

Type `/rested` or middle-click (mouse wheel) the **Rested** bar on the screen to open the list. Esc or a middle click in the window closes it. With [petynkaddons](../PetynkAddons/README.md) installed, the list is the **Rested** tab of the petynkaddons window instead of a window of its own.

- **show** (checkbox) says whether the character is on the screen.
- **character**, **level**, **rested** (in % of a level, as it is now).
- **logged out**: resting (in an inn or a city) or outside. For the character you play it says "now".
- **full in**: how long until its rested experience is full.
- **Remove** forgets a character (a deleted one). It comes back when it logs in again.
- **Add this character** (top right, only on a character below level 6) puts the character you are logged in on in the list. **Remove** in its line takes it out again.
- **legacy** (checkbox): tick it for each character that has the Legacy talent. It ticks itself when the character has more than 150%, or when it logs in and has gained more while away (2 hours or more) than it could without the talent.
- **Compact** puts only the % on the same line as the name, at its right end (no time until full). The button left of the - on the tracker's bar switches it too.
- **Frame** puts a window frame around the tracker on the screen. Its X hides it, as **Hide** does.
- **Hide** hides the tracker on the screen. `/rested hide` and `/rested show` do the same (also from a macro).
- **Alt + drag** moves the tracker on the screen.

The rested experience of a character that is not logged in is counted from the rules of the game, not read from the game, so it can differ a little. It is right again when the character logs in.

## New version notice

When someone in your guild or in your group has a newer Rested Tracker than you, you get one line in the chat, once per session:

```
Rested Tracker: a newer version 0.2 is out (you have 0.1). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, Rested Tracker tells its version number to the other copies of Rested Tracker in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries.
