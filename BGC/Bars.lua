-- The timers section at the bottom of the window, with the "bases needed" line and countdown
-- bars, soonest on top. It fits its contents and disappears when there's nothing to show.
--
-- It's a frame of its own hanging below the callouts (see Callouts.lua). Those are secure
-- and can't change in combat; this part has to.
local _, ns = ...
local C = ns.Config

local Bars = {}
ns.Bars = Bars

local GAP, PAD = 2, 6
local HEADER, NOTE = 16, 18 -- heights of the section label and of the line below it
Bars.WIDTH = C.windowWidth - 2 * PAD
local active, pool, order = {}, {}, {}
local Layout

-- Also used for the callout sections
function ns.CreateSectionLabel(frame, text, y)
	local label = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	label:SetPoint("TOPLEFT", PAD, y - 2)
	label:SetText(text)
	label:SetTextColor(0.7, 0.7, 0.7)
	return label
end

local section = CreateFrame("Frame", "BGCTimers", UIParent)
section:SetSize(C.windowWidth, HEADER)
section:Hide()
ns.timerSection = section

local background = section:CreateTexture(nil, "BACKGROUND")
background:SetAllPoints()
background:SetColorTexture(0, 0, 0, 0.7)

ns.CreateSectionLabel(section, "Timers", 0)

local note = section:CreateFontString(nil, "OVERLAY", "GameFontNormal")
note:SetPoint("TOPLEFT", PAD, -HEADER)
local hasNote = false
local closed = false -- the player closed the window

local function CreateBar()
	local bar = CreateFrame("StatusBar", nil, section)
	bar:SetSize(Bars.WIDTH - C.barHeight, C.barHeight)
	bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
	bar:SetMinMaxValues(0, 1)

	local bg = bar:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints()
	bg:SetColorTexture(0, 0, 0, 0.6)

	bar.icon = bar:CreateTexture(nil, "ARTWORK")
	bar.icon:SetSize(C.barHeight, C.barHeight)
	bar.icon:SetPoint("RIGHT", bar, "LEFT")
	bar.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

	bar.time = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.time:SetPoint("RIGHT", -4, 0)

	bar.label = bar:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	bar.label:SetPoint("LEFT", 4, 0)
	bar.label:SetPoint("RIGHT", bar.time, "LEFT", -4, 0)
	bar.label:SetJustifyH("LEFT")
	bar.label:SetWordWrap(false)
	return bar
end

-- Top left corner of the i-th bar, counted from the top left of the section
function Bars.SlotOffset(i)
	return PAD, -HEADER - (hasNote and NOTE or 0) - (i - 1) * (C.barHeight + GAP)
end

function Bars.GetSlot(i)
	return order[i]
end

local function FormatTime(seconds)
	if seconds >= 60 then
		local whole = math.ceil(seconds)
		return ("%d:%02d"):format(math.floor(whole / 60), whole % 60)
	elseif seconds >= 10 then
		return ("%d"):format(math.ceil(seconds))
	end
	return ("%.1f"):format(seconds)
end

local function Release(id)
	local bar = active[id]
	if not bar then return end
	active[id] = nil
	bar:Hide()
	pool[#pool + 1] = bar
end

local elapsedSince = 0
local function OnUpdate(_, elapsed)
	elapsedSince = elapsedSince + elapsed
	if elapsedSince < 0.05 then return end
	elapsedSince = 0

	local now, expired = GetTime(), false
	for _, bar in ipairs(order) do
		local left = bar.endTime - now
		if left <= 0 then
			Release(bar.id)
			expired = true
		else
			bar:SetValue(math.min(1, left / bar.total))
			bar.time:SetText(FormatTime(left))
		end
	end
	if expired then Layout() end
end

function Layout()
	wipe(order)
	for _, bar in pairs(active) do order[#order + 1] = bar end
	table.sort(order, function(a, b)
		if a.endTime ~= b.endTime then return a.endTime < b.endTime end
		return a.id < b.id
	end)
	for i, bar in ipairs(order) do
		local x, y = Bars.SlotOffset(i)
		bar:ClearAllPoints()
		bar:SetPoint("TOPLEFT", section, "TOPLEFT", x + C.barHeight, y) -- the icon goes in front
	end
	local _, bottom = Bars.SlotOffset(#order + 1)
	section:SetHeight(-bottom + (#order > 0 and PAD - GAP or 2))
	section:SetScript("OnUpdate", #order > 0 and OnUpdate or nil)
	section:SetShown(not closed and (hasNote or #order > 0))
	if ns.PlaceReportButtons then ns.PlaceReportButtons() end
end

-- The line above the bars. Without text it's removed.
function Bars.SetNote(text, r, g, b)
	note:SetText(text or "")
	if text then note:SetTextColor(r, g, b) end
	if hasNote ~= (text ~= nil) then
		hasNote = text ~= nil
		Layout()
	end
end

function Bars.SetClosed(isClosed)
	closed = isClosed
	Layout()
end

-- id: unique key, starting it again replaces the bar. total: length of a full bar.
-- report: chat line for shift+click, %s = time left. Without it the bar can't be reported.
function Bars.Start(id, label, seconds, total, color, icon, report)
	if seconds <= 0 then return Bars.Stop(id) end
	local bar = active[id]
	if not bar then
		bar = table.remove(pool) or CreateBar()
		active[id] = bar
	end
	bar.id = id
	bar.report = report
	bar.endTime = GetTime() + seconds
	bar.total = math.max(total or seconds, seconds)
	bar.label:SetText(label)
	bar.icon:SetTexture(icon)
	bar:SetStatusBarColor(color[1], color[2], color[3])
	bar:SetValue(seconds / bar.total)
	bar.time:SetText(FormatTime(seconds))
	bar:Show()
	Layout()
end

function Bars.Stop(id)
	if not active[id] then return end
	Release(id)
	Layout()
end

-- Ends the match timers. Two bars look after themselves: a queue pop can be open while
-- a match ends, and the start countdown can arrive before the rest is set up.
function Bars.StopAll()
	Bars.SetNote(nil)
	for id in pairs(active) do
		if id ~= "queue" and id ~= "start" then Release(id) end
	end
	Layout()
end

function Bars.Get(id)
	return active[id]
end
