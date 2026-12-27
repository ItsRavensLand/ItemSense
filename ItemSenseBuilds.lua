--[[--------------------------------------------------------------------------
	ItemSenseBuilds.lua — All 31 WotLK 3.3.5a Talent Build Math Modules
	+ Live Talent Rank Scanner (GetTalentInfo) for Stat Conversions & Caps
	WotLK 3.3.5a (Interface 30300, Lua 5.1) • Council of Nerds
--------------------------------------------------------------------------]]

local IS = {}
_G.ItemSense = IS

local floor, max, min = math.floor, math.max, math.min

IS.CLASS_COLORS = {
	DEATHKNIGHT = "|cffc41f3b",
	WARRIOR     = "|cffc79c6e",
	PALADIN     = "|cfff58cba",
	HUNTER      = "|cffabd473",
	ROGUE       = "|cfffff569",
	PRIEST      = "|cffffffff",
	SHAMAN      = "|cff0070de",
	MAGE        = "|cff69ccf0",
	WARLOCK     = "|cff9482c9",
	DRUID       = "|cffff7d0a",
}

IS.CLASS_RGB = {
	DEATHKNIGHT = { 0.77, 0.12, 0.23 },
	WARRIOR     = { 0.78, 0.61, 0.43 },
	PALADIN     = { 0.96, 0.55, 0.73 },
	HUNTER      = { 0.67, 0.83, 0.45 },
	ROGUE       = { 1.00, 0.96, 0.41 },
	PRIEST      = { 0.95, 0.95, 0.98 },
	SHAMAN      = { 0.00, 0.44, 0.87 },
	MAGE        = { 0.41, 0.80, 0.94 },
	WARLOCK     = { 0.58, 0.51, 0.79 },
	DRUID       = { 1.00, 0.49, 0.04 },
}

-- Blizzard WotLK 3.3.5a approximate stat budget cost per point (used for Purity / Wasted-Budget %)
IS.BUDGET_COST = {
	STRENGTH     = 1.00,
	AGILITY      = 1.00,
	INTELLECT    = 1.00,
	SPIRIT       = 1.00,
	ATTACK_POWER = 0.50,
	SPELL_POWER  = 0.86,
	ARP          = 1.00,
	CRIT         = 1.00,
	HASTE        = 1.00,
	HIT          = 1.00,
	EXPERTISE    = 1.00,
	DEFENSE      = 1.00,
	DODGE        = 1.00,
	PARRY        = 1.00,
	BLOCK_RATING = 1.00,
	BLOCK_VALUE  = 0.65,
	MP5          = 2.00,
	RESILIENCE   = 1.00,
	-- Stamina is universal on almost all gear, so we exclude it from Purity waste except when evaluating Tank EP
}

-- Allowed armor lookup helper (WotLK 3.3.5a proficiency — no Cata +5% bonus, so BiS off-armor is supported!)
-- Armor tiers: "Plate", "Mail", "Leather", "Cloth", "Shields"
-- Weapon flags:
--   need2H = true/false, needSlow1H = true/false, allow1H = true/false,
--   allowFast1H = true/false, allowRanged = true/false, allowShield = true/false, allowOffhand = true/false,
--   titansGrip = true (only active when actually learned unless assumeMaxTalents is ON!)

IS.BUILDS = {
	-- ==================== DEATH KNIGHT (3) ====================
	{
		id = "dk_blood", class = "DEATHKNIGHT", tree = 1, name = "Blood Tank", role = "TANK",
		armors = { Plate = true }, weapons = { ["2H"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214, defCap = 540,
		req = { "DEFENSE", "DODGE", "PARRY", "STAMINA" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5" },
		socketVal = 54, dpsW = 2.0,
		w = { STAMINA = 2.4, DEFENSE = 2.6, DODGE = 2.2, PARRY = 2.0, HIT = 1.5, EXPERTISE = 1.6, STRENGTH = 0.7, AGILITY = 0.9, ATTACK_POWER = 0.3, ARMOR = 0.14 },
	},
	{
		id = "dk_frost", class = "DEATHKNIGHT", tree = 2, name = "Frost (DW)", role = "MELEE",
		armors = { Plate = true }, weapons = { ["1H_SLOW"] = true },
		hitType = "MELEE", hitCap = 164, expCap = 214,
		req = { "STRENGTH", "ATTACK_POWER", "ARP", "CRIT", "HASTE", "HIT", "EXPERTISE" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 56, dpsW = 6.5, speedBonus = 45,
		w = { STRENGTH = 2.8, ATTACK_POWER = 1.0, HIT = 2.6, EXPERTISE = 2.5, ARP = 2.4, HASTE = 1.9, CRIT = 1.5, AGILITY = 0.9, STAMINA = 0.05 },
	},
	{
		id = "dk_unholy", class = "DEATHKNIGHT", tree = 3, name = "Unholy (2H)", role = "MELEE",
		armors = { Plate = true }, weapons = { ["2H"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214,
		req = { "STRENGTH", "ATTACK_POWER", "HASTE", "CRIT", "HIT", "EXPERTISE" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 58, dpsW = 6.0, speedBonus = 20,
		w = { STRENGTH = 2.9, ATTACK_POWER = 1.0, HIT = 2.6, HASTE = 2.2, CRIT = 1.5, EXPERTISE = 1.7, ARP = 0.85, AGILITY = 0.7, STAMINA = 0.05 },
	},

	-- ==================== WARRIOR (3) ====================
	{
		id = "war_arms", class = "WARRIOR", tree = 1, name = "Arms", role = "MELEE",
		armors = { Plate = true, Mail = true, Leather = true }, weapons = { ["2H"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214,
		req = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "CRIT", "HIT" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 54, dpsW = 6.8, speedBonus = 30,
		w = { ARP = 2.7, STRENGTH = 2.4, HIT = 2.4, CRIT = 1.9, EXPERTISE = 1.8, AGILITY = 1.4, ATTACK_POWER = 1.0, HASTE = 1.0, STAMINA = 0.05 },
	},
	{
		id = "war_fury", class = "WARRIOR", tree = 2, name = "Fury", role = "MELEE",
		armors = { Plate = true, Mail = true, Leather = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true },
		titansGripSpec = true,
		hitType = "MELEE", hitCap = 164, expCap = 214,
		req = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "CRIT", "HIT" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 56, dpsW = 7.0, speedBonus = 35,
		w = { ARP = 2.9, STRENGTH = 2.4, HIT = 2.5, EXPERTISE = 2.4, CRIT = 2.0, AGILITY = 1.7, HASTE = 1.4, ATTACK_POWER = 1.0, STAMINA = 0.05 },
	},
	{
		id = "war_prot", class = "WARRIOR", tree = 3, name = "Protection", role = "TANK",
		armors = { Plate = true, Shields = true }, weapons = { ["1H_FAST"] = true, ["1H_SLOW"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214, defCap = 540,
		req = { "DEFENSE", "DODGE", "PARRY", "BLOCK_RATING", "BLOCK_VALUE", "STAMINA" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5" },
		socketVal = 52, dpsW = 1.8,
		w = { STAMINA = 2.4, DEFENSE = 2.6, DODGE = 2.2, PARRY = 1.9, BLOCK_RATING = 1.4, BLOCK_VALUE = 1.3, EXPERTISE = 1.5, HIT = 1.3, STRENGTH = 0.7, AGILITY = 0.9, ARMOR = 0.14 },
	},

	-- ==================== PALADIN (3) ====================
	{
		id = "pal_holy", class = "PALADIN", tree = 1, name = "Holy", role = "HEAL",
		armors = { Plate = true, Mail = true, Leather = true, Cloth = true, Shields = true }, weapons = { ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true },
		hitType = "NONE", hitCap = 0,
		req = { "INTELLECT", "SPELL_POWER", "MP5", "HASTE", "CRIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "HIT", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { INTELLECT = 2.7, HASTE = 2.4, SPELL_POWER = 1.9, MP5 = 2.0, CRIT = 1.6, SPIRIT = 0.25 },
	},
	{
		id = "pal_prot", class = "PALADIN", tree = 2, name = "Protection", role = "TANK",
		armors = { Plate = true, Shields = true }, weapons = { ["1H_FAST"] = true, ["1H_SLOW"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214, defCap = 540,
		req = { "DEFENSE", "DODGE", "PARRY", "BLOCK_RATING", "BLOCK_VALUE", "STAMINA" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5" },
		socketVal = 54, dpsW = 1.8,
		w = { STAMINA = 2.5, DEFENSE = 2.6, DODGE = 2.2, PARRY = 1.9, BLOCK_RATING = 1.4, BLOCK_VALUE = 1.3, EXPERTISE = 1.6, HIT = 1.4, STRENGTH = 0.8, AGILITY = 0.9, ARMOR = 0.14 },
	},
	{
		id = "pal_ret", class = "PALADIN", tree = 3, name = "Retribution", role = "MELEE",
		armors = { Plate = true, Mail = true, Leather = true }, weapons = { ["2H"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214,
		req = { "STRENGTH", "AGILITY", "ATTACK_POWER", "CRIT", "HASTE", "HIT", "EXPERTISE" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 56, dpsW = 6.8, speedBonus = 30,
		w = { STRENGTH = 2.9, HIT = 2.6, EXPERTISE = 2.4, CRIT = 1.9, HASTE = 1.8, AGILITY = 1.5, ARP = 1.2, ATTACK_POWER = 1.0, STAMINA = 0.05 },
	},

	-- ==================== HUNTER (3) ====================
	{
		id = "hun_bm", class = "HUNTER", tree = 1, name = "Beast Mastery", role = "RANGED",
		armors = { Mail = true, Leather = true }, weapons = { ["2H"] = true, ["RANGED"] = true },
		hitType = "RANGED", hitCap = 263,
		req = { "AGILITY", "ATTACK_POWER", "ARP", "CRIT", "HIT", "HASTE" },
		forbid = { "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 50, dpsW = 5.5, rangedDpsW = 8.5,
		w = { AGILITY = 2.5, HIT = 2.5, CRIT = 1.9, ARP = 1.7, HASTE = 1.5, ATTACK_POWER = 1.0, INTELLECT = 0.6, STAMINA = 0.05 },
	},
	{
		id = "hun_mm", class = "HUNTER", tree = 2, name = "Marksmanship", role = "RANGED",
		armors = { Mail = true, Leather = true }, weapons = { ["2H"] = true, ["RANGED"] = true },
		hitType = "RANGED", hitCap = 263,
		req = { "AGILITY", "ATTACK_POWER", "ARP", "CRIT", "HIT" },
		forbid = { "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 54, dpsW = 5.5, rangedDpsW = 9.0,
		w = { ARP = 2.8, AGILITY = 2.5, HIT = 2.6, CRIT = 1.9, ATTACK_POWER = 1.0, HASTE = 1.1, INTELLECT = 0.4, STAMINA = 0.05 },
	},
	{
		id = "hun_sv", class = "HUNTER", tree = 3, name = "Survival", role = "RANGED",
		armors = { Mail = true, Leather = true }, weapons = { ["2H"] = true, ["RANGED"] = true },
		hitType = "RANGED", hitCap = 263,
		req = { "AGILITY", "ATTACK_POWER", "CRIT", "HIT", "ARP" },
		forbid = { "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 54, dpsW = 5.5, rangedDpsW = 8.5,
		w = { AGILITY = 2.9, HIT = 2.5, CRIT = 2.0, ARP = 1.3, HASTE = 1.2, ATTACK_POWER = 1.0, INTELLECT = 0.4, STAMINA = 0.05 },
	},

	-- ==================== ROGUE (3) ====================
	{
		id = "rog_ass", class = "ROGUE", tree = 1, name = "Assassination", role = "MELEE",
		armors = { Leather = true }, weapons = { ["1H_FAST"] = true, ["1H_SLOW"] = true, ["RANGED"] = true },
		hitType = "MELEE", hitCap = 315, expCap = 214,
		req = { "AGILITY", "ATTACK_POWER", "HASTE", "CRIT", "HIT", "EXPERTISE" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 52, dpsW = 6.2,
		w = { HIT = 2.6, AGILITY = 2.3, HASTE = 2.2, EXPERTISE = 2.2, CRIT = 1.6, ATTACK_POWER = 1.1, ARP = 1.1, STRENGTH = 0.9 },
	},
	{
		id = "rog_cmb", class = "ROGUE", tree = 2, name = "Combat", role = "MELEE",
		armors = { Leather = true }, weapons = { ["1H_SLOW"] = true, ["1H_FAST"] = true, ["RANGED"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214,
		req = { "AGILITY", "ATTACK_POWER", "ARP", "HASTE", "CRIT", "HIT", "EXPERTISE" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 54, dpsW = 6.8,
		w = { ARP = 2.8, HIT = 2.5, EXPERTISE = 2.5, AGILITY = 2.3, HASTE = 1.9, CRIT = 1.6, ATTACK_POWER = 1.0, STRENGTH = 0.9 },
	},
	{
		id = "rog_sub", class = "ROGUE", tree = 3, name = "Subtlety", role = "MELEE",
		armors = { Leather = true }, weapons = { ["1H_SLOW"] = true, ["1H_FAST"] = true, ["RANGED"] = true },
		hitType = "MELEE", hitCap = 164, expCap = 214,
		req = { "AGILITY", "ATTACK_POWER", "ARP", "CRIT", "HIT" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 52, dpsW = 6.5,
		w = { AGILITY = 2.6, ARP = 2.2, HIT = 2.2, CRIT = 1.8, HASTE = 1.4, ATTACK_POWER = 1.0, STRENGTH = 0.9 },
	},

	-- ==================== PRIEST (3) ====================
	{
		id = "pri_disc", class = "PRIEST", tree = 1, name = "Discipline", role = "HEAL",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "NONE", hitCap = 0,
		req = { "SPELL_POWER", "INTELLECT", "SPIRIT", "MP5", "CRIT", "HASTE" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "HIT", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { SPELL_POWER = 2.5, INTELLECT = 1.9, CRIT = 1.8, HASTE = 1.7, MP5 = 1.5, SPIRIT = 1.1 },
	},
	{
		id = "pri_holy", class = "PRIEST", tree = 2, name = "Holy", role = "HEAL",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "NONE", hitCap = 0,
		req = { "SPELL_POWER", "INTELLECT", "SPIRIT", "MP5", "HASTE" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "HIT", "EXPERTISE" },
		socketVal = 50, dpsW = 0,
		w = { HASTE = 2.3, SPELL_POWER = 2.2, SPIRIT = 1.9, MP5 = 1.9, INTELLECT = 1.5, CRIT = 1.3 },
	},
	{
		id = "pri_shad", class = "PRIEST", tree = 3, name = "Shadow", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 289,
		req = { "SPELL_POWER", "HIT", "HASTE", "CRIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.6, SPELL_POWER = 2.4, HASTE = 2.2, CRIT = 1.6, SPIRIT = 0.6, INTELLECT = 0.5 },
	},

	-- ==================== SHAMAN (3) ====================
	{
		id = "sha_ele", class = "SHAMAN", tree = 1, name = "Elemental", role = "CASTER",
		armors = { Mail = true, Leather = true, Cloth = true, Shields = true }, weapons = { ["1H_SLOW"] = true, ["1H_FAST"] = true, ["2H"] = true, ["OFFHAND"] = true },
		hitType = "SPELL", hitCap = 289,
		req = { "SPELL_POWER", "HIT", "HASTE", "CRIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.6, HASTE = 2.4, SPELL_POWER = 2.3, CRIT = 1.6, INTELLECT = 0.6, MP5 = 0.3 },
	},
	{
		id = "sha_enh", class = "SHAMAN", tree = 2, name = "Enhancement", role = "MELEE",
		armors = { Mail = true, Leather = true }, weapons = { ["1H_SLOW"] = true },
		hitType = "SPELL", hitCap = 368, expCap = 214,
		req = { "AGILITY", "ATTACK_POWER", "HASTE", "HIT", "EXPERTISE", "CRIT", "SPELL_POWER" },
		forbid = { "SPIRIT", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 52, dpsW = 6.2, speedBonus = 45,
		w = { HIT = 2.7, EXPERTISE = 2.4, HASTE = 2.3, AGILITY = 2.0, CRIT = 1.7, SPELL_POWER = 1.4, ATTACK_POWER = 1.1, INTELLECT = 0.5, STRENGTH = 0.9, ARP = 0.8 },
	},
	{
		id = "sha_res", class = "SHAMAN", tree = 3, name = "Restoration", role = "HEAL",
		armors = { Mail = true, Leather = true, Cloth = true, Shields = true }, weapons = { ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true },
		hitType = "NONE", hitCap = 0,
		req = { "SPELL_POWER", "MP5", "HASTE", "CRIT", "INTELLECT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "HIT", "EXPERTISE" },
		socketVal = 50, dpsW = 0,
		w = { HASTE = 2.5, MP5 = 2.2, SPELL_POWER = 2.1, CRIT = 1.5, INTELLECT = 1.4, SPIRIT = 0.2 },
	},

	-- ==================== MAGE (3) ====================
	{
		id = "mag_arc", class = "MAGE", tree = 1, name = "Arcane", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 210,
		req = { "SPELL_POWER", "HASTE", "HIT", "CRIT", "INTELLECT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.5, HASTE = 2.4, SPELL_POWER = 2.3, CRIT = 1.5, INTELLECT = 1.1, SPIRIT = 0.4 },
	},
	{
		id = "mag_fir", class = "MAGE", tree = 2, name = "Fire", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 368,
		req = { "SPELL_POWER", "CRIT", "HIT", "HASTE" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.6, SPELL_POWER = 2.3, CRIT = 2.2, HASTE = 1.9, INTELLECT = 0.6, SPIRIT = 0.5 },
	},
	{
		id = "mag_fro", class = "MAGE", tree = 3, name = "Frost", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 368,
		req = { "SPELL_POWER", "HASTE", "CRIT", "HIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 50, dpsW = 0,
		w = { HIT = 2.4, HASTE = 2.3, SPELL_POWER = 2.2, CRIT = 1.6, INTELLECT = 0.6, SPIRIT = 0.3 },
	},

	-- ==================== WARLOCK (3) ====================
	{
		id = "wl_aff", class = "WARLOCK", tree = 1, name = "Affliction", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 368,
		req = { "SPELL_POWER", "HASTE", "HIT", "CRIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.6, SPELL_POWER = 2.3, HASTE = 2.3, CRIT = 1.3, SPIRIT = 0.5, INTELLECT = 0.5 },
	},
	{
		id = "wl_dem", class = "WARLOCK", tree = 2, name = "Demonology", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 368,
		req = { "SPELL_POWER", "SPIRIT", "HASTE", "HIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 56, dpsW = 0,
		w = { SPELL_POWER = 2.8, HIT = 2.5, HASTE = 1.9, SPIRIT = 0.8, CRIT = 1.2, INTELLECT = 0.6 },
	},
	{
		id = "wl_des", class = "WARLOCK", tree = 3, name = "Destruction", role = "CASTER",
		armors = { Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true, ["WAND"] = true },
		hitType = "SPELL", hitCap = 368,
		req = { "SPELL_POWER", "HASTE", "CRIT", "HIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.6, SPELL_POWER = 2.3, HASTE = 2.2, CRIT = 1.7, SPIRIT = 0.4, INTELLECT = 0.5 },
	},

	-- ==================== DRUID (4 — Feral split into Cat + Bear) ====================
	{
		id = "dru_bal", class = "DRUID", tree = 1, name = "Balance", role = "CASTER",
		armors = { Leather = true, Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true },
		hitType = "SPELL", hitCap = 263,
		req = { "SPELL_POWER", "HIT", "HASTE", "CRIT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "EXPERTISE" },
		socketVal = 52, dpsW = 0,
		w = { HIT = 2.6, SPELL_POWER = 2.3, HASTE = 2.1, CRIT = 1.9, SPIRIT = 0.4, INTELLECT = 0.6 },
	},
	{
		id = "dru_cat", class = "DRUID", tree = 2, name = "Feral Cat (DPS)", role = "MELEE",
		armors = { Leather = true }, weapons = { ["2H"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214,
		req = { "AGILITY", "STRENGTH", "ATTACK_POWER", "ARP", "CRIT", "HIT" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "DEFENSE", "DODGE", "PARRY" },
		socketVal = 56, dpsW = 5.5,
		w = { ARP = 2.9, AGILITY = 2.5, HIT = 2.5, EXPERTISE = 2.3, STRENGTH = 2.0, CRIT = 1.8, HASTE = 1.4, ATTACK_POWER = 1.0 },
	},
	{
		id = "dru_bear", class = "DRUID", tree = 2, name = "Feral Bear (Tank)", role = "TANK",
		armors = { Leather = true }, weapons = { ["2H"] = true },
		hitType = "MELEE", hitCap = 263, expCap = 214,
		req = { "AGILITY", "STAMINA", "DODGE", "ARMOR" },
		forbid = { "INTELLECT", "SPIRIT", "SPELL_POWER", "MP5", "PARRY", "BLOCK_RATING", "BLOCK_VALUE" },
		socketVal = 54, dpsW = 1.5,
		w = { STAMINA = 2.5, AGILITY = 2.6, DODGE = 2.2, ARMOR = 0.35, EXPERTISE = 1.6, HIT = 1.4, DEFENSE = 1.0, STRENGTH = 0.8, CRIT = 0.5 },
	},
	{
		id = "dru_res", class = "DRUID", tree = 3, name = "Restoration", role = "HEAL",
		armors = { Leather = true, Cloth = true }, weapons = { ["2H"] = true, ["1H_SLOW"] = true, ["1H_FAST"] = true, ["OFFHAND"] = true },
		hitType = "NONE", hitCap = 0,
		req = { "SPELL_POWER", "SPIRIT", "MP5", "HASTE", "INTELLECT" },
		forbid = { "STRENGTH", "AGILITY", "ATTACK_POWER", "ARP", "DEFENSE", "DODGE", "PARRY", "HIT", "EXPERTISE" },
		socketVal = 50, dpsW = 0,
		w = { SPELL_POWER = 2.3, HASTE = 2.2, SPIRIT = 2.1, MP5 = 1.9, INTELLECT = 1.4, CRIT = 1.0 },
	},
}

IS.BUILD_BY_ID = {}
IS.BUILDS_BY_CLASS = {}
for _, b in ipairs(IS.BUILDS) do
	IS.BUILD_BY_ID[b.id] = b
	IS.BUILDS_BY_CLASS[b.class] = IS.BUILDS_BY_CLASS[b.class] or {}
	table.insert(IS.BUILDS_BY_CLASS[b.class], b)
end

-- Live Talent Scanner (reads ACTUAL learned ranks via GetTalentInfo!)
-- Works accurately at ANY level (e.g. Lv 20 Warrior won't get Titan's Grip or Armored to the Teeth!)
local cachedTalents = {
	level = 1,
	classFile = "WARRIOR",
	treePts = { 0, 0, 0 },
	ranks = {},       -- [talentNameLower] = rank
	activeList = {},  -- human-readable list of detected conversion/key talents
}

-- Key WotLK 3.3.5a conversion & mechanic talents scanned by name
local TRACKED_TALENTS = {
	["bladed armor"]          = { key = "bladedArmor",      maxRank = 5, label = "Bladed Armor" },
	["armored to the teeth"]  = { key = "armoredToTeeth",   maxRank = 3, label = "Armored to the Teeth" },
	["titan's grip"]          = { key = "titansGrip",       maxRank = 1, label = "Titan's Grip" },
	["careful aim"]           = { key = "carefulAim",       maxRank = 3, label = "Careful Aim" },
	["mental dexterity"]      = { key = "mentalDexterity",  maxRank = 3, label = "Mental Dexterity" },
	["demonic aegis"]         = { key = "demonicAegis",     maxRank = 3, label = "Demonic Aegis" },
	["twisted faith"]         = { key = "twistedFaith",     maxRank = 5, label = "Twisted Faith" },
	["improved moonkin form"] = { key = "impMoonkin",       maxRank = 3, label = "Imp. Moonkin Form" },
	["holy guidance"]         = { key = "holyGuidance",     maxRank = 5, label = "Holy Guidance" },
	["thick hide"]            = { key = "thickHide",        maxRank = 3, label = "Thick Hide" },
	["nerves of cold steel"]  = { key = "nervesColdSteel",  maxRank = 3, label = "Nerves of Cold Steel" },
	["precision"]             = { key = "precision",        maxRank = 3, label = "Precision" },
	["suppression"]           = { key = "suppression",      maxRank = 3, label = "Suppression" },
	["cataclysm"]             = { key = "cataclysm",        maxRank = 3, label = "Cataclysm" },
	["elemental precision"]   = { key = "elemPrecision",    maxRank = 3, label = "Elemental Precision" },
	["shadow focus"]          = { key = "shadowFocus",      maxRank = 3, label = "Shadow Focus" },
	["balance of power"]      = { key = "balanceOfPower",   maxRank = 2, label = "Balance of Power" },
}

function IS:ScanPlayerTalents()
	local _, classFile = UnitClass("player")
	cachedTalents.classFile = classFile or "WARRIOR"
	cachedTalents.level = UnitLevel("player") or 1
	cachedTalents.treePts = { 0, 0, 0 }
	cachedTalents.ranks = {}
	cachedTalents.activeList = {}

	local numTabs = GetNumTalentTabs and GetNumTalentTabs() or 0
	for tab = 1, min(3, numTabs) do
		local _, _, pts = GetTalentTabInfo(tab)
		cachedTalents.treePts[tab] = tonumber(pts) or 0
		local numTalents = GetNumTalents and GetNumTalents(tab) or 0
		for i = 1, numTalents do
			local name, _, _, _, rank, maxRank = GetTalentInfo(tab, i)
			if name and rank and rank > 0 then
				local low = string.lower(name)
				local info = TRACKED_TALENTS[low]
				if info then
					cachedTalents.ranks[info.key] = rank
					table.insert(cachedTalents.activeList, string.format("%s %d/%d", info.label, rank, maxRank or info.maxRank))
				end
			end
		end
	end
	return cachedTalents
end

function IS:GetTalentState()
	return cachedTalents
end

-- Auto-detect the player's current build from their class + highest talent tree
function IS:DetectAutoBuild()
	local c = cachedTalents.classFile
	local pts = cachedTalents.treePts
	local bestTab = 1
	if pts[2] > pts[bestTab] then bestTab = 2 end
	if pts[3] > pts[bestTab] then bestTab = 3 end

	local list = IS.BUILDS_BY_CLASS[c]
	if not list or #list == 0 then return IS.BUILDS[1] end

	-- Special case: Feral Druid (tree 2) -> pick Bear if Thick Hide >= 2, else Cat
	if c == "DRUID" and bestTab == 2 then
		if (cachedTalents.ranks.thickHide or 0) >= 2 then
			return IS.BUILD_BY_ID["dru_bear"]
		end
		return IS.BUILD_BY_ID["dru_cat"]
	end

	for _, b in ipairs(list) do
		if b.tree == bestTab then return b end
	end
	return list[1]
end

-- Compute live stat-conversion bonuses (Armor -> AP, Int -> AP/SP, Spirit -> SP/Crit)
-- Strictly respects ACTUAL learned talent ranks when useRealTalents is true!
function IS:ComputeTalentConversions(build, stats, armor, useRealTalents)
	local r = cachedTalents.ranks
	local lvl = cachedTalents.level or 1
	local bonus = { ATTACK_POWER = 0, SPELL_POWER = 0, CRIT = 0, notes = {} }

	local function getRank(key, maxRank)
		if useRealTalents then
			return r[key] or 0
		end
		return maxRank
	end

	if build.class == "DEATHKNIGHT" then
		local rk = getRank("bladedArmor", 5)
		if rk > 0 and armor > 0 then
			local ap = floor((armor / 180) * rk + 0.5)
			if ap > 0 then
				bonus.ATTACK_POWER = bonus.ATTACK_POWER + ap
				table.insert(bonus.notes, string.format("+%d AP (Bladed Armor %d/5)", ap, rk))
			end
		end
	elseif build.class == "WARRIOR" and build.role == "MELEE" then
		local rk = getRank("armoredToTeeth", 3)
		if rk > 0 and armor > 0 then
			local ap = floor((armor / 108) * rk + 0.5)
			if ap > 0 then
				bonus.ATTACK_POWER = bonus.ATTACK_POWER + ap
				table.insert(bonus.notes, string.format("+%d AP (Armored to Teeth %d/3)", ap, rk))
			end
		end
	elseif build.class == "HUNTER" then
		local rk = getRank("carefulAim", 3)
		local intel = stats.INTELLECT or 0
		if rk > 0 and intel > 0 then
			local ap = floor(intel * (rk / 3) + 0.5)
			if ap > 0 then
				bonus.ATTACK_POWER = bonus.ATTACK_POWER + ap
				table.insert(bonus.notes, string.format("+%d AP (Careful Aim %d/3)", ap, rk))
			end
		end
	elseif build.id == "sha_enh" then
		local rk = getRank("mentalDexterity", 3)
		local intel = stats.INTELLECT or 0
		if rk > 0 and intel > 0 then
			local ap = floor(intel * (rk / 3) + 0.5)
			if ap > 0 then
				bonus.ATTACK_POWER = bonus.ATTACK_POWER + ap
				table.insert(bonus.notes, string.format("+%d AP (Mental Dex %d/3)", ap, rk))
			end
		end
	elseif build.class == "WARLOCK" then
		local spi = stats.SPIRIT or 0
		-- Fel Armor is learned at level 62! Don't apply Fel Armor conversion to a Lv 20 Warlock!
		if spi > 0 and (not useRealTalents or lvl >= 62) then
			local rk = getRank("demonicAegis", 3)
			local mult = 0.30 + (rk * 0.03)
			local sp = floor(spi * mult + 0.5)
			if sp > 0 then
				bonus.SPELL_POWER = bonus.SPELL_POWER + sp
				table.insert(bonus.notes, string.format("+%d SP (Fel Armor)", sp))
			end
		end
	elseif build.class == "MAGE" then
		local spi = stats.SPIRIT or 0
		-- Molten Armor is learned at level 62!
		if spi > 0 and (not useRealTalents or lvl >= 62) then
			local cr = floor(spi * 0.35 + 0.5)
			if cr > 0 then
				bonus.CRIT = bonus.CRIT + cr
				table.insert(bonus.notes, string.format("+%d Crit (Molten Armor)", cr))
			end
		end
	elseif build.id == "pri_shad" then
		local rk = getRank("twistedFaith", 5)
		local spi = stats.SPIRIT or 0
		if rk > 0 and spi > 0 then
			local sp = floor(spi * (rk * 0.02) + 0.5)
			if sp > 0 then
				bonus.SPELL_POWER = bonus.SPELL_POWER + sp
				table.insert(bonus.notes, string.format("+%d SP (Twisted Faith %d/5)", sp, rk))
			end
		end
	elseif build.id == "dru_bal" then
		local rk = getRank("impMoonkin", 3)
		local spi = stats.SPIRIT or 0
		if rk > 0 and spi > 0 then
			local sp = floor(spi * (rk * 0.10) + 0.5)
			if sp > 0 then
				bonus.SPELL_POWER = bonus.SPELL_POWER + sp
				table.insert(bonus.notes, string.format("+%d SP (Imp. Moonkin %d/3)", sp, rk))
			end
		end
	elseif build.id == "pal_holy" then
		local rk = getRank("holyGuidance", 5)
		local intel = stats.INTELLECT or 0
		if rk > 0 and intel > 0 then
			local sp = floor(intel * (rk * 0.04) + 0.5)
			if sp > 0 then
				bonus.SPELL_POWER = bonus.SPELL_POWER + sp
				table.insert(bonus.notes, string.format("+%d SP (Holy Guidance %d/5)", sp, rk))
			end
		end
	end

	return bonus
end

-- Check if a build currently has Titan's Grip (Fury Warrior lv 60+ only when actually learned!)
function IS:HasTitansGrip(build, useRealTalents)
	if not build or not build.titansGripSpec then return false end
	if not useRealTalents then return true end
	return (cachedTalents.ranks.titansGrip or 0) > 0
end
