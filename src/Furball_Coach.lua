-- Furball coach: post-fight review built only from your own casts.
-- The combat log is blocked and energy is hidden in combat on WoW Forever, so every
-- number here comes from UNIT_SPELLCAST_SUCCEEDED plus spell data read out of combat.
-- Priority list it grades against (NerdEgghead, pinned in the feral Discord):
--   1. Shifting Power on cooldown, provided you are below 50 Energy.
--   2. Rip as soon as it falls off, at 5 combo points; never clip it.
--   3. Rake as soon as it falls off; never clip it.
--   4. Dump spare energy with Shred (or Claw on the Claw build).
local _, ns = ...
local Coach = {}
ns.Coach = Coach

local MAX_HISTORY = 10
local DEFAULT_RIP, DEFAULT_RAKE, DEFAULT_SHIFT_CD, DEFAULT_FF = 12, 9, 8, 40

local current           -- live encounter
local history = {}
local timers = { rip = {}, rake = {}, ff = {} }   -- key -> expiry time (ff: timer only, not graded)
local shiftReadyAt = 0
local targetGen = 0
local lastCP, lastCPDrop, lastCPDropAt = 0, 0, 0

-------------------------------------------------------------------------------
-- Durations
-------------------------------------------------------------------------------
function Coach.RipDuration()
    local o = ns.coach and tonumber(ns.coach.ripDuration) or 0
    if o and o > 0 then return o end
    local s = ns.spells["Rip"]
    return (s and s.duration) or DEFAULT_RIP
end

function Coach.RakeDuration()
    local o = ns.coach and tonumber(ns.coach.rakeDuration) or 0
    if o and o > 0 then return o end
    local s = ns.spells["Rake"]
    return (s and s.duration) or DEFAULT_RAKE
end

function Coach.FFDuration()
    local o = ns.coach and tonumber(ns.coach.ffDuration) or 0
    if o and o > 0 then return o end
    local s = ns.spells["Faerie Fire"]
    return (s and s.duration) or DEFAULT_FF
end

function Coach.ShiftCooldown()
    local o = ns.coach and tonumber(ns.coach.shiftCooldown) or 0
    if o and o > 0 then return o end
    local learned = ns.db and ns.db.learned and ns.db.learned.shiftCooldown
    if learned and learned > 1.5 then return learned end
    local s = ns.spells["Shifting Power"]
    return (s and s.cooldown) or DEFAULT_SHIFT_CD
end

-------------------------------------------------------------------------------
-- Target key: GUID when readable, otherwise a counter bumped on every target change
-------------------------------------------------------------------------------
local function TargetKey()
    if UnitGUID then
        local ok, guid = pcall(UnitGUID, "target")
        guid = ok and ns.SafeString(guid)
        if guid then return guid end
    end
    return "t" .. targetGen
end

local function TargetName()
    if UnitName then
        local ok, name = pcall(UnitName, "target")
        name = ok and ns.SafeString(name)
        if name then return name end
    end
    return nil
end

-------------------------------------------------------------------------------
-- Encounter lifecycle
-------------------------------------------------------------------------------
local function NewEncounter(now)
    current = {
        started = now, ended = nil, lastCast = now,
        casts = {}, castTotal = 0,
        powershifts = 0,
        rips = 0, ripsFull = 0, ripsLow = 0, ripsClipped = 0, ripClipWaste = 0,
        ripGaps = 0, ripGapTime = 0,
        rakes = 0, rakesClipped = 0, rakeClipWaste = 0, rakeGaps = 0, rakeGapTime = 0,
        bites = 0, bitesFull = 0, gens = 0,
        shifts = 0, shiftDelay = 0, shiftDelayCount = 0,
        cpHidden = false,
        targets = {}, apps = { rip = {}, rake = {} },
    }
    ns.Dbg("encounter start")
end

local function TouchTarget(key, now)
    local t = current.targets[key]
    if not t then
        t = { name = TargetName() or "Target", casts = 0, first = now }
        current.targets[key] = t
    end
    t.casts = t.casts + 1
    return t
end

-- Close any running bleed applications at time t (target died or fight ended).
local function CloseApps(kind, key, t)
    local list = current and current.apps[kind][key]
    if not list then return end
    local last = list[#list]
    if last and last[2] > t then last[2] = t end
end

local function MergedCover(list, from, to)
    if not list or #list == 0 then return 0 end
    table.sort(list, function(a, b) return a[1] < b[1] end)
    local total, curS, curE = 0, nil, nil
    for _, app in ipairs(list) do
        local s, e = math.max(app[1], from), math.min(app[2], to)
        if e > s then
            if not curS then curS, curE = s, e
            elseif s <= curE then curE = math.max(curE, e)
            else total = total + (curE - curS); curS, curE = s, e end
        end
    end
    if curS then total = total + (curE - curS) end
    return total
end

-- Turns the live record into the stored summary.
local function Summarize(enc, endTime)
    local s = {}
    for k, v in pairs(enc) do
        if k ~= "apps" and k ~= "targets" then s[k] = v end
    end
    s.ended = endTime
    s.duration = math.max(0, endTime - enc.started)

    -- Main target = the one you cast on most.
    local mainKey, mainCasts, count = nil, -1, 0
    for key, t in pairs(enc.targets) do
        count = count + 1
        if t.casts > mainCasts then mainKey, mainCasts = key, t.casts end
    end
    s.targetCount = count
    s.targetName = mainKey and enc.targets[mainKey].name or "Target"

    if mainKey then
        local first = enc.targets[mainKey].first or enc.started
        local span = math.max(0.1, endTime - first)
        s.mainSpan = span
        s.ripUptime = MergedCover(enc.apps.rip[mainKey], first, endTime) / span
        s.rakeUptime = MergedCover(enc.apps.rake[mainKey], first, endTime) / span
    end

    local cd = Coach.ShiftCooldown()
    s.shiftCooldownUsed = cd
    s.shiftPossible = math.max(1, math.floor(s.duration / cd) + 1)
    return s
end

local function SaveHistory()
    if ns.coach and ns.coach.keepHistory then
        ns.db.coachHistory = history
    else
        ns.db.coachHistory = nil
    end
end

local function FinishEncounter(now)
    if not current then return end
    local enc = current
    current = nil
    if enc.castTotal == 0 then return end   -- aggro only: nothing to review
    local endTime = math.min(now, enc.lastCast + 3)
    for key in pairs(enc.apps.rip) do CloseApps("rip", key, endTime) end
    for key in pairs(enc.apps.rake) do CloseApps("rake", key, endTime) end
    local s = Summarize(enc, endTime)
    table.insert(history, 1, s)
    while #history > MAX_HISTORY do table.remove(history) end
    SaveHistory()
    ns.Dbg(string.format("encounter saved: %.1fs, %d casts", s.duration, s.castTotal))
    if Coach.onUpdate then Coach.onUpdate() end
end

-------------------------------------------------------------------------------
-- Combo points (only used when the game shows them)
-------------------------------------------------------------------------------
local function OnComboUpdate()
    local cp = ns.Combo()
    if cp == nil then return end
    if cp < lastCP then lastCPDrop, lastCPDropAt = lastCP, ns.Now() end
    lastCP = cp
end

-- Combo points the finisher just used.
local function ComboSpent(now)
    local cp = ns.Combo()
    if cp == nil then
        if current then current.cpHidden = true end
        return nil
    end
    if now - lastCPDropAt < 0.6 and lastCPDrop > 0 then return lastCPDrop end
    if cp > 0 then return cp end
    return lastCP
end

-------------------------------------------------------------------------------
-- Casts
-------------------------------------------------------------------------------
local function ApplyBleed(kind, key, now, dur)
    local enc = current
    local expires = timers[kind][key]
    local label = (kind == "rip") and "rip" or "rake"
    if expires and expires > now then
        enc[label .. "sClipped"] = enc[label .. "sClipped"] + 1
        enc[label .. "ClipWaste"] = enc[label .. "ClipWaste"] + (expires - now)
        CloseApps(kind, key, now)
    elseif expires and expires > enc.started then
        enc[label .. "Gaps"] = enc[label .. "Gaps"] + 1
        enc[label .. "GapTime"] = enc[label .. "GapTime"] + (now - expires)
    end
    timers[kind][key] = now + dur
    local list = enc.apps[kind][key]
    if not list then list = {}; enc.apps[kind][key] = list end
    list[#list + 1] = { now, now + dur }
end

local function OnCast(spellID)
    local name = ns.SpellName(spellID)
    if not name then return end
    local info = ns.TRACK[name]
    if not info then return end
    local now = ns.Now()

    if info.shift then
        -- Learn the real cooldown (talents change it) whenever the game shows it.
        C_Timer.After(0.3, function()
            local readyAt, dur = ns.GameCooldownReadyAt(spellID)
            if dur and dur > 1.6 then ns.db.learned.shiftCooldown = dur end
        end)
    end

    if info.form then
        if current and ns.InCombat() then
            current.powershifts = current.powershifts + 1
        end
        return
    end

    if not current then
        if not info.offensive then
            if info.shift then shiftReadyAt = now + Coach.ShiftCooldown() end
            return
        end
        NewEncounter(now)
    end
    local enc = current
    enc.lastCast = now
    enc.casts[name] = (enc.casts[name] or 0) + 1
    if info.offensive then enc.castTotal = enc.castTotal + 1 end

    local key = TargetKey()
    if info.offensive then TouchTarget(key, now) end
    -- Faerie Fire: just a timer on this target, from your own cast.
    if info.debuff then timers[info.debuff][key] = now + Coach.FFDuration() end

    if info.gen then
        enc.gens = enc.gens + 1
    end

    if info.finisher then
        local cp = ComboSpent(now)
        if name == "Rip" then
            enc.rips = enc.rips + 1
            if cp then
                if cp >= 5 then enc.ripsFull = enc.ripsFull + 1 else enc.ripsLow = enc.ripsLow + 1 end
            end
            ApplyBleed("rip", key, now, Coach.RipDuration())
        elseif name == "Ferocious Bite" then
            enc.bites = enc.bites + 1
            if cp and cp >= 5 then enc.bitesFull = enc.bitesFull + 1 end
        end
        lastCPDrop, lastCPDropAt = 0, 0
    elseif name == "Rake" then
        enc.rakes = enc.rakes + 1
        ApplyBleed("rake", key, now, Coach.RakeDuration())
    end

    if info.shift then
        enc.shifts = enc.shifts + 1
        if shiftReadyAt > 0 and shiftReadyAt > enc.started and now > shiftReadyAt then
            enc.shiftDelay = enc.shiftDelay + (now - shiftReadyAt)
            enc.shiftDelayCount = enc.shiftDelayCount + 1
        end
        shiftReadyAt = now + Coach.ShiftCooldown()
    end

    if Coach.onUpdate then Coach.onUpdate() end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
ns.On("UNIT_SPELLCAST_SUCCEEDED", function(_, unit, _, spellID)
    if unit == "player" then OnCast(spellID) end
end)

ns.On("PLAYER_REGEN_ENABLED", function()
    FinishEncounter(ns.Now())
    -- Out of combat the real cooldown is readable again.
    local id = ns.SpellID("Shifting Power")
    local readyAt = ns.GameCooldownReadyAt(id)
    if readyAt then shiftReadyAt = readyAt end
end)

ns.On("PLAYER_TARGET_CHANGED", function()
    targetGen = targetGen + 1
    -- A new target isn't "points spent": just take the new count, so a Rip right after
    -- switching isn't graded with the old mob's points.
    local cp = ns.Combo()
    if cp then lastCP = cp end
    if Coach.onUpdate then Coach.onUpdate() end
end)

-- Poised: at full energy out of combat (shown on the HUD).
local function UpdatePoised()
    if ns.InCombat() then return end
    local e = ns.Power(ns.POWER_ENERGY)
    Coach.poisedNow = (ns.IsCat() and e ~= nil and e >= ns.MaxEnergy()) and true or false
end
Coach.UpdatePoised = UpdatePoised

local function PowerEvent(_, unit, powerToken)
    if unit ~= "player" then return end
    if powerToken == "COMBO_POINTS" or powerToken == ns.POWER_COMBO then OnComboUpdate()
    elseif powerToken == "ENERGY" or powerToken == ns.POWER_ENERGY then UpdatePoised() end
end
ns.On("UPDATE_SHAPESHIFT_FORM", UpdatePoised)
ns.On("PLAYER_ENTERING_WORLD", UpdatePoised)
ns.On("PLAYER_REGEN_ENABLED", UpdatePoised)
ns.On("UNIT_POWER_UPDATE", PowerEvent)
ns.On("UNIT_POWER_FREQUENT", PowerEvent)

ns.On("PLAYER_ENTERING_WORLD", function()
    local id = ns.SpellID("Shifting Power")
    local readyAt = ns.GameCooldownReadyAt(id)
    if readyAt then shiftReadyAt = readyAt end
    OnComboUpdate()
end)

-- Safety net + dead-target cut-off, once a second.
local ticker = 0
ns.eventFrame:HookScript("OnUpdate", function(_, elapsed)
    ticker = ticker + elapsed
    if ticker < 1 then return end
    ticker = 0
    if not current then return end
    local now = ns.Now()
    if not ns.InCombat() and now - current.lastCast > 6 then
        FinishEncounter(now)
        return
    end
    if UnitExists and UnitExists("target") and UnitIsDead then
        local ok, dead = pcall(UnitIsDead, "target")
        if ok and dead == true then
            local key = TargetKey()
            if timers.rip[key] and timers.rip[key] > now then timers.rip[key] = now; CloseApps("rip", key, now) end
            if timers.rake[key] and timers.rake[key] > now then timers.rake[key] = now; CloseApps("rake", key, now) end
            timers.ff[key] = nil
        end
    end
end)

ns.OnReady(function()
    if ns.coach.keepHistory and type(ns.db.coachHistory) == "table" then
        history = ns.db.coachHistory
    else
        history = {}
    end
    -- Drop entries from the old 1.x journal format.
    for i = #history, 1, -1 do
        if type(history[i]) ~= "table" or history[i].castTotal == nil then table.remove(history, i) end
    end
end)

-------------------------------------------------------------------------------
-- Public: timers for the HUD
-------------------------------------------------------------------------------
-- Returns remaining seconds (0 = down/ready) and whether we have any record.
function Coach.GetTimers()
    local now = ns.Now()
    local key = TargetKey()
    local rip, rake, ff = timers.rip[key], timers.rake[key], timers.ff[key]
    return {
        rip = rip and math.max(0, rip - now) or nil,
        ripDur = Coach.RipDuration(),
        rake = rake and math.max(0, rake - now) or nil,
        rakeDur = Coach.RakeDuration(),
        shift = math.max(0, shiftReadyAt - now),
        shiftDur = Coach.ShiftCooldown(),
        ff = ff and math.max(0, ff - now) or nil,
        ffDur = Coach.FFDuration(),
        inFight = current ~= nil,
    }
end

function Coach.ShiftReady()
    return ns.Known("Shifting Power") and ns.Now() >= shiftReadyAt
end

function Coach.History() return history end
function Coach.Current() return current and Summarize(current, ns.Now()) or nil end

function Coach.ClearHistory()
    wipe(history)
    SaveHistory()
    if Coach.onUpdate then Coach.onUpdate() end
end

-------------------------------------------------------------------------------
-- Report text
-------------------------------------------------------------------------------
local function FormatTime(seconds)
    seconds = math.floor(seconds or 0)
    return string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)
end
Coach.FormatTime = FormatTime

local function Pct(v) return v and string.format("%d%%", math.floor(v * 100 + 0.5)) or "-" end

local function Color(v, good, ok)
    if not v then return "ffffff" end
    if v >= good then return "66ff99" elseif v >= ok then return "ffd24d" end
    return "ff6655"
end

-- One-line summary for the history list.
function Coach.SummaryLine(s)
    local parts = { string.format("|cffffc34d%s|r  %s", FormatTime(s.duration), s.targetName or "Target") }
    if s.rips > 0 then parts[#parts + 1] = string.format("Rip |cff%s%s|r", Color(s.ripUptime, 0.8, 0.6), Pct(s.ripUptime)) end
    if s.shifts > 0 or ns.Known("Shifting Power") then
        parts[#parts + 1] = string.format("Shift %d/%d", s.shifts, s.shiftPossible or 0)
    end
    return table.concat(parts, "   ")
end

function Coach.Advice(s)
    local tips = {}
    local graded = s.duration >= ((ns.coach and ns.coach.minFightSeconds) or 15)
    if s.ripsClipped > 0 then
        tips[#tips + 1] = string.format("You refreshed Rip %d time(s) while it was still running (%.0f sec wasted). Let it fall off first.", s.ripsClipped, s.ripClipWaste)
    end
    if s.ripsLow > 0 then
        tips[#tips + 1] = string.format("%d Rip(s) went out with fewer than 5 combo points. Build to 5 before Rip.", s.ripsLow)
    end
    if s.rakesClipped > 0 then
        tips[#tips + 1] = string.format("You refreshed Rake %d time(s) early. Wait for it to fall off.", s.rakesClipped)
    end
    if graded then
        if s.rips > 0 and s.ripUptime and s.ripUptime < 0.75 then
            tips[#tips + 1] = "Rip was down a lot. Pool energy shortly before it falls off so you can re-apply it right away."
        elseif s.rips == 0 and s.duration >= 25 then
            tips[#tips + 1] = "No Rip this fight. On anything that lives 20+ seconds, Rip at 5 combo points is your biggest damage."
        end
        if s.rakes > 0 and s.rakeUptime and s.rakeUptime < 0.7 then
            tips[#tips + 1] = "Rake was down a lot. Re-apply it as soon as it falls off."
        end
        if ns.Known("Shifting Power") and s.shiftPossible and s.shifts < math.floor(s.shiftPossible * 0.75) then
            tips[#tips + 1] = string.format("Shifting Power used %d of %d possible times. Use it on cooldown whenever you are below %d energy.",
                s.shifts, s.shiftPossible, (ns.coach and ns.coach.shiftThreshold) or 50)
        end
        if s.shiftDelayCount > 0 and (s.shiftDelay / s.shiftDelayCount) > 2 then
            tips[#tips + 1] = string.format("Shifting Power sat ready for %.1f sec on average before you pressed it.", s.shiftDelay / s.shiftDelayCount)
        end
    end
    if #tips == 0 then
        tips[1] = graded and "Clean fight. Nothing to fix by the priority list." or "Short fight, so it isn't graded. Clipping and low-combo-point Rips are still checked."
    end
    return tips
end

function Coach.BuildReport(s, heading)
    if not s then
        return "|cffffc34dNO FIGHTS YET|r\n\n|cff8e93a2Fights show up here once you use a cat ability on something.\nJust pulling aggro doesn't count.|r"
    end
    local L = {}
    local function add(t) L[#L + 1] = t end
    add(string.format("%s    |cff8e93a2Length|r |cffffffff%s|r    |cff8e93a2Target|r |cff66ccff%s|r%s",
        heading or "|cffffc34dLAST FIGHT|r", FormatTime(s.duration), s.targetName or "Target",
        (s.targetCount or 0) > 1 and string.format(" |cff8e93a2(+%d more)|r", s.targetCount - 1) or ""))
    add("|cff3d414d----------------------------------------------------------------------|r")

    add("|cffffc34dBLEEDS|r")
    if s.rips > 0 then
        local cpPart = s.cpHidden and "" or string.format("  (5 CP: %d, low: |cff%s%d|r)", s.ripsFull, s.ripsLow > 0 and "ff6655" or "66ff99", s.ripsLow)
        add(string.format("  Rip uptime  |cff%s%s|r    Rips %d%s    Clipped |cff%s%d|r",
            Color(s.ripUptime, 0.8, 0.6), Pct(s.ripUptime), s.rips, cpPart,
            s.ripsClipped > 0 and "ff6655" or "66ff99", s.ripsClipped))
        if s.ripGaps > 0 then
            add(string.format("  Rip fell off %d time(s), down %.1f sec on average before you re-applied it", s.ripGaps, s.ripGapTime / s.ripGaps))
        end
    else
        add("  Rip  |cff8e93a2not used|r")
    end
    if s.rakes > 0 then
        add(string.format("  Rake uptime |cff%s%s|r    Rakes %d    Clipped |cff%s%d|r",
            Color(s.rakeUptime, 0.8, 0.6), Pct(s.rakeUptime), s.rakes, s.rakesClipped > 0 and "ff6655" or "66ff99", s.rakesClipped))
    else
        add("  Rake |cff8e93a2not used|r")
    end
    add("")

    add("|cffb78cffSHIFTING POWER|r")
    if ns.Known("Shifting Power") or s.shifts > 0 then
        local delay = s.shiftDelayCount > 0 and string.format("    avg wait %.1fs", s.shiftDelay / s.shiftDelayCount) or ""
        add(string.format("  Shifting Power |cff%s%d|r of %d possible  (%.0fs cooldown)%s",
            Color(s.shifts / math.max(1, s.shiftPossible), 0.85, 0.6), s.shifts, s.shiftPossible, s.shiftCooldownUsed or 0, delay))
    end
    add(string.format("  Powershifts %d", s.powershifts))
    add("")

    add("|cff66ccffCASTS|r")
    local c = s.casts or {}
    add(string.format("  Shred %d   Claw %d   Rake %d   Rip %d   Ferocious Bite %d",
        c["Shred"] or 0, c["Claw"] or 0, c["Rake"] or 0, c["Rip"] or 0, s.bites))
    add("")

    add("|cff66ff99COACH|r")
    for _, tip in ipairs(Coach.Advice(s)) do add("  - " .. tip) end
    add("")
    add("|cff6e7382Counted from your own casts. Bleeds are timed from when you cast them, so a dodged Rip still counts as up." ..
        (s.cpHidden and " Combo points were hidden this fight, so low-combo-point Rips aren't counted." or "") .. "|r")
    return table.concat(L, "\n")
end
