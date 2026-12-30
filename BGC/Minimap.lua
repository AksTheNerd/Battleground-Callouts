-- Minimap icon. Left click: show or hide the window. Right click: options. Drag: move the icon.
local _, ns = ...
local Actions = ns.Actions

local button = CreateFrame("Button", "BGCMinimapButton", Minimap)
button:SetSize(31, 31)
button:SetFrameStrata("MEDIUM")
button:SetFrameLevel(8)
button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
button:RegisterForDrag("LeftButton")
button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

local background = button:CreateTexture(nil, "BACKGROUND")
background:SetSize(24, 24)
background:SetPoint("CENTER")
background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

local icon = button:CreateTexture(nil, "ARTWORK")
icon:SetSize(18, 18)
icon:SetPoint("CENTER")
icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

local border = button:CreateTexture(nil, "OVERLAY")
border:SetSize(50, 50)
border:SetPoint("TOPLEFT")
border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

-- Your faction's banner. In a battleground it's the side you're playing for.
function ns.UpdateMinimapIcon()
	icon:SetTexture(ns.Icons[GetPlayerFactionGroup() or "Neutral"])
end
ns.UpdateMinimapIcon()

-- The icon sits on the minimap's edge at a saved angle
local function Place()
	local angle = math.rad(BGCDB.minimapAngle or 200)
	local radius = Minimap:GetWidth() / 2 + 5
	button:ClearAllPoints()
	button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end
ns.PlaceMinimapButton = Place

local function FollowCursor()
	local x, y = GetCursorPosition()
	local scale = Minimap:GetEffectiveScale()
	local centerX, centerY = Minimap:GetCenter()
	BGCDB.minimapAngle = math.deg(math.atan2(y / scale - centerY, x / scale - centerX))
	Place()
end
button:SetScript("OnDragStart", function(self)
	GameTooltip:Hide()
	self:SetScript("OnUpdate", FollowCursor)
end)
button:SetScript("OnDragStop", function(self)
	self:SetScript("OnUpdate", nil)
end)

local function BuildMenu(_, menu)
	menu:CreateTitle("BGC - Battleground Callouts")
	menu:CreateCheckbox("Show window", Actions.IsShown, Actions.ToggleWindow)
	menu:CreateDivider()
	menu:CreateTitle("Test mode")
	menu:CreateCheckbox("Base battlegrounds", Actions.IsTesting, Actions.ToggleTest, 529)
	menu:CreateCheckbox("Warsong Gulch", Actions.IsTesting, Actions.ToggleTest, 489)
	menu:CreateDivider()
	menu:CreateButton("Reset position", Actions.ResetPosition)
end

button:SetScript("OnClick", function(self, mouse)
	GameTooltip:Hide()
	if mouse == "RightButton" then
		MenuUtil.CreateContextMenu(self, BuildMenu)
	else
		Actions.ToggleWindow()
	end
end)

button:SetScript("OnEnter", function(self)
	GameTooltip:SetOwner(self, "ANCHOR_LEFT")
	GameTooltip:SetText("BGC - Battleground Callouts")
	GameTooltip:AddLine("Left click: show or hide the window", 1, 1, 1)
	GameTooltip:AddLine("Right click: options", 1, 1, 1)
	GameTooltip:Show()
end)
button:SetScript("OnLeave", function() GameTooltip:Hide() end)
