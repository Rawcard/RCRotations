-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.38",
		items = {
			"Paladin: Retribution Aura (or any aura) no longer comes back as \"missing\" in combat. WoW Forever shows some of your buffs in combat and hides others; one hidden buff now means the reminders wait instead of trusting the visible ones.",
			"Paladin with no enemy targeted: the icon shows what you'll press first (Judgement with a seal up, the seal without one) instead of going blank.",
			"Fixed: in combat, none of your casts were being noted since 1.5.36 (a check of who a buff went to tripped over the target name WoW Forever hides). So Judgement always looked ready and the seal twist never swapped to Righteousness, Retribution Aura and other buffs came back as missing, and cooldowns weren't counted. Each thing the addon notes about a cast now also runs on its own, so one error can't stop the rest again (/rcr casts shows any that happen).",
			"/rcr why on a seal twist rotation shows what the swap to Righteousness waits on: Command echoes, when Judgement is back, your next swing and the GCD. /rcr casts lists your last casts as the game reported them.",
		},
	},
	{
		version = "1.5.37",
		items = {
			"Class Macros (new, in the options menu): a list of the classes, and for each class its popular macros, made with one click. Spells have no rank, so the macros keep up as you train. Damage macros target the nearest enemy when you don't have one, start your attack and cast (#showtooltip, /startattack, /cast Lightning Bolt...). Others: mouseover heals and buffs, stance-aware Charge / Taunt / Overpower, stealth openers, pet macros, interrupts that stop your cast. Focus macros for crowd control and interrupts (Focus Sheep, Focus Blind, Focus Fear, Focus Shackle, Focus Hibernate, Focus Kick, Focus Counter...): Alt-click sets your focus, a normal click casts on your focus, or on your target if you have no focus. Plus a Set Focus macro for every class. Make puts the macro in your macro list and opens the game's macro window on it so you can see what it's made of; or drag it straight from the list onto a bar; hover one to read it. Class Macros sits above Info in the options menu. All 730 macros from classicwowforever.com/macros (CC BY 4.0, credited in the window and each macro's tooltip) are in too, split the way the site splits them: each class window has a button per section - RCRotations picks, Class-wide, each spec (Balance, Feral, Restoration...) and the PvP sections. Their Shift buttons use Alt or Ctrl here (Forever's Focus Cast Key is Shift); the few that use Shift, Ctrl and Alt all at once say so. Long lists scroll with the mouse wheel, and Make all makes the section you're looking at.",
			"December hotfixes: Volley's new 30 sec cooldown and Lightning Mastery's 2 min cooldown (was 3) are in the addon's cooldown list for when Forever hides cooldowns in combat. That list now prefers Forever's own numbers over older Classic ones (Stormstrike 8 sec, not 20; Multi-Shot 6 sec; Shield Wall and Retaliation 15 min...).",
			"Hunter: Strider Kick shares a cooldown with Aimed Shot and Multi-Shot (WoW Forever hotfix, December 4). Strider Kick puts them on 8 seconds, and either of them puts Strider Kick on 6. In combat, where Forever hides cooldowns, Aimed Shot or Multi-Shot was suggested right after a Strider Kick.",
		},
	},
	{
		version = "1.5.36",
		items = {
			"Buff reminders in battlegrounds (Alterac Valley): the game hides your buffs there even out of combat, and the reminders froze. Now a buff you cast yourself comes due again when it runs out or when you die, so Kings / Might (and the rest) are asked for again.",
			"Buff reminders elsewhere: - one buff the game always hides no longer freezes every reminder; the buffs the game does show are still checked. - a blessing (or Fortitude, Mark of the Wild...) cast on a groupmate no longer counts as your own. Only a buff you cast on yourself clears your reminder.",
			"Seal twist tracker follows the rotation: SWAP (green) when the main icon shows the seal swap, NEXT (gold) when the swap comes right after what the main icon shows (usually Judgement), and WAIT (grey) while the rotation holds you on the seal (Judgement about to be ready). Before, it said SWAP as soon as enough echoes were stored, even when the rotation wanted Judgement first.",
			"/rcr buffs why: lists what the buff reminders see right now (known blessings, which buffs are up, what's missing), to send in when a reminder doesn't show.",
		},
	},
}
