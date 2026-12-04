-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.33",
		items = {
			"Latest WoWSims Forever rotations. WoWSims moved the Balance, Shadow and Elemental rotations to a new place; RCRotations now reads them there (same names, so your choices stay). Their new Feral Cat and Feral Bear rotations skip Rip and Rake on mechanical and elemental mobs, which bleeds don't hurt.",
			"WoWSims dropped its Smite rotation: Smite (levelling) now has its own list (Holy Fire, Shadow Word: Pain, Penance, Mind Blast, Smite).",
		},
	},
	{
		version = "1.5.32",
		items = {
			"Levelling rotations. Levels 1-9: every class uses its Starter. From level 10 (your first talent point), Auto picks a levelling rotation for the tree you put the most points in: Arms, Fury, Protection; Retribution, Protection, plus Seal Twist once you have Unsealed Wrath and Shockadin once you have Holy Shock; Feral Cat and Feral Bear (by your form) and Balance; and so on for every class. They start from the WoWSims rotations, minus what only pays off in long raid fights (Sunder Armor x5, Expose Armor, Recklessness, Bane of Doom, Mana Tide, Faerie Fire in cat...), so mobs die faster. Warlocks Life Tap when low on mana, not at level-60 mana numbers.",
			"Enhancement Shamans aren't told to hard-cast Lightning Bolt between melee abilities any more. It's only suggested at 5 Maelstrom Weapon stacks (instant), as in the WoWSims rotation; the gaps are your weapon swings.",
			"Level 60: a window congratulates you and lists the end-game (WoWSims) rotations to pick from. Auto moves to the end-game rotation for your talents on its own too.",
			"/rcr apl now groups the rotations: Levelling (levels 1-59), End game (level 60), and your own.",
			"Lightning Shield (and other long buffs) suggested again too soon. WoW Forever hides your buffs in combat, so the addon remembers buffs you cast, but it only remembered most of them for 30 seconds. Cast Lightning Shield before a pull, take the first hit half a minute later, and it was suggested again with 2 charges left. Buffs now count as up for their real duration from Forever's own game data (Lightning Shield and Inner Fire 10 min, Battle Shout 3 min, Mark of the Wild 1 hour...). Once the buff is really gone and the game shows your buffs again (out of combat), it's suggested again.",
			"Nameplates on your other characters: \"hide enemy nameplates\" (names only), click-through and the plate level are now one setting for your whole account. Turned on on one character, they were off on the next one, so plates there only showed up close and the range looked wrong.",
			"Debuffs you cast on the target now count as up for their real length from Forever's game data while the game hides them in combat. Hunter's Mark was asked for again after 18 seconds (it lasts 2 minutes), Rend after 9 (it lasts 21).",
			"Stacking debuffs are counted from your casts in combat: Sunder Armor stops at 5, Scorch stops once Fire Vulnerability has 5 stacks, Lacerate at 5. Before, they were suggested forever.",
			"Totems: Searing, Magma, Strength of Earth, Windfury, Mana Spring and the rest count as down for their real duration after you drop one. Shamans were asked for the same totem every GCD.",
			"Warriors were told to press Battle Stance while already in it. Fixed.",
			"Gnome Eureka! has its 2 minute cooldown, so it isn't suggested every GCD any more.",
			"Levelling into a rotation made for later levels: when its main spells aren't learned yet, casters get their basic nuke (Frostbolt/Fireball, Shadow Bolt, Smite, Lightning Bolt, Wrath) instead of a blank icon or endless Life Tap. Mage Frostfire before level 40 and Warlock Affliction/Destruction before their level 40 talents showed this.",
		},
	},
	{
		version = "1.5.31",
		items = {
			"Combo point finishers in Options > Rotation (Rogues and Druids only): pick a finisher from the dropdown (Rip, Ferocious Bite; Eviscerate, Slice and Dice, Rupture, Kidney Shot, Expose Armor) and slide how many combo points it's suggested at. Below that number it isn't suggested and you keep building; at it, it takes the place of Claw or Sinister Strike. Slide to 0 for Auto (a cat's 3 while levelling / 5 at 60, a Rogue's as the rotation says). Saved per character.",
		},
	},
}
