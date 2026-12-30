-- Battleground detection, saved position, slash command.
local addonName, ns = ...

local DEFAULT_POSITION = { "TOP", 300, 150 }

local function RestorePosition()
	local pos = BGCDB.callouts or DEFAULT_POSITION
	ns.calloutWindow:ClearAllPoints()
	ns.calloutWindow:SetPoint(pos[1], UIParent, "CENTER", pos[2], pos[3])
end

-- Saved by the top edge, so it stays put when the window's height changes
function ns.SavePosition()
	local x = ns.calloutWindow:GetCenter()
	local cx, cy = UIParent:GetCenter()
	BGCDB.callouts = { "TOP", x - cx, ns.calloutWindow:GetTop() - cy }
	RestorePosition()
end

local function Print(text)
	print("|cff4db8ffBGC:|r " .. text)
end

local current = false  -- battleground instance ID, nil outside, false = check again
local wantShown        -- window state to apply once combat ends
local testing = false  -- instance ID of the battleground being previewed

local function ShowCallouts(shown)
	wantShown = nil
	if ns.Callouts.SetShown(shown) then
		if shown then ns.Callouts.Refresh() end
	else
		wantShown = shown
	end
end

local function Update()
	ns.UpdateMinimapIcon()
	local _, instanceType, _, _, _, _, _, instanceID = GetInstanceInfo()
	local inside = instanceType == "pvp" and instanceID or nil
	if inside == current then return end
	current = inside

	testing = false
	ns.Bars.SetClosed(false)
	ns.Timers.Leave()
	ns.Callouts.SetBattleground(inside and ns.Battlegrounds[inside])
	if inside then ns.Timers.Enter(inside) end
	ShowCallouts(inside ~= nil)
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:RegisterEvent("PLAYER_ENTERING_WORLD")
events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
events:RegisterEvent("PLAYER_REGEN_ENABLED")
events:SetScript("OnEvent", function(self, event, name)
	if event == "ADDON_LOADED" then
		if name ~= addonName then return end
		self:UnregisterEvent("ADDON_LOADED")
		BGCDB = BGCDB or {}
		RestorePosition()
		ns.PlaceMinimapButton()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if wantShown ~= nil then ShowCallouts(wantShown) end
	else
		-- A new loading screen can be a new match of the same battleground
		if event == "PLAYER_ENTERING_WORLD" then current = false end
		-- Map markers and scores need a moment after the loading screen
		C_Timer.After(1, Update)
	end
end)

---------------------------------------------------------------------------
-- Shared by the slash command and the minimap menu
---------------------------------------------------------------------------

local Actions = {}
ns.Actions = Actions

function Actions.IsShown() return ns.calloutWindow:IsShown() end
function Actions.IsTesting(instanceID) return testing == instanceID end

function Actions.ToggleWindow()
	if InCombatLockdown() then return Print("The window can't open or close in combat.") end
	local shown = not ns.calloutWindow:IsShown()
	-- Outside a match the only timer is a queue pop, and that always shows
	local hasMatch = current or testing
	ns.Bars.SetClosed(hasMatch and not shown)
	ShowCallouts(shown)
end

-- Test mode previews one battleground's buttons. Picking the one that's already
-- shown turns it off, picking another one switches over.
function Actions.ToggleTest(instanceID)
	if current then return Print("Test mode only works outside battlegrounds.") end
	if InCombatLockdown() then return Print("Test mode can't be changed in combat.") end
	local wasTesting = testing
	testing = testing ~= instanceID and instanceID
	ns.Bars.SetClosed(false)
	if testing then
		ns.Callouts.SetBattleground(ns.Battlegrounds[testing])
		ShowCallouts(true)
		if not wasTesting then
			ns.Timers.Test()
			Print("Drag the window where you want it, then turn test mode off again.")
		end
	else
		ns.Bars.StopAll()
		ns.Callouts.SetBattleground(nil)
		ShowCallouts(false)
	end
end

function Actions.ResetPosition()
	if InCombatLockdown() then return Print("The window can't move in combat.") end
	BGCDB.callouts = nil
	RestorePosition()
end

SLASH_BGC1 = "/bgc"
SlashCmdList.BGC = function(input)
	local command, option = input:lower():match("^%s*(%S*)%s*(%S*)")
	if command == "" then
		Actions.ToggleWindow()
	elseif command == "test" then
		-- Plain "/bgc test" also ends whichever test is running
		Actions.ToggleTest(option == "wsg" and 489 or testing or 529)
	elseif command == "reset" then
		Actions.ResetPosition()
	else
		Print("/bgc - show or hide the window")
		Print("/bgc test - preview the window with sample timers")
		Print("/bgc test wsg - the same, with the Warsong Gulch buttons")
		Print("/bgc reset - put the window back")
	end
end
