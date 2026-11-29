-- =====================================================================
-- ItemSense.lua
-- Lightweight tooltip enhancement for Death Knight
-- (Blood Tank & Frost Melee DPS) on World of Warcraft: Wrath of the
-- Lich King (3.3.5a / Interface 30300).
--
-- Adds a blunt, pure-English verdict + stat summary to every equippable
-- weapon / armor tooltip.
-- =====================================================================

local addonName = "ItemSense"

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

-- =====================================================================
-- Equip slots we process (weapons + armor only).
-- Bags, mats, quest items, junk etc. are ignored.
-- =====================================================================
local VALID_SLOTS = {
    INVTYPE_HEAD            = true,
    INVTYPE_NECK            = true,
    INVTYPE_SHOULDER        = true,
    INVTYPE_BACK            = true,
    INVTYPE_CHEST           = true,
    INVTYPE_WRIST           = true,
    INVTYPE_HAND            = true,
    INVTYPE_WAIST           = true,
    INVTYPE_LEGS            = true,
    INVTYPE_FEET            = true,
    INVTYPE_FINGER          = true,
    INVTYPE_TRINKET         = true,
    INVTYPE_CLOAK           = true,
    INVTYPE_WEAPON          = true,
    INVTYPE_SHIELD          = true,
    INVTYPE_2HWEAPON        = true,
    INVTYPE_WEAPONMAINHAND  = true,
    INVTYPE_WEAPONOFFHAND   = true,
    INVTYPE_HOLDABLE        = true,
    INVTYPE_RANGED          = true,
    INVTYPE_THROWN          = true,
    INVTYPE_RELIC           = true,
}

-- Armor slots subject to the DK plate check
local ARMOR_SLOTS = {
    INVTYPE_HEAD     = true,
    INVTYPE_SHOULDER = true,
    INVTYPE_CHEST    = true,
    INVTYPE_WRIST    = true,
    INVTYPE_HAND     = true,
    INVTYPE_WAIST    = true,
    INVTYPE_LEGS     = true,
    INVTYPE_FEET     = true,
}

-- 1H weapon slots subject to the speed check
local ONE_HANDED_WEAPON_SLOTS = {
    INVTYPE_WEAPON         = true,
    INVTYPE_WEAPONMAINHAND = true,
    INVTYPE_WEAPONOFFHAND  = true,
}

-- =====================================================================
-- Cache (by itemID) and re-entrance guard.
-- Guarantees 0 FPS loss on repeated mouseover of the same item.
-- =====================================================================
local itemCache = {}     -- itemID -> { verdict, bullets }
local inHook    = false  -- recursion guard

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

-- Scan a tooltip's left-text lines for a "Speed X.XX" entry.
-- GetItemInfo does NOT return weapon delay in WotLK, so we read it
-- from the tooltip text instead.
local function scanWeaponSpeed(tooltip)
    if not tooltip then return nil end
    local name = tooltip:GetName()
    if not name then return nil end
    for i = 1, tooltip:NumLines() do
        local line = _G[name .. "TextLeft" .. i]
        if line then
            local text = line:GetText()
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

-- =====================================================================
-- Verdict builder.
-- Order matters: the first matching rule wins.
-- =====================================================================
local function buildVerdict(s, armorType, weaponSpeed, equipSlot)
    local hasCaster     = s.INTELLECT > 0 or s.SPIRIT > 0 or s.SPELL_POWER > 0
    local hasTankStat   = s.DEFENSE > 0 or s.DODGE > 0 or s.PARRY > 0
    local hasDPSStat    = s.STRENGTH > 0 or s.HIT > 0 or s.EXPERTISE > 0
                          or s.CRIT > 0 or s.ARP > 0
    local hasAgiOrHaste = s.AGILITY > 0 or s.HASTE > 0

    local isArmor = ARMOR_SLOTS[equipSlot] or false
    local is1H    = ONE_HANDED_WEAPON_SLOTS[equipSlot] or false

    -- 1) Caster / healer stats -> hard junk
    if hasCaster then
        return "|cffff2020Verdict: JUNK (Caster / Healer stats)|r"
    end

    -- 2) Non-plate armor -> wrong armor for DK
    if isArmor and armorType and armorType ~= "Plate" then
        return "|cffff4444Warning: WRONG ARMOR (DKs must wear Plate only)|r"
    end

    -- 3) 1H weapon too fast for Frost DW Obliterate
    if is1H and weaponSpeed and weaponSpeed < 2.50 then
        return "|cffffaa00Warning: TOO FAST (Frost DW needs 2.60 speed for Obliterate)|r"
    end

    -- 4) Tank stats -> Blood Tank gear
    if hasTankStat then
        return "|cff00ff00Verdict: TANK GEAR (Great for Blood Tank)|r"
    end

    -- 5) DPS stats without tank stats -> Frost DPS gear
    if hasDPSStat and not hasTankStat then
        return "|cff33ff33Verdict: DPS GEAR (Great for Frost Melee DPS)|r"
    end

    -- 6) Pure Agility / Haste
    if hasAgiOrHaste then
        return "|cffffff00Verdict: SITUATIONAL (Usable, but Strength is far better)|r"
    end

    return "|cffaaaaaaVerdict: NEUTRAL (No major DK-relevant stats)|r"
end

-- =====================================================================
-- Bullet builder ("What it actually gives you", max 4 lines).
-- Priority order keeps the most relevant DK stats visible when the
-- 4-line cap kicks in.
-- =====================================================================
local function buildBullets(s)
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

    -- Dodge / Parry combined into one line
    if s.DODGE > 0 or s.PARRY > 0 then
        local parts = {}
        if s.DODGE > 0 then parts[#parts + 1] = s.DODGE .. " Dodge" end
        if s.PARRY > 0 then parts[#parts + 1] = s.PARRY .. " Parry" end
        push("  - |cff00ff00+" .. table.concat(parts, " / ") .. "|r -> Avoid taking damage completely")
    end

    -- Hit / Expertise combined into one line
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

    -- Caster junk flag
    if s.INTELLECT > 0 or s.SPIRIT > 0 or s.SPELL_POWER > 0 then
        push("  - |cffff2020Useless mana stats for you|r")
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
-- Build the full ItemSense block for one item.
-- Returns { verdict, bullets } or nil if we should skip the item.
-- =====================================================================
local function buildBlock(link, tooltip)
    -- GetItemInfo returns:
    --   name, link, rarity, iLevel, minLevel, type, subType, maxStack,
    --   equipSlot, texture, sellPrice
    local name, itemLink, rarity, iLevel, minLevel, itemType, itemSubType,
          maxStack, equipSlot, texture, sellPrice = GetItemInfo(link)

    -- Server might not have sent item data yet -> bail, don't cache.
    if not name then return nil end

    -- Only process equippable weapons / armor.
    if not equipSlot or equipSlot == "" or not VALID_SLOTS[equipSlot] then
        return nil
    end

    local stats = extractStats(link)

    -- Weapon speed (1H only): scanned from tooltip text since
    -- GetItemInfo does not return weapon delay in WotLK.
    local weaponSpeed
    if ONE_HANDED_WEAPON_SLOTS[equipSlot] then
        weaponSpeed = scanWeaponSpeed(tooltip)
    end

    -- Armor type only meaningful for true armor pieces
    local armorType
    if ARMOR_SLOTS[equipSlot] then
        armorType = itemSubType  -- Cloth / Leather / Mail / Plate
    end

    return {
        verdict = buildVerdict(stats, armorType, weaponSpeed, equipSlot),
        bullets = buildBullets(stats),
    }
end

-- =====================================================================
-- Append the cached/parsed block to a tooltip.
-- =====================================================================
local function appendToTooltip(tooltip, block)
    if not tooltip or not block then return end

    tooltip:AddLine(" ")                              -- blank separator
    tooltip:AddLine("|cff00ccff[ ItemSense ]|r")     -- header
    tooltip:AddLine(block.verdict)                    -- verdict line
    for _, line in ipairs(block.bullets) do           -- bullets
        tooltip:AddLine(line)
    end

    tooltip:Show()
end

-- =====================================================================
-- Main hook.
-- Guards: nil tooltip, infinite recursion, runtime errors.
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

        -- Cache hit -> append pre-built lines, zero parsing cost.
        local cached = itemCache[itemID]
        if not cached then
            local block = buildBlock(link, self)
            if not block then return end
            cached = block
            itemCache[itemID] = cached
        end

        appendToTooltip(self, cached)
    end)

    inHook = false
end

-- =====================================================================
-- Hook installation
-- =====================================================================
GameTooltip:HookScript("OnTooltipSetItem", HookTooltip)
ItemRefTooltip:HookScript("OnTooltipSetItem", HookTooltip)

-- =====================================================================
-- Slash command: /itemsense  (or /isense) wipes the cache.
-- =====================================================================
SLASH_ITEMSENSE1 = "/itemsense"
SLASH_ITEMSENSE2 = "/isense"
SlashCmdList["ITEMSENSE"] = function(msg)
    for k in pairs(itemCache) do
        itemCache[k] = nil
    end
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccffItemSense|r: cache cleared.")
    end
end
