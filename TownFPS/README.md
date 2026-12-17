# Town FPS (WoW Forever)

**A lower frame rate limit in towns full of players, the normal one elsewhere.**

Town FPS is a small World of Warcraft addon for the Forever client. Towns like Orgrimmar, Thunder Bluff or Undercity, full of players, are where the graphics card works hardest, and the game is no better there at 120 frames per second than at 80. Town FPS sets the game's frame rate limit lower while you are resting, and back to the normal one when you leave.

![Town FPS: its settings on its row of the petynkaddons window](../docs/TownFPS/screenshot.png)

---

**Project status:** Early version (0.1).

**Transparency:** Town FPS is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](../LICENSE)

---

## What it does

- While you are **resting** (the "zzz" by your portrait: in a town, an inn, by a sleeping bag) the frame rate limit is the **town** one, 80 at first.
- Elsewhere it is the **world** one: at first the limit you had set in the game (Options > Graphics > Max Foreground FPS), or 120 when there was none.
- It changes the game's own setting (Options > Graphics > Max Foreground FPS). When the change comes in combat, it is made when the combat ends.
- **Off** for a while: the world limit everywhere, until you switch it on again.

When you switch the addon off on the character screen, the game keeps the limit Town FPS set last. If that was the town one, set it back in Options > Graphics.

## Install

1. Download the [petynkaddons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `TownFPS` into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.

The settings are stored by the game in `WTF/Account/<account>/SavedVariables/TownFPS.lua`.

## Use

- `/fpscap 120 80`: the limit in the world and in town.
- `/fpscap off`, `/fpscap on`: switch it off for a while, and on again.
- `/fpscap`: what is set, and the limit now. `/townfps` is the same command.

With [petynkaddons](../PetynkAddons/README.md) installed, the same settings are on the Town FPS row of its window (`/paf`): **On**, **World** and **Town**. Type the numbers and press **Save** (or Enter).

## New version notice

When someone in your guild or in your group has a newer Town FPS than you, you get one line in the chat, once per session:

```
Town FPS: a newer version 0.2 is out (you have 0.1). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, Town FPS tells its version number to the other copies of Town FPS in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries.
