-- Bookings between two players, from request to payment.
--
--   buyer REQ -> seller OFFER -> buyer ACCEPT -> buyer MATS -> seller DELIVERED (per slot) -> buyer RECEIVED
--
-- Either side can CANCEL until the first result is mailed; the buyer only until the mats are mailed.
-- Both sides keep their own copy and apply the same rules, so a message that doesn't fit is ignored.
--
-- The two are rarely online together. Every deal message waits in a saved outbox until the other addon
-- confirms it (ACK), goes out again when that player comes online, and never overtakes an earlier one.
local _, ns = ...

local Deals = {}
ns.Deals = Deals

local DAY = 24 * 3600
Deals.RETRY = 60 -- seconds before an unconfirmed message goes out again
Deals.TRIES = 5 -- per time the other player comes online
Deals.MAX_OPEN_PER_BUYER = 5
Deals.OPEN_TTL = 7 * DAY -- unanswered requests and offers
Deals.KEEP = 30 * DAY -- finished bookings

Deals.STEPS = { "Requested", "Offered", "Booked", "Mats sent", "COD sent" }

local OPEN = { requested = true, offered = true, accepted = true, delivered = true }

-- Who may move a booking, from which state.
local RULES = {
	OFFER = { by = "owner", from = { requested = true } },
	ACCEPT = { by = "buyer", from = { offered = true } },
	CANCEL = { from = { requested = true, offered = true, accepted = true } },
	MATS = { by = "buyer", from = { accepted = true } },
	DELIVERED = { by = "owner", from = { accepted = true } },
	RECEIVED = { by = "buyer", from = { delivered = true } },
}

local function newId()
	return string.format("%x%04x", ns.Now(), math.random(0, 65535))
end

function Deals.Get(id)
	return ns.store.bookings[id]
end

function Deals.Other(b)
	return b.owner == ns.PlayerKey() and b.buyer or b.owner
end

-- Applies one step to a booking. The same for our own clicks and the other player's messages.
-- Returns whether it was allowed.
local function apply(b, who, step, msg)
	local rule = RULES[step]
	if not rule.from[b.state] or (who ~= b.owner and who ~= b.buyer) then
		return false
	end
	if rule.by and b[rule.by] ~= who then
		return false
	end
	if step == "OFFER" then
		if not (msg.price and msg.price > 0 and msg.first) then
			return false
		end
		b.asked, b.price, b.first, b.state = b.price, msg.price, msg.first, "offered"
	elseif step == "ACCEPT" then
		b.state = "accepted"
	elseif step == "CANCEL" then
		if (b.delivered or 0) > 0 or (who == b.buyer and b.mats) then
			return false
		end
		b.state, b.cancelledBy = "cancelled", who
		b.reason = msg.reason and ns.Clean(msg.reason, 80) or nil
	elseif step == "MATS" then
		if b.mats then
			return false
		end
		b.mats = true
	elseif step == "DELIVERED" then
		if not msg.slot or msg.slot <= (b.delivered or 0) or msg.slot > b.slots then
			return false
		end
		b.delivered = msg.slot
		if b.delivered == b.slots then
			b.state = "delivered"
		end
	elseif step == "RECEIVED" then
		b.state = "done"
	end
	b.updated = ns.Now()
	return true
end

-- Outbox ---------------------------------------------------------------------

local function post(b, msgType, msg)
	msg = msg or {}
	msg.mid, msg.booking = newId(), b.id
	table.insert(ns.store.outbox, {
		from = ns.PlayerKey(),
		to = Deals.Other(b),
		type = msgType,
		msg = msg,
		at = ns.Now(),
		tries = 0,
	})
	Deals.Pump()
end

-- Is something we sent for this booking still unconfirmed?
function Deals.Waiting(b)
	local me = ns.PlayerKey()
	for _, item in ipairs(ns.store.outbox) do
		if item.from == me and item.msg.booking == b.id then
			return true
		end
	end
	return false
end

-- Sends the oldest unconfirmed message for each player who may be there. A player not seen online gets
-- one try, since the presence channel can miss someone.
function Deals.Pump()
	local me, now, seen = ns.PlayerKey(), ns.Now(), {}
	for _, item in ipairs(ns.store.outbox) do
		if item.from == me and not seen[item.to] then
			seen[item.to] = true
			local may = item.tries == 0 or (ns.Comm.online[item.to] and item.tries < Deals.TRIES)
			if may and now - (item.last or 0) >= Deals.RETRY then
				if ns.Comm.Send(item.to, item.type, item.msg, true) then
					item.last, item.tries = now, item.tries + 1
				end
			end
		end
	end
end

-- Forget earlier tries, for one player who just came online or (nil) for everyone, at login.
function Deals.Retry(who)
	for _, item in ipairs(ns.store.outbox) do
		if not who or item.to == who then
			item.tries, item.last = 0, nil
		end
	end
	Deals.Pump()
end

function Deals.OnAck(sender, msg)
	local me = ns.PlayerKey()
	for i, item in ipairs(ns.store.outbox) do
		if item.from == me and item.to == sender and item.msg.mid == msg.mid then
			table.remove(ns.store.outbox, i)
			Deals.Pump()
			ns.Changed()
			return
		end
	end
end

-- What the player does ---------------------------------------------------------

-- Asks a seller for slots. Returns the booking, or nil and why not.
function Deals.Request(listing, slots, note)
	local me = ns.PlayerKey()
	if listing.owner == me then
		return nil, "That is your own offer"
	end
	if not slots or slots < 1 or slots > ns.Market.MAX_SLOTS or slots % 1 ~= 0 then
		return nil, "Ask for 1 to " .. ns.Market.MAX_SLOTS .. " slots"
	end
	for _, b in pairs(ns.store.bookings) do
		if b.buyer == me and b.owner == listing.owner and b.cd == listing.cd and b.state == "requested" then
			return nil, "You already asked, waiting for " .. listing.owner
		end
	end
	local b = {
		id = newId(),
		owner = listing.owner,
		buyer = me,
		cd = listing.cd,
		slots = slots,
		price = ns.Market.Total(listing, slots),
		note = ns.Clean(note, 60),
		state = "requested",
		created = ns.Now(),
		updated = ns.Now(),
	}
	ns.store.bookings[b.id] = b
	post(b, "REQ", { cd = b.cd, slots = slots, price = b.price, note = b.note })
	ns.Changed()
	return b
end

local function act(id, step, msg)
	local b = Deals.Get(id)
	msg = msg or {}
	if not (b and apply(b, ns.PlayerKey(), step, msg)) then
		return false
	end
	post(b, step, msg)
	if b.owner == ns.PlayerKey() then
		ns.Market.RefreshOffers()
	end
	ns.Changed()
	return true
end

-- What the seller would answer right now: total price and first slot.
function Deals.Proposal(b)
	local offer = ns.Market.MyOffers()[b.cd]
	return offer and ns.Market.Total(offer, b.slots) or b.price, ns.Market.NextFree(b.cd, b.slots)
end

function Deals.Offer(id)
	local b = Deals.Get(id)
	if not b then
		return false
	end
	local price, first = Deals.Proposal(b)
	return act(id, "OFFER", { price = price, first = first })
end

function Deals.Accept(id)
	return act(id, "ACCEPT")
end

function Deals.Cancel(id, reason)
	return act(id, "CANCEL", { reason = reason })
end

function Deals.MatsSent(id)
	return act(id, "MATS")
end

function Deals.Delivered(id)
	local b = Deals.Get(id)
	return b ~= nil and act(id, "DELIVERED", { slot = (b.delivered or 0) + 1 })
end

function Deals.Received(id)
	return act(id, "RECEIVED")
end

-- What the other player's addon tells us -----------------------------------------

local function label(b)
	return string.format("%d x %s", b.slots, ns.GetCooldown(b.cd).name)
end

local function onRequest(sender, msg)
	local me = ns.PlayerKey()
	local id, slots = msg.booking and ns.Clean(msg.booking, 20) or "", msg.slots
	if id == "" or ns.store.bookings[id] or not (msg.cd and ns.GetCooldown(msg.cd)) then
		return
	end
	if not slots or slots < 1 or slots > ns.Market.MAX_SLOTS then
		return
	end
	if C_FriendList and C_FriendList.IsIgnored and C_FriendList.IsIgnored(sender) then
		return
	end
	local open = 0
	for _, b in pairs(ns.store.bookings) do
		if b.buyer == sender and b.owner == me and b.state == "requested" then
			open = open + 1
		end
	end
	if open >= Deals.MAX_OPEN_PER_BUYER then
		return
	end
	local b = {
		id = id,
		owner = me,
		buyer = sender,
		cd = msg.cd,
		slots = slots,
		price = msg.price or 0,
		note = ns.Clean(msg.note, 60),
		state = "requested",
		created = ns.Now(),
		updated = ns.Now(),
	}
	ns.store.bookings[id] = b
	ns.Print(sender .. " asks for " .. label(b) .. ". Type /cdb to answer.")
end

local NEWS = {
	OFFER = function(b)
		return string.format("%s offers %s for %s. Type /cdb to accept.", b.owner, label(b), ns.Money(b.price))
	end,
	ACCEPT = function(b)
		return b.buyer .. " accepted: " .. label(b) .. " is booked."
	end,
	CANCEL = function(b)
		return b.cancelledBy .. " cancelled " .. label(b) .. (b.reason and (" (" .. b.reason .. ")") or "") .. "."
	end,
	MATS = function(b)
		return b.buyer .. " mailed you the mats for " .. label(b) .. "."
	end,
	DELIVERED = function(b)
		return string.format("%s sent %d of %d by COD mail: %s.", b.owner, b.delivered, b.slots, label(b))
	end,
	RECEIVED = function(b)
		return b.buyer .. " received everything: " .. label(b) .. " is done."
	end,
}

-- Always confirmed, also when ignored: a message we already handled must stop coming.
local function onStep(step)
	return function(sender, msg)
		if msg.mid then
			ns.Comm.Send(sender, "ACK", { mid = msg.mid }, true)
		end
		if step == "REQ" then
			onRequest(sender, msg)
		else
			local b = msg.booking and Deals.Get(msg.booking)
			local mine = b and (b.owner == ns.PlayerKey() or b.buyer == ns.PlayerKey())
			if not (mine and apply(b, sender, step, msg)) then
				return
			end
			ns.Print(NEWS[step](b))
			if b.owner == ns.PlayerKey() then
				ns.Market.RefreshOffers()
			end
		end
		ns.Changed()
	end
end

function Deals.Register()
	ns.Comm.On("ACK", Deals.OnAck)
	ns.Comm.On("REQ", onStep("REQ"))
	for step in pairs(RULES) do
		ns.Comm.On(step, onStep(step))
	end
	ns.Comm.onArrival = Deals.Retry
end

-- Drops what nobody will answer any more and old finished bookings.
function Deals.Expire(now)
	now = now or ns.Now()
	for id, b in pairs(ns.store.bookings) do
		if (b.state == "requested" or b.state == "offered") and now - b.updated > Deals.OPEN_TTL then
			b.state, b.reason, b.updated = "cancelled", "no answer for 7 days", now
		elseif not OPEN[b.state] and now - b.updated > Deals.KEEP then
			ns.store.bookings[id] = nil
		end
	end
	for i = #ns.store.outbox, 1, -1 do
		if now - ns.store.outbox[i].at > 2 * Deals.OPEN_TTL then
			table.remove(ns.store.outbox, i)
		end
	end
end

-- Showing bookings -------------------------------------------------------------

-- What we can do with a booking now: a list of { label, run, main = bool, ask = bool (confirm first) }.
function Deals.Actions(b)
	local out, seller = {}, b.owner == ns.PlayerKey()
	local function add(text, run, main, ask)
		out[#out + 1] = {
			label = text,
			run = function()
				return run(b.id)
			end,
			main = main,
			ask = ask,
		}
	end
	if b.state == "requested" and seller then
		add("Offer this", Deals.Offer, true)
		add("Decline", function(id)
			return Deals.Cancel(id, "declined")
		end)
	elseif b.state == "offered" and not seller then
		add("Accept", Deals.Accept, true)
		add("No thanks", Deals.Cancel)
	elseif b.state == "accepted" and seller then
		add("COD sent", Deals.Delivered, true, not b.mats)
	elseif b.state == "accepted" and not b.mats then
		add("I mailed the mats", Deals.MatsSent, true)
	elseif b.state == "delivered" and not seller then
		add("Received", Deals.Received, true)
	end
	local cancellable = b.state == "accepted" and (b.delivered or 0) == 0 and (seller or not b.mats)
	if cancellable or (b.state == "requested" and not seller) or (b.state == "offered" and seller) then
		add("Cancel", Deals.Cancel, false, true)
	end
	return out
end

-- How many of Deals.STEPS are behind us.
function Deals.Progress(b)
	if b.state == "requested" then
		return 1
	elseif b.state == "offered" then
		return 2
	elseif b.state == "accepted" then
		return b.mats and 4 or 3
	end
	return 5
end

-- One line saying where the booking stands and who has to do what.
function Deals.Hint(b)
	local seller = b.owner == ns.PlayerKey()
	local text
	if b.state == "requested" then
		if seller then
			local price, first = Deals.Proposal(b)
			text = string.format("You would offer: %s, first slot %s.", ns.Money(price), ns.When(first):lower())
		else
			text = "Waiting for the seller's offer, about " .. ns.Money(b.price) .. "."
		end
	elseif b.state == "offered" then
		text = string.format("%s in total, first slot %s.", ns.Money(b.price), ns.When(b.first):lower())
		if not seller and b.asked and b.asked ~= b.price then
			text = text .. " The listing said " .. ns.Money(b.asked) .. "."
		end
	elseif b.state == "accepted" then
		local n = b.delivered or 0
		if seller then
			text = b.mats and "Mats are in the mail." or "Waiting for the mats."
			text = text .. string.format(" Craft, then mail it COD (%d of %d sent).", n, b.slots)
		elseif b.mats then
			text = string.format("Mats sent. %d of %d back by COD so far.", n, b.slots)
		else
			text = "Mail the mats to " .. b.owner .. ", then press the button."
		end
	elseif b.state == "delivered" then
		text = seller and "Everything is sent, waiting for the buyer to collect."
			or ("Pay the COD mail (" .. ns.Money(b.price) .. " in total).")
	elseif b.state == "done" then
		text = "Done, " .. ns.Money(b.price) .. "."
	else
		text = "Cancelled" .. (b.cancelledBy and (" by " .. b.cancelledBy) or "")
		text = text .. (b.reason and (": " .. b.reason) or "") .. "."
	end
	if Deals.Waiting(b) and OPEN[b.state] then
		text = text .. " Not delivered yet: " .. Deals.Other(b) .. " gets it when you are both online."
	end
	return text
end

-- Our bookings, those that need us first, then newest. `role` "owner" or "buyer" limits them.
function Deals.List(role)
	local me, out = ns.PlayerKey(), {}
	for _, b in pairs(ns.store.bookings) do
		if (role and b[role] == me) or (not role and (b.owner == me or b.buyer == me)) then
			out[#out + 1] = b
		end
	end
	local function rank(b)
		return Deals.NeedsUs(b) and 1 or OPEN[b.state] and 2 or 3
	end
	table.sort(out, function(a, b)
		if rank(a) ~= rank(b) then
			return rank(a) < rank(b)
		end
		if a.updated ~= b.updated then
			return a.updated > b.updated
		end
		return a.id < b.id
	end)
	return out
end

-- Is the next step ours? A seller without the mats is waiting, not late.
function Deals.NeedsUs(b)
	local first = Deals.Actions(b)[1]
	return first ~= nil and first.main == true and not first.ask
end

function Deals.CountNeedsUs()
	local n = 0
	for _, b in ipairs(Deals.List()) do
		if Deals.NeedsUs(b) then
			n = n + 1
		end
	end
	return n
end
