-- Town FPS: a lower frame rate limit (the game's "maxFPS") while resting - towns and inns, also a
-- sleeping bag - and the normal one elsewhere. Towns full of players are where the game is heaviest
-- for the graphics card, for nothing. Can be switched off for a while (back to the normal limit).
-- /fpscap <world> <town>, /fpscap on | off, /fpscap alone shows the state. The same is on the
-- Town FPS row of the petynkaddons window (/paf).

local ADDON_NAME = ...

local function Secret(v) return issecretvalue and issecretvalue(v) end

local f = CreateFrame("Frame")
local pending -- a change waiting for the end of combat

-- the limit for here and now: the town one while resting (when on), else the normal one
local function Apply()
	local db = TownFPSDB
	if not db then return end
	if InCombatLockdown() then pending = true return end
	pending = nil
	local want = tostring((db.on and IsResting()) and db.town or db.outside)
	if GetCVar("useMaxFPS") ~= "1" then SetCVar("useMaxFPS", "1") end
	if GetCVar("maxFPS") ~= want then SetCVar("maxFPS", want) end
end

-- for the petynkaddons window: read and change the settings
TownFPS = {
	Get = function()
		local db = TownFPSDB or {}
		return db.outside, db.town, db.on
	end,
	-- nil = leave as it is
	Set = function(outside, town, on)
		local db = TownFPSDB
		if not db then return end
		if outside and outside >= 10 then db.outside = math.floor(outside) end
		if town and town >= 10 then db.town = math.floor(town) end
		if on ~= nil then db.on = on and true or false end
		Apply()
	end,
}

f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:RegisterEvent("PLAYER_UPDATE_RESTING")
f:RegisterEvent("PLAYER_REGEN_ENABLED")
f:SetScript("OnEvent", function(_, event, name)
	if event == "ADDON_LOADED" then
		if name ~= ADDON_NAME then return end
		TownFPSDB = TownFPSDB or {}
		local db = TownFPSDB
		-- the first time: the limit set in the game (when it is on) as the outside one, else 120
		if not db.outside then
			local set = GetCVar("useMaxFPS") == "1" and tonumber(GetCVar("maxFPS"))
			db.outside = (set and set >= 10) and math.floor(set) or 120
		end
		db.town = db.town or 80
		if db.on == nil then db.on = true end
	elseif event == "PLAYER_REGEN_ENABLED" then
		if pending then Apply() end
	else
		-- (a moment later: right at loading the resting state is not always there yet)
		C_Timer.After(1, Apply)
	end
end)

SLASH_TOWNFPS1 = "/fpscap"
SLASH_TOWNFPS2 = "/townfps"
SlashCmdList.TOWNFPS = function(msg)
	local db = TownFPSDB
	msg = (msg or ""):lower()
	local outside, town = msg:match("^%s*(%d+)%s+(%d+)%s*$")
	if outside then
		TownFPS.Set(tonumber(outside), tonumber(town))
	elseif msg:match("^%s*on%s*$") then
		TownFPS.Set(nil, nil, true)
	elseif msg:match("^%s*off%s*$") then
		TownFPS.Set(nil, nil, false)
	elseif msg:match("%S") then
		print("|cff66ccffTown FPS|r: /fpscap <world> <town> (e.g. /fpscap 120 80), /fpscap on, /fpscap off")
		return
	end
	print(("|cff66ccffTown FPS|r: %s, world %d, town %d. Now %s, limit %s."):format(db.on and "on" or "off",
		db.outside, db.town, IsResting() and "in town (resting)" or "in the world", GetCVar("maxFPS") or "?"))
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
	local ADDON_NAME, TITLE = "TownFPS", "Town FPS"
	local PREFIX = "TownFPS"  -- addon message prefix (at most 16 characters)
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
