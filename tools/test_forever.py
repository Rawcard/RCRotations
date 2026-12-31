#!/usr/bin/env python3
"""WoW Forever check: run the whole addon on the camelot client for all nine
Forever classes, with the retail-style API Forever uses and secret values in
combat (target health, names, auras and cooldowns hidden from addons).

  pip install lupa
  python3 tools/test_forever.py

For each class and role: login, out-of-combat ticks, then a fight with secret
values (ticks, casts, auras, power, nameplates on, menu and windows open),
then leaving combat. Fails on any Lua error, and when no spell is suggested.
"""
import os
import sys

import lupa.luajit21 as lupa_mod

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CLASSES = [("WARRIOR", 1), ("PALADIN", 2), ("HUNTER", 3), ("ROGUE", 4), ("PRIEST", 5),
           ("SHAMAN", 7), ("MAGE", 8), ("WARLOCK", 9), ("DRUID", 11)]

RUN = r"""
NO_SECRETS = NO_SECRETS_WANTED
local ns = {}
local files = {}
for line in io.lines(ADDON_DIR .. "/RCRotations_Camelot.toc") do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then files[#files + 1] = line end
end
for _, f in ipairs(files) do
	local chunk = assert(loadfile(ADDON_DIR .. "/" .. f))
	local ok, err = pcall(chunk, "RCRotations", ns)
	if not ok then error("LOAD " .. f .. ": " .. tostring(err)) end
end
assert(ns.GAME == "forever", "camelot client must be detected as WoW Forever (got " .. tostring(ns.GAME) .. ")")

local function fire(ev, ...)
	for _, f in ipairs(ALLFRAMES) do
		local fn = f.scripts.OnEvent
		if fn and (not f.events or f.events[ev]) then
			local ok, err = pcall(fn, f, ev, ...)
			if not ok then error("EVENT " .. ev .. ": " .. tostring(err)) end
		end
	end
end
local function update(dt)
	local due = TIMERS
	TIMERS = {}
	for _, fn in ipairs(due) do
		local ok, err = pcall(fn)
		if not ok then error("timer: " .. tostring(err)) end
	end
	for _, f in ipairs(ALLFRAMES) do
		local fn = f.scripts.OnUpdate
		if fn then
			local ok, err = pcall(fn, f, dt)
			if not ok then error("OnUpdate: " .. tostring(err)) end
		end
	end
end
local function step(label, fn, ...)
	local ok, err = pcall(fn, ...)
	if not ok then error(label .. ": " .. tostring(err)) end
end

fire("ADDON_LOADED", "RCRotations")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
for _, fn in ipairs(TIMERS) do step("timer", fn) end
TIMERS = {}

-- the class knows every spell its lists use; put them on the action bars
local classKey = ({ WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" })[CLASS_FILE]
local book = ns.Spell and ns.Spell[classKey]
assert(type(book) == "table", "no spell table for " .. CLASS_FILE)
local slot = 0
for _, id in pairs(book) do
	if type(id) == "number" and id > 0 then
		KNOWN[id] = true
		if slot < 60 then slot = slot + 1; ACTION[slot] = id end
	end
end
-- ...and every spell its bundled WoWSims Forever rotations use (in game, every
-- rank shares a name and the addon uses the rank you have)
local bundled = ns.SimData and ns.SimData.specs and ns.SimData.specs[CLASS_FILE]
for _, rot in ipairs(bundled and bundled[0] or {}) do
	for _, it in ipairs(rot.list or {}) do
		if it.id and not KNOWN[it.id] then
			KNOWN[it.id] = true
			if slot < 120 then slot = slot + 1; ACTION[slot] = it.id end
		end
	end
end
if ns.API and ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
if ns.GlowInvalidate then pcall(ns.GlowInvalidate) end
fire("ACTIONBAR_SLOT_CHANGED", 0)
for i = 1, 20 do update(0.05) end

local report = { roles = {} }
local function suggest()
	local q = ns.BuildQueue and ns.BuildQueue() or {}
	return q[1]
end

local roles = {}
local seen = {}
for i = 1, 8 do
	local r = ns.db.role or "damage"
	if seen[r] then break end
	seen[r] = true
	roles[#roles + 1] = r
	step("CycleRole", ns.CycleRole)
end

NOW = 1000
for _, role in ipairs(roles) do
	ns.db.role = role
	if ns.InvalidateTick then ns.InvalidateTick() end
	-- out of combat, no target
	COMBAT, TARGET = false, false
	step("tick idle " .. role, ns.Tick)
	-- pull: target, then combat with secret values
	TARGET = true
	fire("PLAYER_TARGET_CHANGED")
	step("tick target " .. role, ns.Tick)
	COMBAT = true
	fire("PLAYER_REGEN_DISABLED")
	fire("PLAYER_ENTER_COMBAT")
	local hits = 0
	for t = 1, 40 do
		NOW = NOW + 0.25
		step("tick combat " .. role, ns.Tick)
		update(0.25)
		local id = suggest()
		if id then
			hits = hits + 1
			if t % 6 == 0 then
				fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-1", id)
				fire("UNIT_SPELLCAST_SENT", "player", "Bandit", "Cast-1", id)
			end
		end
		if t % 5 == 0 then
			fire("UNIT_AURA", "target")
			fire("UNIT_AURA", "player")
			fire("UNIT_POWER_UPDATE", "player", "MANA")
			fire("UNIT_HEALTH", "target")
		end
		if t == 10 then
			fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
			fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
		end
	end
	report.roles[role] = hits
	local flashed = false
	for i = 1, 60 do
		local b = BUTTONS[i]
		for _, f in pairs(b and rawget(b, "RCRFlash") or {}) do
			if f.shown then flashed = true end
		end
	end
	report.flash = (report.flash or 0) + (flashed and 1 or 0)
	COMBAT = false
	fire("PLAYER_REGEN_ENABLED")
	fire("PLAYER_LEAVE_COMBAT")
	step("tick after combat " .. role, ns.Tick)
end

-- features: nameplates in and out of combat, menu, windows, what's new
step("plates on", SlashCmdList.RCROT, "plates")
COMBAT = true
NOW = NOW + 1
update(0.6)
fire("NAME_PLATE_UNIT_ADDED", "nameplate2")
fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
COMBAT = false
fire("PLAYER_REGEN_ENABLED")
update(0.6)
-- hostility itself hidden (secret boolean): bars fade through SetAlphaFromBoolean
SECRET_BOOLS, COMBAT = true, true
update(0.6)
fire("NAME_PLATE_UNIT_ADDED", "nameplate1")
local p1 = PLATES_LIST[1].UnitFrame
assert((p1.fromBool or 0) > 0, "secret hostility: Blizzard plate faded with SetAlphaFromBoolean")
local p3 = PLATES_LIST[3].unitFrame.Health
assert((p3.fromBool or 0) > 0, "secret hostility: ElvUI plate bar faded with SetAlphaFromBoolean")
SECRET_BOOLS, COMBAT = false, false
fire("PLAYER_REGEN_ENABLED")
update(0.6)
assert(PLATES_LIST[1].UnitFrame.alpha == 0, "out of combat: enemy plate hidden (bar, level, health text, icons)")
assert(CVARS.nameplateMaxDistance == "60", "names seen from further away (nameplateMaxDistance 60)")
do -- a mob someone else tagged: purple, not grey (grey reads as dead)
	local wasTap, wasSel = UnitIsTapDenied, UnitSelectionColor
	UnitIsTapDenied = function() return true end
	local r, g, b = ns.Plates.NameColor("nameplate1")
	assert(r == ns.Plates.TAPPED[1] and g == ns.Plates.TAPPED[2] and b == ns.Plates.TAPPED[3], "tagged mob: purple name")
	UnitIsTapDenied = function() return false end
	UnitSelectionColor = function() return 0.5, 0.5, 0.5 end -- the game's grey
	r, g, b = ns.Plates.NameColor("nameplate1")
	assert(r == ns.Plates.TAPPED[1], "tagged mob (game's grey): purple name")
	UnitSelectionColor = function() return 1, 0, 0 end
	r, g, b = ns.Plates.NameColor("nameplate1")
	assert(r == 1 and g == 0 and b == 0, "hostile mob: red name")
	UnitIsTapDenied, UnitSelectionColor = wasTap, wasSel
end
assert(PLATES_LIST[1].rcrName and PLATES_LIST[1].rcrName.shown, "out of combat: the enemy name still shows")
local eq = PLATES_LIST[3].unitFrame.QuestIcons
local elvName = PLATES_LIST[3].rcrName
assert(elvName, "ElvUI plate: our name")
local function onTop(r) local p = r.pts[#r.pts]; return p and p[1] == "BOTTOMLEFT" and p[2] == elvName and p[3] == "TOP" end
assert(onTop(eq.Default), "ElvUI quest \"!\" icon in the row above the name")
local softF = PLATES_LIST[3].unitFrame.SoftTargetFrame
local elvLevel = PLATES_LIST[3].rcrLevel
assert(elvLevel and elvLevel.shown and elvLevel.text == "60", "mob level left of the name, got " .. tostring(elvLevel and elvLevel.text))
assert(elvLevel.pts[1][1] == "RIGHT" and elvLevel.pts[1][2] == elvName, "level sits just left of the name")
assert(onTop(eq.Item), "ElvUI quest item icon in the row above the name")
local soft = PLATES_LIST[3].unitFrame.SoftTargetFrame
local last = soft.pts[#soft.pts]
assert(onTop(soft), "loot marker (SoftTargetFrame) in the row above the name")
assert(eq.Default.pts[#eq.Default.pts][4] ~= eq.Item.pts[#eq.Item.pts][4], "icons side by side in the row, not stacked")
-- level hidden in combat on a plate that just came up: no stale level from the plate's last mob
do
	local wasL, wasC = UnitLevel, UnitClassification
	UnitLevel = function() return secret(60) end
	PLATES_LIST[3].rcrLevelFresh = true
	pcall(ns.Plates.Apply)
	UnitLevel = function() return -1 end
	UnitClassification = function() return "elite" end
	PLATES_LIST[3].rcrLevelFresh = true
	pcall(ns.Plates.Apply)
	PLATE_LEVEL = elvLevel.text
	assert(elvLevel.text == "??+", "boss-level elite shows ??+, got " .. tostring(elvLevel.text))
	UnitLevel, UnitClassification = wasL, wasC
	pcall(ns.Plates.Apply)
end
assert(not ns.Plates.lastError, "no error laying out icons: " .. tostring(ns.Plates.lastError))
-- Questie skips a mob whose GUID is hidden: its quest lines are added by name
do
	local lines = {}
	local tip = { shown = true }
	function tip:IsShown() return self.shown end
	function tip:NumLines() return #lines end
	function tip:GetName() return "QTestTip" end
	function tip:AddLine(t) lines[#lines + 1] = t; _G["QTestTipTextLeft" .. #lines] = { GetText = function() return t end } end
	function tip:Show() end
	tip:AddLine("Southsea Dock Worker")
	local wasLoader, wasGUID, wasName = QuestieLoader, UnitGUID, UnitName
	local QT = { lookupByKey = { m_7857 = {} } }
	function QT.GetTooltip(key) if key == "m_7857" then return { "Pirate Hats Ahoy!", "   6/20 Southsea Pirate Hat" } end end
	local DB = { QueryNPCSingle = function(id, f) if id == 7857 and f == "name" then return "Southsea Dock Worker" end end }
	QuestieLoader = { ImportModule = function(_, n) if n == "QuestieTooltips" then return QT elseif n == "QuestieDB" then return DB end end }
	UnitGUID = function(u) if u == "mouseover" then return secret("Creature-0-1-1-1-7857-0") end return "Player-1" end
	UnitName = function(u) if u == "mouseover" then return secret("Southsea Dock Worker") end return "Rob" end
	assert(ns.Plates.AddQuestieLines(tip), "hidden GUID: Questie's lines added by name")
	assert(lines[2] == "Pirate Hats Ahoy!" and lines[3] == "   6/20 Southsea Pirate Hat", "Questie's lines in order")
	assert(not ns.Plates.AddQuestieLines(tip) and #lines == 3, "no doubled lines")
	UnitGUID = function(u) return "Creature-0-1-1-1-7857-0" end
	lines = { "Southsea Dock Worker" }
	assert(not ns.Plates.AddQuestieLines(tip), "readable GUID: Questie does it itself")
	QuestieLoader, UnitGUID, UnitName = wasLoader, wasGUID, wasName
end
-- plates slipping back to short range (Mount Hyjal, Winterspring): the
-- distance is typed in again every 10 seconds out of combat, 59 then 60
do
	local wasHide = ns.db.hidePlates
	ns.db.hidePlates = true
	COMBAT = false
	CVARS.nameplateMaxDistance = "60"
	local n = ns.Plates.nudges
	assert(ns.Plates.Nudge() == true and CVARS.nameplateMaxDistance == "59", "distance nudged to 59")
	update(0.2)
	assert(CVARS.nameplateMaxDistance == "60" and ns.Plates.nudges == n + 1, "and straight back to 60")
	assert(CVARS.nameplateShowEnemies ~= "0", "enemy plates stay on (no flicker)")
	COMBAT = true
	assert(ns.Plates.Nudge() == false and CVARS.nameplateMaxDistance == "60", "not in combat")
	COMBAT = false
	ns.db.hidePlates = false
	assert(ns.Plates.Nudge() == false, "not with name-only plates off")
	ns.db.hidePlates = wasHide
	assert(ns.Plates.NUDGE_EVERY == 10, "every 10 seconds")
end
-- /rcr platereach: counts enemy plates at 30, 40, 50 and 60 yards
do
	local wasGet, wasCan, wasHide = C_NamePlate.GetNamePlates, UnitCanAttack, ns.db.hidePlates
	ns.db.hidePlates = true
	COMBAT = false
	local mobs = { 25, 35, 45, 55 }
	local plates = {}
	for i, d in ipairs(mobs) do plates[i] = { namePlateUnitToken = "nameplate" .. i, d = d } end
	local cap = 99
	C_NamePlate.GetNamePlates = function()
		local out, reach = {}, math.min(tonumber(CVARS.nameplateMaxDistance) or 0, cap)
		for _, p in ipairs(plates) do if p.d <= reach then out[#out + 1] = p end end
		return out
	end
	UnitCanAttack = function() return true end
	local got
	assert(ns.Plates.ReachTest(function(c) got = c end), "platereach starts")
	for _ = 1, 5 do update(1.6) end
	update(0.2)
	assert(got and got[1] == 1 and got[2] == 2 and got[3] == 3 and got[4] == 4, "plates counted at 30/40/50/60")
	assert(CVARS.nameplateMaxDistance == "60" and not ns.Plates.reachRunning, "distance put back to 60 (" .. tostring(CVARS.nameplateMaxDistance) .. " " .. tostring(ns.Plates.reachRunning) .. ")")
	-- the game stopping at 40 shows as no more plates past 40
	cap, got = 40, nil
	ns.Plates.ReachTest(function(c) got = c end)
	for _ = 1, 5 do update(1.6) end
	assert(got and got[2] == 2 and got[4] == 2, "a 40-yard cap shows")
	-- hidden unit tokens (WoW Forever): fall back to the unit frame's, or count the plate anyway
	cap, got = 99, nil
	plates[1].namePlateUnitToken = NEWSECRET("nameplate1")
	plates[1].UnitFrame = { unit = "nameplate1" }
	plates[2].namePlateUnitToken = NEWSECRET("nameplate2")
	ns.Plates.ReachTest(function(c) got = c end)
	for _ = 1, 5 do update(1.6) end
	assert(got and got[1] == 1 and got[4] == 4, "plates with hidden unit tokens are counted")
	C_NamePlate.GetNamePlates, UnitCanAttack, ns.db.hidePlates = wasGet, wasCan, wasHide
end
-- hidden plates are click-through (Questie tooltips), and put back when plates are shown
do
	local ct = false
	C_NamePlate.GetNamePlateEnemyClickThrough = function() return ct end
	C_NamePlate.SetNamePlateEnemyClickThrough = function(v) ct = v end
	local wasC = COMBAT
	COMBAT = false
	ns.Plates.Apply()
	assert(ct == false, "name-only plates: names stay clickable (through walls)")
	ns.db.plateClickThrough = true
	ns.Plates.Apply()
	assert(ct == true, "/rcr plateclick: click-through")
	ns.db.plateClickThrough = nil
	ns.Plates.Apply()
	assert(ct == false, "clickable again, setting put back")
	COMBAT = wasC
	-- the nameplate tooltip (hidden GUID) is swapped for the mob's normal tooltip
	local set = {}
	local wasTip, wasTimer = GameTooltip, C_Timer
	GameTooltip = { IsShown = function() return true end, SetUnit = function(_, u) set[#set + 1] = u end }
	C_Timer = { After = function(_, fn) fn() end }
	local wasUE = UnitExists
	UnitExists = function(u) return u == "mouseover" or wasUE(u) end
	ns.Plates.OnUnitTooltip(GameTooltip, { guid = secret("Creature-0-0-0-0-898-0") })
	assert(set[1] == "mouseover", "nameplate tooltip swapped for the normal one")
	ns.Plates.OnUnitTooltip(GameTooltip, { guid = "Creature-0-0-0-0-898-0" })
	assert(#set == 1, "a readable tooltip is left alone")
	GameTooltip, C_Timer, UnitExists = wasTip, wasTimer, wasUE
end
local qi = PLATES_LIST[1].UnitFrame.QuestIcon
assert(qi.pts[1] and qi.pts[1][2] == PLATES_LIST[1].rcrName and qi.pts[1][1] == "BOTTOMLEFT", "quest icon above the name")
-- the game anchors it back to the bar: it comes back beside the name
qi:SetPoint("LEFT", PLATES_LIST[1].UnitFrame.healthBar, "RIGHT", 4, 0)
assert(qi.pts[#qi.pts][2] == PLATES_LIST[1].rcrName, "quest icon stays above the name when the game moves it")
-- the game resets the plate's alpha (range, target change): it stays hidden
PLATES_LIST[1].UnitFrame:SetAlpha(1)
assert(PLATES_LIST[1].UnitFrame.alpha == 0, "plate stays hidden when the game sets its alpha again")
do
	local was, wasPrint = C_NamePlate.GetNamePlateForUnit, ns.Print
	local lines = {}
	ns.Print = function(t) lines[#lines + 1] = tostring(t) end
	for _, i in ipairs({ 1, 3 }) do
		C_NamePlate.GetNamePlateForUnit = function() return PLATES_LIST[i] end
		step("platecheck", SlashCmdList.RCROT, "platecheck")
	end
	C_NamePlate.GetNamePlateForUnit, ns.Print = was, wasPrint
	PLATECHECK = table.concat(lines, "\n")
end
step("plates off", SlashCmdList.RCROT, "plates")
update(0.6)
assert(PLATES_LIST[1].UnitFrame.alpha == 1, "option off: plate back")
assert(CVARS.nameplateMaxDistance == "41", "option off: your own nameplate distance back")
assert(#qi.pts == 1 and qi.pts[1][2] == PLATES_LIST[1].UnitFrame.healthBar, "option off: quest icon back where the game put it")
assert(eq.Default.pts[1][2] == eq and eq.Item.pts[1][2] == eq, "option off: ElvUI quest icons back (centered on their frame when the anchor couldn't be read)")
-- range detector: yards to the target from in-range answers
step("range", function()
	local wasInfo, wasRange, wasHarm, wasCID = C_Spell.GetSpellInfo, C_Spell.IsSpellInRange, C_Spell.IsSpellHarmful, CheckInteractDistance
	local RANGES = { 5, 20, 30, 40 }
	local function rangeOf(id) return RANGES[id % 4 + 1] end
	C_Spell.GetSpellInfo = function(id)
		local i = wasInfo(id)
		if i then i.maxRange = rangeOf(id) end
		return i
	end
	C_Spell.IsSpellHarmful = function() return true end
	C_Spell.IsSpellInRange = function(id) return YARDS <= rangeOf(id) end
	CheckInteractDistance = function(_, i) return YARDS <= (i == 3 and 9 or i == 2 and 10 or 28) end
	ns.Range.Invalidate()
	for _, y in ipairs({ 3, 12, 22, 35, 70 }) do
		YARDS = y
		local lo, hi = ns.Range.Band("target")
		assert(lo, "range: no band at " .. y .. " yd")
		assert(lo <= y and (not hi or y <= hi), ("range: %d yd shown as %s"):format(y, tostring(ns.Range.Text(lo, hi))))
		RANGE_SEEN = (RANGE_SEEN or "") .. y .. "=" .. ns.Range.Text(lo, hi) .. " "
		local c = ns.Range.Color(lo, hi)
		local want = y <= 5 and "green" or y <= 40 and "yellow" or "red"
		local got = c[1] < 0.5 and "green" or c[2] > 0.5 and c[2] < 0.9 and "yellow" or c[2] < 0.5 and "red" or "white"
		assert(got == want, ("range: %d yd colored %s, wanted %s"):format(y, got, want))
	end
	-- yards above the enemy names
	YARDS = 22
	ns.Range.RefreshPlates()
	local fs = PLATES_LIST[1].rcrYards
	assert(fs and fs.shown, "range: yards above the enemy nameplate")
	assert(fs.pts[#fs.pts][2] == PLATES_LIST[1].rcrName or not (PLATES_LIST[1].rcrName and PLATES_LIST[1].rcrName.shown), "range: yards sit just above the enemy name")
	PLATE_YARDS = fs.text
	-- past spell range: the plate's size (the game shrinks far plates)
	do
		ns.Range.ApplyCVars()
		assert(CVARS.nameplateMinScaleDistance == "60" and CVARS.nameplateMinScale == "0.7", "range: plate scale settings applied")
		local p = PLATES_LIST[1]
		local wasMax = CVARS.nameplateMaxDistance
		CVARS.nameplateMaxDistance = "60"
		local wasPlate = C_NamePlate.GetNamePlateForUnit
		C_NamePlate.GetNamePlateForUnit = function() return p end
		local function sizeAt(y)
			local f = math.max(0, math.min(1, (y - 10) / 50))
			return 20 * (1 - 0.3 * f)
		end
		p.GetHeight = function() return sizeAt(YARDS) end
		YARDS = 3
		local lo, hi, est = ns.Range.Measure("target")
		assert(est == nil, "range: in melee the spells answer, not the plate")
		YARDS = 45
		lo, hi, est = ns.Range.Measure("target")
		assert(lo == 40 and hi == 60, "range: 45 yd with a nameplate: 40-60 (" .. tostring(ns.Range.Text(lo, hi)) .. ")")
		for _, y in ipairs({ 45, 52, 58 }) do
			YARDS = y
			lo, hi, est = ns.Range.Measure("target")
			assert(est and math.abs(est - y) < 1, ("range: %d yd from the plate size, got %s"):format(y, tostring(est)))
		end
		ns.Range.RefreshPlates()
		PLATE_EST = p.rcrYards and p.rcrYards.text
		assert(PLATE_EST == "~58 yd", "range: plate shows ~58 yd, got " .. tostring(PLATE_EST))
		p.GetHeight = nil
		C_NamePlate.GetNamePlateForUnit = wasPlate
		CVARS.nameplateMaxDistance = wasMax
		ns.db.rangeCal = nil
	end
	-- range-check items add checkpoints: a tighter range out of combat, none in combat
	local wasItem = C_Item
	C_Item = { IsItemInRange = function(id)
		for _, it in ipairs(ns.Range.HARM_ITEMS) do if it[1] == id then return YARDS <= it[2] end end
	end }
	YARDS = 22
	local lo, hi = ns.Range.Band("target")
	assert(lo == 20 and hi == 25, "range: items narrow 22 yd to 20-25, got " .. tostring(ns.Range.Text(lo, hi)))
	YARDS = 3.5
	lo, hi = ns.Range.Band("target")
	assert(lo == 3 and hi == 4, "range: items narrow 3.5 yd to 3-4, got " .. tostring(ns.Range.Text(lo, hi)))
	ITEM_YARDS = ns.Range.Text(lo, hi)
	COMBAT = true
	C_Item.IsItemInRange = function() error("item range check in combat") end
	YARDS = 22
	lo, hi = ns.Range.Band("target")
	assert(lo == 20 and hi == 28 or lo == 20 and hi == 30, "range: in combat, spells only: " .. tostring(ns.Range.Text(lo, hi)))
	COMBAT = false
	C_Item = wasItem
	-- a target with a nameplate is within the nameplate distance, even in combat
	do
		local wasPlate, wasMax = C_NamePlate.GetNamePlateForUnit, CVARS.nameplateMaxDistance
		CVARS.nameplateMaxDistance = "60"
		C_NamePlate.GetNamePlateForUnit = function() return PLATES_LIST[1] end
		YARDS = 50
		local lo, hi = ns.Range.Band("target")
		assert(lo == 40 and hi == 60, "range: nameplate caps it at 60, got " .. tostring(ns.Range.Text(lo, hi)))
		C_NamePlate.GetNamePlateForUnit = function() return nil end
		lo, hi = ns.Range.Band("target")
		assert(lo == 40 and hi == nil, "range: no nameplate, no cap")
		C_NamePlate.GetNamePlateForUnit, CVARS.nameplateMaxDistance = wasPlate, wasMax
	end
	-- in combat the game may hide the answers: no error, no made-up number
	C_Spell.IsSpellInRange = function() return secret(true) end
	CheckInteractDistance = function() return secret(true) end
	ns.Range.Invalidate()
	local lo = ns.Range.Band("target")
	assert(lo == nil, "range: hidden answers give no band")
	ns.Range.Refresh()
	assert(not ns.Range.label or not ns.Range.label.shown, "range: label hidden when unknown")
	C_Spell.IsSpellInRange = function(id) return YARDS <= rangeOf(id) end
	CheckInteractDistance = function(_, i) return YARDS <= (i == 3 and 9 or i == 2 and 10 or 28) end
	YARDS = 22
	ns.Range.Invalidate()
	ns.Range.Refresh()
	assert(ns.Range.label and ns.Range.label.shown, "range: label shows on the main icon")
	local was = ns.Print
	ns.Print = function() end
	SlashCmdList.RCROT("range")
	ns.Print = was
	C_Spell.GetSpellInfo, C_Spell.IsSpellInRange, C_Spell.IsSpellHarmful, CheckInteractDistance = wasInfo, wasRange, wasHarm, wasCID
	ns.Range.Invalidate()
end)
-- gathering / treasure tracking reminders left of the main icon
step("tracking", function()
	local T = ns.Tracking
	T.Attach()
	local active = {}
	local wasMM = C_Minimap
	if type(C_Minimap) ~= "table" then C_Minimap = {} end
	local wasN, wasI = C_Minimap.GetNumTrackingTypes, C_Minimap.GetTrackingInfo
	local types = { { name = "Find Minerals", spellID = 2580 }, { name = "Find Herbs", spellID = 2383 }, { name = "Find Treasure", spellID = 2481 } }
	C_Minimap.GetNumTrackingTypes = function() return #types end
	C_Minimap.GetTrackingInfo = function(i)
		local t = types[i]
		return { name = t.name, spellID = t.spellID, active = active[t.spellID] == true, texture = 136025 }
	end
	KNOWN[2580], KNOWN[2481] = true, true
	local wasC = COMBAT
	COMBAT = false
	local function shown()
		local out = {}
		for i = 1, 2 do
			local b = _G["RCRotationsTracking" .. i]
			if b and b.shown then out[#out + 1] = b.spellID end
		end
		return table.concat(out, ",")
	end
	T.Refresh()
	assert(shown() == "2580,2481", "both reminders when nothing is tracked, got " .. shown())
	local h = RCRotationsTrackingHolder
	local hp = h.pts[#h.pts]
	assert(hp[1] == "TOPRIGHT" and hp[2] == UIParent and hp[3] == "BOTTOMLEFT" and hp[4] == ns.UI.slots[1]:GetLeft() and hp[5] == ns.UI.slots[1]:GetTop(), "column at the main icon's left edge, not anchored to the HUD")
	local b2 = RCRotationsTracking2
	assert(b2.pts[1][1] == "TOPRIGHT" and b2.pts[1][5] == -25, "second reminder right under the first")
	-- the turned-off tracking flashes on the action bars
	local tSlot, tWas = next(ACTION)
	ACTION[tSlot] = 2481
	ns.GlowFetch(true, true)
	local flashed, wasGT = nil, ns.GlowTrack
	ns.GlowTrack = function(l) flashed = table.concat(l or {}, ","); return wasGT(l) end
	ns.Tick()
	ns.GlowTrack = wasGT
	TRACK_FLASH = tostring(flashed)
	assert(flashed and (","..flashed..","):find(",2481,") and (","..flashed..","):find(",2580,"), "turned-off tracking flashes on the bars, flashed: " .. TRACK_FLASH)
	assert(#ns.GlowDebug(2481) > 0, "Find Treasure has a bar button to flash")
	ACTION[tSlot] = tWas
	ns.GlowFetch(true, true)
	active[2580] = true
	T.Refresh()
	assert(shown() == "2481", "minerals on: only the treasure reminder, got " .. shown())
	active[2481] = true
	T.Refresh()
	assert(shown() == "", "everything on: no reminders, got " .. shown())
	active[2580] = nil
	ns.db.showTracking = false
	T.Refresh()
	assert(shown() == "", "/rcr tracking off hides them")
	ns.db.showTracking = nil
	COMBAT = true
	T.Refresh()

	COMBAT = wasC
	KNOWN[2580], KNOWN[2481] = nil, nil
	C_Minimap.GetNumTrackingTypes, C_Minimap.GetTrackingInfo = wasN, wasI
	C_Minimap = wasMM
	T.Refresh()
end)
-- flash colors window: presets, your own colors, the second-spell flash
step("flash colors", function()
	local r, g, b = ns.FlashColor("next")
	assert(r == 1 and g == 1 and b == 0, "default main flash is yellow")
	if not ns.optSerial then ns.ToggleOptions(); ns.ToggleOptions() end
	local opts = _G["RCRotationsOptions" .. ns.optSerial]
	local wasShown = opts.shown
	opts:Show()
	ns.ColorMenu.Toggle()
	assert(RCRotationsColorMenu and RCRotationsColorMenu.shown, "/rcr colors opens the window")
	local p = RCRotationsColorMenu.pts[#RCRotationsColorMenu.pts]
	assert(p[1] == "TOPLEFT" and p[2] == opts and p[3] == "TOPRIGHT", "opens to the right of the options window")
	if not wasShown then opts:Hide() end
	ns.ColorMenu.ApplyPreset({ name = "Fire & Ice", next = { 1, 0, 0 }, second = { 0, 0.5, 1 }, track = { 1, 0.5, 0 } })
	r, g, b = ns.FlashColor("next")
	assert(r == 1 and g == 0 and b == 0, "Fire & Ice: main flash red")
	r, g, b = ns.FlashColor("track")
	assert(r == 1 and g == 0.5, "Fire & Ice: tracking orange")
	ns.ColorMenu.ApplyPreset({ name = "Default" })
	r, g, b = ns.FlashColor("next")
	assert(r == 1 and g == 1 and b == 0, "Default preset puts yellow back")
	-- pick "Tracking", then the green palette color: tracking flashes green
	local f = RCRotationsColorMenu
	f.swatches.track:GetScript("OnClick")(f.swatches.track)
	f.palette[13]:GetScript("OnClick")(f.palette[13])
	r, g, b = ns.FlashColor("track")
	assert(r == 0 and g == 1 and b == 0, "palette: tracking now green")
	r, g, b = ns.FlashColor("next")
	assert(r == 1 and g == 1 and b == 0, "palette changed only the picked flash")
	-- the blue slider moves just the blue part
	f.sliders[3]:GetScript("OnValueChanged")(f.sliders[3], 255)
	r, g, b = ns.FlashColor("track")
	assert(r == 0 and g == 1 and b == 1, "blue slider: tracking now cyan")
	ns.ColorMenu.ApplyPreset({ name = "Default" })
	ns.ColorMenu.Toggle()
	SlashCmdList.RCROT("colors")
	SlashCmdList.RCROT("colors")
	-- the second spell flashes in its own color
	local seen
	local wasGS = ns.GlowSecond
	ns.GlowSecond = function(id) seen = id; return wasGS(id) end
	if ns.InvalidateTick then ns.InvalidateTick() end
	ns.Tick()
	ns.GlowSecond = wasGS
	SECOND_FLASH = tostring(seen)
end)
step("menu", ns.ToggleOptions)
-- the Extra and Info pages scroll, and the links card sits below the commands
step("options pages scroll", function()
	local f = _G["RCRotationsOptions" .. ns.optSerial]
	assert(f and f.ShowTab, "options window built")
	f.ShowTab("extra")
	assert(RCRotationsExtraScroll.shown and not RCRotationsInfoScroll.shown, "Extra page in its scroll frame")
	f.ShowTab("info")
	assert(RCRotationsInfoScroll.shown and not RCRotationsExtraScroll.shown, "Info page in its scroll frame")
	ns.RefreshOptions()
	f.ShowTab("general")
end)
step("refresh menu", ns.RefreshOptions or function() end)
step("what's new", ns.ShowWhatsNew)
step("class macros", function()
	-- a macro list like the game's
	local macros = {}
	GetMacroIndexByName = function(n) for i, m in ipairs(macros) do if m.name == n then return i end end return 0 end
	GetNumMacros = function() local a, c = 0, 0 for _, m in ipairs(macros) do if m.char then c = c + 1 else a = a + 1 end end return a, c end
	CreateMacro = function(n, icon, body, perChar) macros[#macros + 1] = { name = n, body = body, char = perChar } return #macros end
	EditMacro = function(i, n, icon, body) macros[i].body = body return i end
	PickupMacro = function() end
	MAX_CHARACTER_MACROS, MAX_ACCOUNT_MACROS = 18, 120
	ns.UI.options.navButtons.macros.scripts.OnClick(ns.UI.options.navButtons.macros)
	local cw = _G.RCRotationsMacroClasses
	assert(cw and cw.shown, "Class Macros opens the class list window")
	for _, token in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
		cw.buttons[token].scripts.OnClick(cw.buttons[token])
		local lw = _G.RCRotationsMacroList
		assert(lw and lw.shown and lw.token == token, "class button opens its macro list: " .. token)
		local names = {}
		for _, def in ipairs(ns.Macros.ForClass(token)) do
			assert(#def.name <= 16, "macro name too long: " .. def.name)
			assert(not names[def.name:lower()], token .. ": two macros named " .. def.name)
			names[def.name:lower()] = true
			local body, missing = ns.Macros.Body(def)
			assert(body, ("%s macro %s: spell %s not in the game, or text too long"):format(token, def.name, tostring(missing)))
			-- RCRotations' own: no ranks (the site's PvP ones use rank 1 on purpose)
			assert(def.source or not body:find("Rank"), "no ranks in macros: " .. def.name)
			-- Forever's Focus Cast Key is Shift and wins over [mod:shift]; the few that need Shift say so
			assert(def.shift or not body:find("mod:shift", 1, true), "no Shift in macros (Forever's Focus Cast Key): " .. def.name)
			assert(def.source or #ns.Macros.ForClass(token, ns.Macros.MINE) > 0, "picks")
		end
		-- sections: picks, Class-wide, specs, PvP; each section's button shows that section
		local secs = ns.Macros.Sections(token)
		assert(secs[1] == ns.Macros.MINE and secs[2] == "Class-wide" and #secs == 9, token .. " sections: " .. table.concat(secs, ", "))
		local all = #ns.Macros.ForClass(token, ns.Macros.MINE)
		for i = 2, #secs do all = all + #ns.Macros.ForClass(token, secs[i]) end
		assert(all == #ns.Macros.ForClass(token), token .. ": sections cover every macro")
		local tab
		for _, t in ipairs(lw.tabs) do if t:IsShown() and t.section == secs[4] then tab = t end end
		assert(tab, token .. ": a button for " .. secs[4])
		tab.scripts.OnClick(tab)
		assert(lw.section == secs[4] and lw.rows[1].def == ns.Macros.ForClass(token, secs[4])[1], token .. ": section button shows " .. secs[4])
	end
	-- Rob's caster macro
	local bolt = ns.Macros.ForClass("SHAMAN", ns.Macros.MINE)[1]
	local body = ns.Macros.Body(bolt)
	assert(body:find("#showtooltip") and body:find("/startattack") and body:find("/cast " .. ns.API.SpellName(403), 1, true), "Lightning Bolt macro: " .. body)
	-- focus macros: Focus Sheep and Focus Blind, Shift sets focus, falls back to target
	local function find(token, name) for _, d in ipairs(ns.Macros.ForClass(token)) do if d.name == name or d.title == name then return d end end end
	for _, fx in ipairs({ { "MAGE", "Focus Sheep", 118 }, { "ROGUE", "Focus Blind", 2094 }, { "WARLOCK", "Focus Fear", 5782 } }) do
		local d = assert(find(fx[1], fx[2]), "has " .. fx[2])
		local b = ns.Macros.Body(d)
		assert(b:find("/focus [mod:alt", 1, true) and b:find("/stopmacro [mod:alt]", 1, true), fx[2] .. ": Alt sets focus")
		assert(b:find("/cast [@focus,harm,nodead][] " .. ns.API.SpellName(fx[3]), 1, true), fx[2] .. ": casts on focus, else target: " .. b)
	end
	for _, token in ipairs({ "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }) do
		local sf = assert(find(token, "Set your focus, Ctrl to clear it"), token .. " has Set Focus")
		assert(sf.s == "Class-wide" and sf.source == "classicwowforever.com", token .. ": Set Focus is the site's, credited")
	end
	-- the site's 730 macros, every spec and PvP: druid Feral has Powershift, mage has Polymorph your focus
	local n = 0
	for _, list in pairs(ns.MacrosCWF) do n = n + #list end
	assert(n == 730, "all 730 macros from classicwowforever.com (" .. n .. ")")
	assert(find("DRUID", "Powershift into Cat Form").s == "Feral", "Feral macros under Feral")
	assert(find("MAGE", "Polymorph your focus").source, "mage focus sheep from the site")
	-- spells written by name ({Revive}) still work
	local rb = ns.Macros.Body({ name = "x", body = "/cast {Revive}" })
	assert(rb == "/cast Revive", "spell by name: " .. tostring(rb))
	local dl = ns.Macros.ShowClass("DRUID", false, "Class-wide")
	local total = #ns.Macros.ForClass("DRUID", "Class-wide")
	assert(total > ns.Macros.VISIBLE, "druid has more macros than fit")
	assert(dl.credit:GetText() ~= "", "credit line shown")
	local shown = 0
	for _, r in ipairs(dl.rows) do if r:IsShown() then shown = shown + 1 end end
	assert(shown == ns.Macros.VISIBLE, "10 rows at a time (" .. shown .. ")")
	dl.scripts.OnMouseWheel(dl, -1)
	assert(dl.offset == 3 and dl.rows[1].def == ns.Macros.ForClass("DRUID", "Class-wide")[4], "mouse wheel scrolls")
	for _ = 1, 20 do dl.scripts.OnMouseWheel(dl, -1) end
	assert(dl.rows[1].def == ns.Macros.ForClass("DRUID", "Class-wide")[total - ns.Macros.VISIBLE + 1], "scrolls to the last macro, no further")
	-- a macro that needs Shift says so
	ns.Macros.ShowClass("DRUID", false, "Restoration")
	local shiftRow
	for _, r in ipairs(dl.rows) do if r:IsShown() and r.def.shift then shiftRow = r end end
	assert(shiftRow and shiftRow.note:GetText() == ns.T("MACRO_SHIFT"), "Shift macro has a note")
	ns.Macros.ShowClass("MAGE", false, ns.Macros.MINE)
	assert(dl.offset == 0, "another class starts at the top")
	-- make one: per character by default, then Update
	COMBAT = false
	assert(ns.Macros.Make(bolt), "made the Lightning Bolt macro")
	assert(macros[1].char == true and macros[1].name == "Lightning Bolt", "made per character")
	assert(ns.Macros.State(bolt) == "made", "made macro can be updated")
	assert(ns.Macros.Make(bolt) and #macros == 1, "Update edits, doesn't add a second")
	-- one of your own with the same name: Replace, and Make all leaves it alone
	macros[#macros + 1] = { name = "Heal", body = "mine" }
	local before = #macros
	ns.Macros.MakeAll("SHAMAN", ns.Macros.MINE)
	assert(#macros == before + #ns.Macros.ForClass("SHAMAN", ns.Macros.MINE) - 2, "Make all made the rest, left your Heal alone")
	assert(macros[before].body == "mine", "your own Heal macro untouched")
	ns.db.macrosMade = nil
	assert(ns.Macros.State(bolt) == "taken", "a macro of yours: Replace")
	-- dragging a row makes the macro and picks it up
	local picked
	PickupMacro = function(i) picked = i end
	ns.Macros.ShowClass("MAGE", false, ns.Macros.MINE)
	local row = _G.RCRotationsMacroList.rows[1]
	row.scripts.OnDragStart(row)
	assert(picked and macros[picked] and macros[picked].name == row.def.name, "drag a macro onto your bars")
	-- clicking Make opens the game's macro window on that macro (character tab for character macros)
	local opened = {}
	MAX_ACCOUNT_MACROS = 120
	ShowMacroFrame = function()
		MacroFrame = { shown = true, IsShown = function(self) return self.shown end, Show = function(self) self.shown = true end,
			ChangeTab = function(self, t) opened.tab = t end, SelectMacro = function(self, i) opened.sel = i end }
	end
	local realCreate = CreateMacro
	CreateMacro = function(n, icon, body, perChar) macros[#macros + 1] = { name = n, body = body, char = perChar } return perChar and 120 + #macros or #macros end
	local realIndex = GetMacroIndexByName
	GetMacroIndexByName = function(n) for i, m in ipairs(macros) do if m.name == n then return m.char and 120 + i or i end end return 0 end
	local row2 = _G.RCRotationsMacroList.rows[2]
	picked = nil
	row2.btn.scripts.OnClick(row2.btn)
	local made = GetMacroIndexByName(row2.def.name)
	assert(made > 120, "made as a character macro")
	assert(MacroFrame and MacroFrame.shown, "Make opens the macro window")
	assert(opened.tab == 2 and opened.sel == made - 120, ("macro window on the character tab, this macro selected (%s, %s)"):format(tostring(opened.tab), tostring(opened.sel)))
	assert(not picked, "Make doesn't stick the macro on your cursor")
	CreateMacro, GetMacroIndexByName, MacroFrame, ShowMacroFrame = realCreate, realIndex, nil, nil
	cw:Hide(); _G.RCRotationsMacroList:Hide()
end)
step("what's new: Discord feedback button", function()
	local n = ns.ShowWhatsNew()
	assert(n.discordBtn, "Discord button on the What's new window")
	n.discordBtn.scripts.OnClick(n.discordBtn)
	local c = RCRotationsCopyLink
	assert(c and c.url == "https://discord.gg/NZSgKG4ytX", "Discord button shows the RCRotations Discord link (" .. tostring(c and c.url) .. ")")
	-- beside the What's new window, not on top of it
	local p = c.pts and c.pts[#c.pts]
	assert(p and p[1] == "TOPLEFT" and p[2] == n and p[3] == "TOPRIGHT", "copy box lines up to the right of What's new")
	c:Hide()
end)
step("copy link", ns.ShowCopyLink)
step("close menu", ns.ToggleOptions)
-- finding other addons' buttons walks every frame in the UI: with thousands of
-- frames (ElvUI) that has to go 2 ms at a time ("script ran too long"), and a
-- bar change must not start a walk at all
step("button search in pieces", function()
	local wasEnum, wasClock, wasTimers = EnumerateFrames, debugprofilestop, TIMERS
	local frames = {}
	for i = 1, 5000 do frames[i] = { n = i } end
	local calls, t = 0, 0
	EnumerateFrames = function(f)
		calls = calls + 1
		if not f then return frames[1] end
		return frames[f.n + 1]
	end
	debugprofilestop = function() t = t + 0.01 return t end -- 0.01 ms a call
	TIMERS = {}
	ns.GlowFetch(true) -- a bar change
	assert(calls == 0, "a bar change walked every frame (" .. calls .. ")")
	ns.GlowFetch(true, true) -- a full scan
	local first = calls
	assert(first > 0 and first < 5000, "the walk didn't stop for the frame (" .. first .. " frames in one go)")
	local rounds = 0
	while #TIMERS > 0 and rounds < 200 do
		local due = TIMERS
		TIMERS = {}
		for _, fn in ipairs(due) do fn() end
		rounds = rounds + 1
	end
	assert(calls >= 5000 and rounds > 1, "the walk finished over several frames (" .. calls .. " frames, " .. rounds .. " rounds)")
	EnumerateFrames, debugprofilestop, TIMERS = wasEnum, wasClock, wasTimers
end)
-- buff reminders (Forever list): checked out of combat, held through combat
step("buffs", function()
	COMBAT, AURAS_SECRET = false, false
	AURAS.player = {}
	local m = ns.Buffs.Missing()
	report.buffs = #m
	BUFFS_SEEN = {}
	for i, id in ipairs(m) do BUFFS_SEEN[i] = id end
	-- in combat (buffs hidden): the reminders from before the fight stay up
	COMBAT, AURAS_SECRET = true, true
	local during = ns.Buffs.Missing()
	if #during ~= #m then error("buff reminders went away in combat: " .. #m .. " before, " .. #during .. " during") end
	if #m > 0 then
		-- casting one clears it, even though the buff itself can't be seen
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-7", m[1])
		local after = ns.Buffs.Missing()
		if #after ~= #m - 1 then error("casting " .. m[1] .. " in combat didn't clear its reminder") end
		for _, id in ipairs(after) do if id == m[1] then error("reminder " .. id .. " stayed after casting it") end end
		-- the game hides the spell ID in combat: the cast GUID still names it
		if #after > 0 then
			fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-3-4170-0-1-" .. after[1] .. "-0000ABCDEF", secret(after[1]))
			local after2 = ns.Buffs.Missing()
			for _, id in ipairs(after2) do if id == after[1] then error("hidden spell ID: reminder " .. id .. " stayed (cast GUID not read)") end end
		end
	end
	COMBAT, AURAS_SECRET = false, false
	AURAS.player = { { spellId = 1, name = "Buff" } }
	-- out of combat with buffs hidden (some maps): no new reminders appear
	local before = ns.Buffs.Missing()
	AURAS_SECRET = true
	local hiddenNow = ns.Buffs.Missing()
	assert(#hiddenNow == #before, "buffs hidden: the last reminders stay, nothing new appears")
	AURAS_SECRET = false
	-- every reminder goes away once its buff is up
	AURAS.player = {}
	for _, id in ipairs(m) do
		AURAS.player[#AURAS.player + 1] = { spellId = id, name = "Spell" .. id }
	end
	PET = true
	local left = ns.Buffs.Missing()
	PET = false
	for _, id in ipairs(left) do
		for _, was in ipairs(m) do
			assert(id ~= was, "reminder for " .. id .. " stays after the buff is up")
		end
	end
	AURAS.player = { { spellId = 1, name = "Buff" } }
	local function has(list, id) for _, x in ipairs(list) do if x == id then return true end end return false end
	local S = ns.Spell
	if CLASS_FILE == "PALADIN" then
		-- Blessing of Kings is a talent: not learned -> never suggested, even though
		-- the game answers a lookup by its name
		local kings = S.Paladin.BlessingKings
		local gsi, wasRole = C_Spell.GetSpellInfo, ns.db.role
		KNOWN[kings] = nil
		FUTURE[kings] = true -- greyed out in the spellbook
		-- ...and in the "Blessings" flyout next to Might, as on WoW Forever
		FLYOUT = { S.Paladin.BlessingMight, kings }
		C_Spell.GetSpellInfo = function(id)
			if id == "Blessing of Kings" then return { name = id, spellID = kings, iconID = 1 } end
			return gsi(id)
		end
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
		ns.API.RebuildSpellBookIndex(true) -- the spellbook has been read
		ns.db.role = "damage"
		AURAS.player = {}
		local m2 = ns.Buffs.Missing()
		C_Spell.GetSpellInfo = gsi
		do -- /rcr spellcheck prints every answer, no errors
			local lines, wasPrint = {}, ns.Print
			ns.Print = function(t) lines[#lines + 1] = tostring(t) end
			step("spellcheck", SlashCmdList.RCROT, "spellcheck Blessing of Kings")
			ns.Print = wasPrint
			assert(#lines >= 5 and lines[#lines]:find("not known"), "spellcheck: " .. table.concat(lines, " / "))
			SPELLCHECK = table.concat(lines, "\n")
		end
		KNOWN[kings], FUTURE[kings], FLYOUT = true, nil, {}
		ns.API.RebuildSpellBookIndex(true)
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
		ns.db.role = wasRole
		assert(not has(m2, kings), "Blessing of Kings suggested without the talent")
		assert(has(m2, S.Paladin.BlessingMight), "Blessing of Might suggested instead")
		AURAS.player = { { spellId = 1, name = "Buff" } }
		-- another paladin's Greater Blessing of Kings and any aura count
		AURAS.player = { { spellId = 25898, name = "Spell25898" }, { spellId = S.Paladin.RetributionAura, name = "Spell" .. S.Paladin.RetributionAura } }
		assert(#ns.Buffs.Missing() == 0, "paladin: any blessing (even a Greater one) and any aura count")
		-- seal twist role with no aura: suggest a damage aura (Retribution/Sanctity), not Concentration
		local wasRole2 = ns.db.role
		ns.db.role = "twist"
		AURAS.player = { { spellId = 25898, name = "Spell25898" } }
		local tw = ns.Buffs.Missing()
		assert(not has(tw, S.Paladin.ConcentrationAura), "twist role: Concentration Aura suggested (healer aura)")
		-- Concentration Aura cast while the game hides your buffs: an aura never
		-- runs out, so 6 minutes later (and into the next fight) it's not reminded
		AURAS.player = { { spellId = 25898, name = "Spell25898" }, { spellId = S.Paladin.ConcentrationAura, name = "Spell" .. S.Paladin.ConcentrationAura } }
		assert(not has(ns.Buffs.Missing(), S.Paladin.ConcentrationAura), "aura up, buffs readable: no reminder")
		AURAS_SECRET = true
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ca1", S.Paladin.ConcentrationAura)
		NOW = NOW + 360
		local hid = ns.Buffs.Missing()
		for _, id in ipairs(hid) do
			for _, a in ipairs({ S.Paladin.ConcentrationAura, S.Paladin.DevotionAura, S.Paladin.RetributionAura, S.Paladin.SanctityAura }) do
				assert(id ~= a, "aura cast 6 minutes ago reminded as run out (buffs hidden): " .. tostring(id))
			end
		end
		COMBAT = true
		local fight = ns.Buffs.Missing()
		for _, id in ipairs(fight) do
			for _, a in ipairs({ S.Paladin.ConcentrationAura, S.Paladin.DevotionAura, S.Paladin.RetributionAura, S.Paladin.SanctityAura }) do
				assert(id ~= a, "aura reminded all through the fight: " .. tostring(id))
			end
		end
		COMBAT, AURAS_SECRET = false, false
		ns.db.role = wasRole2
	elseif CLASS_FILE == "WARLOCK" then
		AURAS.player = { { spellId = S.Warlock.DemonArmor, name = "Spell" .. S.Warlock.DemonArmor } }
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-9", S.Warlock.SummonFelhunter)
		assert(has(ns.Buffs.Missing(), S.Warlock.SummonFelhunter), "warlock: suggests the demon summoned last")
	elseif CLASS_FILE == "DRUID" then
		-- group: a party member near you without your Mark
		local origExists, origName = UnitExists, UnitName
		IsInGroup = function() return true end
		GetNumSubgroupMembers = function() return 1 end
		UnitExists = function(u) if u == "party1" then return true end return origExists(u) end
		UnitName = function(u) if u == "party1" then return "Leo" end return origName(u) end
		AURAS.player = { { spellId = S.Druid.MarkoftheWild, name = "Spell" .. S.Druid.MarkoftheWild } }
		AURAS.party1 = {}
		NOW = NOW + 2
		assert(has(ns.Buffs.Missing(), S.Druid.MarkoftheWild), "druid: party member without Mark of the Wild")
		AURAS.party1 = { { spellId = 21849, name = "Spell21849" } }
		NOW = NOW + 2
		assert(not has(ns.Buffs.Missing(), S.Druid.MarkoftheWild), "druid: Gift of the Wild on them counts")
		IsInGroup = function() return false end
		UnitExists, UnitName = origExists, origName
	end
	AURAS.player = { { spellId = 1, name = "Buff" } }
end)
for _, cmd in ipairs({ "lock", "unlock", "flash", "flash", "soon", "soon", "news", "app" }) do
	step("slash " .. cmd, SlashCmdList.RCROT, cmd)
end
step("final tick", ns.Tick)

local missing = {}
for k in pairs(MISSING) do missing[#missing + 1] = k end
table.sort(missing)
report.missing = table.concat(missing, " ")
-- Auto rotation: the starter below level 20, then the WoWSims Forever build
-- closest to your talents (for your playstyle); healing uses the built-in list
do
	local Sim = ns.Sim
	local list, token = Sim.Rotations()
	assert(list and #list >= 2, "Forever: bundled rotations for " .. CLASS_FILE)
	assert(list[1].starter, "the starter comes first")
	local roleWas, lvl, tabs = ns.db.role, UnitLevel, GetTalentTabInfo
	local level, pts = 10, { 0, 0, 0 }
	UnitLevel = function() return level end
	GetNumTalentTabs = function() return 3 end
	GetTalentTabInfo = function(i) return "Tree" .. i, nil, pts[i] end
	local function pick() Sim.InvalidateTalents() return Sim.AutoPick(list, token) end
	ns.db.simPick = nil
	assert(Sim.IsAuto(token, 0), "Auto is the default")
	ns.db.role = roles[1]
	assert(pick() == list[1], "level 10: the starter")
	-- Paladin: a seal that's already up (cast before the addon loaded) isn't asked for again
	if CLASS_FILE == "PALADIN" then
		local SOR = 20287 -- Seal of Righteousness rank 2: same name as rank 1
		TARGET, COMBAT, AURAS_SECRET = true, false, false
		AURAS.player = { { spellId = SOR, name = "Seal of Righteousness" } }
		NOW = NOW + 1
		local q = ns.BuildQueue()
		assert(q[1] ~= 21084 and q[1] ~= SOR, "seal already up (out of combat): not asked for again (got " .. tostring(q[1]) .. ")")
		COMBAT = true -- buffs hidden now
		NOW = NOW + 1
		q = ns.BuildQueue()
		assert(q[1] ~= 21084 and q[1] ~= SOR, "seal already up (in combat, hidden): not asked for again (got " .. tostring(q[1]) .. ")")
		COMBAT = false
		AURAS.player = { { spellId = 1, name = "Buff" } }
		NOW = NOW + 1
		q = ns.BuildQueue()
		assert(q[1] == 21084, "no seal: asks for Seal of Righteousness (got " .. tostring(q[1]) .. ")")
		-- in combat with no auras given at all: the seal you just cast counts
		for _, mode in ipairs({ "hidden", "none" }) do
			COMBAT, AURAS_SECRET, AURAS_NONE = true, mode == "hidden", mode == "none"
			NOW = NOW + 1
			fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-seal-" .. mode, 21084)
			for _ = 1, 3 do
				NOW = NOW + 1.5
				q = ns.BuildQueue()
				assert(q[1] ~= 21084 and q[1] ~= SOR, "in combat (" .. mode .. " buffs): Seal of Righteousness asked for again right after casting it")
			end
		end
		COMBAT, AURAS_SECRET, AURAS_NONE = false, false, false
	end
	-- the starter suggests a spell in a fight
	TARGET, COMBAT = true, true
	fire("PLAYER_TARGET_CHANGED")
	NOW = NOW + 20
	local sq = ns.BuildQueue()
	assert(sq[1] and sq[1] ~= 6603, "level 10 starter: suggests a spell (got " .. tostring(sq[1]) .. ")")
	report.starter = sq[1]
	-- a DoT you just cast isn't suggested again while debuffs are hidden
	if CLASS_FILE == "WARLOCK" then
		for _, mode in ipairs({ "hidden", "none" }) do
			AURAS_SECRET, AURAS_NONE = mode == "hidden", mode == "none"
			NOW = NOW + 30
			local first = ns.BuildQueue()[1]
			fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-dot-" .. mode, first)
			NOW = NOW + 1.6
			local again = ns.BuildQueue()[1]
			assert(first and again ~= first, mode .. " debuffs: " .. tostring(first) .. " suggested again right after casting it")
		end
		AURAS_SECRET, AURAS_NONE = false, false
	end
	local defaultRole = ({ DRUID = "hybrid", HUNTER = "range", SHAMAN = "caster" })[CLASS_FILE] or "damage"
	-- levels 10-59: the levelling rotation for the tree with your points
	level = 30
	local levChecked = 0
	for _, rot in ipairs(list) do
		if rot.levelling and rot.talents and not rot.requires then
			ns.db.role = (rot.role == "damage") and defaultRole or rot.role
			pts = { rot.talents[1] * 20, rot.talents[2] * 20, rot.talents[3] * 20 }
			local got = pick()
			assert(got and got.levelling, ("level 30 with %s talents: a levelling rotation (got %s)"):format(rot.name, tostring(got and got.name)))
			local same = got == rot or (got.talents and got.talents[1] * 20 == pts[1] and got.talents[2] * 20 == pts[2] and got.talents[3] * 20 == pts[3])
			assert(same, ("level 30 with %s talents: picked %s"):format(rot.name, tostring(got.name)))
			levChecked = levChecked + 1
		end
	end
	assert(levChecked > 0 or CLASS_FILE == "ROGUE", "levelling rotations for " .. CLASS_FILE)
	local missingLev = ns.SimData.levellingMissing or {}
	assert(#missingLev == 0, "levelling rotations whose WoWSims rotation is gone: " .. table.concat(missingLev, ", "))
	-- level 10 with a talent point: no longer the starter
	level, pts = 10, { 1, 0, 0 }
	ns.db.role = roles[1]
	assert(not pick().starter, "level 10 with a talent point: past the starter")
	level = 60
	local checked = 0
	for _, rot in ipairs(list) do
		if not rot.starter and not rot.levelling and rot.talents then
			ns.db.role = (rot.role == "damage") and defaultRole or rot.role
			pts = { rot.talents[1], rot.talents[2], rot.talents[3] }
			local got = pick()
			assert(got, "level 60 " .. rot.name .. ": something picked")
			local same = got == rot or (got.talents and got.talents[1] == pts[1] and got.talents[2] == pts[2] and got.talents[3] == pts[3])
			assert(same, ("level 60 with %s talents (%d/%d/%d): picked %s"):format(rot.name, pts[1], pts[2], pts[3], tostring(got.name)))
			checked = checked + 1
		end
	end
	-- healing: no WoWSims healer rotation, the built-in heal list stays
	local hasHeal = false
	for _, r in ipairs(roles) do if r == "heal" then hasHeal = true end end
	if hasHeal then
		ns.db.role = "heal"
		assert(pick() == nil, "heal playstyle: built-in list")
	end
	-- Paladin playstyles name a build
	if CLASS_FILE == "PALADIN" then
		pts = { 0, 0, 0 }
		ns.db.role = "twist"
		assert(pick().style == "twist", "Seal Twist playstyle: the Unsealed Wrath build")
		ns.db.role = "shockadin"
		assert(pick().style == "shockadin", "Shockadin playstyle: the Holy Shock build")
		-- Seal Twist with no seal up opens on Command, not the Fury line
		-- the WoWSims list keeps for a rare swap
		do
			ns.db.role = "twist"
			local savedK = KNOWN
			KNOWN = { [20920] = true, [20293] = true, [20423] = true, [20271] = true, [10333] = true, [1310735] = true }
			if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
			ns.API.RebuildSpellBookIndex(true)
			Sim.InvalidateTalents()
			NOW = NOW + 60
			local q = ns.BuildQueue()
			assert(q and q[1] == 20920, "twist, no seal: opens on Seal of Command, not Fury (got " .. tostring(q and q[1]) .. ")")
			KNOWN[20920] = nil
			ns.API.RebuildSpellBookIndex(true)
			NOW = NOW + 1
			q = ns.BuildQueue()
			assert(q and q[1] ~= 20423, "twist, no Command: never opens on Fury (got " .. tostring(q and q[1]) .. ")")
			-- after the seal is cast and runs out, never Fury
			KNOWN[20920] = true; ns.API.RebuildSpellBookIndex(true)
			TARGET, COMBAT = true, true
			fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-twist", 20920)
			for t = 1, 70 do
				NOW = NOW + 1
				local qq = ns.BuildQueue()
				for _, id in ipairs(qq) do
					assert(id ~= 20423, "twist: Seal of Fury suggested " .. t .. "s after Command")
				end
			end
			COMBAT = false
			-- Fury is off on damage rotations, on for Protection
			local twistRot, protRot = pick(), nil
			for _, r in ipairs(list) do if r.role == "tank" then protRot = r end end
			Sim.BeginPass(twistRot)
			assert(Sim.FuryOff(20423), "twist rotation: Seal of Fury is off")
			assert(not Sim.FuryOff(20920), "twist rotation: Seal of Command stays on")
			-- the game can answer no name for Seal of Fury (fresh login): still off
			for _, id in ipairs({ 1311649, 1311656, 20423 }) do HIDE_SPELL_NAMES[id] = true end
			if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
			assert(Sim.FuryOff(20423) and Sim.FuryOff(1311649), "twist rotation: Seal of Fury off even with its name hidden")
			NOW = NOW + 120
			TARGET, COMBAT = true, true
			for t = 1, 30 do
				NOW = NOW + 1
				for _, id in ipairs(ns.BuildQueue() or {}) do
					assert(id ~= 20423 and id ~= 1311649, "twist, Fury name hidden: Seal of Fury suggested")
				end
			end
			COMBAT = false
			HIDE_SPELL_NAMES = {}
			if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
			if protRot then
				Sim.BeginPass(protRot)
				assert(not Sim.FuryOff(20423), "Protection: Seal of Fury stays on")
			end
			KNOWN = savedK
			if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
			ns.API.RebuildSpellBookIndex(true)
			Sim.InvalidateTalents()
		end
	end
	-- picker: Auto first; /rcr apl cycles Auto -> each rotation -> Auto
	ns.db.role = roles[1]
	step("picker", Sim.ShowPicker, true)
	-- grouped: Levelling and End game headers, nothing clickable on a header
	local wasCombat = COMBAT
	COMBAT = false
	do
		local okP, shownP = pcall(Sim.ShowPicker, true)
		assert(okP, "picker: " .. tostring(shownP))
		local f = Sim.PickerFrame()
		assert(f, "picker built (ShowPicker said " .. tostring(shownP) .. ", ready " .. tostring(Sim.Ready()) .. ")")
		local heads, rows = {}, 0
		for _, b in ipairs(f.buttons) do
			if b.shown then
				if b.header then heads[#heads + 1] = b.label.text or "" else rows = rows + 1 end
			end
		end
		local joined = table.concat(heads, "|")
		assert(joined:find("Levelling") and joined:find("End game"), "picker groups: " .. joined)
		assert(rows == #list + 1, ("picker: Auto + every rotation (%d rows for %d)"):format(rows, #list))
		f:Hide()
	end
	-- level 60: congratulations, and only the end-game rotations
	do
		ns.db.sixtyShown = nil
		local wasLevel = UnitLevel
		UnitLevel = function() return 60 end
		fire("PLAYER_LEVEL_UP", 60)
		update(0)
		local f = Sim.PickerFrame()
		assert(f.shown and (f.sub.text or ""):find("60"), "level 60 window: " .. tostring(f.sub.text))
		for _, b in ipairs(f.buttons) do
			if b.shown and not b.header then
				local t = b.label.text or ""
				assert(not t:find("levelling") and not t:find("Starter"), "level 60 window lists only end-game rotations, not " .. t)
			end
		end
		assert(ns.db.sixtyShown, "level 60 window: shown once")
		f:Hide()
		UnitLevel = wasLevel
	end
	COMBAT = wasCombat
	local seenAuto = false
	for _ = 1, #list + 1 do
		local _, _, isAuto = Sim.Cycle()
		if isAuto then seenAuto = true end
	end
	assert(seenAuto and Sim.IsAuto(token, 0), "cycling comes back to Auto")
	-- level 20 Retribution Paladin learns Consecration mid-session: the twist
	-- rotation names rank 5 (20924), so rank 1 has to be found without a /reload
	if CLASS_FILE == "PALADIN" then
		level, pts = 20, { 0, 0, 11 }
		ns.db.role = "damage"
		local savedKnown = KNOWN
		KNOWN = { [21084] = true, [20271] = true, [679] = true, [879] = true, [19740] = true, [635] = true }
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
		ns.API.RebuildSpellBookIndex(true)
		Sim.InvalidateTalents()
		local got20 = pick()
		-- Forever hides your mana in combat: what was seen before the pull counts
		local wasPower = UnitPower
		UnitPower = function() if COMBAT then return secret(60) end return 60 end
		TARGET, COMBAT = true, false
		ns.BuildQueue()
		COMBAT = true
		fire("PLAYER_TARGET_CHANGED")
		NOW = NOW + 30
		ns.BuildQueue()
		assert(ns.API.Resolve(20924) == nil, "Consecration not known yet")
		KNOWN[26573] = true -- ding: Consecration rank 1
		fire("LEARNED_SPELL_IN_SKILL_LINE", 26573, 1, false)
		NOW = NOW + 1
		local seen = {}
		for t = 1, 80 do
			NOW = NOW + 0.5
			local id = ns.BuildQueue()[1]
			if id then
				seen[id] = (seen[id] or 0) + 1
				if id ~= 6603 and t % 2 == 0 then
					fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast20-" .. t, id)
				end
			end
		end
		-- in combat the creature type is a secret: Exorcism (undead/demon only)
		-- uses the type read before the fight, and never errors
		local wasCT = UnitCreatureType
		UnitCreatureType = function() if COMBAT then return secret("Undead") end return "Undead" end
		COMBAT = false
		fire("PLAYER_TARGET_CHANGED")
		ns.BuildQueue()
		COMBAT = true
		ns.Sim.errors = {}
		local exo = false
		for t = 1, 40 do
			NOW = NOW + 0.5
			local id = ns.BuildQueue()[1]
			if id == 879 then exo = true end
			if id and id ~= 6603 and t % 2 == 0 then fire("UNIT_SPELLCAST_SUCCEEDED", "player", "CastU" .. t, id) end
		end
		assert(#ns.Sim.errors == 0, "secret creature type: " .. tostring(ns.Sim.errors[1]))
		assert(exo, "Exorcism on an undead target in combat")
		UnitCreatureType = function() if COMBAT then return secret("Beast") end return "Beast" end
		COMBAT = false
		fire("PLAYER_TARGET_CHANGED")
		COMBAT = true
		for t = 1, 20 do
			NOW = NOW + 0.5
			assert(ns.BuildQueue()[1] ~= 879, "no Exorcism on a beast")
		end
		UnitCreatureType = wasCT
		-- every way Forever hides things in combat: never an error, never empty
		for _, mode in ipairs({ "plain", "hidden", "none", "secretbools" }) do
			AURAS_SECRET, AURAS_NONE = mode == "hidden", mode == "none"
			local wasSB = SECRET_BOOLS
			if mode == "secretbools" then SECRET_BOOLS = true end
			ns.Sim.errors = {}
			for t = 1, 30 do
				NOW = NOW + 0.5
				local q = ns.BuildQueue()
				assert(q[1], "level 20 (" .. mode .. "): empty queue")
				if q[1] ~= 6603 and t % 2 == 0 then
					fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast20" .. mode .. t, q[1])
				end
			end
			assert(#ns.Sim.errors == 0, "level 20 (" .. mode .. "): rotation error " .. tostring(ns.Sim.errors[1]))
			SECRET_BOOLS = wasSB
		end
		AURAS_SECRET, AURAS_NONE = false, false
		-- a blank for a moment keeps the last suggestion; a lasting one doesn't
		do
			NOW = NOW + 1
			local first = ns.BuildQueue()[1]
			assert(first, "smoothing: a suggestion to start from")
			local wasBQ = ns.Sim.BuildQueue
			ns.Sim.BuildQueue = function() return {} end
			ns.db.autoAttack = false
			NOW = NOW + 0.2
			assert(ns.BuildQueue()[1] == first, "smoothing: a 0.2s blank keeps the last suggestion")
			NOW = NOW + 0.6
			assert(ns.BuildQueue()[1] == nil, "smoothing: a lasting blank shows blank")
			ns.Sim.BuildQueue = wasBQ
			ns.db.autoAttack = nil
		end
		-- everything on a long cooldown: the next one to come off shows, not a blank
		do
			local wasCD = C_Spell.GetSpellCooldown
			C_Spell.GetSpellCooldown = function(id)
				if id == 61304 then return { startTime = 0, duration = 0, isEnabled = true, modRate = 1 } end
				return { startTime = NOW - 1, duration = 30, isEnabled = true, modRate = 1 }
			end
			ns.db.autoAttack = false
			NOW = NOW + 1
			if ns.API.InvalidateCooldowns then pcall(ns.API.InvalidateCooldowns) end
			local q = ns.BuildQueue()
			LONGCD = tostring(q[1]) .. (q.soon and q.soon[q[1]] and " (coming up)" or "")
			assert(q[1] and q.soon and q.soon[q[1]], "long cooldowns: the next spell shows as coming up, got " .. LONGCD)
			-- and it flashes on the bar in the second color while it's on cooldown
			local lit, wasGS = nil, ns.GlowSecond
			ns.GlowSecond = function(id) lit = id; return wasGS(id) end
			if ns.InvalidateTick then ns.InvalidateTick() end
			ns.Tick()
			ns.GlowSecond = wasGS
			assert(lit == q[1], "coming-up spell flashes in the second color, got " .. tostring(lit))
			C_Spell.GetSpellCooldown = wasCD
			ns.db.autoAttack = nil
			ns.API.ForgetCooldowns()
			NOW = NOW + 31
		end
		-- Judgement needs a seal up: never suggested with none
		do
			COMBAT = false
			NOW = NOW + 40 -- any tracked seal has run out
			for t = 1, 6 do
				NOW = NOW + 0.5
				local q = ns.BuildQueue()
				assert(q[1] ~= 20271, "Judgement suggested with no seal up")
			end
			assert(not ns.API.CurrentSeal(), "no seal tracked after it ran out")
			local ex = table.concat(ns.Sim.Explain(), "\n")
			assert(ex:find("%(20271%): NOT castable"), "Judgement not castable without a seal:\n" .. ex)
			COMBAT = true
		end
		-- no Unsealed Wrath yet: no waiting for the gap after a swing
		local gap = { k = "cmp", op = ">", v = { { k = "autoTimeToNext" }, 99 } }
		assert(got20 and got20.levelling and got20.style == nil, "level 20 Ret without Unsealed Wrath: the plain levelling rotation (got " .. tostring(got20 and got20.name) .. ")")
		local twist20
		for _, r in ipairs(list) do if r.style == "twist" and r.levelling then twist20 = r end end
		ns.Sim.BeginPass(twist20)
		assert(ns.Sim.Test(gap), "before Unsealed Wrath: swing-gap wait dropped")
		KNOWN[1310735] = true
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
		assert(pick() == twist20, "with Unsealed Wrath: the seal twist levelling rotation")
		ns.Sim.BeginPass(twist20)
		assert(not ns.Sim.Test(gap), "with Unsealed Wrath: swing-gap wait kept")
		KNOWN[1310735] = nil
		-- Judgement on a /startattack macro still flashes
		local jSlot
		for slot, id in pairs(ACTION) do if id == 20271 then jSlot = slot end end
		if not jSlot then jSlot = 70; ACTION[jSlot] = 20271 end
		MACRO_SLOT[jSlot] = true
		ns.GlowFetch(true, true)
		local btns = ns.GlowDebug(20271)
		MACRO_SLOT[jSlot] = nil
		assert(#btns > 0, "Judgement in a macro: button found")
		SlashCmdList.RCROT("why")
		WHY20 = table.concat(ns.Sim.Explain(), "\n")
		assert(WHY20:find("castable") and WHY20:find("seal tracked"), "/rcr why explains each line")
		assert(WHY20:find("mana 60%%"), "mana hidden in combat: last seen value (" .. WHY20 .. ")")
		UnitPower = wasPower
		local parts = {}
		for id, n in pairs(seen) do parts[#parts + 1] = id .. "x" .. n end
		table.sort(parts)
		PAL20 = tostring(got20 and got20.name) .. ": " .. table.concat(parts, " ")
		assert(seen[26573], "level 20: Consecration suggested after learning it (" .. PAL20 .. ")")
		assert(seen[679], "level 20: Holy Strike suggested (" .. PAL20 .. ")")
		KNOWN = savedKnown
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	end
	UnitLevel, GetTalentTabInfo = lvl, tabs
	Sim.InvalidateTalents()
	ns.db.role = roleWas
	report.auto = checked
end
-- several enemies in a fight: the enemy count and the auto AoE switch, also
-- with hostility, combat state and range hidden (WoW Forever in combat)
do
	TARGET, COMBAT = true, true
	ns.db.combatMode, ns.db.autoEnemies = "auto", 3
	local cid = CheckInteractDistance
	for _, hide in ipairs({ false, true }) do
		SECRET_BOOLS = hide
		CheckInteractDistance = function() return nil end -- not allowed in combat
		NOW = NOW + 1
		local n, n8 = ns.API.EnemyCount(), ns.API.EnemyCount(8)
		NOW = NOW + 1
		local mode = ns.ResolveCombatMode()
		CheckInteractDistance = cid
		local what = hide and "hidden values" or "readable values"
		if n ~= 3 or n8 ~= 3 then error("3 enemies in a fight (" .. what .. "): counted " .. tostring(n) .. " / " .. tostring(n8) .. " within 8 yd") end
		if mode ~= "aoe" then error("3 enemies (" .. what .. "): auto mode should switch to AoE, got " .. tostring(mode)) end
	end
	SECRET_BOOLS = false
	ns.db.combatMode, ns.db.autoEnemies = nil, nil
	report.aoe = "ok"
end
-- Hunter: Strider Kick shares a cooldown with Aimed Shot and Multi-Shot
if CLASS_FILE == "HUNTER" then
	NOW = NOW + 1000
	ns.API.NoteSpellCast(1317257) -- Strider Kick
	local a = ns.API.Cooldown(19434)
	local m = ns.API.Cooldown(2643)
	assert(a and a > 7.5 and m and m > 7.5, ("Strider Kick puts Aimed Shot / Multi-Shot on 8 s (got %s / %s)"):format(tostring(a), tostring(m)))
	NOW = NOW + 1000
	ns.API.NoteSpellCast(2643) -- Multi-Shot
	local k = ns.API.Cooldown(1317257)
	assert(k and k > 5.5 and k <= 6.01, "Multi-Shot puts Strider Kick on 6 s (got " .. tostring(k) .. ")")
	NOW = NOW + 1000
end

-- Blessing reminders: a blessing cast on a groupmate isn't yours; one buff the
-- game always hides doesn't freeze the reminders
if CLASS_FILE == "PALADIN" then
	local P = ns.Spell.Paladin
	local savedK = KNOWN
	KNOWN = { [P.BlessingMight] = true, [P.BlessingKings] = true }
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	local wasC, wasS, wasA = COMBAT, AURAS_SECRET, AURAS.player
	COMBAT, AURAS_SECRET, AURAS.player = false, false, {}
	NOW = NOW + 4000
	local function has(list) for _, x in ipairs(list) do local n = ns.API.SpellName(x) if n == ns.API.SpellName(P.BlessingKings) or n == ns.API.SpellName(P.BlessingMight) then return true end end end
	local before = ns.Buffs.Missing()
	assert(has(before), "no blessing: a blessing reminder\n" .. table.concat(ns.Buffs.Explain(), "\n"))
	-- in combat, Kings cast on a groupmate leaves your own reminder up
	local wasUN, wasUE = UnitName, UnitExists
	UnitName = function(u) if u == "party1" then return "Bob" end return wasUN(u) end
	UnitExists = function(u) if u == "party1" then return true end return wasUE(u) end
	COMBAT, AURAS_SECRET = true, true
	fire("UNIT_SPELLCAST_SENT", "player", "Bob", "Cast-91", P.BlessingKings)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-91", P.BlessingKings)
	assert(has(ns.Buffs.Missing()), "Kings on a groupmate: your own reminder stays")
	-- on yourself it clears
	fire("UNIT_SPELLCAST_SENT", "player", UnitName("player"), "Cast-92", P.BlessingKings)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-92", P.BlessingKings)
	assert(not has(ns.Buffs.Missing()), "Kings on yourself clears the reminder")
	UnitName, UnitExists = wasUN, wasUE
	COMBAT, AURAS_SECRET = false, false
	NOW = NOW + 4000
	-- out of combat with one buff the game always hides: still checked
	local wasGet = C_UnitAuras.GetAuraDataByIndex
	C_UnitAuras.GetAuraDataByIndex = function(unit, i, filter)
		if unit == "player" and i == 1 then return { spellId = secret(123), name = secret("Hidden") } end
		if unit == "player" and i == 2 then return { spellId = 456, name = "Well Fed" } end
		return nil
	end
	assert(ns.Buffs.AurasReadable("player"), "one hidden buff among readable ones: buffs readable")
	C_UnitAuras.GetAuraDataByIndex = wasGet
	-- a battleground (Alterac Valley) hides your buffs out of combat too: the
	-- blessing you cast comes due again when it runs out, or when you die
	AURAS.player = {}
	fire("UNIT_SPELLCAST_SENT", "player", UnitName("player"), "Cast-93", P.BlessingMight)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-93", P.BlessingMight)
	AURAS.player = { { spellId = P.BlessingMight, name = "Blessing of Might" } }
	ns.Buffs.Missing()
	AURAS_SECRET = true
	assert(not has(ns.Buffs.Missing()), "battleground: blessing just cast, no reminder")
	fire("PLAYER_DEAD")
	assert(has(ns.Buffs.Missing()), "battleground: after dying, the blessing reminder is back")
	fire("UNIT_SPELLCAST_SENT", "player", UnitName("player"), "Cast-94", P.BlessingMight)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-94", P.BlessingMight)
	assert(not has(ns.Buffs.Missing()), "battleground: recast clears it")
	NOW = NOW + 4000
	assert(has(ns.Buffs.Missing()), "battleground: the blessing runs out, reminder back")
	AURAS_SECRET = false
	COMBAT, AURAS_SECRET, AURAS.player = wasC, wasS, wasA
	KNOWN = savedK
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
end

-- the seal twist rotation (level 58: the levelling one) swaps to Righteousness
-- once 3 Command echoes are stored and Judgement has just been used
if CLASS_FILE == "PALADIN" then
	local Sim = ns.Sim
	ns.db.role = "twist"
	local savedK, wasC, wasS, wasLvl = KNOWN, COMBAT, AURAS_SECRET, UnitLevel
	KNOWN = { [20920] = true, [20293] = true, [20423] = true, [20271] = true, [10333] = true, [1310735] = true, [24239] = true, [20375] = true }
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.API.RebuildSpellBookIndex(true)
	Sim.InvalidateTalents()
	TARGET, COMBAT, AURAS_SECRET = true, true, true
	NOW = NOW + 300
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-tw1", 20920) -- Seal of Command
	local t0 = NOW
	local savedSwing = ns.Physics.LastSwingAt
	ns.Physics.LastSwingAt = function() return t0 + 7.6, 3.5 end -- swings at t0+0.6, 4.1, 7.6
	NOW = t0 + 7.7
	-- in combat WoW Forever hides the target's name the cast was sent to
	fire("UNIT_SPELLCAST_SENT", "player", secret("Shadowforge Peasant"), "Cast-tw2", 20271)
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-tw2", 20271) -- Judgement, right after the 3rd swing
	for _, line in ipairs(ns.castLog or {}) do
		assert(not line:find("^error"), "a hidden target name breaks the cast: " .. line)
	end
	NOW = t0 + 8.1
	local q = ns.BuildQueue()
	local has = false
	for _, id in ipairs(q or {}) do has = has or id == 20293 end
	if not has then
		local qs = {}
		for _, id in ipairs(q or {}) do qs[#qs + 1] = tostring(id) end
		assert(false, "twist: 3 Command echoes, Judgement just used: Seal of Righteousness suggested; queue " .. table.concat(qs, ",") .. " :: " .. (function() local e = Sim.Explain() return table.concat({ e[#e - 2] or "", e[#e - 1] or "", e[#e] or "" }, " / ") end)())
	end
	assert(ns.castLog and ns.castLog[1] and ns.castLog[1]:find("id=20271", 1, true), "/rcr casts logs the Judgement: " .. tostring(ns.castLog and ns.castLog[1]))
	local why = table.concat(Sim.Explain(), " / ")
	assert(why:find("twist:", 1, true), "/rcr why shows the twist numbers: " .. why)
	-- Judgement about to come back: stay on Command and judge first
	NOW = t0 + 7.7 + 7.5
	ns.Physics.LastSwingAt = function() return t0 + 14.6, 3.5 end
	q = ns.BuildQueue()
	for _, id in ipairs(q or {}) do assert(id ~= 20293 or q[1] == 20271, "twist: Judgement first when it's nearly ready") end
	-- no enemy targeted, seal up: the icon shows Judgement (not blank), without the flash
	ns.Physics.LastSwingAt = savedSwing
	TARGET = false
	NOW = NOW + 2
	q = ns.BuildQueue()
	assert(q and q[1] == 20271, "no target, seal up: Judgement shown (got " .. tostring(q and q[1]) .. ")")
	-- and when the rotation itself shows nothing, the preview fills in
	local pq = {}
	Sim.NoTargetPreview("PALADIN", { { id = 20920 }, { id = 20271 }, { id = 10333 } }, pq, {})
	assert(pq[1] == 20271 and pq.soon[20271], "no-target preview: the first non-seal spell, not flashed")
	KNOWN, COMBAT, AURAS_SECRET, UnitLevel = savedK, wasC, wasS, wasLvl
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
end

-- 30 Dec fixes: /rcr debug and /rcr twist debug run (also in combat with
-- hidden values), undead counting by type (kept by GUID once the fight hides
-- it), Exorcism with undead near, tracking off in instances
do
	local wasCT, wasGUID, wasInst = UnitCreatureType, UnitGUID, IsInInstance
	for _, c in ipairs({ false, true }) do
		COMBAT, SECRET_BOOLS, TARGET = c, c, true
		local okD, errD = pcall(SlashCmdList.RCROT, "debug")
		assert(okD, "/rcr debug runs (combat " .. tostring(c) .. "): " .. tostring(errD))
		local okT, errT = pcall(SlashCmdList.RCROT, "twist debug")
		assert(okT, "/rcr twist debug runs (combat " .. tostring(c) .. "): " .. tostring(errT))
	end
	COMBAT, SECRET_BOOLS = false, false
	local types = { nameplate1 = "Undead", nameplate2 = "Demon", nameplate3 = "Humanoid", target = "Undead" }
	local hideType = false
	UnitCreatureType = function(u)
		local t = types[u]
		if t and hideType then return NEWSECRET(t) end
		return t
	end
	UnitGUID = function(u)
		if u == "player" then return "Player-1-0001" end
		if u == "target" then return "Creature-0-1-1-1-1234-00000001" end
		return "Creature-0-1-1-1-1234-0000" .. tostring(u):gsub("%D", "")
	end
	local ud = { "undead", "demon" }
	for i = 1, 3 do fire("NAME_PLATE_UNIT_ADDED", "nameplate" .. i) end
	NOW = NOW + 1
	assert(ns.API.EnemyCount(20, ud) == 2, "2 undead/demons of 3 enemies (" .. tostring(ns.API.EnemyCount(20, ud)) .. ")")
	assert(ns.API.EnemyCount(20) == 3, "all 3 without a type filter")
	-- in combat the game hides the type: the GUID memory still knows
	COMBAT, hideType = true, true
	NOW = NOW + 1
	assert(ns.API.EnemyCount(20, ud) == 2, "types hidden in combat: still 2 undead/demons (" .. tostring(ns.API.EnemyCount(20, ud)) .. ")")
	-- step options: Holy Wrath needs 4, Exorcism with undead near and the target's type hidden
	assert(not ns.API.StepOk(24239, { enemiesMin = 4, enemiesYards = 20, enemiesCreature = ud }, 0), "Holy Wrath: 2 undead is not 4")
	local okS, sok = pcall(ns.API.StepOk, 24239, { creature = ud, creatureNear = true, hostile = true }, 0)
	assert(okS, "creatureNear step runs with hidden types: " .. tostring(sok))
	-- no target at all: attack steps still preview, without errors
	TARGET = false
	local okP, prev = pcall(ns.API.StepOk, 24239, { hostile = true }, 0)
	assert(okP, "hostile step with no target runs: " .. tostring(prev))
	TARGET, COMBAT, hideType = true, false, false
	-- tracking reminders are off inside an instance
	IsInInstance = function() return true, "party" end
	local tm = ns.Tracking and ns.Tracking.Missing and ns.Tracking.Missing()
	assert(type(tm) ~= "table" or #tm == 0, "no tracking reminders in a dungeon")
	-- a zone change drops held buff reminders
	if ns.Buffs and ns.Buffs.NoteZone then
		local okZ, errZ = pcall(fire, "PLAYER_ENTERING_WORLD", false, false)
		assert(okZ, "zone change runs: " .. tostring(errZ))
	end
	UnitCreatureType, UnitGUID, IsInInstance = wasCT, wasGUID, wasInst
	NOW = NOW + 1
end

-- a picked rotation that no longer exists (WoWSims removed SM / Ruin):
-- Auto takes over, not the first rotation in the list (the starter)
do
	local list, token, spec = ns.Sim.Rotations()
	if list and #list > 1 then
		ns.db.simPick = ns.db.simPick or {}
		local key = token .. ":" .. spec
		local was = ns.db.simPick[key]
		ns.db.simPick[key] = "forever/warlock/dps/builds/sm_ruin"
		local got = ns.Sim.Current()
		local auto = ns.Sim.AutoPick(list, token)
		assert(got == auto, "a removed rotation falls back to Auto (" .. tostring(got and got.name) .. " vs " .. tostring(auto and auto.name) .. ")")
		ns.db.simPick[key] = was
	end
end

-- racials in WoWSims rotations: a Gnome Warlock gets Eureka! (WoWSims leaves
-- it out for Warlocks) in a fight, at the front; not out of combat, not on
-- cooldown, not with /rcr racials off; a Warrior's rotation that has it already
-- doesn't get it twice
if CLASS_FILE == "WARLOCK" or CLASS_FILE == "WARRIOR" then
	local wasRace, savedK = UnitRace, KNOWN
	UnitRace = function() return "Gnome", "Gnome", 7 end
	local eureka = CLASS_FILE == "WARLOCK" and 1259821 or 1259813
	KNOWN = {}
	for k, v in pairs(savedK) do KNOWN[k] = v end
	KNOWN[eureka] = true
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.API.RebuildSpellBookIndex(true)
	local steps = ns.RacialSteps()
	local found
	for _, st in ipairs(steps) do if st.key == "racial_Eureka" then found = st end end
	assert(found and found.id == eureka, "Gnome " .. CLASS_FILE .. ": Eureka! with its own class ID (" .. tostring(found and found.id) .. ")")
	local function count(q) local n = 0 for _, id in ipairs(q or {}) do if id == eureka then n = n + 1 end end return n end
	TARGET, COMBAT = true, true
	NOW = NOW + 200
	local q = ns.Sim.BuildQueue()
	if CLASS_FILE == "WARLOCK" then
		assert(q and q[1] == eureka, "Gnome Warlock in a fight: Eureka! first (" .. tostring(q and q[1]) .. ")")
		COMBAT = false
		assert(count(ns.Sim.BuildQueue()) == 0, "not out of combat")
		COMBAT = true
		ns.db.simRacials = false
		assert(count(ns.Sim.BuildQueue()) == 0, "not with /rcr racials off")
		ns.db.simRacials = nil
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-eureka", eureka)
		NOW = NOW + 2
		assert(count(ns.Sim.BuildQueue()) == 0, "not while on cooldown")
		NOW = NOW + 125
		assert(count(ns.Sim.BuildQueue()) == 1, "back after its 2 minutes")
	else
		assert(count(q) <= 1, "a Warrior's rotation that has Eureka! doesn't get it twice")
	end
	COMBAT = false
	UnitRace, KNOWN = wasRace, savedK
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.API.RebuildSpellBookIndex(true)
end

-- Shaman in a battleground: the game gives an empty buff list even out of
-- combat; Lightning Shield (up, or just cast) must not be reminded nonstop
if CLASS_FILE == "SHAMAN" then
	local savedK, wasInst, wasAuras = KNOWN, IsInInstance, AURAS.player
	KNOWN = { [324] = true, [403] = true }
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.API.RebuildSpellBookIndex(true)
	COMBAT, AURAS_SECRET, TARGET = false, false, false
	-- outside: Lightning Shield up and readable, no reminder
	AURAS.player = { { spellId = 324, name = "Spell324", dur = 600, expires = NOW + 600 } }
	NOW = NOW + 2
	local function has(list, id) for _, x in ipairs(list) do if x == id then return true end end return false end
	assert(not has(ns.Buffs.Missing(), 324), "Lightning Shield up: no reminder")
	-- into the battleground: the list comes back empty
	IsInInstance = function() return true, "pvp" end
	AURAS.player = {}
	NOW = NOW + 2
	assert(not ns.API.InPvP or ns.API.InPvP(), "battleground seen")
	assert(not has(ns.Buffs.Missing(), 324), "battleground, empty buff list: Lightning Shield not reminded")
	-- cast it there: the rotation counts it as up
	fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-ls1", 324)
	NOW = NOW + 2
	if ns.Sim.BeginPass then ns.Sim.BeginPass() end
	assert(ns.Sim.AuraUp(324, "player"), "battleground: Lightning Shield you cast counts as up")
	assert(not has(ns.Buffs.Missing(), 324), "battleground: no reminder after casting it")
	NOW = NOW + 30
	if ns.Sim.BeginPass then ns.Sim.BeginPass() end
	assert(ns.Sim.AuraUp(324, "player"), "battleground: still up 30 seconds later")
	IsInInstance, AURAS.player, KNOWN = wasInst, wasAuras, savedK
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
end

-- Shaman: Fire Nova sets off your fire totem, so no totem down = no Fire Nova;
-- the levelling rotations drop a Searing Totem first
if CLASS_FILE == "SHAMAN" then
	local Sim = ns.Sim
	local savedK, wasTotem = KNOWN, GetTotemInfo
	KNOWN = { [408341] = true, [10438] = true, [403] = true }
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.API.RebuildSpellBookIndex(true)
	TARGET = true
	local fireDown = false
	GetTotemInfo = function(slot)
		if slot == 1 and fireDown then return true, "Searing Totem", NOW - 5, 55 end
		return false, "", 0, 0
	end
	local rot = { name = "fire nova test", list = {
		{ id = 408341 },
		{ c = { k = "cmp", op = "==", v = { { k = "totemRemainingTime", slot = 1 }, 0 } }, id = 10438 },
		{ id = 403 },
	} }
	NOW = NOW + 20
	local q = Sim.BuildQueue(rot)
	for _, id in ipairs(q or {}) do assert(id ~= 408341, "no fire totem down: Fire Nova not suggested") end
	assert(q and q[1] == 10438, "no fire totem down: Searing Totem first (got " .. tostring(q and q[1]) .. ")")
	fireDown = true
	NOW = NOW + 1
	q = Sim.BuildQueue(rot)
	assert(q and q[1] == 408341, "fire totem down: Fire Nova (got " .. tostring(q and q[1]) .. ")")
	-- the levelling rotations put the Searing Totem line before Fire Nova
	for _, r in ipairs(ns.SimData.specs.SHAMAN[0]) do
		if r.levelling then
			local totemAt, novaAt
			for i, it in ipairs(r.list) do
				if it.id == 10438 and not totemAt then totemAt = i end
				if it.id == 408345 and not novaAt then novaAt = i end
			end
			assert(totemAt and novaAt and totemAt < novaAt, r.name .. ": Searing Totem before Fire Nova")
		end
	end
	KNOWN, GetTotemInfo = savedK, wasTotem
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
end

-- Seal twist tracker: hidden with no seal up, and with the HUD when idle
if CLASS_FILE == "PALADIN" then
	local P = ns.Spell.Paladin
	KNOWN[1310735] = true -- Unsealed Wrath
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.db.showTwist, ns.db.twistLocked, ns.Twist.preview = true, nil, nil
	NOW = NOW + 2000
	ns.Twist.Refresh()
	local tf = ns.Twist.Frame()
	assert(not (tf and tf.shown), "twist tracker: hidden while no seal is up")
	ns.db.twistHideNoSeal = false
	ns.Twist.Refresh()
	assert(ns.Twist.Frame() and ns.Twist.Frame().shown, "twist tracker: 'only with a seal up' off shows it with no seal")
	ns.db.twistHideNoSeal = nil
	ns.API.NoteSpellCast(P.SealCommand)
	ns.Twist.Refresh()
	assert(ns.Twist.Frame().shown, "twist tracker: shown with a seal up")
	local wasMounted, wasIdle = IsMounted, ns.db.hideIdle
	ns.db.hideIdle = true
	IsMounted = function() return true end
	ns.Twist.Refresh()
	assert(not ns.Twist.Frame().shown, "twist tracker: hidden with the HUD while mounted")
	IsMounted, ns.db.hideIdle = wasMounted, wasIdle
	-- SWAP follows the rotation: shown now, right behind (NEXT), or held (WAIT)
	ns.lastQueue = { P.SealRighteousness }
	assert(ns.Twist.SwapWord(P.SealRighteousness) == "SWAP", "swap word: seal shown now")
	ns.lastQueue = { P.Judgement, P.SealRighteousness }
	assert(ns.Twist.SwapWord(P.SealRighteousness) == "NEXT", "swap word: Judgement first, then the seal")
	ns.lastQueue = { P.HolyStrike or P.Judgement }
	assert(ns.Twist.SwapWord(P.SealRighteousness) == "WAIT", "swap word: rotation holding")
	ns.lastQueue = nil
	KNOWN[1310735] = nil
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	NOW = NOW + 2000
end

-- Paladin playstyles from WoW Forever: Seal Twist and Shockadin
if CLASS_FILE == "PALADIN" then
	local P = ns.Spell.Paladin
	local have = {}
	for _, r in ipairs(roles) do have[r] = true end
	assert(have.twist and have.shockadin, "Paladin has the Seal Twist and Shockadin playstyles")
	TARGET, COMBAT = true, true
	ns.db.role = "twist"
	if ns.InvalidateAPLCache then ns.InvalidateAPLCache() end
	NOW = NOW + 10
	-- Unsealed Wrath rhythm: 3 swings on Command, 1 on Righteousness
	ns.API.NoteSpellCast(P.SealCommand)
	assert(not ns.API.TwistReady(P.SealRighteousness), "twist: no swap before any swing")
	assert(not ns.API.TwistReady(P.SealCommand), "twist: never 'swap' to the seal you already have")
	NOW = NOW + 2.5 -- 1 swing (2.4 sec weapon)
	assert(not ns.API.TwistReady(P.SealRighteousness), "twist: 1 Command echo is not enough")
	assert(ns.API.EchoStacks(1311703) >= 1, "Echo of Command stacks counted from swings")
	NOW = NOW + 5 -- 3 swings
	assert(ns.API.EchoStacks(1311703) == 3, "Echo of Command: 3 stacks after 3 swings")
	assert(ns.API.TwistReady(P.SealRighteousness), "twist: after 3 swings on Command, swap to Righteousness")
	ns.API.NoteSpellCast(P.SealRighteousness)
	assert(ns.API.EchoStacks(1311703) == 0, "swapping seals spends the Command echoes")
	assert(not ns.API.TwistReady(P.SealCommand), "twist: Righteousness needs 1 swing first")
	NOW = NOW + 2.5
	assert(ns.API.TwistReady(P.SealCommand), "twist: after 1 swing on Righteousness, back to Command")
	-- other patterns: 2/1 swaps after 2 Command swings, 3/3 stays 3 swings on Righteousness
	ns.db.twistPattern = "2/1"
	NOW = NOW + 10
	ns.API.NoteSpellCast(P.SealCommand)
	NOW = NOW + 5 -- 2 swings
	assert(ns.API.TwistReady(P.SealRighteousness), "2/1: swap to Righteousness after 2 Command swings")
	assert(ns.API.EchoStacksForRotation(1311703) == 3, "2/1: the rotation sees its swap point at 2 swings")
	ns.db.twistPattern = "3/3"
	NOW = NOW + 3
	ns.API.NoteSpellCast(P.SealRighteousness)
	NOW = NOW + 2.5 -- 1 swing
	assert(not ns.API.TwistReady(P.SealCommand), "3/3: 1 Righteousness swing isn't enough")
	assert(ns.API.EchoStacksForRotation(1311704) == 0, "3/3: the rotation holds Righteousness")
	NOW = NOW + 5
	assert(ns.API.TwistReady(P.SealCommand), "3/3: back to Command after 3 Righteousness swings")
	ns.db.twistPattern = nil
	-- recasting Command (same seal) keeps the echoes: no starting over at 0
	NOW = NOW + 3
	ns.API.NoteSpellCast(P.SealCommand)
	NOW = NOW + 5 -- 2 swings
	local before = ns.API.EchoStacks(1311703)
	ns.API.NoteSpellCast(P.SealCommand)
	assert(ns.API.EchoStacks(1311703) == before and before >= 1, "recasting Command keeps its echoes (" .. tostring(before) .. ")")
	-- when the game shows the real Echo stacks, those win over the swing count
	local wasGA = C_UnitAuras.GetPlayerAuraBySpellID
	C_UnitAuras.GetPlayerAuraBySpellID = function(id) if id == 1311703 then return { applications = 3, spellId = id } end end
	assert(ns.API.EchoStacks(1311703) == 3, "real Echo stacks read from the buff")
	assert(ns.API.TwistReady(P.SealRighteousness), "3 real echoes: swap now")
	C_UnitAuras.GetPlayerAuraBySpellID = function() return secret({}) end
	assert(ns.API.EchoStacks(1311703) == before, "hidden in combat: back to counting swings")
	C_UnitAuras.GetPlayerAuraBySpellID = wasGA
	NOW = NOW + 1
	ns.API.NoteSpellCast(P.SealRighteousness)
	NOW = NOW + 2.5 -- 1 swing on Righteousness: time to go back to Command
	-- the full rotation (what flashes on the bars) follows the twist pattern too:
	-- 2/1 swaps to Righteousness sooner than 3/1, 3/3 stays on Righteousness longer
	do
		local savedK = KNOWN
		KNOWN = { [20920] = true, [20293] = true, [20271] = true, [1310735] = true, [20375] = true, [21084] = true, [6603] = true }
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
		ns.API.RebuildSpellBookIndex(true); ns.Sim.InvalidateTalents()
		local swapAt = {}
		for _, pat in ipairs({ "3/1", "2/1", "3/3" }) do
			ns.db.twistPattern = pat
			NOW = NOW + 30
			fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pat", 20920)
			local cur, toR, toC = "C", nil, nil
			for i = 1, 40 do
				NOW = NOW + 0.5
				local top = (ns.BuildQueue() or {})[1]
				if cur == "C" and top == 20293 then
					fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pat" .. i, 20293); cur = "R"; toR = toR or i
				elseif cur == "R" and top == 20920 then
					fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pat" .. i, 20920); cur = "C"; toC = toC or i
				elseif top and top ~= 20920 and top ~= 20293 and top ~= 6603 then
					fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-pat" .. i, top)
				end
			end
			assert(toR and toC, pat .. ": the rotation swaps to Righteousness and back")
			swapAt[pat] = { toR, toC - toR }
		end
		assert(swapAt["2/1"][1] < swapAt["3/1"][1], "2/1: the rotation swaps to Righteousness after fewer Command swings than 3/1")
		assert(swapAt["3/3"][2] > swapAt["3/1"][2], "3/3: the rotation stays on Righteousness longer than 3/1")
		assert(swapAt["3/1"][2] == swapAt["2/1"][2], "3/1 and 2/1: the same single Righteousness swing")
		ns.db.twistPattern = nil
		KNOWN = savedK
		if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
		ns.API.RebuildSpellBookIndex(true); ns.Sim.InvalidateTalents()
		NOW = NOW + 30
		ns.API.NoteSpellCast(P.SealRighteousness)
		NOW = NOW + 2.5
	end
	-- the twist tracker pops up with Unsealed Wrath, shows the seal and SWAP
	ns.Twist.Refresh()
	assert(not (RCRotationsTwist and RCRotationsTwist.shown), "twist tracker hidden without Unsealed Wrath")
	SlashCmdList.RCROT("twist preview")
	assert(RCRotationsTwist.shown and RCRotationsTwist.bar.shown, "/rcr twist preview shows it unlocked before Unsealed Wrath")
	assert(RCRotationsTwist.name.text == "Command (preview)", "preview label")
	assert(RCRotationsTwist.grip.shown, "unlocked: the resize grip shows")
	RCRotationsTwist.grip:GetScript("OnMouseDown")(RCRotationsTwist.grip)
	RCRotationsTwist.grip:GetScript("OnMouseUp")(RCRotationsTwist.grip)
	assert(type(ns.db.twistSize) == "table", "resizing saves the size")
	RCRotationsTwist.layout()
	SlashCmdList.RCROT("twist preview")
	assert(not RCRotationsTwist.shown, "preview off hides it again")
	ns.db.twistLocked = nil
	KNOWN[1310735] = true
	ns.Twist.Refresh()
	assert(RCRotationsTwist and RCRotationsTwist.shown, "twist tracker shows with Unsealed Wrath")
	ns.db.showTwist = false -- the Options switch
	ns.Twist.Refresh()
	assert(not RCRotationsTwist.shown, "turned off in Options: no tracker even with Unsealed Wrath")
	ns.db.showTwist = nil
	ns.lastQueue = { ns.Spell.Paladin.SealCommand } -- the rotation shows the swap too
	ns.Twist.Refresh()
	assert(RCRotationsTwist.name.text == "Righteousness", "tracker shows the seal you have, got " .. tostring(RCRotationsTwist.name.text))
	assert(RCRotationsTwist.swap.text == "SWAP", "tracker says SWAP on the swing to change seal")
	ns.lastQueue = { ns.Spell.Paladin.Judgement, ns.Spell.Paladin.SealCommand }
	ns.Twist.Refresh()
	assert(RCRotationsTwist.swap.text == "NEXT", "Judgement first: tracker says NEXT, got " .. tostring(RCRotationsTwist.swap.text))
	ns.lastQueue = nil
	-- any seal with an Echo: Wisdom shows its echoes out of 3 and SWAP at 3
	do
		local wasCombat = COMBAT
		COMBAT = true
		NOW = NOW + 1
		ns.API.NoteSpellCast(P.SealWisdom)
		NOW = NOW + 1
		ns.Twist.Refresh()
		assert(RCRotationsTwist.name.text == "Wisdom", "tracker shows Seal of Wisdom, got " .. tostring(RCRotationsTwist.name.text))
		assert(RCRotationsTwist.pips[3].shown, "Wisdom: 3 echo pips")
		assert(RCRotationsTwist.swap.text == "", "Wisdom, not 3 echoes yet: no SWAP")
		NOW = NOW + 9
		ns.Twist.Refresh()
		assert(ns.API.EchoStacks(1328206) == 3, "Wisdom: 3 echoes stored, got " .. tostring(ns.API.EchoStacks(1328206)))
		assert(RCRotationsTwist.swap.text == "SWAP", "Wisdom at 3 echoes: SWAP")
		NOW = NOW + 1
		ns.API.NoteSpellCast(P.SealLight)
		NOW = NOW + 1
		ns.Twist.Refresh()
		assert(RCRotationsTwist.name.text == "Light", "tracker shows Seal of Light")
		NOW = NOW + 1
		ns.API.NoteSpellCast(P.SealCrusader)
		ns.Twist.Refresh()
		assert(RCRotationsTwist.name.text == "Crusader (no echoes)", "Crusader stores no echoes, got " .. tostring(RCRotationsTwist.name.text))
		assert(not RCRotationsTwist.pips[1].shown, "Crusader: no pips")
		NOW = NOW + 1
		ns.API.NoteSpellCast(P.SealRighteousness)
		NOW = NOW + 2.5
		COMBAT = wasCombat
		ns.Twist.Refresh()
	end
	assert(not RCRotationsTwist.bar.shown, "locked by default: no lock bar")
	SlashCmdList.RCROT("twist unlock")
	assert(RCRotationsTwist.bar.shown, "/rcr twist unlock shows the lock bar to drag it")
	-- the Options button locks and unlocks it again
	if not ns.optSerial then ns.ToggleOptions(); ns.ToggleOptions() end
	local ob = _G["RCRotationsOptions" .. ns.optSerial].twistBtn
	ob:GetScript("OnClick")(ob)
	assert(not RCRotationsTwist.bar.shown, "Options button locks the twist tracker")
	ob:GetScript("OnClick")(ob)
	assert(RCRotationsTwist.bar.shown, "Options button unlocks it to move again")
	-- and it follows the HUD lock
	ns.UI.SetLocked(true)
	assert(not RCRotationsTwist.bar.shown, "locking the HUD locks the twist tracker")
	ns.UI.SetLocked(false)
	assert(RCRotationsTwist.bar.shown, "unlocking the HUD unlocks it")
	ns.UI.SetLocked(true)
	SlashCmdList.RCROT("twist unlock")
	RCRotationsTwist.patButton:GetScript("OnClick")(RCRotationsTwist.patButton)
	assert(select(3, ns.API.TwistPattern()) == "3/3", "pattern button cycles 3/1 -> 3/3")
	-- the 3/3 label on the tracker itself switches too, even locked
	ns.db.twistLocked = true
	ns.Twist.Refresh()
	RCRotationsTwist.patternButton:GetScript("OnClick")(RCRotationsTwist.patternButton)
	assert(select(3, ns.API.TwistPattern()) == "2/1", "clicking the pattern on the tracker: 3/3 -> 2/1")
	assert(RCRotationsTwist.pattern.text == "2/1", "tracker shows the new pattern")
	RCRotationsTwist.patternButton:GetScript("OnClick")(RCRotationsTwist.patternButton)
	assert(select(3, ns.API.TwistPattern()) == "3/1", "and round to 3/1")
	ns.db.twistLocked = false
	ns.Twist.Refresh()
	RCRotationsTwist.patButton:GetScript("OnClick")(RCRotationsTwist.patButton)
	ns.db.twistPattern, ns.db.twistLocked = nil, nil
	KNOWN[1310735] = nil
	ns.Twist.Refresh()
	-- auto-pick: Unsealed Wrath known -> Seal Twist
	KNOWN[1310735] = true
	local autoWas0 = ns.db.roleAuto
	ns.db.roleAuto = nil
	ns.db.role, ns.db.shockAuto, ns.API.shockCheckAt = "damage", nil, 0
	ns.SyncAutoRole()
	assert(ns.db.role == "twist", "damage Paladin with Unsealed Wrath switched to Seal Twist")
	KNOWN[1310735] = nil
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.db.roleAuto = autoWas0
	ns.db.role = "twist"
	local seen = {}
	for _ = 1, 4 do
		local q = ns.BuildQueue()
		if q[1] then seen[q[1]] = true end
	end
	NOW = NOW + 1
	ns.db.role = "shockadin"
	if ns.InvalidateAPLCache then ns.InvalidateAPLCache() end
	local q = ns.BuildQueue()
	assert(q[1], "shockadin: suggests something in a fight")
	-- Holy Shock known: a damage Paladin becomes a Shockadin once
	local autoWas = ns.db.roleAuto
	ns.db.roleAuto = nil
	ns.db.role, ns.db.shockAuto, ns.API.shockCheckAt = "damage", nil, 0
	ns.SyncAutoRole()
	assert(ns.db.role == "shockadin", "damage Paladin with Holy Shock switched to Shockadin")
	ns.db.role = "damage"
	ns.API.shockCheckAt = 0
	ns.SyncAutoRole()
	assert(ns.db.role == "damage", "only once: picking Damage again sticks")
	ns.db.roleAuto = autoWas
	ns.db.role = roles[1]
	if ns.InvalidateAPLCache then ns.InvalidateAPLCache() end
	report.paladin = "twist+shockadin"

	-- a WoWSims Forever Retribution export (seal twisting with Unsealed Wrath)
	-- imported as-is: it must run the whole rotation, not only Auto Attack
	for id in RET_EXPORT:gmatch('"spellId":(%d+)') do KNOWN[tonumber(id)] = true end
	if ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	local okI, msgI = ns.Sim.ImportText(RET_EXPORT, "Forever Ret")
	assert(okI, "WoWSims Forever export imports: " .. tostring(msgI))
	local castsI = tonumber(tostring(msgI):match("(%d+) spells"))
	assert(castsI and castsI >= 7, "WoWSims Forever export: most of it converts (" .. tostring(msgI) .. ")")
	local usable = C_Spell.IsSpellUsable
	C_Spell.IsSpellUsable = function(id) if id == 24239 or id == 24274 or id == 24275 then return false, false end return usable(id) end
	TARGET, COMBAT, AURAS_SECRET = true, true, true
	fire("PLAYER_TARGET_CHANGED")
	NOW = NOW + 30
	local got, order = {}, {}
	for t = 1, 60 do
		NOW = NOW + 0.5
		local q = ns.BuildQueue()
		local id = q[1]
		if id and id ~= 6603 then
			got[id] = (got[id] or 0) + 1
			if t % 2 == 0 then
				order[#order + 1] = id
				fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. t, id)
			end
		end
	end
	C_Spell.IsSpellUsable = usable
	AURAS_SECRET = false
	assert(order[1] == 20920, "imported rotation: starts by asking for Seal of Command (got " .. tostring(order[1]) .. ")")
	for _, need in ipairs({ { 20271, "Judgement" }, { 10333, "Holy Strike" }, { 20293, "twist to Seal of Righteousness" }, { 20924, "Consecration" } }) do
		assert(got[need[1]], "imported rotation suggests " .. need[2])
	end
	assert(not got[24239], "Hammer of Wrath only below 20% health")
	-- the twist: Righteousness only ever after Command, Command again after it
	local swaps = 0
	for i = 2, #order do
		if order[i] == 20293 then swaps = swaps + 1 end
	end
	assert(swaps >= 2, "imported rotation keeps twisting (" .. swaps .. " swaps to Righteousness)")
	ns.Sim.RemoveImport("PALADIN", ns.Sim.Spec(), "import/forever_ret")
	if ns.InvalidateTick then ns.InvalidateTick() end
end
-- nothing to press (a low level character): melee classes get Auto Attack
do
	local saved = KNOWN
	KNOWN = {}
	if ns.API and ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	ns.db.role = roles[1]
	TARGET, COMBAT = true, true
	fire("PLAYER_TARGET_CHANGED")
	local q = ns.BuildQueue()
	local melee = ns.CLASS_DAMAGE_ICON[CLASS_FILE] == "melee"
	-- the melee play style of a caster/ranged class counts too
	for _, r in ipairs(roles) do
		if r == "melee" then ns.db.role = r; melee = true end
	end
	if ns.InvalidateTick then ns.InvalidateTick() end
	if ns.InvalidateAPLCache then ns.InvalidateAPLCache() end
	q = ns.BuildQueue()
	if melee then
		if q[1] ~= 6603 then error("nothing to press: expected Auto Attack, got " .. tostring(q[1])) end
		if q.soon and q.soon[6603] then error("Auto Attack should flash when not swinging yet") end
		local was = C_Spell.IsCurrentSpell
		C_Spell.IsCurrentSpell = function(id) return id == 6603 end
		q = ns.BuildQueue()
		C_Spell.IsCurrentSpell = was
		if q[1] ~= 6603 or not (q.soon and q.soon[6603]) then error("Auto Attack must not flash while already swinging") end
		ns.db.autoAttack = false
		q = ns.BuildQueue()
		ns.db.autoAttack = nil
		if q[1] == 6603 then error("Auto Attack shown though turned off") end
	elseif q[1] == 6603 then
		error("Auto Attack suggested for a " .. CLASS_FILE)
	end
	TARGET = false
	q = ns.BuildQueue()
	if q[1] == 6603 then error("Auto Attack suggested with no target") end
	report.auto = melee and "auto attack" or "-"
	KNOWN = saved
	if ns.API and ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
end
report.flash = report.flash or 0
report.buffs = report.buffs or 0
report.list = ns.UsingBuiltInList and ns.UsingBuiltInList() and "built-in" or "other"
REPORT = report
"""


def run(cls, cid, no_secrets=False):
    L = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    g.ADDON_DIR = ROOT
    g.TOC_FILE = "RCRotations_Camelot.toc"
    g.BUILD_TOC = 16001
    g.CLASS_FILE = cls
    g.CLASS_ID = cid
    g.NO_SECRETS_WANTED = no_secrets
    g.RET_EXPORT = open(os.path.join(ROOT, "tools", "fixtures", "forever_ret_twist.json"), encoding="utf-8").read()
    L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read() + "\n" + RUN)
    r = g.REPORT
    print("  second flash:", cls, g.SECOND_FLASH)
    if cls == "PALADIN":
        print("  level 20:", g.PAL20, "| long cds:", g.LONGCD)
        print(g.WHY20)
    if cls == "WARRIOR":
        print("  range:", g.RANGE_SEEN, "| plate:", g.PLATE_YARDS, "| items 3.5:", g.ITEM_YARDS, "| plate size:", g.PLATE_EST)
    if cls == "WARRIOR" and os.environ.get("SHOW_PLATECHECK"):
        print(g.PLATECHECK)
    if cls == "PALADIN" and os.environ.get("SHOW_PLATECHECK"):
        print(g.SPELLCHECK)
    roles = {str(k): int(v) for k, v in r.roles.items()}
    seen = g.BUFFS_SEEN
    buffs = [int(seen[i]) for i in range(1, len(seen) + 1)] if seen else []
    return roles, str(r.missing), str(r.list), int(r.flash), buffs


NEW_TOON = r"""
-- an account that already has a Warrior on a picked rotation
RCRotationsDB = { simPick = { ["WARRIOR:0"] = "picked.json" }, role = "tank", scale = 1.3 }
RCRotationsCharDB = nil
local ns = {}
for line in io.lines(ADDON_DIR .. "/" .. TOC_FILE) do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then
		local chunk = assert(loadfile(ADDON_DIR .. "/" .. line))
		chunk("RCRotations", ns)
	end
end
for _, f in ipairs(ALLFRAMES) do
	local fn = f.scripts.OnEvent
	if fn and (not f.events or f.events.ADDON_LOADED) then pcall(fn, f, "ADDON_LOADED", "RCRotations") end
end
NT_PICK = ns.db.simPick and ns.db.simPick["WARRIOR:0"] or "none"
NT_ROLE = tostring(ns.db.role)
NT_SCALE = ns.db.scale
"""


def new_toon_check():
    """A new character starts on Auto, not on another character's pick."""
    L = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    g.ADDON_DIR = ROOT
    g.TOC_FILE = "RCRotations_Camelot.toc"
    g.BUILD_TOC = 16001
    g.CLASS_FILE = "WARRIOR"
    g.CLASS_ID = 1
    g.NO_SECRETS_WANTED = False
    L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read() + "\n" + NEW_TOON)
    ok = g.NT_PICK == "none" and g.NT_ROLE != "tank" and g.NT_SCALE == 1.3
    print("%s new character starts on Auto (pick %s, role %s, scale kept %s)" % (
        "OK  " if ok else "FAIL", g.NT_PICK, g.NT_ROLE, g.NT_SCALE))
    return ok


COMBO_UI = r"""
local ns = {}
for line in io.lines(ADDON_DIR .. "/" .. TOC_FILE) do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then
		local chunk = assert(loadfile(ADDON_DIR .. "/" .. line))
		chunk("RCRotations", ns)
	end
end
for _, ev in ipairs({ "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD" }) do
	for _, f in ipairs(ALLFRAMES) do
		local fn = f.scripts.OnEvent
		if fn and (not f.events or f.events[ev]) then pcall(fn, f, ev, "RCRotations") end
	end
end
for _, fn in ipairs(TIMERS) do pcall(fn) end
TIMERS = {}
ns.ToggleOptions()
local opt = ns.UI.options
CU_SHOWN = opt and opt.RefreshCombo and opt.RefreshCombo() and true or false
local names = {}
for _, f in ipairs(ns.Sim.Finishers()) do names[#names + 1] = f.name end
CU_NAMES = table.concat(names, ",")
if #names > 0 then
	ns.Sim.SetFinisherAt(names[1], 4)
	CU_SET = ns.Sim.FinisherAt(names[1])
	ns.Sim.SetFinisherAt(names[1], 0)
	CU_CLEARED = ns.Sim.FinisherAt(names[1]) == nil
end
"""


def combo_ui_check():
    """The combo point finisher card shows for Rogues and Druids only."""
    ok_all = True
    for cls, cid, want in (("DRUID", 11, True), ("ROGUE", 4, True), ("MAGE", 8, False), ("WARRIOR", 1, False)):
        L = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
        g = L.globals()
        g.ADDON_DIR = ROOT
        g.TOC_FILE = "RCRotations_Camelot.toc"
        g.BUILD_TOC = 16001
        g.CLASS_FILE = cls
        g.CLASS_ID = cid
        g.NO_SECRETS_WANTED = False
        L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read() + "\n" + COMBO_UI)
        ok = bool(g.CU_SHOWN) == want and (not want or (g.CU_SET == 4 and g.CU_CLEARED))
        ok_all = ok_all and ok
        print("%s combo point card %s for %s (%s)" % ("OK  " if ok else "FAIL", "shown" if g.CU_SHOWN else "hidden", cls,
                                                     g.CU_NAMES))
    return ok_all


PLATES_ALT = NEW_TOON.replace(
    'RCRotationsDB = { simPick = { ["WARRIOR:0"] = "picked.json" }, role = "tank", scale = 1.3 }',
    'RCRotationsDB = { hidePlates = true, plateClickThrough = true }\nRCRotationsCharDB = { charReady = 1, hidePlates = false }'
).replace("RCRotationsCharDB = nil\n", "") + """
for _, f in ipairs(ALLFRAMES) do
	local fn = f.scripts.OnEvent
	if fn and (not f.events or f.events.PLAYER_ENTERING_WORLD) then pcall(fn, f, "PLAYER_ENTERING_WORLD", true, false) end
end
PA_ON = ns.db.hidePlates
PA_DIST = CVARS.nameplateMaxDistance
PA_SHOW = CVARS.nameplateShowEnemies
"""


def plates_alt_check():
    """Name-only plates turned on on one character are on for every character
    (the game keeps nameplate settings per character)."""
    L = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    g.ADDON_DIR = ROOT
    g.TOC_FILE = "RCRotations_Camelot.toc"
    g.BUILD_TOC = 16001
    g.CLASS_FILE = "MAGE"
    g.CLASS_ID = 8
    g.NO_SECRETS_WANTED = False
    L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read() + "\n" + PLATES_ALT)
    ok = g.PA_ON is True and g.PA_DIST == "60" and g.PA_SHOW == "1"
    print("%s nameplates on an alt: option %s, distance %s, enemy plates %s" % (
        "OK  " if ok else "FAIL", g.PA_ON, g.PA_DIST, g.PA_SHOW))
    return ok


def hidden_name_check():
    """In the game, comparing a hidden (secret) value is an error, which this test's
    stand-in can't copy for table == string. Core's cast target check must ask
    issecretvalue before it compares the name (that error stopped every cast being
    noted in combat, 1.5.36-1.5.37)."""
    import re
    src = open(os.path.join(ROOT, "Core.lua"), encoding="utf-8").read()
    body = src[src.index("local function castOnSomeoneElse"):]
    body = body[:body.index("\nend\n")]
    first_if = re.search(r"\n\tif (.+?) then", body).group(1)
    ok = first_if.strip().startswith("(issecretvalue and issecretvalue(who))")
    print(("OK  " if ok else "FAIL") + " cast target check asks issecretvalue before comparing: " + first_if.strip())
    return ok


def main():
    failed = 0 if hidden_name_check() else 1
    failed += 0 if new_toon_check() else 1
    failed += 0 if plates_alt_check() else 1
    failed += 0 if combo_ui_check() else 1
    allmissing = set()
    for cls, cid in CLASSES:
        try:
            roles, missing, lst, flashes, buffs = run(cls, cid)
        except Exception as e:  # noqa: BLE001
            failed += 1
            print("FAIL %-8s %s" % (cls, str(e)[:600]))
            continue
        allmissing.update(missing.split())
        empty = [r for r, n in roles.items() if n == 0]
        status = "OK  " if not empty and flashes > 0 else "FAIL"
        if empty or flashes == 0:
            failed += 1
        print("%s %-8s list=%s  buffs reminded with none up: %s  action-bar flash in %d/%d roles  combat ticks with a suggestion: %s%s" % (
            status, cls, lst, buffs, flashes, len(roles), ", ".join("%s %d/40" % kv for kv in sorted(roles.items())),
            ("  (nothing suggested for: %s)" % ", ".join(empty)) if empty else ""))
    if allmissing:
        print("APIs the addon looked up that this test doesn't provide: " + " ".join(sorted(allmissing)))
    print("ALL PASS" if not failed else "%d FAILED" % failed)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
