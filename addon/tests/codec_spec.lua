local mock = require("addon.tests.mock.wow")

describe("Codec", function()
	local ns
	before_each(function()
		ns = mock.load()
	end)

	it("round-trips a LIST message", function()
		local msg = {
			owner = "Ana Smith",
			cd = "transmute_arcanite",
			price = 150000,
			bundle = 10,
			bundlePrice = 1300000,
			nextReady = 1764600000,
			slotsFree = 3,
			expires = 1765000000,
			updated = 1764500000,
			share = true,
		}
		local msgType, out = ns.Codec.Decode((assert(ns.Codec.Encode("LIST", msg))))
		assert.are.equal("LIST", msgType)
		for k, v in pairs(msg) do
			assert.are.equal(v, out[k], k)
		end
	end)

	it("escapes the separator inside values", function()
		for _, reason in ipairs({ "a^b~c", "~c", "~t^", "~~^^" }) do
			local text = assert(ns.Codec.Encode("CANCEL", { booking = "b1", reason = reason }))
			local _, out = ns.Codec.Decode(text)
			assert.are.equal(reason, out.reason)
		end
	end)

	it("refuses messages over 255 bytes", function()
		local text, err = ns.Codec.Encode("CANCEL", { booking = "b1", reason = string.rep("x", 300) })
		assert.is_nil(text)
		assert.matches("too long", err)
	end)

	it("ignores fields added by newer versions", function()
		local msgType, out = ns.Codec.Decode("ACCEPT^2^m1^b1^something-new")
		assert.are.equal("ACCEPT", msgType)
		assert.are.equal("b1", out.booking)
		assert.are.equal(2, out.v)
	end)

	it("drops numbers that aren't plain whole numbers", function()
		for _, bad in ipairs({ "-5", "1.5", "nan", "inf", "0x10", "1e9", "99999999999999999999" }) do
			local _, out = ns.Codec.Decode("DELIVERED^1^m1^b1^" .. bad)
			assert.is_nil(out.slot, bad)
		end
	end)

	it("rejects unknown types", function()
		assert.is_nil((ns.Codec.Decode("NOPE^1^x")))
	end)
end)
