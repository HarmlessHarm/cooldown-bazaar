-- Cooldown Bazaar: shared namespace, saved data and small helpers.
-- Every file gets the addon table as its second vararg; tests pass their own table.
local _, ns = ...

ns.ADDON = "CooldownBazaar"
ns.PLUGIN_ID = "cooldown-bazaar" -- the Uplink plugin id, same as uplink/manifest.json

local DEFAULTS = {
	v = 1,
	settings = {
		-- Whether relayers may upload our listings beyond the game. Off until Uplink is wired in.
		shareBeyondGame = false,
		hideRelayed = false,
		onlineOnly = false,
		debug = false,
		minimapHidden = false,
		minimapAngle = 200, -- degrees, counter-clockwise from the right
	},
	-- One store per market (realm id + faction), see ns.OpenMarket.
	markets = {},
	-- Full cooldown lengths the game reported, keyed by "spell:<id>" or "item:<id>".
	observed = {},
}

local STORE = {
	listings = {}, -- listing id ("owner:cooldown") -> listing
	offers = {}, -- character -> cooldown id -> standing offer
	ready = {}, -- character -> cooldown group -> when it is ready (server time)
	bookings = {}, -- booking id -> booking we are part of
	outbox = {}, -- deal messages the other player hasn't confirmed yet, oldest first
	removed = {}, -- listing id -> when its owner took it down
}

local function copyDefaults(src, dst)
	for k, v in pairs(src) do
		if type(v) == "table" then
			if type(dst[k]) ~= "table" then
				dst[k] = {}
			end
			copyDefaults(v, dst[k])
		elseif dst[k] == nil then
			dst[k] = v
		end
	end
	return dst
end

-- Loads or creates the saved data. Called once at ADDON_LOADED.
function ns.LoadDB(saved)
	ns.db = copyDefaults(DEFAULTS, type(saved) == "table" and saved or {})
	return ns.db
end

-- Opens the store for the market this character trades in. One account can play several rulesets and
-- factions, whose players can't reach each other. Called at PLAYER_LOGIN, when the character is known.
function ns.OpenMarket()
	local realm = tostring(UnitGUID("player") or ""):match("^Player%-(%d+)%-") or "0"
	local key = realm .. ":" .. tostring(UnitFactionGroup("player") or "Neutral")
	ns.db.markets[key] = copyDefaults(STORE, ns.db.markets[key] or {})
	ns.store = ns.db.markets[key]
	return ns.store
end

function ns.Now()
	return GetServerTime()
end

function ns.Print(msg)
	print("|cfff4b942Cooldown Bazaar|r: " .. tostring(msg))
end

function ns.Debug(msg)
	if ns.db and ns.db.settings.debug then
		ns.Print("|cff888888" .. tostring(msg) .. "|r")
	end
end

-- Tells the window and the minimap button that something it shows has changed.
function ns.Changed()
	if ns.Window then
		ns.Window.Refresh()
	end
	if ns.Minimap then
		ns.Minimap.Refresh()
	end
end

-- Names and text ------------------------------------------------------------

-- A plain copy of a string from the client, or nil. Forever can hand addons values that raise when read.
function ns.Plain(value)
	local ok, copy = pcall(function()
		if type(value) ~= "string" or value == "" then
			return nil
		end
		return value .. ""
	end)
	return ok and copy or nil
end

-- Text from another player, safe to show: no "|" (colour, link and texture codes), no control bytes.
function ns.Clean(text, max)
	text = tostring(text or ""):gsub("[%c|]", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if #text > max then
		-- Drop a letter the cut may have split.
		text = text:sub(1, max):gsub("[\192-\255][\128-\191]*$", "")
	end
	return text
end

-- Players are known by "First Last" on Forever: that is what whispers need and what senders read as.
-- Drops a "-Realm" tail and channel marks ("*" owner, "@" moderator).
function ns.FullName(name)
	name = ns.Plain(name)
	if not name then
		return nil
	end
	name = ns.Clean(name:gsub("^[%*@]+", ""):gsub("%-.*$", ""), 60)
	return name ~= "" and name or nil
end

function ns.PlayerKey()
	if ns.me then
		return ns.me
	end
	local name = ns.FullName(GetUnitName("player", true))
	if name and not name:find(" ", 1, true) then
		-- UnitName's second value is the last name on Forever.
		local first, last = UnitName("player")
		last = ns.Plain(last)
		name = last and (first .. " " .. last) or name
	end
	ns.me = name
	return name or "Unknown"
end

-- Showing values --------------------------------------------------------------

-- 155000 -> "15g 50s"
function ns.Money(copper)
	copper = math.floor(copper or 0)
	local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
	local parts = {}
	if g > 0 then
		parts[#parts + 1] = g .. "g"
	end
	if s > 0 then
		parts[#parts + 1] = s .. "s"
	end
	if c > 0 or #parts == 0 then
		parts[#parts + 1] = c .. "c"
	end
	return table.concat(parts, " ")
end

function ns.Span(seconds)
	local minutes = math.max(1, math.ceil(seconds / 60))
	if minutes < 60 then
		return minutes .. "m"
	end
	local hours = math.floor(minutes / 60)
	if hours < 24 then
		return hours .. "h"
	end
	local d, h = math.floor(hours / 24), hours % 24
	return h > 0 and (d .. "d " .. h .. "h") or (d .. "d")
end

-- When something is ready, in words. 0 or a time in the past is "Ready now".
function ns.When(t)
	if not t then
		return "Ask the seller"
	end
	local left = t - ns.Now()
	return left <= 0 and "Ready now" or ("in " .. ns.Span(left))
end
