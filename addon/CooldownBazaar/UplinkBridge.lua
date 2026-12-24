-- NOT LOADED YET: the .toc leaves this file out while the addon runs on its own (docs/architecture.md).
--
-- Optional bridge to the Uplink hub addon. Everything here is a no-op when Uplink isn't installed:
-- the market keeps working with in-game messages only.
--
-- Outbound (uplink/manifest.json, source "outbox"):
--   kind "listing"  : our own standing offers, and listings we saw from others that carry
--                     share = true (relaying for players without Uplink).
--   kind "booking"  : bookings we are part of.
-- Inbound: { listings = { ... }, bookings = { ... } } from the shared backend, merged at login.
--
-- The hub API (Register, Send, OnInbound) is the draft in Uplink's docs/architecture.md section 4;
-- the hub isn't built yet, so keep this file small and easy to adjust.
local _, ns = ...

local Bridge = {}
ns.UplinkBridge = Bridge

function Bridge.Available()
	return type(Uplink) == "table" and type(Uplink.Register) == "function"
end

function Bridge.Init()
	if not Bridge.Available() then
		return
	end
	Uplink:Register(ns.PLUGIN_ID, { schema = 1 })
	Uplink:OnInbound(ns.PLUGIN_ID, Bridge.OnInbound)
	ns.Debug("Uplink found, plugin registered")
end

function Bridge.OnInbound(data)
	if type(data) ~= "table" then
		return
	end
	for _, l in ipairs(data.listings or {}) do
		ns.Market.Upsert(l, "uplink", nil)
	end
	for id, b in pairs(data.bookings or {}) do
		ns.store.bookings[id] = b
	end
end

-- Called at PLAYER_LOGOUT: hand the hub what the backend should know. Data only moves at login,
-- /reload and logout, like everything Uplink does.
function Bridge.Flush()
	if not Bridge.Available() then
		return
	end
	local me = ns.PlayerKey()
	for _, l in pairs(ns.store.listings) do
		local mine = l.owner == me
		if mine or (l.share and l.source ~= "uplink") then
			Uplink:Send(ns.PLUGIN_ID, "listing", {
				listing = l,
				relayed = not mine,
				witnesses = l.witnesses,
			})
		end
	end
	for _, b in pairs(ns.store.bookings) do
		if b.owner == me or b.buyer == me then
			Uplink:Send(ns.PLUGIN_ID, "booking", b)
		end
	end
end
