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
-- Options would open the game menu too, and lose your target)
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "PetynkAddonsWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(620, 120 + #ADDONS * 46)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "PetynkAddonsWindow") -- Esc closes it
if window.SetTitle then
	window:SetTitle(TITLE)
elseif PetynkAddonsWindowTitleText then
	PetynkAddonsWindowTitleText:SetText(TITLE)
end
local portrait = (window.PortraitContainer and window.PortraitContainer.portrait) or window.portrait

local windowVersion = window:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
windowVersion:SetPoint("TOPLEFT", 66, -40)
windowVersion:SetText(VERSION_TEXT .. "   (also in Options > AddOns > " .. TITLE .. ")")
-- the rows start in the dark inset
local top = CreateFrame("Frame", nil, window)
top:SetSize(1, 1)
top:SetPoint("TOPLEFT", 20, -66)
MakeRows(window, top, -8, -20)
window:SetScript("OnShow", function()
	if portrait then SetPortraitTexture(portrait, "player") end -- the player's face, as in the other addons
	Refresh()
end)

SLASH_PETYNKADDONS1 = "/paf"
SLASH_PETYNKADDONS2 = "/petynkaddons"
SlashCmdList.PETYNKADDONS = function()
	window:SetShown(not window:IsShown())
end
