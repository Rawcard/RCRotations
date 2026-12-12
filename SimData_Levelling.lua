-- Levelling rotations for WoW Forever, levels 10-59.
--
-- Levels 1-9: every class uses its Starter rotation. From level 10 (your first
-- talent point) Auto picks the levelling rotation for the tree you put the most
-- points in. At 60 it moves on to the WoWSims end-game rotations
-- (SimData_Forever.lua), and a window lets you pick one.
--
-- Each levelling rotation starts from the matching WoWSims rotation, minus what
-- only pays off in long raid fights (Sunder Armor x5, Expose Armor, Recklessness,
-- Bane of Doom...), plus a few levelling lines. Mobs die fast, so the point is
-- damage now. Spells you haven't learned yet are skipped; a caster whose main
-- spell isn't learned yet gets their basic nuke (Sim.NukeFallback).
--
--   from      the WoWSims rotation to start from (its file)
--   drop      spell IDs to take out of it (every line that casts them)
--   first     lines put before it, last: lines put after it
--   list      a list written here instead of "from"
--   fallback  a list written here, used if WoWSims drops the "from" rotation
--   talents   which tree it's for (points per tree; only the shape matters)
--   requires  a talent you must have (Paladin Unsealed Wrath: seal twisting)
--   style     Paladin playstyle (twist, shockadin), as in Options
local addonName, ns = ...
if ns.GAME ~= "forever" then
	return
end
local specs = ns.SimData and ns.SimData.specs
if not specs then
	return
end

-- condition helpers (the same shapes the WoWSims converter writes)
local function nobuff(id) return { k = "auraIsInactive", id = id, unit = "player" } end
local function buff(id) return { k = "auraIsActive", id = id, unit = "player" } end
local function nodot(id) return { k = "not", v = { { k = "dotIsActive", id = id, unit = "target" } } } end
local function known(id) return { k = "spellIsKnown", id = id } end
local function notknown(id) return { k = "not", v = { known(id) } } end
local function all(...) return { k = "and", v = { ... } } end
local function cmp(op, a, b) return { k = "cmp", op = op, v = { a, b } } end
local function targets(op, n) return cmp(op, { k = "numberTargets" }, n) end
local function mana(op, pct) return cmp(op, { k = "currentManaPercent", unit = "player" }, pct) end
local function health(op, pct) return cmp(op, { k = "currentHealthPercent", unit = "player" }, pct) end
local function inRange(id) return { k = "spellInRange", id = id } end
local EXECUTE = { k = "isExecutePhase", pct = 0.2 }

-- Warriors: Battle Shout up, then the rotation, then dump rage
local WARRIOR_FIRST = { { c = nobuff(6673), id = 6673 } } -- Battle Shout
local WARRIOR_LAST = {
	{ c = all(targets(">=", 2), cmp(">=", { k = "currentRage" }, 20)), id = 6343 }, -- Thunder Clap
	{ c = cmp(">=", { k = "currentRage" }, 30), id = 78 }, -- Heroic Strike
}

-- Warlocks: WoWSims taps at level-60 mana numbers; levelling taps when low on
-- mana and not low on health
local LIFE_TAP = { { c = all(mana("<", 0.25), health(">", 0.6)), id = 1454 } }

-- Shamans: Searing Totem whenever no fire totem is down. Fire Nova sets off
-- your fire totem, so without one it can't be cast (and Magma Totem is too
-- dear for levelling).
local FIRE_TOTEM = { c = cmp("==", { k = "totemRemainingTime", slot = 1 }, 0), id = 10438 } -- Searing Totem

local LEVELLING = {
	DRUID = {
		{ name = "Balance (levelling)", file = "forever/levelling/druid/balance", role = "damage", talents = { 1, 0, 0 },
			from = "forever/druid/balance/apls/default" },
		-- "feralcat"/"feralbear" in the file: Auto matches it to your form
		{ name = "Feral Cat (levelling)", file = "forever/levelling/druid/feralcat", role = "damage", talents = { 0, 1, 0 },
			from = "forever/druid/feralcat/apls/adaptive", drop = { 9907, 29166 } }, -- Faerie Fire, Innervate
		{ name = "Feral Bear (levelling)", file = "forever/levelling/druid/feralbear", role = "tank", talents = { 0, 1, 0 },
			from = "forever/druid/feralbear/apls/adaptive" },
	},
	HUNTER = {
		{ name = "Beast Mastery (levelling)", file = "forever/levelling/hunter/bm", role = "range", talents = { 1, 0, 0 },
			from = "forever/hunter/dps/builds/bm",
			first = { { c = nobuff(13165), id = 13165 } }, -- Aspect of the Hawk
			last = { { c = inRange(2973), id = 2973 } } }, -- Raptor Strike when a mob reaches you
		{ name = "Marksmanship (levelling)", file = "forever/levelling/hunter/mm", role = "range", talents = { 0, 1, 0 },
			from = "forever/hunter/dps/builds/mm",
			first = { { c = nobuff(13165), id = 13165 } },
			last = { { c = inRange(2973), id = 2973 } } },
		{ name = "Survival (levelling)", file = "forever/levelling/hunter/sv", role = "range", talents = { 0, 0, 1 },
			from = "forever/hunter/dps/builds/sv",
			first = { { c = nobuff(13165), id = 13165 } },
			last = { { c = inRange(2973), id = 2973 } } },
		{ name = "Survival melee (levelling)", file = "forever/levelling/hunter/sv_melee", role = "melee", talents = { 0, 0, 1 },
			from = "forever/hunter/dps/builds/sv_melee",
			first = { { c = all(nobuff(13163), nobuff(13165)), id = 13165 } } },
	},
	MAGE = {
		{ name = "Arcane (levelling)", file = "forever/levelling/mage/arcane", role = "damage", talents = { 1, 0, 0 },
			from = "forever/mage/dps/apls/arcane" },
		{ name = "Fire (levelling)", file = "forever/levelling/mage/fire", role = "damage", talents = { 0, 1, 0 },
			from = "forever/mage/dps/apls/deepFire" },
		{ name = "Frost (levelling)", file = "forever/levelling/mage/frost", role = "damage", talents = { 0, 0, 1 },
			from = "forever/mage/dps/apls/frost", drop = { 12472 } }, -- Cold Snap
	},
	PALADIN = {
		-- one seal, judged and put back up, Holy Strike on cooldown
		{ name = "Retribution (levelling)", file = "forever/levelling/paladin/ret", role = "damage", talents = { 0, 0, 1 },
			list = {
				{ c = all(known(20375), nobuff(20375), nobuff(21084)), id = 20375 }, -- Seal of Command
				{ c = all(notknown(20375), nobuff(21084)), id = 21084 }, -- Seal of Righteousness
				{ id = 20271 }, -- Judgement
				{ c = EXECUTE, id = 24275 }, -- Hammer of Wrath
				{ id = 679 }, -- Holy Strike
				{ c = all(targets(">=", 2), mana(">=", 0.4)), id = 26573 }, -- Consecration
				{ c = mana(">=", 0.5), id = 879 }, -- Exorcism
			} },
		{ name = "Retribution seal twist (levelling)", file = "forever/levelling/paladin/twist", role = "damage",
			talents = { 0, 0, 1 }, style = "twist", requires = 1310735, -- Unsealed Wrath
			from = "forever/paladin/retribution/builds/unsealed_wrath" },
		{ name = "Shockadin (levelling)", file = "forever/levelling/paladin/shockadin", role = "damage",
			talents = { 1, 0, 0 }, style = "shockadin", requires = 1311606, -- Holy Shock
			from = "forever/paladin/retribution/builds/holy_shock" },
		{ name = "Protection (levelling)", file = "forever/levelling/paladin/prot", role = "tank", talents = { 0, 1, 0 },
			from = "forever/paladin/protection/apls/default",
			first = { { c = nobuff(25780), id = 25780 } } }, -- Righteous Fury
	},
	PRIEST = {
		{ name = "Shadow (levelling)", file = "forever/levelling/priest/shadow", role = "damage", talents = { 0, 0, 1 },
			from = "forever/priest/dps/builds/testing", drop = { 1277328 }, -- Dark Sacrifice
			first = { { c = all(nobuff(17), health("<", 0.8)), id = 17 } } }, -- Power Word: Shield when hit
		{ name = "Smite (levelling)", file = "forever/levelling/priest/smite", role = "damage", talents = { 1, 1, 0 },
			from = "forever/priest/dps/builds/smite_testing",
			first = { { c = all(nobuff(17), health("<", 0.8)), id = 17 } },
			-- WoWSims dropped its Smite rotation (December 2026): this one, written here
			fallback = {
				{ c = nodot(14914), id = 14914 }, -- Holy Fire
				{ c = nodot(589), id = 589 }, -- Shadow Word: Pain
				{ id = 1316995 }, -- Penance
				{ id = 8092 }, -- Mind Blast
				{ id = 585 }, -- Smite
			} },
	},
	ROGUE = {
		{ name = "Rogue (levelling)", file = "forever/levelling/rogue/rogue", role = "damage",
			from = "forever/rogue/dps/apls/default",
			drop = { 11198, 1857, 14185 } }, -- Expose Armor, Vanish, Preparation
	},
	SHAMAN = {
		{ name = "Elemental (levelling)", file = "forever/levelling/shaman/elemental", role = "caster", talents = { 1, 0, 0 },
			from = "forever/shaman/elemental/builds/default", drop = { 1325256, 10587 }, -- Mana Tide, Magma Totem
			first = { { c = all(notknown(408510), nobuff(324)), id = 324 }, FIRE_TOTEM } }, -- Lightning Shield until Water Shield
		{ name = "Enhancement (levelling)", file = "forever/levelling/shaman/enhancement", role = "melee", talents = { 0, 1, 0 },
			from = "forever/shaman/enhancement/builds/default", drop = { 10497, 10587 }, -- Mana Spring, Magma Totem
			first = { { c = all(notknown(408510), nobuff(324)), id = 324 }, FIRE_TOTEM } },
	},
	WARLOCK = {
		{ name = "Affliction (levelling)", file = "forever/levelling/warlock/affliction", role = "damage", talents = { 1, 0, 0 },
			from = "forever/warlock/dps/builds/aff_wrack", drop = { 603, 18288, 11689 }, first = LIFE_TAP }, -- Bane of Doom, Amplify Curse
		{ name = "Demonology (levelling)", file = "forever/levelling/warlock/demonology", role = "damage", talents = { 0, 1, 0 },
			from = "forever/warlock/dps/builds/demo_shadow_brand", drop = { 603, 11689 }, first = LIFE_TAP },
		{ name = "Destruction (levelling)", file = "forever/levelling/warlock/destruction", role = "damage", talents = { 0, 0, 1 },
			from = "forever/warlock/dps/builds/destro", drop = { 603, 1225228, 18288, 11689 }, first = LIFE_TAP }, -- + Bane of Havoc
	},
	WARRIOR = {
		-- no Sunder Armor x5, Recklessness or Hamstring: mobs die before they pay off
		{ name = "Arms (levelling)", file = "forever/levelling/warrior/arms", role = "damage", talents = { 1, 0, 0 },
			from = "forever/warrior/dps/apls/arms", drop = { 29602, 11597, 1719, 7373 },
			first = WARRIOR_FIRST, last = WARRIOR_LAST },
		{ name = "Fury (levelling)", file = "forever/levelling/warrior/fury", role = "damage", talents = { 0, 1, 0 },
			from = "forever/warrior/dps/apls/fury", drop = { 29602, 11597, 1719, 7373 },
			first = WARRIOR_FIRST, last = WARRIOR_LAST },
		{ name = "Protection (levelling)", file = "forever/levelling/warrior/prot", role = "tank", talents = { 0, 0, 1 },
			from = "forever/warrior/protection/apls/default", drop = { 1719, 20230 } }, -- Recklessness, Retaliation
	},
}

local function copy(v)
	if type(v) ~= "table" then
		return v
	end
	local out = {}
	for k, x in pairs(v) do
		out[k] = copy(x)
	end
	return out
end

local function findRotation(list, file)
	for _, rot in ipairs(list) do
		if rot.file == file then
			return rot
		end
	end
end

local function build(list, def)
	local items = {}
	for _, it in ipairs(def.first or {}) do
		items[#items + 1] = copy(it)
	end
	if def.list then
		for _, it in ipairs(def.list) do
			items[#items + 1] = copy(it)
		end
	else
		local base = findRotation(list, def.from)
		if base then
			local drop = {}
			for _, id in ipairs(def.drop or {}) do
				drop[id] = true
			end
			for _, it in ipairs(base.list or {}) do
				if not (it.id and drop[it.id]) then
					items[#items + 1] = copy(it)
				end
			end
		elseif def.fallback then
			for _, it in ipairs(def.fallback) do
				items[#items + 1] = copy(it)
			end
		else
			-- WoWSims renamed or dropped it: the tests list these
			ns.SimData.levellingMissing = ns.SimData.levellingMissing or {}
			table.insert(ns.SimData.levellingMissing, def.name .. " (from " .. tostring(def.from) .. ")")
			return nil
		end
	end
	for _, it in ipairs(def.last or {}) do
		items[#items + 1] = copy(it)
	end
	return {
		name = def.name, file = def.file, role = def.role, talents = def.talents, style = def.style,
		requires = def.requires, levelling = true, list = items,
	}
end

for token, defs in pairs(LEVELLING) do
	local list = specs[token] and specs[token][0]
	if list then
		local made = {}
		for _, def in ipairs(defs) do
			local rot = build(list, def)
			if rot then
				made[#made + 1] = rot
			end
		end
		-- order: Starter, levelling, then the end-game (WoWSims) rotations
		local starterAt = 0
		for i, rot in ipairs(list) do
			if rot.starter then
				starterAt = i
				-- every class: the same Starter until the first talent point
				rot.maxLevel = 9
				rot.name = "Starter (levels 1-9)"
			else
				rot.endgame = true
			end
		end
		for i, rot in ipairs(made) do
			table.insert(list, starterAt + i, rot)
		end
	end
end
