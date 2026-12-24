-- Events and slash commands. Loaded last.
local addonName, ns = ...

local LOGIN_DELAY = 15 -- lets the game's own channels take /1, /2 first

local frame = CreateFrame("Frame")
ns.frame = frame

local events = {}

-- Joins the presence channel, asks who is there and compares notes with some of them.
local function connect()
	ns.Comm.JoinPresence()
	C_Timer.After(3, ns.Comm.AskWho)
	C_Timer.After(8, ns.Market.Sync)
end

local function readCooldowns()
	if ns.ReadCooldowns() then
		ns.Market.RefreshOffers()
	end
end

local reading = false
local function readSoon()
	if not reading then
		reading = true
		C_Timer.After(1, function()
			reading = false
			readCooldowns()
		end)
	end
end

function events.ADDON_LOADED(name)
	if name == addonName then
		CooldownBazaarDB = ns.LoadDB(CooldownBazaarDB)
		C_ChatInfo.RegisterAddonMessagePrefix(ns.Comm.PREFIX)
	end
end

function events.PLAYER_LOGIN()
	ns.OpenMarket()
	ns.Market.Register()
	ns.Deals.Register()
	ns.Market.Expire()
	ns.Deals.Expire()
	ns.Minimap.Init()
	ns.Comm.InstallFilters()
	C_Timer.After(LOGIN_DELAY, function()
		readCooldowns()
		ns.Market.RefreshOffers()
		connect()
		-- After the member list is in, so messages go to whoever is there.
		C_Timer.After(10, ns.Deals.Retry)
		local n = ns.Deals.CountNeedsUs()
		if n > 0 then
			ns.Print(n .. (n == 1 and " booking is" or " bookings are") .. " waiting for you. Type /cdb.")
		end
	end)
	C_Timer.NewTicker(10, function()
		ns.Deals.Pump()
	end)
end

function events.CHAT_MSG_ADDON(...)
	if ns.store then
		ns.Comm.OnAddonMessage(...)
	end
end

function events.CHAT_MSG_CHANNEL_JOIN(...)
	ns.Comm.OnChannelJoin(...)
end

function events.CHAT_MSG_CHANNEL_LEAVE(...)
	ns.Comm.OnChannelLeave(...)
end

function events.CHAT_MSG_CHANNEL_LIST(...)
	ns.Comm.OnChannelList(...)
end

function events.CHAT_MSG_SYSTEM(...)
	ns.Comm.OnSystem(...)
end

function events.UNIT_SPELLCAST_SUCCEEDED(unit, _, spell)
	if unit == "player" and ns.IsCooldownSpell(spell) then
		readSoon()
	end
end

-- The Salt Shaker is an item, not a spell.
events.BAG_UPDATE_COOLDOWN = readSoon
events.TRADE_SKILL_SHOW = readSoon

frame:SetScript("OnEvent", function(_, event, ...)
	events[event](...)
end)
frame:SetScript("OnUpdate", function(_, elapsed)
	ns.Comm.Pump(elapsed)
end)

-- /cdb ---------------------------------------------------------------------

function CooldownBazaar_Toggle()
	if not ns.store then
		return
	end
	if ns.Window.Toggle() then
		ns.Market.Expire()
		if not ns.Comm.IsConnected() then
			connect()
		else
			ns.Market.Sync()
		end
	end
end

local commands = {}

function commands.who()
	local n = 0
	for who in pairs(ns.Comm.online) do
		n = n + 1
		ns.Print(who)
	end
	ns.Print(n .. " other player(s) online with Cooldown Bazaar")
	ns.Print(ns.Comm.IsConnected() and "Connected." or "Not connected: the hidden channel isn't joined.")
end

function commands.sync()
	connect()
	ns.Deals.Retry()
	ns.Print("Looking for other players.")
end

function commands.cooldowns()
	readCooldowns()
	for _, cd in ipairs(ns.COOLDOWNS) do
		ns.Print(string.format("%s: %s", cd.name, ns.When(ns.ReadyAt(cd.id))))
	end
	for key, seconds in pairs(ns.db.observed) do
		ns.Print(string.format("the game says %s lasts %.1f hours", key, seconds / 3600))
	end
end

function commands.minimap()
	if ns.Minimap.Toggle() then
		ns.Print("Minimap button shown.")
	else
		ns.Print("Minimap button hidden. /cdb minimap brings it back.")
	end
end

function commands.debug()
	ns.db.settings.debug = not ns.db.settings.debug
	ns.Print("Debug " .. (ns.db.settings.debug and "on" or "off"))
end

SLASH_COOLDOWNBAZAAR1 = "/cdb"
SLASH_COOLDOWNBAZAAR2 = "/bazaar"
SlashCmdList.COOLDOWNBAZAAR = function(input)
	local cmd = (input or ""):match("^%s*(%S*)"):lower()
	if not ns.store then
		return
	elseif cmd == "" then
		CooldownBazaar_Toggle()
	elseif commands[cmd] then
		commands[cmd]()
	else
		ns.Print("/cdb opens the window. Also: /cdb minimap, /cdb who, /cdb sync, /cdb cooldowns, /cdb debug")
	end
end

-- Last, and one by one: an event this client doesn't know raises an error.
for event in pairs(events) do
	if not pcall(frame.RegisterEvent, frame, event) then
		ns.unknownEvents = (ns.unknownEvents or "") .. event .. " "
	end
end
