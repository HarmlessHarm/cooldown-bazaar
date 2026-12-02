-- Cooldown Bazaar: shared namespace, saved data and small helpers.
-- Every file gets the addon table as its second vararg; tests pass their own table.
local _, ns = ...

ns.ADDON = "CooldownBazaar"
ns.PLUGIN_ID = "cooldown-bazaar" -- the Uplink plugin id, same as uplink/manifest.json
ns.DB_VERSION = 1

local DEFAULTS = {
	v = 1,
	settings = {
		-- "My listings may be shared beyond the game": relayers with the Uplink app only upload
		-- listings that carry this flag. On by default, explained on first use (roadmap, Phase 2).
		shareBeyondGame = true,
		shareExplained = false,
		debug = false,
	},
	-- Listings seen in game or delivered by Uplink, keyed by listing id ("owner:cooldown").
	listings = {},
	-- Our own standing offers, keyed by cooldown id.
	offers = {},
	-- Bookings we are part of (as buyer or seller), keyed by booking id.
	bookings = {},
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
	local db = type(saved) == "table" and saved or {}
	copyDefaults(DEFAULTS, db)
	ns.db = db
	return db
end

function ns.Now()
	return GetServerTime()
end

function ns.Print(msg)
	print("|cff33ccffCooldown Bazaar|r: " .. tostring(msg))
end

function ns.Debug(msg)
	if ns.db and ns.db.settings.debug then
		ns.Print("|cff888888" .. tostring(msg) .. "|r")
	end
end

-- "Name-Realm" for the player, the form addon whispers and listing owners use.
function ns.PlayerKey()
	local name, realm = UnitFullName("player")
	if not realm or realm == "" then
		realm = GetNormalizedRealmName()
	end
	return name .. "-" .. (realm or "")
end
