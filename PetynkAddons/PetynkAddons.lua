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
	{ "KillCounter", "Kill Counter", "How many of chosen mobs (or players) you have killed, like the quest tracker.", "/kc", "KILLCOUNTER" },
	{ "MailBank", "Mail Bank", "All items from your mailbox in one window, like one big bag. Opens at the mailbox." },
	{ "RestedTracker", "Rested Tracker", "Rested experience of all your characters and in how many days it is full, like the quest tracker.", "/rested", "RESTEDTRACKER" },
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

		row.name = row:CreateFontString(nil, "ARTWORK", "GameFontNormal")
		row.name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)
		row.ver = row:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
		row.ver:SetPoint("BOTTOMLEFT", row.name, "BOTTOMRIGHT", 6, 0)
		row.notes = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
		row.notes:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -4)
		row.notes:SetPoint("RIGHT", row.button, "LEFT", -12, 0)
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
	for j, tab in ipairs(tabs) do tab.frame:SetShown(j == i) end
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
