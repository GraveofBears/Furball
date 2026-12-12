-- Furball probe: records which values WoW Forever hides in combat, so features can be tuned.
-- /furball probe  -> takes an out-of-combat snapshot now, then snapshots on your next
-- three cat abilities in combat. /reload (or log out) writes it to SavedVariables.
local _, ns = ...
local Probe = {}
ns.Probe = Probe

local armed = false
local inCombatShots = 0
local eventCounts = {}

local function Describe(ok, v)
    if not ok then return "ERROR: " .. tostring(v) end
    if v == nil then return "nil" end
    if ns.IsSecret(v) then return "SECRET (" .. type(v) .. ")" end
    if type(v) == "table" then
        local parts = {}
        for k, val in pairs(v) do
            if #parts >= 12 then break end
            parts[#parts + 1] = tostring(k) .. "=" .. (ns.IsSecret(val) and "SECRET" or tostring(val))
        end
        return "table{" .. table.concat(parts, ", ") .. "}"
    end
    return type(v) .. ": " .. tostring(v)
end

local function Q(label, fn, ...)
    if type(fn) ~= "function" then return label, "missing function" end
    return label, Describe(pcall(fn, ...))
end

local testFS, testBar
local function WidgetTests(out)
    if not testFS then
        local holder = CreateFrame("Frame", nil, UIParent)
        holder:Hide()
        testFS = holder:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        testBar = CreateFrame("StatusBar", nil, holder)
    end
    local e = ns.RawPower(ns.POWER_ENERGY)
    out["widget FontString:SetText(energy)"] = Describe(pcall(testFS.SetText, testFS, e))
    out["widget StatusBar:SetValue(energy)"] = Describe(pcall(testBar.SetValue, testBar, e))
    out["widget StatusBar:SetValue(combo)"] = Describe(pcall(testBar.SetValue, testBar, ns.RawCombo()))
    out["string.format(energy)"] = Describe(pcall(string.format, "%d", e))
    out["energy >= 50"] = Describe(pcall(function() return e >= 50 end))
end

local function Snapshot(tag, castName)
    local out = { tag = tag, time = ns.Now(), cast = castName, inCombat = ns.InCombat() }
    local shiftID = ns.SpellID("Shifting Power")
    local shredID = ns.SpellID("Shred") or ns.SpellID("Claw")
    local list = {
        { Q("UnitPower energy", UnitPower, "player", 3) },
        { Q("UnitPowerMax energy", UnitPowerMax, "player", 3) },
        { Q("UnitPower mana", UnitPower, "player", 0) },
        { Q("UnitPower combo", UnitPower, "player", ns.POWER_COMBO) },
        { Q("GetComboPoints", GetComboPoints, "player", "target") },
        { Q("UnitGUID target", UnitGUID, "target") },
        { Q("UnitName target", UnitName, "target") },
        { Q("UnitIsDead target", UnitIsDead, "target") },
        { Q("UnitHealth target", UnitHealth, "target") },
        { Q("GetShapeshiftFormID", GetShapeshiftFormID) },
        { Q("UnitAffectingCombat", UnitAffectingCombat, "player") },
        { Q("C_Spell.GetSpellCooldown(Shifting Power)", C_Spell and C_Spell.GetSpellCooldown, shiftID or 0) },
        { Q("C_Spell.GetSpellPowerCost(Shred/Claw)", C_Spell and C_Spell.GetSpellPowerCost, shredID or 0) },
        { Q("C_UnitAuras.GetPlayerAuraBySpellID(Clearcasting)", C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID, 16870) },
        { Q("C_UnitAuras.GetAuraDataByIndex(player,1)", C_UnitAuras and C_UnitAuras.GetAuraDataByIndex, "player", 1, "HELPFUL") },
        { Q("C_UnitAuras.GetAuraDataByIndex(target,1,HARMFUL|PLAYER)", C_UnitAuras and C_UnitAuras.GetAuraDataByIndex, "target", 1, "HARMFUL|PLAYER") },
        { Q("GetCritChance", GetCritChance) },
        { Q("UnitAttackPower", UnitAttackPower, "player") },
        { Q("GetCombatRatingBonus(hit)", GetCombatRatingBonus, CR_HIT_MELEE or 6) },
        { Q("GetHitModifier", GetHitModifier) },
        { Q("GetExpertise", GetExpertise) },
        { Q("GetExpertisePercent", GetExpertisePercent) },
        { Q("UnitThreatSituation", UnitThreatSituation, "player", "target") },
    }
    for _, pair in ipairs(list) do out[pair[1]] = pair[2] end
    WidgetTests(out)
    return out
end

local function ApiPresence()
    local names = {
        "issecretvalue", "UnitPower", "GetComboPoints", "GetShapeshiftFormID", "GetShapeshiftFormInfo",
        "GetSpellInfo", "GetSpellCooldown", "GetItemStats", "GetInventoryItemLink", "GetCombatRating",
        "GetCombatRatingBonus", "GetHitModifier", "GetExpertise", "GetExpertisePercent", "GetCritChance",
        "UnitAttackPower", "UnitStat", "TooltipDataProcessor", "GetSpellDescription",
    }
    local out = {}
    for _, n in ipairs(names) do out[n] = _G[n] ~= nil end
    local ns_ = {
        C_Spell = { "GetSpellInfo", "GetSpellName", "GetSpellCooldown", "GetSpellPowerCost", "GetSpellDescription", "GetSpellTexture" },
        C_Item = { "GetItemStats", "GetItemInfoInstant", "GetItemInfo" },
        C_TooltipInfo = { "GetHyperlink", "GetSpellByID", "GetInventoryItem" },
        C_UnitAuras = { "GetPlayerAuraBySpellID", "GetAuraDataByIndex", "GetAuraDataBySpellName" },
        C_SpellBook = { "GetNumSpellBookSkillLines", "GetSpellBookSkillLineInfo", "GetSpellBookItemInfo" },
        C_Container = { "GetContainerNumSlots", "GetContainerItemLink" },
    }
    for space, fns in pairs(ns_) do
        local t = _G[space]
        for _, fn in ipairs(fns) do out[space .. "." .. fn] = (t and t[fn]) ~= nil end
    end
    return out
end

local function GearDump()
    local out = {}
    for _, slot in ipairs(ns.Gear.SLOT_ORDER) do
        local link = ns.Gear.EquippedLink(slot)
        if link then
            local entry = { link = link }
            local raw = ns.Gear.ApiStats(link)
            if raw then
                entry.api = {}
                for k, v in pairs(raw) do entry.api[k] = ns.IsSecret(v) and "SECRET" or v end
            else
                entry.api = "none"
            end
            entry.parsed = ns.Gear.ItemStats(link)
            entry.ep = ns.Gear.EP(link)
            if slot == 5 or slot == 16 or slot == 1 then entry.tooltip = ns.Gear.TooltipLines(link) end
            out[ns.Gear.SLOT_NAMES[slot]] = entry
        end
    end
    return out
end

function Probe.Start()
    ns.ScanSpellbook()
    local p = {
        version = ns.VERSION,
        date = date and date("%Y-%m-%d %H:%M") or "",
        api = ApiPresence(),
        spells = ns.spells,
        outOfCombat = Snapshot("out of combat"),
        gear = GearDump(),
        stats = ns.Gear.RefreshCharacterStats(),
        combat = {},
        events = eventCounts,
    }
    ns.db.probe = p
    armed = true
    inCombatShots = 0
    wipe(eventCounts)
    ns.Print("Probe armed. Attack a target dummy in Cat Form and use a few abilities (Rake, Shred/Claw, Rip, Shifting Power). Then /reload.")
end

local function Count(event, spellID)
    if not armed then return end
    local key = event
    if spellID then key = key .. " " .. (ns.SpellName(spellID) or tostring(spellID)) end
    eventCounts[key] = (eventCounts[key] or 0) + 1
end

ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, castGUID, spellID)
    if not armed or unit ~= "player" then return end
    local name = ns.SpellName(spellID)
    Count("UNIT_SPELLCAST_SUCCEEDED")
    if not ns.InCombat() or not (name and ns.TRACK[name]) then return end
    inCombatShots = inCombatShots + 1
    local shot = Snapshot("in combat #" .. inCombatShots, name)
    shot["event spellID"] = Describe(true, spellID)
    shot["event castGUID"] = Describe(true, castGUID)
    table.insert(ns.db.probe.combat, shot)
    if inCombatShots >= 3 then
        armed = false
        ns.Print("Probe captured 3 in-combat snapshots. /reload to save it, then tell Claude it's done.")
    end
end)

for _, ev in ipairs({ "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW", "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" }) do
    ns.On(ev, function(event, spellID) Count(event, spellID) end)
end
for _, ev in ipairs({ "UNIT_AURA", "UNIT_POWER_UPDATE", "SPELL_UPDATE_COOLDOWN", "PLAYER_TARGET_CHANGED" }) do
    ns.On(ev, function(event, unit)
        if ev == "UNIT_AURA" or ev == "UNIT_POWER_UPDATE" then
            if unit == "player" then Count(event) end
        else
            Count(event)
        end
    end)
end

ns.Command("probe", function() Probe.Start() end)
