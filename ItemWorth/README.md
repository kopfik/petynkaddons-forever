# Item Worth (WoW Forever)

**What the items of all your characters are worth on the auction house, and where they lie.**

Item Worth is a World of Warcraft addon for the Forever client. It adds up the items in the bags, banks, mailboxes and auctions of all your characters at auction house prices, so you see where your gold lies: in 585 Runecloth on a bank alt, in shards nobody sold yet.

![Item Worth: the items of all characters by their worth](../docs/ItemWorth/screenshot.png)

---

**Project status:** Early version (0.1).

**Transparency:** Item Worth is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](../LICENSE)

---

## What it does

- Lists the items of all your characters (bags, bank, mail, auctions), the most worth first: how many you have, who has the most of it and where, the price of one, the price of all, and how many were on the auction house at the last scan.
- At the top: **Inventory Value** (the items) + **Cash** (gold) = **Total Wealth** of all your characters. The mouse over it shows each character.
- Prices come from Auctionator (its last scan). An item it has no price for counts at what a merchant pays for it (in grey).
- Soulbound items are left out (they cannot be sold on the auction house). **Include Soulbound** adds them at the merchant price.
- Equipped items are not counted.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- [Syndicator](https://www.curseforge.com/wow/addons/syndicator): it remembers the items of your characters. Item Worth reads them from it. (It comes with Baganator.)
- [Auctionator](https://www.curseforge.com/wow/addons/auctionator) for the auction house prices. Without it only merchant prices.

## Install

1. Download the [petynkaddons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `ItemWorth` into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.
4. Log in once on each character (and open its bank once), so Syndicator knows its items.

## Use

Type `/worth` to open the list. Esc or a middle click in the window closes it. With [petynkaddons](../PetynkAddons/README.md) installed, the list is the **Worth** tab of the petynkaddons window instead of a window of its own.

At the auction house the list is also there: the gold coins icon on the right side of the auction house window (under the icons of Writ Finder and Craft Profit). `/worth` opens it there while the auction house is open.

- **Materials Only**: only trade goods (cloth, herbs, ore, leather...) and reagents.
- **Include Soulbound**: also the soulbound items, at the merchant price.
- **All Characters** (a list to choose from): one character: then only what that character has, and the sum of only that character.
- **Search**: only the items whose name has this in it.
- A click on a column header sorts by it, a second click the other way round.
- The mouse over an item shows its tooltip, where Syndicator lists who has it and where.
- Click an item: at the auction house it is searched for (Auctionator). Shift + click puts it into the chat.

The worth is what the items would bring at the auction house price of the last scan. Many of one item may sell slowly or for less: the **On AH** column shows how many others sell.

## New version notice

When someone in your guild or in your group has a newer Item Worth than you, you get one line in the chat, once per session:

```
Item Worth: a newer version 0.2 is out (you have 0.1). Download it from https://github.com/kopfik/petynkaddons-forever
```

How it works: after login, Item Worth tells its version number to the other copies of Item Worth in your guild, and when you join a group also to those in it (party, raid), in a hidden addon message (players do not see these in the chat). Whoever has a newer one tells it back. Nothing is downloaded or installed by itself, the game does not let addons do that. You update the same way as you installed it.

This works only in a guild or a group.
