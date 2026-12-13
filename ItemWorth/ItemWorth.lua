-- Item Worth
-- What the items of all your characters are worth, and where they lie. The items come from
-- Syndicator (it remembers the bags, bank, mail and auctions of every character), the prices from
-- Auctionator (its scans), else the price a merchant pays for it. Soulbound items: merchant price.

local ADDON_NAME = ...
local CALLER = "Item Worth" -- our name for the Auctionator API

-- on restricted maps the game hides some values from addons ("secret" values)
local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

local function Money(copper)
	if not copper then return "|cff808080-|r" end
	return GetMoneyString(copper, true)
end

---------------------------------------------------------------------------
-- PRICES
---------------------------------------------------------------------------
local function AuctionPrice(link, itemID)
	local api = Auctionator and Auctionator.API and Auctionator.API.v1
	if not api then return nil end
	if api.GetAuctionPriceByItemLink and link then
		local ok, price = pcall(api.GetAuctionPriceByItemLink, CALLER, link)
		if ok and type(price) == "number" and price > 0 then return price end
	end
	if api.GetAuctionPriceByItemID and itemID then
		local ok, price = pcall(api.GetAuctionPriceByItemID, CALLER, itemID)
		if ok and type(price) == "number" and price > 0 then return price end
	end
end

local waiting -- items asked from the game: the list is drawn again a moment after they come
local RefreshList -- defined with the window

-- what a merchant pays for one (nil while the game has not loaded the item yet)
local function VendorPrice(link, itemID)
	local sell = select(11, C_Item.GetItemInfo(link or itemID))
	if sell == nil and C_Item.RequestLoadItemDataByID and itemID then
		C_Item.RequestLoadItemDataByID(itemID)
		if not waiting then
			waiting = true
			C_Timer.After(1, function() waiting = nil RefreshList() end)
		end
	end
	if sell and sell > 0 then return sell end
end

-- the name of an item whose saved link has none (asks the game for it, the list is drawn again)
local function ItemName(itemID)
	local name = C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
	if name then return name end
	VendorPrice(nil, itemID)
	return "item " .. tostring(itemID)
end

-- how many were on the auction house at Auctionator's last scan
local function Supply(itemID)
	local db = Auctionator and Auctionator.Database
	if not (db and db.GetPriceHistory) then return nil end
	local ok, history = pcall(db.GetPriceHistory, db, tostring(itemID))
	if not ok or type(history) ~= "table" or #history == 0 then return nil end
	return history[1].available
end

---------------------------------------------------------------------------
-- THE ITEMS of all characters, from Syndicator
---------------------------------------------------------------------------
-- returns items (key -> entry), the gold of each character and the list of characters;
-- an entry: { link, id, name, quality, bound, count, places = { [character] = { [place] = count } } }
local function Gather()
	local items, gold, chars = {}, {}, {}
	local api = Syndicator and Syndicator.API
	for _, fullName in ipairs(api.GetAllCharacters()) do
		local c = api.GetByCharacterFullName(fullName)
		local d = c and c.details
		if d and not (d.show and d.show.inventory == false) then
			local who = d.character or fullName
			chars[#chars + 1] = who
			gold[who] = c.money or 0
			local function Add(item, place)
				if not (item and item.itemLink and item.itemCount) then return end
				-- items with the same name are one line (gear of the same suffix too)
				-- (a link saved before the game knew the item has no name: then by its ID)
				local name = item.itemLink:match("%[(.-)%]")
				if not name or name == "" then name = nil end
				local key = (name or ("#" .. tostring(item.itemID))) .. (item.isBound and "#bound" or "")
				local e = items[key]
				if not e then
					e = { link = item.itemLink, id = item.itemID, name = name, quality = item.quality, bound = item.isBound, count = 0, places = {} }
					items[key] = e
				end
				e.count = e.count + item.itemCount
				local p = e.places[who] or {}
				e.places[who] = p
				p[place] = (p[place] or 0) + item.itemCount
			end
			for _, bag in pairs(c.bags or {}) do
				for _, item in pairs(bag) do Add(item, "bags") end
			end
			for _, bag in pairs(c.bank or {}) do
				for _, item in pairs(bag) do Add(item, "bank") end
			end
			for _, tab in pairs(c.bankTabs or {}) do
				for _, item in pairs(tab.slots or {}) do Add(item, "bank") end
			end
			for _, item in pairs(c.mail or {}) do Add(item, "mail") end
			for _, item in pairs(c.auctions or {}) do Add(item, "auctions") end
		end
	end
	return items, gold, chars
end

---------------------------------------------------------------------------
-- THE /worth WINDOW. Its content is a page: in a window of its own, or a tab of the petynkaddons
-- window (/paf) when that addon is installed.
---------------------------------------------------------------------------
local WIDTH, HEIGHT, INSET_TOP = 620, 480, -96

local window = CreateFrame("Frame", "ItemWorthWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(WIDTH, HEIGHT)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "ItemWorthWindow") -- Esc closes it
local portrait = (window.PortraitContainer and window.PortraitContainer.portrait) or window.portrait
if window.SetTitle then
	window:SetTitle("Item Worth")
elseif ItemWorthWindowTitleText then
	ItemWorthWindowTitleText:SetText("Item Worth")
end
if window.Inset then window.Inset:SetPoint("TOPLEFT", 4, INSET_TOP) end -- (in /paf: insetTop)

local page = CreateFrame("Frame", nil, window)
page:SetAllPoints()
local paf = PetynkAddons and PetynkAddons.AddTab
	and PetynkAddons.AddTab({ key = "ItemWorth", name = "Worth", title = "Item Worth", frame = page, width = WIDTH, height = HEIGHT, insetTop = INSET_TOP })

-- opens or closes it (show = nil: the other of the two)
local docked -- the page is on the Worth tab of the auction house (see the end of the file)
local ToggleAH -- opens that tab, when the auction house is open; returns true then

local function ToggleWindow(show)
	if show ~= false and ToggleAH and ToggleAH() then return end
	if show == nil then show = not page:IsVisible() end
	if paf then PetynkAddons.ShowTab("ItemWorth", show) else window:SetShown(show) end
end

-- middle click anywhere over the window closes it (switched on one frame after it opens,
-- so the middle click that opened it does not close it again)
page:SetScript("OnEvent", function(self, event, mouseButton)
	if mouseButton == "MiddleButton" and self:IsMouseOver() and not docked then ToggleWindow(false) end
end)

local function ButtonTip(button, title, text)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:AddLine(title)
		GameTooltip:AddLine(text, 1, 1, 1, true)
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- the sum at the top; the mouse over it shows each character
local summary = CreateFrame("Frame", nil, page)
summary:SetPoint("TOPLEFT", 62, -32)
summary:SetPoint("RIGHT", -16, 0)
summary:SetHeight(30)
summary.text = summary:CreateFontString(nil, "ARTWORK", "GameFontNormal")
summary.text:SetAllPoints()
summary.text:SetJustifyH("LEFT")
summary.text:SetJustifyV("TOP")
local perChar = {} -- filled by RefreshList: { name, items, gold }
summary:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:AddLine("Your characters (inventory value shown + cash)")
	for _, c in ipairs(perChar) do
		GameTooltip:AddDoubleLine(c.name, Money(c.items) .. "  +  " .. Money(c.gold), 1, 1, 1, 1, 1, 1)
	end
	GameTooltip:Show()
end)
summary:SetScript("OnLeave", function() GameTooltip:Hide() end)

local function Tick(x, label, tip, onClick)
	local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	box:SetSize(24, 24)
	box:SetPoint("TOPLEFT", x, -66)
	box.text = box.text or box.Text or box:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	box.text:ClearAllPoints()
	box.text:SetPoint("LEFT", box, "RIGHT", 2, 0)
	box.text:SetText(label)
	box:SetScript("OnClick", onClick)
	ButtonTip(box, label, tip)
	return box
end

local matsBox = Tick(60, "Materials Only", "Only trade goods (cloth, herbs, ore, leather...) and reagents.", function(self)
	ItemWorthDB.onlyMats = self:GetChecked() or nil
	RefreshList()
end)
local boundBox = Tick(200, "Include Soulbound", "Also the soulbound items. They cannot be sold on the auction house, so they count at the merchant price.", function(self)
	ItemWorthDB.showBound = self:GetChecked() or nil
	RefreshList()
end)

-- one character or all of them
local charMenu = CreateFrame("DropdownButton", nil, page, "WowStyle1DropdownTemplate")
charMenu:SetWidth(150)
charMenu:SetPoint("TOPLEFT", 330, -68)
charMenu:SetDefaultText("All Characters")
local menuReady

-- the characters Syndicator knows (not those hidden in it), by name
local function CharNames()
	local names = {}
	local api = Syndicator and Syndicator.API
	if not (api and api.GetAllCharacters) then return names end
	for _, fullName in ipairs(api.GetAllCharacters()) do
		local c = api.GetByCharacterFullName(fullName)
		local d = c and c.details
		if d and not (d.show and d.show.inventory == false) then names[#names + 1] = d.character or fullName end
	end
	table.sort(names)
	return names
end

local function SetupCharMenu()
	menuReady = true
	charMenu:SetupMenu(function(_, root)
		local function IsChosen(who) return ItemWorthDB.char == who end
		local function Choose(who)
			ItemWorthDB.char = who
			RefreshList()
		end
		root:CreateRadio("All Characters", function() return ItemWorthDB.char == nil end, function() Choose(nil) end)
		for _, who in ipairs(CharNames()) do
			root:CreateRadio(who, IsChosen, Choose, who)
		end
	end)
end

-- text filter: the item's name
local search = CreateFrame("EditBox", "ItemWorthSearch", page, "SearchBoxTemplate")
search:SetSize(120, 20)
search:SetPoint("TOPRIGHT", -16, -68)
search:SetAutoFocus(false)
search:HookScript("OnTextChanged", function() RefreshList() end)
ButtonTip(search, "Search", "Only the items whose name has this in it.")

local status = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
status:SetPoint("BOTTOMLEFT", 16, 10)
status:SetPoint("RIGHT", -16, 0)
status:SetJustifyH("LEFT")
status:SetWordWrap(false)

local C_NAME, C_COUNT, C_WHERE, C_EACH, C_TOTAL, C_SUPPLY = 4, 176, 222, 344, 434, 530
-- the columns are laid out for a list LAYOUT wide; the item name grows with a wider list (at the
-- auction house), the other columns keep their distance from the right edge
local LAYOUT = WIDTH - 50
local function FromRight(x, width) return LAYOUT - x - width end

-- the column headers; a click sorts by that column, a second click the other way round
local headers = {}
local function Header(x, width, key, text, tip, right)
	local h = CreateFrame("Button", nil, page)
	h:SetSize(width, 16)
	if x == C_NAME then
		h:SetPoint("TOPLEFT", 10 + x, INSET_TOP - 4)
		h:SetPoint("RIGHT", page, "RIGHT", -(32 + FromRight(x, width)), 0)
	else
		h:SetPoint("TOPRIGHT", -(32 + FromRight(x, width)), INSET_TOP - 4)
	end
	h.text = h:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	h.text:SetAllPoints()
	h.text:SetJustifyH(right and "RIGHT" or "LEFT")
	h.text:SetText(text)
	h:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	h.arrow = h:CreateTexture(nil, "OVERLAY")
	h.arrow:SetTexture("Interface\\Buttons\\UI-SortArrow")
	h.arrow:SetSize(9, 8)
	h:SetScript("OnClick", function()
		if ItemWorthDB.sortBy == key then
			ItemWorthDB.sortDesc = not ItemWorthDB.sortDesc or nil
		else
			-- numbers start with the biggest, names with A
			ItemWorthDB.sortBy, ItemWorthDB.sortDesc = key, (key ~= "name" and key ~= "where") or nil
		end
		RefreshList()
	end)
	ButtonTip(h, text, tip .. "\n\nClick: sort by this column, click again: the other way round.")
	h.key, h.right = key, right
	headers[#headers + 1] = h
end
Header(C_NAME, 168, "name", "Item", "The mouse over it: its tooltip, with where it lies (from Syndicator). Click: search for it at the auction house (Auctionator) · Shift + click: put it into the chat.")
Header(C_COUNT, 40, "count", "Qty", "Quantity: how many all your characters have.", true)
Header(C_WHERE, 118, "where", "Location", "Who has the most of it, and where (+2: two more places, the tooltip of the item shows them).")
Header(C_EACH, 86, "each", "Unit Value", "The value of one: Auctionator's auction house price, else (grey) what a merchant pays.", true)
Header(C_TOTAL, 92, "total", "Total Value", "Quantity x unit value.", true)
Header(C_SUPPLY, 40, "supply", "On AH", "How many were on the auction house at Auctionator's last scan. Few on it and many of yours: it may sell slowly or for less.", true)

local scroll = CreateFrame("ScrollFrame", "ItemWorthScroll", page, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, INSET_TOP - 22)
scroll:SetPoint("BOTTOMRIGHT", -32, 30)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(LAYOUT, 10)
scroll:SetScrollChild(content)
scroll:SetScript("OnSizeChanged", function(self, width) content:SetWidth(width) end)

local ROW = 20
local rows = {}

local function Cell(row, x, width, right)
	local fs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
	fs:SetPoint("RIGHT", -FromRight(x, width), 0)
	fs:SetSize(width, ROW - 2)
	fs:SetJustifyH(right and "RIGHT" or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetHeight(ROW)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)
	row:SetPoint("RIGHT", content, "RIGHT")
	-- the lighter bands behind the line: one per column, with a thin gap between them like between
	-- the lines (the gaps keep their distance from the right edge, like the columns)
	local gaps = { C_COUNT - 2, C_WHERE - 2, C_EACH - 2, C_TOTAL - 2, C_SUPPLY - 2 }
	for n = 0, #gaps do
		local band = row:CreateTexture(nil, "BACKGROUND")
		if n == 0 then
			band:SetPoint("TOPLEFT", 0, -1)
		else
			band:SetPoint("TOPLEFT", row, "TOPRIGHT", -(LAYOUT - gaps[n]) + 1, -1)
		end
		if n == #gaps then
			band:SetPoint("BOTTOMRIGHT", 0, 1)
		else
			band:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -(LAYOUT - gaps[n + 1]) - 1, 1)
		end
		band:SetColorTexture(1, 1, 1, 0.06)
	end

	row.name = CreateFrame("Button", nil, row)
	row.name:SetHeight(ROW - 2)
	row.name:SetPoint("LEFT", C_NAME, 0)
	row.name:SetPoint("RIGHT", -FromRight(C_NAME, 168), 0)
	row.name.text = row.name:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name.text:SetAllPoints()
	row.name.text:SetJustifyH("LEFT")
	row.name.text:SetWordWrap(false)
	row.name:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
	row.name:SetScript("OnEnter", function(self)
		local e = row.entry
		if not e then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetHyperlink(e.link) -- Syndicator adds where it lies to it
		GameTooltip:Show()
	end)
	row.name:SetScript("OnLeave", function() GameTooltip:Hide() end)
	row.name:SetScript("OnClick", function()
		local e = row.entry
		if not e then return end
		if IsShiftKeyDown() then
			if ChatEdit_InsertLink then ChatEdit_InsertLink(e.link) end
			return
		end
		local api = Auctionator and Auctionator.API and Auctionator.API.v1
		if api and api.MultiSearchExact and AuctionHouseFrame and AuctionHouseFrame:IsShown() then
			pcall(api.MultiSearchExact, CALLER, { e.name })
		end
	end)
	row.count = Cell(row, C_COUNT, 40, true)
	row.where = Cell(row, C_WHERE, 118)
	row.each = Cell(row, C_EACH, 86, true)
	row.total = Cell(row, C_TOTAL, 92, true)
	row.supply = Cell(row, C_SUPPLY, 40, true)
	rows[i] = row
	return row
end

local MATERIAL_CLASSES = { [5] = true, [7] = true } -- reagent, trade goods

RefreshList = function()
	if not page:IsVisible() then return end
	matsBox:SetChecked(ItemWorthDB.onlyMats and true or false)
	boundBox:SetChecked(ItemWorthDB.showBound and true or false)

	local sortBy, desc = ItemWorthDB.sortBy, ItemWorthDB.sortDesc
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

	if not (Syndicator and Syndicator.API and Syndicator.API.GetAllCharacters) then
		for _, row in ipairs(rows) do row:Hide() end
		summary.text:SetText("")
		status:SetText("|cffff4040This needs the addon Syndicator|r (it remembers the items of your characters).")
		return
	end

	local items, gold, chars = Gather()
	local filter = (search:GetText() or ""):lower():match("^%s*(.-)%s*$")
	-- one character chosen: only what that character has (a character no longer there: all)
	local only
	for _, who in ipairs(chars) do
		if who == ItemWorthDB.char then only = who end
	end
	if menuReady then charMenu:GenerateMenu() else SetupCharMenu() end

	local list, itemsTotal, charItems = {}, 0, {}
	for _, e in pairs(items) do
		e.name = e.name or ItemName(e.id)
		local show = true
		if e.bound and not ItemWorthDB.showBound then show = false end
		if show and ItemWorthDB.onlyMats then
			local classID = select(6, C_Item.GetItemInfoInstant(e.id))
			if not MATERIAL_CLASSES[classID] then show = false end
		end
		if show and only then show = e.places[only] ~= nil end
		if show and filter ~= "" and not e.name:lower():find(filter, 1, true) then show = false end
		if show then
			local count, best, bestN, more = 0, nil, 0, -1
			for who, p in pairs(e.places) do
				if not only or who == only then
					for place, n in pairs(p) do
						count = count + n
						more = more + 1
						if n > bestN then best, bestN = who .. " " .. place, n end
					end
				end
			end
			local each, vendor = nil, false
			if not e.bound then each = AuctionPrice(e.link, e.id) end
			if not each then each, vendor = VendorPrice(e.link, e.id), true end
			local row = { e = e, name = e.name, count = count, each = each, vendor = vendor,
				where = best and (best .. (more > 0 and (" |cff808080+" .. more .. "|r") or "")) or "",
				total = each and each * count, supply = (not e.bound) and Supply(e.id) or nil }
			list[#list + 1] = row
			itemsTotal = itemsTotal + (row.total or 0)
			if each then
				for who, p in pairs(e.places) do
					if not only or who == only then
						local n = 0
						for _, k in pairs(p) do n = n + k end
						charItems[who] = (charItems[who] or 0) + n * each
					end
				end
			end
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

	for i, r in ipairs(list) do
		local row = rows[i] or MakeRow(i)
		row.entry = r.e
		local color = r.e.quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[r.e.quality]
		row.name.text:SetText(color and (color.hex .. r.name .. "|r") or r.name)
		row.count:SetText(r.count)
		row.where:SetText(r.where)
		row.each:SetText(r.each and (r.vendor and ("|cff909090" .. GetMoneyString(r.each, true) .. "|r") or Money(r.each)) or Money(nil))
		row.total:SetText(Money(r.total))
		row.supply:SetText(r.supply or "")
		row:Show()
	end
	for i = #list + 1, #rows do rows[i]:Hide() end
	content:SetHeight(math.max(10, #list * ROW))

	-- the sum: items shown + gold (of the character searched for, or of all)
	local goldTotal = 0
	wipe(perChar)
	for _, who in ipairs(chars) do
		if not only or who == only then
			goldTotal = goldTotal + (gold[who] or 0)
			perChar[#perChar + 1] = { name = who, items = charItems[who] or 0, gold = gold[who] or 0 }
		end
	end
	table.sort(perChar, function(a, b) return a.items + a.gold > b.items + b.gold end)
	summary.text:SetText(("Inventory Value %s  +  Cash %s  =  Total Wealth |cffffffff%s|r\n|cff808080%s|r"):format(
		Money(itemsTotal), Money(goldTotal), Money(itemsTotal + goldTotal),
		only and ("only " .. only) or (#chars .. " Characters · Hover for Breakdown")))

	if not (Auctionator and Auctionator.API) then
		status:SetText("Auction house prices need Auctionator; now only merchant prices.")
	else
		status:SetText(("%d items shown. Prices: Auctionator's last scan, grey: merchant. Log in on a character once to count it."):format(#list))
	end
end

page:SetScript("OnShow", function(self)
	if portrait then SetPortraitTexture(portrait, "player") end
	C_Timer.After(0, function()
		if self:IsVisible() then self:RegisterEvent("GLOBAL_MOUSE_UP") end
	end)
	RefreshList()
end)
page:SetScript("OnHide", function(self)
	self:UnregisterEvent("GLOBAL_MOUSE_UP")
end)

---------------------------------------------------------------------------
-- START
---------------------------------------------------------------------------
local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg1)
	if arg1 ~= ADDON_NAME then return end
	ItemWorthDB = ItemWorthDB or {}
	if not ItemWorthDB.sortBy then ItemWorthDB.sortBy, ItemWorthDB.sortDesc = "total", true end -- the most worth first
end)

---------------------------------------------------------------------------
-- AN ICON TAB ON THE RIGHT SIDE of the auction house, under the ones of Writ Finder and Craft Profit
-- (the same code as theirs): the page moves there while it is open, and back after.
---------------------------------------------------------------------------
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

local LIB_TAB_ID = "ItemWorth"
local tabPage
local home = page:GetParent() -- the /paf window or our own one

local function Dock(toAH)
	if toAH then
		if page:IsVisible() then ToggleWindow(false) end -- not open twice
		docked = true
		page:SetParent(tabPage)
		page:ClearAllPoints()
		-- inside the auction house window: under its title, down to its money line
		page:SetPoint("TOPLEFT", AuctionHouseFrame, "TOPLEFT", 4, -2)
		page:SetPoint("BOTTOMRIGHT", AuctionHouseFrame, "BOTTOMRIGHT", -4, 0)
		status:SetPoint("BOTTOMLEFT", 200, 10) -- right of the money line of the auction house
		page:Show()
	else
		docked = nil
		page:SetParent(home)
		page:ClearAllPoints()
		page:SetAllPoints()
		status:SetPoint("BOTTOMLEFT", 16, 10)
		-- in /paf: shown when its tab is the chosen one; our own window has only this page
		page:SetShown(not paf or (PetynkAddons.CurrentTab and PetynkAddons.CurrentTab() == "ItemWorth") or false)
	end
	RefreshList()
end

local function MakeAHTab()
	if tabPage or not AuctionHouseFrame then return end
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if not lib or lib:DoesIDExist(LIB_TAB_ID) then return end
	tabPage = CreateFrame("Frame", "ItemWorthTabPage", AuctionHouseFrame)
	tabPage:SetAllPoints()
	tabPage:SetScript("OnShow", function() Dock(true) end)
	tabPage:SetScript("OnHide", function() Dock(false) end)
	lib:CreateTab(LIB_TAB_ID, tabPage, "Worth", "Item Worth")
	-- no button in the bottom row: the side icon opens the page
	local bottom = lib:GetButton(LIB_TAB_ID)
	bottom:SetWidth(1)
	bottom:Hide()
	-- a heap of gold coins
	local side = MakeSideTab("Interface/ICONS/INV_Misc_Coin_02", "Item Worth", function() lib:SetSelected(LIB_TAB_ID) end)
	tabPage:HookScript("OnShow", function() side:SetChecked(true) end)
	tabPage:HookScript("OnHide", function() side:SetChecked(false) end)
end
local ahWatch = CreateFrame("Frame")
ahWatch:RegisterEvent("AUCTION_HOUSE_SHOW")
-- a moment later, so the tab comes after those of Auctionator, Writ Finder and Craft Profit
ahWatch:SetScript("OnEvent", function() C_Timer.After(0.2, MakeAHTab) end)

-- at the auction house /worth (and the Open button of petynkaddons) opens its tab
ToggleAH = function()
	local lib = LibStub and LibStub("LibAHTab-1-0", true)
	if not (tabPage and lib and AuctionHouseFrame and AuctionHouseFrame:IsShown()) then return false end
	if tabPage:IsShown() then return true end
	lib:SetSelected(LIB_TAB_ID)
	return true
end

SLASH_ITEMWORTH1 = "/worth"
SLASH_ITEMWORTH2 = "/itemworth"
SlashCmdList.ITEMWORTH = function() ToggleWindow() end

---------------------------------------------------------------------------
-- NEW VERSION NOTICE (the same in all of these addons). Every copy of this addon in your guild and
-- in your group (party, raid) tells its version in a hidden addon message (players do not see
-- these). Who hears a newer one than its own gets ONE line in the chat. Who has a newer one and hears an older one tells its
-- version back, so the news reaches also those who log in later. Nothing is downloaded or run:
-- the message is read only as a version number, and the line in the chat is our own text.
-- The version is "## Version" in the .toc: raise it with every release.
---------------------------------------------------------------------------
do
	local ADDON_NAME, TITLE = "ItemWorth", "Item Worth"
	local PREFIX = "ItemWorth"    -- addon message prefix (at most 16 characters)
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
