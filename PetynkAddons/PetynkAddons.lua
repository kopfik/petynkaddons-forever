-- petynkaddons: one page in Options > AddOns for all the addons of this pack. Each addon has a
-- row: its name and version, what it does, and a button that opens its window (the same as its
-- slash command). An addon that is not installed or not enabled is grey. /paf opens the page.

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
-- THE PAGE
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
version:SetText("v" .. (C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version") or "?") .. "   /paf")

local rows = {}
local above = title
for i, a in ipairs(ADDONS) do
	local row = CreateFrame("Frame", nil, panel)
	row:SetHeight(40)
	row:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, i == 1 and -18 or -6)
	row:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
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

	rows[i] = row
	above = row
end

-- on or off can change only with a /reload, but the page is cheap to fill each time it is shown
local function Refresh()
	for _, row in ipairs(rows) do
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
panel:SetScript("OnShow", Refresh)

local category
if Settings and Settings.RegisterCanvasLayoutCategory then
	category = Settings.RegisterCanvasLayoutCategory(panel, TITLE)
	Settings.RegisterAddOnCategory(category)
end

SLASH_PETYNKADDONS1 = "/paf"
SLASH_PETYNKADDONS2 = "/petynkaddons"
SlashCmdList.PETYNKADDONS = function()
	if category then Settings.OpenToCategory(category:GetID()) end
end
