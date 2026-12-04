#!/usr/bin/env python3
"""Class and spec audit for WoW Forever: plays every class, role (and Druid
form) at levels 10, 20, 40 and 60 against a target dummy, with auras readable
and with auras hidden (Forever in combat), and checks what RCRotations
suggests.

  pip install lupa
  python3 tools/audit_classes.py            # summary + failures
  python3 tools/audit_classes.py -v         # every scenario's sequence

Each scenario: target a mob out of combat (what's suggested to open?), then
14 global cooldowns of combat where the suggested spell is "cast": its debuff
or buff is put up, cooldowns start, combo points are built and spent.

Fails when a scenario
  - suggests nothing in combat,
  - suggests a spell the character doesn't know yet,
  - suggests a Druid spell the current form can't cast,
  - keeps suggesting a debuff/buff that is already up (3 times in a row),
  - (Druid cat / Rogue) opens without stealth, or suggests no opener while stealthed.
"""
import json
import os
import sys

import lupa.luajit21 as lupa_mod

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VERBOSE = "-v" in sys.argv
VLEVELS = [int(a[2:]) for a in sys.argv[1:] if a.startswith("-l")] or [10, 20, 40, 60]
ONLY = [a.upper() for a in sys.argv[1:] if not a.startswith("-")]

CLASSES = [("WARRIOR", 1), ("PALADIN", 2), ("HUNTER", 3), ("ROGUE", 4), ("PRIEST", 5),
           ("SHAMAN", 7), ("MAGE", 8), ("WARLOCK", 9), ("DRUID", 11)]
LEVELS = [int(x) for x in os.environ.get("AUDIT_LEVELS", "10,20,40,60").split(",")]

# Level each spell is learned (Classic trainer levels; talents at the level the
# tree reaches them). Anything not listed counts as level 40.
LEARN = {
    "DRUID": {"wrath": 1, "healing touch": 1, "mark of the wild": 1, "moonfire": 4, "rejuvenation": 4, "thorns": 6,
              "entangling roots": 8, "bear form": 10, "demoralizing roar": 10, "growl": 10, "maul": 10, "regrowth": 12,
              "enrage": 12, "bash": 14, "swipe": 16, "faerie fire": 18, "cat form": 20, "claw": 20, "prowl": 20,
              "rip": 20, "starfire": 20, "shred": 22, "rake": 24, "tiger's fury": 24, "dash": 26, "cower": 28,
              "faerie fire (feral)": 99, "ferocious bite": 32, "ravage": 32, "pounce": 36, "frenzied regeneration": 36,
              "hurricane": 40, "innervate": 40, "dire bear form": 40, "feral charge": 20, "feral charge cat": 20,
              "insect swarm": 30, "nature's grasp": 10, "barkskin": 44, "tranquility": 30, "swiftmend": 40,
              "moonkin form": 40, "nature's swiftness": 30, "elune's light": 99},
    "WARRIOR": {"heroic strike": 1, "battle stance": 1, "battle shout": 1, "charge": 4, "rend": 4, "thunder clap": 6,
                "hamstring": 8, "bloodrage": 10, "defensive stance": 10, "sunder armor": 10, "taunt": 10,
                "overpower": 12, "shield bash": 12, "demoralizing shout": 14, "revenge": 14, "shield block": 16,
                "cleave": 20, "execute": 24, "berserker stance": 30, "intercept": 30, "slam": 30,
                "berserker rage": 32, "whirlwind": 36, "pummel": 38, "victory rush": 6, "shield wall": 28},
    "PALADIN": {"seal of righteousness": 1, "holy light": 1, "devotion aura": 1, "blessing of might": 4,
                "judgement": 4, "seal of the crusader": 6, "holy strike": 6, "divine protection": 6,
                "hammer of justice": 8, "purify": 8, "lay on hands": 10, "blessing of wisdom": 14,
                "retribution aura": 16, "exorcism": 20, "flash of light": 20, "consecration": 20,
                "seal of command": 20, "seal of fury": 10, "hammer of wrath": 44, "righteous fury": 16},
    "HUNTER": {"raptor strike": 1, "auto shot": 1, "serpent sting": 4, "aspect of the monkey": 4,
               "arcane shot": 6, "hunter's mark": 6, "concussive shot": 8, "aspect of the hawk": 10,
               "wing clip": 12, "mongoose bite": 16, "multi-shot": 18, "aimed shot": 20, "scorpid sting": 22,
               "rapid fire": 26, "viper sting": 36, "volley": 40},
    "ROGUE": {"sinister strike": 1, "eviscerate": 1, "stealth": 1, "backstab": 4, "gouge": 6, "evasion": 8,
              "slice and dice": 10, "sprint": 10, "kick": 12, "garrote": 14, "expose armor": 14, "ambush": 18,
              "rupture": 20, "cheap shot": 26, "kidney shot": 30, "riposte": 20, "ghostly strike": 20,
              "hemorrhage": 30, "blade flurry": 30, "adrenaline rush": 40},
    "PRIEST": {"smite": 1, "lesser heal": 1, "power word: fortitude": 1, "shadow word: pain": 4,
               "power word: shield": 6, "renew": 8, "mind blast": 10, "inner fire": 12, "heal": 16,
               "holy fire": 20, "mind flay": 20, "flash heal": 20, "devouring plague": 20,
               "vampiric embrace": 30, "shadowform": 40, "greater heal": 40, "shadow word: death": 32},
    "SHAMAN": {"lightning bolt": 1, "rockbiter weapon": 1, "healing wave": 1, "earth shock": 4,
               "lightning shield": 8, "flame shock": 10, "searing totem": 10, "flametongue weapon": 10,
               "strength of earth totem": 10, "frost shock": 20, "lesser healing wave": 20,
               "windfury weapon": 30, "chain lightning": 32, "stormstrike": 40, "windfury totem": 32},
    "MAGE": {"fireball": 1, "frost armor": 1, "arcane intellect": 1, "frostbolt": 4, "fire blast": 6,
             "arcane missiles": 8, "frost nova": 10, "arcane explosion": 14, "flamestrike": 16, "blizzard": 20,
             "pyroblast": 20, "evocation": 20, "scorch": 22, "cone of cold": 26, "ice armor": 30,
             "mage armor": 34},
    "WARLOCK": {"shadow bolt": 1, "demon skin": 1, "immolate": 1, "summon imp": 1, "corruption": 4,
                "curse of weakness": 4, "life tap": 6, "curse of agony": 8, "drain soul": 10,
                "summon voidwalker": 10, "drain life": 14, "searing pain": 18, "rain of fire": 20,
                "demon armor": 20, "shadowburn": 20, "siphon life": 30, "curse of the elements": 32,
                "conflagrate": 40, "curse of shadow": 44, "soul fire": 48},
}

# Spells that put a debuff on the target or a buff on you (seen as "up" once cast)
AURA_SPELLS = {
    "faerie fire", "faerie fire (feral)", "moonfire", "insect swarm", "rake", "rip", "demoralizing roar",
    "tiger's fury", "mark of the wild", "thorns", "rejuvenation", "regrowth", "cat form", "bear form",
    "dire bear form", "moonkin form", "prowl", "rend", "demoralizing shout", "thunder clap", "battle shout",
    "hamstring", "battle stance", "defensive stance", "berserker stance", "seal of righteousness",
    "seal of command", "seal of the crusader", "seal of fury", "seal of wisdom", "seal of light",
    "blessing of might", "blessing of wisdom", "blessing of kings", "devotion aura", "retribution aura",
    "righteous fury", "hunter's mark", "serpent sting", "scorpid sting", "viper sting", "aspect of the hawk",
    "aspect of the monkey", "slice and dice", "rupture", "garrote", "expose armor", "stealth",
    "shadow word: pain", "power word: fortitude", "inner fire", "power word: shield", "shadowform",
    "devouring plague", "vampiric embrace", "renew", "flame shock", "lightning shield", "frost armor",
    "ice armor", "mage armor", "arcane intellect", "corruption", "immolate", "curse of agony",
    "curse of weakness", "curse of the elements", "curse of shadow", "siphon life", "demon skin",
    "demon armor",
}
SELF_SPELLS = {
    "tiger's fury", "mark of the wild", "thorns", "rejuvenation", "regrowth", "cat form", "bear form",
    "dire bear form", "moonkin form", "prowl", "battle shout", "battle stance", "defensive stance",
    "berserker stance", "seal of righteousness", "seal of command", "seal of the crusader", "seal of fury",
    "seal of wisdom", "seal of light", "blessing of might", "blessing of wisdom", "blessing of kings",
    "devotion aura", "retribution aura", "righteous fury", "aspect of the hawk", "aspect of the monkey",
    "slice and dice", "stealth", "power word: fortitude", "inner fire", "power word: shield", "shadowform",
    "renew", "lightning shield", "frost armor", "ice armor", "mage armor", "arcane intellect", "demon skin",
    "demon armor", "bloodrage", "berserker rage", "evocation", "life tap",
}
FINISHERS = {"rip", "ferocious bite", "eviscerate", "slice and dice", "rupture", "kidney shot", "expose armor"}
STEALTH_OPENERS = {"ravage", "pounce", "shred", "rake", "claw", "ambush", "cheap shot", "garrote", "sinister strike"}
# Druid spells each form can cast
CAT = {"faerie fire", "feral charge", "shifting power", "primal bite", "claw", "shred", "rake", "rip", "ferocious bite", "tiger's fury", "ravage", "pounce", "prowl",
       "faerie fire (feral)", "feral charge cat", "mangle (cat)", "mangle", "berserk", "cower", "dash"}
BEAR = {"faerie fire", "feral charge", "primal bite", "maul", "swipe", "growl", "demoralizing roar", "bash", "enrage", "frenzied regeneration",
        "faerie fire (feral)", "feral charge", "mangle (bear)", "mangle", "lacerate", "berserk"}
# Data keys whose game name a plain split of the key doesn't give
NAME_OVERRIDE = {"FaerieFireFeral": "Faerie Fire (Feral)", "Moonkin": "Moonkin Form", "DireBear": "Dire Bear Form",
                 "MangleCat": "Mangle", "MangleBear": "Mangle", "FrenziedRegen": "Frenzied Regeneration",
                 "FeralChargeCat": "Feral Charge Cat", "TigersFury": "Tiger's Fury"}

LUA = r"""
local ns = {}
local files = {}
for line in io.lines(ADDON_DIR .. "/RCRotations_Camelot.toc") do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then files[#files + 1] = line end
end
-- names first, so every rank of a spell shares its name (as in game)
NAMEOF = {}
for id, n in pairs(PYNAMES) do NAMEOF[id] = n end
local function nm(id) return NAMEOF[id] end
C_Spell.GetSpellName = function(id) return type(id) == "number" and (NAMEOF[id] or ("Spell" .. id)) or nil end
local oldInfo = C_Spell.GetSpellInfo
C_Spell.GetSpellInfo = function(id)
	local t = oldInfo(id)
	if t then t.name = C_Spell.GetSpellName(id) end
	return t
end
for _, f in ipairs(files) do
	local chunk = assert(loadfile(ADDON_DIR .. "/" .. f))
	local ok, err = pcall(chunk, "RCRotations", ns)
	if not ok then error("LOAD " .. f .. ": " .. tostring(err)) end
end
local classKey = ({ WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
	SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid" })[CLASS_FILE]
local book = ns.Spell[classKey]
local normDB = {}
for _, n in ipairs(PYALL) do normDB[(n:lower():gsub("[^%w]", ""))] = n end
for key, id in pairs(book) do
	if type(id) == "number" then
		local hum = OVERRIDE[key] or key:gsub("(%l)(%u)", "%1 %2"):gsub("of(%u)", "of %1"):gsub("(%l)of ", "%1 of ")
		NAMEOF[id] = (PYFORE and PYFORE[id]) or normDB[(hum:lower():gsub("[^%w]", ""))] or hum
	end
end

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
	for _, fn in ipairs(due) do pcall(fn) end
	for _, f in ipairs(ALLFRAMES) do
		local fn = f.scripts.OnUpdate
		if fn then pcall(fn, f, dt) end
	end
end
fire("ADDON_LOADED", "RCRotations")
fire("PLAYER_LOGIN")
fire("PLAYER_ENTERING_WORLD", true, false)
for _, fn in ipairs(TIMERS) do pcall(fn) end
TIMERS = {}
ns.db.barOnly = false
-- one target: no other mobs around
C_NamePlate.GetNamePlates = function() return {} end
C_NamePlate.GetNamePlateForUnit = function() return nil end

-- game state the scenarios drive
LEVEL, CP, STEALTH, FORM = 60, 0, false, 0
NOW = 1000
CD = {}
function UnitLevel(u) if u == "player" then return LEVEL end return LEVEL end
function GetComboPoints() if SECRET_POWER and COMBAT then return NEWSECRET(CP) end return CP end
function IsStealthed() return STEALTH end
local FORMS = { cat = { idx = 1, fid = 1, key = "CatForm" }, bear = { idx = 2, fid = 5, key = "BearForm" },
	battle = { idx = 1, fid = 17, key = "BattleStance" }, defensive = { idx = 2, fid = 18, key = "DefensiveStance" },
	shadow = { idx = 1, fid = 28, key = "Shadowform" }, berserker = { idx = 3, fid = 19, key = "BerserkerStance" } }
local FORM_NOW
function GetShapeshiftForm() return FORM_NOW and FORM_NOW.idx or 0 end
function GetShapeshiftFormID() return FORM_NOW and FORM_NOW.fid or nil end
function GetShapeshiftFormInfo(i)
	if FORM_NOW and FORM_NOW.idx == i then return 134400, true, true, book[FORM_NOW.key] end
	return 134400, false, true, nil
end
function UnitPower(u, t)
	if t == 4 then return SECRET_POWER and COMBAT and NEWSECRET(CP) or CP end
	if t == 3 then return SECRET_POWER and NEWSECRET(ENERGY or 80) or (ENERGY or 80) end
	if t == 1 then return 50 end
	if t == 0 or t == nil then return 2400 end -- mana: 80% of 3000
	return 80
end
local oldHealth = UnitHealth
function UnitHealth(u) if u == "player" then return PLAYER_HP or 900 end return oldHealth(u) end
function UnitPowerMax(u, t) if t == 4 then return 5 end if t == 0 or t == nil then return 3000 end return 100 end
C_Spell.GetSpellCooldown = function(id)
	local n = nm(id) or id
	local c = CD[n]
	if c and c > NOW then
		-- the game reports when the cooldown started and its full length
		local len = (CDLEN and CDLEN[n]) or (c - NOW + 0.01)
		return { startTime = c - len, duration = len, isEnabled = true, modRate = 1 }
	end
	return { startTime = 0, duration = 0, isEnabled = true, modRate = 1 }
end
C_Spell.GetSpellPowerCost = function(id)
	local n = (nm(id) or ""):lower()
	local cost = ({ claw = 45, shred = 60, rake = 40, rip = 30, ["ferocious bite"] = 35, ravage = 60, pounce = 50 })[n]
	if cost then return { { type = 3, cost = cost } } end
	return {}
end
C_Spell.IsSpellUsable = function(id) return KNOWN[id] == true, false end
-- AUDIT_FAR: the target stands 15 yards away (melee out of range, charges in range)
if os.getenv("AUDIT_FAR") then
	C_Spell.IsSpellInRange = function(id)
		local n = (nm(id) or ""):lower()
		if n:find("charge") or n:find("intercept") then return true end
		return false
	end
	IsSpellInRange = function() return 0 end
	IsActionInRange = function() return nil end
	UnitDistanceSquared = function(u) if u == "target" then return 225, true end return 0, true end
	local gi = C_Spell.GetSpellInfo
	C_Spell.GetSpellInfo = function(id)
		local t = gi(id)
		if t then
			local n = (t.name or ""):lower()
			if n:find("charge") or n:find("intercept") then t.minRange, t.maxRange = 8, 25 else t.minRange, t.maxRange = 0, 5 end
		end
		return t
	end
end
C_Spell.IsSpellHarmful = function(id) local n = nm(id); return n ~= nil and not SELF_OK[n:lower()] end
-- seconds of cooldown by name, from the addon's own table
local CDS = {}
for id, sec in pairs(ns.COOLDOWNS or {}) do local n = nm(id); if n then CDS[n:lower()] = sec end end
for n, sec in pairs(ns.FOREVER_COOLDOWNS or {}) do CDS[n:lower()] = CDS[n:lower()] or sec end

-- cooldowns the addon's table doesn't have (the game tells it in play)
for n, sec in pairs({ premeditation = 60, vanish = 300, ["adrenaline rush"] = 300, preparation = 600,
	["blood fury"] = 120, berserking = 180, ["elune's light"] = 180, evasion = 300, sprint = 300, ["death mark"] = 60 }) do
	CDS[n] = CDS[n] or sec
end
local function lname(id) local n = nm(id); return n and n:lower() or ("spell" .. tostring(id)) end

function RUN_SCENARIO(role, level, form, hidden, talents, block, secretPower)
	SECRET_POWER = secretPower or ENV_SECRET_POWER
	ns.db.simBlock = block and { [block] = true } or nil
	-- AUDIT_CPAT="Rip=5,Eviscerate=2": finishers set in Options
	ns.db.cpAt = nil
	if os.getenv("AUDIT_CPAT") then
		ns.db.cpAt = {}
		for k, v in os.getenv("AUDIT_CPAT"):gmatch("([^=,]+)=(%d)") do ns.db.cpAt[k] = tonumber(v) end
	end
	LEVEL, CP, STEALTH, CD, ENERGY = level, 0, false, {}, 80
	FORM_NOW = form and FORMS[form] or nil
	if CLASS_FILE == "WARRIOR" then
		FORM_NOW = (role == "tank" and level >= 10) and FORMS.defensive or FORMS.battle
	end
	PLAYER_HP = (role == "heal") and 500 or 900
	AURAS = { player = {}, target = {} }
	if FORM_NOW then table.insert(AURAS.player, { spellId = book[FORM_NOW.key], name = nm(book[FORM_NOW.key]) }) end
	AURAS_NONE = hidden
	KNOWN = {}
	local learn = PYLEARN
	local function knownAt(id)
		local n = nm(id)
		if not n then return false end
		local lv = learn[n:lower()]
		if lv == nil then lv = 40 end
		return lv <= level
	end
	for _, id in pairs(book) do if type(id) == "number" and knownAt(id) then KNOWN[id] = true end end
	-- racials only for the race being tested (AUDIT_RACIAL)
	for _, r in ipairs(ns.RACIALS or {}) do
		local rn = nm(r.id)
		for id in pairs(KNOWN) do if nm(id) == rn then KNOWN[id] = nil end end
	end
	for id in pairs(KNOWN) do
		local n = nm(id)
		if n == "Blood Fury" or n == "Berserking" or n == "Elune's Light" or n == "War Stomp" then KNOWN[id] = nil end
	end
	if RACIAL_ID then KNOWN[RACIAL_ID] = true end
	local bundled = ns.SimData and ns.SimData.specs and ns.SimData.specs[CLASS_FILE]
	for _, rot in ipairs(bundled and bundled[0] or {}) do
		for _, it in ipairs(rot.list or {}) do
			if it.id and NAMEOF[it.id] and knownAt(it.id) then
				-- in game only your rank is in the spellbook; the addon finds it by name
				local n = nm(it.id)
				local have = false
				for _, id in pairs(book) do if nm(id) == n then have = true end end
				if not have then KNOWN[it.id] = true end
			end
		end
	end
	if ns.API and ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	if ns.Sim and ns.Sim.TalentPoints then ns.Sim.TalentPoints = function() return talents end end
	ns.db.role = role
	if ns.InvalidateTick then pcall(ns.InvalidateTick) end
	NOW = NOW + 120
	local out = { seq = {}, problems = {} }
	local function prob(s) out.problems[#out.problems + 1] = s end
	local function top()
		local q = ns.BuildQueue() or {}
		for i = 1, 3 do
			-- skip Attack and "coming up" icons (on cooldown / waiting for energy)
			if q[i] and q[i] ~= 6603 and not (q.soon and q.soon[q[i]]) then return q[i], q end
		end
		return nil, q
	end
	-- open: target a mob, out of combat
	COMBAT, TARGET = false, true
	fire("PLAYER_TARGET_CHANGED")
	pcall(ns.Tick)
	local pre = top()
	out.pre = pre and nm(pre) or "-"
	-- stealthed, out of combat (Druid in Cat Form, Rogue)
	if (form == "cat" and KNOWN[book.Prowl]) or (CLASS_FILE == "ROGUE") then
		STEALTH = true
		local st = top()
		out.stealth = st and nm(st) or "-"
		if not st or not STEALTH_OPENERS[lname(st)] then
			prob("stealthed: no opener (got " .. tostring(out.stealth) .. ")")
		end
		if pre and lname(pre) ~= "prowl" and lname(pre) ~= "stealth" then
			prob("out of combat with a target: suggests " .. tostring(out.pre) .. " instead of stealth")
		end
		STEALTH = false
	end
	COMBAT = true
	fire("PLAYER_REGEN_DISABLED")
	fire("PLAYER_ENTER_COMBAT")
	local last, run, any = nil, 0, false
	for step = 1, 14 do
		NOW = NOW + 1.6
		ENERGY = math.min(100, (ENERGY or 80) + 16)
		pcall(ns.Tick)
		update(0.2)
		local id, q = top()
		if os.getenv("AUDIT_DEBUG2") then
			io.stderr:write(("DBG2 cp=%s q1=%s kind=%s at=%s err=%s\n"):format(tostring(CP), tostring(q[1] and nm(q[1])),
				tostring(q.soon and q[1] and q.soon[q[1]]), tostring(ns.Sim.FinisherAt("Eviscerate")), tostring(ns.Sim.errors and ns.Sim.errors[1] and (ns.Sim.errors[1].err or ns.Sim.errors[1]))))
		end
		if os.getenv("AUDIT_DEBUG") and step == 1 and FORM_NOW and FORM_NOW.key == "CatForm" then
			local D = ns.Spell.Druid
			io.stderr:write(("DBG claw=%s fc=%s fc2=%s known=%s/%s res=%s hostile=%s err=%s\n"):format(
				tostring(ns.API.RangeState(D.Claw, { hostile = true })), tostring(ns.API.RangeState(1238122, { hostile = true })),
				tostring(ns.API.RangeState(D.FeralCharge, { hostile = true })), tostring(KNOWN[1238122]), tostring(KNOWN[D.FeralCharge]),
				tostring(ns.API.Resolve(1238122)), tostring(ns.API.Hostile()), tostring(C_Spell.IsSpellInRange(D.Claw, "target")) .. "/" .. tostring(ns.SpellInRange(D.Claw)) .. "/" .. tostring(ns.API.NeedsRange(D.Claw, {hostile=true})) .. "/" .. tostring((ns.API.TargetRangeBand("target")))))
		end
		if id then
			any = true
			local n = lname(id)
			out.seq[#out.seq + 1] = (nm(id) or tostring(id)) .. ((FINISH[n] and os.getenv("AUDIT_CPAT")) and ("@" .. CP) or "")
			if not KNOWN[id] then prob("suggests " .. tostring(nm(id)) .. " (" .. id .. "), not learned at " .. level) end
			local fk = FORM_NOW and FORM_NOW.key
			local cform = fk == "CatForm" and "cat" or (fk == "BearForm" and "bear") or nil
			if cform == "cat" and DRUIDSPELL[n] and not CAT_OK[n] and not SHIFT[n] then
				prob("Cat Form: suggests " .. nm(id) .. " (can't cast in Cat Form)")
			end
			if cform == "bear" and DRUIDSPELL[n] and not BEAR_OK[n] and not SHIFT[n] then
				prob("Bear Form: suggests " .. nm(id) .. " (can't cast in Bear Form)")
			end
			if cform == "cat" and CP >= 5 and (n == "claw" or n == "shred" or n == "rake") then
				prob("5 combo points but suggests " .. nm(id) .. " (no finisher)")
			end
			if n == last then run = run + 1 else last, run = n, 1 end
			if run >= 3 and AURA_OK[n] then prob(nm(id) .. " suggested again and again while already up") end
			-- cast it
			fire("UNIT_SPELLCAST_SENT", "player", "Bandit", "Cast-" .. step, id)
			fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. step, id)
			if AURA_OK[n] then
				local where = SELF_OK[n] and AURAS.player or AURAS.target
				local dup = false
				for _, a in ipairs(where) do if a.name == nm(id) then dup = true end end
				if not dup then table.insert(where, { spellId = id, name = nm(id), harmful = not SELF_OK[n] }) end
			end
			if CLASS_FILE == "DRUID" then
				if n == "cat form" then FORM_NOW = FORMS.cat elseif n == "bear form" or n == "dire bear form" then FORM_NOW = FORMS.bear end
			end
			if n == "shadowform" then FORM_NOW = FORMS.shadow end
			if CDS[n] and CDS[n] > 1.5 then CD[nm(id)] = NOW + CDS[n] end
			if nm(id) == nm(RACIAL_ID or 0) then
				CD[nm(id)] = NOW + 180
				if os.getenv("AUDIT_DEBUG") then io.stderr:write("DBG cast " .. tostring(id) .. " " .. tostring(nm(id)) .. " " .. tostring((ns.API.Cooldown(id))) .. " now " .. NOW .. "\n") end
			end
			-- energy: what the cast cost, then 1.6 s of regen (10 a second)
			if cform == "cat" then
				local c = C_Spell.GetSpellPowerCost(id)
				ENERGY = math.max(0, (ENERGY or 80) - ((c[1] and c[1].cost) or 0))
			end
			if FINISH[n] then CP = 0 elseif BUILDERS[n] then CP = math.min(5, CP + 1) end
			fire("UNIT_AURA", "target"); fire("UNIT_AURA", "player")
		else
			local s1 = q and q[1] and q.soon and q.soon[q[1]] and nm(q[1])
			out.seq[#out.seq + 1] = s1 and ("(" .. s1 .. ")") or "·"
		end
	end
	-- a long buff you cast (Lightning Shield, Battle Shout, Inner Fire) still
	-- counts as up a minute later, auras hidden or not
	if any then
		NOW = NOW + 60
		pcall(ns.Tick)
		local id2 = top()
		local n2 = id2 and nm(id2)
		local dur = n2 and ns.FOREVER_DURATIONS and ns.FOREVER_DURATIONS[n2]
		local castIt = false
		for _, sname in ipairs(out.seq) do if sname == n2 then castIt = true end end
		if castIt and SELF_OK[n2:lower()] and dur and dur >= 120 then
			prob(n2 .. " suggested again 60 s after casting it (it lasts " .. dur .. " s)")
		end
	end
	if not any then prob("nothing suggested in combat") end
	for _, e in ipairs(ns.Sim.errors or {}) do
		prob("addon error: " .. tostring(e.err or e))
		break
	end
	if ns.Sim.errors then wipe(ns.Sim.errors) end
	-- a cat (or a Rogue) has to get to its builders
	if form == "cat" or CLASS_FILE == "ROGUE" then
		local built = false
		for _, n in ipairs(out.seq) do
			local l = n:lower()
			if ({ claw = 1, shred = 1, rake = 1, ["sinister strike"] = 1, backstab = 1, mangle = 1, mutilate = 1,
				hemorrhage = 1, ["ghostly strike"] = 1, ["primal bite"] = 1 })[l] then built = true end
		end
		if not built then prob("never suggests a combo point builder (Claw, Shred, Sinister Strike...)") end
	end
	COMBAT = false
	fire("PLAYER_REGEN_ENABLED")
	return out
end

function ROLES()
	local roles, seen = {}, {}
	for i = 1, 8 do
		local r = ns.db.role or "damage"
		if seen[r] then break end
		seen[r] = true
		roles[#roles + 1] = r
		pcall(ns.CycleRole)
	end
	return roles
end
function ACTIVE_LIST()
	local rot = ns.Sim and ns.Sim.Current and ns.Sim.Current()
	return rot and rot.name or ("built-in " .. tostring(ns.ActiveSpec and ns.ActiveSpec()))
end
"""


def forever_rank_names():
    """spell ID -> name, every rank of every class spell, from Forever's game data"""
    data = json.load(open(os.path.join(ROOT, "tools", "fixtures", "forever_class_data.json"), encoding="utf-8"))
    out = {}
    for cls in data.values():
        for name, a in cls["abilities"].items():
            for r in a.get("ranks") or []:
                out[int(r["id"])] = name
    return out


def forever_learn(cls):
    """Level each ability is learned on WoW Forever (tools/fixtures/forever_class_data.json,
    from Forever's game files); talents at the earliest level their row allows. The
    hand-written LEARN table above only fills in what that file doesn't list."""
    path = os.path.join(ROOT, "tools", "fixtures", "forever_class_data.json")
    out = dict(LEARN[cls])
    try:
        data = json.load(open(path, encoding="utf-8"))[cls.lower()]["abilities"]
    except (OSError, KeyError):
        return out
    for name, a in data.items():
        if a.get("level") is not None and not a.get("passive"):
            out[name.lower()] = max(1, a["level"])
    out["faerie fire (feral)"] = 99  # not on Forever: plain Faerie Fire works in forms
    out["elune's light"] = 99
    return out


def lua_set(L, items):
    t = L.table()
    for x in items:
        t[x] = True
    return t


def run_class(cls, cid):
    names = json.load(open(os.path.join(ROOT, "tools", "fixtures", "forever_spell_names.json"), encoding="utf-8"))
    L = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    g.ADDON_DIR = ROOT
    g.TOC_FILE = "RCRotations_Camelot.toc"
    g.BUILD_TOC = 16001
    g.CLASS_FILE = cls
    g.CLASS_ID = cid
    g.NO_SECRETS_WANTED = False
    g.ENV_SECRET_POWER = bool(os.environ.get("AUDIT_SECRET_POWER"))
    if os.environ.get("AUDIT_RACIAL"):
        g.RACIAL_ID = int(os.environ["AUDIT_RACIAL"])
    g.PYNAMES = L.table_from({int(k): v for k, v in names["ids"].items()})
    g.PYALL = L.table_from(names["names"])
    g.PYLEARN = L.table_from(forever_learn(cls))
    g.OVERRIDE = L.table_from(NAME_OVERRIDE)
    g.PYFORE = L.table_from(forever_rank_names())
    g.AURA_OK = lua_set(L, AURA_SPELLS)
    g.SELF_OK = lua_set(L, SELF_SPELLS)
    g.FINISH = lua_set(L, FINISHERS)
    g.BUILDERS = lua_set(L, {"claw", "shred", "rake", "ravage", "pounce", "mangle", "primal bite", "sinister strike",
                             "backstab", "gouge", "garrote", "hemorrhage", "ghostly strike", "cheap shot", "ambush",
                             "mutilate", "shank"})
    g.STEALTH_OPENERS = lua_set(L, STEALTH_OPENERS)
    g.CAT_OK = lua_set(L, CAT)
    g.BEAR_OK = lua_set(L, BEAR)
    g.SHIFT = lua_set(L, {"cat form", "bear form", "dire bear form", "moonkin form"})
    g.DRUIDSPELL = lua_set(L, (set(LEARN["DRUID"]) - {"elune's light"}) | CAT | BEAR) if cls == "DRUID" else L.table()
    L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read() + "\n" + LUA)
    roles = list(g.ROLES().values())
    results = []
    tal_for = {"DRUID": {"damage": [0, 1, 0]}, }
    for role in roles:
        forms = [None]
        if cls == "DRUID" and role != "heal":
            forms = [None, "cat", "bear"]
        for form in forms:
            for level in LEVELS:
                if form == "cat" and level < 20:
                    continue
                if form == "bear" and level < 10:
                    continue
                pts = max(0, level - 9)
                if cls == "DRUID":
                    tal = [0, pts, 0] if form else [pts, 0, 0]
                else:
                    tal = [pts, 0, 0]
                variants = [(False, None, False), (True, None, False)]
                if form == "cat":
                    variants.append((True, 9907, False))  # Faerie Fire switched off (a player's report)
                if form == "cat" or cls == "ROGUE":
                    variants.append((True, None, True))  # energy and combo points hidden too
                for hidden, block, secret in variants:
                    out = g.RUN_SCENARIO(role, level, form, hidden, L.table_from(tal), block, secret)
                    lst = g.ACTIVE_LIST()
                    seq = [out.seq[i] for i in range(1, len(out.seq) + 1)]
                    probs = [out.problems[i] for i in range(1, len(out.problems) + 1)]
                    results.append(dict(role=role + ("/noFF" if block else "") + ("/secretpower" if secret else ""), form=form or "", level=level, hidden=hidden, list=lst,
                                        pre=out.pre, stealth=out.stealth, seq=seq, problems=probs))
    return results


def main():
    total = bad = 0
    for cls, cid in CLASSES:
        if ONLY and cls not in ONLY:
            continue
        try:
            res = run_class(cls, cid)
        except Exception as e:  # noqa: BLE001
            print("ERROR %s %s" % (cls, str(e)[:800]))
            bad += 1
            continue
        for r in res:
            total += 1
            # one problem line per scenario, deduped
            tag = "%s %s%s lvl%d %s [%s]" % (cls, r["role"], ("/" + r["form"]) if r["form"] else "", r["level"],
                                           "hidden" if r["hidden"] else "visible", r["list"])
            probs = list(dict.fromkeys(r["problems"]))
            if probs:
                bad += 1
                print("FAIL " + tag + ": " + "; ".join(probs))
            if probs or (VERBOSE and (r["level"] in VLEVELS)):
                if not probs:
                    print("     " + tag)
                print("     open: %s%s | %s" % (r["pre"], (" | stealthed: %s" % r["stealth"]) if r["stealth"] else "",
                                             " > ".join(r["seq"])))
    print("%d scenarios, %d with problems" % (total, bad))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
