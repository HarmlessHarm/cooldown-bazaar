-- The window: Market, My stall and Bookings. Only shows what Market.lua and Deals.lua know and calls them.
local _, ns = ...

local Window = {}
ns.Window = Window

local UI, C = ns.UI, ns.UI.COLOR
local WIDTH, HEIGHT, TOP = 860, 560, 76 -- TOP: title bar and tabs
local SIDE = 196
local CARD = 104

local frame -- built on first use
local tabs, pages = {}, {}
local current = "market"
local picked = { cd = ns.COOLDOWNS[1].id }
local search = ""

local function say(ok, err)
	if not ok then
		ns.Print(err or "That isn't possible any more.")
	end
	return ok
end

-- Market ------------------------------------------------------------------------

local function filterFor(cd)
	return {
		cd = cd,
		search = search,
		onlineOnly = ns.db.settings.onlineOnly,
		hideRelayed = ns.db.settings.hideRelayed,
	}
end

local COLUMNS =
	{ { "Seller", 14, 200 }, { "Per slot", 222, 90 }, { "Bundle", 318, 110 }, { "Next free slot", 434, 100 } }
local SOURCE_X = 540

local function buildSidebar(page)
	local side = UI.Box(page, C.window)
	side:SetPoint("TOPLEFT")
	side:SetPoint("BOTTOMLEFT")
	side:SetWidth(SIDE)
	local line = UI.Box(side, C.line)
	line:SetPoint("TOPRIGHT")
	line:SetPoint("BOTTOMRIGHT")
	line:SetWidth(1)

	local label = UI.Text(side, 11, C.soft)
	label:SetPoint("TOPLEFT", 12, -10)
	label:SetText("Search cooldown or seller")
	local input = UI.Input(side, SIDE - 24)
	input:SetPoint("TOPLEFT", 12, -26)
	input:SetScript("OnTextChanged", function(self)
		search = self:GetText()
		Window.Refresh()
	end)

	page.kinds = {}
	local y, profession = -60, nil
	for _, cd in ipairs(ns.COOLDOWNS) do
		if cd.profession ~= profession then
			profession = cd.profession
			local head = UI.Text(side, 11, C.dim)
			head:SetPoint("TOPLEFT", 18, y - 6)
			head:SetText(profession:upper())
			y = y - 24
		end
		local button = UI.Box(side, nil, nil, "Button")
		button:SetSize(SIDE - 24, 26)
		button:SetPoint("TOPLEFT", 12, y)
		button.count = UI.Text(button, 11, C.dim, "RIGHT")
		button.count:SetPoint("RIGHT", -8, 0)
		button.count:SetWidth(24)
		button.name = UI.Text(button, 12)
		button.name:SetPoint("LEFT", 8, 0)
		button.name:SetPoint("RIGHT", button.count, "LEFT", -4, 0)
		button.name:SetText(cd.name)
		button:SetScript("OnClick", function()
			picked.cd, picked.owner = cd.id, nil
			Window.Refresh()
		end)
		page.kinds[cd.id] = button
		y = y - 28
	end
end

local function listingRow(page)
	return function(i)
		local row = UI.Box(page.area.list, nil, nil, "Button")
		row:SetSize(WIDTH - SIDE - 4, 34)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * 35)
		row.dot = UI.Box(row, C.teal)
		row.dot:SetSize(7, 7)
		row.dot:SetPoint("LEFT", 14, 0)
		row.cells = {}
		for n, column in ipairs(COLUMNS) do
			local x = n == 1 and column[2] + 14 or column[2]
			row.cells[n] = UI.Text(row, 13, n == 2 and C.brass or n == 3 and C.soft or C.text)
			row.cells[n]:SetPoint("LEFT", x, 0)
			row.cells[n]:SetWidth(column[2] + column[3] - x)
		end
		row.badge = UI.Box(row, C.tealBack, C.tealDark)
		row.badge:SetSize(108, 20)
		row.badge:SetPoint("LEFT", SOURCE_X, 0)
		row.badge.text = UI.Text(row.badge, 11, C.teal, "CENTER")
		row.badge.text:SetPoint("LEFT", 4, 0)
		row.badge.text:SetPoint("RIGHT", -4, 0)
		row:SetScript("OnClick", function(self)
			picked.owner = self.owner
			Window.Refresh()
		end)
		return row
	end
end

local function buildFooter(page)
	local foot = UI.Box(page, C.bar, C.line)
	foot:SetPoint("BOTTOMLEFT", SIDE, 0)
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(84)
	page.foot = foot

	foot.title = UI.Text(foot, 14)
	foot.title:SetPoint("TOPLEFT", 14, -10)
	foot.title:SetPoint("TOPRIGHT", -14, -10)
	foot.info = UI.Text(foot, 11, C.soft)
	foot.info:SetPoint("TOPLEFT", 14, -30)
	foot.info:SetPoint("TOPRIGHT", -14, -30)

	foot.controls = CreateFrame("Frame", nil, foot)
	foot.controls:SetPoint("BOTTOMLEFT", 14, 8)
	foot.controls:SetPoint("BOTTOMRIGHT", -14, 8)
	foot.controls:SetHeight(24)
	local bar = foot.controls
	local slots = UI.Text(bar, 12, C.soft)
	slots:SetPoint("LEFT")
	slots:SetText("Slots")
	foot.slots = UI.Input(bar, 40, true)
	foot.slots:SetPoint("LEFT", 36, 0)
	foot.slots:SetText("1")
	local note = UI.Text(bar, 12, C.soft)
	note:SetPoint("LEFT", 90, 0)
	note:SetText("Note")
	foot.note = UI.Input(bar, 220)
	foot.note:SetPoint("LEFT", 122, 0)

	local request = UI.Button(bar, "Request booking", 150, true, function()
		local l = page.listing
		if l then
			local b, err = ns.Deals.Request(l, tonumber(foot.slots:GetText()), foot.note:GetText())
			if say(b, err) then
				foot.note:SetText("")
				ns.Print("Asked " .. b.owner .. ". You can follow it under Bookings.")
			end
		end
	end)
	request:SetPoint("RIGHT")
	local whisper = UI.Button(bar, "Whisper", 80, false, function()
		if page.listing then
			ns.Comm.OpenWhisper(page.listing.owner)
		end
	end)
	whisper:SetPoint("RIGHT", request, "LEFT", -8, 0)
	foot.slots:SetScript("OnTextChanged", function()
		Window.Refresh()
	end)
end

local function buildMarket(page)
	buildSidebar(page)
	page.name = UI.Text(page, 16)
	page.name:SetPoint("TOPLEFT", SIDE + 14, -12)
	page.length = UI.Text(page, 11, C.soft)
	page.length:SetPoint("LEFT", page.name, "RIGHT", 10, -1)

	local function toggle(key, label)
		return UI.Check(page, label, function()
			return ns.db.settings[key]
		end, function(on)
			ns.db.settings[key] = on
			Window.Refresh()
		end)
	end
	local online = toggle("onlineOnly", "Online now")
	online:SetPoint("TOPRIGHT", -14, -10)
	toggle("hideRelayed", "Hide relayed"):SetPoint("RIGHT", online, "LEFT", -14, 0)

	local function head(x, text)
		local h = UI.Text(page, 11, C.dim)
		h:SetPoint("TOPLEFT", SIDE + x, -42)
		h:SetText(text:upper())
	end
	for _, column in ipairs(COLUMNS) do
		head(column[2], column[1])
	end
	head(SOURCE_X, "Source")

	page.area = UI.Scroll(page, WIDTH - SIDE - 4)
	page.area:SetPoint("TOPLEFT", SIDE, -60)
	page.area:SetPoint("BOTTOMRIGHT", -2, 88)
	page.rows = UI.Pool(listingRow(page))
	page.empty = UI.Text(page.area, 13, C.soft, "CENTER")
	page.empty:SetPoint("TOP", 0, -60)
	buildFooter(page)
end

local function drawBadge(badge, l)
	if l.source == "relay" then
		local seen = 0
		for _ in pairs(l.witnesses) do
			seen = seen + 1
		end
		badge:Paint(C.bar, C.line)
		badge.text:Color(C.soft):SetText("Relayed, " .. seen .. " seen")
	else
		badge:Paint(C.tealBack, C.tealDark)
		badge.text:Color(C.teal):SetText("Seller")
	end
end

local function drawFooter(page, l)
	local foot = page.foot
	local me = ns.PlayerKey()
	foot.controls:SetShown(l ~= nil and l.owner ~= me)
	if not l then
		foot.title:SetText("Pick a seller")
		foot.info:SetText("You mail the mats, the seller mails the result back by COD.")
		return
	end
	foot.title:SetText(l.owner)
	if l.owner == me then
		foot.info:SetText("This is your own offer. Change it under My stall.")
		return
	end
	local slots = tonumber(foot.slots:GetText()) or 1
	local info = string.format(
		"%d free this week. %d x comes to %s.",
		l.slotsFree or 0,
		slots,
		ns.Money(ns.Market.Total(l, slots))
	)
	if ns.Comm.online[l.owner] then
		info = info .. " Online now."
	else
		info = info .. " Offline: gets your request when you are both online."
	end
	foot.info:SetText(info)
end

local function drawMarket(page)
	for id, button in pairs(page.kinds) do
		button.count:SetText(tostring(#ns.Market.Find(filterFor(id))))
		button:Paint(id == picked.cd and C.line or nil)
	end
	local cd = ns.GetCooldown(picked.cd)
	page.name:SetText(cd.name)
	page.length:SetText(ns.Span(cd.duration) .. " cooldown")

	local found = ns.Market.Find(filterFor(cd.id))
	page.listing = nil
	page.rows:Reset()
	for _, l in ipairs(found) do
		local row = page.rows:Next()
		row.owner = l.owner
		local mine = l.owner == ns.PlayerKey()
		row.cells[1]:SetText(mine and (l.owner .. " (you)") or l.owner)
		row.cells[2]:SetText(ns.Money(l.price))
		row.cells[3]:SetText(l.bundle and (l.bundle .. " for " .. ns.Money(l.bundlePrice)) or "-")
		row.cells[4]:SetText(ns.When(l.nextReady))
		row.dot:Paint((mine or ns.Comm.online[l.owner]) and C.teal or C.line)
		drawBadge(row.badge, l)
		if l.owner == picked.owner then
			page.listing = l
		end
		row:Paint(l.owner == picked.owner and C.picked or nil)
	end
	page.area:Fit(#found * 35)
	page.empty:SetShown(#found == 0)
	page.empty:SetText("Nobody offers this yet. Your own offers go under My stall.")
	drawFooter(page, page.listing)
end

-- Booking cards -------------------------------------------------------------------

local function dealCard(area, width)
	return function(i)
		local card = UI.Box(area.list, C.bar, C.line)
		card:SetSize(width, CARD)
		card:SetPoint("TOPLEFT", 0, -(i - 1) * (CARD + 8))
		card.when = UI.Text(card, 11, C.dim, "RIGHT")
		card.when:SetPoint("TOPRIGHT", -10, -10)
		card.when:SetWidth(70)
		card.title = UI.Text(card, 13)
		card.title:SetPoint("TOPLEFT", 10, -8)
		card.title:SetPoint("RIGHT", card.when, "LEFT", -6, 0)
		card.steps = {}
		local w = (width - 20 - 4 * 4) / #ns.Deals.STEPS
		for n, label in ipairs(ns.Deals.STEPS) do
			local step = UI.Box(card, C.field, C.line)
			step:SetSize(w, 18)
			step:SetPoint("TOPLEFT", 10 + (n - 1) * (w + 4), -28)
			step.text = UI.Text(step, 10, C.dim, "CENTER")
			step.text:SetPoint("LEFT", 2, 0)
			step.text:SetPoint("RIGHT", -2, 0)
			step.text:SetText(label)
			card.steps[n] = step
		end
		card.hint = UI.Text(card, 11, C.soft)
		card.hint:SetPoint("TOPLEFT", 10, -50)
		card.hint:SetPoint("TOPRIGHT", -10, -50)
		card.hint:SetHeight(26)
		card.hint:SetWordWrap(true)
		card.hint:SetJustifyV("TOP")
		card.buttons = {}
		for n = 1, 2 do
			card.buttons[n] = UI.Button(card, "", 126, false, function(self)
				say(self.run())
			end)
			card.buttons[n]:SetPoint("BOTTOMLEFT", 10 + (n - 1) * 134, 4)
			card.buttons[n]:SetHeight(20)
		end
		card.whisper = UI.Button(card, "Whisper", 70, false, function()
			ns.Comm.OpenWhisper(card.other)
		end)
		card.whisper:SetPoint("BOTTOMRIGHT", -10, 4)
		card.whisper:SetHeight(20)
		return card
	end
end

local function drawDeal(card, b)
	local seller = b.owner == ns.PlayerKey()
	card.other = ns.Deals.Other(b)
	local what = string.format("%d x %s", b.slots, ns.GetCooldown(b.cd).short)
	card.title:SetText(string.format(seller and "%s wants %s" or "%s crafts %s", card.other, what))
	card.when:SetText(ns.Span(ns.Now() - b.updated) .. " ago")
	card:Paint(C.bar, ns.Deals.NeedsUs(b) and C.brass or C.line)
	local done, dead = ns.Deals.Progress(b), b.state == "cancelled"
	for n, step in ipairs(card.steps) do
		local on = n <= done and not dead
		step:Paint(on and C.tealBack or C.field, on and C.tealDark or C.line)
		step.text:Color(on and C.teal or C.dim)
	end
	local hint = ns.Deals.Hint(b)
	if b.note and b.note ~= "" then
		hint = hint .. ' "' .. b.note .. '"'
	end
	card.hint:SetText(hint)
	local actions = ns.Deals.Actions(b)
	for n, button in ipairs(card.buttons) do
		local action = actions[n]
		button:SetShown(action ~= nil)
		if action and (button.label ~= action.label or button.id ~= b.id or button.main ~= action.main) then
			button:Set(action.label, action.main)
		end
		if action then
			button.id, button.run, button.ask = b.id, action.run, action.ask
		end
	end
end

local function drawDeals(page, role, emptyText)
	local list = ns.Deals.List(role)
	page.deals:Reset()
	for _, b in ipairs(list) do
		drawDeal(page.deals:Next(), b)
	end
	page.dealArea:Fit(#list * (CARD + 8))
	page.noDeals:SetShown(#list == 0)
	page.noDeals:SetText(emptyText)
end

-- My stall -------------------------------------------------------------------------

local LEFT = 430

local function offerCard(page)
	return function()
		local card = UI.Box(page.offerArea.list, C.bar, C.line)
		card:SetSize(LEFT - 28, 100)
		card.price = UI.Text(card, 13, C.brass, "RIGHT")
		card.price:SetPoint("TOPRIGHT", -10, -8)
		card.price:SetWidth(190)
		card.name = UI.Text(card, 13)
		card.name:SetPoint("TOPLEFT", 10, -8)
		card.name:SetPoint("RIGHT", card.price, "LEFT", -6, 0)
		card.info = UI.Text(card, 11, C.soft)
		card.info:SetPoint("TOPLEFT", 10, -28)
		card.info:SetWidth(240)
		card.remove = UI.Button(card, "Remove", 62, false, function()
			ns.Market.RemoveOffer(card.cd)
		end)
		card.remove.ask = true
		card.remove:SetHeight(20)
		card.remove:SetPoint("TOPRIGHT", -10, -26)
		card.edit = UI.Button(card, "Edit", 46, false, function()
			Window.EditOffer(card.cd)
		end)
		card.edit:SetHeight(20)
		card.edit:SetPoint("RIGHT", card.remove, "LEFT", -6, 0)
		card.slots = {}
		local w = (LEFT - 28 - 20 - 6 * 4) / 7
		for n = 1, 7 do
			local slot = UI.Box(card, C.field, C.line)
			slot:SetSize(w, 38)
			slot:SetPoint("BOTTOMLEFT", 10 + (n - 1) * (w + 4), 8)
			slot.day = UI.Text(slot, 10, C.soft, "CENTER")
			slot.day:SetPoint("TOPLEFT", 2, -5)
			slot.day:SetPoint("TOPRIGHT", -2, -5)
			slot.who = UI.Text(slot, 11, nil, "CENTER")
			slot.who:SetPoint("BOTTOMLEFT", 2, 5)
			slot.who:SetPoint("BOTTOMRIGHT", -2, 5)
			card.slots[n] = slot
		end
		return card
	end
end

local function drawOffer(card, cd, offer)
	card.cd = cd.id
	card.name:SetText(cd.name)
	local price = ns.Money(offer.price)
	if offer.bundle then
		price = price .. ", " .. offer.bundle .. " for " .. ns.Money(offer.bundlePrice)
	end
	card.price:SetText(price)
	local ready = ns.ReadyAt(cd.id)
	card.info:SetText(ready == 0 and "Ready now" or ("Cooldown ready " .. ns.When(ready)))
	for n, entry in ipairs(ns.Market.Calendar(cd.id, 7)) do
		local slot, b = card.slots[n], entry.booking
		slot.day:SetText(date(cd.duration < 24 * 3600 and "%H:%M" or "%a %d", entry.at))
		if not b then
			slot:Paint(C.field, C.line)
			slot.who:Color(C.text):SetText("Free")
		else
			local sure = b.state == "accepted"
			slot:Paint(sure and C.tealBack or C.brassBack, sure and C.tealDark or C.brassDark)
			slot.who:Color(sure and C.teal or C.brass):SetText((b.buyer:match("^%S+")) .. (sure and "" or "?"))
		end
	end
end

-- The form for a new or changed offer, in place of the list.
local function buildForm(page)
	local form = UI.Box(page, C.bar, C.line)
	form:SetPoint("TOPLEFT", 14, -44)
	form:SetSize(LEFT - 28, 306)
	form:Hide()
	page.form = form

	form.kinds = {}
	for i, cd in ipairs(ns.COOLDOWNS) do
		local button = UI.Button(form, cd.name, 185, false, function()
			form:Load(cd.id)
		end)
		button:SetPoint("TOPLEFT", 12 + ((i - 1) % 2) * 193, -12 - math.floor((i - 1) / 2) * 28)
		form.kinds[cd.id] = button
	end

	local function field(y, label, width, after)
		local text = UI.Text(form, 12, C.soft)
		text:SetPoint("TOPLEFT", 12, y - 5)
		text:SetText(label)
		local input = UI.Input(form, width, true)
		input:SetPoint("TOPLEFT", 170, y)
		local tail = UI.Text(form, 12, C.soft)
		tail:SetPoint("LEFT", input, "RIGHT", 8, 0)
		tail:SetText(after)
		return input, tail
	end
	form.price = field(-134, "Price per slot", 70, "gold")
	form.bundle = field(-164, "Bundle (optional)", 40, "slots for")
	form.bundlePrice = UI.Input(form, 70, true)
	form.bundlePrice:SetPoint("LEFT", form.bundle, "RIGHT", 68, 0)
	local gold = UI.Text(form, 12, C.soft)
	gold:SetPoint("LEFT", form.bundlePrice, "RIGHT", 8, 0)
	gold:SetText("gold")
	form.ready = field(-194, "Ready in", 40, "hours (0 = now)")
	form.about = UI.Text(form, 11, C.dim)
	form.about:SetPoint("TOPLEFT", 12, -224)
	form.about:SetPoint("TOPRIGHT", -12, -224)
	form.about:SetHeight(30)
	form.about:SetWordWrap(true)
	form.about:SetJustifyV("TOP")
	form.about:SetText("Most transmutes share one cooldown. A running cooldown is read from the game by itself.")

	function form:Load(id)
		self.cd = id
		for kind, button in pairs(self.kinds) do
			button:Set(ns.GetCooldown(kind).name, kind == id)
		end
		local offer = ns.Market.MyOffers()[id] or {}
		local function show(input, copper)
			input:SetText(copper and tostring(copper / 10000) or "")
		end
		show(self.price, offer.price)
		show(self.bundlePrice, offer.bundlePrice)
		self.bundle:SetText(offer.bundle and tostring(offer.bundle) or "")
		local ready = ns.ReadyAt(id)
		self.readyText = ready == 0 and "0" or tostring(math.ceil((ready - ns.Now()) / 3600))
		self.ready:SetText(self.readyText)
	end

	local function copper(input)
		local n = tonumber((input:GetText():gsub(",", ".")))
		return n and math.floor(n * 10000 + 0.5) or nil
	end
	local save = UI.Button(form, "Save offer", 120, true, function()
		local text = form.ready:GetText()
		local hours = tonumber((text:gsub(",", ".")))
		-- Untouched, it stays what the game said to the second.
		local readyIn = text ~= form.readyText and hours and hours * 3600 or nil
		local offer = {
			price = copper(form.price),
			bundle = tonumber(form.bundle:GetText()),
			bundlePrice = copper(form.bundlePrice),
		}
		if say(ns.Market.SetOffer(form.cd, offer, readyIn)) then
			form:Hide()
			Window.Refresh()
		end
	end)
	save:SetPoint("BOTTOMLEFT", 12, 12)
	local back = UI.Button(form, "Back", 80, false, function()
		form:Hide()
		Window.Refresh()
	end)
	back:SetPoint("LEFT", save, "RIGHT", 8, 0)
end

local function buildStall(page)
	local title = UI.Text(page, 16)
	title:SetPoint("TOPLEFT", 14, -14)
	title:SetText("Standing offers")
	page.new = UI.Button(page, "+ New offer", 100, false, function()
		Window.EditOffer(picked.cd)
	end)
	page.new:SetPoint("TOPRIGHT", page, "TOPLEFT", LEFT - 14, -10)

	page.offerArea = UI.Scroll(page, LEFT - 28)
	page.offerArea:SetPoint("TOPLEFT", 14, -44)
	page.offerArea:SetPoint("BOTTOMRIGHT", page, "BOTTOMLEFT", LEFT - 8, 54)
	page.offers = UI.Pool(offerCard(page))
	page.noOffers = UI.Text(page.offerArea, 13, C.soft)
	page.noOffers:SetPoint("TOPLEFT", 0, -10)
	page.noOffers:SetText("No offers yet. Add the cooldowns you craft for others.")
	buildForm(page)

	page.trade = UI.Button(page, "Post my offers to Trade chat", 200, false, function()
		local line = ns.Market.TradeLine()
		if not line then
			ns.Print("Add an offer first.")
		elseif not ns.Comm.PostToTrade(line) then
			ns.Print("You aren't in Trade chat here. It works in the cities.")
		end
	end)
	page.trade:SetPoint("BOTTOMLEFT", 14, 14)
	local once = UI.Text(page, 11, C.dim)
	once:SetPoint("LEFT", page.trade, "RIGHT", 10, 0)
	once:SetText("One line, once, when you press it.")

	local line = UI.Box(page, C.line)
	line:SetPoint("TOPLEFT", LEFT, 0)
	line:SetPoint("BOTTOMLEFT", LEFT, 0)
	line:SetWidth(1)

	local right = UI.Text(page, 16)
	right:SetPoint("TOPLEFT", LEFT + 14, -14)
	right:SetText("Requests from buyers")
	local width = WIDTH - LEFT - 34
	page.dealArea = UI.Scroll(page, width)
	page.dealArea:SetPoint("TOPLEFT", LEFT + 14, -44)
	page.dealArea:SetPoint("BOTTOMRIGHT", -12, 14)
	page.deals = UI.Pool(dealCard(page.dealArea, width))
	page.noDeals = UI.Text(page.dealArea, 13, C.soft)
	page.noDeals:SetPoint("TOPLEFT", 0, -10)
end

local function drawStall(page)
	local editing = page.form:IsShown()
	page.offerArea:SetShown(not editing)
	page.new:SetShown(not editing)
	page.offers:Reset()
	local mine, y = ns.Market.MyOffers(), 0
	for _, cd in ipairs(ns.COOLDOWNS) do
		if mine[cd.id] then
			local card = page.offers:Next()
			card:ClearAllPoints()
			card:SetPoint("TOPLEFT", 0, -y)
			drawOffer(card, cd, mine[cd.id])
			y = y + 108
		end
	end
	page.offerArea:Fit(y)
	page.noOffers:SetShown(y == 0)
	drawDeals(page, "owner", "Nobody has asked for a slot yet.")
end

function Window.EditOffer(cd)
	pages.stall.form:Load(cd)
	pages.stall.form:Show()
	Window.Refresh()
end

-- Bookings ----------------------------------------------------------------------------

local function buildBookings(page)
	local title = UI.Text(page, 16)
	title:SetPoint("TOPLEFT", 14, -14)
	title:SetText("All my bookings")
	local width = WIDTH - 34
	page.dealArea = UI.Scroll(page, width)
	page.dealArea:SetPoint("TOPLEFT", 14, -44)
	page.dealArea:SetPoint("BOTTOMRIGHT", -12, 14)
	page.deals = UI.Pool(dealCard(page.dealArea, width))
	page.noDeals = UI.Text(page.dealArea, 13, C.soft)
	page.noDeals:SetPoint("TOPLEFT", 0, -10)
end

local function drawBookings(page)
	drawDeals(page, nil, "No bookings yet. Pick a seller under Market and press Request booking.")
end

-- The frame ---------------------------------------------------------------------------

local TABS = {
	{ "market", "Market", 90, buildMarket, drawMarket },
	{ "stall", "My stall", 90, buildStall, drawStall },
	{ "bookings", "Bookings", 120, buildBookings, drawBookings },
}

local function build()
	frame = UI.Box(UIParent, C.window, C.edge)
	-- Escape closes windows listed by their global name.
	_G.CooldownBazaarWindow = frame
	table.insert(UISpecialFrames, "CooldownBazaarWindow")
	frame:Hide()
	frame:SetSize(WIDTH, HEIGHT)
	frame:SetPoint("CENTER")
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)

	local bar = UI.Box(frame, C.bar, C.line)
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetHeight(TOP)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		frame:StartMoving()
	end)
	bar:SetScript("OnDragStop", function()
		frame:StopMovingOrSizing()
	end)
	local title = UI.Text(bar, 18)
	title:SetPoint("TOPLEFT", 14, -12)
	title:SetText("Cooldown Bazaar")
	local close = UI.Button(bar, "X", 26, false, function()
		frame:Hide()
	end)
	close:SetPoint("TOPRIGHT", -10, -9)
	frame.online = UI.Text(bar, 12, C.soft, "RIGHT")
	frame.online:SetPoint("RIGHT", close, "LEFT", -12, 0)

	local x = 14
	for _, tab in ipairs(TABS) do
		local key, label, width, make = tab[1], tab[2], tab[3], tab[4]
		local button = UI.Box(bar, nil, nil, "Button")
		button:SetSize(width, 28)
		button:SetPoint("BOTTOMLEFT", x, 0)
		button.text = UI.Text(button, 13, nil, "CENTER")
		button.text:SetPoint("LEFT", 4, 0)
		button.text:SetPoint("RIGHT", -4, 0)
		button.label = label
		button:SetScript("OnClick", function()
			current = key
			Window.Refresh()
		end)
		tabs[key] = button
		x = x + width + 4

		local page = CreateFrame("Frame", nil, frame)
		page:SetPoint("TOPLEFT", 1, -TOP - 1)
		page:SetPoint("BOTTOMRIGHT", -1, 1)
		page:Hide()
		pages[key] = page
		make(page)
	end
end

-- Redraws the open tab. Cheap enough to call on every change; does nothing while closed.
local drawing = false
function Window.Refresh()
	if drawing or not (frame and frame:IsShown()) then
		return
	end
	drawing = true -- filling in a text box calls back here
	if ns.Comm.IsConnected() then
		frame.online:Color(C.teal):SetText(ns.Comm.CountOnline() .. " others online with the addon")
	else
		frame.online:Color(C.brass):SetText("Not connected to other players yet")
	end
	local needs = ns.Deals.CountNeedsUs()
	for _, tab in ipairs(TABS) do
		local key, button, page = tab[1], tabs[tab[1]], pages[tab[1]]
		local on = key == current
		button:Paint(on and C.window or nil, on and C.line or nil)
		button.text:Color(on and C.text or C.soft)
		button.text:SetText(key == "bookings" and needs > 0 and (button.label .. " (" .. needs .. ")") or button.label)
		page:SetShown(on)
		if on then
			tab[5](page)
		end
	end
	drawing = false
end

function Window.Open(tab)
	if not frame then
		build()
	end
	current = tab or current
	frame:Show()
	Window.Refresh()
end

function Window.Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
		return false
	end
	Window.Open()
	return true
end
