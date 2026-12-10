-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.40",
		items = {
			"Fixed \"script ran too long\" (Glow.lua) for good: every time your bars changed, the addon looked through every frame in the UI for other addons' buttons, in one go (ElvUI makes thousands). A bar change now only rescans the buttons it knows, and the full search goes 2 ms at a time over several frames.",
			"Fixed: a Paladin aura you'd switched on (Concentration Aura, say) was reminded about 5 minutes after you cast it when the game was hiding your buffs, then all through your next fight. Auras, hunter aspects and Trueshot Aura stay on until you change them, so they never \"run out\" (dying still clears them).",
			"In combat, a buff reminder kept from before the fight goes away once that buff is covered.",
			"The seal twist role (and other damage roles) suggests a damage aura (Retribution, Sanctity), not Concentration Aura.",
		},
	},
	{
		version = "1.5.39",
		items = {
			"Fixed \"script ran too long\" (Glow.lua) with macros on your bars: the spells a macro names are looked up once and remembered, instead of on every bar scan. Looking spells up by name can be slow on WoW Forever, and Class Macros put a lot of them on bars.",
		},
	},
	{
		version = "1.5.38",
		items = {
			"Paladin: Retribution Aura (or any aura) no longer comes back as \"missing\" in combat. WoW Forever shows some of your buffs in combat and hides others; one hidden buff now means the reminders wait instead of trusting the visible ones.",
			"Paladin with no enemy targeted: the icon shows what you'll press first (Judgement with a seal up, the seal without one) instead of going blank.",
			"Fixed: in combat, none of your casts were being noted since 1.5.36 (a check of who a buff went to tripped over the target name WoW Forever hides). So Judgement always looked ready and the seal twist never swapped to Righteousness, Retribution Aura and other buffs came back as missing, and cooldowns weren't counted. Each thing the addon notes about a cast now also runs on its own, so one error can't stop the rest again (/rcr casts shows any that happen).",
			"/rcr why on a seal twist rotation shows what the swap to Righteousness waits on: Command echoes, when Judgement is back, your next swing and the GCD. /rcr casts lists your last casts as the game reported them.",
		},
	},
}
