# Craft Profit (WoW Forever)

**Lists the recipes of your professions by the profit of crafting them: what the product sells for on the auction house, minus what its materials cost.**

Craft Profit is a World of Warcraft addon for the Forever client. It reads the recipes of your professions when you open their windows, takes the prices from Auctionator and from the merchants you visit, and shows which crafts earn the most.

![Craft Profit: the recipes by profit, on the auction house](../docs/CraftProfit/screenshot.png)

---

**Project status:** Early version (0.1).

**Transparency:** Craft Profit is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](../LICENSE)

---

## Install

1. Download the [petynkaddons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `CraftProfit` (the one with `CraftProfit.toc` inside) into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.

Needs [Auctionator](https://www.curseforge.com/wow/addons/auctionator) for the auction house prices (its scans fill the price database Craft Profit reads).

## Use

1. **Open your profession windows** once on each character: the recipes you know that make an item are read (enchants are left out, they are not sold on the auction house).
2. **Open the merchants** that sell materials (thread, vials, flux...): all their goods are read at once, no need to page through them.
3. **Do a full scan with Auctionator** now and then: its prices are used for everything.

Then click the **profession icon** (hammer and pick) on the right side of the auction house, under the icon of AllTheThings if you have that addon, or type `/cprofit` anywhere. The list shows the recipes of the character you are logged in on:

- **Prof.**: the profession, as its icon. **Product**: in the colour of its quality.
- **Material Cost**: one craft, each material at the cheaper of auction house and vendor.
- **Sale Price**: the products of one craft (x3: a craft makes 3) at the auction house price, minus its 5 % cut.
- **Profit** (green **+**, red **-** for a loss) and **ROI**, the return on investment: profit in % of the material cost. Sorted by profit; a click on a column header sorts by it.
- **On AH**: how many were on the auction house. Many: it may sell slowly.
- **Profitable Only**, **Known Prices Only** and the search field (name or profession) filter the lines.
- **Include Unlearned** (needs [AtlasLoot](https://www.curseforge.com/wow/addons/atlaslootclassic), Classic or Continued): also the recipes of your professions you do not know yet, faded - what would be worth learning. The mouse over one shows the skill it needs (and yours) and the pattern or formula that teaches it, with its price; at the auction house a click searches that pattern and the product.
- **My Professions** (a list to choose from): **All Professions**, or one profession instead - all its recipes AtlasLoot knows, also of a profession this character does not have (no need to log in on the one who has it). The ones you have not learned are faded; of a profession you have, they are there only with **Include Unlearned**.
- The mouse over a product shows its materials, their prices and where they come from. A **click** opens the recipe in the profession window (at the auction house it also searches the product), **Shift + click** puts the materials of one craft into an Auctionator shopping list.
- **Search** (bottom right) gets fresh prices for the products and materials of the lines shown, about a second per item. Filter first to search fewer. These prices are used for an hour, then Auctionator's again.

## Good to know

- A recipe with a cooldown (Mooncloth) earns its profit only once per cooldown.
- A profit means nothing if nobody buys it: look at **On AH** and at how the price moves.
- Prices are those of the last scan or search; buying and selling move them.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- Auctionator.
- Optional: AtlasLoot Classic (for the recipes not learned yet).
