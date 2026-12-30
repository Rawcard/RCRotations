-- Missing buff reminders (MoP Classic).
--
-- Shows the buffs you should have up (your raid buff, armor, seal, presence,
-- stance, poisons, weapon imbues, shield, pet) as a row of icons above the
-- main HUD icon, and flashes their action buttons bright red. A reminder goes
-- away as soon as you have the buff, or an equivalent one from anyone else:
-- Mark of the Wild, Blessing of Kings and Legacy of the Emperor all count as
-- the 5% stats buff, and so on.
local addonName, ns = ...
local Buffs = {}
ns.Buffs = Buffs

local function call(fn, ...)
	if type(fn) ~= "function" then
		return nil
	end
	local ok, a, b, c, d, e, f, g, h = pcall(fn, ...)
	if ok then
		return a, b, c, d, e, f, g, h
	end
	return nil
end

-- Raid buff categories. In MoP the game itself reports which of these are
-- covered (GetRaidBuffTrayAuraInfo, the buff tray by the minimap), whoever
-- provides them. The aura lists are the fallback when that isn't available.
local CATEGORY = { stats = 1, stamina = 2, ap = 3, haste = 4, sp = 5, spellhaste = 6, crit = 7, mastery = 8 }
local EQUIVALENT = {
	stats = { 1126, 20217, 115921, 90363 }, -- Mark of the Wild, Blessing of Kings, Legacy of the Emperor, Embrace of the Shale Spider
	stamina = { 21562, 469, 6307, 90364 }, -- Power Word: Fortitude, Commanding Shout, Blood Pact, Qiraji Fortitude
	ap = { 57330, 6673, 19506 }, -- Horn of Winter, Battle Shout, Trueshot Aura
	sp = { 1459, 61316, 109773, 126309 }, -- Arcane / Dalaran Brilliance, Dark Intent, Still Water
	crit = { 17007, 24932, 1459, 61316, 116781, 24604, 90309, 126373, 126309 }, -- Leader of the Pack, Brilliance, Legacy of the White Tiger, pets
	mastery = { 19740, 116956, 93435, 128997 }, -- Blessing of Might, Grace of Air, Roar of Courage, Spirit Beast Blessing
}
Buffs.EQUIVALENT = EQUIVALENT

-- What each class keeps up. Fields:
--   spell   the spell to cast (shown and flashed)
--   alt     other spells that count as "this buff is up" (any one of them)
--   cats    raid buff categories it provides: only missing while one of them
--           isn't covered by anyone
--   specs   only for these specs (nil = all)
--   kind    "aura" (default), "stance" (seal/presence/stance/form), "pet",
--           "imbue" (shaman weapon enchant: "main" or "off")
--   combat  only remind in combat (forms you leave on purpose)
--   choose  kind "choice": you can only keep ONE of these up (a paladin's own
--           blessing, a warrior's own shout). Only one is ever shown: the
--           first whose buff nobody else covers. Yours doesn't count toward
--           "covered", so with Kings up and a druid's Mark of the Wild there,
--           it tells you to switch to Might.
local CLASS = {
	DEATHKNIGHT = {
		{ spell = 48263, kind = "stance", specs = { 1 } }, -- Blood Presence
		{ spell = 48266, kind = "stance", specs = { 2 } }, -- Frost Presence
		{ spell = 48265, kind = "stance", specs = { 3 } }, -- Unholy Presence
		{ spell = 57330, cats = { "ap" } }, -- Horn of Winter
		{ spell = 46584, kind = "pet", specs = { 3 } }, -- Raise Dead (ghoul)
	},
	DRUID = {
		{ spell = 1126, cats = { "stats" } }, -- Mark of the Wild
		{ spell = 24858, kind = "stance", specs = { 1 }, combat = true }, -- Moonkin Form
	},
	HUNTER = {
		{ spell = 13165, alt = { 109260 } }, -- Aspect of the Hawk / Iron Hawk
		{ spell = 883, kind = "pet" }, -- Call Pet 1
	},
	MAGE = {
		{ spell = 1459, alt = { 61316 }, cats = { "sp", "crit" } }, -- Arcane / Dalaran Brilliance
		{ spell = 6117, alt = { 30482, 7302 }, specs = { 1 } }, -- Mage Armor (Arcane)
		{ spell = 30482, alt = { 6117, 7302 }, specs = { 2 } }, -- Molten Armor (Fire)
		{ spell = 7302, alt = { 6117, 30482 }, specs = { 3 } }, -- Frost Armor (Frost)
	},
	MONK = {
		{ spell = 115921, cats = { "stats" } }, -- Legacy of the Emperor
		{ spell = 116781, cats = { "crit" }, specs = { 3 } }, -- Legacy of the White Tiger
		{ spell = 115069, kind = "stance", specs = { 1 } }, -- Stance of the Sturdy Ox
		{ spell = 115070, kind = "stance", specs = { 2 } }, -- Stance of the Wise Serpent
		{ spell = 103985, kind = "stance", specs = { 3 } }, -- Stance of the Fierce Tiger
	},
	PALADIN = {
		{ spell = 20165, kind = "seal", specs = { 1 } }, -- Seal of Insight (Holy)
		{ spell = 31801, kind = "seal", specs = { 2, 3 } }, -- Seal of Truth (Prot, Ret)
		-- one blessing per paladin: Kings, or Might when someone else covers stats
		{ kind = "choice", spell = 20217, choose = { { spell = 20217, cats = { "stats" } }, { spell = 19740, cats = { "mastery" } } } },
		{ spell = 25780, specs = { 2 } }, -- Righteous Fury
	},
	PRIEST = {
		{ spell = 21562, cats = { "stamina" } }, -- Power Word: Fortitude
		{ spell = 588, alt = { 73413 } }, -- Inner Fire / Inner Will
		{ spell = 15473, kind = "stance", specs = { 3 } }, -- Shadowform
	},
	ROGUE = {
		{ spell = 2823, alt = { 8679 } }, -- Deadly Poison / Wound Poison
		{ spell = 3408, alt = { 5761, 108211, 108215 } }, -- Crippling / Mind-numbing / Leeching / Paralytic
	},
	SHAMAN = {
		{ spell = 324, specs = { 1, 2 } }, -- Lightning Shield
		{ spell = 52127, specs = { 3 } }, -- Water Shield
		{ spell = 8024, kind = "imbue", hand = "main", specs = { 1 } }, -- Flametongue Weapon
		{ spell = 8232, kind = "imbue", hand = "main", specs = { 2 } }, -- Windfury Weapon
		{ spell = 8024, kind = "imbue", hand = "off", specs = { 2 } }, -- Flametongue Weapon (off hand)
		{ spell = 51730, kind = "imbue", hand = "main", specs = { 3 } }, -- Earthliving Weapon
	},
	WARLOCK = {
		{ spell = 109773, cats = { "sp" } }, -- Dark Intent
		{ spell = 691, kind = "pet", specs = { 1 } }, -- Summon Felhunter
		{ spell = 30146, kind = "pet", specs = { 2 } }, -- Summon Felguard
		{ spell = 688, kind = "pet", specs = { 3 } }, -- Summon Imp
	},
	WARRIOR = {
		-- one shout per warrior: Battle Shout, or Commanding when someone else covers attack power
		{ kind = "choice", spell = 6673, choose = { { spell = 6673, cats = { "ap" } }, { spell = 469, cats = { "stamina" } } } },
	},
}
Buffs.CLASS = CLASS

-- WoW Forever (Classic-style buffs; IDs from the Forever spellbook in Data.lua).
-- Buffs there don't share categories the way MoP raid buffs do, so each one is
-- your own buff (any rank, or its group version). Extra fields:
--   any    kind "anyof": any one of these counts (paladin blessings and auras,
--          mage/warlock armor, hunter aspects, shaman shields)
--   show   which spell to suggest per role ({ heal = ..., tank = ... }); the
--          first one you know wins, otherwise the entry's spell
--   roles  only for these roles (the role button in the menu)
--   group  in a group, also check it's on everyone near you
--   usable only when the game says you can cast it now (Battle Shout needs rage)
local F = ns.Spell or {}
local FP, FD, FPr, FM, FL, FSh, FH, FW = F.Paladin or {}, F.Druid or {}, F.Priest or {}, F.Mage or {}, F.Warlock or {}, F.Shaman or {}, F.Hunter or {}, F.Warrior or {}
local GREATER = { Might = 25782, Wisdom = 25894, Kings = 25898, Salvation = 25895, Light = 25890, Sanctuary = 25899 }
local FOREVER = {
	DRUID = {
		{ spell = FD.MarkoftheWild, alt = { 21849 }, group = true }, -- Mark / Gift of the Wild
		{ spell = FD.Thorns, roles = { "tank" } },
	},
	HUNTER = {
		-- any aspect counts (Cheetah / Pack too: you're travelling)
		{ kind = "anyof", spell = FH.AspectHawk, any = { FH.AspectHawk, FH.AspectMonkey, FH.AspectWild, FH.AspectBeast, FH.AspectCheetah, FH.AspectPack },
			show = { melee = { FH.AspectMonkey } }, permanent = true },
		{ spell = FH.TrueshotAura, permanent = true },
		{ spell = FH.CallPet, kind = "pet" },
	},
	MAGE = {
		{ spell = FM.ArcaneIntellect, alt = { 23028 }, group = true }, -- Arcane Intellect / Brilliance
		{ kind = "anyof", spell = FM.FrostArmor, any = { FM.FrostArmor, FM.IceArmor, FM.MageArmor }, show = { damage = { FM.IceArmor, FM.FrostArmor } } },
	},
	PALADIN = {
		{ kind = "anyof", spell = FP.BlessingMight, any = { FP.BlessingMight, FP.BlessingWisdom, FP.BlessingKings, FP.BlessingSalvation, FP.BlessingLight, FP.BlessingSanctuary,
			GREATER.Might, GREATER.Wisdom, GREATER.Kings, GREATER.Salvation, GREATER.Light, GREATER.Sanctuary },
			show = { heal = { FP.BlessingWisdom }, tank = { FP.BlessingKings, FP.BlessingSanctuary, FP.BlessingMight }, damage = { FP.BlessingKings, FP.BlessingMight } } },
		{ kind = "anyof", spell = FP.DevotionAura, any = { FP.DevotionAura, FP.RetributionAura, FP.ConcentrationAura, FP.SanctityAura, FP.FireResistAura, FP.FrostResistAura, FP.ShadowResistAura },
			show = { heal = { FP.ConcentrationAura, FP.DevotionAura }, damage = { FP.RetributionAura, FP.DevotionAura } }, permanent = true },
		{ spell = FP.RighteousFury, roles = { "tank" } },
	},
	PRIEST = {
		{ spell = FPr.PowerWordFortitude, alt = { 21562 }, group = true }, -- Fortitude / Prayer of Fortitude
		{ spell = FPr.InnerFire },
		{ spell = FPr.DivineSpirit, alt = { 27681 }, group = true }, -- talent; Prayer of Spirit
		{ spell = FPr.Shadowform, kind = "stance", roles = { "damage" } }, -- talent
	},
	ROGUE = {
		{ kind = "weapon" }, -- poisons: the same choice as the weapon window
	},
	SHAMAN = {
		{ kind = "anyof", spell = FSh.LightningShield, any = { FSh.LightningShield, FSh.WaterShield }, show = { heal = { FSh.WaterShield } } },
		{ kind = "weapon" }, -- weapon imbue
	},
	WARLOCK = {
		{ kind = "anyof", spell = FL.DemonSkin, any = { FL.DemonArmor, FL.DemonSkin }, show = { damage = { FL.DemonArmor, FL.DemonSkin } } },
		-- the demon you summoned last (Imp until then); Demonic Sacrifice's buffs mean no pet
		{ spell = FL.SummonImp, kind = "pet", noPet = { 18789, 18790, 18791, 18792 } },
	},
	WARRIOR = {
		{ spell = FW.BattleShout, usable = true },
	},
}
Buffs.FOREVER = FOREVER
local SUMMONS = { [FL.SummonImp or 0] = true, [FL.SummonVoidwalker or 0] = true, [FL.SummonSuccubus or 0] = true,
	[FL.SummonFelhunter or 0] = true, [FL.SummonIncubus or 0] = true, [FL.SummonFelguard or 0] = true }
-- remember the last demon a warlock summoned (Forever)
-- WoW Forever hides your buffs in combat, so the reminders shown when the fight
-- started stay up (held) until combat ends; one goes away when you cast it.
local held, heldWho, heldIds = {}, {}, {}

-- Your own buff casts, for places where the game hides your buffs even out of
-- combat (battlegrounds such as Alterac Valley): reminder entry -> { at, id, dur }
local ownCasts = {}
local ownList -- the list ownCasts indexes into

local function sameSpell(a, b)
	if a == b then
		return true
	end
	local na = ns.API and ns.API.SpellName and ns.API.SpellName(a)
	local nb = ns.API and ns.API.SpellName and ns.API.SpellName(b)
	return type(na) == "string" and na ~= "" and na == nb
end

local function entrySpells(entry)
	local out = { entry.spell }
	for _, id in ipairs(entry.alt or {}) do out[#out + 1] = id end
	for _, id in ipairs(entry.any or {}) do out[#out + 1] = id end
	for _, c in ipairs(entry.choose or {}) do out[#out + 1] = type(c) == "table" and c.spell or c end
	return out
end

local function noteOwnCast(spellID)
	local token = ns.ClassToken and ns.ClassToken()
	local list = ns.GAME == "forever" and FOREVER and FOREVER[token]
	if not list then
		return
	end
	ownList = list
	for i, entry in ipairs(list) do
		local kind = entry.kind or "aura"
		if kind == "aura" or kind == "anyof" or kind == "choice" then
			for _, id in ipairs(entrySpells(entry)) do
				if id and sameSpell(id, spellID) then
					local name = ns.API.SpellName(spellID)
					local dur = ns.FOREVER_DURATIONS and (ns.FOREVER_DURATIONS[name] or ns.FOREVER_DURATIONS[spellID])
					-- auras and aspects stay on until you switch them off: they never
					-- "run out" (Concentration Aura was reminded 5 minutes after you
					-- cast it, then all through the next fight)
					if entry.permanent then
						dur = math.huge
					end
					ownCasts[i] = { at = GetTime(), id = spellID, dur = tonumber(dur) or 300 }
					return
				end
			end
		end
	end
end

-- Changing zones (loading screen) drops reminders held from the last place:
-- they were worked out somewhere else and would sit there until you cast.
function Buffs.NoteZone()
	held, heldWho, heldIds = {}, {}, {}
end

-- dying takes your buffs with it
function Buffs.NoteDeath()
	for _, c in pairs(ownCasts) do
		c.at, c.dur = -1e9, 0
	end
end

function Buffs.NoteCast(spellID)
	if spellID and SUMMONS[spellID] and ns.db then
		ns.db.lastDemon = spellID
	end
	if spellID then
		pcall(noteOwnCast, spellID)
	end
	if spellID and #held > 0 then
		-- any rank of the same spell counts (Blessing of Might rank 4 clears
		-- a reminder for rank 1)
		local castName = ns.API and ns.API.SpellName and ns.API.SpellName(spellID)
		for i = #held, 1, -1 do
			local ids = heldIds[held[i]]
			local heldName = ns.API and ns.API.SpellName and ns.API.SpellName(held[i])
			if held[i] == spellID or (ids and ids[spellID]) or (castName and heldName and castName == heldName) then
				heldIds[held[i]] = nil
				table.remove(held, i)
			end
		end
	end
end

-- every spell that satisfies this reminder (casting any of them clears it)
local function entryIds(entry, pick)
	local ids = {}
	local function add(id)
		if type(id) == "number" then
			ids[id] = true
			local r = ns.API and ns.API.Resolve and ns.API.Resolve(id)
			if type(r) == "number" then
				ids[r] = true
			end
		end
	end
	add(entry.spell)
	add(pick)
	for _, id in ipairs(entry.alt or {}) do
		add(id)
	end
	for _, id in ipairs(entry.any or {}) do
		add(id)
	end
	for _, c in ipairs(entry.choose or {}) do
		add(type(c) == "table" and c.spell or c)
	end
	return ids
end

local GRIMOIRE_OF_SACRIFICE = 108503

-- ------------------------------------------------------------------ checks
local function auraUp(id)
	if ns.Sim and ns.Sim.AuraUp then
		return ns.Sim.AuraUp(id, "player")
	end
	return false
end

local function anyUp(list)
	for _, id in ipairs(list or {}) do
		if auraUp(id) then
			return true
		end
	end
	return false
end

-- Is this raid buff category covered, by anyone?
local trayCache
function Buffs.CategoryUp(cat)
	local index = CATEGORY[cat]
	if index and GetRaidBuffTrayAuraInfo then
		trayCache = trayCache or {}
		if trayCache[cat] == nil then
			trayCache[cat] = call(GetRaidBuffTrayAuraInfo, index) ~= nil
		end
		if trayCache[cat] then
			return true
		end
	end
	return anyUp(EQUIVALENT[cat])
end

local function known(id)
	return ns.API and ns.API.Resolve and ns.API.Resolve(id) ~= nil
end

local function forSpec(entry, spec)
	if not entry.specs then
		return true
	end
	for _, s in ipairs(entry.specs) do
		if s == spec then
			return true
		end
	end
	return false
end

local function stanceUp(id)
	local slots = ns.Sim and ns.Sim.StanceSlots and ns.Sim.StanceSlots()
	if slots and slots.active then
		return slots.active == id or (ns.API.Resolve and slots.active == ns.API.Resolve(id))
	end
	-- Some forms (Shadowform, Moonkin) also show as an aura.
	return auraUp(id)
end

local function anySeal()
	local slots = ns.Sim and ns.Sim.StanceSlots and ns.Sim.StanceSlots()
	return slots and (slots.index or 0) > 0
end

local function imbueUp(hand)
	local hasMain, _, _, _, hasOff = call(GetWeaponEnchantInfo)
	if hand == "off" then
		-- no off-hand weapon: nothing to remind
		if GetInventoryItemID and not call(GetInventoryItemID, "player", 17) then
			return true
		end
		return hasOff and true or false
	end
	return hasMain and true or false
end

local function petUp()
	return (call(UnitExists, "pet") and not call(UnitIsDead, "pet")) and true or false
end

-- ------------------------------------------------------------------ group
-- In a party or raid, your raid buff also has to be on everyone near you.
-- Members who are out of range, offline, dead or out of sight don't count
-- (you couldn't buff them anyway). A member counts as covered when they have
-- your buff or the same kind of buff from anyone. Checked about once a second.
local GROUP_EVERY = 1
local groupAt, groupCache = 0, {}
Buffs.who = {}

local function groupUnits()
	local out = {}
	if call(IsInRaid) then
		for i = 1, (call(GetNumGroupMembers) or 0) do
			out[#out + 1] = "raid" .. i
		end
	elseif call(IsInGroup) then
		for i = 1, (call(GetNumSubgroupMembers) or 0) do
			out[#out + 1] = "party" .. i
		end
	end
	return out
end

-- Can we read this unit's buffs right now? On WoW Forever the game hides them
-- (secret values) in combat and on some maps; then we can't tell what's missing.
local function aurasReadable(unit)
	if not (issecretvalue and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then
		return true
	end
	-- readable if any of your buffs can be read: one buff the game always
	-- hides (some server buffs) mustn't freeze every reminder. In combat,
	-- though, WoW Forever hides some buffs and shows others: one hidden buff
	-- then means yours may be among them (Retribution Aura came back as
	-- missing in combat), so the reminders wait.
	local fighting = (InCombatLockdown and InCombatLockdown()) or (UnitAffectingCombat and UnitAffectingCombat("player"))
	if issecretvalue and issecretvalue(fighting) then
		fighting = true
	end
	-- Inside an instance (dungeon, raid, battleground) the game can hide only
	-- some of your buffs, even out of combat. A hidden one may be exactly the
	-- buff we'd call "missing", so there one hidden buff means "can't tell".
	local inInstance = false
	if IsInInstance then
		local okI, inst = pcall(IsInInstance)
		inInstance = okI and inst == true
	end
	local anyReadable = false
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HELPFUL")
		if not ok then
			return false
		end
		if type(aura) ~= "table" then
			-- no buffs at all: nothing hidden. Except in a battleground, where
			-- the game can give an empty list while you have buffs (Lightning
			-- Shield was reminded nonstop)
			if i == 1 and ns.API and ns.API.InPvP and ns.API.InPvP() then
				return false
			end
			return anyReadable or i == 1
		end
		local id, name = aura.spellId, aura.name
		if not (issecretvalue(id) or issecretvalue(name)) then
			if not fighting and not inInstance then
				return true
			end
			anyReadable = true
		elseif fighting or inInstance then
			return false
		end
	end
	return anyReadable
end
Buffs.AurasReadable = aurasReadable

local function reachable(unit)
	if not call(UnitExists, unit) or call(UnitIsUnit, unit, "player") then
		return false
	end
	if call(UnitIsConnected, unit) == false or call(UnitIsDeadOrGhost, unit) then
		return false
	end
	if UnitIsVisible and not call(UnitIsVisible, unit) then
		return false
	end
	if UnitInRange then
		local inRange, checked = call(UnitInRange, unit)
		if issecretvalue and (issecretvalue(inRange) or issecretvalue(checked)) then
			return false
		end
		if checked and not inRange then
			return false
		end
	end
	return aurasReadable(unit)
end

local function unitHasAny(unit, list)
	if not (ns.Sim and ns.Sim.AuraUp) then
		return true
	end
	for _, id in ipairs(list or {}) do
		if ns.Sim.AuraUp(id, unit) then
			return true
		end
	end
	return false
end

local function memberCovered(unit, entry)
	if unitHasAny(unit, { entry.spell }) or unitHasAny(unit, entry.alt) then
		return true
	end
	if not entry.cats then
		return false
	end
	for _, cat in ipairs(entry.cats) do
		if not unitHasAny(unit, EQUIVALENT[cat]) then
			return false
		end
	end
	return true
end

-- The first group member near you who lacks this buff (name), or nil.
local function groupMissing(entry)
	local key = entry.spell
	if groupCache[key] ~= nil then
		return groupCache[key] or nil
	end
	local who = false
	for _, unit in ipairs(groupUnits()) do
		if reachable(unit) and not memberCovered(unit, entry) then
			who = call(UnitName, unit) or unit
			break
		end
	end
	groupCache[key] = who
	return who or nil
end

local function myAura(id, unit)
	return ns.Sim and ns.Sim.MyAuraUp and ns.Sim.MyAuraUp(id, unit or "player") or false
end

-- Is this category covered on you by someone else's buff? Your own buff from
-- the choice set doesn't count.
local function othersCover(cat, entry)
	local anyMine = false
	for _, opt in ipairs(entry.choose) do
		if myAura(opt.spell) then
			anyMine = true
		end
	end
	-- the game's buff tray says it's covered and none of it is yours
	if not anyMine and CATEGORY[cat] and GetRaidBuffTrayAuraInfo and call(GetRaidBuffTrayAuraInfo, CATEGORY[cat]) ~= nil then
		return true
	end
	for _, id in ipairs(EQUIVALENT[cat] or {}) do
		if auraUp(id) then
			local yours = false
			for _, opt in ipairs(entry.choose) do
				if opt.spell == id and myAura(id) then
					yours = true
				end
			end
			if not yours then
				return true
			end
		end
	end
	return false
end

-- The one option from a choice set you should keep up (nil = all covered).
local function pickChoice(entry)
	for _, opt in ipairs(entry.choose) do
		if known(opt.spell) then
			local needed = false
			for _, cat in ipairs(opt.cats) do
				if not othersCover(cat, entry) then
					needed = true
				end
			end
			if needed then
				return opt
			end
		end
	end
	return nil
end

local function missingChoice(entry)
	local opt = pickChoice(entry)
	if not opt then
		return false
	end
	if not myAura(opt.spell) then
		return true, nil, opt.spell
	end
	if ns.db and ns.db.buffGroup ~= false then
		local who = groupMissing({ spell = opt.spell, cats = opt.cats })
		if who then
			return true, who, opt.spell
		end
	end
	return false
end

local function role()
	return ns.db and ns.db.role or "damage"
end

-- what kind of role that is for the buffs to suggest: rotation roles like
-- "twist" (seal twisting) or "melee" are damage roles
local function roleKind()
	local r = role()
	if r == "heal" or r == "tank" then
		return r
	end
	return "damage"
end

-- the spell to suggest: the first known one for your role, else the entry's
local function showFor(entry)
	local list = entry.show and (entry.show[role()] or entry.show[roleKind()])
	for _, id in ipairs(list or {}) do
		if known(id) then
			return id
		end
	end
	if entry.spell and known(entry.spell) then
		return entry.spell
	end
	for _, id in ipairs(entry.any or {}) do
		if known(id) then
			return id
		end
	end
end

local function usableNow(id)
	if not (C_Spell and C_Spell.IsSpellUsable) then
		return true
	end
	local ok, usable = pcall(C_Spell.IsSpellUsable, ns.API.Resolve(id) or id)
	if not ok or (issecretvalue and issecretvalue(usable)) then
		return false
	end
	return usable == true
end

local function missing(entry)
	local kind = entry.kind or "aura"
	if kind == "choice" then
		return missingChoice(entry)
	elseif kind == "anyof" then
		if anyUp(entry.any) then
			return false
		end
		local pick = showFor(entry)
		return pick ~= nil, nil, pick
	elseif kind == "weapon" then
		if not ns.BuildWeapon then
			return false
		end
		local ok, id, _, need = pcall(ns.BuildWeapon)
		if ok and id and need then
			return true, nil, id
		end
		return false
	end
	if entry.usable and not usableNow(entry.spell) then
		return false
	end
	if kind == "stance" then
		return not stanceUp(entry.spell)
	elseif kind == "seal" then
		return not anySeal()
	elseif kind == "pet" then
		if petUp() then
			return false
		end
		if ns.CLASSTOKEN == "WARLOCK" and auraUp(GRIMOIRE_OF_SACRIFICE) then
			return false
		end
		if entry.noPet and anyUp(entry.noPet) then
			return false
		end
		local last = ns.db and ns.db.lastDemon
		if ns.CLASSTOKEN == "WARLOCK" and last and known(last) then
			return true, nil, last
		end
		return true
	elseif kind == "imbue" then
		return not imbueUp(entry.hand)
	end
	if entry.needs and not Buffs.CategoryUp(entry.needs) then
		-- e.g. Blessing of Might only after Kings/stats is covered
		return false
	end
	local selfHas = auraUp(entry.spell) or anyUp(entry.alt)
	if not selfHas then
		if not entry.cats then
			return true
		end
		for _, cat in ipairs(entry.cats) do
			if not Buffs.CategoryUp(cat) then
				return true
			end
		end
	end
	-- raid buffs: someone near you in the group still needs it
	if (entry.cats or entry.group) and ns.db and ns.db.buffGroup ~= false then
		local who = groupMissing(entry)
		if who then
			return true, who
		end
	end
	return false
end

-- Should reminders show at all right now?
local function active()
	if ns.GAME ~= "mists" and ns.GAME ~= "forever" then
		return false
	end
	if ns.db and ns.db.showBuffs == false then
		return false
	end
	if call(UnitIsDeadOrGhost, "player") then
		return false
	end
	if call(UnitInVehicle, "player") or call(UnitOnTaxi, "player") or call(IsMounted) then
		return false
	end
	return true
end

-- /rcr buffs why: what the reminders see right now, line by line
function Buffs.Explain()
	local out = {}
	local function add(fmt, ...)
		out[#out + 1] = fmt:format(...)
	end
	local function name(id)
		return id and tostring(ns.API.SpellName and ns.API.SpellName(id) or id) or "-"
	end
	local token = ns.ClassToken and ns.ClassToken()
	add("class %s, game %s, role %s, reminders %s", tostring(token), tostring(ns.GAME), role(),
		(ns.db and ns.db.showBuffs == false) and "OFF (/rcr buffs)" or "on")
	add("dead %s, mounted %s, taxi %s, in combat %s, buffs readable %s",
		tostring(call(UnitIsDeadOrGhost, "player") and true or false), tostring(call(IsMounted) and true or false),
		tostring(call(UnitOnTaxi, "player") and true or false), tostring(call(UnitAffectingCombat, "player") and true or false),
		tostring(aurasReadable("player")))
	if ns.API.ShouldHideIdle and ns.API.ShouldHideIdle() then
		add("|cffff8040the HUD is hidden right now (dead, mounted, eating or in town), and the reminders with it|r")
	end
	local list = ((ns.GAME == "forever" and FOREVER or CLASS) or {})[token] or {}
	for i, entry in ipairs(list) do
		local kind = entry.kind or "aura"
		local miss, _, pick = missing(entry)
		add("%d. %s %s: %s%s", i, kind, name(entry.spell), miss and "|cffff8040MISSING|r" or "ok",
			pick and (" -> remind " .. name(pick)) or "")
		if kind == "anyof" then
			local up, knownL = {}, {}
			for _, id in ipairs(entry.any or {}) do
				if auraUp(id) then
					up[#up + 1] = name(id)
				end
				if known(id) then
					knownL[#knownL + 1] = name(id)
				end
			end
			add("    up: %s", #up > 0 and table.concat(up, ", ") or "none")
			add("    known: %s", #knownL > 0 and table.concat(knownL, ", ") or "|cffff8040none|r")
		elseif entry.spell then
			add("    known %s, up %s", tostring(known(entry.spell)), tostring(auraUp(entry.spell)))
		end
	end
	local m = Buffs.Missing()
	local shown = {}
	for _, id in ipairs(m) do
		shown[#shown + 1] = name(id)
	end
	add("reminders shown: %s", #shown > 0 and table.concat(shown, ", ") or "none")
	return out
end

-- The spells to remind about, most important first (at most 4).
function Buffs.Missing()
	trayCache = nil
	if not active() then
		return {}
	end
	-- Forever hides buffs in combat (and on some maps): keep what was missing
	-- when we could last tell, minus what you've cast since
	local fighting = call(InCombatLockdown) or call(UnitAffectingCombat, "player")
	if ns.GAME == "forever" and (fighting or not aurasReadable("player")) then
		-- ...but drop one that's covered now: an aura you switched on is still
		-- on, and the reminder kept flashing it all fight
		local out = {}
		for _, id in ipairs(held) do
			local ids = heldIds[id]
			if not (ids and anyUp(ids)) then
				out[#out + 1] = id
			end
		end
		-- out of combat but the game hides your buffs (battlegrounds): a buff
		-- you cast yourself is due again once it has run out (or you died)
		if not fighting and ownList then
			local now = GetTime()
			for i, c in pairs(ownCasts) do
				if #out < 4 and now >= c.at + c.dur then
					local dup = false
					for _, id in ipairs(out) do
						if sameSpell(id, c.id) then
							dup = true
						end
					end
					if not dup then
						local id = ns.API.Resolve(c.id) or c.id
						out[#out + 1] = id
						held[#held + 1] = id
						heldIds[id] = entryIds(ownList[i])
					end
				end
			end
		end
		Buffs.who = heldWho
		return out
	end
	local token = ns.ClassToken and ns.ClassToken()
	ns.CLASSTOKEN = token
	local list = (ns.GAME == "forever" and FOREVER or CLASS)[token]
	if not list then
		return {}
	end
	local spec = ns.Sim and ns.Sim.Spec and ns.Sim.Spec() or 0
	local inCombat = call(UnitAffectingCombat, "player")
	if ns.Sim and ns.Sim.BeginPass then
		ns.Sim.BeginPass() -- fresh aura scan
	end
	local t = call(GetTime) or 0
	if t - groupAt >= GROUP_EVERY or t < groupAt then
		groupAt = t
		for k in pairs(groupCache) do
			groupCache[k] = nil
		end
	end
	local out, seen, who, ids = {}, {}, {}, {}
	for _, entry in ipairs(list) do
		if #out >= 4 then
			break
		end
		local okRole = true
		if entry.roles then
			okRole = false
			for _, r in ipairs(entry.roles) do
				if r == role() or r == roleKind() then
					okRole = true
				end
			end
		end
		local key = entry.spell or entry.kind
		local canCheck = entry.choose or entry.any or entry.kind == "weapon" or (entry.spell and known(entry.spell))
		if okRole and forSpec(entry, spec) and (not entry.combat or inCombat) and canCheck and not seen[key] then
			local miss, name, pick = missing(entry)
			if miss then
				local id = ns.API.Resolve(pick or entry.spell) or pick or entry.spell
				out[#out + 1] = id
				who[id] = name
				seen[key] = true
				ids[id] = entryIds(entry, pick)
			end
		end
	end
	Buffs.who = who
	if ns.GAME == "forever" then
		held, heldWho, heldIds = {}, who, ids
		for i, id in ipairs(out) do
			held[i] = id
		end
	end
	return out
end
