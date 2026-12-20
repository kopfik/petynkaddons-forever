# Writ Finder (WoW Forever)

**Finds the cheapest way to Durotar Supply and Logistics reputation: Craftsman's Writs and Waylaid Crates on the auction house, with the price of 100 reputation.**

Writ Finder is a World of Warcraft addon for the Forever client. A Craftsman's Writ asks for one crafted item and gives reputation, only once per character for each writ (since the hotfix of 8 December 2026; before, it was once a day). Writs and items are both on the auction house, at different prices. Writ Finder searches them all and lists them by what 100 reputation costs, the cheapest first. A second list does the same for Waylaid Crates and the Merchant's Favor they give.

![Writ Finder: the writs by the price of 100 reputation, with the tooltip of a writ](../docs/WritFinder/writs.png)

---

**Project status:** Early version (0.1).

**Transparency:** Writ Finder is written entirely by AI. All of the code and this documentation were produced by an AI coding assistant (Claude). The maintainer is not a programmer and did not write any of it by hand. His part was deciding what the addon should do, testing it in the game and reporting what was wrong. The code is one Lua file, kept readable and commented so that anyone can check it.

**License:** [MIT](../LICENSE)

---

## Install

1. Download the [Petynk Addons](https://github.com/kopfik/petynkaddons-forever) repository (on the web page: Code / Download ZIP, then unpack it). This addon is one of its folders.
2. Copy the folder `WritFinder` (the one with `WritFinder.toc` inside) into `World of Warcraft/_forever_/Interface/AddOns/`.
3. Start the game. A new addon folder is not found by `/reload`, the game has to be started again.

Works best with [Auctionator](https://www.curseforge.com/wow/addons/auctionator) (the Writs page on the auction house comes with it, and shopping lists go to it) and [Syndicator](https://www.curseforge.com/wow/addons/syndicator) (crates and materials you have on all your characters). Without them it still works: a Writs button on the auction house opens the window.

## Use

Open the auction house and click the **writ icon** on its right side, under the icon of AllTheThings if you have that addon (`/writs` opens the last results anywhere). Choose **Writs** or **Crates** at the top and click **Search** (bottom right). Writs take about a second each; crates search all 30 crates and about 95 materials, about two minutes.

**Writs**

- **Tier**: J(ourneyman) 175, E(xpert) 225, A(rtisan) 300, with the reputation of the writ. Grey: the reputation of the tier; white: seen when you turned that writ in (with your Legacy reputation bonus).
- **Map**: where the writ is delivered, **Kal** (Kalimdor) or **EK** (Eastern Kingdoms), from your own turn-in or from Questie. Sorted by it, each continent stays in the order of the price: handy when you go to one continent first.
- **Required Item**: the item the writ asks for. **Writ Price**, **Item Price**, **Total Price**: the cheapest writ, the cheapest item it asks for (Crafted Solid Shot: 200 of them), both together.
- **Net / Writ**: total price - the money of the writ's Coin Pouch (the average of the last pouches of its tier you opened; before the first one, the usual amount of the tier). **Net / 100 Rep**: the same for 100 reputation, net / reputation x 100. The list is sorted by it. Green with "+": you earn money.
- **Cum. Rep** (cumulative reputation): each writ can be turned in only once per character. This adds up the reputation from the top of the list down to that line. The mouse over it shows the purchase cost (what you pay at the auction house), the Coin Pouch reward, the net gold (+ you earn, - you pay) and whether that reaches the next standing and Exalted (or how much is short). A click puts all those writs and items into an Auctionator shopping list.
- **Search** (top right) also finds writs by the zone or NPC they are delivered to (e.g. "moonglade").
- **Near My Level** (bottom left): leaves out writs delivered in a zone that starts 5 or more levels above you. Cities and zones new in WoW Forever are never left out.
- Writs you have already turned in are not in the list (the line with your standing says how many). In the route, writs you carry but have already done are under **Already done**.
- **Waylaid Crate + Receipt** (blue line): an empty crate with a Forged Delivery Receipt (15 Merchant's Favor) gives 50 reputation without a limit, as often as you want. Writs above it are cheaper reputation.
- The mouse over a price shows the prices of the last 10 searches.

![The prices of the last searches](../docs/WritFinder/writs-history.png)

**Crates**

- A Waylaid Crate is filled with **one** bundle of its list. **Required Items** is the cheapest bundle, **Items Price** its price; **right click** picks another one (marked \*), **Reset Selection** goes back to the cheapest.
- **Net / Crate**: crate price + items price - the money the turn-in gives back. **Net / Favor**: net / Merchant's Favor. Red **-**: you pay. Green **+**: you get money (you have the crate and the bundle).
- **Owned as Free** (with Syndicator): crates and materials you have cost nothing. Off: all at the auction house price, to see whether selling them would be better.
- **Shift + click** a crate: buy the crates missing to use all your material of its bundle. **Shift + click** a bundle: buy the material missing to fill all your crates of that kind. A click on **per Favor**: a shopping list of all crates and bundles from the top down to that line.

![The crates by the price of one Merchant's Favor, with the tooltip of a crate](../docs/WritFinder/crates.png)

![The bundles of a crate, and how many of each material you have](../docs/WritFinder/crates-bundles.png)

Click a column header to sort by it, again for the other way round ("Cum. Rep" is in the same order as "Net / 100 Rep"). Lines with the same value (e.g. the same continent) stay in the order of the price of reputation. The ticks and the search field filter the lines.

**Tooltips**: a writ shows the item it asks for, its price, the reputation and where it is delivered (where you delivered it last time, otherwise from [Questie](https://www.curseforge.com/wow/addons/questie)'s database); **right click** a writ in the list for a waypoint on the map to that place; an item a writ or a crate wants says which one; a crate shows its bundles and what its Favor costs.

## Good to know

- The Favor and the money of Expert and Artisan crates are estimates until you turn one in; then Writ Finder keeps the real numbers.
- Prices are those of your last search. Buying moves them.
- The data of the writs and crates (names, quests, bundles) comes from Wowhead.

## Requirements

- World of Warcraft, Forever client (interface 16001).
- Optional: Auctionator, Syndicator, Questie.
