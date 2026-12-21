-- CustomCounter - written entirely by AI (Claude), designed and tested in the game by the maintainer.
--
-- Counts what you choose - items in your bags, gold, currencies (emblems, tokens...), skills
-- (professions, weapon skills...) - towards a goal
-- you set, and shows it on the screen in the style of the quest tracker:
--     Frozen Orb
--       - 12/20 (60%)
-- /cc opens the list. The look and the window are the same as in Kill Counter.
--
-- Nothing is counted by the addon itself: the numbers are read from the game whenever they change
-- (items in the bags, money, currencies, skills), so they are always the real amounts of this character.

local TRACKER_WIDTH = 260            -- as wide as the quest tracker
local PAD_LEFT, PAD_RIGHT = 14, 13   -- space inside the optional window frame (as in Buff Checker)
local PAD_TOP, PAD_BOTTOM = 33, 14
local ROW = 28                       -- height of a line in the /cc window
local GOLD_ICON = "Interface\\MoneyFrame\\UI-GoldIcon"
local REP_ICON = "Interface\\Icons\\Achievement_Reputation_01" -- factions have no icon of their own

-- CustomCounterDB = {
--   chars[charKey] = { list = { { key, kind = "item" | "currency" | "gold" | "skill" | "rep", id, name, show, goal, left } ... } },
--   pos = tracker position, frame = window frame on, compact, hidden, collapsed, sectionCollapsed }
CustomCounterDB = CustomCounterDB
local me        -- CustomCounterDB.chars[charKey]
local RefreshList, UpdateTracker, ToggleWindow

local function Short(n)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- "12/20 (60%)"; under 10 % with one decimal (17/15,000 = 0.1 %), so the first steps show too.
-- left = the "left" tick of the line: "12/20 (8 left)" instead of the percent
local function GoalText(count, goal, left)
	if not goal then return Short(count) end
	if left then return Short(count) .. "/" .. Short(goal) .. " (" .. Short(goal - count) .. " left)" end
	local pct = count * 100 / goal
	pct = pct < 10 and string.format("%.1f", math.floor(pct * 10) / 10) or tostring(math.floor(pct))
	return Short(count) .. "/" .. Short(goal) .. " (" .. pct .. "%)"
end

local function CurrencyInfo(id)
	return C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(id)
end

-- a skill line of the Skills tab (Tailoring, Fishing, Swords...) by its skill ID
local function SkillInfo(id)
	return C_SkillInfo and C_SkillInfo.GetSkillLineInfoByID(id)
end

-- SKILL_ICONS: the icon of a profession by its skill ID. The game gives skills no icon; without a line
-- here the icon of the spell with the skill's name is used (that one can be wrong: "Tailoring" gave
-- the Enchanting icon). To add one: [skill ID] = "Interface\\Icons\\<icon name>".
local SKILL_ICONS = {
	[171] = "Interface\\Icons\\Trade_Alchemy",
	[164] = "Interface\\Icons\\Trade_BlackSmithing",
	[333] = "Interface\\Icons\\Trade_Engraving",               -- Enchanting
	[202] = "Interface\\Icons\\Trade_Engineering",
	[182] = "Interface\\Icons\\Trade_Herbalism",
	[165] = "Interface\\Icons\\Trade_LeatherWorking",
	[186] = "Interface\\Icons\\Trade_Mining",
	[393] = "Interface\\Icons\\INV_Misc_Pelt_Wolf_01",         -- Skinning
	[197] = "Interface\\Icons\\Trade_Tailoring",
	[755] = "Interface\\Icons\\INV_Misc_Gem_01",               -- Jewelcrafting
	[773] = "Interface\\Icons\\INV_Inscription_Tradeskill01",  -- Inscription
	[185] = "Interface\\Icons\\INV_Misc_Food_15",              -- Cooking
	[129] = "Interface\\Icons\\Spell_Holy_SealOfSacrifice",    -- First Aid
	[356] = "Interface\\Icons\\Trade_Fishing",
	[762] = "Interface\\Icons\\Ability_Mount_RidingHorse",     -- Riding
	-- weapon skills and Defense
	[173] = "Interface\\Icons\\INV_Weapon_ShortBlade_05",      -- Daggers
	[43] = "Interface\\Icons\\INV_Sword_27",                   -- Swords
	[55] = "Interface\\Icons\\INV_Sword_06",                   -- Two-Handed Swords
	[44] = "Interface\\Icons\\INV_Axe_01",                     -- Axes
	[172] = "Interface\\Icons\\INV_Axe_09",                    -- Two-Handed Axes
	[54] = "Interface\\Icons\\INV_Mace_01",                    -- Maces
	[160] = "Interface\\Icons\\INV_Mace_04",                   -- Two-Handed Maces
	[136] = "Interface\\Icons\\INV_Staff_08",                  -- Staves
	[229] = "Interface\\Icons\\INV_Spear_06",                  -- Polearms
	[45] = "Interface\\Icons\\INV_Weapon_Bow_05",              -- Bows
	[46] = "Interface\\Icons\\INV_Weapon_Rifle_01",            -- Guns
	[226] = "Interface\\Icons\\INV_Weapon_Crossbow_01",        -- Crossbows
	[176] = "Interface\\Icons\\INV_ThrowingKnife_02",          -- Thrown
	[228] = "Interface\\Icons\\INV_Wand_01",                   -- Wands
	[473] = "Interface\\Icons\\INV_Gauntlets_04",              -- Fist Weapons
	[162] = "Interface\\Icons\\INV_Gauntlets_04",              -- Unarmed
	[95] = "Interface\\Icons\\INV_Shield_06",                  -- Defense
}

-- the secondary professions (Cooking, First Aid, Fishing): shown under "Professions" too,
-- although the Skills tab has them under "Secondary Skills"
-- (by skill ID, and by name, as the IDs of the Forever client may differ)
local SECONDARY_PROFESSIONS = { [185] = true, [129] = true, [356] = true,
	["cooking"] = true, ["first aid"] = true, ["fishing"] = true }

-- a faction of the Reputation tab by its faction ID
local function RepInfo(id)
	return C_Reputation and C_Reputation.GetFactionDataByID(id)
end

-- the factions of the Reputation tab under their headers: { { header, name, factionID } ... }
-- (the factions under a folded header are left out by the game)
local function FactionList()
	local list, header = {}, nil
	if not C_Reputation then return list end
	for i = 1, C_Reputation.GetNumFactions() do
		local data = C_Reputation.GetFactionDataByIndex(i)
		if data and data.isHeader and not data.isHeaderWithRep then
			header = data.name
		elseif data and data.name and data.factionID and data.factionID > 0 then
			list[#list + 1] = { header = header, name = data.name, factionID = data.factionID }
		end
	end
	return list
end

-- a reputation as the game shows it: Honored 11,931/12,000 -> 11931, 12000, "Honored"
-- (at the top - Exalted - there is no next step: goal nil)
local function RepProgress(entry)
	local data = RepInfo(entry.id)
	if not data then return 0, nil, nil end
	local standing = GetText and GetText("FACTION_STANDING_LABEL" .. data.reaction, UnitSex("player"))
		or _G["FACTION_STANDING_LABEL" .. data.reaction]
	local width = data.nextReactionThreshold - data.currentReactionThreshold
	if width <= 0 then return 0, nil, standing end
	return data.currentStanding - data.currentReactionThreshold, width, standing
end

-- the goal of a line: the one typed in, for a reputation the next standing (fixed by the game)
local function GoalOf(entry)
	if entry.kind == "rep" then return select(2, RepProgress(entry)) end
	return entry.goal
end

-- the skills of the Skills tab under their headers: { { header, name, skillID } ... }
-- (the skills under a folded header are left out by the game)
local function SkillList()
	local list, header = {}, nil
	if not C_SkillInfo then return list end
	for i = 1, C_SkillInfo.GetNumSkillLines() do
		local info = C_SkillInfo.GetSkillLineInfo(i)
		if info and info.isHeader then
			header = info.name
		elseif info and info.name then
			list[#list + 1] = { header = header, name = info.name, skillID = info.skillID }
		end
	end
	return list
end

-- is this skill a profession (under the "Professions" header of the Skills tab, or a secondary one)? Remembered in the
-- line, so it stays right also while that header is folded.
local function IsProfession(entry)
	if entry.kind ~= "skill" then return false end
	local info = SkillInfo(entry.id)
	local name = (info and info.name) or entry.name
	if SECONDARY_PROFESSIONS[entry.id] or (name and SECONDARY_PROFESSIONS[name:lower()]) then return true end
	if entry.profession == nil then
		for _, skill in ipairs(SkillList()) do
			if skill.skillID == entry.id then
				entry.profession = (skill.header == (TRADE_SKILLS or "Professions") or skill.header == "Professions")
			end
		end
	end
	return entry.profession and true or false
end

-- how much of it this character has now: items in the bags, the currency, gold (whole gold coins)
local function Amount(entry)
	if entry.kind == "item" then
		return C_Item.GetItemCount(entry.id) or 0
	elseif entry.kind == "currency" then
		local info = CurrencyInfo(entry.id)
		return info and info.quantity or 0
	elseif entry.kind == "skill" then
		local info = SkillInfo(entry.id)
		return info and info.rank or 0
	elseif entry.kind == "rep" then
		return (RepProgress(entry))
	end
	return math.floor(GetMoney() / 10000)
end

-- the name, as the game tells it (an item's name may come a moment later: it is kept in entry.name)
local function NameOf(entry)
	if entry.kind == "item" then
		local name = C_Item.GetItemNameByID(entry.id)
		if name then entry.name = name end
		return entry.name or ("Item " .. entry.id)
	elseif entry.kind == "currency" then
		local info = CurrencyInfo(entry.id)
		if info and info.name and info.name ~= "" then entry.name = info.name end
		return entry.name or ("Currency " .. entry.id)
	elseif entry.kind == "skill" then
		local info = SkillInfo(entry.id)
		if info and info.name and info.name ~= "" then entry.name = info.name end
		return entry.name or ("Skill " .. entry.id)
	elseif entry.kind == "rep" then
		local data = RepInfo(entry.id)
		if data and data.name and data.name ~= "" then entry.name = data.name end
		return entry.name or ("Faction " .. entry.id)
	end
	return "Gold"
end

local function IconOf(entry)
	if entry.kind == "item" then
		return C_Item.GetItemIconByID(entry.id)
	elseif entry.kind == "currency" then
		local info = CurrencyInfo(entry.id)
		return info and info.iconFileID
	elseif entry.kind == "skill" then
		-- a skill has no icon of its own: from SKILL_ICONS, else the icon of the spell with its name
		if SKILL_ICONS[entry.id] then return SKILL_ICONS[entry.id] end
		local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(NameOf(entry))
		return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
	elseif entry.kind == "rep" then
		return REP_ICON
	end
	return GOLD_ICON
end

---------------------------------------------------------------------------
-- THE TRACKER ON THE SCREEN (looks like the quest tracker, as in Kill Counter)
---------------------------------------------------------------------------
local tracker = CreateFrame("Frame", "CustomCounterTracker", UIParent)
tracker:SetSize(TRACKER_WIDTH, 20)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -280, -460)
tracker:SetMovable(true)
tracker:SetClampedToScreen(true)
tracker:EnableMouse(false) -- takes the mouse only while Alt is held, so it never blocks clicks in the world

local function TrackerFont(name, fallback) return _G[name] and name or fallback end
local TITLE_COLOR = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }  -- the yellow of quest titles
local LINE_COLOR = { r = 0.8, g = 0.8, b = 0.8 }                    -- the grey-white of objectives
local DONE_COLOR = { r = 0.6, g = 0.6, b = 0.6 }                    -- a finished objective
local TOP_HEIGHT = 32        -- the "Custom Counter" bar (like "All Objectives")
local TOP_GAP = 6            -- space under it
local HEADER_HEIGHT = 25     -- room a section bar takes (headerHeight)
local SECTION_SPACING = 10   -- between two sections (moduleSpacing)
local BLOCK_X = 20           -- lines start this far right of the bars (blockOffsetX)
local FROM_HEADER_Y = 10     -- space under a section bar (fromHeaderOffsetY)
local LINE_SPACING = 4       -- between lines (lineSpacing)
local BLOCK_SPACING = 10     -- between two counters (fromBlockOffsetY)

-- a bar with a title and a +/- button; collapse/expand = the atlas names of the button's two states
local function MakeBar(height, atlas, text, collapse, expand, highlight, buttonX, buttonW, buttonH, onClick)
	local bar = CreateFrame("Frame", nil, tracker)
	bar:SetSize(TRACKER_WIDTH, height)
	bar.bg = bar:CreateTexture(nil, "BACKGROUND")
	bar.bg:SetAtlas(atlas, true)
	bar.bg:SetPoint("CENTER")
	bar.text = bar:CreateFontString(nil, "ARTWORK", TrackerFont("ObjectiveTrackerHeaderFont", "GameFontNormalMed2"))
	bar.text:SetPoint("LEFT", 7, 0)
	bar.text:SetText(text)
	bar.button = CreateFrame("Button", nil, bar)
	bar.button:SetSize(buttonW, buttonH)
	bar.button:SetPoint("RIGHT", buttonX, 0)
	bar.button:SetHighlightAtlas(highlight, "ADD")
	bar.button:SetScript("OnClick", function()
		PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
		onClick()
		UpdateTracker()
	end)
	bar.SetCollapsed = function(self, collapsed)
		local state = collapsed and expand or collapse
		self.button:SetNormalAtlas(state)
		self.button:SetPushedAtlas(state .. "-pressed")
	end
	return bar
end

-- top bar, like "All Objectives": folds up the whole tracker
local header = MakeBar(TOP_HEIGHT, "ui-questtracker-primary-objective-header", "Custom Counter",
	"ui-questtrackerbutton-collapse-all", "ui-questtrackerbutton-expand-all", "ui-questtrackerbutton-red-highlight", -1, 18, 19,
	function() CustomCounterDB.collapsed = not CustomCounterDB.collapsed or nil end)
header:SetPoint("TOPLEFT", 0, 0)
-- left of its - a button that switches between compact (one line each) and two lines (as in Rested Tracker)
header.compact = CreateFrame("Button", nil, header)
header.compact:SetSize(18, 19)
header.compact:SetPoint("RIGHT", header.button, "LEFT", -2, 0)
if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("ui-questtrackerbutton-filter") then
	header.compact:SetNormalAtlas("ui-questtrackerbutton-filter")
	header.compact:SetPushedAtlas("ui-questtrackerbutton-filter-pressed")
else
	header.compact:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton") -- (an older client)
end
header.compact:SetHighlightAtlas("ui-questtrackerbutton-red-highlight", "ADD")
header.compact:SetScript("OnClick", function()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	CustomCounterDB.compact = not CustomCounterDB.compact or nil
	UpdateTracker()
	if RefreshList then RefreshList() end
	if PetynkAddons and PetynkAddons.TrackerChanged then PetynkAddons.TrackerChanged() end
end)
header.compact:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(CustomCounterDB.compact and "Two lines each" or "Compact: one line each")
	GameTooltip:Show()
end)
header.compact:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- the sections, like "Quests": each folds up on its own
local SECTIONS = {
	{ key = "items", title = "Items", has = function(entry) return entry.kind == "item" end },
	{ key = "currencies", title = "Currencies", has = function(entry) return entry.kind == "currency" or entry.kind == "gold" end },
	{ key = "professions", title = "Professions", has = function(entry) return IsProfession(entry) end },
	{ key = "skills", title = "Skills", has = function(entry) return entry.kind == "skill" and not IsProfession(entry) end },
	{ key = "reputation", title = "Reputation", has = function(entry) return entry.kind == "rep" end },
}
for _, section in ipairs(SECTIONS) do
	section.bar = MakeBar(26, "UI-QuestTracker-Secondary-Objective-Header", section.title,
		"ui-questtrackerbutton-secondary-collapse", "ui-questtrackerbutton-secondary-expand", "ui-questtrackerbutton-yellow-highlight", 1, 16, 16,
		function()
			CustomCounterDB.sectionCollapsed = CustomCounterDB.sectionCollapsed or {}
			CustomCounterDB.sectionCollapsed[section.key] = not CustomCounterDB.sectionCollapsed[section.key] or nil
		end)
end

local lines = {} -- title (yellow) + count (grey-white) + icon

-- optional frame around the tracker: the same window frame as Buff Checker's
local border = CreateFrame("Frame", "CustomCounterFrame", tracker, "ButtonFrameTemplate")
border:SetFrameLevel(math.max(0, tracker:GetFrameLevel() - 1))
ButtonFrameTemplate_HidePortrait(border)
ButtonFrameTemplate_HideButtonBar(border)
if border.Inset then border.Inset:Hide() end
local BORDER_LAYOUT = {
	disableSharpening = true,
	TopLeftCorner = { layer = "OVERLAY", atlas = "UI-Frame-Metal-CornerTopLeft", x = -13, y = 16, },
	TopRightCorner = { layer = "OVERLAY", atlas = "UI-Frame-Metal-CornerTopRight", x = 4, y = 16, },
	BottomLeftCorner = { layer = "OVERLAY", atlas = "UI-Frame-Metal-CornerBottomLeft", x = -13, y = -3, },
	BottomRightCorner = { layer = "OVERLAY", atlas = "UI-Frame-Metal-CornerBottomRight", x = 4, y = -3, },
	TopEdge = { layer = "OVERLAY", atlas = "_UI-Frame-Metal-EdgeTop", x = 0, y = 0, x1 = 0, y1 = 0, },
	BottomEdge = { layer = "OVERLAY", atlas = "_UI-Frame-Metal-EdgeBottom", x = 0, y = 0, x1 = 0, y1 = 0, },
	LeftEdge = { layer = "OVERLAY", atlas = "!UI-Frame-Metal-EdgeLeft", x = 0, y = 0, x1 = 0, y1 = 0 },
	RightEdge = { layer = "OVERLAY", atlas = "!UI-Frame-Metal-EdgeRight", x = 0, y = 0, x1 = 0, y1 = 0, },
}
if border.Bg then border.Bg:Hide() end
if border.TopTileStreaks then border.TopTileStreaks:Hide() end
local flatBg = CreateFrame("Frame", nil, border, "FlatPanelBackgroundTemplate")
flatBg:SetFrameLevel(border:GetFrameLevel())
flatBg:SetPoint("TOPLEFT", 2, -3)
flatBg:SetPoint("BOTTOMRIGHT", -2, -3)
if border.NineSlice then
	border.NineSlice:SetPoint("BOTTOMRIGHT", 0, -5) -- the Forever client's bottom edge sits lower
	NineSliceUtil.ApplyLayout(border.NineSlice, BORDER_LAYOUT, border.NineSlice:GetFrameLayoutTextureKit())
end
-- the corner pictures are bigger than a small frame: cut each down to its half of the frame
local CORNERS = {
	TopLeftCorner = { left = true, top = true }, TopRightCorner = { top = true },
	BottomLeftCorner = { left = true }, BottomRightCorner = {},
}
local function FitCorners(width, height)
	local ns = border.NineSlice
	if not ns then return end
	local halfW, halfH = math.floor((width + 13 + 4) / 2), math.floor((height + 16 + 8) / 2)
	for key, side in pairs(CORNERS) do
		local piece = ns[key]
		local info = piece and C_Texture.GetAtlasInfo(BORDER_LAYOUT[key].atlas)
		if info then
			local w, h = math.min(info.width, halfW), math.min(info.height, halfH)
			local l, r, t, b = 0, 1, 0, 1
			if side.left then r = l + (r - l) * w / info.width else l = r - (r - l) * w / info.width end
			if side.top then b = t + (b - t) * h / info.height else t = b - (b - t) * h / info.height end
			piece:SetSize(w, h)
			piece:SetTexCoord(l, r, t, b)
		end
	end
end
border:Hide()
border.close = border.CloseButton
local titleBar = border.TitleContainer or border

border.gear = CreateFrame("Button", nil, titleBar, "UIPanelButtonTemplate")
border.gear:SetSize(30, 20)
border.gear:SetPoint("RIGHT", border.close, "LEFT", -2, 0)
border.gear.icon = border.gear:CreateTexture(nil, "OVERLAY")
border.gear.icon:SetTexture("Interface\\WorldMap\\GEAR_64GREY")
border.gear.icon:SetVertexColor(1, 0.82, 0)
border.gear.icon:SetPoint("CENTER")
border.gear.icon:SetSize(16, 16)
border.gear:SetScript("OnClick", function() ToggleWindow() end)
border.gear:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine("Custom Counter settings (/cc)")
	GameTooltip:Show()
end)
border.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

border.title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
border.title:SetPoint("TOPLEFT", border, "TOPLEFT", 8, -5)
border.title:SetPoint("RIGHT", border.gear, "LEFT", -4, 0)
border.title:SetJustifyH("CENTER")
border.title:SetWordWrap(false)
border.title:SetText("Custom Counter")

-- hides the counts on the screen (the lines keep their show ticks); the "Hide" tick in /cc,
-- /cc hide, /cc show and the X of the frame all go through here
local function SetHidden(hidden)
	CustomCounterDB.hidden = hidden or nil
	UpdateTracker()
	if RefreshList then RefreshList() end
end
border.close:SetScript("OnClick", function()
	SetHidden(true)
	print("Custom Counter: hidden - /cc show, or untick Hide in /cc, shows it again.")
end)

-- Alt+drag moves the tracker
local moving -- true while the tracker is being dragged
local function StartMove()
	if IsAltKeyDown() then
		moving = true
		tracker:StartMoving()
	end
end
local function StopMove()
	moving = nil
	tracker:StopMovingOrSizing()
	local point, _, relPoint, x, y = tracker:GetPoint()
	CustomCounterDB.pos = { point, relPoint, x, y }
	-- with petynkaddons: dropped under another tracker, it snaps to it
	if PetynkAddons and PetynkAddons.TrackerDropped then PetynkAddons.TrackerDropped("CustomCounter") end
end
-- middle click on the "Custom Counter" bar opens / closes the /cc window
header:EnableMouse(true)
header:SetScript("OnMouseUp", function(self, mouseButton)
	if mouseButton == "MiddleButton" then ToggleWindow() end
end)
for _, f in ipairs({ tracker, border, header }) do
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", StartMove)
	f:SetScript("OnDragStop", StopMove)
end
border:EnableMouse(true)

-- one counter: yellow name, under it "- count" (or "- count/goal (%)"); returns the new y
local n -- lines used so far
local function AddLine(entry, y)
	n = n + 1
	local line = lines[n]
	if not line then
		line = {}
		local font = TrackerFont("ObjectiveTrackerLineFont", "GameFontNormal")
		line.title = tracker:CreateFontString(nil, "ARTWORK", font)
		line.title:SetJustifyH("LEFT")
		line.title:SetWordWrap(false)
		line.title:SetTextColor(TITLE_COLOR.r, TITLE_COLOR.g, TITLE_COLOR.b)
		line.count = tracker:CreateFontString(nil, "ARTWORK", font)
		line.count:SetWidth(TRACKER_WIDTH - BLOCK_X)
		-- the icon of the item / currency left of the name
		line.icon = tracker:CreateTexture(nil, "ARTWORK")
		line.icon:SetSize(16, 16)
		line.icon:SetPoint("RIGHT", line.title, "LEFT", -2, 0)
		lines[n] = line
	end
	local count = Amount(entry)
	line.title:ClearAllPoints()
	line.title:SetPoint("TOPLEFT", BLOCK_X, y)
	line.title:SetText(NameOf(entry))
	line.count:ClearAllPoints()
	local compact = CustomCounterDB.compact
	if compact then
		-- compact: the count at the right end of the name's line, without the dash
		line.title:SetWidth(TRACKER_WIDTH - BLOCK_X - 100)
		line.count:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", 0, y)
		line.count:SetJustifyH("RIGHT")
	else
		line.title:SetWidth(TRACKER_WIDTH - BLOCK_X)
		line.count:SetPoint("TOPLEFT", line.title, "BOTTOMLEFT", 0, -LINE_SPACING)
		line.count:SetJustifyH("LEFT")
	end
	local goal = GoalOf(entry)
	-- a reputation: its standing before the numbers (not in compact: no room), "Exalted" alone at the top
	local standing = entry.kind == "rep" and select(3, RepProgress(entry)) or nil
	if goal and count >= goal then
		-- done, like a finished quest objective: green tick, grey text
		line.count:SetText("|A:common-icon-checkmark:12:12|a " .. Short(count) .. "/" .. Short(goal))
		line.count:SetTextColor(DONE_COLOR.r, DONE_COLOR.g, DONE_COLOR.b)
	elseif entry.kind == "rep" and not goal then
		line.count:SetText((compact and "" or (QUEST_DASH or "- ")) .. (standing or ""))
		line.count:SetTextColor(LINE_COLOR.r, LINE_COLOR.g, LINE_COLOR.b)
	else
		line.count:SetText((compact and "" or (QUEST_DASH or "- ")) .. ((standing and not compact) and (standing .. " ") or "")
			.. GoalText(count, goal, entry.left))
		line.count:SetTextColor(LINE_COLOR.r, LINE_COLOR.g, LINE_COLOR.b)
	end
	local icon = IconOf(entry)
	line.icon:SetTexture(icon)
	line.icon:SetShown(icon ~= nil)
	line.title:Show()
	line.count:Show()
	if compact then return y - line.title:GetStringHeight() - LINE_SPACING * 2 end
	return y - line.title:GetStringHeight() - LINE_SPACING - line.count:GetStringHeight() - BLOCK_SPACING
end

UpdateTracker = function()
	local framed = CustomCounterDB.frame
	local folded = CustomCounterDB.sectionCollapsed or {}
	-- with the window frame the top bar is left out (the frame has its own title) and cannot fold
	local collapsed = CustomCounterDB.collapsed and not framed
	header:SetShown(not framed)
	header:SetCollapsed(collapsed)
	local first = framed and 0 or -(TOP_HEIGHT + TOP_GAP) -- where the first section bar goes
	local y = first
	local total = 0
	n = 0
	for _, section in ipairs(SECTIONS) do
		local shown = {}
		for _, entry in ipairs(me and me.list or {}) do
			if entry.show ~= false and section.has(entry) then shown[#shown + 1] = entry end
		end
		total = total + #shown
		if #shown > 0 and not collapsed then
			if y ~= first then y = y - SECTION_SPACING end
			section.bar:ClearAllPoints()
			section.bar:SetPoint("TOPLEFT", 0, y)
			section.bar:SetCollapsed(folded[section.key])
			section.bar:Show()
			y = y - HEADER_HEIGHT
			if not folded[section.key] then
				y = y - FROM_HEADER_Y
				for _, entry in ipairs(shown) do y = AddLine(entry, y) end
				y = y + BLOCK_SPACING -- no gap after the last one
			end
		else
			section.bar:Hide()
		end
	end
	for i = n + 1, #lines do
		lines[i].title:Hide()
		lines[i].count:Hide()
		lines[i].icon:Hide()
	end
	local height = math.max(collapsed and TOP_HEIGHT or HEADER_HEIGHT, -y)
	tracker:SetHeight(height)
	if CustomCounterDB.hidden or total == 0 then
		tracker:Hide()
		return
	end
	tracker:Show()
	if framed then
		local width, h = TRACKER_WIDTH + PAD_LEFT + PAD_RIGHT, height + PAD_TOP + PAD_BOTTOM
		border:ClearAllPoints()
		border:SetPoint("TOPLEFT", tracker, "TOPLEFT", -PAD_LEFT, PAD_TOP)
		border:SetSize(width, h)
		FitCorners(width, h)
		border:Show()
	else
		border:Hide()
	end
end

---------------------------------------------------------------------------
-- THE /cc WINDOW
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "CustomCounterWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(610, 460)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "CustomCounterWindow") -- Esc closes it
local portrait = (window.PortraitContainer and window.PortraitContainer.portrait) or window.portrait
if window.SetTitle then
	window:SetTitle("Custom Counter")
elseif CustomCounterWindowTitleText then
	CustomCounterWindowTitleText:SetText("Custom Counter")
end

-- the content: a page as big as this window. With petynkaddons installed it is a tab of the
-- petynkaddons window (/paf) instead, and this window is not used.
local page = CreateFrame("Frame", nil, window)
page:SetAllPoints()
local paf = PetynkAddons and PetynkAddons.AddTab
	and PetynkAddons.AddTab({ key = "CustomCounter", name = "Counters", title = "Custom Counter", frame = page, width = 610, height = 460, insetTop = -60 })

-- opens or closes it (show = nil: the other of the two)
ToggleWindow = function(show)
	if show == nil then show = not page:IsVisible() end
	if paf then PetynkAddons.ShowTab("CustomCounter", show) else window:SetShown(show) end
end

-- middle click anywhere over the window closes it (switched on one frame after it opens,
-- so the middle click that opened it does not close it again)
page:SetScript("OnEvent", function(self, event, mouseButton)
	if mouseButton == "MiddleButton" and self:IsMouseOver() then ToggleWindow(false) end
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

-- top line: add gold (right of the portrait)
local addGoldButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
addGoldButton:SetSize(100, 22)
addGoldButton:SetPoint("TOPLEFT", 62, -32)
addGoldButton:SetText("Add gold")
ButtonTip(addGoldButton, "Add gold", "Counts the gold of this character (whole gold coins). Set a goal to see how far you are.")

-- a menu of all skills of the Skills tab (professions, secondary skills, weapon skills...)
local addSkillButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
addSkillButton:SetSize(100, 22)
addSkillButton:SetPoint("LEFT", addGoldButton, "RIGHT", 6, 0)
addSkillButton:SetText("Add skill")
ButtonTip(addSkillButton, "Add skill", "A menu of the skills of your Skills tab. Professions go to the \"Professions\" section on the screen, the rest to \"Skills\". "
	.. "Skills under a folded header in the Skills tab are not in the menu.")
local skillMenu = CreateFrame("Frame", "CustomCounterSkillMenu", UIParent, "UIDropDownMenuTemplate")

-- a menu of all factions of the Reputation tab
local addRepButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
addRepButton:SetSize(100, 22)
addRepButton:SetPoint("LEFT", addSkillButton, "RIGHT", 6, 0)
addRepButton:SetText("Add rep")
ButtonTip(addRepButton, "Add reputation", "A menu of the factions of your Reputation tab. The line shows the standing and the way to the next one, "
	.. "as the game does: Honored 11,931/12,000. Factions under a folded header in the Reputation tab are not in the menu.")
local repMenu = CreateFrame("Frame", "CustomCounterRepMenu", UIParent, "UIDropDownMenuTemplate")

-- search: shows only the lines whose name contains the typed text (the rest are only hidden in the list)
local search = CreateFrame("EditBox", nil, page, "SearchBoxTemplate")
search:SetSize(180, 22)
search:SetPoint("TOPRIGHT", -20, -32)
search:SetMaxLetters(40)
search:HookScript("OnTextChanged", function() RefreshList() end)

local message = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
message:SetPoint("TOPLEFT", 62, -62)
message:SetPoint("RIGHT", -16, 0)
message:SetJustifyH("LEFT")

local colShow = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colShow:SetPoint("TOPLEFT", 16, -80)
colShow:SetText("show")
local colHave = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colHave:SetPoint("TOPLEFT", 260, -80)
colHave:SetText("have")
local colGoal = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colGoal:SetPoint("TOPLEFT", 334, -80)
colGoal:SetText("goal")
local colLeft = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colLeft:SetPoint("TOPLEFT", 418, -80)
colLeft:SetText("left")

local scroll = CreateFrame("ScrollFrame", "CustomCounterScroll", page, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -94)
scroll:SetPoint("BOTTOMRIGHT", -32, 34)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(560, 10)
scroll:SetScrollChild(content)

-- first line of the list: add an item or a currency (as in Buff Checker / Kill Counter)
local addRow = CreateFrame("Frame", nil, content)
addRow:SetSize(560, 26)
addRow:SetPoint("TOPLEFT", 0, -1)
local addLabel = addRow:CreateFontString(nil, "ARTWORK", "GameFontNormal")
addLabel:SetPoint("LEFT", 4, 0)
addLabel:SetText("Add:")

local input = CreateFrame("EditBox", nil, addRow, "InputBoxTemplate")
input:SetSize(200, 22)
input:SetPoint("LEFT", addLabel, "RIGHT", 12, 0)
input:SetAutoFocus(false)
input:SetMaxLetters(255) -- room for a whole item link

local addButton = CreateFrame("Button", nil, addRow, "UIPanelButtonTemplate")
addButton:SetSize(60, 22)
addButton:SetPoint("LEFT", input, "RIGHT", 6, 0)
addButton:SetText("Add")
ButtonTip(addButton, "Add", "Click into the field, then Shift + click an item in your bags or a currency in the Currency tab. "
	.. "Or drag an item onto the field, or type an item ID (the number in the Wowhead URL), the name of an item in your bags, of a currency or of a skill (Tailoring, Fishing...), or \"gold\".")

local inputHint = addRow:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
inputHint:SetPoint("LEFT", addButton, "RIGHT", 8, 0)
inputHint:SetText("Shift + click an item, currency, skill")

local frameBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
frameBox:SetSize(24, 24)
frameBox:SetPoint("BOTTOMLEFT", 10, 6)
frameBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
frameBox.label:SetPoint("LEFT", frameBox, "RIGHT", 2, 0)
frameBox.label:SetText("Frame")
frameBox:SetScript("OnClick", function(self)
	CustomCounterDB.frame = self:GetChecked() or nil
	UpdateTracker()
	if PetynkAddons and PetynkAddons.TrackerChanged then PetynkAddons.TrackerChanged() end
end)
ButtonTip(frameBox, "Frame", "A window frame around the counts on the screen. Move them with Alt + drag.")

local compactBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
compactBox:SetSize(24, 24)
compactBox:SetPoint("LEFT", frameBox.label, "RIGHT", 16, 0)
compactBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
compactBox.label:SetPoint("LEFT", compactBox, "RIGHT", 2, 0)
compactBox.label:SetText("Compact")
compactBox:SetScript("OnClick", function(self)
	CustomCounterDB.compact = self:GetChecked() or nil
	UpdateTracker()
end)
ButtonTip(compactBox, "Compact", "The count on the same line as the name, at its right end.")

local hideBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
hideBox:SetSize(24, 24)
hideBox:SetPoint("LEFT", compactBox.label, "RIGHT", 16, 0)
hideBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
hideBox.label:SetPoint("LEFT", hideBox, "RIGHT", 2, 0)
hideBox.label:SetText("Hide")
hideBox:SetScript("OnClick", function(self) SetHidden(self:GetChecked()) end)
ButtonTip(hideBox, "Hide", "Hides the counts on the screen; the lines keep their show ticks. Same as /cc hide, /cc show shows them again.")

-- sorts the whole list by name, A to Z (the arrows can change it afterwards)
local sortButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
sortButton:SetSize(80, 22)
sortButton:SetPoint("LEFT", hideBox.label, "RIGHT", 20, 0)
sortButton:SetText("Sort A-Z")
sortButton:SetScript("OnClick", function()
	table.sort(me.list, function(a, b) return NameOf(a):lower() < NameOf(b):lower() end)
	UpdateTracker()
	RefreshList()
end)
ButtonTip(sortButton, "Sort A-Z", "Puts the list in alphabetical order. The arrows can change it afterwards.")

local moveHint = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
moveHint:SetPoint("BOTTOMRIGHT", -16, 12)
moveHint:SetText("Alt + drag moves the counts")

local rows = {}

-- the goal is saved to the line it was typed for: remembered when typing started, because the list
-- can move under the box meanwhile (an amount changes, a line is added...)
local function SaveGoal(box)
	local entry = box.editing or box:GetParent().entry
	box.editing = nil
	if not entry then return end
	local n = tonumber(box:GetText())
	entry.goal = (n and n > 0) and n or nil
	-- the box shows the goal of the line it belongs to now (the box may still count as focused here)
	local shown = box:GetParent().entry
	local goal = shown and GoalOf(shown)
	box:SetText(goal and tostring(goal) or "")
	UpdateTracker()
	RefreshList()
end

-- the up / down arrows of a line (as in Buff Checker)
local function ArrowButton(parent, direction)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(22, 22)
	b:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. direction .. "-Up")
	b:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. direction .. "-Down")
	b:SetDisabledTexture("Interface\\ChatFrame\\UI-ChatIcon-Scroll" .. direction .. "-Disabled")
	b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
	return b
end

-- moves a line one place up (-1) or down (1); the order is the order on the screen
local function Move(entry, step)
	for i, e in ipairs(me.list) do
		if e == entry then
			local j = i + step
			if me.list[j] then
				me.list[i], me.list[j] = me.list[j], me.list[i]
				UpdateTracker()
				RefreshList()
			end
			return
		end
	end
end

-- DRAG A LINE by its name up or down (as in Buff Checker): a gold line shows where it goes, near the
-- top or the bottom of the list it scrolls. Only among the shown lines, or among the not shown ones.
local Drag = {} -- Drag.row = the line being dragged
Drag.marker = content:CreateTexture(nil, "OVERLAY")
Drag.marker:SetColorTexture(1, 0.82, 0, 1)
Drag.marker:SetHeight(2)
Drag.marker:Hide()

-- where it would go now: the line under the mouse of the same part, before it (upper half) or after it
function Drag.Target()
	local from = Drag.row
	if not from then return end
	local _, y = GetCursorPosition()
	for _, r in ipairs(rows) do
		if r:IsShown() and r ~= from and r.entry and (r.entry.show ~= false) == (from.entry.show ~= false) then
			local top, bottom = r:GetTop(), r:GetBottom()
			local cy = y / r:GetEffectiveScale()
			if top and bottom and cy <= top + 1 and cy >= bottom - 1 then
				return r, cy < (top + bottom) / 2
			end
		end
	end
end

function Drag.Update()
	if not Drag.row then return end
	local _, y = GetCursorPosition()
	y = y / scroll:GetEffectiveScale()
	local top, bottom = scroll:GetTop(), scroll:GetBottom()
	if top and bottom then
		local step = (y > top - 16 and -6) or (y < bottom + 16 and 6) or 0
		if step ~= 0 then
			scroll:SetVerticalScroll(math.max(0, math.min(scroll:GetVerticalScrollRange(), scroll:GetVerticalScroll() + step)))
		end
	end
	local target, after = Drag.Target()
	Drag.marker:ClearAllPoints()
	if target then
		Drag.marker:SetPoint("LEFT", target, after and "BOTTOMLEFT" or "TOPLEFT", 0, 0)
		Drag.marker:SetPoint("RIGHT", target, after and "BOTTOMRIGHT" or "TOPRIGHT", 0, 0)
		Drag.marker:Show()
	else
		Drag.marker:Hide()
	end
end

function Drag.Start(row)
	if not (row.canDrag and row.entry and me) then return end
	GameTooltip:Hide()
	Drag.row = row
	row:SetAlpha(0.4)
	content:SetScript("OnUpdate", Drag.Update)
end

function Drag.Stop()
	local from = Drag.row
	if not from then return end
	local target, after = Drag.Target()
	Drag.row = nil
	content:SetScript("OnUpdate", nil)
	Drag.marker:Hide()
	from:SetAlpha(1)
	if not (target and me) then return end
	-- take the line out of the list and put it in again before / after the target
	local l, a, b = me.list
	for n, e in ipairs(l) do
		if e == from.entry then a = n elseif e == target.entry then b = n end
	end
	if not (a and b) then return end
	table.remove(l, a)
	if b > a then b = b - 1 end -- (one line less above it now)
	table.insert(l, after and b + 1 or b, from.entry)
	UpdateTracker()
	RefreshList()
end

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(560, ROW - 2)
	row:SetPoint("TOPLEFT", 0, -i * ROW) -- under the add line

	row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.box:SetSize(24, 24)
	row.box:SetPoint("LEFT", 2, 0)
	row.box:SetScript("OnClick", function(self)
		row.entry.show = self:GetChecked() and true or false
		UpdateTracker()
		RefreshList() -- the line moves to the shown / not shown lines
	end)

	-- the icon of the item / currency; the mouse over it shows the game's tooltip
	row.icon = CreateFrame("Frame", nil, row)
	row.icon:SetSize(20, 20)
	row.icon:SetPoint("LEFT", row.box, "RIGHT", 4, 0)
	row.icon.tex = row.icon:CreateTexture(nil, "ARTWORK")
	row.icon.tex:SetAllPoints()
	row.icon:SetScript("OnEnter", function(self)
		local entry = row.entry
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if entry.kind == "item" then
			GameTooltip:SetItemByID(entry.id)
		elseif entry.kind == "currency" then
			GameTooltip:SetCurrencyByID(entry.id)
		elseif entry.kind == "skill" then
			local info = SkillInfo(entry.id)
			GameTooltip:AddLine(NameOf(entry))
			if info then GameTooltip:AddLine(info.rank .. " / " .. info.maxRank, 1, 1, 1) end
			GameTooltip:AddLine("Skill ID " .. entry.id, 0.5, 0.5, 0.5) -- for SKILL_ICONS
		elseif entry.kind == "rep" then
			local count, goal, standing = RepProgress(entry)
			GameTooltip:AddLine(NameOf(entry))
			GameTooltip:AddLine((standing or "") .. (goal and ("  " .. Short(count) .. " / " .. Short(goal)) or ""), 1, 1, 1)
		else
			GameTooltip:AddLine("Gold")
			GameTooltip:AddLine(GetMoneyString and GetMoneyString(GetMoney()) or Short(Amount(entry)), 1, 1, 1)
		end
		GameTooltip:Show()
	end)
	row.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetWidth(190)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)

	-- drag the name to move the line (see Drag)
	row.grip = CreateFrame("Button", nil, row)
	row.grip:SetPoint("LEFT", row.name, "LEFT", 0, 0)
	row.grip:SetSize(190, ROW - 2)
	row.grip:RegisterForDrag("LeftButton")
	row.grip:SetScript("OnDragStart", function() Drag.Start(row) end)
	row.grip:SetScript("OnDragStop", Drag.Stop)

	row.count = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.count:SetPoint("LEFT", 250, 0)
	row.count:SetWidth(70)
	row.count:SetJustifyH("LEFT")

	row.goal = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
	row.goal:SetSize(70, 20)
	row.goal:SetPoint("LEFT", 330, 0)
	row.goal:SetAutoFocus(false)
	row.goal:SetNumeric(true)
	row.goal:SetMaxLetters(9)
	row.goal:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	row.goal:SetScript("OnEditFocusGained", function(self) self.editing = row.entry end)
	row.goal:SetScript("OnEditFocusLost", SaveGoal)
	ButtonTip(row.goal, "Goal", "How many you want to have. With a goal the count shows as 12/20 (60%). Empty = just the count.")

	-- "left": how many are still missing, in place of the percent (only with a goal)
	row.left = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.left:SetSize(24, 24)
	row.left:SetPoint("LEFT", 410, 0)
	row.left:SetScript("OnClick", function(self)
		row.entry.left = self:GetChecked() or nil
		UpdateTracker()
	end)
	row.left:SetMotionScriptsWhileDisabled(true)
	ButtonTip(row.left, "Left", "Shows how many are still missing instead of the percent: 707/900 (193 left). Needs a goal.")

	row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.remove:SetSize(60, 20)
	row.remove:SetPoint("RIGHT", 0, 0)
	row.remove:SetText("Remove")
	row.remove:SetScript("OnClick", function()
		for n, e in ipairs(me.list) do
			if e == row.entry then table.remove(me.list, n) break end
		end
		message:SetText("Removed " .. NameOf(row.entry) .. ".")
		UpdateTracker()
		RefreshList()
	end)
	ButtonTip(row.remove, "Remove", "Stops counting it (the goal is forgotten).")

	row.down = ArrowButton(row, "Down")
	row.down:SetPoint("RIGHT", row.remove, "LEFT", -6, 0)
	row.down:SetScript("OnClick", function() Move(row.entry, 1) end)
	row.up = ArrowButton(row, "Up")
	row.up:SetPoint("RIGHT", row.down, "LEFT", 0, 0)
	row.up:SetScript("OnClick", function() Move(row.entry, -1) end)

	rows[i] = row
	return row
end

-- the lines with the show tick always come first, then the ones without it (each keeps its order)
local function ShownFirst()
	local shown, hidden = {}, {}
	for _, e in ipairs(me.list) do
		if e.show ~= false then shown[#shown + 1] = e else hidden[#hidden + 1] = e end
	end
	for _, e in ipairs(hidden) do shown[#shown + 1] = e end
	me.list = shown
end

RefreshList = function()
	if not page:IsVisible() or not me then return end
	ShownFirst()
	-- the lines to show: all, or with a search only those whose name contains the text
	local find = strtrim(search:GetText() or ""):lower()
	local visible = me.list
	if find ~= "" then
		visible = {}
		for _, e in ipairs(me.list) do
			if NameOf(e):lower():find(find, 1, true) then visible[#visible + 1] = e end
		end
	end
	frameBox:SetChecked(CustomCounterDB.frame and true or false)
	compactBox:SetChecked(CustomCounterDB.compact and true or false)
	hideBox:SetChecked(CustomCounterDB.hidden and true or false)
	for i, entry in ipairs(visible) do
		local row = rows[i] or MakeRow(i)
		row.entry = entry
		row.box:SetChecked(entry.show ~= false)
		row.name:SetText(NameOf(entry))
		row.count:SetText(Short(Amount(entry)))
		row.icon.tex:SetTexture(IconOf(entry))
		-- a reputation's goal is the next standing, set by the game: shown, not editable
		local goal = GoalOf(entry)
		row.goal:SetEnabled(entry.kind ~= "rep")
		if not row.goal:HasFocus() then row.goal:SetText(goal and tostring(goal) or "") end
		row.left:SetChecked(entry.left and true or false)
		row.left:SetEnabled(goal ~= nil)
		-- the arrows move a line only among the shown ones, or among the not shown ones
		-- (not during a search: the neighbour in the list may be one that is not shown)
		local shown = entry.show ~= false
		local above, below = me.list[i - 1], me.list[i + 1]
		row.canDrag = find == "" -- (not during a search)
		row.up:SetEnabled(find == "" and above ~= nil and (above.show ~= false) == shown)
		row.down:SetEnabled(find == "" and below ~= nil and (below.show ~= false) == shown)
		row:Show()
	end
	for i = #visible + 1, #rows do rows[i]:Hide() end
	content:SetHeight((#visible + 1) * ROW)
	if #me.list == 0 then
		message:SetText("Nothing counted yet: click into Add:, then Shift + click an item in your bags.")
	elseif #visible == 0 then
		message:SetText("Nothing in the list matches \"" .. find .. "\".")
	elseif (message:GetText() or ""):find("^Nothing in the list matches") then
		message:SetText("") -- the search found something again
	end
end

-- adds a line: kind = "item" | "currency" | "gold" | "skill" | "rep"
local function AddEntry(kind, id)
	local key = kind == "gold" and "gold" or (kind .. ":" .. id)
	for _, e in ipairs(me.list) do
		if e.key == key then
			message:SetText(NameOf(e) .. " is already in the list.")
			return
		end
	end
	local entry = { key = key, kind = kind, id = id, show = true }
	table.insert(me.list, entry)
	if kind == "rep" then
		local count, goal, standing = RepProgress(entry)
		message:SetText("Added " .. NameOf(entry) .. " - " .. (standing or "") .. (goal and (" " .. Short(count) .. "/" .. Short(goal)) or "") .. ".")
	else
		message:SetText("Added " .. NameOf(entry) .. " - you have " .. Short(Amount(entry)) .. ". Set a goal in its line.")
	end
	UpdateTracker()
	RefreshList()
end
addGoldButton:SetScript("OnClick", function() AddEntry("gold") end)

UIDropDownMenu_Initialize(skillMenu, function()
	local header
	for _, skill in ipairs(SkillList()) do
		if skill.header ~= header then
			header = skill.header
			local title = UIDropDownMenu_CreateInfo()
			title.text, title.isTitle, title.notCheckable = header or "", true, true
			UIDropDownMenu_AddButton(title)
		end
		local info = UIDropDownMenu_CreateInfo()
		info.text, info.arg1, info.notCheckable = skill.name, skill.skillID, true
		info.func = function(_, id)
			CloseDropDownMenus()
			AddEntry("skill", id)
		end
		UIDropDownMenu_AddButton(info)
	end
end, "MENU")
addSkillButton:SetScript("OnClick", function(self)
	ToggleDropDownMenu(1, nil, skillMenu, self, 0, 0)
end)

UIDropDownMenu_Initialize(repMenu, function()
	local header
	for _, faction in ipairs(FactionList()) do
		if faction.header ~= header then
			header = faction.header
			local title = UIDropDownMenu_CreateInfo()
			title.text, title.isTitle, title.notCheckable = header or "", true, true
			UIDropDownMenu_AddButton(title)
		end
		local info = UIDropDownMenu_CreateInfo()
		info.text, info.arg1, info.notCheckable = faction.name, faction.factionID, true
		info.func = function(_, id)
			CloseDropDownMenus()
			AddEntry("rep", id)
		end
		UIDropDownMenu_AddButton(info)
	end
end, "MENU")
addRepButton:SetScript("OnClick", function(self)
	ToggleDropDownMenu(1, nil, repMenu, self, 0, 0)
end)

-- an item in the bags with this name -> its item ID
local function FindItemInBags(lname)
	if not C_Container then return end
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local info = C_Container.GetContainerItemInfo(bag, slot)
			local name = info and info.itemID and C_Item.GetItemNameByID(info.itemID)
			if name and name:lower() == lname then return info.itemID end
		end
	end
end

-- a currency with this name (from the Currency tab; folded headers hide theirs) -> its ID
local function FindCurrency(lname)
	if not C_CurrencyInfo then return end
	for i = 1, C_CurrencyInfo.GetCurrencyListSize() do
		local info = C_CurrencyInfo.GetCurrencyListInfo(i)
		if info and not info.isHeader and info.name and info.name:lower() == lname then
			return info.currencyID
		end
	end
end

-- a skill of the Skills tab with this name (folded headers hide theirs) -> its skill ID
local function FindSkill(lname)
	if not C_SkillInfo then return end
	for i = 1, C_SkillInfo.GetNumSkillLines() do
		local info = C_SkillInfo.GetSkillLineInfo(i)
		if info and not info.isHeader and info.name and info.name:lower() == lname then return info.skillID end
	end
end

-- adds what was typed, dropped or Shift-clicked into the field (and /cc add ...)
local function AddText(text)
	text = strtrim(text or "")
	if text == "" then return end
	local itemID = tonumber(text:match("|Hitem:(%d+)"))
	local currencyID = tonumber(text:match("|Hcurrency:(%d+)"))
	if itemID then return AddEntry("item", itemID) end
	if currencyID then return AddEntry("currency", currencyID) end
	-- any other link (a profession, a spell...): its name, "[Tailoring]" -> "Tailoring"
	text = text:match("|h%[(.-)%]|h") or text:match("^%[(.-)%]$") or text
	local lower = text:lower()
	if lower == "gold" then return AddEntry("gold") end
	local id = text:match("^%d+$") and tonumber(text)
	if id then
		if C_Item.GetItemInfoInstant(id) then return AddEntry("item", id) end
		message:SetText("|cffff4040There is no item with the ID " .. id .. ".|r")
		return
	end
	id = FindItemInBags(lower)
	if id then return AddEntry("item", id) end
	id = FindCurrency(lower)
	if id then return AddEntry("currency", id) end
	id = FindSkill(lower)
	if id then return AddEntry("skill", id) end
	for _, faction in ipairs(FactionList()) do
		if faction.name:lower() == lower then return AddEntry("rep", faction.factionID) end
	end
	message:SetText("|cffff4040No item \"" .. text .. "\" in your bags, and no currency, skill or faction of that name.|r")
end

local function AddTyped()
	AddText(input:GetText())
	input:SetText("")
	input:ClearFocus()
end
addButton:SetScript("OnClick", AddTyped)
input:SetScript("OnEnterPressed", AddTyped)

-- an item dragged from the bags onto the field
local function AddDropped()
	local kind, id = GetCursorInfo()
	if kind == "item" and id then
		ClearCursor()
		AddEntry("item", id)
	end
end
input:SetScript("OnReceiveDrag", AddDropped)
input:HookScript("OnMouseDown", function() if GetCursorInfo() then AddDropped() end end)

-- Shift + click on an item or a currency while the field has the cursor puts its link there
if ChatFrameUtil and ChatFrameUtil.InsertLink then
	hooksecurefunc(ChatFrameUtil, "InsertLink", function(link)
		if link and input:HasFocus() then input:SetText(link) end
	end)
end

window:SetScript("OnShow", function()
	if portrait then SetPortraitTexture(portrait, "player") end -- the player's face, as in Buff Checker
end)
page:SetScript("OnShow", function(self)
	message:SetText("")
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
local function LoadSettings()
	CustomCounterDB = CustomCounterDB or {}
	local db = CustomCounterDB
	db.chars = db.chars or {}
	-- one list per character, by name and surname
	local name, surname = UnitName("player")
	local charKey = (surname and surname ~= "") and (name .. " " .. surname) or name
	db.chars[charKey] = db.chars[charKey] or { list = {} }
	me = db.chars[charKey]
	if db.pos then
		tracker:ClearAllPoints()
		tracker:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
	end
	UpdateTracker()
	-- with petynkaddons the trackers of the pack snap together in columns (see PetynkAddons.AddTracker)
	if PetynkAddons and PetynkAddons.AddTracker then
		PetynkAddons.AddTracker({ key = "CustomCounter", frame = tracker, button = header.button,
			collapsed = function() return CustomCounterDB.collapsed and not CustomCounterDB.frame end,
			setCollapsed = function(c) CustomCounterDB.collapsed = c or nil; UpdateTracker() end,
			pads = function() if CustomCounterDB.frame then return PAD_TOP, PAD_BOTTOM end return 0, 0 end })
	end
end

-- the amounts change: read them again, once for a burst of events (several bag changes come as one
-- BAG_UPDATE_DELAYED, but item names and currencies can come in dozens at once, e.g. at the auction house)
local changeQueued
local function Changed()
	if not me or changeQueued then return end
	changeQueued = true
	C_Timer.After(0.1, function()
		changeQueued = nil
		UpdateTracker()
		RefreshList()
	end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("BAG_UPDATE_DELAYED")
events:RegisterEvent("PLAYER_MONEY")
events:RegisterEvent("CURRENCY_DISPLAY_UPDATE")
events:RegisterEvent("SKILL_LINES_CHANGED")
events:RegisterEvent("UPDATE_FACTION")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED") -- the name of an item came from the server
events:RegisterEvent("MODIFIER_STATE_CHANGED")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		LoadSettings()
	elseif event == "MODIFIER_STATE_CHANGED" then
		-- the tracker takes the mouse only while Alt is held (to be dragged); Alt let go during a drag
		-- ends the drag here (the mouse-up would not reach the tracker any more)
		if moving and not IsAltKeyDown() then StopMove() end
		tracker:EnableMouse(IsAltKeyDown())
	else
		Changed()
	end
end)

SLASH_CUSTOMCOUNTER1 = "/cc"
SLASH_CUSTOMCOUNTER2 = "/customcounter"
SlashCmdList.CUSTOMCOUNTER = function(msg)
	local cmd, rest = (msg or ""):match("^(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	-- /cc add <item link, item ID, name or gold> (usable in a macro)
	if cmd == "add" then
		AddText(rest)
		print("Custom Counter: " .. (message:GetText() or ""))
		return
	end
	-- /cc hide, /cc show = the "Hide" tick (usable in a macro)
	if cmd == "hide" or cmd == "show" then
		SetHidden(cmd == "hide")
		print("Custom Counter: " .. (CustomCounterDB.hidden and "hidden - /cc show shows it again." or "shown."))
		return
	end
	ToggleWindow()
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
	local ADDON_NAME, TITLE = "CustomCounter", "Custom Counter"
	local PREFIX = "CustomCounter"  -- addon message prefix (at most 16 characters)
	local REPO_URL = "https://github.com/kopfik/petynkaddons-forever"
	local MY_VERSION = (C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(ADDON_NAME, "Version")) or "0"
	local toldNewer          -- the newer version was already told in this session
	local lastSameHeard = {} -- channel -> when someone there last told the same version as ours (then we need not tell it)
	local replyQueued = {}   -- channel -> we are about to tell our version back there

	local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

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
