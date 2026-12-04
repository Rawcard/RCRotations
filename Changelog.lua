-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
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
	{
		version = "1.5.30",
		items = {
			"Feral finishers. The WoWSims cat rotation is made for long boss fights with the Predatory Discipline talent; without it, once Rip was up it never spent combo points and kept suggesting Claw at 5, and while levelling mobs die before you get to 5 anyway. Now it finishes at 3 combo points while levelling (5 at level 60): Rip if Rip isn't on the target, otherwise Ferocious Bite (from level 24 on Forever). On a mob under a third of its health it skips Rip and uses Ferocious Bite. If you don't have enough energy yet, the finisher shows as \"coming up\" so you pool for it. Choose your own number with /rcr cp 1-5 (/rcr cp auto for the default).",
			"Feral Charge: in Cat Form (once the fight is on) or Bear Form, when the target is out of melee range but in charge range, Feral Charge goes first. Warriors get Charge out of combat and Intercept in combat the same way. WoWSims fights start in melee, so its rotations never charge.",
			"WoW Forever's real cooldowns: ForeverData.lua lists every class ability's cooldown from Forever's own game files (via the WoWSims Forever repo). Forever hides cooldowns in combat; the addon now falls back to these, so abilities like Shifting Power (8 s), Feral Charge (15 s) and Premeditation (2 min) aren't suggested again right after you use them.",
			"New reference: docs/FOREVER_CLASS_DATA.md lists every class's abilities with the level each rank is trained on Forever, and every talent with the earliest level you can take it. Forever changed a lot from Classic (Faerie Fire at 18, Shred at 20, Ferocious Bite at 24...). The class checker now uses these levels. Rebuild with tools/forever_class_data.py.",
		},
	},
}
