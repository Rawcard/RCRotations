-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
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
	{
		version = "1.5.34",
		items = {
			"Seal twist tracker: hides while no seal is up (new option \"Only with a seal up\", on by default, next to the tracker's Unlock button), and with the rest of the HUD when \"Hide HUD when dead, mounted, eating, or in town\" is on. Before, it stayed on screen after combat. It still shows while you're placing it (Unlock or /rcr twist preview).",
		},
	},
}
