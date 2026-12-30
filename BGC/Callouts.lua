-- The window and its callout buttons: left click calls your location, right click picks another one.
--
-- In a PvP match addons may not send chat themselves, so every button is a secure
-- macro button and the game sends the line. Macros can't be rewritten in combat, so:
--   * your location is written into the buttons whenever you're out of combat
--   * the right-click list is assembled by a secure snippet, which works in combat
local _, ns = ...
local C = ns.Config

local Callouts = {}
ns.Callouts = Callouts

local PAD, GAP       = 6, 4
local HEADER         = 18
local MAX_PICKS      = 24
local PICKS_PER_COL  = 10
local PICK_W, PICK_H = 160, 20

local buttons, picks, places = {}, {}, {}
local baked -- the location currently written into the buttons
local currentBG

---------------------------------------------------------------------------
-- Frames
---------------------------------------------------------------------------

local function Background(frame, r, g, b, a)
	local texture = frame:CreateTexture(nil, "BACKGROUND")
	texture:SetAllPoints()
	texture:SetColorTexture(r, g, b, a)
end

local function StyleButton(button, text)
	Background(button, 0.18, 0.18, 0.20, 1)
	button:SetNormalFontObject(GameFontHighlight)
	button:SetText(text)
	local highlight = button:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 0.82, 0, 0.25)
end

local window = CreateFrame("Frame", "BGCCallouts", UIParent)
window:SetFrameStrata("MEDIUM")
window:SetMovable(true)
window:SetClampedToScreen(true)
window:EnableMouse(true)
window:RegisterForDrag("LeftButton")
Background(window, 0, 0, 0, 0.7)
window:SetClampRectInsets(0, 0, 0, -130) -- keep room on screen for the timers below
window:Hide()
ns.calloutWindow = window
ns.timerSection:SetPoint("TOPLEFT", window, "BOTTOMLEFT")

local locationText = window:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
locationText:SetPoint("TOPLEFT", PAD, -4)
locationText:SetPoint("TOPRIGHT", -PAD, -4)
locationText:SetHeight(12)
locationText:SetWordWrap(false)

-- The right-click list
local picker = CreateFrame("Frame", "BGCPicker", window, "SecureHandlerAttributeTemplate")
picker:SetFrameStrata("HIGH")
picker:SetClampedToScreen(true)
picker:EnableMouse(true)
picker:Hide()
Background(picker, 0, 0, 0, 0.9)

local pickerTitle = picker:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
pickerTitle:SetPoint("TOPLEFT", PAD, -4)
pickerTitle:SetHeight(12)

for i = 1, MAX_PICKS do
	local pick = CreateFrame("Button", nil, picker, "SecureActionButtonTemplate")
	pick:SetSize(PICK_W, PICK_H)
	pick:RegisterForClicks("AnyUp", "AnyDown")
	pick:SetAttribute("type", "macro")
	StyleButton(pick, "")
	pick:Hide()
	SecureHandlerSetFrameRef(picker, "pick" .. i, pick)
	-- Close the list after the click has been handled
	SecureHandlerWrapScript(pick, "OnClick", picker, [[ return nil, true ]], [[
		if not down then owner:Hide() end
	]])
	picks[i] = pick
end

-- A right click on a callout button sets "callout" to that button's text, with
-- %s where the location goes. Fill it in for every location and open the list;
-- right clicking the same button again closes it.
picker:SetAttribute("_onattributechanged", [[
	if name ~= "callout" or not value then return end
	if self:IsShown() and value == openCallout then
		self:Hide()
		return
	end
	local count = self:GetAttribute("count") or 0
	if count == 0 then return end
	openCallout = value
	local before, after = strsplit("\001", value)
	local command = self:GetAttribute("command")
	for i = 1, count do
		local pick = self:GetFrameRef("pick" .. i)
		pick:SetAttribute("macrotext", command .. " " .. before .. pick:GetAttribute("place") .. (after or ""))
	end
	self:Show()
]])
picker:HookScript("OnAttributeChanged", function(_, name, value)
	if name == "callout" and value then
		pickerTitle:SetText((value:gsub("\001", "...")))
	end
end)

local close = CreateFrame("Button", nil, picker, "SecureHandlerClickTemplate")
close:SetSize(HEADER, HEADER)
close:SetPoint("TOPRIGHT")
close:SetNormalFontObject(GameFontNormalSmall)
close:SetText("X")
close:RegisterForClicks("AnyUp")
close:SetAttribute("_onclick", [[ self:GetParent():Hide() ]])

-- text: sent by a left click. pick: sent by a right click, once a location is chosen.
-- "*" makes the attributes apply no matter which modifier keys are held
local function CreateCallout(name, label, text, pick)
	pick = pick or text
	local button = CreateFrame("Button", name, window, "SecureActionButtonTemplate")
	button:RegisterForClicks("AnyUp", "AnyDown")
	button:SetAttribute("*type1", "macro")
	if pick:find("%%s") then
		button:SetAttribute("*type2", "attribute")
		button:SetAttribute("*attribute-frame2", picker)
		button:SetAttribute("*attribute-name2", "callout")
		button:SetAttribute("*attribute-value2", (pick:gsub("%%s", "\001")))
	end
	StyleButton(button, label)
	button.text = text
	buttons[#buttons + 1] = button
	return button
end

local INNER = C.windowWidth - 2 * PAD
local LABEL_HEIGHT = 16

ns.CreateSectionLabel(window, "Incoming Callouts", -HEADER)
do
	local count = #C.numbers
	local width = (INNER - (count - 1) * GAP) / count
	for i, number in ipairs(C.numbers) do
		-- Leaves the location's %s in place
		local button = CreateCallout("BGCCall" .. i, number, C.incoming:format(number, "%s"))
		button:SetSize(width, C.buttonHeight)
		button:SetPoint("TOPLEFT", PAD + (i - 1) * (width + GAP), -HEADER - LABEL_HEIGHT)
	end
end

-- One layout per set of sections: the usual one, plus battlegrounds with their own
local layouts = {}
local messageCount = 0

local function CreateLayout(sections)
	local layout = { parts = {} }
	local y = -HEADER - LABEL_HEIGHT - C.buttonHeight - GAP
	for _, section in ipairs(sections) do
		table.insert(layout.parts, ns.CreateSectionLabel(window, section.title, y))
		y = y - LABEL_HEIGHT
		local columns = section.columns
		local width = (INNER - (columns - 1) * GAP) / columns
		for i, message in ipairs(section.buttons) do
			messageCount = messageCount + 1
			local button = CreateCallout("BGCMessage" .. messageCount, message.label, message.text, message.pick)
			button:SetSize(width, C.buttonHeight)
			button:SetPoint("TOPLEFT",
				PAD + (i - 1) % columns * (width + GAP),
				y - math.floor((i - 1) / columns) * (C.buttonHeight + GAP))
			table.insert(layout.parts, button)
		end
		y = y - math.ceil(#section.buttons / columns) * (C.buttonHeight + GAP)
	end
	layout.height = -y - GAP + PAD
	layouts[sections] = layout
end

CreateLayout(C.sections)
for _, bg in pairs(ns.Battlegrounds) do
	if bg.sections then CreateLayout(bg.sections) end
end

local activeLayout
local function ApplyLayout() -- out of combat only
	local wanted = layouts[currentBG and currentBG.sections or C.sections]
	if wanted == activeLayout then return end
	activeLayout = wanted
	for _, layout in pairs(layouts) do
		for _, part in ipairs(layout.parts) do part:SetShown(layout == wanted) end
	end
	window:SetSize(C.windowWidth, wanted.height)
end
ApplyLayout()

---------------------------------------------------------------------------
-- Dragging (secure windows can't move in combat)
---------------------------------------------------------------------------

local dragging = false
local function StopDragging()
	if not dragging then return end
	dragging = false
	window:StopMovingOrSizing()
	ns.SavePosition()
end
window:SetScript("OnDragStart", function()
	if InCombatLockdown() then return end
	dragging = true
	window:StartMoving()
end)
window:SetScript("OnDragStop", function()
	StopDragging()
	Callouts.Refresh()
end)

---------------------------------------------------------------------------
-- Locations and macros
---------------------------------------------------------------------------

local function Here()
	local place = GetSubZoneText()
	if ns.IsSecret(place) then place = nil end
	if not place or place == "" then place = GetZoneText() end
	if ns.IsSecret(place) or not place or place == "" then place = "my location" end
	return place
end

function ns.ChatCommand()
	local _, instanceType = IsInInstance()
	if instanceType == "pvp" then return "/i" end
	if IsInRaid() then return "/raid" end
	if IsInGroup() then return "/p" end
	return "/s" -- alone: handy for trying the buttons out
end

-- What the right-click list offers: every location once
local function ListPlaces()
	local list, listed = {}, {}
	if not currentBG then return list end
	for _, names in ipairs({ ns.GetPlaces(currentBG), currentBG.extra or {} }) do
		for _, name in ipairs(names) do
			if not listed[name] and #list < MAX_PICKS then
				listed[name] = true
				table.insert(list, name)
			end
		end
	end
	return list
end

local function RefreshPicker()
	local new = ListPlaces()
	if table.concat(new, "\n") ~= table.concat(places, "\n") then
		places = new
		picker:Hide()
		picker:SetAttribute("count", #places)
		for i, pick in ipairs(picks) do
			local place = places[i]
			pick:SetShown(place ~= nil)
			if place then
				pick:SetAttribute("place", place)
				pick:SetText(place)
				pick:ClearAllPoints()
				pick:SetPoint("TOPLEFT",
					PAD + math.floor((i - 1) / PICKS_PER_COL) * (PICK_W + GAP),
					-HEADER - ((i - 1) % PICKS_PER_COL) * (PICK_H + 2))
			end
		end
		local columns = math.max(1, math.ceil(#places / PICKS_PER_COL))
		local lines = math.min(#places, PICKS_PER_COL)
		picker:SetSize(2 * PAD + columns * (PICK_W + GAP) - GAP, HEADER + lines * (PICK_H + 2) + PAD)
	end

	-- Open towards the side of the screen with more room
	picker:ClearAllPoints()
	local x = window:GetCenter()
	if x and x > UIParent:GetWidth() / 2 then
		picker:SetPoint("TOPRIGHT", window, "TOPLEFT", -4, 0)
	else
		picker:SetPoint("TOPLEFT", window, "TOPRIGHT", 4, 0)
	end
end

-- Green: left click calls where you are. Red: you moved during combat, and
-- left click would still call the location shown.
local function UpdateLabel()
	locationText:SetText(baked or "")
	if baked == Here() then
		locationText:SetTextColor(0.3, 1, 0.3)
	else
		locationText:SetTextColor(1, 0.25, 0.25)
	end
end

function Callouts.Refresh()
	if not InCombatLockdown() then
		ApplyLayout()
		baked = Here()
		local command = ns.ChatCommand()
		picker:SetAttribute("command", command)
		for _, button in ipairs(buttons) do
			-- A function, so a "%" in a place name can't be misread
			local line = button.text:gsub("%%s", function() return baked end)
			button:SetAttribute("*macrotext1", command .. " " .. line)
		end
		RefreshPicker()
	end
	UpdateLabel()
end

-- Returns false if combat prevents it
function Callouts.SetShown(shown)
	if InCombatLockdown() then return false end
	if not shown then picker:Hide() end
	window:SetShown(shown)
	return true
end

function Callouts.SetBattleground(bg)
	currentBG = bg
	Callouts.Refresh()
end

local events = CreateFrame("Frame")
for _, event in ipairs({
	"ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "GROUP_ROSTER_UPDATE", "AREA_POIS_UPDATED",
}) do
	events:RegisterEvent(event)
end
events:SetScript("OnEvent", function(_, event)
	-- PLAYER_REGEN_DISABLED fires just before the lockdown: the last chance to
	-- stop a drag and write the current location
	if event == "PLAYER_REGEN_DISABLED" then StopDragging() end
	if window:IsShown() then Callouts.Refresh() end
end)
