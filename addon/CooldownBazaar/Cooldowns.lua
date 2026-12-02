-- The profession cooldowns the market supports.
--
-- Permissive on purpose (roadmap, Phase 2): the addon never checks whether the seller really
-- knows a recipe. A listing is a promise between players; COD mail settles the payment.
--
-- Durations and spell ids are UNVERIFIED for WoW Forever until the Phase 0 gossip test writes
-- them down (see docs/cooldowns.md). `spellId = nil` means "readiness is entered by hand".
-- Ids are stable lowercase slugs: they go over the wire and into Uplink, so never rename one.
local _, ns = ...

local HOUR = 3600

ns.COOLDOWNS = {
	-- Alchemy
	{
		id = "transmute_arcanite",
		profession = "alchemy",
		name = "Transmute: Arcanite",
		duration = 48 * HOUR,
		spellId = 17187,
	},
	{
		id = "transmute_elemental",
		profession = "alchemy",
		name = "Transmute: elemental (any)",
		duration = 24 * HOUR,
	},
	{
		id = "transmute_truesilver",
		profession = "alchemy",
		name = "Transmute: Mithril to Truesilver",
		duration = 48 * HOUR,
	},
	{
		id = "transmute_gold",
		profession = "alchemy",
		name = "Transmute: Iron to Gold",
		duration = 48 * HOUR,
	},
	-- Tailoring
	{
		id = "mooncloth",
		profession = "tailoring",
		name = "Mooncloth",
		duration = 92 * HOUR,
		spellId = 18560,
	},
	-- Leatherworking
	{
		id = "salt_shaker",
		profession = "leatherworking",
		name = "Refined Deeprock Salt (Salt Shaker)",
		duration = 72 * HOUR,
	},
	{
		id = "cured_rugged_hide",
		profession = "leatherworking",
		name = "Cured Rugged Hide",
		duration = 72 * HOUR,
	},
}

ns.COOLDOWN_BY_ID = {}
for _, cd in ipairs(ns.COOLDOWNS) do
	ns.COOLDOWN_BY_ID[cd.id] = cd
end

function ns.GetCooldown(id)
	return ns.COOLDOWN_BY_ID[id]
end

-- Seconds until our own cooldown is ready, 0 when ready, nil when the addon can't tell
-- (no spell id, or the spell isn't known by this character).
function ns.CooldownRemaining(id)
	local cd = ns.COOLDOWN_BY_ID[id]
	if not cd or not cd.spellId or not GetSpellCooldown then
		return nil
	end
	local start, duration = GetSpellCooldown(cd.spellId)
	if not start then
		return nil
	end
	if start == 0 or duration == 0 then
		return 0
	end
	local remaining = start + duration - GetTime()
	return remaining > 0 and remaining or 0
end
