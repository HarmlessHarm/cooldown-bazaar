-- Draws the window with made-up players, without the game: lua addon/tests/render.lua > preview.html
-- Fonts and text widths are estimates; use it to look at the layout, not at pixels.
package.path = "./?.lua;" .. package.path
local mock = require("addon.tests.mock.wow")
local frames = require("addon.tests.mock.frames")

local ns, wow = mock.load({ player = "Yara Mosswick" })
local HOUR = 3600
wow.channel = 5

local function sell(owner, cd, gold, bundle, bundleGold, ready, via)
	ns.Market.OnList(via or owner, {
		owner = owner,
		cd = cd,
		price = gold * 10000,
		bundle = bundle,
		bundlePrice = bundleGold and bundleGold * 10000,
		nextReady = ready and wow.now + ready * HOUR or 0,
		slotsFree = 3,
		updated = wow.now - 60,
	})
end
for _, who in ipairs({ "Brannoc Ashvale", "Corwen Tallow", "Mirelle Dask" }) do
	ns.Comm.MarkOnline(who)
end
sell("Brannoc Ashvale", "transmute_arcanite", 14, 10, 120)
sell("Ilsabet Vane", "transmute_arcanite", 15, 5, 70, 9)
sell("Corwen Tallow", "transmute_arcanite", 15.5, nil, nil, 21)
sell("Tobin Greaves", "transmute_arcanite", 13, nil, nil, 48, "Mirelle Dask")
sell("Mirelle Dask", "mooncloth", 6, nil, nil, 30)
sell("Corwen Tallow", "salt_shaker", 2)
ns.Market.SetOffer("transmute_arcanite", { price = 160000, bundle = 10, bundlePrice = 1500000 }, 5 * HOUR)
ns.Market.SetOffer("transmute_gold", { price = 5000 })

local function says(who, text)
	ns.Comm.OnAddonMessage("CDBazaar", text, "WHISPER", who)
end
says("Corwen Tallow", "REQ^1^m1^b1^transmute_arcanite^1^160000")
ns.Deals.Offer("b1")
says("Corwen Tallow", "ACCEPT^1^m2^b1")
says("Corwen Tallow", "MATS^1^m3^b1")
says("Mirelle Dask", "REQ^1^m4^b2^transmute_arcanite^2^320000^before the weekend please")
ns.Deals.Offer("b2")
says("Ilsabet Vane", "REQ^1^m5^b3^transmute_arcanite^3^480000^can pick up any evening")
local mine = ns.Deals.Request(ns.Market.Find({ cd = "mooncloth" })[1], 1, "")
says("Mirelle Dask", "OFFER^1^m6^" .. mine.id .. "^60000^" .. (wow.now + 30 * HOUR))

local function rgb(c)
	return c and string.format("rgb(%d,%d,%d)", c[1] * 255, c[2] * 255, c[3] * 255) or "#fff"
end
local function safe(s)
	return (s:gsub("&", "&amp;"):gsub("<", "&lt;"))
end

local function draw()
	local window = _G.CooldownBazaarWindow
	local wl, _, _, wt = window:Rect()
	local out = { '<div class="w">' }
	local function clip(w)
		local p = w.parent
		while p do
			if p.kind == "ScrollFrame" then
				return { p:Rect() }
			end
			p = p.parent
		end
	end
	frames.Walk(window, function(w, depth)
		local text = (w.kind == "FontString" or w.kind == "EditBox") and w:GetText() or nil
		if not text and not (w.kind == "Texture" and w.color) then
			return
		end
		local l, b, r, t = w:Rect()
		local css = string.format("left:%.1fpx;top:%.1fpx;width:%.1fpx;height:%.1fpx;", l - wl, wt - t, r - l, t - b)
		css = css
			.. "z-index:"
			.. (depth * 10 + (w.kind == "EditBox" and 15 or text and 5 or w.layer == "BORDER" and 2 or 1))
			.. ";"
		local c = clip(w)
		if c then
			local top, bottom = math.max(0, t - c[4]), math.max(0, c[2] - b)
			css = css .. string.format("clip-path:inset(%.1fpx 0 %.1fpx 0);", top, bottom)
		end
		if text then
			local line = w.wrap and "1.2" or string.format("%.1fpx", t - b)
			css = css .. string.format("font-size:%dpx;line-height:%s;color:%s;", w.size, line, rgb(w.color))
			css = css .. "text-align:" .. (w.justify or "left"):lower() .. ";"
			css = css .. (w.wrap and "white-space:normal;" or "")
			css = css .. ((w.w_ or #w.points > 1) and "" or "overflow:visible;")
			css = css .. (w.kind == "EditBox" and "text-indent:6px;" or "")
		else
			css = css .. "background:" .. rgb(w.color) .. ";"
		end
		out[#out + 1] = '<div style="' .. css .. '">' .. safe(text or "") .. "</div>"
	end)
	out[#out + 1] = "</div>"
	return table.concat(out, "\n")
end

io.write([[<!doctype html><meta charset="utf-8"><title>Cooldown Bazaar preview</title><style>
body{margin:20px;background:#333;font-family:"Friz Quadrata",Georgia,serif}
.w{position:relative;width:860px;height:560px;margin-bottom:20px;isolation:isolate}
.w div{position:absolute;overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
</style>]])
ns.Window.Open("market")
frames.Walk(_G.CooldownBazaarWindow, function(w)
	if w.owner == "Ilsabet Vane" then
		w:Click()
	end
end)
io.write(draw())
ns.Window.Open("stall")
io.write(draw())
ns.Window.EditOffer("transmute_arcanite")
io.write(draw())
ns.Window.Open("bookings")
io.write(draw())
