local mock = require("addon.tests.mock.wow")

describe("Minimap button", function()
	local ns, wow, button
	before_each(function()
		ns, wow = mock.load()
		wow.channel = 5
		button = ns.Minimap.frame
	end)

	local function cdb(text)
		_G.SlashCmdList.COOLDOWNBAZAAR(text)
	end

	-- Where the button's centre is, from the middle of the minimap.
	local function offset()
		local bx, by = button:GetCenter()
		local mx, my = _G.Minimap:GetCenter()
		return bx - mx, by - my
	end

	local function dragTo(dx, dy)
		local mx, my = _G.Minimap:GetCenter()
		wow.cursor = { (mx + dx) * 0.8, (my + dy) * 0.8 }
		button.scripts.OnDragStart(button)
		if button.scripts.OnUpdate then
			button.scripts.OnUpdate(button, 0.1)
		end
		button.scripts.OnDragStop(button)
	end

	local function request(id)
		ns.Comm.OnAddonMessage(
			"CDBazaar",
			ns.Codec.Encode("REQ", { mid = "m" .. id, booking = id, cd = "mooncloth", slots = 1, price = 100 }),
			"WHISPER",
			"Ana Smith"
		)
	end

	it("opens and closes the window", function()
		button:Click()
		assert.is_true(_G.CooldownBazaarWindow:IsShown())
		button:Click()
		assert.is_false(_G.CooldownBazaarWindow:IsShown())
	end)

	it("follows the cursor around the edge and remembers where", function()
		dragTo(0, 300)
		local x, y = offset()
		assert.is_near(0, x, 0.01)
		assert.is_near(75, y, 0.01)
		assert.is_near(90, ns.db.settings.minimapAngle, 0.01)
		assert.is_nil(button.scripts.OnUpdate)

		dragTo(-10, -10)
		x, y = offset()
		assert.is_near(75, math.sqrt(x * x + y * y), 0.01)
		assert.is_near(225, ns.db.settings.minimapAngle, 0.01)
	end)

	it("follows the edge of a square minimap", function()
		_G.GetMinimapShape = function()
			return "SQUARE"
		end
		dragTo(50, 50)
		local x, y = offset()
		assert.is_near(75, x, 0.01)
		assert.is_near(75, y, 0.01)
	end)

	it("stays put when another addon has taken it", function()
		local before = ns.db.settings.minimapAngle
		button.parent = _G.UIParent
		dragTo(0, 300)
		assert.are.equal(before, ns.db.settings.minimapAngle)
	end)

	it("counts the bookings that wait for us", function()
		assert.is_false(button.badge:IsShown())
		request("a1")
		request("a2")
		assert.is_true(button.badge:IsShown())
		assert.are.equal("2", button.count:GetText())
		button.scripts.OnEnter(button)
		assert.are.equal("2 bookings wait for you", _G.GameTooltip.lines[2])
		ns.Deals.Cancel("a1")
		ns.Deals.Offer("a2")
		assert.is_false(button.badge:IsShown())
	end)

	it("hides and comes back with /cdb minimap", function()
		cdb("minimap")
		assert.is_false(button:IsShown())
		assert.is_true(ns.db.settings.minimapHidden)
		request("a1") -- a change must not bring it back
		assert.is_false(button:IsShown())
		cdb("minimap")
		assert.is_true(button:IsShown())
	end)

	it("can be brought back after a login with it hidden", function()
		ns.Minimap.frame = nil
		ns.db.settings.minimapHidden = true
		ns.fire("PLAYER_LOGIN")
		assert.is_nil(ns.Minimap.frame)
		cdb("minimap")
		assert.is_true(ns.Minimap.frame:IsShown())
	end)
end)
