-- Name-only enemy nameplates.
--
-- RCRotations counts enemies around you through enemy nameplates (for AoE
-- choices in rotations). With nameplates off it always sees one target. This
-- option turns enemy nameplates on but hides their health bars, so you still
-- see enemy names (and cast bars) while the addon counts the enemies.
--
-- It turns on the game's "show enemy nameplates" setting (your old value is
-- saved and put back when you turn the option off; the game doesn't allow
-- that during combat, so it waits until combat ends) and fades out the health
-- bar of each enemy plate as it appears.
local addonName, ns = ...
local Plates = {}
local unpack = unpack or table.unpack
ns.Plates = Plates

local HIDDEN = {
	nameplateShowEnemies = "1",
	-- see enemy names (and count them for multi-target) from further away;
	-- the game caps it at its own maximum
	nameplateMaxDistance = "60",
}

local pending

local function getCVar(name)
	if type(C_CVar) == "table" and C_CVar.GetCVar then
		local ok, v = pcall(C_CVar.GetCVar, name)
		if ok then
			return v
		end
	end
	if GetCVar then
		local ok, v = pcall(GetCVar, name)
		if ok then
			return v
		end
	end
	return nil
end

local function setCVar(name, value)
	if value == nil then
		return
	end
	if type(C_CVar) == "table" and C_CVar.SetCVar then
		pcall(C_CVar.SetCVar, name, value)
	elseif SetCVar then
		pcall(SetCVar, name, value)
	end
end

local function inCombat()
	return InCombatLockdown and InCombatLockdown()
end

-- Nameplate choices are the same on every character (they're game settings
-- that the game itself keeps per character, so each character has to get
-- them): kept account-wide in RCRotationsDB and copied to this character.
local SHARED = { "hidePlates", "plateClickThrough", "plateLevel" }
function Plates.SyncShared()
	if not ns.db or type(RCRotationsDB) ~= "table" or RCRotationsDB == ns.db then
		return
	end
	for _, key in ipairs(SHARED) do
		if RCRotationsDB[key] ~= nil then
			ns.db[key] = RCRotationsDB[key]
		elseif ns.db[key] ~= nil then
			-- the character you set it on first: make it everyone's
			RCRotationsDB[key] = ns.db[key]
		end
	end
end
function Plates.SaveShared()
	if not ns.db or type(RCRotationsDB) ~= "table" or RCRotationsDB == ns.db then
		return
	end
	for _, key in ipairs(SHARED) do
		RCRotationsDB[key] = ns.db[key]
	end
end

local function on()
	return ns.db and ns.db.hidePlates == true
end

-- WoW Forever (like retail Midnight) can hand addons "secret" values in
-- combat: they can be passed to some widget functions but not tested or
-- compared. Whether a plate is hostile may be one, so hiding goes through
-- SetAlphaFromBoolean when it is.
local function secret(v)
	return issecretvalue and issecretvalue(v) or false
end

-- alpha = hidden (0) when hide is true, shown (1) when false; hide may be secret
local function fade(region, hide, hiddenAlpha, shownAlpha)
	if not region or not region.SetAlpha then
		return
	end
	hiddenAlpha, shownAlpha = hiddenAlpha or 0, shownAlpha or 1
	if secret(hide) then
		if region.SetAlphaFromBoolean and pcall(region.SetAlphaFromBoolean, region, hide, hiddenAlpha, shownAlpha) then
			return
		end
		hide = true -- can't tell: enemy plates are what this option shows
	end
	pcall(region.SetAlpha, region, hide and hiddenAlpha or shownAlpha)
end

-- The health bar of one Blizzard nameplate: hidden (alpha 0) or shown.
-- Names, cast bars and raid marks are left alone. Changing alpha is allowed
-- in combat; it doesn't touch the protected plate frame itself.
-- Works with Blizzard's plates (plate.UnitFrame.healthBar) and with nameplate
-- addons that hang their own frame on the plate: ElvUI (plate.unitFrame.Health),
-- Plater and others (plate.unitFrame.healthBar).
local function healthBars(plate)
	local out = {}
	local frames = { plate and plate.UnitFrame or false, plate and plate.unitFrame or false }
	for i = 1, 2 do
		local uf = frames[i]
		if type(uf) == "table" then
			for _, key in ipairs({ "healthBar", "HealthBar", "Health", "selectionHighlight" }) do
				local bar = uf[key]
				if type(bar) == "table" and bar.SetAlpha then
					out[#out + 1] = bar
				end
			end
		end
	end
	return out
end

-- Bits of an addon plate (ElvUI) that go with the bar: health % text, level,
-- and the target glow / spark / arrows and mouseover highlight.
local function addonExtras(uf)
	local out = {}
	local function add(t)
		if type(t) == "table" and t.SetAlpha then
			out[#out + 1] = t
		end
	end
	local h = type(uf.Health) == "table" and uf.Health or nil
	if h then
		add(h.Text)
		add(h.value)
		add(h.Highlight)
	end
	add(uf.HealthText)
	add(uf.Level)
	add(uf.Highlight)
	local ti = type(uf.TargetIndicator) == "table" and uf.TargetIndicator or nil
	if ti then
		add(ti)
		for _, k in ipairs({ "Shadow", "Spark", "TopIndicator", "LeftIndicator", "RightIndicator", "Glow" }) do
			add(ti[k])
		end
	end
	add(uf.Glow)
	add(uf.Spark)
	return out
end

-- Name color: red for hostile, yellow for neutral, and purple once someone
-- else has tagged it (Blizzard uses grey, which reads as dead).
local TAPPED = { 0.72, 0.45, 1 }
Plates.TAPPED = TAPPED
local DEAD = { 0.55, 0.55, 0.55 }

local function isDead(unit)
	local ok, dead = pcall(UnitIsDead or function() end, unit)
	return ok and not secret(dead) and dead == true
end
Plates.IsDead = isDead

local function nameColor(unit)
	if unit then
		-- a dead mob's name goes grey (it stayed red)
		if isDead(unit) then
			return DEAD[1], DEAD[2], DEAD[3]
		end
		local ok, denied = pcall(UnitIsTapDenied or function() end, unit)
		if ok and not secret(denied) and denied then
			return TAPPED[1], TAPPED[2], TAPPED[3]
		end
		if UnitSelectionColor then
			local ok2, r, g, b = pcall(UnitSelectionColor, unit)
			if ok2 and type(r) == "number" and not secret(r) and not secret(g) and not secret(b) then
				-- the game's grey for a tagged mob
				if math.abs(r - g) < 0.05 and math.abs(g - b) < 0.05 and r > 0.3 and r < 0.7 then
					return TAPPED[1], TAPPED[2], TAPPED[3]
				end
				return r, g, b
			end
		end
		local ok3, reaction = pcall(UnitReaction, unit, "player")
		if ok3 and reaction and not secret(reaction) and reaction >= 4 then
			return 1, 1, 0
		end
	end
	return 1, 0, 0
end

Plates.NameColor = nameColor
function Plates.ShowLevel()
	return not (ns.db and ns.db.plateLevel == false)
end

-- ElvUI places its name at the left end of its own health bar, and keeps
-- putting it back there. So while bars are hidden its name is faded out and
-- RCRotations shows the same name, in the same font with Blizzard's name color, centered on the
-- game's nameplate frame, which always sits right above the character.
-- Icons that stay visible on a faded plate (WoW Forever's quest objective and
-- loot icons ignore the plate's alpha). They sit at the ends of the health bar,
-- which is hidden, so they'd float far from the name: tuck them in beside our
-- name instead, and put them back when the option is off.
local function iconCandidates(plate, uf)
	local out, seen = {}, {}
	local function addRegions(f)
		if f.GetRegions then
			local ok, regions = pcall(function() return { f:GetRegions() } end)
			for _, r in ipairs(ok and regions or {}) do
				if not seen[r] then
					seen[r] = true
					out[#out + 1] = r
				end
			end
		end
	end
	local function walk(f, depth)
		if type(f) ~= "table" or not f.GetChildren then
			return
		end
		local ok, kids = pcall(function() return { f:GetChildren() } end)
		for _, k in ipairs(ok and kids or {}) do
			if type(k) == "table" and not seen[k] and k ~= uf and not k.rcrOwn and not (plate.rcrName and k == plate.rcrName.holder) then
				seen[k] = true
				out[#out + 1] = k
				addRegions(k)
				if depth < 2 then
					walk(k, depth + 1)
				end
			end
		end
	end
	walk(uf, 1)
	walk(plate, 2)
	-- ElvUI's quest icons (uf.QuestIcons: Default "!", Item, Loot, Skull, Chat)
	-- are laid out from the plate's edges; they go beside the name too
	-- and the game's loot / interact marker (SoftTargetFrame). Their side is
	-- fixed: items and loot on the left, the quest "!" and the rest on the right.
	local forced = {}
	local function force(r, side)
		if type(r) == "table" and r.SetPoint then
			forced[r] = side
			if not seen[r] then
				seen[r] = true
				out[#out + 1] = r
			end
		end
	end
	local q = type(uf.QuestIcons) == "table" and uf.QuestIcons or nil
	if q then
		force(q.Item, "left")
		force(q.Loot, "left")
		force(q.Default, "right")
		force(q.Skull, "right")
		force(q.Chat, "right")
	end
	force(uf.SoftTargetFrame, "left")
	if type(plate.UnitFrame) == "table" and plate.UnitFrame ~= uf then
		force(plate.UnitFrame.SoftTargetFrame, "left")
	end
	return out, forced
end

local function ignoresParentAlpha(r)
	if not r.IsIgnoringParentAlpha then
		return false
	end
	local ok, yes = pcall(r.IsIgnoringParentAlpha, r)
	-- can be hidden from addons on WoW Forever: comparing it is an error
	if not ok or secret(yes) then
		return false
	end
	return yes == true
end

-- which side of the plate an icon belongs on, from where the game put it
local function iconSide(plate, r, points, byCenter)
	if byCenter then
		local ok1, x = pcall(r.GetCenter, r)
		local ok2, px = pcall(plate.GetCenter, plate)
		if ok1 and ok2 and type(x) == "number" and type(px) == "number" and not secret(x) and not secret(px) then
			return x < px and "left" or "right"
		end
	end
	local p = points[1]
	if p then
		local rel = tostring(p[3] or "")
		if rel:find("LEFT") then
			return "left"
		elseif rel:find("RIGHT") then
			return "right"
		end
	end
	local ok1, x = pcall(r.GetCenter, r)
	local ok2, px = pcall(plate.GetCenter, plate)
	if ok1 and ok2 and type(x) == "number" and type(px) == "number" and not secret(x) and not secret(px) then
		return x < px and "left" or "right"
	end
	return "right"
end

-- line the icons up beside the name: left ones going left, right ones going
-- right, each next to the one before (only the icons showing take a place)
-- The tucked icons (quest marker, loot / interact marker...) sit in a row
-- centred above the enemy's name, above the yards readout when it shows.
local function layoutIcons(plate, mine)
	local row, widths, total = {}, {}, 0
	for _, r in ipairs(plate.rcrIcons or {}) do
		if r.rcrTucked then
			local okS, shown = pcall(r.IsShown, r)
			if not okS or secret(shown) or shown ~= false then
				local okW, w = pcall(r.GetWidth, r)
				w = (okW and not secret(w) and type(w) == "number" and w > 0) and w or 16
				row[#row + 1] = r
				widths[#row] = w
				total = total + w
			end
		end
	end
	if #row == 0 then
		return
	end
	total = total + 2 * (#row - 1)
	local yards = plate.rcrYards
	local okY, yShown = pcall(function()
		return yards and yards:IsShown()
	end)
	local up = (okY and yShown == true) and 14 or 2
	local x = -total / 2
	for i, r in ipairs(row) do
		r.rcrTucking = true
		pcall(r.ClearAllPoints, r)
		pcall(r.SetPoint, r, "BOTTOMLEFT", mine, "TOP", x, up)
		r.rcrTucking = nil
		x = x + widths[i] + 2
	end
end

-- the yards readout came or went: move the icon row above it / back down
function Plates.LayoutIcons(plate)
	if plate and plate.rcrName and plate.rcrIcons and not plate.rcrLaying then
		plate.rcrLaying = true
		pcall(layoutIcons, plate, plate.rcrName)
		plate.rcrLaying = nil
	end
end

local function tuckIcons(plate, uf, mine, hide)
	local list = plate.rcrIcons
	if hide then
		list = list or {}
		local candidates, forced = iconCandidates(plate, uf)
		for _, r in ipairs(candidates) do
			if not r.rcrSide and (forced[r] or ignoresParentAlpha(r)) and r.ClearAllPoints and r.SetPoint then
				-- where the game put it, to put it back later (may be unreadable)
				local points = {}
				local okN, n = pcall(r.GetNumPoints, r)
				if okN and not secret(n) and type(n) == "number" then
					for i = 1, n do
						local okP, a, b, c, d, e = pcall(r.GetPoint, r, i)
						if okP and not (secret(a) or secret(b) or secret(c) or secret(d) or secret(e)) then
							points[#points + 1] = { a, b, c, d, e }
						end
					end
				end
				r.rcrPoints = points
				r.rcrHome = r.GetParent and r:GetParent() or nil
				r.rcrSide = forced[r] or iconSide(plate, r, points)
				list[#list + 1] = r
				-- the game moves them back now and then: tuck them in again
				if hooksecurefunc then
					-- an icon appearing or going away: close up the row
					for _, m in ipairs({ "Show", "Hide" }) do
						if r[m] then
							hooksecurefunc(r, m, function()
								if r.rcrTucked and plate.rcrName and not plate.rcrLaying then
									plate.rcrLaying = true
									pcall(layoutIcons, plate, plate.rcrName)
									plate.rcrLaying = nil
								end
							end)
						end
					end
					hooksecurefunc(r, "SetPoint", function(self)
						if not self.rcrTucking and self.rcrTucked and plate.rcrName and not plate.rcrLaying then
							plate.rcrLaying = true
							pcall(layoutIcons, plate, plate.rcrName)
							plate.rcrLaying = nil
						end
					end)
				end
			end
		end
		plate.rcrIcons = list
		for _, r in ipairs(list) do
			r.rcrTucked = true
		end
		plate.rcrLaying = true
		pcall(layoutIcons, plate, mine)
		plate.rcrLaying = nil
	elseif list then
		for _, r in ipairs(list) do
			if r.rcrTucked then
				r.rcrTucked = nil
				r.rcrTucking = true
				pcall(r.ClearAllPoints, r)
				local points = r.rcrPoints or {}
				for _, p in ipairs(points) do
					pcall(r.SetPoint, r, unpack(p))
				end
				if #points == 0 and r.rcrHome then
					-- couldn't read where it was: center it on its own frame;
					-- the plate addon lays it out again on its next update
					pcall(r.SetPoint, r, "CENTER", r.rcrHome, "CENTER", 0, 0)
				end
				r.rcrTucking = nil
			end
		end
	end
end

-- the mob's level, colored by difficulty like the quest log ("??" = far
-- above you, "+" = elite). In combat Forever can hide the level: a plate keeps
-- the level it showed, and a plate that just came up shows none until readable.
local function levelText(unit)
	if not unit or not UnitLevel then
		return nil
	end
	local ok, lvl = pcall(UnitLevel, unit)
	if not ok or secret(lvl) or type(lvl) ~= "number" then
		return nil
	end
	local okC, class = pcall(UnitClassification or function() end, unit)
	local elite = okC and not secret(class) and (class == "elite" or class == "rareelite" or class == "worldboss")
	local r, g, b = 1, 0.82, 0
	if lvl <= 0 then
		return "??" .. (elite and "+" or ""), 1, 0.1, 0.1
	end
	local fn = GetCreatureDifficultyColor or GetQuestDifficultyColor
	if fn then
		local okD, c = pcall(fn, lvl)
		if okD and type(c) == "table" and type(c.r) == "number" then
			r, g, b = c.r, c.g, c.b
		end
	end
	return lvl .. (elite and "+" or ""), r, g, b
end

local function ownLevel(plate, mine, unit)
	local lv = plate.rcrLevel
	if not lv then
		lv = mine.holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		lv:SetPoint("RIGHT", mine, "LEFT", -3, 0)
		plate.rcrLevel = lv
	end
	local font, size, flags = mine:GetFont()
	if font then
		pcall(lv.SetFont, lv, font, size, flags)
	end
	if Plates.ShowLevel and not Plates.ShowLevel() then
		lv:Hide()
		return
	end
	local text, r, g, b = levelText(unit)
	if text then
		lv:SetText(text)
		lv:SetTextColor(r, g, b)
		lv:Show()
	elseif plate.rcrLevelFresh then
		lv:Hide()
	end
	plate.rcrLevelFresh = nil
end

local function ownName(plate, uf, hide, unit)
	local theirs = (type(uf.Name) == "table" and uf.Name) or (type(uf.name) == "table" and uf.name) or nil
	local mine = plate.rcrName
	if not secret(hide) and not hide then
		if mine then
			mine:Hide()
		end
		if plate.rcrLevel then
			plate.rcrLevel:Hide()
		end
		fade(theirs, false)
		tuckIcons(plate, uf, mine, false)
		return
	end
	if not mine then
		local ok, holder = pcall(CreateFrame, "Frame", nil, plate)
		if not ok or not holder then
			return
		end
		holder:SetAllPoints(plate)
		if holder.SetFrameLevel and plate.GetFrameLevel then
			pcall(holder.SetFrameLevel, holder, (plate:GetFrameLevel() or 0) + 20)
		end
		-- the game fades far-away and behind-a-wall plates (often to nothing on
		-- WoW Forever past ~30 yards): the name stays fully visible anyway
		if holder.SetIgnoreParentAlpha then
			pcall(holder.SetIgnoreParentAlpha, holder, true)
		end
		mine = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
		mine:SetPoint("CENTER", plate, "CENTER", 0, 0)
		mine:SetJustifyH("CENTER")
		mine.holder = holder
		plate.rcrName = mine
	end
	if theirs then
		if theirs.GetFont then
			local font, size, flags = theirs:GetFont()
			if font then
				pcall(mine.SetFont, mine, font, size, flags)
			end
		end
		fade(theirs, hide)
	end
	-- the name can be hidden from addons in combat; SetText still takes it
	local text
	if unit and UnitName then
		local okN, n = pcall(UnitName, unit)
		if okN then
			text = n
		end
	end
	if rawequal(text, nil) and theirs and theirs.GetText then
		local okT, t = pcall(theirs.GetText, theirs)
		if okT then
			text = t
		end
	end
	if rawequal(text, nil) then
		text = ""
	end
	if not pcall(mine.SetText, mine, text) then
		mine:SetText("")
	end
	local r, g, b2 = nameColor(unit)
	if not pcall(mine.SetTextColor, mine, r, g, b2) then
		mine:SetTextColor(1, 0, 0)
	end
	if mine.holder then
		mine.holder:Show()
	end
	mine:Show()
	pcall(ownLevel, plate, mine, unit)
	-- ours shows exactly when theirs is hidden
	fade(mine, hide, 1, 0)
	local okT, errT = pcall(tuckIcons, plate, uf, mine, true)
	if not okT then
		Plates.lastError = tostring(errT)
	end
end

-- Blizzard may set the plate's alpha again (range, target changes): put ours back.
local function keepFaded(uf)
	if uf.rcrHooked or not hooksecurefunc or not uf.SetAlpha then
		return
	end
	uf.rcrHooked = true
	hooksecurefunc(uf, "SetAlpha", function(self)
		if self.rcrSetting then
			return
		end
		local h = self.rcrHide
		if rawequal(h, nil) or (not secret(h) and not h) then
			return
		end
		self.rcrSetting = true
		fade(self, h)
		self.rcrSetting = nil
	end)
end

local function styleBar(plate, hide, unit)
	if type(plate) ~= "table" then
		return
	end
	local blizz = plate.UnitFrame
	local uf = plate.unitFrame
	if type(uf) == "table" and uf ~= blizz then
		-- a nameplate addon (ElvUI, Plater...) draws on top of the plate
		for _, bar in ipairs(healthBars(plate)) do
			fade(bar, hide)
		end
		for _, t in ipairs(addonExtras(uf)) do
			fade(t, hide)
		end
		ownName(plate, uf, hide, unit)
		return
	end
	if type(blizz) == "table" then
		-- Blizzard's plate: the whole thing fades (bar, level, health text, icons,
		-- whatever layout this client uses) and RCRotations shows the name
		-- above the character instead.
		blizz.rcrHide = hide
		keepFaded(blizz)
		blizz.rcrSetting = true
		fade(blizz, hide)
		blizz.rcrSetting = nil
		ownName(plate, blizz, hide, unit)
	end
end

-- true / false, or a secret boolean on WoW Forever in combat
local function hostileUnit(unit)
	local ok, can = pcall(UnitCanAttack, "player", unit)
	if not ok then
		return false
	end
	if secret(can) then
		return can
	end
	return can and true or false
end

local function forEachPlate(fn)
	if type(C_NamePlate) ~= "table" or not C_NamePlate.GetNamePlates then
		return
	end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		fn(plate)
	end
end

local function restyleAll()
	forEachPlate(function(plate)
		local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		pcall(styleBar, plate, on() and unit and hostileUnit(unit), unit)
	end)
end

-- Put the settings in line with ns.db.hidePlates (now, or after combat).
function Plates.Apply()
	if not ns.db then
		return
	end
	restyleAll()
	if inCombat() then
		pending = true
		return
	end
	pending = false
	-- Test builds of 1.5.0 also set the nameplate alpha settings to 0, which hid
	-- names too. Put those back from the saved copy.
	if ns.db.plateBackup then
		for name, value in pairs(ns.db.plateBackup) do
			if HIDDEN[name] == nil then
				setCVar(name, value)
				ns.db.plateBackup[name] = nil
			end
		end
	end
	if on() then
		ns.db.plateBackup = ns.db.plateBackup or {}
		-- remember your own value of each setting first (also ones added later)
		for name in pairs(HIDDEN) do
			if ns.db.plateBackup[name] == nil then
				ns.db.plateBackup[name] = getCVar(name)
			end
		end
		for name, value in pairs(HIDDEN) do
			setCVar(name, value)
		end
	elseif ns.db.plateBackup then
		for name, value in pairs(ns.db.plateBackup) do
			setCVar(name, value)
		end
		ns.db.plateBackup = nil
	end
	Plates.ApplyClickThrough()
end

-- Hovering the invisible enemy plate (the area around the name) gave the game's
-- nameplate tooltip, and on WoW Forever other addons can't read that one:
-- Questie's quest lines went missing, on and off, depending on where the
-- mouse was. Click-through plates let the mouse reach the mob itself.
-- Off by default: you click the names through walls. Instead the nameplate
-- tooltip is swapped for the normal one (below). /rcr plateclick turns
-- click-through on if a tooltip still comes up without Questie's lines.
function Plates.ClickThroughWanted()
	return on() and ns.db and ns.db.plateClickThrough == true
end

-- When the mouse is over a hidden enemy plate, the game shows the nameplate's
-- tooltip, which other addons can't read on WoW Forever (the mob's GUID is
-- hidden). Right after, the same mob's normal tooltip ("mouseover") is shown
-- in its place, which Questie and the rest can read.
local swapping, swapQueued = false, false

-- Questie skips a mob whose GUID WoW Forever hides (in combat, in instances,
-- some mobs you've tagged), so its quest lines (mobs to kill, items they drop)
-- go missing, on and off. Then the same lines are asked from Questie by the
-- mob's name and added here.
local function readable(v)
	return v ~= nil and not secret(v)
end

local function questieModule(name)
	local L = _G.QuestieLoader
	if type(L) ~= "table" or type(L.ImportModule) ~= "function" then
		return nil
	end
	local ok, m = pcall(L.ImportModule, L, name)
	return ok and type(m) == "table" and m or nil
end

-- NPC IDs with this name that Questie knows
local function npcIdsByName(name)
	local lib = _G.LibQuestieDB
	if type(lib) == "table" and type(lib.Npc) == "table" and type(lib.Npc.IdsByName) == "function" then
		local ok, ids = pcall(lib.Npc.IdsByName, name)
		if ok and type(ids) == "table" and #ids > 0 then
			return ids
		end
	end
	-- older Questie: only mobs your quests need can have lines anyway
	local tips, db = questieModule("QuestieTooltips"), questieModule("QuestieDB")
	local ids = {}
	if tips and type(tips.lookupByKey) == "table" and db and type(db.QueryNPCSingle) == "function" then
		for key in pairs(tips.lookupByKey) do
			local id = type(key) == "string" and tonumber(key:match("^m_(%d+)$"))
			if id then
				local ok, n = pcall(db.QueryNPCSingle, id, "name")
				if ok and n == name then
					ids[#ids + 1] = id
				end
			end
		end
	end
	return ids
end

local function tooltipHas(tip, text)
	local n = tip.NumLines and tip:NumLines() or 0
	local base = tip.GetName and tip:GetName() or "GameTooltip"
	for i = 1, n do
		local fs = _G[base .. "TextLeft" .. i]
		local ok, t = pcall(function() return fs and fs:GetText() end)
		if ok and readable(t) and t == text then
			return true
		end
	end
	return false
end

local function hoveredName(tip)
	local ok, n = pcall(UnitName, "mouseover")
	if ok and readable(n) and type(n) == "string" and n ~= "" then
		return n
	end
	local base = tip.GetName and tip:GetName() or "GameTooltip"
	local fs = _G[base .. "TextLeft1"]
	local okT, t = pcall(function() return fs and fs:GetText() end)
	if okT and readable(t) and type(t) == "string" and t ~= "" then
		return (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
	end
	return nil
end

function Plates.AddQuestieLines(tip)
	tip = tip or GameTooltip
	if not tip or not tip:IsShown() or (ns.db and ns.db.questieTooltipFix == false) then
		return false
	end
	local QT = questieModule("QuestieTooltips")
	if not QT or type(QT.GetTooltip) ~= "function" then
		return false
	end
	local Q = _G.Questie
	local okP, prof = pcall(function() return type(Q) == "table" and type(Q.db) == "table" and Q.db.profile end)
	if okP and type(prof) == "table" and prof.enableTooltips == false then
		return false
	end
	-- a readable GUID: Questie did this itself
	local okG, guid = pcall(UnitGUID, "mouseover")
	if okG and readable(guid) and guid ~= "" then
		return false
	end
	local name = hoveredName(tip)
	if not name then
		return false
	end
	local added = false
	for _, id in ipairs(npcIdsByName(name)) do
		local ok, lines = pcall(QT.GetTooltip, "m_" .. id)
		if ok and type(lines) == "table" then
			for _, line in ipairs(lines) do
				if type(line) == "string" and not tooltipHas(tip, line) then
					tip:AddLine(line)
					added = true
				end
			end
		end
	end
	if added then
		pcall(tip.Show, tip)
	end
	return added
end

local function addQuestieLater()
	if C_Timer and C_Timer.After then
		C_Timer.After(0, function() pcall(Plates.AddQuestieLines, GameTooltip) end)
	else
		pcall(Plates.AddQuestieLines, GameTooltip)
	end
end

-- When the mouse is over a hidden enemy plate, the game shows the nameplate's
-- tooltip, which other addons can't read on WoW Forever (the mob's GUID is
-- hidden). Right after, the same mob's normal tooltip ("mouseover") is shown
-- in its place, which Questie and the rest can read.
local function swapTooltip()
	swapQueued = false
	local tip = GameTooltip
	if not tip or not tip:IsShown() or swapping or not on() then
		return
	end
	local okE, exists = pcall(UnitExists, "mouseover")
	if okE and not secret(exists) and exists then
		swapping = true
		pcall(tip.SetUnit, tip, "mouseover")
		swapping = false
	end
	-- still hidden (in combat, say): add Questie's lines by name
	pcall(Plates.AddQuestieLines, tip)
end

function Plates.OnUnitTooltip(tooltip, data)
	if swapping or swapQueued or tooltip ~= GameTooltip then
		return
	end
	local guid = type(data) == "table" and not secret(data) and data.guid
	if guid == nil or not secret(guid) then
		return -- readable already: Questie handles it
	end
	local inside = false
	if IsInInstance then
		local okI, i = pcall(IsInInstance)
		inside = okI and not secret(i) and i == true
	end
	if not on() or inside then
		addQuestieLater()
		return
	end
	swapQueued = true
	if C_Timer and C_Timer.After then
		C_Timer.After(0, swapTooltip)
	else
		swapTooltip()
	end
end

if type(TooltipDataProcessor) == "table" and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Unit then
	pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Unit, function(tooltip, data)
		pcall(Plates.OnUnitTooltip, tooltip, data)
	end)
end

function Plates.ApplyClickThrough()
	local np = C_NamePlate
	if type(np) ~= "table" or not np.SetNamePlateEnemyClickThrough or not ns.db or inCombat() then
		return
	end
	if Plates.ClickThroughWanted() then
		if ns.db.plateClickBackup == nil then
			local ok, was = pcall(np.GetNamePlateEnemyClickThrough or function() return false end)
			ns.db.plateClickBackup = (ok and not secret(was) and was == true) or false
		end
		pcall(np.SetNamePlateEnemyClickThrough, true)
	elseif ns.db.plateClickBackup ~= nil then
		pcall(np.SetNamePlateEnemyClickThrough, ns.db.plateClickBackup == true)
		ns.db.plateClickBackup = nil
	end
end

-- /rcr platecheck: what the addon sees on your target's nameplate (for fixing
-- nameplate layouts it doesn't know yet)
function Plates.Check()
	local say = ns.Print or print
	local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
	if not ok or type(plate) ~= "table" then
		plate = nil
		-- no plate for the target: use a nearby one, preferring one with quest icons
		local okL, plates = pcall(C_NamePlate.GetNamePlates)
		local first
		for _, p in ipairs(okL and type(plates) == "table" and plates or {}) do
			first = first or p
			local f = (type(p.unitFrame) == "table" and p.unitFrame) or p.UnitFrame
			local q = type(f) == "table" and f.QuestIcons
			local okS, shown = pcall(function() return q and q:IsShown() end)
			if okS and shown then
				plate = p
				break
			end
		end
		plate = plate or first
		say(("platecheck: no plate for your target, checking a nearby one (%d nameplates around)"):format(okL and type(plates) == "table" and #plates or 0))
		if not plate then
			say("platecheck: no nameplates around at all. Stand near some enemies and try again.")
			return
		end
	end
	local function nameOf(f)
		if type(f) ~= "table" then
			return tostring(f)
		end
		local okN, n = pcall(f.GetName, f)
		if okN and n then
			return n
		end
		local okD, d = pcall(f.GetDebugName, f)
		return okD and d or "?"
	end
	local function where(r)
		local okP, p1, rel, p2, x, y = pcall(r.GetPoint, r, 1)
		if not okP or rawequal(p1, nil) then
			return "no anchor"
		end
		if secret(p1) or secret(rel) or secret(x) then
			return "hidden"
		end
		return ("%s %s %s %s %s"):format(tostring(p1), nameOf(rel), tostring(p2), tostring(x), tostring(y))
	end
	local uf = plate.unitFrame
	local blizz = plate.UnitFrame
	local ver = "?"
	if C_AddOns and C_AddOns.GetAddOnMetadata then
		local okV, v = pcall(C_AddOns.GetAddOnMetadata, addonName, "Version")
		if okV and v then
			ver = v
		end
	end
	say(("platecheck (RCRotations %s): option %s, plate %s, addon frame %s, our name %s, icons tucked %d"):format(
		ver, on() and "ON" or "off", nameOf(plate), type(uf) == "table" and uf ~= blizz and nameOf(uf) or "none (Blizzard)",
		plate.rcrName and (plate.rcrName:IsShown() and "shown" or "hidden") or "none", plate.rcrIcons and #plate.rcrIcons or 0))
	local frame = (type(uf) == "table" and uf ~= blizz) and uf or blizz
	local q = type(frame) == "table" and frame.QuestIcons
	if type(q) == "table" then
		say("QuestIcons: " .. where(q))
		for _, k in ipairs({ "Default", "Item", "Loot", "Skull", "Chat" }) do
			local r = q[k]
			if type(r) == "table" then
				local okS, shown = pcall(r.IsShown, r)
				say(("  %s: %s, side %s, tucked %s, at %s"):format(k, okS and (shown and "shown" or "hidden") or "?",
					tostring(r.rcrSide), tostring(r.rcrTucked), where(r)))
			end
		end
	else
		say("no QuestIcons on this plate")
	end
	if type(frame) == "table" then
		local okK, kids = pcall(function() return { frame:GetChildren() } end)
		local names = {}
		for _, k in ipairs(okK and kids or {}) do
			local okS, shown = pcall(k.IsShown, k)
			if okS and shown then
				names[#names + 1] = nameOf(k)
			end
		end
		say("shown parts: " .. table.concat(names, ", "))
	end
	say("last error: " .. tostring(Plates.lastError or "none"))
end

-- /rcr platedist: what the game is handing out right now, to find why enemy
-- names only show up close. Lists the nameplate settings, then every plate the
-- game has given out, with how far it is and whether our name shows on it.
function Plates.DistCheck()
	local say = ns.Print or print
	local names = { "nameplateMaxDistance", "nameplateShowEnemies", "nameplateShowAll", "nameplateOccludedAlphaMult",
		"nameplateMinAlpha", "nameplateMinAlphaDistance", "nameplateMaxAlphaDistance", "nameplateTargetBehindMaxDistance" }
	local parts = {}
	for _, n in ipairs(names) do
		parts[#parts + 1] = n:gsub("^nameplate", "") .. "=" .. tostring(getCVar(n))
	end
	say("platedist: option " .. tostring(on()) .. ", combat " .. tostring(inCombat() and true or false) .. ", ElvUI " .. tostring(C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("ElvUI") or (IsAddOnLoaded and IsAddOnLoaded("ElvUI")) or false))
	say("settings: " .. table.concat(parts, ", "))
	say(("plates restarted automatically: %d time(s)%s; distance set again %d time(s)"):format(Plates.kicks or 0, Plates.lastKick and (", last " .. Plates.lastKick) or "", Plates.nudges or 0))
	local plates = type(C_NamePlate) == "table" and C_NamePlate.GetNamePlates and select(2, pcall(C_NamePlate.GetNamePlates)) or {}
	if type(plates) ~= "table" then
		plates = {}
	end
	say(("%d nameplate(s) from the game:"):format(#plates))
	local rows = {}
	for _, plate in ipairs(plates) do
		local unit = plate.namePlateUnitToken
		if (type(unit) ~= "string" or secret(unit)) and type(plate.UnitFrame) == "table" then
			unit = plate.UnitFrame.unit
		end
		local label, far, foe = "?", nil, "?"
		if type(unit) == "string" and not secret(unit) then
			local okN, n = pcall(UnitName, unit)
			label = (okN and not secret(n) and n) or unit
			local okH, h = pcall(UnitCanAttack, "player", unit)
			foe = (okH and not secret(h)) and (h and "enemy" or "friend") or "hidden"
			if ns.Range and ns.Range.Measure then
				local okM, lo, hi = pcall(ns.Range.Measure, unit, nil, plate)
				if okM and lo then
					far = lo
					label = label .. " " .. (ns.Range.Text and ns.Range.Text(lo, hi) or tostring(lo))
				end
			end
			if isDead(unit) then
				label = label .. " (dead)"
			end
		end
		local mine = plate.rcrName
		local okA, a = pcall(plate.GetAlpha, plate)
		local alpha = (okA and not secret(a) and type(a) == "number") and ("%.2f"):format(a) or "?"
		rows[#rows + 1] = { far or 999, ("  %s, %s, plate alpha %s, our name %s, yards %s"):format(label, foe, alpha,
			(mine and mine:IsShown()) and "shown" or "not shown", (plate.rcrYards and plate.rcrYards:IsShown()) and "shown" or "not shown") }
	end
	table.sort(rows, function(x, y) return x[1] < y[1] end)
	for _, r in ipairs(rows) do
		say(r[2])
	end
	if #plates == 0 then
		say("  none: the game isn't giving out plates (setting, distance, or they're switched off)")
	end
end

function Plates.Set(value)
	ns.db.hidePlates = value and true or false
	Plates.SaveShared()
	Plates.Apply()
	if ns.Print then
		ns.Print(ns.T(value and (inCombat() and "PLATES_ON_LATER" or "PLATES_ON") or (inCombat() and "PLATES_OFF_LATER" or "PLATES_OFF")))
	end
end

-- Enemy nameplates are off and the option isn't on: the addon sees one target.
function Plates.Blind()
	if on() then
		return false
	end
	return getCVar("nameplateShowEnemies") == "0"
end

local frame = CreateFrame("Frame")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("PLAYER_REGEN_ENABLED")
frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
pcall(frame.RegisterEvent, frame, "CVAR_UPDATE")
pcall(frame.RegisterEvent, frame, "PLAYER_TARGET_CHANGED")
pcall(frame.RegisterEvent, frame, "UPDATE_MOUSEOVER_UNIT")
pcall(frame.RegisterEvent, frame, "UNIT_HEALTH")
pcall(frame.RegisterEvent, frame, "UNIT_FLAGS")

-- Our name and the yards readout ignore the plate's fading (so names stay
-- readable far off). When the game takes a plate away it fades and shrinks it
-- out, and reuses it for the next thing (a herb, say): ours went with it, at
-- full brightness. Hide them the moment the plate is taken away.
local function clearPlate(plate)
	if type(plate) ~= "table" then
		return
	end
	local mine = plate.rcrName
	if mine then
		pcall(mine.Hide, mine)
		if mine.holder then
			pcall(mine.holder.Hide, mine.holder)
		end
	end
	local yards = plate.rcrYards
	if yards then
		pcall(yards.Hide, yards)
		yards.rcrWasShown = nil
	end
	plate.rcrLevelFresh = true
end
Plates.ClearPlate = clearPlate

-- Another addon (ElvUI's nameplate distance, say) can set these again after we
-- did, and the plates came in at 20 yards instead of 60. Put ours back.
-- WoW Forever can also keep a value it was given during the loading screen
-- without using it (the setting read 60, plates came in at 20, and setting 60
-- again fixed it): a few seconds after you log in, set them again regardless.
local reassertAt
local function reassert(force)
	reassertAt = nil
	if not on() or Plates.reachRunning then
		return
	end
	if inCombat() then
		pending = true
		return
	end
	for name, value in pairs(HIDDEN) do
		local now = getCVar(name)
		if force == true or (now ~= nil and tostring(now) ~= value) then
			setCVar(name, value)
		end
	end
end
Plates.Reassert = reassert

-- Now and then WoW Forever stops handing out enemy plates past ~10-20 yards
-- although the setting reads 60 (more than once over a few weeks; setting it
-- again fixed it; later it stopped at ~35). Watch for that: an enemy you
-- target or hover, alive and within ~40 yards (as far as we can measure
-- without a plate), with no plate. Then set the distance again and switch enemy
-- plates off and back on, which makes the game hand them out again. Out of
-- combat only, at most once every 30 seconds.
Plates.kicks, Plates.lastKick = 0, nil
local lastKickAt = -1e9
local function missingPlate(unit)
	if not on() or inCombat() then
		return false
	end
	local okE, exists = pcall(UnitExists, unit)
	if not okE or secret(exists) or not exists then
		return false
	end
	local okA, foe = pcall(UnitCanAttack, "player", unit)
	if not okA or secret(foe) or not foe or isDead(unit) then
		return false
	end
	local okP, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
	if okP and plate then
		return false
	end
	if not (ns.Range and ns.Range.Measure) then
		return false
	end
	local okM, lo, hi = pcall(ns.Range.Measure, unit)
	return okM and type(hi) == "number" and not secret(hi) and hi <= 40
end

function Plates.Kick(unit, now)
	now = now or GetTime()
	if now - lastKickAt < 30 then
		return false
	end
	lastKickAt = now
	Plates.kicks = Plates.kicks + 1
	Plates.lastKick = ("%s at %.0f"):format(tostring(unit), now)
	reassert(true)
	setCVar("nameplateShowEnemies", "0")
	local function back()
		if on() then
			setCVar("nameplateShowEnemies", "1")
		end
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0.1, back)
	else
		back()
	end
	return true
end

-- In some zones (Winterspring, Mount Hyjal) the game keeps slipping back to
-- short plates, many times an hour, while the setting still reads 60. Typing
-- the distance in again fixes it, so do that quietly every 10 seconds out of
-- combat: 59, then 60 a moment later (a real change, so the game takes it in).
-- Enemy plates stay on, so nothing flickers.
Plates.nudges = 0
Plates.NUDGE_EVERY = 10
local nudgeIn = Plates.NUDGE_EVERY
function Plates.Nudge()
	if not on() or inCombat() or ns.GAME ~= "forever" or Plates.reachRunning then
		return false
	end
	local want = HIDDEN.nameplateMaxDistance
	if not want then
		return false
	end
	Plates.nudges = Plates.nudges + 1
	setCVar("nameplateMaxDistance", tostring((tonumber(want) or 60) - 1))
	local function back()
		setCVar("nameplateMaxDistance", want)
	end
	if C_Timer and C_Timer.After then
		C_Timer.After(0.1, back)
	else
		back()
	end
	return true
end

-- /rcr platereach: how far does the game really hand out plates? The yards
-- readout can't measure past 35 on WoW Forever (no range check goes further),
-- so count instead: enemy plates with the distance set to 30, 40, 50 and 60,
-- a second and a half each. More plates at 60 than at 40 means the game shows
-- them past 40. Stand still, out of combat, with mobs all around.
local function countPlates()
	local n = 0
	if type(C_NamePlate) ~= "table" or not C_NamePlate.GetNamePlates then
		return 0
	end
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		-- the plate's unit can come hidden: try the unit frame's, and count the
		-- plate anyway when neither can be read (it was counting none)
		local u = plate.namePlateUnitToken
		if (type(u) ~= "string" or secret(u)) and type(plate.UnitFrame) == "table" then
			u = plate.UnitFrame.unit
		end
		if type(u) ~= "string" or secret(u) then
			n = n + 1
		else
			local foe = hostileUnit(u)
			if (secret(foe) or foe) and not isDead(u) then
				n = n + 1
			end
		end
	end
	return n
end
Plates.CountPlates = countPlates
Plates.REACH_STEPS = { 30, 40, 50, 60 }
function Plates.ReachTest(done)
	local say = ns.Print or print
	if inCombat() then
		say("platereach needs you out of combat.")
		return false
	end
	if not (C_Timer and C_Timer.After) then
		return false
	end
	local want = HIDDEN.nameplateMaxDistance or "60"
	local counts, i = {}, 0
	Plates.reachRunning = true
	say("platereach: stand still for 6 seconds...")
	local step
	step = function()
		if i > 0 then
			counts[i] = countPlates()
		end
		i = i + 1
		local yd = Plates.REACH_STEPS[i]
		if yd and not inCombat() then
			setCVar("nameplateMaxDistance", tostring(yd))
			C_Timer.After(1.5, step)
			return
		end
		Plates.reachRunning = nil
		setCVar("nameplateMaxDistance", want)
		local parts = {}
		for k, n in ipairs(counts) do
			parts[#parts + 1] = ("%d yd: %d"):format(Plates.REACH_STEPS[k], n)
		end
		say("enemy plates with the distance set to " .. table.concat(parts, ", "))
		local at40, at60 = counts[2], counts[4]
		if at40 and at60 then
			if at60 > at40 then
				say("the game shows plates past 40 yards here, so the range is working.")
			elseif at40 > 0 then
				say("no extra plates past 40 yards: either no mobs that far, or the game stops at about 40 here. Try again with mobs 45-55 yards off.")
			else
				say("no enemy plates at all: stand near some mobs and try again.")
			end
		end
		if done then
			done(counts)
		end
	end
	step()
	return true
end

-- /rcr platefix: restart the plates by hand, for when they stop further out
-- than we can measure. Not in combat (the game won't allow it then).
function Plates.Fix()
	local say = ns.Print or print
	if inCombat() then
		say("can't restart nameplates in combat, try again after.")
		return false
	end
	lastKickAt = -1e9
	Plates.Kick("by hand")
	say("nameplates restarted (distance set to 60, enemy plates off and on).")
	return true
end

function Plates.CheckMissing(unit)
	if missingPlate(unit) then
		return Plates.Kick(unit)
	end
	return false
end

frame:SetScript("OnEvent", function(_, event, unit)
	if event == "PLAYER_TARGET_CHANGED" or event == "UPDATE_MOUSEOVER_UNIT" then
		-- give the game a moment to hand the plate out first
		local which = event == "PLAYER_TARGET_CHANGED" and "target" or "mouseover"
		if C_Timer and C_Timer.After then
			C_Timer.After(0.5, function()
				pcall(Plates.CheckMissing, which)
			end)
		else
			pcall(Plates.CheckMissing, which)
		end
		return
	end
	if event == "CVAR_UPDATE" then
		local name = type(unit) == "string" and unit:lower() or ""
		if name == "nameplatemaxdistance" or name == "nameplateshowenemies" or name == "" then
			if C_Timer and C_Timer.After then
				if not reassertAt then
					reassertAt = true
					C_Timer.After(1, reassert)
				end
			else
				reassert()
			end
		end
		return
	end
	if event == "NAME_PLATE_UNIT_REMOVED" then
		if type(C_NamePlate) == "table" and C_NamePlate.GetNamePlateForUnit then
			local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
			if ok and plate then
				pcall(clearPlate, plate)
			end
		end
		return
	end
	if event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
		-- a mob on a plate died (or changed sides): recolor its name, drop its yards
		if type(unit) ~= "string" or secret(unit) or not unit:find("^nameplate") then
			return
		end
		if type(C_NamePlate) == "table" and C_NamePlate.GetNamePlateForUnit then
			local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
			if ok and type(plate) == "table" and plate.rcrName and plate.rcrName:IsShown() then
				local r, g, b = nameColor(unit)
				pcall(plate.rcrName.SetTextColor, plate.rcrName, r, g, b)
				if isDead(unit) and plate.rcrYards then
					plate.rcrYards:Hide()
				end
			end
		end
		return
	end
	if event == "NAME_PLATE_UNIT_ADDED" then
		if type(C_NamePlate) == "table" and C_NamePlate.GetNamePlateForUnit then
			local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, unit)
			if ok and plate then
				plate.rcrLevelFresh = true -- a new mob: don't keep the old level
				-- plates are reused, so always set the bar one way or the other
				pcall(styleBar, plate, on() and hostileUnit(unit), unit)
			end
		end
		return
	end
	if event == "PLAYER_ENTERING_WORLD" then
		Plates.SyncShared()
	end
	if event == "PLAYER_ENTERING_WORLD" or pending then
		Plates.Apply()
	end
	if event == "PLAYER_ENTERING_WORLD" and C_Timer and C_Timer.After then
		C_Timer.After(5, function()
			reassert(true)
		end)
		C_Timer.After(15, function()
			reassert(true)
		end)
	end
	if event == "PLAYER_ENTERING_WORLD" and ns.db and not ns.db.platesTip and Plates.Blind() and ns.Print then
		ns.db.platesTip = true
		ns.Print(ns.T("PLATES_TIP"))
	end
end)

-- Nameplate addons (ElvUI and the like) style their plates after this event
-- and may reset a bar; check every half second while the option is on.
local elapsedSince, wasOn = 0, false
frame:SetScript("OnUpdate", function(_, elapsed)
	elapsedSince = elapsedSince + elapsed
	if elapsedSince < 0.5 then
		return
	end
	nudgeIn = nudgeIn - elapsedSince
	if nudgeIn <= 0 then
		nudgeIn = Plates.NUDGE_EVERY
		Plates.Nudge()
	end
	elapsedSince = 0
	local now = on()
	if now or wasOn then
		restyleAll()
	end
	wasOn = now
end)

-- Blizzard's nameplate code can reset a bar's look (target changes, health
-- updates); put the hidden look back right after it does.
if hooksecurefunc and type(CompactUnitFrame_UpdateAll) == "function" then
	hooksecurefunc("CompactUnitFrame_UpdateAll", function(uf)
		if on() and uf and type(uf.unit) == "string" and uf.unit:find("^nameplate") then
			local hostile = hostileUnit(uf.unit)
			if secret(hostile) or hostile then
				fade(uf.healthBar or uf.HealthBar, hostile)
			end
		end
	end)
end
