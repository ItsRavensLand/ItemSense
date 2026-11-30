-- =====================================================================
-- ItemSense.lua  v1.1.0
-- Lightweight tooltip enhancement for Death Knight
-- (Blood Tank & Frost Melee DPS) on World of Warcraft: Wrath of the
-- Lich King (3.3.5a / Interface 30300).
--
-- v1.1: Now compares the hovered item against what the player is
-- actually wearing in the same slot. Computes stat deltas (Armor,
-- Stamina, Strength, AP, Defense, Dodge, Parry, Hit, Exp, Crit, ArP,
-- Haste) and emits a role-aware verdict:
--   DOWNGRADE  - severe net loss in survival or role stats
--   SIDEGRADE  - stat trade-off (gains some, loses some)
--   UPGRADE    - clear stat gain with no severe loss
--   CURRENTLY EQUIPPED - hovered item is the one you're wearing
-- Plus legacy verdicts for caster junk, wrong armor type, too-fast
-- 1H weapons, and items with no equipped comparison target.
-- =====================================================================

local addonName = "ItemSense"

-- =====================================================================
-- WotLK 3.3.5a Inventory Slot IDs
-- (These match the Blizzard INVSLOT_* constants; hardcoded so we don't
--  depend on globals that may be missing on private servers.)
-- =====================================================================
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

-- =====================================================================
-- EquipSlot -> inventory slot mapping.
-- Single-slot entries return one slot ID; dual-slot entries (rings,
-- trinkets, 1H weapons) return a list — we compare against the weakest
-- equipped slot so genuine upgrades surface.
-- =====================================================================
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
    INVTYPE_THROWN         = { INVSLOT_RANGED },
    INVTYPE_RELIC          = { INVSLOT_RANGED },
}

-- Armor slots subject to the DK plate check
local ARMOR_SLOTS = {
    INVTYPE_HEAD     = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_CHEST    = true,
    INVTYPE_ROBE     = true,
    INVTYPE_WRIST    = true,
    INVTYPE_HAND     = true,
    INVTYPE_WAIST    = true,
    INVTYPE_LEGS     = true,
    INVTYPE_FEET     = true,
}

-- 1H weapon slots subject to the Frost DW speed check
local ONE_HANDED_WEAPON_SLOTS = {
    INVTYPE_WEAPON         = true,
    INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND  = true,
}

-- =====================================================================
-- Stat keys returned by GetItemStats() in WotLK 3.3.5a.
-- The function returns a table whose keys are the global string IDs.
-- =====================================================================
local STAT_KEYS = {
    STAMINA       = "ITEM_MOD_STAMINA_SHORT",
    STRENGTH      = "ITEM_MOD_STRENGTH_SHORT",
    AGILITY       = "ITEM_MOD_AGILITY_SHORT",
    INTELLECT     = "ITEM_MOD_INTELLECT_SHORT",
    SPIRIT        = "ITEM_MOD_SPIRIT_SHORT",
    ATTACK_POWER  = "ITEM_MOD_ATTACK_POWER_SHORT",
    CRIT          = "ITEM_MOD_CRIT_RATING_SHORT",
    HASTE         = "ITEM_MOD_HASTE_RATING_SHORT",
    HIT           = "ITEM_MOD_HIT_RATING_SHORT",
    EXPERTISE     = "ITEM_MOD_EXPERTISE_RATING_SHORT",
    ARP           = "ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT",
    DEFENSE       = "ITEM_MOD_DEFENSE_SKILL_RATING_SHORT",
    DODGE         = "ITEM_MOD_DODGE_RATING_SHORT",
    PARRY         = "ITEM_MOD_PARRY_RATING_SHORT",
    SPELL_POWER   = "ITEM_MOD_SPELL_POWER_SHORT",
}

-- Ordered list of stats used for delta display and verdict scoring.
-- Order = display priority (top of the "vs Equipped" line first).
local DELTA_STATS = {
    { key = "ARMOR",        label = "Armor", color = "|cff9d9d9d" },
    { key = "STAMINA",      label = "Stam",  color = "|cff9d9d9d" },
    { key = "STRENGTH",     label = "Str",   color = "|cffffffff" },
    { key = "ATTACK_POWER", label = "AP",    color = "|cffffffff" },
    { key = "DEFENSE",      label = "Def",   color = "|cff00ff00" },
    { key = "DODGE",        label = "Dodge", color = "|cff00ff00" },
    { key = "PARRY",        label = "Parry", color = "|cff00ff00" },
    { key = "HIT",          label = "Hit",   color = "|cffffffff" },
    { key = "EXPERTISE",    label = "Exp",   color = "|cffffffff" },
    { key = "CRIT",         label = "Crit",  color = "|cffffffff" },
    { key = "ARP",          label = "ArP",   color = "|cffffffff" },
    { key = "HASTE",        label = "Haste", color = "|cffffff00" },
    { key = "AGILITY",      label = "Agi",   color = "|cffffff00" },
    { key = "INTELLECT",    label = "Int",   color = "|cffff2020" },
    { key = "SPIRIT",       label = "Spi",   color = "|cffff2020" },
    { key = "SPELL_POWER",  label = "SP",    color = "|cffff2020" },
}

-- =====================================================================
-- Cache and re-entrance guard.
--
-- itemCache[itemID] = { stats, armor, equipSlot, itemSubType, itemType,
--                       itemID, link }
--   Stores parsed item data that never changes (stats, base armor).
--   Persistent across hovers; cleared only via /itemsense slash command.
--
-- The verdict itself is NOT cached because it depends on the currently
-- equipped item, which can change at any time. Verdict computation is
-- pure arithmetic on cached data, so it's <0.1ms per hover — zero FPS
-- impact.
-- =====================================================================
local itemCache = {}     -- itemID -> parsed item table
local inHook    = false  -- recursion guard

-- =====================================================================
-- Hidden scan tooltip for armor extraction.
-- GetItemInfo does NOT return base armor in WotLK 3.3.5a; the only
-- reliable way to read it is to scan a tooltip's text lines for
-- "<number> Armor".
-- =====================================================================
local scanTip
local function getScanTip()
    if not scanTip then
        scanTip = CreateFrame("GameTooltip", "ItemSenseScanTip", nil, "GameTooltipTemplate")
        scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    return scanTip
end

-- =====================================================================
-- Helpers
-- =====================================================================

-- Pull the numeric item ID out of an item link ("item:12345:...").
local function extractItemID(link)
    if not link or type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)"))
end

-- Normalized stat table (all numeric, defaults to 0).
local function extractStats(link)
    local raw = GetItemStats(link) or {}
    local out = {}
    for key, globalKey in pairs(STAT_KEYS) do
        out[key] = tonumber(raw[globalKey]) or 0
    end
    return out
end

-- Scan a tooltip's left-text lines for base armor ("1234 Armor").
-- Matches only base armor (no + prefix, no slash). Returns 0 if none.
local function scanArmor(tooltip)
    if not tooltip then return 0 end
    local name = tooltip:GetName()
    if not name then return 0 end
    for i = 1, tooltip:NumLines() do
        local line = _G[name .. "TextLeft" .. i]
        if line then
            local text = line:GetText()
            if text and type(text) == "string" then
                local armor = text:match("^(%d[%d,]*)%s+Armor$")
                if armor then
                    armor = armor:gsub(",", "")
                    return tonumber(armor) or 0
                end
            end
        end
    end
    return 0
end

-- Scan a tooltip for caster text (Spell Power, Mana per 5 in Equip/Use lines).
-- GetItemStats does not parse "Use:" or complex effect strings in 3.3.5a.
local function scanCasterText(tooltip)
    if not tooltip then return false end
    local name = tooltip:GetName()
    if not name then return false end
    for i = 1, tooltip:NumLines() do
        local line = _G[name .. "TextLeft" .. i]
        if line then
            local text = line:GetText()
            if text and type(text) == "string" then
                local lower = text:lower()
                if lower:find("spell power") or lower:find("mana per 5") or lower:find("mana every 5") then
                    return true
                end
            end
        end
    end
    return false
end

-- Scan a tooltip for weapon speed ("Speed X.XX").
-- GetItemInfo does NOT return weapon delay in WotLK.
-- In WoW tooltips, Speed is on TextRight (opposite weapon type on TextLeft).
local function scanWeaponSpeed(tooltip)
    if not tooltip then return nil end
    local name = tooltip:GetName()
    if not name then return nil end
    for i = 1, tooltip:NumLines() do
        local rightLine = _G[name .. "TextRight" .. i]
        if rightLine then
            local text = rightLine:GetText()
            if text and type(text) == "string" then
                local speed = text:match("Speed%s+(%d+%.?%d*)")
                if speed then
                    return tonumber(speed)
                end
            end
        end
        local leftLine = _G[name .. "TextLeft" .. i]
        if leftLine then
            local text = leftLine:GetText()
            if text and type(text) == "string" then
                local speed = text:match("Speed%s+(%d+%.?%d*)")
                if speed then
                    return tonumber(speed)
                end
            end
        end
    end
    return nil
end

-- Get the cached parsed item (stats + armor + equipSlot).
-- `tooltip` is optional — if provided (the hovered tooltip), we scan it
-- for armor directly instead of creating a hidden tooltip. Falls back
-- to a hidden scan tooltip if not provided or armor scan fails.
local function getParsedItem(link, tooltip)
    -- GetItemInfo returns:
    --   name, link, rarity, iLevel, minLevel, type, subType, maxStack,
    --   equipSlot, texture, sellPrice
    local name, itemLink, rarity, iLevel, minLevel, itemType, itemSubType,
          maxStack, equipSlot, texture, sellPrice = GetItemInfo(link)
    if not name then return nil end  -- server hasn't sent data yet

    local itemID = extractItemID(itemLink)
    if not itemID then return nil end

    -- Cache hit?
    if itemCache[itemID] then
        return itemCache[itemID]
    end

    local stats = extractStats(itemLink)
    local armor = 0
    local isCasterText = false

    -- Prefer scanning the provided tooltip (already populated for the
    -- hovered item — zero extra cost).
    if tooltip then
        armor = scanArmor(tooltip)
        isCasterText = scanCasterText(tooltip)
    end
    -- Fallback / equipped-item path: scan a hidden tooltip.
    if armor == 0 or not tooltip then
        local tip = getScanTip()
        tip:ClearLines()
        tip:SetHyperlink(itemLink)
        if armor == 0 then
            armor = scanArmor(tip)
        end
        if not isCasterText then
            isCasterText = scanCasterText(tip)
        end
    end

    local parsed = {
        stats        = stats,
        armor        = armor,
        isCasterText = isCasterText,
        equipSlot    = equipSlot,
        itemSubType  = itemSubType,
        itemType     = itemType,
        itemID       = itemID,
        link         = itemLink,
    }
    itemCache[itemID] = parsed
    return parsed
end

-- =====================================================================
-- Equipped item resolution
-- =====================================================================

-- Returns the equipped item link for a given slot ID, or nil if empty.
local function getEquippedLink(slotID)
    local link = GetInventoryItemLink("player", slotID)
    if not link or link == "" then return nil end
    return link
end

-- Check if an item is equipped in ANY of the slots matching its equipSlot.
-- This ensures dual-slot items (rings, trinkets, 1H weapons) correctly detect
-- that they are currently equipped regardless of which slot weaknessScore picked.
local function isItemEquipped(itemID, equipSlot)
    local slotList = SLOT_MAP[equipSlot]
    if not slotList then return false end
    for _, slotID in ipairs(slotList) do
        local link = getEquippedLink(slotID)
        if link and extractItemID(link) == itemID then
            return true
        end
    end
    return false
end

-- "Weakness score" for an equipped item — lower means weaker.
-- Used to pick which dual-slot (ring/trinket/1H) equipped item to
-- compare against, so genuine upgrades surface.
-- Weighted by DK role relevance: Str and Stam weighted highest.
local function weaknessScore(parsed)
    if not parsed then return -1 end  -- empty slot is weakest
    local s = parsed.stats
    return (s.STRENGTH or 0) * 2
         + (s.ATTACK_POWER or 0)
         + (s.STAMINA or 0) * 1.5
         + (s.DEFENSE or 0)
         + (s.DODGE or 0)
         + (s.PARRY or 0)
         + (s.HIT or 0)
         + (s.EXPERTISE or 0)
         + (s.CRIT or 0)
         + (s.ARP or 0)
         + parsed.armor / 50  -- armor contributes but is low-priority
end

-- For the hovered item's equipSlot, resolve which equipped item to
-- compare against.
--
-- Cases handled:
--   * Rings / Trinkets: weakest equipped slot (or empty).
--   * 1H weapon (INVTYPE_WEAPON / INVTYPE_WEAPONMAINHAND) while player
--     has a 2H equipped: compare against the 2H (equipping the 1H
--     replaces the 2H, OH stays empty).
--   * 1H weapon while player is DW: compare against the weaker 1H.
--   * 2H weapon while player is DW: compare against the COMBINED stats
--     of both 1H weapons (equipping the 2H auto-unequips the OH).
--   * 2H weapon while player has 2H or empty MH: compare against MH.
--   * Everything else: the single mapped slot.
-- Returns: equippedParsed (or nil if slot is empty / no comparison)
local function resolveEquipped(equipSlot)
    local slotList = SLOT_MAP[equipSlot]
    if not slotList then return nil end

    -- -- 2H weapon hovered: check if player is dual-wielding -------------
    if equipSlot == "INVTYPE_2HWEAPON" then
        local mhLink = getEquippedLink(INVSLOT_MAINHAND)
        local ohLink = getEquippedLink(INVSLOT_OFFHAND)
        if mhLink and ohLink then
            local mh = getParsedItem(mhLink, nil)
            local oh = getParsedItem(ohLink, nil)
            if mh and oh then
                -- Synthetic "combined" parsed item: sum of both weapons.
                -- itemID = -1 sentinel so CURRENTLY EQUIPPED check fails
                -- (a 2H can't be "currently equipped" if you're DW).
                local combined = {
                    stats = {},
                    armor = mh.armor + oh.armor,
                    equipSlot   = equipSlot,
                    itemSubType = mh.itemSubType,
                    itemType    = mh.itemType,
                    itemID      = -1,
                    link        = nil,
                }
                for _, entry in ipairs(DELTA_STATS) do
                    local key = entry.key
                    if key ~= "ARMOR" then
                        combined.stats[key] = (mh.stats[key] or 0)
                                             + (oh.stats[key] or 0)
                    end
                end
                return combined
            end
        end
        -- Not DW: fall through to single MH comparison below.
        local link = getEquippedLink(INVSLOT_MAINHAND)
        if not link then return nil end
        return getParsedItem(link, nil)
    end

    -- -- 1H weapon hovered: check if player has a 2H equipped ------------
    if equipSlot == "INVTYPE_WEAPON" or equipSlot == "INVTYPE_WEAPONMAINHAND" then
        local mhLink = getEquippedLink(INVSLOT_MAINHAND)
        if mhLink then
            local mh = getParsedItem(mhLink, nil)
            if mh and mh.equipSlot == "INVTYPE_2HWEAPON" then
                -- Player has a 2H; equipping this 1H replaces the 2H.
                -- Compare against the 2H, not against an empty OH.
                return mh
            end
        end
        -- Otherwise fall through to dual-slot weakest-pick logic.
    end

    -- -- Single-slot equipSlot ------------------------------------------
    if #slotList == 1 then
        local link = getEquippedLink(slotList[1])
        if not link then return nil end
        return getParsedItem(link, nil)
    end

    -- -- Dual-slot (rings, trinkets, 1H vs DW): pick weakest -------------
    -- Empty slot wins (any item beats nothing) -> return nil.
    local weakestParsed = nil
    local weakestScore  = nil

    for _, slotID in ipairs(slotList) do
        local link = getEquippedLink(slotID)
        if not link then
            return nil  -- empty slot — upgrade over nothing
        end
        local parsed = getParsedItem(link, nil)
        if parsed then
            local score = weaknessScore(parsed)
            if weakestScore == nil or score < weakestScore then
                weakestScore  = score
                weakestParsed = parsed
            end
        end
    end

    return weakestParsed
end

-- =====================================================================
-- Delta calculation
-- =====================================================================

-- Computes hovered - equipped for every tracked stat plus armor.
-- If equipped is nil (empty slot), all deltas are just the hovered
-- item's stats (treated as gains).
local function computeDeltas(hovered, equipped)
    local d = {}
    local eStats = equipped and equipped.stats or {}
    local eArmor = equipped and equipped.armor or 0

    for _, entry in ipairs(DELTA_STATS) do
        local key = entry.key
        if key ~= "ARMOR" then
            local h = hovered.stats[key] or 0
            local e = eStats[key]   or 0
            d[key] = h - e
        end
    end
    d.ARMOR = hovered.armor - eArmor

    return d
end

-- =====================================================================
-- Verdict builder (role-aware, comparison-aware)
-- =====================================================================

local function buildVerdict(parsed, equipped, deltas, weaponSpeed)
    local s         = parsed.stats
    local equipSlot = parsed.equipSlot

    -- 1) Currently equipped (checked across all valid slots)
    if isItemEquipped(parsed.itemID, equipSlot) then
        return "|cff00ccffVerdict: CURRENTLY EQUIPPED|r"
    end

    -- 2) Caster / healer stats -> hard junk (highest priority)
    if s.INTELLECT > 0 or s.SPIRIT > 0 or s.SPELL_POWER > 0 or parsed.isCasterText then
        return "|cffff2020Verdict: JUNK (Caster / Healer stats)|r"
    end

    -- 3) Non-plate armor -> wrong armor for DK
    if ARMOR_SLOTS[equipSlot] and parsed.itemSubType
       and parsed.itemSubType ~= "Plate" then
        return "|cffff4444Warning: WRONG ARMOR (DKs must wear Plate only)|r"
    end

    -- 4) 1H weapon too fast for Frost DW Obliterate
    if ONE_HANDED_WEAPON_SLOTS[equipSlot] and weaponSpeed
       and weaponSpeed < 2.50 then
        return "|cffffaa00Warning: TOO FAST (Frost DW needs 2.60 speed for Obliterate)|r"
    end

    -- 5) Comparison-based verdict (requires an equipped item in the
    --    same slot). If the slot is empty, fall through to role verdict.
    if equipped and deltas then
        -- Loss / gain extraction
        local function loss(v) return v < 0 and -v or 0 end
        local function gain(v) return v > 0 and  v or 0 end

        local armorLoss = loss(deltas.ARMOR)
        local stamLoss  = loss(deltas.STAMINA)
        local strLoss   = loss(deltas.STRENGTH)
        local apLoss    = loss(deltas.ATTACK_POWER)
        local defLoss   = loss(deltas.DEFENSE)
        local dodgeLoss = loss(deltas.DODGE)
        local parryLoss = loss(deltas.PARRY)
        local hitLoss   = loss(deltas.HIT)
        local expLoss   = loss(deltas.EXPERTISE)
        local critLoss  = loss(deltas.CRIT)
        local arpLoss   = loss(deltas.ARP)

        local armorGain = gain(deltas.ARMOR)
        local stamGain  = gain(deltas.STAMINA)
        local strGain   = gain(deltas.STRENGTH)
        local apGain    = gain(deltas.ATTACK_POWER)
        local defGain   = gain(deltas.DEFENSE)
        local dodgeGain = gain(deltas.DODGE)
        local parryGain = gain(deltas.PARRY)
        local hitGain   = gain(deltas.HIT)
        local expGain   = gain(deltas.EXPERTISE)
        local critGain  = gain(deltas.CRIT)
        local arpGain   = gain(deltas.ARP)

        -- Role classification of the hovered item
        local hasTankStats = s.DEFENSE > 0 or s.DODGE > 0 or s.PARRY > 0
        local hasDPSStats  = s.STRENGTH > 0 or s.ATTACK_POWER > 0 or s.HIT > 0 or s.EXPERTISE > 0
                             or s.CRIT > 0 or s.ARP > 0
        local isTankItem = hasTankStats
        local isDPSItem  = hasDPSStats and not hasTankStats

        -- Severe downgrade thresholds
        --   armor: loss > 200 AND > 25% of equipped armor
        --   stamina: loss > 30
        --   role: tank stat loss > 15 with zero tank-stat gain
        --         OR DPS stat loss (Str*2 + AP) > 50 with zero DPS gain
        local equippedArmor = equipped.armor or 0
        local severeArmorLoss = armorLoss > 200
                                and equippedArmor > 0
                                and armorLoss > equippedArmor * 0.25
        local severeStamLoss  = stamLoss > 30

        local severeRoleLoss = false
        if isTankItem then
            local tankLoss = defLoss + dodgeLoss + parryLoss
            local tankGain = defGain + dodgeGain + parryGain
            if tankLoss > 15 and tankGain == 0 then
                severeRoleLoss = true
            end
        elseif isDPSItem then
            local dpsLoss = strLoss * 2 + apLoss
            local dpsGain = strGain * 2 + apGain + hitGain + expGain
                            + critGain + arpGain
            if dpsLoss > 50 and dpsGain == 0 then
                severeRoleLoss = true
            end
        end

        if severeArmorLoss or severeStamLoss or severeRoleLoss then
            return "|cffff0000Verdict: DOWNGRADE (Severe stat loss vs equipped)|r"
        end

        -- Sidegrade: some gain AND some loss
        local totalGain = armorGain + stamGain + strGain + apGain
                          + defGain + dodgeGain + parryGain
                          + hitGain + expGain + critGain + arpGain
        local totalLoss = armorLoss + stamLoss + strLoss + apLoss
                          + defLoss + dodgeLoss + parryLoss
                          + hitLoss + expLoss + critLoss + arpLoss

        if totalGain > 0 and totalLoss > 0 then
            return "|cffffff00Verdict: SIDEGRADE (Stat trade-off vs equipped)|r"
        end

        -- Pure upgrade: gains with no loss
        if totalGain > 0 and totalLoss == 0 then
            if isTankItem then
                return "|cff00ff00Verdict: UPGRADE (Tank stat gain vs equipped)|r"
            elseif isDPSItem then
                return "|cff33ff33Verdict: UPGRADE (DPS stat gain vs equipped)|r"
            else
                return "|cff33ff33Verdict: UPGRADE (Stat gain vs equipped)|r"
            end
        end

        -- No gains and no losses -> same stats (shouldn't normally hit
        -- this because CURRENTLY EQUIPPED catches identical items, but
        -- different items can have identical stats).
        return "|cffaaaaaaVerdict: PARITY (Same stats as equipped)|r"
    end

    -- 6) No equipped item in slot -> role-based verdict (no comparison)
    local hasTankStats = s.DEFENSE > 0 or s.DODGE > 0 or s.PARRY > 0
    local hasDPSStats  = s.STRENGTH > 0 or s.ATTACK_POWER > 0 or s.HIT > 0 or s.EXPERTISE > 0
                         or s.CRIT > 0 or s.ARP > 0
    local hasAgiOrHaste = s.AGILITY > 0 or s.HASTE > 0

    if hasTankStats then
        return "|cff00ff00Verdict: TANK GEAR (Slot empty — great for Blood Tank)|r"
    end
    if hasDPSStats then
        return "|cff33ff33Verdict: DPS GEAR (Slot empty — great for Frost Melee DPS)|r"
    end
    if hasAgiOrHaste then
        return "|cffffff00Verdict: SITUATIONAL (Usable, but Strength is far better)|r"
    end

    return "|cffaaaaaaVerdict: NEUTRAL (No major DK-relevant stats)|r"
end

-- =====================================================================
-- Bullet builder ("What it actually gives you", max 4 lines)
-- =====================================================================

local function buildBullets(s, parsed)
    local lines = {}
    local function push(text)
        lines[#lines + 1] = text
    end

    if s.STAMINA > 0 then
        push(string.format("  - |cff9d9d9d+%d Stamina|r -> More HP to survive big hits", s.STAMINA))
    end
    if s.STRENGTH > 0 then
        push(string.format("  - |cffffffff+%d Strength|r -> Massive damage & harder hits", s.STRENGTH))
    end
    if s.ATTACK_POWER > 0 then
        push(string.format("  - |cffffffff+%d AP|r -> Pure base damage boost", s.ATTACK_POWER))
    end
    if s.DEFENSE > 0 then
        push(string.format("  - |cff00ff00+%d Defense|r -> Pushes critical strikes off boss attacks", s.DEFENSE))
    end
    if s.DODGE > 0 or s.PARRY > 0 then
        local parts = {}
        if s.DODGE > 0 then parts[#parts + 1] = s.DODGE .. " Dodge" end
        if s.PARRY > 0 then parts[#parts + 1] = s.PARRY .. " Parry" end
        push("  - |cff00ff00+" .. table.concat(parts, " / ") .. "|r -> Avoid taking damage completely")
    end
    if s.HIT > 0 or s.EXPERTISE > 0 then
        local parts = {}
        if s.HIT       > 0 then parts[#parts + 1] = s.HIT       .. " Hit" end
        if s.EXPERTISE > 0 then parts[#parts + 1] = s.EXPERTISE .. " Exp" end
        push("  - |cffffffff+" .. table.concat(parts, " / ") .. "|r -> Stops attacks from missing or getting dodged")
    end
    if s.CRIT > 0 then
        push(string.format("  - |cffffffff+%d Crit|r -> Chance to hit for double damage", s.CRIT))
    end
    if s.ARP > 0 then
        push(string.format("  - |cffffffff+%d ArP|r -> Ignores boss armor", s.ARP))
    end
    if s.HASTE > 0 then
        push(string.format("  - |cffffff00+%d Haste|r -> Faster melee swing speed", s.HASTE))
    end
    if s.INTELLECT > 0 or s.SPIRIT > 0 or s.SPELL_POWER > 0 or (parsed and parsed.isCasterText) then
        push("  - |cffff2020Useless mana / spell stats for DK|r")
    end

    -- Cap at 4 bullet lines
    if #lines > 4 then
        local trimmed = {}
        for i = 1, 4 do trimmed[i] = lines[i] end
        return trimmed
    end
    return lines
end

-- =====================================================================
-- "vs Equipped" delta line builder
-- Shows up to 5 key stat deltas, color-coded:
--   green for gains, red for losses.
-- Format matches user spec:
--   vs Equipped: +18 Str,  -45 Stam,  -350 Armor
-- =====================================================================

local function buildDeltaLine(deltas, equipped)
    if not equipped then
        return "  |cffaaaaaa(vs empty slot — no equipped item to compare)|r"
    end

    local parts = {}
    local shown = 0

    for _, entry in ipairs(DELTA_STATS) do
        if shown >= 5 then break end
        local v = deltas[entry.key]
        if v and v ~= 0 then
            local sign  = v > 0 and "+" or ""  -- negative already has "-"
            local color = v > 0 and "|cff00ff00" or "|cffff4444"
            parts[#parts + 1] = string.format("%s%s%d %s|r", color, sign, v, entry.label)
            shown = shown + 1
        end
    end

    if #parts == 0 then
        return "  |cffaaaaaa(vs Equipped: identical stats)|r"
    end

    return "  |cff00ccffvs Equipped:|r " .. table.concat(parts, ", ")
end

-- =====================================================================
-- Build the full ItemSense block for one item
-- =====================================================================

local function buildBlock(link, tooltip)
    local parsed = getParsedItem(link, tooltip)
    if not parsed then return nil end  -- server hasn't sent data

    local equipSlot = parsed.equipSlot
    if not equipSlot or equipSlot == "" or not SLOT_MAP[equipSlot] then
        return nil  -- not equippable in a comparable slot
    end

    -- Resolve equipped item in the same slot
    local equipped = resolveEquipped(equipSlot)

    -- Compute deltas
    local deltas = computeDeltas(parsed, equipped)

    -- Weapon speed (1H only)
    local weaponSpeed
    if ONE_HANDED_WEAPON_SLOTS[equipSlot] and tooltip then
        weaponSpeed = scanWeaponSpeed(tooltip)
    end

    local currentlyEquipped = isItemEquipped(parsed.itemID, equipSlot)
    return {
        verdict    = buildVerdict(parsed, equipped, deltas, weaponSpeed),
        bullets    = buildBullets(parsed.stats, parsed),
        deltaLine  = not currentlyEquipped and buildDeltaLine(deltas, equipped) or nil,
    }
end

-- =====================================================================
-- Append the block to a tooltip
-- =====================================================================

local function appendToTooltip(tooltip, block)
    if not tooltip or not block then return end

    tooltip:AddLine(" ")                            -- blank separator
    tooltip:AddLine("|cff00ccff[ ItemSense ]|r")   -- header
    tooltip:AddLine(block.verdict)                   -- verdict
    if block.deltaLine then
        tooltip:AddLine(block.deltaLine)            -- vs Equipped line
    end
    for _, line in ipairs(block.bullets) do          -- bullets
        tooltip:AddLine(line)
    end

    tooltip:Show()
end

-- =====================================================================
-- Main hook.
-- Guards: nil tooltip, infinite recursion, runtime errors (pcall).
-- =====================================================================

local function HookTooltip(self, ...)
    if not self then return end
    if inHook then return end
    inHook = true

    pcall(function()
        local _, link = self:GetItem()
        if not link then return end

        local itemID = extractItemID(link)
        if not itemID then return end

        -- Build the block fresh each hover. The verdict depends on
        -- currently-equipped gear, so it can't be cached across gear
        -- swaps. Parsed-item data IS cached (itemCache), so the only
        -- per-hover cost is: GetInventoryItemLink + arithmetic.
        local block = buildBlock(link, self)
        if not block then return end

        appendToTooltip(self, block)
    end)

    inHook = false
end

-- =====================================================================
-- Equipment change watcher.
-- PLAYER_EQUIPMENT_CHANGED fires when the player swaps gear. We don't
-- cache the verdict (it's recomputed each hover from cached parsed
-- data), so no invalidation is needed. This handler exists as a safety
-- hook in case future code adds verdict caching.
-- =====================================================================

local eqFrame = CreateFrame("Frame")
eqFrame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
eqFrame:SetScript("OnEvent", function()
    -- No-op for now; verdict is recomputed per hover.
    -- Kept for forward compatibility and to document intent.
end)

-- =====================================================================
-- Hook installation
-- =====================================================================

GameTooltip:HookScript("OnTooltipSetItem", HookTooltip)
ItemRefTooltip:HookScript("OnTooltipSetItem", HookTooltip)

-- =====================================================================
-- Slash command: /itemsense  (or /isense) wipes the parsed-item cache.
-- Useful if item data appears stale after a database update.
-- =====================================================================

SLASH_ITEMSENSE1 = "/itemsense"
SLASH_ITEMSENSE2 = "/isense"
SlashCmdList["ITEMSENSE"] = function(msg)
    for k in pairs(itemCache) do
        itemCache[k] = nil
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccffItemSense|r: item cache cleared.")
    end
end
