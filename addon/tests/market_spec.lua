local mock = require("addon.tests.mock.wow")

describe("Market", function()
	local ns, wow
	before_each(function()
		ns, wow = mock.load()
	end)

	local function listing(owner, price)
		return { owner = owner, cd = "mooncloth", price = price, expires = wow.now + 86400, share = true }
	end

	it("trusts a listing that came from its owner", function()
		ns.Market.OnList("Tailor-Realm", listing("Tailor-Realm", 50000))
		local l = ns.db.listings["Tailor-Realm:mooncloth"]
		assert.are.equal("owner", l.source)
	end)

	it("marks a passed-on listing as relayed, with a short expiry and a witness", function()
		ns.Market.OnList("Friend-Realm", listing("Tailor-Realm", 50000))
		local l = ns.db.listings["Tailor-Realm:mooncloth"]
		assert.are.equal("relay", l.source)
		assert.is_true(l.expires <= wow.now + ns.Market.RELAY_TTL)
		assert.is_not_nil(l.witnesses["Friend-Realm"])
	end)

	it("never lets a relayed copy overwrite the owner's, but counts the witness", function()
		ns.Market.OnList("Tailor-Realm", listing("Tailor-Realm", 50000))
		ns.Market.OnList("Liar-Realm", listing("Tailor-Realm", 1))
		local l = ns.db.listings["Tailor-Realm:mooncloth"]
		assert.are.equal(50000, l.price)
		assert.are.equal("owner", l.source)
		assert.is_not_nil(l.witnesses["Liar-Realm"])
	end)

	it("ignores cooldowns it doesn't know", function()
		ns.Market.OnList("X-Realm", { owner = "X-Realm", cd = "not_a_cooldown" })
		assert.is_nil(next(ns.db.listings))
	end)

	it("expires old listings", function()
		ns.Market.OnList("Friend-Realm", listing("Tailor-Realm", 50000))
		wow.now = wow.now + ns.Market.RELAY_TTL + 1
		ns.Market.Expire()
		assert.is_nil(next(ns.db.listings))
	end)

	it("lists our own offer and answers a HELLO with a different hash", function()
		assert.is_true(ns.Market.SetOffer("transmute_arcanite", 120000, 10))
		ns.Comm.online["Buyer-Realm"] = wow.now
		ns.Market.OnHello("Buyer-Realm", { cacheHash = "00000000", count = 0 })
		assert.are.equal(1, #ns.Comm.queue)
		assert.are.equal("Buyer-Realm", ns.Comm.queue[1].target)
		assert.matches("^LIST|", ns.Comm.queue[1].text)
	end)

	it("only lets the two parties change a booking", function()
		local offer = ns.Market.OnBookingUpdate("offered")
		offer("Tailor-Realm", {
			booking = "b1",
			owner = "Tailor-Realm",
			buyer = "Tester-Realm",
			cd = "mooncloth",
			slots = 2,
			price = 40000,
		})
		ns.Market.OnBookingUpdate("cancelled")("Stranger-Realm", { booking = "b1" })
		assert.are.equal("offered", ns.db.bookings.b1.state)
		ns.Market.OnBookingUpdate("accepted")("Tester-Realm", { booking = "b1" })
		assert.are.equal("accepted", ns.db.bookings.b1.state)
	end)
end)

describe("Comm", function()
	it("paces whispers to one per interval", function()
		local ns, wow = mock.load()
		ns.Comm.Send("A-Realm", "ACCEPT", { booking = "b1" })
		ns.Comm.Send("B-Realm", "ACCEPT", { booking = "b2" })
		ns.Comm.Pump(ns.Comm.SEND_INTERVAL)
		assert.are.equal(1, #wow.sent)
		assert.are.equal("WHISPER", wow.sent[1].kind)
		ns.Comm.Pump(0.1)
		assert.are.equal(1, #wow.sent)
		ns.Comm.Pump(ns.Comm.SEND_INTERVAL)
		assert.are.equal(2, #wow.sent)
	end)

	it("ignores addon messages that aren't whispers", function()
		local ns = mock.load()
		local got
		ns.Comm.On("ACCEPT", function()
			got = true
		end)
		ns.Comm.OnAddonMessage(ns.Comm.PREFIX, "ACCEPT|1|b1", "CHANNEL", "X-Realm")
		assert.is_nil(got)
		ns.Comm.OnAddonMessage(ns.Comm.PREFIX, "ACCEPT|1|b1", "WHISPER", "X-Realm")
		assert.is_true(got)
	end)
end)
