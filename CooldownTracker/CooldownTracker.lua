-- CooldownTracker - written entirely by AI (Claude), designed and tested in the game by the maintainer.
--
-- Follows long cooldowns - Mooncloth, transmutes and other profession cooldowns, and any spell or
-- item you add (Hearthstone, a trinket...) - on all your characters, and shows on the screen, in the
-- style of the quest tracker, when each will be ready:
--     Kopfik
--       Mooncloth
--         - 2d 14h
-- /cdt opens the list. The look and the window are the same as in Kill Counter and Custom Counter.
--
-- The time when a cooldown ends is saved (as a date and time), so a character that is not logged in
-- still shows its cooldowns - as they were when it was last online.
--
-- Profession cooldowns are found by themselves: those of the open profession window, and a recipe
-- crafted with a cooldown. Spells and items are added in the window.

local TRACKER_WIDTH = 260            -- as wide as the quest tracker
local PAD_LEFT, PAD_RIGHT = 14, 13   -- space inside the optional window frame (as in Buff Checker)
local PAD_TOP, PAD_BOTTOM = 33, 14
local ROW = 28                       -- height of a line in the /cdt window
local MIN_COOLDOWN = 60              -- shorter cooldowns of recipes are not followed (seconds)
local TICK = 10                      -- how often the times on the screen are updated (seconds)
local QUESTION_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- KNOWN_RECIPES: profession cooldowns put in the list as soon as the profession window shows that the
-- character knows them, even before their first use. Others are found when they are crafted.
-- (Spell IDs of the original game; the Forever client may use other ones - then they are found
-- only after crafting.) To add one: [spell ID] = true.
local KNOWN_RECIPES = {
	[18560] = true, -- Mooncloth
	[17187] = true, -- Transmute: Arcanite
	[11479] = true, -- Transmute: Iron to Gold
	[11480] = true, -- Transmute: Mithril to Truesilver
	[17559] = true, -- Transmute: Air to Fire
	[17560] = true, -- Transmute: Fire to Earth
	[17561] = true, -- Transmute: Earth to Water
	[17562] = true, -- Transmute: Water to Air
	[17563] = true, -- Transmute: Undeath to Water
	[17564] = true, -- Transmute: Water to Undeath
	[17565] = true, -- Transmute: Life to Earth
	[17566] = true, -- Transmute: Earth to Life
	[25146] = true, -- Transmute: Elemental Fire
}

-- CooldownTrackerDB = {
--   chars[charKey] = { class, list = { { key, kind = "spell" | "item", id, name, icon, recipe, ready, show, told } ... },
--                      removed = { [key] = true } },
--   pos = tracker position, frame = window frame on, compact, hidden, collapsed, charCollapsed, quiet }
-- ready = the date and time (time()) when the cooldown ends; 0 or the past = ready now
CooldownTrackerDB = CooldownTrackerDB
local me, myKey -- CooldownTrackerDB.chars[myKey]: this character
local RefreshList, UpdateTracker, ToggleWindow

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

-- "2d 14h", "14h 20m", "35m", "<1m"
local function TimeText(seconds)
	if seconds < 60 then return "<1m" end
	local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
	if d > 0 then return d .. "d " .. h .. "h" end
	if h > 0 then return h .. "h " .. m .. "m" end
	return m .. "m"
end

-- seconds until it is ready (0 = ready)
local function Left(entry)
	return math.max(0, (entry.ready or 0) - time())
end

-- the name, as the game tells it (an item's name may come a moment later: it is kept in entry.name)
local function NameOf(entry)
	if entry.kind == "item" then
		local name = C_Item.GetItemNameByID(entry.id)
		if name then entry.name = name end
		return entry.name or ("Item " .. entry.id)
	end
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(entry.id)
	if name and name ~= "" then entry.name = name end
	return entry.name or ("Spell " .. entry.id)
end

-- a recipe shows the icon of the item it makes (Mooncloth: the cloth, not the Tailoring spell's icon);
-- the item is found once and kept in entry.itemID
local function RecipeItem(entry)
	if not entry.itemID and C_TradeSkillUI and C_TradeSkillUI.GetRecipeSchematic then
		local ok, schematic = pcall(C_TradeSkillUI.GetRecipeSchematic, entry.id, false)
		if ok and schematic and schematic.outputItemID and schematic.outputItemID > 0 then
			entry.itemID = schematic.outputItemID
		end
	end
	return entry.itemID
end

local function IconOf(entry)
	local icon
	local itemID = entry.recipe and RecipeItem(entry)
	if itemID then
		icon = C_Item.GetItemIconByID(itemID)
	elseif entry.kind == "item" then
		icon = C_Item.GetItemIconByID(entry.id)
	else
		icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(entry.id)
	end
	if icon then entry.icon = icon end
	return entry.icon or QUESTION_ICON
end

-- the cooldown of the profession window: seconds left, or nil when it is ready
-- (a recipe with charges is ready while it has one)
local function RecipeCooldown(id)
	if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeCooldown) then return nil end
	local ok, cooldown, _, charges = pcall(C_TradeSkillUI.GetRecipeCooldown, id)
	if not ok or Secret(cooldown) or not cooldown or cooldown <= 0 then return nil end
	if charges and not Secret(charges) and charges > 0 then return nil end
	return cooldown
end

-- seconds left from the game's start + duration. A cooldown started before this login can come with
-- its start overflowed by 2^32 ms (it then showed 48 days): such a start is taken back by that much,
-- and what still makes no sense (more left than the whole cooldown) is not believed (nil).
local function LeftFrom(start, duration)
	local left = start + duration - GetTime()
	if left > duration then left = left - 2 ^ 32 / 1000 end
	if left > duration then return nil end
	return left
end

-- the cooldown the game tells now for a line of this character: seconds left, 0 = ready,
-- nil = the game does not know (then the saved time stays)
local function GameCooldown(entry)
	if entry.kind == "item" then
		local getCooldown = (C_Item and C_Item.GetItemCooldown) or (C_Container and C_Container.GetItemCooldown)
		if not getCooldown then return nil end
		local ok, start, duration = pcall(getCooldown, entry.id)
		if not ok or Secret(start) or Secret(duration) or not start then return nil end
		if start > 0 and duration > 1.5 then return LeftFrom(start, duration) end -- 1.5 s = the global cooldown
		return 0
	end
	if not (C_Spell and C_Spell.GetSpellCooldown) then return nil end
	local info = C_Spell.GetSpellCooldown(entry.id)
	if not info or Secret(info.startTime) or Secret(info.duration) then return nil end
	if info.isActive and info.duration > 1.5 then return LeftFrom(info.startTime, info.duration) end
	return 0
end

-- a saved ready time: "seconds left" -> the date and time; a new cooldown is told in the chat again when ready
local function SetLeft(entry, seconds)
	local ready = (seconds and seconds > 0) and (time() + math.floor(seconds + 0.5)) or 0
	if ready > time() then entry.told = nil end
	entry.ready = ready
end

-- reads the cooldowns of this character's lines from the game. A ready one in the game does not
-- clear a saved cooldown (the game may not know it yet just after login), except where the game
-- is sure: the profession window (sure = true).
local function ReadCooldowns()
	if not me then return end
	for _, entry in ipairs(me.list) do
		local left = GameCooldown(entry)
		if left and left > 0 then SetLeft(entry, left) end
	end
end

-- the colour of a character's name, by its class
local function CharColor(char)
	local color = char.class and (C_ClassColor and C_ClassColor.GetClassColor(char.class) or RAID_CLASS_COLORS[char.class])
	return color or NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
end

-- the characters to show: this one first, then the others by name
local function CharOrder()
	local keys = {}
	for key in pairs(CooldownTrackerDB.chars) do
		if key ~= myKey then keys[#keys + 1] = key end
	end
	table.sort(keys)
	if myKey then table.insert(keys, 1, myKey) end
	return keys
end

-- the lines of a character, the soonest ready first
local function Sorted(list)
	local sorted = {}
	for _, e in ipairs(list) do sorted[#sorted + 1] = e end
	table.sort(sorted, function(a, b)
		local la, lb = Left(a), Left(b)
		if la ~= lb then return la < lb end
		return NameOf(a):lower() < NameOf(b):lower()
	end)
	return sorted
end

---------------------------------------------------------------------------
-- THE TRACKER ON THE SCREEN (looks like the quest tracker, as in Kill Counter)
---------------------------------------------------------------------------
local tracker = CreateFrame("Frame", "CooldownTrackerTracker", UIParent)
tracker:SetSize(TRACKER_WIDTH, 20)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -280, -460)
tracker:SetMovable(true)
tracker:SetClampedToScreen(true)
tracker:EnableMouse(false) -- takes the mouse only while Alt is held, so it never blocks clicks in the world

local function TrackerFont(name, fallback) return _G[name] and name or fallback end
local TITLE_COLOR = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }  -- the yellow of quest titles
local LINE_COLOR = { r = 0.8, g = 0.8, b = 0.8 }                    -- the grey-white of objectives
local READY_COLOR = { r = 0.1, g = 1, b = 0.1 }                     -- ready: green
local TOP_HEIGHT = 32        -- the "Cooldowns" bar (like "All Objectives")
local TOP_GAP = 6            -- space under it
local HEADER_HEIGHT = 25     -- room a section bar takes (headerHeight)
local SECTION_SPACING = 10   -- between two sections (moduleSpacing)
local BLOCK_X = 20           -- lines start this far right of the bars (blockOffsetX)
local FROM_HEADER_Y = 10     -- space under a section bar (fromHeaderOffsetY)
local LINE_SPACING = 4       -- between lines (lineSpacing)
local BLOCK_SPACING = 10     -- between two cooldowns (fromBlockOffsetY)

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
		onClick(bar)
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
local header = MakeBar(TOP_HEIGHT, "ui-questtracker-primary-objective-header", "Cooldowns",
	"ui-questtrackerbutton-collapse-all", "ui-questtrackerbutton-expand-all", "ui-questtrackerbutton-red-highlight", -1, 18, 19,
	function() CooldownTrackerDB.collapsed = not CooldownTrackerDB.collapsed or nil end)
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
	CooldownTrackerDB.compact = not CooldownTrackerDB.compact or nil
	UpdateTracker()
	if RefreshList then RefreshList() end
	if PetynkAddons and PetynkAddons.TrackerChanged then PetynkAddons.TrackerChanged() end
end)
header.compact:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(CooldownTrackerDB.compact and "Two lines each" or "Compact: one line each")
	GameTooltip:Show()
end)
header.compact:SetScript("OnLeave", function() GameTooltip:Hide() end)

-- one section per character, like "Quests": each folds up on its own (made when needed)
local charBars = {}
local function CharBar(i)
	if not charBars[i] then
		charBars[i] = MakeBar(26, "UI-QuestTracker-Secondary-Objective-Header", "",
			"ui-questtrackerbutton-secondary-collapse", "ui-questtrackerbutton-secondary-expand", "ui-questtrackerbutton-yellow-highlight", 1, 16, 16,
			function(bar)
				CooldownTrackerDB.charCollapsed = CooldownTrackerDB.charCollapsed or {}
				CooldownTrackerDB.charCollapsed[bar.charKey] = not CooldownTrackerDB.charCollapsed[bar.charKey] or nil
			end)
	end
	return charBars[i]
end

local lines = {} -- title (yellow) + time (grey-white, green when ready) + icon

-- optional frame around the tracker: the same window frame as Buff Checker's
local border = CreateFrame("Frame", "CooldownTrackerFrame", tracker, "ButtonFrameTemplate")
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
	GameTooltip:AddLine("Cooldown Tracker settings (/cdt)")
	GameTooltip:Show()
end)
border.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

border.title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
border.title:SetPoint("TOPLEFT", border, "TOPLEFT", 8, -5)
border.title:SetPoint("RIGHT", border.gear, "LEFT", -4, 0)
border.title:SetJustifyH("CENTER")
border.title:SetWordWrap(false)
border.title:SetText("Cooldowns")

-- hides the cooldowns on the screen (the lines keep their show ticks); the "Hide" tick in /cdt,
-- /cdt hide, /cdt show and the X of the frame all go through here
local function SetHidden(hidden)
	CooldownTrackerDB.hidden = hidden or nil
	UpdateTracker()
	if RefreshList then RefreshList() end
end
border.close:SetScript("OnClick", function()
	SetHidden(true)
	print("Cooldown Tracker: hidden - /cdt show, or untick Hide in /cdt, shows it again.")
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
	CooldownTrackerDB.pos = { point, relPoint, x, y }
	-- with petynkaddons: dropped under another tracker, it snaps to it
	if PetynkAddons and PetynkAddons.TrackerDropped then PetynkAddons.TrackerDropped("CooldownTracker") end
end
-- middle click on the "Cooldowns" bar opens / closes the /cdt window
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

-- using an item from the tracker (Salt Shaker...) needs a secure button of the game. There is one: it is
-- put over the line under the mouse (out of combat only), not tied to the tracker the rest of the time,
-- so the tracker can still be moved and drawn again in combat.
tracker.use = CreateFrame("Button", "CooldownTrackerUseButton", UIParent, "SecureActionButtonTemplate")
tracker.use:Hide()
tracker.use:SetFrameStrata("HIGH")
tracker.use:RegisterForClicks("AnyUp", "AnyDown")
tracker.use:SetAttribute("type", "item")
tracker.use:RegisterForDrag("LeftButton")
tracker.use:SetScript("OnDragStart", StartMove)
tracker.use:SetScript("OnDragStop", StopMove)
tracker.use:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("Click: use " .. (C_Item.GetItemNameByID(self.itemID or 0) or "it"), 1, 1, 1)
	GameTooltip:Show()
end)
local function PutAwayUse()
	if InCombatLockdown() then return end
	tracker.use:Hide()
	tracker.use:ClearAllPoints()
end
tracker.use:SetScript("OnLeave", function() GameTooltip:Hide() PutAwayUse() end)
tracker.use:RegisterEvent("PLAYER_REGEN_DISABLED") -- (still allowed at that moment)
tracker.use:SetScript("OnEvent", PutAwayUse)

-- one cooldown: yellow name, under it "- 2d 14h" (or a green "Ready"); returns the new y
-- mine: a cooldown of this character (a click on a recipe opens it in the profession window, on an
-- item uses it)
local n -- lines used so far
local function AddLine(entry, y, mine)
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
		-- the icon of the spell / item left of the name
		line.icon = tracker:CreateTexture(nil, "ARTWORK")
		line.icon:SetSize(16, 16)
		line.icon:SetPoint("RIGHT", line.title, "LEFT", -2, 0)
		-- a recipe of this character: its icon and name take a click that opens it in the profession
		-- window (only there: the rest of the tracker never blocks clicks in the world)
		line.click = CreateFrame("Button", nil, tracker)
		line.click:SetPoint("TOPLEFT", line.icon, "TOPLEFT")
		line.click:SetPoint("BOTTOMRIGHT", line.title, "BOTTOMRIGHT")
		line.click:RegisterForDrag("LeftButton")
		line.click:SetScript("OnDragStart", StartMove)
		line.click:SetScript("OnDragStop", StopMove)
		line.click:SetScript("OnClick", function(self)
			if IsAltKeyDown() or InCombatLockdown() then return end
			if self.recipe and C_TradeSkillUI and C_TradeSkillUI.OpenRecipe then pcall(C_TradeSkillUI.OpenRecipe, self.recipe) end
		end)
		line.click:SetScript("OnEnter", function(self)
			if self.item then -- an item: the secure button over this line takes the click
				if InCombatLockdown() then return end
				local use = tracker.use
				use.itemID = self.item
				use:SetAttribute("item", "item:" .. self.item)
				-- (a secure button must not be anchored to the tracker: placed on the screen by numbers)
				local s = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
				use:ClearAllPoints()
				use:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", self:GetLeft() * s, self:GetBottom() * s)
				use:SetSize(self:GetWidth() * s, self:GetHeight() * s)
				use:Show()
				return
			end
			GameTooltip:SetOwner(self, "ANCHOR_LEFT")
			GameTooltip:AddLine("Click: open it in the profession window", 1, 1, 1)
			GameTooltip:Show()
		end)
		line.click:SetScript("OnLeave", function() GameTooltip:Hide() end)
		lines[n] = line
	end
	line.title:ClearAllPoints()
	line.title:SetPoint("TOPLEFT", BLOCK_X, y)
	line.title:SetText(NameOf(entry))
	line.count:ClearAllPoints()
	local compact = CooldownTrackerDB.compact
	if compact then
		-- compact: the time at the right end of the name's line, without the dash
		line.title:SetWidth(TRACKER_WIDTH - BLOCK_X - 70)
		line.count:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", 0, y)
		line.count:SetJustifyH("RIGHT")
	else
		line.title:SetWidth(TRACKER_WIDTH - BLOCK_X)
		line.count:SetPoint("TOPLEFT", line.title, "BOTTOMLEFT", 0, -LINE_SPACING)
		line.count:SetJustifyH("LEFT")
	end
	local dash = compact and "" or (QUEST_DASH or "- ")
	local left = Left(entry)
	if left == 0 then
		line.count:SetText(dash .. "|A:common-icon-checkmark:12:12|a Ready")
		line.count:SetTextColor(READY_COLOR.r, READY_COLOR.g, READY_COLOR.b)
	else
		line.count:SetText(dash .. TimeText(left))
		line.count:SetTextColor(LINE_COLOR.r, LINE_COLOR.g, LINE_COLOR.b)
	end
	line.icon:SetTexture(IconOf(entry))
	line.click.recipe = mine and entry.recipe and entry.id or nil
	line.click.item = mine and entry.kind == "item" and entry.id or nil
	line.click:SetShown((line.click.recipe or line.click.item) ~= nil)
	line.icon:Show()
	line.title:Show()
	line.count:Show()
	if compact then return y - line.title:GetStringHeight() - LINE_SPACING * 2 end
	return y - line.title:GetStringHeight() - LINE_SPACING - line.count:GetStringHeight() - BLOCK_SPACING
end

UpdateTracker = function()
	if not me then return end
	local framed = CooldownTrackerDB.frame
	local folded = CooldownTrackerDB.charCollapsed or {}
	-- with the window frame the top bar is left out (the frame has its own title) and cannot fold
	local collapsed = CooldownTrackerDB.collapsed and not framed
	header:SetShown(not framed)
	header:SetCollapsed(collapsed)
	local first = framed and 0 or -(TOP_HEIGHT + TOP_GAP) -- where the first section bar goes
	local y = first
	local total, bars = 0, 0
	n = 0
	for _, key in ipairs(CharOrder()) do
		local char = CooldownTrackerDB.chars[key]
		local shown = {}
		for _, entry in ipairs(Sorted(char.list)) do
			if entry.show ~= false then shown[#shown + 1] = entry end
		end
		total = total + #shown
		if #shown > 0 and not collapsed then
			bars = bars + 1
			local bar = CharBar(bars)
			bar.charKey = key
			if y ~= first then y = y - SECTION_SPACING end
			bar:ClearAllPoints()
			bar:SetPoint("TOPLEFT", 0, y)
			bar.text:SetText(key)
			local color = CharColor(char)
			bar.text:SetTextColor(color.r, color.g, color.b)
			bar:SetCollapsed(folded[key])
			bar:Show()
			y = y - HEADER_HEIGHT
			if not folded[key] then
				y = y - FROM_HEADER_Y
				for _, entry in ipairs(shown) do y = AddLine(entry, y, key == myKey) end
				y = y + BLOCK_SPACING -- no gap after the last one
			end
		end
	end
	for i = bars + 1, #charBars do charBars[i]:Hide() end
	for i = n + 1, #lines do
		lines[i].title:Hide()
		lines[i].count:Hide()
		lines[i].icon:Hide()
		lines[i].click:Hide()
	end
	local height = math.max(collapsed and TOP_HEIGHT or HEADER_HEIGHT, -y)
	tracker:SetHeight(height)
	if CooldownTrackerDB.hidden or total == 0 then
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
-- THE /cdt WINDOW
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "CooldownTrackerWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(560, 460)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "CooldownTrackerWindow") -- Esc closes it
local portrait = (window.PortraitContainer and window.PortraitContainer.portrait) or window.portrait
if window.SetTitle then
	window:SetTitle("Cooldown Tracker")
elseif CooldownTrackerWindowTitleText then
	CooldownTrackerWindowTitleText:SetText("Cooldown Tracker")
end

-- the content: a page as big as this window. With petynkaddons installed it is a tab of the
-- petynkaddons window (/paf) instead, and this window is not used.
local page = CreateFrame("Frame", nil, window)
page:SetAllPoints()
local paf = PetynkAddons and PetynkAddons.AddTab
	and PetynkAddons.AddTab({ key = "CooldownTracker", name = "Cooldowns", title = "Cooldown Tracker", frame = page, width = 560, height = 460, insetTop = -60 })

-- opens or closes it (show = nil: the other of the two)
ToggleWindow = function(show)
	if show == nil then show = not page:IsVisible() end
	if paf then PetynkAddons.ShowTab("CooldownTracker", show) else window:SetShown(show) end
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

local message = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
message:SetPoint("TOPLEFT", 62, -36)
message:SetPoint("RIGHT", -16, 0)
message:SetJustifyH("LEFT")
message:SetHeight(36)
message:SetJustifyV("TOP")

local colShow = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colShow:SetPoint("TOPLEFT", 16, -80)
colShow:SetText("show")
local colChar = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colChar:SetPoint("TOPLEFT", 250, -80)
colChar:SetText("character")
local colReady = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
colReady:SetPoint("TOPLEFT", 380, -80)
colReady:SetText("ready in")

local scroll = CreateFrame("ScrollFrame", "CooldownTrackerScroll", page, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -94)
scroll:SetPoint("BOTTOMRIGHT", -32, 34)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(510, 10)
scroll:SetScrollChild(content)

-- first line of the list: add a spell or an item (as in Custom Counter)
local addRow = CreateFrame("Frame", nil, content)
addRow:SetSize(510, 26)
addRow:SetPoint("TOPLEFT", 0, -1)
local addLabel = addRow:CreateFontString(nil, "ARTWORK", "GameFontNormal")
addLabel:SetPoint("LEFT", 4, 0)
addLabel:SetText("Add:")

local input = CreateFrame("EditBox", nil, addRow, "InputBoxTemplate")
input:SetSize(200, 22)
input:SetPoint("LEFT", addLabel, "RIGHT", 12, 0)
input:SetAutoFocus(false)
input:SetMaxLetters(255) -- room for a whole link

local addButton = CreateFrame("Button", nil, addRow, "UIPanelButtonTemplate")
addButton:SetSize(60, 22)
addButton:SetPoint("LEFT", input, "RIGHT", 6, 0)
addButton:SetText("Add")
ButtonTip(addButton, "Add", "Click into the field, then Shift + click a spell in your spellbook, an item in your bags or a recipe in the profession window. "
	.. "Or drag an item onto the field, or type an item ID (the number in the Wowhead URL) or the name of a spell you know or of an item in your bags.")

local inputHint = addRow:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
inputHint:SetPoint("LEFT", addButton, "RIGHT", 8, 0)
inputHint:SetText("Shift + click a spell, item, recipe")

local frameBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
frameBox:SetSize(24, 24)
frameBox:SetPoint("BOTTOMLEFT", 10, 6)
frameBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
frameBox.label:SetPoint("LEFT", frameBox, "RIGHT", 2, 0)
frameBox.label:SetText("Frame")
frameBox:SetScript("OnClick", function(self)
	CooldownTrackerDB.frame = self:GetChecked() or nil
	UpdateTracker()
	if PetynkAddons and PetynkAddons.TrackerChanged then PetynkAddons.TrackerChanged() end
end)
ButtonTip(frameBox, "Frame", "A window frame around the cooldowns on the screen. Move them with Alt + drag.")

local compactBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
compactBox:SetSize(24, 24)
compactBox:SetPoint("LEFT", frameBox.label, "RIGHT", 16, 0)
compactBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
compactBox.label:SetPoint("LEFT", compactBox, "RIGHT", 2, 0)
compactBox.label:SetText("Compact")
compactBox:SetScript("OnClick", function(self)
	CooldownTrackerDB.compact = self:GetChecked() or nil
	UpdateTracker()
end)
ButtonTip(compactBox, "Compact", "The time on the same line as the name, at its right end.")

local hideBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
hideBox:SetSize(24, 24)
hideBox:SetPoint("LEFT", compactBox.label, "RIGHT", 16, 0)
hideBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
hideBox.label:SetPoint("LEFT", hideBox, "RIGHT", 2, 0)
hideBox.label:SetText("Hide")
hideBox:SetScript("OnClick", function(self) SetHidden(self:GetChecked()) end)
ButtonTip(hideBox, "Hide", "Hides the cooldowns on the screen; the lines keep their show ticks. Same as /cdt hide, /cdt show shows them again.")

local chatBox = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
chatBox:SetSize(24, 24)
chatBox:SetPoint("LEFT", hideBox.label, "RIGHT", 16, 0)
chatBox.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
chatBox.label:SetPoint("LEFT", chatBox, "RIGHT", 2, 0)
chatBox.label:SetText("Chat when ready")
chatBox:SetScript("OnClick", function(self) CooldownTrackerDB.quiet = (not self:GetChecked()) or nil end)
ButtonTip(chatBox, "Chat when ready", "A line in the chat when a cooldown of any of your characters is ready (also those that got ready while you were away, after login).")

local moveHint = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
moveHint:SetPoint("BOTTOMRIGHT", -16, 12)
moveHint:SetText("Alt + drag moves them")

local rows = {}

-- removes a line; a profession cooldown removed by hand is not found by itself again
local function Remove(charKey, entry)
	local char = CooldownTrackerDB.chars[charKey]
	for i, e in ipairs(char.list) do
		if e == entry then table.remove(char.list, i) break end
	end
	if entry.recipe then
		char.removed = char.removed or {}
		char.removed[entry.key] = true
	end
	message:SetText("Removed " .. NameOf(entry) .. " (" .. charKey .. ").")
	UpdateTracker()
	RefreshList()
end

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(510, ROW - 2)
	row:SetPoint("TOPLEFT", 0, -i * ROW) -- under the add line

	row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.box:SetSize(24, 24)
	row.box:SetPoint("LEFT", 2, 0)
	row.box:SetScript("OnClick", function(self)
		row.entry.show = self:GetChecked() and true or false
		UpdateTracker()
	end)

	-- the icon of the spell / item; the mouse over it shows the game's tooltip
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
		else
			GameTooltip:SetSpellByID(entry.id)
		end
		GameTooltip:Show()
	end)
	row.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)

	row.name = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", 6, 0)
	row.name:SetWidth(200)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)

	row.char = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.char:SetPoint("LEFT", 240, 0)
	row.char:SetWidth(125)
	row.char:SetJustifyH("LEFT")
	row.char:SetWordWrap(false)

	row.time = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
	row.time:SetPoint("LEFT", 370, 0)
	row.time:SetWidth(70)
	row.time:SetJustifyH("LEFT")

	row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.remove:SetSize(60, 20)
	row.remove:SetPoint("RIGHT", 0, 0)
	row.remove:SetText("Remove")
	row.remove:SetScript("OnClick", function() Remove(row.charKey, row.entry) end)
	ButtonTip(row.remove, "Remove", "Stops following it. A profession cooldown removed here is not found by itself again (add it by hand to have it back).")

	rows[i] = row
	return row
end

RefreshList = function()
	if not page:IsVisible() or not me then return end
	frameBox:SetChecked(CooldownTrackerDB.frame and true or false)
	compactBox:SetChecked(CooldownTrackerDB.compact and true or false)
	hideBox:SetChecked(CooldownTrackerDB.hidden and true or false)
	chatBox:SetChecked(not CooldownTrackerDB.quiet)
	-- all characters, this one first; in each the soonest ready first
	local i = 0
	for _, key in ipairs(CharOrder()) do
		local char = CooldownTrackerDB.chars[key]
		local color = CharColor(char)
		for _, entry in ipairs(Sorted(char.list)) do
			i = i + 1
			local row = rows[i] or MakeRow(i)
			row.entry, row.charKey = entry, key
			row.box:SetChecked(entry.show ~= false)
			row.name:SetText(NameOf(entry))
			row.icon.tex:SetTexture(IconOf(entry))
			row.char:SetText(key)
			row.char:SetTextColor(color.r, color.g, color.b)
			local left = Left(entry)
			if left == 0 then
				row.time:SetText("Ready")
				row.time:SetTextColor(READY_COLOR.r, READY_COLOR.g, READY_COLOR.b)
			else
				row.time:SetText(TimeText(left))
				row.time:SetTextColor(1, 1, 1)
			end
			row:Show()
		end
	end
	for j = i + 1, #rows do rows[j]:Hide() end
	content:SetHeight((i + 1) * ROW)
	if i == 0 and (message:GetText() or "") == "" then
		message:SetText("Nothing followed yet. Open a profession window (its cooldowns are found by themselves), "
			.. "or click into Add: and Shift + click a spell or an item.")
	end
end

-- adds a line to this character: kind = "spell" | "item"; recipe = a profession cooldown
local function AddEntry(kind, id, recipe, quiet)
	local key = kind .. ":" .. id
	for _, e in ipairs(me.list) do
		if e.key == key then
			if not quiet then message:SetText(NameOf(e) .. " is already in the list.") end
			return e
		end
	end
	local entry = { key = key, kind = kind, id = id, show = true, recipe = recipe or nil, ready = 0, told = true }
	table.insert(me.list, entry)
	if me.removed then me.removed[key] = nil end
	local left = recipe and RecipeCooldown(id) or GameCooldown(entry)
	if left and left > 0 then SetLeft(entry, left) end
	if not quiet then
		message:SetText("Added " .. NameOf(entry) .. " - " .. (Left(entry) > 0 and ("ready in " .. TimeText(Left(entry))) or "ready now") .. ".")
	end
	UpdateTracker()
	RefreshList()
	return entry
end

-- a spell this character knows, by its name -> its spell ID
local function FindSpell(text)
	if not (C_Spell and C_Spell.GetSpellInfo) then return end
	local info = C_Spell.GetSpellInfo(text)
	return info and info.spellID
end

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

-- is this spell a recipe of a profession of this character?
local function IsRecipe(id)
	if not (C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo) then return false end
	local ok, info = pcall(C_TradeSkillUI.GetRecipeInfo, id)
	return ok and info ~= nil and info.learned and true or false
end

-- adds what was typed, dropped or Shift-clicked into the field (and /cdt add ...)
local function AddText(text)
	text = strtrim(text or "")
	if text == "" then return end
	local itemID = tonumber(text:match("|Hitem:(%d+)"))
	if itemID then return AddEntry("item", itemID) end
	-- a spell, or a recipe of the profession window
	local spellID = tonumber(text:match("|Hspell:(%d+)") or text:match("|Henchant:(%d+)"))
	if spellID then return AddEntry("spell", spellID, IsRecipe(spellID)) end
	-- any other link: its name, "[Mooncloth]" -> "Mooncloth"
	text = text:match("|h%[(.-)%]|h") or text:match("^%[(.-)%]$") or text
	local id = text:match("^%d+$") and tonumber(text)
	if id then
		if C_Item.GetItemInfoInstant(id) then return AddEntry("item", id) end
		message:SetText("|cffff4040There is no item with the ID " .. id .. ".|r")
		return
	end
	id = FindSpell(text)
	if id then return AddEntry("spell", id, IsRecipe(id)) end
	id = FindItemInBags(text:lower())
	if id then return AddEntry("item", id) end
	message:SetText("|cffff4040No spell \"" .. text .. "\" that you know, and no item of that name in your bags.|r")
end

local function AddTyped()
	AddText(input:GetText())
	input:SetText("")
	input:ClearFocus()
end
addButton:SetScript("OnClick", AddTyped)
input:SetScript("OnEnterPressed", AddTyped)

-- an item dragged from the bags (or a spell from the spellbook) onto the field
local function AddDropped()
	local kind, id, _, spellID = GetCursorInfo()
	if kind == "item" and id then
		ClearCursor()
		AddEntry("item", id)
	elseif kind == "spell" and (spellID or id) then
		ClearCursor()
		local sid = spellID or id
		AddEntry("spell", sid, IsRecipe(sid))
	end
end
input:SetScript("OnReceiveDrag", AddDropped)
input:HookScript("OnMouseDown", function() if GetCursorInfo() then AddDropped() end end)

-- Shift + click on a spell, item or recipe while the field has the cursor puts its link there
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
	ReadCooldowns()
	RefreshList()
end)
page:SetScript("OnHide", function(self)
	self:UnregisterEvent("GLOBAL_MOUSE_UP")
end)

---------------------------------------------------------------------------
-- FINDING PROFESSION COOLDOWNS BY THEMSELVES
---------------------------------------------------------------------------

-- the open profession window: its recipes with a cooldown (and the KNOWN_RECIPES the character
-- knows) go to the list; the window is sure about the time, so it also says when one is ready
local function ScanProfession()
	if not me or not C_TradeSkillUI then return end
	local ui = C_TradeSkillUI
	-- only this character's own profession (not a linked one, a guild's or an NPC's)
	if (ui.IsTradeSkillLinked and ui.IsTradeSkillLinked()) or (ui.IsTradeSkillGuild and ui.IsTradeSkillGuild())
		or (ui.IsNPCCrafting and ui.IsNPCCrafting()) then return end
	local getIDs = ui.GetAllRecipeIDs or ui.GetFilteredRecipeIDs
	if not getIDs then return end
	local ok, ids = pcall(getIDs)
	if not ok or type(ids) ~= "table" then return end
	local changed
	for _, id in ipairs(ids) do
		local key = "spell:" .. id
		local left = RecipeCooldown(id)
		local entry
		for _, e in ipairs(me.list) do
			if e.key == key then entry = e break end
		end
		if not entry and not (me.removed and me.removed[key])
			and ((left and left >= MIN_COOLDOWN) or (KNOWN_RECIPES[id] and IsRecipe(id))) then
			entry = AddEntry("spell", id, true, true)
			changed = true
		end
		if entry then
			entry.recipe = true
			local before = entry.ready
			SetLeft(entry, left)
			if entry.ready ~= before then changed = true end
		end
	end
	if changed then
		UpdateTracker()
		RefreshList()
	end
end

-- something was cast: a recipe that got a cooldown is added (and its time saved)
local function OnCast(spellID)
	if not me or Secret(spellID) or not spellID then return end
	-- the cooldown starts a moment after the cast
	C_Timer.After(1, function()
		local key = "spell:" .. spellID
		for _, e in ipairs(me.list) do
			if e.key == key then
				local left = (e.recipe and RecipeCooldown(spellID)) or GameCooldown(e)
				if left and left > 0 then SetLeft(e, left) end
				UpdateTracker()
				RefreshList()
				return
			end
		end
		if me.removed and me.removed[key] or not IsRecipe(spellID) then return end
		local left = RecipeCooldown(spellID)
		if not left then
			local info = C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(spellID)
			if info and not Secret(info.duration) and not Secret(info.startTime) and info.isActive then
				left = LeftFrom(info.startTime, info.duration)
			end
		end
		if left and left >= MIN_COOLDOWN then
			AddEntry("spell", spellID, true, true)
			print("Cooldown Tracker: now following " .. NameOf({ kind = "spell", id = spellID }) .. " - ready in " .. TimeText(left) .. ".")
		end
	end)
end

-- a line in the chat for each cooldown that got ready (also of the other characters)
local function TellReady()
	for _, key in ipairs(CharOrder()) do
		for _, entry in ipairs(CooldownTrackerDB.chars[key].list) do
			if not entry.told and Left(entry) == 0 then
				entry.told = true
				if not CooldownTrackerDB.quiet then
					print("|cff20ff20Cooldown Tracker:|r " .. NameOf(entry) .. " is ready (" .. key .. ").")
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- START
---------------------------------------------------------------------------
local function LoadSettings()
	CooldownTrackerDB = CooldownTrackerDB or {}
	local db = CooldownTrackerDB
	db.chars = db.chars or {}
	-- one list per character, by name and surname
	local name, surname = UnitName("player")
	myKey = (surname and surname ~= "") and (name .. " " .. surname) or name
	db.chars[myKey] = db.chars[myKey] or { list = {} }
	me = db.chars[myKey]
	me.class = select(2, UnitClass("player"))
	if db.pos then
		tracker:ClearAllPoints()
		tracker:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
	end
	ReadCooldowns()
	UpdateTracker()
	-- with petynkaddons the trackers of the pack snap together in columns (see PetynkAddons.AddTracker)
	if PetynkAddons and PetynkAddons.AddTracker then
		PetynkAddons.AddTracker({ key = "CooldownTracker", frame = tracker, button = header.button,
			collapsed = function() return CooldownTrackerDB.collapsed and not CooldownTrackerDB.frame end,
			setCollapsed = function(c) CooldownTrackerDB.collapsed = c or nil; UpdateTracker() end,
			pads = function() if CooldownTrackerDB.frame then return PAD_TOP, PAD_BOTTOM end return 0, 0 end })
	end
	-- the times go down: show them again now and then, and tell the ones that got ready
	C_Timer.NewTicker(TICK, function()
		TellReady()
		UpdateTracker()
		RefreshList()
	end)
	C_Timer.After(5, TellReady) -- after login: what got ready while you were away
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("TRADE_SKILL_SHOW")
events:RegisterEvent("TRADE_SKILL_LIST_UPDATE")
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("SPELL_UPDATE_COOLDOWN")
events:RegisterEvent("BAG_UPDATE_COOLDOWN")
events:RegisterEvent("GET_ITEM_INFO_RECEIVED") -- the name of an item came from the server
events:RegisterEvent("MODIFIER_STATE_CHANGED")
local readQueued
events:SetScript("OnEvent", function(self, event, arg1, arg2, arg3)
	if event == "PLAYER_LOGIN" then
		LoadSettings()
	elseif event == "MODIFIER_STATE_CHANGED" then
		-- the tracker takes the mouse only while Alt is held (to be dragged); Alt let go during a drag
		-- ends the drag here (the mouse-up would not reach the tracker any more)
		if moving and not IsAltKeyDown() then StopMove() end
		tracker:EnableMouse(IsAltKeyDown())
	elseif event == "TRADE_SKILL_SHOW" or event == "TRADE_SKILL_LIST_UPDATE" then
		ScanProfession()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if not Secret(arg1) and arg1 == "player" then OnCast(arg3) end
	elseif me and not readQueued then
		-- cooldowns changed: read them again, once for a burst of events
		readQueued = true
		C_Timer.After(0.5, function()
			readQueued = nil
			ReadCooldowns()
			UpdateTracker()
			RefreshList()
		end)
	end
end)

SLASH_COOLDOWNTRACKER1 = "/cdt"
SLASH_COOLDOWNTRACKER2 = "/cooldowntracker"
SlashCmdList.COOLDOWNTRACKER = function(msg)
	local cmd, rest = (msg or ""):match("^(%S*)%s*(.-)%s*$")
	cmd = cmd:lower()
	-- /cdt add <spell or item link, item ID or name> (usable in a macro)
	if cmd == "add" then
		AddText(rest)
		print("Cooldown Tracker: " .. (message:GetText() or ""))
		return
	end
	-- /cdt hide, /cdt show = the "Hide" tick (usable in a macro)
	if cmd == "hide" or cmd == "show" then
		SetHidden(cmd == "hide")
		print("Cooldown Tracker: " .. (CooldownTrackerDB.hidden and "hidden - /cdt show shows it again." or "shown."))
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
	local ADDON_NAME, TITLE = "CooldownTracker", "Cooldown Tracker"
	local PREFIX = "CooldownTracker"  -- addon message prefix (at most 16 characters)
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
