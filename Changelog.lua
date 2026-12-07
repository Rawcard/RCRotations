-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.37",
		items = {
			"Class Macros (new, in the options menu): a list of the classes, and for each class its popular macros, made with one click. Spells have no rank, so the macros keep up as you train. Damage macros target the nearest enemy when you don't have one, start your attack and cast (#showtooltip, /startattack, /cast Lightning Bolt...). Others: mouseover heals and buffs, stance-aware Charge / Taunt / Overpower, stealth openers, pet macros, interrupts that stop your cast. Focus macros for crowd control and interrupts (Focus Sheep, Focus Blind, Focus Fear, Focus Shackle, Focus Hibernate, Focus Kick, Focus Counter...): Alt-click sets your focus, a normal click casts on your focus, or on your target if you have no focus. Plus a Set Focus macro for every class. Make puts the macro in your macro list and opens the game's macro window on it so you can see what it's made of; or drag it straight from the list onto a bar; hover one to read it. Class Macros sits above Info in the options menu. Druid: 12 more macros adapted from classicwowforever.com/macros (CC BY 4.0, credited in the window and each macro's tooltip): mouseover Rebirth, Rebirth in combat / Revive out of it, Remove Curse, Cure / Abolish Poison, Innervate, Mark of the Wild with Thorns or Gift of the Wild, Cat / Bear on one key, Travel / Aquatic / Cat on one key, heal from any form, drop form and dismount, Barkskin / Nature's Grasp. Their Shift buttons use Alt (Forever's Focus Cast Key is Shift). Long lists scroll with the mouse wheel. Saved for this character by default, or tick \"Save for all characters\". Your own macros with the same name are left alone by \"Make all\".",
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
	{
		version = "1.5.35",
		items = {
			"What's new window: a \"Feedback (Discord)\" button at the bottom, for feedback, bug reports and rotation testing. WoW can't open web pages, so it shows the invite link ready to copy (Ctrl+C), then paste it into your browser.",
			"The copy-the-link box (Discord, Workshop app) opens to the right of the window you clicked it from instead of on top of it.",
		},
	},
}
