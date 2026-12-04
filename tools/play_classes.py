#!/usr/bin/env python3
"""Play every class's rotations like a levelling player would, and look for
the spells the addon gets hung up on.

  pip install lupa
  python3 tools/play_classes.py              # summary + every problem
  python3 tools/play_classes.py DRUID -v     # one class, every sequence

For each class, each of its WoW Forever rotations (the starter for levels 1-9,
the levelling rotations for 10-59, the WoWSims end-game ones for 60), at levels
5/9 (starter), 10/20/30/40/50 (levelling) or 60 (end game),
in two worlds:
  visible  the game shows the addon everything
  hidden   Forever in combat: no buffs or debuffs, energy, combo points and
           cooldowns are secret
it plays three pulls of 20 global cooldowns with a break between them:
buffing up out of combat, then casting whatever the addon suggests. Buffs
and debuffs last their real Forever duration (game data), cooldowns run,
Lightning Shield loses charges as you get hit, combo points and energy are
built and spent.

It fails a session when the addon
  - suggests a spell that's on cooldown,
  - suggests a buff of yours that's still up (charges left, most of its time left),
  - suggests a debuff that's on the target with most of its time left,
  - suggests a spell you haven't learned, or one your Druid form can't cast,
  - casts the same cooldown/aura spell 3 times running,
  - shows nothing to press for 4 global cooldowns in a row (6 for melee that
    auto-attacks between cooldowns: Paladin, Rogue, Warrior),
  - never puts a long buff back up after it fell off (out of combat, where
    the game shows your buffs again).
"""
import json
import os
import sys

import lupa.luajit21 as lupa_mod

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import audit_classes as A  # noqa: E402

ROOT = A.ROOT
VERBOSE = "-v" in sys.argv
ONLY = [a.upper() for a in sys.argv[1:] if not a.startswith("-")]

DATA = json.load(open(os.path.join(ROOT, "tools", "fixtures", "forever_class_data.json"), encoding="utf-8"))
# game data gets a few wrong for our purpose
AURA_FIX = {"hunter's mark": "enemy", "prowl": None, "stealth": None}
# debuffs that stack or are refreshed on purpose
STACKING = {"sunder armor", "expose armor", "faerie fire", "faerie fire (feral)", "lacerate", "scorch",
            "shadow vulnerability", "curse of agony", "flame shock"}
# a rotation's main filler, cast over and over on purpose
FILLER = {"frostbolt", "fireball", "shadow bolt", "smite", "wrath", "lightning bolt", "arcane blast", "mind flay",
          "heroic strike", "sinister strike", "maul", "claw", "raptor strike", "searing pain", "arcane explosion",
          "starfire", "holy fire", "wrack", "mutilate", "backstab", "lacerate", "auto shot", "steady shot"}
# damage spells whose aura is a side effect (chill, slow, ground effect, channel)
SIDE_EFFECT = {"thunder clap", "hemorrhage", "frostbolt", "fireball", "frostfire bolt", "blizzard", "wing clip",
               "mind flay", "consecration", "flamestrike", "arcane missiles", "hurricane", "rain of fire",
               "drain life", "drain soul", "wrack", "holy shield", "mortal strike", "bloodthirst"}
# self buffs a rotation re-casts on purpose (seal twisting, combo point refresh)
RECAST_OK = {"ice barrier", "seal of righteousness", "seal of command", "seal of the crusader", "seal of wisdom", "seal of light",
             "seal of justice", "seal of fury", "slice and dice", "tiger's fury", "bloodrage", "berserker rage",
             "recklessness", "blood fury", "berserking", "evasion", "sprint", "shield block", "barkskin",
             "power word: shield", "rejuvenation", "renew", "regrowth"}
ENERGY_COST = {"claw": 45, "shred": 60, "rake": 40, "rip": 30, "ferocious bite": 35, "ravage": 60, "pounce": 50,
               "sinister strike": 45, "eviscerate": 35, "slice and dice": 25, "backstab": 60, "rupture": 25,
               "gouge": 45, "kick": 25, "garrote": 50, "ambush": 60, "cheap shot": 60, "kidney shot": 25,
               "expose armor": 25, "hemorrhage": 35, "mutilate": 60, "ghostly strike": 40}

PLAY_LUA = r"""
local function lowname(id) local n = nm(id); return n and n:lower() or nil end
local IID = 0
local function addAura(where, id, dur, charges)
	local n = nm(id)
	for i = #where, 1, -1 do if where[i].name == n then table.remove(where, i) end end
	IID = IID + 1
	table.insert(where, { spellId = id, name = n, harmful = where == AURAS.target, expires = dur > 0 and (NOW + dur) or 0,
		dur = dur, count = charges or 0, iid = IID, charges = charges })
end
local function findEnv(where, n)
	for _, a in ipairs(where) do if a.name and a.name:lower() == n then return a end end
end
local function expire()
	for _, where in pairs(AURAS) do
		for i = #where, 1, -1 do
			local a = where[i]
			if a.expires and a.expires > 0 and a.expires <= NOW then table.remove(where, i) end
		end
	end
end

-- secret cooldowns in combat (hidden world)
local plainCD = C_Spell.GetSpellCooldown
C_Spell.GetSpellCooldown = function(id)
	local t = plainCD(id)
	if SECRET_CD and COMBAT then
		return { startTime = NEWSECRET(t.startTime), duration = NEWSECRET(t.duration), isEnabled = true, modRate = 1 }
	end
	return t
end
C_Spell.GetSpellPowerCost = function(id)
	local n = lowname(id) or ""
	local cost = PYENERGY[n]
	if cost then return { { type = 3, cost = cost } } end
	return {}
end
local GUIDN = 0
local oldGUID = UnitGUID
function UnitGUID(u) if u == "target" then return "Creature-0-0-0-0-" .. GUIDN end return oldGUID(u) end

-- melee classes auto-attack between cooldowns: a few empty global cooldowns are normal
MELEE_GAP = { PALADIN = 6, ROGUE = 6, WARRIOR = 6 }
function RUN_PLAY(file, level, form, hidden)
	-- the rotation, forced
	ns.db.simPick = ns.db.simPick or {}
	local _, token, spec = ns.Sim.Rotations()
	ns.db.simPick[token .. ":" .. spec] = file
	ns.db.simBlock, ns.db.cpAt = nil, nil
	LEVEL, CP, STEALTH, CD, CDLEN, ENERGY = level, 0, false, {}, {}, 100
	FORM_NOW = form and FORMS[form] or nil
	if CLASS_FILE == "WARRIOR" then FORM_NOW = (form == "defensive") and FORMS.defensive or FORMS.battle end
	AURAS = { player = {}, target = {} }
	PLATES = {} -- one mob at a time, as when levelling
	SECRET_POWER, SECRET_CD, AURAS_NONE = hidden, hidden, hidden
	PLAYER_HP = 1000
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
	local bundled = ns.SimData and ns.SimData.specs and ns.SimData.specs[CLASS_FILE]
	for _, rot in ipairs(bundled and bundled[0] or {}) do
		for _, it in ipairs(rot.list or {}) do
			if it.id and NAMEOF[it.id] and knownAt(it.id) then
				local n = nm(it.id)
				local have = false
				for _, id in pairs(book) do if nm(id) == n then have = true end end
				if not have then KNOWN[it.id] = true end
			end
		end
	end
	for id in pairs(KNOWN) do
		local n = nm(id)
		if n == "Blood Fury" or n == "Berserking" or n == "Elune's Light" or n == "War Stomp" then KNOWN[id] = nil end
	end
	if ns.API and ns.API.InvalidateSpells then pcall(ns.API.InvalidateSpells, true) end
	NOW = NOW + 3600
	local out = { seq = {}, problems = {} }
	local function prob(s) out.problems[#out.problems + 1] = s end
	local function top()
		local q = ns.BuildQueue() or {}
		for i = 1, 3 do
			if q[i] and q[i] ~= 6603 and not (q.soon and q.soon[q[i]]) then return q[i], q end
		end
		return nil, q
	end
	local everBuffed = {}
	local function cast(id, inCombat, label)
		local n = lowname(id) or ""
		local info = PYDATA[n]
		out.seq[#out.seq + 1] = (label or "") .. (nm(id) or tostring(id))
		fire("UNIT_SPELLCAST_SENT", "player", "Bandit", "Cast-" .. #out.seq, id)
		fire("UNIT_SPELLCAST_SUCCEEDED", "player", "Cast-" .. #out.seq, id)
		if info then
			if info.cd and info.cd > 1.5 then CD[nm(id)] = NOW + info.cd; CDLEN[nm(id)] = info.cd end
			if info.aura == "self" and (info.dur or 0) > 0 then
				addAura(AURAS.player, id, info.dur, info.charges ~= 0 and info.charges or nil)
				everBuffed[n] = info.dur
			elseif info.aura == "enemy" and (info.dur or 0) > 0 then
				addAura(AURAS.target, id, info.dur)
			end
		end
		if n == "shadowform" then FORM_NOW = FORMS.shadow end
		if n:find("^aspect of") then -- aspects: a buff with no end (one at a time)
			for i = #AURAS.player, 1, -1 do
				if AURAS.player[i].name and AURAS.player[i].name:lower():find("^aspect of") then table.remove(AURAS.player, i) end
			end
			addAura(AURAS.player, id, 0)
		end
		if CLASS_FILE == "WARRIOR" then
			if n == "battle stance" then FORM_NOW = FORMS.battle elseif n == "defensive stance" then FORM_NOW = FORMS.defensive
			elseif n == "berserker stance" then FORM_NOW = FORMS.berserker end
		end
		if CLASS_FILE == "DRUID" then
			if n == "cat form" then FORM_NOW = FORMS.cat elseif n == "bear form" or n == "dire bear form" then FORM_NOW = FORMS.bear end
		end
		-- debuffs a cast puts on the target besides its own (talents)
		if n == "searing pain" then addAura(AURAS.target, 1293696, 10) end
		local cost = PYENERGY[n]
		if cost then ENERGY = math.max(0, ENERGY - cost) end
		if FINISH[n] then CP = 0 elseif BUILDERS[n] then CP = math.min(5, CP + 1) end
		fire("UNIT_AURA", "target"); fire("UNIT_AURA", "player")
	end
	-- out of combat: put your buffs up (only self buffs and forms)
	local function prep(tag)
		COMBAT = false
		TARGET = false
		fire("PLAYER_TARGET_CHANGED")
		local lastPrep
		for i = 1, 6 do
			NOW = NOW + 1.5
			expire()
			pcall(ns.Tick)
			local id = top()
			local n = id and lowname(id)
			local info = n and PYDATA[n]
			if not (info and info.aura == "self") and not (n and (n:find("form") or n:find("stance"))) then break end
			if n == lastPrep then prob(nm(id) .. " suggested again right after casting it (out of combat)") end
			lastPrep = n
			cast(id, false, "+")
		end
	end
	local nothingRun, last, run = 0, nil, 0
	for pull = 1, 3 do
		prep("pre")
		-- buffs that fell off should have come back by now (game shows buffs out of combat)
		if pull > 1 then
			for n, dur in pairs(everBuffed) do
				if dur >= 60 and not findEnv(AURAS.player, n) and not RECAST_OK[n] then
					prob("never puts " .. n .. " back up after it fell off")
				end
			end
		end
		GUIDN = GUIDN + 1
		AURAS.target = {}
		CP = 0
		TARGET, COMBAT = true, true
		fire("PLAYER_TARGET_CHANGED")
		fire("PLAYER_REGEN_DISABLED")
		fire("PLAYER_ENTER_COMBAT")
		for step = 1, 20 do
			NOW = NOW + 1.5
			ENERGY = math.min(100, ENERGY + 15)
			-- you get hit: shields with charges lose one every other global cooldown
			if step % 2 == 0 then
				for i = #AURAS.player, 1, -1 do
					local a = AURAS.player[i]
					if a.charges then
						a.charges = a.charges - 1
						a.count = a.charges
						if a.charges <= 0 then table.remove(AURAS.player, i) end
					end
				end
			end
			expire()
			pcall(ns.Tick)
			update(0.2)
			local id = top()
			if not id then
				nothingRun = nothingRun + 1
				out.seq[#out.seq + 1] = "·"
				last, run = nil, 0
				if nothingRun == (MELEE_GAP[CLASS_FILE] or 4) then prob("nothing to press for 4 global cooldowns (pull " .. pull .. ")") end
			else
				nothingRun = 0
				local n = lowname(id) or ""
				local info = PYDATA[n]
				if SIDE[n] then info = { cd = info and info.cd or 0 } end
				if not KNOWN[id] then prob("suggests " .. tostring(nm(id)) .. ", not learned at " .. level) end
				local c = CD[nm(id)]
				if c and c - NOW > 2.5 then prob(nm(id) .. " suggested while on cooldown (" .. math.floor(c - NOW) .. " s left)") end
				local fk = FORM_NOW and FORM_NOW.key
				local cform = fk == "CatForm" and "cat" or (fk == "BearForm" and "bear") or nil
				if CLASS_FILE == "DRUID" and DRUIDSPELL[n] and not SHIFT[n] then
					if (cform == "cat" and not CAT_OK[n]) or (cform == "bear" and not BEAR_OK[n]) then
						prob(cform .. " form: suggests " .. nm(id))
					end
				end
				if info and info.aura == "self" and not RECAST_OK[n] then
					local a = findEnv(AURAS.player, n)
					if a and ((a.charges and a.charges > 0) or (a.expires > 0 and (a.expires - NOW) > 0.5 * a.dur) or a.expires == 0) then
						prob(nm(id) .. " suggested while still up" .. (a.charges and (" (" .. a.charges .. " charges)") or ""))
					end
				end
				if info and info.aura == "enemy" and not STACKING[n] then
					local a = findEnv(AURAS.target, n)
					if a and a.expires > 0 and (a.expires - NOW) > 0.5 * a.dur then
						prob(nm(id) .. " suggested while still on the target (" .. math.floor(a.expires - NOW) .. " s left)")
					end
				end
				local hung = info and ((info.cd or 0) > 1.5 or info.aura ~= nil) and not STACKING[n] and not RECAST_OK[n]
				if n == last then run = run + 1 else last, run = n, 1 end
				if run == 3 and hung then prob(nm(id) .. " cast 3 times in a row") end
				if run == 8 and not FILLER[n] then prob(nm(id) .. " cast 8 times in a row") end
				cast(id, true)
			end
		end
		COMBAT = false
		fire("PLAYER_REGEN_ENABLED")
		-- the mob dies; a break
		NOW = NOW + 15
		expire()
		out.seq[#out.seq + 1] = "|"
	end
	for _, e in ipairs(ns.Sim.errors or {}) do prob("addon error: " .. tostring(e.err or e)); break end
	if ns.Sim.errors then wipe(ns.Sim.errors) end
	return out
end

function ROT_LIST()
	local bundled = ns.SimData and ns.SimData.specs and ns.SimData.specs[CLASS_FILE]
	local out = {}
	for _, rot in ipairs(bundled and bundled[0] or {}) do
		out[#out + 1] = { file = rot.file, name = rot.name, role = rot.role or "", starter = rot.starter and true or false,
			levelling = rot.levelling and true or false }
	end
	return out
end
"""


def class_data(cls):
    ab = DATA[cls.lower()]["abilities"]
    out = {}
    for name, a in ab.items():
        n = name.lower()
        aura = AURA_FIX.get(n, a.get("aura")) if n in AURA_FIX else a.get("aura")
        out[n] = {"cd": a.get("cooldown") or 0, "dur": a.get("duration") or 0, "charges": a.get("charges") or 0,
                  "aura": aura}
    return out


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
    g.ENV_SECRET_POWER = False
    g.PYNAMES = L.table_from({int(k): v for k, v in names["ids"].items()})
    g.PYALL = L.table_from(names["names"])
    g.PYLEARN = L.table_from(A.forever_learn(cls))
    g.OVERRIDE = L.table_from(A.NAME_OVERRIDE)
    g.PYFORE = L.table_from(A.forever_rank_names())
    g.AURA_OK = A.lua_set(L, A.AURA_SPELLS)
    g.SELF_OK = A.lua_set(L, A.SELF_SPELLS)
    g.FINISH = A.lua_set(L, A.FINISHERS)
    g.BUILDERS = A.lua_set(L, {"claw", "shred", "rake", "ravage", "pounce", "mangle", "primal bite", "sinister strike",
                               "backstab", "gouge", "garrote", "hemorrhage", "ghostly strike", "cheap shot", "ambush",
                               "mutilate", "shank"})
    g.STEALTH_OPENERS = A.lua_set(L, A.STEALTH_OPENERS)
    g.CAT_OK = A.lua_set(L, A.CAT | {"faerie fire", "feral charge", "shifting power", "primal bite"})
    g.BEAR_OK = A.lua_set(L, A.BEAR | {"faerie fire", "feral charge", "primal bite"})
    g.SHIFT = A.lua_set(L, {"cat form", "bear form", "dire bear form", "moonkin form"})
    g.DRUIDSPELL = A.lua_set(L, (set(A.LEARN["DRUID"]) - {"elune's light"}) | A.CAT | A.BEAR) if cls == "DRUID" else L.table()
    data = class_data(cls)
    g.PYDATA = L.table_from({k: L.table_from({kk: vv for kk, vv in v.items() if vv is not None}) for k, v in data.items()})
    g.PYENERGY = L.table_from(ENERGY_COST)
    g.STACKING = A.lua_set(L, STACKING)
    g.RECAST_OK = A.lua_set(L, RECAST_OK)
    g.SIDE = A.lua_set(L, SIDE_EFFECT)
    g.FILLER = A.lua_set(L, FILLER)
    L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read() + "\n" + A.LUA + "\n" + PLAY_LUA)
    rots = [dict(r) for r in g.ROT_LIST().values()]
    results = []
    for r in rots:
        levels = [6, 9] if r["starter"] else ([10, 20, 30, 40, 50] if r["levelling"] else [60])
        if "feralcat" in (r["file"] or ""):
            levels = [lv for lv in levels if lv >= 20]  # Cat Form comes at 20
        name = (r["name"] or "").lower()
        form = None
        if cls == "DRUID":
            form = "cat" if "cat" in name else ("bear" if "bear" in name else None)
        if cls == "WARRIOR":
            form = "defensive" if ("prot" in name or r["role"] == "tank") else "battle"
        for lvl in levels:
            for hidden in (False, True):
                out = g.RUN_PLAY(r["file"], lvl, form, hidden)
                seq = [out.seq[i] for i in range(1, len(out.seq) + 1)]
                probs = list(dict.fromkeys(out.problems[i] for i in range(1, len(out.problems) + 1)))
                results.append(dict(rot=r["name"], level=lvl, hidden=hidden, seq=seq, problems=probs))
    return results


def main():
    total = bad = 0
    allprobs = {}
    for cls, cid in A.CLASSES:
        if ONLY and cls not in ONLY:
            continue
        try:
            res = run_class(cls, cid)
        except Exception as e:  # noqa: BLE001
            print("ERROR %s %s" % (cls, str(e)[:1500]))
            bad += 1
            continue
        for r in res:
            total += 1
            tag = "%s %s lvl%d %s" % (cls, r["rot"], r["level"], "hidden" if r["hidden"] else "visible")
            if r["problems"]:
                bad += 1
                print("FAIL " + tag + ": " + "; ".join(r["problems"]))
                for p in r["problems"]:
                    key = cls + ": " + p.split(" (")[0]
                    allprobs[key] = allprobs.get(key, 0) + 1
            if VERBOSE and not r["problems"]:
                print("ok   " + tag)
            if VERBOSE or r["problems"]:
                print("     " + " > ".join(r["seq"]))
    print("%d sessions, %d with problems" % (total, bad))
    if allprobs:
        print("\nBy problem:")
        for k, v in sorted(allprobs.items(), key=lambda kv: -kv[1]):
            print("  %3d  %s" % (v, k))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
