local addonName, ns = ...

-- Seal twist tracker (WoW Forever Paladin): pops up once you have Unsealed
-- Wrath. Shows the seal you have, the echoes it has stored (from your swings),
-- and "SWAP" on the swing to change seal. It has its own lock bar: unlocked,
-- drag it by the bar and change the twist pattern; locked, only the tracker
-- shows. /rcr twist turns it off and on.
ns.Twist = ns.Twist or {}
local W = ns.Twist

local UNSEALED_WRATH = 1310735
-- the Echo aura each seal stores (Crusader has none in WoW Forever)
local ECHO_OF_SEAL = {
	SealCommand = 1311703, SealRighteousness = 1311704, SealFury = 1311701,
	SealJustice = 1311705, SealLight = 1328198, SealWisdom = 1328206,
}
local OTHER = { SealCommand = "SealRighteousness", SealRighteousness = "SealCommand" }
local SEAL_LABEL = {
	SealCommand = "Command", SealRighteousness = "Righteousness", SealFury = "Fury",
	SealJustice = "Justice", SealLight = "Light", SealWisdom = "Wisdom", SealCrusader = "Crusader",
}
-- pip color for each seal's echoes
local PIP_COLOR = {
	SealCommand = { 0.35, 0.65, 1 }, SealRighteousness = { 1, 0.85, 0.2 },
	SealWisdom = { 0.3, 0.55, 1 }, SealLight = { 1, 1, 0.75 },
	SealJustice = { 0.75, 0.45, 1 }, SealFury = { 1, 0.35, 0.2 },
}

local function call(fn, ...)
	if not fn then
		return nil
	end
	local ok, a, b = pcall(fn, ...)
	if ok then
		return a, b
	end
	return nil
end

-- ns.CLASSTOKEN is only filled in by the buff reminders, which skip that step
-- right after a reload when your buffs are hidden (battlegrounds, combat). Ask
-- for the class directly so the tracker doesn't depend on it.
local function classToken()
	local token = ns.CLASSTOKEN
	if not token and ns.ClassToken then
		token = call(ns.ClassToken)
	end
	if not token then
		local _, file = call(UnitClass, "player")
		token = file
	end
	if type(token) == "string" and not (issecretvalue and issecretvalue(token)) then
		return token
	end
	return nil
end

function W.Specced()
	if classToken() ~= "PALADIN" or ns.GAME ~= "forever" then
		return false
	end
	if IsPlayerSpell and call(IsPlayerSpell, UNSEALED_WRATH) == true then
		return true
	end
	return ns.API and ns.API.Known and ns.API.Known(UNSEALED_WRATH) == true or false
end

function W.Enabled()
	return not (ns.db and ns.db.showTwist == false)
end

local frame

local function seal(key)
	return ns.Spell and ns.Spell.Paladin and ns.Spell.Paladin[key]
end

local function savePos()
	local point, _, rel, x, y = frame:GetPoint(1)
	ns.db.twistPos = { point or "CENTER", rel or "CENTER", x or 0, y or 0 }
end

local function placeFromDb()
	frame:ClearAllPoints()
	local p = ns.db and ns.db.twistPos
	if type(p) == "table" then
		frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
	else
		frame:SetPoint("CENTER", UIParent, "CENTER", 0, -180)
	end
end

local function applyLock()
	local locked = ns.db.twistLocked ~= false
	frame.bar:SetShown(not locked)
	frame.grip:SetShown(not locked)
	frame.patternButton:ClearAllPoints()
	frame.patternButton:SetPoint("BOTTOMRIGHT", locked and -3 or -16, 3)
	frame.lockText:SetText(locked and "Unlock" or "Lock")
end

local function build()
	local f = CreateFrame("Frame", "RCRotationsTwist", UIParent, "BackdropTemplate")
	local sz = ns.db and ns.db.twistSize
	f:SetSize(type(sz) == "table" and sz[1] or 150, type(sz) == "table" and sz[2] or 46)
	f:SetResizable(true)
	if f.SetResizeBounds then
		pcall(f.SetResizeBounds, f, 110, 30, 320, 90)
	else
		pcall(f.SetMinResize, f, 110, 30)
		pcall(f.SetMaxResize, f, 320, 90)
	end
	f:SetFrameStrata("MEDIUM")
	f:SetMovable(true)
	f:SetClampedToScreen(true)
	f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	f:SetBackdropColor(0, 0, 0, 0.55)
	f:SetBackdropBorderColor(0.8, 0.62, 0.15, 0.9)

	-- the seal you have
	local icon = f:CreateTexture(nil, "ARTWORK")
	icon:SetSize(38, 38)
	icon:SetPoint("LEFT", 4, 0)
	icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.icon = icon

	local name = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 6, -1)
	f.name = name

	-- three echo pips
	f.pips = {}
	for i = 1, 3 do
		local p = f:CreateTexture(nil, "ARTWORK")
		p:SetSize(16, 10)
		p:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 6 + (i - 1) * 20, 2)
		p:SetColorTexture(0.25, 0.25, 0.25, 1)
		f.pips[i] = p
	end

	local swap = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
	swap:SetPoint("RIGHT", -8, 0)
	swap:SetTextColor(0.3, 1, 0.3)
	f.swap = swap

	-- the pattern (3/1, 3/3, 2/1): click it to switch, locked or not
	local patBtn = CreateFrame("Button", nil, f, "BackdropTemplate")
	patBtn:SetSize(30, 16)
	patBtn:SetPoint("BOTTOMRIGHT", -3, 3)
	patBtn:SetFrameLevel(f:GetFrameLevel() + 3)
	patBtn:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	patBtn:SetBackdropColor(0.12, 0.1, 0.06, 0.9)
	patBtn:SetBackdropBorderColor(0.8, 0.62, 0.15, 0.8)
	local pattern = patBtn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
	pattern:SetPoint("CENTER")
	pattern:SetTextColor(1, 0.85, 0.3)
	patBtn:RegisterForClicks("LeftButtonUp")
	patBtn:SetScript("OnClick", function()
		W.CyclePattern()
	end)
	patBtn:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(1, 0.85, 0.3, 1)
		if GameTooltip then
			GameTooltip:SetOwner(self, "ANCHOR_TOP")
			GameTooltip:SetText("Twist pattern", 1, 0.82, 0)
			GameTooltip:AddLine("Swings on Command / swings on Righteousness.", 1, 1, 1)
			GameTooltip:AddLine("Click to switch: 3/1 (WoWSims) > 3/3 (levelling) > 2/1 (end game)", 0.7, 0.7, 0.7, true)
			GameTooltip:Show()
		end
	end)
	patBtn:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(0.8, 0.62, 0.15, 0.8)
		if GameTooltip then
			GameTooltip:Hide()
		end
	end)
	f.pattern = pattern
	f.patternButton = patBtn

	-- the lock bar: drag handle + pattern + lock button, shown while unlocked
	local bar = CreateFrame("Frame", nil, f, "BackdropTemplate")
	bar:SetHeight(18)
	bar:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 2)
	bar:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", 0, 2)
	bar:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
	bar:SetBackdropColor(0.12, 0.1, 0.06, 0.95)
	bar:SetBackdropBorderColor(0.8, 0.62, 0.15, 1)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function()
		f:StartMoving()
	end)
	bar:SetScript("OnDragStop", function()
		f:StopMovingOrSizing()
		savePos()
	end)
	local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
	title:SetPoint("LEFT", 6, 0)
	title:SetText("Seal twist")
	f.bar = bar

	local function smallButton(text, w)
		local b = CreateFrame("Button", nil, bar)
		b:SetSize(w, 16)
		local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
		fs:SetPoint("CENTER")
		fs:SetText(text)
		b.text = fs
		return b
	end
	local lock = smallButton("Lock", 44)
	lock:SetPoint("RIGHT", -4, 0)
	lock:SetScript("OnClick", function()
		ns.db.twistLocked = not (ns.db.twistLocked ~= false)
		applyLock()
	end)
	f.lockText = lock.text
	local pat = smallButton("3/1", 34)
	pat:SetPoint("RIGHT", lock, "LEFT", -4, 0)
	pat:SetScript("OnClick", function()
		W.CyclePattern()
	end)
	f.patButton = pat

	-- resize grip (bottom-right corner, while unlocked): drag to make it
	-- narrower / wider / taller; everything inside follows the size
	local grip = CreateFrame("Button", nil, f)
	grip:SetSize(14, 14)
	grip:SetPoint("BOTTOMRIGHT", 0, 0)
	grip:SetFrameLevel(f:GetFrameLevel() + 5)
	local gt = grip:CreateTexture(nil, "OVERLAY")
	gt:SetAllPoints()
	gt:SetTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
	grip:SetScript("OnMouseDown", function()
		f:StartSizing("BOTTOMRIGHT")
	end)
	grip:SetScript("OnMouseUp", function()
		f:StopMovingOrSizing()
		ns.db.twistSize = { math.floor(f:GetWidth() + 0.5), math.floor(f:GetHeight() + 0.5) }
		savePos()
	end)
	f.grip = grip

	local function layout()
		local w, h = f:GetWidth(), f:GetHeight()
		local isz = math.max(16, h - 8)
		f.icon:SetSize(isz, isz)
		local room = w - isz - 14 - 30 -- leave room for SWAP / pattern on the right
		local pw = math.max(6, math.min(16, math.floor((room - 8) / 3)))
		local ph = math.max(4, math.floor(isz / 4))
		for i, p in ipairs(f.pips) do
			p:SetSize(pw, ph)
			p:ClearAllPoints()
			p:SetPoint("BOTTOMLEFT", f.icon, "BOTTOMRIGHT", 6 + (i - 1) * (pw + 4), 2)
		end
		f.name:SetWidth(math.max(20, w - isz - 16))
		f.name:SetWordWrap(false)
	end
	f:SetScript("OnSizeChanged", layout)
	f.layout = layout
	layout()

	f:Hide()
	return f
end

function W.Frame()
	return frame
end

function W.CyclePattern()
	local list = ns.API.TWIST_PATTERNS
	local _, _, now = ns.API.TwistPattern()
	local nextOne = list[1]
	for i, p in ipairs(list) do
		if p == now then
			nextOne = list[i % #list + 1]
		end
	end
	ns.db.twistPattern = nextOne
	if ns.Print then
		ns.Print("seal twist pattern: " .. nextOne .. " (Command swings / Righteousness swings)")
	end
	if ns.InvalidateTick then
		ns.InvalidateTick()
	end
	W.Refresh()
end

function W.Unlock()
	if not frame then
		return
	end
	ns.db.twistLocked = false
	applyLock()
end

-- /rcr twist debug: which condition is keeping the tracker hidden
function W.Debug()
	local function yn(v) return v and "yes" or "NO" end
	local out = {}
	local function add(fmt, ...) out[#out + 1] = fmt:format(...) end
	local cur, at = nil, nil
	if ns.API and ns.API.CurrentSeal then
		cur, at = ns.API.CurrentSeal()
	end
	local spec = false
	if IsPlayerSpell then
		spec = call(IsPlayerSpell, UNSEALED_WRATH) == true
	end
	add("class token: %s (ns.CLASSTOKEN=%s, need PALADIN)  |  game: %s (need forever)", tostring(classToken()), tostring(ns.CLASSTOKEN), tostring(ns.GAME))
	add("Unsealed Wrath known: IsPlayerSpell=%s  API.Known=%s  => Specced=%s",
		tostring(spec), tostring(ns.API and ns.API.Known and ns.API.Known(UNSEALED_WRATH)), yn(W.Specced()))
	add("tracker enabled (showTwist ~= false): %s", yn(W.Enabled()))
	add("current seal (from your casts): %s%s", tostring(cur), at and (" cast %.0fs ago"):format(GetTime() - at) or "")
	add("hide when no seal: %s  => hidden for that reason: %s",
		tostring(ns.db and ns.db.twistHideNoSeal ~= false), yn(ns.db and ns.db.twistHideNoSeal ~= false and not cur))
	local idle = ns.API and ns.API.ShouldHideIdle and ns.API.ShouldHideIdle()
	add("HUD idle-hide (dead/mounted/eating/town): %s", tostring(idle))
	add("preview: %s  unlocked: %s", tostring(W.preview), tostring(ns.db and ns.db.twistLocked == false))
	add("frame built: %s  shown: %s", yn(frame ~= nil), frame and tostring(frame:IsShown()) or "n/a")
	if frame then
		local p, _, rp, x, y = frame:GetPoint()
		add("frame position: %s %s %.0f,%.0f  scale %.2f  alpha %.2f", tostring(p), tostring(rp), x or 0, y or 0,
			frame:GetScale(), frame:GetAlpha())
	end
	return out
end

function W.Refresh()
	if not (ns.db and ns.API) then
		return
	end
	local want = W.Enabled() and (W.Specced() or W.preview)
	if not want then
		if frame then
			frame:Hide()
		end
		return
	end
	local current = ns.API.CurrentSeal and ns.API.CurrentSeal()
	-- hidden like the HUD (dead, mounted, eating, in town) when that option is
	-- on, and (option, on by default) while no seal is up; never while you're
	-- placing it (preview or unlocked)
	local placing = W.preview or (ns.db.twistLocked == false)
	if not placing then
		local idle = ns.API.ShouldHideIdle and ns.API.ShouldHideIdle()
		if idle or (ns.db.twistHideNoSeal ~= false and not current) then
			if frame then
				frame:Hide()
			end
			return
		end
	end
	if not frame then
		frame = build()
		placeFromDb()
		applyLock()
	end
	frame:Show()
	applyLock()
	local cmd, sor, name = ns.API.TwistPattern()
	frame.pattern:SetText(name)
	frame.patButton.text:SetText(name)
	if W.preview and not W.Specced() then
		-- preview before you have Unsealed Wrath: a made-up moment, so you can
		-- place and look at the tracker (2 Command echoes, then SWAP flashing)
		local t = GetTime and GetTime() or 0
		local phase = math.floor(t / 1.5) % 4
		frame.icon:SetTexture(seal("SealCommand") and C_Spell and C_Spell.GetSpellTexture and call(C_Spell.GetSpellTexture, seal("SealCommand")) or 134400)
		frame.icon:SetDesaturated(false)
		frame.name:SetText("Command (preview)")
		for i, p in ipairs(frame.pips) do
			p:SetShown(i <= cmd)
			p:SetColorTexture(i <= phase and 0.35 or 0.25, i <= phase and 0.65 or 0.25, i <= phase and 1 or 0.25, 1)
		end
		frame.swap:SetTextColor(0.3, 1, 0.3)
		frame.swap:SetText(phase >= cmd and "SWAP" or "")
		return
	end
	local id = current and seal(current)
	if id then
		local tex = C_Spell and C_Spell.GetSpellTexture and call(C_Spell.GetSpellTexture, id)
		frame.icon:SetTexture(tex or 134400)
		frame.icon:SetDesaturated(false)
		frame.name:SetText(SEAL_LABEL[current] or (ns.API.SpellName(id) or ""))
	else
		frame.icon:SetTexture(seal("SealCommand") and C_Spell and C_Spell.GetSpellTexture and call(C_Spell.GetSpellTexture, seal("SealCommand")) or 134400)
		frame.icon:SetDesaturated(true)
		frame.name:SetText("No seal")
	end
	-- echoes stored, out of the swings the pattern wants on this seal
	-- Command and Righteousness follow the twist pattern; any other seal
	-- (Wisdom, Light, Justice, Fury) shows its echoes out of the full 3
	local echoId = current and ECHO_OF_SEAL[current]
	local stacks = echoId and ns.API.EchoStacks(echoId) or 0
	local twistSeal = OTHER[current] ~= nil
	local goal = current == "SealRighteousness" and sor or (current == "SealCommand" and cmd or 3)
	local col = PIP_COLOR[current] or PIP_COLOR.SealCommand
	for i, p in ipairs(frame.pips) do
		p:SetShown(echoId ~= nil and i <= math.max(goal, 1))
		if i <= stacks then
			p:SetColorTexture(col[1], col[2], col[3], 1)
		else
			p:SetColorTexture(0.25, 0.25, 0.25, 1)
		end
	end
	if id and current and not echoId then
		frame.name:SetText((SEAL_LABEL[current] or "") .. " (no echoes)")
	end
	-- the swing to change seal: the twist pattern for Command / Righteousness;
	-- for another seal, once all 3 echoes are stored (any different seal
	-- spends them)
	local ready
	if twistSeal then
		local other = OTHER[current]
		ready = seal(other) and ns.API.TwistReady and ns.API.TwistReady(seal(other))
		-- echoes are stored, but the swap follows the rotation (WoWSims' rules:
		-- Judgement first, and stay on Command while Judgement is about to be
		-- ready): SWAP when the main icon shows the seal, NEXT when it's right
		-- behind, WAIT while the rotation holds
		if ready then
			frame.swap:SetText(W.SwapWord(seal(other)))
			return
		end
	elseif echoId then
		ready = stacks >= 3 and ns.API.InCombat and ns.API.InCombat()
	end
	frame.swap:SetTextColor(0.3, 1, 0.3)
	frame.swap:SetText(ready and "SWAP" or "")
end

-- Where the rotation has this seal: SWAP (shown now), NEXT (right behind), WAIT
function W.SwapWord(sealID)
	local q = ns.lastQueue
	local name = sealID and ns.API.SpellName(sealID)
	local word, color = "WAIT", { 0.6, 0.6, 0.6 }
	if ns.db and ns.db.showRotation == false then
		q, word, color = nil, "SWAP", { 0.3, 1, 0.3 } -- no rotation shown: echoes decide
	end
	if type(q) == "table" and type(name) == "string" then
		local shown = 0
		for i = 1, math.min(#q, 3) do
			if not (q.soon and q.soon[q[i]]) then
				shown = shown + 1
				if ns.API.SpellName(q[i]) == name then
					if shown == 1 then
						word, color = "SWAP", { 0.3, 1, 0.3 }
					else
						word, color = "NEXT", { 1, 0.82, 0.2 }
					end
					break
				end
			end
		end
	end
	if frame then
		frame.swap:SetTextColor(color[1], color[2], color[3])
	end
	return word
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
pcall(ev.RegisterEvent, ev, "PLAYER_TALENT_UPDATE")
pcall(ev.RegisterEvent, ev, "LEARNED_SPELL_IN_TAB")
pcall(ev.RegisterEvent, ev, "LEARNED_SPELL_IN_SKILL_LINE")
pcall(ev.RegisterEvent, ev, "CHARACTER_POINTS_CHANGED")
ev:SetScript("OnEvent", function()
	pcall(W.Refresh)
end)
local since = 0
ev:SetScript("OnUpdate", function(_, elapsed)
	since = since + (elapsed or 0)
	if since >= 0.1 then
		since = 0
		pcall(W.Refresh)
	end
end)
