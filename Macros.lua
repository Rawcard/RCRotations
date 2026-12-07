-- Class Macros: popular macros for your class, made with one click.
--
-- Spells are written without a rank, so a macro casts your highest rank and
-- keeps up as you train. Spell names are filled in from the game when the
-- macro is made, so it works in every language. Damage macros pick the nearest
-- enemy when you have no enemy targeted (or it's dead) and start your attack.
-- In a macro body, {123} is the name of spell 123; {Revive} is a spell by its
-- English name (for spells Forever added), looked up in your language if it can be.
local addonName, ns = ...

local M = {}
ns.Macros = M

local TARGET = "/targetenemy [noharm][dead]"
local HELP = "[@mouseover,help,nodead][help,nodead][@player]"
local HARM = "[@mouseover,harm,nodead][]"

-- Rob's caster macro: target, start attacking, cast (no rank)
local function nuke(id)
	return "#showtooltip\n" .. TARGET .. "\n/startattack\n/cast {" .. id .. "}"
end
local function melee(id)
	return "#showtooltip\n" .. TARGET .. "\n/startattack\n/cast {" .. id .. "}"
end
local function helpCast(id)
	return "#showtooltip\n/cast " .. HELP .. " {" .. id .. "}"
end
local function harmCast(id)
	return "#showtooltip\n/cast " .. HARM .. " {" .. id .. "}"
end
-- Focus macros: Alt-click sets your focus (Forever makes Shift its Focus Cast Key,
-- which wins over [mod:shift] in a macro) (mouseover, else target);
-- a normal click casts on your focus, or on your target if you have no focus.
local function focusCast(id, stop)
	return "#showtooltip\n/focus [mod:alt,@mouseover,exists][mod:alt]\n/stopmacro [mod:alt]\n"
		.. (stop and "/stopcasting\n" or "") .. "/cast [@focus,harm,nodead][] {" .. id .. "}"
end
local FOCUS_DESC = " Alt-click to make your target (or mouseover) your focus; without a focus it uses your target."
local function focusDef(name, what, id, stop)
	return { name = name, desc = what .. " on your focus." .. FOCUS_DESC, body = focusCast(id, stop), focus = true }
end
local SET_FOCUS = { name = "Set Focus", desc = "Makes your mouseover (or target) your focus. Ctrl-click clears it.", body = "/clearfocus [mod:ctrl]\n/stopmacro [mod:ctrl]\n/focus [@mouseover,exists,nodead][]", focus = true }
-- macros adapted from classicwowforever.com (CC BY 4.0: free to reuse with credit and a link).
-- Their Shift buttons use Alt here: Forever's Focus Cast Key is Shift and wins over [mod:shift].
local CWF = "classicwowforever.com"
local function cwf(def)
	def.source = CWF
	return def
end
SET_FOCUS.source = CWF
local HELPALT = "[mod:alt,@mouseover,help,nodead][mod:alt,help,nodead][mod:alt,@player]"

-- name (16 letters at most), what it does, body
M.LIBRARY = {
	WARRIOR = {
		{ name = "Heroic Strike", desc = "Targets the nearest enemy, starts attacking, Heroic Strike.", body = melee(78) },
		{ name = "Rage Dump", desc = "Heroic Strike; hold Alt for Cleave.", body = "#showtooltip\n" .. TARGET .. "\n/startattack\n/cast [mod:alt] {845}; {78}" },
		{ name = "Charge", desc = "Charge in Battle Stance, Intercept in Berserker Stance, otherwise goes to Battle Stance.", body = "#showtooltip\n" .. TARGET .. "\n/cast [stance:1] {100}; [stance:3] {20252}; {2457}" },
		{ name = "Overpower", desc = "Overpower, switching to Battle Stance first if needed.", body = "#showtooltip\n/startattack\n/cast [stance:1] {7384}; {2457}" },
		{ name = "Execute", desc = "Starts attacking and uses Execute.", body = "#showtooltip\n/startattack\n/cast {5308}" },
		{ name = "Interrupt", desc = "Pummel in Berserker Stance, Shield Bash otherwise.", body = "#showtooltip\n/cast [stance:3] {6552}; {72}" },
		{ name = "Taunt", desc = "Taunt, switching to Defensive Stance first if needed.", body = "#showtooltip\n/cast [stance:2] {355}; {71}" },
		{ name = "Focus Interrupt", desc = "Pummel in Berserker Stance, Shield Bash otherwise, on your focus." .. FOCUS_DESC, focus = true, body = "#showtooltip\n/focus [mod:alt,@mouseover,exists][mod:alt]\n/stopmacro [mod:alt]\n/cast [stance:3,@focus,harm,nodead][stance:3] {6552}; [@focus,harm,nodead][] {72}" },
		SET_FOCUS,
	},
	PALADIN = {
		{ name = "Holy Strike", desc = "Targets the nearest enemy, starts attacking, Holy Strike.", body = melee(679) },
		{ name = "Judgement", desc = "Starts attacking and judges your seal.", body = "#showtooltip\n" .. TARGET .. "\n/startattack\n/cast {20271}" },
		{ name = "Flash Heal", desc = "Flash of Light on your mouseover or friendly target, otherwise yourself.", body = helpCast(19750) },
		{ name = "Holy Light", desc = "Holy Light on your mouseover or friendly target, otherwise yourself.", body = helpCast(635) },
		{ name = "Blessing", desc = "Blessing of Might on your mouseover or friendly target, otherwise yourself.", body = helpCast(19740) },
		{ name = "Stun", desc = "Hammer of Justice on your mouseover, otherwise your target.", body = harmCast(853) },
		focusDef("Focus Stun", "Hammer of Justice", 853),
		focusDef("Focus Repent", "Repentance", 20066),
		focusDef("Focus Turn", "Turn Undead", 2878),
		SET_FOCUS,
	},
	HUNTER = {
		{ name = "Arcane Shot", desc = "Targets the nearest enemy, sends your pet, starts Auto Shot, Arcane Shot.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast !{75}\n/cast {3044}" },
		{ name = "Serpent Sting", desc = "Targets the nearest enemy, starts Auto Shot, Serpent Sting.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast !{75}\n/cast {1978}" },
		{ name = "Mark & Pet", desc = "Hunter's Mark and sends your pet in.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast {1130}" },
		{ name = "Melee", desc = "Starts melee, Mongoose Bite when it's up, otherwise Raptor Strike.", body = "#showtooltip\n/startattack\n/cast {1495}\n/cast {2973}" },
		{ name = "Pet", desc = "Revives your pet if dead, calls it if missing, otherwise Mend Pet.", body = "#showtooltip\n/cast [@pet,dead] {982}; [nopet] {883}; {136}" },
		{ name = "Feign Death", desc = "Stops attacking, calls your pet back, Feign Death.", body = "#showtooltip\n/stopattack\n/petfollow\n/cast {5384}" },
		focusDef("Focus Scatter", "Scatter Shot", 19503),
		focusDef("Focus Wyvern", "Wyvern Sting", 19386),
		focusDef("Focus Scare", "Scare Beast", 1513),
		SET_FOCUS,
	},
	ROGUE = {
		{ name = "Sinister", desc = "Targets the nearest enemy, starts attacking, Sinister Strike.", body = melee(1752) },
		{ name = "Opener", desc = "Cheap Shot from Stealth, otherwise Sinister Strike.", body = "#showtooltip\n/startattack [nostealth]\n/cast [stealth] {1833}; {1752}" },
		{ name = "Ambush", desc = "Ambush from Stealth, otherwise Backstab.", body = "#showtooltip\n/cast [stealth] {8676}; {53}" },
		{ name = "Sap", desc = "Sap from Stealth, otherwise goes into Stealth.", body = "#showtooltip\n/cast [stealth] {6770}; {1784}" },
		{ name = "Pick Pocket", desc = "Pick Pocket from Stealth, otherwise goes into Stealth.", body = "#showtooltip\n/cast [stealth] {921}; {1784}" },
		{ name = "Kick", desc = "Kick your mouseover, otherwise your target.", body = harmCast(1766) },
		focusDef("Focus Blind", "Blind", 2094),
		focusDef("Focus Sap", "Sap", 6770),
		focusDef("Focus Gouge", "Gouge", 1776),
		focusDef("Focus Kick", "Kick", 1766),
		SET_FOCUS,
	},
	PRIEST = {
		{ name = "Smite", desc = "Targets the nearest enemy, starts attacking, Smite.", body = nuke(585) },
		{ name = "Mind Blast", desc = "Targets the nearest enemy, starts attacking, Mind Blast.", body = nuke(8092) },
		{ name = "Mind Flay", desc = "Targets the nearest enemy, starts attacking, Mind Flay.", body = nuke(15407) },
		{ name = "SW Pain", desc = "Shadow Word: Pain on your mouseover, otherwise your target (or the nearest enemy).", body = "#showtooltip\n" .. TARGET .. "\n/cast " .. HARM .. " {589}" },
		{ name = "Shield", desc = "Power Word: Shield on your mouseover or friendly target, otherwise yourself.", body = helpCast(17) },
		{ name = "Renew", desc = "Renew on your mouseover or friendly target, otherwise yourself.", body = helpCast(139) },
		{ name = "Wand", desc = "Targets the nearest enemy and starts your wand (won't switch it off).", body = "#showtooltip\n" .. TARGET .. "\n/cast !{5019}" },
		focusDef("Focus Shackle", "Shackle Undead", 9484),
		focusDef("Focus Silence", "Silence", 15487, true),
		focusDef("Focus Dispel", "Dispel Magic (strips a buff)", 527),
		SET_FOCUS,
	},
	SHAMAN = {
		{ name = "Lightning Bolt", desc = "Targets the nearest enemy, starts attacking, Lightning Bolt.", body = nuke(403) },
		{ name = "Flame Shock", desc = "Targets the nearest enemy, starts attacking, Flame Shock.", body = melee(8050) },
		{ name = "Stormstrike", desc = "Targets the nearest enemy, starts attacking, Stormstrike.", body = melee(17364) },
		{ name = "Interrupt", desc = "Stops your cast and Earth Shocks your mouseover or target.", body = "#showtooltip\n/stopcasting\n/cast " .. HARM .. " {8042}" },
		{ name = "Heal", desc = "Healing Wave on your mouseover or friendly target, otherwise yourself.", body = helpCast(331) },
		{ name = "Totems", desc = "Each press drops the next totem: Searing, Strength of Earth, Mana Spring (starts over after combat).", body = "#showtooltip\n/castsequence reset=combat {3599}, {8075}, {5675}" },
		focusDef("Focus Shock", "Earth Shock (interrupt)", 8042, true),
		focusDef("Focus Purge", "Purge", 370),
		SET_FOCUS,
	},
	MAGE = {
		{ name = "Frostbolt", desc = "Targets the nearest enemy, starts attacking, Frostbolt.", body = nuke(116) },
		{ name = "Fireball", desc = "Targets the nearest enemy, starts attacking, Fireball.", body = nuke(133) },
		{ name = "Fire Blast", desc = "Targets the nearest enemy and Fire Blasts it.", body = "#showtooltip\n" .. TARGET .. "\n/cast {2136}" },
		{ name = "Counterspell", desc = "Stops your cast and Counterspells your mouseover or target.", body = "#showtooltip\n/stopcasting\n/cast " .. HARM .. " {2139}" },
		{ name = "Polymorph", desc = "Polymorph your mouseover, otherwise your target.", body = harmCast(118) },
		{ name = "Blink", desc = "Stops your cast and Blinks.", body = "#showtooltip\n/stopcasting\n/cast {1953}" },
		{ name = "Intellect", desc = "Arcane Intellect on your mouseover or friendly target, otherwise yourself.", body = helpCast(1459) },
		focusDef("Focus Sheep", "Polymorph", 118),
		focusDef("Focus Counter", "Counterspell", 2139, true),
		SET_FOCUS,
	},
	WARLOCK = {
		{ name = "Shadow Bolt", desc = "Targets the nearest enemy, sends your pet, Shadow Bolt.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/startattack\n/cast {686}" },
		{ name = "Immolate", desc = "Immolate your mouseover, otherwise your target (or the nearest enemy); sends your pet.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast " .. HARM .. " {348}" },
		{ name = "Corruption", desc = "Corruption your mouseover, otherwise your target (or the nearest enemy); sends your pet.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast " .. HARM .. " {172}" },
		{ name = "Agony", desc = "Your Agony curse on your mouseover, otherwise your target.", body = "#showtooltip\n" .. TARGET .. "\n/cast " .. HARM .. " {980}" },
		{ name = "Fear", desc = "Fear your mouseover, otherwise your target.", body = harmCast(5782) },
		{ name = "Drain Soul", desc = "Drain Soul your mouseover, otherwise your target.", body = harmCast(1120) },
		focusDef("Focus Fear", "Fear", 5782),
		focusDef("Focus Banish", "Banish", 710),
		focusDef("Focus Seduce", "Your Succubus' Seduction", 6358),
		focusDef("Focus Coil", "Death Coil", 6789),
		SET_FOCUS,
	},
	DRUID = {
		{ name = "Wrath", desc = "Targets the nearest enemy, starts attacking, Wrath.", body = nuke(5176) },
		{ name = "Moonfire", desc = "Moonfire your mouseover, otherwise your target (or the nearest enemy).", body = "#showtooltip\n" .. TARGET .. "\n/cast " .. HARM .. " {8921}" },
		{ name = "Claw", desc = "Shifts to Cat Form if you're in caster form, otherwise targets, attacks and Claws.", body = "#showtooltip\n/cast [noform] {768}\n" .. TARGET .. "\n/startattack\n/cast {1082}" },
		{ name = "Maul", desc = "Shifts to Bear Form if you're in caster form, otherwise attacks and Mauls.", body = "#showtooltip\n/cast [noform] {5487}\n" .. TARGET .. "\n/startattack\n/cast {6807}" },
		{ name = "Pounce", desc = "Pounce from Prowl, otherwise goes into Prowl.", body = "#showtooltip\n/cast [stealth] {9005}; {5215}" },
		{ name = "Rejuv Me", desc = "Leaves your form and casts Rejuvenation on your mouseover or friendly target, otherwise yourself.", body = "#showtooltip\n/cancelform\n/cast " .. HELP .. " {774}" },
		{ name = "Roots", desc = "Entangling Roots on your mouseover, otherwise your target.", body = harmCast(339) },
		focusDef("Focus Hibernate", "Hibernate", 2637),
		focusDef("Focus Roots", "Entangling Roots", 339),
		focusDef("Focus Bash", "Bash (Bear Form)", 5211),
		cwf({ name = "Rebirth", desc = "Rebirth the dead friendly under your cursor, or your dead target.", body = "#showtooltip\n/cast [@mouseover,help,dead][help,dead][] {20484}" }),
		cwf({ name = "Rebirth/Revive", desc = "Rebirth the dead player under your cursor or your target in combat, Revive them out of combat.", body = "#showtooltip [combat] {20484}; {Revive}\n/cast [@mouseover,help,dead,combat][help,dead,combat] {20484}\n/cast [@mouseover,help,dead,nocombat][help,dead,nocombat] {Revive}" }),
		cwf({ name = "Remove Curse", desc = "Remove Curse on your mouseover, your friendly target, or yourself.", body = helpCast(2782) }),
		cwf({ name = "Cure Poison", desc = "Leaves your form and cures a poison on your mouseover, target or yourself; hold Alt for Abolish Poison.", body = "#showtooltip {8946}\n/cancelform\n/cast " .. HELPALT .. " {2893}; " .. HELP .. " {8946}" }),
		cwf({ name = "Innervate", desc = "Leaves your form and Innervates your mouseover, friendly target, or yourself.", body = "#showtooltip\n/cancelform\n/cast " .. HELP .. " {29166}" }),
		cwf({ name = "Wild / Thorns", desc = "Leaves your form; Mark of the Wild on your mouseover, target or yourself, hold Alt for Thorns.", body = "#showtooltip [mod:alt] {467}; {1126}\n/cancelform\n/cast " .. HELPALT .. " {467}; " .. HELP .. " {1126}" }),
		cwf({ name = "Wild / Gift", desc = "Leaves your form; Mark of the Wild on your mouseover, target or yourself, hold Ctrl for Gift of the Wild on the whole group.", body = "#showtooltip [mod:ctrl] {21849}; {1126}\n/cancelform\n/cast [mod:ctrl] {21849}; " .. HELP .. " {1126}" }),
		cwf({ name = "Cat / Bear", desc = "Dismounts and goes into Cat Form; hold Alt for Bear Form.", body = "#showtooltip [mod:alt] {5487}; {768}\n/dismount\n/cast [mod:alt] {5487}; {768}" }),
		cwf({ name = "Travel Form", desc = "Aquatic Form when swimming, Travel Form outdoors, Cat Form anywhere else; dismounts first.", body = "#showtooltip\n/dismount\n/cast [swimming] {1066}; [outdoors] {783}; {768}" }),
		cwf({ name = "Heal Any Form", desc = "Leaves your form and Healing Touches your mouseover or yourself; hold Alt for Regrowth.", body = "#showtooltip {5185}\n/cancelform\n/cast [mod:alt,@mouseover,help,nodead][mod:alt,@player] {8936}; [@mouseover,help,nodead][@player] {5185}" }),
		cwf({ name = "Drop Form", desc = "Stops your cast, leaves your form and dismounts in one press.", body = "/stopcasting\n/cancelform\n/dismount" }),
		cwf({ name = "Barkskin", desc = "Barkskin in any form; hold Alt for Nature's Grasp.", body = "#showtooltip [mod:alt] {16689}; {22812}\n/cast [mod:alt] {16689}; {22812}" }),
		SET_FOCUS,
	},
}

local MAX_BODY = 255
local ICON = "INV_Misc_QuestionMark" -- with #showtooltip the button shows the spell's own icon

local function spellName(id)
	local n = ns.API and ns.API.SpellName and ns.API.SpellName(id)
	if type(n) ~= "string" or n == "" or (issecretvalue and issecretvalue(n)) then
		return nil
	end
	return n
end

-- a spell written by name: your language's name if the game knows it
local function byName(name)
	local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
	local n = type(info) == "table" and info.name or (GetSpellInfo and GetSpellInfo(name))
	if type(n) == "string" and n ~= "" and not (issecretvalue and issecretvalue(n)) then
		return n
	end
	return name
end

-- The macro text with spell names in your language; nil, missing spell ID if
-- a spell isn't in this game.
function M.Body(def)
	local missing
	local body = (def.body or ""):gsub("{(%d+)}", function(id)
		local n = spellName(tonumber(id))
		if not n then
			missing = missing or tonumber(id)
			return ""
		end
		return n
	end)
	body = body:gsub("{([%a][^}]*)}", function(name)
		return byName(name)
	end)
	if missing then
		return nil, missing
	end
	if #body > MAX_BODY then
		return nil
	end
	return body
end

-- The spells in a macro you haven't learned yet (it still works once you train them)
function M.Unlearned(def)
	local out = {}
	for id in (def.body or ""):gmatch("{(%d+)}") do
		id = tonumber(id)
		if not (ns.API and ns.API.Known and ns.API.Known(id)) then
			out[#out + 1] = spellName(id) or tostring(id)
		end
	end
	for name in (def.body or ""):gmatch("{([%a][^}]*)}") do
		local known = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
		if not known and GetSpellInfo then
			known = GetSpellInfo(name)
		end
		if not known then
			out[#out + 1] = name
		end
	end
	return out
end

function M.ForClass(token)
	token = token or (ns.ClassToken and ns.ClassToken())
	return M.LIBRARY[token] or {}
end

local function macroIndex(name)
	if not GetMacroIndexByName then
		return 0
	end
	local ok, i = pcall(GetMacroIndexByName, name)
	return ok and tonumber(i) or 0
end

-- "new", "made" (made by RCRotations, can be updated) or "taken" (one of your
-- own macros has this name)
function M.State(def)
	if macroIndex(def.name) == 0 then
		return "new"
	end
	local made = ns.db and ns.db.macrosMade
	return (made and made[def.name]) and "made" or "taken"
end

local function say(msg)
	if ns.Print then
		ns.Print(msg)
	elseif DEFAULT_CHAT_FRAME then
		DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffRCRotations|r: " .. msg)
	end
end

-- Make (or update) one macro. pickup: put it on your cursor to drop on a bar.
function M.Make(def, pickup)
	if InCombatLockdown and InCombatLockdown() then
		say(ns.T("MACRO_COMBAT"))
		return false
	end
	if not (CreateMacro and EditMacro) then
		return false
	end
	local body = M.Body(def)
	if not body then
		say(ns.T("MACRO_MISSING"):format(def.name))
		return false
	end
	local idx = macroIndex(def.name)
	if idx > 0 then
		local ok = pcall(EditMacro, idx, def.name, ICON, body)
		if not ok then
			return false
		end
	else
		local perChar = not (ns.db and ns.db.macrosAccount)
		local numAccount, numChar = GetNumMacros()
		local maxChar = MAX_CHARACTER_MACROS or 18
		local maxAccount = MAX_ACCOUNT_MACROS or 120
		if perChar and (numChar or 0) >= maxChar then
			say(ns.T("MACRO_FULL_CHAR"):format(maxChar))
			return false
		end
		if not perChar and (numAccount or 0) >= maxAccount then
			say(ns.T("MACRO_FULL_ACCOUNT"):format(maxAccount))
			return false
		end
		local ok, newIdx = pcall(CreateMacro, def.name, ICON, body, perChar)
		if not ok or not newIdx then
			return false
		end
		idx = newIdx
	end
	ns.db.macrosMade = ns.db.macrosMade or {}
	ns.db.macrosMade[def.name] = true
	if pickup and PickupMacro then
		pcall(PickupMacro, idx)
	end
	return true
end

-- Open Blizzard's macro window on a macro, so you can see (and change) what it's made of.
function M.OpenInBlizzard(name)
	local idx = macroIndex(name)
	if idx <= 0 then
		return false
	end
	if type(MacroFrame) ~= "table" then
		if type(ShowMacroFrame) == "function" then
			pcall(ShowMacroFrame)
		else
			local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
			if load then
				pcall(load, "Blizzard_MacroUI")
			end
		end
	end
	local f = MacroFrame
	if type(f) ~= "table" or not f.IsShown then
		return false
	end
	if not f:IsShown() then
		if ShowUIPanel then
			pcall(ShowUIPanel, f)
		else
			f:Show()
		end
	end
	local maxAccount = MAX_ACCOUNT_MACROS or 120
	local tab = idx > maxAccount and 2 or 1
	local rel = idx > maxAccount and idx - maxAccount or idx
	-- newer windows: ChangeTab/SelectMacro; older: the tab buttons and MacroFrame_SelectMacro
	if f.ChangeTab then
		pcall(f.ChangeTab, f, tab)
	else
		local tabBtn = _G["MacroFrameTab" .. tab]
		if tabBtn and tabBtn.Click then
			pcall(tabBtn.Click, tabBtn)
		end
	end
	if f.SelectMacro then
		pcall(f.SelectMacro, f, rel)
	elseif MacroFrame_SelectMacro then
		pcall(MacroFrame_SelectMacro, rel)
		if MacroFrame_Update then
			pcall(MacroFrame_Update)
		end
	end
	return true
end

-- Make every macro for your class (your own macros with the same names are left alone)
function M.MakeAll(token)
	local made = 0
	for _, def in ipairs(M.ForClass(token)) do
		if M.State(def) ~= "taken" and M.Make(def) then
			made = made + 1
		end
	end
	say(ns.T("MACRO_MADE_ALL"):format(made))
	return made
end

-- ------------------------------------------------------------ windows
-- Class Macros (from the options): a window with the classes; each class opens
-- a window with its macros. They line up beside each other (Windows.lua).
local CLASS_ORDER = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local GOLD = { 1, 0.82, 0.2 }

local function className(token)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return (names and names[token]) or (token:sub(1, 1) .. token:sub(2):lower())
end

local function classColor(token)
	local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[token]
	if c then
		return c.r, c.g, c.b
	end
	return 1, 1, 1
end

local classesWin, listWin

local function button(parent, w, h, text)
	if ns.WhatsNewButton then
		return ns.WhatsNewButton(parent, w, h, text)
	end
	local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
	b:SetSize(w, h)
	b:SetText(text)
	return b
end

local function setLabel(b, text)
	if b.label then
		b.label:SetText(text)
	elseif b.SetText then
		b:SetText(text)
	end
end

local function buildClasses()
	local f = ns.Panel("RCRotationsMacroClasses", 250, 92 + #CLASS_ORDER * 32 + 62, ns.T("MACRO_TITLE"))
	local hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	hint:SetPoint("TOPLEFT", 16, -42)
	hint:SetPoint("RIGHT", -16, 0)
	hint:SetJustifyH("LEFT")
	hint:SetText(ns.T("MACRO_PICK_CLASS"))
	f.buttons = {}
	for i, token in ipairs(CLASS_ORDER) do
		local b = button(f, 218, 28, "")
		b:SetPoint("TOP", f, "TOP", 0, -72 - (i - 1) * 32)
		b.token = token
		b:SetScript("OnClick", function(self)
			M.ShowClass(self.token)
		end)
		local r, g, bl = classColor(token)
		b.label:SetTextColor(r, g, bl)
		b:SetScript("OnLeave", function(self)
			self:SetBackdropColor(0.28, 0.20, 0.04, 0.95)
			self.label:SetTextColor(r, g, bl)
		end)
		f.buttons[token] = b
	end
	-- where new macros go
	local acct = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
	acct:SetSize(24, 24)
	acct:SetPoint("BOTTOMLEFT", 14, 30)
	acct:SetScript("OnClick", function(self)
		ns.db.macrosAccount = self:GetChecked() and true or false
	end)
	local acctText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	acctText:SetPoint("LEFT", acct, "RIGHT", 4, 0)
	acctText:SetPoint("RIGHT", f, "RIGHT", -12, 0)
	acctText:SetJustifyH("LEFT")
	acctText:SetText(ns.T("MACRO_ACCOUNT"))
	f.account = acct
	local slots = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	slots:SetPoint("BOTTOMLEFT", 18, 14)
	f.slots = slots
	return f
end

local function slotText()
	if not GetNumMacros then
		return ""
	end
	local okN, acc, char = pcall(GetNumMacros)
	if not okN then
		return ""
	end
	return ns.T("MACRO_SLOTS"):format(char or 0, MAX_CHARACTER_MACROS or 18, acc or 0, MAX_ACCOUNT_MACROS or 120)
end

function M.ShowClasses()
	if not classesWin then
		classesWin = buildClasses()
	end
	local mine = ns.ClassToken and ns.ClassToken()
	for token, b in pairs(classesWin.buttons) do
		setLabel(b, className(token) .. (token == mine and ("  " .. ns.T("MACRO_YOU")) or ""))
	end
	classesWin.account:SetChecked(ns.db and ns.db.macrosAccount and true or false)
	classesWin.slots:SetText(slotText())
	classesWin:Show()
	return classesWin
end

local function rowAt(f, i)
	local row = f.rows[i]
	if row then
		return row
	end
	row = CreateFrame("Frame", nil, f)
	row:SetHeight(44)
	row:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -72 - (i - 1) * 48)
	row:SetPoint("RIGHT", f, "RIGHT", -16, 0)
	row:EnableMouse(true)
	row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
	row.name:SetPoint("TOPLEFT", 0, -2)
	row.note = row:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	row.note:SetPoint("LEFT", row.name, "RIGHT", 8, 0)
	row.note:SetPoint("RIGHT", row, "RIGHT", -110, 0)
	row.note:SetJustifyH("LEFT")
	row.desc = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	row.desc:SetPoint("TOPLEFT", 0, -20)
	row.desc:SetPoint("RIGHT", row, "RIGHT", -110, 0)
	row.desc:SetJustifyH("LEFT")
	row.btn = button(row, 96, 24, "")
	row.btn:SetPoint("RIGHT", row, "RIGHT", 0, 0)
	-- drag a macro straight from the list onto an action bar (makes it first)
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function(self)
		if self.def and M.Make(self.def, true) and self.btn.label then
			self.btn.label:SetText(ns.T("MACRO_UPDATE"))
		end
	end)
	-- hover: the macro text
	row:SetScript("OnEnter", function(self)
		if not (GameTooltip and self.def) then
			return
		end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:AddLine(self.def.name, GOLD[1], GOLD[2], GOLD[3])
		local body = M.Body(self.def)
		for line in ((body or "") .. "\n"):gmatch("(.-)\n") do
			GameTooltip:AddLine(line, 0.9, 0.9, 0.9)
		end
		GameTooltip:AddLine(" ")
		if self.def.source then
			GameTooltip:AddLine(ns.T("MACRO_FROM"):format(self.def.source), 0.6, 0.8, 1)
		end
		GameTooltip:AddLine(ns.T("MACRO_TIP"), 0.6, 0.6, 0.6, true)
		GameTooltip:Show()
	end)
	row:SetScript("OnLeave", function()
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	f.rows[i] = row
	return row
end

local function buildList()
	local f = ns.Panel("RCRotationsMacroList", 560, 200, "")
	f.rows = {}
	f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	f.hint:SetPoint("TOPLEFT", 16, -42)
	f.hint:SetPoint("RIGHT", -16, 0)
	f.hint:SetJustifyH("LEFT")
	f.all = button(f, 150, 26, ns.T("MACRO_MAKE_ALL"))
	f.all:SetPoint("BOTTOMRIGHT", -14, 14)
	f.all:SetScript("OnClick", function()
		M.MakeAll(f.token)
		M.ShowClass(f.token)
	end)
	f.slots = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.slots:SetPoint("BOTTOMLEFT", 16, 22)
	-- more macros than fit: scroll with the mouse wheel
	f.offset = 0
	f.more = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.more:SetPoint("BOTTOMLEFT", 16, 50)
	f.credit = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
	f.credit:SetPoint("BOTTOMLEFT", 16, 36)
	f.credit:SetPoint("RIGHT", -170, 0)
	f.credit:SetJustifyH("LEFT")
	if f.EnableMouseWheel then
		f:EnableMouseWheel(true)
	end
	f:SetScript("OnMouseWheel", function(self, delta)
		M.Scroll(-delta)
	end)
	return f
end

M.VISIBLE = 10

-- scroll the macro list by n rows (+ down, - up)
function M.Scroll(n)
	local f = listWin
	if not (f and f.token) then
		return
	end
	local total = #M.ForClass(f.token)
	local top = math.max(0, total - M.VISIBLE)
	f.offset = math.max(0, math.min(top, (f.offset or 0) + n * 3))
	M.ShowClass(f.token, true)
end

function M.ShowClass(token, keepScroll)
	token = token or (ns.ClassToken and ns.ClassToken())
	if not listWin then
		listWin = buildList()
	end
	local f = listWin
	if f.token ~= token or not keepScroll then
		f.offset = 0
	end
	f.token = token
	local mine = token == (ns.ClassToken and ns.ClassToken())
	local r, g, b = classColor(token)
	f.title:SetText(ns.T("MACRO_CLASS_TITLE"):format(className(token)))
	f.title:SetTextColor(r, g, b)
	f.hint:SetText(mine and ns.T("MACRO_HINT") or ns.T("MACRO_HINT_OTHER"):format(className(token)))
	local all = M.ForClass(token)
	local defs, credited = {}, false
	for i = 1, math.min(M.VISIBLE, #all - f.offset) do
		defs[i] = all[f.offset + i]
	end
	for _, def in ipairs(all) do
		credited = credited or def.source ~= nil
	end
	f.credit:SetText(credited and ns.T("MACRO_CREDIT") or "")
	f.more:SetText(#all > M.VISIBLE and ns.T("MACRO_MORE"):format(f.offset + 1, f.offset + #defs, #all) or "")
	for i, def in ipairs(defs) do
		local row = rowAt(f, i)
		row.def = def
		row.name:SetText(def.name)
		row.desc:SetText(def.desc)
		local un = mine and M.Unlearned(def) or {}
		row.note:SetText(#un > 0 and ns.T("MACRO_TRAIN"):format(table.concat(un, ", ")) or "")
		local state = M.State(def)
		setLabel(row.btn, ns.T(state == "made" and "MACRO_UPDATE" or state == "taken" and "MACRO_REPLACE" or "MACRO_MAKE"))
		row.btn:SetScript("OnClick", function()
			if M.Make(def) then
				say(ns.T("MACRO_MADE"):format(def.name))
				M.OpenInBlizzard(def.name)
			end
			M.ShowClass(token)
		end)
		row:Show()
	end
	for i = #defs + 1, #f.rows do
		f.rows[i]:Hide()
	end
	f.slots:SetText(slotText())
	f:SetHeight(72 + #defs * 48 + 52 + (credited and 16 or 0) + (#all > M.VISIBLE and 16 or 0))
	f:Show()
	if classesWin and classesWin:IsShown() then
		classesWin.slots:SetText(slotText())
	end
	return f
end
