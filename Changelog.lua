-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.44",
		items = {
			"Mount Hyjal and Winterspring: enemy plates kept slipping back to 30 yards although the setting read 60 (typing 60 in again fixed it). Out of combat, RCRotations now sets the distance again every 10 seconds (59, then 60), so they come back by themselves. Enemy plates stay on, so nothing flickers. /rcr platedist shows how often it did that.",
			"/rcr platereach: counts enemy plates with the distance set to 30, 40, 50 and 60 yards, to show how far the game really hands them out (the yards readout can't measure past 35 on WoW Forever, so a far mob shows 35-60).",
		},
	},
	{
		version = "1.5.43",
		items = {
			"Battlegrounds: Lightning Shield (and other buffs you cast on yourself) is no longer reminded nonstop. WoW Forever can give addons an empty buff list in a battleground even out of combat; that now counts as hidden, and the buffs you cast are trusted instead.",
		},
	},
	{
		version = "1.5.41",
		items = {
			"Shaman: Fire Nova is only suggested with a fire totem down (it sets your fire totem off, so without one it can't be cast). The levelling rotations now drop a Searing Totem when no fire totem is down, so Fire Nova has something to set off.",
			"Name-only plates: when the game takes a plate away (a mob died, the plate is reused for a herb), the enemy name and the yards readout go with it at once. They stayed at full brightness while the plate faded and shrank, and the yards could flash over a herb.",
			"A dead mob's name turns grey instead of staying red, and it shows no yards.",
			"Enemy names from 60 yards again: when another addon (ElvUI's nameplate distance, say) sets the nameplate distance back to 20, RCRotations puts it back to 60 (out of combat). And a few seconds after you log in it sets it again even if it already reads 60: the game could keep the value from the loading screen without using it (plates came in at 20 yards).",
			"Now and then WoW Forever stopped handing out enemy plates past 10-20 yards although the setting read 60. RCRotations now notices: an enemy you target or hover, alive, within ~30 yards and without a plate restarts the plates (distance set again, enemy plates off and on). Out of combat, at most once every 30 seconds.",
			"/rcr platedist: the nameplate settings and every plate the game has handed out, with how far each one is and whether its name and yards show.",
		},
	},
}
