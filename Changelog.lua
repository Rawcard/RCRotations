-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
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
	{
		version = "1.5.29",
		items = {
			"New characters start on Auto. A new character used to copy everything from your other characters, including their rotation choices and role, so a new Warrior could start on another Warrior's rotation. It still copies your settings (size, position, options), but the rotation is left on Auto: the starter rotation below level 20, then the one closest to its talents. It stays on Auto until you pick a rotation for it (/rcr apl).",
			"Feral (Cat Form) only showed Rip and the racial, never Claw or Shred. WoW Forever hides your energy in combat, and the addon kept using the last value it saw (often low), so every \"enough energy for Claw\" check failed. Energy is now worked out in combat instead: it fills at 10 a second and goes down by what you cast. Combo points work the same way if the game hides them.",
			"Faerie Fire in Cat and Bear Form: on WoW Forever the normal Faerie Fire (trained at 18) works in forms, and there's no separate Faerie Fire (Feral). 1.5.28 wrongly swapped it for Faerie Fire (Feral) in a form, so it only showed in caster form. It shows in Cat and Bear Form again.",
			"Waiting for energy now shows the ability you'll press next (Claw) instead of a racial on a 3-minute cooldown.",
			"Racials (Blood Fury, Berserking, War Stomp, Elune's Light) had no cooldown known while Forever hides cooldowns in combat, so one used racial looked ready again. Their cooldowns are now built in.",
		},
	},
}
