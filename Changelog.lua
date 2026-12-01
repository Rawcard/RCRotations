-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.28",
		items = {
			"Feral Druid fixes (from a player's report): - Faerie Fire was suggested over and over. The addon looked for the debuff on you instead of on the target, so it always thought it had fallen off. It now looks on the target. - In Cat or Bear Form, Faerie Fire now means Faerie Fire (Feral). Caster spells are no longer suggested in a form; nor are cat or bear abilities in caster form. - With Faerie Fire switched off, only Attack was left. In combat WoW Forever hides your buffs, so the addon thought you weren't in Cat Form. Forms, stances and stealth are now read from the game's form and stealth state, not from buffs. - Stealth openers: with a hostile target, out of combat in Cat Form it suggests Prowl; while prowling, Ravage (or Pounce, Shred, Rake, Claw at lower levels). - The cat rotation is used whenever you're in Cat Form, the bear rotation in Bear Form. Below level 20 the built-in cat and bear lists are used instead of the caster starter. - Tank rotation out of Bear Form: it now asks for (Dire) Bear Form first.",
			"Rogue: Stealth out of combat with a hostile target, then Cheap Shot, Ambush or Garrote.",
			"WoW Forever in combat with no aura list at all: debuffs you just cast (Faerie Fire, Demoralizing Roar...) and buffs you just cast (Battle Shout, Lightning Shield...) still count as up, so they aren't suggested again every global cooldown.",
			"Checked every class and spec at levels 10, 20, 40 and 60 with a new test (tools/audit_classes.py).",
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
