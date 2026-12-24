-- The market: listings we know about, our own standing offers and our slot calendar.
--
-- Trust:
--   * "owner"  : the listing came straight from its owner (the game tells us the real sender).
--   * "uplink" : delivered by the Uplink app from the shared backend (not wired in yet).
--   * "relay"  : another player passed it on. It counts as "seen by others", not "confirmed by the
--                seller": it expires quickly, and an owner or Uplink copy always wins.
-- A relayed price can be wrong or forged, so nothing is ever booked on it: the seller's own OFFER
-- states the price the buyer accepts.
local _, ns = ...

local Market = {}
ns.Market = Market

local DAY = 24 * 3600
Market.RELAY_TTL = 6 * 3600
Market.OFFER_TTL = 7 * DAY
Market.MAX_LISTINGS = 500
Market.SYNC_PEERS = 10 -- players we compare notes with at once
Market.SYNC_GAP = 600 -- seconds before we compare with the same player again
Market.SEND_MAX = 40 -- listings sent to one player at a time
Market.MAX_PRICE = 100000 * 10000
Market.MAX_SLOTS = 20

local RANK = { relay = 1, uplink = 2, owner = 3 }

local function listingId(owner, cd)
	return owner .. ":" .. cd
end
Market.ListingId = listingId

local function count(t)
	local n = 0
	for _ in pairs(t) do
		n = n + 1
	end
	return n
end

-- Inserts or updates a listing. `source` is "owner", "relay" or "uplink"; `via` is who told us.
-- Returns the stored listing, or nil when it was ignored.
function Market.Upsert(l, source, via, now)
	now = now or ns.Now()
	local owner = ns.FullName(l.owner)
	if not (owner and l.cd and ns.GetCooldown(l.cd)) then
		return nil
	end
	if not (l.price and l.price > 0 and l.price <= Market.MAX_PRICE) then
		return nil
	end
	local listings, id = ns.store.listings, listingId(owner, l.cd)
	local old = listings[id]
	local updated = math.min(l.updated or 0, now)

	if source == "relay" then
		-- Nobody tells us about our own offers, and a stale copy doesn't revive a removed one.
		if owner == ns.PlayerKey() or updated <= (ns.store.removed[id] or -1) then
			return nil
		end
		if not old and count(listings) >= Market.MAX_LISTINGS then
			return nil
		end
	end

	if old and (RANK[old.source] > RANK[source] or (source == "relay" and updated <= (old.updated or 0))) then
		-- A weaker or older copy never overwrites; it only adds a witness.
		if source == "relay" and via then
			old.witnesses[via] = now
		end
		return old
	end

	local bundle, bundlePrice = l.bundle, l.bundlePrice
	if not (bundle and bundle > 1 and bundlePrice and bundlePrice > 0 and bundlePrice <= Market.MAX_PRICE) then
		bundle, bundlePrice = nil, nil
	end
	local new = {
		owner = owner,
		cd = l.cd,
		price = l.price,
		bundle = bundle,
		bundlePrice = bundlePrice,
		nextReady = l.nextReady,
		slotsFree = l.slotsFree,
		expires = math.min(l.expires or math.huge, now + (source == "relay" and Market.RELAY_TTL or Market.OFFER_TTL)),
		updated = updated,
		share = l.share == true,
		source = source,
		seen = now,
		witnesses = {},
	}
	if new.expires <= now then
		return nil
	end
	if source == "relay" and via then
		if old then
			new.witnesses = old.witnesses
		end
		new.witnesses[via] = now
	end
	listings[id] = new
	return new
end

function Market.Expire(now)
	now = now or ns.Now()
	for id, l in pairs(ns.store.listings) do
		if l.expires <= now then
			ns.store.listings[id] = nil
		end
	end
	for id, t in pairs(ns.store.removed) do
		if t + Market.OFFER_TTL <= now then
			ns.store.removed[id] = nil
		end
	end
end

-- Listings, cheapest first. Filters: cd, search (cooldown or seller), onlineOnly, hideRelayed.
function Market.Find(filter)
	filter = filter or {}
	local out, now = {}, ns.Now()
	local search = (filter.search or ""):lower()
	for _, l in pairs(ns.store.listings) do
		local keep = l.expires > now and (not filter.cd or l.cd == filter.cd)
		if keep and search ~= "" then
			local text = (l.owner .. " " .. ns.GetCooldown(l.cd).name):lower()
			keep = text:find(search, 1, true) ~= nil
		end
		if keep and filter.onlineOnly then
			keep = ns.Comm.online[l.owner] ~= nil
		end
		if keep and filter.hideRelayed then
			keep = l.source ~= "relay"
		end
		if keep then
			out[#out + 1] = l
		end
	end
	table.sort(out, function(a, b)
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.owner .. a.cd < b.owner .. b.cd
	end)
	return out
end

-- What `slots` cost on a listing or offer: whole bundles first, the rest per slot.
function Market.Total(l, slots)
	if l.bundle and l.bundlePrice then
		return math.floor(slots / l.bundle) * l.bundlePrice + (slots % l.bundle) * l.price
	end
	return slots * l.price
end

-- Our slot calendar ----------------------------------------------------------

-- Stretches in which our cooldown is promised, soonest first: { from, till, booking, step }.
-- When a craft runs late, everything after it moves along.
function Market.Promised(cd)
	local group, me = ns.GetCooldown(cd).group, ns.PlayerKey()
	local bookings = {}
	for _, b in pairs(ns.store.bookings) do
		if b.owner == me and (b.state == "offered" or b.state == "accepted") and b.first then
			if ns.GetCooldown(b.cd).group == group then
				bookings[#bookings + 1] = b
			end
		end
	end
	table.sort(bookings, function(a, b)
		if a.first ~= b.first then
			return a.first < b.first
		end
		return a.id < b.id
	end)
	local out, cursor = {}, math.max(ns.Now(), ns.ReadyAt(cd))
	for _, b in ipairs(bookings) do
		local step = ns.GetCooldown(b.cd).duration
		local done = b.delivered or 0
		local from = math.max(cursor, b.first + done * step)
		cursor = from + (b.slots - done) * step
		out[#out + 1] = { from = from, till = cursor, booking = b, step = step }
	end
	return out
end

-- The first moment we can craft `slots` in a row without breaking a promise.
function Market.NextFree(cd, slots)
	local length = (slots or 1) * ns.GetCooldown(cd).duration
	local t = math.max(ns.Now(), ns.ReadyAt(cd))
	for _, p in ipairs(Market.Promised(cd)) do
		if t + length <= p.from then
			break
		end
		t = p.till
	end
	return t
end

-- The next `n` slots: { at, booking or nil }.
function Market.Calendar(cd, n)
	local step = ns.GetCooldown(cd).duration
	local out, t = {}, math.max(ns.Now(), ns.ReadyAt(cd))
	local function fill(till)
		while #out < n and t + step <= till do
			out[#out + 1] = { at = t }
			t = t + step
		end
	end
	for _, p in ipairs(Market.Promised(cd)) do
		fill(p.from)
		t = p.from
		while #out < n and t < p.till do
			out[#out + 1] = { at = t, booking = p.booking }
			t = t + p.step
		end
	end
	fill(math.huge)
	return out
end

local function freeThisWeek(cd)
	local free, till = 0, ns.Now() + 7 * DAY
	for _, slot in ipairs(Market.Calendar(cd, 99)) do
		if not slot.booking and slot.at < till then
			free = free + 1
		end
	end
	return free
end

-- Our own standing offers --------------------------------------------------

function Market.MyOffers()
	local me = ns.PlayerKey()
	ns.store.offers[me] = ns.store.offers[me] or {}
	return ns.store.offers[me]
end

-- offer = { price, bundle, bundlePrice } in copper. `readyIn` (seconds) is optional.
function Market.SetOffer(cd, offer, readyIn)
	if not ns.GetCooldown(cd) then
		return false, "Unknown cooldown " .. tostring(cd)
	end
	local price = tonumber(offer.price)
	if not price or price < 1 or price > Market.MAX_PRICE then
		return false, "Set a price per slot"
	end
	local bundle, bundlePrice = tonumber(offer.bundle), tonumber(offer.bundlePrice)
	if (bundle == nil) ~= (bundlePrice == nil) then
		return false, "A bundle needs both a size and a price"
	end
	if bundle and (bundle < 2 or bundle > Market.MAX_SLOTS or bundle % 1 ~= 0 or bundlePrice < 1) then
		return false, "A bundle is 2 to " .. Market.MAX_SLOTS .. " slots"
	end
	if readyIn then
		ns.SetReadyIn(cd, readyIn)
	end
	Market.MyOffers()[cd] = {
		price = math.floor(price),
		bundle = bundle,
		bundlePrice = bundlePrice and math.floor(bundlePrice),
	}
	Market.RefreshOffers()
	return true
end

function Market.RemoveOffer(cd)
	if not Market.MyOffers()[cd] then
		return false
	end
	Market.MyOffers()[cd] = nil
	ns.store.listings[listingId(ns.PlayerKey(), cd)] = nil
	ns.Comm.Broadcast("UNLIST", { cd = cd })
	ns.Changed()
	return true
end

-- Brings our listings in line with our offers and calendar, and tells the players online about the
-- ones that changed. Called when something we did or booked may have moved them, and at login.
function Market.RefreshOffers()
	local me, now = ns.PlayerKey(), ns.Now()
	for cd, offer in pairs(Market.MyOffers()) do
		local free = Market.NextFree(cd, 1)
		local new = {
			owner = me,
			cd = cd,
			price = offer.price,
			bundle = offer.bundle,
			bundlePrice = offer.bundlePrice,
			nextReady = free > now and free or 0,
			slotsFree = freeThisWeek(cd),
			expires = now + Market.OFFER_TTL,
			updated = now,
			share = ns.db.settings.shareBeyondGame,
		}
		local old = ns.store.listings[listingId(me, cd)]
		local same = old ~= nil and old.updated > now - DAY
		for _, field in ipairs({ "price", "bundle", "bundlePrice", "nextReady", "slotsFree", "share" }) do
			same = same and old[field] == new[field]
		end
		if not same then
			Market.Upsert(new, "owner", me, now)
			ns.Comm.Broadcast("LIST", new)
		end
	end
	ns.Changed()
end

-- One line for Trade chat, or nil without offers. Cut at whole offers to fit a chat message.
function Market.TradeLine()
	local line, any = "Crafting cooldowns for sale:", false
	for _, cd in ipairs(ns.COOLDOWNS) do
		local offer = Market.MyOffers()[cd.id]
		if offer then
			local part = (any and ", " or " ") .. cd.name .. " " .. ns.Money(offer.price)
			if offer.bundle then
				part = part .. string.format(" (%d for %s)", offer.bundle, ns.Money(offer.bundlePrice))
			end
			if #line + #part <= 200 then
				line, any = line .. part, true
			end
		end
	end
	return any and (line .. ". Your mats, back by COD mail. Whisper me!") or nil
end

-- Gossip ---------------------------------------------------------------------

-- A hash of what we know, so two clients can tell cheaply whether they differ.
function Market.CacheHash()
	local keys = {}
	for id, l in pairs(ns.store.listings) do
		keys[#keys + 1] = id .. "@" .. l.updated
	end
	table.sort(keys)
	return ns.Codec.Hash(table.concat(keys, ",")), #keys
end

local compared, answered = {}, {} -- player -> when we last sent HELLO / our listings

-- Compares notes with some players online we haven't talked to recently.
function Market.Sync()
	local now, left = ns.Now(), Market.SYNC_PEERS
	local hash, n = Market.CacheHash()
	for _, who in ipairs(ns.Comm.Peers()) do
		if left > 0 and now - (compared[who] or 0) >= Market.SYNC_GAP then
			compared[who] = now
			left = left - 1
			ns.Comm.Send(who, "HELLO", { cacheHash = hash, count = n })
		end
	end
end

-- Our own listings first, then the freshest we know.
function Market.SendListings(target)
	local me, out = ns.PlayerKey(), {}
	for _, l in pairs(ns.store.listings) do
		if l.owner ~= target then
			out[#out + 1] = l
		end
	end
	table.sort(out, function(a, b)
		if (a.owner == me) ~= (b.owner == me) then
			return a.owner == me
		end
		if a.updated ~= b.updated then
			return a.updated > b.updated
		end
		return a.owner .. a.cd < b.owner .. b.cd
	end)
	for i = 1, math.min(#out, Market.SEND_MAX) do
		ns.Comm.Send(target, "LIST", out[i])
	end
end

function Market.OnHello(sender, msg)
	local hash, n = Market.CacheHash()
	local now = ns.Now()
	if msg.cacheHash == hash or now - (answered[sender] or 0) < Market.SYNC_GAP / 2 then
		return
	end
	answered[sender] = now
	if not msg.reply then
		-- Ask for theirs too. A reply is never answered with another HELLO.
		compared[sender] = now
		ns.Comm.Send(sender, "HELLO", { cacheHash = hash, count = n, reply = true })
	end
	Market.SendListings(sender)
end

function Market.OnList(sender, msg)
	local source = ns.FullName(msg.owner) == sender and "owner" or "relay"
	if Market.Upsert(msg, source, sender) then
		ns.Changed()
	end
end

function Market.OnUnlist(sender, msg)
	if msg.cd and ns.GetCooldown(msg.cd) then
		local id = listingId(sender, msg.cd)
		ns.store.listings[id] = nil
		ns.store.removed[id] = ns.Now()
		ns.Changed()
	end
end

function Market.Register()
	compared, answered = {}, {}
	ns.Comm.On("HELLO", Market.OnHello)
	ns.Comm.On("LIST", Market.OnList)
	ns.Comm.On("UNLIST", Market.OnUnlist)
end
