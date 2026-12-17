# petynkaddons (WoW Forever)

**One page in Options > AddOns for all the addons of the petynkaddons pack.**

petynkaddons is a small World of Warcraft addon for the Forever client. Instead of a separate entry in **Options > AddOns** for each addon of the pack, there is one page called **petynkaddons**. It lists all the addons of the pack, each with one line about what it does, and a button that opens its window.

---

**Project status:** Early version (0.1). The settings of the other addons are going to move to this page, one by one.

**Transparency:** petynkaddons is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](../LICENSE)

---

## Install

1. Download the [petynkaddons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `PetynkAddons` (the one with `PetynkAddons.toc` inside) into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.

## Use

Type `/paf` (or `/petynkaddons`) for the petynkaddons window. You can move it with the mouse, and Esc closes it. The same list is also in **Options > AddOns > petynkaddons**, if you go there by hand. `/paf` does not open the Options, because that also opens the game menu (the first Esc then closes only the Options) and loses your target.

In both, each addon of the pack has one row:

- **its name and version**: grey with "not enabled" when the addon is switched off on the character screen, or "not installed" when its folder is not in `AddOns`.
- **what it does**, in one line.
- **Open** (with its chat command): opens the addon's window, the same as typing the command. Addons without a window of their own (Disenchant Tooltip, Fire Blast 2 Ice Lance, and Mail Bank, which opens at the mailbox) have no button.
- **Town FPS** has its settings right on its row instead: **On** (off = the world limit everywhere, for a while), **World** and **Town** (the frame rate limits: type the numbers and press **Save** or Enter).

Some addons of the pack put their window into the petynkaddons window as a tab (under the window, as in the character window). Their command and their **Open** button then open that tab. These are Buff Checker, Cooldown Tracker, Custom Counter, Item Worth, Kill Counter and Rested Tracker. Without petynkaddons each of them opens a window of its own, as before.

The other addons of the pack have no entry of their own in Options > AddOns: this page is the only one.

## Tracker columns

The trackers of the pack on the screen (Cooldown Tracker, Custom Counter, Kill Counter, Rested Tracker) snap together into columns:

- **Alt + drag** a tracker and drop it with its top edge just under another tracker: it goes into that tracker's column, right under it. This also changes the order in a column.
- In a column the folded-up trackers are always on top and the open ones under them, so a tracker always opens downwards and the ones under it move down. Nothing overlaps.
- **Alt + drag the top tracker** of a column moves the whole column. Any other tracker is taken out of the column as soon as you start dragging it (the others close the gap), and stays loose when you drop it away from the trackers.
- **One open at a time** (the tick at the bottom of the Addons tab, on by default): opening a tracker of a column folds up the others in it. **Shift + click** its + opens it and leaves the others open too.

Without petynkaddons each tracker stands where you put it, as before.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- No other addons or libraries. It works with any of the addons of the pack, or with none.
