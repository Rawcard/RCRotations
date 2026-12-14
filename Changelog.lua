-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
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
	{
		version = "1.5.40",
		items = {
			"Fixed \"script ran too long\" (Glow.lua) for good: every time your bars changed, the addon looked through every frame in the UI for other addons' buttons, in one go (ElvUI makes thousands). A bar change now only rescans the buttons it knows, and the full search goes 2 ms at a time over several frames.",
			"Fixed: a Paladin aura you'd switched on (Concentration Aura, say) was reminded about 5 minutes after you cast it when the game was hiding your buffs, then all through your next fight. Auras, hunter aspects and Trueshot Aura stay on until you change them, so they never \"run out\" (dying still clears them).",
			"In combat, a buff reminder kept from before the fight goes away once that buff is covered.",
			"The seal twist role (and other damage roles) suggests a damage aura (Retribution, Sanctity), not Concentration Aura.",
		},
	},
}
