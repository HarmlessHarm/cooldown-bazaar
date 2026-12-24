-- The profession cooldowns the market supports, and when our own are ready.
--
-- Permissive on purpose: the addon never checks whether the seller really knows a recipe. A listing
-- is a promise between players; COD mail settles the payment.
--
-- docs/cooldowns.md says where each duration and spell id comes from and which are still unseen.
-- Ids are stable lowercase slugs: they go over the wire, so never rename one.
-- `group`: cooldowns that share one timer. Most transmutes do; the lesser two have their own.
local _, ns = ...

local HOUR = 3600
local MIN_COOLDOWN = 60 -- anything shorter is the global cooldown or a cast
local CLOCK_WRAP = 2 ^ 32 / 1000 -- GetTime counts in 32-bit milliseconds

ns.COOLDOWNS = {
	{
		id = "transmute_arcanite",
		profession = "Alchemy",
		name = "Transmute: Arcanite",
		short = "Arcanite",
		duration = 48 * HOUR,
		spells = { 17187 },
		group = "transmute",
	},
	{
		id = "transmute_elemental",
		profession = "Alchemy",
		name = "Elemental transmutes",
		short = "Elemental",
		duration = 24 * HOUR,
		spells = { 17559, 17560, 17561, 17562, 17563, 17564, 17565, 17566, 25146 },
		group = "transmute",
	},
	{
		id = "transmute_legionite",
		profession = "Alchemy",
		name = "Transmute: Legionite",
		short = "Legionite",
		duration = 24 * HOUR,
		spells = { 1317279 },
		group = "transmute",
	},
	{
		id = "transmute_truesilver",
		profession = "Alchemy",
		name = "Mithril to Truesilver",
		short = "Truesilver",
		duration = 1 * HOUR,
		spells = { 11480 },
	},
	{
		id = "transmute_gold",
		profession = "Alchemy",
		name = "Iron to Gold",
		short = "Gold",
		duration = 1 * HOUR,
		spells = { 11479 },
	},
	{
		id = "mooncloth",
		profession = "Tailoring",
		name = "Mooncloth",
		short = "Mooncloth",
		duration = 96 * HOUR,
		spells = { 18560 },
	},
	{
		id = "salt_shaker",
		profession = "Leatherworking",
		name = "Refined Deeprock Salt",
		short = "Deeprock Salt",
		duration = 72 * HOUR,
		item = 15846,
	},
	{
		id = "cured_rugged_hide",
		profession = "Leatherworking",
		name = "Cured Rugged Hide",
		short = "Rugged Hide",
		duration = 72 * HOUR,
		spells = { 19047 },
	},
}

local byId, bySpell = {}, {}
for _, cd in ipairs(ns.COOLDOWNS) do
	cd.group = cd.group or cd.id
	byId[cd.id] = cd
	for _, spell in ipairs(cd.spells or {}) do
		bySpell[spell] = cd
	end
end

function ns.GetCooldown(id)
	return byId[id]
end

function ns.IsCooldownSpell(spell)
	return bySpell[spell] ~= nil
end

-- Seconds left and the full length, or nil when the client says nothing usable.
local function left(start, duration)
	if type(start) ~= "number" or type(duration) ~= "number" or start == 0 or duration < MIN_COOLDOWN then
		return nil
	end
	local clock = GetTime()
	if start > clock then
		start = start - CLOCK_WRAP
	end
	local remaining = start + duration - clock
	if remaining <= 0 then
		return nil
	end
	return math.min(remaining, duration), duration
end

local function readSpell(spell)
	if C_Spell and C_Spell.GetSpellCooldown then
		local ok, seconds, full = pcall(function()
			local info = C_Spell.GetSpellCooldown(spell)
			return left(info and info.startTime, info and info.duration)
		end)
		if ok and seconds then
			return seconds, full
		end
	end
	-- Only answers once the profession window's data is loaded.
	if C_TradeSkillUI and C_TradeSkillUI.GetRecipeCooldown then
		local ok, seconds = pcall(function()
			local s = C_TradeSkillUI.GetRecipeCooldown(spell)
			return type(s) == "number" and s >= MIN_COOLDOWN and s or nil
		end)
		if ok and seconds then
			return seconds
		end
	end
end

local function readItem(item)
	if not (C_Container and C_Container.GetItemCooldown) then
		return nil
	end
	local ok, seconds, full = pcall(function()
		return left(C_Container.GetItemCooldown(item))
	end)
	if ok then
		return seconds, full
	end
end

local function myReady()
	local me = ns.PlayerKey()
	ns.store.ready[me] = ns.store.ready[me] or {}
	return ns.store.ready[me]
end

-- When our own cooldown is ready (server time), 0 when it is ready as far as we know.
function ns.ReadyAt(id)
	local t = myReady()[byId[id].group] or 0
	return t > ns.Now() and t or 0
end

-- The seller says when it is ready, for a cooldown the game doesn't report.
function ns.SetReadyIn(id, seconds)
	myReady()[byId[id].group] = seconds > 0 and (ns.Now() + math.floor(seconds)) or nil
end

-- Reads every cooldown that is running. Only a running one is believed: "not running" also is the answer
-- for a recipe the client hasn't loaded. Returns whether anything moved.
function ns.ReadCooldowns()
	local ready, changed = myReady(), false
	local longest = {}
	local function note(cd, key, seconds, full)
		if full then
			ns.db.observed[key] = math.floor(full + 0.5)
		end
		if seconds and seconds > (longest[cd.group] or 0) then
			longest[cd.group] = seconds
		end
	end
	for _, cd in ipairs(ns.COOLDOWNS) do
		for _, spell in ipairs(cd.spells or {}) do
			note(cd, "spell:" .. spell, readSpell(spell))
		end
		if cd.item then
			note(cd, "item:" .. cd.item, readItem(cd.item))
		end
	end
	for group, seconds in pairs(longest) do
		local at = ns.Now() + math.floor(seconds)
		if math.abs(at - (ready[group] or 0)) > 60 then
			ready[group] = at
			changed = true
		end
	end
	return changed
end
