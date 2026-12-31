local addonName, ns = ...
local API = ns.API

RCRotationsDB = RCRotationsDB or {}

local function copyValue(value, seen)
	if type(value) ~= "table" then
		return value
	end
	seen = seen or {}
	if seen[value] then
		return seen[value]
	end
	local out = {}
	seen[value] = out
	for k, v in pairs(value) do
		out[copyValue(k, seen)] = copyValue(v, seen)
	end
	return out
end

local function useCharacterDB()
	RCRotationsDB = RCRotationsDB or {}
	RCRotationsCharDB = RCRotationsCharDB or {}
	if RCRotationsCharDB.charReady ~= 1 then
		local snap = copyValue(RCRotationsDB)
		-- a new character takes your settings, but not another character's
		-- rotation choices or role: it starts on Auto, which follows its level
		-- and talents until you pick a rotation for it (/rcr apl)
		snap.simPick, snap.role, snap.simBlock, snap.simPrompted, snap.sixtyShown = nil, nil, nil, nil, nil
		for k, v in pairs(snap) do
			if RCRotationsCharDB[k] == nil then
				RCRotationsCharDB[k] = v
			end
		end
		RCRotationsCharDB.charReady = 1
	end
	ns.db = RCRotationsCharDB
end

useCharacterDB()

-- Shared HUD layout: once you place and lock the HUD, every character gets
-- the same spot and stays locked (see savePoint / SetLocked in UI.lua).
local function applySharedLayout()
	local layout = type(RCRotationsDB) == "table" and RCRotationsDB.layout
	if type(layout) ~= "table" then
		-- first run with this version: share what this character has
		if type(RCRotationsDB) == "table" and (ns.db.locked ~= nil or ns.db.pos) then
			RCRotationsDB.layout = { locked = ns.db.locked == true, pos = ns.db.pos and copyValue(ns.db.pos) or nil }
		end
		return
	end
	if layout.locked ~= nil then
		ns.db.locked = layout.locked == true
	end
	if type(layout.pos) == "table" then
		ns.db.pos = copyValue(layout.pos)
	end
end

local function defaults()
	useCharacterDB()
	applySharedLayout()
	if ns.db.locale == nil or ns.db.locale == "" then
		ns.db.locale = "auto"
	end
	if ns.ApplyLocale then
		ns.ApplyLocale()
	end
	if ns.db.uiVersion ~= 6 then
		ns.db.uiVersion = 6
		if ns.db.pos then
			ns.db.pos.toolbar = nil
			ns.db.pos.defense = nil
		end
	end
	if ns.db.listVersion ~= 4 then
		ns.db.listVersion = 4
		ns.db.apl = nil
		ns.db.aplDrop = nil
		ns.db.def = nil
		ns.db.defDrop = nil
		if ns.db.profiles then
			for _, p in pairs(ns.db.profiles) do
				p.apl = nil
				p.aplDrop = nil
				p.def = nil
				p.defDrop = nil
			end
		end
	end
	if ns.db.glow == nil then
		ns.db.glow = true
	end
	if ns.db.showRotation == nil then
		ns.db.showRotation = true
	end
	-- Side windows (defense, interrupt, purge, cleanse, weapon buff) start OFF.
	-- One-time switch-off for characters that already had them on from an
	-- earlier build; after that, whatever the player sets is kept.
	if ns.db.windowsOffV1 ~= true then
		ns.db.showDefense = false
		ns.db.showInterrupt = false
		ns.db.showPurge = false
		ns.db.showCleanse = false
		ns.db.showWeapon = false
		ns.db.windowsOffV1 = true
	end
	if ns.db.showRange == nil then
		ns.db.showRange = true
	end
	if ns.db.showModes == nil then
		ns.db.showModes = true
	end
	if ns.db.idleSeen ~= 1 then
		ns.db.idleSeen = 1
		ns.db.hideIdle = false
	elseif ns.db.hideIdle == nil then
		ns.db.hideIdle = false
	end
	if ns.db.barOnly == nil then
		ns.db.barOnly = true
	end
	if ns.db.autoProfile == nil then
		ns.db.autoProfile = true
	end
	if ns.db.cleanseGroup == nil then
		ns.db.cleanseGroup = true
	end
	if ns.db.showPhysics == nil then
		ns.db.showPhysics = true
	end
	if ns.db.roleAuto == nil then
		ns.db.roleAuto = true
	end
	if ns.db.soundVolume == nil then
		ns.db.soundVolume = 60
	end
	ns.db.soundVolume = tonumber(ns.db.soundVolume) or 60
	if ns.db.soundVolume < 0 then
		ns.db.soundVolume = 0
	end
	if ns.db.soundVolume > 100 then
		ns.db.soundVolume = 100
	end
	ns.db.colors = ns.db.colors or {}
	if ns.db.uiScale == nil then
		ns.db.uiScale = 1
	end
	ns.db.uiScale = ns.UIScale and ns.UIScale() or ns.db.uiScale
	if not ns.db.role then
		ns.db.role = "damage"
	end
	ns.db.role = ns.NormalizeRole(ns.db.role)
	if ns.db.autoEnemies == nil then
		ns.db.autoEnemies = 3
	end
	if ns.db.lastManualMode ~= "aoe" and ns.db.lastManualMode ~= "burst" then
		if ns.db.lastManualMode ~= "single" then
			ns.db.lastManualMode = "single"
		end
	end
	if ns.db.combatMode ~= "auto" and ns.db.combatMode ~= "single" and ns.db.combatMode ~= "aoe" and ns.db.combatMode ~= "burst" then
		ns.db.combatMode = "auto"
	end
	if not ns.db.profiles then
		ns.db.profiles = {
			pve = {
				apl = ns.db.apl,
				aplDrop = ns.db.aplDrop,
				def = ns.db.def,
				defDrop = ns.db.defDrop,
				role = ns.db.role,
				combatMode = ns.db.combatMode,
				lastManualMode = ns.db.lastManualMode,
				autoEnemies = ns.db.autoEnemies,
				weaponBuff = ns.db.weaponBuff,
			},
			pvp = {},
			custom = {},
			base = {},
		}
		ns.db.profile = "pve"
	end
	for _, key in ipairs(ns.PROFILE_ORDER) do
		ns.db.profiles[key] = ns.db.profiles[key] or {}
	end
	if not ns.ValidProfile(ns.db.profile) then
		ns.db.profile = "pve"
	end
	ns.BindProfile()
end

ns.PROFILE_ORDER = { "base", "pve", "pvp", "custom" }

function ns.ValidProfile(key)
	return key == "base" or key == "pve" or key == "pvp" or key == "custom"
end

function ns.ProfileKey()
	local key = ns.db and ns.db.profile
	if ns.ValidProfile(key) then
		return key
	end
	return "pve"
end

function ns.FlushProfile()
	if not ns.db then
		return
	end
	ns.db.profiles = ns.db.profiles or {}
	local key = ns.ProfileKey()
	local p = ns.db.profiles[key] or {}
	ns.db.profiles[key] = p
	p.apl = ns.db.apl
	p.aplDrop = ns.db.aplDrop
	p.def = ns.db.def
	p.defDrop = ns.db.defDrop
	p.role = ns.db.role
	p.combatMode = ns.db.combatMode
	p.lastManualMode = ns.db.lastManualMode
	p.autoEnemies = ns.db.autoEnemies
	p.weaponBuff = ns.db.weaponBuff
end

function ns.BindProfile()
	ns.db.profiles = ns.db.profiles or {}
	local key = ns.ProfileKey()
	ns.db.profile = key
	ns.db.profiles[key] = ns.db.profiles[key] or {}
	local p = ns.db.profiles[key]
	ns.db.apl = p.apl
	ns.db.aplDrop = p.aplDrop
	ns.db.def = p.def
	ns.db.defDrop = p.defDrop
	ns.db.role = ns.NormalizeRole(p.role)
	local mode = p.combatMode or "auto"
	if mode ~= "auto" and mode ~= "single" and mode ~= "aoe" and mode ~= "burst" then
		mode = "auto"
	end
	ns.db.combatMode = mode
	ns.db.lastManualMode = p.lastManualMode or "single"
	ns.db.autoEnemies = tonumber(p.autoEnemies) or 3
	ns.db.weaponBuff = p.weaponBuff
end

function ns.SetProfile(key)
	if not ns.ValidProfile(key) then
		return
	end
	if ns.ProfileKey() == key and ns.db.profiles and ns.db.profiles[key] then
		ns.BindProfile()
		return
	end
	ns.FlushProfile()
	ns.db.profile = key
	ns.BindProfile()
	if ns.InvalidateAPLCache then
		ns.InvalidateAPLCache()
	end
	if ns.UI and ns.UI.RefreshRoles then
		ns.UI.RefreshRoles()
	end
	if ns.UI and ns.UI.RefreshModes then
		ns.UI.RefreshModes()
	end
	if ns.RefreshOptions then
		ns.RefreshOptions()
	end
	if ns.Tick then
		ns.Tick()
	end
end

function ns.CycleProfile()
	local current = ns.ProfileKey()
	local nextKey = ns.PROFILE_ORDER[1]
	for i, key in ipairs(ns.PROFILE_ORDER) do
		if key == current then
			nextKey = ns.PROFILE_ORDER[i + 1] or ns.PROFILE_ORDER[1]
			break
		end
	end
	ns.SetProfile(nextKey)
end

function ns.ResetCurrentProfile()
	ns.db.apl = nil
	ns.db.aplDrop = nil
	ns.db.def = nil
	ns.db.defDrop = nil
	ns.db.weaponBuff = nil
	ns.db.autoEnemies = 3
	ns.db.lastManualMode = "single"
	ns.db.combatMode = "auto"
	ns.db.role = ns.NormalizeRole(nil)
	ns.FlushProfile()
	ns.BindProfile()
	if ns.InvalidateAPLCache then
		ns.InvalidateAPLCache()
	end
	if ns.UI and ns.UI.RefreshRoles then
		ns.UI.RefreshRoles()
	end
	if ns.UI and ns.UI.RefreshModes then
		ns.UI.RefreshModes()
	end
	if ns.RefreshOptions then
		ns.RefreshOptions()
	end
	if ns.Tick then
		ns.Tick()
	end
	ns.Print(ns.T("OPT_RESET_ALL_DONE"))
end

function ns.ResetAll()
	ns.ResetCurrentProfile()
end

function ns.ConfirmResetAll()
	if type(StaticPopupDialogs) ~= "table" or type(StaticPopup_Show) ~= "function" then
		ns.ResetAll()
		return
	end
	StaticPopupDialogs.RCROTATIONS_RESET_ALL = {
		text = ns.T("OPT_RESET_ALL_CONFIRM"),
		button1 = YES or OKAY or "OK",
		button2 = NO or CANCEL or "No",
		OnAccept = function()
			ns.ResetAll()
		end,
		timeout = 0,
		whileDead = true,
		hideOnEscape = true,
		preferredIndex = 3,
	}
	StaticPopup_Show("RCROTATIONS_RESET_ALL")
end

function ns.NormalizeRole(role)
	local token = ns.ClassToken()
	if ns.RoleAllowed(role) then
		return role
	end
	if token == "SHAMAN" and role == "damage" then
		return "caster"
	end
	if token == "HUNTER" and role == "damage" then
		return "range"
	end
	if token == "DRUID" and role == "damage" then
		return "hybrid"
	end
	local roles = token and ns.CLASS_ROLES[token] or { "damage" }
	return roles[1]
end

function ns.ClassToken()
	local ok, localized, classFile, classId = pcall(UnitClass, "player")
	if ok and type(classFile) == "string" then
		local upOk, upper = pcall(string.upper, classFile)
		if upOk then
			return upper, classId, localized
		end
	end
	if UnitClassBase then
		local okBase, base = pcall(UnitClassBase, "player")
		if okBase and type(base) == "string" then
			return base:upper(), classId, localized
		end
	end
	return nil, classId, localized
end

function ns.RoleAllowed(role)
	local token = ns.ClassToken()
	local roles = token and ns.CLASS_ROLES[token] or { "damage" }
	for _, allowed in ipairs(roles) do
		if allowed == role then
			return true
		end
	end
	return false
end

function ns.SetRole(role)
	role = ns.NormalizeRole(role)
	if not ns.RoleAllowed(role) then
		return
	end
	ns.db.role = role
	if ns.FlushProfile then
		ns.FlushProfile()
	end
	if ns.UI and ns.UI.RefreshRoles then
		ns.UI.RefreshRoles()
	end
	ns.Tick()
end

function ns.SetCombatMode(mode)
	if mode ~= "auto" and mode ~= "aoe" and mode ~= "burst" then
		mode = "single"
	end
	if mode ~= "auto" then
		ns.db.lastManualMode = mode
	end
	ns.db.combatMode = mode
	if ns.FlushProfile then
		ns.FlushProfile()
	end
	if ns.InvalidateAPLCache then
		ns.InvalidateAPLCache()
	end
	if ns.UI and ns.UI.RefreshModes then
		ns.UI.RefreshModes()
	end
	if ns.UI.options and ns.RefreshOptions then
		ns.RefreshOptions()
	end
	ns.Tick()
end

function ns.ToggleAuto()
	if (ns.db.combatMode or "auto") == "auto" then
		ns.SetCombatMode(ns.db.lastManualMode or "single")
		return
	end
	ns.SetCombatMode("auto")
end

function ns.CycleCombatMode()
	local order = { "single", "aoe", "burst" }
	local current = ns.db.combatMode
	if current == "auto" then
		current = ns.db.lastManualMode or "single"
	end
	local nextMode = order[1]
	for i, mode in ipairs(order) do
		if mode == current then
			nextMode = order[i + 1] or order[1]
			break
		end
	end
	ns.SetCombatMode(nextMode)
end

function ns.CycleRole()
	local token = ns.ClassToken()
	local order = token and ns.CLASS_ROLES[token] or { "damage" }
	local current = ns.db.role or "damage"
	local nextRole = order[1]
	for i, role in ipairs(order) do
		if role == current then
			nextRole = order[i + 1] or order[1]
			break
		end
	end
	-- Manual role pick disables auto melee/range switching until re-enabled in Extra.
	if ns.db.roleAuto ~= false then
		ns.db.roleAuto = false
		if ns.Print and ns.T then
			ns.Print(ns.T("MSG_ROLE_AUTO_OFF"))
		end
	end
	ns.SetRole(nextRole)
end

local lastTickSig
local lastRangeAt = 0

local lastBuffSig

local function flagBit(value)
	return value ~= false and "1" or "0"
end

function ns.InvalidateTick()
	lastTickSig = nil
	lastBuffSig = nil
end

function ns.ApplyFeatureFlags()
	if ns.UI and ns.UI.SetLocked then
		ns.UI.SetLocked(ns.db.locked == true)
	end
	if ns.Plates and ns.Plates.Apply then
		ns.Plates.Apply()
	end
	lastBuffSig = nil
	local idle = ns.API.ShouldHideIdle and ns.API.ShouldHideIdle()
	if ns.UI then
		if ns.UI.root then
			ns.UI.root:SetShown(ns.db.showRotation ~= false and not idle)
		end
		if ns.UI.defense then
			ns.UI.defense:SetShown(ns.db.showDefense ~= false and not idle)
		end
		if ns.UI.interrupt then
			ns.UI.interrupt:SetShown(ns.db.showInterrupt ~= false and not idle)
		end
		if ns.UI.purge then
			ns.UI.purge:SetShown(ns.db.showPurge ~= false and not idle)
		end
		if ns.UI.cleanse then
			ns.UI.cleanse:SetShown(ns.db.showCleanse ~= false and not idle)
		end
		if ns.UI.weapon then
			ns.UI.weapon:SetShown(ns.db.showWeapon ~= false and not idle)
		end
		if ns.UI.RefreshModes then
			ns.UI.RefreshModes()
		end
	end
	if ns.db.glow == false or ns.db.showRotation == false then
		if ns.GlowClear then
			ns.GlowClear()
		end
	end
	if ns.db.glow == false or ns.db.showDefense == false then
		if ns.GlowClearDef then
			ns.GlowClearDef()
		end
	end
	if ns.db.showInterrupt == false and ns.GlowClearKick then
		ns.GlowClearKick()
	end
	if ns.db.showPurge == false and ns.GlowClearPurge then
		ns.GlowClearPurge()
	end
	if ns.db.showCleanse == false and ns.GlowClearCleanse then
		ns.GlowClearCleanse()
	end
	if ns.db.showWeapon == false and ns.GlowClearWeapon then
		ns.GlowClearWeapon()
	end
	if ns.db.showRange == false and ns.RangeClear then
		ns.RangeClear()
	end
	lastTickSig = nil
	if ns.Tick then
		ns.Tick()
	end
	if ns.db.showRange ~= false and ns.RangeUpdate then
		ns.RangeUpdate()
	end
	if ns.UI and ns.UI.FitFrame then
		ns.UI.FitFrame()
	end
end

local lastAlertKick, lastAlertCleanse, lastAlertWeapon

local function playAlert(kind)
	local vol = tonumber(ns.db and ns.db.soundVolume) or 0
	if vol <= 0 then
		return
	end
	local kit
	if vol < 34 then
		kit = (SOUNDKIT and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON) or 856
	elseif vol < 67 then
		kit = (SOUNDKIT and SOUNDKIT.MAP_PING) or 5274
	else
		kit = (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960
	end
	pcall(PlaySound, kit, "Master", true)
end

function ns.ApplyAutoProfile()
	if not ns.db or ns.db.autoProfile == false or not ns.SetProfile then
		return
	end
	local itype
	if GetInstanceInfo then
		local ok, _, instanceType = pcall(GetInstanceInfo)
		if ok then
			itype = instanceType
		end
	end
	local want
	if itype == "pvp" or itype == "arena" then
		want = "pvp"
	elseif itype == "party" or itype == "raid" then
		want = "pve"
	end
	if want then
		if ns.ProfileKey() ~= want then
			if not ns.db.autoProfileFrom then
				ns.db.autoProfileFrom = ns.ProfileKey()
			end
			ns.SetProfile(want)
		end
		return
	end
	local from = ns.db.autoProfileFrom
	if from and ns.ValidProfile(from) and ns.ProfileKey() ~= from then
		ns.db.autoProfileFrom = nil
		ns.SetProfile(from)
		return
	end
	ns.db.autoProfileFrom = nil
end

local function tickBody()
	if not ns.UI or not ns.UI.root then
		return
	end
	if ns.SyncAutoRole then
		ns.SyncAutoRole()
	end
	local idle = ns.API.ShouldHideIdle and ns.API.ShouldHideIdle()
	local queue = (ns.db.showRotation ~= false and not idle) and ns.BuildQueue() or {}
	ns.lastQueue = queue -- the seal twist tracker reads what the rotation shows
	local defense = (ns.db.showDefense ~= false and not idle) and ns.BuildDefense() or nil
	local interrupt = (ns.db.showInterrupt ~= false and not idle) and ns.BuildInterrupt() or nil
	local purge = (ns.db.showPurge ~= false and not idle) and ns.BuildPurge() or nil
	local cleanse = (ns.db.showCleanse ~= false and not idle) and ns.BuildCleanse() or nil
	local weapon, weaponNeed
	if ns.db.showWeapon ~= false and not idle then
		weapon, _, weaponNeed = ns.BuildWeapon()
	end
	-- No action-button flashing while mounted (the HUD still shows).
	local okM, mounted = pcall(IsMounted or function() end)
	mounted = okM and mounted and true or false
	local noticeKey = (not idle and ns.API.CombatNotice and ns.API.CombatNotice()) or nil
	local notice = noticeKey and ns.T(noticeKey) or nil
	if idle then
		lastAlertKick, lastAlertCleanse, lastAlertWeapon = nil, nil, nil
	else
		if interrupt and interrupt ~= lastAlertKick then
			playAlert("kick")
		end
		lastAlertKick = interrupt
		if cleanse and cleanse ~= lastAlertCleanse then
			playAlert("cleanse")
		end
		lastAlertCleanse = cleanse
		if weaponNeed and weapon and weapon ~= lastAlertWeapon then
			playAlert("weapon")
		end
		if not weaponNeed then
			lastAlertWeapon = nil
		else
			lastAlertWeapon = weapon
		end
	end
	local buffs = ns.Buffs and ns.Buffs.Missing and ns.Buffs.Missing() or {}
	-- tracking you have turned off flashes on your bars like a missing buff
	-- (its reminder icon sits left of the main icon, not with the buffs)
	local track = ns.Tracking and ns.Tracking.FlashIds and ns.Tracking.FlashIds() or {}
	local buffSig = table.concat(buffs, ",") .. "|" .. table.concat(track, ",")
	if buffSig ~= lastBuffSig then
		lastBuffSig = buffSig
		if ns.UI.UpdateBuffs then
			ns.UI.UpdateBuffs(buffs)
		end
		if ns.GlowBuffs then
			ns.GlowBuffs(buffs)
		end
		if ns.GlowTrack then
			ns.GlowTrack(track)
		end
	end
	local soon = queue.soon and queue[1] and queue.soon[queue[1]]
	local sig = (queue[1] or 0) .. ":" .. (queue[2] or 0) .. ":" .. (queue[3] or 0) .. (soon and "s" or "") .. (queue.cancel and queue[1] and queue.cancel[queue[1]] and "c" or "") .. ":" .. (defense or 0) .. ":" .. (interrupt or 0) .. ":" .. (purge or 0) .. ":" .. (cleanse or 0) .. ":" .. (weapon or 0) .. ":" .. (weaponNeed and 1 or 0) .. ":" .. (noticeKey or "") .. ":" .. flagBit(ns.db.showRotation) .. flagBit(ns.db.showDefense) .. flagBit(ns.db.showInterrupt) .. flagBit(ns.db.showPurge) .. flagBit(ns.db.showCleanse) .. flagBit(ns.db.showWeapon) .. flagBit(ns.db.glow) .. flagBit(ns.db.spellFlash) .. flagBit(ns.db.showModes) .. flagBit(ns.db.showRange) .. (ns.db.locked == true and "1" or "0") .. flagBit(not idle) .. (mounted and "m" or "")
	if sig ~= lastTickSig then
		lastTickSig = sig
		ns.UI.Update(queue, defense, interrupt, purge, cleanse, weapon, weaponNeed, notice)
		if ns.GlowSpell then
			ns.GlowSpell((ns.db.showRotation ~= false and not soon and not mounted) and queue[1] or nil)
		end
		if ns.GlowSecond then
			-- the second color shows what's next: the 2nd spell, or, while the
			-- main spell is still on cooldown (e.g. Judgement), that spell itself,
			-- so a bar button is always lit for what to press next
			-- (the 2nd spell flashes even while it's still on cooldown)
			local second = queue[2]
			local pick
			if soon and queue[1] and ns.db.showRotation ~= false then
				pick = queue[1]
			elseif second and second ~= queue[1] then
				pick = second
			end
			ns.GlowSecond((not mounted) and pick or nil)
		end
		if ns.GlowDef then
			ns.GlowDef(not mounted and defense or nil)
		end
		if ns.GlowInterrupt then
			ns.GlowInterrupt(not mounted and interrupt or nil)
		end
		if ns.GlowPurge then
			ns.GlowPurge(not mounted and purge or nil)
		end
		if ns.GlowCleanse then
			ns.GlowCleanse(not mounted and cleanse or nil)
		end
		if ns.GlowWeapon then
			ns.GlowWeapon(not mounted and weaponNeed and weapon or nil)
		end
	end
	local now = GetTime()
	if ns.db.showRange ~= false then
		if now - lastRangeAt >= 0.4 and ns.RangeUpdate then
			lastRangeAt = now
			ns.RangeUpdate()
		end
	elseif ns.RangeClear then
		ns.RangeClear()
	end
end

-- Error-capturing wrapper: a throw inside tickBody used to abort before
-- ns.UI.Update ran, leaving the HUD stale until combat events reset state.
-- Errors still reach BugSack (throttled) and are kept for /rcr debug.
ns.tickErrors = 0
local lastErrForward = 0
local function tickErrHandler(e)
	ns.tickErrors = (ns.tickErrors or 0) + 1
	ns.lastTickError = tostring(e) .. "\n" .. (debugstack and debugstack(2, 8, 0) or "")
	ns.lastTickErrorAt = GetTime()
	local now = GetTime()
	if now - lastErrForward > 5 then
		lastErrForward = now
		local h = geterrorhandler and geterrorhandler()
		if h then
			pcall(h, e)
		end
	end
	return e
end

function ns.Tick()
	local ok = xpcall(tickBody, tickErrHandler)
	if ok then
		ns.lastTickOkAt = GetTime()
	end
	return ok
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_TARGET_CHANGED")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
pcall(frame.RegisterEvent, frame, "PLAYER_REGEN_ENABLED")
frame:RegisterEvent("UPDATE_SHAPESHIFT_FORM")
frame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
frame:RegisterEvent("ACTIONBAR_PAGE_CHANGED")
frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
pcall(frame.RegisterEvent, frame, "WEAPON_ENCHANT_CHANGED")
pcall(frame.RegisterEvent, frame, "UNIT_AURA")
pcall(frame.RegisterEvent, frame, "UNIT_INVENTORY_CHANGED")
pcall(frame.RegisterEvent, frame, "UNIT_SPELLCAST_START")
pcall(frame.RegisterEvent, frame, "UNIT_SPELLCAST_SENT")
pcall(frame.RegisterEvent, frame, "LEARNED_SPELL_IN_TAB")
pcall(frame.RegisterEvent, frame, "LEARNED_SPELL_IN_SKILL_LINE")
-- Do NOT register SPELLS_CHANGED: Forever fires it in storms on quest
-- turn-in / level-up and it is what froze the client. ConROC core also
-- ignores SPELLS_CHANGED and only reacts to learn / level-up.
pcall(frame.RegisterEvent, frame, "SPELL_PUSHED_TO_ACTIONBAR")
pcall(frame.RegisterEvent, frame, "PLAYER_TALENT_UPDATE")
pcall(frame.RegisterEvent, frame, "PLAYER_LEVEL_UP")
pcall(frame.RegisterEvent, frame, "PLAYER_LOGOUT")
pcall(frame.RegisterEvent, frame, "PLAYER_DEAD")
pcall(frame.RegisterEvent, frame, "PLAYER_ALIVE")
pcall(frame.RegisterEvent, frame, "PLAYER_UNGHOST")
pcall(frame.RegisterEvent, frame, "PLAYER_UPDATE_RESTING")
pcall(frame.RegisterEvent, frame, "PLAYER_MOUNT_DISPLAY_CHANGED")
pcall(frame.RegisterEvent, frame, "ZONE_CHANGED_NEW_AREA")
pcall(frame.RegisterEvent, frame, "UNIT_COMBO_POINTS")

local ticker
local booted
local spellsPending
local barsPending

local function startTicker()
	if ticker then
		return
	end
	if C_Timer and C_Timer.NewTicker then
		ticker = C_Timer.NewTicker(0.2, function()
			ns.Tick()
		end)
		return
	end
	frame:SetScript("OnUpdate", function(self, elapsed)
		self.acc = (self.acc or 0) + elapsed
		if self.acc < 0.2 then
			return
		end
		self.acc = 0
		ns.Tick()
	end)
end

local function stopTicker()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	frame:SetScript("OnUpdate", nil)
end

local tickQueued
local spellsFlushGen = 0
local barFlushGen = 0
local lastPlayerCastName

local function requestTick()
	lastTickSig = nil
	if tickQueued then
		return
	end
	tickQueued = true
	local function run()
		tickQueued = nil
		ns.Tick()
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0, run)
	else
		run()
	end
end

local function forceTick()
	if ns.API and ns.API.WipeAuraScans then
		ns.API.WipeAuraScans()
	end
	requestTick()
end

local function flushBars()
	barsPending = nil
	if ns.GlowFetch then
		ns.GlowFetch(true)
	end
	if ns.GlowInvalidate then
		ns.GlowInvalidate()
	end
	requestTick()
end

local function scheduleBarFlush()
	-- ConROC: CancelTimer + ScheduleTimer('Fetch', 0.5)
	barFlushGen = barFlushGen + 1
	local gen = barFlushGen
	barsPending = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0.5, function()
			if gen ~= barFlushGen then
				return
			end
			flushBars()
		end)
	else
		flushBars()
	end
end

local function flushSpells()
	spellsPending = nil
	-- ConROC-style (Forever-safe): on learn / level-up, only clear *failed*
	-- Resolve entries so newly learned ranks can resolve. Do NOT wipe known
	-- hits and do NOT rebuild the spellbook index (that is what froze Forever
	-- on quest turn-in). Pulse/Tick picks up new ranks via IsPlayerSpell.
	if ns.API and ns.API.InvalidateSpells then
		ns.API.InvalidateSpells(false)
	end
	lastTickSig = nil
	requestTick()
	scheduleBarFlush()
end

local function scheduleSpellFlush()
	spellsFlushGen = spellsFlushGen + 1
	local gen = spellsFlushGen
	spellsPending = true
	if C_Timer and C_Timer.After then
		-- Same idea as ConROC ButtonFetch(0.5): coalesce learn spam.
		C_Timer.After(0.5, function()
			if gen ~= spellsFlushGen then
				return
			end
			flushSpells()
		end)
	else
		flushSpells()
	end
end

local function weaponItemId(slot)
	if not GetInventoryItemID then
		return nil
	end
	local ok, id = pcall(GetInventoryItemID, "player", slot)
	if ok and type(id) == "number" then
		return id
	end
	return nil
end

local function liveAuraUnit(unit)
	-- Player + current targets only. Party auras were wiping caches constantly
	-- in groups and forcing extra work that felt like input lag.
	return unit == "player"
		or unit == "target"
		or unit == "focus"
		or unit == "mouseover"
end

-- who each cast went to (UNIT_SPELLCAST_SENT names the target): a blessing or
-- Fortitude cast on a groupmate isn't on you, so it mustn't clear your own
-- buff reminder or count as your buff
local sentTo, sentCount = {}, 0
local function castOnSomeoneElse(guid)
	local who = guid and sentTo[guid]
	sentTo[guid or ""] = nil
	-- hidden first: comparing a hidden name (WoW Forever in combat) is an error,
	-- and that error stopped every cast from being noted in 1.5.36-1.5.37
	if (issecretvalue and issecretvalue(who)) or type(who) ~= "string" or who == "" then
		return false
	end
	local okN, me = pcall(UnitName, "player")
	if not okN or type(me) ~= "string" or (issecretvalue and issecretvalue(me)) then
		return false
	end
	-- "Name-Realm" for players from another realm
	who = who:match("^([^%-]+)") or who
	if who == me then
		return false
	end
	-- only a friendly player counts (a groupmate, or the friendly player you
	-- have targeted): a self buff cast with a mob targeted names the mob
	local function named(unit)
		local okE, exists = pcall(UnitExists, unit)
		if not okE or not exists or (issecretvalue and issecretvalue(exists)) then
			return false
		end
		local okU, n = pcall(UnitName, unit)
		if not okU or type(n) ~= "string" or (issecretvalue and issecretvalue(n)) then
			return false
		end
		return n == who
	end
	for i = 1, 4 do
		if named("party" .. i) then
			return true
		end
	end
	local okR, inRaid = pcall(IsInRaid)
	if okR and inRaid == true then
		for i = 1, 40 do
			if named("raid" .. i) then
				return true
			end
		end
	end
	local okP, isPlayer = pcall(UnitIsPlayer, "target")
	local okF, friend = pcall(UnitIsFriend, "player", "target")
	if okP and okF and isPlayer == true and friend == true and named("target") then
		return true
	end
	return false
end

frame:SetScript("OnEvent", function(_, event, unit, castGUID, spellID)
	if event == "PLAYER_LOGOUT" then
		stopTicker()
		if ns.FlushProfile then
			ns.FlushProfile()
		end
		return
	end
	if event == "LEARNED_SPELL_IN_TAB" or event == "LEARNED_SPELL_IN_SKILL_LINE" or event == "PLAYER_TALENT_UPDATE" or event == "PLAYER_LEVEL_UP" then
		if ns.GlowWipeNameCache then
			ns.GlowWipeNameCache()
		end
		if (event == "LEARNED_SPELL_IN_TAB" or event == "LEARNED_SPELL_IN_SKILL_LINE") and ns.API and ns.API.NoteLearnedSpell then
			pcall(ns.API.NoteLearnedSpell, unit)
		end
		scheduleSpellFlush()
		return
	end
	if event == "SPELL_PUSHED_TO_ACTIONBAR" then
		-- ConROC: bar map only — no spellbook walk.
		scheduleBarFlush()
		return
	end
	if event == "PLAYER_ENTERING_WORLD" and ns.Buffs and ns.Buffs.NoteZone then
		pcall(ns.Buffs.NoteZone)
	end
	if event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
		defaults()
		if not booted then
			booted = true
			if ns.API and ns.API.InvalidateSpells then
				ns.API.InvalidateSpells(true)
			end
			if ns.API and ns.API.RebuildSpellBookIndex then
				ns.API.RebuildSpellBookIndex(false)
			end
			local okCreate, errCreate = pcall(ns.UI.Create)
			if not okCreate then
				ns.Print(errCreate)
			end
			if ns.Range and ns.Range.Attach then
				pcall(ns.Range.Attach)
			end
			if ns.Tracking and ns.Tracking.Attach then
				pcall(ns.Tracking.Attach)
			end
			if ns.CreateMinimap then
				local okMini, errMini = pcall(ns.CreateMinimap)
				if not okMini then
					ns.Print(errMini)
				end
			end
			if ns.GlowFetch then
				ns.GlowFetch(true)
			end
			startTicker()
		end
		ns.weaponItemMain = weaponItemId(16)
		ns.weaponItemOff = weaponItemId(17)
		if ns.ApplyAutoProfile then
			ns.ApplyAutoProfile()
		end
		if event == "PLAYER_LOGIN" then
			local token, _, localized = ns.ClassToken()
			ns.Print(ns.T("INIT"))
			ns.Print(format(ns.T("MODULE"), localized or token or "?"))
		end
		ns.Tick()
	elseif event == "ZONE_CHANGED_NEW_AREA" then
		if ns.ApplyAutoProfile then
			ns.ApplyAutoProfile()
		end
		forceTick()
	elseif event == "PLAYER_DEAD" or event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" or event == "PLAYER_UPDATE_RESTING" or event == "PLAYER_MOUNT_DISPLAY_CHANGED" then
		if event == "PLAYER_DEAD" and ns.Buffs and ns.Buffs.NoteDeath then
			pcall(ns.Buffs.NoteDeath) -- dying drops your buffs
		end
		forceTick()
	elseif event == "PLAYER_TARGET_CHANGED" then
		ns.API.castTarget = false
		if ns.API and ns.API.ClearTargetDebuffs then
			ns.API.ClearTargetDebuffs()
		end
		if ns.ClearRotationSpent then
			ns.ClearRotationSpent()
		end
		forceTick()
	elseif event == "PLAYER_REGEN_ENABLED" then
		if ns.ClearRotationSpent then
			ns.ClearRotationSpent()
		end
		forceTick()
	elseif event == "UNIT_AURA" then
		if liveAuraUnit(unit) then
			if ns.API and ns.API.WipeAuraScan then
				ns.API.WipeAuraScan(unit)
			end
			-- Do not force Tick here: aura storms + full queue rebuild feel like
			-- input lag. The 0.2s ticker rebuilds with a fresh aura scan.
		end
	elseif event == "UNIT_INVENTORY_CHANGED" then
		if unit == "player" then
			if ns.API and ns.API.ClearWeaponTooltipCache then
				ns.API.ClearWeaponTooltipCache()
			end
			requestTick()
		end
	elseif event == "UNIT_SPELLCAST_SENT" then
		-- (unit, target name, cast GUID, spell ID)
		local target, guid = castGUID, spellID
		if unit == "player" and type(guid) == "string" and not (issecretvalue and issecretvalue(guid)) then
			sentCount = sentCount + 1
			if sentCount > 50 then -- casts that never went off
				wipe(sentTo)
				sentCount = 0
			end
			if not (issecretvalue and issecretvalue(target)) then
				sentTo[guid] = target
			end
		end
	elseif event == "UNIT_SPELLCAST_START" then
		if unit == "player" and UnitCastingInfo then
			local ok, name = pcall(UnitCastingInfo, "player")
			if ok and type(name) == "string" then
				lastPlayerCastName = name
			end
		end
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if unit == "player" then
			local castName = lastPlayerCastName
			lastPlayerCastName = nil
			local id = spellID
			if (id == nil or (issecretvalue and issecretvalue(id))) and castName and ns.API and ns.API.ResolveFromName then
				id = ns.API.ResolveFromName(castName)
			end
			-- spell ID and name both hidden (WoW Forever in combat): the cast's GUID
			-- ("Cast-3-server-instance-zone-SPELLID-counter") may still carry it
			if (id == nil or (issecretvalue and issecretvalue(id))) and type(castGUID) == "string"
				and not (issecretvalue and issecretvalue(castGUID)) then
				local fromGuid = tonumber((select(6, strsplit("-", castGUID))))
				if fromGuid and fromGuid > 0 then
					id = fromGuid
				end
			end
			-- /rcr casts: what the game told us about your last casts
			do
				local function show(v)
					if issecretvalue and issecretvalue(v) then
						return "hidden"
					end
					return tostring(v)
				end
				local inC = InCombatLockdown and InCombatLockdown()
				local entry = ("%.1f %s id=%s name=%s guid=%s -> %s"):format(GetTime(), inC and "combat" or "out",
					show(spellID), show(castName), show(castGUID), show(id))
				local rid = id and not (issecretvalue and issecretvalue(id)) and ns.API and ns.API.SpellName and ns.API.SpellName(id)
				if rid then
					entry = entry .. " (" .. tostring(rid) .. ")"
				end
				ns.castLog = ns.castLog or {}
				table.insert(ns.castLog, 1, entry)
				ns.castLog[9] = nil
			end
			-- each step on its own: one that errors (an answer WoW Forever hides)
			-- mustn't stop the rest, like the cooldown and seal tracking
			local function step(label, fn, ...)
				local ok, err = pcall(fn, ...)
				if not ok then
					ns.castLog = ns.castLog or {}
					table.insert(ns.castLog, 1, "error in " .. label .. ": " .. tostring(err))
					ns.castLog[9] = nil
					if ns.Sim and ns.Sim.NoteError then
						ns.Sim.NoteError("cast " .. label .. ": " .. tostring(err))
					end
				end
			end
			local onOther = false
			step("target check", function()
				onOther = type(castGUID) == "string" and not (issecretvalue and issecretvalue(castGUID)) and castOnSomeoneElse(castGUID) or false
			end)
			local plainId = id and not (issecretvalue and issecretvalue(id)) and id or nil
			if ns.API and ns.API.NoteSpellCast then
				step("cooldowns", ns.API.NoteSpellCast, plainId or spellID)
			end
			if ns.API and ns.API.NoteSelfBuff and not onOther then
				step("self buffs", ns.API.NoteSelfBuff, id)
			end
			if ns.Sim and ns.Sim.NoteEnergyCast then
				step("energy", ns.Sim.NoteEnergyCast, id)
			end
			if ns.Buffs and ns.Buffs.NoteCast and plainId and not onOther then
				step("buff reminders", ns.Buffs.NoteCast, plainId)
			end
			if ns.API and ns.API.NoteTotemCast then
				step("totems", ns.API.NoteTotemCast, id)
			end
			if ns.NoteRotationCast then
				step("rotation", ns.NoteRotationCast, plainId or spellID)
			end
			if ns.API and ns.API.NoteTargetDebuff and ns.API.IsHarmful and plainId then
				step("debuffs", function()
					if ns.API.IsHarmful(plainId) then
						ns.API.NoteTargetDebuff(plainId, nil, true)
					end
				end)
			end
			if ns.NoteWeaponCast then
				step("weapon", ns.NoteWeaponCast, plainId or spellID, castName)
			end
			if ns.API and ns.API.WipeAuraScan then
				step("aura scan", function()
					ns.API.WipeAuraScan("player")
					ns.API.WipeAuraScan("target")
				end)
			end
			requestTick()
		end
	elseif event == "UNIT_COMBO_POINTS" then
		lastTickSig = nil
		requestTick()
	elseif event == "PLAYER_EQUIPMENT_CHANGED" then
		local slot = unit
		if slot == 16 or slot == 17 then
			local id = weaponItemId(slot)
			local prev = slot == 16 and ns.weaponItemMain or ns.weaponItemOff
			if id ~= prev then
				if slot == 16 then
					ns.weaponItemMain = id
				else
					ns.weaponItemOff = id
				end
				if ns.ClearWeaponMemory then
					ns.ClearWeaponMemory()
				end
			end
			if ns.API and ns.API.ClearWeaponTooltipCache then
				ns.API.ClearWeaponTooltipCache()
			end
		end
		requestTick()
	elseif event == "WEAPON_ENCHANT_CHANGED" then
		if ns.API and ns.API.ClearWeaponTooltipCache then
			ns.API.ClearWeaponTooltipCache()
		end
		if ns.NoteWeaponEnchantChanged then
			ns.NoteWeaponEnchantChanged()
		end
		requestTick()
	elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "ACTIONBAR_PAGE_CHANGED" or event == "UPDATE_SHAPESHIFT_FORM" then
		scheduleBarFlush()
	end
end)

SLASH_RCROT1 = "/rcr"
SLASH_RCROT2 = "/rcrot"
SLASH_RCROT3 = "/rcrotations"
SlashCmdList.RCROT = function(msg)
	msg = strtrim(strlower(msg or ""))
	local blockCmd, blockArg = msg:match("^(un?block)%s+(.+)$")
	if blockCmd and ns.Sim and ns.Sim.FindSpell then
		local id = ns.Sim.FindSpell(blockArg)
		if not id then
			ns.Print(ns.T("SIM_BLOCK_UNKNOWN"):format(blockArg))
		else
			local want = blockCmd == "block"
			ns.Sim.SetBlocked(id, want)
			local name = (ns.db.simBlockNames and ns.db.simBlockNames[id]) or blockArg
			ns.Print(ns.T(want and "SIM_BLOCKED" or "SIM_UNBLOCKED"):format(name))
		end
		return
	end
	if msg == "blocked" and ns.Sim and ns.Sim.BlockedList then
		local names = {}
		for _, b in ipairs(ns.Sim.BlockedList()) do
			names[#names + 1] = b.name
		end
		ns.Print(ns.T("SIM_BLOCKED_LIST"):format(#names > 0 and table.concat(names, ", ") or "-"))
		return
	end
	if msg == "unlock" then
		ns.UI.SetLocked(false)
		ns.Print(ns.T("UNLOCKED"))
	elseif msg == "lock" then
		ns.UI.SetLocked(true)
		ns.Print(ns.T("LOCKED"))
	elseif msg == "reset" then
		ns.db.pos = nil
		if type(RCRotationsDB) == "table" and type(RCRotationsDB.layout) == "table" then
			RCRotationsDB.layout.pos = nil
		end
		ns.db.point = nil
		ns.UI.ApplyPosition()
	elseif msg == "resetall" then
		ns.ConfirmResetAll()
	elseif msg == "role" then
		ns.CycleRole()
	elseif msg == "mode" then
		ns.CycleCombatMode()
	elseif msg == "profile" then
		ns.CycleProfile()
	elseif msg == "jce" or msg == "pve" then
		ns.SetProfile("pve")
	elseif msg == "jcj" or msg == "pvp" then
		ns.SetProfile("pvp")
	elseif msg == "base" then
		ns.SetProfile("base")
	elseif msg == "custom" or msg == "customs" then
		ns.SetProfile("custom")
	elseif msg == "apl" then
		-- Open the rotation picker (WoWSims rotations for the current spec).
		if ns.Sim and ns.Sim.ShowPicker then
			ns.Sim.ShowPicker(true)
		end
	elseif msg == "style" then
		if ns.UI.CycleStyle then
			local style = ns.UI.CycleStyle()
			ns.Print(ns.T(style == "classic" and "OPT_HUD_CLASSIC" or "OPT_HUD_COMPACT"))
		end
	elseif msg == "debug" then
		-- Troubleshooting dump: run this WHILE the rotation is wrong (e.g. in a BG).
		local function yn(fn, ...)
			if type(fn) ~= "function" then return "n/a" end
			local ok, v = pcall(fn, ...)
			return ok and tostring(v) or "err"
		end
		local okI, _, itype = pcall(GetInstanceInfo)
		ns.Print(("instance=%s combat=%s mounted=%s dead=%s target=%s"):format(
			tostring(okI and itype or "?"), tostring(ns.API.InCombat and ns.API.InCombat()), yn(IsMounted),
			yn(UnitIsDeadOrGhost, "player"), yn(UnitExists, "target")))
		ns.Print(("idle=%s profile=%s lastOKTick=%.1fs ago errors=%d"):format(
			tostring(ns.API.ShouldHideIdle and ns.API.ShouldHideIdle()),
			tostring(ns.ProfileKey and ns.ProfileKey()),
			ns.lastTickOkAt and (GetTime() - ns.lastTickOkAt) or -1, ns.tickErrors or 0))
		if ns.lastTickError then
			ns.Print(("last Tick error (%.1fs ago):"):format(GetTime() - (ns.lastTickErrorAt or 0)))
			print(ns.lastTickError)
		end
		if ns.API.DebugAuraState then
			ns.Print(ns.API.DebugAuraState())
		end
		if ns.DebugRotSpent then
			ns.Print("rotSpent: " .. ns.DebugRotSpent())
		end
		ns.Print(("hostile=%s barOnly=%s"):format(yn(ns.API.Hostile), tostring(ns.db.barOnly)))
		local okA, apl = pcall(ns.GetAPL)
		if okA and type(apl) == "table" then
			for _, step in ipairs(apl) do
				local id = step.id and ((ns.API.Resolve and ns.API.Resolve(step.id)) or step.id)
				local nm = id and ns.API.SpellName(id) or tostring(step.key)
				local okE, en = pcall(ns.IsStepEnabled, step)
				local bar = ns.SpellOnBar and select(2, pcall(ns.SpellOnBar, id)) or "n/a"
				local known = select(2, pcall(ns.API.Known, id))
				local sok = select(2, pcall(ns.API.StepOk, step.id, step.opt, 0.2))
				local cd = select(2, pcall(ns.API.SpellCooldownSec, id))
				print(("  %s: enabled=%s onBar=%s known=%s stepOk=%s cd=%s"):format(
					tostring(nm), tostring(okE and en), tostring(bar), tostring(known), tostring(sok), tostring(cd)))
			end
		end
		local okQ, queue = pcall(ns.BuildQueue)
		if okQ and type(queue) == "table" then
			local names = {}
			for i = 1, 3 do
				names[i] = queue[i] and (ns.API.SpellName(queue[i]) or tostring(queue[i])) or "-"
			end
			ns.Print("queue: " .. table.concat(names, " > "))
		else
			ns.Print("BuildQueue ERROR: " .. tostring(queue))
		end
	elseif msg == "why" then
		-- Troubleshooting: the current suggestions and which bar buttons each one flashes.
		local queue = ns.BuildQueue and ns.BuildQueue() or {}
		local rot = ns.Sim and ns.Sim.Current and ns.Sim.Current()
		ns.Print(("client=%s spec=%s source=%s flash=%s"):format(tostring(ns.GAME), tostring(ns.Sim and ns.Sim.Spec and ns.Sim.Spec() or "?"),
			rot and ("WoWSims " .. rot.name) or "built-in list", ns.db.spellFlash == false and "skull" or "spellflash"))
		if ns.GlowFetch then
			ns.GlowFetch(true, true) -- full scan now, so every bar is included
		end
		ns.Print("* = flashed")
		if ns.GlowSecondNow then
			local id, n = ns.GlowSecondNow()
			ns.Print(("second-color flash: %s on %d button(s)%s"):format(id and (ns.API.SpellName(id) or id) or "none", n or 0, ns.db.flashSecond == false and " (turned off)" or ""))
		end
		if #queue == 0 then
			ns.Print("no suggestion right now")
		end
		if rot and ns.Sim.Explain then
			for _, line in ipairs(ns.Sim.Explain(rot)) do
				print("  " .. line)
			end
			if ns.db.autoAttack == false then
				print("  Auto Attack filler is turned off in options")
			end
		end
		for _, e in ipairs(ns.Sim and ns.Sim.errors or {}) do
			ns.Print("|cffff5555rotation error|r " .. e)
		end
		for i, id in ipairs(queue) do
			local name = ns.API and ns.API.SpellName and ns.API.SpellName(id) or "?"
			local all = ns.GlowDebug and ns.GlowDebug(id) or {}
			-- only the buttons you can see (hidden gamepad / Blizzard copies are noise)
			local buttons = {}
			for _, b in ipairs(all) do
				if not tostring(b):find("hidden$") then
					buttons[#buttons + 1] = b
				end
			end
			if #buttons == 0 and #all > 0 then
				buttons = { all[1] .. (#all > 1 and (" (+%d hidden)"):format(#all - 1) or "") }
			end
			ns.Print(("%d. %s (%s) -> %s"):format(i, tostring(name), tostring(id), #buttons > 0 and table.concat(buttons, ", ") or "NO BUTTON FOUND"))
		end
	elseif msg == "import" then
		if ns.Sim and ns.Sim.ShowImport then
			ns.Sim.ShowImport()
		end
	elseif msg == "apl next" then
		local rot, count = ns.Sim and ns.Sim.Cycle and ns.Sim.Cycle()
		if rot then
			ns.Print(ns.T("SIM_PICK"):format(rot.name, rot.file, count))
		else
			ns.Print(ns.T("SIM_NONE"))
		end
		if ns.InvalidateTick then
			ns.InvalidateTick()
		end
	elseif msg == "flash" then
		ns.db.spellFlash = (ns.db.spellFlash == false)
		ns.Print(ns.T(ns.db.spellFlash and "FLASH_SPELLFLASH" or "FLASH_SKULL"))
		if ns.GlowClearAllStyles then
			ns.GlowClearAllStyles()
		end
		if ns.Tick then
			ns.Tick()
		end
	elseif msg:match("^spellcheck") then
		if ns.API.SpellCheck then
			ns.API.SpellCheck((msg:gsub("^spellcheck%s*", "")))
		end
	elseif msg == "range" or msg == "rangecheck" then
		if ns.Range and ns.Range.Check then
			ns.Range.Check()
		end
	elseif msg == "platedist" then
		if ns.Plates and ns.Plates.DistCheck then
			ns.Plates.DistCheck()
		end
	elseif msg == "racials" or msg == "racials on" or msg == "racials off" then
		if msg == "racials off" then
			ns.db.simRacials = false
		elseif msg == "racials on" then
			ns.db.simRacials = nil
		end
		print("RCRotations: racials in WoWSims rotations are " .. (ns.db.simRacials == false and "off" or "on") .. " (/rcr racials on|off)")
	elseif msg == "platereach" then
		if ns.Plates and ns.Plates.ReachTest then
			ns.Plates.ReachTest()
		end
	elseif msg == "platefix" then
		if ns.Plates and ns.Plates.Fix then
			ns.Plates.Fix()
		end
	elseif msg == "platecheck" then
		if ns.Plates and ns.Plates.Check then
			ns.Plates.Check()
		end
	elseif msg == "twist" or msg:find("^twist ") then
		local arg = msg:match("^twist%s+(%S+)")
		if arg == "preview" then
			if ns.Twist then
				ns.Twist.preview = not ns.Twist.preview
				ns.db.showTwist = true
				pcall(ns.Twist.Refresh)
				if ns.Twist.preview then
					pcall(ns.Twist.Unlock)
				end
			end
			ns.Print("seal twist tracker preview " .. ((ns.Twist and ns.Twist.preview) and "on: drag it by its bar, click Lock, then /rcr twist preview again to hide it" or "off"))
		elseif arg == "debug" then
			if ns.Twist and ns.Twist.Debug then
				for _, line in ipairs(ns.Twist.Debug()) do
					ns.Print(line)
				end
			end
		elseif arg == "unlock" then
			ns.db.showTwist = true
			if ns.Twist then
				pcall(ns.Twist.Refresh)
				pcall(ns.Twist.Unlock)
			end
			ns.Print("seal twist tracker unlocked: drag it by its bar, then click Lock")
		elseif arg and ns.API.TWIST_PATTERNS and tContains(ns.API.TWIST_PATTERNS, arg) then
			ns.db.twistPattern = arg
			ns.Print("seal twist pattern: " .. arg)
			if ns.InvalidateTick then
				ns.InvalidateTick()
			end
		else
			ns.db.showTwist = (ns.db.showTwist == false)
			ns.Print("seal twist tracker " .. (ns.db.showTwist and "on (shows once you have Unsealed Wrath)" or "off"))
		end
		if ns.Twist then
			pcall(ns.Twist.Refresh)
		end
	elseif msg == "colors" or msg == "colours" or msg == "flashcolors" then
		if ns.ColorMenu and ns.ColorMenu.Toggle then
			ns.ColorMenu.Toggle()
		end
	elseif msg == "tracking" then
		ns.db.showTracking = (ns.db.showTracking == false)
		ns.Print("tracking reminders " .. (ns.db.showTracking and "on" or "off"))
		if ns.Tracking and ns.Tracking.Refresh then
			pcall(ns.Tracking.Refresh)
		end
	elseif msg == "platelevel" or msg == "level" then
		ns.db.plateLevel = (ns.db.plateLevel == false)
		if ns.Plates and ns.Plates.SaveShared then
			ns.Plates.SaveShared()
		end
		ns.Print("mob level on nameplates " .. (ns.db.plateLevel and "on" or "off"))
		if ns.Plates and ns.Plates.Apply then
			pcall(ns.Plates.Apply)
		end
	elseif msg == "plateclick" then
		ns.db.plateClickThrough = not (ns.db.plateClickThrough == true)
		if ns.Plates and ns.Plates.SaveShared then
			ns.Plates.SaveShared()
		end
		ns.Print("click the enemy's name to target: " .. (ns.db.plateClickThrough and "off (click the mob itself)" or "on"))
		if ns.Plates and ns.Plates.ApplyClickThrough then
			pcall(ns.Plates.ApplyClickThrough)
		end
	elseif msg == "questie" then
		ns.db.questieTooltipFix = (ns.db.questieTooltipFix == false)
		ns.Print("adding Questie's quest lines to tooltips the game hides from it: " .. (ns.db.questieTooltipFix and "on" or "off"))
	elseif msg == "plates" or msg == "nameplates" then
		if ns.Plates then
			ns.Plates.Set(ns.db.hidePlates ~= true)
		end
	elseif msg == "casts" then
		ns.Print("your last casts, newest first (time, combat, what the game gave: spell ID, name, cast ID -> what the addon used):")
		for _, line in ipairs(ns.castLog or {}) do
			ns.Print(line)
		end
		if not ns.castLog or #ns.castLog == 0 then
			ns.Print("none seen yet")
		end
		if ns.Sim and ns.Sim.Explain then
			for _, line in ipairs(ns.Sim.Explain()) do
				if line:find("^twist") then
					ns.Print(line)
				end
			end
		end
	elseif msg == "buffs why" or msg == "buff why" then
		local ok, lines = pcall(ns.Buffs.Explain)
		if not ok then
			ns.Print("buffs why: " .. tostring(lines))
		else
			for _, l in ipairs(lines) do
				ns.Print(l)
			end
		end
	elseif msg == "buffs" then
		ns.db.showBuffs = (ns.db.showBuffs == false)
		ns.Print(ns.T(ns.db.showBuffs and "BUFFS_ON" or "BUFFS_OFF"))
		if ns.InvalidateTick then
			ns.InvalidateTick()
		end
	elseif msg == "workshop" or msg == "app" then
		ns.Print(ns.T("WORKSHOP_PRINT"):format(ns.WORKSHOP_URL))
		if ns.ShowCopyLink then
			ns.ShowCopyLink(ns.WORKSHOP_URL)
		end
	elseif msg == "version" or msg == "ver" then
		local v = C_AddOns and C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addonName, "Version")
			or (GetAddOnMetadata and GetAddOnMetadata(addonName, "Version"))
		ns.Print("version " .. tostring(v))
	elseif msg == "news" or msg == "changelog" then
		if ns.ShowWhatsNew then
			ns.ShowWhatsNew()
		end
	elseif msg == "cp" or msg:match("^cp %d$") or msg:match("^cp auto$") then
		-- combo points a Feral cat spends at (Rip / Ferocious Bite)
		local n = msg:match("^cp (%d)$")
		if msg == "cp auto" then
			ns.db.catFinishAt = nil
		elseif n and tonumber(n) >= 1 and tonumber(n) <= 5 then
			ns.db.catFinishAt = tonumber(n)
		end
		local now = ns.Sim and ns.Sim.CatFinishAt and ns.Sim.CatFinishAt() or 5
		ns.Print(("Feral finisher at %d combo points%s. /rcr cp 1-5 to change, /rcr cp auto for the default (3 while levelling, 5 at 60)."):format(
			now, ns.db.catFinishAt and "" or " (auto)"))
		if ns.InvalidateTick then
			ns.InvalidateTick()
		end
	elseif msg == "soon" then
		ns.db.simLookahead = (ns.db.simLookahead == false)
		ns.Print(ns.T(ns.db.simLookahead and "SOON_ON" or "SOON_OFF"))
		if ns.InvalidateTick then
			ns.InvalidateTick()
		end
	elseif msg == "menu" or msg == "options" or msg == "opt" then
		ns.ToggleOptions()
	else
		ns.Print(ns.T("HELP"))
	end
end
