local addonName, ns = ...
ns.API = ns.API or {}

local function readable(value)
	if value == nil then
		return false
	end
	if issecretvalue and issecretvalue(value) then
		return false
	end
	if canaccessvalue and not canaccessvalue(value) then
		return false
	end
	return true
end

local function safe(value, fallback)
	if readable(value) then
		return value
	end
	return fallback
end

function ns.API.SpellInfo(spellID)
	if not spellID or not C_Spell or not C_Spell.GetSpellInfo then
		return nil
	end
	local ok, info = pcall(C_Spell.GetSpellInfo, spellID)
	if ok and type(info) == "table" then
		return info
	end
	return nil
end

local function junkSpellName(name)
	if type(name) ~= "string" then
		return true
	end
	local upper = name:upper()
	return upper:find("TEST", 1, true)
		or upper:find("(OLD)", 1, true)
		or upper:find("(PT)", 1, true)
end

local function spellIdFromName(name)
	name = safe(name, nil)
	if type(name) ~= "string" or name == "" or junkSpellName(name) then
		return nil
	end
	if C_Spell and C_Spell.GetSpellInfo then
		local ok, info = pcall(C_Spell.GetSpellInfo, name)
		if ok and type(info) == "table" then
			local id = safe(info.spellID, nil)
			local got = safe(info.name, nil)
			if type(id) == "number" and (not got or got == name) and not junkSpellName(got or name) then
				return id
			end
		end
	end
	if GetSpellInfo then
		local ok, gotName, _, _, _, _, id = pcall(GetSpellInfo, name)
		if ok and type(id) == "number" and readable(id) and (not gotName or gotName == name) then
			return id
		end
	end
	return nil
end

local cachedBanks

local function bookBanks()
	if cachedBanks then
		return cachedBanks
	end
	local banks = {}
	if Enum and Enum.SpellBookSpellBank then
		banks[#banks + 1] = Enum.SpellBookSpellBank.Player
		banks[#banks + 1] = Enum.SpellBookSpellBank.Pet
	end
	if BOOKTYPE_SPELL then
		banks[#banks + 1] = BOOKTYPE_SPELL
	end
	if BOOKTYPE_PET then
		banks[#banks + 1] = BOOKTYPE_PET
	end
	banks[#banks + 1] = 0
	banks[#banks + 1] = 1
	banks[#banks + 1] = "spell"
	banks[#banks + 1] = "pet"
	cachedBanks = banks
	return banks
end

-- A spellbook entry you don't have: a future spell (not learned yet), or one
-- for another specialization.
local function notLearnedItem(info)
	local t = safe(info.itemType, nil)
	local future = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell or 2
	if t ~= nil and t == future then
		return true
	end
	if safe(info.isOffSpec, false) == true then
		return true
	end
	return false
end

-- Is this spell learned, inside a spellbook flyout? (GetFlyoutSlotInfo's
-- isKnown; a flyout lists spells you don't have too)
local function flyoutKnows(flyoutID, spellID)
	if not flyoutID or not GetFlyoutInfo or not GetFlyoutSlotInfo then
		return false
	end
	local ok, _, _, numSlots = pcall(GetFlyoutInfo, flyoutID)
	if not ok or type(numSlots) ~= "number" then
		return false
	end
	for i = 1, numSlots do
		local okS, sid, overrideID, isKnown = pcall(GetFlyoutSlotInfo, flyoutID, i)
		if okS and (sid == spellID or overrideID == spellID) then
			return isKnown == true
		end
	end
	return false
end

local function readBookItem(index, bank)
	if index == nil or bank == nil then
		return nil, nil
	end
	if C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
		local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, index, bank)
		if ok and type(info) == "table" then
			-- the spellbook also lists spells you haven't learned (greyed out:
			-- a talent you didn't take, a rank you're too low for); skip them
			if notLearnedItem(info) then
				return nil, nil
			end
			return safe(info.name, nil), safe(info.spellID, nil)
		end
	end
	if C_SpellBook and C_SpellBook.GetSpellBookItemName then
		local ok, name = pcall(C_SpellBook.GetSpellBookItemName, index, bank)
		if ok then
			return safe(name, nil), nil
		end
	end
	if GetSpellBookItemName then
		local ok, name = pcall(GetSpellBookItemName, index, bank)
		if ok then
			return safe(name, nil), nil
		end
	end
	return nil, nil
end

-- Forever FR lab often drops accents (Eclair vs Éclair). Fold so Resolve
-- matches the spellbook for every class spell and racial by name.
local ACCENT_FOLD = {
	["à"] = "a", ["á"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["å"] = "a",
	["À"] = "a", ["Á"] = "a", ["Â"] = "a", ["Ã"] = "a", ["Ä"] = "a", ["Å"] = "a",
	["è"] = "e", ["é"] = "e", ["ê"] = "e", ["ë"] = "e",
	["È"] = "e", ["É"] = "e", ["Ê"] = "e", ["Ë"] = "e",
	["ì"] = "i", ["í"] = "i", ["î"] = "i", ["ï"] = "i",
	["Ì"] = "i", ["Í"] = "i", ["Î"] = "i", ["Ï"] = "i",
	["ò"] = "o", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["Ò"] = "o", ["Ó"] = "o", ["Ô"] = "o", ["Õ"] = "o", ["Ö"] = "o",
	["ù"] = "u", ["ú"] = "u", ["û"] = "u", ["ü"] = "u",
	["Ù"] = "u", ["Ú"] = "u", ["Û"] = "u", ["Ü"] = "u",
	["ý"] = "y", ["ÿ"] = "y", ["Ý"] = "y",
	["ç"] = "c", ["Ç"] = "c",
	["ñ"] = "n", ["Ñ"] = "n",
	["œ"] = "oe", ["Œ"] = "oe",
	["æ"] = "ae", ["Æ"] = "ae",
}

local function foldAccents(name)
	if type(name) ~= "string" or name == "" then
		return name
	end
	return (name:gsub("[%z\1-\127\194-\244][\128-\191]*", function(ch)
		return ACCENT_FOLD[ch] or ch
	end))
end

local function normSpellName(name)
	name = safe(name, nil)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	name = foldAccents(name):lower()
	name = name:gsub("%s*%([^%)]*%)", "")
	name = name:gsub("%s*rank%s*%d+", "")
	name = name:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
	return name
end

local spellBookIndex
local spellBookGen = 0
local spellBookBuilding
local lastBookBuildAt = 0

local function indexBookName(index, bookName, bookId)
	if type(bookId) ~= "number" or junkSpellName(bookName) then
		return
	end
	if type(bookName) == "string" and bookName ~= "" then
		local key = normSpellName(bookName)
		if key and not index[key] then
			index[key] = bookId
		end
	end
end

function ns.API.IndexSpellName(key, spellID)
	if spellBookIndex then
		spellBookIndex[key] = spellID
	end
end

function ns.API.InvalidateSpellBookIndex()
	spellBookGen = spellBookGen + 1
	spellBookIndex = nil
	spellBookBuilding = false
end

function ns.API.RebuildSpellBookIndex(sync)
	if spellBookBuilding and not sync then
		return
	end
	-- Never rebuild more than once every few seconds outside login sync —
	-- Forever quest rewards must not queue index jobs.
	if not sync and spellBookIndex and lastBookBuildAt and (GetTime() - lastBookBuildAt) < 5 then
		return
	end
	spellBookGen = spellBookGen + 1
	local gen = spellBookGen
	spellBookIndex = nil
	spellBookBuilding = true
	local index = {}
	local banks = bookBanks()
	lastBookBuildAt = GetTime()

	local function finish()
		if gen ~= spellBookGen then
			return
		end
		spellBookIndex = index
		spellBookBuilding = false
		if ns.API.InvalidateSpells then
			ns.API.InvalidateSpells(false)
		end
		if ns.InvalidateTick then
			ns.InvalidateTick()
		end
		-- Defer HUD refresh one frame so Forever never stacks index finish + Tick
		-- cost on the same quest-reward freeze window.
		if C_Timer and C_Timer.After then
			C_Timer.After(0, function()
				if ns.Tick then
					ns.Tick()
				end
			end)
		elseif ns.Tick then
			ns.Tick()
		end
	end

	if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
		local okNum, num = pcall(C_SpellBook.GetNumSpellBookSkillLines)
		if okNum and type(num) == "number" and num > 0 then
			local line = 1
			local function pumpLine()
				if gen ~= spellBookGen then
					return
				end
				local budget = sync and 99 or 2
				while line <= num and budget > 0 do
					local okLine, lineInfo = pcall(C_SpellBook.GetSpellBookSkillLineInfo, line)
					if okLine and type(lineInfo) == "table" then
						local off = tonumber(lineInfo.itemIndexOffset) or 0
						local count = tonumber(lineInfo.numSpellBookItems) or 0
						for i = off + 1, off + count do
							for _, bank in ipairs(banks) do
								local bookName, bookId = readBookItem(i, bank)
								indexBookName(index, bookName, bookId)
							end
						end
					end
					line = line + 1
					budget = budget - 1
				end
				if line <= num then
					if C_Timer and C_Timer.After then
						C_Timer.After(0, pumpLine)
					else
						pumpLine()
					end
				else
					finish()
				end
			end
			if sync then
				pumpLine()
			elseif C_Timer and C_Timer.After then
				C_Timer.After(0, pumpLine)
			else
				pumpLine()
			end
			return
		end
	end

	local i = 1
	local function pumpLegacy()
		if gen ~= spellBookGen then
			return
		end
		local budget = sync and 400 or 40
		while i <= 400 and budget > 0 do
			for _, bank in ipairs(banks) do
				local bookName, bookId = readBookItem(i, bank)
				indexBookName(index, bookName, bookId)
			end
			i = i + 1
			budget = budget - 1
		end
		if i <= 400 then
			if C_Timer and C_Timer.After then
				C_Timer.After(0, pumpLegacy)
			else
				pumpLegacy()
			end
		else
			finish()
		end
	end
	if sync then
		pumpLegacy()
	elseif C_Timer and C_Timer.After then
		C_Timer.After(0, pumpLegacy)
	else
		pumpLegacy()
	end
end

local function findPlayerSpellByName(name)
	name = safe(name, nil)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local want = normSpellName(name)
	if not want then
		return nil
	end
	if spellBookIndex then
		return spellBookIndex[want]
	end
	-- ConROC never walks the whole book: it uses IsSpellKnown on rank IDs.
	-- Forever remaps: try cheap name→ID APIs first; warm the index lazily
	-- only when still missing (login / rare remap), never on SPELLS_CHANGED.
	local fromApi = spellIdFromName(name)
	if type(fromApi) == "number" then
		return fromApi
	end
	if not spellBookBuilding then
		ns.API.RebuildSpellBookIndex(false)
	end
	return nil
end

local function acceptSpellId(id, expectedName)
	if type(id) ~= "number" or not readable(id) or junkSpellName(ns.API.SpellName(id) or "") then
		return nil
	end
	if expectedName then
		local got = ns.API.SpellName(id)
		if got and got ~= expectedName then
			return nil
		end
	end
	return id
end

function ns.API.ResolveFromName(name)
	if type(name) ~= "string" or name == "" or junkSpellName(name) then
		return nil
	end
	return findPlayerSpellByName(name) or spellIdFromName(name)
end

function ns.API.CursorSpell()
	if not GetCursorInfo then
		return nil
	end
	local ok, kind, arg1, arg2 = pcall(GetCursorInfo)
	if not ok then
		return nil
	end
	local kindText = safe(kind, nil)
	if type(kindText) == "string" then
		kindText = kindText:lower()
	end
	if kindText and kindText ~= "spell" and kindText ~= "spellid" then
		return nil
	end

	local name, slotId
	local banks = bookBanks()
	if arg2 ~= nil then
		table.insert(banks, 1, arg2)
	end
	for _, bank in ipairs(banks) do
		local bookName, bookId = readBookItem(arg1, bank)
		if bookName or bookId then
			name = bookName or name
			slotId = acceptSpellId(bookId, bookName) or slotId
			if name then
				break
			end
		end
	end

	if name then
		return findPlayerSpellByName(name) or slotId or spellIdFromName(name)
	end

	if type(arg1) == "number" and readable(arg1) then
		local guessed = ns.API.SpellName(arg1)
		if guessed and not junkSpellName(guessed) then
			if IsPlayerSpell then
				local okKnown, known = pcall(IsPlayerSpell, arg1)
				if okKnown and known then
					return arg1
				end
			end
			return findPlayerSpellByName(guessed) or arg1
		end
	end

	local info = ns.API.SpellInfo(arg1)
	if info then
		local infoName = safe(info.name, nil)
		if infoName then
			return findPlayerSpellByName(infoName) or acceptSpellId(safe(info.spellID, nil), infoName)
		end
	end
	return nil
end

local enemyCache = {}

-- creature (optional): a list like { "undead", "demon" }. Only enemies of those
-- types are counted. A type the game hides (and that wasn't seen earlier) isn't
-- counted, so the count never over-promises.
function ns.API.EnemyCount(maxYards, creature)
	local now = GetTime()
	maxYards = tonumber(maxYards)
	local cacheKey = (maxYards or 0) .. ":" .. (creature and tostring(creature) or "")
	local hit = enemyCache[cacheKey]
	if hit and (now - hit.t) < 0.3 then
		return hit.v
	end
	local count = 0
	-- WoW Forever (and Retail) can hide hostility, combat state and range from
	-- addons in combat. Every answer is only used when it can be read; a hidden
	-- one counts as "yes", since enemy nameplates near you in a fight are
	-- almost always enemies in that fight. (Testing a hidden yes/no in an "if"
	-- is an error, so each check compares only readable values.)
	local function answer(fn, ...)
		local ok, v = pcall(fn, ...)
		if not ok or rawequal(v, nil) then
			return nil
		end
		if not readable(v) then
			return "hidden"
		end
		return v
	end
	local function yes(v)
		return v == true or v == 1
	end
	local function hostile(unit)
		if not yes(answer(UnitExists, unit)) then
			return false
		end
		local dead = answer(UnitIsDead, unit)
		if yes(dead) then
			return false
		end
		local atk = UnitCanAttack and answer(UnitCanAttack, "player", unit)
		if atk ~= nil and atk ~= "hidden" then
			return yes(atk)
		end
		local react = UnitReaction and answer(UnitReaction, "player", unit)
		if type(react) == "number" then
			return react <= 4
		end
		local friend = UnitIsFriend and answer(UnitIsFriend, "player", unit)
		if friend ~= nil and friend ~= "hidden" then
			return not yes(friend)
		end
		-- all hidden: still never count your own group (friendly nameplates on)
		local raid = UnitInRaid and answer(UnitInRaid, unit)
		if (UnitInParty and yes(answer(UnitInParty, unit))) or (raid ~= nil and raid ~= "hidden") then
			return false
		end
		if UnitIsPlayer and yes(answer(UnitIsPlayer, unit)) and UnitIsPVP and not yes(answer(UnitIsPVP, "player")) then
			return false
		end
		return atk == "hidden" or react == "hidden" or friend == "hidden"
	end
	local function inFight(unit)
		local combat = answer(UnitAffectingCombat, unit)
		if combat == "hidden" or yes(combat) then
			return true
		end
		-- out of combat yourself: count everything (pulling a pack)
		return not yes(answer(UnitAffectingCombat, "player"))
	end
	local function inYards(unit)
		if not maxYards or maxYards <= 0 then
			return true
		end
		local minY, maxY = ns.API.TargetRangeBand(unit)
		if minY and minY > maxYards then
			return false
		end
		if maxY and maxY <= maxYards then
			return true
		end
		if maxYards <= 28 and CheckInteractDistance then
			local close = answer(CheckInteractDistance, unit, maxYards <= 10 and 3 or 1)
			if maxYards <= 10 and (close == nil or close == "hidden") then
				close = answer(CheckInteractDistance, unit, 2)
			end
			if close ~= nil and close ~= "hidden" then
				return yes(close)
			end
		end
		-- range not available (in combat on WoW Forever and Retail): count it
		return true
	end
	local function typeOk(unit)
		if not creature then
			return true
		end
		local canon = ns.API.UnitCreatureCanon and ns.API.UnitCreatureCanon(unit)
		return canon ~= nil and ns.API.CreatureListHas(creature, canon)
	end
	for i = 1, 40 do
		local unit = "nameplate" .. i
		if hostile(unit) and inFight(unit) and inYards(unit) and typeOk(unit) then
			count = count + 1
		end
	end
	if count < 1 and hostile("target") and inYards("target") and typeOk("target") then
		count = 1
	end
	enemyCache[cacheKey] = { t = now, v = count }
	return count
end

function ns.API.SpellName(spellID)
	local info = ns.API.SpellInfo(spellID)
	return info and safe(info.name, nil)
end

local HINT_LOCALES = { "enUS", "frFR", "deDE", "esES", "esMX", "ruRU", "zhCN", "zhTW", "ptBR", "itIT", "koKR" }

local function pushHintName(out, seen, name)
	if type(name) == "table" then
		for i = 1, #name do
			pushHintName(out, seen, name[i])
		end
		return
	end
	if type(name) == "string" and name ~= "" and not seen[name] then
		seen[name] = true
		out[#out + 1] = name
	end
end

local function hintLocale()
	local loc = GetLocale and GetLocale() or "enUS"
	if loc == "enGB" then
		return "enUS"
	end
	return loc
end

function ns.API.HintNames(...)
	local out, seen = {}, {}
	for n = 1, select("#", ...) do
		local spellID = select(n, ...)
		local pack = spellID and ns.SPELL_NAME_HINT and ns.SPELL_NAME_HINT[spellID]
		if type(pack) == "string" then
			pushHintName(out, seen, pack)
		elseif type(pack) == "table" then
			local loc = hintLocale()
			pushHintName(out, seen, pack[loc])
			if loc == "esES" then
				pushHintName(out, seen, pack.esMX)
			elseif loc == "esMX" then
				pushHintName(out, seen, pack.esES)
			end
			for i = 1, #HINT_LOCALES do
				local code = HINT_LOCALES[i]
				if code ~= loc then
					pushHintName(out, seen, pack[code])
				end
			end
			for i = 1, #pack do
				pushHintName(out, seen, pack[i])
			end
		end
	end
	return out
end

function ns.API.HintName(spellID)
	local pack = spellID and ns.SPELL_NAME_HINT and ns.SPELL_NAME_HINT[spellID]
	if type(pack) == "string" then
		return pack
	end
	if type(pack) ~= "table" then
		return nil
	end
	local loc = hintLocale()
	if ns.db and ns.db.locale and ns.db.locale ~= "" and ns.db.locale ~= "auto" then
		loc = ns.db.locale
		if loc == "enGB" then
			loc = "enUS"
		end
	end
	local hit = pack[loc] or pack.enUS or pack[1]
	if type(hit) == "table" then
		return hit[1]
	end
	return hit
end

function ns.API.SpellLabel(spellID)
	return ns.API.SpellName(spellID) or ns.API.HintName(spellID)
end

function ns.API.SpellIcon(spellID)
	local info = ns.API.SpellInfo(spellID)
	if not info then
		return nil
	end
	local icon = info.originalIconID or info.iconID or info.icon
	if readable(icon) then
		return icon
	end
	return nil
end

local resolveCache = {}
local healNames
local auraScans = {}
local predict
local heldHarmful = {}
local heldHarmfulGuid

function ns.API.WipeAuraScans()
	wipe(auraScans)
end

function ns.API.WipeAuraScan(unit)
	if not unit then
		wipe(auraScans)
		return
	end
	local prefix = unit .. "\0"
	for key in pairs(auraScans) do
		if strsub(key, 1, #prefix) == prefix then
			auraScans[key] = nil
		end
	end
end

-- A spell you just learned (a level-up, a trainer, a talent): add it to the
-- name index by itself. The index is otherwise only built at login (walking
-- the whole book on every learn froze Forever on quest turn-ins), so without
-- this a rotation that names another rank (Consecration rank 5 when you have
-- rank 1) didn't find the spell until a /reload.
function ns.API.NoteLearnedSpell(spellID)
	spellID = safe(spellID, nil)
	if type(spellID) ~= "number" then
		return
	end
	local name = ns.API.SpellName(spellID)
	local key = type(name) == "string" and normSpellName(name)
	if key then
		ns.API.IndexSpellName(key, spellID)
	end
	for id, resolved in pairs(resolveCache) do
		if not resolved then
			resolveCache[id] = nil
		end
	end
end

function ns.API.InvalidateSpells(full)
	if full then
		wipe(resolveCache)
		if ns.API.InvalidateSpellBookIndex then
			ns.API.InvalidateSpellBookIndex()
		end
	else
		for id, resolved in pairs(resolveCache) do
			if not resolved then
				resolveCache[id] = nil
			end
		end
	end
	wipe(auraScans)
	healNames = nil
	if ns.InvalidateBuffCaches then
		ns.InvalidateBuffCaches()
	end
	if ns.InvalidateAPLCache then
		ns.InvalidateAPLCache()
	end
end

local function playerKnows(id)
	if not id then
		return false
	end
	if IsPlayerSpell then
		local ok, known = pcall(IsPlayerSpell, id)
		if ok and known then
			return true
		end
	end
	if IsSpellKnownOrOverridesKnown then
		local ok, known = pcall(IsSpellKnownOrOverridesKnown, id)
		if ok and known then
			return true
		end
	end
	if IsSpellKnown then
		local ok, known = pcall(IsSpellKnown, id)
		if ok and known then
			return true
		end
	end
	if C_SpellBook then
		if C_SpellBook.IsSpellInSpellBook then
			local ok, known = pcall(C_SpellBook.IsSpellInSpellBook, id)
			if ok and known then
				return true
			end
		end
		if C_SpellBook.FindSpellBookSlotForSpell then
			-- (spellID, includeHidden, includeFlyouts, includeFutureSpells, includeOffSpec)
			local ok, slot, bank = pcall(C_SpellBook.FindSpellBookSlotForSpell, id, false, true, false, false)
			if ok and slot then
				local info
				if C_SpellBook.GetSpellBookItemInfo then
					local okI, got = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank or (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0)
					info = okI and type(got) == "table" and got or nil
				end
				-- a flyout button (WoW Forever's "Blessings"): it holds every
				-- blessing, learned or not, so ask the flyout about this spell
				local flyout = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.Flyout or 4
				if info and safe(info.itemType, nil) == flyout then
					if flyoutKnows(safe(info.actionID, nil), id) then
						return true
					end
				elseif not (info and notLearnedItem(info)) then
					return true
				end
			end
		end
	end
	return false
end

-- Temporary overrides: Metamorphosis turns Shadow Bolt into Touch of Chaos,
-- Corruption into Doom, and so on. The game reports these with
-- FindBaseSpellByID / C_Spell.GetOverrideSpell; this table is the fallback
-- for clients without them (override -> base).
local OVERRIDE_BASE = {
	[103964] = 686, -- Touch of Chaos <- Shadow Bolt
	[603] = 172, -- Doom <- Corruption
	[124916] = 105174, -- Chaos Wave <- Hand of Gul'dan
	[104027] = 6353, -- Soul Fire (Metamorphosis) <- Soul Fire
	[104025] = 1949, -- Immolation Aura <- Hellfire
	[115422] = 77799, -- Void Ray <- Fel Flame
}
local BASE_OVERRIDE = {}
for over, base in pairs(OVERRIDE_BASE) do
	BASE_OVERRIDE[base] = BASE_OVERRIDE[base] or {}
	BASE_OVERRIDE[base][#BASE_OVERRIDE[base] + 1] = over
end
ns.API.OVERRIDE_BASE = OVERRIDE_BASE

-- The base spell of a temporary override (Touch of Chaos -> Shadow Bolt), or nil.
function ns.API.BaseSpell(id)
	if not id then
		return nil
	end
	if FindBaseSpellByID then
		local ok, base = pcall(FindBaseSpellByID, id)
		if ok and type(base) == "number" and readable(base) and base > 0 and base ~= id then
			return base
		end
	end
	return OVERRIDE_BASE[id]
end

-- What a button holding this spell casts right now (Shadow Bolt -> Touch of
-- Chaos during Metamorphosis). Never cached: overrides come and go.
function ns.API.CurrentOverride(id)
	if not id then
		return id
	end
	local over
	if C_Spell and C_Spell.GetOverrideSpell then
		local ok, v = pcall(C_Spell.GetOverrideSpell, id)
		if ok and type(v) == "number" and readable(v) and v > 0 then
			over = v
		end
	end
	if (not over or over == id) and FindSpellOverrideByID then
		local ok, v = pcall(FindSpellOverrideByID, id)
		if ok and type(v) == "number" and readable(v) and v > 0 then
			over = v
		end
	end
	return over or id
end

-- The overrides a base spell can turn into (for button lookups).
function ns.API.OverridesOf(base)
	return BASE_OVERRIDE[base]
end

function ns.API.Resolve(spellID)
	if not spellID then
		return nil
	end
	local cached = resolveCache[spellID]
	if cached ~= nil then
		return cached or nil
	end
	local id = spellID
	if C_Spell and C_Spell.GetOverrideSpell then
		local ok, over = pcall(C_Spell.GetOverrideSpell, spellID)
		if ok and type(over) == "number" and readable(over) then
			id = over
		end
	end
	-- A temporary override (Metamorphosis) is answered but not cached, so the
	-- base spell comes back when it ends.
	if id ~= spellID and ns.API.BaseSpell(id) == spellID and playerKnows(id) then
		return id
	end
	if playerKnows(id) then
		resolveCache[spellID] = id
		return id
	end
	if id ~= spellID and playerKnows(spellID) then
		resolveCache[spellID] = spellID
		return spellID
	end
	local names = { ns.API.SpellName(id) or ns.API.SpellName(spellID) }
	local hints = ns.API.HintNames(spellID, id)
	for i = 1, #hints do
		names[#names + 1] = hints[i]
	end
	for i = 1, #names do
		local name = names[i]
		if type(name) == "string" and name ~= "" then
			local fromName = spellIdFromName(name)
			if fromName and playerKnows(fromName) then
				resolveCache[spellID] = fromName
				return fromName
			end
			-- Before the spellbook has been read, a name lookup can return a
			-- spell the game knows but you haven't learned (a talent like
			-- Blessing of Kings): only take it when you know it.
			local bookId = findPlayerSpellByName(name)
			if bookId and (spellBookIndex or playerKnows(bookId)) then
				resolveCache[spellID] = bookId
				return bookId
			end
		end
	end
	-- "not known" is only remembered once the spellbook has been read
	if spellBookIndex then
		resolveCache[spellID] = false
	end
	return nil
end

-- /rcr spellcheck <spell name or ID>: every answer the game gives about
-- whether you know a spell, to find out why the addon thinks you do.
function ns.API.SpellCheck(arg)
	local say = ns.Print or print
	local id = tonumber(arg)
	if not id and type(arg) == "string" and arg ~= "" then
		if ns.Spell then
			for _, class in pairs(ns.Spell) do
				for _, sid in pairs(type(class) == "table" and class or {}) do
					local n = type(sid) == "number" and ns.API.SpellName(sid)
					if type(n) == "string" and n:lower() == arg:lower() then
						id = sid
					end
				end
			end
		end
		id = id or spellIdFromName(arg)
	end
	if not id then
		say("spellcheck: no spell called " .. tostring(arg))
		return
	end
	local function ans(fn, ...)
		if not fn then
			return "n/a"
		end
		local r = { pcall(fn, ...) }
		if not r[1] then
			return "error"
		end
		local out = {}
		for i = 2, math.min(#r, 4) do
			out[#out + 1] = (readable(r[i]) and tostring(r[i])) or "hidden"
		end
		return #out > 0 and table.concat(out, ",") or "nil"
	end
	local name = ns.API.SpellName(id)
	say(("spellcheck %s (%d), playstyle %s, RCRotations %s:"):format(tostring(name), id, tostring(ns.db and ns.db.role),
		tostring(C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version"))))
	say("  IsPlayerSpell " .. ans(IsPlayerSpell, id)
		.. " | IsSpellKnownOrOverridesKnown " .. ans(IsSpellKnownOrOverridesKnown, id)
		.. " | IsSpellKnown " .. ans(IsSpellKnown, id))
	local SB = C_SpellBook or {}
	say("  IsSpellInSpellBook " .. ans(SB.IsSpellInSpellBook, id)
		.. " | FindSpellBookSlotForSpell " .. ans(SB.FindSpellBookSlotForSpell, id)
		.. " | learned only " .. ans(SB.FindSpellBookSlotForSpell, id, false, true, false, false))
	local okS, slot, bank = pcall(SB.FindSpellBookSlotForSpell, id, false, true, true, true)
	if okS and slot and SB.GetSpellBookItemInfo then
		local okI, info = pcall(SB.GetSpellBookItemInfo, slot, bank or 0)
		if okI and type(info) == "table" then
			say(("  book slot %s: %s, type %s, passive %s, offspec %s, flyout knows it %s"):format(tostring(slot), tostring(info.name),
				tostring(info.itemType), tostring(info.isPassive), tostring(info.isOffSpec),
				tostring(flyoutKnows(info.actionID, id))))
		end
	end
	say("  override " .. ans(C_Spell and C_Spell.GetOverrideSpell, id)
		.. " | by name " .. tostring(name and spellIdFromName(name))
		.. " | in book index " .. tostring(spellBookIndex and name and spellBookIndex[normSpellName(name) or ""] or (spellBookIndex and "no" or "not read yet")))
	resolveCache[id] = nil
	local r = ns.API.Resolve(id)
	say(("  => addon says: %s"):format(r and ("KNOWN as " .. tostring(r) .. " " .. tostring(ns.API.SpellName(r))) or "not known"))
end

function ns.API.Known(spellID)
	return ns.API.Resolve(spellID) ~= nil
end

local cdUntil = {}
local cdKnown = {}
local holdUntil = {}

local function cdKey(spellID)
	local name = ns.API.SpellName(spellID)
	if type(name) == "string" and name ~= "" then
		local n = strlower(name)
		n = n:gsub("%s*%([^%)]*%)", "")
		if strtrim then
			n = strtrim(n)
		end
		if n ~= "" then
			return n
		end
	end
	return "id:" .. tostring(spellID)
end

local function parseBaseCooldown(cd, gcd)
	cd = tonumber(safe(cd, nil))
	gcd = tonumber(safe(gcd, nil))
	if not cd or cd <= 0 then
		return 0
	end
	if cd < 500 then
		local gcdSec = gcd and gcd < 500 and gcd or 1.5
		if cd <= gcdSec + 0.05 or cd <= 1.5 then
			return 0
		end
		return cd
	end
	local gcdMs = gcd or 1500
	if cd <= gcdMs + 50 then
		return 0
	end
	return cd / 1000
end

local function baseCooldownSec(spellID)
	if GetSpellBaseCooldown then
		local ok, cd, gcd = pcall(GetSpellBaseCooldown, spellID)
		if ok then
			local sec = parseBaseCooldown(cd, gcd)
			if sec > 0 then
				return sec
			end
		end
	end
	if C_Spell and C_Spell.GetSpellBaseCooldown then
		local ok, cd, gcd = pcall(C_Spell.GetSpellBaseCooldown, spellID)
		if ok then
			if type(cd) == "table" then
				local sec = parseBaseCooldown(cd.duration or cd.cooldown, cd.gcd)
				if sec > 0 then
					return sec
				end
			else
				local sec = parseBaseCooldown(cd, gcd)
				if sec > 0 then
					return sec
				end
			end
		end
	end
	return 0
end

local function groupOf(spellID)
	local groups = ns.COOLDOWN_GROUPS
	if not groups then
		return nil
	end
	local castName = ns.API.SpellName(spellID)
	for _, group in ipairs(groups) do
		for _, id in ipairs(group.ids) do
			if id == spellID or (castName and ns.API.SpellName(id) == castName) then
				return group
			end
		end
	end
end

local function fallbackSeconds(spellID)
	-- WoW Forever's own cooldowns from its game files (plus later hotfixes) come first:
	-- the hand-made list below predates them and has some Classic numbers
	local forever = ns.FOREVER_COOLDOWNS
	local castName = ns.API.SpellName(spellID)
	if forever and type(castName) == "string" and forever[castName] then
		return forever[castName]
	end
	local map = ns.COOLDOWNS
	if map and map[spellID] then
		return map[spellID]
	end
	local group = groupOf(spellID)
	if group and group.seconds then
		return group.seconds
	end
	local name = ns.API.SpellName(spellID)
	if map and name then
		for id, seconds in pairs(map) do
			if ns.API.SpellName(id) == name then
				return seconds
			end
		end
	end
	-- WoW Forever's own cooldowns, from its game files (ForeverData.lua)
	local forever = ns.FOREVER_COOLDOWNS
	if forever and type(name) == "string" and forever[name] then
		return forever[name]
	end
	return 0
end

-- forget learned cooldown lengths (they're learned again from the next casts)
function ns.API.ForgetCooldowns()
	wipe(cdKnown)
	wipe(cdUntil)
end

function ns.API.SpellCooldownSec(spellID)
	spellID = ns.API.Resolve(spellID) or spellID
	if not spellID then
		return 0
	end
	local sec = baseCooldownSec(spellID)
	if sec and sec > 0.2 then
		return sec
	end
	return fallbackSeconds(spellID) or 0
end

function ns.API.IsFallback(opt)
	opt = opt or {}
	return opt.filler == true or opt.swing == true
end

-- A filler listed first must yield to these when they are pressable.
-- Nukes without a cooldown (Starfire, Ice Lance, Swipe) stay list-order.
-- Auto-appended racials never steal a filler higher in the list.
function ns.API.IsRotationAction(spellID, opt, isRacial)
	if isRacial then
		return false
	end
	opt = opt or {}
	if ns.API.IsFallback(opt) then
		return false
	end
	if opt.heal or opt.nodebuff or opt.nobuff or opt.needbuff or opt.needdebuff then
		return true
	end
	if opt.proc or opt.usable or opt.comboMin then
		return true
	end
	if opt.nopet or opt.pet or opt.nocombat then
		return true
	end
	if opt.hp or opt.manaMax or opt.hpMin or opt.twist then
		return true
	end
	if opt.anybuff or opt.anydebuff then
		return true
	end
	local sec = ns.API.SpellCooldownSec(spellID)
	return sec and sec > 0.2
end

local function markCooldown(spellID, seconds)
	if not seconds or seconds <= 0.2 then
		return
	end
	local exp = GetTime() + seconds
	cdUntil[cdKey(spellID)] = exp
	cdUntil["id:" .. tostring(spellID)] = exp
	local group = groupOf(spellID)
	if not group then
		return
	end
	local groupExp = GetTime() + math.max(seconds, group.seconds or 0)
	for _, id in ipairs(group.ids) do
		cdUntil[cdKey(id)] = groupExp
		cdUntil["id:" .. tostring(id)] = groupExp
	end
end

-- ------------------------------------------------------------ seal twisting
-- WoW Forever's Unsealed Wrath (Retribution talent, 1310735): each melee hit
-- stores a copy of your active seal (an Echo, up to 3 stacks, 15 sec); landing
-- a hit with a different seal spends them all, each with that seal's normal
-- chance to go off. WoWSims' Forever rotation twists like this: 3 swings on
-- Seal of Command, swap to Seal of Righteousness for 1 swing (spending the
-- Command echoes), swap back. The game hides your buffs in combat, so the
-- current seal is the last one you cast (by name, any rank) and the stacks
-- are counted from your swings since then.
local UNSEALED_WRATH = 1310735
local SEAL_KEYS = { "SealCommand", "SealRighteousness", "SealFury", "SealJustice", "SealLight", "SealWisdom", "SealCrusader" }
local ECHO_OF = { -- Echo aura ID -> the seal it stores
	[1311703] = "SealCommand", [1311701] = "SealFury", [1311704] = "SealRighteousness",
	[1311705] = "SealJustice", [1328198] = "SealLight", [1328206] = "SealWisdom",
}
local sealNames -- lower-case name -> key
local sealNamesFull = false
-- English names as a fallback: right after login (or in combat) the game can
-- answer nil for a spell's name, and a seal missing from this table was not
-- recognised at all (Seal of Fury came back on damage rotations that way)
local SEAL_EN = {
	["seal of command"] = "SealCommand", ["seal of righteousness"] = "SealRighteousness",
	["seal of fury"] = "SealFury", ["seal of justice"] = "SealJustice", ["seal of light"] = "SealLight",
	["seal of wisdom"] = "SealWisdom", ["seal of the crusader"] = "SealCrusader",
}
local function sealSets()
	if sealNames and sealNamesFull then
		return sealNames
	end
	local P = ns.Spell and ns.Spell.Paladin or {}
	sealNames = {}
	for n, key in pairs(SEAL_EN) do
		sealNames[n] = key
	end
	local found = 0
	for _, key in ipairs(SEAL_KEYS) do
		local n = P[key] and ns.API.SpellName(P[key])
		if type(n) == "string" and n ~= "" then
			sealNames[n:lower()] = key
			found = found + 1
		end
	end
	-- only keep the table once every seal's name was readable; until then
	-- build it again next time
	sealNamesFull = found >= #SEAL_KEYS
	return sealNames
end
-- Seal of Fury by spell ID (every rank the addon knows), so it's caught even
-- when the game gives no name for it
local FURY_IDS = { [1311649] = true, [1311656] = true, [20163] = true, [20419] = true,
	[20421] = true, [20422] = true, [20423] = true }
local sealKeyById = {}
local sealNow, sealAt = nil, 0 -- key of the last seal cast, and when
local sealExpire = 0 -- when it runs out
local sealSeen = false -- the seal state is known (a cast, or a look at readable buffs)

local function noteSeal(spellID)
	local n = ns.API.SpellName(spellID)
	if type(n) ~= "string" then
		return
	end
	local key = sealSets()[n:lower()]
	if key then
		-- recasting the seal you already have keeps its echoes: only a
		-- different seal starts the count over
		if not (key == sealNow and sealExpire and GetTime() < sealExpire) then
			sealAt = GetTime()
		end
		sealNow, sealSeen = key, true
		sealExpire = GetTime() + (ns.API.sealDuration or 30)
	end
end

-- Your buffs, when the game lets you read them (out of combat): the seal you
-- really have, how long it has left, and how long seals last.
function ns.API.SyncSeals(auras)
	local seals = sealSets()
	local found
	for _, a in ipairs(auras or {}) do
		local key = type(a.name) == "string" and seals[a.name:lower()]
		if key then
			found = a
			if key ~= sealNow then
				sealNow, sealAt = key, GetTime()
			end
			if (a.duration or 0) > 0 then
				ns.API.sealDuration = a.duration
			end
			sealExpire = (a.expires or 0) > 0 and a.expires or (GetTime() + (ns.API.sealDuration or 30))
			break
		end
	end
	if not found then
		sealNow = nil
	end
	sealSeen = true
end

-- false until the addon has seen your seal (cast or readable buffs)
function ns.API.SealKnown()
	return sealSeen
end

-- the seal still up (one past its time has run out)
local function liveSeal()
	if sealNow and GetTime() > sealExpire then
		sealNow = nil
	end
	return sealNow
end

-- The seal you have now ("SealCommand"...), and when you cast it.
function ns.API.CurrentSeal()
	return liveSeal(), sealAt
end

-- Swings landed since a moment (from the swing estimate).
local function swingsSince(t)
	if not (ns.Physics and ns.Physics.LastSwingAt) then
		return 0
	end
	local last, speed = ns.Physics.LastSwingAt()
	if not last or last <= t then
		return 0
	end
	if not speed or speed <= 0 then
		return 1
	end
	return math.floor((last - t) / speed + 1e-6) + 1
end

-- Echo stacks (Unsealed Wrath) of the seal behind this Echo aura ID, or nil
-- when the ID isn't an Echo.
-- the real Echo stacks from your buffs, when the game shows them (nil when
-- it hides them, as WoW Forever does in combat)
local function realEchoStacks(auraID)
	if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then
		return nil
	end
	local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, auraID)
	if not ok or type(a) ~= "table" or not readable(a) then
		return nil
	end
	local n = a.applications
	if n == nil or not readable(n) or type(n) ~= "number" then
		return nil
	end
	return math.max(1, n)
end
ns.API.RealEchoStacks = realEchoStacks

-- how many swings count toward the echoes: the real stacks when readable,
-- otherwise swings counted since the seal went up
local function echoSwings(auraID)
	local real = realEchoStacks(auraID)
	if real then
		return real
	end
	return swingsSince(sealAt)
end

function ns.API.EchoStacks(auraID)
	local key = ECHO_OF[auraID]
	if not key then
		return nil
	end
	if key ~= liveSeal() then
		return 0
	end
	return math.min(3, echoSwings(auraID))
end

-- The twist pattern: swings on Seal of Command, then on Righteousness.
-- WoWSims plays 3/1; the twist tracker can switch it to 3/3 or 2/1.
local PATTERNS = { ["3/1"] = { 3, 1 }, ["3/3"] = { 3, 3 }, ["2/1"] = { 2, 1 } }
ns.API.TWIST_PATTERNS = { "3/1", "3/3", "2/1" }
function ns.API.TwistPattern()
	local p = ns.db and PATTERNS[ns.db.twistPattern or "3/1"] or PATTERNS["3/1"]
	return p[1], p[2], (ns.db and ns.db.twistPattern) or "3/1"
end

-- Echo stacks as the rotation should see them under the chosen pattern. The
-- WoWSims rotation swaps to Righteousness at 3 Command echoes and back at 1
-- Righteousness echo; other patterns are fed to it by moving those points.
local ECHO_COMMAND, ECHO_RIGHTEOUSNESS = 1311703, 1311704
function ns.API.EchoStacksForRotation(auraID)
	local n = ns.API.EchoStacks(auraID)
	if n == nil then
		return nil
	end
	local cmd, sor = ns.API.TwistPattern()
	local swings = (ECHO_OF[auraID] == liveSeal()) and echoSwings(auraID) or 0
	if auraID == ECHO_COMMAND then
		return swings >= cmd and 3 or math.min(n, 2)
	elseif auraID == ECHO_RIGHTEOUSNESS then
		return swings >= sor and math.max(1, n) or 0
	end
	return n
end

-- Is this seal (any rank) the one you have now? Then also how long it has left.
function ns.API.SealUp(spellID)
	local n = ns.API.SpellName(spellID)
	local key = type(n) == "string" and sealSets()[n:lower()]
	if not key then
		return nil
	end
	if key ~= liveSeal() then
		return false, 0
	end
	return true, math.max(0, sealExpire - GetTime())
end

-- Which seal (SealCommand, SealFury, ...) a spell is, by name; nil if none.
function ns.API.SealKey(spellID)
	if spellID == nil then
		return nil
	end
	if sealKeyById[spellID] then
		return sealKeyById[spellID]
	end
	if FURY_IDS[spellID] then
		return "SealFury"
	end
	local n = ns.API.SpellName(spellID)
	local key = type(n) == "string" and sealSets()[n:lower()] or nil
	if key then
		sealKeyById[spellID] = key -- a spell's name doesn't change
	end
	return key
end

-- Should the twist swap to this seal now?
function ns.API.TwistReady(spellID)
	local n = ns.API.SpellName(spellID)
	local want = type(n) == "string" and sealSets()[n:lower()]
	if not want or not liveSeal() or want == sealNow then
		return false
	end
	if not ns.API.InCombat() or not ns.API.Hostile() then
		return false
	end
	if ns.API.TargetInMelee and not ns.API.TargetInMelee() then
		return false
	end
	local echoOf = { SealCommand = 1311703, SealRighteousness = 1311704 }
	local swings = echoOf[sealNow] and echoSwings(echoOf[sealNow]) or swingsSince(sealAt)
	local cmd, sor = ns.API.TwistPattern()
	if sealNow == "SealCommand" and want == "SealRighteousness" then
		return swings >= cmd -- Command echoes stored (3 in the usual 3/1)
	end
	if sealNow == "SealRighteousness" and want == "SealCommand" then
		return swings >= sor -- Righteousness swings, then back to Command
	end
	return false
end

-- Cooldowns one spell puts on others (WoW Forever, December 4 2026): Strider
-- Kick puts Aimed Shot and Multi-Shot on an 8 s cooldown; either of those puts
-- Strider Kick on 6 s. Never shortens a cooldown already running.
local SHARED_CASTS = {
	[1317257] = { [19434] = 8, [2643] = 8 }, -- Strider Kick -> Aimed Shot, Multi-Shot
	[19434] = { [1317257] = 6 }, -- Aimed Shot -> Strider Kick
	[2643] = { [1317257] = 6 }, -- Multi-Shot -> Strider Kick
}
local sharedByName
local function markShared(spellID)
	if ns.GAME ~= "forever" then
		return
	end
	if not sharedByName then
		sharedByName = {}
		for id, others in pairs(SHARED_CASTS) do
			local k = cdKey(id)
			if k then
				sharedByName[k] = others
			end
		end
	end
	local others = SHARED_CASTS[spellID] or sharedByName[cdKey(spellID) or ""]
	if not others then
		return
	end
	local now = GetTime()
	for id, sec in pairs(others) do
		local exp = now + sec
		for _, k in ipairs({ cdKey(id), "id:" .. tostring(id) }) do
			if k and (cdUntil[k] or 0) < exp then
				cdUntil[k] = exp
			end
		end
	end
end

function ns.API.NoteSpellCast(spellID)
	ns.API.lastCastAt = GetTime()
	if spellID == nil or (issecretvalue and issecretvalue(spellID)) then
		return
	end
	pcall(noteSeal, spellID)
	local key = cdKey(spellID)
	local seconds = baseCooldownSec(spellID)
	if seconds <= 0 and cdKnown[key] and cdKnown[key] > 1.5 then
		seconds = cdKnown[key]
	end
	if seconds <= 0 then
		seconds = fallbackSeconds(spellID)
	end
	markCooldown(spellID, seconds)
	pcall(markShared, spellID)
	local hold = ns.API.HoldSeconds(spellID)
	if hold and hold > 0 then
		ns.API.NoteSpellHold(spellID, hold)
	end
end

-- Re-suggest delay after cast (DoT / HoT / snare). Independent from real CD.
function ns.API.HoldSeconds(spellID)
	local resolved = ns.API.Resolve(spellID) or spellID
	if not resolved then
		return 0
	end
	local function fromStep(step)
		if not step or not step.id then
			return nil
		end
		local sid = ns.API.Resolve(step.id) or step.id
		if sid ~= resolved and step.id ~= spellID and step.id ~= resolved then
			return nil
		end
		if step.opt and step.opt.hold ~= nil then
			return tonumber(step.opt.hold) or 0
		end
		return nil
	end
	if ns.GetAPL then
		local apl = ns.GetAPL()
		for i = 1, #(apl or {}) do
			local hit = fromStep(apl[i])
			if hit ~= nil then
				return math.max(0, hit)
			end
		end
	end
	if ns.GetDef then
		local def = ns.GetDef()
		for i = 1, #(def or {}) do
			local hit = fromStep(def[i])
			if hit ~= nil then
				return math.max(0, hit)
			end
		end
	end
	if ns.SPELL_HOLD then
		local h = ns.SPELL_HOLD[resolved] or ns.SPELL_HOLD[spellID]
		if type(h) == "number" then
			return math.max(0, h)
		end
	end
	return 0
end

-- Target DoT / snare / mark holds bind to the mob GUID so a new target
-- (or a dead one) can be marked again. Self HoTs / Slice and Dice stay global.
local function holdTargetGuid()
	local ok, guid = pcall(UnitGUID, "target")
	if ok and readable(guid) and type(guid) == "string" then
		return guid
	end
	return nil
end

local function holdBindsToTarget(spellID)
	if ns.API.IsHelpful(spellID) and not ns.API.IsHarmful(spellID) then
		return false
	end
	return ns.API.IsHarmful(spellID) == true
end

local function unitIsDead(unit)
	if UnitIsDeadOrGhost then
		local ok, dead = pcall(UnitIsDeadOrGhost, unit)
		if ok and not readable(dead) then
			ok = false
		end
		if ok and dead == true then
			return true
		end
		if ok and dead == false then
			return false
		end
	end
	if UnitIsDead then
		local ok, dead = pcall(UnitIsDead, unit)
		if ok and readable(dead) and dead == true then
			return true
		end
	end
	return false
end

local function writeHold(spellID, exp, guid)
	local entry = { exp = exp, guid = guid }
	holdUntil[cdKey(spellID)] = entry
	holdUntil["id:" .. tostring(spellID)] = entry
	local resolved = ns.API.Resolve(spellID)
	if resolved and resolved ~= spellID then
		holdUntil[cdKey(resolved)] = entry
		holdUntil["id:" .. tostring(resolved)] = entry
	end
end

local function clearHoldKeys(spellID)
	holdUntil[cdKey(spellID)] = nil
	holdUntil["id:" .. tostring(spellID)] = nil
	local resolved = ns.API.Resolve(spellID)
	if resolved and resolved ~= spellID then
		holdUntil[cdKey(resolved)] = nil
		holdUntil["id:" .. tostring(resolved)] = nil
	end
end

local function clearTargetBoundHolds()
	for key, entry in pairs(holdUntil) do
		if type(entry) == "number" then
			holdUntil[key] = nil
		elseif type(entry) == "table" and entry.guid ~= "self" then
			holdUntil[key] = nil
		end
	end
end

function ns.API.NoteSpellHold(spellID, seconds)
	seconds = tonumber(seconds)
	if not spellID or not seconds or seconds <= 0 then
		return
	end
	local exp = GetTime() + seconds
	local guid = "self"
	if holdBindsToTarget(spellID) then
		guid = holdTargetGuid() or false
	end
	writeHold(spellID, exp, guid)
end

function ns.API.HoldRemain(spellID)
	if not spellID then
		return 0
	end
	local entry = holdUntil[cdKey(spellID)] or holdUntil["id:" .. tostring(spellID)]
	if not entry then
		local resolved = ns.API.Resolve(spellID)
		if resolved then
			entry = holdUntil[cdKey(resolved)] or holdUntil["id:" .. tostring(resolved)]
		end
	end
	if not entry then
		return 0
	end
	-- Legacy plain number = old global hold; keep time-only behaviour.
	local exp, guid
	if type(entry) == "number" then
		exp = entry
		guid = "self"
	elseif type(entry) == "table" then
		exp = entry.exp
		guid = entry.guid
	else
		clearHoldKeys(spellID)
		return 0
	end
	if not exp then
		clearHoldKeys(spellID)
		return 0
	end
	if guid ~= "self" then
		-- Bound to a mob: new target, no target, or dead sticky target → re-suggest.
		if guid == false or guid == nil then
			clearHoldKeys(spellID)
			return 0
		end
		local cur = holdTargetGuid()
		if not cur or cur ~= guid or unitIsDead("target") then
			clearHoldKeys(spellID)
			return 0
		end
	end
	local remain = exp - GetTime()
	if remain <= 0 then
		clearHoldKeys(spellID)
		return 0
	end
	return remain
end

local function trackedRemain(spellID)
	local exp = cdUntil[cdKey(spellID)] or cdUntil["id:" .. tostring(spellID)]
	if not exp then
		return 0
	end
	local remain = exp - GetTime()
	if remain <= 0 then
		cdUntil[cdKey(spellID)] = nil
		cdUntil["id:" .. tostring(spellID)] = nil
		return 0
	end
	return remain
end

local function readSpellCooldown(spellID)
	if not spellID or not C_Spell or not C_Spell.GetSpellCooldown then
		return 0, 0, true
	end
	local ok, info = pcall(C_Spell.GetSpellCooldown, spellID)
	if not ok or type(info) ~= "table" then
		return 0, 0, true
	end
	local start = info.startTime or info.start
	local duration = info.duration
	if (start ~= nil and not readable(start)) or (duration ~= nil and not readable(duration)) then
		return 0, 0, true
	end
	start = tonumber(start) or 0
	duration = tonumber(duration) or 0
	local remain = duration - (GetTime() - start)
	if remain < 0 then
		remain = 0
	end
	if duration > 0 and duration <= 1.51 then
		return 0, duration, false
	end
	return remain, duration, false
end

function ns.API.Cooldown(spellID)
	spellID = ns.API.Resolve(spellID) or spellID
	if not spellID then
		return 0, 0
	end
	local apiRemain, apiDuration, secret = readSpellCooldown(spellID)
	local key = cdKey(spellID)
	if not secret and apiDuration and apiDuration > 1.51 then
		cdKnown[key] = apiDuration
	end
	local tracked = trackedRemain(spellID)
	if predict then
		local pred = predict.cd[cdKey(spellID)] or predict.cd["id:" .. tostring(spellID)]
		if pred then
			local predRemain = pred - GetTime()
			if predRemain > tracked then
				tracked = predRemain
			end
		end
	end
	if tracked > 0.2 then
		return tracked, apiDuration > 0 and apiDuration or tracked
	end
	if secret then
		return 0, 0
	end
	return apiRemain, apiDuration
end

local function unitExists(unit)
	if not unit then
		return false
	end
	local ok, exists = pcall(UnitExists, unit)
	return ok and exists and true or false
end

local function unitFriendly(unit)
	if not unitExists(unit) then
		return false
	end
	local okDead, dead = pcall(UnitIsDead, unit)
	if okDead and readable(dead) and dead then
		return false
	end
	local okAtk, atk = pcall(UnitCanAttack, "player", unit)
	if okAtk and readable(atk) and atk then
		return false
	end
	if okAtk and not readable(atk) then
		return false
	end
	local okR, react = pcall(UnitReaction, "player", unit)
	if okR and readable(react) and type(react) == "number" then
		return react > 4
	end
	if okAtk and readable(atk) and not atk then
		return true
	end
	return false
end

local function healNameSet()
	if healNames and next(healNames) then
		return healNames
	end
	healNames = {}
	for id in pairs(ns.HEAL_SPELL_IDS or {}) do
		local name = ns.API.SpellName(id)
		if name then
			healNames[name] = true
		end
	end
	return healNames
end

function ns.API.IsHelpful(spellID, opt)
	if opt and opt.heal then
		return true
	end
	local id = ns.API.Resolve(spellID) or spellID
	if ns.HEAL_SPELL_IDS and ((id and ns.HEAL_SPELL_IDS[id]) or (spellID and ns.HEAL_SPELL_IDS[spellID])) then
		return true
	end
	local name = ns.API.SpellName(id) or ns.API.SpellName(spellID)
	if name and healNameSet()[name] then
		return true
	end
	if C_Spell and C_Spell.IsSpellHelpful then
		local ok, helpful = pcall(C_Spell.IsSpellHelpful, id)
		if ok and helpful == true then
			return true
		end
	end
	if IsHelpfulSpell then
		local ok, helpful = pcall(IsHelpfulSpell, id)
		if ok and helpful == true then
			return true
		end
	end
	return false
end

function ns.API.IsHealSpell(spellID, opt)
	if opt and opt.heal then
		return true
	end
	if not spellID then
		return false
	end
	if ns.IsMaintenanceBuff and ns.IsMaintenanceBuff(spellID) then
		return false
	end
	if ns.IsWeaponBuff and ns.IsWeaponBuff(spellID) then
		return false
	end
	local id = ns.API.Resolve(spellID) or spellID
	if ns.HEAL_SPELL_IDS and ((id and ns.HEAL_SPELL_IDS[id]) or ns.HEAL_SPELL_IDS[spellID]) then
		return true
	end
	local name = ns.API.SpellName(id) or ns.API.SpellName(spellID)
	if name and healNameSet()[name] then
		return true
	end
	return false
end

function ns.API.IsHarmful(spellID)
	local id = ns.API.Resolve(spellID) or spellID
	if C_Spell and C_Spell.IsSpellHarmful then
		local ok, harmful = pcall(C_Spell.IsSpellHarmful, id)
		if ok and harmful == true then
			return true
		end
	end
	if IsHarmfulSpell then
		local ok, harmful = pcall(IsHarmfulSpell, id)
		if ok and harmful == true then
			return true
		end
	end
	return false
end

local function numberOrNil(value)
	value = safe(value, nil)
	if type(value) == "number" and value == value then
		return value
	end
	return nil
end

function ns.API.SpellMaxRange(spellID)
	local id = ns.API.Resolve(spellID) or spellID
	if not id then
		return nil
	end
	local info = ns.API.SpellInfo(id)
	if info then
		local maxR = numberOrNil(info.maxRange)
		if maxR ~= nil then
			return maxR
		end
	end
	if GetSpellInfo then
		local ok, _, _, _, _, minR, maxR = pcall(GetSpellInfo, id)
		if ok then
			maxR = numberOrNil(maxR)
			if maxR == nil then
				maxR = numberOrNil(minR)
			end
			if maxR ~= nil then
				return maxR
			end
		end
	end
	return nil
end

local function interactInRange(unit, index)
	if not CheckInteractDistance then
		return nil
	end
	local ok, result = pcall(CheckInteractDistance, unit, index)
	if not ok then
		return nil
	end
	result = safe(result, nil)
	if result == true or result == 1 then
		return true
	end
	if result == false or result == 0 then
		return false
	end
	return nil
end

function ns.API.TargetRangeBand(unit)
	unit = unit or "target"
	if not unitExists(unit) then
		return nil, nil
	end
	if UnitDistanceSquared then
		local ok, distSq = pcall(UnitDistanceSquared, unit)
		if ok then
			distSq = numberOrNil(distSq)
			if distSq and distSq >= 0 then
				local yards = math.sqrt(distSq)
				return yards, yards
			end
		end
	end
	-- Classic: 3 ~10 yd (duel), 2 ~11 yd (trade), 1 ~28 yd (inspect).
	local close = interactInRange(unit, 3)
	if close == nil then
		close = interactInRange(unit, 2)
	end
	local inspect = interactInRange(unit, 1)
	if close == true then
		return 0, 11
	end
	if inspect == true then
		return 11, 28
	end
	if inspect == false then
		return 28, 100
	end
	return nil, nil
end

local function rangeUnitFor(spellID, opt)
	opt = opt or {}
	if opt.heal or (ns.API.IsHelpful(spellID, opt) and not ns.API.IsHarmful(spellID)) then
		if ns.API.HealRangeUnit then
			return ns.API.HealRangeUnit(opt)
		end
		return "player"
	end
	return "target"
end

function ns.API.NeedsRange(spellID, opt)
	opt = opt or {}
	if opt.nopet or opt.nocombat then
		return false
	end
	local id = ns.API.Resolve(spellID) or spellID
	if opt.heal then
		local unit = rangeUnitFor(id, opt)
		return unit ~= "player"
	end
	if opt.hostile then
		return true
	end
	if ns.API.IsHarmful(id) then
		return true
	end
	return false
end

-- "none" = no check, "in" / "out" / "unknown".
-- Unknown is never treated as in-range for the first HUD slot.
-- Yard band can override a wrong/secret IsSpellInRange so melee spells
-- stay out at distance and long-range spells can still win slot 1 (all classes).
function ns.API.RangeState(spellID, opt)
	opt = opt or {}
	local id = ns.API.Resolve(spellID) or spellID
	if not id or not ns.API.NeedsRange(id, opt) then
		return "none"
	end
	local unit = rangeUnitFor(id, opt)
	if not unitExists(unit) then
		return "out"
	end
	local maxR = ns.API.SpellMaxRange(id)
	if maxR == 0 and ns.API.IsHarmful(id) then
		maxR = 5
	end
	local minY, maxY = ns.API.TargetRangeBand(unit)
	-- Melee-range spell vs clearly far target: always out (every class).
	if minY and maxR and maxR <= 5 and minY > 8 then
		return "out"
	end
	if minY and maxR and minY >= maxR then
		return "out"
	end
	local slot = ns.SpellBarSlot and ns.SpellBarSlot(id)
	local flag
	if ns.SpellInRange then
		flag = ns.SpellInRange(id, slot)
	end
	if flag == true then
		return "in"
	end
	if flag == false then
		-- Band says the target is inside max range: prefer in when Forever
		-- reports false/secret for long-range shots (Hunter/mage/etc.).
		if maxY and maxR and maxR > 5 and maxY <= maxR then
			return "in"
		end
		return "out"
	end
	if maxY and maxR and maxY <= maxR then
		return "in"
	end
	return "unknown"
end

-- mode: "in" (slot 1), "notOut" (unknown allowed), "any" (lookahead / OOR).
function ns.API.InSpellRange(spellID, opt, mode)
	mode = mode or "in"
	local state = ns.API.RangeState(spellID, opt)
	if state == "none" or state == "in" then
		return true
	end
	if state == "out" then
		return mode == "any"
	end
	return mode ~= "in"
end

function ns.API.HealUnit(opt)
	opt = opt or {}
	if opt.unit and unitExists(opt.unit) then
		return opt.unit
	end
	for _, unit in ipairs({ "mouseover", "target", "focus", "targettarget" }) do
		if unitFriendly(unit) then
			return unit
		end
	end
	return "player"
end

function ns.API.HealHealth(opt)
	opt = opt or {}
	if opt.unit and unitExists(opt.unit) then
		return ns.API.Health(opt.unit)
	end
	for _, unit in ipairs({ "mouseover", "target", "focus" }) do
		if unitFriendly(unit) then
			return ns.API.Health(unit)
		end
	end
	local _, hp = ns.API.LowestFriendly()
	return hp
end

function ns.API.HealRangeUnit(opt)
	opt = opt or {}
	if opt.unit and unitExists(opt.unit) then
		return opt.unit
	end
	for _, unit in ipairs({ "mouseover", "target", "focus", "targettarget" }) do
		if unitFriendly(unit) then
			return unit
		end
	end
	local unit = ns.API.LowestFriendly()
	return unit or "player"
end

function ns.API.LowestFriendly()
	local best, bestHp = "player", ns.API.Health("player")
	local units = {
		"player",
		"mouseover",
		"target",
		"focus",
		"targettarget",
		"pet",
		"party1",
		"party2",
		"party3",
		"party4",
	}
	for _, unit in ipairs(units) do
		if unitFriendly(unit) then
			local hp = ns.API.Health(unit)
			if hp < bestHp then
				best, bestHp = unit, hp
			end
		end
	end
	return best, bestHp
end

local function hasResources(id)
	if C_Spell and C_Spell.GetSpellPowerCost then
		local ok, costs = pcall(C_Spell.GetSpellPowerCost, id)
		if ok and type(costs) == "table" then
			for _, cost in ipairs(costs) do
				if type(cost) == "table" then
					local needed = tonumber(safe(cost.cost, nil))
					local ptype = tonumber(safe(cost.type, nil)) or 0
					if needed and needed > 0 then
						local cur = safe(UnitPower("player", ptype), nil)
						if type(cur) == "number" and cur < needed then
							return false
						end
					end
				end
			end
		end
	end
	return true
end

local function readUsable(fn, id)
	if not fn then
		return nil, nil
	end
	local ok, usable, noMana = pcall(fn, id)
	if not ok then
		return nil, nil
	end
	return safe(usable, nil), safe(noMana, nil)
end

function ns.API.Ready(spellID, opt, ignoreCooldown)
	local id = ns.API.Resolve(spellID)
	if not id then
		return false
	end
	if not ignoreCooldown then
		local remain = ns.API.Cooldown(id)
		if remain > 0.2 then
			return false
		end
	end
	local helpfulOnly = ns.API.IsHelpful(id, opt) and not ns.API.IsHarmful(id)
	local usable, noMana = readUsable(C_Spell and C_Spell.IsSpellUsable, id)
	if usable == nil and noMana == nil then
		usable, noMana = readUsable(IsUsableSpell, id)
	end
	if noMana == true then
		return false
	end
	if usable == true then
		return true
	end
	if helpfulOnly then
		return hasResources(id)
	end
	-- Camelot marks other spells unusable during a cast or GCD. Fillers
	-- already bypass this; shocks and DoTs must still enter the lookahead.
	if usable == false then
		if ns.API.CastRemain() > 0 then
			return hasResources(id)
		end
		local last = ns.API.lastCastAt
		if last and (GetTime() - last) < 1.55 then
			return hasResources(id)
		end
		return false
	end
	return hasResources(id)
end

function ns.API.StepOk(spellID, opt, timeShift)
	spellID = ns.API.Resolve(spellID) or spellID
	if not spellID or not ns.API.Known(spellID) then
		return false
	end
	opt = opt or {}
	local gate = tonumber(timeShift) or 0.2
	if gate < 0.2 then
		gate = 0.2
	end
	if opt.hostile and not ns.API.Hostile() then
		-- No target at all: still preview the rotation. Only a non-hostile
		-- target (a friend) rules out attack steps.
		local okT, hasTarget = pcall(UnitExists, "target")
		if not okT or hasTarget then
			return false
		end
	end
	if opt.nocreature and ns.API.CreatureBlocked and ns.API.CreatureBlocked(opt.nocreature) then
		return false
	end
	if opt.creature and ns.API.CreatureMatch and not ns.API.CreatureMatch(opt.creature) then
		-- creatureNear: when we can't tell what the target is (none selected, or
		-- the game hides it), undead/demons close to you are enough
		local near = false
		if opt.creatureNear and ns.API.TargetCreatureKnown and not ns.API.TargetCreatureKnown() then
			near = (ns.API.EnemyCount(opt.enemiesYards or 30, opt.creature) or 0) >= 1
		end
		if not near then
			return false
		end
	end
	if opt.totem then
		local refreshAt = tonumber(opt.refresh)
		if refreshAt == nil then
			refreshAt = 1
		end
		local remain = ns.API.TotemRemain and ns.API.TotemRemain(spellID) or 0
		if remain > refreshAt then
			return false
		end
	end
	-- Fire Nova sets off your fire totem: none down, nothing to set off
	if opt.firetotem and ns.Sim and ns.Sim.TotemRemain and ns.Sim.TotemRemain(1) <= 0 then
		return false
	end
	if opt.enemiesMin then
		local n = ns.API.EnemyCount(opt.enemiesYards, opt.enemiesCreature)
		if (n or 0) < opt.enemiesMin then
			return false
		end
	end
	if opt.skipLow and ns.API.Hostile() then
		local floorHp = (ns.API.IsRaidmob and ns.API.IsRaidmob()) and 5 or 20
		if ns.API.Health("target") < floorHp then
			return false
		end
	end
	if opt.targetMana then
		local okCur, current = pcall(UnitPower, "target", 0)
		local okMax, maxp = pcall(UnitPowerMax, "target", 0)
		if not okCur or not readable(current) or current <= 0 then
			return false
		end
		if okMax and readable(maxp) and maxp <= 0 then
			return false
		end
	end
	if opt.ifTargeting then
		local ok, onMe = pcall(UnitIsUnit, "targettarget", "player")
		if not ok or not readable(onMe) or not onMe then
			return false
		end
	end
	local helpful = ns.API.IsHelpful(spellID, opt)
	local auraUnit = helpful and ns.API.HealUnit(opt) or "player"
	-- Aura-first (ConROC-style): readable missing aura → allow; up with remain
	-- above refresh → block. stacks=N keeps applying until count reaches N.
	-- Hold is only a Forever fallback when auras lie.
	if opt.nobuff then
		local buffUnit = "player"
		if opt.heal then
			buffUnit = opt.unit or auraUnit
		end
		local found, remain, unreadable, _, stacks = ns.API.FindAura(spellID, buffUnit, "HELPFUL")
		if found then
			local needStacks = tonumber(opt.stacks)
			local refreshAt = tonumber(opt.refresh) or 0
			if needStacks and (stacks or 0) < needStacks then
				if ns.API.HoldRemain(spellID) > 0 then
					clearHoldKeys(spellID)
				end
			elseif remain >= 9000 or refreshAt <= 0 or remain > refreshAt then
				return false
			end
		elseif not found and not unreadable then
			if ns.API.HoldRemain(spellID) > 0 then
				clearHoldKeys(spellID)
			end
		end
		if not found and unreadable and ns.API.HasAura(spellID, buffUnit, "HELPFUL") then
			return false
		end
	end
	if opt.nodebuff then
		local debuff = opt.nodebuff == true and spellID or opt.nodebuff
		-- Seals / buffs are "helpful" but judgement/DoT checks always use the enemy.
		local debuffUnit = opt.unit or ((helpful and opt.heal) and auraUnit or "target")
		local found, remain, unreadable, _, stacks = ns.API.FindAura(debuff, debuffUnit, "HARMFUL")
		if found then
			local needStacks = tonumber(opt.stacks)
			local refreshAt = tonumber(opt.refresh)
			if refreshAt == nil then
				refreshAt = 6
			end
			if needStacks and (stacks or 0) < needStacks then
				clearHoldKeys(spellID)
			elseif remain >= 9000 or refreshAt <= 0 or remain > refreshAt then
				return false
			else
				clearHoldKeys(spellID)
			end
		elseif not found and not unreadable then
			clearHoldKeys(spellID)
		elseif not found and unreadable and ns.API.HasAura(debuff, debuffUnit, "HARMFUL") then
			return false
		end
	end
	local holdLeft = ns.API.HoldRemain(spellID)
	if holdLeft > gate then
		return false
	end
	local needHp = opt.hp
	if not needHp and (opt.heal or ns.API.IsHealSpell(spellID, opt)) then
		needHp = 99
	end
	if needHp then
		local hp
		if opt.unit then
			hp = ns.API.Health(opt.unit)
		elseif helpful or opt.heal then
			hp = ns.API.HealHealth(opt)
		else
			hp = ns.API.Health("player")
		end
		if hp > needHp then
			return false
		end
	end
	if opt.form and not ns.API.Form(opt.form) then
		return false
	end
	if opt.noform and ns.API.Form(opt.noform) then
		return false
	end
	if opt.combat and not ns.API.InCombat() then
		return false
	end
	if opt.comboMin and ns.API.Combo() < opt.comboMin then
		return false
	end
	if opt.pet and not unitExists("pet") then
		return false
	end
	if opt.nopet and unitExists("pet") then
		return false
	end
	if opt.nocombat and ns.API.InCombat() then
		return false
	end
	if opt.needbuff and not ns.API.HasAura(opt.needbuff, "player", "HELPFUL") then
		return false
	end
	if opt.needanybuff then
		local okBuff = false
		for _, other in ipairs(opt.needanybuff) do
			if ns.API.HasAura(other, "player", "HELPFUL") then
				okBuff = true
				break
			end
		end
		if not okBuff then
			return false
		end
	end
	-- require / requireAny are NOT used to hide list spells. List order is
	-- authoritative: if the player put Frostbolt above Fireball, Frostbolt wins
	-- when it is known and ready. School gating lived here before and skipped
	-- fillers the player had explicitly ordered.
	if opt.needdebuff and not ns.API.HasAura(opt.needdebuff, opt.unit or "target", "HARMFUL") then
		return false
	end
	if opt.proc or opt.usable then
		local usable = readUsable(C_Spell and C_Spell.IsSpellUsable, spellID)
		if usable == nil then
			usable = readUsable(IsUsableSpell, spellID)
		end
		if usable ~= true then
			if opt.proc then
				return false
			end
			if ns.API.CastRemain() <= 0 then
				local last = ns.API.lastCastAt
				if not last or (GetTime() - last) >= 1.55 then
					return false
				end
			end
		end
	end
	if opt.twist and not ns.API.TwistReady(spellID) then
		return false
	end
	if opt.manaMin then
		local okCur, current = pcall(UnitPower, "player", 0)
		local okMax, maxp = pcall(UnitPowerMax, "player", 0)
		if okCur and okMax and readable(current) and readable(maxp) and maxp > 0 and (current / maxp) * 100 < opt.manaMin then
			return false
		end
	end
	if opt.manaMax then
		local okCur, current = pcall(UnitPower, "player", 0)
		local okMax, maxp = pcall(UnitPowerMax, "player", 0)
		if not okCur or not okMax or not readable(current) or not readable(maxp) or maxp <= 0 or (current / maxp) * 100 > opt.manaMax then
			return false
		end
	end
	if opt.hpMin then
		local hp = ns.API.Health(opt.unit or "player")
		if hp < opt.hpMin then
			return false
		end
	end
	if opt.anybuff then
		for _, other in ipairs(opt.anybuff) do
			if ns.API.HasAura(other, "player", "HELPFUL") then
				return false
			end
		end
	end
	if opt.anydebuff then
		for _, other in ipairs(opt.anydebuff) do
			if ns.API.HasAura(other, opt.unit or "target", "HARMFUL") then
				return false
			end
		end
	end
	local remain = ns.API.Cooldown(spellID)
	if ns.API.CastingSpell(spellID) then
		remain = 0
	else
		local castLeft = ns.API.CastRemain()
		if castLeft > 0 and remain > 0 and remain <= castLeft + 0.45 then
			remain = 0
		end
	end
	if not opt.swing and remain > gate then
		return false
	end
	if opt.ready == false then
		return true
	end
	if ns.Physics and ns.Physics.IsClip and ns.Physics.IsClip(spellID) and ns.Physics.WouldClip and ns.Physics.WouldClip() then
		return false
	end
	if ns.API.Ready(spellID, opt, true) or opt.filler == true or opt.swing == true then
		return true
	end
	-- Out of range is still a queue candidate for slots 2–3. Slot 1
	-- requires RangeState "in" separately. IsSpellUsable is false when OOR.
	if hasResources(spellID) and ns.API.RangeState then
		local reach = ns.API.RangeState(spellID, opt)
		if reach == "out" or reach == "unknown" then
			return true
		end
	end
	if ns.Physics and ns.Physics.EnergySoon and ns.Physics.EnergySoon(spellID) then
		return true
	end
	return false
end

local function auraRemain(aura)
	if not aura then
		return 0
	end
	local exp = safe(aura.expirationTime, nil)
	if exp and exp > 0 then
		local remain = exp - GetTime()
		if remain < 0 then
			remain = 0
		end
		return remain
	end
	return 9999
end

local function auraStacks(aura)
	if type(aura) ~= "table" then
		return 0
	end
	local n = safe(aura.applications, nil)
	if n == nil then
		n = safe(aura.stacks, nil)
	end
	if n == nil then
		n = safe(aura.count, nil)
	end
	if type(n) == "number" and n > 0 then
		return n
	end
	return 1
end

-- Familles de buffs exclusifs. Un sceau actif (quel que soit son ID de rang)
-- compte pour tous les sceaux : le client Forever masque souvent l'ID d'aura
-- dès qu'une cible est sélectionnée.
local AURA_FAMILIES = {
	{ key = "seal", tokens = { "sceau", "seal", "siegel", "sello", "sigillo", "печать" } },
	{ key = "blessing", tokens = { "bénédiction", "benediction", "blessing", "segen", "bendición", "benedizione", "bênção", "благословен" } },
	{ key = "palaura", tokens = { "aura" } },
	{ key = "aspect", tokens = { "aspect" } },
	{ key = "magearmor", tokens = { "ice armor", "frost armor", "mage armor", "armure de givre", "armure de glace", "armure du mage", "eisrüstung", "frostrüstung", "magierrüstung" } },
	{ key = "lockarmor", tokens = { "demon skin", "demon armor", "peau de démon", "armure démoniaque", "dämonenhaut", "dämonenrüstung" } },
}

local heldNames = {}
local heldFamilies = {}
local buffCastAt = {}

local FAMILY_SECONDS = {
	seal = 30,
	blessing = 300,
	palaura = 1800,
	aspect = 1800,
	magearmor = 1800,
	lockarmor = 1800,
}

local function normName(name)
	local n = strlower(name)
	n = n:gsub("%s*%([^%)]*%)", "")
	n = strtrim(n)
	return n
end

local function rawCombo()
	if not GetComboPoints then
		return 0
	end
	local ok, points = pcall(GetComboPoints, "player", "target")
	if ok and type(points) == "number" then
		return points
	end
	return 0
end

function ns.API.PredictBegin()
	predict = { debuffs = {}, buffs = {}, cd = {}, usedBuffs = {}, combo = rawCombo(), taken = 0 }
end

function ns.API.PredictEnd()
	predict = nil
end

local function predictMarkDebuff(spellID)
	if not predict or not spellID then
		return
	end
	predict.debuffs[spellID] = true
	local name = ns.API.SpellName(spellID)
	if type(name) == "string" and name ~= "" then
		predict.debuffs[normName(name)] = true
	end
end

local function predictMarkBuff(spellID)
	if not predict or not spellID then
		return
	end
	predict.buffs[spellID] = true
	local name = ns.API.SpellName(spellID)
	if type(name) == "string" and name ~= "" then
		predict.buffs[normName(name)] = true
	end
end

local function isComboBuilder(spellID)
	local builders = ns.COMBO_BUILDERS
	if not builders or not spellID then
		return false
	end
	if builders[spellID] then
		return true
	end
	local name = ns.API.SpellName(spellID)
	if type(name) ~= "string" or name == "" then
		return false
	end
	for id in pairs(builders) do
		if ns.API.SpellName(id) == name then
			return true
		end
	end
	return false
end

function ns.API.PredictConsume(spellID, opt)
	if not predict then
		return
	end
	spellID = ns.API.Resolve(spellID) or spellID
	opt = opt or {}
	predict.taken = (predict.taken or 0) + 1
	if opt.nodebuff then
		local debuff = opt.nodebuff == true and spellID or opt.nodebuff
		predictMarkDebuff(debuff)
		predictMarkDebuff(spellID)
	end
	if type(opt.anydebuff) == "table" then
		for _, id in ipairs(opt.anydebuff) do
			predictMarkDebuff(id)
		end
	end
	if opt.needdebuff then
		predictMarkDebuff(opt.needdebuff)
	end
	if opt.nobuff then
		predictMarkBuff(spellID)
	end
	if type(opt.anybuff) == "table" then
		for _, id in ipairs(opt.anybuff) do
			predictMarkBuff(id)
		end
	end
	if opt.needbuff then
		predict.usedBuffs[opt.needbuff] = true
		local name = ns.API.SpellName(opt.needbuff)
		if type(name) == "string" and name ~= "" then
			predict.usedBuffs[normName(name)] = true
		end
	end
	if opt.comboMin then
		predict.combo = 0
	elseif isComboBuilder(spellID) then
		predict.combo = math.min(5, (predict.combo or 0) + 1)
	end
	if opt.filler == true or opt.swing == true then
		return
	end
	local seconds = ns.API.SpellCooldownSec(spellID)
	if not seconds or seconds <= 0.2 then
		return
	end
	local exp = GetTime() + seconds
	predict.cd[cdKey(spellID)] = exp
	predict.cd["id:" .. tostring(spellID)] = exp
	local group = groupOf(spellID)
	if not group then
		return
	end
	for _, id in ipairs(group.ids) do
		predict.cd[cdKey(id)] = exp
		predict.cd["id:" .. tostring(id)] = exp
	end
end

local function targetGuid()
	local ok, guid = pcall(UnitGUID, "target")
	if ok and readable(guid) and type(guid) == "string" then
		return guid
	end
	return nil
end

function ns.API.ClearTargetDebuffs()
	wipe(heldHarmful)
	heldHarmfulGuid = nil
	clearTargetBoundHolds()
end

-- Debuffs that stack once per cast (Forever hides the target's debuffs, so
-- the stacks are counted from your casts): cast -> { aura, most stacks }
-- (auraId: a debuff with no spellbook key; dur: its length if Forever's data
-- doesn't list it)
local STACK_CASTS = {
	{ class = "Warrior", cast = "SunderArmor", aura = "SunderArmor", max = 5 },
	{ class = "Mage", cast = "Scorch", aura = "FireVulnerability", max = 5 },
	{ class = "Druid", cast = "Lacerate", aura = "Lacerate", max = 5 },
	-- Demonology: Searing Pain brands the target for 10 s (Demonic Brand talent)
	{ class = "Warlock", cast = "SearingPain", auraId = 1293696, max = 1, dur = 10 },
}
local heldStacks = {}
local function stackRule(spellID)
	local name = ns.API.SpellName(spellID)
	for _, r in ipairs(STACK_CASTS) do
		local book = ns.Spell and ns.Spell[r.class]
		local id = book and book[r.cast]
		if id and (id == spellID or (type(name) == "string" and ns.API.SpellName(id) == name)) then
			return r, r.auraId or book[r.aura]
		end
	end
end
function ns.API.HeldStacks(spellID)
	local name = ns.API.SpellName(spellID)
	local key = type(name) == "string" and normName(name) or nil
	local st = key and heldStacks[key]
	if st and st.expires > GetTime() then
		return st.count
	end
	return nil
end

function ns.API.NoteTargetDebuff(spellID, remain, fromCast)
	if spellID == nil or (issecretvalue and issecretvalue(spellID)) then
		return
	end
	local okExists, exists = pcall(UnitExists, "target")
	if not okExists or not exists then
		return
	end
	local guid = targetGuid()
	if heldHarmfulGuid and guid and heldHarmfulGuid ~= guid then
		wipe(heldHarmful)
		wipe(heldStacks)
	end
	heldHarmfulGuid = guid
	local name = ns.API.SpellName(spellID)
	-- how long it really lasts on Forever (ForeverData.lua), then our own
	-- table, then 18 s: Hunter's Mark is 2 minutes, not 18 seconds
	local real = ns.FOREVER_DEBUFFS and ((type(name) == "string" and ns.FOREVER_DEBUFFS[name]) or ns.FOREVER_DEBUFFS[spellID])
	if not real and ns.FOREVER_DURATIONS then
		real = (type(name) == "string" and ns.FOREVER_DURATIONS[name]) or ns.FOREVER_DURATIONS[spellID]
	end
	local seconds = tonumber(real) or (ns.SPELL_HOLD and tonumber(ns.SPELL_HOLD[spellID])) or 18
	if seconds <= 0 then
		seconds = 18
	end
	-- seen on the target with its time left: keep that
	if issecretvalue and issecretvalue(remain) then
		remain = nil
	end
	remain = tonumber(remain)
	if remain and remain > 0 and remain < 9000 then
		seconds = remain
	end
	local exp = GetTime() + seconds
	if type(name) == "string" and name ~= "" then
		heldHarmful[normName(name)] = exp
	end
	if type(spellID) == "number" then
		heldHarmful["id:" .. tostring(spellID)] = exp
		local resolved = ns.API.Resolve(spellID)
		if resolved and resolved ~= spellID then
			heldHarmful["id:" .. tostring(resolved)] = exp
		end
	end
	-- a stacking debuff you just cast: one more stack (Sunder Armor x5)
	if fromCast then
		local rule, auraID = stackRule(spellID)
		local auraName = auraID and ns.API.SpellName(auraID)
		if rule and type(auraName) == "string" and auraName ~= "" then
			local key = normName(auraName)
			local real = ns.FOREVER_DEBUFFS and (ns.FOREVER_DEBUFFS[auraName] or ns.FOREVER_DEBUFFS[auraID])
			local aexp = GetTime() + (tonumber(real) or rule.dur or 30)
			local st = heldStacks[key]
			local count = (st and st.expires > GetTime()) and math.min(rule.max, st.count + 1) or 1
			heldStacks[key] = { count = count, expires = aexp }
			heldHarmful[key] = aexp
			heldHarmful["id:" .. tostring(auraID)] = aexp
		end
	end
end

-- up?, seconds left
local function heldHarmfulAura(spellID)
	local now = GetTime()
	if type(spellID) == "number" then
		local exp = heldHarmful["id:" .. tostring(spellID)]
		if exp and now < exp then
			return true, exp - now
		end
	end
	local name = ns.API.SpellName(spellID)
	if type(name) ~= "string" or name == "" then
		return false
	end
	local exp = heldHarmful[normName(name)]
	if exp and now < exp then
		return true, exp - now
	end
	return false
end

ns.API.HeldHarmful = function(spellID)
	return heldHarmfulAura(spellID)
end

local function familyOf(name)
	if type(name) ~= "string" or name == "" then
		return nil
	end
	local n = normName(name)
	for _, family in ipairs(AURA_FAMILIES) do
		for _, token in ipairs(family.tokens) do
			if n:find(token, 1, true) then
				return family.key
			end
		end
	end
end

local function auraIdentity(aura)
	if type(aura) ~= "table" then
		return nil, nil, false
	end
	local auraID = safe(aura.spellId, nil)
	local auraName = safe(aura.name, nil)
	local hidden = (aura.spellId ~= nil and auraID == nil) or (aura.name ~= nil and auraName == nil)
	if not hidden and auraID == nil and auraName == nil then
		hidden = true
	end
	return auraID, auraName, hidden
end

local function rememberAura(spellID, auraName, remain, fromCast)
	local name = auraName or ns.API.SpellName(spellID)
	if type(name) ~= "string" or name == "" then
		return
	end
	local key = normName(name)
	local family = familyOf(name)
	-- how long it really lasts (WoW Forever's own data, ForeverData.lua):
	-- Lightning Shield 10 min, not a guessed 30 seconds that ran out mid-fight
	local real = ns.FOREVER_DURATIONS and (ns.FOREVER_DURATIONS[name] or ns.FOREVER_DURATIONS[spellID])
	local seconds = (family and FAMILY_SECONDS[family]) or real or 30
	local exp
	if remain and remain > 0 and remain < 9000 then
		exp = GetTime() + remain
	elseif fromCast or not heldNames[key] or heldNames[key] <= GetTime() then
		exp = GetTime() + seconds
	end
	if exp then
		heldNames[key] = exp
		if family then
			heldFamilies[family] = exp
		end
	end
	if fromCast then
		buffCastAt[key] = GetTime()
		if family then
			buffCastAt[family] = GetTime()
		end
	end
end

function ns.API.DebugAuraState()
	local now = GetTime()
	local parts, fam = {}, {}
	for k, exp in pairs(heldNames) do
		parts[#parts + 1] = ("%s(%.0fs)"):format(k, exp - now)
	end
	for k, exp in pairs(heldFamilies) do
		fam[#fam + 1] = ("%s(%.0fs)"):format(k, exp - now)
	end
	return ("held names: %s | held families: %s"):format(
		#parts > 0 and table.concat(parts, ", ") or "-", #fam > 0 and table.concat(fam, ", ") or "-")
end

function ns.API.NoteSelfBuff(spellID)
	if spellID == nil or (issecretvalue and issecretvalue(spellID)) then
		return
	end
	rememberAura(spellID, nil, nil, true)
end

local function heldAura(spellID, wantName)
	local name = wantName or ns.API.SpellName(spellID)
	if type(name) ~= "string" or name == "" then
		return false
	end
	local now = GetTime()
	local exp = heldNames[normName(name)]
	if exp and now < exp then
		return true
	end
	local family = familyOf(name)
	exp = family and heldFamilies[family]
	return exp and now < exp or false
end

local function releaseAura(spellID, wantName, familiesSeen)
	local name = wantName or ns.API.SpellName(spellID)
	if type(name) ~= "string" or name == "" then
		return
	end
	local key = normName(name)
	local stamped = buffCastAt[key]
	if stamped and (GetTime() - stamped) < 1 then
		return
	end
	heldNames[key] = nil
	local family = familyOf(name)
	if family and not (familiesSeen and familiesSeen[family]) then
		local famStamp = buffCastAt[family]
		if not famStamp or (GetTime() - famStamp) >= 1 then
			heldFamilies[family] = nil
		end
	end
end

local function scanUnitAuras(unit, filter)
	local now = GetTime()
	local key = (unit or "") .. "\0" .. (filter or "")
	local hit = auraScans[key]
	if hit and (now - hit.t) < 0.2 then
		return hit
	end
	local scan = {
		t = now,
		unit = unit,
		filter = filter,
		names = {},
		ids = {},
		families = {},
		unreadable = false,
	}
	auraScans[key] = scan
	if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
		scan.unreadable = true
		return scan
	end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
		if not ok then
			scan.unreadable = true
			break
		end
		if not aura then
			if i == 1 and (next(heldNames) or next(heldFamilies)) then
				local busy = (ns.API.InCombat and ns.API.InCombat()) or ns.API.InPvP()
				if not busy then
					local okE, exists = pcall(UnitExists, "target")
					busy = okE and exists and true or false
				end
				if busy then
					scan.unreadable = true
				end
			end
			break
		end
		local auraID, auraName, hidden = auraIdentity(aura)
		if hidden then
			scan.unreadable = true
		else
			if auraID then
				scan.ids[auraID] = aura
			end
			if auraName then
				scan.names[normName(auraName)] = aura
				local family = familyOf(auraName)
				if family then
					scan.families[family] = aura
				end
			end
		end
	end
	return scan
end

local function auraBySpellName(unit, name, filter)
	if type(name) ~= "string" or name == "" or not C_UnitAuras then
		return nil
	end
	if C_UnitAuras.GetAuraDataBySpellName then
		local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
		if ok and type(aura) == "table" then
			return aura
		end
	end
	if AuraUtil and AuraUtil.FindAuraByName then
		local ok, auraName, _, _, _, _, _, _, _, auraID = pcall(AuraUtil.FindAuraByName, name, unit, filter)
		if ok and (auraName or auraID) then
			return { name = auraName, spellId = auraID }
		end
	end
end

-- Shapeshift forms, stances and stealth come from the form API, not auras:
-- WoW Forever hides your buffs in combat, so an aura check would think a cat
-- is out of Cat Form (and suggest caster spells). Answers true/false for a
-- form spell, nil for anything else.
local FORM_KEYS = {
	Druid = { CatForm = "cat", BearForm = "bear", DireBear = "bear", Moonkin = "moonkin", TravelForm = "travel",
		AquaticForm = "aquatic", TreeofLife = "tree", Prowl = "stealth" },
	Priest = { Shadowform = "shadow" },
	Warrior = { BattleStance = "battle", DefensiveStance = "defensive", BerserkerStance = "berserker" },
	Rogue = { Stealth = "stealth" },
}
local FORM_IDS = { cat = { 1 }, bear = { 5, 8 }, moonkin = { 31 }, travel = { 3 }, aquatic = { 4 }, tree = { 2 },
	shadow = { 28 }, battle = { 17 }, defensive = { 18 }, berserker = { 19 } }
local formByName
local function formKind(spellID)
	if not formByName then
		formByName = {}
		for class, keys in pairs(FORM_KEYS) do
			local book = ns.Spell and ns.Spell[class]
			for key, kind in pairs(keys) do
				local id = book and book[key]
				local n = id and ns.API.SpellName and ns.API.SpellName(id)
				if type(n) == "string" and n ~= "" then
					formByName[normName(n)] = kind
				end
				if id then
					formByName[id] = kind
				end
			end
		end
	end
	if formByName[spellID] then
		return formByName[spellID]
	end
	local n = ns.API.SpellName and ns.API.SpellName(spellID)
	return type(n) == "string" and formByName[normName(n)] or nil
end
ns.API.FormKind = formKind
local function plain(v)
	if issecretvalue and issecretvalue(v) then
		return nil
	end
	return v
end
function ns.API.FormState(spellID)
	local kind = spellID and formKind(spellID)
	if not kind then
		return nil
	end
	if kind == "stealth" then
		if not IsStealthed then
			return nil
		end
		local ok, v = pcall(IsStealthed)
		v = ok and plain(v)
		if v == nil then
			return nil
		end
		return v and true or false
	end
	local fid
	if GetShapeshiftFormID then
		local ok, v = pcall(GetShapeshiftFormID)
		fid = ok and plain(v) or nil
	end
	local index
	if GetShapeshiftForm then
		local ok, v = pcall(GetShapeshiftForm)
		index = ok and tonumber(plain(v)) or nil
	end
	if index == 0 then
		return false
	end
	-- the active form's own spell, by name (works with any rank or custom ID)
	if index and index > 0 and GetShapeshiftFormInfo then
		local ok, _, active, _, sid = pcall(GetShapeshiftFormInfo, index)
		sid = ok and plain(sid)
		if sid then
			local k = formKind(sid)
			if k then
				return k == kind
			end
		end
	end
	if fid then
		for _, want in ipairs(FORM_IDS[kind] or {}) do
			if fid == want then
				return true
			end
		end
		return false
	end
	if index == nil and fid == nil then
		return nil
	end
	return nil
end

-- In a battleground or arena on WoW Forever? There the game can hand addons
-- an empty buff list even out of combat, so "no buffs" may mean "hidden".
function ns.API.InPvP()
	if ns.GAME ~= "forever" or not IsInInstance then
		return false
	end
	local ok, inside, kind = pcall(IsInInstance)
	if not ok or (issecretvalue and (issecretvalue(inside) or issecretvalue(kind))) then
		return false
	end
	return inside and (kind == "pvp" or kind == "arena") or false
end

function ns.API.HasAura(spellID, unit, filter)
	unit = unit or "player"
	filter = filter or "HELPFUL"
	if unit == "player" and filter == "HELPFUL" then
		local inForm = ns.API.FormState(spellID)
		if inForm ~= nil then
			return inForm, inForm and 9999 or 0
		end
	end
	if predict then
		local resolved = ns.API.Resolve(spellID) or spellID
		local name = ns.API.SpellName(resolved or spellID)
		local key = type(name) == "string" and name ~= "" and normName(name) or nil
		if filter == "HELPFUL" and unit == "player" then
			if (resolved and predict.usedBuffs[resolved]) or (spellID and predict.usedBuffs[spellID]) or (key and predict.usedBuffs[key]) then
				return false, 0
			end
		end
		if filter == "HARMFUL" and (unit == "target" or unit == "") then
			if (resolved and predict.debuffs[resolved]) or (spellID and predict.debuffs[spellID]) or (key and predict.debuffs[key]) then
				return true, 9999
			end
		end
		if filter == "HELPFUL" and unit == "player" then
			if (resolved and predict.buffs[resolved]) or (spellID and predict.buffs[spellID]) or (key and predict.buffs[key]) then
				return true, 9999
			end
		end
	end
	local found, remain, unreadable, familiesSeen = ns.API.FindAura(spellID, unit, filter)
	local selfBuff = unit == "player" and filter == "HELPFUL"
	local targetHarm = unit == "target" and filter == "HARMFUL"
	if targetHarm then
		local guid = targetGuid()
		if heldHarmfulGuid and guid and heldHarmfulGuid ~= guid then
			wipe(heldHarmful)
			wipe(heldStacks)
			heldHarmfulGuid = guid
		end
	end
	if found then
		if selfBuff then
			rememberAura(spellID, nil, remain, false)
		end
		if targetHarm then
			ns.API.NoteTargetDebuff(spellID, remain)
		end
		return true, remain
	end
	if selfBuff and unreadable and heldAura(spellID) then
		return true, 9999
	end
	if targetHarm and unreadable then
		local up, left = heldHarmfulAura(spellID)
		if up then
			return true, left or 9999
		end
	end
	if selfBuff and not unreadable then
		releaseAura(spellID, nil, familiesSeen)
	end
	return false, 0
end

function ns.API.FindAura(spellID, unit, filter)
	if not spellID then
		return false, 0, false, nil, 0
	end
	unit = unit or "player"
	filter = filter or "HELPFUL"
	local resolved = ns.API.Resolve(spellID)
	local wantName = ns.API.SpellName(resolved or spellID) or ns.API.SpellName(spellID)
	local wantKey = type(wantName) == "string" and normName(wantName) or nil
	local wantFamily = familyOf(wantName)

	if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID and unit == "player" then
		for _, id in ipairs({ resolved, spellID }) do
			if id then
				local ok, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
				if ok and type(aura) == "table" then
					return true, auraRemain(aura), false, nil, auraStacks(aura)
				end
			end
		end
	end

	if wantName then
		local named = auraBySpellName(unit, wantName, filter)
		if named then
			local _, _, hidden = auraIdentity(named)
			if not hidden then
				return true, auraRemain(named), false, nil, auraStacks(named)
			end
		end
	end

	local scan = scanUnitAuras(unit, filter)
	if wantKey and scan.names[wantKey] then
		local aura = scan.names[wantKey]
		return true, auraRemain(aura), false, scan.families, auraStacks(aura)
	end
	if resolved and scan.ids[resolved] then
		local aura = scan.ids[resolved]
		return true, auraRemain(aura), false, scan.families, auraStacks(aura)
	end
	if spellID and scan.ids[spellID] then
		local aura = scan.ids[spellID]
		return true, auraRemain(aura), false, scan.families, auraStacks(aura)
	end
	if wantFamily and scan.families[wantFamily] then
		local aura = scan.families[wantFamily]
		return true, auraRemain(aura), false, scan.families, auraStacks(aura)
	end
	return false, 0, scan.unreadable, scan.families, 0
end

function ns.API.HasWeaponBuff(entry)
	if not entry then
		return false, 0
	end
	local ids = { entry.id }
	if entry.ranks then
		for _, id in ipairs(entry.ranks) do
			ids[#ids + 1] = id
		end
	end
	for _, id in ipairs(ids) do
		local found, remain = ns.API.FindAura(id, "player", "HELPFUL")
		if found then
			return true, remain
		end
	end
	return false, 0
end

function ns.API.Hostile()
	if not UnitExists("target") then
		return false
	end
	local dead = UnitIsDead("target")
	if readable(dead) and dead then
		return false
	end
	local reaction = UnitReaction("player", "target")
	if not readable(reaction) then
		return true
	end
	return reaction <= 4
end

function ns.API.Health(unit)
	unit = unit or "player"
	local health = safe(UnitHealth(unit), nil)
	local max = safe(UnitHealthMax(unit), nil)
	if not health or not max or max <= 0 then
		return 100
	end
	return (health / max) * 100
end

-- Creature types -> canonical EN keys (Forever locale aliases).
-- All non-ASCII keys MUST be quoted; bare Unicode identifiers crash WoW Lua
-- and prevent the whole API.lua from loading (no rotation + error spam).
local CREATURE_CANON = {
	mechanical = "mechanical",
	["mécanique"] = "mechanical",
	mecanique = "mechanical",
	mechanisch = "mechanical",
	["mecánico"] = "mechanical",
	mecanico = "mechanical",
	machine = "mechanical",
	meccanic = "mechanical",
	["mecânico"] = "mechanical",
	["механизм"] = "mechanical",
	["기계"] = "mechanical",
	["机械"] = "mechanical",
	["機械"] = "mechanical",
	elemental = "elemental",
	["élémentaire"] = "elemental",
	elementaire = "elemental",
	elementar = "elemental",
	elementale = "elemental",
	["элементаль"] = "elemental",
	["정령"] = "elemental",
	["元素生物"] = "elemental",
	undead = "undead",
	["mort-vivant"] = "undead",
	untoter = "undead",
	no = "undead",
	["no-muerto"] = "undead",
	["non morto"] = "undead",
	morto = "undead",
	["нежить"] = "undead",
	["언데드"] = "undead",
	["亡灵"] = "undead",
	["不死族"] = "undead",
	demon = "demon",
	["dämon"] = "demon",
	demonio = "demon",
	["démon"] = "demon",
	demone = "demon",
	["demônio"] = "demon",
	["демон"] = "demon",
	["악마"] = "demon",
	["恶魔"] = "demon",
	["惡魔"] = "demon",
}

local function creatureCanon(ctype)
	if type(ctype) ~= "string" or ctype == "" then
		return nil
	end
	local key = strlower(ctype)
	return CREATURE_CANON[key] or key
end

-- In combat Forever hides the creature type (a secret value: comparing it is
-- an error). The type read before that (out of combat, or when you targeted
-- it) is kept until you change target.
local targetCanonKept
local keepFrame = CreateFrame("Frame")
keepFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
keepFrame:SetScript("OnEvent", function()
	targetCanonKept = nil
end)

-- creature type of any unit. Remembers it by GUID whenever the game lets us
-- read it (out of combat, or when the unit is first seen), so it is still known
-- once the fight hides it.
local canonByGuid, canonByGuidN = {}, 0
function ns.API.UnitCreatureCanon(unit)
	local okG, guid = pcall(UnitGUID, unit)
	if not okG or not readable(guid) or type(guid) ~= "string" then
		guid = nil
	end
	local ok, ctype = pcall(UnitCreatureType, unit)
	if ok and readable(ctype) and type(ctype) == "string" and ctype ~= "" then
		local canon = creatureCanon(ctype)
		if guid and not canonByGuid[guid] then
			if canonByGuidN > 600 then
				wipe(canonByGuid)
				canonByGuidN = 0
			end
			canonByGuid[guid] = canon
			canonByGuidN = canonByGuidN + 1
		end
		return canon
	end
	return guid and canonByGuid[guid] or nil
end

pcall(keepFrame.RegisterEvent, keepFrame, "NAME_PLATE_UNIT_ADDED")
pcall(keepFrame.RegisterEvent, keepFrame, "PLAYER_ENTERING_WORLD")
keepFrame:SetScript("OnEvent", function(_, event, unit)
	if event == "NAME_PLATE_UNIT_ADDED" then
		if unit then
			pcall(ns.API.UnitCreatureCanon, unit) -- read it while we still can
		end
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		wipe(canonByGuid)
		canonByGuidN = 0
		return
	end
	targetCanonKept = nil
end)

local function targetCreatureCanon()
	if not unitExists("target") then
		return nil
	end
	local ok, ctype = pcall(UnitCreatureType, "target")
	if not ok or not readable(ctype) or type(ctype) ~= "string" or ctype == "" then
		return targetCanonKept
	end
	targetCanonKept = creatureCanon(ctype)
	return targetCanonKept
end

local function creatureListHas(list, canon)
	if not canon then
		return false
	end
	if list == true then
		return canon == "mechanical" or canon == "elemental"
	end
	if type(list) == "string" then
		return canon == creatureCanon(list)
	end
	if type(list) == "table" then
		for _, name in ipairs(list) do
			if type(name) == "string" and canon == creatureCanon(name) then
				return true
			end
		end
	end
	return false
end

ns.API.CreatureListHas = creatureListHas

-- Do we know what the target is? (false: no target, or the game hides it)
function ns.API.TargetCreatureKnown()
	return targetCreatureCanon() ~= nil
end

function ns.API.CreatureBlocked(list)
	if list == nil or list == false then
		return false
	end
	return creatureListHas(list, targetCreatureCanon())
end

function ns.API.CreatureMatch(list)
	if list == nil or list == false then
		return true
	end
	local canon = targetCreatureCanon()
	if not canon then
		return false
	end
	return creatureListHas(list, canon)
end

function ns.API.IsRaidmob()
	if not unitExists("target") then
		return false
	end
	local okC, classification = pcall(UnitClassification, "target")
	if okC and readable(classification) and type(classification) == "string" then
		if classification == "worldboss" or classification == "rareelite" or classification == "elite" then
			return true
		end
	end
	local okT, tlvl = pcall(UnitLevel, "target")
	local okP, plvl = pcall(UnitLevel, "player")
	if okT and okP and readable(tlvl) and readable(plvl) and type(tlvl) == "number" and type(plvl) == "number" then
		if tlvl < 0 or tlvl > plvl + 2 then
			return true
		end
	end
	return false
end

-- Totems you dropped, by slot (WoW Forever may hide your totems in combat)
local castTotems = {}
local function totemInfo(spellID)
	local t = ns.FOREVER_TOTEMS
	if not t or not spellID then
		return nil
	end
	local name = ns.API.SpellName(spellID)
	return t[spellID] or (type(name) == "string" and t[name]) or nil
end
function ns.API.NoteTotemCast(spellID)
	if spellID == nil or (issecretvalue and issecretvalue(spellID)) then
		return
	end
	local info = totemInfo(spellID)
	if info then
		castTotems[info[1]] = { name = ns.API.SpellName(spellID), expires = GetTime() + info[2] }
	end
end
-- seconds left on the totem you dropped in a slot (or this totem's slot)
function ns.API.CastTotemRemain(slot, spellID)
	if spellID then
		local info = totemInfo(spellID)
		if not info then
			return 0
		end
		slot = info[1]
	end
	local t = slot and castTotems[slot]
	if not t then
		return 0
	end
	if spellID and t.name and ns.API.SpellName(spellID) ~= t.name then
		return 0
	end
	local left = t.expires - GetTime()
	if left <= 0 then
		castTotems[slot] = nil
		return 0
	end
	return left
end
-- a totem slot the game shows as empty (it died, or you recalled it)
function ns.API.ClearCastTotem(slot)
	castTotems[slot] = nil
end

function ns.API.TotemRemain(spellID)
	if not spellID then
		return 0
	end
	if not GetTotemInfo then
		return ns.API.CastTotemRemain(nil, spellID)
	end
	local wantName = ns.API.SpellName(ns.API.Resolve(spellID) or spellID) or ns.API.SpellName(spellID)
	if type(wantName) ~= "string" or wantName == "" then
		return 0
	end
	local wantKey = normName(wantName)
	local wantFamily = wantKey:gsub("%s+totem$", ""):gsub("^totem%s+", "")
	for i = 1, 4 do
		local ok, haveTotem, totemName, startTime, duration = pcall(GetTotemInfo, i)
		if ok and not (readable(haveTotem) and readable(totemName) and readable(startTime) and readable(duration)) then
			return ns.API.CastTotemRemain(nil, spellID)
		end
		if ok and haveTotem and type(totemName) == "string" and totemName ~= "" then
			local key = normName(totemName)
			local family = key:gsub("%s+totem$", ""):gsub("^totem%s+", "")
			if key == wantKey or family == wantFamily or key:find(wantFamily, 1, true) then
				startTime = tonumber(startTime) or 0
				duration = tonumber(duration) or 0
				local remain = startTime + duration - GetTime()
				if remain < 0 then
					remain = 0
				end
				return remain
			end
		end
	end
	return 0
end

function ns.API.TargetInMelee()
	if not unitExists("target") or not ns.API.Hostile() then
		return false
	end
	-- Distance band first: never treat a far target as melee (role auto + queue).
	local minY, maxY = ns.API.TargetRangeBand("target")
	if minY and minY > 8 then
		return false
	end
	if maxY and maxY <= 5 then
		return true
	end
	local token = ns.ClassToken and ns.ClassToken()
	local probe
	local S = ns.Spell
	if token == "HUNTER" and S and S.Hunter then
		probe = S.Hunter.RaptorStrike or S.Hunter.WingClip or S.Hunter.MongooseBite
	elseif token == "SHAMAN" and S and S.Shaman then
		probe = S.Shaman.Stormstrike or S.Shaman.LavaLash or S.Shaman.EarthShock
	elseif token == "WARRIOR" and S and S.Warrior then
		probe = S.Warrior.HeroicStrike or S.Warrior.Rend
	elseif token == "ROGUE" and S and S.Rogue then
		probe = S.Rogue.SinisterStrike
	elseif token == "DRUID" and S and S.Druid then
		probe = S.Druid.Claw or S.Druid.Mangle or S.Druid.Maul
	elseif token == "PALADIN" and S and S.Paladin then
		probe = S.Paladin.HolyStrike or S.Paladin.Judgement
	end
	if probe then
		local state = ns.API.RangeState(probe, { hostile = true })
		if state == "in" then
			return true
		end
		if state == "out" then
			return false
		end
	end
	if minY and minY <= 5 then
		return true
	end
	local close = interactInRange("target", 3)
	return close == true
end

function ns.API.CombatNotice()
	local token = ns.ClassToken and ns.ClassToken()
	if token ~= "HUNTER" and token ~= "WARLOCK" then
		return nil
	end
	if not ns.API.InCombat() then
		return nil
	end
	if not unitExists("pet") then
		return "NOTICE_CALL_PET"
	end
	if not ns.API.Hostile() then
		return nil
	end
	local okT, hasPetTarget = pcall(UnitExists, "pettarget")
	if okT and not hasPetTarget then
		return "NOTICE_PET_ASSIST"
	end
	local okC, petCombat = pcall(UnitAffectingCombat, "pet")
	if okC and petCombat == false then
		return "NOTICE_PET_ASSIST"
	end
	return nil
end

function ns.SyncAutoRole()
	if not ns.db or ns.db.roleAuto == false then
		return
	end
	local token = ns.ClassToken and ns.ClassToken()
	if token == "PALADIN" and ns.GAME == "forever" then
		-- A damage Paladin with Unsealed Wrath (Retribution talent) is a seal
		-- twister; with Holy Shock (Holy talent) a Shockadin. One talent tree
		-- can't reach both. Done once per profile, so picking Damage again sticks.
		local now = GetTime()
		if ns.db.role == "damage" and not ns.db.shockAuto and now >= (ns.API.shockCheckAt or 0) then
			ns.API.shockCheckAt = now + 5
			local P = ns.Spell and ns.Spell.Paladin
			local want
			if ns.API.Known(UNSEALED_WRATH) or (IsPlayerSpell and IsPlayerSpell(UNSEALED_WRATH)) then
				want = "twist"
			elseif P and P.HolyShock and ns.API.Known(P.HolyShock) then
				want = "shockadin"
			end
			if want then
				ns.db.shockAuto = true
				ns.db.role = want
				if ns.InvalidateAPLCache then
					ns.InvalidateAPLCache()
				end
				if ns.UI and ns.UI.RefreshRoles then
					ns.UI.RefreshRoles()
				end
				if ns.Print then
					ns.Print(ns.T(want == "twist" and "MSG_TWIST" or "MSG_SHOCKADIN"))
				end
			end
		end
		return
	end
	if token ~= "HUNTER" and token ~= "SHAMAN" then
		return
	end
	if not ns.API.Hostile() or not unitExists("target") then
		return
	end
	local melee = ns.API.TargetInMelee()
	local want
	if token == "HUNTER" then
		want = melee and "melee" or "range"
	else
		-- Shaman: only auto-switch between caster and melee, never heal.
		local role = ns.db.role
		if role == "heal" then
			return
		end
		want = melee and "melee" or "caster"
	end
	if ns.db.role == want then
		return
	end
	-- In-memory only while fighting: FlushProfile mid-combat feels like lag.
	ns.db.role = want
	if ns.InvalidateAPLCache then
		ns.InvalidateAPLCache()
	end
	if ns.UI and ns.UI.RefreshRoles then
		ns.UI.RefreshRoles()
	end
	if ns.InvalidateTick then
		ns.InvalidateTick()
	end
end

function ns.API.InCombat()
	local ok, combat = pcall(UnitAffectingCombat, "player")
	if ok and readable(combat) then
		return combat and true or false
	end
	return ok and combat and true or false
end

local EAT_AURA = {
	food = true,
	drink = true,
	nourriture = true,
	boisson = true,
	essen = true,
	trinken = true,
	comida = true,
	bebida = true,
}

function ns.API.IsEating()
	if not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
		return false
	end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
		if not ok or not aura then
			break
		end
		local name = safe(aura.name, nil)
		if name then
			if EAT_AURA[strlower(name)] then
				return true
			end
		end
	end
	return false
end

function ns.API.ShouldHideIdle()
	if not ns.db or ns.db.hideIdle ~= true then
		return false
	end
	local function yes(fn, ...)
		if type(fn) ~= "function" then
			return false
		end
		local ok, value = pcall(fn, ...)
		return ok and value == true
	end
	if yes(UnitIsDeadOrGhost, "player") or yes(UnitOnTaxi, "player") or yes(IsMounted) then
		return true
	end
	if ns.API.IsEating() == true then
		return true
	end
	if not ns.API.InCombat() and yes(IsResting) then
		return true
	end
	return false
end

function ns.API.UnitFriendly(unit)
	return unitFriendly(unit)
end

function ns.API.CastRemain()
	local function remain(fn)
		if not fn then
			return 0
		end
		local ok, name, _, _, _, endTime = pcall(fn, "player")
		if not ok or name == nil then
			return 0
		end
		if issecretvalue and issecretvalue(name) then
			return 0
		end
		endTime = tonumber(safe(endTime, nil))
		if not endTime then
			return 0
		end
		if endTime > 100000 then
			endTime = endTime / 1000
		end
		local left = endTime - GetTime()
		if left < 0 then
			return 0
		end
		return left
	end
	local cast = remain(UnitCastingInfo)
	if cast > 0 then
		return cast
	end
	return remain(UnitChannelInfo)
end

function ns.API.CastingSpell(spellID)
	local name = ns.API.SpellName(spellID)
	if type(name) ~= "string" or name == "" then
		return false
	end
	local function same(fn)
		if not fn then
			return false
		end
		local ok, castName = pcall(fn, "player")
		if not ok or type(castName) ~= "string" or castName == "" then
			return false
		end
		if issecretvalue and issecretvalue(castName) then
			return false
		end
		return castName == name
	end
	return same(UnitCastingInfo) or same(UnitChannelInfo)
end

function ns.API.TargetCasting()
	if not UnitExists("target") then
		return false
	end
	local function peek(fn)
		if not fn then
			return false, nil
		end
		local ok, name, _, _, _, _, extraA, extraB = pcall(fn, "target")
		if not ok or name == nil then
			return false, nil
		end
		local notKick = extraB
		if fn == UnitChannelInfo then
			notKick = extraA
		end
		if readable(notKick) and notKick then
			return false, true
		end
		return true, false
	end
	local casting = peek(UnitCastingInfo)
	if casting then
		return true
	end
	casting = peek(UnitChannelInfo)
	if casting then
		return true
	end
	return ns.API.castTarget == true
end

function ns.API.TargetCastProgress()
	if not UnitExists or not UnitExists("target") then
		return nil
	end
	local function millis(value)
		if not readable(value) then
			return nil
		end
		local ok, n = pcall(function()
			local v = tonumber(value)
			if type(v) ~= "number" then
				return nil
			end
			return v + 0
		end)
		if ok and type(n) == "number" then
			return n
		end
		return nil
	end
	local function slice(fn, channel)
		if type(fn) ~= "function" then
			return nil
		end
		local pack = { pcall(fn, "target") }
		if not pack[1] or not readable(pack[2]) then
			return nil
		end
		local notKick = channel and pack[8] or pack[9]
		if readable(notKick) and notKick then
			return nil
		end
		local startMS = millis(pack[5])
		local endMS = millis(pack[6])
		if not startMS or not endMS or endMS <= startMS then
			return nil
		end
		local span = endMS - startMS
		local progress = ((GetTime() * 1000) - startMS) / span
		if progress < 0 then
			progress = 0
		end
		if progress > 1 then
			progress = 1
		end
		return progress
	end
	local cast = slice(UnitCastingInfo, false)
	if cast then
		return cast
	end
	return slice(UnitChannelInfo, true)
end

function ns.API.Purgable(stealableOnly)
	if not UnitExists("target") or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
		return false
	end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "target", i, "HELPFUL")
		if not ok or not aura then
			break
		end
		if stealableOnly then
			if readable(aura.isStealable) and aura.isStealable then
				return true
			end
		else
			if readable(aura.isStealable) and aura.isStealable then
				return true
			end
			local dispel = safe(aura.dispelName, nil)
			if dispel == "Magic" then
				return true
			end
		end
	end
	return false
end

function ns.API.HasDebuffType(types, unit)
	if not types or not C_UnitAuras or not C_UnitAuras.GetAuraDataByIndex then
		return false
	end
	if unit and unit ~= "player" and not unitFriendly(unit) then
		return false
	end
	unit = unit or "player"
	local want = {}
	for _, name in ipairs(types) do
		want[name] = true
	end
	for i = 1, 40 do
		local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
		if not ok or not aura then
			break
		end
		local dispel = safe(aura.dispelName, nil)
		if dispel and want[dispel] then
			return true
		end
	end
	return false
end

local function asNumber(value)
	if readable(value) and type(value) == "number" then
		return value
	end
	local ok, n = pcall(tonumber, value)
	if ok and type(n) == "number" then
		return n
	end
	return nil
end

local function pickField(t, key, index)
	if type(t) ~= "table" then
		return nil
	end
	if t[key] ~= nil then
		return t[key]
	end
	return t[index]
end

local function interpretEnchant(has, remainRaw, enchRaw)
	if type(has) == "table" then
		local t = has
		has = pickField(t, "hasMainHandEnchant", 1)
		remainRaw = pickField(t, "mainHandExpiration", 2)
		enchRaw = pickField(t, "mainHandEnchantID", 4)
	end
	local remain = asNumber(remainRaw)
	local enchId = asNumber(enchRaw)
	if remain then
		if remain > 10000 then
			remain = remain / 1000
		end
	else
		remain = 0
	end
	if enchId and enchId > 0 then
		return true, remain > 0 and remain or 9999, enchId
	end
	if type(has) == "table" then
		return nil, 0, nil
	end
	if readable(has) then
		if has then
			return true, remain > 0 and remain or 9999, nil
		end
		return false, 0, 0
	end
	return nil, 0, nil
end

local function readWeaponEnchant(offhand)
	local packs = {}
	local function push(ok, a, b, c, d, e, f, g, h)
		if ok then
			packs[#packs + 1] = { a, b, c, d, e, f, g, h }
		end
	end
	if GetWeaponEnchantInfo then
		push(pcall(GetWeaponEnchantInfo))
	end
	if C_Item and C_Item.GetWeaponEnchantInfo then
		push(pcall(C_Item.GetWeaponEnchantInfo))
	end
	local bestHas, bestRemain, bestId
	local sawFalse = false
	local sawUnknown = false
	for _, src in ipairs(packs) do
		local has, remain, enchId
		if type(src[1]) == "table" then
			local t = src[1]
			if offhand then
				has, remain, enchId = interpretEnchant(pickField(t, "hasOffHandEnchant", 5), pickField(t, "offHandExpiration", 6), pickField(t, "offHandEnchantID", 8))
			else
				has, remain, enchId = interpretEnchant(t)
			end
		elseif offhand then
			has, remain, enchId = interpretEnchant(src[5], src[6], src[8])
		else
			has, remain, enchId = interpretEnchant(src[1], src[2], src[4])
		end
		if has == true then
			return true, remain, enchId
		end
		if has == false then
			sawFalse = true
		else
			sawUnknown = true
			if bestHas == nil then
				bestHas, bestRemain, bestId = has, remain, enchId
			end
		end
	end
	if sawUnknown then
		return bestHas, bestRemain or 0, bestId
	end
	if sawFalse then
		return false, 0, 0
	end
	return bestHas, bestRemain or 0, bestId
end

function ns.API.WeaponEnchant(offhand)
	return readWeaponEnchant(offhand and true or false)
end

local tooltipCacheAt = 0
local tooltipCacheTexts

local function collectWeaponTooltipTexts()
	local now = GetTime()
	if tooltipCacheTexts and (now - tooltipCacheAt) < 1 then
		return tooltipCacheTexts
	end
	local texts = {}
	local function readSlot(slot)
		if not C_TooltipInfo or not C_TooltipInfo.GetInventoryItem then
			return
		end
		local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
		if ok and type(data) == "table" and data.lines then
			for _, line in ipairs(data.lines) do
				local text = safe(line.leftText, nil)
				if text then
					texts[#texts + 1] = strlower(text)
				end
			end
		end
	end
	readSlot(16)
	readSlot(17)
	tooltipCacheAt = now
	tooltipCacheTexts = texts
	return texts
end

function ns.API.ClearWeaponTooltipCache()
	tooltipCacheAt = 0
	tooltipCacheTexts = nil
end

function ns.API.WeaponTooltipHas(tokens)
	if not tokens or #tokens == 0 then
		return false
	end
	local texts = collectWeaponTooltipTexts()
	if #texts == 0 then
		return false
	end
	for _, text in ipairs(texts) do
		for _, token in ipairs(tokens) do
			if type(token) == "string" and token ~= "" and text:find(token, 1, true) then
				return true
			end
		end
	end
	return false
end

function ns.API.Form(spellID)
	return ns.API.HasAura(spellID, "player", "HELPFUL")
end

function ns.API.Combo()
	if predict and predict.combo ~= nil then
		return predict.combo
	end
	return rawCombo()
end

function ns.API.Power(kind)
	local map = { Mana = 0, Rage = 1, Focus = 2, Energy = 3 }
	local token = map[kind] or 0
	local current = safe(UnitPower("player", token), 0) or 0
	local max = safe(UnitPowerMax("player", token), 1) or 1
	return current, max
end

function ns.API.Add(queue, spellID, opt)
	spellID = ns.API.Resolve(spellID) or spellID
	if not spellID or #queue >= 3 then
		return
	end
	for i = 1, #queue do
		if queue[i] == spellID then
			return
		end
	end
	if ns.API.StepOk(spellID, opt) then
		queue[#queue + 1] = spellID
	end
end
