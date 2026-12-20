-- Writ Finder
-- A Craftsman's Writ starts a quest that asks for one crafted item, named after the colon:
-- "Craftsman's Writ: Elixir of Agility" wants 1 Elixir of Agility. Writs and items are both
-- on the auction house, with different prices. Writ Finder searches the auction house for
-- all writs, then for the item of each writ, and lists them by the price of both together,
-- the cheapest first. The tier (Journeyman, Expert, Artisan...) is read from the writ's tooltip.

local ADDON_NAME = ...
local WRIT_SEARCH = "Craftsman's Writ"
local WRIT_PREFIX = "Craftsman's Writ: "
local TIER_ORDER = { Apprentice = 1, Journeyman = 2, Expert = 3, Artisan = 4, Master = 5 }
local QUERY_TIMEOUT = 10 -- seconds to wait for the answer to one search
local BATCH = 100 -- items of known ID in one search; tested in Craft Profit: 100 is fine, 758 at once disconnects you
-- reputation of a writ, until one of that tier is turned in and its real reputation is seen
local DEFAULT_TIER_REP = { Journeyman = 175, Expert = 225, Artisan = 300 } -- seen in the game 2026-12-10 (with +10% Legacy: 193, 248, 330)
-- writs that ask for more than one of their item (all 149 writ quests checked on wowhead, 2026-12-05)
local NEED_COUNT = { ["Crafted Solid Shot"] = 200 }
-- writs whose name is not exactly the name of the item they ask for (wowhead, 2026-12-05)
local ITEM_NAME = {
	["Elixir of Ogre's Strength"] = "Elixir of Ogre Strength",
	["Gyromatic Micro-Adjuster"] = "Gyromatic Micro-Adjustor",
	["Potion of Demonslaying"] = "Potion of Demon Slaying",
}
local function ItemName(writItem) return ITEM_NAME[writItem] or writItem end

-- the quest of each writ (wowhead, 2026-12-05). Since the hotfix of 2026-12-08 a writ can be turned
-- in only ONCE per character (no daily reset any more); the game tells whether its quest is done
local WRIT_QUEST = {
	["Advanced Target Dummy"] = 94281, ["Arcanite Skeleton Key"] = 94332, ["Azure Silk Hood"] = 94249,
	["Barbaric Gloves"] = 94245, ["Big Bronze Bomb"] = 94236, ["Big Bronze Knife"] = 94227,
	["Big Voodoo Mask"] = 94300, ["Big Voodoo Robe"] = 94301, ["Black Mageweave Vest"] = 94310,
	["Blue Glittering Axe"] = 94272, ["Blue Overalls"] = 94248, ["Catseye Draught"] = 94260,
	["Catseye Ultra Goggles"] = 94284, ["Cenarion Herb Bag"] = 94357, ["Chimeric Vest"] = 94348,
	["Cindercloth Robe"] = 94314, ["Colorful Kilt"] = 94253, ["Comfortable Leather Hat"] = 94292,
	["Crafted Solid Shot"] = 94237, ["Craftsman's Monocle"] = 94282, ["Crimson Silk Robe"] = 94306,
	["Dark Iron Bomb"] = 94291, ["Dark Leather Shoulders"] = 94244, ["Dark Leather Tunic"] = 94241,
	["Darkrune Gauntlets"] = 94330, ["Distilled Firewater"] = 94324, ["Draught of Detect Demon"] = 94319,
	["Draught of Water Breathing"] = 94219, ["Dreamless Sleep Potion"] = 94317, ["Dusky Bracers"] = 94294,
	["Earthen Silk Belt"] = 94315, ["Ebon Shiv"] = 94333, ["Elixir of Agility"] = 94266,
	["Elixir of Defense"] = 94218, ["Elixir of Lesser Agility"] = 94216, ["Elixir of Ogre's Strength"] = 94004,
	["Elixir of Wisdom"] = 94212, ["Enchanted Mageweave Pouch"] = 94308, ["Explosive Sheep"] = 94230,
	["Felcloth Boots"] = 94356, ["Field Repair Bot 74A"] = 94339, ["Fine Leather Pants"] = 94239,
	["Fire Goggles"] = 94287, ["Fire Protection Potion"] = 94263, ["Flash Bomb"] = 94286,
	["Flask of Chromatic Resistance"] = 94321, ["Free Action Potion"] = 94215,
	["Frost Protection Potion"] = 94256, ["Frostsaber Boots"] = 94351, ["Ghostweave Vest"] = 94359,
	["Gift of Arthas"] = 94320, ["Gnomish Alarm-O-Bot"] = 94337, ["Gnomish Universal Remote"] = 94235,
	["Goblin Jumper Cables XL"] = 94338, ["Goblin Land Mine"] = 94283, ["Goblin Rocket Fuel"] = 94265,
	["Golden Rod"] = 94221, ["Golden Scale Coif"] = 94274, ["Golden Scale Gauntlets"] = 94278,
	["Gordok Ogre Suit"] = 94344, ["Great Rage Potion"] = 94261, ["Greater Adept's Robe"] = 94254,
	["Greater Fire Protection Potion"] = 94318, ["Green Iron Boots"] = 94228, ["Green Iron Gauntlets"] = 94226,
	["Green Lens"] = 94335, ["Guardian Cloak"] = 94293, ["Gyromatic Micro-Adjuster"] = 94289,
	["Heavy Bronze Mace"] = 94224, ["Heavy Leather Ball"] = 94238, ["Heavy Mithril Axe"] = 94279,
	["Heavy Quiver"] = 94243, ["Heavy Scorpid Helm"] = 94349, ["Herbalist's Gloves"] = 94240,
	["Huge Thorium Battleaxe"] = 94331, ["Imperial Plate Chest"] = 94329, ["Inlaid Mithril Cylinder"] = 94269,
	["Iridescent Hammer"] = 94222, ["Lesser Invisibility Potion"] = 94257, ["Lesser Mana Potion"] = 94213,
	["Lesser Stoneshield Potion"] = 94258, ["Lesser Troll's Blood Elixir"] = 94217,
	["Lesser Wizard's Robe"] = 94247, ["Lifelike Mechanical Toad"] = 94336,
	["Limited Invulnerability Potion"] = 94322, ["Mageweave Bag"] = 94304,
	["Major Rejuvenation Potion"] = 94323, ["Mana Potion"] = 94262, ["Masterwork Target Dummy"] = 94334,
	["Mechanical Dragonling"] = 94280, ["Mechanical Repair Kit"] = 94290, ["Minor Recombobulator"] = 94232,
	["Mithril Frag Bomb"] = 94288, ["Mithril Spurs"] = 94328, ["Moonsight Rifle"] = 94231,
	["Moonsteel Broadsword"] = 94273, ["Nature Protection Potion"] = 94259, ["Nightscape Shoulders"] = 94299,
	["Orange Martial Shirt"] = 94312, ["Orcish War Leggings"] = 94327, ["Ornate Mithril Shoulders"] = 94271,
	["Ornate Spyglass"] = 94229, ["Pearl-Handled Dagger"] = 94220, ["Phoenix Pants"] = 94251,
	["Pilferer's Gloves"] = 94242, ["Potion of Demonslaying"] = 94316, ["Practice Lock"] = 94233,
	["Quickdraw Quiver"] = 94297, ["Radiant Belt"] = 94326, ["Radiant Circlet"] = 94325,
	["Red Mageweave Pants"] = 94311, ["Red Whelp Gloves"] = 94246, ["Red Woolen Boots"] = 94252,
	["Rough Bronze Leggings"] = 94225, ["Runecloth Bag"] = 94353, ["Runecloth Boots"] = 94354,
	["Runic Leather Bracers"] = 94350, ["Runic Leather Headband"] = 94346, ["Shadow Goggles"] = 94234,
	["Shadow Oil"] = 94264, ["Shadow Protection Potion"] = 94214, ["Shadoweave Gloves"] = 94305,
	["Shadoweave Mask"] = 94358, ["Shadoweave Robe"] = 94307, ["Silver Skeleton Key"] = 94223,
	["Small Silk Pack"] = 94250, ["Sniper Scope"] = 94341, ["Solid Sharpening Stone"] = 94275,
	["Soul Pouch"] = 94360, ["Spider Silk Slippers"] = 94255, ["Star Belt"] = 94309,
	["Steel Plate Helm"] = 94268, ["Steel Weapon Chain"] = 94270, ["Swift Boots"] = 94298,
	["Thick Leather Ammo Pouch"] = 94303, ["Tranquil Mechanical Yeti"] = 94342, ["Truesilver Rod"] = 94277,
	["Truesilver Transformer"] = 94340, ["Turtle Scale Breastplate"] = 94302, ["Tuxedo Jacket"] = 94355,
	["Unstable Trigger"] = 94285, ["Volcanic Breastplate"] = 94345, ["White Bandit Mask"] = 94313,
	["Wicked Leather Bracers"] = 94347, ["Wicked Leather Pants"] = 94343, ["Wicked Mithril Blade"] = 94276,
	["Wild Leather Helmet"] = 94295, ["Wild Leather Shoulders"] = 94296, ["Wildvine Potion"] = 94267,
	["Wizardweave Turban"] = 94352,
}

local function Done(data)
	local questID = WRIT_QUEST[data.item]
	return questID and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
		and C_QuestLog.IsQuestFlaggedCompleted(questID) or false
end

---------------------------------------------------------------------------
-- WAYLAID CRATES (wowhead, 2026-12-05): an empty crate is filled with ONE bundle of its list and
-- turned in for Merchant's Favor and some money. 15 Favor buy a Forged Delivery Receipt: an empty
-- crate with a receipt gives 50 reputation, without a limit (a writ only once).
---------------------------------------------------------------------------
local CRATE_PREFIX = "Waylaid Crate: "
local CRATE_SEARCH = "Waylaid Crate"
local CRATES = {
	{ id = 248682, quality = 1, name = "Apprentice Herbs", bundles = { { 20, "Peacebloom" }, { 20, "Silverleaf" }, { 10, "Earthroot" }, { 10, "Mageroyal" }, { 10, "Briarthorn" } } },
	{ id = 248683, quality = 1, name = "Apprentice Ore", bundles = { { 20, "Copper Ore" }, { 20, "Tin Ore" } } },
	{ id = 248684, quality = 1, name = "Apprentice Textiles", bundles = { { 40, "Linen Cloth" }, { 20, "Light Leather" } } },
	{ id = 248685, quality = 1, name = "Apprentice Curiosities", bundles = { { 20, "Strange Dust" }, { 4, "Greater Magic Essence" }, { 6, "Small Glimmering Shard" }, { 2, "Large Glimmering Shard" } } },
	{ id = 248686, quality = 1, name = "Journeyman Herbs", bundles = { { 10, "Stranglekelp" }, { 10, "Bruiseweed" }, { 10, "Wild Steelbloom" }, { 10, "Grave Moss" }, { 10, "Kingsblood" } } },
	{ id = 248687, quality = 1, name = "Journeyman Ore", bundles = { { 10, "Silver Ore" }, { 20, "Iron Ore" } } },
	{ id = 248688, quality = 1, name = "Journeyman Textiles", bundles = { { 20, "Wool Cloth" }, { 40, "Silk Cloth" }, { 20, "Medium Leather" } } },
	{ id = 248689, quality = 1, name = "Journeyman Curiosities", bundles = { { 20, "Soul Dust" }, { 4, "Greater Astral Essence" }, { 6, "Small Glowing Shard" }, { 2, "Large Glowing Shard" } } },
	{ id = 248690, quality = 1, name = "Earthly Expert Herbs", bundles = { { 20, "Liferoot" }, { 10, "Fadeleaf" }, { 10, "Goldthorn" }, { 10, "Khadgar's Whisker" } } },
	{ id = 248691, quality = 1, name = "Flowering Expert Herbs", bundles = { { 10, "Wintersbite" }, { 10, "Firebloom" }, { 20, "Purple Lotus" }, { 10, "Arthas' Tears" } } },
	{ id = 248692, quality = 1, name = "Expert Ore", bundles = { { 10, "Gold Ore" }, { 20, "Mithril Ore" } } },
	{ id = 248693, quality = 1, name = "Expert Textiles", bundles = { { 40, "Mageweave Cloth" }, { 20, "Heavy Leather" } } },
	{ id = 248694, quality = 1, name = "Expert Curiosities", bundles = { { 20, "Vision Dust" }, { 4, "Greater Mystic Essence" }, { 6, "Small Radiant Shard" }, { 2, "Large Radiant Shard" } } },
	{ id = 248695, quality = 1, name = "Earthly Artisan Herbs", bundles = { { 10, "Golden Sansam" }, { 20, "Sungrass" }, { 10, "Blindweed" }, { 10, "Ghost Mushroom" }, { 10, "Gromsblood" } } },
	{ id = 248696, quality = 1, name = "Flowering Artisan Herbs", bundles = { { 20, "Dreamfoil" }, { 20, "Mountain Silversage" }, { 20, "Plaguebloom" }, { 20, "Icecap" } } },
	{ id = 248697, quality = 1, name = "Artisan Ore", bundles = { { 10, "Truesilver Ore" }, { 20, "Thorium Ore" }, { 20, "Dark Iron Ore" } } },
	{ id = 248698, quality = 1, name = "Artisan Textiles", bundles = { { 40, "Runecloth" }, { 20, "Thick Leather" }, { 20, "Rugged Leather" } } },
	{ id = 248699, quality = 1, name = "Artisan Curiosities", bundles = { { 20, "Dream Dust" }, { 4, "Greater Nether Essence" }, { 6, "Small Brilliant Shard" }, { 2, "Large Brilliant Shard" } } },
	{ id = 248702, quality = 2, name = "Apprentice Fabrics", bundles = { { 2, "Cured Light Hide" }, { 20, "Bolt of Linen Cloth" } } },
	{ id = 248703, quality = 2, name = "Apprentice Ingots", bundles = { { 20, "Copper Bar" }, { 20, "Tin Bar" }, { 10, "Bronze Bar" } } },
	{ id = 248704, quality = 2, name = "Apprentice Parts", bundles = { { 16, "Handful of Copper Bolts" }, { 16, "Copper Tube" }, { 4, "Copper Modulator" } } },
	{ id = 248705, quality = 2, name = "Journeyman Fabrics", bundles = { { 6, "Bolt of Woolen Cloth" }, { 10, "Bolt of Silk Cloth" }, { 2, "Cured Medium Hide" } } },
	{ id = 248706, quality = 2, name = "Journeyman Ingots", bundles = { { 10, "Silver Bar" }, { 20, "Iron Bar" } } },
	{ id = 248707, quality = 2, name = "Journeyman Parts", bundles = { { 8, "Bronze Tube" }, { 7, "Whirring Bronze Gizmo" }, { 4, "Bronze Framework" }, { 45, "Gold Power Core" } } },
	{ id = 248708, quality = 2, name = "Expert Fabrics", bundles = { { 8, "Bolt of Mageweave" }, { 2, "Cured Heavy Hide" } } },
	{ id = 248709, quality = 2, name = "Expert Ingots", bundles = { { 20, "Mithril Bar" }, { 15, "Steel Bar" }, { 10, "Gold Bar" } } },
	{ id = 248710, quality = 2, name = "Expert Parts", bundles = { { 8, "Iron Strut" }, { 5, "Mithril Tube" }, { 12, "Unstable Trigger" }, { 5, "Mithril Casing" } } },
	{ id = 248711, quality = 2, name = "Artisan Fabrics", bundles = { { 8, "Bolt of Runecloth" }, { 2, "Cured Thick Hide" } } },
	{ id = 248712, quality = 2, name = "Artisan Ingots", bundles = { { 2, "Dark Iron Bar" }, { 10, "Truesilver Bar" }, { 20, "Thorium Bar" } } },
	{ id = 248713, quality = 2, name = "Artisan Parts", bundles = { { 5, "Thorium Widget" }, { 5, "Truesilver Transformer" }, { 2, "Thorium Tube" } } },
}

-- Merchant's Favor and money for a filled crate, by tier and quality (1 white, 2 green), until a
-- turn-in shows the real numbers (Expert and Artisan are not confirmed yet)
local CRATE_FAVOR = { Apprentice = { 5, 10 }, Journeyman = { 10, 20 }, Expert = { 15, 30 }, Artisan = { 20, 40 } }
local CRATE_CASH = { Apprentice = { 250, 500 }, Journeyman = { 500, 1000 }, Expert = { 750, 1500 }, Artisan = { 1000, 2000 } }
local RECEIPT_FAVOR, RECEIPT_REP = 15, 50
local FAVOR_CURRENCY = 3402 -- Merchant's Favor

local crateByName, MATERIALS = {}, {}
do
	local seen = {}
	for _, c in ipairs(CRATES) do
		c.tier = c.name:match("Apprentice") or c.name:match("Journeyman") or c.name:match("Expert") or c.name:match("Artisan")
		crateByName[c.name] = c
		for _, b in ipairs(c.bundles) do
			if not seen[b[2]] then seen[b[2]] = true MATERIALS[#MATERIALS + 1] = b[2] end
		end
	end
	table.sort(MATERIALS)
end

-- Favor and money for a crate, and whether it is only the estimate (not seen at a turn-in yet)
local function CrateFavor(c)
	local seen = WritFinderDB.crateFavor[c.name]
	if seen then return seen, false end
	return CRATE_FAVOR[c.tier][c.quality], true
end
local function CrateCash(c)
	local seen = WritFinderDB.crateCash[c.name]
	if seen then return seen, false end
	return CRATE_CASH[c.tier][c.quality], true
end

-- empty crates and materials you have (Syndicator knows the bags, bank and mail of all your
-- characters): name -> count, filled anew with each refresh of the list
local owned, ownedMats = {}, {}

-- how many of an item all your characters have (0 without Syndicator)
local function Count(itemID)
	local api = Syndicator and Syndicator.API
	if not (itemID and api and api.GetInventoryInfoByItemID) or (api.IsReady and not api.IsReady()) then return 0 end
	local ok, info = pcall(api.GetInventoryInfoByItemID, itemID, true, true)
	local n = 0
	if ok and type(info) == "table" then
		for _, ch in ipairs(info.characters or {}) do n = n + (ch.bags or 0) + (ch.bank or 0) + (ch.mail or 0) end
		n = n + (type(info.warband) == "table" and tonumber(info.warband[1]) or 0)
	end
	return n
end

local function UpdateOwned()
	wipe(owned)
	wipe(ownedMats)
	for _, c in ipairs(CRATES) do
		local n = Count(c.id)
		if n > 0 then owned[c.name] = n end
	end
	for _, name in ipairs(MATERIALS) do
		-- the item ID: from the last search, or from the game when it knows the item
		local m = WritFinderDB.mats[name]
		local id = m and m.id or (C_Item and C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(name))
		local n = id and Count(id) or 0
		if n > 0 then ownedMats[name] = n end
	end
end

-- what a bundle costs you: only the part you do not have is bought; nil when that part has no price
local function BundlePrice(b)
	local have = not WritFinderDB.ownedAtAH and ownedMats[b[2]] or 0 -- "what I have is free" switched off: all at AH price
	local need = math.max(0, b[1] - have)
	if need == 0 then return 0 end
	local m = WritFinderDB.mats[b[2]]
	if m and m.price then return m.price * need end
end

-- the cheapest bundle of a crate: its price and its index in c.bundles
local function CheapestBundle(c)
	local best, bestI
	for i, b in ipairs(c.bundles) do
		local price = BundlePrice(b)
		if price and (not best or price < best) then best, bestI = price, i end
	end
	return best, bestI
end

-- the price of an empty crate: nothing when you have one already (then it is not bought)
-- the bundle used for a crate: the one picked with a right click, otherwise the cheapest
local function ChosenBundle(c)
	local pick = WritFinderDB.bundlePick[c.name]
	if pick and c.bundles[pick] then return BundlePrice(c.bundles[pick]), pick end
	return CheapestBundle(c)
end

local function CratePrice(c)
	if owned[c.name] and not WritFinderDB.ownedAtAH then return 0 end
	local cp = WritFinderDB.crates[c.name]
	return cp and cp.price
end

-- one crate filled and turned in: empty crate + the cheapest bundle - the money it gives back
local function CrateNet(c)
	local crate, bundle = CratePrice(c), ChosenBundle(c)
	if not (crate and bundle) then return nil end
	return crate + bundle - CrateCash(c)
end

local function PerFavor(c)
	local net = CrateNet(c)
	if net then return math.floor(net / CrateFavor(c) + 0.5) end
end

-- the cheapest Merchant's Favor of all crates, and its crate
local function BestFavor()
	local best, bestCrate
	for _, c in ipairs(CRATES) do
		local p = PerFavor(c)
		if p and (not best or p < best) then best, bestCrate = p, c end
	end
	return best, bestCrate
end

-- the cheapest empty crate of any kind (for a receipt)
local function CheapestCrate()
	local best, bestCrate
	for _, c in ipairs(CRATES) do
		local p = CratePrice(c)
		if p and (not best or p < best) then best, bestCrate = p, c end
	end
	return best, bestCrate
end

-- the line "crate + receipt" in the writ list: reputation without a limit
local function ReceiptLine()
	local crate, crateC = CheapestCrate()
	local favor, favorC = BestFavor()
	if not (crate and favor) then return nil end
	return { receipt = true, item = "Waylaid Crate + Receipt", writPrice = crate, itemPrice = favor * RECEIPT_FAVOR,
		rep = RECEIPT_REP, crate = crateC, favorCrate = favorC, checked = true }
end

-- on restricted maps the game hides some values from addons ("secret" values)
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function Money(copper)
	if not copper then return "|cff808080-|r" end
	return GetMoneyString(copper, true) -- GetCoinTextureString does not exist in Forever
end

-- a cost that can be below nothing (you have the crate and the bundle, and the turn-in gives
-- money back): then it is money you get, green with "+"
-- signed (the Net columns): what you pay red with "-", nothing white "0"
local function Cost(copper, signed)
	if not copper then return "|cff808080-|r" end
	if copper < 0 then return "|cff20ff20+|r" .. Money(-copper) end
	if copper == 0 then return signed and "0" or "|cff20ff20free|r" end
	if signed then return "|cffff4040-|r" .. Money(copper) end
	return Money(copper)
end

---------------------------------------------------------------------------
-- TIER, read from the second line of the writ's tooltip
---------------------------------------------------------------------------
local scanTip = CreateFrame("GameTooltip", "WritFinderScanTip", nil, "GameTooltipTemplate")

-- "Expert" (also when it comes coloured, "|cffffd100Expert|r"); nil when the line is no tier
local function TierWord(text)
	if type(text) ~= "string" or Secret(text) then return nil end
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):match("^%s*(.-)%s*$")
	if TIER_ORDER[text] then return text end
end

local function TierOf(itemID)
	-- the tooltip data, when the game has it (no tooltip has to be drawn)
	if C_TooltipInfo and C_TooltipInfo.GetItemByID then
		local data = C_TooltipInfo.GetItemByID(itemID)
		if data and data.lines then
			for i = 2, math.min(#data.lines, 4) do
				local tier = TierWord(data.lines[i].leftText)
				if tier then return tier end
			end
		end
	end
	-- otherwise a hidden tooltip, read line by line
	scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanTip:ClearLines()
	scanTip:SetItemByID(itemID)
	for i = 2, math.min(scanTip:NumLines(), 4) do
		local line = _G["WritFinderScanTipTextLeft" .. i]
		local tier = TierWord(line and line:GetText())
		if tier then
			scanTip:Hide()
			return tier
		end
	end
	scanTip:Hide()
	if C_Item and C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(itemID) end
	return nil -- not known (yet): the item data may still be loading
end

---------------------------------------------------------------------------
-- THE SEARCH
-- One search for "Craftsman's Writ", then the items of the writs (for crates: all crates, then
-- the materials). Items whose ID is known (seen in an earlier search) go first, BATCH of them in
-- one search; the others are searched by name one after another, and their ID is kept for the
-- next time (the auction house lets addons search only now and then).
---------------------------------------------------------------------------
local scan -- the running search: { queue = {...}, pos, writs = {name -> row}, waiting, sentAt }
local RefreshList, SetStatus, RefreshCrates, crateView, SetWaypoint, WritContinent, WritTooHigh, WritPlaceText -- defined further down

local function ahOpen()
	return AuctionHouseFrame and AuctionHouseFrame:IsShown()
end

-- the name of an auction house result; nil while the game is still loading it
local function KeyName(itemKey)
	local info = C_AuctionHouse.GetItemKeyInfo(itemKey)
	if info and info.itemName and not Secret(info.itemName) then return info.itemName end
end

local NextQuery -- forward

local HISTORY = 10 -- searches kept per writ

local function Finish(text)
	if not scan then return end
	if scan.kind == "crates" then
		WritFinderDB.crateTime = time()
		scan = nil
		SetStatus(text)
		RefreshList()
		return
	end
	WritFinderDB.time = time()
	-- the prices of this search go to the history of each writ (the newest first)
	for item, row in pairs(scan.writs) do
		local list = WritFinderDB.history[item] or {}
		WritFinderDB.history[item] = list
		table.insert(list, 1, { t = WritFinderDB.time, writ = row.writPrice,
			item = row.checked and row.itemPrice or nil, skipped = not row.checked or nil }) -- skipped: the search was stopped before this item
		for i = #list, HISTORY + 1, -1 do list[i] = nil end
	end
	scan = nil
	SetStatus(text)
	RefreshList()
end

-- the item ID of a writ item or a material, when known (false when not)
local function StepID(step)
	if step.id == nil then
		step.id = WritFinderDB.ids[step.text]
			or (C_Item.GetItemInfoInstant and C_Item.GetItemInfoInstant(step.text)) or false
	end
	return step.id
end

-- a material: the cheapest one of the results that count
local function TakeMat(step, results, counts)
	local m = { qty = 0 }
	for _, r in ipairs(results) do
		if counts(r) then
			m.id = r.itemKey.itemID
			-- a line not loaded yet comes with price 0: that is no price
			if r.minPrice > 0 and (not m.price or r.minPrice < m.price) then m.price = r.minPrice end
			m.qty = m.qty + (r.totalQuantity or 0)
		end
	end
	WritFinderDB.mats[step.text] = m -- no price: not on the auction house
	if m.id then WritFinderDB.ids[step.text] = m.id end
end

-- the item of a writ: the price of all the writ asks for, from the results that count
local function TakeItem(step, results, counts)
	local row = step.row
	local count = NEED_COUNT[row.item] or 1
	row.itemPrice, row.itemQty, row.itemID, row.itemCount = nil, 0, nil, count
	for _, r in ipairs(results) do
		if counts(r) then
			if r.minPrice > 0 and (not row.itemPrice or r.minPrice * count < row.itemPrice) then
				row.itemPrice, row.itemID = r.minPrice * count, r.itemKey.itemID
			end
			row.itemQty = row.itemQty + (r.totalQuantity or 0)
		end
	end
	row.checked = true
	if row.itemID then WritFinderDB.ids[step.text] = row.itemID end
end

-- the answer to the current search came: take what we need from it
local function Collect(results, tries)
	local step = scan and scan.queue[scan.pos]
	if not step then return end
	-- a batch of items by their ID: the results with that ID count
	local batch = scan.batch
	if batch then
		scan.batch = nil
		for _, s in ipairs(batch) do
			local id = s.id
			local function counts(r) return r.itemKey.itemID == id end
			if s.kind == "mat" then TakeMat(s, results, counts) else TakeItem(s, results, counts) end
			-- no price in the answer: often only not loaded yet (the answer to a big batch comes
			-- in part): searched once more at the end, only then it counts as "not on AH"
			local found = (s.kind == "mat" and WritFinderDB.mats[s.text].price) or (s.row and s.row.itemPrice)
			if not found and not s.again then
				s.again = true
				if s.row then s.row.checked = false end
				scan.queue[#scan.queue + 1] = s
			end
		end
		RefreshList()
		scan.pos = scan.pos + #batch
		NextQuery()
		return
	end
	-- names not loaded yet: ask again a moment later (at most a few times)
	local missing = false
	for _, r in ipairs(results) do
		if not KeyName(r.itemKey) then missing = true break end
	end
	if missing and tries < 8 then
		C_Timer.After(0.3, function()
			if scan and scan.queue[scan.pos] == step then Collect(results, tries + 1) end
		end)
		return
	end

	if step.kind == "crates" then
		local found = {}
		for _, r in ipairs(results) do
			local name = KeyName(r.itemKey)
			local c = name and name:sub(1, #CRATE_PREFIX) == CRATE_PREFIX and crateByName[name:sub(#CRATE_PREFIX + 1)]
			if c then
				local f = found[c.name] or { qty = 0 }
				found[c.name] = f
				if r.minPrice > 0 and (not f.price or r.minPrice < f.price) then f.price = r.minPrice end
				f.qty = f.qty + (r.totalQuantity or 0)
			end
		end
		WritFinderDB.crates = found
	elseif step.kind == "mat" then
		TakeMat(step, results, function(r)
			local name = KeyName(r.itemKey)
			return name and name:lower() == step.text:lower()
		end)
	elseif step.kind == "writs" then
		for _, r in ipairs(results) do
			local name = KeyName(r.itemKey)
			if name and name:sub(1, #WRIT_PREFIX) == WRIT_PREFIX then
				local item = name:sub(#WRIT_PREFIX + 1)
				local row = scan.writs[item]
				if not row then
					row = { writID = r.itemKey.itemID, item = item }
					scan.writs[item] = row
					scan.queue[#scan.queue + 1] = { kind = "item", text = ItemName(item), row = row }
				end
				if r.minPrice > 0 and (not row.writPrice or r.minPrice < row.writPrice) then row.writPrice = r.minPrice end
				row.writQty = (row.writQty or 0) + (r.totalQuantity or 0)
			end
		end
		-- the list shows the writs at once, the item prices come one by one
		WritFinderDB.rows = {}
		for _, row in pairs(scan.writs) do
			row.tier = TierOf(row.writID)
			WritFinderDB.rows[#WritFinderDB.rows + 1] = row
		end
	else
		-- the search finds also longer names ("Elixir of Agility" in "Elixir of Greater Agility"): only the same name counts
		TakeItem(step, results, function(r)
			local name = KeyName(r.itemKey)
			return name and name:lower() == step.text:lower()
		end)
	end
	RefreshList()
	scan.pos = scan.pos + 1
	NextQuery()
end

NextQuery = function()
	if not scan then return end
	if not ahOpen() then
		Finish("Stopped: the auction house was closed. The list shows what was found.")
		return
	end
	local step = scan.queue[scan.pos]
	if not step then
		Finish(nil)
		return
	end
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then
		C_Timer.After(0.3, NextQuery) -- the auction house is not ready for another search yet
		return
	end
	local isItem = step.kind == "item" or step.kind == "mat"
	if isItem and not scan.sorted then
		-- the items of known ID first (they go in batches), then those searched by name
		scan.sorted = true
		local known, unknown = {}, {}
		for n = scan.pos, #scan.queue do
			local s = scan.queue[n]
			table.insert(StepID(s) and known or unknown, s)
		end
		for n, s in ipairs(known) do scan.queue[scan.pos + n - 1] = s end
		for n, s in ipairs(unknown) do scan.queue[scan.pos + #known + n - 1] = s end
		step = scan.queue[scan.pos]
	end
	if isItem and StepID(step) then
		local batch, keys = {}, {}
		for n = scan.pos, math.min(scan.pos + BATCH - 1, #scan.queue) do
			local s = scan.queue[n]
			if not StepID(s) then break end
			batch[#batch + 1] = s
			keys[#keys + 1] = C_AuctionHouse.MakeItemKey(s.id)
		end
		SetStatus(("Searching %d - %d / %d"):format(scan.pos - 1, scan.pos + #batch - 2, #scan.queue - 1))
		scan.batch = batch
		scan.waiting, scan.sentAt = true, GetTime()
		C_AuctionHouse.SearchForItemKeys(keys, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } })
	else
		if step.kind == "writs" then
			SetStatus("Searching for writs...")
		elseif step.kind == "crates" then
			SetStatus("Searching for crates...")
		else
			SetStatus(("Searching %d / %d: %s"):format(scan.pos - 1, #scan.queue - 1, step.text))
		end
		scan.waiting, scan.sentAt = true, GetTime()
		C_AuctionHouse.SendBrowseQuery({
			searchString = step.text,
			sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } },
			filters = {},
			itemClassFilters = {},
		})
	end
	-- not all of the answer came in time: take what is there (only the same names count, so
	-- results of an earlier search do no harm) and go on with the next one
	-- (this: a search stopped and started again meanwhile is another one, not ours to finish)
	-- (sent: a search sent again after a refusal is not this one either)
	scan.sent = (scan.sent or 0) + 1
	local pos, this, sent = scan.pos, scan, scan.sent
	C_Timer.After(QUERY_TIMEOUT, function()
		if scan == this and scan.waiting and scan.pos == pos and scan.sent == sent then
			scan.waiting = false
			Collect(C_AuctionHouse.GetBrowseResults(), 0)
		end
	end)
end

-- kind "writs": all writs, then the item of each; kind "crates": all crates, then each material
local function StartScan(kind)
	if scan then return end
	if not ahOpen() then
		SetStatus("Open the auction house first.")
		return
	end
	-- item IDs seen in the searches before (kept in WritFinderDB.ids since this version)
	for _, row in ipairs(WritFinderDB.rows) do
		if row.itemID and row.item then
			WritFinderDB.ids[ItemName(row.item)] = WritFinderDB.ids[ItemName(row.item)] or row.itemID
		end
	end
	for name, m in pairs(WritFinderDB.mats) do
		if m.id then WritFinderDB.ids[name] = WritFinderDB.ids[name] or m.id end
	end
	if kind == "crates" then
		scan = { kind = "crates", queue = { { kind = "crates", text = CRATE_SEARCH } }, pos = 1, writs = {} }
		for _, name in ipairs(MATERIALS) do scan.queue[#scan.queue + 1] = { kind = "mat", text = name } end
	else
		scan = { kind = "writs", queue = { { kind = "writs", text = WRIT_SEARCH } }, pos = 1, writs = {} }
	end
	NextQuery()
end

local function StopScan()
	if scan then Finish("Stopped. The list shows what was found.") end
end

-- answers of the auction house
local ah = CreateFrame("Frame")
ah:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ah:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
ah:RegisterEvent("AUCTION_HOUSE_BROWSE_FAILURE")
ah:RegisterEvent("AUCTION_HOUSE_SHOW")
ah:RegisterEvent("AUCTION_HOUSE_CLOSED")
ah:RegisterEvent("ADDON_LOADED")

---------------------------------------------------------------------------
-- REPUTATION: learned from each writ you turn in (the "Reputation with ... increased by N" line)
---------------------------------------------------------------------------
-- reputation of a list line, and whether it is only an estimate (from another writ of the same tier)
local function RepOf(data)
	if data.rep then return data.rep, false end
	if WritFinderDB.repByItem[data.item] then return WritFinderDB.repByItem[data.item], false end
	local tierRep = data.tier and (WritFinderDB.repByTier[data.tier] or DEFAULT_TIER_REP[data.tier])
	if tierRep then return tierRep, true end
end

-- "Reputation with %s increased by %d." -> a pattern that finds the faction and the number
local REP_PATTERN = (FACTION_STANDING_INCREASED or "Reputation with %s increased by %d.")
	:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")

local writTurnedIn -- { tier, at } of the last writ turned in, until its Coin Pouch comes
local turnedIn, gained -- { item, at } of the last writ turned in; { amount, at } of the last reputation line
local function Learn()
	if not (turnedIn and gained) or math.abs(turnedIn.at - gained.at) > 3 then return end
	local item, amount = turnedIn.item, gained.amount
	turnedIn, gained = nil, nil
	WritFinderDB.repByItem[item] = amount
	for _, data in ipairs(WritFinderDB.rows) do
		if data.item == item and data.tier then
			-- a clearly different amount than before for this tier (a higher standing, Legacy
			-- talents...): what the other writs of the tier gave earlier is old, use this one for them
			local old = WritFinderDB.repByTier[data.tier]
			if old and math.abs(old - amount) > 2 then
				for _, other in ipairs(WritFinderDB.rows) do
					if other.tier == data.tier and other.item and other.item ~= item then WritFinderDB.repByItem[other.item] = nil end
				end
			end
			WritFinderDB.repByTier[data.tier] = amount
		end
	end
	RefreshList()
end

local function WritItem(title)
	if type(title) == "string" and not Secret(title) and title:sub(1, #WRIT_PREFIX) == WRIT_PREFIX then
		return title:sub(#WRIT_PREFIX + 1)
	end
end

-- a filled crate turned in: how much Merchant's Favor and money it really gives
local function FavorNow()
	local info = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(FAVOR_CURRENCY)
	local q = info and info.quantity
	if type(q) == "number" and not Secret(q) then return q end
end
local favorBefore = nil -- Merchant's Favor before the last quest turn-in

local function LearnCrate(title, money)
	local before = favorBefore
	C_Timer.After(1.5, function() -- the currency is updated a moment after the quest
		local now = FavorNow()
		local gainedFavor = before and now and now - before or 0
		if gainedFavor <= 0 then return end
		local c
		if type(title) == "string" and not Secret(title) then
			for _, crate in ipairs(CRATES) do
				if title:find(crate.name, 1, true) then c = crate break end
			end
		end
		if not c then
			-- which crate it was is not known from the quest's name: tell it, so it can be added
			print(("Writ Finder: \"%s\" gave %d Merchant's Favor and %s."):format(tostring(title), gainedFavor, Money(money or 0)))
			return
		end
		-- a doubled Favor (Performance Bonus) is not the normal reward: not remembered (also not the
		-- first time: then it is measured against the estimate, which stays until a normal turn-in)
		local favor = CrateFavor(c)
		if gainedFavor < favor * 1.5 then
			WritFinderDB.crateFavor[c.name] = gainedFavor
		end
		if money and money > 0 then WritFinderDB.crateCash[c.name] = money end
		RefreshList()
	end)
end

local questWatch = CreateFrame("Frame")
questWatch:RegisterEvent("QUEST_TURNED_IN")
questWatch:RegisterEvent("QUEST_COMPLETE") -- the quest window with the rewards: remember the Favor before
questWatch:RegisterEvent("CHAT_MSG_COMBAT_FACTION_CHANGE")
questWatch:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
	if event == "QUEST_COMPLETE" then
		favorBefore = FavorNow()
	elseif event == "QUEST_TURNED_IN" then
		local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(arg1)
		if not title and GetTitleText then title = GetTitleText() end -- the quest window that is still open
		local item = WritItem(title)
		if not item then LearnCrate(title, arg3) end
		if item then
			-- where it was delivered: the NPC you talk to and the zone
			local npc = UnitName("npc")
			local zone = GetZoneText and GetZoneText()
			if npc and not Secret(npc) and zone and not Secret(zone) then
				local place = { npc = npc, zone = zone }
				local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
				local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
				if pos and not Secret(pos.x) then
					place.x, place.y = math.floor(pos.x * 1000 + 0.5) / 10, math.floor(pos.y * 1000 + 0.5) / 10
					place.mapID = mapID -- for the route
				end
				WritFinderDB.delivery[item] = place
			end
			turnedIn = { item = item, at = GetTime() }
			Learn()
			-- it also gives a Coin Pouch: which one it is, is seen when it comes into the bags (see COIN POUCH)
			for _, data in ipairs(WritFinderDB.rows) do
				if data.item == item and data.tier then writTurnedIn = { tier = data.tier, at = GetTime() } break end
			end
			C_Timer.After(1, RefreshList) -- the writ is now done (for good)
		end
	elseif type(arg1) == "string" and not Secret(arg1) then
		-- a writ gives reputation with two factions (the same amount): the bigger one counts
		local _, amount = arg1:match(REP_PATTERN)
		amount = tonumber(amount)
		if amount then
			if gained and GetTime() - gained.at < 1 then amount = math.max(amount, gained.amount) end
			gained = { amount = amount, at = GetTime() }
			Learn()
		end
	end
end)

---------------------------------------------------------------------------
-- COIN POUCH: each writ also gives a Coin Pouch with some money in it (random). The pouch that
-- comes into the bags right after a writ is turned in belongs to that writ's tier (by its item ID,
-- so the order you open them in does not matter). Opened: the money that came in at the same moment
-- as a pouch went out of the bags is remembered for its tier. The average makes 100 reputation cheaper.
-- One kind of pouch for several tiers: its money counts for all of them ("any").
---------------------------------------------------------------------------
local PouchMoney -- (the rest is in this block only: the file is near Lua's limit of 200 locals)
do
local POUCH_NAME = "Coin Pouch"
local POUCH_KEEP = 10 -- the last N openings of each tier make the average
-- money of one pouch until one of that tier is opened (writs are one-time: without it the first
-- writs would show nothing). Average of 8-10 pouches opened in the game, 2026-12-19.
local DEFAULT_POUCH = { Journeyman = 8750, Expert = 21500, Artisan = 53900 }

-- item ID -> how many Coin Pouches of it are in the bags
local function PouchCounts()
	local counts = {}
	for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4) do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local link = info and info.hyperlink
			if link and info.itemID and not Secret(link) and link:find("[" .. POUCH_NAME .. "]", 1, true) then
				counts[info.itemID] = (counts[info.itemID] or 0) + (info.stackCount or 1)
			end
		end
	end
	return counts
end

-- average money of one pouch of this tier (else the usual amount of the tier, else of all pouches
-- opened), and a note for the tooltip when it is not from pouches of this tier
function PouchMoney(tier)
	local function Avg(list) if list and #list > 0 then local sum = 0 for _, v in ipairs(list) do sum = sum + v end return sum / #list end end
	local avg = Avg(WritFinderDB.pouch[tier])
	if avg then return math.floor(avg + 0.5), "" end
	if DEFAULT_POUCH[tier] then return DEFAULT_POUCH[tier], " (usual amount, none of this tier opened yet)" end
	local all = {}
	for _, list in pairs(WritFinderDB.pouch) do for _, v in ipairs(list) do all[#all + 1] = v end end
	avg = Avg(all)
	if avg then return math.floor(avg + 0.5), " (from other tiers)" end
end

local pouches, money, opened, earned -- counts in the bags, money now; { id, at } of a pouch gone, { amount, at } of money that came
local function PouchOpened()
	if not (opened and earned) or math.abs(opened.at - earned.at) > 2 then return end
	local amount, tier = earned.amount, WritFinderDB.pouchTier[opened.id]
	opened, earned = nil, nil
	if not tier or tier == true then tier = "any" end
	local list = WritFinderDB.pouch[tier] or {}
	WritFinderDB.pouch[tier] = list
	list[#list + 1] = amount
	while #list > POUCH_KEEP do table.remove(list, 1) end
	RefreshList()
end

local pouchWatch = CreateFrame("Frame")
pouchWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
pouchWatch:RegisterEvent("BAG_UPDATE_DELAYED")
pouchWatch:RegisterEvent("PLAYER_MONEY")
pouchWatch:SetScript("OnEvent", function(self, event)
	if not WritFinderDB then return end
	if event == "PLAYER_MONEY" then
		local now = GetMoney()
		if money and now > money then
			earned = { amount = now - money, at = GetTime() }
			PouchOpened()
		end
		money = now
		return
	end
	money = money or GetMoney()
	local counts = PouchCounts()
	if pouches then
		for id, n in pairs(counts) do
			-- a new pouch right after a writ: its kind belongs to that tier (true: seen with more tiers)
			if n > (pouches[id] or 0) and writTurnedIn and GetTime() - writTurnedIn.at < 5 then
				local known = WritFinderDB.pouchTier[id]
				if known == nil then WritFinderDB.pouchTier[id] = writTurnedIn.tier
				elseif known ~= writTurnedIn.tier then WritFinderDB.pouchTier[id] = true end
				writTurnedIn = nil
			end
		end
		for id, n in pairs(pouches) do
			if (counts[id] or 0) < n then
				opened = { id = id, at = GetTime() }
				PouchOpened()
			end
		end
	end
	pouches = counts
end)
end

---------------------------------------------------------------------------
-- WHERE YOU STAND with the writ faction, and how much is left to Exalted
---------------------------------------------------------------------------
local WRIT_FACTIONS = { 2587, 2586 } -- Durotar Supply and Logistics, Azeroth Commerce Authority
local REACTION_START = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000 } -- Hated .. Exalted
local EXALTED = 8

-- { name, label ("Honored"), left (to Exalted), nextLeft (to the next level), nextLabel } or nil
local function Standing()
	if not (C_Reputation and C_Reputation.GetFactionDataByID) then return end
	for _, id in ipairs(WRIT_FACTIONS) do
		local d = C_Reputation.GetFactionDataByID(id)
		if d and type(d.name) == "string" and d.name ~= "" and not Secret(d.currentStanding) then
			local r = d.reaction or 4
			-- the game may count from Hated (0) or from Neutral (0): find out which from the level's start
			local offset = (d.currentReactionThreshold or 0) - (REACTION_START[r] or 0)
			local result = { name = d.name, label = _G["FACTION_STANDING_LABEL" .. r] or "", reaction = r }
			if r < EXALTED then
				result.left = math.max(0, REACTION_START[EXALTED] + offset - d.currentStanding)
				result.nextLeft = math.max(0, (d.nextReactionThreshold or 0) - d.currentStanding)
				result.nextLabel = _G["FACTION_STANDING_LABEL" .. (r + 1)] or ""
			end
			return result
		end
	end
end


---------------------------------------------------------------------------
-- THE LIST: a panel shown in the Writs tab of the auction house, or in its own window (/writs)
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "WritFinderWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(800, 520) -- as wide as the list in the auction house tab
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "WritFinderWindow") -- Esc closes it
if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(window) end
if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(window) end
if window.SetTitle then
	window:SetTitle("Writ Finder")
elseif WritFinderWindowTitleText then
	WritFinderWindowTitleText:SetText("Writ Finder")
end

-- everything of the list is on this panel; it moves between the window and the auction house tab
local panel = CreateFrame("Frame", "WritFinderPanel", window)
panel:SetAllPoints()
local tabPage -- the page of the Writs tab on the auction house (when there is one)

local function Dock(host)
	panel:SetParent(host)
	panel:ClearAllPoints()
	if host == window then
		panel:SetAllPoints()
	else
		-- inside the auction house window: under its title, down to its money line
		panel:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 4, -2)
		panel:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -4, 0)
	end
	panel:Show()
	RefreshList()
end
window:SetScript("OnShow", function() Dock(window) end)

local function ButtonTip(button, title, text)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(title)
		GameTooltip:AddLine(text, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local scanButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
scanButton:SetSize(90, 22)
scanButton:SetPoint("BOTTOMRIGHT", -12, 6)
scanButton:SetText("Search")
scanButton:SetScript("OnClick", function()
	if scan then StopScan() else StartScan(WritFinderDB.view) end
end)
local routeButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
routeButton:SetSize(70, 22)
routeButton:SetPoint("RIGHT", scanButton, "LEFT", -4, 0)
routeButton:SetText("Route")
routeButton:SetScript("OnClick", function() SlashCmdList.WRITFINDER("route") end)
ButtonTip(routeButton, "Route (/writs route)", "The writs you carry (bags and quest log) in the order to deliver them, with a waypoint to the next one. After a turn-in the waypoint moves on by itself.")
ButtonTip(scanButton, "Search","Writs: searches the auction house for all Craftsman's Writs, then for the item of each writ. Crates: for all Waylaid Crates, then for each material (about 100). About a second per search. Click again to stop.")

-- where you stand with the faction (bottom left, right of the auction house's money line)
local status = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
status:SetPoint("RIGHT", routeButton, "LEFT", -10, 0)
status:SetWidth(200)
status:SetJustifyH("RIGHT")
status:SetWordWrap(false)

local standingText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
standingText:SetPoint("BOTTOMLEFT", 200, 12)
standingText:SetPoint("RIGHT", status, "LEFT", -10, 0) -- never over the status
standingText:SetJustifyH("LEFT")
standingText:SetWordWrap(false)

-- the two lists: writs and crates
local viewButtons = {}
for i, v in ipairs({ { "writs", "Writs" }, { "crates", "Crates" } }) do
	local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
	b:SetSize(64, 22)
	b:SetPoint("TOPLEFT", 80 + (i - 1) * 66, -31) -- right of the portrait of the auction house window
	b:SetText(v[2])
	b:SetScript("OnClick", function()
		WritFinderDB.view = v[1] ~= "writs" and v[1] or nil
		RefreshList()
	end)
	viewButtons[v[1]] = b
end

-- tier filter: one tick per tier
local tierBoxes = {}
local tierX = 222
for _, tier in ipairs({ "Apprentice", "Journeyman", "Expert", "Artisan" }) do
	local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	box:SetSize(24, 24)
	box:SetPoint("TOPLEFT", tierX, -30)
	box.text = box.text or box.Text or box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	box.text:ClearAllPoints()
	box.text:SetPoint("LEFT", box, "RIGHT", 2, 0)
	box.text:SetText(tier)
	box:SetScript("OnClick", function(self)
		WritFinderDB.hideTier[tier] = not self:GetChecked() or nil
		RefreshList()
	end)
	tierBoxes[tier] = box
	tierX = tierX + 94
end

-- text filter: only the lines whose name, tier or delivery zone / NPC (crates: also a material) contains the text
local search = CreateFrame("EditBox", "WritFinderSearch", panel, "SearchBoxTemplate")
search:SetSize(140, 20)
search:SetPoint("TOPRIGHT", -40, -32)
search:SetAutoFocus(false)
search:HookScript("OnTextChanged", function() RefreshList() end)

local COL_TIER, COL_CONT, COL_NAME, COL_WRIT, COL_ITEM, COL_TOTAL, COL_NET, COL_PER, COL_DAY = 4, 52, 86, 228, 316, 404, 492, 580, 668
local PRICE_W = 86 -- width of a price column

-- the writ list (the crate list is made further down, the same way)
local writView = CreateFrame("Frame", nil, panel)
writView:SetAllPoints()

-- the column headers; a click sorts the list by that column, a second click the other way round
local headers = { byField = "sortBy", descField = "sortDesc", default = "per" }
local function Header(parent, set, x, width, key, text, tip, right)
	local h = CreateFrame("Button", nil, parent)
	h:SetSize(width, 16)
	h:SetPoint("TOPLEFT", 10 + x, -58)
	h.text = h:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	h.text:SetAllPoints()
	h.text:SetJustifyH(right and "RIGHT" or "LEFT")
	h.text:SetText(text)
	h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	h.arrow = h:CreateTexture(nil, "OVERLAY")
	h.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
	h.arrow:SetSize(9, 8) -- placed next to the text by RefreshList
	h:SetScript("OnClick", function()
		if set.onSort then set.onSort() end
		if (WritFinderDB[set.byField] or set.default) == key then
			WritFinderDB[set.descField] = not WritFinderDB[set.descField] or nil
		else
			WritFinderDB[set.byField], WritFinderDB[set.descField] = key, nil
		end
		RefreshList()
	end)
	ButtonTip(h, text, tip .. "\n\nClick: sort by this column, click again: the other way round.")
	h.key, h.right, h.width = key, right, width
	set[#set + 1] = h
end

-- the sort arrow next to the header of the sorted column
local function UpdateArrows(set)
	local sortBy, desc = WritFinderDB[set.byField] or set.default, WritFinderDB[set.descField]
	for _, h in ipairs(set) do
		h.arrow:SetShown(h.key == sortBy)
		if h.key == sortBy then
			h.arrow:ClearAllPoints()
			if h.right then
				h.arrow:SetPoint("RIGHT", h, "RIGHT", -h.text:GetStringWidth() - 3, 0)
			else
				h.arrow:SetPoint("LEFT", h, "LEFT", h.text:GetStringWidth() + 3, 0)
			end
			if desc then h.arrow:SetTexCoord(0, 0.5625, 1, 0) else h.arrow:SetTexCoord(0, 0.5625, 0, 1) end
		end
	end
	return sortBy, desc
end
Header(writView, headers, COL_TIER, 46, "tier", "Tier", "The writ's tier (J = Journeyman, E = Expert, A = Artisan, C = the crate line), and the reputation it gives. Grey: not seen yet for this writ, only for another writ of its tier.")
Header(writView, headers, COL_CONT, 36, "cont", "Map", "Where the writ is delivered: Kal = Kalimdor, EK = Eastern Kingdoms (from your own turn-in, otherwise from Questie). Sorted by it, each continent is still in the order of the price.")
Header(writView, headers, COL_NAME, 140, "name", "Required Item", "The item the writ asks for. Click a name in the list: search the auction house for it, which finds the writ too. Right click: a waypoint on the map where the writ is delivered (needs Questie).")
Header(writView, headers, COL_WRIT, PRICE_W, "writ", "Writ Price", "The cheapest writ on the auction house.", true)
Header(writView, headers, COL_ITEM, PRICE_W, "item", "Item Price", "The cheapest of the item the writ asks for.", true)
Header(writView, headers, COL_TOTAL, PRICE_W, "total", "Total Price", "Writ and item together: what you pay for one turn-in on the auction house.", true)
Header(writView, headers, COL_NET, PRICE_W, "net", "Net / Writ", "Total price - the money of the writ's Coin Pouch (the average of the pouches of its tier you opened). Green with +: the writ earns money.", true)
Header(writView, headers, COL_PER, PRICE_W, "per", "Net / 100 Rep", "Net / Writ for 100 reputation: net / reputation x 100. The list is sorted by it: a dearer writ that gives more reputation can be cheaper here. Green with +: you earn money.", true)
Header(writView, headers, COL_DAY, 60, "day", "Cum. Rep", "Cumulative reputation: each writ can be turned in only once per character, and this adds up the reputation of the writs from the top of the list down to this line. Writs you have already turned in are not in the list. The mouse over a number shows the purchase cost, the Coin Pouch reward, the net gold and whether that reaches Exalted. Click: all these writs and their items as a shopping list in Auctionator. (Sorted by it = sorted by Net / 100 Rep.)", true)
local scroll = CreateFrame("ScrollFrame", "WritFinderScroll", writView, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -76)
scroll:SetPoint("BOTTOMRIGHT", -32, 34)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(730, 10)
scroll:SetScrollChild(content)

-- a search in the game's auction house (its Buy tab)
local function SearchInAH(text)
	if not ahOpen() or scan then return end
	if AuctionHouseFrame.SetSearchText and AuctionHouseFrame.SearchBar and AuctionHouseFrame.SearchBar.StartSearch then
		if AuctionHouseFrame.SetDisplayMode and AuctionHouseFrameDisplayMode then
			AuctionHouseFrame:SetDisplayMode(AuctionHouseFrameDisplayMode.Buy)
		end
		AuctionHouseFrame:SetSearchText(text)
		AuctionHouseFrame.SearchBar:StartSearch()
	end
end

local ROW = 20
local rows = {}

local function PriceCell(row, x, which)
	local cell = CreateFrame("Button", nil, row)
	cell:SetSize(PRICE_W, ROW - 2)
	cell:SetPoint("LEFT", x, 0)
	cell.text = cell:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	cell.text:SetAllPoints()
	cell.text:SetJustifyH("RIGHT")
	cell:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	cell:SetScript("OnClick", function()
		local data = row.data
		if not data then return end
		if data.receipt then
			SearchInAH(which == "writ" and (CRATE_PREFIX .. data.crate.name) or CRATE_SEARCH)
			return
		end
		SearchInAH(which == "writ" and (WRIT_PREFIX .. data.item) or ItemName(data.item))
	end)
	cell:SetScript("OnEnter", function(self)
		local data = row.data
		if not data then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if data.receipt then
			if which == "writ" then
				GameTooltip:AddLine("The cheapest empty crate: " .. data.crate.name)
			elseif which == "item" then
				GameTooltip:AddLine(("%d Merchant's Favor for the receipt"):format(RECEIPT_FAVOR))
				GameTooltip:AddLine(("Favor at its cheapest from a filled %s: %s each"):format(data.favorCrate.name, Money(PerFavor(data.favorCrate))), 1, 1, 1, true)
			else
				GameTooltip:AddLine(("Crate and %d Favor together, for %d reputation"):format(RECEIPT_FAVOR, RECEIPT_REP))
			end
			GameTooltip:Show()
			return
		end
		local rep = RepOf(data)
		if which == "writ" or which == "item" then
			local qty = which == "writ" and data.writQty or data.itemQty
			GameTooltip:AddLine(which == "writ" and (WRIT_PREFIX .. data.item) or data.item)
			GameTooltip:AddLine(("%d on the auction house"):format(qty or 0), 1, 1, 1)
			if which == "item" and (data.itemCount or 1) > 1 then
				GameTooltip:AddLine(("The writ asks for %d: the price is for all of them (%d x the cheapest one)."):format(data.itemCount, data.itemCount), 1, 0.82, 0, true)
			end
		elseif which == "total" then
			GameTooltip:AddLine(data.item .. ": writ and item together")
		elseif which == "net" then
			GameTooltip:AddLine(data.item .. ": total price - Coin Pouch")
			local pouch, other = PouchMoney(data.tier)
			GameTooltip:AddLine(pouch and ("Coin Pouch: about %s back%s"):format(Money(pouch), other)
				or "Coin Pouch: not opened yet, not counted.", 1, 1, 1)
		else
			GameTooltip:AddLine(data.item .. ": price of 100 reputation")
			GameTooltip:AddLine(rep and ("%d reputation per writ"):format(rep) or "Reputation of this tier not known yet.", 1, 1, 1)
			local pouch, other = PouchMoney(data.tier)
			GameTooltip:AddLine(pouch and ("Coin Pouch: about %s back%s"):format(Money(pouch), other)
				or "Coin Pouch: not opened yet, not counted.", 1, 1, 1)
		end
		-- the prices of the last searches
		local history = WritFinderDB.history[data.item]
		if history and #history > 0 then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine("Last searches:")
			for _, h in ipairs(history) do
				local price
				if which == "writ" then
					price = h.writ
				elseif which == "item" then
					price = h.item
				elseif h.writ and h.item then
					price = h.writ + h.item
					if which == "per" then price = rep and rep > 0 and math.floor(price * 100 / rep + 0.5) or nil end
				end
				local none = (which ~= "writ" and h.skipped) and "not searched"
					or (which == "per" and not rep) and "-" or "not on AH"
				GameTooltip:AddDoubleLine(date("%d.%m. %H:%M", h.t), price and Money(price) or none,
					0.8, 0.8, 0.8, 1, 1, 1)
			end
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: search for it in the auction house", 0.6, 0.6, 0.6)
		GameTooltip:Show()
	end)
	cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return cell
end

-- the lighter bands behind a line: one per column (edges = where the columns start), with a thin
-- gap between them like between the lines
local function Bands(row, edges)
	for n = 1, #edges - 1 do
		local band = row:CreateTexture(nil, "BACKGROUND")
		band:SetPoint("TOPLEFT", edges[n] + (n > 1 and 1 or 0), -1)
		band:SetPoint("BOTTOMRIGHT", row, "BOTTOMLEFT", edges[n + 1] - (n < #edges - 1 and 1 or 0), 1)
		band:SetColorTexture(1, 1, 1, 0.06)
	end
end

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(730, ROW)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	-- a lighter band behind the line, with a thin gap to the next one
	Bands(row, { 0, COL_CONT - 1, COL_NAME - 1, COL_WRIT - 1, COL_ITEM - 1, COL_TOTAL - 1, COL_NET - 1, COL_PER - 1, COL_DAY - 1, 730 })

	row.tier = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.tier:SetPoint("LEFT", COL_TIER, 0)
	row.tier:SetWidth(46)
	row.tier:SetJustifyH("LEFT")

	-- the writ's name; the mouse over it shows the writ's tooltip
	row.cont = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.cont:SetPoint("LEFT", COL_CONT, 0)
	row.cont:SetWidth(36)
	row.cont:SetJustifyH("LEFT")

	row.name = CreateFrame("Button", nil, row)
	row.name:SetSize(140, ROW - 2)
	row.name:SetPoint("LEFT", COL_NAME, 0)
	row.name.text = row.name:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name.text:SetAllPoints()
	row.name.text:SetJustifyH("LEFT")
	row.name.text:SetWordWrap(false)
	row.name:SetScript("OnEnter", function(self)
		local data = row.data
		if not data then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if data.receipt then
			GameTooltip:AddLine("Waylaid Crate + Forged Delivery Receipt")
			GameTooltip:AddLine(("An empty crate with a receipt (%d Merchant's Favor) gives %d reputation, as often as you want: no limit, unlike a writ (once per character)."):format(RECEIPT_FAVOR, RECEIPT_REP), 1, 1, 1, true)
			GameTooltip:AddLine(" ")
			GameTooltip:AddDoubleLine("Cheapest empty crate", data.crate.name, 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:AddDoubleLine("Cheapest Favor from", data.favorCrate.name, 0.8, 0.8, 0.8, 1, 1, 1)
			GameTooltip:AddLine("The Crates button shows the crates and what their Favor costs.", 0.6, 0.6, 0.6, true)
		else
			GameTooltip:SetItemByID(data.writID)
		end
		GameTooltip:Show()
	end)
	row.name:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	-- the item's name finds both the item and its writ ("Craftsman's Writ: <item>")
	row.name:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row.name:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			if row.data and not row.data.receipt then SetWaypoint(row.data.item) end
			return
		end
		if row.data and row.data.receipt then
			SearchInAH(CRATE_SEARCH)
		elseif row.data then
			SearchInAH(ItemName(row.data.item))
		end
	end)

	row.writ = PriceCell(row, COL_WRIT, "writ")
	row.item = PriceCell(row, COL_ITEM, "item")

	row.total = PriceCell(row, COL_TOTAL, "total")
	row.net = PriceCell(row, COL_NET, "net")
	row.per = PriceCell(row, COL_PER, "per")

	-- reputation and money when doing all writs from the top down to this line (each one only once)
	row.day = CreateFrame("Button", nil, row)
	row.day:SetSize(60, ROW - 2)
	row.day:SetPoint("LEFT", COL_DAY, 0)
	row.day.text = row.day:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.day.text:SetAllPoints()
	row.day.text:SetJustifyH("RIGHT")
	row.day:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.day:SetScript("OnEnter", function(self)
		local c = row.cum
		if not c then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(("The writs from the top down to %s"):format(row.data.item))
		GameTooltip:AddDoubleLine("Writs", c.n, 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Reputation", c.rep, 0.8, 0.8, 0.8, 1, 1, 1)
		-- net gold: what you are left with after the Coin Pouches, + green you earn, - red you pay
		local function Net(cost)
			if cost <= 0 then return Cost(cost) end
			return "|cffff4040-|r" .. Money(cost)
		end
		GameTooltip:AddDoubleLine("Purchase Cost", Money(c.buy), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Coin Pouch Reward", "|cff20ff20+|r" .. Money(c.buy - c.cost), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Net Gold", Net(c.cost), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddLine("(purchase: what the writs and items cost on the auction house; reward: the money in the Coin Pouches the writs give; net: reward - purchase, + you earn, - you pay)", 0.6, 0.6, 0.6, true)
		local st = Standing()
		if st and st.left then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(("%s: %s"):format(st.name, st.label))
			-- each writ only once: these writs either reach the next level / Exalted, or leave some to go
			local function Reach(left, label)
				local text = c.rep >= left and "|cff20ff20reached|r" or ("|cffff8040%d rep short|r"):format(left - c.rep)
				GameTooltip:AddDoubleLine(("To %s: %d rep"):format(label, left), text, 0.8, 0.8, 0.8, 1, 1, 1)
			end
			if st.nextLeft and st.nextLeft > 0 and st.nextLabel ~= "" and st.nextLeft ~= st.left then Reach(st.nextLeft, st.nextLabel) end
			Reach(st.left, "Exalted")
			GameTooltip:AddLine("(at the prices of now; writs you have not seen give the reputation of their tier)", 0.6, 0.6, 0.6, true)
		elseif st then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(("%s: %s"):format(st.name, st.label), 0.6, 0.6, 0.6)
		end
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: search for all these writs and their items in Auctionator (a temporary shopping list)", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row.day:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- click: a temporary shopping list in Auctionator with all these writs and their items
	row.day:SetScript("OnClick", function()
		if not row.cum then return end
		local api = Auctionator and Auctionator.API and Auctionator.API.v1
		if not (api and api.MultiSearchAdvanced) then
			SetStatus("This needs Auctionator.")
			return
		end
		if not ahOpen() then
			SetStatus("Open the auction house first.")
			return
		end
		local terms = {}
		for j = 1, i do
			local r = rows[j]
			if r and r.cum and r.data then
				terms[#terms + 1] = { searchString = WRIT_PREFIX .. r.data.item, isExact = true, quantity = 1 }
				terms[#terms + 1] = { searchString = ItemName(r.data.item), isExact = true, quantity = NEED_COUNT[r.data.item] or 1 }
			end
		end
		local ok = pcall(api.MultiSearchAdvanced, "Writ Finder", terms)
		if not ok then SetStatus("Auctionator did not take the search.") end
	end)

	rows[i] = row
	return row
end

local function Total(data)
	if data.writPrice and data.itemPrice then return data.writPrice + data.itemPrice end
end

-- the price of 100 reputation with this writ
-- (minus the money of the Coin Pouch the writ gives, as an average of the pouches opened);
-- perWrit: what one turn-in costs after the pouch (below 0: what it earns)
local function PerRep(data, perWrit)
	local total, rep = Total(data), RepOf(data)
	if total and not data.receipt then total = total - (PouchMoney(data.tier) or 0) end
	if perWrit then return total end
	if total and rep and rep > 0 then return math.floor(total * 100 / rep + 0.5) end
end

local function Ago(t)
	local mins = math.floor((time() - t) / 60)
	return mins < 1 and "just now" or mins < 120 and (mins .. " min ago") or (math.floor(mins / 60) .. " h ago")
end

---------------------------------------------------------------------------
-- THE CRATE LIST: what a Merchant's Favor costs with each crate (crate + its cheapest bundle,
-- minus the money the turn-in gives back)
---------------------------------------------------------------------------
crateView = CreateFrame("Frame", nil, panel)
crateView:SetAllPoints()
crateView:Hide()

local CC_TIER, CC_NAME, CC_CRATE, CC_BUNDLE, CC_BPRICE, CC_NET, CC_PER = 4, 118, 272, 364, 488, 570, 652
local crateFrozen, crateOrder = false, {} -- after picking a bundle: keep the order of the lines (crate -> position)
local crateHeaders = { byField = "crateSortBy", descField = "crateSortDesc", default = "per",
	onSort = function() crateFrozen = false end } -- a click on a header sorts again
Header(crateView, crateHeaders, CC_TIER, 110, "tier", "Tier (Favor)", "The crate's tier, and the Merchant's Favor a filled one gives. Grey: an estimate, not seen at a turn-in yet.")
Header(crateView, crateHeaders, CC_NAME, 150, "name", "Crate", "White crates take raw materials, green ones crafted goods. Click a name: search the auction house for the crate.")
Header(crateView, crateHeaders, CC_CRATE, 78, "crate", "Crate Price", "The cheapest empty crate on the auction house.", true)
Header(crateView, crateHeaders, CC_BUNDLE, 120, "bundle", "Required Items", "A crate is filled with ONE bundle of its list (the items it asks for): this is the cheapest one. The mouse over it shows all of them.")
Header(crateView, crateHeaders, CC_BPRICE, 78, "bprice", "Items Price", "What the cheapest bundle of items costs on the auction house.", true)
Header(crateView, crateHeaders, CC_NET, 78, "net", "Net / Crate", "Crate price + items price - the money the turn-in gives back (grey part of the tooltip: an estimate). Red with -: you pay, green with +: you earn.", true)
Header(crateView, crateHeaders, CC_PER, 78, "per", "Net / Favor", "What one Merchant's Favor costs with this crate: net / Favor. Red with -: you pay, green with +: you earn.", true)

-- what you have (Syndicator): free (what is worth emptying from your bags), or at its auction
-- house price (what you could sell it for instead)
local mineBox = CreateFrame("CheckButton", nil, crateView, "UICheckButtonTemplate")
mineBox:SetSize(22, 22)
mineBox:SetPoint("BOTTOMLEFT", 196, 6)
mineBox.text = mineBox.text or mineBox.Text or mineBox:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
mineBox.text:ClearAllPoints()
mineBox.text:SetPoint("LEFT", mineBox, "RIGHT", 1, 0)
mineBox.text:SetText("Owned as Free")
mineBox:SetScript("OnClick", function(self)
	WritFinderDB.ownedAtAH = not self:GetChecked() or nil
	RefreshList()
end)
ButtonTip(mineBox, "Treat Owned Items as Free", "On: crates and materials you have (Syndicator: bags, bank and mail of your characters) cost nothing - what is worth filling from your bags. Off: all at the auction house price - what you could sell them for instead.")

-- writs: only those turned in in zones near your level
local levelBox = CreateFrame("CheckButton", nil, writView, "UICheckButtonTemplate")
levelBox:SetSize(22, 22)
levelBox:SetPoint("BOTTOMLEFT", 196, 6)
levelBox.text = levelBox.text or levelBox.Text or levelBox:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
levelBox.text:ClearAllPoints()
levelBox.text:SetPoint("LEFT", levelBox, "RIGHT", 1, 0)
levelBox.text:SetText("Near My Level")
levelBox:SetScript("OnClick", function(self)
	WritFinderDB.nearLevel = self:GetChecked() or nil
	RefreshList()
end)
ButtonTip(levelBox, "Near My Level", "On: writs turned in in a zone that starts 5 or more levels above you are left out. Zones the addon does not know (cities, new zones) always stay.")

-- back to the cheapest bundle in every crate
local resetPicks = CreateFrame("Button", nil, crateView, "UIPanelButtonTemplate")
resetPicks:SetSize(110, 20)
resetPicks:SetPoint("LEFT", mineBox.text, "RIGHT", 8, 0)
resetPicks:SetText("Reset Selection")
resetPicks:SetScript("OnClick", function()
	wipe(WritFinderDB.bundlePick)
	RefreshList()
end)
ButtonTip(resetPicks, "Reset Selection", "Every crate uses its cheapest bundle again (forgets the bundles picked with a right click).")

local crateScroll = CreateFrame("ScrollFrame", "WritFinderCrateScroll", crateView, "UIPanelScrollFrameTemplate")
crateScroll:SetPoint("TOPLEFT", 10, -76)
crateScroll:SetPoint("BOTTOMRIGHT", -32, 34)
local crateContent = CreateFrame("Frame", nil, crateScroll)
crateContent:SetSize(730, 10)
crateScroll:SetScrollChild(crateContent)

local crateRows = {}

-- a temporary shopping list in Auctionator
local function ShoppingList(terms)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.MultiSearchAdvanced) then SetStatus("This needs Auctionator.") return end
	if not ahOpen() then SetStatus("Open the auction house first.") return end
	if #terms == 0 then SetStatus("You have all of it already.") return end
	local ok = pcall(api.MultiSearchAdvanced, "Writ Finder", terms)
	if not ok then SetStatus("Auctionator did not take the search.") end
end

-- crates missing to use all your material of the chosen bundle, and material missing to fill
-- all your crates (counted from what you have, whether Owned as Free is on or not)
local function MissingCrates(c)
	local _, i = ChosenBundle(c)
	local b = i and c.bundles[i]
	if not b then return 0 end
	return math.max(0, math.floor((ownedMats[b[2]] or 0) / b[1]) - (owned[c.name] or 0)), b
end
local function MissingMaterial(c)
	local _, i = ChosenBundle(c)
	local b = i and c.bundles[i]
	if not b then return 0 end
	return math.max(0, (owned[c.name] or 0) * b[1] - (ownedMats[b[2]] or 0)), b
end

local function TextCell(row, x, width, right, onEnter, onClick)
	local cell = CreateFrame("Button", nil, row)
	cell:SetSize(width, ROW - 2)
	cell:SetPoint("LEFT", x, 0)
	cell.text = cell:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	cell.text:SetAllPoints()
	cell.text:SetJustifyH(right and "RIGHT" or "LEFT")
	cell.text:SetWordWrap(false)
	if onClick then
		cell:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
		cell:RegisterForClicks("LeftButtonUp", "RightButtonUp")
		cell:SetScript("OnClick", function(self, button) if row.crate then onClick(row.crate, button) end end)
	end
	if onEnter then
		cell:SetScript("OnEnter", function(self)
			if not row.crate then return end
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			onEnter(row.crate)
			GameTooltip:Show()
		end)
		cell:SetScript("OnLeave", function() GameTooltip:Hide() end)
	end
	return cell
end

local function MakeCrateRow(i)
	local row = CreateFrame("Frame", nil, crateContent)
	row:SetSize(730, ROW)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	Bands(row, { 0, CC_NAME - 1, CC_CRATE - 1, CC_BUNDLE - 1, CC_BPRICE - 1, CC_NET - 1, CC_PER - 1, 730 })

	row.tier = TextCell(row, CC_TIER, 110)
	row.name = TextCell(row, CC_NAME, 150, false, function(c)
		GameTooltip:SetItemByID(c.id)
	end, function(c) SearchInAH(CRATE_PREFIX .. c.name) end)
	row.name.text:SetFontObject("GameFontHighlight")
	row.crate_ = TextCell(row, CC_CRATE, 78, true, function(c)
		local cp = WritFinderDB.crates[c.name]
		GameTooltip:AddLine(CRATE_PREFIX .. c.name)
		if owned[c.name] then
			GameTooltip:AddLine(("You have %d (Syndicator: bags, bank and mail of your characters). %s"):format(owned[c.name],
				WritFinderDB.ownedAtAH and "Counted at its auction house price (Owned as Free is off)." or "Counted as free: you do not buy it."), 1, 0.82, 0, true)
		end
		GameTooltip:AddDoubleLine(("%d on the auction house"):format(cp and cp.qty or 0), cp and cp.price and Money(cp.price) or "", 1, 1, 1, 1, 1, 1)
		local missing, b = MissingCrates(c)
		if b and missing > 0 then
			GameTooltip:AddLine(("Your %s fills %d more crates than you have."):format(b[2], missing), 0.2, 1, 0.2, true)
		end
		GameTooltip:AddLine("Click: search for it in the auction house", 0.6, 0.6, 0.6)
		GameTooltip:AddLine("Shift + click: buy the crates missing to use all your material of the chosen bundle (Auctionator)", 0.6, 0.6, 0.6, true)
	end, function(c)
		if IsShiftKeyDown() then
			local missing = MissingCrates(c)
			ShoppingList(missing > 0 and { { searchString = CRATE_PREFIX .. c.name, isExact = true, quantity = missing } } or {})
		else
			SearchInAH(CRATE_PREFIX .. c.name)
		end
	end)
	row.bundle = TextCell(row, CC_BUNDLE, 120, false, function(c)
		GameTooltip:AddLine("Bundles (one fills the crate)")
		local _, bestI = ChosenBundle(c)
		for i, b in ipairs(c.bundles) do
			local m = WritFinderDB.mats[b[2]]
			local p = BundlePrice(b)
			local price = p and Money(p) or (m and "not on AH" or "not searched")
			if p == 0 then
				-- you have all of it: the auction house price only for comparison, grey
				price = m and m.price and ("|cff808080" .. Money(m.price * b[1]) .. "|r") or "|cff808080-|r"
			end
			local shade = i == bestI and 1 or 0.7
			local have = ownedMats[b[2]] and ("  |cff20ff20(you have %d)|r"):format(ownedMats[b[2]]) or ""
			GameTooltip:AddDoubleLine(("%d %s%s"):format(b[1], b[2], have), price, shade, shade, shade, 1, 1, 1)
		end
		GameTooltip:AddLine(WritFinderDB.ownedAtAH and "Owned as Free is off: all at the auction house price."
			or "What you have (Syndicator) is not bought: only the rest costs.", 0.6, 0.6, 0.6, true)
		local missing, b = MissingMaterial(c)
		if b and missing > 0 then
			GameTooltip:AddLine(("Your %d crates need %d more %s."):format(owned[c.name], missing, b[2]), 0.2, 1, 0.2, true)
		end
		GameTooltip:AddLine("Click: search for the bundle in the auction house", 0.6, 0.6, 0.6, true)
		GameTooltip:AddLine("Right click: pick the next bundle (after the last: the cheapest again)", 0.6, 0.6, 0.6, true)
		GameTooltip:AddLine("Shift + click: buy the material missing to fill all your crates of this kind (Auctionator)", 0.6, 0.6, 0.6, true)
	end, function(c, button)
		if button == "RightButton" then
			local pick = (WritFinderDB.bundlePick[c.name] or 0) + 1
			WritFinderDB.bundlePick[c.name] = c.bundles[pick] and pick or nil
			crateFrozen = true -- the lines stay where they are; a click on a column header sorts again
			RefreshList()
			return
		end
		local _, i = ChosenBundle(c)
		if not i then return end
		if IsShiftKeyDown() then
			local missing = MissingMaterial(c)
			ShoppingList(missing > 0 and { { searchString = c.bundles[i][2], isExact = true, quantity = missing } } or {})
		else
			SearchInAH(c.bundles[i][2])
		end
	end)
	row.bprice = TextCell(row, CC_BPRICE, 78, true)
	row.net = TextCell(row, CC_NET, 78, true, function(c)
		local cash, est = CrateCash(c)
		GameTooltip:AddLine("Filling and turning in one " .. c.name)
		GameTooltip:AddDoubleLine((owned[c.name] and not WritFinderDB.ownedAtAH) and "Empty crate (you have it)" or "Empty crate", Cost(CratePrice(c)), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine(WritFinderDB.bundlePick[c.name] and "Picked bundle" or "Cheapest bundle", Cost((ChosenBundle(c))), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Net", Cost(CrateNet(c)), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Money back" .. (est and " (estimate)" or ""), "- " .. Money(cash), 0.8, 0.8, 0.8, 1, 1, 1)
	end)
	-- per Favor; the mouse over it adds up the crates from the top down to this line, a click
	-- puts what they need into an Auctionator shopping list
	row.per = TextCell(row, CC_PER, 78, true, function(c)
		local n, favor, cost = 0, 0, 0
		for j = 1, i do
			local r = crateRows[j]
			if r and r:IsShown() and r.crate and CrateNet(r.crate) then
				n, favor, cost = n + 1, favor + CrateFavor(r.crate), cost + CrateNet(r.crate)
			end
		end
		GameTooltip:AddLine(("The crates from the top down to %s"):format(c.name))
		GameTooltip:AddDoubleLine("Crates", n, 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Merchant's Favor", favor, 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Cost (net)", Cost(cost), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine(("Receipts (%d Favor each)"):format(RECEIPT_FAVOR), ("%d = %d rep"):format(math.floor(favor / RECEIPT_FAVOR), math.floor(favor / RECEIPT_FAVOR) * RECEIPT_REP), 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("Click: search for all these crates and bundles in Auctionator (a temporary shopping list; what you have is left out)", 0.6, 0.6, 0.6, true)
	end, function()
		local api = Auctionator and Auctionator.API and Auctionator.API.v1
		if not (api and api.MultiSearchAdvanced) then SetStatus("This needs Auctionator.") return end
		if not ahOpen() then SetStatus("Open the auction house first.") return end
		local crateNeed, matNeed, order = {}, {}, {}
		for j = 1, i do
			local r = crateRows[j]
			local c = r and r:IsShown() and r.crate
			if c and CrateNet(c) then
				if not owned[c.name] then crateNeed[c.name] = (crateNeed[c.name] or 0) + 1 end
				local _, bestI = ChosenBundle(c)
				local b = c.bundles[bestI]
				if not matNeed[b[2]] then order[#order + 1] = b[2] end
				matNeed[b[2]] = (matNeed[b[2]] or 0) + b[1]
			end
		end
		local terms = {}
		for name, n in pairs(crateNeed) do
			terms[#terms + 1] = { searchString = CRATE_PREFIX .. name, isExact = true, quantity = n }
		end
		for _, name in ipairs(order) do
			local n = matNeed[name] - (ownedMats[name] or 0) -- what you have is not bought
			if n > 0 then terms[#terms + 1] = { searchString = name, isExact = true, quantity = n } end
		end
		if #terms == 0 then SetStatus("You have all of it already.") return end
		local ok = pcall(api.MultiSearchAdvanced, "Writ Finder", terms)
		if not ok then SetStatus("Auctionator did not take the search.") end
	end)

	crateRows[i] = row
	return row
end

RefreshCrates = function(filter)
	mineBox:SetChecked(not WritFinderDB.ownedAtAH)
	local sortBy, desc = UpdateArrows(crateHeaders)
	local Key = ({
		tier = function(c) return TIER_ORDER[c.tier] * 10 + c.quality end,
		name = function(c) return c.name end,
		crate = CratePrice,
		bundle = function(c) local _, i = ChosenBundle(c) return i and c.bundles[i][2] end,
		bprice = function(c) return (ChosenBundle(c)) end,
		net = CrateNet,
		per = PerFavor,
	})[sortBy] or PerFavor

	local list = {}
	for _, c in ipairs(CRATES) do
		local match = filter == "" or c.name:lower():find(filter, 1, true) or c.tier:lower():find(filter, 1, true)
		if not match then
			for _, b in ipairs(c.bundles) do
				if b[2]:lower():find(filter, 1, true) then match = true break end
			end
		end
		if match and not WritFinderDB.hideTier[c.tier] then list[#list + 1] = c end
	end
	table.sort(list, function(a, b)
		-- frozen (a bundle was just picked): the order the lines had, new ones at the end
		if crateFrozen then
			local pa, pb = crateOrder[a] or 1000, crateOrder[b] or 1000
			if pa ~= pb then return pa < pb end
		end
		local ka, kb = Key(a), Key(b)
		if ka ~= nil and kb ~= nil and ka ~= kb then
			if desc then return ka > kb else return ka < kb end
		elseif (ka == nil) ~= (kb == nil) then
			return ka ~= nil
		end
		return a.name < b.name
	end)
	wipe(crateOrder)
	for i, c in ipairs(list) do crateOrder[c] = i end

	for i, c in ipairs(list) do
		local row = crateRows[i] or MakeCrateRow(i)
		row.crate = c
		local favor, est = CrateFavor(c)
		row.tier.text:SetText(c.tier .. " " .. (est and "|cff808080" or "") .. "(" .. favor .. ")" .. (est and "|r" or ""))
		row.name.text:SetText((c.quality == 2 and "|cff1eff00" or "|cffffffff") .. c.name .. "|r")
		row.crate_.text:SetText((owned[c.name] and not WritFinderDB.ownedAtAH) and ("|cffffd100%d Owned|r"):format(owned[c.name]) or Money(CratePrice(c)))
		local bundle, bestI = ChosenBundle(c)
		local b = bestI and c.bundles[bestI]
		local picked = WritFinderDB.bundlePick[c.name] and "|cff40c0ff*|r " or "" -- * = picked by hand
		row.bundle.text:SetText(b and (picked .. ((ownedMats[b[2]] and "|cffffd100" or "") .. "%d %s|r"):format(b[1], b[2])) or "|cff808080-|r")
		row.bprice.text:SetText(bundle == 0 and "|cff20ff20All Owned|r" or Money(bundle))
		row.net.text:SetText(CrateNet(c) and Cost(CrateNet(c), true) or "")
		row.per.text:SetText(PerFavor(c) and Cost(PerFavor(c), true) or "")
		row:Show()
	end
	for i = #list + 1, #crateRows do crateRows[i]:Hide() end
	crateContent:SetHeight(math.max(10, #list * ROW))

	-- bottom line: the cheapest Favor, and what reputation costs through receipts
	local best, bestC = BestFavor()
	local line = ReceiptLine()
	if best then
		standingText:SetText(("Favor %s (%s)%s"):format(Cost(best), bestC.name,
			line and (" · 100 rep: " .. Cost(math.floor((line.writPrice + line.itemPrice) * 100 / RECEIPT_REP + 0.5))) or ""))
	else
		standingText:SetText("Click Search to get the crate and material prices.")
	end
	if not scan then
		SetStatus(WritFinderDB.crateTime and ("Crates searched %s."):format(Ago(WritFinderDB.crateTime)) or "")
	end
end

RefreshList = function()
	if not panel:IsVisible() or not WritFinderDB then return end
	UpdateOwned()
	scanButton:SetText(scan and "Stop" or "Search")
	for tier, box in pairs(tierBoxes) do box:SetChecked(not WritFinderDB.hideTier[tier]) end
	local crates = WritFinderDB.view == "crates"
	for v, b in pairs(viewButtons) do
		if (v == "crates") == crates then b:LockHighlight() else b:UnlockHighlight() end
	end
	writView:SetShown(not crates)
	crateView:SetShown(crates)
	standingText:SetPoint("BOTTOMLEFT", crates and 430 or 310, 12) -- right of Owned as Free and Reset Selection / Near My Level
	levelBox:SetChecked(WritFinderDB.nearLevel == true)
	local filter = (search:GetText() or ""):lower():match("^%s*(.-)%s*$")
	if crates then
		RefreshCrates(filter)
		return
	end

	local sortBy, desc = UpdateArrows(headers)
	local Key = ({
		tier = function(d) return d.tier and TIER_ORDER[d.tier] end,
		name = function(d) return d.item end,
		cont = function(d) return not d.receipt and WritContinent(d.item) or nil end,
		writ = function(d) return d.writPrice end,
		item = function(d) return d.itemPrice end,
		total = Total,
		net = function(d) return PerRep(d, true) end,
		per = PerRep,
		day = PerRep, -- the Cum. Rep column adds up in the order shown: sorting by it = by the price of reputation
	})[sortBy] or PerRep

	local list = {}
	-- reputation without a limit: an empty crate with a receipt bought for Merchant's Favor
	local receipt = ReceiptLine()
	if receipt and (filter == "" or receipt.item:lower():find(filter, 1, true)) then list[1] = receipt end
	-- writs already turned in are left out: each one can be done only once
	local doneCount = 0
	for _, data in ipairs(WritFinderDB.rows) do
		if not data.tier then data.tier = TierOf(data.writID) end -- was not loaded at the search
		local done = Done(data)
		if done then doneCount = doneCount + 1 end
		if not done and not (data.tier and WritFinderDB.hideTier[data.tier])
			and not (WritFinderDB.nearLevel and WritTooHigh(data.item))
			and (filter == "" or data.item:lower():find(filter, 1, true)
				or (data.tier and data.tier:lower():find(filter, 1, true))
				or WritPlaceText(data.item):find(filter, 1, true)) then
			list[#list + 1] = data
		end
	end
	-- by the chosen column; lines without that value (no price, item not on the auction house)
	-- at the end; the same value: the cheaper turn-in first
	table.sort(list, function(a, b)
		local ka, kb = Key(a), Key(b)
		if ka ~= nil and kb ~= nil and ka ~= kb then
			if desc then return ka > kb else return ka < kb end
		elseif (ka == nil) ~= (kb == nil) then
			return ka ~= nil
		end
		-- the same value (e.g. the same continent): the cheaper reputation first
		local ta, tb = PerRep(a), PerRep(b)
		if ta and tb and ta ~= tb then return ta < tb end
		if (ta == nil) ~= (tb == nil) then return ta ~= nil end
		return a.item < b.item
	end)

	local cumRep, cumCost, cumN, cumBuy = 0, 0, 0, 0
	for i, data in ipairs(list) do
		local row = rows[i] or MakeRow(i)
		row.data = data
		-- adding up, from the top: only writs with a price and a known reputation
		local total, repValue = Total(data), RepOf(data)
		if data.receipt then
			row.cum = nil -- no limit: not added up
			row.day.text:SetText("|cff808080no limit|r")
		elseif total and repValue then
			cumRep, cumCost, cumN = cumRep + repValue, cumCost + PerRep(data, true), cumN + 1 -- after the Coin Pouch
			cumBuy = cumBuy + total -- what you pay at the auction house first, before any pouch is opened
			row.cum = { rep = cumRep, cost = cumCost, n = cumN, buy = cumBuy }
			row.day.text:SetText(cumRep)
		else
			row.cum = nil
			row.day.text:SetText("")
		end
		local repValue, estimate = RepOf(data)
		-- "E 248"; the reputation grey when not seen yet for this writ, only for another of its tier
		row.tier:SetText((data.receipt and "C" or data.tier and data.tier:sub(1, 1) or "?") .. (repValue
			and (" " .. (estimate and "|cff808080" or "") .. repValue .. (estimate and "|r" or "")) or ""))
		local cont = not data.receipt and WritContinent(data.item)
		row.cont:SetText(cont == "Kal" and "|cffffb040Kal|r" or cont == "EK" and "|cff60c0ffEK|r" or cont or "")
		local count = NEED_COUNT[data.item]
		-- the item in the colour of its quality (white until the game has loaded it)
		local quality = data.itemID and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(data.itemID)
		local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		local itemText = color and (color.hex .. data.item .. "|r") or data.item
		row.name.text:SetText(data.receipt and ("|cff40c0ff" .. data.item .. "|r")
			or count and (itemText .. " |cffffd100x" .. count .. "|r") or itemText)
		row.writ.text:SetText(data.receipt and Cost(data.writPrice) or Money(data.writPrice))
		if data.itemPrice then
			row.item.text:SetText(Money(data.itemPrice))
		elseif data.checked then
			row.item.text:SetText("|cff808080not on AH|r")
		else
			row.item.text:SetText("|cff808080...|r")
		end
		row.item.text:SetText(data.receipt and Cost(data.itemPrice) or row.item.text:GetText())
		row.total.text:SetText(Total(data) and Cost(Total(data)) or "")
		local net, per = PerRep(data, true), PerRep(data)
		row.net.text:SetText(net and Cost(net, true) or "")
		row.per.text:SetText(per and Cost(per, true) or "")
		row:Show()
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	content:SetHeight(math.max(10, #list * ROW))

	local st = Standing()
	if st then
		standingText:SetText((st.left and ("%s: %s, %d to Exalted"):format(st.name, st.label, st.left)
			or ("%s: %s"):format(st.name, st.label)) .. (doneCount > 0 and (" · %d writs done"):format(doneCount) or ""))
	else
		standingText:SetText("")
	end

	if not scan then
		if WritFinderDB.time then
			SetStatus(("%d writs, searched %s."):format(#WritFinderDB.rows, Ago(WritFinderDB.time)))
		elseif not status:GetText() or status:GetText() == "" then
			SetStatus("Open the auction house and click Search.")
		end
	end
end

SetStatus = function(text)
	status:SetText(text or "")
end

---------------------------------------------------------------------------
-- THE WRITS TAB ON THE AUCTION HOUSE (next to the Auctionator tabs). It is made with the
-- LibAHTab library that Auctionator brings; without it a Writs button opens the window instead.
---------------------------------------------------------------------------
local ahButton
local function MakeAHButton()
	if ahButton or tabPage or not AuctionHouseFrame then return end
	ahButton = CreateFrame("Button", "WritFinderAHButton", AuctionHouseFrame, "UIPanelButtonTemplate")
	ahButton:SetSize(70, 22)
	ahButton:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "TOPRIGHT", -24, 2)
	ahButton:SetText("Writs")
	ahButton:SetScript("OnClick", function()
		if window:IsShown() then
			window:Hide()
		else
			window:ClearAllPoints()
			window:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT", 4, 0)
			window:Show()
		end
	end)
	ButtonTip(ahButton, "Writ Finder", "The cheapest Craftsman's Writs together with the item each one asks for.")
end

-- AN ICON TAB ON THE RIGHT SIDE of the auction house, like the one of AllTheThings (the bottom row
-- of tabs is full with Auctionator, RXPGuides...). The side bar frame is shared with other addons
-- (AllTheThings makes it the same way); the icons of the Petynk addons go under the tabs of the
-- others. The same code is in Craft Profit.
local function PlaceSideTabs()
	local bar = AuctionHouseFrameTabSideBar
	local above
	for _, t in ipairs(bar.Tabs) do
		if not t.petynk and t:IsShown() then above = t end
	end
	for _, t in ipairs(bar.Tabs) do
		if t.petynk then
			t:ClearAllPoints()
			if above then
				t:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, 0)
			else
				t:SetPoint("TOPLEFT", bar, "TOPRIGHT", -2, -52)
			end
			above = t
		end
	end
end
local function MakeSideTab(iconItemID, tooltip, onClick)
	if not AuctionHouseFrameTabSideBar then
		AuctionHouseFrameTabSideBar = CreateFrame("Frame", nil, AuctionHouseFrame)
		AuctionHouseFrameTabSideBar:SetWidth(1)
		AuctionHouseFrameTabSideBar:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPRIGHT")
		AuctionHouseFrameTabSideBar:SetPoint("BOTTOMLEFT", AuctionHouseFrame, "BOTTOMRIGHT")
		AuctionHouseFrameTabSideBar.Tabs = {}
		AuctionHouseFrameTabSideBar.selTab = 0
	end
	local bar = AuctionHouseFrameTabSideBar
	local tab = CreateFrame("Frame", nil, bar, "LargeSideTabButtonTemplate")
	tab.petynk = true
	tab.tooltipText = tooltip
	tab.Icon:SetTexture(C_Item.GetItemIconByID(iconItemID) or 134400)
	tab.Icon:SetSize(24, 24)
	tab:SetCustomOnMouseUpHandler(function(_, button, upInside)
		if button == "LeftButton" and upInside ~= false then onClick() end
	end)
	tab:SetChecked(false)
	bar.Tabs[#bar.Tabs + 1] = tab
	PlaceSideTabs()
	-- other addons may add their side tabs a moment later
	C_Timer.After(0.3, PlaceSideTabs)
	AuctionHouseFrame:HookScript("OnShow", function() C_Timer.After(0.3, PlaceSideTabs) end)
	return tab
end

local LIB_TAB_ID = "WritFinder"
local function MakeAHTab()
	if tabPage or ahButton or not AuctionHouseFrame then return end
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if not lib then
		MakeAHButton()
		return
	end
	if lib:DoesIDExist(LIB_TAB_ID) then return end
	tabPage = CreateFrame("Frame", "WritFinderTabPage", AuctionHouseFrame)
	tabPage:SetAllPoints()
	tabPage:SetScript("OnShow", function()
		window:Hide()
		Dock(tabPage)
	end)
	lib:CreateTab(LIB_TAB_ID, tabPage, "Writs", "Writ Finder")
	-- no button in the bottom row: the side icon opens the page
	local bottom = lib:GetButton(LIB_TAB_ID)
	bottom:SetWidth(1)
	bottom:Hide()
	local side = MakeSideTab(264011, "Writ Finder", function() lib:SetSelected(LIB_TAB_ID) end) -- a Craftsman's Writ
	tabPage:HookScript("OnShow", function() side:SetChecked(true) end)
	tabPage:HookScript("OnHide", function() side:SetChecked(false) end)
end

ah:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == ADDON_NAME then
			WritFinderDB = WritFinderDB or {}
			WritFinderDB.rows = WritFinderDB.rows or {}
			WritFinderDB.hideTier = WritFinderDB.hideTier or {}
			WritFinderDB.repByItem = WritFinderDB.repByItem or {} -- writ item -> reputation seen at its turn-in
			WritFinderDB.repByTier = WritFinderDB.repByTier or {} -- tier -> reputation of the last writ of it turned in
			WritFinderDB.pouch = WritFinderDB.pouch or {} -- tier -> money of the last Coin Pouches opened
			WritFinderDB.turnedAt = nil -- (turn-in times: kept while writs were daily, not needed any more)
			WritFinderDB.pouchTier = WritFinderDB.pouchTier or {} -- pouch item ID -> tier of the writs that give it (true: several tiers)
			-- a writ's own reputation that is clearly not what its tier gives now (seen before a higher
			-- standing or Legacy talents): old, the tier's newer amount is used instead
			for _, data in ipairs(WritFinderDB.rows or {}) do
				local own, tierRep = data.item and WritFinderDB.repByItem[data.item], data.tier and WritFinderDB.repByTier[data.tier]
				if own and tierRep and math.abs(own - tierRep) > 2 then WritFinderDB.repByItem[data.item] = nil end
			end
			WritFinderDB.crates = WritFinderDB.crates or {} -- crate name -> { price, qty } of the last search
			WritFinderDB.mats = WritFinderDB.mats or {} -- material name -> { price (one), qty } of the last search
			WritFinderDB.ids = WritFinderDB.ids or {} -- writ item / material name -> item ID (for the searches in batches)
			WritFinderDB.travel = WritFinderDB.travel or {} -- the travel log (see TRAVEL LOG)
			for _, k in ipairs({ "flights", "nodes", "legs", "ports" }) do
				WritFinderDB.travel[k] = WritFinderDB.travel[k] or {}
			end
			WritFinderDB.crateFavor = WritFinderDB.crateFavor or {} -- crate name -> Favor seen at its turn-in
			WritFinderDB.crateCash = WritFinderDB.crateCash or {} -- crate name -> money seen at its turn-in
			WritFinderDB.history = WritFinderDB.history or {}
			WritFinderDB.bundlePick = WritFinderDB.bundlePick or {} -- crate name -> index of the bundle picked with a right click
			WritFinderDB.delivery = WritFinderDB.delivery or {} -- writ item -> { npc, zone } where it was turned in -- writ item -> { { t, writ, item }, ... } of the last searches
		end
	elseif event == "AUCTION_HOUSE_SHOW" then
		-- a moment later, so the tab comes after those of Auctionator
		C_Timer.After(0, MakeAHTab)
	elseif event == "AUCTION_HOUSE_CLOSED" then
		if scan then Finish("Stopped: the auction house was closed. The list shows what was found.") end
	elseif scan and scan.waiting then
		if event == "AUCTION_HOUSE_BROWSE_FAILURE" then
			-- the auction house refused the search (it is busy, e.g. right after a full scan):
			-- the same search again a little later, a few times; then it is skipped, and its items
			-- stay "not searched" (not "not on AH": nobody knows)
			scan.waiting = false
			local skipped = scan.batch or { scan.queue[scan.pos] }
			scan.batch = nil
			scan.fails = (scan.pos == scan.failPos) and (scan.fails or 0) + 1 or 1
			scan.failPos = scan.pos
			if scan.fails <= 4 then
				SetStatus(("The auction house is busy, trying again (%d)..."):format(scan.fails))
				local this = scan
				C_Timer.After(2 * scan.fails, function() if scan == this then NextQuery() end end)
				return
			end
			scan.pos = scan.pos + #skipped
			C_Timer.After(0.5, NextQuery)
		else
			-- the results come in parts: wait until all are here and nothing new came for a moment
			if not C_AuctionHouse.HasFullBrowseResults() then
				C_AuctionHouse.RequestMoreBrowseResults() -- more pages of results to come
			end
			scan.heard = (scan.heard or 0) + 1
			local heard, pos, this = scan.heard, scan.pos, scan
			C_Timer.After(0.6, function()
				if scan == this and scan.waiting and scan.pos == pos and scan.heard == heard
					and C_AuctionHouse.HasFullBrowseResults() then
					scan.waiting = false
					Collect(C_AuctionHouse.GetBrowseResults(), 0)
				end
			end)
		end
	end
end)

---------------------------------------------------------------------------
-- WHERE A WRIT IS DELIVERED: learned at your own turn-in, otherwise from Questie's database
-- (it knows the NPC that takes each writ quest, and where it stands)
---------------------------------------------------------------------------
local questiePlaces = {} -- writ item -> place, or false when Questie does not know it

local function QuestiePlace(writItem)
	if questiePlaces[writItem] ~= nil then return questiePlaces[writItem] or nil end
	local questID = WRIT_QUEST[writItem]
	if not (questID and QuestieLoader and QuestieLoader.ImportModule) then return nil end
	local okDB, db = pcall(QuestieLoader.ImportModule, QuestieLoader, "QuestieDB")
	if not (okDB and db and db.QueryQuestSingle and db.QueryNPCSingle) then return nil end
	local place = false
	local ok, finishedBy = pcall(db.QueryQuestSingle, questID, "finishedBy")
	if ok and type(finishedBy) == "table" then
		-- finishedBy = { NPC IDs, object IDs }: the first one
		local npcID = type(finishedBy[1]) == "table" and finishedBy[1][1]
		local objectID = type(finishedBy[2]) == "table" and finishedBy[2][1]
		local Query = npcID and db.QueryNPCSingle or db.QueryObjectSingle
		local id = npcID or objectID
		if id and Query then
			local okName, name = pcall(Query, id, "name")
			local okSpawns, spawns = pcall(Query, id, "spawns")
			if okName and name then
				place = { npc = name }
				-- spawns = { [area ID] = { { x, y }, ... } }: the first place it stands
				for areaID, list in pairs(okSpawns and type(spawns) == "table" and spawns or {}) do
					local xy = type(list) == "table" and list[1]
					if xy and xy[1] and xy[1] >= 0 then
						local info = C_Map and C_Map.GetAreaInfo and C_Map.GetAreaInfo(areaID)
						place.zone, place.x, place.y, place.areaID = info or "?", xy[1], xy[2], areaID
						break
					end
				end
			end
		end
	end
	questiePlaces[writItem] = place
	return place or nil
end

-- where the writ goes: your own turn-in first (it is what you saw), then Questie
local function DeliveryPlace(writItem)
	return WritFinderDB.delivery[writItem] or QuestiePlace(writItem)
end

-- the level each zone starts at; zones not here (cities, zones new in this game) are never left out
local ZONE_LEVEL = {
	["The Barrens"] = 10, ["Westfall"] = 10, ["Silverpine Forest"] = 10, ["Loch Modan"] = 10, ["Darkshore"] = 10,
	["Redridge Mountains"] = 15, ["Stonetalon Mountains"] = 15, ["Ashenvale"] = 18, ["Duskwood"] = 18,
	["Wetlands"] = 20, ["Hillsbrad Foothills"] = 20, ["Thousand Needles"] = 25,
	["Alterac Mountains"] = 30, ["Arathi Highlands"] = 30, ["Desolace"] = 30, ["Stranglethorn Vale"] = 30,
	["Badlands"] = 35, ["Dustwallow Marsh"] = 35, ["Swamp of Sorrows"] = 35,
	["Feralas"] = 40, ["The Hinterlands"] = 40, ["Tanaris"] = 40, ["Searing Gorge"] = 43,
	["Azshara"] = 45, ["Blasted Lands"] = 45, ["Felwood"] = 48, ["Un'Goro Crater"] = 48,
	["Burning Steppes"] = 50, ["Western Plaguelands"] = 51, ["Eastern Plaguelands"] = 53, ["Winterspring"] = 53,
	["Deadwind Pass"] = 55, ["Silithus"] = 55,
}

-- where the writ is turned in, for the search box: "zone npc" in small letters ("" when not known)
WritPlaceText = function(writItem)
	local place = DeliveryPlace(writItem)
	if not place then return "" end
	return ((place.zone or "") .. " " .. (place.npc or "")):lower()
end

-- the writ is turned in in a zone that starts 5 or more levels above you
WritTooHigh = function(writItem)
	local place = DeliveryPlace(writItem)
	local level = place and place.zone and ZONE_LEVEL[place.zone]
	return level ~= nil and level >= UnitLevel("player") + 5
end

---------------------------------------------------------------------------
-- THE ROUTE (/writs route): the writs you carry (in the bags or taken in the quest log), in the
-- order to deliver them. The places are turned into positions on the continent, the continent
-- you are on comes first, and on each continent the order is the nearest place next, then
-- improved by untangling crossed legs (2-opt). Distances are straight lines: flights, boats and
-- portals are not known. A waypoint shows the next place; a turn-in moves it to the one after.
---------------------------------------------------------------------------
local route -- { { item, questID, npc, zone, mapID, x, y, cont, wx, wy, done }, ... }

-- the map and position (0-1) of a place: your own turn-in when it knows the map, otherwise Questie's
local function RouteSpot(writItem)
	local own = WritFinderDB.delivery[writItem]
	if own and own.mapID and own.x then return own, own.mapID, own.x / 100, own.y / 100 end
	local q = QuestiePlace(writItem)
	if q and q.areaID and q.x then
		local okZ, zoneDB = pcall(QuestieLoader.ImportModule, QuestieLoader, "ZoneDB")
		local mapID = okZ and zoneDB and zoneDB.GetUiMapIdByAreaId and zoneDB:GetUiMapIdByAreaId(q.areaID)
		if mapID then return q, mapID, q.x / 100, q.y / 100 end
	end
	return own or q
end

-- a waypoint on the map at the place where the writ is delivered (your own turn-in, else Questie's)
SetWaypoint = function(writItem)
	local place, uiMapID, x, y = RouteSpot(writItem)
	if not (place and place.x) then
		print("Writ Finder: the place of " .. writItem .. " is not known (needs Questie, or deliver it once).")
		return
	end
	if uiMapID and UiMapPoint and C_Map.SetUserWaypoint and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(uiMapID)) then
		C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(uiMapID, x, y))
		if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
		print(("Writ Finder: waypoint set - %s, %s (%.1f, %.1f)"):format(place.npc or "?", place.zone or "?", place.x, place.y))
	else
		print(("Writ Finder: %s, %s (%.1f, %.1f) - the game does not take a waypoint on that map."):format(place.npc or "?", place.zone or "?", place.x, place.y))
	end
end

-- the continent and the position on it in yards
local function WorldPos(mapID, x, y)
	if not (C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
	local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
	if ok and cont and pos then return cont, pos.x, pos.y end
end

local function ContinentName(mapID)
	local info = mapID and C_Map.GetMapInfo(mapID)
	while info and info.mapType and info.mapType > Enum.UIMapType.Continent and info.parentMapID do
		info = C_Map.GetMapInfo(info.parentMapID)
	end
	return info and info.name or "?"
end

-- the continent a writ is delivered on, short: "Kal", "EK" (nil when the place is not known)
do
	local SHORT = { Kalimdor = "Kal", ["Eastern Kingdoms"] = "EK" }
	local cache = {}
	WritContinent = function(writItem)
		if cache[writItem] then return cache[writItem] end
		local _, mapID = RouteSpot(writItem)
		if not mapID then return nil end
		local name = ContinentName(mapID)
		if name == "?" then return nil end
		cache[writItem] = SHORT[name] or name:sub(1, 3)
		return cache[writItem]
	end
end

local function Dist(a, b)
	if not (a and b) then return 0 end
	return math.sqrt((a.wx - b.wx) ^ 2 + (a.wy - b.wy) ^ 2)
end

-- the order of the places of one continent: from start (or from the best first place when there
-- is no start) always to the nearest one, then reverse pieces of the path while that shortens it
local function OrderPlaces(points, start)
	local function Nearest(from, list)
		local path, left = {}, {}
		for i, p in ipairs(list) do left[i] = p end
		local at = from
		while #left > 0 do
			local best, bestD
			for i, p in ipairs(left) do
				local d = at and Dist(at, p) or 0
				if not bestD or d < bestD then best, bestD = i, d end
			end
			at = table.remove(left, best)
			path[#path + 1] = at
		end
		return path
	end
	local function Length(path)
		local sum = Dist(start, path[1])
		for i = 2, #path do sum = sum + Dist(path[i - 1], path[i]) end
		return sum
	end
	local path
	if start then
		path = Nearest(start, points)
	else
		for _, first in ipairs(points) do
			local rest = {}
			for _, p in ipairs(points) do if p ~= first then rest[#rest + 1] = p end end
			local try = Nearest(first, rest)
			table.insert(try, 1, first)
			if not path or Length(try) < Length(path) then path = try end
		end
	end
	local better = true
	while better do
		better = false
		for i = 1, #path - 1 do
			for j = i + 1, #path do
				local before = path[i - 1] or start
				local old = Dist(before, path[i]) + Dist(path[j], path[j + 1])
				local new = Dist(before, path[j]) + Dist(path[i], path[j + 1])
				if before == nil then old, new = Dist(path[j], path[j + 1]), Dist(path[i], path[j + 1]) end
				if new < old - 0.5 then
					for k = 0, math.floor((j - i) / 2) do path[i + k], path[j - k] = path[j - k], path[i + k] end
					better = true
				end
			end
		end
	end
	return path
end

-- the writs you carry: writ items in the bags and writ quests in the quest log
local function CarriedWrits()
	local found = {}
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local name = info and info.itemID and C_Item.GetItemNameByID(info.itemID)
			local item = WritItem(name)
			if item then found[item] = true end
		end
	end
	for item, questID in pairs(WRIT_QUEST) do
		if C_QuestLog.IsOnQuest and C_QuestLog.IsOnQuest(questID) then found[item] = true end
	end
	return found
end

local routeWindow, RefreshRoute

local function WaypointTo(step)
	if not (step and step.mapID and UiMapPoint and C_Map.SetUserWaypoint) then return end
	if C_Map.CanSetUserWaypointOnMap and not C_Map.CanSetUserWaypointOnMap(step.mapID) then return end
	C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(step.mapID, step.x, step.y))
	if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
end

local function NextStep()
	for _, s in ipairs(route or {}) do
		if not s.done and s.mapID then return s end
	end
end

-- the world map opened on the zone of a place
local function ShowOnMap(step)
	if not (step and step.mapID and WorldMapFrame) or InCombatLockdown() then return end
	if not WorldMapFrame:IsShown() then ShowUIPanel(WorldMapFrame) end
	WorldMapFrame:SetMapID(step.mapID)
end

-- TOMTOM ("With TomTom"): all places of the route as TomTom waypoints, its arrow to the next one.
-- They are not cleared when you get there (TomTom would then point to the closest one, not to the
-- next of the route): a turn-in removes its waypoint and turns the arrow to the next place.
local useTomTom -- the route goes to TomTom too (after "With TomTom", until /reload)
local function TomTomTitle(s) return ("Writ: %s - %s"):format(s.npc, s.item) end
local function TomTomArrow(step)
	if TomTom and step and step.tt then TomTom:SetCrazyArrow(step.tt, TomTom.profile.arrow.arrival, TomTomTitle(step)) end
end
local function TomTomClear()
	for _, s in ipairs(route or {}) do
		if s.tt and TomTom then TomTom:RemoveWaypoint(s.tt) end
		s.tt = nil
	end
end
local function TomTomRoute()
	if not (TomTom and TomTom.AddWaypoint) then return end
	TomTomClear()
	for _, s in ipairs(route or {}) do
		if s.mapID and not s.done then
			s.tt = TomTom:AddWaypoint(s.mapID, s.x, s.y, { title = TomTomTitle(s), from = "Writ Finder",
				persistent = false, crazy = false, cleardistance = 0, silent = true })
		end
	end
	TomTomArrow(NextStep())
end

-- makes the route from where you stand now
local function MakeRoute()
	TomTomClear()
	route = {}
	local byCont, unknown, done = {}, {}, {}
	for item in pairs(CarriedWrits()) do
		local questID = WRIT_QUEST[item]
		local place, mapID, x, y = RouteSpot(item)
		local s = { item = item, questID = questID, npc = place and place.npc or "?", zone = place and place.zone or "?",
			mapID = mapID, x = x, y = y }
		if questID and C_QuestLog.IsQuestFlaggedCompleted(questID) then
			done[#done + 1] = s
		elseif mapID then
			s.cont, s.wx, s.wy = WorldPos(mapID, x, y)
			if s.cont then
				byCont[s.cont] = byCont[s.cont] or {}
				table.insert(byCont[s.cont], s)
			else
				unknown[#unknown + 1] = s
			end
		else
			unknown[#unknown + 1] = s
		end
	end
	-- where you stand
	local me
	local myMap = C_Map.GetBestMapForUnit("player")
	local myPos = myMap and C_Map.GetPlayerMapPosition(myMap, "player")
	if myPos and not Secret(myPos.x) then
		local cont, wx, wy = WorldPos(myMap, myPos.x, myPos.y)
		if cont then me = { cont = cont, wx = wx, wy = wy } end
	end
	-- your continent first, then the others (most places first)
	local conts = {}
	for cont, list in pairs(byCont) do conts[#conts + 1] = { cont = cont, list = list } end
	table.sort(conts, function(a, b)
		if me and (a.cont == me.cont) ~= (b.cont == me.cont) then return a.cont == me.cont end
		return #a.list > #b.list
	end)
	for _, c in ipairs(conts) do
		local start = me and me.cont == c.cont and me or nil
		local path = OrderPlaces(c.list, start)
		route[#route + 1] = { header = ContinentName(path[1].mapID) }
		local prev = start
		for _, s in ipairs(path) do
			s.leg = prev and Dist(prev, s)
			route[#route + 1] = s
			prev = s
		end
	end
	if #unknown > 0 then
		route[#route + 1] = { header = "Place not known (needs Questie)" }
		for _, s in ipairs(unknown) do route[#route + 1] = s end
	end
	if #done > 0 then
		route[#route + 1] = { header = "Already done (cannot be turned in again)" }
		for _, s in ipairs(done) do s.done = true route[#route + 1] = s end
	end
	WaypointTo(NextStep())
	if useTomTom then TomTomRoute() end
end

-- the window
local ROUTE_ROW = 18
routeWindow = CreateFrame("Frame", "WritFinderRoute", UIParent, "BasicFrameTemplateWithInset")
routeWindow:SetSize(440, 120)
routeWindow:SetPoint("CENTER", 300, 0)
routeWindow:SetMovable(true)
routeWindow:EnableMouse(true)
routeWindow:RegisterForDrag("LeftButton")
routeWindow:SetScript("OnDragStart", routeWindow.StartMoving)
routeWindow:SetScript("OnDragStop", routeWindow.StopMovingOrSizing)
routeWindow:SetClampedToScreen(true)
routeWindow:Hide()
tinsert(UISpecialFrames, "WritFinderRoute") -- Esc closes it
routeWindow.title = routeWindow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
routeWindow.title:SetPoint("TOP", 0, -5)
routeWindow.title:SetText("Writ Finder - Route")
local routeAgain = CreateFrame("Button", nil, routeWindow, "UIPanelButtonTemplate")
routeAgain:SetSize(150, 22)
routeAgain:SetPoint("BOTTOMRIGHT", -10, 8)
routeAgain:SetText("From here again")
routeAgain:SetScript("OnClick", function() MakeRoute() RefreshRoute() end)
ButtonTip(routeAgain, "From here again", "Makes the route again from where you stand now, with the writs you carry now.")
local routeTomTom = CreateFrame("Button", nil, routeWindow, "UIPanelButtonTemplate")
routeTomTom:SetSize(110, 22)
routeTomTom:SetPoint("RIGHT", routeAgain, "LEFT", -4, 0)
routeTomTom:SetText("With TomTom")
routeTomTom:SetScript("OnClick", function()
	useTomTom = true
	TomTomRoute()
	print("Writ Finder: the route is in TomTom, its arrow points to the next place.")
end)
ButtonTip(routeTomTom, "With TomTom", "Puts all places of the route into TomTom (on the map and the minimap) and turns its arrow to the next one. After a turn-in its waypoint goes away and the arrow turns to the next place.")
routeWindow:HookScript("OnShow", function() routeTomTom:SetShown(TomTom and TomTom.AddWaypoint and true or false) end)
local routeTotal = routeWindow:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
routeTotal:SetPoint("BOTTOMLEFT", 14, 14)

local routeRows = {}
RefreshRoute = function()
	local next = NextStep()
	local total, n = 0, 0
	for i, s in ipairs(route) do
		local row = routeRows[i]
		if not row then
			row = CreateFrame("Button", nil, routeWindow)
			row:SetHeight(ROUTE_ROW)
			row:SetPoint("TOPLEFT", 14, -30 - (i - 1) * ROUTE_ROW)
			row:SetPoint("RIGHT", -14, 0)
			row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
			row.text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			row.text:SetPoint("LEFT")
			row.text:SetPoint("RIGHT", -60, 0)
			row.text:SetJustifyH("LEFT")
			row.text:SetWordWrap(false)
			row.leg = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
			row.leg:SetPoint("RIGHT")
			row:SetScript("OnClick", function(self)
				if self.step and self.step.mapID then
					WaypointTo(self.step)
					TomTomArrow(self.step)
					ShowOnMap(self.step)
					print(("Writ Finder: waypoint set - %s, %s"):format(self.step.npc, self.step.zone))
				end
			end)
			row:SetScript("OnEnter", function(self)
				if not self.step then return end
				GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
				GameTooltip:AddLine(self.step.item)
				GameTooltip:AddLine(("%s, %s"):format(self.step.npc, self.step.zone), 1, 1, 1)
				if self.step.mapID then GameTooltip:AddLine("Click: waypoint to this place.", 0.6, 0.6, 0.6) end
				GameTooltip:Show()
			end)
			row:SetScript("OnLeave", function() GameTooltip:Hide() end)
			routeRows[i] = row
		end
		row:Show()
		if s.header then
			row.step = nil
			row:EnableMouse(false)
			row.text:SetText("|cffffd100" .. s.header .. "|r")
			row.leg:SetText("")
		else
			row.step = s
			row:EnableMouse(true)
			local mark, color = "   ", "|cffffffff"
			if s.done then
				mark, color = "|cff20ff20+|r ", "|cff808080"
			elseif s == next then
				mark, color = "|cffffd100>|r ", "|cffffff00"
			end
			if not s.done and s.cont then n = n + 1 end
			row.text:SetText(("%s%s%s|r  |cff808080%s - %s|r"):format(mark, color, s.zone, s.npc, s.item))
			row.leg:SetText(s.leg and ("%d yd"):format(s.leg) or "")
			if s.leg and not s.done then total = total + s.leg end
		end
	end
	for i = #route + 1, #routeRows do routeRows[i]:Hide() end
	routeWindow:SetHeight(30 + #route * ROUTE_ROW + 40)
	if #route == 0 then
		routeTotal:SetText("No writs in the bags or in the quest log.")
	else
		routeTotal:SetText(("%d to deliver, %d yd in straight lines"):format(n, total))
	end
end

-- a writ delivered: it is done, the waypoint goes to the next one
local routeWatch = CreateFrame("Frame")
routeWatch:RegisterEvent("QUEST_TURNED_IN")
routeWatch:SetScript("OnEvent", function(_, _, questID)
	if not route then return end
	for _, s in ipairs(route) do
		if s.questID == questID and not s.done then
			s.done = true
			if s.tt and TomTom then TomTom:RemoveWaypoint(s.tt) end
			s.tt = nil
			local nextStep = NextStep()
			WaypointTo(nextStep)
			TomTomArrow(nextStep)
			if nextStep then
				print(("Writ Finder: next - %s, %s (%s)"):format(nextStep.zone, nextStep.npc, nextStep.item))
			else
				print("Writ Finder: all writs of the route delivered.")
			end
			if routeWindow:IsShown() then RefreshRoute() end
			return
		end
	end
end)

local function OpenRoute()
	MakeRoute()
	RefreshRoute()
	routeWindow:Show()
	ShowOnMap(NextStep())
end

---------------------------------------------------------------------------
-- TRAVEL LOG, measured in the background for a better route later (nothing to click):
--   * flights: from, to and how many seconds (from picking the destination to the landing)
--   * flight masters: where they stand and which ones you know (read when the flight map opens)
--   * ways on the ground between the points of a journey (a landing, a writ turn-in, taking a
--     flight, a portal or the hearthstone): seconds and the straight distance in yards
--   * portals and the hearthstone: how long from the cast to the arrival
-- /writs travel shows what is measured.
---------------------------------------------------------------------------
local ShowTravel
do -- (a block: the file has as many local names as Lua allows)
local LEG_MAX = 20 * 60 -- a way on the ground longer than this is not travel (you did something else)
local LEGS_KEPT = 300
local here -- the last point of the journey: { label, at (GetTime), cont, wx, wy }
local taxiFrom -- the flight master you stand at (from the flight map)
local flight -- the flight on the way: { from, to, at }
local port -- a portal or the hearthstone on the way: { label, at }

local writOfQuest = {}
for item, questID in pairs(WRIT_QUEST) do writOfQuest[questID] = item end

local function PlayerWorld()
	local mapID = C_Map.GetBestMapForUnit("player")
	local pos = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
	if pos and not Secret(pos.x) then return WorldPos(mapID, pos.x, pos.y) end
end

-- a new start of the journey, without a way on the ground to it (after a flight or a portal)
local function StartAt(label)
	local cont, wx, wy = PlayerWorld()
	here = { label = label, at = GetTime(), cont = cont, wx = wx, wy = wy }
end

-- you got to a point of the journey: the way on the ground from the last point is kept
local function Reached(label)
	local T = WritFinderDB and WritFinderDB.travel
	if not T then return end
	local now = GetTime()
	local cont, wx, wy = PlayerWorld()
	if here and here.label ~= label and now - here.at <= LEG_MAX then
		local leg = { from = here.label, to = label, s = math.floor(now - here.at + 0.5), t = time() }
		if cont and here.cont == cont then
			leg.yd = math.floor(math.sqrt((wx - here.wx) ^ 2 + (wy - here.wy) ^ 2) + 0.5)
		end
		table.insert(T.legs, leg)
		while #T.legs > LEGS_KEPT do table.remove(T.legs, 1) end
	end
	here = { label = label, at = now, cont = cont, wx = wx, wy = wy }
end

-- a time measured again: the number of times and the sum (the average is sum / n)
local function AddTime(list, key, seconds)
	local e = list[key] or { n = 0, sum = 0 }
	list[key] = e
	e.n, e.sum, e.last = e.n + 1, e.sum + seconds, seconds
end

-- the landing: watched every half second while flying (no event for it comes on Forever)
local function Landed()
	local T = WritFinderDB and WritFinderDB.travel
	if not (T and flight) then return end
	local seconds = math.floor(GetTime() - flight.at + 0.5)
	if flight.from and seconds > 5 then AddTime(T.flights, flight.from .. " > " .. flight.to, seconds) end
	taxiFrom = flight.to
	StartAt("FP:" .. flight.to)
	flight = nil
end

if TakeTaxiNode then
	hooksecurefunc("TakeTaxiNode", function(slot)
		local to = TaxiNodeName and TaxiNodeName(slot)
		if not to then return end
		if taxiFrom then Reached("FP:" .. taxiFrom) end
		local f = { from = taxiFrom, to = to, at = GetTime() }
		flight = f
		local ticker
		ticker = C_Timer.NewTicker(0.5, function()
			if flight ~= f then ticker:Cancel(); return end -- another flight, a portal or a reload
			if UnitOnTaxi("player") then f.flying = true
			elseif f.flying then ticker:Cancel(); Landed()
			elseif GetTime() - f.at > 15 then ticker:Cancel(); flight = nil end -- did not take off
		end)
	end)
end

local travelWatch = CreateFrame("Frame")
travelWatch:RegisterEvent("TAXIMAP_OPENED")
travelWatch:RegisterEvent("QUEST_TURNED_IN")
travelWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
travelWatch:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
travelWatch:SetScript("OnEvent", function(_, event, a1, a2, a3)
	local T = WritFinderDB and WritFinderDB.travel
	if not T then return end
	if event == "TAXIMAP_OPENED" then
		-- where you stand, the old way (works also when the map below does not)
		for i = 1, (NumTaxiNodes and NumTaxiNodes() or 0) do
			if TaxiNodeGetType(i) == "CURRENT" then taxiFrom = TaxiNodeName(i) end
		end
		local mapID = GetTaxiMapID and GetTaxiMapID()
		local ok, nodes = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
		if not (ok and type(nodes) == "table") then return end
		for _, n in ipairs(nodes) do
			if n.name and n.position then
				local cont, wx, wy = WorldPos(mapID, n.position.x, n.position.y)
				T.nodes[n.name] = { cont = cont, wx = wx, wy = wy,
					known = n.state ~= Enum.FlightPathState.Unreachable }
				if n.state == Enum.FlightPathState.Current then taxiFrom = n.name end
			end
		end
	elseif event == "QUEST_TURNED_IN" then
		local item = writOfQuest[a1]
		if item then Reached("writ:" .. item) end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		local spellID = a3
		local name = spellID and C_Spell.GetSpellName(spellID)
		if not name or Secret(name) then return end
		if spellID == 8690 or name:match("^Teleport") or name:match("^Portal") then -- 8690 = Hearthstone
			local label = name
			if spellID == 8690 then label = "Hearthstone (" .. (GetBindLocation() or "?") .. ")" end
			Reached("cast:" .. label)
			port = { label = label, at = GetTime() }
			taxiFrom = nil
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		if port and GetTime() - port.at < 120 then
			AddTime(T.ports, port.label, math.floor(GetTime() - port.at + 0.5))
			local label = "arrive:" .. port.label
			C_Timer.After(1, function() StartAt(label) end) -- the position is known a moment after the loading screen
		end
		port = nil
		if not a1 and not a2 then return end -- a login or /reload: the journey starts again
		here, taxiFrom, flight = nil, nil, nil
	end
end)

ShowTravel = function()
	local T = WritFinderDB.travel
	local nNodes, nKnown, nFlights = 0, 0, 0
	for _, n in pairs(T.nodes) do
		nNodes = nNodes + 1
		if n.known then nKnown = nKnown + 1 end
	end
	for _ in pairs(T.flights) do nFlights = nFlights + 1 end
	print(("Writ Finder travel log: %d flight masters (%d known), %d flights, %d ways on the ground."):format(nNodes, nKnown, nFlights, #T.legs))
	for key, e in pairs(T.flights) do
		print(("  flight %s: %d s (%dx)"):format(key, e.sum / e.n, e.n))
	end
	for key, e in pairs(T.ports) do
		print(("  %s: %d s to the arrival (%dx)"):format(key, e.sum / e.n, e.n))
	end
	for i = math.max(1, #T.legs - 9), #T.legs do
		local l = T.legs[i]
		print(("  ground %s -> %s: %d s%s"):format(l.from, l.to, l.s, l.yd and (", " .. l.yd .. " yd") or ""))
	end
end
end -- of the TRAVEL LOG block

---------------------------------------------------------------------------
-- TOOLTIPS: on a writ what it asks for and gives; on an item a writ asks for, which writ; on a
-- crate its bundles; on a material, which crates take it (so you do not sell it by mistake)
---------------------------------------------------------------------------
local TIP = "|cffffd100Writ Finder|r"
local writOfItem, cratesOfMat = {}, {} -- item name (lower case) -> writ item; material -> { { crate, count } }
for writItem in pairs(WRIT_QUEST) do writOfItem[ItemName(writItem):lower()] = writItem end
for _, c in ipairs(CRATES) do
	for _, b in ipairs(c.bundles) do
		cratesOfMat[b[2]] = cratesOfMat[b[2]] or {}
		table.insert(cratesOfMat[b[2]], { c, b[1] })
	end
end

local function RowOf(writItem)
	for _, data in ipairs(WritFinderDB.rows) do
		if data.item == writItem then return data end
	end
end

local function HaveText(n)
	return n > 0 and ("  |cff20ff20(you have %d)|r"):format(n) or ""
end

local function AddWritLines(tooltip, writItem)
	local data = RowOf(writItem) or { item = writItem }
	tooltip:AddLine(" ")
	tooltip:AddLine(TIP)
	local count = NEED_COUNT[writItem] or 1
	tooltip:AddDoubleLine(("%dx %s%s"):format(count, ItemName(writItem), HaveText(Count(data.itemID))),
		data.itemPrice and Money(data.itemPrice) or "", 0.2, 1, 0.2, 1, 1, 1)
	if Total(data) then
		tooltip:AddDoubleLine("Writ + item", Money(Total(data)), 0.8, 0.8, 0.8, 1, 1, 1)
	end
	local rep = RepOf(data)
	if rep then
		tooltip:AddDoubleLine(("%d reputation"):format(rep), PerRep(data) and (Money(PerRep(data)) .. " / 100 rep") or "", 1, 1, 1, 1, 1, 1)
	end
	if Done(data) then
		tooltip:AddLine("|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t Already turned in (only once per character)", 0.2, 1, 0.2)
	end
	local d = DeliveryPlace(writItem)
	if d then
		tooltip:AddDoubleLine("Delivered to", d.npc .. (d.zone and (" · " .. d.zone) or ""), 0.8, 0.8, 0.8, 1, 1, 1)
		if d.x then tooltip:AddDoubleLine(" ", ("(%.1f, %.1f)"):format(d.x, d.y), 1, 1, 1, 0.8, 0.8, 0.8) end
	end
end

local function AddCrateLines(tooltip, c)
	tooltip:AddLine(" ")
	tooltip:AddLine(TIP .. " · one bundle fills the crate")
	UpdateOwned()
	local _, bestI = ChosenBundle(c)
	for i, b in ipairs(c.bundles) do
		local p = BundlePrice(b)
		local shade = i == bestI and 1 or 0.7
		tooltip:AddDoubleLine(("%d %s%s"):format(b[1], b[2], HaveText(ownedMats[b[2]] or 0)),
			p == 0 and "|cff20ff20All Owned|r" or p and Money(p) or "", shade, shade, shade, 1, 1, 1)
	end
	local favor = CrateFavor(c)
	tooltip:AddDoubleLine(("%d Merchant's Favor"):format(favor), PerFavor(c) and (Cost(PerFavor(c)) .. " / Favor") or "", 1, 1, 1, 1, 1, 1)
end

local function AddUsedBy(tooltip, name)
	local writItem = writOfItem[name:lower()]
	local crates = cratesOfMat[name]
	if not (writItem or crates) then return end
	tooltip:AddLine(" ")
	tooltip:AddLine(TIP .. " · wanted for")
	if writItem then
		local data = RowOf(writItem) or { item = writItem }
		local rep = RepOf(data)
		tooltip:AddDoubleLine(WRIT_PREFIX .. writItem, rep and (rep .. " rep") or "", 0.25, 0.75, 1, 1, 1, 1)
	end
	for _, entry in ipairs(crates or {}) do
		local c = entry[1]
		local r, g, b = 1, 1, 1
		if c.quality == 2 then r, g, b = 0.12, 1, 0 end
		tooltip:AddDoubleLine(("%s (%d)"):format(CRATE_PREFIX .. c.name, entry[2]), CrateFavor(c) .. " Favor", r, g, b, 1, 1, 1)
	end
end

local function OnItemTooltip(tooltip, itemID)
	if not (WritFinderDB and itemID) or Secret(itemID) then return end
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if not name or Secret(name) then return end
	if name:sub(1, #WRIT_PREFIX) == WRIT_PREFIX then
		AddWritLines(tooltip, name:sub(#WRIT_PREFIX + 1))
	elseif name:sub(1, #CRATE_PREFIX) == CRATE_PREFIX and crateByName[name:sub(#CRATE_PREFIX + 1)] then
		AddCrateLines(tooltip, crateByName[name:sub(#CRATE_PREFIX + 1)])
	else
		AddUsedBy(tooltip, name)
	end
end

if TooltipDataProcessor and Enum.TooltipDataType then
	TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip, data)
		if tooltip == GameTooltip or tooltip == ItemRefTooltip then OnItemTooltip(tooltip, data and data.id) end
	end)
end

SLASH_WRITFINDER1 = "/writs"
SLASH_WRITFINDER2 = "/writfinder"
SlashCmdList.WRITFINDER = function(msg)
	if (msg or ""):match("^%s*route") then
		OpenRoute()
		return
	end
	if (msg or ""):match("^%s*travel") then
		ShowTravel()
		return
	end
	-- at the auction house: its Writs tab; elsewhere: the window
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if tabPage and ahOpen() and lib then
		lib:SetSelected(LIB_TAB_ID)
		return
	end
	window:SetShown(not window:IsShown())
end

---------------------------------------------------------------------------
-- NEW VERSION NOTICE (the same in all of these addons). Every copy of this addon in your guild and
-- in your group (party, raid) tells its version in a hidden addon message (players do not see
-- these). Who hears a newer one than its own gets ONE line in the chat. Who has a newer one and hears an older one tells its
-- version back, so the news reaches also those who log in later. Nothing is downloaded or run:
-- the message is read only as a version number, and the line in the chat is our own text.
-- The version is "## Version" in the .toc: raise it with every release.
---------------------------------------------------------------------------
do
	local ADDON_NAME, TITLE = "WritFinder", "Writ Finder"
	local PREFIX = "WritFinder"  -- addon message prefix (at most 16 characters)
	local REPO_URL = "https://github.com/kopfik/petynkaddons-forever"
	local MY_VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "0"
	local toldNewer          -- the newer version was already told in this session
	local lastSameHeard = {} -- channel -> when someone there last told the same version as ours (then we need not tell it)
	local replyQueued = {}   -- channel -> we are about to tell our version back there

	-- "1.10" -> { 1, 10 }; nil when it is not a version number
	local function ParseVersion(v)
		if type(v) ~= "string" or Secret(v) or #v > 15 or not v:match("^%d+[%.%d]*$") then return nil end
		local parts = {}
		for n in v:gmatch("%d+") do parts[#parts + 1] = tonumber(n) end
		return parts
	end

	-- -1 = a older than b, 0 = the same, 1 = newer
	local function CompareVersions(a, b)
		for i = 1, math.max(#a, #b) do
			local x, y = a[i] or 0, b[i] or 0
			if x ~= y then return x > y and 1 or -1 end
		end
		return 0
	end

	-- the group you are in: an instance group (dungeon finder, battleground), a raid or a party
	local function GroupChannel()
		if IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
		if IsInRaid() then return "RAID" end
		if IsInGroup() then return "PARTY" end
	end

	local CHANNELS = { GUILD = true, PARTY = true, RAID = true, INSTANCE_CHAT = true } -- where we tell our version
	local lastSent = {} -- channel -> when we last told our version there (at most once a minute)
	local function SendVersion(channel)
		if not CHANNELS[channel] or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
		if lastSent[channel] and GetTime() - lastSent[channel] < 60 then return end
		lastSent[channel] = GetTime()
		pcall(C_ChatInfo.SendAddonMessage, PREFIX, "v:" .. MY_VERSION, channel)
	end

	local function OnVersionMessage(text, channel)
		if type(text) ~= "string" or Secret(text) or Secret(channel) then return end
		local theirs, mine = ParseVersion(text:match("^v:(.+)$")), ParseVersion(MY_VERSION)
		if not theirs or not mine then return end
		local cmp = CompareVersions(theirs, mine)
		if cmp > 0 and not toldNewer then
			toldNewer = true
			print(TITLE .. ": a newer version " .. table.concat(theirs, ".") .. " is out (you have " .. MY_VERSION
				.. "). Download it from " .. REPO_URL)
		elseif cmp == 0 then
			lastSameHeard[channel] = GetTime()
		elseif cmp < 0 and CHANNELS[channel] and not replyQueued[channel] and GetTime() - (lastSameHeard[channel] or 0) > 60 then
			-- they have an older one: tell ours back, after a random moment, and only when nobody
			-- else with our version has told it meanwhile (so ten players do not all answer at once)
			replyQueued[channel] = true
			local asked = GetTime()
			C_Timer.After(2 + math.random() * 8, function()
				replyQueued[channel] = nil
				if (lastSameHeard[channel] or 0) < asked then SendVersion(channel) end
			end)
		end
	end

	local versionWatch = CreateFrame("Frame")
	if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
		C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
		versionWatch:RegisterEvent("CHAT_MSG_ADDON")
		versionWatch:RegisterEvent("PLAYER_ENTERING_WORLD")
		versionWatch:RegisterEvent("GROUP_JOINED")
	end
	versionWatch:SetScript("OnEvent", function(self, event, prefix, text, channel)
		if event == "PLAYER_ENTERING_WORLD" then
			-- once after login, when the guild is known
			self:UnregisterEvent("PLAYER_ENTERING_WORLD")
			C_Timer.After(15, function() if IsInGuild() then SendVersion("GUILD") end end)
		elseif event == "GROUP_JOINED" then
			-- joined a party or a raid: tell those in it, a moment later (when the group is known)
			C_Timer.After(5, function() SendVersion(GroupChannel()) end)
		elseif not Secret(prefix) and prefix == PREFIX then
			OnVersionMessage(text, channel)
		end
	end)
end
