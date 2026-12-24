-- The minimap button: click to open the window, drag to move it around the edge. A badge counts the
-- bookings that wait for us.
--
-- Minimap addons collect these buttons and lay them out themselves. They look for a named button on the
-- minimap with an `icon`, so keep both, and only place or show ours when the player moves or toggles it.
local _, ns = ...

local Button = {}
ns.Minimap = Button

local OUTSIDE = 5 -- how far the button's centre sits outside the minimap's edge

-- Where the button goes for an angle in degrees, from the minimap's centre. Counter-clockwise, 0 is right.
function Button.Offset(angle)
	local x, y = math.cos(math.rad(angle)), math.sin(math.rad(angle))
	local w, h = Minimap:GetWidth() / 2 + OUTSIDE, Minimap:GetHeight() / 2 + OUTSIDE
	-- Set by addons that change the minimap's shape. Anything but round is treated as square.
	if GetMinimapShape and GetMinimapShape() ~= "ROUND" then
		local reach = 1 / math.max(math.abs(x), math.abs(y))
		x, y = x * reach, y * reach
	end
	return x * w, y * h
end

local function place()
	local x, y = Button.Offset(ns.db.settings.minimapAngle)
	Button.frame:ClearAllPoints()
	Button.frame:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function followCursor()
	local cx, cy = Minimap:GetCenter()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	ns.db.settings.minimapAngle = math.deg(math.atan2(y / scale - cy, x / scale - cx)) % 360
	place()
end

local function stopDrag(self)
	self:SetScript("OnUpdate", nil)
end

local function showTooltip(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:AddLine("Cooldown Bazaar")
	local n = ns.Deals.CountNeedsUs()
	if n > 0 then
		GameTooltip:AddLine(n .. (n == 1 and " booking waits" or " bookings wait") .. " for you", 0.37, 0.83, 0.77)
	end
	GameTooltip:AddLine("Click to open, drag to move.", 1, 1, 1)
	GameTooltip:AddLine("/cdb minimap hides this button.", 0.6, 0.6, 0.6)
	GameTooltip:Show()
end

local function create()
	local b = CreateFrame("Button", "CooldownBazaarMinimapButton", Minimap)
	Button.frame = b
	b:SetSize(31, 31)
	b:SetFrameStrata("MEDIUM")
	b:SetFrameLevel(8)
	b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

	local back = b:CreateTexture(nil, "BACKGROUND")
	back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
	back:SetSize(20, 20)
	back:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -5)
	b.icon = b:CreateTexture(nil, "ARTWORK")
	b.icon:SetTexture("Interface\\AddOns\\CooldownBazaar\\Icon")
	b.icon:SetSize(17, 17)
	b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 7, -6)
	local ring = b:CreateTexture(nil, "OVERLAY")
	ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
	ring:SetSize(53, 53)
	ring:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)

	local teal = ns.UI.COLOR.teal
	b.badge = b:CreateTexture(nil, "OVERLAY", nil, 2)
	b.badge:SetColorTexture(teal[1], teal[2], teal[3], 1)
	b.badge:SetSize(13, 13)
	b.badge:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, 0)
	b.count = ns.UI.Text(b, 10, ns.UI.COLOR.ink, "CENTER")
	b.count:SetPoint("CENTER", b.badge, "CENTER", 0, 0)

	b:RegisterForClicks("LeftButtonUp")
	b:SetScript("OnClick", function()
		CooldownBazaar_Toggle()
	end)
	b:SetScript("OnEnter", showTooltip)
	b:SetScript("OnLeave", function()
		GameTooltip:Hide()
	end)
	b:RegisterForDrag("LeftButton")
	b:SetScript("OnDragStart", function(self)
		-- Not when another addon has put the button somewhere of its own.
		if self:GetParent() == Minimap then
			GameTooltip:Hide()
			self:SetScript("OnUpdate", followCursor)
		end
	end)
	b:SetScript("OnDragStop", stopDrag)
	b:SetScript("OnHide", stopDrag)
	place()
end

-- Called at login, when the saved data is there.
function Button.Init()
	if Minimap and not ns.db.settings.minimapHidden then
		create()
		Button.Refresh()
	end
end

function Button.Refresh()
	local b = Button.frame
	if not b then
		return
	end
	local n = ns.Deals.CountNeedsUs()
	b.badge:SetShown(n > 0)
	b.count:SetShown(n > 0)
	b.count:SetText(n > 9 and "9+" or tostring(n))
end

-- Shows or hides the button and remembers it. Returns whether it is shown now.
function Button.Toggle()
	local settings = ns.db.settings
	settings.minimapHidden = not settings.minimapHidden
	if settings.minimapHidden then
		if Button.frame then
			Button.frame:Hide()
		end
	elseif Button.frame then
		Button.frame:Show()
	else
		Button.Init()
	end
	return not settings.minimapHidden
end
