local mock = require("addon.tests.mock.wow")
local frames = require("addon.tests.mock.frames")

describe("Window", function()
	local ns, wow, window
	before_each(function()
		ns, wow = mock.load()
		wow.channel = 5
		ns.Comm.MarkOnline("Ana Smith")
		ns.Market.OnList("Ana Smith", {
			owner = "Ana Smith",
			cd = "transmute_arcanite",
			price = 140000,
			bundle = 10,
			bundlePrice = 1200000,
			nextReady = 0,
			slotsFree = 3,
			updated = wow.now,
		})
		_G.SlashCmdList.COOLDOWNBAZAAR("")
		window = _G.CooldownBazaarWindow
	end)

	local function texts()
		local out = {}
		frames.Walk(window, function(w)
			if w.kind == "FontString" or w.kind == "EditBox" then
				out[#out + 1] = w:GetText()
			end
		end)
		return table.concat(out, "\n")
	end

	local function clickRow(text)
		frames.Walk(window, function(w)
			if w.owner == text then
				w:Click()
			end
		end)
	end

	-- Everything visible sits inside the window, and inside its parent unless that scrolls.
	local function checkLayout()
		local l, b, r, t = window:Rect()
		frames.Walk(window, function(w)
			local wl, wb, wr, wt = w:Rect()
			local name = w.kind .. " " .. tostring(w.value or w.label or "")
			assert.is_true(wr >= wl and wt >= wb, name .. " is inside out")
			assert.is_true(wl >= l - 0.1 and wr <= r + 0.1, name .. " sticks out sideways")
			local scrolls = false
			local p = w
			while p do
				scrolls = scrolls or p.scrolledBy ~= nil
				p = p.parent
			end
			assert.is_true(scrolls or (wb >= b - 0.1 and wt <= t + 0.1), name .. " sticks out")
		end)
	end

	it("opens and closes with /cdb", function()
		assert.is_true(window:IsVisible())
		assert.matches("Ana Smith", texts())
		assert.matches("10 for 120g", texts())
		_G.SlashCmdList.COOLDOWNBAZAAR("")
		assert.is_false(window:IsVisible())
	end)

	it("books a slot from the market", function()
		clickRow("Ana Smith")
		frames.Button(window, "Request booking"):Click()
		assert.are.equal("REQ", ns.store.outbox[1].type)
		assert.are.equal("Ana Smith", ns.store.outbox[1].to)
		frames.Button(window, "Whisper"):Click()
		assert.are.equal("Ana Smith", wow.tell)
	end)

	it("makes, changes and removes an offer in My stall", function()
		ns.Window.Open("stall")
		frames.Button(window, "+ New offer"):Click()
		frames.Button(window, "Mooncloth"):Click()
		local form
		frames.Walk(window, function(w)
			form = w.bundlePrice and w or form
		end)
		form.price:SetText("5,5")
		form.ready:SetText("10")
		checkLayout()
		frames.Button(window, "Save offer"):Click()
		assert.are.equal(55000, ns.Market.MyOffers().mooncloth.price)
		assert.are.equal(wow.now + 36000, ns.ReadyAt("mooncloth"))
		assert.matches("5g 50s", texts())
		frames.Button(window, "Post my offers to Trade chat"):Click()
		assert.are.equal(1, #wow.said)
		assert.are.equal(2, wow.said[1].channel)
		-- Removing asks first.
		frames.Button(window, "Remove"):Click()
		assert.is_not_nil(ns.Market.MyOffers().mooncloth)
		frames.Button(window, "Remove"):Click()
		assert.is_nil(ns.Market.MyOffers().mooncloth)
	end)

	it("answers a request and follows it to the end", function()
		ns.Market.SetOffer("mooncloth", { price = 60000 })
		local function from(text)
			ns.Comm.OnAddonMessage("CDBazaar", text, "WHISPER", "Bo Buyer")
		end
		from("REQ^1^m1^b1^mooncloth^1^60000^hello")
		ns.Window.Open("stall")
		assert.matches("Bo Buyer wants 1 x Mooncloth", texts())
		assert.matches("Bookings %(1%)", texts())
		checkLayout()
		frames.Button(window, "Offer this"):Click()
		from("ACCEPT^1^m2^b1")
		from("MATS^1^m3^b1")
		ns.Window.Open("bookings")
		checkLayout()
		frames.Button(window, "COD sent"):Click()
		assert.are.equal("delivered", ns.store.bookings.b1.state)
		from("RECEIVED^1^m4^b1")
		assert.matches("Done, 6g", texts())
	end)

	it("keeps everything inside the window on every tab", function()
		for _, cd in ipairs(ns.COOLDOWNS) do
			ns.Market.SetOffer(cd.id, { price = 155000, bundle = 10, bundlePrice = 1200000 })
		end
		clickRow("Ana Smith")
		for _, tab in ipairs({ "market", "stall", "bookings" }) do
			ns.Window.Open(tab)
			checkLayout()
		end
	end)
end)
