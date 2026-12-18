-- Furball core: saved settings, events, secret-safe helpers, spell cache.
-- WoW Forever hides many values while you are in combat ("secret" values).
-- Everything here reads them defensively: a secret or missing value comes back as nil.
local ADDON, ns = ...
ns.ADDON = ADDON
ns.VERSION = (FurballConfig and FurballConfig.version) or "1.0.3"

-------------------------------------------------------------------------------
-- Secret-safe helpers
-------------------------------------------------------------------------------
local issecretvalue = issecretvalue

function ns.IsSecret(v)
    return (issecretvalue and issecretvalue(v)) and true or false
end

function ns.SafeNumber(v)
    if type(v) ~= "number" or ns.IsSecret(v) then return nil end
    return v
end

function ns.SafeString(v)
    if type(v) ~= "string" or ns.IsSecret(v) then return nil end
    return v
end

-- Calls fn safely; returns ok, results...
function ns.Try(fn, ...)
    if type(fn) ~= "function" then return false end
    return pcall(fn, ...)
end

function ns.Now()
    return GetTime and GetTime() or 0
end

function ns.InCombat()
    if InCombatLockdown and InCombatLockdown() then return true end
    return (UnitAffectingCombat and UnitAffectingCombat("player")) and true or false
end

function ns.Print(msg)
    print("|cff33ff99Furball|r " .. tostring(msg))
end

local function CopyDefaults(src, dst)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            CopyDefaults(v, dst[k])
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end
ns.CopyDefaults = CopyDefaults

-------------------------------------------------------------------------------
-- Power / form readers
-------------------------------------------------------------------------------
local POWER_MANA, POWER_ENERGY = 0, 3
local POWER_RAGE = (Enum and Enum.PowerType and Enum.PowerType.Rage) or 1
ns.POWER_RAGE = POWER_RAGE
local POWER_COMBO = (Enum and Enum.PowerType and Enum.PowerType.ComboPoints) or 4
ns.POWER_MANA, ns.POWER_ENERGY, ns.POWER_COMBO = POWER_MANA, POWER_ENERGY, POWER_COMBO

-- Raw value, may be secret. Only hand it to widgets (StatusBar:SetValue, FontString:SetText).
function ns.RawPower(powerType)
    if not UnitPower then return nil end
    local ok, v = pcall(UnitPower, "player", powerType)
    if ok then return v end
    return nil
end

function ns.RawPowerMax(powerType)
    if not UnitPowerMax then return nil end
    local ok, v = pcall(UnitPowerMax, "player", powerType)
    if ok then return v end
    return nil
end

-- Plain number or nil when hidden.
function ns.Power(powerType) return ns.SafeNumber(ns.RawPower(powerType)) end
function ns.PowerMax(powerType) return ns.SafeNumber(ns.RawPowerMax(powerType)) end

ns.maxEnergy = 100
function ns.MaxEnergy()
    local m = ns.PowerMax(POWER_ENERGY)
    if m and m > 0 then ns.maxEnergy = m end
    return ns.maxEnergy
end

-------------------------------------------------------------------------------
-- Combo points belong to the mob you built them on. The game's player-side count only
-- resets once you hit something else, so right after a target switch it still holds the
-- old mob's points. Furball remembers which target your last combo point ability hit and
-- shows 0 on any other target, and on friendlies or no target at all.
-------------------------------------------------------------------------------
local cpTargetGen, cpOwner, cpLastTarget = 0, nil, nil

local function Bool(fn, ...)
    if not fn then return nil end
    local ok, v = pcall(fn, ...)
    if ok and type(v) == "boolean" and not ns.IsSecret(v) then return v end
    return nil
end

local function TargetGUID()
    if not UnitGUID then return nil end
    local ok, guid = pcall(UnitGUID, "target")
    return ok and ns.SafeString(guid) or nil
end

-- Which target this is: the switch count (always known) plus its GUID when readable
-- (GUIDs can be hidden in combat, so the count is what holds within one targeting).
local function CurrentTarget()
    if Bool(UnitExists, "target") == false then return nil end
    return { gen = cpTargetGen, guid = TargetGUID() }
end

-- false when your combo points can't be on the current target.
function ns.ComboOnTarget()
    if Bool(UnitExists, "target") == false then return false end
    if Bool(UnitCanAttack, "player", "target") == false then return false end
    if cpOwner == nil then return true end   -- not seen yet: trust the game
    if cpOwner.gen == cpTargetGen then return true end
    local guid = TargetGUID()
    return (guid ~= nil and cpOwner.guid ~= nil and guid == cpOwner.guid) or false
end

function ns.RawCombo()
    if not ns.ComboOnTarget() then return 0 end
    local v = ns.RawPower(POWER_COMBO)
    if v ~= nil then return v end
    if GetComboPoints then
        local ok, c = pcall(GetComboPoints, "player", "target")
        if ok then return c end
    end
    return nil
end

function ns.Combo() return ns.SafeNumber(ns.RawCombo()) end

local CAT_FORM_SPELL = 768
function ns.IsCat()
    if GetShapeshiftFormID then
        local ok, id = pcall(GetShapeshiftFormID)
        local n = ok and ns.SafeNumber(id)
        if n then return n == 1 end
        if ok and id == nil then return false end
    end
    if GetNumShapeshiftForms and GetShapeshiftFormInfo then
        for i = 1, (GetNumShapeshiftForms() or 0) do
            local ok, _, active, _, spellID = pcall(GetShapeshiftFormInfo, i)
            if ok and active and ns.SafeNumber(spellID) == CAT_FORM_SPELL then return true end
        end
    end
    return false
end

-- Bear Form or Dire Bear Form (form IDs 5 and 8), or rage as your power.
local BEAR_FORMS = { [5] = true, [8] = true }
local BEAR_SPELLS = { [5487] = true, [9634] = true }
function ns.IsBear()
    if GetShapeshiftFormID then
        local ok, id = pcall(GetShapeshiftFormID)
        local n = ok and ns.SafeNumber(id)
        if n then return BEAR_FORMS[n] == true end
        if ok and id == nil then return false end
    end
    if UnitPowerType then
        local ok, pt = pcall(UnitPowerType, "player")
        local n = ok and ns.SafeNumber(pt)
        if n then return n == POWER_RAGE end
    end
    if GetNumShapeshiftForms and GetShapeshiftFormInfo then
        for i = 1, (GetNumShapeshiftForms() or 0) do
            local ok, _, active, _, spellID = pcall(GetShapeshiftFormInfo, i)
            if ok and active and BEAR_SPELLS[ns.SafeNumber(spellID) or 0] then return true end
        end
    end
    return false
end

-------------------------------------------------------------------------------
-- Spells
-------------------------------------------------------------------------------
-- Spells Furball cares about, by name (Forever keeps vanilla names; ranks have different IDs).
ns.TRACK = {
    ["Shred"]            = { gen = true,  offensive = true },
    ["Claw"]             = { gen = true,  offensive = true },
    ["Rake"]             = { gen = true,  offensive = true, dot = "rake" },
    ["Ravage"]           = { gen = true,  offensive = true },
    ["Pounce"]           = { gen = true,  offensive = true },
    ["Mangle (Cat)"]     = { gen = true,  offensive = true },
    ["Rip"]              = { finisher = true, offensive = true, dot = "rip" },
    ["Ferocious Bite"]   = { finisher = true, offensive = true },
    ["Shifting Power"]   = { shift = true },
    -- Forever's spellbook (and cast events) call it plain "Faerie Fire"; other clients have a
    -- "Faerie Fire (Feral)". Both feed the one Faerie Fire timer (see ns.SPELL_ALIAS).
    ["Faerie Fire"]         = { offensive = true, debuff = "ff" },
    ["Faerie Fire (Feral)"] = { offensive = true, debuff = "ff" },
    ["Cat Form"]         = { form = true },
}

-- name -> { id, duration, cooldown, icon }
ns.spells = {}

function ns.SpellName(id)
    id = ns.SafeNumber(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellName then
        local ok, name = pcall(C_Spell.GetSpellName, id)
        if ok and ns.SafeString(name) then return name end
    end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" and ns.SafeString(info.name) then return info.name end
    end
    if GetSpellInfo then
        local ok, name = pcall(GetSpellInfo, id)
        if ok and ns.SafeString(name) then return name end
    end
    return nil
end

local function SpellIcon(id)
    if C_Spell and C_Spell.GetSpellTexture then
        local ok, tex = pcall(C_Spell.GetSpellTexture, id)
        if ok and tex and not ns.IsSecret(tex) then return tex end
    end
    return nil
end

local function SpellDescription(id)
    local fn = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
    if not fn then return nil end
    local ok, text = pcall(fn, id)
    if ok then return ns.SafeString(text) end
    return nil
end

local function SpellTooltipLines(id)
    local out = {}
    if not (C_TooltipInfo and C_TooltipInfo.GetSpellByID) then return out end
    local ok, data = pcall(C_TooltipInfo.GetSpellByID, id)
    if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return out end
    for _, line in ipairs(data.lines) do
        local l, r = ns.SafeString(line.leftText), ns.SafeString(line.rightText)
        if l then out[#out + 1] = l end
        if r then out[#out + 1] = r end
    end
    return out
end
ns.SpellTooltipLines = SpellTooltipLines

local function ParseSeconds(text, pattern)
    if not text then return nil end
    local n = text:match(pattern)
    return n and tonumber(n) or nil
end

local function ParseCooldown(lines)
    for _, t in ipairs(lines) do
        local s = t:match("^(%d+%.?%d*) sec cooldown") or t:match("(%d+%.?%d*) sec cooldown")
        if s then return tonumber(s) end
        local m = t:match("(%d+%.?%d*) min cooldown")
        if m then return tonumber(m) * 60 end
    end
    return nil
end

-- Spellbook names that are stored under another name. The Feral version wins when a
-- spellbook has both, since it's the one you can cast in Cat Form there.
ns.SPELL_ALIAS = { ["Faerie Fire (Feral)"] = "Faerie Fire" }

local function RecordSpell(name, id)
    if not name or not id or not ns.TRACK[name] then return end
    local key = ns.SPELL_ALIAS[name] or name
    local had = ns.spells[key]
    if key == name and had and had.name and had.name ~= name then return end
    name, key = key, name   -- name: where it's stored; key: what the spellbook calls it
    local s = ns.spells[name] or {}
    s.name = key
    -- Keep the highest-rank id (spellbook lists the top rank last on vanilla-style books).
    s.id = id
    s.icon = SpellIcon(id) or s.icon
    local desc = SpellDescription(id)
    if desc then
        s.desc = desc
        s.duration = ParseSeconds(desc, "over (%d+%.?%d*) sec") or ParseSeconds(desc, "for (%d+%.?%d*) sec") or s.duration
    end
    local cd = ParseCooldown(SpellTooltipLines(id))
    if cd then s.cooldown = cd end
    ns.spells[name] = s
end

-- Walk the spellbook out of combat and cache ids, costs, durations and cooldowns.
function ns.ScanSpellbook()
    if ns.InCombat() then return end
    local ok = pcall(function()
        if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
            local bank = (Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player) or 0
            for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
                local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
                if info and info.itemIndexOffset and info.numSpellBookItems then
                    for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                        local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                        if type(item) == "table" then
                            local id = ns.SafeNumber(item.spellID) or ns.SafeNumber(item.actionID)
                            local name = ns.SafeString(item.name) or ns.SpellName(id)
                            if not item.isPassive then RecordSpell(name, id) end
                        end
                    end
                end
            end
        elseif GetSpellBookItemName and GetSpellBookItemInfo then
            for i = 1, 500 do
                local name = GetSpellBookItemName(i, BOOKTYPE_SPELL or "spell")
                if not name then break end
                local _, id = GetSpellBookItemInfo(i, BOOKTYPE_SPELL or "spell")
                RecordSpell(ns.SafeString(name), ns.SafeNumber(id))
            end
        end
    end)
    if not ok then ns.Dbg("Spellbook scan failed") end
    -- Cat Form for powershift mana: may not be in the "skill line" walk on every client.
    if not ns.spells["Cat Form"] then RecordSpell("Cat Form", CAT_FORM_SPELL) end
end

function ns.SpellID(name)
    local s = ns.spells[name]
    return s and s.id or nil
end

function ns.Known(name)
    return ns.spells[name] ~= nil
end

-- The name to cast with: what your spellbook calls it (e.g. "Faerie Fire (Feral)").
function ns.CastName(name)
    local s = ns.spells[name]
    return (s and s.name) or name
end

-- Remaining cooldown from the game, only when it is not hidden. Returns readyAt or nil.
function ns.GameCooldownReadyAt(id)
    if not id then return nil end
    if C_Spell and C_Spell.GetSpellCooldown then
        local ok, info = pcall(C_Spell.GetSpellCooldown, id)
        if ok and type(info) == "table" then
            local start, dur = ns.SafeNumber(info.startTime), ns.SafeNumber(info.duration)
            if start and dur then
                if start == 0 or dur == 0 then return 0, 0 end
                return start + dur, dur
            end
        end
    elseif GetSpellCooldown then
        local ok, start, dur = pcall(GetSpellCooldown, id)
        start, dur = ok and ns.SafeNumber(start), ok and ns.SafeNumber(dur)
        if start and dur then
            if start == 0 or dur == 0 then return 0, 0 end
            return start + dur, dur
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Media: built-in bar textures and fonts, plus anything in LibSharedMedia
-- (ElvUI and many other addons ship it).
-------------------------------------------------------------------------------
local Media = {}
ns.Media = Media

Media.textures = {
    { name = "Blizzard", path = "Interface\\TargetingFrame\\UI-StatusBar" },
    { name = "Flat", path = "Interface\\Buttons\\WHITE8X8" },
    { name = "Raid", path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
    { name = "Skills", path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
}
Media.fonts = {
    { name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF" },
    { name = "Arial Narrow", path = "Fonts\\ARIALN.TTF" },
    { name = "Skurri", path = "Fonts\\skurri.ttf" },
    { name = "Morpheus", path = "Fonts\\MORPHEUS.TTF" },
}

local function LSM()
    if not LibStub then return nil end
    local ok, lib = pcall(LibStub, "LibSharedMedia-3.0", true)
    return ok and lib or nil
end

local function MediaList(kind, builtin)
    local out, seen = {}, {}
    for _, m in ipairs(builtin) do
        out[#out + 1] = { value = m.path, text = m.name }
        seen[m.name] = true
    end
    local lib = LSM()
    if lib then
        local ok, names = pcall(lib.List, lib, kind)
        if ok and type(names) == "table" then
            for _, name in ipairs(names) do
                if not seen[name] then
                    local okF, path = pcall(lib.Fetch, lib, kind, name)
                    if okF and type(path) == "string" then
                        out[#out + 1] = { value = path, text = name }
                        seen[name] = true
                    end
                end
            end
        end
    end
    return out
end

function Media.TextureList() return MediaList("statusbar", Media.textures) end
function Media.FontList() return MediaList("font", Media.fonts) end

-- Resolve a saved texture/font: prefer the LSM name (paths can move), else the saved path.
function Media.Resolve(kind, name, path, fallback)
    local lib = LSM()
    if lib and name then
        local ok, p = pcall(lib.Fetch, lib, kind, name, true)
        if ok and type(p) == "string" then return p end
    end
    return path or fallback
end

-------------------------------------------------------------------------------
-- Frames to anchor to (Blizzard, ElvUI, Shadowed Unit Frames)
-------------------------------------------------------------------------------
local function Dig(root, ...)
    local cur = root
    for i = 1, select("#", ...) do
        if type(cur) ~= "table" then return nil end
        cur = cur[select(i, ...)]
    end
    return cur
end

local ANCHOR_CANDIDATES = {
    target = {
        { "ElvUI target frame", function() return _G.ElvUF_Target end },
        { "Shadowed Unit Frames target", function() return _G.SUFUnittarget end },
        { "Blizzard target frame", function() return _G.TargetFrame end },
    },
    targethealth = {
        { "ElvUI target health", function() return Dig(_G.ElvUF_Target, "Health") end },
        { "Shadowed Unit Frames target health", function() return Dig(_G.SUFUnittarget, "healthBar") end },
        { "Blizzard target health", function() return _G.TargetFrameHealthBar end },
        { "Blizzard target health", function() return Dig(_G.TargetFrame, "TargetFrameContent", "TargetFrameContentMain", "HealthBarsContainer", "HealthBar") end },
        { "Blizzard target health", function() return Dig(_G.TargetFrame, "healthbar") end },
    },
    player = {
        { "ElvUI player frame", function() return _G.ElvUF_Player end },
        { "Shadowed Unit Frames player", function() return _G.SUFUnitplayer end },
        { "Blizzard player frame", function() return _G.PlayerFrame end },
    },
}

local function IsFrame(f) return type(f) == "table" and f.GetObjectType ~= nil and f.GetCenter ~= nil end

-- Any unit frame addon: look inside the target frame for its health StatusBar.
-- First a bar whose name or key says "health", otherwise the widest StatusBar.
local function FindHealthBarIn(root)
    local named, widest, widestW = nil, nil, 0
    local function walk(frame, depth)
        if named or depth > 5 or not frame.GetChildren then return end
        for _, child in ipairs({ frame:GetChildren() }) do
            if IsFrame(child) and child:GetObjectType() == "StatusBar" then
                local n = (child.GetName and child:GetName()) or ""
                local k = (child.GetParentKey and child:GetParentKey()) or ""
                if n:lower():find("health") or tostring(k):lower():find("health") then
                    named = child
                    return
                end
                local w = child:GetWidth() or 0
                if w > widestW then widest, widestW = child, w end
            end
            walk(child, depth + 1)
            if named then return end
        end
    end
    pcall(walk, root, 1)
    return named or widest
end

-- Returns frame, description (or nil when nothing suitable exists).
function ns.FindAnchorFrame(kind)
    for _, c in ipairs(ANCHOR_CANDIDATES[kind] or {}) do
        local ok, f = pcall(c[2])
        if ok and IsFrame(f) then
            local name = f.GetName and f:GetName()
            return f, c[1] .. (name and (" (" .. name .. ")") or "")
        end
    end
    if kind == "nameplate" then
        local plate
        if C_NamePlate and C_NamePlate.GetNamePlateForUnit then
            local ok, p = pcall(C_NamePlate.GetNamePlateForUnit, "target")
            if ok and IsFrame(p) then plate = p end
        end
        if not plate then return nil end
        for _, c in ipairs({
            { "ElvUI nameplate health", function() return Dig(plate, "unitFrame", "Health") end },
            { "nameplate health", function() return Dig(plate, "UnitFrame", "healthBar") end },
            { "nameplate health", function() return Dig(plate, "UnitFrame", "HealthBarsContainer", "healthBar") end },
        }) do
            local ok, f = pcall(c[2])
            if ok and IsFrame(f) then return f, c[1] end
        end
        local bar = FindHealthBarIn(plate)
        if bar then return bar, "health bar on the target's nameplate" end
        return plate, "target's nameplate"
    end
    if kind == "targethealth" then
        local tf = ns.FindAnchorFrame("target")
        local bar = tf and FindHealthBarIn(tf)
        if bar then
            local name = bar.GetName and bar:GetName()
            return bar, "health bar inside the target frame" .. (name and (" (" .. name .. ")") or "")
        end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Settings tables and ready callbacks
-------------------------------------------------------------------------------
ns.ready = false
local readyFns = {}
-------------------------------------------------------------------------------
-- Profiles (AceDB-3.0): HUD, Litter Box and gear settings live in a profile shared
-- across characters ("Default") unless a character picks its own. Fight history,
-- learned cooldowns and probe data stay per character in FurballDB.
-------------------------------------------------------------------------------
local profileFns = {}
function ns.OnProfile(fn) profileFns[#profileFns + 1] = fn end

local function DeepCopy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = DeepCopy(v) end
    return out
end
ns.DeepCopy = DeepCopy

local function FillProfile(p)
    p.intelligence = type(p.intelligence) == "table" and p.intelligence or {}
    p.coach = type(p.coach) == "table" and p.coach or {}
    p.gear = type(p.gear) == "table" and p.gear or {}
    CopyDefaults(FurballConfig.intelligenceDefaults, p.intelligence)
    CopyDefaults(FurballConfig.coachDefaults, p.coach)
    CopyDefaults(FurballConfig.gearDefaults, p.gear)
    ns.intel, ns.coach, ns.gear = p.intelligence, p.coach, p.gear
end

local function ProfileChanged()
    FillProfile(ns.profiles.profile)
    for _, fn in ipairs(profileFns) do
        local ok, err = pcall(fn)
        if not ok then ns.Print("|cffff6666profile error:|r " .. tostring(err)) end
    end
end

local function SetupProfiles(db)
    local AceDB = LibStub and LibStub("AceDB-3.0", true)
    if not AceDB then
        -- No AceDB: settings stay per character, like before 2.5.
        db.intelligence = db.intelligence or {}
        db.coach = db.coach or {}
        db.gear = db.gear or {}
        CopyDefaults(FurballConfig.intelligenceDefaults, db.intelligence)
        CopyDefaults(FurballConfig.coachDefaults, db.coach)
        CopyDefaults(FurballConfig.gearDefaults, db.gear)
        ns.intel, ns.coach, ns.gear = db.intelligence, db.coach, db.gear
        return
    end
    ns.profiles = AceDB:New("FurballProfiles", nil, true)
    local p = ns.profiles.profile
    -- First load after 2.5: bring this character's old settings into the profile.
    if next(p) == nil and type(db.intelligence) == "table" then
        p.intelligence, p.coach, p.gear = DeepCopy(db.intelligence), DeepCopy(db.coach), DeepCopy(db.gear)
    end
    FillProfile(p)
    ns.profiles.RegisterCallback(ns, "OnProfileChanged", ProfileChanged)
    ns.profiles.RegisterCallback(ns, "OnProfileCopied", ProfileChanged)
    ns.profiles.RegisterCallback(ns, "OnProfileReset", ProfileChanged)
end

function ns.OnReady(fn)
    if ns.ready then fn() else readyFns[#readyFns + 1] = fn end
end

local debugMode = false
function ns.Dbg(msg)
    if debugMode then print("|cff66ffcc[Furball Dbg]|r " .. tostring(msg)) end
end
function ns.ToggleDebug()
    debugMode = not debugMode
    ns.Print("Debug logging: " .. (debugMode and "|cff33ff66ON|r" or "|cffff6666OFF|r"))
end

-------------------------------------------------------------------------------
-- Central event dispatch
-------------------------------------------------------------------------------
local handlers = {}
local frame = CreateFrame("Frame")
ns.eventFrame = frame

function ns.On(event, fn)
    if not handlers[event] then
        handlers[event] = {}
        if ns.ready and event ~= "ADDON_LOADED" then pcall(frame.RegisterEvent, frame, event) end
    end
    table.insert(handlers[event], fn)
end

frame:RegisterEvent("ADDON_LOADED")
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        local _, class = UnitClass("player")
        if class ~= "DRUID" then
            frame:UnregisterAllEvents()
            return
        end
        FurballDB = FurballDB or {}
        local db = FurballDB
        CopyDefaults(FurballConfig.defaults, db)
        db.learned = db.learned or {}
        ns.db = db
        SetupProfiles(db)
        ns.ready = true
        for name in pairs(handlers) do
            if name ~= "ADDON_LOADED" then pcall(frame.RegisterEvent, frame, name) end
        end
        for _, fn in ipairs(readyFns) do
            local ok, err = pcall(fn)
            if not ok then ns.Print("|cffff6666load error:|r " .. tostring(err)) end
        end
        return
    end
    if not ns.ready then return end
    local list = handlers[event]
    if not list then return end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, event, ...)
        if not ok then ns.Dbg(event .. " handler error: " .. tostring(err)) end
    end
end)

-- Keep the spell cache fresh out of combat.
ns.On("PLAYER_ENTERING_WORLD", function() ns.ScanSpellbook(); ns.MaxEnergy() end)
ns.On("SPELLS_CHANGED", function() ns.ScanSpellbook() end)
ns.On("PLAYER_REGEN_ENABLED", function() ns.ScanSpellbook(); ns.MaxEnergy() end)

-------------------------------------------------------------------------------
-- Slash command registry (modules add sub-commands)
-------------------------------------------------------------------------------
ns.commands = {}
ns.commandHelp = {}
function ns.Command(name, fn, help)
    ns.commands[name] = fn
    if help then ns.commandHelp[#ns.commandHelp + 1] = { name, help } end
end

SLASH_FURBALL1 = "/furball"
SlashCmdList["FURBALL"] = function(msg)
    if not ns.ready then return end
    msg = strtrim and strtrim(msg or "") or (msg or "")
    local cmd, rest = msg:match("^(%S+)%s*(.*)$")
    cmd = cmd and cmd:lower() or ""
    local fn = ns.commands[cmd]
    if fn then
        fn(rest or "")
        return
    end
    print("|cff33ff99Furball v" .. ns.VERSION .. "|r - " .. (FurballConfig.subtitle or ""))
    for _, h in ipairs(ns.commandHelp) do
        print("|cffffff00/furball " .. h[1] .. "|r - " .. h[2])
    end
end

ns.Command("debug", function() ns.ToggleDebug() end)
ns.Command("anchors", function()
    for _, kind in ipairs({ "target", "targethealth", "nameplate", "player" }) do
        local f, desc = ns.FindAnchorFrame(kind)
        ns.Print(kind .. ": " .. (f and desc or "|cffff6666not found|r"))
    end
end, "Show which unit frames Furball can attach to")

-- Combo point owner (see ns.ComboOnTarget). Registered here, before the HUD and coach,
-- so they read the right count in the same event.
ns.On("PLAYER_TARGET_CHANGED", function()
    -- First switch since loading: the points we can see belong to the target we just left.
    if cpOwner == nil and cpLastTarget then cpOwner = cpLastTarget end
    cpTargetGen = cpTargetGen + 1
    cpLastTarget = CurrentTarget()
end)
ns.On("PLAYER_ENTERING_WORLD", function() cpLastTarget = CurrentTarget() end)
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit ~= "player" then return end
    local info = ns.TRACK[ns.SpellName(spellID) or ""]
    if info and (info.gen or info.finisher) then cpOwner = CurrentTarget() end
end)
