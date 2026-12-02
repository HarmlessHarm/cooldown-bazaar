-- A tiny WoW API mock for busted. Only what the addon touches; extend as needed.
-- Usage: local ns, wow = require("addon.tests.mock.wow").load()
local M = {}

local FILES = {
	"Core.lua",
	"Cooldowns.lua",
	"Codec.lua",
	"Comm.lua",
	"Market.lua",
	"UplinkBridge.lua",
}

function M.load(opts)
	opts = opts or {}
	local wow = {
		now = opts.now or 1764590000,
		player = opts.player or { "Tester", "Realm" },
		sent = {}, -- addon messages sent: { prefix, text, kind, target }
		printed = {},
	}

	_G.GetServerTime = function()
		return wow.now
	end
	_G.GetTime = function()
		return wow.now
	end
	_G.UnitFullName = function()
		return wow.player[1], wow.player[2]
	end
	_G.GetNormalizedRealmName = function()
		return wow.player[2]
	end
	_G.print = function(s)
		wow.printed[#wow.printed + 1] = s
	end
	_G.GetSpellCooldown = function()
		return 0, 0
	end
	_G.C_ChatInfo = {
		SendAddonMessage = function(prefix, text, kind, target)
			wow.sent[#wow.sent + 1] = { prefix = prefix, text = text, kind = kind, target = target }
		end,
		RegisterAddonMessagePrefix = function() end,
	}
	_G.JoinTemporaryChannel = function() end
	_G.LeaveChannelByName = function() end

	local ns = {}
	for _, file in ipairs(FILES) do
		local chunk = assert(loadfile("addon/CooldownBazaar/" .. file))
		chunk("CooldownBazaar", ns)
	end
	ns.LoadDB(nil)
	ns.Market.Register()
	return ns, wow
end

return M
