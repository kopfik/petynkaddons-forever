-- FireBlast2IceLance - written entirely by AI (Claude), designed and tested in the game by the maintainer.
-- Blizzard's Cooldown Manager lists some cooldowns under a spell you rarely press
-- (Fire Blast shares its cooldown with Ice Lance, but only Fire Blast can be picked).
-- This shows another spell's icon for it - ONLY on the Cooldown Manager's bars.
-- The spell itself, action bars, spellbook and tooltips stay as they are.

-- spell shown by the Cooldown Manager  ->  spell whose icon to show instead (English names)
local ICONS = {
	["Fire Blast"] = "Ice Lance",
}

local VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer", "BuffIconCooldownViewer", "BuffBarCooldownViewer" }

local function IsSecret(v)
	return issecretvalue and issecretvalue(v)
end

-- after the Cooldown Manager has drawn an icon: put the other spell's picture on it
local function Swap(item)
	local spellID = item.GetBaseSpellID and item:GetBaseSpellID()
	if not spellID or IsSecret(spellID) then return end
	local name = C_Spell.GetSpellName(spellID)
	if not name or IsSecret(name) then return end
	local other = ICONS[name]
	if not other then return end
	local icon = C_Spell.GetSpellTexture(other)
	if icon and not IsSecret(icon) and item.GetIconTexture then
		item:GetIconTexture():SetTexture(icon)
	end
end

local function Watch(item)
	if item.claudeIconHooked or not item.RefreshSpellTexture then return end
	item.claudeIconHooked = true
	hooksecurefunc(item, "RefreshSpellTexture", Swap)
	Swap(item)
end

local function Setup()
	for _, name in ipairs(VIEWERS) do
		local viewer = _G[name]
		if viewer and viewer.OnAcquireItemFrame then
			-- icons made later (the Cooldown Manager makes them when the layout changes)
			hooksecurefunc(viewer, "OnAcquireItemFrame", function(_, item) Watch(item) end)
			-- icons that are already there
			if viewer.itemFramePool then
				for item in viewer.itemFramePool:EnumerateActive() do Watch(item) end
			end
		end
	end
end

if C_AddOns.IsAddOnLoaded("Blizzard_CooldownViewer") then
	Setup()
else
	local f = CreateFrame("Frame")
	f:RegisterEvent("ADDON_LOADED")
	f:SetScript("OnEvent", function(self, _, name)
		if name == "Blizzard_CooldownViewer" then
			self:UnregisterEvent("ADDON_LOADED")
			Setup()
		end
	end)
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
	local ADDON_NAME, TITLE = "FireBlast2IceLance", "FireBlast2IceLance"
	local PREFIX = "FB2IceLance"  -- addon message prefix (at most 16 characters)
	local REPO_URL = "https://github.com/kopfik/fireblast2icelance-forever"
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
