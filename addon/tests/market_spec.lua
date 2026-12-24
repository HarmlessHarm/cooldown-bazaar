local mock = require("addon.tests.mock.wow")

local HOUR, DAY = 3600, 86400

describe("Market", function()
	local ns, wow
	before_each(function()
		ns, wow = mock.load()
	end)

	local function listing(owner, price, updated)
		return {
			owner = owner,
			cd = "mooncloth",
			price = price,
			expires = wow.now + DAY,
			updated = updated or wow.now - 100,
		}
	end
	local ID = "Tina Weaver:mooncloth"

	it("trusts a listing that came from its owner", function()
		ns.Market.OnList("Tina Weaver", listing("Tina Weaver", 50000))
		assert.are.equal("owner", ns.store.listings[ID].source)
	end)

	it("marks a passed-on listing as relayed, with a short expiry and a witness", function()
		ns.Market.OnList("Fred Friend", listing("Tina Weaver", 50000))
		local l = ns.store.listings[ID]
		assert.are.equal("relay", l.source)
		assert.is_true(l.expires <= wow.now + ns.Market.RELAY_TTL)
		assert.is_not_nil(l.witnesses["Fred Friend"])
	end)

	it("never lets a relayed copy overwrite the owner's, but counts the witness", function()
		ns.Market.OnList("Tina Weaver", listing("Tina Weaver", 50000))
		ns.Market.OnList("Liam Liar", listing("Tina Weaver", 1, wow.now))
		local l = ns.store.listings[ID]
		assert.are.equal(50000, l.price)
		assert.are.equal("owner", l.source)
		assert.is_not_nil(l.witnesses["Liam Liar"])
	end)

	it("keeps the newest of two relayed copies", function()
		ns.Market.OnList("Fred Friend", listing("Tina Weaver", 60000, wow.now - 10))
		ns.Market.OnList("Olga Old", listing("Tina Weaver", 50000, wow.now - 500))
		assert.are.equal(60000, ns.store.listings[ID].price)
	end)

	it("forgets a listing its owner took down, also when others still pass it on", function()
		ns.Market.OnList("Tina Weaver", listing("Tina Weaver", 50000))
		ns.Market.OnUnlist("Tina Weaver", { cd = "mooncloth" })
		ns.Market.OnList("Fred Friend", listing("Tina Weaver", 50000))
		assert.is_nil(ns.store.listings[ID])
		wow.now = wow.now + 60
		ns.Market.OnList("Tina Weaver", listing("Tina Weaver", 55000, wow.now))
		assert.are.equal(55000, ns.store.listings[ID].price)
	end)

	it("believes nobody about our own offers", function()
		ns.Market.OnList("Liam Liar", listing("Tester Prime", 1))
		assert.is_nil(next(ns.store.listings))
	end)

	it("ignores unknown cooldowns and missing or absurd prices", function()
		ns.Market.OnList("Xena Ex", { owner = "Xena Ex", cd = "not_a_cooldown", price = 5 })
		ns.Market.OnList("Xena Ex", { owner = "Xena Ex", cd = "mooncloth" })
		ns.Market.OnList("Xena Ex", { owner = "Xena Ex", cd = "mooncloth", price = 0 })
		ns.Market.OnList("Xena Ex", { owner = "Xena Ex", cd = "mooncloth", price = 1e14 })
		assert.is_nil(next(ns.store.listings))
	end)

	it("strips colour and texture codes from names", function()
		ns.Market.OnList("Fred Friend", listing("|cffff0000Tina|r Weaver", 5))
		local _, l = next(ns.store.listings)
		assert.is_nil(l.owner:find("|", 1, true))
	end)

	it("expires old listings", function()
		ns.Market.OnList("Fred Friend", listing("Tina Weaver", 50000))
		wow.now = wow.now + ns.Market.RELAY_TTL + 1
		ns.Market.Expire()
		assert.is_nil(next(ns.store.listings))
	end)

	it("filters by seller, online and relayed", function()
		ns.Market.OnList("Tina Weaver", listing("Tina Weaver", 50000))
		ns.Market.OnList("Tina Weaver", listing("Zed Zeal", 40000))
		assert.are.equal("Zed Zeal", ns.Market.Find({ cd = "mooncloth" })[1].owner)
		assert.are.equal(1, #ns.Market.Find({ hideRelayed = true }))
		assert.are.equal(1, #ns.Market.Find({ search = "weav" }))
		assert.are.equal(2, #ns.Market.Find({ search = "MOON" }))
		assert.are.equal(0, #ns.Market.Find({ onlineOnly = true }))
	end)

	it("prices whole bundles first", function()
		local offer = { price = 100, bundle = 5, bundlePrice = 400 }
		assert.are.equal(300, ns.Market.Total(offer, 3))
		assert.are.equal(1000, ns.Market.Total(offer, 12))
	end)

	it("checks an offer before listing it", function()
		assert.is_false((ns.Market.SetOffer("mooncloth", {})))
		assert.is_false((ns.Market.SetOffer("mooncloth", { price = 5, bundle = 3 })))
		assert.is_false((ns.Market.SetOffer("mooncloth", { price = 5, bundle = 2.5, bundlePrice = 9 })))
		assert.is_false((ns.Market.SetOffer("nope", { price = 5 })))
		assert.is_true((ns.Market.SetOffer("mooncloth", { price = 5 })))
	end)

	it("reads a running cooldown and shares it between transmutes, not with the lesser ones", function()
		wow.spells[17187] = { _G.GetTime() - 8 * HOUR, 48 * HOUR }
		assert.is_true(ns.ReadCooldowns())
		local ready = wow.now + 40 * HOUR
		assert.are.equal(ready, ns.ReadyAt("transmute_arcanite"))
		assert.are.equal(ready, ns.ReadyAt("transmute_elemental"))
		assert.are.equal(0, ns.ReadyAt("transmute_gold"))
		assert.are.equal(48 * HOUR, ns.db.observed["spell:17187"])
		assert.is_false(ns.ReadCooldowns())
	end)

	it("isn't fooled by the global cooldown", function()
		wow.spells[17187] = { _G.GetTime(), 1.5 }
		assert.is_false(ns.ReadCooldowns())
		assert.are.equal(0, ns.ReadyAt("transmute_arcanite"))
	end)

	it("plans around promised slots", function()
		ns.Market.SetOffer("transmute_arcanite", { price = 100 }, 10 * HOUR)
		local ready = wow.now + 10 * HOUR
		ns.store.bookings.b1 = {
			id = "b1",
			owner = "Tester Prime",
			buyer = "Bo Buyer",
			cd = "transmute_arcanite",
			slots = 2,
			first = ready + 48 * HOUR,
			state = "accepted",
			updated = wow.now,
		}
		assert.are.equal(ready, ns.Market.NextFree("transmute_arcanite", 1))
		-- Two in a row only fit after the booking.
		assert.are.equal(ready + 144 * HOUR, ns.Market.NextFree("transmute_arcanite", 2))
		-- An elemental transmute uses the same cooldown.
		assert.are.equal(ready + 144 * HOUR, ns.Market.NextFree("transmute_elemental", 3))
		local days = ns.Market.Calendar("transmute_arcanite", 4)
		assert.is_nil(days[1].booking)
		assert.are.equal("b1", days[2].booking.id)
		assert.are.equal("b1", days[3].booking.id)
		assert.is_nil(days[4].booking)
	end)

	it("moves promises along when a craft runs late", function()
		ns.store.bookings.b1 = {
			id = "b1",
			owner = "Tester Prime",
			buyer = "Bo Buyer",
			cd = "mooncloth",
			slots = 1,
			first = wow.now - 10 * HOUR,
			state = "accepted",
			updated = wow.now,
		}
		assert.are.equal(wow.now + 96 * HOUR, ns.Market.NextFree("mooncloth", 1))
	end)

	it("keeps characters' offers apart and writes a Trade line that fits", function()
		for _, cd in ipairs(ns.COOLDOWNS) do
			ns.Market.SetOffer(cd.id, { price = 155000, bundle = 10, bundlePrice = 1500000 })
		end
		assert.is_true(#ns.Market.TradeLine() <= 255)
		ns.me = "Other Alt"
		assert.is_nil(ns.Market.TradeLine())
	end)
end)

describe("Comm", function()
	local ns, wow
	before_each(function()
		ns, wow = mock.load()
	end)

	it("paces whispers and sends deals before listings", function()
		ns.Comm.Send("Ana Smith", "UNLIST", { cd = "mooncloth" })
		ns.Comm.Send("Bo Buyer", "ACK", { mid = "m1" }, true)
		ns.Comm.Pump(5)
		assert.are.equal(1, #wow.sent)
		assert.are.equal("Bo Buyer", wow.sent[1].target)
		assert.are.equal("WHISPER", wow.sent[1].kind)
		ns.Comm.Pump(0.1)
		assert.are.equal(1, #wow.sent)
		ns.Comm.Pump(ns.Comm.SEND_INTERVAL)
		assert.are.equal(2, #wow.sent)
	end)

	it("keeps a throttled message for later", function()
		wow.sendResult = 3
		ns.Comm.Send("Ana Smith", "ACK", { mid = "m1" }, true)
		ns.Comm.Pump(5)
		assert.are.equal(1, #ns.Comm.urgent)
		wow.sendResult = 0
		ns.Comm.Pump(20)
		assert.are.equal(0, #ns.Comm.urgent)
	end)

	it("ignores addon messages that aren't whispers, and its own", function()
		local got = 0
		ns.Comm.On("ACK", function()
			got = got + 1
		end)
		ns.Comm.OnAddonMessage(ns.Comm.PREFIX, "ACK^1^m1", "CHANNEL", "Ana Smith")
		ns.Comm.OnAddonMessage(ns.Comm.PREFIX, "ACK^1^m1", "WHISPER", "Tester Prime")
		assert.are.equal(0, got)
		ns.Comm.OnAddonMessage(ns.Comm.PREFIX, "ACK^1^m1", "WHISPER", "Ana Smith")
		assert.are.equal(1, got)
	end)

	it("reads the member list, without channel marks and ourselves", function()
		ns.fire(
			"CHAT_MSG_CHANNEL_LIST",
			"*Ana Smith, Tester Prime, Bo Buyer",
			"",
			"",
			"5. CDBazaarNet",
			"",
			"",
			0,
			5,
			""
		)
		assert.are.equal(2, ns.Comm.CountOnline())
		assert.is_not_nil(ns.Comm.online["Ana Smith"])
		ns.fire("CHAT_MSG_CHANNEL_LEAVE", "", "Ana Smith", "", "5. CDBazaarNet", "", "", 0, 5, "CDBazaarNet")
		ns.fire("CHAT_MSG_CHANNEL_JOIN", "", "Zed Zeal", "", "1. General", "", "", 0, 1, "General")
		assert.are.equal(1, ns.Comm.CountOnline())
	end)

	it("notices a player isn't there and hides only the lines it caused", function()
		local line = "No player named 'Ana Smith' is currently playing."
		local hide = wow.filters.CHAT_MSG_SYSTEM
		assert.is_false(hide(nil, nil, line))
		ns.Comm.MarkOnline("Ana Smith")
		ns.Comm.Send("Ana Smith", "ACK", { mid = "m1" }, true)
		ns.Comm.Pump(5)
		assert.is_true(hide(nil, nil, line))
		ns.fire("CHAT_MSG_SYSTEM", line)
		assert.is_nil(ns.Comm.online["Ana Smith"])
	end)

	it("connects after login and asks who is there", function()
		wow.pass(15)
		assert.is_true(ns.Comm.IsConnected())
		ns.Comm.MarkOnline("Ana Smith")
		wow.pass(8)
		assert.matches("^HELLO", ns.Comm.queue[1].text)
	end)
end)
