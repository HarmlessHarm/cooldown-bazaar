-- Building blocks for the window: the navy, brass and teal look from the design canvas, drawn with plain
-- colour textures and the game's own fonts.
local _, ns = ...

local UI = {}
ns.UI = UI

local function hex(s)
	return {
		tonumber(s:sub(1, 2), 16) / 255,
		tonumber(s:sub(3, 4), 16) / 255,
		tonumber(s:sub(5, 6), 16) / 255,
	}
end

UI.COLOR = {
	window = hex("101E33"),
	bar = hex("14263F"),
	field = hex("0B1524"),
	line = hex("24406A"),
	edge = hex("3A5A86"),
	picked = hex("1C3354"),
	text = hex("F3ECDD"),
	soft = hex("B5BFCE"),
	dim = hex("8E9AAD"),
	brass = hex("F4B942"),
	brassDark = hex("7A5A1E"),
	brassBack = hex("3A2A0C"),
	teal = hex("5FD3C4"),
	tealDark = hex("2A6F6A"),
	tealBack = hex("123B3A"),
	ink = hex("1A1206"),
}
local C = UI.COLOR

local function paint(texture, color)
	texture:SetColorTexture(color[1], color[2], color[3], 1)
end

-- A flat box with an optional one pixel border. box:Paint(fill, border) recolours it.
function UI.Box(parent, fill, border, kind)
	local box = CreateFrame(kind or "Frame", nil, parent)
	box.fill = box:CreateTexture(nil, "BACKGROUND")
	box.fill:SetAllPoints(box)
	box.edges = {}
	for i, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
		local edge = box:CreateTexture(nil, "BORDER")
		if i <= 2 then
			edge:SetPoint(side .. "LEFT", box, side .. "LEFT")
			edge:SetPoint(side .. "RIGHT", box, side .. "RIGHT")
			edge:SetHeight(1)
		else
			edge:SetPoint("TOP" .. side, box, "TOP" .. side)
			edge:SetPoint("BOTTOM" .. side, box, "BOTTOM" .. side)
			edge:SetWidth(1)
		end
		box.edges[i] = edge
	end
	function box:Paint(newFill, newBorder)
		self.fill:SetShown(newFill ~= nil)
		if newFill then
			paint(self.fill, newFill)
		end
		for _, edge in ipairs(self.edges) do
			edge:SetShown(newBorder ~= nil)
			if newBorder then
				paint(edge, newBorder)
			end
		end
	end
	box:Paint(fill, border)
	return box
end

-- One line of text. Give it a width (or two side anchors) and it is cut off instead of wrapping.
function UI.Text(parent, size, color, justify)
	local text = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
	text:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", size, "")
	text:SetJustifyH(justify or "LEFT")
	text:SetWordWrap(false)
	function text:Color(c)
		self:SetTextColor(c[1], c[2], c[3])
		return self
	end
	return text:Color(color or C.text)
end

-- main = brass. button.ask = true makes the first press turn into "Sure?".
function UI.Button(parent, label, width, main, onClick)
	local button = UI.Box(parent, nil, nil, "Button")
	button:SetSize(width, 24)
	button.text = UI.Text(button, 12, nil, "CENTER")
	button.text:SetPoint("LEFT", 4, 0)
	button.text:SetPoint("RIGHT", -4, 0)
	function button:Set(newLabel, isMain)
		self.label, self.main, self.sure = newLabel, isMain, nil
		self.text:SetText(newLabel)
		self.text:Color(isMain and C.ink or C.text)
		self:Paint(isMain and C.brass or C.field, isMain and C.brassDark or C.line)
	end
	button:Set(label, main)
	button.onClick = onClick
	button:SetScript("OnClick", function(self)
		if self.ask and not self.sure then
			self.sure = true
			self.text:SetText("Sure?")
			return
		end
		self.sure = nil
		self.text:SetText(self.label)
		self.onClick(self)
	end)
	button:SetScript("OnLeave", function(self)
		self.sure = nil
		self.text:SetText(self.label)
	end)
	return button
end

function UI.Input(parent, width, numeric)
	local input = UI.Box(parent, C.field, C.line, "EditBox")
	input:SetSize(width, 24)
	input:SetFont(STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF", 12, "")
	input:SetTextColor(C.text[1], C.text[2], C.text[3])
	input:SetTextInsets(6, 6, 0, 0)
	input:SetAutoFocus(false)
	input:SetMaxLetters(numeric and 8 or 60)
	input:SetScript("OnEscapePressed", function(self)
		self:ClearFocus()
	end)
	input:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
	end)
	return input
end

function UI.Check(parent, label, get, set)
	local check = CreateFrame("Button", nil, parent)
	check.box = UI.Box(check, C.field, C.line)
	check.box:SetSize(14, 14)
	check.box:SetPoint("LEFT")
	check.text = UI.Text(check, 12, C.soft)
	check.text:SetPoint("LEFT", 20, 0)
	check.text:SetText(label)
	check:SetSize(24 + check.text:GetStringWidth(), 20)
	function check:Update()
		self.box:Paint(get() and C.brass or C.field, get() and C.brassDark or C.line)
	end
	check:SetScript("OnClick", function(self)
		set(not get())
		self:Update()
	end)
	check:Update()
	return check
end

-- A scrolling area. Put rows in area.list, then call area:Fit(height).
function UI.Scroll(parent, width)
	local area = CreateFrame("ScrollFrame", nil, parent)
	area.list = CreateFrame("Frame", nil, area)
	area.list:SetSize(width, 1)
	area:SetScrollChild(area.list)
	area.thumb = area:CreateTexture(nil, "OVERLAY")
	area.thumb:SetWidth(3)
	paint(area.thumb, C.edge)
	local function move(self, to)
		local range = math.max(0, self.list:GetHeight() - self:GetHeight())
		to = math.max(0, math.min(range, to))
		self:SetVerticalScroll(to)
		self.thumb:SetShown(range > 0)
		if range > 0 then
			local h = self:GetHeight()
			local size = math.max(20, h * h / self.list:GetHeight())
			self.thumb:SetHeight(size)
			self.thumb:ClearAllPoints()
			self.thumb:SetPoint("TOPRIGHT", self, "TOPRIGHT", 0, -(h - size) * to / range)
		end
	end
	area:EnableMouseWheel(true)
	area:SetScript("OnMouseWheel", function(self, delta)
		move(self, self:GetVerticalScroll() - delta * 40)
	end)
	function area:Fit(height)
		self.list:SetHeight(math.max(1, height))
		move(self, self:GetVerticalScroll())
	end
	return area
end

-- Reuses frames: pool:Reset() hides them all, pool:Next() hands out the next one, shown.
function UI.Pool(create)
	local pool = { items = {}, used = 0 }
	function pool:Reset()
		self.used = 0
		for _, item in ipairs(self.items) do
			item:Hide()
		end
	end
	function pool:Next()
		self.used = self.used + 1
		local item = self.items[self.used] or create(self.used)
		self.items[self.used] = item
		item:Show()
		return item
	end
	return pool
end
