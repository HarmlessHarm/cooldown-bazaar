-- luacheck config for the Cooldown Bazaar addon and its tests. WoW runs Lua 5.1.
std = "lua51"
max_line_length = 120
codes = true
exclude_files = { ".lua/", "node_modules/" }

-- Globals the addon defines
globals = {
	"CooldownBazaarDB",
	"CooldownBazaar_Toggle",
	"SLASH_COOLDOWNBAZAAR1",
	"SLASH_COOLDOWNBAZAAR2",
	"SlashCmdList",
	"UISpecialFrames",
}

-- WoW API the addon may read. Keep this list short and explicit.
read_globals = {
	"C_ChatInfo",
	"C_Container",
	"C_FriendList",
	"C_Spell",
	"C_Timer",
	"C_TradeSkillUI",
	"ChatFrameUtil",
	"ChatFrame_AddMessageEventFilter",
	"ChatFrame_RemoveChannel",
	"ChatFrame_SendTell",
	"CreateFrame",
	"ERR_CHAT_PLAYER_NOT_FOUND_S",
	"GameTooltip",
	"GetChannelList",
	"GetChannelName",
	"GetCursorPosition",
	"GetMinimapShape",
	"GetServerTime",
	"GetTime",
	"GetUnitName",
	"JoinTemporaryChannel",
	"ListChannelByName",
	"Minimap",
	"NUM_CHAT_WINDOWS",
	"STANDARD_TEXT_FONT",
	"SendChatMessage",
	"TRADE",
	"UIParent",
	"UnitFactionGroup",
	"UnitGUID",
	"UnitName",
	"Uplink",
	"date",
	"print",
}

files["addon/CooldownBazaar/Comm.lua"] = { globals = { "_G" } }
files["addon/CooldownBazaar/Window.lua"] = { globals = { "_G" } }
files["addon/tests/"] = {
	std = "+busted",
	globals = { "_G" },
}
