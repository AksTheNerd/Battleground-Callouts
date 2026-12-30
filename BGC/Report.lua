-- Shift+click a timer bar to report its time left in chat.
--
-- Only secure buttons may send chat during a match, and their text can't change in
-- combat, so this works out of combat only. Invisible buttons lie over the bars and
-- exist only while Shift is held out of combat, so the bars never get in the way of
-- the mouse otherwise.
local _, ns = ...
local Bars = ns.Bars

local MAX_SLOTS = 12

local overlay = CreateFrame("Frame", "BGCReport", UIParent, "SecureFrameTemplate")
overlay:SetSize(Bars.WIDTH, 1)
overlay:Hide()
RegisterStateDriver(overlay, "visibility", "[combat] hide; [mod:shift] show; hide")

local function SpokenTime(seconds)
	seconds = math.ceil(seconds)
	if seconds < 60 then return seconds .. " sec" end
	return ("%d:%02d"):format(math.floor(seconds / 60), seconds % 60)
end

-- Write the message right before the click is handled, so the time is current
local function PreClick(self)
	if InCombatLockdown() then return end
	local bar = Bars.GetSlot(self.slot)
	local left = bar and bar.endTime - GetTime()
	if bar and bar.report and left > 0 then
		self:SetAttribute("macrotext", ns.ChatCommand() .. " " .. bar.report:format(SpokenTime(left)))
	else
		self:SetAttribute("macrotext", nil)
	end
end

local slots = {}
for i = 1, MAX_SLOTS do
	local slot = CreateFrame("Button", nil, overlay, "SecureActionButtonTemplate")
	slot.slot = i
	slot:SetSize(Bars.WIDTH, ns.Config.barHeight)
	slot:SetPoint("TOPLEFT", 0, select(2, Bars.SlotOffset(i)) - select(2, Bars.SlotOffset(1)))
	slot:RegisterForClicks("AnyUp", "AnyDown")
	slot:SetAttribute("type", "macro")
	slot:SetScript("PreClick", PreClick)
	local highlight = slot:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetAllPoints()
	highlight:SetColorTexture(1, 1, 1, 0.2)
	slots[i] = slot
end

-- Put the buttons over the bars and let only those with a reportable bar catch the mouse.
-- Anchored to the secure callouts, not to the timers, which would make the timers secure too.
function ns.PlaceReportButtons()
	if InCombatLockdown() then return end
	overlay:ClearAllPoints()
	overlay:SetPoint("TOPLEFT", ns.calloutWindow, "BOTTOMLEFT", Bars.SlotOffset(1))
	local visible = ns.timerSection:IsShown()
	for i, slot in ipairs(slots) do
		local bar = Bars.GetSlot(i)
		slot:EnableMouse(visible and bar ~= nil and bar.report ~= nil)
	end
end

local events = CreateFrame("Frame")
for _, event in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
	events:RegisterEvent(event)
end
events:SetScript("OnEvent", function() ns.PlaceReportButtons() end)
