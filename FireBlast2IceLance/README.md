# FireBlast2IceLance (WoW Forever)

**Shows the Ice Lance icon instead of Fire Blast in Blizzard's Cooldown Manager.**

FireBlast2IceLance is a tiny World of Warcraft addon for the Forever client. It does one thing: it changes a picture.

![The Cooldown Manager with the Ice Lance icon in place of Fire Blast](../docs/FireBlast2IceLance/screenshot.png)

---

**Project status:** Early version, before 0.1.

**Transparency:** FireBlast2IceLance is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one short Lua file (about 60 lines), kept readable and commented so that anyone can check it.

**License:** [MIT](LICENSE)

---

## Why it exists

The **Cooldown Manager** is the game's own row of cooldown icons (the bars you set up in the game's Cooldown Settings). It shows which of your spells are ready and how long the others have to go.

In Forever, **Fire Blast and Ice Lance share one cooldown**: using one puts both on cooldown. The Cooldown Manager, however, only offers Fire Blast to pick, not Ice Lance. So a frost mage who wants to see when Ice Lance is ready has to watch a Fire Blast icon, for a spell they hardly ever press. That is confusing in the middle of a fight.

This addon puts the **Ice Lance picture** on that icon. The cooldown is the same one, so the timer is right. Only the picture changes.

## What it does and what it does not

- Changes the icon **only on the Cooldown Manager's bars**.
- The cooldown, its timer, its glow and everything else stay as the game shows them.
- Fire Blast stays Fire Blast **everywhere else**: action bars, spellbook, tooltips, other addons.
- The game's **Cooldown Settings** window still lists it as Fire Blast. Pick Fire Blast there and the bar shows Ice Lance.
- There are no settings, no window and no commands. Installed = on. Disabled in the AddOns list = off.

## Install

1. Download the [Petynk Addons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `FireBlast2IceLance` (the one with `FireBlast2IceLance.toc` inside) into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.
4. On the character screen, under **AddOns**, check that FireBlast2IceLance is enabled.
5. In the game's Cooldown Settings, make sure **Fire Blast** is on one of your Cooldown Manager bars. If you do not use the Cooldown Manager yet, it has to be switched on in the game's options first (type "Cooldown Manager" into the search field of the options).

## Other spell pairs

The pairs are a short list at the top of `FireBlast2IceLance.lua`:

```lua
local ICONS = {
	["Fire Blast"] = "Ice Lance",
}
```

On the left is the spell as the Cooldown Manager shows it, on the right the spell whose picture to show instead. To add another pair, add one line in the same form, for example `["Spell A"] = "Spell B",`, save the file and type `/reload`. The names must be the **English** spell names, written exactly as in the game.

## New version notice

When someone in your guild or in your group has a newer FireBlast2IceLance than you, you get one line in the chat, once per session:

```
FireBlast2IceLance: a newer version 0.3 is out (you have 0.2). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, FireBlast2IceLance tells its version number to the other copies of FireBlast2IceLance in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group, and only from version 0.2 on (in a group from version 0.3 on): older versions do not take part.

## Questions and problems

**The icon is still Fire Blast.**
Is the addon enabled in the AddOns list? Was the game started again after copying the folder? Is it really the Cooldown Manager bar, not an action bar? (Action bars are left alone on purpose.)

**The game is not in English.**
The addon looks up the spells by their English names, so on a client in another language it does nothing. In that case write the spell names in your language into the list at the top of the file.

## Requirements

- World of Warcraft, Forever client (interface 16001), English game client.
- No other addons or libraries.
