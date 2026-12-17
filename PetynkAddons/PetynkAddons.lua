-- petynkaddons: one page in Options > AddOns for all the addons of this pack. Each addon has a
-- row: its name and version, what it does, and a button that opens its window (the same as its
-- slash command). An addon that is not installed or not enabled is grey. /paf opens the same in a
-- window of its own, that can be moved.

local ADDON_NAME = ...
local TITLE = "petynkaddons"

-- the addons of the pack: folder name, title, what it does, the slash command that opens it
-- (its SlashCmdList key), or nothing when it has no window
local ADDONS = {
	{ "BuffChecker", "Buff Checker", "Your own action bar whose buttons know whether their buff is on.", "/bc", "BUFFCHECKER" },
	{ "CooldownTracker", "Cooldown Tracker", "Long cooldowns (Mooncloth, transmutes, any spell or item) of all your characters, like the quest tracker.", "/cdt", "COOLDOWNTRACKER" },
	{ "CraftProfit", "Craft Profit", "Recipes of your professions by the profit of crafting them. Also an icon on the side of the auction house.", "/cprofit", "CRAFTPROFIT" },
	{ "CustomCounter", "Custom Counter", "How much you have of something (items, gold, currencies, skills, reputations) towards a goal.", "/cc", "CUSTOMCOUNTER" },
	{ "DisenchantTooltip", "Disenchant Tooltip", "Remembers what your disenchanted items turned into and shows it in their tooltip." },
	{ "FireBlast2IceLance", "Fire Blast 2 Ice Lance", "The Ice Lance icon instead of Fire Blast in Blizzard's Cooldown Manager." },
	{ "ItemWorth", "Item Worth", "What the items of all your characters are worth on the auction house, and where they lie (needs Syndicator). Also an icon on the side of the auction house.", "/worth", "ITEMWORTH" },
	{ "KillCounter", "Kill Counter", "How many of chosen mobs (or players) you have killed, like the quest tracker.", "/kc", "KILLCOUNTER" },
	{ "MailBank", "Mail Bank", "All items from your mailbox in one window, like one big bag. Opens at the mailbox." },
	{ "RestedTracker", "Rested Tracker", "Rested experience of all your characters and in how many days it is full, like the quest tracker.", "/rested", "RESTEDTRACKER" },
	{ "TownFPS", "Town FPS", "A lower frame rate limit while resting (towns full of players, inns), the normal one elsewhere.", fps = true },
	{ "WritFinder", "Writ Finder", "The cheapest Craftsman's Writs and Waylaid Crates on the auction house. Also an icon on the side of the auction house.", "/writs", "WRITFINDER" },
}

local function IsOn(name)
	return C_AddOns.IsAddOnLoaded(name)
end

---------------------------------------------------------------------------
-- THE ROWS: the same in the Options page and in the /paf window
---------------------------------------------------------------------------
local allRows = {}

-- the rows of all addons on parent, from under the frame "above" down, with x = left .. right
local function MakeRows(parent, above, gap, right)
	for i, a in ipairs(ADDONS) do
		local row = CreateFrame("Frame", nil, parent)
		row:SetHeight(40)
		row:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, i == 1 and gap or -6)
		row:SetPoint("RIGHT", parent, "RIGHT", right, 0)
		row.addon = a

		row.button = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
		row.button:SetSize(130, 22)
		row.button:SetPoint("RIGHT", row, "RIGHT", 0, 0)
		if a[4] then
			row.button:SetText("Open (" .. a[4] .. ")")
			row.button:SetScript("OnClick", function()
				local open = SlashCmdList[a[5]]
				if not open then return end
				if SettingsPanel and SettingsPanel:IsShown() then HideUIPanel(SettingsPanel) end
				open("")
			end)
		else
			row.button:Hide()
		end

		-- Town FPS: its settings right on the row (on / off, the limit in the world and in town).
		-- The numbers typed are kept in the boxes and saved with Save (or Enter).
		local rightEdge = row.button
		if a.fps then
			local function Fill()
				if not TownFPS then return end
				local world, town = TownFPS.Get() -- (not "TownFPS and TownFPS.Get()": that keeps only the first number)
				if world then row.world:SetText(tostring(world)) end
				if town then row.town:SetText(tostring(town)) end
			end
			local function Save()
				if TownFPS then TownFPS.Set(tonumber(row.world:GetText()), tonumber(row.town:GetText())) end
				row.world:ClearFocus()
				row.town:ClearFocus()
				Fill()
			end
			row.save = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
			row.save:SetSize(60, 22)
			row.save:SetPoint("RIGHT", row, "RIGHT", 0, 0)
			row.save:SetText("Save")
			row.save:SetScript("OnClick", Save)
			local function Box(label, anchor)
				local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
				box:SetSize(36, 20)
				box:SetPoint("RIGHT", anchor, "LEFT", -14, 0)
				box:SetAutoFocus(false)
				box:SetNumeric(true)
				box:SetMaxLetters(3)
				local text = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
				text:SetPoint("RIGHT", box, "LEFT", -8, 0)
				text:SetText(label)
				box.label = text
				box:SetScript("OnEnterPressed", Save)
				box:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
				return box
			end
			row.town = Box("Town", row.save)
			row.world = Box("World", row.town.label)
			row.on = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
			row.on:SetSize(24, 24)
			row.on:SetPoint("RIGHT", row.world.label, "LEFT", -30, 0)
			row.on.label = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
			row.on.label:SetPoint("LEFT", row.on, "RIGHT", 0, 0)
			row.on.label:SetText("On")
			row.on:SetScript("OnClick", function(self)
				if TownFPS then TownFPS.Set(nil, nil, self:GetChecked() and true or false) end
			end)
			row.fill = Fill
			rightEdge = row.on
		end

		row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
		row.ver = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		row.ver:SetPoint("BOTTOMLEFT", row.name, "BOTTOMRIGHT", 6, 0)
		row.notes = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.notes:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
		row.notes:SetPoint("RIGHT", rightEdge, "LEFT", -12, 0)
		row.notes:SetJustifyH("LEFT")
		row.notes:SetWordWrap(true)
		row.notes:SetText(a[3])

		allRows[#allRows + 1] = row
		above = row
	end
end

-- on or off can change only with a /reload, but the rows are cheap to fill each time they are shown
local function Refresh()
	for _, row in ipairs(allRows) do
		local a = row.addon
		local on = IsOn(a[1])
		row.name:SetText(a[2])
		row.name:SetTextColor((on and NORMAL_FONT_COLOR or GRAY_FONT_COLOR):GetRGB())
		local v = C_AddOns.GetAddOnMetadata(a[1], "Version")
		if on then
			row.ver:SetText(v and ("v" .. v) or "")
		elseif C_AddOns.DoesAddOnExist and not C_AddOns.DoesAddOnExist(a[1]) then
			row.ver:SetText("not installed")
		else
			row.ver:SetText("not enabled")
		end
		row.notes:SetTextColor((on and HIGHLIGHT_FONT_COLOR or GRAY_FONT_COLOR):GetRGB())
		row.button:SetEnabled(on and SlashCmdList[a[5] or ""] ~= nil)
		if a.fps then
			local api = on and TownFPS
			local outside, town, enabled = nil, nil, false
			if api then outside, town, enabled = api.Get() end
			row.on:SetChecked(enabled and true or false)
			row.on:SetEnabled(api and true or false)
			row.save:SetEnabled(api and true or false)
			row.world:SetEnabled(api and true or false)
			row.town:SetEnabled(api and true or false)
			if not (row.world:HasFocus() or row.town:HasFocus()) then row.fill() end
		end
	end
end

local VERSION_TEXT = "v" .. (C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?") .. "   /paf"

---------------------------------------------------------------------------
-- THE PAGE in Options > AddOns (to click to by hand)
---------------------------------------------------------------------------
local panel = CreateFrame("Frame")
panel.OnCommit = function() end
panel.OnDefault = function() end
panel.OnRefresh = function() end

local title = panel:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
title:SetPoint("TOPLEFT", 16, -16)
title:SetText(TITLE)
local version = panel:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
version:SetText(VERSION_TEXT)
MakeRows(panel, title, -18, -16)
panel:SetScript("OnShow", Refresh)

if Settings and Settings.RegisterCanvasLayoutCategory then
	local category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
	Settings.RegisterAddOnCategory(category)
end

---------------------------------------------------------------------------
-- THE /paf WINDOW: the same as the page, in a window of its own that can be moved (opening the
-- Options would open the game menu too, and lose your target). The first tab is the list; an
-- addon of the pack can add its window as another tab (PetynkAddons.AddTab).
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "PetynkAddonsWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(620, 120 + #ADDONS * 46) -- the list of the addons (the tabs change only the height)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "PetynkAddonsWindow") -- Esc closes it
local function SetTitle(text)
	if window.SetTitle then
		window:SetTitle(text)
	elseif PetynkAddonsWindowTitleText then
		PetynkAddonsWindowTitleText:SetText(text)
	end
end
local portrait = (window.PortraitContainer and window.PortraitContainer.portrait) or window.portrait

-- the first tab: the list of the addons
local home = CreateFrame("Frame", nil, window)
home:SetAllPoints()
local windowVersion = home:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
windowVersion:SetPoint("TOPLEFT", 66, -40)
windowVersion:SetText(VERSION_TEXT .. "   (also in Options > AddOns > " .. TITLE .. ")")
-- the rows start in the dark inset
local top = CreateFrame("Frame", nil, home)
top:SetSize(1, 1)
top:SetPoint("TOPLEFT", 20, -66)
MakeRows(home, top, -8, -20)
home:SetScript("OnShow", Refresh)

-- the tabs: { key, name, title, frame, width, height, insetTop, button }
local tabs = { { key = ADDON_NAME, name = "Addons", title = TITLE, frame = home, width = 620, height = 120 + #ADDONS * 46, insetTop = -60 } }
local current = 1

local function Select(i)
	current = i
	-- (a page another window has taken for a while, e.g. Item Worth at the auction house, is left alone)
	for j, tab in ipairs(tabs) do
		if tab.frame:GetParent() == window then tab.frame:SetShown(j == i) end
	end
	local tab = tabs[i]
	-- as wide as the widest tab, as high as this one; the bottom edge stays where it is, so the
	-- tabs under it do not move away from the mouse
	local width = 0
	for _, t in ipairs(tabs) do width = math.max(width, t.width) end
	local height = tab.height
	local left, bottom = window:GetLeft(), window:GetBottom()
	window:SetSize(width, height)
	if left and bottom then
		window:ClearAllPoints()
		window:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left, bottom)
	end
	if window.Inset then
		window.Inset:ClearAllPoints()
		window.Inset:SetPoint("TOPLEFT", 4, tab.insetTop)
		window.Inset:SetPoint("BOTTOMRIGHT", -6, tab.insetBottom or 26)
	end
	SetTitle(tab.title)
	if #tabs > 1 then PanelTemplates_SetTab(window, i) end
end

-- a tab button under the window, right of the previous one
local function MakeTabButton(i)
	local button = CreateFrame("Button", "PetynkAddonsWindowTab" .. i, window, "PanelTabButtonTemplate")
	button:SetID(i)
	button:SetText(tabs[i].name)
	if i == 1 then
		button:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 11, 2)
	else
		button:SetPoint("LEFT", tabs[i - 1].button, "RIGHT", 3, 0)
	end
	button:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)
		Select(i)
	end)
	PanelTemplates_TabResize(button, 0)
	tabs[i].button = button
end

window:SetScript("OnShow", function()
	if portrait then SetPortraitTexture(portrait, "player") end -- the player's face, as in the other addons
	Select(current)
end)

-- for the addons of the pack (they list PetynkAddons in "## OptionalDeps", so this is here first)
PetynkAddons = {}

-- AddTab{ key = folder name, name = text of the tab, title = of the window, frame, width, height,
-- insetTop = where the dark inset starts, insetBottom = where it ends (26 when not given) }:
-- the frame becomes a tab of the /paf window, as big as the window (made for a
-- ButtonFrameTemplate window of that size). Returns true.
function PetynkAddons.AddTab(info)
	tabs[#tabs + 1] = info
	info.frame:SetParent(window)
	info.frame:ClearAllPoints()
	info.frame:SetAllPoints()
	info.frame:Hide()
	if #tabs == 2 then MakeTabButton(1) end
	MakeTabButton(#tabs)
	PanelTemplates_SetNumTabs(window, #tabs)
	return true
end

-- CurrentTab(): the key of the tab shown (or last shown) in the /paf window
function PetynkAddons.CurrentTab()
	return tabs[current].key
end

-- ShowTab(key, show): opens the /paf window on that tab, or closes it (show = false)
function PetynkAddons.ShowTab(key, show)
	if show == false then
		window:Hide()
		return
	end
	for i, tab in ipairs(tabs) do
		if tab.key == key then current = i end
	end
	if window:IsShown() then Select(current) else window:Show() end
end

---------------------------------------------------------------------------
-- TRACKER COLUMNS: the trackers of the pack on the screen (Cooldowns, Counters, Kills, Rested)
-- snap together. A tracker dropped (Alt + drag) with its top edge just under another one joins
-- its column. In a column the folded-up trackers are on top and the open ones under them, so a
-- tracker always opens downwards; the one above grows, the ones under it move down.
-- Alt + drag the top one moves the whole column; any other one is taken out of the column while
-- dragged, and stays loose when dropped away from the others.
-- One open at a time (a tick on the Addons tab): opening a tracker of a column folds up the
-- others in it; Shift + click opens it and leaves the others as they are.
---------------------------------------------------------------------------
local SNAP = 30 -- how close (in points) the top edge must be dropped to the bottom of another tracker
local GAP = 4   -- space between two trackers of a column
local OPEN_GAP = 12 -- the same under a tracker without its window frame (its last line ends right at its edge)
local trackers = {} -- key -> { key, frame, button, collapsed(), setCollapsed(c), pads() }

-- PetynkAddonsDB = { snap = { key -> key of the tracker it was put under (the order of a column) },
--   colPos = { key of the first of a column -> { left, top } of the column }, accordion }
local function DB()
	PetynkAddonsDB = PetynkAddonsDB or {}
	local db = PetynkAddonsDB
	db.snap = db.snap or {}
	db.colPos = db.colPos or {}
	if db.accordion == nil then db.accordion = true end
	return db
end

-- the tracker it was put under (only when that one is there too)
local function Above(t)
	return trackers[DB().snap[t.key] or ""]
end

-- the first tracker of its column (the column's place is kept under its key)
local function Root(t)
	local seen = {}
	while Above(t) and not seen[t] do
		seen[t] = true
		t = Above(t)
	end
	return t
end

-- the trackers of a column in the order they were put together
local function Chain(root)
	local list, x, seen = { root }, root, { [root] = true }
	while x do
		local nextOne
		for _, t in pairs(trackers) do
			if t ~= root and Above(t) == x then nextOne = t break end
		end
		-- (a loop in the saved data, A under B under A, must not freeze the game)
		if not nextOne or seen[nextOne] then break end
		seen[nextOne] = true
		list[#list + 1] = nextOne
		x = nextOne
	end
	return list
end

-- the visible top edge of a tracker (with its window frame)
local function VisibleTop(t)
	local top = t.frame:GetTop()
	return top and top + select(1, t.pads())
end

-- puts the trackers of each column under each other: the folded-up ones first, then the open
-- ones; a hidden (or empty) tracker leaves no gap
local function Relayout()
	local db = DB()
	for _, root in pairs(trackers) do
		if not Above(root) then
			local chain = Chain(root)
			if #chain > 1 then
				local pos = db.colPos[root.key]
				if not pos then -- first time: where the first tracker stands now (the addon put it there)
					local left, top = root.frame:GetLeft(), VisibleTop(root)
					if left and top then
						pos = { left, top }
						db.colPos[root.key] = pos
					end
				end
				local shown = {}
				-- (one being dragged out of the column is left out: the others close the gap)
				for _, t in ipairs(chain) do
					if t.frame:IsShown() and not t.dragging and t.collapsed() then shown[#shown + 1] = t end
				end
				for _, t in ipairs(chain) do
					if t.frame:IsShown() and not t.dragging and not t.collapsed() then shown[#shown + 1] = t end
				end
				if pos then
					-- first all of them at the top of the column (this also cuts their old ties to each
					-- other: the game refuses a tie to a frame that is tied to this one), the hidden
					-- ones stay there unseen; then each shown one under the one before it
					for _, t in ipairs(chain) do
						t.first = nil
					end
					for _, t in ipairs(chain) do
						if not t.dragging then
							t.frame:ClearAllPoints()
							t.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos[1], pos[2] - select(1, t.pads()))
						end
					end
					for i = 2, #shown do
						local t, prev = shown[i], shown[i - 1]
						local _, bottom = prev.pads()
						t.frame:ClearAllPoints()
						t.frame:SetPoint("TOPLEFT", prev.frame, "BOTTOMLEFT", 0, -((prev.pads() > 0 and GAP or OPEN_GAP) + bottom + select(1, t.pads())))
					end
					;(shown[1] or root).first = true
				end
			end
		end
	end
end

-- takes a tracker out of its column: the one under it takes its place
local function Unsnap(key)
	local db = DB()
	local above = db.snap[key]
	for k, a in pairs(db.snap) do
		if a == key then
			db.snap[k] = above
			if not above and db.colPos[key] then db.colPos[k] = db.colPos[key] end -- it was the first: the next one keeps the place
		end
	end
	db.snap[key] = nil
	db.colPos[key] = nil
end

-- AddTracker{ key = folder name, frame = the tracker, button = the +/- of its top bar,
-- collapsed() = is it folded up, setCollapsed(c), pads() = room the window frame takes above and
-- under it (0, 0 without the frame) }: called by the addon after it has put its tracker in place
function PetynkAddons.AddTracker(info)
	trackers[info.key] = info
	info.frame:HookScript("OnShow", Relayout)
	info.frame:HookScript("OnHide", Relayout)
	-- Alt + drag of a tracker that is not the top one of a column: it alone is taken out, the
	-- others close the gap at once (the top one moves the whole column)
	hooksecurefunc(info.frame, "StartMoving", function()
		if not info.first and #Chain(Root(info)) > 1 then
			info.dragging = true
			Relayout()
		end
	end)
	if info.button then
		info.button:HookScript("OnClick", function()
			-- one open at a time: after the addon has opened it
			if DB().accordion and not IsShiftKeyDown() and not info.collapsed() then
				local root = Root(info)
				for _, t in pairs(trackers) do
					if t ~= info and Root(t) == root and not t.collapsed() then t.setCollapsed(true) end
				end
			end
			Relayout() -- open ones go under the folded-up ones
		end)
	end
	Relayout()
end

-- TrackerChanged(): a tracker turned its window frame on or off (its height and pads changed):
-- the columns are put together again, so they do not overlap
function PetynkAddons.TrackerChanged()
	Relayout()
end

-- TrackerDropped(key): the addon's tracker was dropped after Alt + drag (the addon has saved its
-- place). Close under another tracker: it goes right under it (also in its own column, to change
-- the order). The top one of a column dropped elsewhere: the column moves. Any other: it comes loose.
function PetynkAddons.TrackerDropped(key)
	local t = trackers[key]
	if not t then return end
	t.dragging = nil
	local db = DB()
	local root = Root(t)
	local wholeColumn = t.first and #Chain(root) > 1 -- the top one: the column moved with it
	local left, top = t.frame:GetLeft(), VisibleTop(t)
	-- the tracker it was dropped closest under (also in its own column, to change the order)
	local target, best
	if left and top then
		for _, o in pairs(trackers) do
			if o ~= t and o.frame:IsShown() and not (wholeColumn and Root(o) == root) then
				local _, oBottom = o.pads()
				local l, b = o.frame:GetLeft(), o.frame:GetBottom()
				local d = l and b and math.abs((b - oBottom) - top)
				if d and math.abs(l - left) <= SNAP and d <= SNAP and (not best or d < best) then target, best = o, d end
			end
		end
	end
	if target then
		-- out of where it was, and in right after the target (the one that was after it comes next)
		Unsnap(key)
		for k, a in pairs(db.snap) do
			if a == target.key then db.snap[k] = key end
		end
		db.snap[key] = target.key
	elseif wholeColumn then
		if left and top then db.colPos[root.key] = { left, top } end
	else
		Unsnap(key)
	end
	Relayout()
end

-- the tick on the Addons tab
local accordionBox = CreateFrame("CheckButton", nil, home, "UICheckButtonTemplate")
accordionBox:SetSize(24, 24)
accordionBox:SetPoint("BOTTOMLEFT", 10, 6)
accordionBox.label = home:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
accordionBox.label:SetPoint("LEFT", accordionBox, "RIGHT", 2, 0)
accordionBox.label:SetText("Trackers: one open at a time in a column (Shift + click opens more)")
accordionBox:SetScript("OnClick", function(self) DB().accordion = self:GetChecked() and true or false end)
accordionBox:SetScript("OnShow", function(self) self:SetChecked(DB().accordion) end)
local snapHint = home:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
snapHint:SetPoint("BOTTOMRIGHT", -16, 12)
snapHint:SetText("Alt + drag a tracker under another: they snap")

SLASH_PETYNKADDONS1 = "/paf"
SLASH_PETYNKADDONS2 = "/petynkaddons"
SlashCmdList.PETYNKADDONS = function()
	if window:IsShown() and current == 1 then
		window:Hide()
	else
		current = 1
		if window:IsShown() then Select(1) else window:Show() end
	end
end
