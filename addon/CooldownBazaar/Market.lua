-- The market: listings we know about, our own standing offers, and bookings.
--
-- Trust (roadmap, Phase 2):
--   * "owner"  : the listing came straight from its owner (the game tells us the real sender).
--   * "uplink" : delivered by the Uplink app from the shared backend at login.
--   * "relay"  : another player passed it on. It counts as "seen by others", not "confirmed by
--                the seller": more witnesses make it more trusted, it expires quickly, and an
--                owner or Uplink copy always wins.
local _, ns = ...

local Market = {}
ns.Market = Market

Market.RELAY_TTL = 6 * 3600
Market.OFFER_TTL = 7 * 24 * 3600
local RANK = { relay = 1, uplink = 2, owner = 3 }

local function listingId(owner, cd)
	return owner .. ":" .. cd
end
Market.ListingId = listingId

-- Inserts or updates a listing. `source` is "owner", "relay" or "uplink"; `via` is who told us.
-- Returns the stored listing, or nil when it was ignored.
function Market.Upsert(l, source, via, now)
	now = now or ns.Now()
	if not (l.owner and l.cd and ns.GetCooldown(l.cd)) then
		return nil
	end
	local listings = ns.db.listings
	local id = listingId(l.owner, l.cd)
	local old = listings[id]

	if old and RANK[old.source] > RANK[source] then
		-- A weaker copy never overwrites a stronger one; it only adds a witness.
		if source == "relay" and via then
			old.witnesses = old.witnesses or {}
			old.witnesses[via] = now
		end
		return old
	end

	local expires = l.expires
	if source == "relay" then
		expires = math.min(expires or (now + Market.RELAY_TTL), now + Market.RELAY_TTL)
	end

	local new = {
		owner = l.owner,
		cd = l.cd,
		price = l.price,
		bundle = l.bundle,
		nextReady = l.nextReady,
		slotsFree = l.slotsFree,
		expires = expires or (now + Market.OFFER_TTL),
		share = l.share ~= false,
		source = source,
		seen = now,
		witnesses = (source == "relay" and old and old.source == "relay") and old.witnesses or {},
	}
	if source == "relay" and via then
		new.witnesses[via] = now
	end
	listings[id] = new
	return new
end

function Market.Expire(now)
	now = now or ns.Now()
	for id, l in pairs(ns.db.listings) do
		if l.expires and l.expires <= now then
			ns.db.listings[id] = nil
		end
	end
end

-- Listings for one cooldown, cheapest first.
function Market.Find(cd)
	local out = {}
	for _, l in pairs(ns.db.listings) do
		if l.cd == cd then
			out[#out + 1] = l
		end
	end
	table.sort(out, function(a, b)
		return (a.price or math.huge) < (b.price or math.huge)
	end)
	return out
end

-- Our own standing offers --------------------------------------------------

function Market.SetOffer(cd, price, bundle, slotsFree)
	if not ns.GetCooldown(cd) then
		return false, "unknown cooldown " .. tostring(cd)
	end
	local now = ns.Now()
	local remaining = ns.CooldownRemaining(cd)
	ns.db.offers[cd] = {
		cd = cd,
		price = price,
		bundle = bundle,
		slotsFree = slotsFree or 1,
		nextReady = remaining and (now + math.floor(remaining)) or nil,
		expires = now + Market.OFFER_TTL,
	}
	local me = ns.PlayerKey()
	local offer = ns.db.offers[cd]
	Market.Upsert({
		owner = me,
		cd = cd,
		price = offer.price,
		bundle = offer.bundle,
		nextReady = offer.nextReady,
		slotsFree = offer.slotsFree,
		expires = offer.expires,
		share = ns.db.settings.shareBeyondGame,
	}, "owner", me, now)
	return true
end

function Market.RemoveOffer(cd)
	ns.db.offers[cd] = nil
	ns.db.listings[listingId(ns.PlayerKey(), cd)] = nil
end

-- A hash of what we know, so two clients can tell cheaply whether they differ.
function Market.CacheHash()
	local keys = {}
	for id, l in pairs(ns.db.listings) do
		keys[#keys + 1] = id .. "@" .. tostring(l.nextReady or 0) .. "@" .. tostring(l.price or 0)
	end
	table.sort(keys)
	return ns.Codec.Hash(table.concat(keys, ",")), #keys
end

-- Message handlers -----------------------------------------------------------

function Market.SendListings(target)
	for _, l in pairs(ns.db.listings) do
		ns.Comm.Send(target, "LIST", l)
	end
end

function Market.OnHello(sender, msg)
	local hash = Market.CacheHash()
	if msg.cacheHash ~= hash then
		Market.SendListings(sender)
	end
end

function Market.OnList(sender, msg)
	local source = (msg.owner == sender) and "owner" or "relay"
	Market.Upsert(msg, source, sender)
end

function Market.OnReq(sender, msg)
	if msg.owner ~= ns.PlayerKey() then
		return
	end
	local cd = ns.GetCooldown(msg.cd)
	ns.Print(string.format("%s asks for %d x %s.", sender, msg.slots or 1, cd and cd.name or tostring(msg.cd)))
	-- TODO(phase 2): a request inbox in the UI; the seller answers with OFFER.
end

function Market.OnBookingUpdate(state)
	return function(sender, msg)
		local b = msg.booking and ns.db.bookings[msg.booking]
		if state == "offered" then
			b = b or {}
			b.id, b.owner, b.buyer, b.cd = msg.booking, msg.owner, msg.buyer, msg.cd
			b.slots, b.price, b.first = msg.slots, msg.price, msg.first
			ns.db.bookings[msg.booking] = b
		end
		if not b then
			return
		end
		-- Only the two parties of a booking may change it.
		if sender ~= b.owner and sender ~= b.buyer then
			return
		end
		b.state = state
		b.updated = ns.Now()
		if state == "delivered" then
			b.delivered = (b.delivered or 0) + 1
		end
	end
end

function Market.Register()
	local Comm = ns.Comm
	Comm.On("HELLO", Market.OnHello)
	Comm.On("LIST", Market.OnList)
	Comm.On("REQ", Market.OnReq)
	Comm.On("OFFER", Market.OnBookingUpdate("offered"))
	Comm.On("ACCEPT", Market.OnBookingUpdate("accepted"))
	Comm.On("CANCEL", Market.OnBookingUpdate("cancelled"))
	Comm.On("DELIVERED", Market.OnBookingUpdate("delivered"))
end

-- Say hello to everyone online with the addon; they answer with what we are missing.
function Market.Announce()
	local hash, count = Market.CacheHash()
	ns.Comm.Broadcast("HELLO", { cacheHash = hash, count = count })
end
