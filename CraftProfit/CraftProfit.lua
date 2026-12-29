-- Craft Profit
-- Lists the recipes of this character's professions by what crafting them earns:
--   the auction house price of the product (minus the auction house cut)
--   - the price of the materials (the cheaper of auction house and vendor).
-- Recipes are read when a profession window is opened, auction house prices come from
-- Auctionator's price database (its scans and searches), vendor prices from every merchant
-- window opened (all its goods are read at once, no paging needed).

local ADDON_NAME = ...
local AH_CUT = 0.05 -- the auction house keeps 5 % of a sale
local CALLER = "Craft Profit" -- our name for the Auctionator API

-- on restricted maps the game hides some values from addons ("secret" values)
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function Money(copper)
	if not copper then return "|cff808080-|r" end
	if copper < 0 then return "|cffff4040-|r" .. GetMoneyString(-copper, true) end
	return GetMoneyString(copper, true)
end

local me -- this character's saved data: { recipes = { [recipeID] = recipe (with .prof) } }

---------------------------------------------------------------------------
-- PRICES
---------------------------------------------------------------------------
local FRESH = 3600 -- a price from our own Search is used for an hour, then Auctionator's again (its full scan)

-- when Auctionator's last full scan started (nil: never, or no Auctionator)
local function LastFullScan()
	return Auctionator and Auctionator.SavedState and Auctionator.SavedState.TimeOfLastReplicateScan
end

local function AuctionPrice(itemID)
	local own = itemID and CraftProfitDB.ah[itemID]
	-- our own search, unless it is old or a full scan came after it
	if own and own.price and own.price > 0 and time() - own.t < FRESH and own.t > (LastFullScan() or 0) then return own.price end
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.GetAuctionPriceByItemID and itemID) then return nil end
	local ok, price = pcall(api.GetAuctionPriceByItemID, CALLER, itemID)
	if ok and type(price) == "number" and price > 0 then return price end
end

-- the cheapest way to get one of a material: price, and where ("AH" or "vendor")
local function MaterialPrice(itemID)
	local ah, vendor = AuctionPrice(itemID), CraftProfitDB.vendor[itemID]
	if vendor and (not ah or vendor <= ah) then return vendor, "vendor" end
	if ah then return ah, "AH" end
end

-- what the materials of one craft cost; nil (and the first material without a price) when one is unknown
local function RecipeCost(r)
	local total = 0
	for _, m in ipairs(r.reagents) do
		local price = MaterialPrice(m[1])
		if not price then return nil, m[1] end
		total = total + price * m[2]
	end
	return total
end

local function Made(r) return (r.qmin + r.qmax) / 2 end -- products of one craft (some recipes make a few)

-- what the products of one craft bring on the auction house, after its cut
local function RecipeSells(r)
	local price = AuctionPrice(r.out)
	if price then return math.floor(price * Made(r) * (1 - AH_CUT) + 0.5) end
end

local function Profit(r)
	local cost, sells = RecipeCost(r), RecipeSells(r)
	if cost and sells then return sells - cost end
end

local function Margin(r)
	local cost, profit = RecipeCost(r), Profit(r)
	if profit and cost and cost > 0 then return math.floor(profit * 100 / cost + 0.5) end
end

-- Auctionator's history of the product: how many were on the auction house at its last scan,
-- and on how many of the last days it was seen
local function Supply(itemID)
	local own = CraftProfitDB.ah[itemID]
	if own and time() - own.t < FRESH then return own.qty, nil end
	local db = Auctionator and Auctionator.Database
	if not (db and db.GetPriceHistory) then return nil end
	local ok, history = pcall(db.GetPriceHistory, db, tostring(itemID))
	if not ok or type(history) ~= "table" or #history == 0 then return nil end
	return history[1].available, #history
end

---------------------------------------------------------------------------
-- READING THE RECIPES of the open profession window (only this character's own)
---------------------------------------------------------------------------
local RefreshList -- defined with the window

local function ScanProfession()
	local ui = C_TradeSkillUI
	if not (me and ui and ui.GetRecipeSchematic and ui.GetRecipeInfo) then return end
	if (ui.IsTradeSkillLinked and ui.IsTradeSkillLinked()) or (ui.IsTradeSkillGuild and ui.IsTradeSkillGuild())
		or (ui.IsNPCCrafting and ui.IsNPCCrafting()) then return end
	-- the skill of this profession (for the recipes not learned yet)
	local base = ui.GetBaseProfessionInfo and ui.GetBaseProfessionInfo()
	if base and base.professionName and base.professionName ~= "" and not Secret(base.skillLevel) then
		me.skill[base.professionName] = base.skillLevel
	end
	local getIDs = ui.GetAllRecipeIDs or ui.GetFilteredRecipeIDs
	local ok, ids = pcall(getIDs)
	if not ok or type(ids) ~= "table" then return end
	for _, id in ipairs(ids) do
		local info = ui.GetRecipeInfo(id)
		local s = info and info.learned and ui.GetRecipeSchematic(id, false)
		-- only recipes that make an item (enchants and the like are not sold on the auction house)
		if s and s.outputItemID then
			local r = { name = s.name or info.name, out = s.outputItemID, qmin = s.quantityMin or 1, qmax = s.quantityMax or 1, reagents = {} }
			for _, slot in ipairs(s.reagentSlotSchematics or {}) do
				local reagent = slot.reagents and slot.reagents[1]
				if reagent and reagent.itemID and slot.required ~= false then
					r.reagents[#r.reagents + 1] = { reagent.itemID, slot.quantityRequired or 1 }
				end
			end
			-- the profession of the recipe itself (the window may already show another one)
			local pinfo = ui.GetProfessionInfoByRecipeID and ui.GetProfessionInfoByRecipeID(id)
			local prof = pinfo and ((pinfo.parentProfessionName and pinfo.parentProfessionName ~= "" and pinfo.parentProfessionName)
				or pinfo.professionName)
			if prof and prof ~= "" and not Secret(prof) then
				r.prof = prof
				me.recipes[id] = r
			end
		end
	end
	RefreshList()
end

---------------------------------------------------------------------------
-- RECIPES NOT LEARNED YET, from AtlasLoot's crafting data (AtlasLootClassic_Crafting): every recipe
-- of a profession with its materials, the skill it needs and the pattern / formula it is taught by
---------------------------------------------------------------------------
local atlasRecipes -- profession name -> { recipe, ... } (recipe as in me.recipes, with .id and .learn)

local function AtlasRecipes()
	if atlasRecipes then return atlasRecipes end
	local AL = AtlasLoot
	local P = AL and AL.Data and AL.Data.Profession
	if not (P and P.IsProfessionSpell and P.GetProfessionData and AL.ItemDB and AL.ItemDB.Get) then return nil end
	-- the crafting module of AtlasLoot Classic or of AtlasLoot Continued (the same data), loaded on demand
	local store
	for _, module in ipairs({ "AtlasLootClassic_Crafting", "AtlasLootContinued_Crafting" }) do
		if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded(module) and C_AddOns.LoadAddOn then
			pcall(C_AddOns.LoadAddOn, module)
		end
		local ok, got = pcall(AL.ItemDB.Get, AL.ItemDB, module)
		if ok and type(got) == "table" then store = got break end
	end
	if not store then return nil end
	local R = AL.Data.Recipe
	atlasRecipes = {}
	for _, content in pairs(store) do
		-- a profession: { name = "Tailoring", items = { group = { [difficulty] = { { n, spellID }, ... } } } }
		if type(content) == "table" and type(content.name) == "string" and type(content.items) == "table" then
			local seen, list = {}, {}
			for _, group in ipairs(content.items) do
				for key, entries in pairs(type(group) == "table" and group or {}) do
					if type(key) == "number" and type(entries) == "table" then
						for _, entry in ipairs(entries) do
							local id = type(entry) == "table" and entry[2]
							if type(id) == "number" and not seen[id] and P.IsProfessionSpell(id) then
								seen[id] = true
								-- { made item, profession, skill, ..., { materials }, { counts }, made count }
								local d = P.GetProfessionData(id)
								if d and d[1] and type(d[6]) == "table" then
									local r = { id = id, out = d[1], qmin = d[8] or 1, qmax = d[8] or 1, reagents = {}, prof = content.name,
										learn = { skill = d[3], recipeItem = R and R.GetRecipeForSpell and R.GetRecipeForSpell(id) } }
									for i, matID in ipairs(d[6]) do r.reagents[i] = { matID, (type(d[7]) == "table" and d[7][i]) or 1 } end
									list[#list + 1] = r
								end
							end
						end
					end
				end
			end
			if #list > 0 then atlasRecipes[content.name] = list end
		end
	end
	return atlasRecipes
end

---------------------------------------------------------------------------
-- VENDOR PRICES: every merchant window opened is read
---------------------------------------------------------------------------
local function ReadMerchant()
	local n = GetMerchantNumItems and GetMerchantNumItems() or 0
	for i = 1, n do
		local itemID = GetMerchantItemID and GetMerchantItemID(i)
		local price, stack, extended
		if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
			local info = C_MerchantFrame.GetItemInfo(i)
			if info then price, stack, extended = info.price, info.stackCount, info.hasExtendedCost end
		elseif GetMerchantItemInfo then
			local _
			_, _, price, stack, _, _, _, extended = GetMerchantItemInfo(i)
		end
		-- only goods bought with money (not with tokens or other items)
		if itemID and price and price > 0 and not extended and not Secret(price) then
			local each = math.floor(price / math.max(stack or 1, 1) + 0.5)
			local known = CraftProfitDB.vendor[itemID]
			if not known or each < known then CraftProfitDB.vendor[itemID] = each end
		end
	end
	RefreshList()
end

---------------------------------------------------------------------------
-- THE WINDOW (/cprofit)
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "CraftProfitWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(780, 520)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "CraftProfitWindow") -- Esc closes it
if ButtonFrameTemplate_HidePortrait then ButtonFrameTemplate_HidePortrait(window) end
if ButtonFrameTemplate_HideButtonBar then ButtonFrameTemplate_HideButtonBar(window) end
if window.SetTitle then
	window:SetTitle("Craft Profit")
elseif CraftProfitWindowTitleText then
	CraftProfitWindowTitleText:SetText("Craft Profit")
end

-- everything of the list is on this panel; it moves between the window and the auction house tab
local panel = CreateFrame("Frame", "CraftProfitPanel", window)
panel:SetAllPoints()
local tabPage -- the page of the Crafting tab on the auction house (when there is one)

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

local function Tick(x, label, tip, onClick)
	local box = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
	box:SetSize(24, 24)
	box:SetPoint("TOPLEFT", x, -28)
	box.text = box.text or box.Text or box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	box.text:ClearAllPoints()
	box.text:SetPoint("LEFT", box, "RIGHT", 2, 0)
	box.text:SetText(label)
	box:SetScript("OnClick", onClick)
	ButtonTip(box, label, tip)
	return box
end

local profitBox = Tick(80, "Profitable Only", "Show only the recipes that earn something.", function(self)
	CraftProfitDB.onlyProfit = self:GetChecked() or nil
	RefreshList()
end)
local learnBox = Tick(322, "Include Unlearned", "Also the recipes of your professions you have not learned yet (from AtlasLoot), faded: what would be worth learning. The mouse over one shows the skill it needs and the pattern or formula that teaches it.", function(self)
	CraftProfitDB.showLearn = self:GetChecked() or nil
	RefreshList()
end)
local knownBox = Tick(196, "Known Prices Only", "Hide the recipes whose product or a material has no price yet.", function(self)
	CraftProfitDB.onlyKnown = self:GetChecked() or nil
	RefreshList()
end)

-- your own professions (the default), or any one profession: all its recipes from AtlasLoot, also
-- of a profession this character does not have (without logging in on the one who has it)
local profMenu = CreateFrame("DropdownButton", nil, panel, "WowStyle1DropdownTemplate")
profMenu:SetWidth(130)
profMenu:SetPoint("TOPLEFT", 452, -30)
profMenu:SetDefaultText("My Professions")
-- (set up the first time the list is shown: the saved data and AtlasLoot are not there at loading)
profMenu.gathering = { Herbalism = true, Skinning = true, Fishing = true } -- no recipes: AtlasLoot lists them, with a stray recipe or two
profMenu.Setup = function() profMenu:SetupMenu(function(_, root)
	local function Choose(prof)
		CraftProfitDB.prof = prof
		RefreshList()
	end
	root:CreateRadio("My Professions", function() return CraftProfitDB.prof == nil end, function() Choose(nil) end)
	root:CreateRadio("All Professions", function() return CraftProfitDB.prof == "*" end, function() Choose("*") end)
	local names, seen = {}, {}
	for prof in pairs(profMenu.gathering) do seen[prof] = true end
	for prof in pairs(AtlasRecipes() or {}) do if not seen[prof] then seen[prof] = true names[#names + 1] = prof end end
	for _, r in pairs(me and me.recipes or {}) do if not seen[r.prof] then seen[r.prof] = true names[#names + 1] = r.prof end end
	table.sort(names)
	for _, prof in ipairs(names) do
		root:CreateRadio(prof, function(p) return CraftProfitDB.prof == p end, Choose, prof)
	end
end) end
-- (hooked: the dropdown uses its own OnEnter for the highlight)
profMenu:HookScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:AddLine("Profession")
	GameTooltip:AddLine("My Professions: the recipes of this character. Or one profession: all its recipes AtlasLoot knows (the ones you have not learned faded; of a profession you have, only with Include Unlearned), also of a profession you do not have.", 1, 1, 1, true)
	GameTooltip:Show()
end)
profMenu:HookScript("OnLeave", function() GameTooltip:Hide() end)

-- text filter: the product's name or the profession
local search = CreateFrame("EditBox", "CraftProfitSearch", panel, "SearchBoxTemplate")
search:SetSize(120, 20)
search:SetPoint("TOPRIGHT", -40, -30)
search:SetAutoFocus(false)
search:HookScript("OnTextChanged", function() RefreshList() end)

-- bottom right (bottom left is the money line of the auction house)
local status = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
status:SetPoint("BOTTOMRIGHT", -16, 12)
status:SetPoint("LEFT", 200, 0)
status:SetJustifyH("RIGHT")
status:SetWordWrap(false)

---------------------------------------------------------------------------
-- SEARCH: fresh auction house prices of the products and materials of the lines shown. One search
-- asks for a batch of items at once (by their item keys), batch after batch (the auction house lets
-- addons search only now and then).
---------------------------------------------------------------------------
local BATCH = 100 -- items in one search; tested: 100 is fine, 758 at once disconnects you from the server
local shown = {} -- the lines of the list as shown (filled by RefreshList)
local scan -- { queue = { itemID, ... }, pos (first item of the batch), waiting, heard }

local function ahOpen() return AuctionHouseFrame and AuctionHouseFrame:IsShown() end

local scanButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
scanButton:SetSize(90, 22)
scanButton:SetPoint("BOTTOMRIGHT", -12, 6)
scanButton:SetText("Search")
local fullButton = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
fullButton:SetSize(100, 22)
fullButton:SetPoint("RIGHT", scanButton, "LEFT", -4, 0)
fullButton:SetText("Full scan")
status:ClearAllPoints()
status:SetPoint("RIGHT", fullButton, "LEFT", -10, 0)
status:SetWidth(366) -- from right of the money line to the buttons

local function FinishScan(text)
	scan = nil
	scanButton:SetText("Search")
	RefreshList()
	if text then status:SetText(text) end
end

local NextQuery
local function Collect()
	local found, t = {}, time()
	for _, r in ipairs(C_AuctionHouse.GetBrowseResults()) do
		local id = r.itemKey.itemID
		local f = found[id] or { qty = 0, t = t }
		found[id] = f
		-- a line not loaded yet comes with price 0: that is no price
		if r.minPrice and r.minPrice > 0 and (not f.price or r.minPrice < f.price) then f.price = r.minPrice end
		f.qty = f.qty + (r.totalQuantity or 0)
	end
	for n = scan.pos, math.min(scan.pos + BATCH - 1, #scan.queue) do
		local id = scan.queue[n]
		CraftProfitDB.ah[id] = found[id] or { qty = 0, t = t } -- no price: not on the auction house now
	end
	scan.pos = scan.pos + BATCH
	RefreshList()
	NextQuery()
end

NextQuery = function()
	if not scan then return end
	if not ahOpen() then FinishScan("Stopped: the auction house was closed.") return end
	if scan.pos > #scan.queue then FinishScan(("Searched %d items."):format(#scan.queue)) return end
	if not C_AuctionHouse.IsThrottledMessageSystemReady() then C_Timer.After(0.3, NextQuery) return end
	local keys = {}
	for n = scan.pos, math.min(scan.pos + BATCH - 1, #scan.queue) do
		keys[#keys + 1] = C_AuctionHouse.MakeItemKey(scan.queue[n])
	end
	status:SetText(("Searching %d - %d of %d items"):format(scan.pos, scan.pos + #keys - 1, #scan.queue))
	scan.waiting = true
	C_AuctionHouse.SearchForItemKeys(keys, { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } })
	-- (this: a search stopped and started again meanwhile is another one, not ours to finish)
	local pos, this = scan.pos, scan
	C_Timer.After(10, function() -- no full answer in time: take what is there
		if scan == this and scan.waiting and scan.pos == pos then scan.waiting = false Collect() end
	end)
end

local function StartScan()
	if scan then FinishScan("Stopped.") return end
	if not ahOpen() then status:SetText("Open the auction house first.") return end
	local queue, seen = {}, {}
	local function Add(id)
		if id and not seen[id] then
			seen[id] = true
			queue[#queue + 1] = id
		end
	end
	for _, e in ipairs(shown) do
		Add(e.r.out)
		for _, m in ipairs(e.r.reagents) do
			if CraftProfitDB.vendor[m[1]] == nil then Add(m[1]) end -- vendor goods need no search
		end
	end
	if #queue == 0 then status:SetText("Nothing to search.") return end
	scan = { queue = queue, pos = 1 }
	scanButton:SetText("Stop")
	NextQuery()
end
scanButton:SetScript("OnClick", StartScan)
ButtonTip(scanButton, "Search", "Searches the auction house for the products and materials of the lines shown (use the filters to search fewer), " .. BATCH .. " items in one search. These prices are used for an hour, or until the next full scan; then Auctionator's again. Click again to stop.")

-- FULL SCAN: Auctionator's own full scan, the whole auction house at once. The game allows it only
-- once in 15 minutes; until then the button is grey with the time left.
local function FullScanFrame()
	return Auctionator and Auctionator.State and Auctionator.State.FullScanFrameRef
end
local fullWasRunning
local function UpdateFullButton()
	local f = FullScanFrame()
	local running = f and f.inProgress
	if fullWasRunning and not running then
		RefreshList() -- its prices are in now
		if not scan then status:SetText("Full scan done: Auctionator's prices are fresh.") end
	end
	fullWasRunning = running
	local left = (LastFullScan() or 0) + 15 * 60 - time()
	if running then
		fullButton:SetText("Scanning...")
	elseif LastFullScan() and left > 0 then
		fullButton:SetText(("Full scan %d:%02d"):format(math.floor(left / 60), left % 60))
	else
		fullButton:SetText("Full scan")
	end
	local ok, can = false, false
	if f and f.CanInitiate then ok, can = pcall(f.CanInitiate, f) end
	fullButton:SetEnabled(ahOpen() and ok and can and not running and true or false)
end
fullButton:SetScript("OnClick", function()
	local f = FullScanFrame()
	if not (f and f.InitiateScan) then return end
	local ok = pcall(f.InitiateScan, f)
	if ok then status:SetText("Full scan started (Auctionator), it takes a moment.") end
	UpdateFullButton()
end)
ButtonTip(fullButton, "Full scan", "Auctionator's full scan: the whole auction house at once, in a few seconds. The game allows it once in 15 minutes, until then the button is grey with the time left. After it, Auctionator's prices are used for everything.")
local fullTicker
panel:HookScript("OnShow", function()
	UpdateFullButton()
	fullTicker = fullTicker or C_Timer.NewTicker(1, function() if panel:IsVisible() then UpdateFullButton() end end)
end)

local ahEvents = CreateFrame("Frame")
ahEvents:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED")
ahEvents:RegisterEvent("AUCTION_HOUSE_BROWSE_RESULTS_ADDED")
ahEvents:RegisterEvent("AUCTION_HOUSE_BROWSE_FAILURE")
ahEvents:SetScript("OnEvent", function(self, event)
	if not (scan and scan.waiting) then return end
	if event == "AUCTION_HOUSE_BROWSE_FAILURE" then
		scan.waiting = false
		scan.pos = scan.pos + BATCH
		C_Timer.After(0.5, NextQuery)
		return
	end
	-- the results come in parts: wait until all are here and nothing new came for a moment
	if not C_AuctionHouse.HasFullBrowseResults() then C_AuctionHouse.RequestMoreBrowseResults() end
	scan.heard = (scan.heard or 0) + 1
	local heard, pos, this = scan.heard, scan.pos, scan
	C_Timer.After(0.6, function()
		if scan == this and scan.waiting and scan.pos == pos and scan.heard == heard and C_AuctionHouse.HasFullBrowseResults() then
			scan.waiting = false
			Collect()
		end
	end)
end)

local C_PROF, C_NAME, C_COST, C_SELLS, C_PROFIT, C_MARGIN, C_SUPPLY = 4, 34, 302, 390, 478, 566, 624
local PRICE_W = 86 -- width of a price column

-- the column headers; a click sorts by that column, a second click the other way round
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
	h.arrow:SetSize(9, 8)
	h:SetScript("OnClick", function()
		if CraftProfitDB.sortBy == key then
			CraftProfitDB.sortDesc = not CraftProfitDB.sortDesc or nil
		else
			-- money columns start with the biggest, names with A
			CraftProfitDB.sortBy, CraftProfitDB.sortDesc = key, (key ~= "prof" and key ~= "name" and key ~= "cost") or nil
		end
		RefreshList()
	end)
	ButtonTip(h, text, tip .. "\n\nClick: sort by this column, click again: the other way round.")
	h.key, h.right = key, right
	headers[#headers + 1] = h
end
Header(C_PROF, 28, "prof", "Prof.", "The profession of the recipe (its icon; the mouse over it shows the name).")
Header(C_NAME, 266, "name", "Product", "What the recipe makes, in the colour of its quality (x3: a craft makes 3). The mouse over it shows the materials and their prices.")
Header(C_COST, PRICE_W, "cost", "Material Cost", "The materials of one craft, each at the cheaper of auction house and vendor.", true)
Header(C_SELLS, PRICE_W, "sells", "Sale Price", "The products of one craft at the auction house price, minus its 5 % cut.", true)
Header(C_PROFIT, PRICE_W, "profit", "Profit", "Sale price - material cost. Green with +: you earn, red with -: you lose.", true)
Header(C_MARGIN, 56, "margin", "ROI", "Return on investment: profit in % of the material cost.", true)
Header(C_SUPPLY, 84, "supply", "On AH", "How many were on the auction house at Auctionator's last scan. Many: it may sell slowly.", true)

local scroll = CreateFrame("ScrollFrame", "CraftProfitScroll", panel, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -76)
scroll:SetPoint("BOTTOMRIGHT", -32, 30)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(710, 10)
scroll:SetScrollChild(content)

-- a search in the auction house: Auctionator's shopping tab when there is one
local function ShoppingList(terms)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not (api and api.MultiSearchAdvanced) then status:SetText("This needs Auctionator.") return end
	if not (AuctionHouseFrame and AuctionHouseFrame:IsShown()) then status:SetText("Open the auction house first.") return end
	if not pcall(api.MultiSearchAdvanced, CALLER, terms) then status:SetText("Auctionator did not take the search.") end
end

local nameWait -- items asked from the game: the list is drawn again a moment after they come
local nameAsked = {} -- how many times an item was asked: some never come (not in the game), not asked forever
local function ItemName(itemID)
	local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if name then return name end
	nameAsked[itemID] = (nameAsked[itemID] or 0) + 1
	if nameAsked[itemID] <= 3 and C_Item and C_Item.RequestLoadItemDataByID then
		C_Item.RequestLoadItemDataByID(itemID)
		if not nameWait then
			nameWait = true
			C_Timer.After(1, function() nameWait = nil RefreshList() end)
		end
	end
	return "item " .. itemID
end

local ROW = 20
local MAX_ROWS = 300
local rows = {}

-- the icon of each profession (the game's own)
local PROF_ICONS = {
	Alchemy = "Interface\\Icons\\Trade_Alchemy", Blacksmithing = "Interface\\Icons\\Trade_BlackSmithing",
	Enchanting = "Interface\\Icons\\Trade_Engraving", Engineering = "Interface\\Icons\\Trade_Engineering",
	Leatherworking = "Interface\\Icons\\Trade_LeatherWorking", Tailoring = "Interface\\Icons\\Trade_Tailoring",
	Cooking = "Interface\\Icons\\INV_Misc_Food_15", ["First Aid"] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",
	Mining = "Interface\\Icons\\Trade_Mining", Smelting = "Interface\\Icons\\Trade_Mining",
}

local function Cell(row, x, width, right)
	local fs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	fs:SetPoint("LEFT", x, 0)
	fs:SetSize(width, ROW - 2)
	fs:SetJustifyH(right and "RIGHT" or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(710, ROW)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	-- the lighter bands behind the line: one per column, with a thin gap between them like between the lines
	local edges = { 0, C_NAME - 1, C_COST - 1, C_SELLS - 1, C_PROFIT - 1, C_MARGIN - 1, C_SUPPLY - 1, 710 }
	for n = 1, #edges - 1 do
		local band = row:CreateTexture(nil, "BACKGROUND")
		band:SetPoint("TOPLEFT", edges[n] + (n > 1 and 1 or 0), -1)
		band:SetPoint("BOTTOMRIGHT", row, "BOTTOMLEFT", edges[n + 1] - (n < #edges - 1 and 1 or 0), 1)
		band:SetColorTexture(1, 1, 1, 0.06)
	end

	-- the profession as its icon; the mouse over it shows the name
	row.prof = CreateFrame("Frame", nil, row)
	row.prof:SetSize(16, 16)
	row.prof:SetPoint("LEFT", C_PROF + 4, 0)
	row.prof.icon = row.prof:CreateTexture(nil, "ARTWORK")
	row.prof.icon:SetAllPoints()
	row.prof:SetScript("OnEnter", function(self)
		if not self.name then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.name)
		GameTooltip:Show()
	end)
	row.prof:SetScript("OnLeave", function() GameTooltip:Hide() end)
	-- the product: tooltip with the materials; click searches it, shift + click buys the materials
	row.name = CreateFrame("Button", nil, row)
	row.name:SetSize(266, ROW - 2)
	row.name:SetPoint("LEFT", C_NAME, 0)
	row.name.text = row.name:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name.text:SetAllPoints()
	row.name.text:SetJustifyH("LEFT")
	row.name.text:SetWordWrap(false)
	row.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.name:SetScript("OnEnter", function(self)
		local r = row.recipe
		if not r then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetItemByID(r.out)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("|cffffd100Craft Profit|r · one craft")
		for _, m in ipairs(r.reagents) do
			local price, where = MaterialPrice(m[1])
			GameTooltip:AddDoubleLine(("%d %s"):format(m[2], ItemName(m[1])),
				price and (Money(price * m[2]) .. " |cff808080" .. where .. "|r") or "|cffff4040no price|r", 1, 1, 1, 1, 1, 1)
		end
		if r.learn then
			GameTooltip:AddLine(" ")
			local have = me.skill[r.prof]
			local need = r.learn.skill
			GameTooltip:AddLine(("|cff40c0ffNot learned|r · needs %s %s%s"):format(r.prof, need or "?",
				have and ((have >= (need or 0)) and (" (you have " .. have .. ")") or (" |cffff4040(you have " .. have .. ")|r")) or ""), 1, 1, 1, true)
			local recipeItem = r.learn.recipeItem
			if recipeItem then
				local price, where = AuctionPrice(recipeItem), "AH"
				if CraftProfitDB.vendor[recipeItem] then price, where = CraftProfitDB.vendor[recipeItem], "vendor" end
				GameTooltip:AddDoubleLine("Taught by " .. ItemName(recipeItem), price and (Money(price) .. " |cff808080" .. where .. "|r") or "", 1, 1, 1, 1, 1, 1)
			else
				GameTooltip:AddLine("Taught by a trainer", 1, 1, 1)
			end
		end
		local available, days = Supply(r.out)
		if days then
			GameTooltip:AddLine(("Seen on the auction house on %d of the last days%s"):format(days,
				available and (", " .. available .. " at the last scan") or ""), 0.8, 0.8, 0.8, true)
		end
		GameTooltip:AddLine("Click: open the recipe in the profession window (at the auction house: also search for it) · Shift + click: buy the materials of one craft (Auctionator)", 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row.name:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.name:SetScript("OnClick", function()
		local r = row.recipe
		if not r then return end
		if IsShiftKeyDown() then
			local terms = {}
			for _, m in ipairs(r.reagents) do
				if select(2, MaterialPrice(m[1])) ~= "vendor" then -- vendor goods are bought at the merchant
					terms[#terms + 1] = { searchString = ItemName(m[1]), isExact = true, quantity = m[2] }
				end
			end
			ShoppingList(terms)
		else
			if r.learn then
				-- not learned: the pattern / formula that teaches it and the product, at the auction house
				if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
					local terms = { { searchString = ItemName(r.out), isExact = true } }
					if r.learn.recipeItem then table.insert(terms, 1, { searchString = ItemName(r.learn.recipeItem), isExact = true }) end
					ShoppingList(terms)
				end
				return
			end
			-- the profession window, at this recipe
			if row.recipeID and C_TradeSkillUI and C_TradeSkillUI.OpenRecipe and not InCombatLockdown() then
				pcall(C_TradeSkillUI.OpenRecipe, row.recipeID)
			end
			-- and at the auction house its price there
			if AuctionHouseFrame and AuctionHouseFrame:IsShown() then
				ShoppingList({ { searchString = ItemName(r.out), isExact = true } })
			end
		end
	end)
	row.cost = Cell(row, C_COST, PRICE_W, true)
	row.sells = Cell(row, C_SELLS, PRICE_W, true)
	row.profit = Cell(row, C_PROFIT, PRICE_W, true)
	row.margin = Cell(row, C_MARGIN, 56, true)
	row.supply = Cell(row, C_SUPPLY, 84, true)
	rows[i] = row
	return row
end

RefreshList = function()
	if not panel:IsVisible() or not me then return end
	if not profMenu.ready then profMenu.ready = true profMenu.Setup() end
	profitBox:SetChecked(CraftProfitDB.onlyProfit and true or false)
	learnBox:SetChecked(CraftProfitDB.showLearn and true or false)
	knownBox:SetChecked(CraftProfitDB.onlyKnown and true or false)

	local sortBy, desc = CraftProfitDB.sortBy, CraftProfitDB.sortDesc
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

	local filter = (search:GetText() or ""):lower():match("^%s*(.-)%s*$")
	local list, count = {}, 0
	local all = {}
	for id, r in pairs(me.recipes) do all[#all + 1] = { id, r } end
	-- not learned yet: the recipes AtlasLoot knows for the professions you have
	local chosen = CraftProfitDB.prof
	if chosen then
		-- one profession ("*": all of them): its recipes of this character and all the others AtlasLoot knows
		local own = all
		all = {}
		for _, pair in ipairs(own) do if chosen == "*" or pair[2].prof == chosen then all[#all + 1] = pair end end
		local atlas = AtlasRecipes() or {}
		-- the ones not learned of a profession you have: only with "Include Unlearned"
		local mine = {}
		if not CraftProfitDB.showLearn then
			for _, r in pairs(me.recipes) do mine[r.prof] = true end
			for prof in pairs(me.skill) do mine[prof] = true end
		end
		for prof, list in pairs(atlas) do
			if ((chosen == "*" and not profMenu.gathering[prof]) or prof == chosen) and not mine[prof] then
				for _, r in ipairs(list) do
					if not me.recipes[r.id] then all[#all + 1] = { r.id, r } end
				end
			end
		end
	elseif CraftProfitDB.showLearn then
		local atlas = AtlasRecipes()
		local mine = {}
		for _, r in pairs(me.recipes) do mine[r.prof] = true end
		for prof in pairs(me.skill) do mine[prof] = true end
		for prof in pairs(mine) do
			for _, r in ipairs(atlas and atlas[prof] or {}) do
				if not me.recipes[r.id] then all[#all + 1] = { r.id, r } end
			end
		end
	end
	for _, pair in ipairs(all) do
		local id, r = pair[1], pair[2]
		do
			local prof = r.prof
			if not r.learn then count = count + 1 end
			local name = ItemName(r.out)
			local e = { id = id, prof = prof, r = r, name = name, cost = RecipeCost(r), sells = RecipeSells(r) }
			e.profit = e.cost and e.sells and e.sells - e.cost
			e.margin = Margin(r)
			e.supply = Supply(r.out)
			local show = filter == "" or name:lower():find(filter, 1, true) or prof:lower():find(filter, 1, true)
			if CraftProfitDB.onlyProfit and not (e.profit and e.profit > 0) then show = false end
			if CraftProfitDB.onlyKnown and not e.profit then show = false end
			if show then list[#list + 1] = e end
		end
	end
	table.sort(list, function(a, b)
		local ka, kb = a[sortBy], b[sortBy]
		if ka ~= nil and kb ~= nil and ka ~= kb then
			if desc then return ka > kb else return ka < kb end
		elseif (ka == nil) ~= (kb == nil) then
			return ka ~= nil
		end
		return a.name < b.name
	end)

	-- at most MAX_ROWS lines: a much longer list is too tall for the game to draw (all of it vanishes)
	local drawn = math.min(#list, MAX_ROWS)
	for i = 1, drawn do
		local e = list[i]
		local row = rows[i] or MakeRow(i)
		row.recipe, row.recipeID = e.r, e.id
		row.prof.name = e.prof
		row.prof.icon:SetTexture(PROF_ICONS[e.prof] or 134400) -- (a question mark when not known)
		local made = Made(e.r)
		-- the product in the colour of its quality (white until the game has loaded it)
		local quality = C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(e.r.out)
		local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		local label = color and (color.hex .. e.name .. "|r") or e.name
		if made > 1 then label = label .. (" |cffffd100x%s|r"):format(made) end
		row.name.text:SetText(label)
		-- not learned yet: the whole line faded
		local fade = e.r.learn and 0.5 or 1
		for _, part in ipairs({ row.prof, row.name, row.cost, row.sells, row.profit, row.margin, row.supply }) do part:SetAlpha(fade) end
		row.cost:SetText(Money(e.cost))
		row.sells:SetText(Money(e.sells))
		row.profit:SetText(not e.profit and "" or e.profit > 0 and ("|cff20ff20+|r" .. Money(e.profit))
			or e.profit < 0 and ("|cffff4040-|r" .. Money(-e.profit)) or "0")
		row.margin:SetText(e.margin and (e.margin .. " %") or "")
		row.supply:SetText(e.supply or "")
		row:Show()
	end
	for i = drawn + 1, #rows do rows[i]:Hide() end
	content:SetHeight(math.max(10, drawn * ROW))
	shown = list
	if scan then return end -- the status line shows the search

	if count == 0 and not CraftProfitDB.prof then
		status:SetText("Open your profession windows once: their recipes are read then.")
	elseif not (Auctionator and Auctionator.API) then
		status:SetText("Auction house prices need Auctionator.")
	else
		status:SetText(#list > drawn and ("%d recipes, the first %d of %d shown (search to narrow it). Prices: your Search, else Auctionator."):format(count, drawn, #list)
			or ("%d recipes, %d shown. Prices: your Search (an hour), else Auctionator; vendors you opened."):format(count, #list))
	end
end

---------------------------------------------------------------------------
-- EVENTS
---------------------------------------------------------------------------
local pending -- the profession list changes in bursts: read it once, a moment after the last
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
events:RegisterEvent("MERCHANT_SHOW")
events:RegisterEvent("MERCHANT_UPDATE")
events:SetScript("OnEvent", function(self, event, arg1)
	if event == "ADDON_LOADED" then
		if arg1 ~= ADDON_NAME then return end
		CraftProfitDB = CraftProfitDB or {}
		CraftProfitDB.vendor = CraftProfitDB.vendor or {} -- itemID -> price of one at a merchant
		CraftProfitDB.ah = CraftProfitDB.ah or {} -- itemID -> { price, qty, t } of our own Search
		CraftProfitDB.chars = CraftProfitDB.chars or {}
		if not CraftProfitDB.sortBy then CraftProfitDB.sortBy, CraftProfitDB.sortDesc = "profit", true end -- the biggest profit first
		-- one entry per character, by name and surname (the realm name is empty since the update of
		-- 2026-11-22). Before 2026-12-09 it was "name-realm", without the surname: two characters of the
		-- same name shared one. Those old entries are dropped; the recipes are read again when a
		-- profession window is opened.
		local name, surname = UnitName("player")
		local sep = Constants and Constants.CharacterNameSeparatorConsts and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR or " "
		local key = (surname and surname ~= "") and (name .. sep .. surname) or name
		for old in pairs(CraftProfitDB.chars) do
			if old:find("-", 1, true) then CraftProfitDB.chars[old] = nil end
		end
		CraftProfitDB.chars[key] = CraftProfitDB.chars[key] or {}
		me = CraftProfitDB.chars[key]
		me.professions = nil -- version 0.1 before 2026-12-05 kept recipes under the wrong profession: read anew
		me.recipes = me.recipes or {}
		me.skill = me.skill or {} -- profession name -> skill (read in the profession window)
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
		if pending then return end
		pending = true
		C_Timer.After(0.5, function()
			pending = nil
			ScanProfession()
		end)
	elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
		ReadMerchant()
	end
end)

---------------------------------------------------------------------------
-- THE CRAFTING TAB ON THE AUCTION HOUSE (next to the Auctionator tabs), made with the LibAHTab
-- library that Auctionator brings; without it the list is only in its window (/cprofit)
---------------------------------------------------------------------------
-- AN ICON TAB ON THE RIGHT SIDE of the auction house, like the one of AllTheThings (the bottom row
-- of tabs is full with Auctionator, RXPGuides...). The side bar frame is shared with other addons
-- (AllTheThings makes it the same way); the icons of the Petynk addons go under the tabs of the
-- others. The same code is in Writ Finder.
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
local function MakeSideTab(icon, tooltip, onClick) -- icon: an item ID (its icon) or a texture path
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
	tab.Icon:SetTexture(type(icon) == "string" and icon or C_Item.GetItemIconByID(icon) or 134400)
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

local LIB_TAB_ID = "CraftProfit"
local function MakeAHTab()
	if tabPage or not AuctionHouseFrame then return end
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if not lib or lib:DoesIDExist(LIB_TAB_ID) then return end
	tabPage = CreateFrame("Frame", "CraftProfitTabPage", AuctionHouseFrame)
	tabPage:SetAllPoints()
	tabPage:SetScript("OnShow", function()
		window:Hide()
		Dock(tabPage)
	end)
	lib:CreateTab(LIB_TAB_ID, tabPage, "Crafting", "Craft Profit")
	-- no button in the bottom row: the side icon opens the page
	local bottom = lib:GetButton(LIB_TAB_ID)
	bottom:SetWidth(1)
	bottom:Hide()
	-- the icon of the Professions tab on the side of Blizzard's profession window
	local side = MakeSideTab("Interface/ICONS/INV_SideTab_Professions_c60", "Craft Profit", function() lib:SetSelected(LIB_TAB_ID) end)
	tabPage:HookScript("OnShow", function() side:SetChecked(true) end)
	tabPage:HookScript("OnHide", function() side:SetChecked(false) end)
end
local ahWatch = CreateFrame("Frame")
ahWatch:RegisterEvent("AUCTION_HOUSE_SHOW")
-- a moment later, so the tab comes after those of Auctionator and Writ Finder
ahWatch:SetScript("OnEvent", function() C_Timer.After(0.1, MakeAHTab) end)

SLASH_CRAFTPROFIT1 = "/cprofit"
SLASH_CRAFTPROFIT2 = "/craftprofit"
SlashCmdList.CRAFTPROFIT = function()
	-- at the auction house: its Crafting tab; elsewhere: the window
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if tabPage and lib and AuctionHouseFrame and AuctionHouseFrame:IsShown() then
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
	local ADDON_NAME, TITLE = "CraftProfit", "Craft Profit"
	local PREFIX = "CraftProfit"  -- addon message prefix (at most 16 characters)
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
