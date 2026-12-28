--[[--------------------------------------------------------------------------
	ItemSenseUI.lua — Pro Obsidian / ElvUI-Grade Setup UI & First-Run Page
	WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--------------------------------------------------------------------------]]

local IS = _G.ItemSense
if not IS then return end

local floor, min, max = math.floor, math.min, math.max
local format = string.format
local tinsert, tsort, tconcat = table.insert, table.sort, table.concat

local FONT_PATH = "Fonts\\FRIZQT__.TTF"
local WHITE_TEX = "Interface\\Buttons\\WHITE8X8"
local AUTO_ICON = "Interface\\Icons\\INV_Misc_Gear_01"

local BACKDROP_1PX = {
	bgFile   = WHITE_TEX,
	edgeFile = WHITE_TEX,
	tile     = false,
	edgeSize = 1,
	insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

-- Neutral obsidian palette (ElvUI / WarcraftLogs aesthetic — zero muddy colored fills)
local C_BG       = { 0.047, 0.047, 0.059, 1.00 }
local C_SURFACE  = { 0.075, 0.075, 0.094, 1.00 }
local C_ELEVATED = { 0.105, 0.105, 0.128, 1.00 }
local C_HOVER    = { 0.135, 0.138, 0.168, 1.00 }
local C_BORDER   = { 0.155, 0.160, 0.195, 1.00 }
local C_BDR_HI   = { 0.280, 0.290, 0.350, 1.00 }

local welcomeFrame = nil
local mainFrame    = nil
local pillFrame    = nil
local activeTab    = "setup"

-- Helpers -----------------------------------------------------------

local function SetBox(frame, bg, bdr)
	frame:SetBackdrop(BACKDROP_1PX)
	frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
	local b = bdr or C_BORDER
	frame:SetBackdropBorderColor(b[1], b[2], b[3], b[4] or 1)
end

local function AddDivider(parent, yOff, padX)
	local line = parent:CreateTexture(nil, "ARTWORK")
	line:SetHeight(1)
	line:SetPoint("TOPLEFT", padX or 0, yOff)
	line:SetPoint("TOPRIGHT", -(padX or 0), yOff)
	line:SetTexture(WHITE_TEX)
	line:SetVertexColor(0.15, 0.16, 0.20, 1)
	return line
end

local function GetAccentRGB(classFile)
	if classFile == "PRIEST" then
		-- Frosted ice-blue accent on Priest so borders & stat bars never render flat monochrome gray
		return { 0.48, 0.76, 0.98 }
	end
	return IS.CLASS_RGB[classFile] or { 0.22, 0.74, 0.97 }
end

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

local function MakeFlatButton(parent, w, h, text)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	SetBox(b, C_SURFACE, C_BORDER)

	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetFont(FONT_PATH, 10.5, "")
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText(text or "")
	fs:SetTextColor(0.86, 0.87, 0.90)
	b.fs = fs

	b:SetScript("OnEnter", function(self)
		self:SetBackdropColor(C_HOVER[1], C_HOVER[2], C_HOVER[3], 1)
		if not self._selected then
			self:SetBackdropBorderColor(C_BDR_HI[1], C_BDR_HI[2], C_BDR_HI[3], 1)
		end
	end)
	b:SetScript("OnLeave", function(self)
		if self._selected then
			self:SetBackdropColor(C_ELEVATED[1], C_ELEVATED[2], C_ELEVATED[3], 1)
		else
			self:SetBackdropColor(C_SURFACE[1], C_SURFACE[2], C_SURFACE[3], 1)
			self:SetBackdropBorderColor(C_BORDER[1], C_BORDER[2], C_BORDER[3], 1)
		end
	end)
	return b
end

-- Clean segmented control (2 buttons side-by-side inside a crisp 1px container)
local function MakeSegmented(parent, w, h, leftLabel, rightLabel, onLeft, onRight)
	local wrap = CreateFrame("Frame", nil, parent)
	wrap:SetSize(w, h)
	SetBox(wrap, { 0.035, 0.035, 0.045, 1 }, C_BORDER)

	local half = floor((w - 4) / 2)
	local bL = CreateFrame("Button", nil, wrap)
	bL:SetSize(half, h - 4)
	bL:SetPoint("LEFT", 2, 0)
	SetBox(bL, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })
	local fsL = bL:CreateFontString(nil, "OVERLAY")
	fsL:SetFont(FONT_PATH, 10, "")
	fsL:SetPoint("CENTER", 0, 0)
	fsL:SetText(leftLabel)
	bL.fs = fsL
	bL:SetScript("OnClick", onLeft)

	local bR = CreateFrame("Button", nil, wrap)
	bR:SetSize(w - 4 - half, h - 4)
	bR:SetPoint("RIGHT", -2, 0)
	SetBox(bR, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })
	local fsR = bR:CreateFontString(nil, "OVERLAY")
	fsR:SetFont(FONT_PATH, 10, "")
	fsR:SetPoint("CENTER", 0, 0)
	fsR:SetText(rightLabel)
	bR.fs = fsR
	bR:SetScript("OnClick", onRight)

	wrap.SetActive = function(_, isLeft, accentRGB)
		local r, g, b = 0.22, 0.74, 0.97
		if accentRGB then r, g, b = accentRGB[1], accentRGB[2], accentRGB[3] end
		if isLeft then
			bL:SetBackdropColor(r * 0.22 + 0.055, g * 0.22 + 0.055, b * 0.22 + 0.068, 1)
			bL:SetBackdropBorderColor(r * 0.68, g * 0.68, b * 0.68, 0.95)
			bL.fs:SetTextColor(0.98, 0.98, 1.0)
			bR:SetBackdropColor(0, 0, 0, 0)
			bR:SetBackdropBorderColor(0, 0, 0, 0)
			bR.fs:SetTextColor(0.54, 0.56, 0.63)
		else
			bR:SetBackdropColor(r * 0.22 + 0.055, g * 0.22 + 0.055, b * 0.22 + 0.068, 1)
			bR:SetBackdropBorderColor(r * 0.68, g * 0.68, b * 0.68, 0.95)
			bR.fs:SetTextColor(0.98, 0.98, 1.0)
			bL:SetBackdropColor(0, 0, 0, 0)
			bL:SetBackdropBorderColor(0, 0, 0, 0)
			bL.fs:SetTextColor(0.54, 0.56, 0.63)
		end
	end
	return wrap
end

-- Build selector card with real Blizzard Talent Spec Icon
local function MakeBuildCard(parent, w, h, buildId, title, subtitle, iconTex, onClick)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	b._buildId = buildId
	SetBox(b, C_SURFACE, C_BORDER)

	-- Subtle top selection accent strip (hidden when inactive)
	local bar = b:CreateTexture(nil, "OVERLAY")
	bar:SetHeight(2)
	bar:SetPoint("TOPLEFT", 1, -1)
	bar:SetPoint("TOPRIGHT", -1, -1)
	bar:SetTexture(WHITE_TEX)
	bar:Hide()
	b.accentBar = bar

	-- Spec icon
	local icBg = b:CreateTexture(nil, "ARTWORK")
	icBg:SetSize(24, 24)
	icBg:SetPoint("LEFT", 8, 0)
	icBg:SetTexture(WHITE_TEX)
	icBg:SetVertexColor(0, 0, 0, 0.9)

	local ic = b:CreateTexture(nil, "OVERLAY")
	ic:SetSize(22, 22)
	ic:SetPoint("CENTER", icBg, "CENTER", 0, 0)
	ic:SetTexture(iconTex or AUTO_ICON)
	ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	b.icon = ic

	local t1 = b:CreateFontString(nil, "OVERLAY")
	t1:SetFont(FONT_PATH, 10.5, "")
	t1:SetPoint("TOPLEFT", icBg, "TOPRIGHT", 7, -1)
	t1:SetPoint("RIGHT", -5, 0)
	t1:SetJustifyH("LEFT")
	t1:SetText(title)
	b.t1 = t1

	local t2 = b:CreateFontString(nil, "OVERLAY")
	t2:SetFont(FONT_PATH, 8.5, "")
	t2:SetPoint("BOTTOMLEFT", icBg, "BOTTOMRIGHT", 7, 1)
	t2:SetPoint("RIGHT", -5, 0)
	t2:SetJustifyH("LEFT")
	t2:SetTextColor(0.54, 0.56, 0.62)
	t2:SetText(subtitle)
	b.t2 = t2

	b:SetScript("OnClick", onClick)
	b:SetScript("OnEnter", function(self)
		self:SetBackdropColor(C_HOVER[1], C_HOVER[2], C_HOVER[3], 1)
	end)
	b:SetScript("OnLeave", function(self)
		local bg = self._selected and C_ELEVATED or C_SURFACE
		self:SetBackdropColor(bg[1], bg[2], bg[3], 1)
	end)
	return b
end

local function StyleBuildCard(card, selected, rgb)
	card._selected = selected
	if selected then
		card:SetBackdropColor(rgb[1] * 0.10 + 0.075, rgb[2] * 0.10 + 0.075, rgb[3] * 0.10 + 0.09, 1)
		card:SetBackdropBorderColor(rgb[1] * 0.68, rgb[2] * 0.68, rgb[3] * 0.68, 1)
		card.accentBar:SetVertexColor(rgb[1], rgb[2], rgb[3], 0.92)
		card.accentBar:Show()
		card.t1:SetTextColor(0.98, 0.98, 1.0)
		card.icon:SetDesaturated(false)
		card.icon:SetAlpha(1.0)
	else
		card:SetBackdropColor(C_SURFACE[1], C_SURFACE[2], C_SURFACE[3], 1)
		card:SetBackdropBorderColor(C_BORDER[1], C_BORDER[2], C_BORDER[3], 1)
		card.accentBar:Hide()
		card.t1:SetTextColor(0.72, 0.74, 0.78)
		card.icon:SetDesaturated(true)
		card.icon:SetAlpha(0.72)
	end
end

-- Build 2-column grid of build cards (never cramped even for Druid's 4+1=5 cards!)
local function LayoutBuildCards(parent, startY, totalW, targetList)
	local builds = GetClassBuilds()
	local items = {
		{ id = "AUTO", title = "Auto-Detect", sub = "Follows active tree", icon = AUTO_ICON },
	}
	for _, b in ipairs(builds) do
		tinsert(items, { id = b.id, title = b.name, sub = b.role, icon = GetTreeIcon(b.tree) })
	end

	local cols = 2
	local gapX, gapY = 8, 6
	local cardW = floor((totalW - gapX) / cols)
	local cardH = 38

	for i, it in ipairs(items) do
		local cIdx = (i - 1) % cols
		local rIdx = floor((i - 1) / cols)
		local card = MakeBuildCard(parent, cardW, cardH, it.id, it.title, it.sub, it.icon, function()
			IS:GetConfig().targetBuild = it.id
			IS:RefreshUI()
		end)
		card:SetPoint("TOPLEFT", cIdx * (cardW + gapX), startY - rIdx * (cardH + gapY))
		tinsert(targetList, card)
	end
	local rows = floor((#items + 1) / 2)
	return rows * (cardH + gapY)
end

-- Sleek Mini Progress Bar (for Cap Readiness & Stat Weights)
local function MakeStatBar(parent, w, h)
	local f = CreateFrame("Frame", nil, parent)
	f:SetSize(w, h)
	SetBox(f, { 0.04, 0.04, 0.055, 1 }, { 0.13, 0.14, 0.17, 1 })

	local fill = f:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("TOPLEFT", 1, -1)
	fill:SetPoint("BOTTOMLEFT", 1, 1)
	fill:SetWidth(1)
	fill:SetTexture(WHITE_TEX)
	f.fill = fill

	local lFS = f:CreateFontString(nil, "OVERLAY")
	lFS:SetFont(FONT_PATH, 9.5, "")
	lFS:SetPoint("LEFT", 6, 0)
	lFS:SetTextColor(0.92, 0.93, 0.96)
	f.lFS = lFS

	local rFS = f:CreateFontString(nil, "OVERLAY")
	rFS:SetFont(FONT_PATH, 9.5, "")
	rFS:SetPoint("RIGHT", -6, 0)
	rFS:SetTextColor(0.86, 0.88, 0.92)
	f.rFS = rFS

	f.SetData = function(self, leftTxt, rightTxt, pct, r, g, b)
		self.lFS:SetText(leftTxt)
		self.rFS:SetText(rightTxt)
		local clamped = max(0, min(1, pct or 0))
		local maxW = max(1, (self:GetWidth() or w) - 2)
		self.fill:SetWidth(max(1, floor(maxW * clamped)))
		self.fill:SetVertexColor(r, g, b, clamped > 0 and 0.42 or 0)
	end
	return f
end

-- Draggable Floating Mini Pill (ElvUI style with real Spec Icon) ----

local function BuildPill()
	if pillFrame then return pillFrame end
	local f = CreateFrame("Button", "ItemSenseMiniPill", UIParent)
	f:SetSize(98, 22)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:RegisterForDrag("LeftButton")
	SetBox(f, C_BG, C_BORDER)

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
	fs:SetFont(FONT_PATH, 9.5, "")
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
			DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Mode switched to " .. (c.pvpMode and "|cfffacc15PvP|r" or "|cff4ade80PvE|r"))
			IS:RefreshUI()
		else
			IS:ToggleUI()
		end
	end)
	f:SetScript("OnEnter", function(self)
		self:SetBackdropBorderColor(C_BDR_HI[1], C_BDR_HI[2], C_BDR_HI[3], 1)
		local c = IS:GetConfig()
		local b = IS:GetActiveBuild()
		local ts = IS:GetTalentState()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("ItemSense", 1, 1, 1)
		if b then
			GameTooltip:AddDoubleLine("Build:", (IS.CLASS_COLORS[b.class] or "") .. b.name .. "|r", 0.65, 0.67, 0.72, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("Mode:", c.pvpMode and "|cfffacc15PvP|r" or "|cff4ade80PvE|r", 0.65, 0.67, 0.72, 1, 1, 1)
		GameTooltip:AddDoubleLine("Talents:", c.useRealTalents and format("Actual (Lv%d)", ts.level or 1) or "Assume Lv80", 0.65, 0.67, 0.72, 0.9, 0.9, 0.95)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("|cff9ca3afLeft-Click:|r Setup & Options", 1, 1, 1)
		GameTooltip:AddLine("|cff9ca3afRight-Click:|r PvE / PvP", 1, 1, 1)
		GameTooltip:AddLine("|cff9ca3afDrag:|r Move", 1, 1, 1)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function(self)
		self:SetBackdropBorderColor(C_BORDER[1], C_BORDER[2], C_BORDER[3], 1)
		GameTooltip:Hide()
	end)

	pillFrame = f
	return f
end

-- First-Run Welcome / Start Page ------------------------------------

local function BuildWelcomeFrame()
	if welcomeFrame then return welcomeFrame end
	local W = 456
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
	SetBox(f, C_BG, C_BORDER)
	tinsert(UISpecialFrames, "ItemSenseWelcomeFrame")

	-- Subtle class-colored 2px top stripe
	local stripe = f:CreateTexture(nil, "OVERLAY")
	stripe:SetHeight(2)
	stripe:SetPoint("TOPLEFT", 1, -1)
	stripe:SetPoint("TOPRIGHT", -1, -1)
	stripe:SetTexture(WHITE_TEX)
	f.stripe = stripe

	-- Header
	local title = f:CreateFontString(nil, "OVERLAY")
	title:SetFont(FONT_PATH, 13, "")
	title:SetPoint("TOPLEFT", 16, -15)
	title:SetText("|cfffafafaItemSense|r  |cff71717aQuick Setup|r")

	local closeBtn = MakeFlatButton(f, 22, 22, "×")
	closeBtn:SetPoint("TOPRIGHT", -12, -12)
	closeBtn:SetScript("OnClick", function()
		IS:GetConfig().setupDone = true
		f:Hide()
	end)

	AddDivider(f, -42, 0)

	-- Character Identity Strip
	local idBar = CreateFrame("Frame", nil, f)
	idBar:SetHeight(42)
	idBar:SetPoint("TOPLEFT", 16, -54)
	idBar:SetPoint("TOPRIGHT", -16, -54)
	SetBox(idBar, C_SURFACE, C_BORDER)

	local idIcon = idBar:CreateTexture(nil, "ARTWORK")
	idIcon:SetSize(26, 26)
	idIcon:SetPoint("LEFT", 9, 0)
	idIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	f.idIcon = idIcon

	local idName = idBar:CreateFontString(nil, "OVERLAY")
	idName:SetFont(FONT_PATH, 11, "")
	idName:SetPoint("TOPLEFT", idIcon, "TOPRIGHT", 9, -2)
	f.idName = idName

	local idSub = idBar:CreateFontString(nil, "OVERLAY")
	idSub:SetFont(FONT_PATH, 9.5, "")
	idSub:SetPoint("BOTTOMLEFT", idIcon, "BOTTOMRIGHT", 9, 2)
	idSub:SetTextColor(0.58, 0.60, 0.66)
	f.idSub = idSub

	local idPts = idBar:CreateFontString(nil, "OVERLAY")
	idPts:SetFont(FONT_PATH, 10, "")
	idPts:SetPoint("RIGHT", -10, 0)
	idPts:SetTextColor(0.66, 0.68, 0.74)
	f.idPts = idPts

	-- Section 1: Target Build Cards
	local sec1 = f:CreateFontString(nil, "OVERLAY")
	sec1:SetFont(FONT_PATH, 9.5, "")
	sec1:SetPoint("TOPLEFT", 16, -110)
	sec1:SetTextColor(0.56, 0.58, 0.64)
	sec1:SetText("TARGET BUILD")

	local gridWrap = CreateFrame("Frame", nil, f)
	gridWrap:SetPoint("TOPLEFT", 16, -126)
	gridWrap:SetWidth(W - 32)
	f.buildCards = {}
	local gridH = LayoutBuildCards(gridWrap, 0, W - 32, f.buildCards)
	gridWrap:SetHeight(gridH)

	local yAfter = -126 - gridH - 10

	-- Section 2: Talents & Mode (clean 2-column segmented controls)
	local lTal = f:CreateFontString(nil, "OVERLAY")
	lTal:SetFont(FONT_PATH, 9.5, "")
	lTal:SetPoint("TOPLEFT", 16, yAfter)
	lTal:SetTextColor(0.56, 0.58, 0.64)
	lTal:SetText("TALENT SCALING")

	local segTal = MakeSegmented(f, 250, 26, "Actual Learned (Leveling)", "Assume Full Lv80",
		function() IS:GetConfig().useRealTalents = true; IS:RefreshUI() end,
		function() IS:GetConfig().useRealTalents = false; IS:RefreshUI() end
	)
	segTal:SetPoint("TOPLEFT", 16, yAfter - 16)
	f.segTal = segTal

	local lMode = f:CreateFontString(nil, "OVERLAY")
	lMode:SetFont(FONT_PATH, 9.5, "")
	lMode:SetPoint("TOPLEFT", 278, yAfter)
	lMode:SetTextColor(0.56, 0.58, 0.64)
	lMode:SetText("PLAYSTYLE")

	local segMode = MakeSegmented(f, W - 294, 26, "PvE", "PvP",
		function() IS:GetConfig().pvpMode = false; IS:RefreshUI() end,
		function() IS:GetConfig().pvpMode = true; IS:RefreshUI() end
	)
	segMode:SetPoint("TOPLEFT", 278, yAfter - 16)
	f.segMode = segMode

	local note = f:CreateFontString(nil, "OVERLAY")
	note:SetFont(FONT_PATH, 9, "")
	note:SetPoint("TOPLEFT", 16, yAfter - 48)
	note:SetWidth(W - 32)
	note:SetJustifyH("LEFT")
	note:SetTextColor(0.52, 0.54, 0.60)
	note:SetText("Actual Learned mode only counts conversion & capstone talents you truly have (e.g. Lv20 Fury won't assume Titan's Grip or Armored to the Teeth).")

	local yFoot = yAfter - 82
	AddDivider(f, yFoot, 0)

	local tipHint = f:CreateFontString(nil, "OVERLAY")
	tipHint:SetFont(FONT_PATH, 9.5, "")
	tipHint:SetPoint("TOPLEFT", 16, yFoot - 16)
	tipHint:SetTextColor(0.55, 0.57, 0.63)
	tipHint:SetText("Type /is anytime to adjust options")

	local doneBtn = MakeFlatButton(f, 168, 28, "Start Using ItemSense")
	doneBtn:SetPoint("TOPRIGHT", -16, yFoot - 10)
	doneBtn:SetBackdropColor(0.14, 0.16, 0.20, 1)
	doneBtn:SetBackdropBorderColor(0.28, 0.64, 0.88, 1)
	doneBtn.fs:SetTextColor(0.96, 0.98, 1.0)
	doneBtn._selected = true
	doneBtn:SetScript("OnClick", function()
		IS:GetConfig().setupDone = true
		f:Hide()
		IS:RefreshUI()
	end)

	f:SetHeight(-yFoot + 50)
	f:Hide()
	welcomeFrame = f
	return f
end

-- Main Setup & Options Window (/is) ---------------------------------

local function BuildMainFrame()
	if mainFrame then return mainFrame end
	local W = 480
	local f = CreateFrame("Frame", "ItemSenseMainFrame", UIParent)
	f:SetWidth(W)
	f:SetHeight(448)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	f:SetFrameStrata("HIGH")
	f:SetToplevel(true)
	f:SetClampedToScreen(true)
	f:SetScript("OnShow", function(self) self:Raise() end)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		local c = IS:GetConfig()
		local p, _, rp, x, y = self:GetPoint()
		c.winPos = { p = p, rp = rp, x = floor(x + 0.5), y = floor(y + 0.5) }
	end)
	SetBox(f, C_BG, C_BORDER)
	tinsert(UISpecialFrames, "ItemSenseMainFrame")

	local cfg = IS:GetConfig()
	if cfg.winPos then
		f:ClearAllPoints()
		f:SetPoint(cfg.winPos.p or "CENTER", UIParent, cfg.winPos.rp or "CENTER", cfg.winPos.x or 0, cfg.winPos.y or 20)
	end

	-- 2px class accent stripe
	local stripe = f:CreateTexture(nil, "OVERLAY")
	stripe:SetHeight(2)
	stripe:SetPoint("TOPLEFT", 1, -1)
	stripe:SetPoint("TOPRIGHT", -1, -1)
	stripe:SetTexture(WHITE_TEX)
	f.stripe = stripe

	-- Header + Clean Underline Tabs
	local title = f:CreateFontString(nil, "OVERLAY")
	title:SetFont(FONT_PATH, 13, "")
	title:SetPoint("TOPLEFT", 16, -14)
	title:SetText("|cfffafafaItemSense|r  |cff6b7280v2.0|r")

	local closeBtn = MakeFlatButton(f, 20, 20, "X")
	closeBtn:SetPoint("TOPRIGHT", -12, -11)
	closeBtn.fs:SetTextColor(0.76, 0.78, 0.84)
	closeBtn:SetScript("OnEnter", function(self)
		self:SetBackdropColor(0.28, 0.12, 0.14, 1)
		self:SetBackdropBorderColor(0.55, 0.22, 0.24, 1)
		self.fs:SetTextColor(1, 0.85, 0.85)
	end)
	closeBtn:SetScript("OnLeave", function(self)
		SetBox(self, C_SURFACE, C_BORDER)
		self.fs:SetTextColor(0.76, 0.78, 0.84)
	end)
	closeBtn:SetScript("OnClick", function() f:Hide() end)

	local function MakeTabBtn(label, xOff, tabKey)
		local b = CreateFrame("Button", nil, f)
		b:SetSize(118, 26)
		b:SetPoint("TOPLEFT", xOff, -38)
		local fs = b:CreateFontString(nil, "OVERLAY")
		fs:SetFont(FONT_PATH, 10.5, "")
		fs:SetPoint("CENTER", 0, 1)
		fs:SetText(label)
		b.fs = fs
		local ul = b:CreateTexture(nil, "OVERLAY")
		ul:SetHeight(2)
		ul:SetPoint("BOTTOMLEFT", 0, 0)
		ul:SetPoint("BOTTOMRIGHT", 0, 0)
		ul:SetTexture(WHITE_TEX)
		b.ul = ul
		b:SetScript("OnClick", function() activeTab = tabKey; IS:RefreshUI() end)
		return b
	end

	f.tabSetup = MakeTabBtn("Build & Math", 16, "setup")
	f.tabOpts  = MakeTabBtn("Tooltip Options", 142, "options")
	AddDivider(f, -64, 0)

	-- === TAB 1: BUILD & MATH ===
	local pSetup = CreateFrame("Frame", nil, f)
	pSetup:SetPoint("TOPLEFT", 16, -74)
	pSetup:SetPoint("BOTTOMRIGHT", -16, 44)
	f.pSetup = pSetup

	local contentW = W - 32
	f.buildCards = {}
	local gridH = LayoutBuildCards(pSetup, 0, contentW, f.buildCards)
	local yCtrl = -gridH - 6

	-- Tighten window height dynamically so 3-spec classes have zero empty void below stat bars (4-spec Druid gets extra row cleanly)
	local winH = (gridH > 100) and 462 or 418
	f:SetHeight(winH)

	-- Mode & Talent Segmented Bars
	local segTal = MakeSegmented(pSetup, 266, 24, "Actual Learned Talents", "Assume Full Lv80",
		function() IS:GetConfig().useRealTalents = true; IS:RefreshUI() end,
		function() IS:GetConfig().useRealTalents = false; IS:RefreshUI() end
	)
	segTal:SetPoint("TOPLEFT", 0, yCtrl)
	f.segTal = segTal

	local segMode = MakeSegmented(pSetup, contentW - 274, 24, "PvE", "PvP",
		function() IS:GetConfig().pvpMode = false; IS:RefreshUI() end,
		function() IS:GetConfig().pvpMode = true; IS:RefreshUI() end
	)
	segMode:SetPoint("TOPRIGHT", 0, yCtrl)
	f.segMode = segMode

	-- Live Telemetry & Stat Weight Card
	local card = CreateFrame("Frame", nil, pSetup)
	card:SetPoint("TOPLEFT", 0, yCtrl - 32)
	card:SetPoint("BOTTOMRIGHT", 0, 0)
	SetBox(card, C_SURFACE, C_BORDER)

	local cTitle = card:CreateFontString(nil, "OVERLAY")
	cTitle:SetFont(FONT_PATH, 11, "")
	cTitle:SetPoint("TOPLEFT", 10, -9)
	f.cTitle = cTitle

	local cSub = card:CreateFontString(nil, "OVERLAY")
	cSub:SetFont(FONT_PATH, 9.5, "")
	cSub:SetPoint("TOPRIGHT", -10, -10)
	cSub:SetTextColor(0.58, 0.60, 0.66)
	f.cSub = cSub

	AddDivider(card, -28, 10)

	-- Cap Readiness Progress Bars (up to 2 side-by-side: Hit + Exp/Def)
	local halfBarW = floor((contentW - 28) / 2)
	f.capBar1 = MakeStatBar(card, halfBarW, 18)
	f.capBar1:SetPoint("TOPLEFT", 10, -36)
	f.capBar2 = MakeStatBar(card, halfBarW, 18)
	f.capBar2:SetPoint("TOPRIGHT", -10, -36)

	-- Detected Talents line
	local talFS = card:CreateFontString(nil, "OVERLAY")
	talFS:SetFont(FONT_PATH, 9.5, "")
	talFS:SetPoint("TOPLEFT", 10, -61)
	talFS:SetPoint("TOPRIGHT", -10, -61)
	talFS:SetJustifyH("LEFT")
	f.talFS = talFS

	-- Top 6 Stat Weights visual bars (2 columns x 3 rows)
	local wHead = card:CreateFontString(nil, "OVERLAY")
	wHead:SetFont(FONT_PATH, 9, "")
	wHead:SetPoint("TOPLEFT", 10, -82)
	wHead:SetTextColor(0.54, 0.56, 0.62)
	wHead:SetText("BUILD STAT WEIGHTS")

	f.weightBars = {}
	for i = 1, 6 do
		local col = (i - 1) % 2
		local row = floor((i - 1) / 2)
		local wb = MakeStatBar(card, halfBarW, 17)
		wb:SetPoint("TOPLEFT", 10 + col * (halfBarW + 8), -97 - row * 21)
		f.weightBars[i] = wb
	end

	-- === TAB 2: TOOLTIP OPTIONS ===
	local pOpts = CreateFrame("Frame", nil, f)
	pOpts:SetPoint("TOPLEFT", 16, -74)
	pOpts:SetPoint("BOTTOMRIGHT", -16, 44)
	f.pOpts = pOpts

	local optDefs = {
		{ key = "dynamicCaps",     label = "Dynamic Cap Scaling",        desc = "Drops Hit & Expertise weight once your character is capped" },
		{ key = "showBestSpecs",   label = "Best Specs Across Classes",  desc = "Shows top 2 WotLK builds for any item (raid loot / AH)" },
		{ key = "showPurity",      label = "Stat Purity & Wasted Stats", desc = "Warns when an item wastes budget on off-role stats" },
		{ key = "showDeltas",      label = "vs Equipped Stat Deltas",    desc = "Shows +Str / -Hit deltas against your equipped slot" },
		{ key = "showConversions", label = "Talent Conversion Bonuses",  desc = "Displays Bladed Armor, Armored to Teeth, Careful Aim, Fel Armor" },
		{ key = "showPill",        label = "Floating Mini Pill",         desc = "Show compact draggable pill button on screen" },
	}

	f.optRows = {}
	for i, od in ipairs(optDefs) do
		local row = CreateFrame("Button", nil, pOpts)
		row:SetHeight(48)
		row:SetPoint("TOPLEFT", 0, -(i - 1) * 50)
		row:SetPoint("TOPRIGHT", 0, -(i - 1) * 50)
		SetBox(row, { 0, 0, 0, 0 }, { 0, 0, 0, 0 })

		local t1 = row:CreateFontString(nil, "OVERLAY")
		t1:SetFont(FONT_PATH, 11, "")
		t1:SetPoint("TOPLEFT", 8, -9)
		t1:SetTextColor(0.92, 0.93, 0.96)
		t1:SetText(od.label)

		local t2 = row:CreateFontString(nil, "OVERLAY")
		t2:SetFont(FONT_PATH, 9.5, "")
		t2:SetPoint("BOTTOMLEFT", 8, 9)
		t2:SetTextColor(0.55, 0.57, 0.63)
		t2:SetText(od.desc)

		-- Clean pill switch on the right
		local sw = CreateFrame("Frame", nil, row)
		sw:SetSize(44, 20)
		sw:SetPoint("RIGHT", -8, 0)
		SetBox(sw, C_SURFACE, C_BORDER)
		local swFS = sw:CreateFontString(nil, "OVERLAY")
		swFS:SetFont(FONT_PATH, 9.5, "")
		swFS:SetPoint("CENTER", 0, 0)
		row.sw = sw
		row.swFS = swFS

		if i < #optDefs then
			AddDivider(row, -48, 4)
		end

		row._optKey = od.key
		row:SetScript("OnEnter", function(self) self:SetBackdropColor(0.09, 0.09, 0.12, 1) end)
		row:SetScript("OnLeave", function(self) self:SetBackdropColor(0, 0, 0, 0) end)
		row:SetScript("OnClick", function()
			local c = IS:GetConfig()
			c[od.key] = not c[od.key]
			IS:RefreshUI()
		end)
		tinsert(f.optRows, row)
	end

	-- Clean Footer (anchored relative to bottom so height always matches)
	local footLine = f:CreateTexture(nil, "ARTWORK")
	footLine:SetHeight(1)
	footLine:SetPoint("BOTTOMLEFT", 0, 42)
	footLine:SetPoint("BOTTOMRIGHT", 0, 42)
	footLine:SetTexture(WHITE_TEX)
	footLine:SetVertexColor(0.15, 0.16, 0.20, 1)

	local wizBtn = MakeFlatButton(f, 132, 24, "Open Start Page")
	wizBtn:SetPoint("BOTTOMLEFT", 16, 10)
	wizBtn:SetScript("OnClick", function()
		f:Hide()
		IS:ShowWelcome()
	end)

	local cacheBtn = MakeFlatButton(f, 118, 24, "Clear Cache")
	cacheBtn:SetPoint("BOTTOMRIGHT", -16, 10)
	cacheBtn:SetScript("OnClick", function()
		IS:ClearCache()
		DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Item cache cleared.")
	end)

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
	local rgb = GetAccentRGB(ts.classFile)
	local clsCol = IS.CLASS_COLORS[ts.classFile] or "|cffffffff"

	-- Refresh Mini Pill
	if pillFrame then
		pillFrame.icon:SetTexture(build and GetTreeIcon(build.tree) or AUTO_ICON)
		local tag = build and build.name or "Setup"
		if #tag > 11 then tag = tag:sub(1, 11) end
		pillFrame.fs:SetText(format("%s%s|r%s", clsCol, tag, cfg.pvpMode and " |cfffacc15P|r" or ""))
		if cfg.showPill then pillFrame:Show() else pillFrame:Hide() end
	end

	-- Refresh Welcome Start Page
	if welcomeFrame and welcomeFrame:IsShown() then
		local pts = ts.treePts
		welcomeFrame.stripe:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
		welcomeFrame.idIcon:SetTexture(build and GetTreeIcon(build.tree) or AUTO_ICON)
		welcomeFrame.idName:SetText(format("%s%s|r  |cff9ca3afLevel %d|r", clsCol, UnitName("player") or "Hero", ts.level or 1))
		welcomeFrame.idSub:SetText(format("Active Formula: %s%s|r", clsCol, build and build.name or "Auto"))
		welcomeFrame.idPts:SetText(format("%d / %d / %d", pts[1] or 0, pts[2] or 0, pts[3] or 0))

		for _, card in ipairs(welcomeFrame.buildCards) do
			StyleBuildCard(card, cfg.targetBuild == card._buildId, rgb)
		end
		welcomeFrame.segTal:SetActive(cfg.useRealTalents, rgb)
		welcomeFrame.segMode:SetActive(not cfg.pvpMode, rgb)
	end

	-- Refresh Main Setup Window
	if not mainFrame or not mainFrame:IsShown() then return end

	mainFrame.stripe:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)

	local function StyleTab(tabBtn, isOn)
		if isOn then
			tabBtn.fs:SetTextColor(0.96, 0.97, 0.99)
			tabBtn.ul:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
			tabBtn.ul:Show()
		else
			tabBtn.fs:SetTextColor(0.55, 0.57, 0.63)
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
		StyleBuildCard(card, cfg.targetBuild == card._buildId, rgb)
	end
	mainFrame.segTal:SetActive(cfg.useRealTalents, rgb)
	mainFrame.segMode:SetActive(not cfg.pvpMode, rgb)

	if build then
		local pts = ts.treePts
		mainFrame.cTitle:SetText(format("%s%s|r  |cff71717a(%s)|r", clsCol, build.name, cfg.pvpMode and "PvP" or "PvE"))
		mainFrame.cSub:SetText(format("Lv %d  •  %d/%d/%d", ts.level or 1, pts[1] or 0, pts[2] or 0, pts[3] or 0))

		-- Cap Progress Bars
		local caps = IS:GetPlayerCapsStatus(build)
		if caps.hitCap > 0 then
			local pct = caps.hitRating / caps.hitCap
			mainFrame.capBar1:SetData("Hit Rating",
				format("%d / %d%s", caps.hitRating, caps.hitCap, caps.hitCapped and " CAP" or ""),
				pct, caps.hitCapped and 0.22 or 0.95, caps.hitCapped and 0.80 or 0.72, caps.hitCapped and 0.44 or 0.18)
			mainFrame.capBar1:Show()
		else
			mainFrame.capBar1:SetData("Hit Rating", "Not required", 0, 0.4, 0.4, 0.45)
			mainFrame.capBar1:Show()
		end

		if caps.defCap > 0 then
			local pct = caps.defSkill / caps.defCap
			mainFrame.capBar2:SetData("Defense",
				format("%d / %d%s", caps.defSkill, caps.defCap, caps.defCapped and " CAP" or ""),
				pct, caps.defCapped and 0.22 or 0.95, caps.defCapped and 0.80 or 0.72, caps.defCapped and 0.44 or 0.18)
		elseif caps.expCap > 0 then
			local pct = caps.expRating / caps.expCap
			mainFrame.capBar2:SetData("Expertise",
				format("%d / %d%s", caps.expRating, caps.expCap, caps.expCapped and " CAP" or ""),
				pct, caps.expCapped and 0.22 or 0.95, caps.expCapped and 0.80 or 0.72, caps.expCapped and 0.44 or 0.18)
		else
			mainFrame.capBar2:SetData("Talent Engine", cfg.useRealTalents and "Actual Ranks" or "Full Lv80", 1, rgb[1], rgb[2], rgb[3])
		end

		-- Active Conversion Talents
		if not cfg.useRealTalents then
			mainFrame.talFS:SetText("|cff9ca3afTalents:|r  |cfffacc15Using full Lv80 endgame conversion assumptions|r")
		elseif #ts.activeList > 0 then
			mainFrame.talFS:SetText("|cff9ca3afTalents:|r  |cff60a5fa" .. tconcat(ts.activeList, "  •  ") .. "|r")
		elseif not BUILD_HAS_CONVERSION[build.id] then
			mainFrame.talFS:SetText("|cff9ca3afTalents:|r  |cff4ade80Direct stat scaling|r  |cff6b7280(no conversions needed for " .. build.name .. ")|r")
		else
			mainFrame.talFS:SetText("|cff9ca3afTalents:|r  |cff6b7280No conversion talents learned yet (leveling-safe)|r")
		end

		-- Visual Stat Weight Bars (Top 6)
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

	-- Tooltip Options Switches
	for _, row in ipairs(mainFrame.optRows) do
		local on = cfg[row._optKey] == true
		if on then
			row.sw:SetBackdropColor(0.11, 0.14, 0.16, 1)
			row.sw:SetBackdropBorderColor(rgb[1] * 0.78, rgb[2] * 0.78, rgb[3] * 0.78, 1)
			row.swFS:SetText("ON")
			row.swFS:SetTextColor(0.95, 0.97, 0.99)
		else
			row.sw:SetBackdropColor(0.05, 0.05, 0.07, 1)
			row.sw:SetBackdropBorderColor(0.18, 0.19, 0.23, 1)
			row.swFS:SetText("OFF")
			row.swFS:SetTextColor(0.50, 0.52, 0.58)
		end
	end
end

function IS:ShowWelcome()
	local f = BuildWelcomeFrame()
	f:Show()
	IS:RefreshUI()
end

function IS:ToggleUI()
	local f = BuildMainFrame()
	if f:IsShown() then
		f:Hide()
	else
		IS:ScanPlayerTalents()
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
