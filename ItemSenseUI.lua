--[[--------------------------------------------------------------------------
	ItemSenseUI.lua — Ultra-Minimal Compact HUD Setup & First-Run Page
	WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--------------------------------------------------------------------------]]

local IS = _G.ItemSense
if not IS then return end

local floor, min, max = math.floor, math.min, math.max
local format = string.format
local tinsert, tsort, tconcat = table.insert, table.sort, table.concat

local WHITE_TEX = "Interface\\Buttons\\WHITE8X8"
local AUTO_ICON = "Interface\\Icons\\INV_Misc_Gear_01"

local function PickHUDFont()
	if _G.ElvUI then
		local E = _G.ElvUI[1]
		if E and E.media and E.media.normFont then return E.media.normFont end
	end
	local probe = UIParent:CreateFontString(nil, "OVERLAY")
	if probe:SetFont("Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf", 11, "") then
		probe:Hide()
		return "Interface\\AddOns\\ElvUI\\Media\\Fonts\\PTSansNarrow.ttf"
	end
	probe:Hide()
	return "Fonts\\ARIALN.TTF"
end

local FONT_PATH = PickHUDFont()

local BACKDROP_SHELL = {
	bgFile   = WHITE_TEX,
	edgeFile = WHITE_TEX,
	tile     = false,
	edgeSize = 1,
	insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

local welcomeFrame = nil
local mainFrame    = nil
local pillFrame    = nil
local activeTab    = "setup"

local BUILD_HAS_CONVERSION = {
	dk_blood = true, dk_frost = true, dk_unholy = true,
	war_arms = true, war_fury = true,
	hun_bm = true, hun_mm = true, hun_sv = true,
	sha_enh = true,
	wlk_aff = true, wlk_dem = true, wlk_des = true,
	mag_arc = true, mag_fir = true, mag_fro = true,
	pri_shad = true,
	dru_bal = true,
	pal_holy = true,
}

-- Shared HUD Primitives (Zero Nested Wireframes) --------------------

local function GetAccentRGB(classFile, buildId)
	if classFile == "PRIEST" then
		if buildId == "pri_shad" then
			return { 0.68, 0.42, 0.98 } -- Vibrant Shadow Violet
		end
		return { 0.96, 0.76, 0.26 } -- Radiant Holy / Disc Gold
	end
	return IS.CLASS_RGB[classFile] or { 0.28, 0.74, 0.98 }
end

local function GetTitleColorCode(classFile, buildId)
	if classFile == "PRIEST" then
		if buildId == "pri_shad" then
			return "|cffc084fc"
		end
		return "|cfff5c84c"
	end
	return IS.CLASS_COLORS[classFile] or "|cff38bdf8"
end

local function SetHUDFont(fs, size)
	fs:SetFont(FONT_PATH, size, "")
	fs:SetShadowOffset(1, -1)
	fs:SetShadowColor(0, 0, 0, 0.85)
end

local function ApplyHUDShell(frame)
	frame:SetBackdrop(BACKDROP_SHELL)
	frame:SetBackdropColor(0.045, 0.048, 0.062, 0.97)
	frame:SetBackdropBorderColor(0.14, 0.15, 0.19, 1)

	-- Subtle vertical depth canvas (eliminates dead flat gray)
	local grad = frame:CreateTexture(nil, "BACKGROUND")
	grad:SetPoint("TOPLEFT", 1, -1)
	grad:SetPoint("BOTTOMRIGHT", -1, 1)
	grad:SetTexture(WHITE_TEX)
	grad:SetGradientAlpha("VERTICAL", 0.032, 0.034, 0.046, 0.95, 0.072, 0.076, 0.098, 0.95)

	-- Soft ambient accent wash at top 38px
	local glow = frame:CreateTexture(nil, "BORDER")
	glow:SetHeight(38)
	glow:SetPoint("TOPLEFT", 1, -1)
	glow:SetPoint("TOPRIGHT", -1, -1)
	glow:SetTexture(WHITE_TEX)
	frame._topGlow = glow

	-- Razor 1px accent hairline at very top
	local stripe = frame:CreateTexture(nil, "OVERLAY")
	stripe:SetHeight(1)
	stripe:SetPoint("TOPLEFT", 1, -1)
	stripe:SetPoint("TOPRIGHT", -1, -1)
	stripe:SetTexture(WHITE_TEX)
	frame.stripe = stripe
end

local function TintShell(frame, rgb)
	if frame.stripe then
		frame.stripe:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.90)
	end
	if frame._topGlow then
		frame._topGlow:SetGradientAlpha("VERTICAL", rgb[1], rgb[2], rgb[3], 0.0, rgb[1], rgb[2], rgb[3], 0.14)
	end
end

local function AddHairline(parent, yOff, padX)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", padX or 0, yOff)
	line:SetPoint("TOPRIGHT", -(padX or 0), yOff)
	line:SetTexture(WHITE_TEX)
	line:SetVertexColor(1, 1, 1, 0.06)
	return line
end

local function GetTreeIcon(treeIdx)
	if treeIdx and GetTalentTabInfo then
		local _, icon = GetTalentTabInfo(treeIdx)
		if icon and icon ~= "" then return icon end
	end
	return AUTO_ICON
end

local function GetClassBuilds()
	local ts = IS:GetTalentState()
	return IS.BUILDS_BY_CLASS[ts.classFile] or IS.BUILDS_BY_CLASS["WARRIOR"]
end

-- Borderless Ghost Close Button
local function MakeGhostClose(parent, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(20, 20)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(b)
	bg:SetTexture(WHITE_TEX)
	bg:SetVertexColor(0.85, 0.22, 0.24, 0)
	b._bg = bg

	local fs = b:CreateFontString(nil, "OVERLAY")
	SetHUDFont(fs, 13)
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText("×")
	fs:SetTextColor(0.55, 0.58, 0.66)
	b.fs = fs

	b:SetScript("OnEnter", function(self)
		self._bg:SetVertexColor(0.85, 0.22, 0.24, 0.24)
		self.fs:SetTextColor(1, 0.55, 0.55)
	end)
	b:SetScript("OnLeave", function(self)
		self._bg:SetVertexColor(0.85, 0.22, 0.24, 0)
		self.fs:SetTextColor(0.55, 0.58, 0.66)
	end)
	b:SetScript("OnClick", onClick)
	return b
end

-- Borderless Ghost Text Action Button
local function MakeGhostBtn(parent, w, h, label, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	local bg = b:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(b)
	bg:SetTexture(WHITE_TEX)
	bg:SetVertexColor(1, 1, 1, 0.04)
	b._bg = bg

	local fs = b:CreateFontString(nil, "OVERLAY")
	SetHUDFont(fs, 10.5)
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText(label)
	fs:SetTextColor(0.76, 0.79, 0.85)
	b.fs = fs

	b:SetScript("OnEnter", function(self)
		self._bg:SetVertexColor(1, 1, 1, 0.11)
		self.fs:SetTextColor(1, 1, 1)
	end)
	b:SetScript("OnLeave", function(self)
		if self._accentRGB then
			local r, g, c = self._accentRGB[1], self._accentRGB[2], self._accentRGB[3]
			self._bg:SetVertexColor(r, g, c, 0.18)
			self.fs:SetTextColor(0.98, 0.98, 1)
		else
			self._bg:SetVertexColor(1, 1, 1, 0.04)
			self.fs:SetTextColor(0.76, 0.79, 0.85)
		end
	end)
	b:SetScript("OnClick", onClick)
	return b
end

-- Ultra-minimal borderless inline toggle pair (no outer wireframe box!)
local function MakeInlinePair(parent, w1, w2, h, leftLabel, rightLabel, onLeft, onRight)
	local wrap = CreateFrame("Frame", nil, parent)
	wrap:SetSize(w1 + w2 + 2, h)

	local bg = wrap:CreateTexture(nil, "BACKGROUND")
	bg:SetAllPoints(wrap)
	bg:SetTexture(WHITE_TEX)
	bg:SetVertexColor(0, 0, 0, 0.32)

	local function MakeSide(w, label, xOff, cb)
		local b = CreateFrame("Button", nil, wrap)
		b:SetSize(w, h)
		b:SetPoint("LEFT", xOff, 0)
		local fill = b:CreateTexture(nil, "BACKGROUND")
		fill:SetAllPoints(b)
		fill:SetTexture(WHITE_TEX)
		fill:SetVertexColor(1, 1, 1, 0)
		b._fill = fill

		local ul = b:CreateTexture(nil, "OVERLAY")
		ul:SetHeight(2)
		ul:SetPoint("BOTTOMLEFT", 2, 0)
		ul:SetPoint("BOTTOMRIGHT", -2, 0)
		ul:SetTexture(WHITE_TEX)
		ul:Hide()
		b._ul = ul

		local fs = b:CreateFontString(nil, "OVERLAY")
		SetHUDFont(fs, 10.5)
		fs:SetPoint("CENTER", 0, 1)
		fs:SetText(label)
		b.fs = fs

		b:SetScript("OnEnter", function(self)
			if not self._on then self._fill:SetVertexColor(1, 1, 1, 0.10); self.fs:SetTextColor(1, 1, 1) end
		end)
		b:SetScript("OnLeave", function(self)
			if not self._on then self._fill:SetVertexColor(1, 1, 1, 0.03); self.fs:SetTextColor(0.74, 0.78, 0.85) end
		end)
		b:SetScript("OnClick", cb)
		return b
	end

	local bL = MakeSide(w1, leftLabel, 0, onLeft)
	local bR = MakeSide(w2, rightLabel, w1 + 2, onRight)

	wrap.SetActive = function(_, isLeft, rgb)
		local r, g, c = rgb[1], rgb[2], rgb[3]
		local function style(b, on)
			b._on = on
			if on then
				b._fill:SetVertexColor(r, g, c, 0.24)
				b._ul:SetVertexColor(r, g, c, 1.0)
				b._ul:Show()
				b.fs:SetTextColor(1, 1, 1)
			else
				b._fill:SetVertexColor(1, 1, 1, 0.03)
				b._ul:Hide()
				b.fs:SetTextColor(0.74, 0.78, 0.85)
			end
		end
		style(bL, isLeft)
		style(bR, not isLeft)
	end
	return wrap
end

-- Borderless Compact Spec Chip (full-color icon + name, crisp accent when active)
local function MakeBuildChip(parent, w, h, buildId, title, subtitle, iconTex, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b._buildId = buildId

	local fill = b:CreateTexture(nil, "BACKGROUND")
	fill:SetAllPoints(b)
	fill:SetTexture(WHITE_TEX)
	fill:SetVertexColor(1, 1, 1, 0.05)
	b._fill = fill

	local leftBar = b:CreateTexture(nil, "OVERLAY")
	leftBar:SetWidth(2)
	leftBar:SetPoint("TOPLEFT", 0, 0)
	leftBar:SetPoint("BOTTOMLEFT", 0, 0)
	leftBar:SetTexture(WHITE_TEX)
	leftBar:Hide()
	b.leftBar = leftBar

	local bar = b:CreateTexture(nil, "OVERLAY")
	bar:SetHeight(2)
	bar:SetPoint("BOTTOMLEFT", 0, 0)
	bar:SetPoint("BOTTOMRIGHT", 0, 0)
	bar:SetTexture(WHITE_TEX)
	bar:Hide()
	b.accentBar = bar

	local ic = b:CreateTexture(nil, "ARTWORK")
	ic:SetSize(20, 20)
	ic:SetPoint("LEFT", 7, 0)
	ic:SetTexture(iconTex or AUTO_ICON)
	ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon = ic

	local t1 = b:CreateFontString(nil, "OVERLAY")
	SetHUDFont(t1, 11)
	t1:SetPoint("TOPLEFT", ic, "TOPRIGHT", 7, 1)
	t1:SetPoint("RIGHT", -4, 0)
	t1:SetJustifyH("LEFT")
	t1:SetText(title)
	b.t1 = t1

	local t2 = b:CreateFontString(nil, "OVERLAY")
	SetHUDFont(t2, 9)
	t2:SetPoint("BOTTOMLEFT", ic, "BOTTOMRIGHT", 7, -1)
	t2:SetPoint("RIGHT", -4, 0)
	t2:SetJustifyH("LEFT")
	t2:SetTextColor(0.62, 0.66, 0.74)
	t2:SetText(subtitle)
	b.t2 = t2

	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		if not self._selected then
			self._fill:SetVertexColor(1, 1, 1, 0.12)
			self.t1:SetTextColor(1, 1, 1)
			self.icon:SetAlpha(1.0)
		end
	end)
	b:SetScript("OnLeave", function(self)
		if not self._selected then
			self._fill:SetVertexColor(1, 1, 1, 0.05)
			self.t1:SetTextColor(0.84, 0.87, 0.92)
			self.icon:SetAlpha(0.92)
		end
	end)
	return b
end

local function StyleBuildChip(card, selected, rgb)
	card._selected = selected
	card.icon:SetDesaturated(false)
	if selected then
		card._fill:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.22)
		card.leftBar:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
		card.leftBar:Show()
		card.accentBar:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.95)
		card.accentBar:Show()
		card.t1:SetTextColor(1, 1, 1)
		card.t2:SetTextColor(rgb[1] * 0.75 + 0.25, rgb[2] * 0.75 + 0.25, rgb[3] * 0.75 + 0.25)
		card.icon:SetAlpha(1.0)
	else
		card._fill:SetVertexColor(1, 1, 1, 0.05)
		card.leftBar:Hide()
		card.accentBar:Hide()
		card.t1:SetTextColor(0.84, 0.87, 0.92)
		card.t2:SetTextColor(0.58, 0.62, 0.70)
		card.icon:SetAlpha(0.92)
	end
end

local function LayoutBuildChips(parent, startY, totalW, targetList)
	local builds = GetClassBuilds()
	local items = {
		{ id = "AUTO", title = "Auto-Detect", sub = "Active tree", icon = AUTO_ICON },
	}
	for _, b in ipairs(builds) do
		tinsert(items, { id = b.id, title = b.name, sub = b.role, icon = GetTreeIcon(b.tree) })
	end

	local cols = 2
	local gapX, gapY = 6, 4
	local cardW = floor((totalW - gapX) / cols)
	local cardH = 30

	for i, it in ipairs(items) do
		local cIdx = (i - 1) % cols
		local rIdx = floor((i - 1) / cols)
		local card = MakeBuildChip(parent, cardW, cardH, it.id, it.title, it.sub, it.icon, function()
			IS:GetConfig().targetBuild = it.id
			IS:RefreshUI()
		end)
		card:SetPoint("TOPLEFT", cIdx * (cardW + gapX), startY - rIdx * (cardH + gapY))
		tinsert(targetList, card)
	end
	local rows = floor((#items + 1) / 2)
	return rows * (cardH + gapY)
end

-- Borderless Smooth Gradient HUD Bar (no outer wireframe box!)
local function MakeHUDBar(parent, w, h)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)

	local track = f:CreateTexture(nil, "BACKGROUND")
	track:SetAllPoints(f)
	track:SetTexture(WHITE_TEX)
	track:SetVertexColor(0, 0, 0, 0.34)

	local fill = f:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 0, 0)
	fill:SetPoint("BOTTOMLEFT", 0, 0)
	fill:SetWidth(1)
	fill:SetTexture(WHITE_TEX)
	f.fill = fill

	local cap = f:CreateTexture(nil, "OVERLAY")
	cap:SetSize(2, h)
	cap:SetPoint("LEFT", 0, 0)
	cap:SetTexture(WHITE_TEX)
	f.cap = cap

	local lFS = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(lFS, 10.5)
	lFS:SetPoint("LEFT", 7, 0)
	lFS:SetTextColor(0.90, 0.92, 0.96)
	f.lFS = lFS

	local rFS = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(rFS, 10.5)
	rFS:SetPoint("RIGHT", -6, 0)
	rFS:SetTextColor(0.86, 0.89, 0.94)
	f.rFS = rFS

	f.SetData = function(self, leftTxt, rightTxt, pct, r, g, b)
		self.lFS:SetText(leftTxt)
		self.rFS:SetText(rightTxt)
		local clamped = max(0, min(1, pct or 0))
		local maxW = max(1, (self:GetWidth() or w))
		if clamped > 0 then
			self.fill:SetWidth(max(2, floor(maxW * clamped)))
			self.fill:SetGradientAlpha("HORIZONTAL", r, g, b, 0.62, r, g, b, 0.24)
			self.fill:Show()
			self.cap:SetVertexColor(r, g, b, 1.0)
			self.cap:Show()
		else
			self.fill:Hide()
			self.cap:SetVertexColor(r, g, b, 0.85)
			self.cap:Show()
		end
	end
	return f
end

-- Draggable Floating Mini Pill --------------------------------------

local function BuildPill()
	if pillFrame then return pillFrame end
	local f = CreateFrame("Button", "ItemSenseMiniPill", UIParent)
	f:SetSize(96, 20)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:RegisterForDrag("LeftButton")
	f:SetBackdrop(BACKDROP_SHELL)
	f:SetBackdropColor(0.05, 0.05, 0.07, 0.92)
	f:SetBackdropBorderColor(0.14, 0.15, 0.19, 1)

	local cfg = IS:GetConfig()
	if cfg.pillPos then
		f:SetPoint(cfg.pillPos.p or "TOP", UIParent, cfg.pillPos.rp or "TOP", cfg.pillPos.x or 115, cfg.pillPos.y or -14)
	else
		f:SetPoint("TOP", UIParent, "TOP", 115, -14)
	end

	local ic = f:CreateTexture(nil, "ARTWORK")
	ic:SetSize(14, 14)
	ic:SetPoint("LEFT", 5, 0)
	ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.icon = ic

	local fs = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(fs, 11)
	fs:SetPoint("LEFT", ic, "RIGHT", 5, 0)
	fs:SetPoint("RIGHT", -5, 0)
	fs:SetJustifyH("LEFT")
	f.fs = fs

	f:SetScript("OnDragStart", function(self) self._drag = true; self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self._drag = false
		local c = IS:GetConfig()
		local p, _, rp, x, y = self:GetPoint()
		c.pillPos = { p = p, rp = rp, x = floor(x + 0.5), y = floor(y + 0.5) }
	end)
	f:SetScript("OnClick", function(self, btn)
		if self._drag then return end
		if btn == "RightButton" then
			local c = IS:GetConfig()
			c.pvpMode = not c.pvpMode
			DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Mode: " .. (c.pvpMode and "|cfffacc15PvP|r" or "|cff4ade80PvE|r"))
			IS:RefreshUI()
		else
			IS:ToggleUI()
		end
	end)
	f:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(0.30, 0.34, 0.42, 1)
		local c = IS:GetConfig()
		local b = IS:GetActiveBuild()
		local ts = IS:GetTalentState()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("ItemSense", 1, 1, 1)
		if b then
			GameTooltip:AddDoubleLine("Build:", GetTitleColorCode(b.class, b.id) .. b.name .. "|r", 0.65, 0.67, 0.72, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("Mode:", c.pvpMode and "|cfffacc15PvP|r" or "|cff4ade80PvE|r", 0.65, 0.67, 0.72, 1, 1, 1)
		GameTooltip:AddDoubleLine("Talents:", c.useRealTalents and format("Actual (Lv%d)", ts.level or 1) or "Assume Lv80", 0.65, 0.67, 0.72, 0.9, 0.9, 0.95)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("|cff9ca3afLeft-Click:|r Setup & Options", 1, 1, 1)
		GameTooltip:AddLine("|cff9ca3afRight-Click:|r PvE / PvP", 1, 1, 1)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(0.14, 0.15, 0.19, 1)
		GameTooltip:Hide()
	end)

	pillFrame = f
	return f
end

-- First-Run Quick Setup Page ----------------------------------------

local function BuildWelcomeFrame()
	if welcomeFrame then return welcomeFrame end
	local W = 408
	local f = CreateFrame("Frame", "ItemSenseWelcomeFrame", UIParent)
	f:SetWidth(W)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
	f:SetFrameStrata("DIALOG")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	ApplyHUDShell(f)
	tinsert(UISpecialFrames, "ItemSenseWelcomeFrame")

	local title = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(title, 13.5)
	title:SetPoint("TOPLEFT", 14, -10)
	title:SetText("|cfffafafaItemSense|r  |cff6b7280Quick Setup|r")

	local closeBtn = MakeGhostClose(f, function()
		IS:GetConfig().setupDone = true
		f:Hide()
	end)
	closeBtn:SetPoint("TOPRIGHT", -8, -7)

	AddHairline(f, -32, 0)

	-- Compact character strip (borderless)
	local idIcon = f:CreateTexture(nil, "ARTWORK")
	idIcon:SetSize(24, 24)
	idIcon:SetPoint("TOPLEFT", 14, -42)
	idIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.idIcon = idIcon

	local idName = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(idName, 12)
	idName:SetPoint("TOPLEFT", idIcon, "TOPRIGHT", 8, 1)
	f.idName = idName

	local idSub = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(idSub, 9.5)
	idSub:SetPoint("BOTTOMLEFT", idIcon, "BOTTOMRIGHT", 8, -1)
	idSub:SetTextColor(0.55, 0.58, 0.66)
	f.idSub = idSub

	local idPts = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(idPts, 10.5)
	idPts:SetPoint("TOPRIGHT", -14, -48)
	idPts:SetTextColor(0.58, 0.62, 0.70)
	f.idPts = idPts

	local s1 = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(s1, 9.5)
	s1:SetPoint("TOPLEFT", 14, -76)
	s1:SetTextColor(0.50, 0.54, 0.62)
	s1:SetText("BUILD")

	f.buildCards = {}
	local holder = CreateFrame("Frame", nil, f)
	holder:SetPoint("TOPLEFT", 14, -92)
	holder:SetSize(W - 28, 120)
	local gridH = LayoutBuildChips(holder, 0, W - 28, f.buildCards)

	local yMode = -92 - gridH - 8
	local segTal = MakeInlinePair(f, 134, 108, 22, "Actual Talents", "Assume Lv80",
		function() IS:GetConfig().useRealTalents = true; IS:RefreshUI() end,
		function() IS:GetConfig().useRealTalents = false; IS:RefreshUI() end
	)
	segTal:SetPoint("TOPLEFT", 14, yMode)
	f.segTal = segTal

	local segMode = MakeInlinePair(f, 60, 60, 22, "PvE", "PvP",
		function() IS:GetConfig().pvpMode = false; IS:RefreshUI() end,
		function() IS:GetConfig().pvpMode = true; IS:RefreshUI() end
	)
	segMode:SetPoint("TOPRIGHT", -14, yMode)
	f.segMode = segMode

	local yFoot = yMode - 34
	AddHairline(f, yFoot + 4, 14)

	local moreBtn = MakeGhostBtn(f, 106, 22, "All Options", function()
		IS:GetConfig().setupDone = true
		f:Hide()
		IS:ToggleUI()
	end)
	moreBtn:SetPoint("TOPLEFT", 14, yFoot - 4)

	local doneBtn = MakeGhostBtn(f, 118, 22, "Save & Start", function()
		IS:GetConfig().setupDone = true
		f:Hide()
		IS:RefreshUI()
	end)
	doneBtn:SetPoint("TOPRIGHT", -14, yFoot - 4)
	f.doneBtn = doneBtn

	f:SetHeight(-yFoot + 36)
	f:Hide()
	welcomeFrame = f
	return f
end

-- Main Ultra-Minimal Compact HUD Window (/is) -----------------------

local function BuildMainFrame()
	if mainFrame then return mainFrame end
	local W = 420
	local f = CreateFrame("Frame", "ItemSenseMainFrame", UIParent)
	f:SetWidth(W)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnShow", function(self) self:Raise() end)
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local c = IS:GetConfig()
		local p, _, rp, x, y = self:GetPoint()
		c.winPos = { p = p, rp = rp, x = floor(x + 0.5), y = floor(y + 0.5) }
	end)
	ApplyHUDShell(f)
	tinsert(UISpecialFrames, "ItemSenseMainFrame")

	local cfg = IS:GetConfig()
	if cfg.winPos then
		f:ClearAllPoints()
		f:SetPoint(cfg.winPos.p or "CENTER", UIParent, cfg.winPos.rp or "CENTER", cfg.winPos.x or 0, cfg.winPos.y or 20)
	end

	-- Compact Single-Row Header: Title + Inline Underline Tabs + Ghost Close
	local title = f:CreateFontString(nil, "OVERLAY")
	SetHUDFont(title, 13.5)
	title:SetPoint("TOPLEFT", 12, -9)
	title:SetText("|cfffafafaItemSense|r")

	local function MakeHeaderTab(label, xOff, w, tabKey)
		local b = CreateFrame("Button", nil, f)
		b:SetSize(w, 28)
		b:SetPoint("TOPLEFT", xOff, -3)
		local fs = b:CreateFontString(nil, "OVERLAY")
		SetHUDFont(fs, 11)
		fs:SetPoint("CENTER", 0, 0)
		fs:SetText(label)
		b.fs = fs
		local ul = b:CreateTexture(nil, "OVERLAY")
		ul:SetHeight(2)
		ul:SetPoint("BOTTOMLEFT", 4, 0)
		ul:SetPoint("BOTTOMRIGHT", -4, 0)
		ul:SetTexture(WHITE_TEX)
		b.ul = ul
		b:SetScript("OnEnter", function(self) if activeTab ~= tabKey then self.fs:SetTextColor(1, 1, 1) end end)
		b:SetScript("OnLeave", function(self) if activeTab ~= tabKey then self.fs:SetTextColor(0.72, 0.76, 0.84) end end)
		b:SetScript("OnClick", function() activeTab = tabKey; IS:RefreshUI() end)
		return b
	end

	f.tabSetup = MakeHeaderTab("Build", 86, 52, "setup")
	f.tabOpts  = MakeHeaderTab("Options", 142, 60, "options")

	local closeBtn = MakeGhostClose(f, function() f:Hide() end)
	closeBtn:SetPoint("TOPRIGHT", -7, -6)

	AddHairline(f, -31, 0)

	local padX = 12
	local contentW = W - (padX * 2)

	-- === TAB 1: BUILD & MATH (Zero Nested Box Wrapper!) ===
	local pSetup = CreateFrame("Frame", nil, f)
	pSetup:SetPoint("TOPLEFT", padX, -39)
	pSetup:SetPoint("BOTTOMRIGHT", -padX, 32)
	f.pSetup = pSetup

	f.buildCards = {}
	local gridH = LayoutBuildChips(pSetup, 0, contentW, f.buildCards)
	local yCtrl = -gridH - 4

	-- Compact Inline Controls (Talents + PvE/PvP)
	local segTal = MakeInlinePair(pSetup, 134, 108, 22, "Actual Talents", "Assume Lv80",
		function() IS:GetConfig().useRealTalents = true; IS:RefreshUI() end,
		function() IS:GetConfig().useRealTalents = false; IS:RefreshUI() end
	)
	segTal:SetPoint("TOPLEFT", 0, yCtrl)
	f.segTal = segTal

	local segMode = MakeInlinePair(pSetup, 66, 66, 22, "PvE", "PvP",
		function() IS:GetConfig().pvpMode = false; IS:RefreshUI() end,
		function() IS:GetConfig().pvpMode = true; IS:RefreshUI() end
	)
	segMode:SetPoint("TOPRIGHT", 0, yCtrl)
	f.segMode = segMode

	local yInfo = yCtrl - 30
	AddHairline(pSetup, yInfo + 4, 0)

	-- Active Spec Summary Row
	local cTitle = pSetup:CreateFontString(nil, "OVERLAY")
	SetHUDFont(cTitle, 11.5)
	cTitle:SetPoint("TOPLEFT", 0, yInfo - 2)
	f.cTitle = cTitle

	local cSub = pSetup:CreateFontString(nil, "OVERLAY")
	SetHUDFont(cSub, 10)
	cSub:SetPoint("TOPRIGHT", 0, yInfo - 3)
	cSub:SetTextColor(0.54, 0.57, 0.64)
	f.cSub = cSub

	-- Cap Readiness Bars (2 side-by-side borderless gradient bars)
	local halfBarW = floor((contentW - 6) / 2)
	f.capBar1 = MakeHUDBar(pSetup, halfBarW, 17)
	f.capBar1:SetPoint("TOPLEFT", 0, yInfo - 22)
	f.capBar2 = MakeHUDBar(pSetup, halfBarW, 17)
	f.capBar2:SetPoint("TOPRIGHT", 0, yInfo - 22)

	-- Talent Status Line
	local talFS = pSetup:CreateFontString(nil, "OVERLAY")
	SetHUDFont(talFS, 10)
	talFS:SetPoint("TOPLEFT", 0, yInfo - 45)
	talFS:SetPoint("TOPRIGHT", 0, yInfo - 45)
	talFS:SetJustifyH("LEFT")
	f.talFS = talFS

	-- Stat Weight Bars (2 columns x 3 rows directly on canvas)
	local wHead = pSetup:CreateFontString(nil, "OVERLAY")
	SetHUDFont(wHead, 9)
	wHead:SetPoint("TOPLEFT", 0, yInfo - 64)
	wHead:SetTextColor(0.46, 0.49, 0.56)
	wHead:SetText("STAT WEIGHTS")

	f.weightBars = {}
	for i = 1, 6 do
		local col = (i - 1) % 2
		local row = floor((i - 1) / 2)
		local wb = MakeHUDBar(pSetup, halfBarW, 16)
		wb:SetPoint("TOPLEFT", col * (halfBarW + 6), (yInfo - 78) - row * 20)
		f.weightBars[i] = wb
	end

	-- Exact compact height (zero wasted space!)
	local winH = 39 + (-yInfo) + 144 + 34
	f:SetHeight(winH)

	-- === TAB 2: OPTIONS (Borderless Hover Rows) ===
	local pOpts = CreateFrame("Frame", nil, f)
	pOpts:SetPoint("TOPLEFT", padX, -39)
	pOpts:SetPoint("BOTTOMRIGHT", -padX, 32)
	f.pOpts = pOpts

	local optDefs = {
		{ key = "dynamicCaps",     label = "Dynamic Cap Scaling",        desc = "Lowers Hit / Exp weight once capped" },
		{ key = "showBestSpecs",   label = "Best Specs Across Classes",  desc = "Top 2 WotLK specs on every tooltip" },
		{ key = "showPurity",      label = "Stat Purity & Wasted Stats", desc = "Flags off-role stat budget waste" },
		{ key = "showDeltas",      label = "vs Equipped Stat Deltas",    desc = "+Str / +DPS deltas against equipped slot" },
		{ key = "showConversions", label = "Talent Conversion Bonuses",  desc = "Bladed Armor, Armored to Teeth, Fel Armor..." },
		{ key = "showPill",        label = "Floating Mini Pill",         desc = "Show standalone pill (auto-docked by NerdsDock)" },
	}

	f.optRows = {}
	for i, od in ipairs(optDefs) do
		local row = CreateFrame("Button", nil, pOpts)
		row:SetHeight(38)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * 40)
		row:SetPoint("TOPRIGHT", 0, -(i - 1) * 40)

		local bg = row:CreateTexture(nil, "BACKGROUND")
		bg:SetAllPoints(row)
		bg:SetTexture(WHITE_TEX)
		bg:SetVertexColor(1, 1, 1, 0)
		row._bg = bg

		local t1 = row:CreateFontString(nil, "OVERLAY")
		SetHUDFont(t1, 11)
		t1:SetPoint("TOPLEFT", 4, -5)
		t1:SetTextColor(0.90, 0.92, 0.96)
		t1:SetText(od.label)

		local t2 = row:CreateFontString(nil, "OVERLAY")
		SetHUDFont(t2, 9.5)
		t2:SetPoint("BOTTOMLEFT", 4, 5)
		t2:SetTextColor(0.48, 0.51, 0.58)
		t2:SetText(od.desc)

		local swDot = row:CreateTexture(nil, "ARTWORK")
		swDot:SetSize(6, 6)
		swDot:SetPoint("RIGHT", -32, 0)
		swDot:SetTexture(WHITE_TEX)
		row.swDot = swDot

		local swFS = row:CreateFontString(nil, "OVERLAY")
		SetHUDFont(swFS, 10)
		swFS:SetPoint("RIGHT", -6, 0)
		row.swFS = swFS

		if i < #optDefs then
			AddHairline(row, -39, 2)
		end

		row._optKey = od.key
		row:SetScript("OnEnter", function(self) self._bg:SetVertexColor(1, 1, 1, 0.05) end)
		row:SetScript("OnLeave", function(self) self._bg:SetVertexColor(1, 1, 1, 0) end)
		row:SetScript("OnClick", function()
			local c = IS:GetConfig()
			c[od.key] = not c[od.key]
			IS:RefreshUI()
		end)
		tinsert(f.optRows, row)
	end

	-- Slim Borderless Footer Strip
	local footLine = f:CreateTexture(nil, "ARTWORK")
	footLine:SetHeight(1)
	footLine:SetPoint("BOTTOMLEFT", 12, 28)
	footLine:SetPoint("BOTTOMRIGHT", -12, 28)
	footLine:SetTexture(WHITE_TEX)
	footLine:SetVertexColor(1, 1, 1, 0.06)

	local wizBtn = MakeGhostBtn(f, 88, 20, "Quick Setup", function()
		f:Hide()
		IS:ShowWelcome()
	end)
	wizBtn:SetPoint("BOTTOMLEFT", 12, 5)

	local cacheBtn = MakeGhostBtn(f, 84, 20, "Clear Cache", function()
		IS:ClearCache()
		DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Item cache cleared.")
	end)
	cacheBtn:SetPoint("BOTTOMRIGHT", -12, 5)

	f:Hide()
	mainFrame = f
	return f
end

-- Live UI Refresh ---------------------------------------------------

local STAT_NAMES = {
	STRENGTH = "Strength", AGILITY = "Agility", INTELLECT = "Intellect", SPIRIT = "Spirit",
	STAMINA = "Stamina", ATTACK_POWER = "Attack Power", SPELL_POWER = "Spell Power",
	ARP = "Armor Pen", CRIT = "Crit", HASTE = "Haste", HIT = "Hit", EXPERTISE = "Expertise",
	DEFENSE = "Defense", DODGE = "Dodge", PARRY = "Parry", BLOCK_RATING = "Block",
	BLOCK_VALUE = "Block Val", MP5 = "MP5", ARMOR = "Armor",
}

function IS:RefreshUI()
	local cfg = IS:GetConfig()
	local build = IS:GetActiveBuild()
	local ts = IS:GetTalentState()
	local rgb = GetAccentRGB(ts.classFile, build and build.id)
	local clsCol = GetTitleColorCode(ts.classFile, build and build.id)

	if pillFrame then
		pillFrame.icon:SetTexture(build and GetTreeIcon(build.tree) or AUTO_ICON)
		local tag = build and build.name or "Setup"
		if #tag > 11 then tag = tag:sub(1, 11) end
		pillFrame.fs:SetText(format("%s%s|r%s", clsCol, tag, cfg.pvpMode and " |cfffacc15P|r" or ""))
		if cfg.showPill then pillFrame:Show() else pillFrame:Hide() end
	end

	if welcomeFrame and welcomeFrame:IsShown() then
		local pts = ts.treePts
		TintShell(welcomeFrame, rgb)
		welcomeFrame.idIcon:SetTexture(build and GetTreeIcon(build.tree) or AUTO_ICON)
		welcomeFrame.idName:SetText(format("%s%s|r  |cff9ca3afLv %d|r", clsCol, UnitName("player") or "Hero", ts.level or 1))
		welcomeFrame.idSub:SetText(format("Formula: %s%s|r", clsCol, build and build.name or "Auto"))
		welcomeFrame.idPts:SetText(format("%d / %d / %d", pts[1] or 0, pts[2] or 0, pts[3] or 0))
		if welcomeFrame.doneBtn then
			welcomeFrame.doneBtn._accentRGB = rgb
			welcomeFrame.doneBtn._bg:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.24)
			welcomeFrame.doneBtn.fs:SetTextColor(1, 1, 1)
		end

		for _, card in ipairs(welcomeFrame.buildCards) do
			StyleBuildChip(card, cfg.targetBuild == card._buildId, rgb)
		end
		welcomeFrame.segTal:SetActive(cfg.useRealTalents, rgb)
		welcomeFrame.segMode:SetActive(not cfg.pvpMode, rgb)
	end

	if not mainFrame or not mainFrame:IsShown() then return end

	TintShell(mainFrame, rgb)

	local function StyleTab(tabBtn, isOn)
		if isOn then
			tabBtn.fs:SetTextColor(1, 1, 1)
			tabBtn.ul:SetVertexColor(rgb[1], rgb[2], rgb[3], 1.0)
			tabBtn.ul:Show()
		else
			tabBtn.fs:SetTextColor(0.72, 0.76, 0.84)
			tabBtn.ul:Hide()
		end
	end
	StyleTab(mainFrame.tabSetup, activeTab == "setup")
	StyleTab(mainFrame.tabOpts,  activeTab == "options")

	if activeTab == "setup" then
		mainFrame.pSetup:Show()
		mainFrame.pOpts:Hide()
	else
		mainFrame.pSetup:Hide()
		mainFrame.pOpts:Show()
	end

	for _, card in ipairs(mainFrame.buildCards) do
		StyleBuildChip(card, cfg.targetBuild == card._buildId, rgb)
	end
	mainFrame.segTal:SetActive(cfg.useRealTalents, rgb)
	mainFrame.segMode:SetActive(not cfg.pvpMode, rgb)

	if build then
		local pts = ts.treePts
		mainFrame.cTitle:SetText(format("%s%s|r  |cff8b93a2%s|r", clsCol, build.name, cfg.pvpMode and "PvP" or "PvE"))
		mainFrame.cSub:SetText(format("Lv %d  ·  %d/%d/%d", ts.level or 1, pts[1] or 0, pts[2] or 0, pts[3] or 0))

		local caps = IS:GetPlayerCapsStatus(build)
		if caps.hitCap > 0 then
			local pct = caps.hitRating / caps.hitCap
			mainFrame.capBar1:SetData("Hit",
				format("%d / %d%s", caps.hitRating, caps.hitCap, caps.hitCapped and " CAP" or ""),
				pct, caps.hitCapped and 0.24 or 0.95, caps.hitCapped and 0.82 or 0.72, caps.hitCapped and 0.48 or 0.22)
		else
			mainFrame.capBar1:SetData("Hit", "Not needed (Heal)", 0, 0.24, 0.82, 0.48)
		end

		if caps.defCap > 0 then
			local pct = caps.defSkill / caps.defCap
			mainFrame.capBar2:SetData("Defense",
				format("%d / %d%s", caps.defSkill, caps.defCap, caps.defCapped and " CAP" or ""),
				pct, caps.defCapped and 0.24 or 0.95, caps.defCapped and 0.82 or 0.72, caps.defCapped and 0.48 or 0.22)
		elseif caps.expCap > 0 then
			local pct = caps.expRating / caps.expCap
			mainFrame.capBar2:SetData("Expertise",
				format("%d / %d%s", caps.expRating, caps.expCap, caps.expCapped and " CAP" or ""),
				pct, caps.expCapped and 0.24 or 0.95, caps.expCapped and 0.82 or 0.72, caps.expCapped and 0.48 or 0.22)
		else
			mainFrame.capBar2:SetData("Talents", cfg.useRealTalents and "Actual Ranks" or "Full Lv80", 1, rgb[1], rgb[2], rgb[3])
		end

		if not cfg.useRealTalents then
			mainFrame.talFS:SetText("|cff71717aTalents:|r  |cfffacc15Assume Lv80 conversions|r")
		elseif #ts.activeList > 0 then
			mainFrame.talFS:SetText("|cff71717aTalents:|r  |cff60a5fa" .. tconcat(ts.activeList, "  ·  ") .. "|r")
		elseif not BUILD_HAS_CONVERSION[build.id] then
			mainFrame.talFS:SetText("|cff71717aTalents:|r  |cff4ade80Direct stat scaling|r  |cff52525b(" .. build.name .. ")|r")
		else
			mainFrame.talFS:SetText("|cff71717aTalents:|r  |cff6b7280No conversion talents yet (leveling-safe)|r")
		end

		local arr = {}
		for k, w in pairs(build.w) do
			if w and w > 0 and k ~= "STAMINA" then
				tinsert(arr, { k = k, w = w })
			end
		end
		if build.role == "TANK" and build.w.STAMINA then
			tinsert(arr, { k = "STAMINA", w = build.w.STAMINA })
		end
		if cfg.pvpMode then
			tinsert(arr, { k = "RESILIENCE", w = 3.0 })
		end
		tsort(arr, function(a, b) return a.w > b.w end)
		local topW = (arr[1] and arr[1].w) or 3.0
		for i = 1, 6 do
			local wb = mainFrame.weightBars[i]
			local it = arr[i]
			if it then
				local label = STAT_NAMES[it.k] or (it.k == "RESILIENCE" and "Resilience" or it.k)
				wb:SetData(label, format("%.1f", it.w), it.w / topW, rgb[1], rgb[2], rgb[3])
				wb:Show()
			else
				wb:Hide()
			end
		end
	end

	for _, row in ipairs(mainFrame.optRows) do
		local on = cfg[row._optKey] == true
		if on then
			row.swDot:SetVertexColor(0.28, 0.86, 0.50, 1)
			row.swFS:SetText("|cff4ade80ON|r")
		else
			row.swDot:SetVertexColor(0.38, 0.40, 0.46, 0.7)
			row.swFS:SetText("|cff6b7280OFF|r")
		end
	end
end

function IS:ShowWelcome()
	IS:ScanPlayerTalents()
	local f = BuildWelcomeFrame()
	f:Show()
	IS:RefreshUI()
end

function IS:ToggleUI()
	IS:ScanPlayerTalents()
	local f = BuildMainFrame()
	if f:IsShown() then
		f:Hide()
	else
		f:Show()
		IS:RefreshUI()
	end
end

function IS:InitUI()
	BuildPill()
	IS:RefreshUI()
	local cfg = IS:GetConfig()
	if not cfg.setupDone then
		IS:ShowWelcome()
	end
end
