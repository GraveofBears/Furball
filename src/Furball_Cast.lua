-- Furball - click a timer (or press its key) to cast Rip, Rake or Shifting Power.
--
-- Each spell gets a named SecureActionButton (same approach as TankBuffReminder). The game
-- won't let addon code move, resize or hide secure buttons in combat, so they are NOT part of
-- the timer row: they're invisible buttons parented to UIParent, lined up over the timer icons
-- out of combat. In combat they stay where they were; the visible timers keep updating freely.
-- Keys bind to them with SetBindingClick (saved by the game) or Key Bindings > AddOns > Furball.
local ADDON_NAME, ns = ...

local Cast = {}
ns.Cast = Cast

local SPELLS = {
    { key = "rip", spell = "Rip", name = "FurballCastRip" },
    { key = "rake", spell = "Rake", name = "FurballCastRake" },
    { key = "shift", spell = "Shifting Power", name = "FurballCastShift" },
    { key = "ff", spell = "Faerie Fire", name = "FurballCastFF" },
}
Cast.SPELLS = SPELLS
local byKey, buttons = {}, {}
for _, s in ipairs(SPELLS) do byKey[s.key] = s end

-- Key Bindings menu labels (Bindings.xml uses these names).
_G.BINDING_HEADER_FURBALL = "Furball"
for _, s in ipairs(SPELLS) do
    _G["BINDING_NAME_CLICK " .. s.name .. ":LeftButton"] = "Cast " .. s.spell
end

local function Command(key) return "CLICK " .. byKey[key].name .. ":LeftButton" end

-- Short key text for the icon corner, like action bars: S-1, C-Q, A-F.
function Cast.KeyText(key)
    if not byKey[key] or not GetBindingKey then return "" end
    local k = GetBindingKey(Command(key))
    if not k then return "" end
    k = k:gsub("ALT%-", "A-"):gsub("CTRL%-", "C-"):gsub("SHIFT%-", "S-"):gsub("META%-", "M-")
    k = k:gsub("MOUSEWHEELUP", "WU"):gsub("MOUSEWHEELDOWN", "WD"):gsub("BUTTON", "M")
    k = k:gsub("NUMPAD", "N"):gsub("SPACE", "Sp")
    return k
end

local function Create()
    if buttons.rip then return end
    for _, s in ipairs(SPELLS) do
        local b = CreateFrame("Button", s.name, UIParent, "SecureActionButtonTemplate")
        b:RegisterForClicks("AnyUp", "AnyDown")
        b:SetAttribute("type", "spell")
        b:SetAttribute("spell", s.spell)
        b:SetFrameStrata("MEDIUM")
        b:SetFrameLevel(40)
        b:SetSize(1, 1)
        b:SetPoint("CENTER", UIParent, "BOTTOMLEFT", -50, -50)  -- parked until it's lined up
        b:EnableMouse(false)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(s.spell, 1, 0.82, 0.25)
            GameTooltip:AddLine("Click to cast.", 1, 1, 1)
            local k = Cast.FullKey(s.key)
            GameTooltip:AddLine(k and ("Key: " .. k) or "No key set (Options > Timers).", 0.7, 0.7, 0.7)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b.cache = {}
        buttons[s.key] = b
    end
end

-- Lines each button up over its timer icon. Out of combat only; changes nothing it doesn't need to.
-- entering: called from PLAYER_REGEN_DISABLED, the last moment secure buttons can change,
-- so faded-out timers ("Hide out of combat") become clickable for the fight.
local function Sync(entering)
    if not buttons.rip or InCombatLockdown() then return end
    -- Cast with the spellbook's own name (known only after the spellbook scan).
    for _, s in ipairs(SPELLS) do
        local b, want = buttons[s.key], ns.CastName and ns.CastName(s.spell) or s.spell
        if b and b:GetAttribute("spell") ~= want then b:SetAttribute("spell", want) end
    end
    -- (not "ns.TimerIcons and ns.TimerIcons()": "and" keeps only the first return value)
    local icons, row
    if ns.TimerIcons then icons, row = ns.TimerIcons() end
    local intel = ns.intel or {}
    -- Nameplates move on their own in combat, where the buttons can't follow, so no clicking there.
    local clickable = intel.timerClickCast ~= false and intel.locked
        and intel.timerAttach ~= "nameplate" and row and row:IsVisible()
        and (entering == true or not (ns.TimersHiddenOOC and ns.TimersHiddenOOC()))
    local ups = UIParent:GetEffectiveScale()
    for _, f in ipairs(icons or {}) do
        local b = buttons[f.spec and f.spec.key]
        if b then
            -- Faded timers ("Only show when applied") don't catch clicks out of combat, but
            -- turn on when a fight starts, since they can't be switched on mid-fight.
            local on = clickable and f:IsVisible() and (entering == true or not f.faded)
                and ns.Known and ns.Known(f.spec.spell)
            local l, bt, w, h
            if on then
                l, bt, w, h = f:GetRect()
                on = l ~= nil
            end
            local c = b.cache
            if on then
                local es = f:GetEffectiveScale() / ups
                l, bt, w, h = l * es, bt * es, w * es, h * es
                if c.l ~= l or c.b ~= bt or c.w ~= w or c.h ~= h then
                    b:ClearAllPoints()
                    b:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l, bt)
                    b:SetSize(w, h)
                    c.l, c.b, c.w, c.h = l, bt, w, h
                end
            end
            if c.on ~= (on and true or false) then
                b:EnableMouse(on and true or false)
                c.on = on and true or false
            end
        end
    end
end
Cast.Sync = Sync

-------------------------------------------------------------------------------
-- Hotkeys, done the TankBuffReminder way: Furball remembers each key (per character, in
-- FurballDB.hotkeys), binds it with SetBindingClick, re-applies it at login, warns before
-- taking a key that something else uses, and can clear one key or all of them.
-------------------------------------------------------------------------------
local MODIFIER_KEYS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    LMETA = true, RMETA = true, SHIFT = true, CTRL = true, ALT = true }

local function Saved()
    if not ns.db then return {} end
    ns.db.hotkeys = ns.db.hotkeys or {}
    return ns.db.hotkeys
end

-- WoW's own order (ALT-CTRL-SHIFT-KEY) and a friendly version (Alt+Ctrl+Shift+Key).
local function BuildHotkeyStrings(key)
    if MODIFIER_KEYS[key] then return nil, nil end
    local bind, disp = {}, {}
    if IsAltKeyDown() then bind[#bind + 1] = "ALT"; disp[#disp + 1] = "Alt" end
    if IsControlKeyDown() then bind[#bind + 1] = "CTRL"; disp[#disp + 1] = "Ctrl" end
    if IsShiftKeyDown() then bind[#bind + 1] = "SHIFT"; disp[#disp + 1] = "Shift" end
    bind[#bind + 1] = key:upper()
    disp[#disp + 1] = (#key == 1) and key:upper() or key
    return table.concat(bind, "-"), table.concat(disp, "+")
end

local function ModifierPreview()
    local parts = {}
    if IsAltKeyDown() then parts[#parts + 1] = "Alt" end
    if IsControlKeyDown() then parts[#parts + 1] = "Ctrl" end
    if IsShiftKeyDown() then parts[#parts + 1] = "Shift" end
    return #parts > 0 and (table.concat(parts, "+") .. "+") or ""
end

-- Which Furball spell already uses this key, if any.
local function FurballOwner(bindingKey)
    for k, hk in pairs(Saved()) do
        if hk and hk.bind == bindingKey then return k end
    end
end

-- Puts the saved key for one spell onto its button (and takes off any old one).
local function ApplyHotkey(key, save)
    if InCombatLockdown() then return end
    local cmd = Command(key)
    local k1, k2 = GetBindingKey(cmd)
    local hk = Saved()[key]
    if k1 and not (hk and hk.bind == k1) then SetBinding(k1) end
    if k2 and not (hk and hk.bind == k2) then SetBinding(k2) end
    if hk and hk.bind and GetBindingAction(hk.bind, true) ~= cmd then
        SetBindingClick(hk.bind, byKey[key].name, "LeftButton")
    end
    if save then SaveBindings(GetCurrentBindingSet()) end
end

local function Changed()
    if _G.FurballRefreshIntelligence then _G.FurballRefreshIntelligence() end
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function Cast.ClearKey(key)
    if InCombatLockdown() then return false end
    Saved()[key] = nil
    ApplyHotkey(key, true)
    Changed()
    return true
end

local function CommitKey(key, bindingKey, display)
    Saved()[key] = { bind = bindingKey, display = display }
    ApplyHotkey(key, true)
    Changed()
end

function Cast.ClearAllKeys()
    if InCombatLockdown() then return false, "Can't change keys in combat." end
    for _, s in ipairs(SPELLS) do Saved()[s.key] = nil; ApplyHotkey(s.key, false) end
    SaveBindings(GetCurrentBindingSet())
    Changed()
    return true, "All Furball keys cleared."
end

-- Re-applies every saved key (login, or after the game's bindings were reset).
local reapplied = false
local function ReapplyAll()
    if InCombatLockdown() then return end
    reapplied = true
    local any = false
    for _, s in ipairs(SPELLS) do
        if Saved()[s.key] then ApplyHotkey(s.key, false); any = true end
    end
    if any then SaveBindings(GetCurrentBindingSet()) end
end

-- Keys set in the game's Key Bindings menu count too: keep Furball's list in step.
local function ReadBackFromGame()
    -- Not before login has re-applied Furball's keys, or a missing binding set would wipe them.
    if InCombatLockdown() or not reapplied then return end
    for _, s in ipairs(SPELLS) do
        local k = GetBindingKey(Command(s.key))
        local hk = Saved()[s.key]
        if k and not (hk and hk.bind == k) then
            local disp = k:gsub("ALT%-", "Alt+"):gsub("CTRL%-", "Ctrl+"):gsub("SHIFT%-", "Shift+")
            Saved()[s.key] = { bind = k, display = disp }
        elseif not k and hk then
            Saved()[s.key] = nil
        end
    end
end

function Cast.FullKey(key)
    local hk = Saved()[key]
    if hk and hk.display then return hk.display end
    return byKey[key] and GetBindingKey and GetBindingKey(Command(key)) or nil
end

-- The "press a key" dialog.
local dialog, capturing
local function GetDialog()
    if dialog then return dialog end
    local f = CreateFrame("Frame", "FurballHotkeyDialog", UIParent, "BackdropTemplate")
    f:SetSize(300, 150)
    f:SetPoint("CENTER", 0, 120)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetFrameLevel(100)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1 })
    f:SetBackdropColor(0.06, 0.06, 0.08, 0.97)
    f:SetBackdropBorderColor(1, 0.62, 0.2, 0.8)
    f:SetScript("OnMouseDown", function(self, btn) if btn == "LeftButton" then self:StartMoving() end end)
    f:SetScript("OnMouseUp", function(self) self:StopMovingOrSizing() end)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", 0, -14)
    f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.label:SetPoint("TOP", f.title, "BOTTOM", 0, -10)
    f.label:SetWidth(270)
    f.label:SetJustifyH("CENTER")
    f.keyDisplay = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    f.keyDisplay:SetPoint("TOP", f.label, "BOTTOM", 0, -8)
    f.keyDisplay:SetTextColor(1, 0.82, 0)
    local PROMPT = "Press any key combination...\n|cff888888Esc to cancel  -  Backspace clears|r"

    local cap = CreateFrame("Frame", nil, f)
    cap:SetAllPoints()
    cap:EnableKeyboard(true)
    cap:SetPropagateKeyboardInput(false)
    f.captureFrame = cap

    local function Finish(msg)
        f:Hide()
        if f.done then f.done(msg or "") end
    end

    local function TryBind(bindingKey, display)
        f.keyDisplay:SetText(display)
        local owner = FurballOwner(bindingKey)
        if owner and owner ~= capturing then
            if f.pendingBind == bindingKey and f.pendingOwner == owner then
                Saved()[owner] = nil
                ApplyHotkey(owner, false)
                CommitKey(capturing, bindingKey, display)
                Finish(byKey[capturing].spell .. " is now on " .. display .. " (taken from " .. byKey[owner].spell .. ").")
            else
                f.label:SetText("|cffff6060Already bound to:\n" .. byKey[owner].spell .. "|r\nPress again to override, Esc to cancel.")
                f.pendingBind, f.pendingOwner, f.pendingIsWoW = bindingKey, owner, false
            end
            return
        end
        local action = GetBindingAction(bindingKey, true)
        if action and action ~= "" and action ~= Command(capturing) and not FurballOwner(bindingKey) then
            local friendly = _G["BINDING_NAME_" .. action] or action
            if f.pendingBind == bindingKey and f.pendingIsWoW then
                CommitKey(capturing, bindingKey, display)
                Finish(byKey[capturing].spell .. " is now on " .. display .. " (replaced " .. friendly .. ").")
            else
                f.label:SetText("|cffff8800Already used by:\n|cffffffff" .. friendly .. "|r\n|cffff8800Press again to use anyway, Esc to cancel.|r")
                f.pendingBind, f.pendingOwner, f.pendingIsWoW = bindingKey, nil, true
            end
            return
        end
        CommitKey(capturing, bindingKey, display)
        Finish(byKey[capturing].spell .. " is now on " .. display .. ".")
    end

    cap:SetScript("OnKeyDown", function(_, key)
        if key == "ESCAPE" then Finish("") return end
        if key == "BACKSPACE" then
            Cast.ClearKey(capturing)
            Finish(byKey[capturing].spell .. " has no key now.")
            return
        end
        local bindingKey, display = BuildHotkeyStrings(key)
        if not bindingKey then
            f.keyDisplay:SetText(ModifierPreview() .. "...")
            return
        end
        TryBind(bindingKey, display)
    end)
    -- Middle and side mouse buttons can be keys too.
    cap:EnableMouse(true)
    cap:SetScript("OnMouseDown", function(_, button)
        local map = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
        if not map[button] then
            if button == "LeftButton" then f:StartMoving() end
            return
        end
        local bindingKey, display = BuildHotkeyStrings(map[button])
        display = display:gsub("BUTTON3", "Middle Mouse"):gsub("BUTTON(%d)", "Mouse %1")
        TryBind(bindingKey, display)
    end)
    cap:SetScript("OnMouseUp", function() f:StopMovingOrSizing() end)

    f:SetScript("OnShow", function(self)
        self.pendingBind, self.pendingOwner, self.pendingIsWoW = nil, nil, false
        self.keyDisplay:SetText("")
        self.label:SetText(PROMPT)
        self.captureFrame:EnableKeyboard(true)
    end)
    f:SetScript("OnHide", function(self)
        self.captureFrame:EnableKeyboard(false)
        capturing = nil
    end)

    local cancel = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    cancel:SetSize(80, 22)
    cancel:SetPoint("BOTTOM", 0, 12)
    cancel:SetText(CANCEL or "Cancel")
    cancel:SetScript("OnClick", function() Finish("") end)
    f:Hide()
    dialog = f
    return f
end

-- Opens the dialog for one spell. done(message) runs when it closes.
function Cast.CaptureKey(key, done)
    if InCombatLockdown() then
        if UIErrorsFrame then UIErrorsFrame:AddMessage("|cffff6060Can't set hotkeys in combat.|r") end
        done("|cffff6666Can't set hotkeys in combat.|r")
        return
    end
    capturing = key
    local f = GetDialog()
    f.done = done
    f.title:SetText("Set Hotkey - " .. byKey[key].spell)
    f:Show()
end

-------------------------------------------------------------------------------
local ticker
ns.OnReady(function()
    Create()
    if not ticker and C_Timer and C_Timer.NewTicker then ticker = C_Timer.NewTicker(0.5, Sync) end
end)
ns.On("PLAYER_ENTERING_WORLD", function() ReapplyAll() end)
ns.On("PLAYER_REGEN_ENABLED", function() Sync() end)
ns.On("PLAYER_REGEN_DISABLED", function() Sync(true) end)
ns.On("UPDATE_BINDINGS", function()
    if dialog and dialog:IsShown() then return end
    ReadBackFromGame()
    if _G.FurballRefreshIntelligence then _G.FurballRefreshIntelligence() end
    if ns.RefreshOptions then ns.RefreshOptions() end
end)
