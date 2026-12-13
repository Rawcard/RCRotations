#!/usr/bin/env python3
"""The WoW Forever rotations exactly as the addon has them, for the Workshop app.

Loads the addon (as WoW Forever, through the test harness) and writes every
Forever rotation in SimData: the level 1-9 starters, the levelling rotations
(built in SimData_Levelling.lua from WoWSims + levelling lines) and the WoWSims
end-game rotations. The addon keeps them in its own short form, so each one is
turned back into a WoWSims rotation (the format the app edits and saves), then
converted again with the addon's own importer (Sim.ConvertRotation) and checked
against the original: a rotation saved from the app unchanged plays the same.

  python3 tools/forever_workshop.py            check every rotation round-trips
  (build_workshop_data.py imports forever_rotations() from here)
"""
import json
import os
import sys

import lupa.luajit21 as lupa_mod

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

# class token -> the app's class folder name
CLASS_DIR = {"DRUID": "druid", "HUNTER": "hunter", "MAGE": "mage", "PALADIN": "paladin", "PRIEST": "priest",
             "ROGUE": "rogue", "SHAMAN": "shaman", "WARLOCK": "warlock", "WARRIOR": "warrior"}

BOOT = r"""
local ns = {}
for line in io.lines(ADDON_DIR .. "/RCRotations_Camelot.toc") do
	line = line:gsub("\r", "")
	if line:match("%.lua$") then
		local ok, err = pcall(assert(loadfile(ADDON_DIR .. "/" .. line)), "RCRotations", ns)
		if not ok then error("LOAD " .. line .. ": " .. tostring(err)) end
	end
end
assert(ns.GAME == "forever", "not loaded as WoW Forever")
WS_NS = ns
"""

# Addon short form -> WoWSims rotation JSON (Lua side, so it walks the addon's
# own tables). The mirror image of SimImport.lua's convertValue/convertAction.
REVERSE = r"""
local UNIT = { player = { type = "Self" }, target = { type = "CurrentTarget" }, pet = { type = "Pet" } }
local OPS = { ["=="] = "OpEq", ["~="] = "OpNe", ["<"] = "OpLt", ["<="] = "OpLe", [">"] = "OpGt", [">="] = "OpGe" }
local MATH = { ["+"] = "OpAdd", ["-"] = "OpSub", ["*"] = "OpMul", ["/"] = "OpDiv" }
local EXEC = { [0.20] = "E20", [0.25] = "E25", [0.35] = "E35", [0.45] = "E45", [0.90] = "E90" }
local TOTEM = { "Fire", "Earth", "Water", "Air" }
local ECLIPSE = { neutral = "NeutralPhase", solar = "SolarPhase", lunar = "LunarPhase" }
local PERCENT = { currentHealthPercent = true, currentManaPercent = true }

local function num(n)
	local s = string.format("%.10g", n)
	return s
end
local function const(v, pct)
	if v == true or v == false then
		return { const = { val = tostring(v) } }
	end
	if pct then
		return { const = { val = num(v * 100) .. "%" } }
	end
	return { const = { val = num(v) } }
end
local function sid(id) return { spellId = id } end

local value
value = function(n, pct)
	if type(n) ~= "table" then
		return const(n, pct)
	end
	local k = n.k
	if k == "and" or k == "or" then
		local vals = {}
		for i, v in ipairs(n.v) do vals[i] = value(v) end
		return { [k] = { vals = vals } }
	elseif k == "max" or k == "min" then
		local vals = {}
		for i, v in ipairs(n.v) do vals[i] = value(v) end
		return { [k] = { vals = vals } }
	elseif k == "not" then
		return { ["not"] = { val = value(n.v[1]) } }
	elseif k == "cmp" or k == "math" then
		local a, b = n.v[1], n.v[2]
		local pa = type(b) == "table" and PERCENT[b.k]
		local pb = type(a) == "table" and PERCENT[a.k]
		return { [k] = { op = (k == "cmp" and OPS or MATH)[n.op], lhs = value(a, pa), rhs = value(b, pb) } }
	end
	local body = {}
	if n.id then
		if k:find("^aura") then
			body.auraId = sid(n.id)
		elseif k:find("^talent") then
			body.talentId = sid(n.id)
		else
			body.spellId = sid(n.id)
		end
	end
	if n.unit and UNIT[n.unit] then
		if k:find("^dot") then
			body.targetUnit = UNIT[n.unit]
		else
			body.sourceUnit = UNIT[n.unit]
		end
	end
	if k == "isExecutePhase" then
		body.threshold = EXEC[n.pct] or "E20"
	elseif k == "targetIsMobType" then
		local m = tostring(n.mob or "")
		body.mobType = "MobType" .. m:sub(1, 1):upper() .. m:sub(2)
	elseif k == "auraShouldRefresh" then
		body.maxOverlap = value(n.overlap or 0)
	elseif k == "energyTimeToTarget" then
		body.targetEnergy = value(n.target or 0)
	elseif k == "focusTimeToTarget" then
		body.targetFocus = value(n.target or 0)
	elseif k == "druidCurrentEclipsePhase" then
		body.eclipsePhase = ECLIPSE[n.phase] or "NeutralPhase"
	elseif k == "totemRemainingTime" then
		body.totemType = TOTEM[n.slot or 1] or "Fire"
	end
	return { [k] = body }
end

function WS_REVERSE(list)
	local items = {}
	for i, it in ipairs(list) do
		local action
		if it.hold then
			action = { wait = { duration = { const = { val = "0.1s" } } } }
		elseif it.ch then
			action = { channelSpell = { spellId = sid(it.id) } }
		else
			action = { castSpell = { spellId = sid(it.id) } }
		end
		if it.c ~= nil then
			action.condition = value(it.c)
		end
		items[i] = { action = action }
	end
	return { type = "TypeAPL", prepullActions = {}, priorityList = items }
end

-- deep compare, numbers within a hair
local function same(a, b, path)
	if type(a) == "number" and type(b) == "number" then
		if math.abs(a - b) <= 1e-9 * math.max(1, math.abs(a)) then return true end
		return false, path .. ": " .. a .. " vs " .. b
	end
	if type(a) ~= type(b) then
		return false, path .. ": " .. type(a) .. " vs " .. type(b)
	end
	if type(a) ~= "table" then
		if a == b then return true end
		return false, path .. ": " .. tostring(a) .. " vs " .. tostring(b)
	end
	for k, v in pairs(a) do
		local ok, why = same(v, b[k], path .. "." .. tostring(k))
		if not ok then return false, why end
	end
	for k in pairs(b) do
		if a[k] == nil then return false, path .. "." .. tostring(k) .. ": extra" end
	end
	return true
end
WS_SAME = same
"""


def _to_lua(L, v):
    if isinstance(v, dict):
        t = L.table()
        for k, x in v.items():
            t[k] = _to_lua(L, x)
        return t
    if isinstance(v, list):
        t = L.table()
        for i, x in enumerate(v):
            t[i + 1] = _to_lua(L, x)
        return t
    return v


def _to_py(L, v):
    if lupa_mod.lua_type(v) != "table":
        return v
    keys = list(v.keys())
    if keys and all(isinstance(k, int) for k in keys) and sorted(keys) == list(range(1, len(keys) + 1)):
        return [_to_py(L, v[i]) for i in range(1, len(keys) + 1)]
    if not keys:
        return []  # only the lists (priorityList, prepullActions, vals) are ever empty
    return {str(k): _to_py(L, v[k]) for k in keys}


def _boot():
    L = lupa_mod.LuaRuntime(unpack_returned_tuples=True)
    g = L.globals()
    g.ADDON_DIR = ROOT
    g.TOC_FILE = "RCRotations_Camelot.toc"
    g.BUILD_TOC = 16001
    g.CLASS_FILE = "SHAMAN"
    g.CLASS_ID = 7
    g.NO_SECRETS_WANTED = True
    L.execute(open(os.path.join(ROOT, "tools", "forever_env.lua"), encoding="utf-8").read())
    L.execute(BOOT)
    L.execute(REVERSE)
    return L, g


def forever_rotations(check=True):
    """Every Forever rotation as Workshop entries. With check, each one must
    convert back (through the addon's importer) to exactly the list the addon has."""
    L, g = _boot()
    ns = g.WS_NS
    out, problems = [], []
    for token in sorted(CLASS_DIR):
        specs = ns.SimData.specs[token]
        if specs is None or specs[0] is None:
            continue
        rots = specs[0]
        for i in range(1, len(rots) + 1):
            r = rots[i]
            rot = _to_py(L, g.WS_REVERSE(r.list))
            if check:
                back, rep = ns.Sim.ConvertRotation(_to_lua(L, json.loads(json.dumps(rot))))
                res = g.WS_SAME(r.list, back, "list")
                ok, why = (res, None) if isinstance(res, bool) else res
                if not ok:
                    problems.append("%s %s: %s" % (token, r.name, why))
                for kind in ("unsupported", "dropped"):
                    t = rep[kind]
                    if t is not None and len(list(t.keys())):
                        problems.append("%s %s: %s %s" % (token, r.name, kind, sorted(t.keys())))
            group = "starter" if r.starter else ("levelling" if r.levelling else "endgame")
            out.append({
                "cls": CLASS_DIR[token], "spec": "forever", "token": token, "specIndex": 0, "game": "forever",
                "group": group, "name": str(r.name), "file": str(r.file),
                "rotation": rot,
            })
    return out, problems


def main():
    rots, problems = forever_rotations()
    for p in problems:
        print("PROBLEM", p)
    groups = {}
    for r in rots:
        groups[r["group"]] = groups.get(r["group"], 0) + 1
    print("%d Forever rotations %s, %d problems" % (len(rots), groups, len(problems)))
    sys.exit(1 if problems else 0)


if __name__ == "__main__":
    main()
