-- A small WoW API mock for busted. Only what the addon touches; extend as needed.
--
--   local ns, wow = require("addon.tests.mock.wow").load()      -- one player
--   local world = require("addon.tests.mock.wow").world()       -- several, whispering each other
local frames = require("addon.tests.mock.frames")

local M = {}

local FILES = {
	"Core.lua",
	"Cooldowns.lua",
	"Codec.lua",
	"Comm.lua",
	"Market.lua",
	"Deals.lua",
	"UI.lua",
	"Window.lua",
	"Minimap.lua",
	"Init.lua",
}

-- The client's globals, all reading from `wow`.
local function install(wow)
	wow.ui = frames.Install()
	_G.STANDARD_TEXT_FONT = "font"
	_G.date = os.date
	_G.GetMinimapShape = nil
	_G.GetCursorPosition = function()
		return unpack(wow.cursor)
	end
	_G.SlashCmdList = {}
	_G.CooldownBazaarDB = nil
	_G.GetServerTime = function()
		return wow.now
	end
	_G.GetTime = function()
		return wow.now - 1764000000
	end
	_G.GetUnitName = function()
		return wow.player
	end
	_G.UnitName = function()
		return wow.player:match("^(%S+) ?(.*)$")
	end
	_G.UnitGUID = function()
		return "Player-6944-0ABCDEF0"
	end
	_G.UnitFactionGroup = function()
		return "Alliance"
	end
	_G.print = function(s)
		wow.printed[#wow.printed + 1] = s
	end
	_G.C_Spell = {
		GetSpellCooldown = function(id)
			local cd = wow.spells[id]
			return { startTime = cd and cd[1] or 0, duration = cd and cd[2] or 0 }
		end,
	}
	_G.C_TradeSkillUI = { GetRecipeCooldown = function() end }
	_G.C_Container = {
		GetItemCooldown = function()
			return 0, 0, 1
		end,
	}
	_G.C_Timer = {
		After = function(seconds, fn)
			wow.timers[#wow.timers + 1] = { at = wow.now + seconds, fn = fn }
		end,
		NewTicker = function() end,
	}
	_G.C_ChatInfo = {
		SendAddonMessage = function(prefix, text, kind, target)
			assert(#text <= 255, "too long for an addon message")
			wow.sent[#wow.sent + 1] = { prefix = prefix, text = text, kind = kind, target = target }
			return wow.sendResult or 0
		end,
		RegisterAddonMessagePrefix = function() end,
		SendChatMessage = function(text, kind, _, channel)
			wow.said[#wow.said + 1] = { text = text, kind = kind, channel = channel }
		end,
	}
	_G.GetChannelName = function()
		return wow.channel
	end
	_G.JoinTemporaryChannel = function()
		wow.channel = 5
	end
	_G.ListChannelByName = function() end
	_G.GetChannelList = function()
		return 1, "General - Ironforge", false, 2, "Trade - City", false
	end
	_G.ChatFrame_AddMessageEventFilter = function(event, fn)
		wow.filters[event] = fn
	end
	_G.ChatFrame_SendTell = function(who)
		wow.tell = who
	end
end

local function state(opts)
	return {
		now = opts.now or 1764590000,
		player = opts.player or "Tester Prime",
		channel = 0,
		sent = {}, -- addon messages: { prefix, text, kind, target }
		said = {}, -- chat messages
		printed = {},
		timers = {},
		filters = {},
		cursor = { 0, 0 },
		spells = {}, -- spell id -> { startTime, duration }
	}
end

local function client()
	local ns = {}
	for _, file in ipairs(FILES) do
		assert(loadfile("addon/CooldownBazaar/" .. file))("CooldownBazaar", ns)
	end
	function ns.fire(event, ...)
		ns.frame.scripts.OnEvent(ns.frame, event, ...)
	end
	ns.fire("ADDON_LOADED", "CooldownBazaar")
	ns.fire("PLAYER_LOGIN")
	return ns
end

function M.load(opts)
	local wow = state(opts or {})
	install(wow)
	-- Runs the timers that are due after `seconds`.
	function wow.pass(seconds)
		wow.now = wow.now + seconds
		local due = wow.timers
		wow.timers = {}
		for _, timer in ipairs(due) do
			if timer.at <= wow.now then
				timer.fn()
			else
				wow.timers[#wow.timers + 1] = timer
			end
		end
	end
	return client(), wow
end

-- Several players in one Lua state. Each keeps its own saved data; whispers reach whoever is online.
function M.world()
	local wow = state({})
	install(wow)
	local world = { wow = wow, players = {}, lost = 0 }

	function world.add(name)
		wow.player = name
		_G.CooldownBazaarDB = nil
		local ns = client()
		assert(ns.PlayerKey() == name)
		ns.online = false
		world.players[name] = ns
		return ns
	end

	-- Comes online: both sides see it through the presence channel.
	function world.login(ns)
		ns.online = true
		for name, other in pairs(world.players) do
			if other ~= ns and other.online then
				other.Comm.MarkOnline(ns.PlayerKey())
				ns.Comm.MarkOnline(name)
			end
		end
		ns.Deals.Retry()
	end

	function world.logout(ns)
		ns.online = false
		ns.Comm.online = {}
		for _, other in pairs(world.players) do
			other.Comm.MarkOffline(ns.PlayerKey())
		end
	end

	-- Lets every queue run dry. `drop(text)` returning true loses that message.
	function world.run(drop)
		for _ = 1, 300 do
			local busy = false
			for name, ns in pairs(world.players) do
				if ns.online then
					wow.sent = {}
					ns.Deals.Pump()
					ns.Comm.Pump(20)
					for _, m in ipairs(wow.sent) do
						busy = true
						local to = world.players[m.target]
						if drop and drop(m.text) then
							world.lost = world.lost + 1
						elseif to and to.online then
							to.Comm.OnAddonMessage(m.prefix, m.text, m.kind, name)
						else
							ns.Comm.MarkOffline(m.target)
						end
					end
				end
			end
			if not busy then
				return
			end
		end
		error("the players never stop talking")
	end
	return world
end

return M
