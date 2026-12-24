local mock = require("addon.tests.mock.wow")

describe("Two players", function()
	local world, seller, buyer, wow
	before_each(function()
		world = mock.world()
		wow = world.wow
		seller, buyer = world.add("Sara Seller"), world.add("Bo Buyer")
	end)

	local function onlyBooking(ns)
		local id, b = next(ns.store.bookings)
		assert.is_nil(next(ns.store.bookings, id))
		return b
	end

	-- Both online, the listing known to the buyer.
	local function meet()
		seller.Market.SetOffer("transmute_arcanite", { price = 140000, bundle = 3, bundlePrice = 400000 })
		world.login(seller)
		world.login(buyer)
		buyer.Market.Sync()
		world.run()
		return assert(buyer.Market.Find({ cd = "transmute_arcanite" })[1])
	end

	local function book(slots)
		local b = assert(buyer.Deals.Request(meet(), slots, "need it by Sunday"))
		world.run()
		assert.is_true(seller.Deals.Offer(b.id))
		world.run()
		assert.is_true(buyer.Deals.Accept(b.id))
		world.run()
		return b.id
	end

	local function states(id)
		return seller.store.bookings[id].state .. "/" .. buyer.store.bookings[id].state
	end

	it("find each other's offers with one comparison, both ways", function()
		buyer.Market.SetOffer("mooncloth", { price = 50000 })
		local l = meet()
		assert.are.equal("Sara Seller", l.owner)
		assert.are.equal("owner", l.source)
		assert.are.equal(1, #seller.Market.Find({ cd = "mooncloth" }))
	end)

	it("hear about new, changed and removed offers right away", function()
		meet()
		seller.Market.SetOffer("mooncloth", { price = 60000 })
		world.run()
		assert.are.equal(60000, buyer.Market.Find({ cd = "mooncloth" })[1].price)
		wow.now = wow.now + 5
		seller.Market.SetOffer("mooncloth", { price = 70000 })
		world.run()
		assert.are.equal(70000, buyer.Market.Find({ cd = "mooncloth" })[1].price)
		seller.Market.RemoveOffer("mooncloth")
		world.run()
		assert.are.equal(0, #buyer.Market.Find({ cd = "mooncloth" }))
	end)

	it("pass an offline seller's offer on as relayed", function()
		meet()
		world.logout(seller)
		local third = world.add("Tom Third")
		world.login(third)
		wow.now = wow.now + 700
		third.Market.Sync()
		world.run()
		assert.are.equal("relay", third.Market.Find({ cd = "transmute_arcanite" })[1].source)
	end)

	it("go from request to paid", function()
		local id = book(3)
		assert.are.equal("accepted/accepted", states(id))
		assert.are.equal(400000, buyer.store.bookings[id].price)
		assert.are.equal("need it by Sunday", seller.store.bookings[id].note)
		buyer.Deals.MatsSent(id)
		world.run()
		assert.is_true(seller.store.bookings[id].mats)
		for n = 1, 3 do
			assert.is_true(seller.Deals.Delivered(id))
			world.run()
			assert.are.equal(n, buyer.store.bookings[id].delivered)
		end
		assert.are.equal("delivered/delivered", states(id))
		assert.is_false(seller.Deals.Delivered(id))
		buyer.Deals.Received(id)
		world.run()
		assert.are.equal("done/done", states(id))
		assert.are.equal(0, #seller.store.outbox + #buyer.store.outbox)
	end)

	it("book without ever being online together for longer than a login", function()
		local l = meet()
		world.logout(seller)
		local b = assert(buyer.Deals.Request(l, 1))
		world.run()
		assert.is_true(buyer.Deals.Waiting(b))
		assert.is_nil(next(seller.store.bookings))

		-- The seller comes online: the request arrives by itself.
		world.login(seller)
		world.run()
		assert.are.equal("requested/requested", states(b.id))
		assert.is_false(buyer.Deals.Waiting(b))

		-- Seller answers while the buyer is gone.
		world.logout(buyer)
		seller.Deals.Offer(b.id)
		world.run()
		world.login(buyer)
		world.run()
		assert.are.equal("offered/offered", states(b.id))
	end)

	it("survive lost messages, in order and without doubles", function()
		local l = meet()
		local n = 0
		local function flaky()
			n = n + 1
			return n % 3 == 1
		end
		local b = assert(buyer.Deals.Request(l, 2))
		local function settle()
			for _ = 1, 6 do
				world.run(flaky)
				wow.now = wow.now + 61
			end
		end
		settle()
		seller.Deals.Offer(b.id)
		settle()
		buyer.Deals.Accept(b.id)
		buyer.Deals.MatsSent(b.id)
		settle()
		seller.Deals.Delivered(b.id)
		seller.Deals.Delivered(b.id)
		settle()
		assert.is_true(world.lost > 0)
		assert.are.equal("delivered/delivered", states(b.id))
		assert.are.equal(2, buyer.store.bookings[b.id].delivered)
		assert.are.equal(0, #seller.store.outbox + #buyer.store.outbox)
	end)

	it("agree when a cancel crosses an accept", function()
		local b = assert(buyer.Deals.Request(meet(), 1))
		world.run()
		seller.Deals.Offer(b.id)
		world.run()
		seller.Deals.Cancel(b.id, "changed my mind")
		buyer.Deals.Accept(b.id)
		world.run()
		assert.are.equal("cancelled/cancelled", states(b.id))
	end)

	it("don't let the buyer cancel once the mats are on their way", function()
		local id = book(1)
		buyer.Deals.MatsSent(id)
		assert.is_false(buyer.Deals.Cancel(id))
		assert.is_true(seller.Deals.Cancel(id))
	end)

	it("keep strangers out of a booking", function()
		local id = book(1)
		for _, step in ipairs({ "CANCEL", "MATS", "DELIVERED", "RECEIVED" }) do
			seller.Comm.OnAddonMessage("CDBazaar", step .. "^1^x1^" .. id .. "^1", "WHISPER", "Eve Evil")
		end
		-- And the buyer can't play the seller.
		seller.Comm.OnAddonMessage("CDBazaar", "DELIVERED^1^x2^" .. id .. "^1", "WHISPER", "Bo Buyer")
		assert.are.equal("accepted", seller.store.bookings[id].state)
		assert.is_nil(seller.store.bookings[id].mats)
	end)

	it("can't be sent an offer that was never asked for", function()
		world.login(buyer)
		buyer.Comm.OnAddonMessage("CDBazaar", "OFFER^1^x1^b9^5^5", "WHISPER", "Eve Evil")
		assert.is_nil(next(buyer.store.bookings))
	end)

	it("limits how many requests one player can leave", function()
		for i = 1, 20 do
			local text = "REQ^1^m" .. i .. "^b" .. i .. "^mooncloth^1^5"
			seller.Comm.OnAddonMessage("CDBazaar", text, "WHISPER", "Eve Evil")
		end
		assert.are.equal(seller.Deals.MAX_OPEN_PER_BUYER, #seller.Deals.List())
	end)

	it("shows the buyer when the price isn't what the listing said", function()
		local b = assert(buyer.Deals.Request(meet(), 1))
		world.run()
		seller.Market.SetOffer("transmute_arcanite", { price = 200000 })
		seller.Deals.Offer(b.id)
		world.run()
		assert.matches("20g in total", buyer.Deals.Hint(buyer.store.bookings[b.id]))
		assert.matches("listing said 14g", buyer.Deals.Hint(buyer.store.bookings[b.id]))
	end)

	it("gives two buyers different slots", function()
		local id = book(1)
		local other = world.add("Tom Third")
		world.login(other)
		other.Market.Sync()
		world.run()
		local b = assert(other.Deals.Request(other.Market.Find({ cd = "transmute_arcanite" })[1], 1))
		world.run()
		seller.Deals.Offer(b.id)
		local first = seller.store.bookings[id].first
		assert.are.equal(first + 48 * 3600, seller.store.bookings[b.id].first)
	end)

	it("drops requests nobody answered and old finished bookings", function()
		local b = assert(buyer.Deals.Request(meet(), 1))
		buyer.Deals.Expire(wow.now + 8 * 86400)
		assert.are.equal("cancelled", onlyBooking(buyer).state)
		buyer.Deals.Expire(wow.now + 60 * 86400)
		assert.is_nil(buyer.store.bookings[b.id])
	end)
end)
