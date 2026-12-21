-- RestedTracker - written entirely by AI (Claude), designed and tested in the game by the maintainer.
--
-- How much rested experience each of your characters has, and in how many days it is full.
-- Shows it on the screen in the style of the quest tracker (as Cooldown Tracker does):
--     42 Kopfik
--       - 120%, full in 3d 4h
-- /rested opens the list.
--
-- A character that is not logged in cannot be asked: each character keeps its rested experience,
-- the time and whether it is in an inn or a city (resting) as last read before it logged out, and the rest is
-- counted from the rules of the game:
--   * resting (an inn or a city): 5% of a level for each 8 hours; outside: a quarter of that
--   * at most 150% of a level (one and a half levels)
--   * the Legacy talent: 20% more (up to 180%) and 20% faster - the same 10 days from empty to full
--     in an inn. Each character has it or not: a tick in its line of the list; it ticks itself when
--     the character has more than 150%, or gained more while away (2 hours or more) than it could
--     without the talent.

local TRACKER_WIDTH = 260            -- as wide as the quest tracker
local PAD_LEFT, PAD_RIGHT = 14, 13   -- space inside the optional window frame (as in Buff Checker)
local PAD_TOP, PAD_BOTTOM = 33, 14
local ROW = 28                       -- height of a line in the /rested window
local TICK = 60                      -- how often the numbers on the screen are updated (seconds)
local MIN_LEVEL = 6                  -- lower characters (bank alts) are left out, unless added by hand

local RATE = 0.05 / (8 * 3600)       -- resting: part of a level per second (5% per 8 hours)
local OUTSIDE = 0.25                 -- outside an inn or a city: a quarter of that
local CAP = 1.5                      -- at most this many levels
local LEGACY = 1.2                   -- the Legacy talent: 20% more and 20% faster
local RESTING_ICON = "Interface\\CharacterFrame\\UI-StateIcon" -- the "zzz" of the player frame
-- world buffs shown at a character with the time left (it stops while the character is logged out)
local WORLD_BUFFS = { 22888, 16609 } -- Rallying Cry of the Dragonslayer, Warchief's Blessing

-- RestedTrackerDB = {
--   chars[charKey] = { class, level, xpMax, rested, at = time(), resting, maxLevel, show, legacy, added,
--                      buffs = { [spellID] = seconds left }, buffsAt = time() },
--   pos = tracker position, frame = window frame on, compact, hidden, collapsed }
-- rested and xpMax are experience points as the game tells them, saved at the time "at"
RestedTrackerDB = RestedTrackerDB
local me, myKey -- RestedTrackerDB.chars[myKey]: this character
local leaving -- true from leaving the world (a logout) until entering it again: the buffs are not read then
local RefreshList, UpdateTracker, ToggleWindow

local function Secret(v) return issecretvalue ~= nil and issecretvalue(v) end

-- "3d 4h", "14h 20m", "35m", "<1m"
local function TimeText(seconds)
	if seconds < 60 then return "<1m" end
	local d, h, m = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
	if d > 0 then return d .. "d " .. h .. "h" end
	if h > 0 then return h .. "h " .. m .. "m" end
	return m .. "m"
end

-- reads this character from the game (and keeps it, so other characters see it)
-- (not at the logout: the game then tells 0 and "not resting"; the last read stays, at most a minute old)
local function ReadMe()
	if not me then return end
	-- the world buffs and their time left (not while logging out: the game may tell no buffs then)
	if not leaving and C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
		local buffs = {}
		for _, id in ipairs(WORLD_BUFFS) do
			local aura = C_UnitAuras.GetPlayerAuraBySpellID(id)
			local exp = aura and aura.expirationTime
			if exp and Secret(exp) then buffs = nil break end -- hidden in an instance: keep the last read
			if exp and exp > 0 then buffs[id] = math.floor(exp - GetTime()) end
		end
		if buffs then
			me.buffs = next(buffs) and buffs or nil
			me.buffsAt = time()
		end
	end
	local xpMax = UnitXPMax("player")
	if not xpMax or xpMax <= 0 then return end -- the game does not know now: keep what was read before
	me.level = UnitLevel("player")
	me.xpMax = xpMax
	me.rested = GetXPExhaustion() or 0
	me.resting = IsResting() and true or false
	me.at = time()
	local maxLevel = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or MAX_PLAYER_LEVEL
	me.maxLevel = (IsPlayerAtEffectiveMaxLevel and IsPlayerAtEffectiveMaxLevel())
		or (maxLevel and me.level >= maxLevel) or nil
	-- more than 150% can be only with the Legacy talent
	if me.xpMax > 0 and me.rested > me.xpMax * CAP + 1 and not me.legacy then
		me.legacy = true
		print("Rested Tracker: " .. myKey .. " has more than 150% rested - counting with the Legacy talent (+20%) from now on.")
	end
end

-- after login: did this character gain more while away than it could without the Legacy talent?
-- (before = what it kept at the last logout; checked a moment after login, when the game knows it)
local function CheckLegacy(before)
	if me.legacy or not (before and before.xpMax and before.xpMax > 0 and before.at) then return end
	if before.level ~= me.level or before.xpMax ~= me.xpMax then return end -- levelled up: not comparable
	local away = me.at - before.at
	if away < 2 * 3600 then return end -- too short to tell
	local gained = (me.rested - (before.rested or 0)) / me.xpMax
	local without = RATE * (before.resting and 1 or OUTSIDE) * away -- what it gains without the talent
	if me.rested >= me.xpMax * CAP - 1 then return end -- full: the gain was cut off
	if without > 0.01 and gained > without * 1.1 then
		me.legacy = true
		print(("Rested Tracker: %s gained %d%% while away, %d%% would be without the Legacy talent - counting with it (+20%%) from now on.")
			:format(myKey, math.floor(gained * 100 + 0.5), math.floor(without * 100 + 0.5)))
		UpdateTracker()
		if RefreshList then RefreshList() end
	end
end

-- the rested experience of a character now, in levels (1.2 = 120%), and how long until it is full
-- (seconds; 0 = full)
local function Rested(char)
	if not char.xpMax or char.xpMax <= 0 then return 0, 0 end
	local legacy = char.legacy and LEGACY or 1
	local cap = CAP * legacy
	local rate = RATE * legacy * (char.resting and 1 or OUTSIDE)
	local now = (char.rested or 0) / char.xpMax
	if char ~= me then now = now + rate * math.max(0, time() - (char.at or time())) end
	if now >= cap then return cap, 0 end
	return now, (cap - now) / rate
end

local function Percent(levels) return math.floor(levels * 100 + 0.5) .. "%" end

-- the colour of a character's name, by its class
local function CharColor(char)
	local color = char.class and (C_ClassColor and C_ClassColor.GetClassColor(char.class) or RAID_CLASS_COLORS[char.class])
	return color or NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
end

-- is the character in the list? Not at the highest level, and at least MIN_LEVEL (a bank alt)
-- unless added by hand ("Add this character")
local function Listed(char)
	return not char.maxLevel and ((char.level or 0) >= MIN_LEVEL or char.added)
end

-- the characters that are listed: this one first, then the others by name
local function CharOrder()
	local keys = {}
	for key, char in pairs(RestedTrackerDB.chars) do
		if key ~= myKey and Listed(char) then keys[#keys + 1] = key end
	end
	table.sort(keys)
	if myKey and Listed(me) then table.insert(keys, 1, myKey) end
	return keys
end

---------------------------------------------------------------------------
-- THE TRACKER ON THE SCREEN (looks like the quest tracker, as in Cooldown Tracker)
---------------------------------------------------------------------------
local tracker = CreateFrame("Frame", "RestedTrackerTracker", UIParent)
tracker:SetSize(TRACKER_WIDTH, 20)
tracker:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -280, -300)
tracker:SetMovable(true)
tracker:SetClampedToScreen(true)
tracker:EnableMouse(false) -- takes the mouse only while Alt is held, so it never blocks clicks in the world

local function TrackerFont(name, fallback) return _G[name] and name or fallback end
local LINE_COLOR = { r = 0.8, g = 0.8, b = 0.8 }                    -- the grey-white of objectives
local FULL_COLOR = { r = 0.1, g = 1, b = 0.1 }                      -- full: green
local TOP_HEIGHT = 32        -- the "Rested" bar (like "All Objectives")
local TOP_GAP = 6            -- space under it
local BLOCK_X = 20           -- lines start this far right of the bar (blockOffsetX)
local RIGHT_INSET = 5        -- compact: the % ends this far left of the right end
local LINE_SPACING = 4       -- between lines (lineSpacing)
local BLOCK_SPACING = 10     -- between two characters (fromBlockOffsetY)
local LEVEL_WIDTH = 18       -- the level before the name (two digits)

-- top bar, like "All Objectives", with a +/- button that folds up the whole tracker
local header = CreateFrame("Frame", nil, tracker)
header:SetSize(TRACKER_WIDTH, TOP_HEIGHT)
header:SetPoint("TOPLEFT", 0, 0)
header.bg = header:CreateTexture(nil, "BACKGROUND")
header.bg:SetAtlas("ui-questtracker-primary-objective-header", true)
header.bg:SetPoint("CENTER")
header.text = header:CreateFontString(nil, "ARTWORK", TrackerFont("ObjectiveTrackerHeaderFont", "GameFontNormalMed2"))
header.text:SetPoint("LEFT", 7, 0)
header.text:SetText("Rested")
header.button = CreateFrame("Button", nil, header)
header.button:SetSize(18, 19)
header.button:SetPoint("RIGHT", -1, 0)
header.button:SetHighlightAtlas("ui-questtrackerbutton-red-highlight", "ADD")
header.button:SetScript("OnClick", function()
	PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
	RestedTrackerDB.collapsed = not RestedTrackerDB.collapsed or nil
	UpdateTracker()
end)
-- left of it a button that switches between compact (one line per character) and two lines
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
	RestedTrackerDB.compact = not RestedTrackerDB.compact or nil
	UpdateTracker()
	if RefreshList then RefreshList() end
	if PetynkAddons and PetynkAddons.TrackerChanged then PetynkAddons.TrackerChanged() end
end)
header.compact:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:AddLine(RestedTrackerDB.compact and "Two lines per character" or "Compact: one line per character")
	GameTooltip:Show()
end)
header.compact:SetScript("OnLeave", function() GameTooltip:Hide() end)
local function SetCollapsed(collapsed)
	local state = collapsed and "ui-questtrackerbutton-expand-all" or "ui-questtrackerbutton-collapse-all"
	header.button:SetNormalAtlas(state)
	header.button:SetPushedAtlas(state .. "-pressed")
end

local lines = {} -- name (class colour) + rested (grey-white, green when full) + "zzz" when resting

-- optional frame around the tracker: the same window frame as Cooldown Tracker's
local border = CreateFrame("Frame", "RestedTrackerFrame", tracker, "ButtonFrameTemplate")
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
	GameTooltip:AddLine("Rested Tracker settings (/rested)")
	GameTooltip:Show()
end)
border.gear:SetScript("OnLeave", function() GameTooltip:Hide() end)

border.title = titleBar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
border.title:SetPoint("TOPLEFT", border, "TOPLEFT", 8, -5)
border.title:SetPoint("RIGHT", border.gear, "LEFT", -4, 0)
border.title:SetJustifyH("CENTER")
border.title:SetWordWrap(false)
border.title:SetText("Rested")

-- hides the tracker on the screen (the characters keep their show ticks); the "Hide" tick in
-- /rested, /rested hide, /rested show and the X of the frame all go through here
local function SetHidden(hidden)
	RestedTrackerDB.hidden = hidden or nil
	UpdateTracker()
	if RefreshList then RefreshList() end
end
border.close:SetScript("OnClick", function()
	SetHidden(true)
	print("Rested Tracker: hidden - /rested show, or untick Hide in /rested, shows it again.")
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
	RestedTrackerDB.pos = { point, relPoint, x, y }
	-- with petynkaddons: dropped under another tracker, it snaps to it
	if PetynkAddons and PetynkAddons.TrackerDropped then PetynkAddons.TrackerDropped("RestedTracker") end
end
-- middle click on the "Rested" bar opens / closes the /rested window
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

-- the text of the rested experience: "120%, full in 3d 4h" or "Full 180%"
local function RestedText(char)
	if not char.xpMax or char.xpMax <= 0 then return "not known - log in on it again", false end
	local levels, left = Rested(char)
	if left == 0 then return "Full " .. Percent(levels), true end
	return Percent(levels) .. ", full in " .. TimeText(left), false
end

-- the world buffs of a character: { { icon, seconds left }, ... }
-- (this character: counted down since the last read; the others: as when they logged out)
local function Buffs(char)
	local list = {}
	for _, id in ipairs(char.buffs and WORLD_BUFFS or {}) do
		local left = char.buffs[id]
		if left and char == me then left = left - (time() - (char.buffsAt or time())) end
		if left and left > 0 then
			list[#list + 1] = { C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id) or 134400, left }
		end
	end
	return list
end
local BUFF_ICON = 24 -- size of a world buff icon at the right end of a character

-- one character: its level and name (class colour), under it "- 120%, full in 3d 4h" and its world
-- buffs at the right end (compact: only the %, no buffs); returns the new y
local n -- lines used so far
local function AddLine(key, char, y)
	n = n + 1
	local line = lines[n]
	if not line then
		line = {}
		local font = TrackerFont("ObjectiveTrackerLineFont", "GameFontNormal")
		line.title = tracker:CreateFontString(nil, "ARTWORK", font)
		line.title:SetJustifyH("LEFT")
		line.title:SetWordWrap(false)
		line.count = tracker:CreateFontString(nil, "ARTWORK", font)
		line.count:SetWidth(TRACKER_WIDTH - BLOCK_X)
		-- the world buffs as icons with the time left under them (as the game's buffs), at the right end
		line.wb = {}
		for i = 1, #WORLD_BUFFS do
			local icon = tracker:CreateTexture(nil, "ARTWORK")
			icon:SetSize(BUFF_ICON, BUFF_ICON)
			icon.time = tracker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
			icon.time:SetPoint("TOP", icon, "BOTTOM", 0, -1)
			line.wb[i] = icon
		end
		-- the level before the name, room for two digits, so the names start in one column
		line.level = tracker:CreateFontString(nil, "ARTWORK", font)
		line.level:SetWidth(LEVEL_WIDTH)
		line.level:SetJustifyH("RIGHT")
		line.level:SetTextColor(1, 1, 1)
		-- "zzz" left of the level while it rests in an inn or a city
		line.icon = tracker:CreateTexture(nil, "ARTWORK")
		line.icon:SetSize(16, 16)
		line.icon:SetPoint("RIGHT", line.level, "LEFT", -2, 0)
		line.icon:SetTexture(RESTING_ICON)
		line.icon:SetTexCoord(0, 0.5, 0, 0.421875)
		lines[n] = line
	end
	line.title:ClearAllPoints()
	line.title:SetPoint("TOPLEFT", BLOCK_X + LEVEL_WIDTH + 5, y)
	line.title:SetText(key)
	line.level:ClearAllPoints()
	line.level:SetPoint("TOPLEFT", BLOCK_X, y)
	line.level:SetText(char.level or "?")
	local color = CharColor(char)
	line.title:SetTextColor(color.r, color.g, color.b)
	line.count:ClearAllPoints()
	local compact = RestedTrackerDB.compact
	if compact then
		-- compact: only the % at the right end of the name's line (the name gets the rest, below)
		line.count:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", -RIGHT_INSET, y)
		line.count:SetJustifyH("RIGHT")
	else
		line.title:SetWidth(TRACKER_WIDTH - BLOCK_X - LEVEL_WIDTH - 5)
		line.count:SetPoint("TOPLEFT", line.title, "BOTTOMLEFT", 0, -LINE_SPACING)
		line.count:SetJustifyH("LEFT")
	end
	local text, full = RestedText(char)
	if compact and char.xpMax and char.xpMax > 0 then text = Percent((Rested(char))) end
	line.count:SetText((compact and "" or (QUEST_DASH or "- ")) .. text)
	if compact then line.title:SetWidth(TRACKER_WIDTH - BLOCK_X - LEVEL_WIDTH - 5 - RIGHT_INSET - line.count:GetStringWidth() - 8) end
	local c = full and FULL_COLOR or LINE_COLOR
	line.count:SetTextColor(c.r, c.g, c.b)
	line.icon:SetShown(char.resting)
	line.title:Show()
	line.level:Show()
	line.count:Show()
	-- not compact: the world buffs at the right end, the time written as the game writes it at its
	-- buffs ("2 h", "59 m")
	local buffs = compact and {} or Buffs(char)
	for i, icon in ipairs(line.wb) do
		local b = buffs[i]
		icon:SetShown(b and true or false)
		icon.time:SetShown(b and true or false)
		if b then
			icon:ClearAllPoints()
			icon:SetPoint("TOPRIGHT", tracker, "TOPRIGHT", -(#buffs - i) * (BUFF_ICON + 3), y)
			icon:SetTexture(b[1])
			if SecondsToTimeAbbrev then
				icon.time:SetFormattedText(SecondsToTimeAbbrev(b[2]))
			else
				icon.time:SetText(b[2] >= 3600 and (math.ceil(b[2] / 3600) .. " h") or (math.ceil(b[2] / 60) .. " m"))
			end
		end
	end
	if #buffs > 0 then line.title:SetWidth(TRACKER_WIDTH - BLOCK_X - LEVEL_WIDTH - 5 - #buffs * (BUFF_ICON + 3)) end
	if compact then return y - line.title:GetStringHeight() - LINE_SPACING * 2 end
	return y - line.title:GetStringHeight() - LINE_SPACING - line.count:GetStringHeight() - BLOCK_SPACING
end

UpdateTracker = function()
	if not me then return end
	local framed = RestedTrackerDB.frame
	-- with the window frame the top bar is left out (the frame has its own title) and cannot fold
	local collapsed = RestedTrackerDB.collapsed and not framed
	header:SetShown(not framed)
	SetCollapsed(collapsed)
	local y = framed and 0 or -(TOP_HEIGHT + TOP_GAP)
	local total = 0
	n = 0
	for _, key in ipairs(CharOrder()) do
		local char = RestedTrackerDB.chars[key]
		if char.show ~= false then
			total = total + 1
			if not collapsed then y = AddLine(key, char, y) end
		end
	end
	if n > 0 then y = y + BLOCK_SPACING end -- no gap after the last one
	for i = n + 1, #lines do
		lines[i].title:Hide()
		lines[i].level:Hide()
		lines[i].count:Hide()
		lines[i].icon:Hide()
		for _, icon in ipairs(lines[i].wb) do icon:Hide() icon.time:Hide() end
	end
	local height = math.max(TOP_HEIGHT, -y)
	tracker:SetHeight(height)
	if RestedTrackerDB.hidden or total == 0 then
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
-- THE /rested WINDOW. Its content is a page: in a window of its own, or a tab of the petynkaddons
-- window (/paf) when that addon is installed.
---------------------------------------------------------------------------
local window = CreateFrame("Frame", "RestedTrackerWindow", UIParent, "ButtonFrameTemplate")
window:Hide()
window:SetSize(560, 446)
window:SetPoint("CENTER")
window:SetToplevel(true)
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
window:SetScript("OnDragStart", window.StartMoving)
window:SetScript("OnDragStop", window.StopMovingOrSizing)
tinsert(UISpecialFrames, "RestedTrackerWindow") -- Esc closes it
local portrait = (window.PortraitContainer and window.PortraitContainer.portrait) or window.portrait
if window.SetTitle then
	window:SetTitle("Rested Tracker")
elseif RestedTrackerWindowTitleText then
	RestedTrackerWindowTitleText:SetText("Rested Tracker")
end

-- the content: the size of this window, with the same places for the title, the portrait and the
-- dark inset (moved down to -100) in both
local page = CreateFrame("Frame", nil, window)
page:SetAllPoints()
local paf = PetynkAddons and PetynkAddons.AddTab
	and PetynkAddons.AddTab({ key = "RestedTracker", name = "Rested", title = "Rested Tracker", frame = page, width = 560, height = 446, insetTop = -100 })

-- opens or closes it (show = nil: the other of the two)
ToggleWindow = function(show)
	if show == nil then show = not page:IsVisible() end
	if paf then PetynkAddons.ShowTab("RestedTracker", show) else window:SetShown(show) end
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
message:SetPoint("RIGHT", -150, 0)
message:SetJustifyH("LEFT")
message:SetHeight(62) -- room for five lines
-- the dark inset starts under the text (its top-left corner moved down; the rest stays)
if window.Inset then window.Inset:SetPoint("TOPLEFT", 4, -100) end -- (in /paf: insetTop)
message:SetJustifyV("TOP")

local COLUMNS = { { "show", 16 }, { "character", 46 }, { "legacy", 174 }, { "level", 215 }, { "rested", 255 }, { "logged out", 310 }, { "full in", 400 } }
for _, c in ipairs(COLUMNS) do
	local label = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
	label:SetPoint("TOPLEFT", c[2], -106)
	label:SetText(c[1])
end

local scroll = CreateFrame("ScrollFrame", "RestedTrackerScroll", page, "UIPanelScrollFrameTemplate")
scroll:SetPoint("TOPLEFT", 10, -120)
scroll:SetPoint("BOTTOMRIGHT", -32, 34)
local content = CreateFrame("Frame", nil, scroll)
content:SetSize(510, 10)
scroll:SetScrollChild(content)

-- a tick at the bottom of the window, right of the previous one
local lastBox
local function MakeBox(text, tip, onClick)
	local box = CreateFrame("CheckButton", nil, page, "UICheckButtonTemplate")
	box:SetSize(24, 24)
	if lastBox then box:SetPoint("LEFT", lastBox.label, "RIGHT", 16, 0) else box:SetPoint("BOTTOMLEFT", 10, 6) end
	box.label = page:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
	box.label:SetPoint("LEFT", box, "RIGHT", 2, 0)
	box.label:SetText(text)
	box:SetScript("OnClick", onClick)
	ButtonTip(box, text, tip)
	lastBox = box
	return box
end

local frameBox = MakeBox("Frame", "A window frame around the tracker on the screen. Move it with Alt + drag.", function(self)
	RestedTrackerDB.frame = self:GetChecked() or nil
	UpdateTracker()
	if PetynkAddons and PetynkAddons.TrackerChanged then PetynkAddons.TrackerChanged() end
end)
local compactBox = MakeBox("Compact", "Only the % on the same line as the name, at its right end. The button left of - on the tracker's bar does the same.", function(self)
	RestedTrackerDB.compact = self:GetChecked() or nil
	UpdateTracker()
end)
local hideBox = MakeBox("Hide", "Hides the tracker on the screen; the characters keep their show ticks. Same as /rested hide, /rested show shows it again.",
	function(self) SetHidden(self:GetChecked()) end)

local moveHint = page:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
moveHint:SetPoint("BOTTOMRIGHT", -16, 12)
moveHint:SetText("Alt + drag moves it")

-- a character below MIN_LEVEL (left out as a bank alt) can be added by hand
local addButton = CreateFrame("Button", nil, page, "UIPanelButtonTemplate")
addButton:SetSize(130, 22)
addButton:SetPoint("TOPRIGHT", -14, -40)
addButton:SetText("Add this character")
addButton:SetScript("OnClick", function()
	me.added = true
	message:SetText("Added " .. myKey .. ".")
	UpdateTracker()
	RefreshList()
end)
ButtonTip(addButton, "Add this character", "Characters below level " .. MIN_LEVEL .. " (bank alts) are left out. "
	.. "This adds the character you are logged in on anyway; Remove in its line takes it out again.")

local rows = {}

-- forgets a character (a deleted one); it comes back when it logs in again
local function Remove(key)
	if key == myKey then
		me.added = nil -- below MIN_LEVEL: out of the list again (it is still read, as all are)
		message:SetText("Removed " .. key .. ". \"Add this character\" puts it back.")
	else
		local low = (RestedTrackerDB.chars[key].level or 0) < MIN_LEVEL
		RestedTrackerDB.chars[key] = nil
		message:SetText("Removed " .. key .. (low and "." or ". It comes back when it logs in again."))
	end
	UpdateTracker()
	RefreshList()
end

local function MakeRow(i)
	local row = CreateFrame("Frame", nil, content)
	row:SetSize(510, ROW - 2)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW)

	row.box = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.box:SetSize(24, 24)
	row.box:SetPoint("LEFT", 2, 0)
	row.box:SetScript("OnClick", function(self)
		row.char.show = self:GetChecked() and true or false
		UpdateTracker()
	end)

	local function Text(x, width)
		local fs = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
		fs:SetPoint("LEFT", x, 0)
		fs:SetWidth(width)
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(false)
		return fs
	end
	row.name = Text(36, 130)
	row.level = Text(205, 35)
	row.rested = Text(245, 50)

	-- the Legacy talent of this character
	row.legacy = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
	row.legacy:SetSize(24, 24)
	row.legacy:SetPoint("LEFT", 170, 0)
	row.legacy:SetScript("OnClick", function(self)
		row.char.legacy = self:GetChecked() or nil
		UpdateTracker()
		RefreshList()
	end)
	ButtonTip(row.legacy, "Legacy talent", "This character has the Legacy talent: rested experience up to 180% of a level (instead of 150%) and gained 20% faster. "
		.. "It ticks itself when the character has more than 150%, or gained more while away than it could without the talent.")
	row.where = Text(300, 85)
	row.left = Text(390, 60)

	row.remove = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
	row.remove:SetSize(60, 20)
	row.remove:SetPoint("RIGHT", 0, 0)
	row.remove:SetText("Remove")
	row.remove:SetScript("OnClick", function() Remove(row.key) end)
	ButtonTip(row.remove, "Remove", "Forgets this character (a deleted one). It comes back when it logs in again.")

	rows[i] = row
	return row
end

RefreshList = function()
	if not page:IsVisible() or not me then return end
	frameBox:SetChecked(RestedTrackerDB.frame and true or false)
	compactBox:SetChecked(RestedTrackerDB.compact and true or false)
	hideBox:SetChecked(RestedTrackerDB.hidden and true or false)
	addButton:SetShown(not Listed(me) and not me.maxLevel)
	local i = 0
	for _, key in ipairs(CharOrder()) do
		local char = RestedTrackerDB.chars[key]
		i = i + 1
		local row = rows[i] or MakeRow(i)
		row.char, row.key = char, key
		row.box:SetChecked(char.show ~= false)
		row.legacy:SetChecked(char.legacy and true or false)
		row.name:SetText(key)
		local color = CharColor(char)
		row.name:SetTextColor(color.r, color.g, color.b)
		row.level:SetText(char.level or "?")
		local levels, left = Rested(char)
		row.rested:SetText(Percent(levels))
		if key == myKey then
			row.where:SetText(char.resting and "now, resting" or "now, outside")
		else
			row.where:SetText(char.resting and "resting" or "|cffff8040outside|r")
		end
		if left == 0 then
			row.left:SetText("Full")
			row.left:SetTextColor(FULL_COLOR.r, FULL_COLOR.g, FULL_COLOR.b)
		else
			row.left:SetText(TimeText(left))
			row.left:SetTextColor(1, 1, 1)
		end
		row.remove:SetShown(key ~= myKey or (char.added and (char.level or 0) < MIN_LEVEL) or false)
		row:Show()
	end
	for j = i + 1, #rows do rows[j]:Hide() end
	content:SetHeight(math.max(1, i) * ROW)
	if (message:GetText() or "") == "" then
		message:SetText("Each character is added when it logs in. \"logged out\" says whether it was in an inn or a city "
			.. "(resting, full in 10 days) or outside (4 times slower). Characters at the highest level and below level " .. MIN_LEVEL
			.. " (bank alts) are left out; \"Add this character\" adds a low one.")
	end
end

window:SetScript("OnShow", function()
	if portrait then SetPortraitTexture(portrait, "player") end -- the player's face, as in Buff Checker
end)
page:SetScript("OnShow", function(self)
	message:SetText("")
	C_Timer.After(0, function()
		if self:IsVisible() then self:RegisterEvent("GLOBAL_MOUSE_UP") end
	end)
	ReadMe()
	RefreshList()
end)
page:SetScript("OnHide", function(self)
	self:UnregisterEvent("GLOBAL_MOUSE_UP")
end)

---------------------------------------------------------------------------
-- START
---------------------------------------------------------------------------
local function LoadSettings()
	RestedTrackerDB = RestedTrackerDB or {}
	local db = RestedTrackerDB
	db.chars = db.chars or {}
	db.legacy = nil -- was one tick for all characters in the first version; it is per character
	-- one line per character, by name and surname (as in Cooldown Tracker)
	local name, surname = UnitName("player")
	myKey = (surname and surname ~= "") and (name .. " " .. surname) or name
	db.chars[myKey] = db.chars[myKey] or {}
	me = db.chars[myKey]
	me.class = select(2, UnitClass("player"))
	if db.pos then
		tracker:ClearAllPoints()
		tracker:SetPoint(db.pos[1], UIParent, db.pos[2], db.pos[3], db.pos[4])
	end
	local before = { level = me.level, xpMax = me.xpMax, rested = me.rested, resting = me.resting, at = me.at }
	ReadMe()
	UpdateTracker()
	-- with petynkaddons the trackers of the pack snap together in columns (see PetynkAddons.AddTracker)
	if PetynkAddons and PetynkAddons.AddTracker then
		PetynkAddons.AddTracker({ key = "RestedTracker", frame = tracker, button = header.button,
			collapsed = function() return RestedTrackerDB.collapsed and not RestedTrackerDB.frame end,
			setCollapsed = function(c) RestedTrackerDB.collapsed = c or nil; UpdateTracker() end,
			pads = function() if RestedTrackerDB.frame then return PAD_TOP, PAD_BOTTOM end return 0, 0 end })
	end
	C_Timer.After(5, function()
		ReadMe()
		CheckLegacy(before)
	end)
	-- the others gain rested while this one plays: show the numbers again now and then
	C_Timer.NewTicker(TICK, function()
		ReadMe()
		UpdateTracker()
		RefreshList()
	end)
end

local events = CreateFrame("Frame")
events:RegisterEvent("PLAYER_LOGIN")
events:RegisterEvent("PLAYER_UPDATE_RESTING") -- into or out of an inn or a city
events:RegisterEvent("UPDATE_EXHAUSTION")     -- the rested experience changed
events:RegisterEvent("PLAYER_XP_UPDATE")
events:RegisterEvent("PLAYER_LEVEL_UP")
events:RegisterEvent("MODIFIER_STATE_CHANGED")
events:RegisterEvent("PLAYER_LEAVING_WORLD")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function(self, event)
	if event == "PLAYER_LOGIN" then
		LoadSettings()
	elseif event == "PLAYER_LEAVING_WORLD" then
		leaving = true
	elseif event == "PLAYER_ENTERING_WORLD" then
		leaving = nil
		if me then ReadMe() UpdateTracker() end
	elseif event == "MODIFIER_STATE_CHANGED" then
		-- the tracker takes the mouse only while Alt is held (to be dragged); Alt let go during a drag
		-- ends the drag here (the mouse-up would not reach the tracker any more)
		if moving and not IsAltKeyDown() then StopMove() end
		tracker:EnableMouse(IsAltKeyDown())
	elseif me then
		ReadMe()
		UpdateTracker()
		RefreshList()
	end
end)

SLASH_RESTEDTRACKER1 = "/rested"
SLASH_RESTEDTRACKER2 = "/restedtracker"
SlashCmdList.RESTEDTRACKER = function(msg)
	local cmd = (msg or ""):match("^(%S*)"):lower()
	-- /rested hide, /rested show = the "Hide" tick (usable in a macro)
	if cmd == "hide" or cmd == "show" then
		SetHidden(cmd == "hide")
		print("Rested Tracker: " .. (RestedTrackerDB.hidden and "hidden - /rested show shows it again." or "shown."))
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
	local ADDON_NAME, TITLE = "RestedTracker", "Rested Tracker"
	local PREFIX = "RestedTracker"  -- addon message prefix (at most 16 characters)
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
