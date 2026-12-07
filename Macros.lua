-- Class Macros: popular macros for your class, made with one click.
--
-- Spells are written without a rank, so a macro casts your highest rank and
-- keeps up as you train. Spell names are filled in from the game when the
-- macro is made, so it works in every language. Damage macros pick the nearest
-- enemy when you have no enemy targeted (or it's dead) and start your attack.
-- In a macro body, {123} is the name of spell 123.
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

-- name (16 letters at most), what it does, body
M.LIBRARY = {
	WARRIOR = {
		{ name = "Heroic Strike", desc = "Targets the nearest enemy, starts attacking, Heroic Strike.", body = melee(78) },
		{ name = "Rage Dump", desc = "Heroic Strike; hold Shift for Cleave.", body = "#showtooltip\n" .. TARGET .. "\n/startattack\n/cast [mod:shift] {845}; {78}" },
		{ name = "Charge", desc = "Charge in Battle Stance, Intercept in Berserker Stance, otherwise goes to Battle Stance.", body = "#showtooltip\n" .. TARGET .. "\n/cast [stance:1] {100}; [stance:3] {20252}; {2457}" },
		{ name = "Overpower", desc = "Overpower, switching to Battle Stance first if needed.", body = "#showtooltip\n/startattack\n/cast [stance:1] {7384}; {2457}" },
		{ name = "Execute", desc = "Starts attacking and uses Execute.", body = "#showtooltip\n/startattack\n/cast {5308}" },
		{ name = "Interrupt", desc = "Pummel in Berserker Stance, Shield Bash otherwise.", body = "#showtooltip\n/cast [stance:3] {6552}; {72}" },
		{ name = "Taunt", desc = "Taunt, switching to Defensive Stance first if needed.", body = "#showtooltip\n/cast [stance:2] {355}; {71}" },
	},
	PALADIN = {
		{ name = "Holy Strike", desc = "Targets the nearest enemy, starts attacking, Holy Strike.", body = melee(679) },
		{ name = "Judgement", desc = "Starts attacking and judges your seal.", body = "#showtooltip\n" .. TARGET .. "\n/startattack\n/cast {20271}" },
		{ name = "Flash Heal", desc = "Flash of Light on your mouseover or friendly target, otherwise yourself.", body = helpCast(19750) },
		{ name = "Holy Light", desc = "Holy Light on your mouseover or friendly target, otherwise yourself.", body = helpCast(635) },
		{ name = "Blessing", desc = "Blessing of Might on your mouseover or friendly target, otherwise yourself.", body = helpCast(19740) },
		{ name = "Stun", desc = "Hammer of Justice on your mouseover, otherwise your target.", body = harmCast(853) },
	},
	HUNTER = {
		{ name = "Arcane Shot", desc = "Targets the nearest enemy, sends your pet, starts Auto Shot, Arcane Shot.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast !{75}\n/cast {3044}" },
		{ name = "Serpent Sting", desc = "Targets the nearest enemy, starts Auto Shot, Serpent Sting.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast !{75}\n/cast {1978}" },
		{ name = "Mark & Pet", desc = "Hunter's Mark and sends your pet in.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast {1130}" },
		{ name = "Melee", desc = "Starts melee, Mongoose Bite when it's up, otherwise Raptor Strike.", body = "#showtooltip\n/startattack\n/cast {1495}\n/cast {2973}" },
		{ name = "Pet", desc = "Revives your pet if dead, calls it if missing, otherwise Mend Pet.", body = "#showtooltip\n/cast [@pet,dead] {982}; [nopet] {883}; {136}" },
		{ name = "Feign Death", desc = "Stops attacking, calls your pet back, Feign Death.", body = "#showtooltip\n/stopattack\n/petfollow\n/cast {5384}" },
	},
	ROGUE = {
		{ name = "Sinister", desc = "Targets the nearest enemy, starts attacking, Sinister Strike.", body = melee(1752) },
		{ name = "Opener", desc = "Cheap Shot from Stealth, otherwise Sinister Strike.", body = "#showtooltip\n/startattack [nostealth]\n/cast [stealth] {1833}; {1752}" },
		{ name = "Ambush", desc = "Ambush from Stealth, otherwise Backstab.", body = "#showtooltip\n/cast [stealth] {8676}; {53}" },
		{ name = "Sap", desc = "Sap from Stealth, otherwise goes into Stealth.", body = "#showtooltip\n/cast [stealth] {6770}; {1784}" },
		{ name = "Pick Pocket", desc = "Pick Pocket from Stealth, otherwise goes into Stealth.", body = "#showtooltip\n/cast [stealth] {921}; {1784}" },
		{ name = "Kick", desc = "Kick your mouseover, otherwise your target.", body = harmCast(1766) },
	},
	PRIEST = {
		{ name = "Smite", desc = "Targets the nearest enemy, starts attacking, Smite.", body = nuke(585) },
		{ name = "Mind Blast", desc = "Targets the nearest enemy, starts attacking, Mind Blast.", body = nuke(8092) },
		{ name = "Mind Flay", desc = "Targets the nearest enemy, starts attacking, Mind Flay.", body = nuke(15407) },
		{ name = "SW Pain", desc = "Shadow Word: Pain on your mouseover, otherwise your target (or the nearest enemy).", body = "#showtooltip\n" .. TARGET .. "\n/cast " .. HARM .. " {589}" },
		{ name = "Shield", desc = "Power Word: Shield on your mouseover or friendly target, otherwise yourself.", body = helpCast(17) },
		{ name = "Renew", desc = "Renew on your mouseover or friendly target, otherwise yourself.", body = helpCast(139) },
		{ name = "Wand", desc = "Targets the nearest enemy and starts your wand (won't switch it off).", body = "#showtooltip\n" .. TARGET .. "\n/cast !{5019}" },
	},
	SHAMAN = {
		{ name = "Lightning Bolt", desc = "Targets the nearest enemy, starts attacking, Lightning Bolt.", body = nuke(403) },
		{ name = "Flame Shock", desc = "Targets the nearest enemy, starts attacking, Flame Shock.", body = melee(8050) },
		{ name = "Stormstrike", desc = "Targets the nearest enemy, starts attacking, Stormstrike.", body = melee(17364) },
		{ name = "Interrupt", desc = "Stops your cast and Earth Shocks your mouseover or target.", body = "#showtooltip\n/stopcasting\n/cast " .. HARM .. " {8042}" },
		{ name = "Heal", desc = "Healing Wave on your mouseover or friendly target, otherwise yourself.", body = helpCast(331) },
		{ name = "Totems", desc = "Each press drops the next totem: Searing, Strength of Earth, Mana Spring (starts over after combat).", body = "#showtooltip\n/castsequence reset=combat {3599}, {8075}, {5675}" },
	},
	MAGE = {
		{ name = "Frostbolt", desc = "Targets the nearest enemy, starts attacking, Frostbolt.", body = nuke(116) },
		{ name = "Fireball", desc = "Targets the nearest enemy, starts attacking, Fireball.", body = nuke(133) },
		{ name = "Fire Blast", desc = "Targets the nearest enemy and Fire Blasts it.", body = "#showtooltip\n" .. TARGET .. "\n/cast {2136}" },
		{ name = "Counterspell", desc = "Stops your cast and Counterspells your mouseover or target.", body = "#showtooltip\n/stopcasting\n/cast " .. HARM .. " {2139}" },
		{ name = "Polymorph", desc = "Polymorph your mouseover, otherwise your target.", body = harmCast(118) },
		{ name = "Blink", desc = "Stops your cast and Blinks.", body = "#showtooltip\n/stopcasting\n/cast {1953}" },
		{ name = "Intellect", desc = "Arcane Intellect on your mouseover or friendly target, otherwise yourself.", body = helpCast(1459) },
	},
	WARLOCK = {
		{ name = "Shadow Bolt", desc = "Targets the nearest enemy, sends your pet, Shadow Bolt.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/startattack\n/cast {686}" },
		{ name = "Immolate", desc = "Immolate your mouseover, otherwise your target (or the nearest enemy); sends your pet.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast " .. HARM .. " {348}" },
		{ name = "Corruption", desc = "Corruption your mouseover, otherwise your target (or the nearest enemy); sends your pet.", body = "#showtooltip\n" .. TARGET .. "\n/petattack\n/cast " .. HARM .. " {172}" },
		{ name = "Agony", desc = "Your Agony curse on your mouseover, otherwise your target.", body = "#showtooltip\n" .. TARGET .. "\n/cast " .. HARM .. " {980}" },
		{ name = "Fear", desc = "Fear your mouseover, otherwise your target.", body = harmCast(5782) },
		{ name = "Drain Soul", desc = "Drain Soul your mouseover, otherwise your target.", body = harmCast(1120) },
	},
	DRUID = {
		{ name = "Wrath", desc = "Targets the nearest enemy, starts attacking, Wrath.", body = nuke(5176) },
		{ name = "Moonfire", desc = "Moonfire your mouseover, otherwise your target (or the nearest enemy).", body = "#showtooltip\n" .. TARGET .. "\n/cast " .. HARM .. " {8921}" },
		{ name = "Claw", desc = "Shifts to Cat Form if you're in caster form, otherwise targets, attacks and Claws.", body = "#showtooltip\n/cast [noform] {768}\n" .. TARGET .. "\n/startattack\n/cast {1082}" },
		{ name = "Maul", desc = "Shifts to Bear Form if you're in caster form, otherwise attacks and Mauls.", body = "#showtooltip\n/cast [noform] {5487}\n" .. TARGET .. "\n/startattack\n/cast {6807}" },
		{ name = "Pounce", desc = "Pounce from Prowl, otherwise goes into Prowl.", body = "#showtooltip\n/cast [stealth] {9005}; {5215}" },
		{ name = "Rejuv Me", desc = "Leaves your form and casts Rejuvenation on your mouseover or friendly target, otherwise yourself.", body = "#showtooltip\n/cancelform\n/cast " .. HELP .. " {774}" },
		{ name = "Roots", desc = "Entangling Roots on your mouseover, otherwise your target.", body = harmCast(339) },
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
	return f
end

function M.ShowClass(token)
	token = token or (ns.ClassToken and ns.ClassToken())
	if not listWin then
		listWin = buildList()
	end
	local f = listWin
	f.token = token
	local mine = token == (ns.ClassToken and ns.ClassToken())
	local r, g, b = classColor(token)
	f.title:SetText(ns.T("MACRO_CLASS_TITLE"):format(className(token)))
	f.title:SetTextColor(r, g, b)
	f.hint:SetText(mine and ns.T("MACRO_HINT") or ns.T("MACRO_HINT_OTHER"):format(className(token)))
	local defs = M.ForClass(token)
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
			if M.Make(def, true) then
				say(ns.T("MACRO_MADE"):format(def.name))
			end
			M.ShowClass(token)
		end)
		row:Show()
	end
	for i = #defs + 1, #f.rows do
		f.rows[i]:Hide()
	end
	f.slots:SetText(slotText())
	f:SetHeight(72 + #defs * 48 + 52)
	f:Show()
	if classesWin and classesWin:IsShown() then
		classesWin.slots:SetText(slotText())
	end
	return f
end
