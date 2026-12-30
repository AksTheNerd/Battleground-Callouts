-- Battleground queue pop: counts down how long you have left to enter.
local _, ns = ...
local C, Bars = ns.Config, ns.Bars

local popped, total -- queue index of the current pop, and the seconds it had when first seen

local function FindPop()
	for index = 1, GetMaxBattlefieldID() do
		local status, name = GetBattlefieldStatus(index)
		if status == "confirm" then return index, name end
	end
end

local function Update(isRetry)
	local index, name = FindPop()
	if index ~= popped then popped, total = index, nil end
	if not index then return Bars.Stop("queue") end

	local left = GetBattlefieldPortExpiration(index)
	if left and left > 0 then
		total = total or left
		Bars.Start("queue", "Enter: " .. (name or "Battleground"), left, total, C.neutralColor, ns.Icons.Neutral)
	elseif not isRetry then
		-- The time can arrive a moment after the pop itself
		C_Timer.After(0.5, function() Update(true) end)
	end
end

local events = CreateFrame("Frame")
events:RegisterEvent("UPDATE_BATTLEFIELD_STATUS")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:SetScript("OnEvent", function() Update() end)
