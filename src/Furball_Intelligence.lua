-- Furball: Claws & Effect - HUD, The Litter Box (fight review window) and minimap button.
-- WoW Forever (Interface 16001). In combat energy/mana are hidden values: they are only
-- handed straight to widgets (StatusBar:SetValue / FontString:SetText), never compared.
local _, ns = ...
local intel
local hud, hudText, hudBackground
local borderTop, borderBottom, borderLeft, borderRight
local energyBar, manaBar, energyNum, manaNum, shiftMarker, textOverlay
local energyTicks = {}
local cpFrame, cpPips, cpPulse = nil, {}, nil
local timerRow, timerIcons = nil, {}
local report, reportScroll, reportChild, reportBody, reportTabs, historyRows = nil, nil, nil, nil, {}, {}
local backBtn, clearBtn, historyFooter
local activeTab, selectedHistory = "last", nil
local miniButton

local FONT_DEFAULT = "Fonts\\FRIZQT__.TTF"
local BAR_TEX = "Interface\\TargetingFrame\\UI-StatusBar"
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CIRCLE = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local UpdateHUD, ShowReport

local P = {
    bg      = { 0.045, 0.048, 0.058, 0.96 },
    card    = { 0.095, 0.100, 0.120, 0.92 },
    surface = { 0.070, 0.074, 0.088, 0.95 },
    line    = { 1, 1, 1, 0.08 },
    edge    = { 0, 0, 0, 1 },
    amber   = { 1.00, 0.76, 0.22, 1.0 },
    claw    = { 1.00, 0.52, 0.14, 1.0 },
    mana    = { 0.25, 0.58, 0.98, 0.85 },
    energy  = { 0.96, 0.72, 0.16, 0.85 },
    text    = { 0.93, 0.94, 0.96, 1.0 },
    muted   = { 0.58, 0.60, 0.65, 1.0 },
    dim     = { 0.16, 0.17, 0.20, 0.85 },
}

-- Combo point shapes. Flat shapes are tinted with your colors; icons keep their art
-- unless "Tint icon shapes" is on.
local SHAPE_DIR = "Interface\\AddOns\\Furball\\Media\\Shapes\\"
-- Logo = hairball frame 1, cut at the same scale (art\make_logo.py), so the cough starts seamlessly.
ns.LOGO = "Interface\\AddOns\\Furball\\Media\\logo"
local SHAPES = {
    circle  = { label = "Circle", tex = CIRCLE },
    square  = { label = "Box", tex = WHITE },
    diamond = { label = "Diamond", tex = WHITE, rotate = 45, scale = 0.72 },
    segment = { label = "Segments (wide)", tex = WHITE, wide = 2.4, tall = 0.55 },
}
-- White art from Media\Shapes, tinted with your combo point colors.
local SHAPE_ART = {
    { "catface", "Cat face" }, { "paw", "Paw" }, { "claw", "Claw" }, { "triangle", "Triangle" }, { "star", "Star" },
    { "heart", "Heart" }, { "moon", "Moon" }, { "plus", "Plus" }, { "hexagon", "Hexagon" }, { "octagon", "Octagon" },
    { "oval", "Oval" }, { "pentagon", "Pentagon" }, { "ring", "Ring" }, { "drop", "Drop" }, { "arrow", "Arrow" },
    { "lightning", "Lightning" }, { "fishbone", "Fish bone" }, { "yarn", "Yarn ball" }, { "bell", "Bell" },
    { "bone", "Bone" }, { "mouse", "Mouse" }, { "sittingcat", "Sitting cat" }, { "feather", "Feather" },
    { "leaf", "Leaf" }, { "crown", "Crown" }, { "cloud", "Cloud" }, { "key", "Key" }, { "spiral", "Spiral" },
    { "clover", "Clover" }, { "skull", "Skull" }, { "gem", "Gem" }, { "shield", "Shield" },
    { "hourglass", "Hourglass" }, { "target", "Target" }, { "sun", "Sun" }, { "cathead", "Cat head" },
    { "pawswipe", "Paw swipe" },
}
local SHAPE_ORDER = { "circle", "square", "diamond", "segment" }
for _, s in ipairs(SHAPE_ART) do
    SHAPES[s[1]] = { label = s[2], tex = SHAPE_DIR .. s[1] }
    SHAPE_ORDER[#SHAPE_ORDER + 1] = s[1]
end
-- Shapes from before 2.4 that were replaced.
local OLD_SHAPES = { cat = "catface", rip = "claw", cross = "plus", rcircle = "circle", rdiamond = "diamond",
    rsquare = "square", pillar = "square" }
-- Logo textures are white; this tints them with the "Furball icon" color and keeps them in step.
local logos = {}
function ns.TintLogo(tex)
    if tex then logos[#logos + 1] = tex end
    local d = ns.intel or {}
    local c = d.logoColor or { 1.00, 0.62, 0.20 }
    for _, t in ipairs(tex and { tex } or logos) do t:SetVertexColor(c[1], c[2], c[3], tonumber(d.logoAlpha) or 1) end
    -- The minimap button (a LibDataBroker object) takes its icon color from these fields.
    if not tex and miniButton then
        miniButton.iconR, miniButton.iconG, miniButton.iconB = c[1], c[2], c[3]
    end
end

-- Hairball: 8 white frames in Media\hairball (4 x 2 cells), played when the logo is clicked.
ns.HAIRBALL = "Interface\\AddOns\\Furball\\Media\\hairball"
local HAIRBALL_TIMES = { 0.10, 0.10, 0.10, 0.15, 0.14, 0.24, 0.16, 0.65 }
local hairballRuns = {}
local function HairballCell(i)
    local c, r = (i - 1) % 4, math.floor((i - 1) / 4)
    return c / 4, (c + 1) / 4, r / 2, (r + 1) / 2
end
-- set(l, r, t, b) shows one frame; done() puts the normal logo back. Clicking again restarts it.
function ns.PlayHairball(key, set, done)
    local token = (hairballRuns[key] or 0) + 1
    hairballRuns[key] = token
    local i = 1
    local function step()
        if hairballRuns[key] ~= token then return end
        if i > #HAIRBALL_TIMES then done() return end
        set(HairballCell(i))
        local wait = HAIRBALL_TIMES[i]
        i = i + 1
        C_Timer.After(wait, step)
    end
    step()
end
-- Where the logo square sits inside a 128px animation cell (left, top, side), from art\make_logo.py.
local LOGO_IN_CELL = { 11.143, 6.857, 110.476 }
local hairballOverlays = {}

-- Plays the hairball on top of a logo texture. The overlay is sized so the cat's head matches
-- the logo exactly; the hairball simply draws over whatever is next to it while it plays.
function ns.PlayHairballOn(base, key)
    if not base or not base.GetParent then return end
    local o = hairballOverlays[base]
    if not o then
        o = base:GetParent():CreateTexture(nil, "OVERLAY", nil, 7)
        o:SetTexture(ns.HAIRBALL)
        o:Hide()
        ns.TintLogo(o)
        hairballOverlays[base] = o
    end
    -- How big the whole logo square is on screen (a texture may show only part of it).
    local w, h = base:GetWidth() or 0, base:GetHeight() or 0
    local ulx, uly, _, lly, urx = base:GetTexCoord()
    ulx, uly, lly, urx = ulx or 0, uly or 0, lly or 1, urx or 1
    local spanU, spanV = urx - ulx, lly - uly
    if spanU <= 0 then spanU = 1 end
    if spanV <= 0 then spanV = 1 end
    local logoW, logoH = w / spanU, h / spanV
    local offX = (0.5 - (ulx + urx) / 2) * logoW
    local offY = -(0.5 - (uly + lly) / 2) * logoH
    local sx, sy = logoW / LOGO_IN_CELL[3], logoH / LOGO_IN_CELL[3]
    local dx = (64 - (LOGO_IN_CELL[1] + LOGO_IN_CELL[3] / 2)) * sx
    local dy = -(64 - (LOGO_IN_CELL[2] + LOGO_IN_CELL[3] / 2)) * sy
    o:ClearAllPoints()
    o:SetSize(128 * sx, 128 * sy)
    o:SetPoint("CENTER", base, "CENTER", offX + dx, offY + dy)
    ns.PlayHairball(key, function(l, r, t, b)
        o:SetTexCoord(l, r, t, b)
        o:Show()
        base:SetAlpha(0)
    end, function()
        o:Hide()
        base:SetAlpha(1)
    end)
end

-- Makes a logo texture clickable: a click plays the hairball on it.
function ns.HairballOnClick(tex, key)
    local hit = CreateFrame("Button", nil, tex:GetParent())
    hit:SetAllPoints(tex)
    hit:SetFrameLevel((tex:GetParent():GetFrameLevel() or 1) + 5)
    hit:RegisterForClicks("AnyUp")
    hit:SetScript("OnClick", function() ns.PlayHairballOn(tex, key) end)
    return hit
end

ns.CP_SHAPES = SHAPES
ns.CP_SHAPE_ORDER = SHAPE_ORDER

local function GetColorTuple(tbl, fallbackRGB, alpha)
    local r = (tbl and type(tbl[1]) == "number") and tbl[1] or fallbackRGB[1]
    local g = (tbl and type(tbl[2]) == "number") and tbl[2] or fallbackRGB[2]
    local b = (tbl and type(tbl[3]) == "number") and tbl[3] or fallbackRGB[3]
    local a = tonumber(alpha) or 1
    return r, g, b, math.max(0, math.min(1, a))
end

local function MakeFont(parent, size, color, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(FONT_DEFAULT, size or 11, flags or "OUTLINE")
    fs:SetTextColor(color[1], color[2], color[3], color[4] or 1)
    return fs
end

-- HUD fonts follow the Text settings.
local function StyleFont(fs, size)
    local path = ns.Media.Resolve("font", intel.fontName, intel.font, FONT_DEFAULT)
    local flags = intel.fontOutline or "OUTLINE"
    if flags == "NONE" then flags = "" end
    local ok = fs:SetFont(path, size, flags)
    if ok == false then fs:SetFont(FONT_DEFAULT, size, flags) end
    if intel.fontShadow then
        fs:SetShadowOffset(1, -1)
        fs:SetShadowColor(0, 0, 0, 0.9)
    else
        fs:SetShadowOffset(0, 0)
    end
end

local function MakeFlatBorder(frame, color, thickness)
    local t, c = thickness or 1, color or P.edge
    local list = {}
    local function side(a1, a2, w, h)
        local tex = frame:CreateTexture(nil, "BORDER")
        tex:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
        tex:SetPoint(a1)
        tex:SetPoint(a2)
        if w then tex:SetWidth(w) else tex:SetHeight(h) end
        list[#list + 1] = tex
    end
    side("TOPLEFT", "TOPRIGHT", nil, t)
    side("BOTTOMLEFT", "BOTTOMRIGHT", nil, t)
    side("TOPLEFT", "BOTTOMLEFT", t, nil)
    side("TOPRIGHT", "BOTTOMRIGHT", t, nil)
    return list
end

local function SetBorderColor(list, r, g, b, a)
    for _, tex in ipairs(list) do tex:SetColorTexture(r, g, b, a or 1) end
end

local function BarTexture()
    return ns.Media.Resolve("statusbar", intel.barTextureName, intel.barTexture, BAR_TEX)
end

-- Places `frame` on a side of `target` with a built-in gap plus the user's nudge.
local function PlaceBySide(frame, target, side, gap, x, y)
    x, y = x or 0, y or 0
    if side == "below" then frame:SetPoint("TOP", target, "BOTTOM", x, -gap + y)
    elseif side == "left" then frame:SetPoint("RIGHT", target, "LEFT", -gap + x, y)
    elseif side == "right" then frame:SetPoint("LEFT", target, "RIGHT", gap + x, y)
    elseif side == "center" or side == "inside" then frame:SetPoint("CENTER", target, "CENTER", x, y)
    elseif side == "insideTop" then frame:SetPoint("TOP", target, "TOP", x, -1 + y)
    elseif side == "insideBottom" then frame:SetPoint("BOTTOM", target, "BOTTOM", x, 1 + y)
    else frame:SetPoint("BOTTOM", target, "TOP", x, gap + y) end
end

-------------------------------------------------------------------------------
-- Combo points
-------------------------------------------------------------------------------
local function CreatePip()
    local f = CreateFrame("Frame", nil, cpFrame)
    f.outline = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    f.socket = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.fill = f:CreateTexture(nil, "ARTWORK")
    return f
end

-------------------------------------------------------------------------------
-- Three frames, each placed on its own: bars (the HUD), combo points, timers.
-- attach: "screen" (drag it) | "bars" | "target" | "targethealth" | "player"
-------------------------------------------------------------------------------
local LAYOUT = {
    bars   = { attach = "anchorTo",    side = "anchorSide", x = "anchorX", y = "anchorY", pos = "barsPos",  scale = "hudScale",   gap = 6, label = "Furball: bars" },
    combo  = { attach = "cpAttach",    side = "cpSide",     x = "cpX",     y = "cpY",     pos = "cpPos",    scale = "cpScale",    gap = 4, label = "Furball: combo points" },
    timers = { attach = "timerAttach", side = "timerSide",  x = "timerX",  y = "timerY",  pos = "timerPos", scale = "timerScale", gap = 5, label = "Furball: timers" },
}
local layoutFrames = {}

local function TargetAttached(key)
    local a = intel[LAYOUT[key].attach]
    return a == "target" or a == "targethealth" or a == "nameplate"
end

-- Green outline over whatever a frame is attached to: while unlocked, and for a few
-- seconds after its "Attach to" changes, so players can see exactly what it follows.
local outlines, lastAttach = {}, {}
local function GetOutline(key)
    local o = outlines[key]
    if o then return o end
    o = CreateFrame("Frame", nil, UIParent)
    o:SetFrameStrata("HIGH")
    local c = { 0.2, 1, 0.4, 0.95 }
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", nil, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", nil, 2 },
        { "TOPLEFT", "BOTTOMLEFT", 2, nil }, { "TOPRIGHT", "BOTTOMRIGHT", 2, nil } }) do
        local t = o:CreateTexture(nil, "OVERLAY")
        t:SetColorTexture(c[1], c[2], c[3], c[4])
        t:SetPoint(e[1])
        t:SetPoint(e[2])
        if e[3] then t:SetWidth(e[3]) else t:SetHeight(e[4]) end
    end
    o.label = o:CreateFontString(nil, "OVERLAY")
    o.label:SetFont(FONT_DEFAULT, 10, "OUTLINE")
    o.label:SetTextColor(c[1], c[2], c[3], 1)
    o.label:SetPoint("TOPLEFT", o, "BOTTOMLEFT", 0, -2)
    o:Hide()
    outlines[key] = o
    return o
end

local function ShowOutline(key, target, desc, seconds)
    local o = GetOutline(key)
    o:ClearAllPoints()
    o:SetAllPoints(target)
    o.label:SetText(LAYOUT[key].label:gsub("^Furball: ", "") .. " attach to: " .. (desc or "?"))
    o.untilTime = seconds and (GetTime() + seconds) or nil
    o:Show()
    if seconds and C_Timer then
        C_Timer.After(seconds + 0.05, function()
            if o.untilTime and GetTime() >= o.untilTime and intel.locked then o:Hide() end
        end)
    end
end

local function UpdateOutline(key, target, desc, attach)
    local changed = lastAttach[key] ~= nil and lastAttach[key] ~= attach
    lastAttach[key] = attach
    attach = attach:match("^[^/]+")
    if not target or attach == "bars" or attach == "screen" or (target.IsVisible and not target:IsVisible()) then
        if outlines[key] then outlines[key]:Hide() end
        return
    end
    if not intel.locked then
        ShowOutline(key, target, desc, nil)
    elseif changed then
        ShowOutline(key, target, desc, 4)
    elseif outlines[key] and not outlines[key].untilTime then
        outlines[key]:Hide()
    end
end

local function PlaceFrame(key)
    local frame, L = layoutFrames[key], LAYOUT[key]
    if not frame or frame.isMoving then return end
    frame:SetScale(math.max(0.4, math.min(2.5, tonumber(intel[L.scale]) or 1)))
    frame:ClearAllPoints()
    local attach = intel[L.attach] or "screen"
    local side, x, y = intel[L.side] or "above", tonumber(intel[L.x]) or 0, tonumber(intel[L.y]) or 0
    if attach == "bars" and key ~= "bars" and hud then
        PlaceBySide(frame, hud, side, L.gap, x, y)
        return
    end
    if attach ~= "screen" and attach ~= "bars" then
        local f, desc = ns.FindAnchorFrame(attach)
        UpdateOutline(key, f, desc, attach .. "/" .. side)
        if f and pcall(PlaceBySide, frame, f, side, L.gap, x, y) then
            frame.anchorMissing = nil
            return
        end
        frame:ClearAllPoints()
        frame.anchorMissing = true
    else
        UpdateOutline(key, nil, nil, attach)
    end
    local pos = intel[L.pos]
    if type(pos) == "table" and tonumber(pos[1]) and tonumber(pos[2]) then
        local sc = frame:GetEffectiveScale()
        frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", pos[1] / sc, pos[2] / sc)
    elseif key == "bars" then
        frame:SetPoint(intel.point or "CENTER", UIParent, intel.point or "CENTER", tonumber(intel.x) or 0, tonumber(intel.y) or -170)
    elseif hud then
        PlaceBySide(frame, hud, key == "combo" and "above" or "below", L.gap, 0, 0)
    else
        frame:SetPoint("CENTER")
    end
end

local function RefreshLayout()
    if not intel then return end
    for key in pairs(LAYOUT) do PlaceFrame(key) end
end

-- Unlocked: every frame shows a gold mover and can be dragged. Dragging detaches it to the screen.
local function MakeMovable(frame, key)
    layoutFrames[key] = frame
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame.mover = frame:CreateTexture(nil, "OVERLAY", nil, 7)
    frame.mover:SetAllPoints()
    frame.mover:SetColorTexture(1, 0.76, 0.22, 0.25)
    frame.mover:Hide()
    frame.moverText = frame:CreateFontString(nil, "OVERLAY")
    frame.moverText:SetFont(FONT_DEFAULT, 10, "OUTLINE")
    frame.moverText:SetTextColor(P.amber[1], P.amber[2], P.amber[3], 1)
    frame.moverText:SetPoint("BOTTOM", frame, "TOP", 0, 2)
    frame.moverText:SetText(LAYOUT[key].label .. " - drag me")
    frame.moverText:Hide()
    frame:SetScript("OnDragStart", function(self)
        if intel.locked then return end
        self.isMoving = true
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.isMoving = false
        local cx, cy = self:GetCenter()
        if cx and cy then
            local sc = self:GetEffectiveScale()
            intel[LAYOUT[key].pos] = { cx * sc, cy * sc }
            intel[LAYOUT[key].attach] = "screen"
        end
        PlaceFrame(key)
        if ns.RefreshOptions then ns.RefreshOptions() end
    end)
end

local function UpdateMover(frame)
    local on = not intel.locked
    frame.mover:SetShown(on)
    frame.moverText:SetShown(on)
end

-- Shared "when to show" rule for all three frames.
-- Bear Form with "Rage bar in Bear Form" on: the energy bar shows rage instead.
local function RageMode()
    return intel and intel.showRage and not ns.IsCat() and ns.IsBear() or false
end

local function VisibleNow()
    if not intel.enabled or not intel.hudEnabled then return false end
    if not intel.locked then return true end
    local v = intel.visibility or "always"
    -- The "Cat Form" choices count Bear Form too while the rage bar is on.
    local cat, combat = ns.IsCat() or RageMode(), ns.InCombat()
    if v == "cat" then return cat end
    if v == "combat" then return combat end
    if v == "catcombat" then return cat and combat end
    return true
end

local function CreateComboFrame()
    cpFrame = CreateFrame("Frame", "FurballComboFrame", UIParent)
    cpFrame:SetFrameStrata("MEDIUM")
    cpFrame:SetFrameLevel(20)
    cpFrame:SetSize(80, 12)
    MakeMovable(cpFrame, "combo")
    for i = 1, 5 do cpPips[i] = CreatePip() end
    if cpFrame.CreateAnimationGroup then
        cpPulse = cpFrame:CreateAnimationGroup()
        local a = cpPulse:CreateAnimation("Alpha")
        if a then
            a:SetFromAlpha(1)
            a:SetToAlpha(0.35)
            a:SetDuration(0.45)
        end
        cpPulse:SetLooping("BOUNCE")
    end
end

local StretchWidth
local function Lerp(a, b, t) return a + (b - a) * t end

-- Length the combo point row should fill when stretching, in cpFrame's own scale.
-- Rows stretch along a frame's width when above/below/on it; columns along its height when left/right.
StretchWidth = function(vertical)
    local attach, side = intel.cpAttach or "bars", intel.cpSide or "above"
    local target
    if attach == "bars" then target = hud
    elseif attach ~= "screen" then target = ns.FindAnchorFrame(attach) end
    if not target or not target.GetWidth then return nil end
    local sideways = side == "left" or side == "right"
    if vertical ~= sideways then return nil end
    local len = vertical and target:GetHeight() or target:GetWidth()
    if not len or len <= 0 then return nil end
    local ts, cs = target:GetEffectiveScale(), cpFrame:GetEffectiveScale()
    if ts and cs and cs > 0 then len = len * ts / cs end
    return len
end

local function LayoutPip(f, shape, w, h)
    f:SetSize(w, h)
    local inner = shape.scale or 1
    local iw, ih = w * inner, h * inner
    local rot = shape.rotate and math.rad(shape.rotate) or 0
    local coords = { 0, 1, 0, 1 }
    local o = intel.cpOutline and 1 or 0
    for _, tex in ipairs({ f.outline, f.socket, f.fill }) do
        tex:ClearAllPoints()
        tex:SetPoint("CENTER")
        tex:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        if tex.SetRotation then tex:SetRotation(rot) end
    end
    f.outline:SetTexture(shape.tex)
    f.outline:SetSize(iw + o * 2, ih + o * 2)
    f.outline:SetVertexColor(0, 0, 0, 0.9)
    f.outline:SetShown(o > 0)
    f.socket:SetTexture(shape.tex)
    f.socket:SetSize(iw, ih)
    f.fill:SetTexture(shape.tex)
    f.fill:SetSize(iw, ih)
end

local function PipColor(i, cp)
    local r, g, b, a = GetColorTuple(intel.cpColor, P.amber, intel.cpAlpha)
    local fr, fg, fb, fa = GetColorTuple(intel.cpFullColor, { 1, 0.28, 0.18 }, intel.cpFullAlpha)
    if intel.cpFullChange and cp == 5 then return fr, fg, fb, fa end
    if intel.cpGradient then
        local t = (i - 1) / 4
        return Lerp(r, fr, t), Lerp(g, fg, t), Lerp(b, fb, t), Lerp(a, fa, t)
    end
    return r, g, b, a
end

local function UpdateCombo(show)
    if not cpFrame then return end
    local cp = ns.Combo()
    if not show or (intel.cpHideEmpty and cp == 0) then
        cpFrame:Hide()
        if cpPulse then cpPulse:Stop() end
        return
    end
    cpFrame:Show()
    UpdateMover(cpFrame)
    cpFrame:EnableMouse(not intel.locked)

    if OLD_SHAPES[intel.cpShape] then intel.cpShape = OLD_SHAPES[intel.cpShape] end
    local shape = SHAPES[intel.cpShape] or SHAPES.square
    local size = math.max(6, math.min(40, tonumber(intel.dotSize) or 11))
    local w, h = size * (shape.wide or 1), size * (shape.tall or 1)
    local gap = tonumber(intel.cpSpacing) or 0
    if gap <= 0 then gap = math.max(3, math.floor(size * 0.45)) end
    local vertical = intel.cpOrientation == "vertical"
    -- Stretch plain shapes (squares, segments, pillars) to the width of what they're attached to.
    if intel.cpMatchWidth and shape.tex == WHITE and not shape.rotate then
        local W = StretchWidth(vertical)
        if W then
            local span = (W - 4 * gap) / 5
            if span >= 4 then
                if vertical then h = span else w = span end
            end
        end
    end
    if vertical then cpFrame:SetSize(w, 5 * h + 4 * gap) else cpFrame:SetSize(5 * w + 4 * gap, h) end

    local raw = (cp == nil) and ns.RawCombo() or nil
    local sr, sg, sb, sa = GetColorTuple(intel.socketColor, P.dim, intel.socketAlpha)
    for i = 1, 5 do
        local f = cpPips[i]
        LayoutPip(f, shape, w, h)
        local k = intel.cpReverse and (6 - i) or i
        f:ClearAllPoints()
        if vertical then
            f:SetPoint("BOTTOM", cpFrame, "BOTTOM", 0, (k - 1) * (h + gap))
        else
            f:SetPoint("LEFT", cpFrame, "LEFT", (k - 1) * (w + gap), 0)
        end
        -- empty socket
        if intel.cpSockets then
            f.socket:Show()
            f.socket:SetVertexColor(sr, sg, sb, sa)
        else
            f.socket:Hide()
        end
        -- lit point
        local r, g, b, a = PipColor(i, cp)
        f.fill:SetVertexColor(r, g, b, a)
        if cp ~= nil then
            f.fill:SetShown(i <= cp)
            if f.bar then f.bar:Hide() end
        else
            -- Combo points hidden: let a StatusBar show them (no rotation in this mode).
            f.fill:Hide()
            if not f.bar then
                f.bar = CreateFrame("StatusBar", nil, f)
                f.bar:SetAllPoints(f.fill)
            end
            f.bar:SetStatusBarTexture(shape.tex)
            f.bar:SetStatusBarColor(r, g, b, a)
            f.bar:SetMinMaxValues(i - 1, i)
            if raw ~= nil then pcall(f.bar.SetValue, f.bar, raw) else f.bar:SetValue(i - 1) end
            f.bar:Show()
        end
    end

    if cpPulse then
        if intel.cpPulse and cp == 5 then
            if not cpPulse:IsPlaying() then cpPulse:Play() end
        elseif cpPulse:IsPlaying() then
            cpPulse:Stop()
            cpFrame:SetAlpha(1)
        end
    end
end

-------------------------------------------------------------------------------
-- Timer icons: Rip, Rake, Shifting Power (timed from your own casts)
-------------------------------------------------------------------------------
local TIMERS = {
    { key = "rip", spell = "Rip", fallbackIcon = "Interface\\Icons\\Ability_GhoulFrenzy" },
    { key = "rake", spell = "Rake", fallbackIcon = "Interface\\Icons\\Ability_Druid_Disembowel" },
    { key = "shift", spell = "Shifting Power", fallbackIcon = "Interface\\Icons\\Ability_Druid_CatForm", option = "timerShift", default = true },
    -- Optional (Timers page), off by default.
    { key = "ff", spell = "Faerie Fire", fallbackIcon = "Interface\\Icons\\Spell_Nature_FaerieFire", option = "timerFF" },
}

-- True while "Hide out of combat" has the timers faded out (never while unlocked).
function ns.TimersHiddenOOC()
    return intel and intel.timerHideOOC and intel.locked and not ns.InCombat() or false
end

-- For Furball_Cast.lua: the icons its click-to-cast buttons sit over.
function ns.TimerIcons() return timerIcons, timerRow end

local function CreateTimerRow()
    timerRow = CreateFrame("Frame", "FurballTimerFrame", UIParent)
    timerRow:SetFrameStrata("MEDIUM")
    timerRow:SetFrameLevel(20)
    timerRow:SetSize(90, 26)
    MakeMovable(timerRow, "timers")
    for i, spec in ipairs(TIMERS) do
        local f = CreateFrame("Frame", nil, timerRow)
        f.spec = spec
        f.bg = f:CreateTexture(nil, "BACKGROUND")
        f.bg:SetAllPoints()
        f.bg:SetColorTexture(0, 0, 0, 0.7)
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.cd = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
        f.cd:SetAllPoints(f.icon)
        if f.cd.SetHideCountdownNumbers then f.cd:SetHideCountdownNumbers(true) end
        if f.cd.SetDrawEdge then f.cd:SetDrawEdge(false) end
        -- Border on its own layer above the icon and cooldown swipe, so nothing covers an edge.
        f.borderFrame = CreateFrame("Frame", nil, f)
        f.borderFrame:SetAllPoints()
        f.borderFrame:SetFrameLevel(f.cd:GetFrameLevel() + 3)
        f.border = MakeFlatBorder(f.borderFrame, { 0, 0, 0, 1 }, 2)
        local top = CreateFrame("Frame", nil, f)
        top:SetAllPoints()
        top:SetFrameLevel(f.cd:GetFrameLevel() + 2)
        f.text = MakeFont(top, 12, P.text, "OUTLINE")
        f.text:SetPoint("CENTER", 0, 0)
        -- Blinks while a debuff is about to fall off (Warning time).
        if f.CreateAnimationGroup then
            f.blink = f:CreateAnimationGroup()
            local a = f.blink:CreateAnimation("Alpha")
            if a then
                a:SetFromAlpha(1)
                a:SetToAlpha(0.25)
                a:SetDuration(0.3)
            end
            f.blink:SetLooping("BOUNCE")
        end
        -- Bound key, action-bar style, in the top-right corner.
        f.hotkey = MakeFont(top, 9, { 0.85, 0.85, 0.85, 1 }, "OUTLINE")
        f.hotkey:SetPoint("TOPRIGHT", -2, -2)
        f.hotkey:SetJustifyH("RIGHT")
        if spec.key == "shift" then
            -- Dims the icon while energy is at or above the threshold.
            f.gate = CreateFrame("StatusBar", nil, f)
            f.gate:SetAllPoints(f.icon)
            f.gate:SetStatusBarTexture(WHITE)
            f.gate:SetStatusBarColor(0, 0, 0, 0.62)
            f.gate:SetFrameLevel(f.cd:GetFrameLevel() + 1)
        end
        timerIcons[i] = f
    end
end

local function SetIconCooldown(f, remaining, duration)
    local now = ns.Now()
    if intel.timerSwipe and remaining and remaining > 0 and duration and duration > 0 then
        local start = now + remaining - duration
        if f.lastStart == nil or math.abs(f.lastStart - start) > 0.05 then
            f.cd:SetCooldown(start, duration)
            f.lastStart = start
        end
    else
        if f.lastStart then f.cd:Clear() end
        f.lastStart = nil
    end
end

-- Border thickness in whole screen pixels, so all four edges come out the same width.
local function PixelSize(frame, px)
    local scale = frame:GetEffectiveScale() or 1
    local _, screenH = GetPhysicalScreenSize and GetPhysicalScreenSize()
    if not screenH or screenH <= 0 or scale <= 0 then return px end
    local onePixel = 768 / screenH / scale
    return math.max(1, math.floor(px + 0.5)) * onePixel
end

local function LayoutIconBorder(f)
    local on = intel.timerBorder ~= false
    local t = on and PixelSize(f, tonumber(intel.timerBorderSize) or 2) or 0
    local b = f.border
    b[1]:SetHeight(t); b[2]:SetHeight(t); b[3]:SetWidth(t); b[4]:SetWidth(t)
    for _, tex in ipairs(b) do tex:SetShown(on) end
    -- The icon sits inside the border instead of under it.
    f.icon:ClearAllPoints()
    f.icon:SetPoint("TOPLEFT", t, -t)
    f.icon:SetPoint("BOTTOMRIGHT", -t, t)
end

local function SetBlink(f, on)
    if not f.blink then return end
    if on and not f.blink:IsPlaying() then f.blink:Play()
    elseif not on and f.blink:IsPlaying() then f.blink:Stop() end
end

-- which: "normal" | "ready" | "ending" | "down"
local function SetIconBorder(f, which)
    local keys = {
        normal = { "timerBorderColor", "timerBorderAlpha", { 0, 0, 0 } },
        ready  = { "timerReadyColor", "timerReadyAlpha", { 0.72, 0.55, 1.0 } },
        ending = { "timerEndingColor", "timerEndingAlpha", { 1, 0.82, 0.2 } },
        down   = { "timerDownColor", "timerDownAlpha", { 1, 0.25, 0.2 } },
    }
    local k = keys[which] or keys.normal
    local r, g, b, a = GetColorTuple(intel[k[1]], k[3], intel[k[2]])
    SetBorderColor(f.border, r, g, b, a)
end

local function UpdateTimers()
    if not timerRow or not intel then return end
    local show = VisibleNow() and intel.showTimers and (ns.IsCat() or not intel.locked)
    if not show then timerRow:Hide() return end
    local t = ns.Coach.GetTimers()
    local size = math.max(14, math.min(64, tonumber(intel.timerIconSize) or 26))
    local spacing = math.max(0, tonumber(intel.timerSpacing) or 6)
    local shown = 0
    for _, f in ipairs(timerIcons) do
        local spec = f.spec
        local s = ns.spells[spec.spell]
        local opt = spec.option and intel[spec.option]
        if opt == nil and spec.option then opt = spec.default or false end
        local wanted = not spec.option or opt
        if wanted and (s or not intel.locked) then
            shown = shown + 1
            f:SetSize(size, size)
            LayoutIconBorder(f)
            f:ClearAllPoints()
            f:SetPoint("LEFT", timerRow, "LEFT", (shown - 1) * (size + spacing), 0)
            f.icon:SetTexture((s and s.icon) or spec.fallbackIcon)
            if intel.timerZoom then f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) else f.icon:SetTexCoord(0, 1, 0, 1) end
            StyleFont(f.text, math.max(9, math.floor(size * 0.45)))
            StyleFont(f.hotkey, math.max(7, math.floor(size * 0.3)))
            f.hotkey:SetText((intel.timerHotkeys ~= false and ns.Cast) and ns.Cast.KeyText(spec.key) or "")
            local remaining, dur = t[spec.key], t[spec.key .. "Dur"]
            SetIconCooldown(f, remaining, dur)
            local numbers = intel.timerNumbers ~= false
            if spec.key == "shift" then
                local ready = remaining == nil or remaining <= 0
                f.text:SetText((ready or not numbers) and "" or string.format("%d", math.ceil(remaining)))
                f.icon:SetDesaturated(not ready)
                if f.gate then
                    local thr = math.max(1, tonumber(ns.coach.shiftThreshold) or 50)
                    f.gate:SetMinMaxValues(thr - 1, thr)
                    local e = ns.RawPower(ns.POWER_ENERGY)
                    if e ~= nil and ready then pcall(f.gate.SetValue, f.gate, e) else f.gate:SetValue(thr - 1) end
                end
                SetIconBorder(f, ready and "ready" or "normal")
                -- "Shifting Power: only show when ready": fade it while it's on cooldown.
                f.faded = (intel.timerShiftOnlyReady and intel.locked and not ready) and true or false
                f:SetAlpha(f.faded and 0 or 1)
                SetBlink(f, false)
            else
                local up = remaining and remaining > 0
                local warn = math.max(0, tonumber(intel.timerWarnTime) or 3)
                local ending = up and warn > 0 and remaining <= warn
                -- Applied to this target and fallen off during this fight: keep showing the warning.
                local fellOff = remaining ~= nil and not up and t.inFight
                -- "Only show when applied": fade it out (keeping its slot, so the row doesn't
                -- jump and click-to-cast stays lined up). Always shown while unlocked.
                f.faded = (intel.timerOnlyApplied and intel.locked and not up and not fellOff) and true or false
                f:SetAlpha(f.faded and 0 or 1)
                SetBlink(f, ending and intel.timerBlink ~= false)
                f.icon:SetDesaturated(not up)
                if up then
                    f.text:SetText(numbers and string.format("%d", math.ceil(remaining)) or "")
                    SetIconBorder(f, ending and "ending" or "normal")
                elseif t.inFight then
                    f.text:SetText(intel.timerDownMark ~= false and "|cffff5544!|r" or "")
                    SetIconBorder(f, "down")
                else
                    f.text:SetText("")
                    SetIconBorder(f, "normal")
                end
            end
            f:Show()
        else
            f:Hide()
        end
    end
    timerRow:SetSize(math.max(1, shown * (size + spacing) - spacing), size)
    timerRow:SetShown(shown > 0)
    UpdateMover(timerRow)
    timerRow:EnableMouse(not intel.locked)
    -- "Hide out of combat" fades the row to nothing instead of hiding it, so the icons keep
    -- their place and the click-to-cast buttons can line up over them when a fight starts.
    if ns.TimersHiddenOOC() then
        timerRow:SetAlpha(0)
    else
        timerRow:SetAlpha(ns.InCombat() and 1 or math.max(0.05, math.min(1, tonumber(intel.oocAlpha) or 1)))
    end
end

-------------------------------------------------------------------------------
-- HUD
-------------------------------------------------------------------------------
local function LayoutEnergyTicks(height)
    for _, t in ipairs(energyTicks) do t:Hide() end
    if not intel.showTicks or not energyBar:IsShown() then return end
    local count = math.max(1, math.min(9, tonumber(intel.tickCount) or 4))
    for i = 1, count do
        local tick = energyTicks[i]
        if not tick then
            tick = energyBar:CreateTexture(nil, "OVERLAY")
            energyTicks[i] = tick
        end
        tick:SetColorTexture(0, 0, 0, 0.55)
        tick:ClearAllPoints()
        tick:SetSize(1, math.max(4, height))
        tick:SetPoint("LEFT", energyBar, "LEFT", math.floor(energyBar:GetWidth() * i / (count + 1)), 0)
        tick:Show()
    end
end

local function LayoutShiftMarker(height)
    if not (intel.showShiftMarker and energyBar:IsShown() and ns.Known("Shifting Power")) or RageMode() then
        shiftMarker:Hide()
        return
    end
    local thr = tonumber(ns.coach.shiftThreshold) or 50
    local frac = math.max(0, math.min(1, thr / ns.MaxEnergy()))
    if intel.reverseFill then frac = 1 - frac end
    local r, g, b, a = GetColorTuple(intel.shiftMarkerColor, { 0.72, 0.55, 1 }, intel.shiftMarkerAlpha)
    local w = math.max(1, math.min(6, tonumber(intel.shiftMarkerWidth) or 2))
    shiftMarker:SetColorTexture(r, g, b, a)
    shiftMarker:ClearAllPoints()
    shiftMarker:SetSize(w, math.max(4, height))
    shiftMarker:SetPoint("LEFT", energyBar, "LEFT", math.floor(energyBar:GetWidth() * frac - w / 2), 0)
    shiftMarker:Show()
end

local function LayoutBars(width, height)
    local layout = intel.barLayout or "stacked"
    local showE = intel.showEnergy and (ns.IsCat() or RageMode())
    local showM = intel.showMana and layout ~= "energyOnly"
    local pad = math.max(0, math.min(8, tonumber(intel.barPad) or 2))
    local gap = math.max(0, math.min(12, tonumber(intel.barGap) or 2))
    local ratio = math.max(0.15, math.min(0.85, tonumber(intel.manaRatio) or 0.5))
    local usableH = math.max(4, height - pad * 2)
    local usableW = math.max(10, width - pad * 2)
    energyBar:ClearAllPoints()
    manaBar:ClearAllPoints()
    energyBar:SetShown(showE)
    manaBar:SetShown(showM)
    local eH = usableH
    if showE and showM then
        if layout == "sideBySide" then
            local mW = math.floor((usableW - gap) * ratio)
            local eW = usableW - gap - mW
            energyBar:SetPoint("TOPLEFT", hud, "TOPLEFT", pad, -pad)
            energyBar:SetSize(eW, usableH)
            manaBar:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -pad, -pad)
            manaBar:SetSize(mW, usableH)
        else
            local mH = math.max(2, math.floor((usableH - gap) * ratio))
            eH = math.max(2, usableH - gap - mH)
            local top, bottom = energyBar, manaBar
            local topH, bottomH = eH, mH
            if layout == "manaTop" then top, bottom, topH, bottomH = manaBar, energyBar, mH, eH end
            top:SetPoint("TOPLEFT", hud, "TOPLEFT", pad, -pad)
            top:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -pad, -pad)
            top:SetHeight(topH)
            bottom:SetPoint("BOTTOMLEFT", hud, "BOTTOMLEFT", pad, pad)
            bottom:SetPoint("BOTTOMRIGHT", hud, "BOTTOMRIGHT", -pad, pad)
            bottom:SetHeight(bottomH)
        end
    elseif showE then
        energyBar:SetPoint("TOPLEFT", hud, "TOPLEFT", pad, -pad)
        energyBar:SetPoint("BOTTOMRIGHT", hud, "BOTTOMRIGHT", -pad, pad)
    elseif showM then
        manaBar:SetPoint("TOPLEFT", hud, "TOPLEFT", pad, -pad)
        manaBar:SetPoint("BOTTOMRIGHT", hud, "BOTTOMRIGHT", -pad, pad)
    end
    LayoutEnergyTicks(eH)
    LayoutShiftMarker(eH)
end

local function StyleBar(bar, c1, a1, c2, a2, fb1, fb2)
    local texPath = BarTexture()
    bar:SetStatusBarTexture(texPath)
    if bar.SetReverseFill then bar:SetReverseFill(intel.reverseFill and true or false) end
    local r, g, b, a = GetColorTuple(c1, fb1, a1)
    local tex = bar:GetStatusBarTexture()
    local done = false
    if intel.gradient and tex and tex.SetGradient and CreateColor then
        local r2, g2, b2, a2v = GetColorTuple(c2, fb2, a2)
        bar:SetStatusBarColor(1, 1, 1, 1)
        done = pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(r, g, b, a), CreateColor(r2, g2, b2, a2v))
    end
    if not done then bar:SetStatusBarColor(r, g, b, a) end
    local er, eg, eb, ea = GetColorTuple(intel.emptyColor, { 0, 0, 0 }, intel.emptyAlpha)
    bar.bg:SetTexture(texPath)
    bar.bg:SetVertexColor(er, eg, eb, ea)
    bar.bg:SetShown(ea > 0)
end

local function SyncBar(bar, powerType)
    local cur, max = ns.RawPower(powerType), ns.RawPowerMax(powerType)
    if cur == nil then return end
    if max ~= nil then pcall(bar.SetMinMaxValues, bar, 0, max) end
    pcall(bar.SetValue, bar, cur)
end

-- Number on a bar: formatted when readable, raw (hidden value straight to the widget) in combat.
local function SetPowerText(fs, powerType, asPercent)
    local plain, max = ns.Power(powerType), ns.PowerMax(powerType)
    if plain then
        if asPercent and max and max > 0 then
            fs:SetText(string.format("%d%%", math.floor(plain / max * 100 + 0.5)))
        else
            fs:SetText(string.format("%d", plain))
        end
        return
    end
    local raw = ns.RawPower(powerType)
    if raw == nil or not pcall(fs.SetText, fs, raw) then fs:SetText("") end
end

local function PlaceText(fs, bar, pos)
    fs:ClearAllPoints()
    if pos == "center" then fs:SetPoint("CENTER", bar, "CENTER", 0, 0)
    elseif pos == "right" then fs:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
    else fs:SetPoint("LEFT", bar, "LEFT", 4, 0) end
end

local function UpdateBars()
    local show = VisibleNow() and (intel.showEnergy or intel.showMana or not intel.locked)
    if not show then
        hud:Hide()
        return
    end
    hud:Show()
    hud:SetAlpha(ns.InCombat() and 1 or math.max(0.05, math.min(1, tonumber(intel.oocAlpha) or 1)))
    UpdateMover(hud)
    hud:EnableMouse(not (intel.locked and intel.clickThrough))

    local width = math.max(60, math.min(800, tonumber(intel.width) or 400))
    local height = math.max(6, math.min(80, tonumber(intel.height) or 28))
    hud:SetSize(width, height)
    LayoutBars(width, height)

    local isCat = ns.IsCat()
    local rage = RageMode()
    if rage then
        StyleBar(energyBar, intel.rageColor, intel.rageAlpha, intel.rageColor2, intel.rageAlpha2, { 0.86, 0.14, 0.12 }, { 1, 0.38, 0.22 })
    else
        StyleBar(energyBar, intel.energyColor, intel.energyAlpha, intel.energyColor2, intel.energyAlpha2, P.energy, { 1, 0.42, 0.1 })
    end
    StyleBar(manaBar, intel.manaColor, intel.manaAlpha, intel.manaColor2, intel.manaAlpha2, P.mana, { 0.08, 0.22, 0.65 })
    if energyBar:IsShown() then SyncBar(energyBar, rage and ns.POWER_RAGE or ns.POWER_ENERGY) end
    if manaBar:IsShown() then SyncBar(manaBar, ns.POWER_MANA) end


    local tr, tg, tb, ta = GetColorTuple(intel.textColor, P.text, intel.textAlpha)
    local fsize = math.max(6, math.min(32, tonumber(intel.fontSize) or 11))
    StyleFont(hudText, fsize)
    StyleFont(energyNum, math.max(6, fsize - 1))
    StyleFont(manaNum, math.max(6, fsize - 1))
    for _, fs in ipairs({ energyNum, manaNum, hudText }) do fs:SetTextColor(tr, tg, tb, ta) end
    local showNums = intel.showBarText ~= false
    energyNum:SetShown(showNums and intel.energyTextPos ~= "hidden" and energyBar:IsShown())
    manaNum:SetShown(showNums and intel.manaTextPos ~= "hidden" and manaBar:IsShown())
    PlaceText(energyNum, energyBar, intel.energyTextPos)
    PlaceText(manaNum, manaBar, intel.manaTextPos)
    if energyNum:IsShown() then
        if rage then SetPowerText(energyNum, ns.POWER_RAGE, false)
        else SetPowerText(energyNum, ns.POWER_ENERGY, intel.energyAsPercent ~= false) end
    end
    if manaNum:IsShown() then SetPowerText(manaNum, ns.POWER_MANA, intel.manaExact == false) end

    hudText:ClearAllPoints()
    if intel.flagsTextPos == "above" then hudText:SetPoint("BOTTOM", hud, "TOP", 0, 2)
    elseif intel.flagsTextPos == "below" then hudText:SetPoint("TOP", hud, "BOTTOM", 0, -2)
    else hudText:SetPoint("CENTER", hud, "CENTER", 0, 0) end
    local flags = {}
    if intel.showPoised and isCat and ns.Coach.poisedNow and not ns.InCombat() then
        flags[#flags + 1] = "|cff66ff99POISED|r"
    end
    if intel.showShiftingPower and isCat and ns.Coach.ShiftReady() and not intel.showTimers then
        flags[#flags + 1] = "|cffb78cffSHIFT READY|r"
    end
    hudText:SetText(table.concat(flags, "  "))

    if intel.background then
        local r, g, b = GetColorTuple(intel.bgColor, P.bg, 1)
        hudBackground:Show()
        hudBackground:SetColorTexture(r, g, b, math.max(0.05, math.min(1, tonumber(intel.opacity) or 0.84)))
    else
        hudBackground:Hide()
    end
    local showOut = intel.border ~= false
    local bs = math.max(1, math.min(6, tonumber(intel.borderSize) or 1))
    local orr, og, ob, oa = GetColorTuple(intel.outlineColor, P.claw, intel.outlineAlpha)
    borderTop:SetHeight(bs); borderBottom:SetHeight(bs); borderLeft:SetWidth(bs); borderRight:SetWidth(bs)
    for _, tex in ipairs({ borderTop, borderBottom, borderLeft, borderRight }) do
        tex:SetShown(showOut)
        tex:SetColorTexture(orr, og, ob, oa)
    end
end

UpdateHUD = function()
    if not hud or not intel then return end
    UpdateBars()
    local comboShow = VisibleNow() and intel.showCombo and (ns.IsCat() or not intel.locked)
    if comboShow and intel.locked and intel.cpHideNoTarget and TargetAttached("combo") then
        comboShow = UnitExists and UnitExists("target") or false
        -- Nameplate off screen (or nameplates turned off): nothing to sit on, so hide.
        if comboShow and intel.cpAttach == "nameplate" and cpFrame and cpFrame.anchorMissing then comboShow = false end
    end
    UpdateCombo(comboShow)
    if cpFrame then
        cpFrame:SetAlpha(ns.InCombat() and 1 or math.max(0.05, math.min(1, tonumber(intel.oocAlpha) or 1)))
    end
    UpdateTimers()
end

local function NewBar()
    local bar = CreateFrame("StatusBar", nil, hud)
    bar:SetStatusBarTexture(BAR_TEX)
    bar:SetFrameLevel(hud:GetFrameLevel() + 1)
    bar.bg = bar:CreateTexture(nil, "BACKGROUND")
    bar.bg:SetAllPoints()
    return bar
end

local function CreateHUD()
    if hud then return end
    hud = CreateFrame("Frame", "FurballIntelligenceHUD", UIParent)
    hud:SetSize(400, 28)
    hud:SetFrameStrata("MEDIUM")
    hud:SetClampedToScreen(true)
    hud:EnableMouse(true)

    hudBackground = hud:CreateTexture(nil, "BACKGROUND")
    hudBackground:SetAllPoints()
    energyBar = NewBar()
    manaBar = NewBar()
    shiftMarker = energyBar:CreateTexture(nil, "OVERLAY", nil, 2)

    borderTop = hud:CreateTexture(nil, "BORDER")
    borderTop:SetPoint("TOPLEFT"); borderTop:SetPoint("TOPRIGHT")
    borderBottom = hud:CreateTexture(nil, "BORDER")
    borderBottom:SetPoint("BOTTOMLEFT"); borderBottom:SetPoint("BOTTOMRIGHT")
    borderLeft = hud:CreateTexture(nil, "BORDER")
    borderLeft:SetPoint("TOPLEFT"); borderLeft:SetPoint("BOTTOMLEFT")
    borderRight = hud:CreateTexture(nil, "BORDER")
    borderRight:SetPoint("TOPRIGHT"); borderRight:SetPoint("BOTTOMRIGHT")

    CreateComboFrame()
    CreateTimerRow()

    textOverlay = CreateFrame("Frame", nil, hud)
    textOverlay:SetAllPoints()
    textOverlay:SetFrameLevel(hud:GetFrameLevel() + 4)
    hudText = MakeFont(textOverlay, 11, P.text, "OUTLINE")
    energyNum = MakeFont(textOverlay, 10, P.text, "OUTLINE")
    manaNum = MakeFont(textOverlay, 10, P.text, "OUTLINE")

    hud:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            if _G.FurballToggleConfig then _G.FurballToggleConfig() end
        elseif button == "LeftButton" and intel.locked then
            ShowReport(activeTab or "last")
        end
    end)
    MakeMovable(hud, "bars")
    RefreshLayout()

    -- Timers tick at 10 Hz.
    local acc = 0
    hud:SetScript("OnUpdate", function(_, elapsed)
        acc = acc + elapsed
        if acc < 0.1 then return end
        acc = 0
        UpdateTimers()
    end)
end

-------------------------------------------------------------------------------
-- Report window: Last fight / History / Gear
-------------------------------------------------------------------------------
local W, H = 580, 540
local ROW_H = 26

local function SetBody(text)
    reportBody:SetText(text or "")
    local h = math.ceil(reportBody:GetStringHeight()) + 20
    reportChild:SetHeight(math.max(h, reportScroll:GetHeight()))
    reportScroll:SetVerticalScroll(0)
end

local function SetTabVisuals(sel)
    for key, btn in pairs(reportTabs) do
        local on = key == sel
        btn.bg:SetColorTexture(on and 0.16 or P.card[1], on and 0.14 or P.card[2], on and 0.11 or P.card[3], 1)
        btn.line:SetShown(on)
        local c = on and P.amber or P.muted
        btn.label:SetTextColor(c[1], c[2], c[3], 1)
    end
end

local function ShowListMode(on)
    for _, row in ipairs(historyRows) do row:Hide() end
    historyFooter:SetShown(on)
    clearBtn:SetShown(on)
    reportScroll:SetShown(not on)
    backBtn:Hide()
end

local function RefreshHistoryList()
    ShowListMode(true)
    local list = ns.Coach.History()
    for i, row in ipairs(historyRows) do
        local s = list[i]
        if s then
            row.idx:SetText(string.format("#%d", i))
            row.info:SetText(ns.Coach.SummaryLine(s))
            row:Show()
        end
    end
    if #list == 0 then
        historyFooter:SetText("|cff8e93a2No fights saved yet. Fights show up once you use a cat ability on something.|r")
    else
        historyFooter:SetText(string.format("|cff8e93a2%d of %d fights saved. Click a fight to see its review.|r", #list, 10))
    end
end

local function CreateReportWindow()
    if report then return end
    local p = CreateFrame("Frame", "FurballPerformanceWindow", UIParent)
    p:SetSize(W, H)
    p:SetPoint("CENTER")
    p:SetFrameStrata("DIALOG")
    p:SetToplevel(true)
    p:SetMovable(true)
    p:EnableMouse(true)
    p:SetClampedToScreen(true)
    if UISpecialFrames then tinsert(UISpecialFrames, "FurballPerformanceWindow") end
    local bg = p:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(P.bg[1], P.bg[2], P.bg[3], 0.98)
    MakeFlatBorder(p, { 0, 0, 0, 1 }, 1)

    local hdr = CreateFrame("Frame", nil, p)
    hdr:SetPoint("TOPLEFT"); hdr:SetPoint("TOPRIGHT"); hdr:SetHeight(38)
    hdr:EnableMouse(true)
    hdr:RegisterForDrag("LeftButton")
    hdr:SetScript("OnDragStart", function() p:StartMoving() end)
    hdr:SetScript("OnDragStop", function() p:StopMovingOrSizing() end)
    local hbg = hdr:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    hbg:SetColorTexture(P.surface[1], P.surface[2], P.surface[3], 1)
    local hline = hdr:CreateTexture(nil, "OVERLAY")
    hline:SetPoint("BOTTOMLEFT"); hline:SetPoint("BOTTOMRIGHT"); hline:SetHeight(1)
    hline:SetColorTexture(P.amber[1], P.amber[2], P.amber[3], 0.55)
    local paw = hdr:CreateTexture(nil, "OVERLAY")
    paw:SetSize(20, 20)
    paw:SetPoint("LEFT", 12, 0)
    paw:SetTexture(ns.LOGO)
    ns.TintLogo(paw)
    ns.HairballOnClick(paw, "report")
    local title = MakeFont(hdr, 14, P.amber, "")
    title:SetPoint("LEFT", paw, "RIGHT", 10, 0)
    title:SetText("Furball  |  The Litter Box")
    local closeBtn = CreateFrame("Button", nil, hdr)
    closeBtn:SetSize(38, 38)
    closeBtn:SetPoint("RIGHT")
    local x = MakeFont(closeBtn, 14, P.muted, "")
    x:SetPoint("CENTER", 0, 1)
    x:SetText("X")
    local chl = closeBtn:CreateTexture(nil, "HIGHLIGHT")
    chl:SetAllPoints()
    chl:SetColorTexture(0.85, 0.22, 0.22, 0.35)
    closeBtn:SetScript("OnClick", function() p:Hide() end)

    local tabSpecs = { { key = "last", text = "Last Fight" }, { key = "history", text = "History" }, { key = "gear", text = "Gear" } }
    local tabW = math.floor((W - 28 - 16) / 3)
    for i, spec in ipairs(tabSpecs) do
        local tb = CreateFrame("Button", nil, p)
        tb:SetSize(tabW, 24)
        tb:SetPoint("TOPLEFT", 14 + (i - 1) * (tabW + 8), -48)
        tb.bg = tb:CreateTexture(nil, "BACKGROUND")
        tb.bg:SetAllPoints()
        tb.line = tb:CreateTexture(nil, "OVERLAY")
        tb.line:SetPoint("BOTTOMLEFT"); tb.line:SetPoint("BOTTOMRIGHT"); tb.line:SetHeight(2)
        tb.line:SetColorTexture(P.amber[1], P.amber[2], P.amber[3], 0.9)
        local thl = tb:CreateTexture(nil, "HIGHLIGHT")
        thl:SetAllPoints()
        thl:SetColorTexture(1, 1, 1, 0.05)
        tb.label = MakeFont(tb, 11, P.muted, "")
        tb.label:SetPoint("CENTER")
        tb.label:SetText(spec.text)
        MakeFlatBorder(tb, P.line, 1)
        tb:SetScript("OnClick", function() selectedHistory = nil; ShowReport(spec.key) end)
        reportTabs[spec.key] = tb
    end

    local card = CreateFrame("Frame", nil, p)
    card:SetPoint("TOPLEFT", 14, -82)
    card:SetPoint("BOTTOMRIGHT", -14, 14)
    local cbg = card:CreateTexture(nil, "BACKGROUND")
    cbg:SetAllPoints()
    cbg:SetColorTexture(P.card[1], P.card[2], P.card[3], 1)
    MakeFlatBorder(card, P.line, 1)

    reportScroll = CreateFrame("ScrollFrame", nil, card)
    reportScroll:SetPoint("TOPLEFT", 12, -12)
    reportScroll:SetPoint("BOTTOMRIGHT", -12, 10)
    reportChild = CreateFrame("Frame", nil, reportScroll)
    reportChild:SetSize(W - 28 - 24, 10)
    reportScroll:SetScrollChild(reportChild)
    reportScroll:EnableMouseWheel(true)
    reportScroll:SetScript("OnMouseWheel", function(self, delta)
        local maxScroll = math.max(0, reportChild:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(math.max(0, math.min(maxScroll, self:GetVerticalScroll() - delta * 40)))
    end)
    reportBody = reportChild:CreateFontString(nil, "OVERLAY")
    reportBody:SetFont(FONT_DEFAULT, 11, "")
    reportBody:SetJustifyH("LEFT")
    reportBody:SetJustifyV("TOP")
    reportBody:SetSpacing(3)
    reportBody:SetPoint("TOPLEFT")
    reportBody:SetWidth(W - 28 - 30)
    reportBody:SetTextColor(P.text[1], P.text[2], P.text[3], 1)

    backBtn = CreateFrame("Button", nil, card)
    backBtn:SetSize(110, 20)
    backBtn:SetPoint("TOPRIGHT", -10, -10)
    backBtn:SetFrameLevel(card:GetFrameLevel() + 5)
    local bbg = backBtn:CreateTexture(nil, "BACKGROUND")
    bbg:SetAllPoints()
    bbg:SetColorTexture(0.15, 0.14, 0.12, 1)
    MakeFlatBorder(backBtn, P.amber, 1)
    local blbl = MakeFont(backBtn, 10, P.amber, "")
    blbl:SetPoint("CENTER")
    blbl:SetText("< Back to History")
    backBtn:SetScript("OnClick", function() selectedHistory = nil; ShowReport("history") end)
    backBtn:Hide()

    for i = 1, 10 do
        local row = CreateFrame("Button", nil, card)
        row:SetSize(W - 28 - 20, ROW_H - 3)
        row:SetPoint("TOPLEFT", 10, -10 - (i - 1) * ROW_H)
        local rbg = row:CreateTexture(nil, "BACKGROUND")
        rbg:SetAllPoints()
        rbg:SetColorTexture(0.065, 0.068, 0.082, 0.95)
        local rhl = row:CreateTexture(nil, "HIGHLIGHT")
        rhl:SetAllPoints()
        rhl:SetColorTexture(1.0, 0.76, 0.22, 0.12)
        MakeFlatBorder(row, { 1, 1, 1, 0.05 }, 1)
        row.idx = MakeFont(row, 11, P.claw, "")
        row.idx:SetPoint("LEFT", 8, 0)
        row.info = MakeFont(row, 11, P.text, "")
        row.info:SetPoint("LEFT", 42, 0)
        row:SetScript("OnClick", function()
            if ns.Coach.History()[i] then selectedHistory = i; ShowReport("history") end
        end)
        row:Hide()
        historyRows[i] = row
    end

    historyFooter = MakeFont(card, 11, P.muted, "")
    historyFooter:SetPoint("TOPLEFT", 12, -14 - 10 * ROW_H)
    historyFooter:SetWidth(W - 28 - 160)
    historyFooter:SetJustifyH("LEFT")

    clearBtn = CreateFrame("Button", nil, card)
    clearBtn:SetSize(120, 22)
    clearBtn:SetPoint("TOPRIGHT", -10, -10 - 10 * ROW_H)
    local clbg = clearBtn:CreateTexture(nil, "BACKGROUND")
    clbg:SetAllPoints()
    clbg:SetColorTexture(0.15, 0.10, 0.10, 1)
    MakeFlatBorder(clearBtn, { 1, 0.4, 0.3, 0.6 }, 1)
    local cllbl = MakeFont(clearBtn, 10, { 1, 0.6, 0.5, 1 }, "")
    cllbl:SetPoint("CENTER")
    cllbl:SetText("Clear History")
    clearBtn:SetScript("OnClick", function() ns.Coach.ClearHistory(); ShowReport("history") end)

    report = p
end

ShowReport = function(which)
    if not report then CreateReportWindow() end
    activeTab = (which == "history" or which == "gear") and which or "last"
    SetTabVisuals(activeTab)
    if activeTab == "history" then
        local list = ns.Coach.History()
        if selectedHistory and list[selectedHistory] then
            ShowListMode(false)
            backBtn:Show()
            SetBody(ns.Coach.BuildReport(list[selectedHistory], string.format("|cffff8c24FIGHT #%d|r", selectedHistory)))
        else
            selectedHistory = nil
            RefreshHistoryList()
        end
    elseif activeTab == "gear" then
        ShowListMode(false)
        if ns.InCombat() then
            SetBody("|cffffc34dGEAR|r\n\n|cff8e93a2Stats are hidden in combat. Open this again after the fight.|r")
        else
            SetBody(ns.Gear.BuildReport())
        end
    else
        ShowListMode(false)
        local live = ns.Coach.Current()
        if live then
            SetBody(ns.Coach.BuildReport(live, "|cff66ff99CURRENT FIGHT (LIVE)|r"))
        else
            SetBody(ns.Coach.BuildReport(ns.Coach.History()[1], "|cffffc34dLAST FIGHT|r"))
        end
    end
    report:Show()
end
ns.ShowReport = ShowReport

-- Refresh the open window when a fight ends or gear changes.
local function RefreshOpenReport()
    if report and report:IsShown() then
        if activeTab == "last" or (activeTab == "history" and not selectedHistory) or (activeTab == "gear" and not ns.InCombat()) then
            ShowReport(activeTab)
        end
    end
end

-------------------------------------------------------------------------------
-- Minimap button
-------------------------------------------------------------------------------
-- Uses LibDataBroker + LibDBIcon (bundled in Libs\, same as Questie and most addons), so the
-- button follows square and custom minimaps (ElvUI etc.) and minimap button collectors can grab it.
local LDBIcon
local function MinimapDB()
    if type(intel.minimapIcon) ~= "table" then
        intel.minimapIcon = { hide = intel.minimap == false, minimapPos = tonumber(intel.minimapAngle) or 220 }
    end
    intel.minimapIcon.hide = intel.minimap == false
    return intel.minimapIcon
end

local function CreateMinimapButton()
    if miniButton then return end
    local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
    LDBIcon = LibStub and LibStub("LibDBIcon-1.0", true)
    if not LDB or not LDBIcon then return end
    miniButton = LDB:NewDataObject("Furball", {
        type = "launcher",
        label = "Furball",
        icon = ns.LOGO,
        -- Zoomed out to about 80% and a touch low, so the ears clear the round border.
        -- (LibDBIcon re-centres and resizes the icon itself, but always keeps these coords;
        -- the logo's edges are transparent, so showing past them just adds empty space.)
        iconCoords = { -0.2, 1.2, -0.26, 1.14 },
        OnClick = function(frame, button)
            ns.PlayHairballOn(frame and frame.icon, "minimap")
            if button == "RightButton" then
                if _G.FurballToggleConfig then _G.FurballToggleConfig() end
            else
                ShowReport("last")
            end
        end,
        OnTooltipShow = function(tt)
            tt:AddLine("Furball - " .. (FurballConfig.subtitle or ""), 1, 0.78, 0.25)
            tt:AddLine("Left-click: The Litter Box (fights + gear)", 0.9, 0.9, 0.9)
            tt:AddLine("Right-click: Options", 0.9, 0.9, 0.9)
            tt:AddLine("Drag: move it around the minimap", 0.6, 0.6, 0.6)
        end,
    })
    ns.TintLogo()
    LDBIcon:Register("Furball", miniButton, MinimapDB())
end

local function UpdateMinimapButton()
    if LDBIcon and miniButton then LDBIcon:Refresh("Furball", MinimapDB()) end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
-- 2.1 -> 2.2: combo points / timers used to hang off the bars with their own position lists.
local function MigrateLayout()
    if intel.layoutVersion == 2 then return end
    local old = intel.cpAnchor
    if old == "targethealth" then
        intel.cpAttach, intel.cpSide = "targethealth", "above"
    elseif old == "free" then
        intel.cpAttach = "screen"
    elseif old == "inside" then
        intel.cpAttach, intel.cpSide = "bars", "center"
    elseif old then
        intel.cpAttach, intel.cpSide = "bars", old
    end
    if intel.timerPosition then intel.timerAttach, intel.timerSide = "bars", intel.timerPosition end
    intel.cpAnchor, intel.cpFreeX, intel.cpFreeY, intel.timerPosition = nil, nil, nil, nil
    intel.layoutVersion = 2
end

-- 2.3: new out-of-the-box look. Anything still on the old default moves to the new default;
-- anything the player changed stays as they set it.
local OLD_LOOK = {
    dotSize = 11, barTexture = "Interface\\TargetingFrame\\UI-StatusBar", barTextureName = "Blizzard",
    manaRatio = 0.5, barGap = 2, gradient = false, energyColor2 = { 1.00, 0.42, 0.10 }, energyAlpha2 = 0.85,
    manaColor2 = { 0.08, 0.22, 0.65 }, manaAlpha2 = 0.85, emptyAlpha = 0.0, cpSpacing = 0, cpFullChange = false,
    timerIconSize = 26, timerSpacing = 6, y = -145, width = 400, height = 28, fontSize = 11,
    energyAlpha = 0.85, manaAlpha = 0.85, outlineColor = { 1.00, 0.52, 0.14 }, outlineAlpha = 0.75,
}
local function SameValue(a, b)
    if type(a) == "table" and type(b) == "table" then
        for i = 1, 3 do
            if math.abs((tonumber(a[i]) or -1) - (tonumber(b[i]) or -2)) > 0.001 then return false end
        end
        return true
    end
    if type(a) == "number" and type(b) == "number" then return math.abs(a - b) < 0.001 end
    return a == b
end
local function MigrateLook()
    if (tonumber(intel.lookVersion) or 0) >= 2 then return end
    local D = FurballConfig.intelligenceDefaults
    for key, old in pairs(OLD_LOOK) do
        if intel[key] == nil or SameValue(intel[key], old) then
            local new = D[key]
            intel[key] = (type(new) == "table") and { new[1], new[2], new[3] } or new
        end
    end
    intel.lookVersion = 2
end

ns.OnProfile(function()
    intel = ns.intel
    MigrateLayout()
    MigrateLook()
    ns.TintLogo()
    UpdateMinimapButton()
    RefreshLayout()
    UpdateHUD()
    RefreshOpenReport()
end)

ns.OnReady(function()
    intel = ns.intel
    MigrateLayout()
    MigrateLook()
    ns.Coach.onUpdate = function() UpdateHUD(); RefreshOpenReport() end
    ns.Gear.onUpdate = RefreshOpenReport
end)

ns.On("PLAYER_ENTERING_WORLD", function()
    CreateHUD()
    CreateMinimapButton()
    RefreshLayout()
    UpdateHUD()
    -- Unit frame addons (ElvUI etc.) may finish building their frames a moment later.
    C_Timer.After(2, function() RefreshLayout(); UpdateHUD() end)
end)

local function PlayerOnly(_, unit) if unit == "player" then UpdateHUD() end end
ns.On("UNIT_POWER_FREQUENT", PlayerOnly)
ns.On("UNIT_POWER_UPDATE", PlayerOnly)
ns.On("UNIT_MAXPOWER", PlayerOnly)
ns.On("UNIT_DISPLAYPOWER", PlayerOnly)
ns.On("UNIT_AURA", PlayerOnly)
ns.On("UPDATE_SHAPESHIFT_FORM", function() UpdateHUD() end)
ns.On("PLAYER_TARGET_CHANGED", function()
    if TargetAttached("bars") or TargetAttached("combo") or TargetAttached("timers") then RefreshLayout() end
    UpdateHUD()
end)
ns.On("PLAYER_REGEN_ENABLED", function() UpdateHUD() end)
-- The target's nameplate comes and goes as it walks on and off screen.
local function NameplateChanged(_, unit)
    if not intel then return end
    if intel.cpAttach ~= "nameplate" and intel.timerAttach ~= "nameplate" and intel.anchorTo ~= "nameplate" then return end
    if unit and UnitIsUnit and not UnitIsUnit(unit, "target") then return end
    RefreshLayout()
    UpdateHUD()
end
ns.On("NAME_PLATE_UNIT_ADDED", NameplateChanged)
ns.On("NAME_PLATE_UNIT_REMOVED", function(e, unit)
    -- the plate is still mapped to the unit during this event; re-check next frame
    if C_Timer then C_Timer.After(0, function() NameplateChanged(e) end) else NameplateChanged(e) end
end)
ns.On("PLAYER_REGEN_DISABLED", function() UpdateHUD() end)
ns.On("SPELLS_CHANGED", function() UpdateHUD() end)

-------------------------------------------------------------------------------
-- Public hooks used by the options window
-------------------------------------------------------------------------------
_G.FurballShowReport = function(which) ShowReport(which or "last") end

_G.FurballRefreshIntelligence = function()
    if not intel then return end
    ns.TintLogo()
    RefreshLayout()
    UpdateMinimapButton()
    UpdateHUD()
end

_G.FurballResetIntelligencePosition = function()
    if not intel then return end
    local D = FurballConfig.intelligenceDefaults
    intel.point, intel.x, intel.y = "CENTER", 0, -170
    intel.barsPos, intel.cpPos, intel.timerPos = nil, nil, nil
    for _, k in ipairs({ "anchorTo", "anchorSide", "anchorX", "anchorY", "cpAttach", "cpSide", "cpX", "cpY",
        "timerAttach", "timerSide", "timerX", "timerY" }) do
        intel[k] = D[k]
    end
    RefreshLayout()
end

_G.FurballResetIntelligenceSettings = function()
    if not intel then return end
    for key, value in pairs(FurballConfig.intelligenceDefaults) do
        if type(value) == "table" then
            local copy = {}
            for i, v in ipairs(value) do copy[i] = v end
            intel[key] = copy
        else
            intel[key] = value
        end
    end
    intel.layoutVersion, intel.lookVersion = 2, 2
    _G.FurballResetIntelligencePosition()
end

ns.Command("report", function() ShowReport("last") end, "Last fight review (also left-click the HUD or minimap icon)")
ns.Command("history", function() ShowReport("history") end, "Saved fights")
ns.Command("hud", function()
    intel.hudEnabled = not intel.hudEnabled
    UpdateHUD()
end, "Toggle the HUD")
ns.Command("minimap", function()
    intel.minimap = intel.minimap == false
    UpdateMinimapButton()
end, "Toggle the minimap button")
