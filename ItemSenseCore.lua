--[[--------------------------------------------------------------------------
	ItemSenseCore.lua — Item Parser, Per-Build Math Scorer & Tooltip Hook
	WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--------------------------------------------------------------------------]]

local IS = _G.ItemSense
if not IS then return end

local floor, abs, max, min = math.floor, math.abs, math.max, math.min
local format, lower = string.format, string.lower
local tinsert, tsort, tconcat = table.insert, table.sort, table.concat

-- WotLK 3.3.5a Inventory Slot IDs
local INVSLOT_HEAD      = 1
local INVSLOT_NECK      = 2
local INVSLOT_SHOULDER  = 3
local INVSLOT_CHEST     = 5
local INVSLOT_WAIST     = 6
local INVSLOT_LEGS      = 7
local INVSLOT_FEET      = 8
local INVSLOT_WRIST     = 9
local INVSLOT_HAND      = 10
local INVSLOT_FINGER1   = 11
local INVSLOT_FINGER2   = 12
local INVSLOT_TRINKET1  = 13
local INVSLOT_TRINKET2  = 14
local INVSLOT_BACK      = 15
local INVSLOT_MAINHAND  = 16
local INVSLOT_OFFHAND   = 17
local INVSLOT_RANGED    = 18

local SLOT_MAP = {
	INVTYPE_HEAD           = { INVSLOT_HEAD },
	INVTYPE_NECK           = { INVSLOT_NECK },
	INVTYPE_SHOULDER       = { INVSLOT_SHOULDER },
	INVTYPE_BACK           = { INVSLOT_BACK },
	INVTYPE_CLOAK          = { INVSLOT_BACK },
	INVTYPE_CHEST          = { INVSLOT_CHEST },
	INVTYPE_ROBE           = { INVSLOT_CHEST },
	INVTYPE_WRIST          = { INVSLOT_WRIST },
	INVTYPE_HAND           = { INVSLOT_HAND },
	INVTYPE_WAIST          = { INVSLOT_WAIST },
	INVTYPE_LEGS           = { INVSLOT_LEGS },
	INVTYPE_FEET           = { INVSLOT_FEET },
	INVTYPE_FINGER         = { INVSLOT_FINGER1, INVSLOT_FINGER2 },
	INVTYPE_TRINKET        = { INVSLOT_TRINKET1, INVSLOT_TRINKET2 },
	INVTYPE_WEAPON         = { INVSLOT_MAINHAND, INVSLOT_OFFHAND },
	INVTYPE_SHIELD         = { INVSLOT_OFFHAND },
	INVTYPE_2HWEAPON       = { INVSLOT_MAINHAND },
	INVTYPE_WEAPONMAINHAND = { INVSLOT_MAINHAND },
	INVTYPE_WEAPONOFFHAND  = { INVSLOT_OFFHAND },
	INVTYPE_HOLDABLE       = { INVSLOT_OFFHAND },
	INVTYPE_RANGED         = { INVSLOT_RANGED },
	INVTYPE_RANGEDRIGHT    = { INVSLOT_RANGED },
	INVTYPE_THROWN         = { INVSLOT_RANGED },
	INVTYPE_RELIC          = { INVSLOT_RANGED },
}

local ARMOR_SLOTS = {
	INVTYPE_HEAD = true, INVTYPE_SHOULDER = true, INVTYPE_CHEST = true, INVTYPE_ROBE = true,
	INVTYPE_WRIST = true, INVTYPE_HAND = true, INVTYPE_WAIST = true, INVTYPE_LEGS = true,
	INVTYPE_FEET = true, INVTYPE_SHIELD = true,
}

local WEAPON_SLOTS = {
	INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_WEAPONMAINHAND = true,
	INVTYPE_WEAPONOFFHAND = true, INVTYPE_HOLDABLE = true, INVTYPE_RANGED = true,
	INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true,
}

-- Complete WotLK 3.3.5a GetItemStats() keys
local STAT_KEYS = {
	STAMINA       = "ITEM_MOD_STAMINA_SHORT",
	STRENGTH      = "ITEM_MOD_STRENGTH_SHORT",
	AGILITY       = "ITEM_MOD_AGILITY_SHORT",
	INTELLECT     = "ITEM_MOD_INTELLECT_SHORT",
	SPIRIT        = "ITEM_MOD_SPIRIT_SHORT",
	ATTACK_POWER  = "ITEM_MOD_ATTACK_POWER_SHORT",
	SPELL_POWER   = "ITEM_MOD_SPELL_POWER_SHORT",
	CRIT          = "ITEM_MOD_CRIT_RATING_SHORT",
	HASTE         = "ITEM_MOD_HASTE_RATING_SHORT",
	HIT           = "ITEM_MOD_HIT_RATING_SHORT",
	EXPERTISE     = "ITEM_MOD_EXPERTISE_RATING_SHORT",
	ARP           = "ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT",
	DEFENSE       = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT",
	DODGE         = "ITEM_MOD_DODGE_RATING_SHORT",
	PARRY         = "ITEM_MOD_PARRY_RATING_SHORT",
	BLOCK_RATING  = "ITEM_MOD_BLOCK_RATING_SHORT",
	BLOCK_VALUE   = "ITEM_MOD_BLOCK_VALUE_SHORT",
	MP5           = "ITEM_MOD_POWER_REGEN0_SHORT",
	RESILIENCE    = "ITEM_MOD_RESILIENCE_RATING_SHORT",
}

local SOCKET_KEYS = {
	"EMPTY_SOCKET_RED",
	"EMPTY_SOCKET_YELLOW",
	"EMPTY_SOCKET_BLUE",
	"EMPTY_SOCKET_META",
	"EMPTY_SOCKET_PRISMATIC",
}

local STAT_LABELS = {
	STRENGTH = "Str", AGILITY = "Agi", INTELLECT = "Int", SPIRIT = "Spi", STAMINA = "Stam",
	ATTACK_POWER = "AP", SPELL_POWER = "SP", ARP = "ArP", CRIT = "Crit", HASTE = "Haste",
	HIT = "Hit", EXPERTISE = "Exp", DEFENSE = "Def", DODGE = "Dodge", PARRY = "Parry",
	BLOCK_RATING = "Blk", BLOCK_VALUE = "BlkV", MP5 = "MP5", RESILIENCE = "Resil", ARMOR = "Armor",
}

local DELTA_ORDER = {
	"STRENGTH", "AGILITY", "SPELL_POWER", "INTELLECT", "ARP", "HIT", "EXPERTISE",
	"HASTE", "CRIT", "ATTACK_POWER", "SPIRIT", "MP5", "DEFENSE", "DODGE", "PARRY",
	"RESILIENCE", "STAMINA", "ARMOR",
}

-- SavedVariables accessors ------------------------------------------

local DEFAULT_CHAR_CFG = {
	setupDone       = false,
	targetBuild     = "AUTO",  -- "AUTO" or specific build.id (e.g. "war_fury")
	pvpMode         = false,
	useRealTalents  = true,    -- Leveling-safe: only apply learned talent ranks!
	dynamicCaps     = true,
	showBestSpecs   = true,
	showPurity      = true,
	showDeltas      = true,
	showConversions = true,
	showPill        = true,
}

function IS:GetConfig()
	if not ItemSenseCharDB then ItemSenseCharDB = {} end
	for k, v in pairs(DEFAULT_CHAR_CFG) do
		if ItemSenseCharDB[k] == nil then
			ItemSenseCharDB[k] = v
		end
	end
	return ItemSenseCharDB
end

function IS:GetActiveBuild()
	local cfg = self:GetConfig()
	if cfg.targetBuild and cfg.targetBuild ~= "AUTO" and IS.BUILD_BY_ID[cfg.targetBuild] then
		return IS.BUILD_BY_ID[cfg.targetBuild]
	end
	return self:DetectAutoBuild()
end

-- Live Player Combat Rating Snapshot (for Dynamic Hit/Exp/Def Caps) -

function IS:GetPlayerCapsStatus(build)
	local out = {
		hitRating = 0, hitCap = build.hitCap or 0, hitCapped = false,
		expRating = 0, expCap = build.expCap or 0, expCapped = false,
		defSkill  = 0, defCap = build.defCap or 0, defCapped = false,
	}
	if not GetCombatRating then return out end

	-- CR_HIT_MELEE=6, CR_HIT_RANGED=7, CR_HIT_SPELL=8, CR_EXPERTISE=24, CR_DEFENSE_SKILL=2
	if build.hitType == "MELEE" then
		out.hitRating = floor(GetCombatRating(6) or 0)
	elseif build.hitType == "RANGED" then
		out.hitRating = floor(GetCombatRating(7) or 0)
	elseif build.hitType == "SPELL" then
		out.hitRating = floor(GetCombatRating(8) or 0)
	end

	local cfg = self:GetConfig()
	local effectiveHitCap = cfg.pvpMode and (build.hitType == "SPELL" and 105 or 164) or (build.hitCap or 0)
	out.hitCap = effectiveHitCap
	if effectiveHitCap > 0 and out.hitRating >= effectiveHitCap then
		out.hitCapped = true
	end

	if build.expCap and build.expCap > 0 then
		out.expRating = floor(GetCombatRating(24) or 0)
		if out.expRating >= build.expCap then
			out.expCapped = true
		end
	end

	if build.defCap and build.defCap > 0 and UnitDefense then
		local baseDef, modDef = UnitDefense("player")
		out.defSkill = floor((baseDef or 0) + (modDef or 0))
		if out.defSkill >= build.defCap then
			out.defCapped = true
		end
	end
	return out
end

-- Item Parser & Tooltip Scanner (Cached per itemID) -----------------

local itemCache = {}
local scanTip   = nil
local inHook    = false

local function GetScanTip()
	if not scanTip then
		scanTip = CreateFrame("GameTooltip", "ItemSenseV2ScanTip", nil, "GameTooltipTemplate")
		scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
	end
	return scanTip
end

-- Parse full item link fields so random-enchant items ("of the Tiger" vs "of the Bear" vs "of the Monkey")
-- and WotLK negative RandomSuffix items (which encode scaling in uniqueId) are cached & parsed separately!
local function ParseItemLinkFields(link)
	if not link or type(link) ~= "string" then return nil end
	local id, ench, g1, g2, g3, g4, suffix, uniq, lvl = link:match("item:(%d+):([^:]*):([^:]*):([^:]*):([^:]*):([^:]*):([^:]*):([^:]*):?([^:%|]*)")
	if not id then
		id = link:match("item:(%d+)")
		if not id then return nil end
		return id, "0", "0", ""
	end
	suffix = (suffix and suffix ~= "") and suffix or "0"
	uniq   = (uniq and uniq ~= "") and uniq or "0"
	lvl    = (lvl and lvl ~= "") and lvl or ""
	return id, suffix, uniq, lvl
end

local function ExtractItemKey(link, rarity)
	local id, suffix, uniq = ParseItemLinkFields(link)
	if not id then return nil end
	if rarity == 7 then
		return id .. ":HL:" .. tostring(UnitLevel("player") or 80)
	end
	if suffix ~= "0" then
		return id .. ":" .. suffix .. ":" .. uniq
	end
	return id .. ":0"
end

-- Build a clean hyperlink with enchants & gems stripped, preserving exact random suffix & scaling!
local function BuildCleanStatLink(link)
	local id, suffix, uniq, lvl = ParseItemLinkFields(link)
	if not id then return link end
	if lvl ~= "" then
		return format("item:%s:0:0:0:0:0:%s:%s:%s", id, suffix, uniq, lvl)
	end
	return format("item:%s:0:0:0:0:0:%s:%s", id, suffix, uniq)
end

local function ParseTooltipLineStat(text, out)
	if not text or text == "" then return end
	local s = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", ""):gsub("%s+$", "")
	if s == "" then return end

	-- Direct "+N Stat" lines (base stats, random suffixes, heirlooms)
	local val, stat = s:match("^%+(%d[%d,]*)%s+(.+)$")
	if val and stat then
		local n = tonumber((val:gsub(",", ""))) or 0
		if n > 0 then
			local low = lower(stat)
			if low == "strength" then out.STRENGTH = (out.STRENGTH or 0) + n; return end
			if low == "agility" then out.AGILITY = (out.AGILITY or 0) + n; return end
			if low == "stamina" then out.STAMINA = (out.STAMINA or 0) + n; return end
			if low == "intellect" then out.INTELLECT = (out.INTELLECT or 0) + n; return end
			if low == "spirit" then out.SPIRIT = (out.SPIRIT or 0) + n; return end
			if low == "attack power" then out.ATTACK_POWER = (out.ATTACK_POWER or 0) + n; return end
			if low == "spell power" then out.SPELL_POWER = (out.SPELL_POWER or 0) + n; return end
			if low == "critical strike rating" then out.CRIT = (out.CRIT or 0) + n; return end
			if low == "haste rating" then out.HASTE = (out.HASTE or 0) + n; return end
			if low == "hit rating" then out.HIT = (out.HIT or 0) + n; return end
			if low == "expertise rating" then out.EXPERTISE = (out.EXPERTISE or 0) + n; return end
			if low == "armor penetration rating" then out.ARP = (out.ARP or 0) + n; return end
			if low == "defense rating" then out.DEFENSE = (out.DEFENSE or 0) + n; return end
			if low == "dodge rating" then out.DODGE = (out.DODGE or 0) + n; return end
			if low == "parry rating" then out.PARRY = (out.PARRY or 0) + n; return end
			if low == "shield block rating" or low == "block rating" then out.BLOCK_RATING = (out.BLOCK_RATING or 0) + n; return end
			if low == "block value" then out.BLOCK_VALUE = (out.BLOCK_VALUE or 0) + n; return end
			if low == "resilience rating" then out.RESILIENCE = (out.RESILIENCE or 0) + n; return end
		end
	end

	-- WotLK 3.3.5a "Equip:" rating / power lines (including random suffixes)
	local low = lower(s)
	if low:find("^equip:") then
		local n
		n = low:match("attack power by (%d+)")
		if n then out.ATTACK_POWER = (out.ATTACK_POWER or 0) + tonumber(n); return end
		n = low:match("spell power by (%d+)")
		if n then out.SPELL_POWER = (out.SPELL_POWER or 0) + tonumber(n); return end
		n = low:match("critical strike rating by (%d+)")
		if n then out.CRIT = (out.CRIT or 0) + tonumber(n); return end
		n = low:match("haste rating by (%d+)")
		if n then out.HASTE = (out.HASTE or 0) + tonumber(n); return end
		n = low:match("hit rating by (%d+)")
		if n then out.HIT = (out.HIT or 0) + tonumber(n); return end
		n = low:match("expertise rating by (%d+)")
		if n then out.EXPERTISE = (out.EXPERTISE or 0) + tonumber(n); return end
		n = low:match("armor penetration rating by (%d+)")
		if n then out.ARP = (out.ARP or 0) + tonumber(n); return end
		n = low:match("defense rating by (%d+)")
		if n then out.DEFENSE = (out.DEFENSE or 0) + tonumber(n); return end
		n = low:match("dodge rating by (%d+)")
		if n then out.DODGE = (out.DODGE or 0) + tonumber(n); return end
		n = low:match("parry rating by (%d+)")
		if n then out.PARRY = (out.PARRY or 0) + tonumber(n); return end
		n = low:match("block rating by (%d+)")
		if n then out.BLOCK_RATING = (out.BLOCK_RATING or 0) + tonumber(n); return end
		n = low:match("block value of your shield by (%d+)")
		if n then out.BLOCK_VALUE = (out.BLOCK_VALUE or 0) + tonumber(n); return end
		n = low:match("resilience rating by (%d+)")
		if n then out.RESILIENCE = (out.RESILIENCE or 0) + tonumber(n); return end
		n = low:match("restores (%d+) mana per 5 sec")
		if n then out.MP5 = (out.MP5 or 0) + tonumber(n); return end
	end
end

local function ScanTooltipExtras(tip, collectStats)
	local armor, speed, dps = 0, nil, 0
	local procNote = nil
	local tipStats = collectStats and {} or nil
	if not tip then return armor, speed, dps, procNote, tipStats end
	local tName = tip:GetName()
	if not tName then return armor, speed, dps, procNote, tipStats end

	for i = 1, tip:NumLines() do
		local lFS = _G[tName .. "TextLeft" .. i]
		local rFS = _G[tName .. "TextRight" .. i]
		local lt = lFS and lFS:GetText()
		local rt = rFS and rFS:GetText()

		if lt and type(lt) == "string" then
			-- Stop before Blizzard stat-diff comparisons, set bonuses, socket bonuses, or our own block
			if lt:find("^If you replace") or lt:find("ItemSense") or lt:find("^%(%d+%) Set:") then
				break
			end
			if armor == 0 then
				local a = lt:match("^(%d[%d,]*)%s+Armor$")
				if a then armor = tonumber((a:gsub(",", ""))) or 0 end
			end
			if dps == 0 then
				local d = lt:match("%((%d+%.?%d*)%s+damage per second%)")
				if d then dps = tonumber(d) or 0 end
			end
			if not speed then
				local sp = lt:match("Speed%s+(%d+%.?%d*)")
				if sp then speed = tonumber(sp) end
			end
			if not procNote and (lt:find("^Use:") or lt:find("^Equip:.*chance") or lt:find("^Equip:.*Your ")) then
				procNote = true
			end
			if tipStats and not lt:find("^Socket Bonus:") then
				ParseTooltipLineStat(lt, tipStats)
			end
		end
		if rt and type(rt) == "string" and not speed then
			local sp = rt:match("Speed%s+(%d+%.?%d*)")
			if sp then speed = tonumber(sp) end
		end
	end
	return armor, speed, dps, procNote, tipStats
end

local function ClassifyWeaponKind(equipSlot, itemSubType, speed)
	if equipSlot == "INVTYPE_2HWEAPON" then return "2H" end
	if equipSlot == "INVTYPE_HOLDABLE" then return "OFFHAND" end
	if equipSlot == "INVTYPE_RANGED" or equipSlot == "INVTYPE_RANGEDRIGHT" or equipSlot == "INVTYPE_THROWN" then
		if itemSubType == "Wands" then return "WAND" end
		return "RANGED"
	end
	if equipSlot == "INVTYPE_WEAPON" or equipSlot == "INVTYPE_WEAPONMAINHAND" or equipSlot == "INVTYPE_WEAPONOFFHAND" then
		if speed and speed < 2.40 then return "1H_FAST" end
		return "1H_SLOW"
	end
	return nil
end

function IS:ParseItem(link, liveTooltip)
	local name, itemLink, rarity, iLevel, minLevel, itemType, itemSubType, _, equipSlot = GetItemInfo(link)
	if not name or not itemLink then return nil end
	local statLink = (type(link) == "string" and link:find("item:")) and link or itemLink
	local itemKey = ExtractItemKey(statLink, rarity) or ExtractItemKey(itemLink, rarity)
	if not itemKey then return nil end
	if itemCache[itemKey] then return itemCache[itemKey] end

	local _, suffix = ParseItemLinkFields(statLink)
	local isRandomOrHeirloom = (suffix and suffix ~= "0") or (rarity == 7)

	-- In WotLK 3.3.5a, GetItemStats() ignores random-enchant suffixes ("of the Tiger/Bear/Bandit")
	-- and returns Lv1 stats for Heirlooms — so we scan a clean (no-enchant/gem) tooltip for those!
	local raw = GetItemStats(statLink) or {}
	local stats = {}
	local rawSum = 0
	for k, gKey in pairs(STAT_KEYS) do
		local v = tonumber(raw[gKey]) or 0
		stats[k] = v
		rawSum = rawSum + v
	end
	local sockets = 0
	for i = 1, #SOCKET_KEYS do
		sockets = sockets + (tonumber(raw[SOCKET_KEYS[i]]) or 0)
	end

	local needTipStats = isRandomOrHeirloom or (rawSum == 0)
	local armor, speed, dps, hasProc, tipStats = 0, nil, 0, false, nil

	if needTipStats then
		-- Scan clean hyperlink (zero enchant/gem contamination, exact random-suffix & heirloom stats!)
		local cleanLink = BuildCleanStatLink(statLink)
		local tip = GetScanTip()
		tip:ClearLines()
		tip:SetHyperlink(cleanLink)
		armor, speed, dps, hasProc, tipStats = ScanTooltipExtras(tip, true)
		-- Fallback to liveTooltip if hidden scanTip didn't populate lines
		if liveTooltip and (not tipStats or next(tipStats) == nil) then
			local a2, sp2, d2, pr2, ts2 = ScanTooltipExtras(liveTooltip, true)
			if armor == 0 then armor = a2 end
			if not speed then speed = sp2 end
			if dps == 0 then dps = d2 end
			if not hasProc then hasProc = pr2 end
			if ts2 and next(ts2) ~= nil then tipStats = ts2 end
		end
		if tipStats and next(tipStats) ~= nil then
			for k in pairs(STAT_KEYS) do
				stats[k] = tipStats[k] or 0
			end
		end
	else
		if liveTooltip then
			armor, speed, dps, hasProc = ScanTooltipExtras(liveTooltip, false)
		end
		if not liveTooltip or (ARMOR_SLOTS[equipSlot] and armor == 0) or (WEAPON_SLOTS[equipSlot] and dps == 0) then
			local tip = GetScanTip()
			tip:ClearLines()
			tip:SetHyperlink(statLink)
			local a2, sp2, d2, pr2 = ScanTooltipExtras(tip, false)
			if armor == 0 then armor = a2 end
			if not speed then speed = sp2 end
			if dps == 0 then dps = d2 end
			if not hasProc then hasProc = pr2 end
		end
	end

	local parsed = {
		itemKey     = itemKey,
		name        = name,
		link        = statLink,
		rarity      = rarity or 1,
		iLevel      = iLevel or 0,
		minLevel    = minLevel or 0,
		itemType    = itemType,
		itemSubType = itemSubType,
		equipSlot   = equipSlot,
		weaponKind  = ClassifyWeaponKind(equipSlot, itemSubType, speed),
		stats       = stats,
		sockets     = sockets,
		armor       = armor,
		speed       = speed,
		dps         = dps,
		hasProc     = hasProc,
	}
	itemCache[itemKey] = parsed
	return parsed
end

function IS:ClearCache()
	for k in pairs(itemCache) do
		itemCache[k] = nil
	end
end

-- Core Per-Build Mathematical Evaluator -----------------------------

function IS:ScoreForBuild(parsed, build, opts)
	opts = opts or {}
	local isPvP          = opts.pvpMode and true or false
	local useRealTalents = opts.useRealTalents ~= false
	local caps           = opts.caps

	-- 1) Armor Type Check (respects each build's WotLK proficiency rules)
	if ARMOR_SLOTS[parsed.equipSlot] and parsed.itemSubType and parsed.itemSubType ~= "Miscellaneous" then
		if not build.armors[parsed.itemSubType] then
			return { build = build, ep = 0, purity = 0, rank = 0, status = "WRONG_ARMOR", reason = "Wrong armor (" .. parsed.itemSubType .. ")" }
		end
	end

	-- 2) Weapon Kind Check (leveling-safe: Lv20 Fury Warrior without Titan's Grip can't DW 2H!)
	if parsed.weaponKind then
		local allowed = build.weapons and build.weapons[parsed.weaponKind]
		if not allowed then
			return { build = build, ep = 0, purity = 0, rank = 0, status = "WRONG_WEAPON", reason = "Wrong weapon (" .. parsed.weaponKind .. ")" }
		end
		if parsed.equipSlot == "INVTYPE_WEAPONOFFHAND" and parsed.weaponKind == "1H_SLOW" and not build.weapons["1H_SLOW"] then
			return { build = build, ep = 0, purity = 0, rank = 0, status = "WRONG_WEAPON", reason = "Wrong offhand" }
		end
	end

	-- 3) Live Talent Conversions (Bladed Armor, Armored to the Teeth, Careful Aim, Fel Armor, etc.)
	local conv = self:ComputeTalentConversions(build, parsed.stats, parsed.armor, useRealTalents)

	-- 4) Core Stat Requirement Gate (prevents 0-SP Cloth being labeled Caster, 0-Def Plate labeled Tank, etc.)
	local hasCore = false
	for i = 1, #build.req do
		local k = build.req[i]
		if k == "ARMOR" and parsed.armor > 0 then
			hasCore = true; break
		elseif (parsed.stats[k] or 0) > 0 then
			hasCore = true; break
		elseif (conv[k] or 0) > 0 then
			hasCore = true; break
		end
	end
	if not hasCore and not parsed.hasProc and parsed.dps <= 0 then
		return { build = build, ep = 0, purity = 0, rank = 0, status = "NO_CORE", reason = "No stats for " .. build.name }
	end

	-- 5) Weighted EP Sum + Stat Budget Purity (usefulBudget / totalBudget)
	local ep = 0
	local totalBudget = 0
	local usefulBudget = 0
	local forbidBudget = 0
	local wastedList = {}

	local forbidSet = {}
	for i = 1, #build.forbid do forbidSet[build.forbid[i]] = true end

	for statKey, cost in pairs(IS.BUDGET_COST) do
		local v = parsed.stats[statKey] or 0
		if v > 0 then
			totalBudget = totalBudget + (v * cost)
			local w = build.w[statKey] or 0

			-- PvP Mode: value Resilience heavily and relax Hit cap
			if statKey == "RESILIENCE" and isPvP then
				w = 3.0
			end
			-- Dynamic Cap Scaling (Hit / Expertise / Defense)
			if caps then
				if statKey == "HIT" and caps.hitCapped then w = w * 0.12 end
				if statKey == "EXPERTISE" and caps.expCapped then w = w * 0.12 end
				if statKey == "DEFENSE" and caps.defCapped then w = w * 0.55 end
			end

			if w > 0 then
				ep = ep + (v * w)
			end
			if w >= 0.95 then
				usefulBudget = usefulBudget + (v * cost)
			else
				usefulBudget = usefulBudget + (v * cost * (w * 0.35))
				if forbidSet[statKey] then
					forbidBudget = forbidBudget + (v * cost)
				end
				if (v * cost) >= 15 then
					tinsert(wastedList, STAT_LABELS[statKey] or statKey)
				end
			end
		end
	end

	-- Stamina & Base Armor (always counted in EP for Tanks/PvP; minor for DPS)
	local stam = parsed.stats.STAMINA or 0
	if stam > 0 then
		local sw = build.w.STAMINA or 0
		if isPvP then sw = max(sw, 0.9) end
		ep = ep + (stam * sw)
	end
	if parsed.armor > 0 and (build.w.ARMOR or 0) > 0 then
		ep = ep + (parsed.armor * build.w.ARMOR)
	end

	-- Apply Live Talent Conversion bonuses into EP!
	if conv.ATTACK_POWER > 0 then
		ep = ep + conv.ATTACK_POWER * (build.w.ATTACK_POWER or 1.0)
	end
	if conv.SPELL_POWER > 0 then
		ep = ep + conv.SPELL_POWER * (build.w.SPELL_POWER or 2.0)
	end
	if conv.CRIT > 0 then
		ep = ep + conv.CRIT * (build.w.CRIT or 1.5)
	end

	-- Sockets
	if parsed.sockets > 0 then
		ep = ep + parsed.sockets * (build.socketVal or 50)
	end

	-- Weapon DPS + Speed Bonus (Melee / Hunter)
	if parsed.dps > 0 then
		if parsed.weaponKind == "RANGED" and build.rangedDpsW then
			ep = ep + parsed.dps * build.rangedDpsW
		elseif parsed.weaponKind ~= "RANGED" and parsed.weaponKind ~= "WAND" and (build.dpsW or 0) > 0 then
			ep = ep + parsed.dps * build.dpsW
			if build.speedBonus and parsed.speed and parsed.speed > 1.8 then
				ep = ep + (parsed.speed - 1.8) * build.speedBonus
			end
		end
	end

	-- Budget Purity %
	local purity = 100
	if totalBudget > 0 then
		purity = min(100, max(0, floor((usefulBudget / totalBudget) * 100 + 0.5)))
	elseif parsed.hasProc then
		purity = 85 -- Proc-only trinket / item
	end

	-- Forbidden-stat dealbreaker (> 32% of item budget is off-role junk for this spec)
	if totalBudget > 0 and (forbidBudget / totalBudget) > 0.32 then
		return {
			build = build, ep = floor(ep + 0.5), purity = purity, rank = 0,
			status = "FORBIDDEN", reason = "Wrong-role stats: " .. tconcat(wastedList, ", "),
			wasted = wastedList, conv = conv,
		}
	end

	local status = purity >= 75 and "PERFECT" or (purity >= 50 and "MIXED" or "WEAK")
	return {
		build = build,
		ep = floor(ep + 0.5),
		purity = purity,
		rank = floor(ep * (purity / 100) + 0.5),
		status = status,
		wasted = wastedList,
		conv = conv,
		reason = status == "PERFECT" and ("Clean fit for " .. build.name) or ("Mixed (" .. (100 - purity) .. "% wasted)"),
	}
end

-- Equipped Item Comparison ------------------------------------------

local function IsItemEquipped(itemKey, equipSlot, rarity)
	local slots = SLOT_MAP[equipSlot]
	if not slots then return false end
	for i = 1, #slots do
		local link = GetInventoryItemLink("player", slots[i])
		if link and ExtractItemKey(link, rarity) == itemKey then return true end
	end
	return false
end

local function ResolveEquippedForSlot(parsed, build, opts)
	local equipSlot = parsed.equipSlot
	local slots = SLOT_MAP[equipSlot]
	if not slots then return nil end

	local hasTG = IS:HasTitansGrip(build, opts.useRealTalents)

	-- 2H Weapon: if Titan's Grip is learned, compare against weaker of MH/OH; otherwise compare against MH (+OH if DW!)
	if equipSlot == "INVTYPE_2HWEAPON" then
		local mhLink = GetInventoryItemLink("player", INVSLOT_MAINHAND)
		local ohLink = GetInventoryItemLink("player", INVSLOT_OFFHAND)
		if hasTG then
			if not mhLink or not ohLink then return nil end
			local mh = IS:ParseItem(mhLink)
			local oh = IS:ParseItem(ohLink)
			if not mh or not oh then return mh or oh end
			local sMH = IS:ScoreForBuild(mh, build, opts).ep
			local sOH = IS:ScoreForBuild(oh, build, opts).ep
			return (sMH <= sOH) and mh or oh
		else
			if mhLink and ohLink then
				local mh = IS:ParseItem(mhLink)
				local oh = IS:ParseItem(ohLink)
				if mh and oh then
					local combined = {
						itemID = -1, equipSlot = equipSlot, itemSubType = mh.itemSubType,
						weaponKind = mh.weaponKind, sockets = mh.sockets + oh.sockets,
						armor = mh.armor + oh.armor, dps = mh.dps, speed = mh.speed,
						stats = {},
					}
					for k in pairs(STAT_KEYS) do
						combined.stats[k] = (mh.stats[k] or 0) + (oh.stats[k] or 0)
					end
					return combined
				end
			end
			return mhLink and IS:ParseItem(mhLink) or nil
		end
	end

	-- Single slot
	if #slots == 1 then
		local link = GetInventoryItemLink("player", slots[1])
		return link and IS:ParseItem(link) or nil
	end

	-- Dual slot (Rings / Trinkets / 1H): pick weakest equipped (empty slot = immediate upgrade)
	local weakest, weakScore = nil, nil
	for i = 1, #slots do
		local link = GetInventoryItemLink("player", slots[i])
		if not link then return nil end
		local p = IS:ParseItem(link)
		if p then
			local sc = IS:ScoreForBuild(p, build, opts).ep
			if not weakScore or sc < weakScore then
				weakScore = sc
				weakest = p
			end
		end
	end
	return weakest
end

-- Find Top 2 Matching Builds Across ALL 31 WotLK Builds -------------

local function FindBestBuildsAcrossGame(parsed, isPvP)
	local best1, best2 = nil, nil
	local opts = { pvpMode = isPvP, useRealTalents = false, caps = nil }
	for i = 1, #IS.BUILDS do
		local res = IS:ScoreForBuild(parsed, IS.BUILDS[i], opts)
		if res.rank > 0 and res.purity >= 60 then
			if not best1 or res.rank > best1.rank then
				best2 = best1
				best1 = res
			elseif not best2 or res.rank > best2.rank then
				best2 = res
			end
		end
	end
	return best1, best2
end

-- Tooltip Injection -------------------------------------------------

local function BuildDeltaSummary(hovered, equipped)
	if not equipped then return nil end
	local parts = {}
	if (hovered.dps or 0) > 0 and (equipped.dps or 0) > 0 then
		local dd = hovered.dps - equipped.dps
		if abs(dd) >= 0.2 then
			local col = dd > 0 and "|cff4ade80+" or "|cfff87171"
			parts[#parts + 1] = format("%s%.1f DPS|r", col, dd)
		end
	end
	for i = 1, #DELTA_ORDER do
		if #parts >= 4 then break end
		local k = DELTA_ORDER[i]
		local hv = (k == "ARMOR") and (hovered.armor or 0) or (hovered.stats[k] or 0)
		local ev = (k == "ARMOR") and (equipped.armor or 0) or (equipped.stats[k] or 0)
		local d = hv - ev
		if d ~= 0 then
			local col = d > 0 and "|cff4ade80+" or "|cfff87171"
			parts[#parts + 1] = format("%s%d %s|r", col, d, STAT_LABELS[k] or k)
		end
	end
	if #parts == 0 then return nil end
	return tconcat(parts, ", ")
end

local function OnTooltipItem(tooltip)
	if not tooltip or inHook then return end
	inHook = true

	pcall(function()
		local _, link = tooltip:GetItem()
		if not link then return end
		local parsed = IS:ParseItem(link, tooltip)
		if not parsed or not parsed.equipSlot or not SLOT_MAP[parsed.equipSlot] then return end

		local cfg = IS:GetConfig()
		local build = IS:GetActiveBuild()
		if not build then return end

		local caps = cfg.dynamicCaps and IS:GetPlayerCapsStatus(build) or nil
		local opts = { pvpMode = cfg.pvpMode, useRealTalents = cfg.useRealTalents, caps = caps }
		local mine = IS:ScoreForBuild(parsed, build, opts)
		local equipped = IsItemEquipped(parsed.itemKey, parsed.equipSlot, parsed.rarity)
		local clsCol = IS.CLASS_COLORS[build.class] or "|cffffffff"
		local modeTag = cfg.pvpMode and " |cfffacc15[PvP]|r" or ""

		tooltip:AddLine(" ")
		tooltip:AddDoubleLine(
			format("|cff38bdf8ItemSense|r  %s%s|r%s", clsCol, build.name, modeTag),
			mine.ep > 0 and format("|cfffafafa%d EP|r", mine.ep) or "|cff71717a0 EP|r"
		)

		-- Verdict line (Equipped vs Upgrade/Downgrade vs Wrong Type)
		if equipped then
			local purStr = cfg.showPurity and format("  |cff9ca3af(%d%% pure)|r", mine.purity) or ""
			tooltip:AddLine("  |cff38bdf8EQUIPPED|r" .. purStr)
		elseif mine.status == "WRONG_ARMOR" or mine.status == "WRONG_WEAPON" or mine.status == "FORBIDDEN" or mine.status == "NO_CORE" then
			tooltip:AddLine("  |cfff87171DO NOT USE|r  |cff9ca3af— " .. (mine.reason or "Not for your build") .. "|r")
		else
			local eqItem = ResolveEquippedForSlot(parsed, build, opts)
			local purCol = mine.purity >= 75 and "|cff4ade80" or (mine.purity >= 50 and "|cfffacc15" or "|cfff87171")
			local purStr = cfg.showPurity and format("  %s(%d%% pure)|r", purCol, mine.purity) or ""

			if not eqItem then
				tooltip:AddLine("  |cff4ade80UPGRADE|r |cff9ca3af(Empty slot)|r" .. purStr)
			else
				local eqRes = IS:ScoreForBuild(eqItem, build, opts)
				local diff = mine.ep - eqRes.ep
				local pct = eqRes.ep > 0 and floor((diff / eqRes.ep) * 100 + 0.5) or 100
				if diff > 8 then
					tooltip:AddLine(format("  |cff4ade80UPGRADE  +%d%% (+%d EP)|r%s", pct, diff, purStr))
				elseif diff < -8 then
					tooltip:AddLine(format("  |cfff87171DOWNGRADE  %d%% (%d EP)|r%s", pct, diff, purStr))
				else
					tooltip:AddLine(format("  |cfffacc15SIDEGRADE  (%+d EP)|r%s", diff, purStr))
				end
				if cfg.showDeltas then
					local dStr = BuildDeltaSummary(parsed, eqItem)
					if dStr then
						tooltip:AddLine("  |cff71717avs Eq:|r " .. dStr)
					end
				end
			end

			if cfg.showPurity and mine.purity < 70 and mine.wasted and #mine.wasted > 0 then
				tooltip:AddLine("  |cfffacc15Wasted:|r |cff9ca3af" .. tconcat(mine.wasted, ", ") .. "|r")
			end
			if cfg.showConversions and mine.conv and #mine.conv.notes > 0 then
				tooltip:AddLine("  |cff60a5faTalents:|r " .. tconcat(mine.conv.notes, ", "))
			end
			if parsed.hasProc and parsed.equipSlot == "INVTYPE_TRINKET" then
				tooltip:AddLine("  |cff9ca3afNote: Includes Proc/Use effect (check uptime)|r")
			end
		end

		-- Best Specs Across All Classes (super useful for raid loot & AH!)
		if cfg.showBestSpecs then
			local b1, b2 = FindBestBuildsAcrossGame(parsed, cfg.pvpMode)
			if b1 then
				local c1 = IS.CLASS_COLORS[b1.build.class] or "|cffffffff"
				local txt = format("%s%s|r (%d%%)", c1, b1.build.name, b1.purity)
				if b2 then
					local c2 = IS.CLASS_COLORS[b2.build.class] or "|cffffffff"
					txt = txt .. format(", %s%s|r (%d%%)", c2, b2.build.name, b2.purity)
				end
				tooltip:AddLine("  |cff71717aBest For:|r " .. txt)
			end
		end

		tooltip:Show()
	end)

	inHook = false
end

GameTooltip:HookScript("OnTooltipSetItem", OnTooltipItem)
ItemRefTooltip:HookScript("OnTooltipSetItem", OnTooltipItem)
if ShoppingTooltip1 then ShoppingTooltip1:HookScript("OnTooltipSetItem", OnTooltipItem) end
if ShoppingTooltip2 then ShoppingTooltip2:HookScript("OnTooltipSetItem", OnTooltipItem) end

-- Event Driver & Slash Commands -------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_TALENT_UPDATE")
ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
ev:RegisterEvent("PLAYER_LEVEL_UP")

ev:SetScript("OnEvent", function(_, event, arg1)
	if event == "ADDON_LOADED" and arg1 == "ItemSense" then
		IS:GetConfig()
	elseif event == "PLAYER_ENTERING_WORLD" then
		IS:ScanPlayerTalents()
		if IS.InitUI then IS:InitUI() end
	elseif event == "PLAYER_TALENT_UPDATE" or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_LEVEL_UP" then
		if event == "PLAYER_LEVEL_UP" then IS:ClearCache() end
		IS:ScanPlayerTalents()
		if IS.RefreshUI then IS:RefreshUI() end
	end
end)

SLASH_ITEMSENSE1 = "/itemsense"
SLASH_ITEMSENSE2 = "/is"
SLASH_ITEMSENSE3 = "/isense"
SlashCmdList["ITEMSENSE"] = function(msg)
	msg = lower((msg or ""):gsub("^%s+", ""):gsub("%s+$", ""))
	if msg == "clear" or msg == "cache" then
		IS:ClearCache()
		DEFAULT_CHAT_FRAME:AddMessage("|cff38bdf8[ItemSense]|r Item cache cleared.")
	elseif msg == "welcome" or msg == "wizard" or msg == "start" then
		if IS.ShowWelcome then IS:ShowWelcome() end
	elseif msg == "pill" then
		local cfg = IS:GetConfig()
		cfg.showPill = not cfg.showPill
		if IS.RefreshUI then IS:RefreshUI() end
	else
		if IS.ToggleUI then IS:ToggleUI() end
	end
end
