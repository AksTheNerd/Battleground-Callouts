-- Capture, flag and win timers for Alterac Valley, Arathi Basin and Darkspear Islands.
local _, ns = ...
local C, Bars = ns.Config, ns.Bars

local Timers = {}
ns.Timers = Timers

local SIDES = {
	Alliance = { color = C.allianceColor, icon = ns.Icons.Alliance, row = "leftIcons" },
	Horde    = { color = C.hordeColor,    icon = ns.Icons.Horde,    row = "rightIcons" },
}

-- capture    = seconds from assault to capture
-- pointRates = points per second with 0, 1, 2, ... bases
local RULES = {
	[30]   = { capture = 301 },
	[529]  = { capture = 61, pointRates = { 0, 10/12, 10/9, 10/6, 10/3, 30 } },
	[2997] = { capture = 60, pointRates = { 0, 1, 1.5, 2, 25 }, islands = true },
}

local SCORE_WIDGET   = 7467 -- score bar: left Alliance, right Horde
local ISLANDS_WIDGET = 7860 -- Darkspear Islands: one row of base icons + flag per faction

local FLAG_AFTER_CAPTURE = 24
local FLAG_AFTER_DROP    = 12
local SAME_MOMENT        = 2
local BIGGEST_TICK       = 50 -- a larger score jump on the islands means a flag capture

local rules, bg                -- set while inside a supported battleground
local bases                    -- [faction] = bases owned
local objectives               -- [name] = marker texture last seen
local quietUntil               -- markers can still be loading in right after we enter
local board, scores, flag      -- Darkspear Islands: last scoreboard, last scores, flag events

-- Leaves the time's %s in place
local function CaptureReport(name, faction)
	return C.reports.capture:format(name, faction, "%s")
end

local function ResetState()
	bases, objectives, scores = {}, {}, {}
	board = { assaults = {} }
	flag = { scoredAt = {} }
end

---------------------------------------------------------------------------
-- Win timer
---------------------------------------------------------------------------

local function SecondsToWin(score, max, owned)
	local rate = rules.pointRates[owned + 1] or 0
	if rate <= 0 then return math.huge end
	return (max - score) / rate
end

-- The fewest bases that win the race from the current score, if the other team
-- holds all the rest until the end. Flag captures still to come aren't included.
local function UpdateBasesNeeded(allyScore, hordeScore, max)
	local faction = GetPlayerFactionGroup()
	local ours, theirs = allyScore, hordeScore
	if faction == "Horde" then ours, theirs = hordeScore, allyScore end

	local total = #rules.pointRates - 1
	for need = 1, total do
		if SecondsToWin(ours, max, need) < SecondsToWin(theirs, max, total - need) then
			local have = bases[faction] or 0
			local text = ("Bases needed to win: %d (have %d)"):format(need, have)
			if have >= need then
				Bars.SetNote(text, 0.3, 1, 0.3)
			else
				Bars.SetNote(text, 1, 0.3, 0.3)
			end
			return
		end
	end
end

local function UpdateWin()
	if not (rules and rules.pointRates and bases.Alliance and bases.Horde) then return end
	local info = C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo(SCORE_WIDGET)
	if not info or ns.IsSecret(info.leftBarValue) then return end

	local max = info.leftBarMax
	if info.leftBarValue >= max or info.rightBarValue >= max then return Bars.StopAll() end -- match over
	UpdateBasesNeeded(info.leftBarValue, info.rightBarValue, max)
	local ally = SecondsToWin(info.leftBarValue, max, bases.Alliance)
	local horde = SecondsToWin(info.rightBarValue, max, bases.Horde)
	if ally == horde then
		Bars.Stop("win")
		return
	end

	local winner = ally < horde and "Alliance" or "Horde"
	local seconds = math.min(ally, horde)
	-- Score arrives in ticks; ignore small corrections so the bar doesn't jitter
	local bar = Bars.Get("win")
	if bar and bar.winner == winner and math.abs(bar.endTime - GetTime() - seconds) < 2.5 then return end

	local played = (GetBattlefieldInstanceRunTime() or 0) / 1000
	Bars.Start("win", winner .. " wins", seconds, played + seconds, SIDES[winner].color, SIDES[winner].icon,
		C.reports.win:format(winner, "%s"))
	Bars.Get("win").winner = winner
end

---------------------------------------------------------------------------
-- Alterac Valley and Arathi Basin: read the objective markers on the map
---------------------------------------------------------------------------

-- [marker texture] = { faction, contested }
local MARKERS = {
	-- Graveyards
	[4]  = { "Alliance", true }, [15] = { "Alliance" }, [14] = { "Horde", true }, [13] = { "Horde" },
	-- Towers and bunkers
	[9]  = { "Alliance", true }, [11] = { "Alliance" }, [12] = { "Horde", true }, [10] = { "Horde" },
}
-- Mine, Lumber Mill, Blacksmith, Farm, Stables: four consecutive textures each
for _, first in ipairs({ 17, 22, 27, 32, 37 }) do
	MARKERS[first]     = { "Alliance", true }
	MARKERS[first + 1] = { "Alliance" }
	MARKERS[first + 2] = { "Horde", true }
	MARKERS[first + 3] = { "Horde" }
end

-- The game may know the exact time left. Use it only when it looks sane.
local function ExactTimeLeft(poiID)
	local left = C_AreaPoiInfo.GetAreaPOISecondsLeft(poiID)
	if left and not ns.IsSecret(left) and left > 0 and left <= rules.capture + 5 then return left end
end

-- Right after entering, just remember what's there. An assault that was already running
-- when we arrived started at an unknown time, so it only gets a bar if the game tells us
-- the time left.
local function ScanObjectives()
	local quiet = GetTime() < quietUntil
	local ally, horde = 0, 0
	for _, poiID in ipairs(C_AreaPoiInfo.GetAreaPOIForMap(bg.map)) do
		local poi = C_AreaPoiInfo.GetAreaPOIInfo(bg.map, poiID)
		local name, texture = poi and poi.name, poi and poi.textureIndex
		if name and texture and not ns.IsSecret(name) and not ns.IsSecret(texture) then
			local marker = MARKERS[texture]
			if marker and not marker[2] then
				if marker[1] == "Alliance" then ally = ally + 1 else horde = horde + 1 end
			end
			if objectives[name] ~= texture then
				objectives[name] = texture
				local id = "cap:" .. name
				Bars.Stop(id)
				if marker and marker[2] then
					local side = SIDES[marker[1]]
					local seconds = ExactTimeLeft(poiID) or (not quiet and rules.capture)
					if seconds then
						Bars.Start(id, name, seconds, rules.capture, side.color, side.icon, CaptureReport(name, marker[1]))
					end
				end
			end
		end
	end
	bases.Alliance, bases.Horde = ally, horde
end

---------------------------------------------------------------------------
-- Darkspear Islands: read the scoreboard icons at the top of the screen
---------------------------------------------------------------------------

-- Tooltips read "Alliance has captured Ruins"; pick the base name out of it
local function BaseName(tooltip)
	for _, name in ipairs(ns.GetPlaces(bg)) do
		if tooltip:find(name, 1, true) then return name end
	end
	return tooltip
end

-- What the scoreboard says right now, or nil if it can't be read:
--   assaults = [base] = faction assaulting it, owned = [faction] = bases, carrier = faction or nil
local function ReadIslands()
	local info = C_UIWidgetManager.GetDoubleStateIconRowVisualizationInfo(ISLANDS_WIDGET)
	if not info then return end
	local result = { assaults = {}, owned = { Alliance = 0, Horde = 0 } }
	for faction, side in pairs(SIDES) do
		for _, icon in ipairs(info[side.row]) do
			local state, tooltip = icon.iconState, icon.state2Tooltip
			if ns.IsSecret(state) or ns.IsSecret(tooltip) then return end
			if tooltip == "" then -- only the flag has none
				if state == 1 then result.carrier = faction end
			elseif state == 1 then
				result.assaults[BaseName(tooltip)] = faction
			elseif state == 2 then
				result.owned[faction] = result.owned[faction] + 1
			end
		end
	end
	return result
end

local function StartFlagBar(scorer)
	local side = SIDES[scorer]
	local total = side and FLAG_AFTER_CAPTURE or FLAG_AFTER_DROP
	Bars.Start("flag", "Flag respawn", flag.lostAt + total - GetTime(), total,
		side and side.color or C.neutralColor, side and side.icon or ns.Icons.Neutral, C.reports.flag)
end

-- A lost flag was captured if its carrier's team scored big around the same moment.
-- Either news can come first, so both ends check.
local function OnFlagLost(faction)
	flag.lostAt, flag.lostBy = GetTime(), faction
	local scoredAt = flag.scoredAt[faction]
	StartFlagBar(scoredAt and flag.lostAt - scoredAt <= SAME_MOMENT and faction)
end

local function OnBigScore(faction)
	flag.scoredAt[faction] = GetTime()
	if flag.lostBy == faction and GetTime() - flag.lostAt <= SAME_MOMENT then StartFlagBar(faction) end
end

local function UpdateIslands()
	local new = ReadIslands()
	if not new then return end
	local old = board
	board, bases = new, new.owned

	for name, faction in pairs(new.assaults) do
		if old.assaults[name] ~= faction then
			Bars.Start("cap:" .. name, name, rules.capture, rules.capture,
				SIDES[faction].color, SIDES[faction].icon, CaptureReport(name, faction))
		end
	end
	for name in pairs(old.assaults) do
		if not new.assaults[name] then Bars.Stop("cap:" .. name) end
	end

	if new.carrier then
		flag.lostBy = nil
		Bars.Stop("flag")
	elseif old.carrier then
		OnFlagLost(old.carrier)
	end
end

local function UpdateIslandScore()
	local info = C_UIWidgetManager.GetDoubleStatusBarWidgetVisualizationInfo(SCORE_WIDGET)
	if not info or ns.IsSecret(info.leftBarValue) then return end
	local old = scores
	scores = { Alliance = info.leftBarValue, Horde = info.rightBarValue }
	for faction, score in pairs(scores) do
		if old[faction] and score - old[faction] > BIGGEST_TICK then OnBigScore(faction) end
	end
end

---------------------------------------------------------------------------
-- Match start, in every battleground
---------------------------------------------------------------------------

local PVP_START = Enum.StartTimerType.PvPBeginTimer

local startEvents = CreateFrame("Frame")
startEvents:RegisterEvent("START_TIMER")
startEvents:RegisterEvent("STOP_TIMER_OF_TYPE")
startEvents:RegisterEvent("PLAYER_ENTERING_WORLD")
startEvents:SetScript("OnEvent", function(_, event, timerType, left, total)
	if event == "PLAYER_ENTERING_WORLD" then
		Bars.Stop("start")
	elseif timerType == PVP_START then
		local _, instanceType = IsInInstance()
		if event == "START_TIMER" and instanceType == "pvp" then
			Bars.Start("start", "Battle starts", left, total, C.neutralColor, ns.Icons.Neutral, C.reports.start)
		else
			Bars.Stop("start")
		end
	end
end)

---------------------------------------------------------------------------
-- Called from Core.lua
---------------------------------------------------------------------------

local events = CreateFrame("Frame")
events:SetScript("OnEvent", function(_, event, widget)
	if not rules then return end
	if event == "AREA_POIS_UPDATED" then
		ScanObjectives()
		UpdateWin()
	elseif event == "UPDATE_UI_WIDGET" and widget then
		if rules.islands and widget.widgetID == ISLANDS_WIDGET then
			UpdateIslands()
			UpdateWin()
		elseif widget.widgetID == SCORE_WIDGET then
			if rules.islands then UpdateIslandScore() else ScanObjectives() end
			UpdateWin()
		end
	end
end)

-- Core calls Leave before every Enter
function Timers.Enter(instanceID)
	if not RULES[instanceID] then return end
	rules, bg = RULES[instanceID], ns.Battlegrounds[instanceID]

	if rules.islands then
		-- No bars for what's already going on: we can't know when it started
		board = ReadIslands() or board
		bases = board.owned or bases
		UpdateIslandScore()
	else
		quietUntil = GetTime() + 3
		ScanObjectives()
		events:RegisterEvent("AREA_POIS_UPDATED")
	end
	events:RegisterEvent("UPDATE_UI_WIDGET")
	UpdateWin()
end

function Timers.Leave()
	events:UnregisterAllEvents()
	rules, bg = nil, nil
	ResetState()
	Bars.StopAll()
end

function Timers.Test()
	Bars.SetNote("Bases needed to win: 3 (have 2)", 1, 0.3, 0.3)
	local a, h = SIDES.Alliance, SIDES.Horde
	Bars.Start("test1", "Flag respawn", 24, 24, a.color, a.icon, C.reports.flag)
	Bars.Start("test2", "Blacksmith", 45, 60, h.color, h.icon, CaptureReport("Blacksmith", "Horde"))
	Bars.Start("test3", "Stables", 60, 60, a.color, a.icon, CaptureReport("Stables", "Alliance"))
	Bars.Start("test4", "Enter: Arathi Basin", 80, 80, C.neutralColor, ns.Icons.Neutral)
	Bars.Start("test5", "Battle starts", 110, 120, C.neutralColor, ns.Icons.Neutral, C.reports.start)
	Bars.Start("test6", "Horde wins", 500, 900, h.color, h.icon, C.reports.win:format("Horde", "%s"))
end
