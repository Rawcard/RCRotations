-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.28",
		items = {
			"Name-only enemy plates: the game only makes nameplates within 60 yards on Forever, but the name it writes over a unit's head (the one you see on your party from across the map, with its raid symbol) reaches much further. With name-only plates on, enemy overhead names are now turned on too, so enemies show by name from far away and switch to the name-only plate up close. Your own settings come back when you turn name-only plates off. `/rcr farnames` turns this part off.",
		},
	},
	{
		version = "1.5.27",
		items = {
			"Seal twist tracker: it now tracks the echoes of whatever seal you have up, not just Command and Righteousness. Seal of Wisdom, Light, Justice (and Fury) show their stored echoes out of 3 in their own color, with SWAP once all 3 are stored (a hit with any other seal spends them, each with that seal's chance to go off: a burst of mana from Wisdom, healing from Light). Seal of the Crusader stores no echoes, so the tracker says so.",
		},
	},
	{
		version = "1.5.26",
		items = {
			"WoW Forever: a buff reminder (and its bar flash) now goes away as soon as you cast that buff in combat. The game hides the spell from addons in combat; the addon now reads it from the cast itself, and any rank of the spell counts.",
			"Tracking reminders and their bar flash stay off in combat however the game reports it.",
			"Paladin damage: the built-in lists no longer suggest Seal of Fury (the tank seal); it's Command, then Righteousness. Protection still uses Fury.",
			"Seal Twist: with no seal up, the addon now asks for Seal of Command (or Righteousness), not Seal of Fury. The WoWSims twist rotation lists Fury for a rare swap and the addon was opening on it.",
			"Paladin damage rotations never suggest Seal of Fury at all now (Protection still does). `/rcr why` marks its line \"OFF (tank seal)\".",
			"Seal of Fury could still come back after a fresh login (not after a /reload): right after login the game can give no name for it, and the addon then didn't recognise it as a seal. It's now recognised by its spell ID as well, so it stays off.",
			"Questie tooltips: when WoW Forever hides a mob from Questie (in combat, in dungeons, mobs you've tagged), the quest lines (mobs to kill, items they drop) were missing. The addon now asks Questie for them by the mob's name and adds them. `/rcr questie` turns this off.",
		},
	},
}
