-- Messages, buttons, sizes and colors. /reload after editing.
local _, ns = ...

ns.Config = {
	-- Number buttons. First %s = the number, second %s = the location.
	incoming = "%s Incoming to %s",
	numbers  = { "1", "2", "3", "4", "5", "5+" },

	-- Buttons below the numbers. %s = the location. Leave %s out for a message
	-- without a location. Add a line to get another button.
	-- pick = what a right click sends instead, if it differs from text.
	sections = {
		{
			title = "Status Callouts", columns = 3,
			buttons = {
				{ label = "Send More", text = "Send more to %s" },
				{ label = "Safe",      text = "%s is Safe" },
				{ label = "On my way", text = "On my way", pick = "On my way to %s" },
			},
		},
	},

	-- Shift+click on a timer bar. The last %s is always the time left.
	reports = {
		capture = "%s: %s captures in %s", -- base, faction, time
		start   = "Battle starts in %s",
		flag    = "Flag respawns in %s",
		win     = "%s wins in %s",         -- faction, time
	},

	windowWidth  = 240,
	buttonHeight = 24,
	barHeight    = 20,

	allianceColor = { 0.10, 0.40, 0.95 },
	hordeColor    = { 0.85, 0.12, 0.12 },
	neutralColor  = { 0.80, 0.65, 0.10 },
}

-- Battlegrounds by instance ID.
--   map      = map whose objective markers name the locations
--   pois     = use only these markers instead of all on the map
--   places   = used when the map has no markers to read (yet)
--   extra    = always offered in the right-click list, after the others
--   sections = buttons to show here instead of the usual ones below the numbers
ns.Battlegrounds = {
	[30] = { -- Alterac Valley
		map = 1459,
		places = {
			"Stormpike Aid Station", "Dun Baldar North Bunker", "Dun Baldar South Bunker",
			"Stormpike Graveyard", "Icewing Bunker", "Stonehearth Graveyard",
			"Stonehearth Bunker", "Snowfall Graveyard", "Iceblood Tower",
			"Iceblood Graveyard", "Tower Point", "Frostwolf Graveyard",
			"East Frostwolf Tower", "West Frostwolf Tower", "Frostwolf Relief Hut",
		},
	},
	[529] = { -- Arathi Basin
		map = 1461,
		places = { "Stables", "Blacksmith", "Farm", "Gold Mine", "Lumber Mill" },
	},
	[2997] = { -- Darkspear Islands
		map = 2524,
		pois = { 8768, 8771, 8772, 8773 },
		places = { "Camp", "Ruins", "Abandoned Tower", "Shipwreck Cove" },
		extra = { "Middle Flag" },
	},
	[489] = { -- Warsong Gulch, callouts only
		places = { "Alliance Flag Room", "Horde Flag Room", "Midfield" },
		sections = {
			{
				title = "EFC", columns = 3,
				buttons = {
					{ label = "Ramp",   text = "EFC Ramp" },
					{ label = "Tunnel", text = "EFC Tunnel" },
					{ label = "Roof",   text = "EFC Roof" },
				},
			},
			{
				title = "Assist FC", columns = 3,
				buttons = {
					{ label = "Ramp",   text = "Assist FC Ramp" },
					{ label = "Tunnel", text = "Assist FC Tunnel" },
					{ label = "Roof",   text = "Assist FC Roof" },
				},
			},
		},
	},
}

-- Faction banners and a neutral flag
ns.Icons = { Alliance = 132486, Horde = 132485, Neutral = 132483 }

-- The game can hide some values from addons during a match; those can't be compared or used
function ns.IsSecret(value)
	return issecretvalue ~= nil and issecretvalue(value)
end

-- The battleground's locations, named by the map's own markers where possible
function ns.GetPlaces(bg)
	local names = {}
	if bg.map then
		for _, id in ipairs(bg.pois or C_AreaPoiInfo.GetAreaPOIForMap(bg.map)) do
			local marker = C_AreaPoiInfo.GetAreaPOIInfo(bg.map, id)
			local name = marker and marker.name
			if name and not ns.IsSecret(name) and name ~= "" then table.insert(names, name) end
		end
	end
	return #names > 0 and names or bg.places
end
