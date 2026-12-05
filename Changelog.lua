-- Generated from VERSION.txt by tools/changelog_lua.py. Don't edit by hand.
local addonName, ns = ...
ns.CHANGELOG = {
	{
		version = "1.5.36",
		items = {
			"Buff reminders (Paladin blessings and the rest) didn't show on some characters: - one buff the game always hides (some server buffs do) froze every reminder until you reloaded. Now the reminders still check the buffs the game does show. - a blessing (or Fortitude, Mark of the Wild...) cast on a groupmate counted as your own, so your reminder went away for 5 minutes. Now only a buff you cast on yourself clears it.",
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
