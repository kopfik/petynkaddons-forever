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
-- reputation of a writ, until one of that tier is turned in and its real reputation is seen
local DEFAULT_TIER_REP = { Journeyman = 75, Expert = 125, Artisan = 200 } -- seen in the game, 2026-12-05
-- writs that ask for more than one of their item (all 149 writ quests checked on wowhead, 2026-12-05)
local NEED_COUNT = { ["Crafted Solid Shot"] = 200 }
-- writs whose name is not exactly the name of the item they ask for (wowhead, 2026-12-05)
local ITEM_NAME = {
	["Elixir of Ogre's Strength"] = "Elixir of Ogre Strength",
	["Gyromatic Micro-Adjuster"] = "Gyromatic Micro-Adjustor",
	["Potion of Demonslaying"] = "Potion of Demon Slaying",
}
local function ItemName(writItem) return ITEM_NAME[writItem] or writItem end

-- the quest of each writ (wowhead, 2026-12-05): a writ can be turned in once a day, and the game
-- tells whether its quest was done today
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

local function DoneToday(data)
	local questID = WRIT_QUEST[data.item]
	return questID and C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted
		and C_QuestLog.IsQuestFlaggedCompleted(questID) or false
end

-- on restricted maps the game hides some values from addons ("secret" values)
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function Money(copper)
	if not copper then return "|cff808080-|r" end
	return GetMoneyString(copper, true) -- GetCoinTextureString does not exist in Forever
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
-- One search for "Craftsman's Writ", then one search for the item of each writ, one after
-- another (the auction house lets addons search only now and then).
---------------------------------------------------------------------------
local scan -- the running search: { queue = {...}, pos, writs = {name -> row}, waiting, sentAt }
local RefreshList, SetStatus -- defined with the window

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

-- the answer to the current search came: take what we need from it
local function Collect(results, tries)
	local step = scan and scan.queue[scan.pos]
	if not step then return end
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

	if step.kind == "writs" then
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
				if not row.writPrice or r.minPrice < row.writPrice then row.writPrice = r.minPrice end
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
		local row = step.row
		local count = NEED_COUNT[row.item] or 1 -- the price of all the writ asks for
		row.itemPrice, row.itemQty, row.itemID, row.itemCount = nil, 0, nil, count
		for _, r in ipairs(results) do
			local name = KeyName(r.itemKey)
			-- the search finds also longer names ("Elixir of Agility" in "Elixir of Greater Agility"): only the same name counts
			if name and name:lower() == step.text:lower() then
				if not row.itemPrice or r.minPrice * count < row.itemPrice then
					row.itemPrice, row.itemID = r.minPrice * count, r.itemKey.itemID
				end
				row.itemQty = row.itemQty + (r.totalQuantity or 0)
			end
		end
		row.checked = true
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
	if step.kind == "writs" then
		SetStatus("Searching for writs...")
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
	-- not all of the answer came in time: take what is there (only the same names count, so
	-- results of an earlier search do no harm) and go on with the next one
	local pos = scan.pos
	C_Timer.After(QUERY_TIMEOUT, function()
		if scan and scan.waiting and scan.pos == pos then
			scan.waiting = false
			Collect(C_AuctionHouse.GetBrowseResults(), 0)
		end
	end)
end

local function StartScan()
	if scan then return end
	if not ahOpen() then
		SetStatus("Open the auction house first.")
		return
	end
	scan = { queue = { { kind = "writs", text = WRIT_SEARCH } }, pos = 1, writs = {} }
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
	if WritFinderDB.repByItem[data.item] then return WritFinderDB.repByItem[data.item], false end
	local tierRep = data.tier and (WritFinderDB.repByTier[data.tier] or DEFAULT_TIER_REP[data.tier])
	if tierRep then return tierRep, true end
end

-- "Reputation with %s increased by %d." -> a pattern that finds the faction and the number
local REP_PATTERN = (FACTION_STANDING_INCREASED or "Reputation with %s increased by %d.")
	:gsub("[%(%)%.%+%-%*%?%[%]%^%$]", "%%%0"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")

local turnedIn, gained -- { item, at } of the last writ turned in; { amount, at } of the last reputation line
local function Learn()
	if not (turnedIn and gained) or math.abs(turnedIn.at - gained.at) > 3 then return end
	local item, amount = turnedIn.item, gained.amount
	turnedIn, gained = nil, nil
	WritFinderDB.repByItem[item] = amount
	for _, data in ipairs(WritFinderDB.rows) do
		if data.item == item and data.tier then WritFinderDB.repByTier[data.tier] = amount end
	end
	RefreshList()
end

local function WritItem(title)
	if type(title) == "string" and not Secret(title) and title:sub(1, #WRIT_PREFIX) == WRIT_PREFIX then
		return title:sub(#WRIT_PREFIX + 1)
	end
end

local questWatch = CreateFrame("Frame")
questWatch:RegisterEvent("QUEST_TURNED_IN")
questWatch:RegisterEvent("CHAT_MSG_COMBAT_FACTION_CHANGE")
questWatch:SetScript("OnEvent", function(self, event, arg1)
	if event == "QUEST_TURNED_IN" then
		local title = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(arg1)
		if not title and GetTitleText then title = GetTitleText() end -- the quest window that is still open
		local item = WritItem(title)
		if item then
			turnedIn = { item = item, at = GetTime() }
			Learn()
			C_Timer.After(1, RefreshList) -- the writ is now done today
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

local function Days(left, perDay)
	if not left or not perDay or perDay <= 0 then return nil end
	return math.ceil(left / perDay)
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
	if scan then StopScan() else StartScan() end
end)
ButtonTip(scanButton, "Search", "Searches the auction house for all Craftsman's Writs, then for the item of each writ. Takes about a second per writ. Click again to stop.")

-- where you stand with the faction (bottom left, right of the auction house's money line)
local standingText = panel:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
standingText:SetPoint("BOTTOMLEFT", 200, 12)
standingText:SetJustifyH("LEFT")

local status = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
status:SetPoint("RIGHT", scanButton, "LEFT", -10, 0)
status:SetWidth(200)
status:SetJustifyH("RIGHT")
status:SetWordWrap(false)

-- tier filter: one tick per tier
local tierBoxes = {}
local tierX = 80 -- right of the portrait of the auction house window
for _, tier in ipairs({ "Journeyman", "Expert", "Artisan" }) do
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
	tierX = tierX + 110
end

-- text filter: only the lines whose item name or tier contains the text
local search = CreateFrame("EditBox", "WritFinderSearch", panel, "SearchBoxTemplate")
search:SetSize(180, 20)
search:SetPoint("TOPRIGHT", -40, -32)
search:SetAutoFocus(false)
search:HookScript("OnTextChanged", function() RefreshList() end)

local COL_TIER, COL_NAME, COL_WRIT, COL_ITEM, COL_TOTAL, COL_PER, COL_DAY = 4, 124, 306, 396, 486, 576, 668

-- the column headers; a click sorts the list by that column, a second click the other way round
local headers = {}
local function Header(x, width, key, text, tip, right)
	local h = CreateFrame("Button", nil, panel)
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
		if WritFinderDB.sortBy == key then
			WritFinderDB.sortDesc = not WritFinderDB.sortDesc or nil
		else
			WritFinderDB.sortBy, WritFinderDB.sortDesc = key, nil
		end
		RefreshList()
	end)
	ButtonTip(h, text, tip .. "\n\nClick: sort by this column, click again: the other way round.")
	h.key, h.right, h.width = key, right, width
	headers[#headers + 1] = h
end
Header(COL_TIER, 110, "tier", "tier (rep)", "The writ's tier, and the reputation it gives. Grey: not seen yet for this writ, only for another writ of its tier.")
Header(COL_NAME, 190, "name", "writ for", "The item the writ asks for. Click a name in the list: search the auction house for it, which finds the writ too.")
Header(COL_WRIT, 88, "writ", "writ", "The cheapest writ on the auction house.", true)
Header(COL_ITEM, 88, "item", "item", "The cheapest of the item the writ asks for.", true)
Header(COL_TOTAL, 88, "total", "together", "Writ and item together: what one turn-in costs.", true)
Header(COL_DAY, 60, "day", "a day", "Each writ can be turned in once a day. This column adds up the writs from the top of the list down to this line: the reputation you get in one day when you do all of them. Writs turned in today are grey with 'done' and do not count. The mouse over a number shows what they cost together and how many days that takes to Exalted.", true)
Header(COL_PER, 88, "per", "per 100 rep", "What 100 reputation costs with this writ: together / reputation x 100. A dearer writ that gives more reputation can be cheaper here.", true)

local scroll = CreateFrame("ScrollFrame", "WritFinderScroll", panel, "UIPanelScrollFrameTemplate")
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
	cell:SetSize(88, ROW - 2)
	cell:SetPoint("LEFT", x, 0)
	cell.text = cell:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	cell.text:SetAllPoints()
	cell.text:SetJustifyH("RIGHT")
	cell:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	cell:SetScript("OnClick", function()
		local data = row.data
		if not data then return end
		SearchInAH(which == "writ" and (WRIT_PREFIX .. data.item) or ItemName(data.item))
	end)
	cell:SetScript("OnEnter", function(self)
		local data = row.data
		if not data then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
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
		else
			GameTooltip:AddLine(data.item .. ": price of 100 reputation")
			GameTooltip:AddLine(rep and ("%d reputation per writ"):format(rep) or "Reputation of this tier not known yet.", 1, 1, 1)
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

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(730, ROW)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	-- a lighter band behind the line, with a thin gap to the next one
	row.bg = row:CreateTexture(nil, "BACKGROUND")
	row.bg:SetPoint("TOPLEFT", 0, -1)
	row.bg:SetPoint("BOTTOMRIGHT", 0, 1)
	row.bg:SetColorTexture(1, 1, 1, 0.06)

	row.tier = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	row.tier:SetPoint("LEFT", COL_TIER, 0)
	row.tier:SetWidth(116)
	row.tier:SetJustifyH("LEFT")

	-- the writ's name; the mouse over it shows the writ's tooltip
	row.name = CreateFrame("Button", nil, row)
	row.name:SetSize(178, ROW - 2)
	row.name:SetPoint("LEFT", COL_NAME, 0)
	row.name.text = row.name:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name.text:SetAllPoints()
	row.name.text:SetJustifyH("LEFT")
	row.name.text:SetWordWrap(false)
	row.name:SetScript("OnEnter", function(self)
		if not row.data then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(row.data.writID)
		GameTooltip:Show()
	end)
	row.name:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	-- the item's name finds both the item and its writ ("Craftsman's Writ: <item>")
	row.name:SetScript("OnClick", function()
		if row.data then SearchInAH(ItemName(row.data.item)) end
	end)

	row.writ = PriceCell(row, COL_WRIT, "writ")
	row.item = PriceCell(row, COL_ITEM, "item")

	row.total = PriceCell(row, COL_TOTAL, "total")
	row.per = PriceCell(row, COL_PER, "per")

	-- reputation a day when doing all writs from the top down to this line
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
		GameTooltip:AddDoubleLine("Writs a day", c.n, 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Reputation a day", c.rep, 0.8, 0.8, 0.8, 1, 1, 1)
		GameTooltip:AddDoubleLine("Cost a day", Money(c.cost), 0.8, 0.8, 0.8, 1, 1, 1)
		local st = Standing()
		if st and st.left then
			GameTooltip:AddLine(" ")
			GameTooltip:AddLine(("%s: %s"):format(st.name, st.label))
			if st.nextLeft and st.nextLeft > 0 and st.nextLabel ~= "" then
				GameTooltip:AddDoubleLine(("To %s: %d rep"):format(st.nextLabel, st.nextLeft),
					("%d days, %s"):format(Days(st.nextLeft, c.rep), Money(Days(st.nextLeft, c.rep) * c.cost)), 0.8, 0.8, 0.8, 1, 1, 1)
			end
			GameTooltip:AddDoubleLine(("To Exalted: %d rep"):format(st.left),
				("%d days, %s"):format(Days(st.left, c.rep), Money(Days(st.left, c.rep) * c.cost)), 0.8, 0.8, 0.8, 1, 1, 1)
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
local function PerRep(data)
	local total, rep = Total(data), RepOf(data)
	if total and rep and rep > 0 then return math.floor(total * 100 / rep + 0.5) end
end

RefreshList = function()
	if not panel:IsVisible() or not WritFinderDB then return end
	scanButton:SetText(scan and "Stop" or "Search")
	for tier, box in pairs(tierBoxes) do box:SetChecked(not WritFinderDB.hideTier[tier]) end
	local sortBy, desc = WritFinderDB.sortBy or "per", WritFinderDB.sortDesc
	for _, h in ipairs(headers) do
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
	local Key = ({
		tier = function(d) return d.tier and TIER_ORDER[d.tier] end,
		name = function(d) return d.item end,
		writ = function(d) return d.writPrice end,
		item = function(d) return d.itemPrice end,
		total = Total,
		per = PerRep,
		day = PerRep, -- the day column adds up in the order shown: sorting by it = by the price of reputation
	})[sortBy] or PerRep

	local filter = (search:GetText() or ""):lower():match("^%s*(.-)%s*$")
	local list = {}
	for _, data in ipairs(WritFinderDB.rows) do
		if not data.tier then data.tier = TierOf(data.writID) end -- was not loaded at the search
		if not (data.tier and WritFinderDB.hideTier[data.tier])
			and (filter == "" or data.item:lower():find(filter, 1, true)
				or (data.tier and data.tier:lower():find(filter, 1, true))) then
			list[#list + 1] = data
		end
	end
	-- by the chosen column; lines without that value (no price, item not on the auction house)
	-- at the end; the same value: the cheaper turn-in first
	-- writs turned in today go to the end: they cannot be done again until the daily reset
	local done = {}
	for _, data in ipairs(list) do done[data] = DoneToday(data) end
	table.sort(list, function(a, b)
		if done[a] ~= done[b] then return done[b] end
		local ka, kb = Key(a), Key(b)
		if ka ~= nil and kb ~= nil and ka ~= kb then
			if desc then return ka > kb else return ka < kb end
		elseif (ka == nil) ~= (kb == nil) then
			return ka ~= nil
		end
		local ta, tb = Total(a), Total(b)
		if ta and tb and ta ~= tb then return ta < tb end
		if (ta == nil) ~= (tb == nil) then return ta ~= nil end
		return a.item < b.item
	end)

	local cumRep, cumCost, cumN = 0, 0, 0
	for i, data in ipairs(list) do
		local row = rows[i] or MakeRow(i)
		row.data = data
		-- adding up, from the top: only writs with a price and a known reputation, not turned in today
		local total, repValue = Total(data), RepOf(data)
		local done = DoneToday(data)
		if done then
			row.cum = nil
			row.day.text:SetText("|TInterface\\RaidFrame\\ReadyCheck-Ready:14:14|t |cff20ff20done|r")
		elseif total and repValue then
			cumRep, cumCost, cumN = cumRep + repValue, cumCost + total, cumN + 1
			row.cum = { rep = cumRep, cost = cumCost, n = cumN }
			row.day.text:SetText(cumRep)
		else
			row.cum = nil
			row.day.text:SetText("")
		end
		local repValue, estimate = RepOf(data)
		-- "Expert (125)"; the reputation grey when not seen yet for this writ, only for another of its tier
		row.tier:SetText((data.tier or "?") .. (repValue
			and (" " .. (estimate and "|cff808080" or "") .. "(" .. repValue .. ")" .. (estimate and "|r" or "")) or ""))
		local count = NEED_COUNT[data.item]
		row.name.text:SetText(count and (data.item .. " |cffffd100x" .. count .. "|r") or data.item)
		-- turned in today: the whole line faded (only the green "done" stays bright); it can be
		-- done again only after the daily reset
		local fade = done and 0.4 or 1
		for _, part in ipairs({ row.tier, row.name, row.writ, row.item, row.total, row.per }) do part:SetAlpha(fade) end
		row.writ.text:SetText(Money(data.writPrice))
		if data.itemPrice then
			row.item.text:SetText(Money(data.itemPrice))
		elseif data.checked then
			row.item.text:SetText("|cff808080not on AH|r")
		else
			row.item.text:SetText("|cff808080...|r")
		end
		row.total.text:SetText(Total(data) and Money(Total(data)) or "")
		row.per.text:SetText(PerRep(data) and Money(PerRep(data)) or "")
		row:Show()
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	content:SetHeight(math.max(10, #list * ROW))

	local st = Standing()
	if st then
		standingText:SetText(st.left and ("%s: %s, %d to Exalted"):format(st.name, st.label, st.left)
			or ("%s: %s"):format(st.name, st.label))
	else
		standingText:SetText("")
	end

	if not scan then
		if WritFinderDB.time then
			local mins = math.floor((time() - WritFinderDB.time) / 60)
			SetStatus(("%d writs, searched %s."):format(#WritFinderDB.rows,
				mins < 1 and "just now" or mins < 120 and (mins .. " min ago") or (math.floor(mins / 60) .. " h ago")))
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
end

ah:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 == ADDON_NAME then
			WritFinderDB = WritFinderDB or {}
			WritFinderDB.rows = WritFinderDB.rows or {}
			WritFinderDB.hideTier = WritFinderDB.hideTier or {}
			WritFinderDB.repByItem = WritFinderDB.repByItem or {} -- writ item -> reputation seen at its turn-in
			WritFinderDB.repByTier = WritFinderDB.repByTier or {} -- tier -> reputation of the last writ of it turned in
			WritFinderDB.history = WritFinderDB.history or {} -- writ item -> { { t, writ, item }, ... } of the last searches
		end
	elseif event == "AUCTION_HOUSE_SHOW" then
		-- a moment later, so the tab comes after those of Auctionator
		C_Timer.After(0, MakeAHTab)
	elseif event == "AUCTION_HOUSE_CLOSED" then
		if scan then Finish("Stopped: the auction house was closed. The list shows what was found.") end
	elseif scan and scan.waiting then
		if event == "AUCTION_HOUSE_BROWSE_FAILURE" then
			scan.waiting = false
			local step = scan.queue[scan.pos]
			if step and step.row then step.row.checked = true end
			scan.pos = scan.pos + 1
			C_Timer.After(0.5, NextQuery)
		else
			-- the results come in parts: wait until all are here and nothing new came for a moment
			if not C_AuctionHouse.HasFullBrowseResults() then
				C_AuctionHouse.RequestMoreBrowseResults() -- more pages of results to come
			end
			scan.heard = (scan.heard or 0) + 1
			local heard, pos = scan.heard, scan.pos
			C_Timer.After(0.6, function()
				if scan and scan.waiting and scan.pos == pos and scan.heard == heard
					and C_AuctionHouse.HasFullBrowseResults() then
					scan.waiting = false
					Collect(C_AuctionHouse.GetBrowseResults(), 0)
				end
			end)
		end
	end
end)

SLASH_WRITFINDER1 = "/writs"
SLASH_WRITFINDER2 = "/writfinder"
SlashCmdList.WRITFINDER = function()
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
