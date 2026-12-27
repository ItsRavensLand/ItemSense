--[[--------------------------------------------------------------------------
	ItemSenseUI.lua — First-Run Start Page, Obsidian Setup Panel & Mini Pill
	WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--------------------------------------------------------------------------]]

local IS = _G.ItemSense
if not IS then return end

local floor = math.floor
local format = string.format
local tinsert, tsort, tconcat = table.insert, table.sort, table.concat

local FONT_PATH = "Fonts\\FRIZQT__.TTF"
local BACKDROP_SOLID = {
	bgFile   = "Interface\\Buttons\\WHITE8X8",
	edgeFile = "Interface\\Buttons\\WHITE8X8",
	tile     = false,
	edgeSize = 1,
	insets   = { left = 0, right = 0, top = 0, bottom = 0 },
}

local welcomeFrame = nil
local mainFrame    = nil
local pillFrame    = nil
local activeTab    = "setup"

local function StyleBox(frame, bgR, bgG, bgB, bgA, bdR, bdG, bdB, bdA)
	frame:SetBackdrop(BACKDROP_SOLID)
	frame:SetBackdropColor(bgR, bgG, bgB, bgA or 0.96)
	frame:SetBackdropBorderColor(bdR or 0.18, bdG or 0.19, bdB or 0.24, bdA or 1)
end

local function MakeButton(parent, w, h, label)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(w, h)
	StyleBox(b, 0.10, 0.10, 0.13, 0.98, 0.22, 0.23, 0.28, 1)

	local fs = b:CreateFontString(nil, "OVERLAY")
	fs:SetFont(FONT_PATH, 10.5, "")
	fs:SetPoint("CENTER", 0, 0)
	fs:SetText(label or "")
	fs:SetTextColor(0.90, 0.91, 0.94)
	b.fs = fs

	b:SetScript("OnEnter", function(self)
		if self._bgH then
			self:SetBackdropColor(self._bgH[1], self._bgH[2], self._bgH[3], 1)
		else
			self:SetBackdropColor(0.16, 0.17, 0.22, 1)
		end
	end)
	b:SetScript("OnLeave", function(self)
		if self._bgN then
			self:SetBackdropColor(self._bgN[1], self._bgN[2], self._bgN[3], 0.98)
		else
			self:SetBackdropColor(0.10, 0.10, 0.13, 0.98)
		end
	end)
	return b
end

local function StylePillBtn(btn, isOn, label, onRGB)
	if isOn then
		local r, g, b = 0.08, 0.18, 0.12
		local br, bg, bb = 0.18, 0.56, 0.32
		if onRGB then
			r, g, b = onRGB[1] * 0.24, onRGB[2] * 0.24, onRGB[3] * 0.24
			br, bg, bb = onRGB[1] * 0.78, onRGB[2] * 0.78, onRGB[3] * 0.78
		end
		btn._bgN = { r, g, b }
		btn._bgH = { r + 0.05, g + 0.05, b + 0.05 }
		btn:SetBackdropColor(r, g, b, 0.98)
		btn:SetBackdropBorderColor(br, bg, bb, 1)
		btn.fs:SetText(label)
		btn.fs:SetTextColor(0.96, 0.97, 0.99)
	else
		btn._bgN = { 0.09, 0.09, 0.12 }
		btn._bgH = { 0.14, 0.15, 0.19 }
		btn:SetBackdropColor(0.09, 0.09, 0.12, 0.98)
		btn:SetBackdropBorderColor(0.20, 0.21, 0.26, 1)
		btn.fs:SetText(label)
		btn.fs:SetTextColor(0.68, 0.70, 0.76)
	end
end

local function GetClassBuilds()
	local ts = IS:GetTalentState()
	return IS.BUILDS_BY_CLASS[ts.classFile] or IS.BUILDS_BY_CLASS["WARRIOR"]
end

local function FormatTopWeights(build)
	local arr = {}
	for k, w in pairs(build.w) do
		if w and w >= 0.8 and k ~= "STAMINA" then
			tinsert(arr, { k = k, w = w })
		end
	end
	tsort(arr, function(a, b) return a.w > b.w end)
	local short = {
		STRENGTH = "Str", AGILITY = "Agi", INTELLECT = "Int", SPIRIT = "Spi",
		ATTACK_POWER = "AP", SPELL_POWER = "SP", ARP = "ArP", CRIT = "Crit",
		HASTE = "Haste", HIT = "Hit", EXPERTISE = "Exp", DEFENSE = "Def",
		DODGE = "Dodge", PARRY = "Parry", BLOCK_RATING = "Blk", BLOCK_VALUE = "BlkV",
		MP5 = "MP5", ARMOR = "Armor",
	}
	local out = {}
	for i = 1, math.min(6, #arr) do
		out[i] = format("%s %.1f", short[arr[i].k] or arr[i].k, arr[i].w)
	end
	return tconcat(out, "  •  ")
end

-- Draggable Floating Mini Pill --------------------------------------

local function BuildPill()
	if pillFrame then return pillFrame end
	local f = CreateFrame("Button", "ItemSenseMiniPill", UIParent)
	f:SetSize(96, 22)
	f:SetFrameStrata("MEDIUM")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	f:RegisterForDrag("LeftButton")
	StyleBox(f, 0.06, 0.06, 0.08, 0.92, 0.20, 0.22, 0.28, 1)

	local cfg = IS:GetConfig()
	if cfg.pillPos then
		f:SetPoint(cfg.pillPos.p or "TOP", UIParent, cfg.pillPos.rp or "TOP", cfg.pillPos.x or 110, cfg.pillPos.y or -14)
	else
		f:SetPoint("TOP", UIParent, "TOP", 110, -14)
	end

	local dot = f:CreateTexture(nil, "ARTWORK")
	dot:SetSize(6, 6)
	dot:SetPoint("LEFT", 7, 0)
	dot:SetTexture("Interface\\Buttons\\WHITE8X8")
	f.dot = dot

	local fs = f:CreateFontString(nil, "OVERLAY")
	fs:SetFont(FONT_PATH, 9.5, "OUTLINE")
	fs:SetPoint("LEFT", dot, "RIGHT", 5, 0)
	fs:SetPoint("RIGHT", -5, 0)
	fs:SetJustifyH("LEFT")
	f.fs = fs

	f:SetScript("OnDragStart", function(self)
		self._drag = true
		self:StartMoving()
	end)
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
		local c = IS:GetConfig()
		local b = IS:GetActiveBuild()
		local ts = IS:GetTalentState()
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
		GameTooltip:AddLine("|cff38bdf8ItemSense v2|r", 1, 1, 1)
		if b then
			GameTooltip:AddDoubleLine("Active Build:", (IS.CLASS_COLORS[b.class] or "") .. b.name .. "|r", 0.7, 0.7, 0.75, 1, 1, 1)
		end
		GameTooltip:AddDoubleLine("Mode / Talents:", format("%s / %s",
			c.pvpMode and "|cfffacc15PvP|r" or "|cff4ade80PvE|r",
			c.useRealTalents and format("Real (Lv%d)", ts.level or 1) or "Full Lv80"), 0.7, 0.7, 0.75, 1, 1, 1)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine("|cff9ca3afLeft-Click:|r Open Setup & Options", 1, 1, 1)
		GameTooltip:AddLine("|cff9ca3afRight-Click:|r Toggle PvE / PvP", 1, 1, 1)
		GameTooltip:AddLine("|cff9ca3afDrag:|r Move pill", 1, 1, 1)
		GameTooltip:Show()
	end)
	f:SetScript("OnLeave", function() GameTooltip:Hide() end)

	pillFrame = f
	return f
end

-- First-Run Welcome / Start Page Wizard -----------------------------

local function BuildWelcomeFrame()
	if welcomeFrame then return welcomeFrame end
	local f = CreateFrame("Frame", "ItemSenseWelcomeFrame", UIParent)
	f:SetSize(420, 356)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
	f:SetFrameStrata("DIALOG")
	f:SetClampedToScreen(true)
	f:SetMovable(true)
	f:EnableMouse(true)
	f:RegisterForDrag("LeftButton")
	f:SetScript("OnDragStart", function(self) self:StartMoving() end)
	f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
	StyleBox(f, 0.05, 0.05, 0.07, 0.98, 0.24, 0.36, 0.48, 1)
	tinsert(UISpecialFrames, "ItemSenseWelcomeFrame")

	-- Header
	local head = CreateFrame("Frame", nil, f)
	head:SetHeight(36)
	head:SetPoint("TOPLEFT", 1, -1)
	head:SetPoint("TOPRIGHT", -1, -1)
	StyleBox(head, 0.08, 0.09, 0.12, 1, 0.16, 0.18, 0.24, 1)

	local hTitle = head:CreateFontString(nil, "OVERLAY")
	hTitle:SetFont(FONT_PATH, 12.5, "OUTLINE")
	hTitle:SetPoint("LEFT", 12, 0)
	hTitle:SetText("|cff38bdf8ItemSense|r  |cfffafafaQuick Setup|r")

	local closeBtn = MakeButton(head, 20, 20, "x")
	closeBtn:SetPoint("RIGHT", -8, 0)
	closeBtn:SetScript("OnClick", function()
		IS:GetConfig().setupDone = true
		f:Hide()
	end)

	-- Character Detection Banner
	local infoBox = CreateFrame("Frame", nil, f)
	infoBox:SetHeight(42)
	infoBox:SetPoint("TOPLEFT", 12, -46)
	infoBox:SetPoint("TOPRIGHT", -12, -46)
	StyleBox(infoBox, 0.08, 0.08, 0.10, 1, 0.16, 0.17, 0.22, 1)

	local charInfo = infoBox:CreateFontString(nil, "OVERLAY")
	charInfo:SetFont(FONT_PATH, 11, "")
	charInfo:SetPoint("TOPLEFT", 10, -7)
	f.charInfo = charInfo

	local charSub = infoBox:CreateFontString(nil, "OVERLAY")
	charSub:SetFont(FONT_PATH, 9.5, "")
	charSub:SetPoint("BOTTOMLEFT", 10, 7)
	charSub:SetTextColor(0.62, 0.65, 0.72)
	f.charSub = charSub

	-- Step 1: Choose Target Build
	local s1 = f:CreateFontString(nil, "OVERLAY")
	s1:SetFont(FONT_PATH, 10, "")
	s1:SetPoint("TOPLEFT", 14, -98)
	s1:SetTextColor(0.66, 0.70, 0.78)
	s1:SetText("1. CHOOSE YOUR TARGET BUILD")

	f.buildBtns = {}
	local builds = GetClassBuilds()
	local totalChoices = 1 + #builds
	local btnW = floor((396 - (totalChoices - 1) * 6) / totalChoices)

	local autoBtn = MakeButton(f, btnW, 28, "Auto-Detect")
	autoBtn:SetPoint("TOPLEFT", 12, -114)
	autoBtn._buildId = "AUTO"
	autoBtn:SetScript("OnClick", function()
		IS:GetConfig().targetBuild = "AUTO"
		IS:RefreshUI()
	end)
	tinsert(f.buildBtns, autoBtn)

	for i, b in ipairs(builds) do
		local bb = MakeButton(f, btnW, 28, b.name)
		bb:SetPoint("LEFT", f.buildBtns[#f.buildBtns], "RIGHT", 6, 0)
		bb._buildId = b.id
		bb:SetScript("OnClick", function()
			IS:GetConfig().targetBuild = b.id
			IS:RefreshUI()
		end)
		tinsert(f.buildBtns, bb)
	end

	-- Step 2: Talent Calculation Mode (Leveling vs Endgame)
	local s2 = f:CreateFontString(nil, "OVERLAY")
	s2:SetFont(FONT_PATH, 10, "")
	s2:SetPoint("TOPLEFT", 14, -154)
	s2:SetTextColor(0.66, 0.70, 0.78)
	s2:SetText("2. TALENT CALCULATION (LEVELING SAFE)")

	local btnReal = MakeButton(f, 195, 28, "Real Learned Talents Only")
	btnReal:SetPoint("TOPLEFT", 12, -170)
	btnReal:SetScript("OnClick", function()
		IS:GetConfig().useRealTalents = true
		IS:RefreshUI()
	end)
	f.btnReal = btnReal

	local btnMax = MakeButton(f, 195, 28, "Assume Full Lv80 Talents")
	btnMax:SetPoint("LEFT", btnReal, "RIGHT", 6, 0)
	btnMax:SetScript("OnClick", function()
		IS:GetConfig().useRealTalents = false
		IS:RefreshUI()
	end)
	f.btnMax = btnMax

	local lvlNote = f:CreateFontString(nil, "OVERLAY")
	lvlNote:SetFont(FONT_PATH, 9.5, "")
	lvlNote:SetPoint("TOPLEFT", 14, -203)
	lvlNote:SetWidth(392)
	lvlNote:SetJustifyH("LEFT")
	lvlNote:SetTextColor(0.58, 0.62, 0.68)
	lvlNote:SetText("With 'Real Learned Talents', a Lv20 Warrior won't get Titan's Grip or Armored to the Teeth bonuses until those talents are actually learned.")

	-- Step 3: PvE or PvP Mode
	local s3 = f:CreateFontString(nil, "OVERLAY")
	s3:SetFont(FONT_PATH, 10, "")
	s3:SetPoint("TOPLEFT", 14, -236)
	s3:SetTextColor(0.66, 0.70, 0.78)
	s3:SetText("3. PLAYSTYLE MODE")

	local btnPvE = MakeButton(f, 195, 26, "PvE (Dungeons & Raids)")
	btnPvE:SetPoint("TOPLEFT", 12, -252)
	btnPvE:SetScript("OnClick", function()
		IS:GetConfig().pvpMode = false
		IS:RefreshUI()
	end)
	f.btnPvE = btnPvE

	local btnPvP = MakeButton(f, 195, 26, "PvP (Arena & Battlegrounds)")
	btnPvP:SetPoint("LEFT", btnPvE, "RIGHT", 6, 0)
	btnPvP:SetScript("OnClick", function()
		IS:GetConfig().pvpMode = true
		IS:RefreshUI()
	end)
	f.btnPvP = btnPvP

	-- Done Button
	local startBtn = MakeButton(f, 230, 32, "Save & Start Using ItemSense")
	startBtn:SetPoint("BOTTOM", 0, 14)
	StylePillBtn(startBtn, true, "Save & Start Using ItemSense", { 0.20, 0.78, 0.42 })
	startBtn:SetScript("OnClick", function()
		IS:GetConfig().setupDone = true
		f:Hide()
		IS:RefreshUI()
		DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Setup saved! Hover any item to inspect, or type |cffffff00/is|r to change options anytime.")
	end)

	f:Hide()
	welcomeFrame = f
	return f
end

-- Main Setup & Options Panel (/is) ----------------------------------

local function BuildMainFrame()
	if mainFrame then return mainFrame end
	local f = CreateFrame("Frame", "ItemSenseMainFrame", UIParent)
	f:SetSize(446, 396)
	f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
	f:SetFrameStrata("HIGH")
	f:SetClampedToScreen(true)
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
	StyleBox(f, 0.05, 0.05, 0.07, 0.97, 0.18, 0.19, 0.24, 1)
	tinsert(UISpecialFrames, "ItemSenseMainFrame")

	local cfg = IS:GetConfig()
	if cfg.winPos then
		f:ClearAllPoints()
		f:SetPoint(cfg.winPos.p or "CENTER", UIParent, cfg.winPos.rp or "CENTER", cfg.winPos.x or 0, cfg.winPos.y or 20)
	end

	-- Header
	local head = CreateFrame("Frame", nil, f)
	head:SetHeight(32)
	head:SetPoint("TOPLEFT", 1, -1)
	head:SetPoint("TOPRIGHT", -1, -1)
	StyleBox(head, 0.08, 0.08, 0.11, 1, 0.14, 0.15, 0.19, 1)

	local hTitle = head:CreateFontString(nil, "OVERLAY")
	hTitle:SetFont(FONT_PATH, 12, "OUTLINE")
	hTitle:SetPoint("LEFT", 12, 0)
	hTitle:SetText("|cff38bdf8ITEM|r|cfffafafaSENSE|r  |cff71717av2 · 31 WotLK Builds|r")

	local closeBtn = MakeButton(head, 22, 20, "x")
	closeBtn:SetPoint("RIGHT", -6, 0)
	closeBtn:SetScript("OnClick", function() f:Hide() end)

	-- Tab Buttons
	local tabSetup = MakeButton(f, 208, 24, "My Build & Talents")
	tabSetup:SetPoint("TOPLEFT", 12, -40)
	tabSetup:SetScript("OnClick", function() activeTab = "setup"; IS:RefreshUI() end)
	f.tabSetup = tabSetup

	local tabOpts = MakeButton(f, 208, 24, "Tooltip & Options")
	tabOpts:SetPoint("LEFT", tabSetup, "RIGHT", 6, 0)
	tabOpts:SetScript("OnClick", function() activeTab = "options"; IS:RefreshUI() end)
	f.tabOpts = tabOpts

	-- === TAB 1: BUILD & TALENTS ===
	local pSetup = CreateFrame("Frame", nil, f)
	pSetup:SetPoint("TOPLEFT", 12, -72)
	pSetup:SetPoint("BOTTOMRIGHT", -12, 42)
	f.pSetup = pSetup

	local l1 = pSetup:CreateFontString(nil, "OVERLAY")
	l1:SetFont(FONT_PATH, 10, "")
	l1:SetPoint("TOPLEFT", 2, 0)
	l1:SetTextColor(0.62, 0.65, 0.72)
	l1:SetText("TARGET BUILD")

	f.buildBtns = {}
	local builds = GetClassBuilds()
	local totalC = 1 + #builds
	local bw = floor((422 - (totalC - 1) * 6) / totalC)

	local ab = MakeButton(pSetup, bw, 26, "Auto")
	ab:SetPoint("TOPLEFT", 0, -16)
	ab._buildId = "AUTO"
	ab:SetScript("OnClick", function() IS:GetConfig().targetBuild = "AUTO"; IS:RefreshUI() end)
	tinsert(f.buildBtns, ab)

	for _, b in ipairs(builds) do
		local bb = MakeButton(pSetup, bw, 26, b.name)
		bb:SetPoint("LEFT", f.buildBtns[#f.buildBtns], "RIGHT", 6, 0)
		bb._buildId = b.id
		bb:SetScript("OnClick", function() IS:GetConfig().targetBuild = b.id; IS:RefreshUI() end)
		tinsert(f.buildBtns, bb)
	end

	-- Mode & Talent Engine Toggles
	local btnPvE = MakeButton(pSetup, 102, 24, "PvE Mode")
	btnPvE:SetPoint("TOPLEFT", 0, -52)
	btnPvE:SetScript("OnClick", function() IS:GetConfig().pvpMode = false; IS:RefreshUI() end)
	f.btnPvE = btnPvE

	local btnPvP = MakeButton(pSetup, 102, 24, "PvP Mode")
	btnPvP:SetPoint("LEFT", btnPvE, "RIGHT", 6, 0)
	btnPvP:SetScript("OnClick", function() IS:GetConfig().pvpMode = true; IS:RefreshUI() end)
	f.btnPvP = btnPvP

	local btnTalMode = MakeButton(pSetup, 206, 24, "Real Talents Only: ON")
	btnTalMode:SetPoint("LEFT", btnPvP, "RIGHT", 6, 0)
	btnTalMode:SetScript("OnClick", function()
		local c = IS:GetConfig()
		c.useRealTalents = not c.useRealTalents
		IS:RefreshUI()
	end)
	f.btnTalMode = btnTalMode

	-- Live Character Telemetry Card
	local card = CreateFrame("Frame", nil, pSetup)
	card:SetPoint("TOPLEFT", 0, -86)
	card:SetPoint("TOPRIGHT", 0, -86)
	card:SetHeight(192)
	StyleBox(card, 0.07, 0.07, 0.09, 1, 0.16, 0.17, 0.22, 1)

	local cHead = card:CreateFontString(nil, "OVERLAY")
	cHead:SetFont(FONT_PATH, 11.5, "OUTLINE")
	cHead:SetPoint("TOPLEFT", 10, -10)
	f.cHead = cHead

	local cSub = card:CreateFontString(nil, "OVERLAY")
	cSub:SetFont(FONT_PATH, 10, "")
	cSub:SetPoint("TOPLEFT", 10, -28)
	cSub:SetTextColor(0.68, 0.72, 0.78)
	f.cSub = cSub

	local cCaps = card:CreateFontString(nil, "OVERLAY")
	cCaps:SetFont(FONT_PATH, 10, "")
	cCaps:SetPoint("TOPLEFT", 10, -52)
	cCaps:SetWidth(400)
	cCaps:SetJustifyH("LEFT")
	f.cCaps = cCaps

	local cTalTitle = card:CreateFontString(nil, "OVERLAY")
	cTalTitle:SetFont(FONT_PATH, 10, "")
	cTalTitle:SetPoint("TOPLEFT", 10, -82)
	cTalTitle:SetTextColor(0.60, 0.64, 0.70)
	cTalTitle:SetText("DETECTED CONVERSION & KEY TALENTS:")

	local cTalList = card:CreateFontString(nil, "OVERLAY")
	cTalList:SetFont(FONT_PATH, 10, "")
	cTalList:SetPoint("TOPLEFT", 10, -98)
	cTalList:SetWidth(400)
	cTalList:SetJustifyH("LEFT")
	f.cTalList = cTalList

	local cWTitle = card:CreateFontString(nil, "OVERLAY")
	cWTitle:SetFont(FONT_PATH, 10, "")
	cWTitle:SetPoint("TOPLEFT", 10, -138)
	cWTitle:SetTextColor(0.60, 0.64, 0.70)
	cWTitle:SetText("ACTIVE BUILD STAT WEIGHTS (TOP STATS):")

	local cWList = card:CreateFontString(nil, "OVERLAY")
	cWList:SetFont(FONT_PATH, 10, "")
	cWList:SetPoint("TOPLEFT", 10, -154)
	cWList:SetWidth(400)
	cWList:SetJustifyH("LEFT")
	cWList:SetTextColor(0.92, 0.86, 0.52)
	f.cWList = cWList

	-- === TAB 2: TOOLTIP & DISPLAY OPTIONS ===
	local pOpts = CreateFrame("Frame", nil, f)
	pOpts:SetPoint("TOPLEFT", 12, -72)
	pOpts:SetPoint("BOTTOMRIGHT", -12, 42)
	f.pOpts = pOpts

	local optDefs = {
		{ key = "dynamicCaps",     label = "Dynamic Hit / Expertise / Defense Cap Scaling",     desc = "Lowers Hit/Exp weight automatically once your character is over cap." },
		{ key = "showBestSpecs",   label = "Show 'Best For' Top Specs Across All Classes",      desc = "Displays which WotLK builds want this item most (great for raid loot / AH)." },
		{ key = "showPurity",      label = "Show Stat Purity % & Wasted-Budget Warnings",       desc = "Flags mixed/diluted items (e.g. Spell Power on Plate melee)." },
		{ key = "showDeltas",      label = "Show 'vs Equipped' Stat Deltas (+Str / -Hit)",      desc = "Displays quick green/red stat differences against your equipped slot." },
		{ key = "showConversions", label = "Show Live Talent Conversion Bonuses in Tooltip",    desc = "Shows Armor->AP (Bladed Armor/Armored to Teeth), Int->AP, Spirit->SP." },
		{ key = "showPill",        label = "Show Floating Mini Pill Button",                    desc = "Small draggable pill for quick setup access and PvE/PvP toggle." },
	}

	f.optRows = {}
	for i, od in ipairs(optDefs) do
		local row = MakeButton(pOpts, 422, 40, "")
		row:SetPoint("TOPLEFT", 0, -(i - 1) * 45)
		row.fs:SetText("")

		local dot = row:CreateTexture(nil, "ARTWORK")
		dot:SetSize(5, 28)
		dot:SetPoint("LEFT", 6, 0)
		dot:SetTexture("Interface\\Buttons\\WHITE8X8")
		row.dot = dot

		local t1 = row:CreateFontString(nil, "OVERLAY")
		t1:SetFont(FONT_PATH, 10.5, "")
		t1:SetPoint("TOPLEFT", 18, -6)
		t1:SetText(od.label)
		row.t1 = t1

		local t2 = row:CreateFontString(nil, "OVERLAY")
		t2:SetFont(FONT_PATH, 9, "")
		t2:SetPoint("BOTTOMLEFT", 18, 6)
		t2:SetTextColor(0.56, 0.59, 0.66)
		t2:SetText(od.desc)
		row.t2 = t2

		local stateFS = row:CreateFontString(nil, "OVERLAY")
		stateFS:SetFont(FONT_PATH, 10, "OUTLINE")
		stateFS:SetPoint("RIGHT", -10, 0)
		row.stateFS = stateFS

		row._optKey = od.key
		row:SetScript("OnClick", function()
			local c = IS:GetConfig()
			c[od.key] = not c[od.key]
			IS:RefreshUI()
		end)
		tinsert(f.optRows, row)
	end

	-- Footer Bar
	local wizBtn = MakeButton(f, 148, 24, "Re-run Start Wizard")
	wizBtn:SetPoint("BOTTOMLEFT", 12, 10)
	wizBtn:SetScript("OnClick", function()
		f:Hide()
		IS:ShowWelcome()
	end)

	local cacheBtn = MakeButton(f, 128, 24, "Clear Item Cache")
	cacheBtn:SetPoint("BOTTOMRIGHT", -12, 10)
	cacheBtn:SetScript("OnClick", function()
		IS:ClearCache()
		DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Cleared parsed item cache.")
	end)

	f:Hide()
	mainFrame = f
	return f
end

-- Live UI Refresh ---------------------------------------------------

function IS:RefreshUI()
	local cfg = IS:GetConfig()
	local build = IS:GetActiveBuild()
	local ts = IS:GetTalentState()
	local rgb = IS.CLASS_RGB[ts.classFile] or { 0.22, 0.74, 0.97 }
	local clsCol = IS.CLASS_COLORS[ts.classFile] or "|cffffffff"

	-- Refresh Mini Pill
	if pillFrame then
		pillFrame.dot:SetVertexColor(rgb[1], rgb[2], rgb[3], 1)
		local tag = build and build.name or "Setup"
		if #tag > 11 then tag = tag:sub(1, 11) end
		pillFrame.fs:SetText(format("%s%s|r%s", clsCol, tag, cfg.pvpMode and " |cfffacc15P|r" or ""))
		if cfg.showPill then pillFrame:Show() else pillFrame:Hide() end
	end

	-- Refresh Welcome Wizard if shown
	if welcomeFrame and welcomeFrame:IsShown() then
		local pts = ts.treePts
		welcomeFrame.charInfo:SetText(format("%sLevel %d %s|r  |cff9ca3af(%d/%d/%d talents)|r",
			clsCol, ts.level or 1, ts.classFile or "HERO", pts[1] or 0, pts[2] or 0, pts[3] or 0))
		welcomeFrame.charSub:SetText(format("Detected Active Build: %s%s|r  •  31 WotLK build formulas ready",
			clsCol, IS:DetectAutoBuild().name))

		for _, bb in ipairs(welcomeFrame.buildBtns) do
			StylePillBtn(bb, cfg.targetBuild == bb._buildId, bb.fs:GetText(), rgb)
		end
		StylePillBtn(welcomeFrame.btnReal, cfg.useRealTalents, "Real Learned Talents Only", { 0.22, 0.78, 0.45 })
		StylePillBtn(welcomeFrame.btnMax, not cfg.useRealTalents, "Assume Full Lv80 Talents", { 0.95, 0.76, 0.20 })
		StylePillBtn(welcomeFrame.btnPvE, not cfg.pvpMode, "PvE (Dungeons & Raids)", { 0.22, 0.74, 0.97 })
		StylePillBtn(welcomeFrame.btnPvP, cfg.pvpMode, "PvP (Arena & Battlegrounds)", { 0.95, 0.76, 0.20 })
	end

	-- Refresh Main Frame if shown
	if not mainFrame or not mainFrame:IsShown() then return end

	StylePillBtn(mainFrame.tabSetup, activeTab == "setup", "My Build & Talents", { 0.22, 0.74, 0.97 })
	StylePillBtn(mainFrame.tabOpts, activeTab == "options", "Tooltip & Options", { 0.22, 0.74, 0.97 })
	if activeTab == "setup" then
		mainFrame.pSetup:Show()
		mainFrame.pOpts:Hide()
	else
		mainFrame.pSetup:Hide()
		mainFrame.pOpts:Show()
	end

	for _, bb in ipairs(mainFrame.buildBtns) do
		StylePillBtn(bb, cfg.targetBuild == bb._buildId, bb.fs:GetText(), rgb)
	end
	StylePillBtn(mainFrame.btnPvE, not cfg.pvpMode, "PvE Mode", { 0.22, 0.74, 0.97 })
	StylePillBtn(mainFrame.btnPvP, cfg.pvpMode, "PvP Mode", { 0.95, 0.76, 0.20 })
	StylePillBtn(mainFrame.btnTalMode, cfg.useRealTalents,
		cfg.useRealTalents and "Real Talents Only: ON" or "Assume Lv80 Talents",
		cfg.useRealTalents and { 0.22, 0.78, 0.45 } or { 0.95, 0.76, 0.20 })

	if build then
		local pts = ts.treePts
		mainFrame.cHead:SetText(format("Active Formula: %s%s|r %s", clsCol, build.name, cfg.pvpMode and "|cfffacc15[PvP]|r" or "|cff4ade80[PvE]|r"))
		mainFrame.cSub:SetText(format("Level %d  •  Talents %d/%d/%d  •  Engine: %s",
			ts.level or 1, pts[1] or 0, pts[2] or 0, pts[3] or 0,
			cfg.useRealTalents and "Actual Learned Ranks" or "Full Endgame Ranks"))

		local caps = IS:GetPlayerCapsStatus(build)
		local capParts = {}
		if caps.hitCap > 0 then
			tinsert(capParts, format("Hit: %s%d / %d%s|r", caps.hitCapped and "|cff4ade80" or "|cfffacc15", caps.hitRating, caps.hitCap, caps.hitCapped and " (CAP)" or ""))
		end
		if caps.expCap > 0 then
			tinsert(capParts, format("Exp: %s%d / %d%s|r", caps.expCapped and "|cff4ade80" or "|cfffacc15", caps.expRating, caps.expCap, caps.expCapped and " (CAP)" or ""))
		end
		if caps.defCap > 0 then
			tinsert(capParts, format("Def: %s%d / %d%s|r", caps.defCapped and "|cff4ade80" or "|cfffacc15", caps.defSkill, caps.defCap, caps.defCapped and " (CAP)" or ""))
		end
		mainFrame.cCaps:SetText(#capParts > 0 and tconcat(capParts, "   |   ") or "|cff9ca3afNo Hit/Def cap required for this build.|r")

		if not cfg.useRealTalents then
			mainFrame.cTalList:SetText("|cfffacc15Assuming all max-rank Lv80 class conversion talents.|r")
		elseif #ts.activeList > 0 then
			mainFrame.cTalList:SetText("|cff60a5fa" .. tconcat(ts.activeList, "  •  ") .. "|r")
		else
			mainFrame.cTalList:SetText("|cff71717aNone learned yet (leveling-safe: endgame talent bonuses stay 0 until learned).|r")
		end

		mainFrame.cWList:SetText(FormatTopWeights(build))
	end

	for _, row in ipairs(mainFrame.optRows) do
		local on = cfg[row._optKey] == true
		if on then
			row._bgN = { 0.08, 0.13, 0.10 }
			row._bgH = { 0.11, 0.18, 0.14 }
			row:SetBackdropColor(0.08, 0.13, 0.10, 0.98)
			row:SetBackdropBorderColor(0.16, 0.44, 0.26, 1)
			row.dot:SetVertexColor(0.24, 0.86, 0.46, 1)
			row.stateFS:SetText("|cff4ade80ON|r")
		else
			row._bgN = { 0.08, 0.08, 0.10 }
			row._bgH = { 0.13, 0.13, 0.16 }
			row:SetBackdropColor(0.08, 0.08, 0.10, 0.98)
			row:SetBackdropBorderColor(0.18, 0.19, 0.23, 1)
			row.dot:SetVertexColor(0.35, 0.36, 0.42, 0.8)
			row.stateFS:SetText("|cff9ca3afOFF|r")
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
