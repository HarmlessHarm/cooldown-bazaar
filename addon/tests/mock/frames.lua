-- Fake WoW widgets for tests. Strict on purpose: only methods that exist in the game and that the addon
-- uses are here, so a typo in the window code fails a test. Anchors are really worked out, so tests can
-- check the layout and addon/tests/render.lua can draw it.
local M = {}

local Widget = {}
Widget.__index = Widget

local function noop() end
for _, name in ipairs({
	"SetFrameStrata",
	"SetToplevel",
	"SetClampedToScreen",
	"SetMovable",
	"EnableMouse",
	"EnableMouseWheel",
	"RegisterForDrag",
	"StartMoving",
	"StopMovingOrSizing",
	"SetTextInsets",
	"SetAutoFocus",
	"SetMaxLetters",
	"ClearFocus",
	"SetFrameLevel",
	"SetHighlightTexture",
	"RegisterForClicks",
}) do
	Widget[name] = noop
end

local POINTS = {
	TOPLEFT = { 0, 1 },
	TOP = { 0.5, 1 },
	TOPRIGHT = { 1, 1 },
	LEFT = { 0, 0.5 },
	CENTER = { 0.5, 0.5 },
	RIGHT = { 1, 0.5 },
	BOTTOMLEFT = { 0, 0 },
	BOTTOM = { 0.5, 0 },
	BOTTOMRIGHT = { 1, 0 },
}

local function new(kind, parent)
	local w =
		setmetatable({ kind = kind, parent = parent, shown = true, points = {}, scripts = {}, children = {} }, Widget)
	w.text = kind == "EditBox" and "" or nil
	w.scroll = 0
	if parent then
		parent.children[#parent.children + 1] = w
	end
	return w
end
M.New = new

-- Methods live in the metatable, and the addon may shadow a field such as "text": keep ours apart.
function Widget:SetSize(w, h)
	self.w_, self.h_ = w, h
end
function Widget:SetWidth(w)
	self.w_ = w
end
function Widget:SetHeight(h)
	self.h_ = h
end
function Widget:SetPoint(point, a, b, c, d)
	assert(POINTS[point], "bad point " .. tostring(point))
	local to, toPoint = self.parent, point
	local x, y
	if type(a) == "table" then
		to = a
		if type(b) == "string" then
			assert(POINTS[b], "bad point " .. b)
			toPoint, x, y = b, c or 0, d or 0
		else
			x, y = b or 0, c or 0
		end
	else
		x, y = a or 0, b or 0
	end
	self.points[#self.points + 1] = { point, to, toPoint, x, y }
end
function Widget:SetAllPoints(to)
	self:SetPoint("TOPLEFT", to, "TOPLEFT")
	self:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT")
end
function Widget:ClearAllPoints()
	self.points = {}
end

function Widget:Show()
	local was = self.shown
	self.shown = true
	if not was and self.scripts.OnShow then
		self.scripts.OnShow(self)
	end
end
function Widget:Hide()
	local was = self.shown
	self.shown = false
	if was and self.scripts.OnHide then
		self.scripts.OnHide(self)
	end
end
function Widget:SetShown(on)
	if on then
		self:Show()
	else
		self:Hide()
	end
end
function Widget:IsShown()
	return self.shown
end
function Widget:IsVisible()
	return self.shown and (not self.parent or self.parent:IsVisible())
end

function Widget:SetScript(name, fn)
	self.scripts[name] = fn
end
function Widget:RegisterEvent(event) -- luacheck: ignore 212
	assert(not M.unknownEvents[event], "unknown event " .. event)
end
function Widget:Click()
	assert(self:IsVisible(), "clicked something hidden")
	self.scripts.OnClick(self)
end

function Widget:CreateTexture(_, layer)
	local t = new("Texture", self)
	t.layer = layer
	return t
end
function Widget:CreateFontString() -- luacheck: ignore 212
	return new("FontString", self)
end
function Widget:SetColorTexture(r, g, b)
	self.color = { r, g, b }
end
function Widget:SetFont(_, size)
	self.size = size
end
function Widget:SetTextColor(r, g, b)
	self.color = { r, g, b }
end
function Widget:SetJustifyH(j)
	self.justify = j
end
Widget.SetJustifyV = noop
function Widget:SetWordWrap(on)
	self.wrap = on
end
function Widget:SetText(text)
	assert(type(text) == "string", "SetText needs a string")
	self.value = text
	if self.kind == "EditBox" and self.scripts.OnTextChanged then
		self.scripts.OnTextChanged(self)
	end
end
function Widget:GetText()
	return self.value or ""
end
function Widget:GetStringWidth()
	return #(self.value or "") * (self.size or 12) * 0.52
end

function Widget:SetScrollChild(child)
	self.child, child.points = child, { { "TOPLEFT", self, "TOPLEFT", 0, 0 } }
	child.scrolledBy = self
end
function Widget:SetVerticalScroll(y)
	self.scroll = y
end
function Widget:GetVerticalScroll()
	return self.scroll
end
function Widget:SetTexture(path)
	self.path = path
end
function Widget:GetParent()
	return self.parent
end
function Widget:GetEffectiveScale() -- luacheck: ignore 212
	return M.scale
end
function Widget:GetCenter()
	local l, b, r, t = self:Rect()
	return (l + r) / 2, (b + t) / 2
end
function Widget:GetWidth()
	local l, _, r = self:Rect()
	return r - l
end
function Widget:GetHeight()
	local _, bottom, _, top = self:Rect()
	return top - bottom
end

-- left, bottom, right, top in screen points, y up.
function Widget:Rect()
	if self.fixed then
		return unpack(self.fixed)
	end
	assert(#self.points > 0, self.kind .. " has no anchor: " .. tostring(self.value))
	local xs, ys = {}, {}
	for _, p in ipairs(self.points) do
		local l, b, r, t = p[2]:Rect()
		local at, mine = POINTS[p[3]], POINTS[p[1]]
		xs[mine[1]] = l + (r - l) * at[1] + p[4]
		ys[mine[2]] = b + (t - b) * at[2] + p[5]
	end
	local function span(marks, size)
		if marks[0] and marks[1] then
			return marks[0], marks[1]
		end
		if marks[0] then
			return marks[0], marks[0] + size
		elseif marks[1] then
			return marks[1] - size, marks[1]
		end
		return marks[0.5] - size / 2, marks[0.5] + size / 2
	end
	local isText = self.kind == "FontString"
	local l, r = span(xs, self.w_ or (isText and self:GetStringWidth()) or 0)
	local b, t = span(ys, self.h_ or (isText and (self.size or 12) * 1.2) or 0)
	if self.scrolledBy then
		b, t = b + self.scrolledBy.scroll, t + self.scrolledBy.scroll
	end
	return l, b, r, t
end

-- Calls fn(widget, depth) for everything visible, parents first.
function M.Walk(root, fn, depth)
	if root.shown then
		fn(root, depth or 0)
		for _, child in ipairs(root.children) do
			M.Walk(child, fn, (depth or 0) + 1)
		end
	end
end

-- The visible button with this label, for tests that click through the window.
function M.Button(root, label)
	local found
	M.Walk(root, function(w)
		if w.kind == "Button" and w.label == label and not found then
			found = w
		end
	end)
	return assert(found, "no visible button " .. label)
end

function M.Install()
	M.unknownEvents = { TRADE_SKILL_UPDATE = true }
	local ui = new("Frame")
	ui.fixed = { 0, 0, 1280, 800 }
	_G.UIParent = ui
	_G.UISpecialFrames = {}
	M.scale = 0.8
	_G.Minimap = new("Frame", ui)
	_G.Minimap.fixed = { 1100, 620, 1240, 760 }
	local tip = { lines = {} }
	function tip:SetOwner()
		self.lines = {}
	end
	function tip:AddLine(text)
		self.lines[#self.lines + 1] = text
	end
	function tip:Show()
		self.shown = true
	end
	function tip:Hide()
		self.shown = false
	end
	_G.GameTooltip = tip
	_G.CreateFrame = function(kind, _, parent, template)
		assert(template == nil, "templates aren't mocked")
		return new(kind, parent)
	end
	return ui
end

return M
