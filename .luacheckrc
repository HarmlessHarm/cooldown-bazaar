-- luacheck config for the Cooldown Bazaar addon and its tests. WoW runs Lua 5.1.
std = "lua51"
max_line_length = 120
codes = true
exclude_files = { ".lua/", "node_modules/" }

-- Globals the addon defines
globals = {
	"CooldownBazaarDB",
	"SLASH_COOLDOWNBAZAAR1",
	"SlashCmdList",
}

-- WoW API the addon may read. Keep this list short and explicit.
read_globals = {
	"C_ChatInfo",
	"ChatFrame_RemoveChannel",
	"CreateFrame",
	"GetCoinTextureString",
	"GetNormalizedRealmName",
	"GetServerTime",
	"GetSpellCooldown",
	"GetTime",
	"JoinTemporaryChannel",
	"LeaveChannelByName",
	"NUM_CHAT_WINDOWS",
	"UnitFullName",
	"Uplink",
	"_G",
	"print",
}

files["addon/tests/"] = {
	std = "+busted",
	globals = { "_G" },
}
