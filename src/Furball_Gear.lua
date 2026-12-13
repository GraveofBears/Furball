-- Furball gear: Pawn-style EP for cat, tooltip lines, equipped/bag review, hit & expertise caps.
local _, ns = ...
local Gear = {}
ns.Gear = Gear

-------------------------------------------------------------------------------
-- Weights (Pawn string)
-------------------------------------------------------------------------------
Gear.weights = {}
Gear.weightsName = "Weights"

function Gear.ParsePawn(str)
    if type(str) ~= "string" then return nil end
    local name = str:match('Pawn:%s*v%d+:%s*"([^"]+)"') or "Custom"
    local weights, count = {}, 0
    for key, val in str:gmatch("([%a]+)%s*=%s*(%-?[%d%.]+)") do
        local n = tonumber(val)
        if n and key ~= "Class" then
            weights[key] = n
            count = count + 1
        end
    end
    if count == 0 then return nil end
    return name, weights, count
end

function Gear.ApplyWeights(str)
    local name, weights, count = Gear.ParsePawn(str)
    if not name then return false, "No stat weights found in that text." end
    Gear.weights, Gear.weightsName = weights, name
    ns.gear.weightsString = str
    ns.gear.weightsName = name
    Gear.ClearCache()
    return true, string.format('Loaded "%s" (%d stats).', name, count)
end

-------------------------------------------------------------------------------
-- Item stats
-------------------------------------------------------------------------------
-- GetItemStats keys -> Pawn stat names
local STAT_KEYS = {
    ITEM_MOD_STRENGTH_SHORT = "Strength",
    ITEM_MOD_AGILITY_SHORT = "Agility",
    ITEM_MOD_INTELLECT_SHORT = "Intellect",
    ITEM_MOD_STAMINA_SHORT = "Stamina",
    ITEM_MOD_SPIRIT_SHORT = "Spirit",
    ITEM_MOD_ATTACK_POWER_SHORT = "Ap",
    ITEM_MOD_MELEE_ATTACK_POWER_SHORT = "Ap",
    ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "FeralAp",
    ITEM_MOD_HIT_RATING_SHORT = "HitRating",
    ITEM_MOD_HIT_MELEE_RATING_SHORT = "HitRating",
    ITEM_MOD_EXPERTISE_RATING_SHORT = "ExpertiseRating",
    ITEM_MOD_CRIT_RATING_SHORT = "CritRating",
    ITEM_MOD_CRIT_MELEE_RATING_SHORT = "CritRating",
    ITEM_MOD_HASTE_RATING_SHORT = "HasteRating",
    ITEM_MOD_HASTE_MELEE_RATING_SHORT = "HasteRating",
    ITEM_MOD_ARMOR_PENETRATION_RATING_SHORT = "ArmorPenetration",
    ITEM_MOD_MANA_REGENERATION_SHORT = "Mp5",
    ITEM_MOD_POWER_REGEN0_SHORT = "Mp5",
    ITEM_MOD_DAMAGE_PER_SECOND_SHORT = "MeleeDps",
    RESISTANCE0_NAME = "Armor",
}

-- Tooltip text fallbacks (used when GetItemStats is missing a stat or returns nothing).
local TEXT_PATTERNS = {
    -- Forever's green "Equip:" lines (percent-based, like the Phase 1 Cat weights)
    { "^Equip: Improves your chance to get a critical strike by (%d+)%%", "CritRating" },
    { "^Equip: Improves your chance to hit by (%d+)%%", "HitRating" },
    { "^Equip: %+(%d+) Attack Power in Cat", "FeralAp" },
    { "^Equip: %+(%d+) Attack Power%.?$", "Ap" },
    { "^%+(%d+) Strength", "Strength" },
    { "^%+(%d+) Agility", "Agility" },
    { "^%+(%d+) Intellect", "Intellect" },
    { "^%+(%d+) Stamina", "Stamina" },
    { "^%+(%d+) Spirit", "Spirit" },
    { "attack power by (%d+) in Cat", "FeralAp" },
    { "^Equip: Increases attack power by (%d+)%.?$", "Ap" },
    { "^%+(%d+) Attack Power", "Ap" },
    { "hit rating by (%d+)", "HitRating" },
    { "^%+(%d+) Hit Rating", "HitRating" },
    { "expertise rating by (%d+)", "ExpertiseRating" },
    { "^%+(%d+) Expertise Rating", "ExpertiseRating" },
    { "critical strike rating by (%d+)", "CritRating" },
    { "^%+(%d+) Critical Strike Rating", "CritRating" },
    { "^%+(%d+) Crit Rating", "CritRating" },
    { "haste rating by (%d+)", "HasteRating" },
    { "^%+(%d+) Haste Rating", "HasteRating" },
    { "armor penetration rating by (%d+)", "ArmorPenetration" },
    { "[Rr]estores (%d+) mana per 5 sec", "Mp5" },
    { "^%+(%d+) [Mm]ana every 5 sec", "Mp5" },
    { "%(([%d%.]+) damage per second%)", "MeleeDps" },
}

-- Left-hand tooltip texts, then right-hand ones (weapon speed lives on the right).
local function TooltipLines(link)
    local out, right = {}, {}
    if not (C_TooltipInfo and C_TooltipInfo.GetHyperlink) then return out, right end
    local ok, data = pcall(C_TooltipInfo.GetHyperlink, link)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return out, right end
    for _, line in ipairs(data.lines) do
        local l = ns.SafeString(line.leftText)
        if l then out[#out + 1] = l end
        local r = ns.SafeString(line.rightText)
        if r then right[#right + 1] = r end
    end
    return out, right
end

-- "Agility +15" style (some enchant texts put the number last).
local STAT_WORDS = { Strength = "Strength", Agility = "Agility", Stamina = "Stamina", Intellect = "Intellect",
    Spirit = "Spirit", ["Attack Power"] = "Ap" }

local function MatchStat(text)
    for _, p in ipairs(TEXT_PATTERNS) do
        local v = text:match(p[1])
        if v then return p[2], tonumber(v) or 0 end
    end
    local word, n = text:match("^([%a ]-) %+(%d+)$")
    if word and STAT_WORDS[word] then return STAT_WORDS[word], tonumber(n) end
end

-- Bonuses EP can't price honestly: only vs some targets, procs, on-use.
local function Unpriced(line)
    if line:find(" against ") then
        local amt, what, who = line:match("%+(%d+) (.-) against (.-)%.?$")
        if amt then return "+" .. amt .. " " .. what:gsub("Attack Power", "AP") .. " vs " .. who end
        return "a bonus vs some targets"
    end
    if line:find("^Chance on hit:") then return "on-hit effect" end
    if line:find("^Use:") then return "on-use effect" end
end
Gear.TooltipLines = TooltipLines

local function ApiStats(link)
    local fn = (C_Item and C_Item.GetItemStats) or GetItemStats
    if not fn then return nil end
    local ok, raw = pcall(fn, link)
    if not ok or type(raw) ~= "table" then return nil end
    return raw
end
Gear.ApiStats = ApiStats

local statCache = {}
local ownedDirty = true
function Gear.ClearCache() wipe(statCache); ownedDirty = true end

-- Returns stats (Pawn stat -> amount) and extra { unpriced = { "Crusader", ... } }.
-- Counts the item's permanent enchant (Options > Gear > Count enchants); temporary
-- ones like sharpening stones aren't counted, they're consumables, not the item.
function Gear.ItemStats(link)
    if not link then return nil end
    local cached = statCache[link]
    if cached then return cached.stats, cached.extra end
    local stats, api, found = {}, {}, false
    local raw = ApiStats(link)
    if raw then
        for key, val in pairs(raw) do
            local stat = STAT_KEYS[key]
            local n = ns.SafeNumber(val)
            if stat and n then
                stats[stat] = (stats[stat] or 0) + n
                api[stat] = stats[stat]
                found = true
            end
        end
    end
    local lefts, rights = TooltipLines(link)
    local speed
    for _, r in ipairs(rights) do speed = speed or tonumber(r:match("^Speed (%d+%.?%d*)")) end
    local fromText, enchant, extra = {}, {}, { unpriced = {} }
    for _, line in ipairs(lefts) do
        local ench = line:match("^Enchanted: (.+)$")
        if ench then
            local stat, v = MatchStat(ench)
            if not stat then
                local dmg = tonumber(ench:match("^%+(%d+) Weapon Damage"))
                if dmg and speed and speed > 0 then stat, v = "MeleeDps", dmg / speed end
            end
            if stat then
                enchant[stat] = (enchant[stat] or 0) + v
            else
                extra.unpriced[#extra.unpriced + 1] = ench
            end
        else
            local stat, v = MatchStat(line)
            if stat then
                fromText[stat] = (fromText[stat] or 0) + v
            else
                local u = Unpriced(line)
                if u then extra.unpriced[#extra.unpriced + 1] = u end
            end
        end
    end
    -- Fill anything the API did not report from the tooltip text.
    for stat, val in pairs(fromText) do
        if stats[stat] == nil then
            stats[stat] = val
            found = true
        end
    end
    if not (ns.gear and ns.gear.countEnchants == false) then
        for stat, e in pairs(enchant) do
            -- Some clients already include the enchant in the item's stats: don't count it twice.
            local already
            if api[stat] and fromText[stat] then
                already = api[stat] >= fromText[stat] + e - 0.01
            elseif api[stat] then
                already = math.abs(api[stat] - e) < 0.01   -- no base stat: the API total is the enchant
            end
            if not already then
                stats[stat] = (stats[stat] or 0) + e
                found = true
            end
        end
    end
    if not found then return nil end
    statCache[link] = { stats = stats, extra = extra }
    return stats, extra
end

-------------------------------------------------------------------------------
-- Character stats and caps (readable out of combat)
-------------------------------------------------------------------------------
local CR_HIT_MELEE = CR_HIT_MELEE or 6
local CR_CRIT_MELEE = CR_CRIT_MELEE or 9
local CR_HASTE_MELEE = CR_HASTE_MELEE or 18
local CR_EXPERTISE = CR_EXPERTISE or 24

local function N(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if not ok then return nil end
    return ns.SafeNumber(a), ns.SafeNumber(b), ns.SafeNumber(c)
end

Gear.stats = {}
function Gear.RefreshCharacterStats()
    if ns.InCombat() then return Gear.stats end
    local s = {}
    s.hitRating = N(GetCombatRating, CR_HIT_MELEE)
    local hitBonus = N(GetCombatRatingBonus, CR_HIT_MELEE)
    local hitMod = N(GetHitModifier)
    if hitBonus or hitMod then s.hit = (hitBonus or 0) + (hitMod or 0) end
    s.expertise = N(GetExpertise)
    s.expertiseRating = N(GetCombatRating, CR_EXPERTISE)
    s.expertisePct = N(GetExpertisePercent)
    if not s.expertisePct and s.expertise then s.expertisePct = s.expertise * 0.25 end
    s.crit = N(GetCritChance)
    s.critRating = N(GetCombatRating, CR_CRIT_MELEE)
    s.hasteRating = N(GetCombatRating, CR_HASTE_MELEE)
    local base, pos, neg = N(UnitAttackPower, "player")
    if base then s.ap = base + (pos or 0) + (neg or 0) end
    s.agility = select(2, N(UnitStat, "player", 2)) or N(UnitStat, "player", 2)
    s.strength = select(2, N(UnitStat, "player", 1)) or N(UnitStat, "player", 1)
    Gear.stats = s
    return s
end

function Gear.HitCapped()
    local s, cap = Gear.stats, tonumber(ns.gear.hitCap) or 0
    return cap > 0 and s.hit ~= nil and s.hit >= cap
end

function Gear.ExpertiseCapped()
    local s, cap = Gear.stats, tonumber(ns.gear.expertiseCap) or 0
    return cap > 0 and s.expertisePct ~= nil and s.expertisePct >= cap
end

-- Weight in use for a stat (capped stats count as zero).
function Gear.Weight(stat)
    if stat == "HitRating" and Gear.HitCapped() then return 0 end
    if stat == "ExpertiseRating" and Gear.ExpertiseCapped() then return 0 end
    return Gear.weights[stat] or 0
end

-- Stats under this weight (Intellect, Mp5...) don't make an item "cat gear".
Gear.MIN_CAT_WEIGHT = 0.15

function Gear.CatEP(link)
    local stats = Gear.ItemStats(link)
    if not stats then return 0 end
    local ep = 0
    for stat, val in pairs(stats) do
        if (Gear.weights[stat] or 0) >= Gear.MIN_CAT_WEIGHT then ep = ep + val * Gear.Weight(stat) end
    end
    return ep
end

function Gear.EP(link)
    local stats = Gear.ItemStats(link)
    if not stats then return nil end
    local ep = 0
    for stat, val in pairs(stats) do ep = ep + val * Gear.Weight(stat) end
    return ep
end

Gear.STAT_LABELS = {
    Agility = "Agility", Strength = "Strength", Ap = "Attack Power", FeralAp = "Feral AP",
    HitRating = "Hit", ExpertiseRating = "Expertise", CritRating = "Crit", HasteRating = "Haste",
    ArmorPenetration = "Armor Pen", MeleeDps = "Weapon DPS", Intellect = "Intellect", Mp5 = "Mp5",
    Stamina = "Stamina", Spirit = "Spirit", Armor = "Armor",
}
-- Order used when listing stats.
Gear.STAT_ORDER = { "Agility", "Strength", "Ap", "FeralAp", "HitRating", "ExpertiseRating", "CritRating",
    "HasteRating", "ArmorPenetration", "MeleeDps", "Intellect", "Mp5", "Stamina" }

-------------------------------------------------------------------------------
-- Slots and druid usability
-------------------------------------------------------------------------------
local LOC_SLOTS = {
    INVTYPE_HEAD = { 1 }, INVTYPE_NECK = { 2 }, INVTYPE_SHOULDER = { 3 },
    INVTYPE_CHEST = { 5 }, INVTYPE_ROBE = { 5 }, INVTYPE_WAIST = { 6 },
    INVTYPE_LEGS = { 7 }, INVTYPE_FEET = { 8 }, INVTYPE_WRIST = { 9 },
    INVTYPE_HAND = { 10 }, INVTYPE_FINGER = { 11, 12 }, INVTYPE_TRINKET = { 13, 14 },
    INVTYPE_CLOAK = { 15 }, INVTYPE_WEAPON = { 16 }, INVTYPE_WEAPONMAINHAND = { 16 },
    INVTYPE_2HWEAPON = { 16 }, INVTYPE_HOLDABLE = { 17 }, INVTYPE_WEAPONOFFHAND = { 17 },
    INVTYPE_RELIC = { 18 }, INVTYPE_RANGED = { 18 },
}
Gear.SLOT_NAMES = {
    [1] = "Head", [2] = "Neck", [3] = "Shoulder", [5] = "Chest", [6] = "Waist", [7] = "Legs",
    [8] = "Feet", [9] = "Wrist", [10] = "Hands", [11] = "Ring 1", [12] = "Ring 2",
    [13] = "Trinket 1", [14] = "Trinket 2", [15] = "Back", [16] = "Main Hand", [17] = "Off Hand",
    [18] = "Idol",
}
Gear.SLOT_ORDER = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }

-- Druids: cloth, leather, misc, idols; staves, maces, daggers, fist weapons, polearms.
local DRUID_ARMOR = { [0] = true, [1] = true, [2] = true, [8] = true, [11] = true }
local DRUID_WEAPON = { [4] = true, [5] = true, [6] = true, [10] = true, [13] = true, [15] = true }

local function ItemInfo(link)
    local fn = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if not fn then return nil end
    local ok, _, _, _, equipLoc, _, classID, subclassID = pcall(fn, link)
    if not ok then return nil end
    return equipLoc, classID, subclassID
end

function Gear.UsableByDruid(link)
    local equipLoc, classID, subclassID = ItemInfo(link)
    if not equipLoc or equipLoc == "" then return false end
    if classID == 4 then return DRUID_ARMOR[subclassID] == true end
    if classID == 2 then return DRUID_WEAPON[subclassID] == true end
    return LOC_SLOTS[equipLoc] ~= nil
end

local function EquippedLink(slot)
    if not GetInventoryItemLink then return nil end
    local ok, link = pcall(GetInventoryItemLink, "player", slot)
    return ok and ns.SafeString(link) or nil
end
Gear.EquippedLink = EquippedLink

-- EP of what you have equipped in the slot(s) this item would replace.
-- Returns equippedEP, slotLabel (nil when the item doesn't go in a slot).
function Gear.CompareTarget(link)
    local equipLoc = ItemInfo(link)
    local slots = equipLoc and LOC_SLOTS[equipLoc]
    if not slots then return nil end
    if equipLoc == "INVTYPE_2HWEAPON" then
        local mh, oh = EquippedLink(16), EquippedLink(17)
        if mh == link then return Gear.EP(link) or 0, "equipped" end
        return (mh and Gear.EP(mh) or 0) + (oh and Gear.EP(oh) or 0), "Main Hand + Off Hand", { mh, oh }
    end
    if #slots == 2 then
        local a, b = EquippedLink(slots[1]), EquippedLink(slots[2])
        if a == link or b == link then return Gear.EP(link) or 0, "equipped" end
        local ea, eb = a and Gear.EP(a) or 0, b and Gear.EP(b) or 0
        if ea <= eb then return ea, Gear.SLOT_NAMES[slots[1]], { a } end
        return eb, Gear.SLOT_NAMES[slots[2]], { b }
    end
    local cur = EquippedLink(slots[1])
    if equipLoc == "INVTYPE_HOLDABLE" or equipLoc == "INVTYPE_WEAPONOFFHAND" then
        local mh = EquippedLink(16)
        if mh and select(1, ItemInfo(mh)) == "INVTYPE_2HWEAPON" then
            return nil   -- off-hand vs a two-hander isn't a fair comparison
        end
    end
    if cur == link then return Gear.EP(link) or 0, "equipped" end
    return cur and Gear.EP(cur) or 0, Gear.SLOT_NAMES[slots[1]], { cur }
end

-- Total EP of everything you're wearing (for the % upgrade figure).
function Gear.TotalEquippedEP()
    local total = 0
    for _, slot in ipairs(Gear.SLOT_ORDER) do
        local l = EquippedLink(slot)
        if l then total = total + (Gear.EP(l) or 0) end
    end
    return total
end

-- Crit and hit on Forever items are percents ("+1% crit"), like the Phase 1 Cat weights.
Gear.PERCENT_STATS = { CritRating = true, HitRating = true }

-- "+3", "+1.5" (weapon DPS) or "+1%"
function Gear.FormatStat(stat, d)
    if stat == "MeleeDps" then return string.format("%+.1f", d) end
    local v = math.floor(d + 0.5)   -- rounds -13 to -13 (not -14)
    if Gear.PERCENT_STATS[stat] then return string.format("%+d%%", v) end
    return string.format("%+d", v)
end

-- Stat changes (new item minus the equipped item(s)), only stats cat cares about:
-- a list of { stat, change } in STAT_ORDER.
function Gear.StatDiffList(link, oldLinks)
    local diff = {}
    for stat, v in pairs(Gear.ItemStats(link) or {}) do diff[stat] = (diff[stat] or 0) + v end
    for _, ol in ipairs(oldLinks or {}) do
        for stat, v in pairs(Gear.ItemStats(ol) or {}) do diff[stat] = (diff[stat] or 0) - v end
    end
    local list = {}
    for _, stat in ipairs(Gear.STAT_ORDER) do
        local d = diff[stat]
        local small = (stat == "MeleeDps") and 0.05 or 0.5
        if d and math.abs(d) >= small and (Gear.weights[stat] or 0) >= Gear.MIN_CAT_WEIGHT then
            list[#list + 1] = { stat, d }
        end
    end
    return list
end

function Gear.StatDiff(link, oldLinks)
    local parts = {}
    for _, e in ipairs(Gear.StatDiffList(link, oldLinks)) do
        parts[#parts + 1] = string.format("|cff%s%s %s|r", e[2] > 0 and "66ff99" or "ff6655",
            Gear.FormatStat(e[1], e[2]), Gear.STAT_LABELS[e[1]] or e[1])
    end
    return table.concat(parts, ", ")
end

-------------------------------------------------------------------------------
-- Best you own, per kind of slot (bags + equipped), for the tooltip's bar
-------------------------------------------------------------------------------
local GROUPS = { INVTYPE_ROBE = "INVTYPE_CHEST", INVTYPE_WEAPON = "MH", INVTYPE_WEAPONMAINHAND = "MH",
    INVTYPE_HOLDABLE = "OH", INVTYPE_WEAPONOFFHAND = "OH" }
local ownedBest = {}

local function ForEachBagLink(fn)
    if not (C_Container and C_Container.GetContainerNumSlots) then return end
    for bag = 0, 4 do
        local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (ok and n or 0) do
            local link = ns.SafeString(C_Container.GetContainerItemLink(bag, slot))
            if link then fn(link) end
        end
    end
end

local function RefreshOwned()
    wipe(ownedBest)
    local function consider(link)
        if not link or not Gear.UsableByDruid(link) then return end
        local loc = ItemInfo(link)
        if not loc or not LOC_SLOTS[loc] then return end
        local ep = Gear.EP(link)
        if not ep then return end
        local g = GROUPS[loc] or loc
        if not ownedBest[g] or ep > ownedBest[g] then ownedBest[g] = ep end
    end
    for _, slot in ipairs(Gear.SLOT_ORDER) do consider(EquippedLink(slot)) end
    ForEachBagLink(consider)
    ownedDirty = false
end

-- Highest EP you own for this item's kind of slot (nil if none).
function Gear.BestOwned(link)
    if ownedDirty then RefreshOwned() end
    local loc = ItemInfo(link)
    return loc and ownedBest[GROUPS[loc] or loc] or nil
end
function Gear.OwnedChanged() ownedDirty = true end

-------------------------------------------------------------------------------
-- Tooltip: a framed comparison box drawn around Furball's own tooltip lines
-------------------------------------------------------------------------------
local C_GREEN, C_RED, C_GREY, C_GOLD, C_COPPER = "66ff99", "ff6655", "8e93a2", "ffc34d", "ffae49"
local ARROW = "Interface\\AddOns\\Furball\\Media\\Shapes\\arrow"

local function Hex(h) return tonumber(h:sub(1, 2), 16), tonumber(h:sub(3, 4), 16), tonumber(h:sub(5, 6), 16) end
local function Arrow(up, hex)
    local r, g, b = Hex(hex)
    return string.format("|T%s:12:12:0:0:64:64:0:64:%s:%d:%d:%d|t", ARROW, up and "0:64" or "64:0", r, g, b)
end
local function Logo()
    local logo = ns.LOGO or "Interface\\AddOns\\Furball\\Media\\logo"
    return string.format("|T%s:15:15:0:0:64:64:0:64:0:64:255:174:73|t", logo)
end
local function ItemName(link) return link and link:match("%[(.-)%]") end

-- Frame drawn over the box lines: a thin copper border, a verdict-colored edge, and the bar.
local decor = setmetatable({}, { __mode = "k" })
local function Decor(tooltip)
    local d = decor[tooltip]
    if d then return d end
    d = CreateFrame("Frame", nil, tooltip)
    d:SetFrameLevel((tooltip:GetFrameLevel() or 1) + 1)
    local function Edge(layer)
        local t = d:CreateTexture(nil, layer or "OVERLAY")
        t:SetColorTexture(1, 0.68, 0.29, 0.45)
        return t
    end
    d.top, d.bottom, d.left, d.right = Edge(), Edge(), Edge(), Edge()
    d.top:SetPoint("TOPLEFT"); d.top:SetPoint("TOPRIGHT"); d.top:SetHeight(1)
    d.bottom:SetPoint("BOTTOMLEFT"); d.bottom:SetPoint("BOTTOMRIGHT"); d.bottom:SetHeight(1)
    d.left:SetPoint("TOPLEFT"); d.left:SetPoint("BOTTOMLEFT"); d.left:SetWidth(1)
    d.right:SetPoint("TOPRIGHT"); d.right:SetPoint("BOTTOMRIGHT"); d.right:SetWidth(1)
    d.accent = d:CreateTexture(nil, "OVERLAY")
    d.accent:SetPoint("TOPLEFT", 1, -1); d.accent:SetPoint("BOTTOMLEFT", 1, 1); d.accent:SetWidth(2)
    -- A faint warm wash; additive, so the tooltip text underneath stays crisp.
    d.tint = d:CreateTexture(nil, "BACKGROUND")
    d.tint:SetAllPoints()
    d.tint:SetColorTexture(1, 0.6, 0.2, 0.07)
    if d.tint.SetBlendMode then d.tint:SetBlendMode("ADD") end
    d.bar = CreateFrame("StatusBar", nil, d)
    d.bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
    d.bar:SetMinMaxValues(0, 1)
    d.barBg = d.bar:CreateTexture(nil, "BACKGROUND")
    d.barBg:SetAllPoints()
    d.barBg:SetColorTexture(0, 0, 0, 0.55)
    local function HideIt() d:Hide() end
    pcall(tooltip.HookScript, tooltip, "OnTooltipCleared", HideIt)
    pcall(tooltip.HookScript, tooltip, "OnHide", HideIt)
    decor[tooltip] = d
    return d
end

local function DrawBox(tooltip, first, last, barLine, pct, accentHex, barHex)
    local name = tooltip.GetName and tooltip:GetName()
    if not name then return end
    local L1, R1, Ln = _G[name .. "TextLeft" .. first], _G[name .. "TextRight" .. first], _G[name .. "TextLeft" .. last]
    if not (L1 and R1 and Ln) then return end
    local d = Decor(tooltip)
    d:ClearAllPoints()
    d:SetPoint("TOPLEFT", L1, "TOPLEFT", -5, 4)
    d:SetPoint("TOPRIGHT", R1, "TOPRIGHT", 5, 4)
    d:SetPoint("BOTTOMLEFT", Ln, "BOTTOMLEFT", -5, -4)
    local r, g, b = Hex(accentHex)
    d.accent:SetColorTexture(r / 255, g / 255, b / 255, 0.9)
    local Lb, Rb = barLine and _G[name .. "TextLeft" .. barLine], barLine and _G[name .. "TextRight" .. barLine]
    if Lb and Rb and pct then
        d.bar:ClearAllPoints()
        d.bar:SetPoint("LEFT", Lb, "LEFT", 1, 0)
        d.bar:SetPoint("RIGHT", Rb, "LEFT", -10, 0)
        d.bar:SetHeight(6)
        local br, bg, bb = Hex(barHex)
        d.bar:SetStatusBarColor(br / 255, bg / 255, bb / 255, 1)
        d.bar:SetValue(math.max(0.02, math.min(1, pct)))
        d.bar:Show()
    else
        d.bar:Hide()
    end
    d:Show()
end

local function OnTooltipItem(tooltip)
    local G = ns.gear
    if not G or not G.tooltip then return end
    if G.tooltipShiftOnly and not (IsShiftKeyDown and IsShiftKeyDown()) then return end
    if not tooltip or not tooltip.GetItem then return end
    local ok, _, link = pcall(tooltip.GetItem, tooltip)
    link = ok and ns.SafeString(link)
    if not link then return end
    local equipLoc = ItemInfo(link)
    if not equipLoc or not LOC_SLOTS[equipLoc] then return end
    local tag = G.tooltipLabel ~= false and "|cffff8c24Furball|r " or ""
    if not Gear.UsableByDruid(link) then
        if G.tooltipNotCat ~= false then tooltip:AddLine(tag .. "|cff8e93a2Druids can't use this.|r") end
        return
    end
    local ep = Gear.EP(link)
    if not ep then return end
    if Gear.CatEP(link) < 0.5 then
        if G.tooltipNotCat ~= false then tooltip:AddLine(tag .. "|cff8e93a2Not cat gear.|r") end
        return
    end
    local cur, label, oldLinks = nil, nil, nil
    if G.tooltipUpgrade then cur, label, oldLinks = Gear.CompareTarget(link) end
    local d = (cur and label ~= "equipped") and (ep - cur) or nil
    local total = Gear.TotalEquippedEP()
    local pct = (d and G.tooltipPct ~= false and total > 0) and (d / total * 100) or nil

    if G.tooltipCompact then
        local line
        if label == "equipped" then
            line = string.format("|cffffc34dCat %.1f|r |cff8e93a2(worn)|r", ep)
        elseif d and math.abs(d) < 0.05 then
            line = string.format("|cffffc34dCat %.1f|r |cff8e93a2=|r", ep)
        elseif d then
            local p = pct and string.format(" (%+.1f%%)", pct) or ""
            line = d > 0 and string.format("|cff66ff99Cat +%.1f%s|r", d, p) or string.format("|cffff6655Cat %.1f%s|r", d, p)
        else
            line = string.format("|cffffc34dCat %.1f|r", ep)
        end
        tooltip:AddLine(tag .. line)
        return
    end

    -- Header: verdict on the left, this item's EP on the right.
    local verdict, accent
    if label == "equipped" then verdict, accent = "|cffffc34dYou're wearing this|r", C_GOLD
    elseif d and d >= 0.05 then verdict, accent = "|cff66ff99CAT UPGRADE|r", C_GREEN
    elseif d and d <= -0.05 then verdict, accent = "|cffff6655Cat downgrade|r", C_RED
    else verdict, accent = "|cffffc34dCat gear|r", C_GOLD end
    -- A blank line first, so the box doesn't sit right under the price lines.
    tooltip:AddLine(" ")
    local first = tooltip:NumLines() + 1
    local brand = G.tooltipLabel ~= false and "|cffffae49Furball|r  " or ""
    tooltip:AddDoubleLine(Logo() .. " " .. brand .. verdict, string.format("|cffffffff%.1f|r |cff8e93a2EP|r", ep))

    -- Change vs what you're wearing.
    if d then
        local names = {}
        for _, ol in ipairs(oldLinks or {}) do names[#names + 1] = ItemName(ol) end
        local vs = #names > 0 and ("vs " .. table.concat(names, " + ")) or ("vs empty " .. (label or "slot"))
        local left
        if math.abs(d) < 0.05 then
            left = "|cffffc34dSame EP|r"
        else
            local hex = d > 0 and C_GREEN or C_RED
            left = Arrow(d > 0, hex) .. string.format(" |cff%s%+.1f EP%s|r", hex, d,
                pct and string.format("  (%+.1f%%)", pct) or "")
        end
        tooltip:AddDoubleLine(left, "|cff8e93a2" .. vs .. "|r")
    end

    -- How it ranks against the best you own for this kind of slot.
    local barLine, barPct, barHex
    if G.tooltipRank ~= false then
        local best = math.max(Gear.BestOwned(link) or 0, cur or 0)
        local text
        if best <= 0 or ep > best + 0.05 then
            text, barPct, barHex = "|cff66ff99Beats all you own|r", 1, C_GREEN
        elseif ep >= best - 0.05 then
            text, barPct, barHex = "|cff66ff99Your best|r", 1, C_GREEN
        else
            barPct, barHex = ep / best, C_COPPER
            text = string.format("|cffd8d4cc%d%% of your best|r", math.floor(barPct * 100 + 0.5))
        end
        tooltip:AddDoubleLine(" ", text)
        barLine = tooltip:NumLines()
    end

    -- Stat changes, one per line.
    if d and G.tooltipDiff ~= false then
        for _, e in ipairs(Gear.StatDiffList(link, oldLinks)) do
            local stat, v = e[1], e[2]
            local name = Gear.STAT_LABELS[stat] or stat
            if Gear.PERCENT_STATS[stat] then name = name .. " chance" end
            tooltip:AddDoubleLine("    |cffd8d4cc" .. name .. "|r",
                "|cff" .. (v > 0 and C_GREEN or C_RED) .. Gear.FormatStat(stat, v) .. "|r")
        end
    end

    -- What EP can't price, from this item and the one it replaces.
    local notes = {}
    local _, extra = Gear.ItemStats(link)
    for _, u in ipairs(extra and extra.unpriced or {}) do notes[#notes + 1] = u end
    if d then
        for _, ol in ipairs(oldLinks or {}) do
            local _, ex = Gear.ItemStats(ol)
            for _, u in ipairs(ex and ex.unpriced or {}) do notes[#notes + 1] = u .. " (worn)" end
        end
    end
    if #notes > 0 then
        tooltip:AddLine("|cff8e93a2Not counted: " .. table.concat(notes, ", ") .. "|r", 1, 1, 1, true)
    end
    if Gear.HitCapped() and (Gear.ItemStats(link) or {}).HitRating then
        tooltip:AddLine("|cff8e93a2You're hit capped, so hit here counts as 0.|r", 1, 1, 1, true)
    end

    DrawBox(tooltip, first, tooltip:NumLines(), barLine, barPct, accent, barHex)
end

local hooked = false
local function HookTooltips()
    if hooked then return end
    hooked = true
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tooltip)
            pcall(OnTooltipItem, tooltip)
        end)
    elseif GameTooltip and GameTooltip.HookScript then
        for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
            if tt then pcall(tt.HookScript, tt, "OnTooltipSetItem", function(self) pcall(OnTooltipItem, self) end) end
        end
    end
end

-------------------------------------------------------------------------------
-- Gear report (equipped + bag upgrades)
-------------------------------------------------------------------------------
local function BagUpgrades()
    local ups = {}
    if not (C_Container and C_Container.GetContainerNumSlots) then return ups end
    for bag = 0, 4 do
        local ok, n = pcall(C_Container.GetContainerNumSlots, bag)
        for slot = 1, (ok and n or 0) do
            local link = ns.SafeString(C_Container.GetContainerItemLink(bag, slot))
            if link and Gear.UsableByDruid(link) then
                local ep = Gear.EP(link)
                local cur, label = Gear.CompareTarget(link)
                if ep and cur and label ~= "equipped" and ep - cur > 0.05 then
                    ups[#ups + 1] = { link = link, gain = ep - cur, label = label }
                end
            end
        end
    end
    table.sort(ups, function(a, b) return a.gain > b.gain end)
    return ups
end

function Gear.BuildReport()
    Gear.RefreshCharacterStats()
    local L = {}
    local function add(t) L[#L + 1] = t end
    local s = Gear.stats
    add(string.format("|cffffc34dTHE CATWALK|r    |cff8e93a2Weights:|r |cffffffff%s|r", Gear.weightsName))
    add("|cff3d414d----------------------------------------------------------------------|r")

    local hitCap, expCap = tonumber(ns.gear.hitCap) or 0, tonumber(ns.gear.expertiseCap) or 0
    local function capLine(label, val, cap, extra)
        if not val then return "  " .. label .. "  |cff8e93a2hidden right now (leave combat)|r" end
        local color = (cap > 0 and val >= cap) and "66ff99" or "ffd24d"
        local need = (cap > 0 and val < cap) and string.format("  |cffff9966%.2f%% under cap|r", cap - val) or (cap > 0 and "  |cff66ff99capped|r" or "")
        return string.format("  %s |cff%s%.2f%%|r / %.1f%%%s%s", label, color, val, cap, need, extra or "")
    end
    add("|cff66ccffCAPS|r")
    add(capLine("Hit      ", s.hit, hitCap, s.hitRating and string.format("   |cff8e93a2(%d rating)|r", s.hitRating) or ""))
    add(capLine("Expertise", s.expertisePct, expCap, s.expertise and string.format("   |cff8e93a2(%d expertise)|r", s.expertise) or ""))
    add(string.format("  Crit |cffffffff%s|r    AP |cffffffff%s|r    Agility |cffffffff%s|r    Strength |cffffffff%s|r",
        s.crit and string.format("%.2f%%", s.crit) or "-", s.ap or "-", s.agility or "-", s.strength or "-"))
    add("")

    -- What a point of each stat is worth to you right now (caps applied).
    add("|cffffc34dWHAT TO LOOK FOR NEXT|r  |cff8e93a2(EP per point, best first)|r")
    local rank = {}
    for _, stat in ipairs(Gear.STAT_ORDER) do
        local base = Gear.weights[stat] or 0
        if base > 0 then rank[#rank + 1] = { stat = stat, w = Gear.Weight(stat), base = base } end
    end
    table.sort(rank, function(a, b) return a.w > b.w end)
    local line = {}
    for i, r in ipairs(rank) do
        local txt
        if r.w == 0 and r.base > 0 then
            txt = string.format("|cff8e93a2%s 0 (capped)|r", Gear.STAT_LABELS[r.stat])
        else
            txt = string.format("%s%s|r |cffffffff%.2f|r", i <= 3 and "|cff66ff99" or "|cffd8dbe2", Gear.STAT_LABELS[r.stat], r.w)
        end
        line[#line + 1] = txt
        if #line == 4 then add("  " .. table.concat(line, "   ")); line = {} end
    end
    if #line > 0 then add("  " .. table.concat(line, "   ")) end
    add("")

    add("|cffffc34dEQUIPPED|r")
    local total = 0
    for _, slot in ipairs(Gear.SLOT_ORDER) do
        local link = EquippedLink(slot)
        if link then
            local ep = Gear.EP(link)
            total = total + (ep or 0)
            add(string.format("  |cff8e93a2%-10s|r %s  |cffffc34d%s|r", Gear.SLOT_NAMES[slot], link, ep and string.format("%.1f", ep) or "?"))
        else
            add(string.format("  |cff8e93a2%-10s|r |cff6e7382empty|r", Gear.SLOT_NAMES[slot]))
        end
    end
    add(string.format("  |cffffffffTotal EP %.1f|r", total))
    add("")

    add("|cff66ff99UPGRADES IN YOUR BAGS|r")
    local ups = BagUpgrades()
    if #ups == 0 then
        add("  |cff8e93a2None found. Hover items anywhere to see their EP and gain.|r")
    else
        for i = 1, math.min(8, #ups) do
            add(string.format("  |cff66ff99+%.1f|r  %s  |cff8e93a2(replaces %s)|r", ups[i].gain, ups[i].link, ups[i].label))
        end
    end
    add("")
    add("|cff6e7382EP = item stats x weights. Stats you're capped on count as 0. Set-bonus and on-use effects aren't counted.|r")
    return table.concat(L, "\n")
end

-------------------------------------------------------------------------------
-- Events / setup
-------------------------------------------------------------------------------
ns.OnProfile(function()
    local ok = Gear.ApplyWeights(ns.gear.weightsString or FurballConfig.defaultWeightsString)
    if not ok then Gear.ApplyWeights(FurballConfig.defaultWeightsString) end
    if Gear.onUpdate then Gear.onUpdate() end
end)

ns.OnReady(function()
    local ok = Gear.ApplyWeights(ns.gear.weightsString or FurballConfig.defaultWeightsString)
    if not ok then Gear.ApplyWeights(FurballConfig.defaultWeightsString) end
    HookTooltips()
end)

local function StatsChanged()
    if ns.InCombat() then return end
    local wasHit, wasExp = Gear.HitCapped(), Gear.ExpertiseCapped()
    Gear.RefreshCharacterStats()
    if wasHit ~= Gear.HitCapped() or wasExp ~= Gear.ExpertiseCapped() then Gear.ClearCache() end
    if Gear.onUpdate then Gear.onUpdate() end
end
ns.On("PLAYER_ENTERING_WORLD", StatsChanged)
ns.On("PLAYER_EQUIPMENT_CHANGED", StatsChanged)
ns.On("UNIT_STATS", function(_, unit) if unit == "player" then StatsChanged() end end)
ns.On("PLAYER_REGEN_ENABLED", StatsChanged)
ns.On("GET_ITEM_INFO_RECEIVED", function() Gear.ClearCache() end)
ns.On("BAG_UPDATE_DELAYED", function() Gear.OwnedChanged() end)
ns.On("PLAYER_EQUIPMENT_CHANGED", function() Gear.OwnedChanged() end)

ns.Command("gear", function() if ns.ShowReport then ns.ShowReport("gear") end end, "Gear review: EP, caps, bag upgrades")
