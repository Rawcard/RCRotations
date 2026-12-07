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
-- Macros from classicwowforever.com/macros (CC BY 4.0: free to reuse with credit and a link),
-- in MacrosCWF.lua, one section per spec and PvP. RCRotations' own picks are the first section.
local CWF = "classicwowforever.com"
M.MINE = "Popular"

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

local function siteDefs(token)
	local list = ns.MacrosCWF and ns.MacrosCWF[token]
	if list and not list.sourced then
		for _, def in ipairs(list) do
			def.source = CWF
		end
		list.sourced = true
	end
	return list or {}
end

-- The class's sections: RCRotations' picks, then the site's (Class-wide, each spec, then PvP)
function M.Sections(token)
	token = token or (ns.ClassToken and ns.ClassToken())
	local out, seen = { M.MINE }, { [M.MINE] = true }
	for _, def in ipairs(siteDefs(token)) do
		if not seen[def.s] then
			seen[def.s] = true
			out[#out + 1] = def.s
		end
	end
	return out
end

-- A class's macros: one section, or all of them
function M.ForClass(token, section)
	token = token or (ns.ClassToken and ns.ClassToken())
	local mine = M.LIBRARY[token] or {}
	if section == M.MINE then
		return mine
	end
	local out = {}
	if not section then
		for _, def in ipairs(mine) do
			out[#out + 1] = def
		end
	end
	for _, def in ipairs(siteDefs(token)) do
		if not section or def.s == section then
			out[#out + 1] = def
		end
	end
	return out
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
function M.MakeAll(token, section)
	local made = 0
	for _, def in ipairs(M.ForClass(token, section)) do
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

local ROWS_TOP = 142 -- under the hint and the two rows of section buttons

local function rowAt(f, i)
	local row = f.rows[i]
	if row then
		return row
	end
	row = CreateFrame("Frame", nil, f)
	row:SetHeight(44)
	row:SetPoint("TOPLEFT", f, "TOPLEFT", 16, -ROWS_TOP - (i - 1) * 48)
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
		GameTooltip:AddLine(self.def.title or self.def.name, GOLD[1], GOLD[2], GOLD[3])
		if self.def.title then
			GameTooltip:AddLine(ns.T("MACRO_NAME"):format(self.def.name), 0.7, 0.7, 0.7)
		end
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
		M.MakeAll(f.token, f.section)
		M.ShowClass(f.token, true)
	end)
	-- section buttons: PvE sections on the first line, PvP ones on the second
	f.tabs = {}
	f.sectionOf = {} -- the section you last looked at, per class
	f.offsetOf = {}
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
	local total = #M.ForClass(f.token, f.section)
	local top = math.max(0, total - M.VISIBLE)
	f.offset = math.max(0, math.min(top, (f.offset or 0) + n * 3))
	f.offsetOf[f.token .. "/" .. f.section] = f.offset
	M.ShowClass(f.token, true)
end

local function sectionLabel(sec)
	if sec == M.MINE then
		return ns.T("MACRO_SECTION_MINE")
	end
	return sec
end

-- Lay out the section buttons: PvE on the first line, PvP on the second
function M.LayoutTabs(f, token, sections)
	local pve, pvp = {}, {}
	for _, sec in ipairs(sections) do
		local list = sec:find("PvP$") and pvp or pve
		list[#list + 1] = sec
	end
	local used = 0
	for line, list in ipairs({ pve, pvp }) do
		local w = math.floor((560 - 32 - (#list - 1) * 4) / math.max(1, #list))
		for i, sec in ipairs(list) do
			used = used + 1
			local tab = f.tabs[used]
			if not tab then
				tab = button(f, w, 22, "")
				f.tabs[used] = tab
			end
			tab:SetWidth(w)
			tab:ClearAllPoints()
			tab:SetPoint("TOPLEFT", f, "TOPLEFT", 16 + (i - 1) * (w + 4), -88 - (line - 1) * 26)
			tab.section = sec
			setLabel(tab, sectionLabel(sec))
			if tab.label and tab.label.SetTextColor then
				if sec == f.section then
					tab.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
				else
					tab.label:SetTextColor(1, 1, 1)
				end
			end
			if tab.LockHighlight then
				if sec == f.section then
					tab:LockHighlight()
				else
					tab:UnlockHighlight()
				end
			end
			tab:SetScript("OnClick", function(self)
				M.ShowClass(token, false, self.section)
			end)
			tab:Show()
		end
	end
	for i = used + 1, #f.tabs do
		f.tabs[i]:Hide()
	end
end

function M.ShowClass(token, keepScroll, section)
	token = token or (ns.ClassToken and ns.ClassToken())
	if not listWin then
		listWin = buildList()
	end
	local f = listWin
	local sections = M.Sections(token)
	section = section or f.sectionOf[token] or M.MINE
	local known = false
	for _, sec in ipairs(sections) do
		known = known or sec == section
	end
	if not known then
		section = M.MINE
	end
	f.sectionOf[token] = section
	local key = token .. "/" .. section
	if not keepScroll and (f.token ~= token or f.section ~= section) then
		f.offset = f.offsetOf[key] or 0
	elseif not keepScroll then
		f.offset = 0
	end
	f.token, f.section = token, section
	f.offsetOf[key] = f.offset
	M.LayoutTabs(f, token, sections)
	local mine = token == (ns.ClassToken and ns.ClassToken())
	local r, g, b = classColor(token)
	f.title:SetText(ns.T("MACRO_CLASS_TITLE"):format(className(token)))
	f.title:SetTextColor(r, g, b)
	f.hint:SetText(mine and ns.T("MACRO_HINT") or ns.T("MACRO_HINT_OTHER"):format(className(token)))
	local all = M.ForClass(token, section)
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
		row.name:SetText(def.title or def.name)
		row.desc:SetText(def.desc)
		local un = mine and M.Unlearned(def) or {}
		local note = #un > 0 and ns.T("MACRO_TRAIN"):format(table.concat(un, ", ")) or ""
		if def.shift then
			note = ns.T("MACRO_SHIFT")
		end
		row.note:SetText(note)
		local state = M.State(def)
		setLabel(row.btn, ns.T(state == "made" and "MACRO_UPDATE" or state == "taken" and "MACRO_REPLACE" or "MACRO_MAKE"))
		row.btn:SetScript("OnClick", function()
			if M.Make(def) then
				say(ns.T("MACRO_MADE"):format(def.name))
				M.OpenInBlizzard(def.name)
			end
			M.ShowClass(token, true)
		end)
		row:Show()
	end
	for i = #defs + 1, #f.rows do
		f.rows[i]:Hide()
	end
	f.slots:SetText(slotText())
	f:SetHeight(ROWS_TOP + #defs * 48 + 52 + (credited and 16 or 0) + (#all > M.VISIBLE and 16 or 0))
	f:Show()
	if classesWin and classesWin:IsShown() then
		classesWin.slots:SetText(slotText())
	end
	return f
end
