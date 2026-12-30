-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.47",
		items = {
			"If a rotation you picked no longer exists (WoWSims removed the warlock SM / Ruin rotation), Auto takes over and picks for your level and talents. It used to fall back to the level 1-9 starter rotation.",
			"Hunter: the WoWSims weave rotation's new \"weave window\" check counts as always open, so that line is no longer skipped.",
			"Rotations from WoWSims Forever as of 30 December 2026.",
		},
	},
	{
		version = "1.5.46",
		items = {
			"If one rotation step hits an error, only that step is skipped; the rest of the suggestions keep coming (one bad step used to blank the whole HUD).",
			"New /rcr debug (shows each step: enabled, on your bars, known, ready) and /rcr twist debug.",
			"Inside dungeons, raids and battlegrounds, partly hidden buffs count as \"can't tell\", so a buff you have isn't reminded. Reminders from the last zone are dropped on a loading screen.",
			"Find Minerals / Herbs / Treasure reminders are off inside instances.",
			"Buffs of another rank (or cast by someone else) count as yours.",
			"Paladin built-in lists: Holy Wrath with 4+ undead or demons within 20 yards, Exorcism when undead are close and the target's type is hidden; Seal of Command and Righteousness before Crusader; no more Sanctity Aura reminders for damage specs.",
			"With no target, attack steps still show as a preview.",
			"The seal twist tracker now shows up right after a /reload.",
		},
	},
	{
		version = "1.5.44",
		items = {
			"Mount Hyjal and Winterspring: enemy plates kept slipping back to 30 yards although the setting read 60 (typing 60 in again fixed it). Out of combat, RCRotations now sets the distance again every 10 seconds (59, then 60), so they come back by themselves. Enemy plates stay on, so nothing flickers. /rcr platedist shows how often it did that.",
			"/rcr platereach: counts enemy plates with the distance set to 30, 40, 50 and 60 yards, to show how far the game really hands them out (the yards readout can't measure past 35 on WoW Forever, so a far mob shows 35-60).",
		},
	},
}
