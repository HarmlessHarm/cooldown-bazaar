-- Events and slash commands. Loaded last.
local addonName, ns = ...

local frame = CreateFrame("Frame")
ns.frame = frame

local function onEvent(_, event, ...)
	if event == "ADDON_LOADED" then
		if ... ~= addonName then
			return
		end
		CooldownBazaarDB = ns.LoadDB(CooldownBazaarDB)
		C_ChatInfo.RegisterAddonMessagePrefix(ns.Comm.PREFIX)
		ns.Market.Register()
		ns.Market.Expire()
	elseif event == "PLAYER_LOGIN" then
		ns.UplinkBridge.Init()
		ns.Comm.JoinPresence()
		if not ns.db.settings.shareExplained then
			ns.Print(
				"Your listings may be shared beyond the game by players who run the Uplink app. "
					.. "Turn this off with /cdb share off."
			)
			ns.db.settings.shareExplained = true
		end
	elseif event == "CHAT_MSG_ADDON" then
		local prefix, text, channel, sender = ...
		ns.Comm.OnAddonMessage(prefix, text, channel, sender)
	elseif event == "CHAT_MSG_CHANNEL_JOIN" then
		local _, who, _, _, _, _, _, _, channelName = ...
		ns.Comm.OnChannelJoin(who, channelName)
	elseif event == "CHAT_MSG_CHANNEL_LEAVE" then
		local _, who, _, _, _, _, _, _, channelName = ...
		ns.Comm.OnChannelLeave(who, channelName)
	elseif event == "PLAYER_LOGOUT" then
		ns.UplinkBridge.Flush()
	end
end

frame:SetScript("OnEvent", onEvent)
frame:SetScript("OnUpdate", function(_, elapsed)
	ns.Comm.Pump(elapsed)
end)
for _, e in ipairs({
	"ADDON_LOADED",
	"PLAYER_LOGIN",
	"PLAYER_LOGOUT",
	"CHAT_MSG_ADDON",
	"CHAT_MSG_CHANNEL_JOIN",
	"CHAT_MSG_CHANNEL_LEAVE",
}) do
	frame:RegisterEvent(e)
end

-- /cdb ---------------------------------------------------------------------

local function listCooldowns()
	for _, cd in ipairs(ns.COOLDOWNS) do
		ns.Print(string.format("%s  (%s, %dh)", cd.id, cd.profession, cd.duration / 3600))
	end
end

local function showMarket(cd)
	local found = ns.Market.Find(cd)
	if #found == 0 then
		ns.Print("No listings for " .. cd)
		return
	end
	for _, l in ipairs(found) do
		ns.Print(string.format("%s  %s  %s", l.owner, GetCoinTextureString(l.price or 0), l.source))
	end
end

SLASH_COOLDOWNBAZAAR1 = "/cdb"
SlashCmdList.COOLDOWNBAZAAR = function(input)
	local cmd, rest = (input or ""):match("^(%S*)%s*(.-)$")
	cmd = cmd:lower()
	if cmd == "list" then
		listCooldowns()
	elseif cmd == "offer" then
		-- /cdb offer <cooldown> <price in gold> [bundle]
		local cd, gold, bundle = rest:match("^(%S+)%s+([%d%.]+)%s*(%d*)$")
		if not cd then
			ns.Print("Usage: /cdb offer <cooldown> <price in gold> [bundle size]")
			return
		end
		local ok, err = ns.Market.SetOffer(cd, math.floor(tonumber(gold) * 10000), tonumber(bundle))
		ns.Print(ok and ("Offering " .. cd) or err)
		if ok then
			ns.Market.Announce()
		end
	elseif cmd == "unoffer" then
		ns.Market.RemoveOffer(rest)
	elseif cmd == "market" then
		showMarket(rest)
	elseif cmd == "sync" then
		ns.Market.Announce()
	elseif cmd == "who" then
		local n = 0
		for who in pairs(ns.Comm.online) do
			n = n + 1
			ns.Print(who)
		end
		ns.Print(n .. " player(s) online with Cooldown Bazaar")
	elseif cmd == "share" then
		ns.db.settings.shareBeyondGame = rest ~= "off"
		ns.Print("Share beyond the game: " .. (ns.db.settings.shareBeyondGame and "on" or "off"))
	elseif cmd == "debug" then
		ns.db.settings.debug = not ns.db.settings.debug
		ns.Print("Debug " .. (ns.db.settings.debug and "on" or "off"))
	else
		ns.Print("/cdb list | offer <cd> <gold> [bundle] | unoffer <cd> | market <cd> | sync | who | share on|off")
	end
end
