local ADDON_NAME, ns = ...

local db
local optionsWin, refreshOptionsFn, colorPopup

local FONT = "Fonts\\FRIZQT__.TTF"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local T = {
    bg     = { 0.055, 0.055, 0.065, 0.97 },
    side   = { 0.085, 0.085, 0.10,  1 },
    card   = { 0.11,  0.11,  0.13,  1 },
    line   = { 1, 1, 1, 0.07 },
    edge   = { 0, 0, 0, 1 },
    accent = { 1, 0.78, 0.25 },
    text   = { 0.92, 0.92, 0.92 },
    muted  = { 0.56, 0.56, 0.60 },
    off    = { 0.24, 0.24, 0.27, 1 },
    hover  = { 1, 1, 1, 0.05 },
}

local STYLE_DEFAULTS = {
    energyColor  = { 0.96, 0.72, 0.16 },
    energyAlpha  = 0.85,
    manaColor    = { 0.25, 0.58, 0.98 },
    manaAlpha    = 0.85,
    cpColor      = { 1.00, 0.76, 0.22 },
    cpAlpha      = 1.00,
    textColor    = { 0.93, 0.94, 0.96 },
    textAlpha    = 1.00,
    outlineColor = { 1.00, 0.52, 0.14 },
    outlineAlpha = 0.75,
}

local function Fill(tex, c, a)
    tex:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
end

local function MakeText(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(FONT, size or 12, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    local c = color or T.text
    fs:SetTextColor(c[1], c[2], c[3])
    fs:SetJustifyH("LEFT")
    return fs
end

local function MakeBorder(frame, c)
    c = c or T.edge
    local function edge(a1, a2, w, h)
        local tex = frame:CreateTexture(nil, "BORDER")
        Fill(tex, c)
        tex:SetPoint(a1)
        tex:SetPoint(a2)
        if w then tex:SetWidth(w) else tex:SetHeight(h) end
    end
    edge("TOPLEFT", "TOPRIGHT", nil, 1)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end

local function CopyDefaults(source, destination)
    for key, value in pairs(source) do
        if type(value) == "table" then
            if type(destination[key]) ~= "table" then destination[key] = {} end
            CopyDefaults(value, destination[key])
        elseif destination[key] == nil then
            destination[key] = value
        end
    end
end

local function HSVToRGB(h, s, v)
    h = (h % 360 + 360) % 360
    s = math.max(0, math.min(1, s or 0))
    v = math.max(0, math.min(1, v or 1))
    local c = v * s
    local x = c * (1 - math.abs((h / 60) % 2 - 1))
    local m = v - c
    local r1, g1, b1 = 0, 0, 0
    if h < 60 then r1, g1, b1 = c, x, 0
    elseif h < 120 then r1, g1, b1 = x, c, 0
    elseif h < 180 then r1, g1, b1 = 0, c, x
    elseif h < 240 then r1, g1, b1 = 0, x, c
    elseif h < 300 then r1, g1, b1 = x, 0, c
    else r1, g1, b1 = c, 0, x end
    return r1 + m, g1 + m, b1 + m
end

local function RGBToHSV(r, g, b)
    r, g, b = r or 0, g or 0, b or 0
    local mx = math.max(r, g, b)
    local mn = math.min(r, g, b)
    local d = mx - mn
    local h = 0
    if d > 0.0001 then
        if mx == r then h = 60 * (((g - b) / d) % 6)
        elseif mx == g then h = 60 * (((b - r) / d) + 2)
        else h = 60 * (((r - g) / d) + 4) end
    end
    local s = (mx <= 0.0001) and 0 or (d / mx)
    return h, s, mx
end

-------------------------------------------------------------------------------
-- Custom Color & Alpha Wheel Popup
-------------------------------------------------------------------------------
local function CreateColorWheelPopup()
    if colorPopup then return end

    local W, H = 290, 340
    local p = CreateFrame("Frame", "FurballColorWheelPopup", UIParent)
    p:SetSize(W, H)
    p:SetPoint("CENTER", UIParent, "CENTER", 260, 0)
    p:SetFrameStrata("FULLSCREEN_DIALOG")
    p:SetToplevel(true)
    p:SetMovable(true)
    p:SetClampedToScreen(true)
    p:EnableMouse(true)
    p:Hide()
    if UISpecialFrames then tinsert(UISpecialFrames, "FurballColorWheelPopup") end

    local bg = p:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    Fill(bg, T.bg, 0.99)
    MakeBorder(p, { T.accent[1], T.accent[2], T.accent[3], 0.65 })

    local hdr = CreateFrame("Frame", nil, p)
    hdr:SetPoint("TOPLEFT")
    hdr:SetPoint("TOPRIGHT")
    hdr:SetHeight(32)
    hdr:EnableMouse(true)
    hdr:RegisterForDrag("LeftButton")
    hdr:SetScript("OnDragStart", function() p:StartMoving() end)
    hdr:SetScript("OnDragStop", function() p:StopMovingOrSizing() end)
    local hbg = hdr:CreateTexture(nil, "BACKGROUND")
    hbg:SetAllPoints()
    Fill(hbg, T.side)

    local title = MakeText(hdr, 12, T.accent)
    title:SetPoint("LEFT", 12, 0)
    title:SetText("Color & Alpha")

    local closeBtn = CreateFrame("Button", nil, hdr)
    closeBtn:SetSize(32, 32)
    closeBtn:SetPoint("RIGHT")
    local xTxt = MakeText(closeBtn, 13, T.muted)
    xTxt:SetPoint("CENTER", 0, 1)
    xTxt:SetJustifyH("CENTER")
    xTxt:SetText("X")
    closeBtn:SetScript("OnClick", function() p:Hide() end)

    -- 2D Hue/Saturation Picker Box (160x160)
    local wheelSize = 160
    local wheel = CreateFrame("Frame", nil, p)
    wheel:SetSize(wheelSize, wheelSize)
    wheel:SetPoint("TOPLEFT", 16, -44)
    wheel:EnableMouse(true)
    MakeBorder(wheel, T.edge)

    local hueSteps = 12
    local satSteps = 6
    local cellW = wheelSize / hueSteps
    local cellH = wheelSize / satSteps
    local cells = {}

    for col = 0, hueSteps - 1 do
        local hue = (col / hueSteps) * 360
        for row = 0, satSteps - 1 do
            local sat = 1 - (row / (satSteps - 1))
            local cell = wheel:CreateTexture(nil, "BACKGROUND")
            cell:SetSize(cellW + 0.5, cellH + 0.5)
            cell:SetPoint("TOPLEFT", col * cellW, -row * cellH)
            cells[#cells + 1] = { tex = cell, hue = hue, sat = sat }
        end
    end

    local marker = CreateFrame("Frame", nil, wheel)
    marker:SetSize(10, 10)
    marker:SetFrameLevel(wheel:GetFrameLevel() + 2)
    local mRing = marker:CreateTexture(nil, "OVERLAY")
    mRing:SetAllPoints()
    mRing:SetColorTexture(1, 1, 1, 0.95)
    MakeBorder(marker, { 0, 0, 0, 1 })

    -- Right side preview & Reset
    local previewBox = CreateFrame("Frame", nil, p)
    previewBox:SetSize(84, 54)
    previewBox:SetPoint("TOPRIGHT", -16, -44)
    MakeBorder(previewBox, T.edge)
    local prevTex = previewBox:CreateTexture(nil, "ARTWORK")
    prevTex:SetAllPoints()

    local prevLbl = MakeText(p, 10, T.muted)
    prevLbl:SetPoint("TOPLEFT", previewBox, "BOTTOMLEFT", 0, -6)
    prevLbl:SetText("Live Preview")

    local resetBtn = CreateFrame("Button", nil, p)
    resetBtn:SetSize(84, 24)
    resetBtn:SetPoint("BOTTOMRIGHT", -16, 14)
    local rbg = resetBtn:CreateTexture(nil, "BACKGROUND")
    rbg:SetAllPoints()
    Fill(rbg, T.card)
    MakeBorder(resetBtn, { T.accent[1], T.accent[2], T.accent[3], 0.5 })
    local rhl = resetBtn:CreateTexture(nil, "HIGHLIGHT")
    rhl:SetAllPoints()
    Fill(rhl, T.hover)
    local rtxt = MakeText(resetBtn, 11, T.accent)
    rtxt:SetPoint("CENTER")
    rtxt:SetJustifyH("CENTER")
    rtxt:SetText("Reset")

    local doneBtn = CreateFrame("Button", nil, p)
    doneBtn:SetSize(150, 24)
    doneBtn:SetPoint("BOTTOMLEFT", 16, 14)
    local dbg = doneBtn:CreateTexture(nil, "BACKGROUND")
    dbg:SetAllPoints()
    Fill(dbg, T.card)
    MakeBorder(doneBtn, T.line)
    local dtxt = MakeText(doneBtn, 11, T.text)
    dtxt:SetPoint("CENTER")
    dtxt:SetJustifyH("CENTER")
    dtxt:SetText("Done")
    doneBtn:SetScript("OnClick", function() p:Hide() end)

    local state = {
        h = 38, s = 0.85, v = 0.96, a = 0.85,
        onChange = nil, onReset = nil, updating = false,
    }

    local function MakePopupSlider(label, yOff, minV, maxV, step, fmt, getVal, onVal)
        local f = CreateFrame("Frame", nil, p)
        f:SetSize(W - 32, 34)
        f:SetPoint("TOPLEFT", 16, yOff)

        local l = MakeText(f, 11, T.muted)
        l:SetPoint("TOPLEFT")
        l:SetText(label)

        local vTxt = MakeText(f, 11, T.accent)
        vTxt:SetPoint("TOPRIGHT")
        vTxt:SetJustifyH("RIGHT")

        local s = CreateFrame("Slider", nil, f)
        s:SetPoint("TOPLEFT", 0, -16)
        s:SetPoint("TOPRIGHT", 0, -16)
        s:SetHeight(12)
        s:SetOrientation("HORIZONTAL")
        s:EnableMouse(true)
        s:SetMinMaxValues(minV, maxV)
        s:SetValueStep(step)
        if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end

        local tr = s:CreateTexture(nil, "BACKGROUND")
        tr:SetPoint("LEFT")
        tr:SetPoint("RIGHT")
        tr:SetHeight(4)
        Fill(tr, T.off)

        s:SetThumbTexture(WHITE)
        local th = s:GetThumbTexture()
        th:SetSize(8, 12)
        th:SetVertexColor(T.accent[1], T.accent[2], T.accent[3])

        s:SetScript("OnValueChanged", function(_, val)
            val = math.floor(val / step + 0.5) * step
            vTxt:SetText(string.format(fmt, val))
            if not state.updating then
                onVal(val)
            end
        end)

        return {
            set = function(val)
                state.updating = true
                s:SetValue(val)
                vTxt:SetText(string.format(fmt, val))
                state.updating = false
            end
        }
    end

    local valSlider, alphaSlider

    local function ApplyWheelState()
        for _, item in ipairs(cells) do
            local cr, cg, cb = HSVToRGB(item.hue, item.sat, state.v)
            item.tex:SetColorTexture(cr, cg, cb, 1)
        end

        local mx = math.max(0, math.min(1, state.h / 360)) * wheelSize
        local my = (1 - math.max(0, math.min(1, state.s))) * wheelSize
        marker:ClearAllPoints()
        marker:SetPoint("CENTER", wheel, "TOPLEFT", mx, -my)

        local r, g, b = HSVToRGB(state.h, state.s, state.v)
        prevTex:SetColorTexture(r, g, b, state.a)

        if valSlider then valSlider.set(state.v) end
        if alphaSlider then alphaSlider.set(state.a) end

        if state.onChange and not state.updating then
            state.onChange({ r, g, b }, state.a)
        end
    end

    local function PickFromCursor()
        local scale = wheel:GetEffectiveScale()
        local cx, cy = GetCursorPosition()
        cx, cy = cx / scale, cy / scale
        local left = wheel:GetLeft()
        local top = wheel:GetTop()
        if not left or not top then return end
        local rx = math.max(0, math.min(wheelSize, cx - left))
        local ry = math.max(0, math.min(wheelSize, top - cy))
        state.h = (rx / wheelSize) * 360
        state.s = 1 - (ry / wheelSize)
        ApplyWheelState()
    end

    wheel:SetScript("OnMouseDown", function(_, button)
        if button == "LeftButton" then
            PickFromCursor()
            wheel:SetScript("OnUpdate", PickFromCursor)
        end
    end)
    wheel:SetScript("OnMouseUp", function()
        wheel:SetScript("OnUpdate", nil)
    end)
    wheel:SetScript("OnHide", function()
        wheel:SetScript("OnUpdate", nil)
    end)

    valSlider = MakePopupSlider("Brightness", -216, 0.15, 1.0, 0.05, "%.2f",
        function() return state.v end,
        function(v) state.v = v; ApplyWheelState() end)

    alphaSlider = MakePopupSlider("Alpha (Opacity)", -254, 0.05, 1.0, 0.05, "%.2f",
        function() return state.a end,
        function(a) state.a = a; ApplyWheelState() end)

    resetBtn:SetScript("OnClick", function()
        if state.onReset then
            local defRGB, defAlpha = state.onReset()
            local h, s, v = RGBToHSV(defRGB[1], defRGB[2], defRGB[3])
            state.updating = true
            state.h, state.s, state.v = h, s, v
            state.a = tonumber(defAlpha) or 1.0
            state.updating = false
            ApplyWheelState()
        end
    end)

    function p:OpenFor(label, rgb, alpha, onChange, onReset)
        title:SetText(label or "Color & Alpha")
        local r = (rgb and rgb[1]) or 1
        local g = (rgb and rgb[2]) or 1
        local b = (rgb and rgb[3]) or 1
        local h, s, v = RGBToHSV(r, g, b)
        state.updating = true
        state.h, state.s, state.v = h, s, math.max(0.15, v)
        state.a = tonumber(alpha) or 1.0
        state.onChange = onChange
        state.onReset = onReset
        state.updating = false
        ApplyWheelState()
        p:Show()
    end

    colorPopup = p
end

-------------------------------------------------------------------------------
-- Options Window (Feral HUD + Style + Settings)
-------------------------------------------------------------------------------
local function CreateOptionsWindow()
    if optionsWin then return end
    CreateColorWheelPopup()

    local W, H, SIDE_W, TITLE_H = 800, 580, 176, 36
    local CONTENT_W = W - SIDE_W - 56
    local HALF = math.floor((CONTENT_W - 32) / 2)

    local win = CreateFrame("Frame", "FurballOptionsWindow", UIParent)
    win:SetSize(W, H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetToplevel(true)
    win:SetMovable(true)
    win:SetClampedToScreen(true)
    win:EnableMouse(true)
    win:Hide()
    win.pages = {}
    do
        local bg = win:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        Fill(bg, T.bg)
    end
    MakeBorder(win)
    if UISpecialFrames then tinsert(UISpecialFrames, "FurballOptionsWindow") end

    local titleBar = CreateFrame("Frame", nil, win)
    titleBar:SetPoint("TOPLEFT")
    titleBar:SetPoint("TOPRIGHT")
    titleBar:SetHeight(TITLE_H)
    titleBar:EnableMouse(true)
    titleBar:RegisterForDrag("LeftButton")
    titleBar:SetScript("OnDragStart", function() win:StartMoving() end)
    titleBar:SetScript("OnDragStop", function() win:StopMovingOrSizing() end)
    do
        local t = titleBar:CreateTexture(nil, "ARTWORK")
        t:SetAllPoints()
        Fill(t, T.side)
        local line = titleBar:CreateTexture(nil, "OVERLAY")
        line:SetPoint("BOTTOMLEFT")
        line:SetPoint("BOTTOMRIGHT")
        line:SetHeight(1)
        Fill(line, T.accent, 0.5)
        local icon = titleBar:CreateTexture(nil, "OVERLAY")
        icon:SetSize(20, 20)
        icon:SetPoint("LEFT", 12, 0)
        icon:SetTexture(ns.LOGO or "Interface\\Icons\\Ability_Druid_CatForm")
        if ns.TintLogo then ns.TintLogo(icon) end
        if ns.HairballOnClick then ns.HairballOnClick(icon, "options") end
        local title = MakeText(titleBar, 14, T.accent)
        title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
        title:SetText("Furball")
        local ver = MakeText(titleBar, 11, T.muted)
        ver:SetPoint("LEFT", title, "RIGHT", 10, -1)
        ver:SetText("v" .. ns.VERSION .. "  |cff8e93a2" .. (FurballConfig.subtitle or "") .. "|r")
    end

    local closeBtn = CreateFrame("Button", nil, titleBar)
    closeBtn:SetSize(TITLE_H, TITLE_H)
    closeBtn:SetPoint("RIGHT")
    do
        local x = MakeText(closeBtn, 15, T.muted)
        x:SetPoint("CENTER", 0, 1)
        x:SetJustifyH("CENTER")
        x:SetText("X")
        local hl = closeBtn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        Fill(hl, { 0.8, 0.2, 0.2, 0.35 })
        closeBtn:SetScript("OnClick", function() win:Hide() end)
    end

    local side = CreateFrame("Frame", nil, win)
    side:SetPoint("TOPLEFT", 0, -TITLE_H)
    side:SetPoint("BOTTOMLEFT")
    side:SetWidth(SIDE_W)
    do
        local t = side:CreateTexture(nil, "BACKGROUND")
        t:SetAllPoints()
        Fill(t, T.side)
        local line = side:CreateTexture(nil, "BORDER")
        line:SetPoint("TOPRIGHT")
        line:SetPoint("BOTTOMRIGHT")
        line:SetWidth(1)
        Fill(line, T.line)
    end

    local contentArea = CreateFrame("Frame", nil, win)
    contentArea:SetPoint("TOPLEFT", SIDE_W, -TITLE_H)
    contentArea:SetPoint("BOTTOMRIGHT")

    local navButtons = {}
    local statusNote

    local function RefreshAllControls()
        for _, page in ipairs(win.pages) do
            for _, ctl in ipairs(page.controls) do
                if ctl.Refresh then ctl:Refresh() end
            end
        end
    end
    refreshOptionsFn = RefreshAllControls
    ns.RefreshOptions = function() if win:IsShown() then RefreshAllControls() end end

    local function ShowPage(targetPage)
        for _, p in ipairs(win.pages) do p.scroll:SetShown(p == targetPage) end
        for _, b in ipairs(navButtons) do b:SetSelected(b.page == targetPage) end
        for _, ctl in ipairs(targetPage.controls) do
            if ctl.Refresh then ctl:Refresh() end
        end
        targetPage:UpdateScroll()
    end

    local function NewPage(label)
        local scroll = CreateFrame("ScrollFrame", nil, contentArea)
        scroll:SetPoint("TOPLEFT", 24, -18)
        scroll:SetPoint("BOTTOMRIGHT", -26, 16)

        local body = CreateFrame("Frame", nil, scroll)
        body:SetSize(CONTENT_W, 10)
        scroll:SetScrollChild(body)

        local bar = CreateFrame("Slider", nil, scroll)
        bar:SetPoint("TOPLEFT", scroll, "TOPRIGHT", 10, 0)
        bar:SetPoint("BOTTOMLEFT", scroll, "BOTTOMRIGHT", 10, 0)
        bar:SetWidth(4)
        bar:SetOrientation("VERTICAL")
        do
            local t = bar:CreateTexture(nil, "BACKGROUND")
            t:SetAllPoints()
            Fill(t, T.line)
        end
        bar:SetThumbTexture(WHITE)
        local thumb = bar:GetThumbTexture()
        thumb:SetSize(4, 48)
        thumb:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.7)
        bar:SetMinMaxValues(0, 0)
        bar:SetValue(0)
        bar:SetScript("OnValueChanged", function(_, v) scroll:SetVerticalScroll(v) end)
        scroll:EnableMouseWheel(true)
        scroll:SetScript("OnMouseWheel", function(_, delta)
            local lo, hi = bar:GetMinMaxValues()
            bar:SetValue(math.max(lo, math.min(hi, bar:GetValue() - delta * 60)))
        end)

        local page = { label = label, scroll = scroll, body = body, bar = bar, y = 0, controls = {} }
        function page:UpdateScroll()
            local hi = math.max(0, body:GetHeight() - scroll:GetHeight())
            bar:SetMinMaxValues(0, hi)
            bar:SetShown(hi > 0)
            if bar:GetValue() > hi then bar:SetValue(hi) end
        end
        function page:Finish()
            body:SetHeight(math.abs(self.y) + 24)
            self:UpdateScroll()
        end
        scroll:SetScript("OnSizeChanged", function() page:UpdateScroll() end)
        scroll:Hide()

        win.pages[#win.pages + 1] = page

        local nav = CreateFrame("Button", nil, side)
        nav:SetSize(SIDE_W - 1, 32)
        nav:SetPoint("TOPLEFT", 0, -10 - (#win.pages - 1) * 32)
        nav.page = page
        local sel = nav:CreateTexture(nil, "BACKGROUND")
        sel:SetAllPoints()
        Fill(sel, T.hover, 0.08)
        sel:Hide()
        local mark = nav:CreateTexture(nil, "ARTWORK")
        mark:SetPoint("TOPLEFT")
        mark:SetPoint("BOTTOMLEFT")
        mark:SetWidth(3)
        Fill(mark, T.accent)
        mark:Hide()
        local hl = nav:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        Fill(hl, T.hover)
        local navLabel = MakeText(nav, 13, T.muted)
        navLabel:SetPoint("LEFT", 18, 0)
        navLabel:SetText(label)
        function nav:SetSelected(on)
            sel:SetShown(on)
            mark:SetShown(on)
            local c = on and T.text or T.muted
            navLabel:SetTextColor(c[1], c[2], c[3])
        end
        nav:SetScript("OnClick", function() ShowPage(page) end)
        navButtons[#navButtons + 1] = nav

        return page
    end

    local function Place(page, frame, h, opts)
        opts = opts or {}
        frame:SetPoint("TOPLEFT", page.body, "TOPLEFT", opts.x or 0, page.y)
        if not opts.inline then page.y = page.y - h end
    end

    local function Section(page, text)
        if page.y < 0 then page.y = page.y - 14 end
        local fs = MakeText(page.body, 13, T.accent)
        fs:SetPoint("TOPLEFT", 0, page.y)
        fs:SetText(string.upper(text))
        local line = page.body:CreateTexture(nil, "ARTWORK")
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", 0, page.y - 20)
        line:SetPoint("TOPRIGHT", 0, page.y - 20)
        Fill(line, T.line)
        page.y = page.y - 32
    end

    local function Note(page, text, color)
        local fs = MakeText(page.body, 11, color or T.muted)
        fs:SetPoint("TOPLEFT", 0, page.y)
        fs:SetWidth(CONTENT_W)
        fs:SetJustifyV("TOP")
        fs:SetSpacing(2)
        fs:SetText(text)
        page.y = page.y - math.ceil(fs:GetStringHeight()) - 10
        return fs
    end

    -- Hover help: a small "?" after a setting's label. Text comes from ns.HELP (Furball_Help.lua).
    local function ShowHelp(owner, title, text)
        GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, T.accent[1], T.accent[2], T.accent[3], 1, true)
        if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end

    local function HelpIcon(parent, lbl, label, key, opts)
        opts = opts or {}
        local text = ns.HELP and ns.HELP[key or label]
        if not text then return nil end
        local q = CreateFrame("Button", nil, parent)
        q:SetSize(15, 15)
        local bg = q:CreateTexture(nil, "ARTWORK")
        bg:SetAllPoints()
        bg:SetTexture("Interface\\CHARACTERFRAME\\TempPortraitAlphaMask")
        bg:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.28)
        local mark = MakeText(q, 11, T.accent, "OVERLAY")
        mark:SetPoint("CENTER", 0, 0)
        mark:SetText("?")
        if opts.point then
            q:SetPoint(unpack(opts.point))
        else
            q:SetPoint("LEFT", lbl, "RIGHT", 5, 0)
        end
        local function Enter(self)
            bg:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.6)
            ShowHelp(q, label, text)
        end
        local function Leave()
            bg:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.28)
            GameTooltip:Hide()
        end
        q:SetScript("OnEnter", Enter)
        q:SetScript("OnLeave", Leave)
        q:SetScript("OnClick", Enter)
        if opts.hover then
            opts.hover:HookScript("OnEnter", Enter)
            opts.hover:HookScript("OnLeave", Leave)
        end
        return q
    end

    -- Keep a one-line label from running past `avail` pixels, leaving room for its "?".
    local function FitLabel(lbl, avail)
        lbl:SetWordWrap(false)
        local w = lbl:GetStringWidth() or 0
        if w > avail then lbl:SetWidth(avail) else lbl:SetWidth(w + 1) end
    end

    local function Toggle(page, label, get, set, opts)
        opts = opts or {}
        local x = opts.x or 0
        local row = CreateFrame("Button", nil, page.body)
        row:SetSize(opts.width or (CONTENT_W - x), 24)
        Place(page, row, 26, { x = x, inline = opts.inline })
        local hl = row:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        Fill(hl, T.hover)
        local track = row:CreateTexture(nil, "ARTWORK")
        track:SetSize(28, 14)
        track:SetPoint("LEFT", 2, 0)
        local knob = row:CreateTexture(nil, "OVERLAY")
        knob:SetSize(10, 10)
        local lbl = MakeText(row, 12)
        lbl:SetPoint("LEFT", track, "RIGHT", 10, 0)
        lbl:SetText(label)
        FitLabel(lbl, (opts.width or (CONTENT_W - x)) - 40 - 26)
        HelpIcon(row, lbl, label, opts.help, { hover = row })

        local ctl = { frame = row }
        function ctl:Refresh()
            local on = get() and true or false
            knob:ClearAllPoints()
            if on then
                track:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 1)
                knob:SetPoint("RIGHT", track, "RIGHT", -2, 0)
            else
                Fill(track, T.off, 1)
                knob:SetPoint("LEFT", track, "LEFT", 2, 0)
            end
            knob:SetColorTexture(1, 1, 1, 1)
        end
        row:SetScript("OnClick", function()
            set(not (get() and true or false))
            RefreshAllControls()
        end)
        page.controls[#page.controls + 1] = ctl
        return ctl
    end

    local function SliderCtl(page, label, minV, maxV, step, fmt, get, set, opts)
        opts = opts or {}
        local f = CreateFrame("Frame", nil, page.body)
        f:SetSize(opts.width or 300, 40)
        Place(page, f, 48, opts)
        local lbl = MakeText(f, 12)
        lbl:SetPoint("TOPLEFT")
        lbl:SetText(label)
        FitLabel(lbl, (opts.width or 300) - 70)
        HelpIcon(f, lbl, label, opts.help)
        local val = MakeText(f, 12, T.accent)
        val:SetPoint("TOPRIGHT")
        val:SetJustifyH("RIGHT")

        local s = CreateFrame("Slider", nil, f)
        s:SetPoint("TOPLEFT", 0, -20)
        s:SetPoint("TOPRIGHT", 0, -20)
        s:SetHeight(14)
        s:SetOrientation("HORIZONTAL")
        s:EnableMouse(true)
        s:SetMinMaxValues(minV, maxV)
        s:SetValueStep(step)
        if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
        local track = s:CreateTexture(nil, "BACKGROUND")
        track:SetPoint("LEFT")
        track:SetPoint("RIGHT")
        track:SetHeight(4)
        Fill(track, T.off)
        s:SetThumbTexture(WHITE)
        local thumb = s:GetThumbTexture()
        thumb:SetSize(8, 14)
        thumb:SetVertexColor(T.accent[1], T.accent[2], T.accent[3])
        local fill = s:CreateTexture(nil, "ARTWORK")
        fill:SetPoint("LEFT", track, "LEFT")
        fill:SetPoint("RIGHT", thumb, "CENTER")
        fill:SetHeight(4)
        fill:SetColorTexture(T.accent[1], T.accent[2], T.accent[3], 0.55)

        local ctl = { frame = f }
        local quiet = false
        local function Snap(v) return math.floor(v / step + 0.5) * step end
        s:SetScript("OnValueChanged", function(_, v)
            v = Snap(v)
            val:SetText(string.format(fmt, v))
            if not quiet then set(v) end
        end)
        function ctl:Refresh()
            quiet = true
            local v = Snap(get())
            s:SetValue(v)
            val:SetText(string.format(fmt, v))
            quiet = false
        end
        page.controls[#page.controls + 1] = ctl
        return ctl
    end

    local function SliderPair(page, a, b)
        local function make(spec, x, inline)
            if not spec then return end
            SliderCtl(page, spec[1], spec[2], spec[3], spec[4], spec[5], spec[6][1], spec[6][2], {
                x = x, width = HALF, inline = inline
            })
        end
        make(a, 0, true)
        make(b, HALF + 32, false)
        if not b then page.y = page.y - 48 end
    end

    local function SwatchButtonRow(page, label, getRGB, setRGB, getAlpha, setAlpha, defRGB, defAlpha)
        local row = CreateFrame("Button", nil, page.body)
        row:SetSize(CONTENT_W, 34)
        Place(page, row, 40, {})

        local rbg = row:CreateTexture(nil, "BACKGROUND")
        rbg:SetAllPoints()
        Fill(rbg, T.card)

        local rhl = row:CreateTexture(nil, "HIGHLIGHT")
        rhl:SetAllPoints()
        Fill(rhl, T.hover)

        MakeBorder(row, T.line)

        local lbl = MakeText(row, 12)
        lbl:SetPoint("LEFT", 12, 0)
        lbl:SetText(label)
        HelpIcon(row, lbl, label, "Color: " .. label, { hover = row })

        local status = MakeText(row, 11, T.muted)
        status:SetPoint("RIGHT", -46, 0)
        status:SetJustifyH("RIGHT")

        local chip = CreateFrame("Frame", nil, row)
        chip:SetSize(22, 22)
        chip:SetPoint("RIGHT", -12, 0)
        MakeBorder(chip, { 0, 0, 0, 1 })
        local chipTex = chip:CreateTexture(nil, "ARTWORK")
        chipTex:SetAllPoints()

        local ctl = { frame = row }
        function ctl:Refresh()
            local c = getRGB() or defRGB
            local a = tonumber(getAlpha()) or defAlpha
            chipTex:SetColorTexture(c[1], c[2], c[3], a)
            status:SetText(string.format("Alpha %.2f  ·  Click to edit", a))
        end

        row:SetScript("OnClick", function()
            local curRGB = getRGB() or defRGB
            local curAlpha = tonumber(getAlpha()) or defAlpha
            colorPopup:OpenFor(
                label,
                { curRGB[1], curRGB[2], curRGB[3] },
                curAlpha,
                function(newRGB, newAlpha)
                    setRGB({ newRGB[1], newRGB[2], newRGB[3] })
                    setAlpha(newAlpha)
                    if _G.FurballRefreshIntelligence then _G.FurballRefreshIntelligence() end
                    ctl:Refresh()
                end,
                function()
                    setRGB({ defRGB[1], defRGB[2], defRGB[3] })
                    setAlpha(defAlpha)
                    if _G.FurballRefreshIntelligence then _G.FurballRefreshIntelligence() end
                    ctl:Refresh()
                    return defRGB, defAlpha
                end
            )
        end)

        page.controls[#page.controls + 1] = ctl
        return ctl
    end

    local function ActionButton(page, text, onClick, opts)
        opts = opts or {}
        local b = CreateFrame("Button", nil, page.body)
        b:SetSize(opts.width or 180, 26)
        Place(page, b, 34, opts)
        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        Fill(bg, T.card)
        MakeBorder(b, { T.accent[1], T.accent[2], T.accent[3], 0.45 })
        local hl = b:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        Fill(hl, { T.accent[1], T.accent[2], T.accent[3], 0.12 })
        local fs = MakeText(b, 12)
        fs:SetPoint("CENTER")
        fs:SetJustifyH("CENTER")
        fs:SetText(text)
        b.text = fs
        b:SetScript("OnClick", onClick)
        return b
    end

    local function TextBox(page, height, get)
        local holder = CreateFrame("Frame", nil, page.body)
        holder:SetSize(CONTENT_W, height)
        Place(page, holder, height + 10, {})
        local bg = holder:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        Fill(bg, T.card)
        MakeBorder(holder, { T.accent[1], T.accent[2], T.accent[3], 0.35 })
        local eb = CreateFrame("EditBox", nil, holder)
        eb:SetPoint("TOPLEFT", 8, -6)
        eb:SetPoint("BOTTOMRIGHT", -8, 6)
        eb:SetMultiLine(true)
        eb:SetAutoFocus(false)
        eb:SetMaxLetters(0)
        eb:SetFont(FONT, 11, "")
        eb:SetTextColor(T.text[1], T.text[2], T.text[3])
        eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
        holder:EnableMouse(true)
        holder:SetScript("OnMouseDown", function() eb:SetFocus() end)
        local ctl = { frame = holder, edit = eb }
        function ctl:Refresh() if not eb:HasFocus() then eb:SetText(get() or "") end end
        page.controls[#page.controls + 1] = ctl
        return ctl
    end

    ---------------------------------------------------------------------------
    -- Dropdown (shared scrolling list with texture / font previews)
    ---------------------------------------------------------------------------
    local DD_ROWS, DD_RH = 16, 22
    local ddList
    local function GetDDList()
        if ddList then return ddList end
        local L = CreateFrame("Frame", "FurballDropdownList", UIParent)
        L:SetFrameStrata("FULLSCREEN_DIALOG")
        L:SetToplevel(true)
        L:EnableMouse(true)
        L:SetClampedToScreen(true)
        L:Hide()
        local bg = L:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        Fill(bg, T.side)
        MakeBorder(L, { T.accent[1], T.accent[2], T.accent[3], 0.6 })
        L.rows, L.offset = {}, 0
        for i = 1, DD_ROWS do
            local r = CreateFrame("Button", nil, L)
            r:SetHeight(DD_RH)
            r:SetPoint("TOPLEFT", 2, -2 - (i - 1) * DD_RH)
            r:SetPoint("TOPRIGHT", -2, -2 - (i - 1) * DD_RH)
            local hl = r:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            Fill(hl, { 1, 1, 1, 0.08 })
            r.preview = r:CreateTexture(nil, "ARTWORK")
            r.preview:SetPoint("TOPLEFT", 6, -4)
            r.preview:SetPoint("BOTTOMRIGHT", -6, 4)
            r.icon = r:CreateTexture(nil, "ARTWORK")
            r.icon:SetSize(DD_RH - 6, DD_RH - 6)
            r.icon:SetPoint("RIGHT", -6, 0)
            r.check = r:CreateTexture(nil, "OVERLAY")
            r.check:SetSize(3, DD_RH - 6)
            r.check:SetPoint("LEFT", 1, 0)
            Fill(r.check, T.accent)
            r.label = MakeText(r, 12)
            r.label:SetPoint("LEFT", 10, 0)
            r.label:SetPoint("RIGHT", -30, 0)
            r.label:SetWordWrap(false)
            r:SetScript("OnClick", function(self)
                if L.onPick and self.item then L.onPick(self.item.value) end
                L:Hide()
            end)
            L.rows[i] = r
        end
        function L:Render()
            local items = self.items or {}
            local n = math.min(DD_ROWS, #items)
            self:SetHeight(math.max(1, n) * DD_RH + 4)
            for i, r in ipairs(self.rows) do
                local item = items[i + self.offset]
                if item and i <= n then
                    r.item = item
                    r.label:SetText(item.text)
                    local okFont = (self.kind == "font") and r.label:SetFont(item.value, 12, "")
                    if self.kind ~= "font" or okFont == false then r.label:SetFont(FONT, 12, "") end
                    if self.kind == "texture" then
                        r.preview:SetTexture(item.value)
                        r.preview:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.45)
                        r.preview:Show()
                    else
                        r.preview:Hide()
                    end
                    if item.icon then
                        r.icon:SetTexture(item.icon)
                        if item.rotate then r.icon:SetRotation(math.rad(item.rotate)) else r.icon:SetRotation(0) end
                        r.icon:Show()
                    else
                        r.icon:Hide()
                    end
                    r.check:SetShown(item.value == self.current)
                    r:Show()
                else
                    r:Hide()
                end
            end
        end
        L:EnableMouseWheel(true)
        L:SetScript("OnMouseWheel", function(self, d)
            local maxOff = math.max(0, #(self.items or {}) - DD_ROWS)
            self.offset = math.max(0, math.min(maxOff, self.offset - d))
            self:Render()
        end)
        if UISpecialFrames then tinsert(UISpecialFrames, "FurballDropdownList") end
        ddList = L
        return L
    end

    local function Dropdown(page, label, items, get, set, opts)
        opts = opts or {}
        local f = CreateFrame("Frame", nil, page.body)
        f:SetSize(opts.width or HALF, 46)
        Place(page, f, 54, opts)
        local lbl = MakeText(f, 12)
        lbl:SetPoint("TOPLEFT")
        lbl:SetText(label)
        FitLabel(lbl, (opts.width or HALF) - 24)
        HelpIcon(f, lbl, label, opts.help)
        local btn = CreateFrame("Button", nil, f)
        btn:SetPoint("TOPLEFT", 0, -18)
        btn:SetPoint("TOPRIGHT", 0, -18)
        btn:SetHeight(24)
        local bbg = btn:CreateTexture(nil, "BACKGROUND")
        bbg:SetAllPoints()
        Fill(bbg, T.card)
        MakeBorder(btn, T.line)
        local prev = btn:CreateTexture(nil, "ARTWORK")
        prev:SetPoint("TOPLEFT", 3, -3)
        prev:SetPoint("BOTTOMRIGHT", -22, 3)
        prev:Hide()
        local hl = btn:CreateTexture(nil, "HIGHLIGHT")
        hl:SetAllPoints()
        Fill(hl, T.hover)
        local txt = MakeText(btn, 12)
        txt:SetPoint("LEFT", 8, 0)
        txt:SetPoint("RIGHT", -24, 0)
        txt:SetWordWrap(false)
        local arrow = MakeText(btn, 11, T.accent)
        arrow:SetPoint("RIGHT", -8, 0)
        arrow:SetText("v")
        local function Items() return (type(items) == "function") and items() or items end
        local ctl = { frame = f }
        function ctl:Refresh()
            local cur = get()
            local shown = tostring(cur or "")
            for _, it in ipairs(Items()) do
                if it.value == cur then shown = it.text break end
            end
            txt:SetText(shown)
            local okFont = (opts.kind == "font" and cur) and txt:SetFont(cur, 12, "")
            if opts.kind ~= "font" or okFont == false then txt:SetFont(FONT, 12, "") end
            if opts.kind == "texture" and cur then
                prev:SetTexture(cur)
                prev:SetVertexColor(T.accent[1], T.accent[2], T.accent[3], 0.4)
                prev:Show()
            else
                prev:Hide()
            end
        end
        btn:SetScript("OnClick", function()
            local L = GetDDList()
            if L:IsShown() and L.owner == btn then L:Hide() return end
            L.owner = btn
            L.items, L.kind, L.current, L.offset = Items(), opts.kind, get(), 0
            for i, it in ipairs(L.items) do
                if it.value == L.current then
                    L.offset = math.max(0, math.min(i - 1, #L.items - DD_ROWS))
                    break
                end
            end
            L.onPick = function(v)
                local picked
                for _, it in ipairs(L.items) do if it.value == v then picked = it break end end
                set(v, picked)
                RefreshAllControls()
            end
            L:SetWidth(math.max(160, btn:GetWidth()))
            L:ClearAllPoints()
            L:SetPoint("TOPLEFT", btn, "BOTTOMLEFT", 0, -2)
            L:Render()
            L:Show()
        end)
        page.controls[#page.controls + 1] = ctl
        return ctl
    end

    local function Choices(...)
        local out = {}
        local t = { ... }
        for i = 1, #t, 2 do out[#out + 1] = { value = t[i], text = t[i + 1] } end
        return out
    end

    -- A note whose text is recomputed whenever the page refreshes.
    -- A note whose text changes: always reserves `lines` lines so it never runs into what's below.
    local function LiveNote(page, fn, lines)
        lines = lines or 2
        local top = page.y
        local fs = Note(page, " ")
        local h = lines * 15
        fs:SetHeight(h)
        if fs.SetMaxLines then fs:SetMaxLines(lines) end
        page.y = top - h - 10
        local ctl = {}
        function ctl:Refresh() fs:SetText(fn() or "") end
        page.controls[#page.controls + 1] = ctl
        return fs
    end

    local function IntelDB()
        return ns.intel
    end
    local function RefreshIntel()
        if _G.FurballRefreshIntelligence then _G.FurballRefreshIntelligence() end
    end
    local D = FurballConfig.intelligenceDefaults
    local function Copy(t) return { t[1], t[2], t[3] } end

    -- Shorthand for an intel toggle / slider.
    local function IToggle(page, label, key, opts)
        return Toggle(page, label,
            function() return IntelDB()[key] and true or false end,
            function(v) IntelDB()[key] = v; RefreshIntel() end, opts)
    end
    local function ISlider(label, minV, maxV, step, fmt, key, fallback)
        return { label, minV, maxV, step, fmt,
            { function() return tonumber(IntelDB()[key]) or fallback or minV end,
              function(v) IntelDB()[key] = v; RefreshIntel() end } }
    end
    local function IDropdown(page, label, items, key, opts)
        return Dropdown(page, label, items,
            function() return IntelDB()[key] end,
            function(v) IntelDB()[key] = v; RefreshIntel() end, opts)
    end
    local LEFT = { width = HALF, inline = true }
    local RIGHT = { x = HALF + 32, width = HALF }

    local SIDE_CHOICES = Choices("above", "Above", "below", "Below", "left", "Left", "right", "Right",
        "insideTop", "On it, along the top edge", "insideBottom", "On it, along the bottom edge", "center", "Centered on it")

    -- Attach / side / nudge / scale for one of the three frames.
    local function AttachControls(page, keys, includeBars)
        local items = {}
        if includeBars then items[#items + 1] = { value = "bars", text = "The energy bars" } end
        for _, it in ipairs(Choices("screen", "Screen (drag it)", "target", "Target frame",
            "targethealth", "Target frame health bar", "nameplate", "Target nameplate (floating, in the world)",
            "player", "Player frame")) do items[#items + 1] = it end
        IDropdown(page, "Attach to", items, keys.attach, LEFT)
        IDropdown(page, "Side", SIDE_CHOICES, keys.side, RIGHT)
        LiveNote(page, function()
            local to = IntelDB()[keys.attach] or "screen"
            if to == "screen" then return "Unlock the HUD (HUD page), then drag it anywhere." end
            if to == "bars" then return "Moves with the energy bars." end
            local f, desc = ns.FindAnchorFrame(to)
            if to == "nameplate" and not f then
                return "Follows your target's nameplate (V shows enemy nameplates). Hidden while it's off screen."
            end
            if f then return "|cff33ff66Attached to: " .. desc .. "|r" end
            return "|cffff6666Not found right now.|r /furball anchors shows what Furball can find."
        end)
        SliderPair(page, ISlider("Nudge left / right", -400, 400, 1, "%d", keys.x, 0), ISlider("Nudge down / up", -400, 400, 1, "%d", keys.y, 0))
        SliderPair(page, ISlider("Scale", 0.4, 2.5, 0.05, "%.2f", keys.scale, 1))
    end

    ---------------------------------------------------------------------------
    -- Page: HUD
    ---------------------------------------------------------------------------
    local pHUD = NewPage("HUD")
    do
        Section(pHUD, "Show")
        Toggle(pHUD, "Enable the HUD",
            function() return IntelDB().enabled and IntelDB().hudEnabled end,
            function(v) local d = IntelDB(); d.enabled = true; d.hudEnabled = v; RefreshIntel() end)
        SliderCtl(pHUD, "Opacity out of combat", 0.05, 1, 0.05, "%.2f",
            function() return tonumber(IntelDB().oocAlpha) or 1 end,
            function(v) IntelDB().oocAlpha = v; RefreshIntel() end, LEFT)
        IDropdown(pHUD, "When to show", Choices("always", "Always", "cat", "Only in Cat Form",
            "combat", "Only in combat", "catcombat", "In Cat Form and in combat"), "visibility", RIGHT)
        IToggle(pHUD, "Energy bar", "showEnergy", LEFT)
        IToggle(pHUD, "Mana bar", "showMana", RIGHT)
        IToggle(pHUD, "Combo points", "showCombo", LEFT)
        IToggle(pHUD, "Numbers on the bars", "showBarText", RIGHT)
        IToggle(pHUD, "POISED label (full energy, out of combat)", "showPoised", LEFT)
        IToggle(pHUD, "SHIFT READY label (when timers are off)", "showShiftingPower", RIGHT)
        Toggle(pHUD, "Energy as % (out of combat)",
            function() return IntelDB().energyAsPercent ~= false end,
            function(v) IntelDB().energyAsPercent = v; RefreshIntel() end, LEFT)
        Toggle(pHUD, "Exact mana number (out of combat)",
            function() return IntelDB().manaExact ~= false end,
            function(v) IntelDB().manaExact = v; RefreshIntel() end, RIGHT)
        IToggle(pHUD, "Rage bar in Bear Form (shows in the energy bar's spot)", "showRage")

        Section(pHUD, "Moving Things")
        Note(pHUD, "The bars, combo points and timers are three separate frames. Unlock, then drag any of them. Dragging one that's attached to something detaches it to the screen. Each one's attach settings are on its own page (Bars, Combo Points, Timers).")
        IToggle(pHUD, "Lock the HUD", "locked", LEFT)
        IToggle(pHUD, "Minimap button", "minimap", RIGHT)
        IToggle(pHUD, "Click-through when locked (clicks go to whatever is underneath)", "clickThrough")
        ActionButton(pHUD, "Reset All Positions", function()
            if _G.FurballResetIntelligencePosition then _G.FurballResetIntelligencePosition() end
            RefreshAllControls()
            RefreshIntel()
        end, { width = 170, inline = true })
        ActionButton(pHUD, "Reset All HUD Settings", function()
            if _G.FurballResetIntelligenceSettings then _G.FurballResetIntelligenceSettings() end
            RefreshAllControls()
            RefreshIntel()
        end, { x = 184, width = 190 })
        pHUD:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Bars
    ---------------------------------------------------------------------------
    local pBars = NewPage("Bars")
    do
        Section(pBars, "Position")
        AttachControls(pBars, { attach = "anchorTo", side = "anchorSide", x = "anchorX", y = "anchorY", scale = "hudScale" }, false)
        Section(pBars, "Size")
        SliderPair(pBars, ISlider("Width", 60, 800, 5, "%d px", "width", 400), ISlider("Height", 6, 80, 1, "%d px", "height", 28))
        SliderPair(pBars, ISlider("Background opacity", 0.05, 1, 0.05, "%.2f", "opacity", 0.84))

        Section(pBars, "Look")
        Dropdown(pBars, "Bar texture", function() return ns.Media.TextureList() end,
            function() return IntelDB().barTexture end,
            function(v, item) IntelDB().barTexture = v; IntelDB().barTextureName = item and item.text; RefreshIntel() end,
            { kind = "texture", width = HALF, inline = true })
        IDropdown(pBars, "Layout", Choices("stacked", "Energy on top, mana below", "manaTop", "Mana on top, energy below",
            "sideBySide", "Side by side", "energyOnly", "Energy only"), "barLayout", RIGHT)
        Note(pBars, "Textures from other addons (ElvUI, SharedMedia) show up in the list automatically.")
        IToggle(pBars, "Gradient fill (pick end colors on the Colors page)", "gradient", LEFT)
        IToggle(pBars, "Fill right to left", "reverseFill", RIGHT)
        SliderPair(pBars, ISlider("Mana share of the space", 0.15, 0.85, 0.05, "%.2f", "manaRatio", 0.5), ISlider("Empty bar opacity", 0, 1, 0.05, "%.2f", "emptyAlpha", 0))

        Section(pBars, "Spacing & Border")
        SliderPair(pBars, ISlider("Gap between bars", 0, 12, 1, "%d px", "barGap", 2), ISlider("Padding inside the frame", 0, 8, 1, "%d px", "barPad", 2))
        IToggle(pBars, "Show border", "border", LEFT)
        IToggle(pBars, "Show background", "background", RIGHT)
        SliderPair(pBars, ISlider("Border thickness", 1, 6, 1, "%d px", "borderSize", 1))

        Section(pBars, "Markers")
        IToggle(pBars, "Energy ticks", "showTicks", LEFT)
        IToggle(pBars, "Shifting Power threshold line", "showShiftMarker", RIGHT)
        SliderPair(pBars, ISlider("Tick count", 1, 9, 1, "%d", "tickCount", 4), ISlider("Threshold line width", 1, 6, 1, "%d px", "shiftMarkerWidth", 2))
        pBars:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Combo Points
    ---------------------------------------------------------------------------
    local pCP = NewPage("Combo Points")
    do
        local shapeItems = {}
        for _, key in ipairs(ns.CP_SHAPE_ORDER or {}) do
            local s = ns.CP_SHAPES[key]
            shapeItems[#shapeItems + 1] = { value = key, text = s.label, icon = s.tex, rotate = s.rotate }
        end
        Section(pCP, "Position")
        AttachControls(pCP, { attach = "cpAttach", side = "cpSide", x = "cpX", y = "cpY", scale = "cpScale" }, true)
        IToggle(pCP, "Hide with no target (when attached to the target)", "cpHideNoTarget")

        Section(pCP, "Shape")
        IDropdown(pCP, "Shape", shapeItems, "cpShape", { width = HALF })
        SliderPair(pCP, ISlider("Size", 6, 40, 1, "%d px", "dotSize", 11), ISlider("Spacing (0 = auto)", 0, 30, 1, "%d px", "cpSpacing", 0))
        Toggle(pCP, "Stack vertically",
            function() return IntelDB().cpOrientation == "vertical" end,
            function(v) IntelDB().cpOrientation = v and "vertical" or "horizontal"; RefreshIntel() end, LEFT)
        IToggle(pCP, "Fill from the other end", "cpReverse", RIGHT)
        IToggle(pCP, "Stretch to fit (boxes and segments)", "cpMatchWidth")

        Section(pCP, "Style")
        IToggle(pCP, "Show empty slots", "cpSockets", LEFT)
        IToggle(pCP, "Dark outline", "cpOutline", RIGHT)
        IToggle(pCP, "Color gradient from 1 to 5", "cpGradient", LEFT)
        IToggle(pCP, "Change color at 5 points", "cpFullChange", RIGHT)
        IToggle(pCP, "Pulse at 5 points", "cpPulse", LEFT)
        IToggle(pCP, "Hide when you have none", "cpHideEmpty", RIGHT)
        Note(pCP, "Colors for points, the 5-point color and empty slots are on the Colors page.")
        pCP:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Text
    ---------------------------------------------------------------------------
    local pText = NewPage("Text")
    do
        Section(pText, "Font")
        Dropdown(pText, "Font", function() return ns.Media.FontList() end,
            function() return IntelDB().font end,
            function(v, item) IntelDB().font = v; IntelDB().fontName = item and item.text; RefreshIntel() end,
            { kind = "font", width = HALF, inline = true })
        IDropdown(pText, "Outline", Choices("NONE", "None", "OUTLINE", "Outline", "THICKOUTLINE", "Thick outline",
            "MONOCHROME", "Pixel (monochrome)"), "fontOutline", RIGHT)
        SliderCtl(pText, "Font size", 6, 32, 1, "%d",
            function() return tonumber(IntelDB().fontSize) or 11 end,
            function(v) IntelDB().fontSize = v; RefreshIntel() end, { width = HALF, inline = true })
        IToggle(pText, "Drop shadow", "fontShadow", { x = HALF + 32, width = HALF })
        pText.y = pText.y - 24

        Section(pText, "Placement")
        local POS = Choices("left", "Left", "center", "Center", "right", "Right", "hidden", "Hidden")
        IDropdown(pText, "Energy number", POS, "energyTextPos", LEFT)
        IDropdown(pText, "Mana number", POS, "manaTextPos", RIGHT)
        IDropdown(pText, "Labels (POISED, SHIFT READY)", Choices("center", "On the bars", "above", "Above the HUD",
            "below", "Below the HUD"), "flagsTextPos", { width = HALF })
        Note(pText, "Text color is on the Colors page.")
        pText:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Timers
    ---------------------------------------------------------------------------
    local pTimers = NewPage("Timers")
    do
        Section(pTimers, "Rip / Rake / Shifting Power")
        Note(pTimers, "Timed from your own casts. A red ! means a bleed is down mid-fight; a gold border (and blink) means it's about to fall off. Shifting Power gets a purple border when it's ready and dims while you're above the energy threshold.")
        IToggle(pTimers, "Show timer icons", "showTimers", LEFT)
        IToggle(pTimers, "Hide out of combat", "timerHideOOC", RIGHT)
        IToggle(pTimers, "Faerie Fire timer", "timerFF", LEFT)
        IToggle(pTimers, "Only show when applied", "timerOnlyApplied", RIGHT)
        IToggle(pTimers, "Shifting Power timer", "timerShift", LEFT)
        IToggle(pTimers, "Shifting Power: only show when ready", "timerShiftOnlyReady", RIGHT)
        SliderPair(pTimers, ISlider("Warning time", 0, 10, 1, "%d sec", "timerWarnTime", 3))
        IToggle(pTimers, "Blink when falling off", "timerBlink", LEFT)
        IToggle(pTimers, "Red ! when a bleed is down", "timerDownMark", RIGHT)
        Section(pTimers, "Position")
        AttachControls(pTimers, { attach = "timerAttach", side = "timerSide", x = "timerX", y = "timerY", scale = "timerScale" }, true)
        Section(pTimers, "Look")
        SliderPair(pTimers, ISlider("Icon size", 14, 64, 1, "%d px", "timerIconSize", 26), ISlider("Spacing", 0, 24, 1, "%d px", "timerSpacing", 6))
        IToggle(pTimers, "Countdown numbers", "timerNumbers", LEFT)
        IToggle(pTimers, "Clock swipe", "timerSwipe", RIGHT)
        IToggle(pTimers, "Icon border", "timerBorder", LEFT)
        IToggle(pTimers, "Zoom icons (trim edges)", "timerZoom", RIGHT)
        SliderPair(pTimers, ISlider("Icon border thickness", 1, 4, 1, "%d px", "timerBorderSize", 2))
        Note(pTimers, "Border colors (normal, Shifting Power ready, bleed ending, bleed down) are on the Colors page.")

        Section(pTimers, "Click & Hotkeys")
        IToggle(pTimers, "Click a timer to cast it", "timerClickCast", LEFT)
        IToggle(pTimers, "Show keys on the timers", "timerHotkeys", RIGHT)
        local keyNote
        if ns.Cast then
            for i, s in ipairs(ns.Cast.SPELLS) do
                local btn = ActionButton(pTimers, "", function()
                    ns.Cast.CaptureKey(s.key, function(msg)
                        RefreshAllControls()
                        if keyNote and msg and msg ~= "" then keyNote:SetText(msg) end
                    end)
                end, { x = ((i - 1) % 2) * (HALF + 32), width = HALF, inline = (i % 2 == 1) and i < #ns.Cast.SPELLS })
                local ctl = {}
                function ctl:Refresh()
                    local k = ns.Cast.FullKey(s.key)
                    local fs = btn.text or (btn.GetFontString and btn:GetFontString())
                    local label = s.spell .. ": " .. (k or "set key")
                    if fs then fs:SetText(label) elseif btn.SetText then btn:SetText(label) end
                end
                pTimers.controls[#pTimers.controls + 1] = ctl
            end
        end
        ActionButton(pTimers, "Clear All Furball Keys", function()
            local _, msg = ns.Cast.ClearAllKeys()
            RefreshAllControls()
            if keyNote then keyNote:SetText(msg or "") end
        end, { width = 190 })
        keyNote = Note(pTimers, "Click a spell, then press a key (Backspace clears it). Furball warns before taking a key another action uses. Keys also show under Game Menu > Options > Keybindings > AddOns > Furball. Clicking a timer doesn't work while timers sit on a nameplate (they move in combat), but keys always do.")
        pTimers:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Colors
    ---------------------------------------------------------------------------
    local pColors = NewPage("Colors")
    do
        Section(pColors, "Click a row to change it")
        local function Row(label, colorKey, alphaKey)
            SwatchButtonRow(pColors, label,
                function() return IntelDB()[colorKey] end,
                function(c) IntelDB()[colorKey] = c end,
                function() return IntelDB()[alphaKey] end,
                function(a) IntelDB()[alphaKey] = a end,
                Copy(D[colorKey]), D[alphaKey])
        end
        Row("Energy bar", "energyColor", "energyAlpha")
        Row("Energy bar - gradient end", "energyColor2", "energyAlpha2")
        Row("Rage bar", "rageColor", "rageAlpha")
        Row("Rage bar - gradient end", "rageColor2", "rageAlpha2")
        Row("Mana bar", "manaColor", "manaAlpha")
        Row("Mana bar - gradient end", "manaColor2", "manaAlpha2")
        Row("Empty part of the bars", "emptyColor", "emptyAlpha")
        Row("Combo points", "cpColor", "cpAlpha")
        Row("Combo points - 5 points / gradient end", "cpFullColor", "cpFullAlpha")
        Row("Empty combo point slots", "socketColor", "socketAlpha")
        Row("Shifting Power threshold line", "shiftMarkerColor", "shiftMarkerAlpha")
        Row("Text", "textColor", "textAlpha")
        Row("Border", "outlineColor", "outlineAlpha")
        Row("Timer border", "timerBorderColor", "timerBorderAlpha")
        Row("Timer border - Shifting Power ready", "timerReadyColor", "timerReadyAlpha")
        Row("Timer border - falling off", "timerEndingColor", "timerEndingAlpha")
        Row("Timer border - bleed down", "timerDownColor", "timerDownAlpha")
        Row("Furball icon", "logoColor", "logoAlpha")
        Row("Background", "bgColor", "opacity")
        ActionButton(pColors, "Reset All Colors", function()
            local d = IntelDB()
            for _, k in ipairs({ "energyColor", "energyColor2", "rageColor", "rageColor2", "manaColor", "manaColor2", "emptyColor", "cpColor",
                "cpFullColor", "socketColor", "shiftMarkerColor", "textColor", "outlineColor", "bgColor", "logoColor",
                "timerBorderColor", "timerReadyColor", "timerEndingColor", "timerDownColor" }) do
                d[k] = Copy(D[k])
            end
            for _, k in ipairs({ "energyAlpha", "energyAlpha2", "rageAlpha", "rageAlpha2", "manaAlpha", "manaAlpha2", "emptyAlpha", "cpAlpha",
                "cpFullAlpha", "socketAlpha", "shiftMarkerAlpha", "textAlpha", "outlineAlpha", "opacity", "logoAlpha",
                "timerBorderAlpha", "timerReadyAlpha", "timerEndingAlpha", "timerDownAlpha" }) do
                d[k] = D[k]
            end
            RefreshAllControls()
            RefreshIntel()
        end, { width = 190 })
        pColors:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Coach
    ---------------------------------------------------------------------------
    local pCoach = NewPage("Litter Box")
    do
        -- Looked up on every use, so switching profiles is picked up.
        local C = setmetatable({}, { __index = function(_, k) return ns.coach[k] end,
            __newindex = function(_, k, v) ns.coach[k] = v end })
        Section(pCoach, "Fight Review")
        Note(pCoach, "The Litter Box reviews each fight from your own casts: Rip and Rake uptime, clipped bleeds, low-combo-point Rips and Shifting Power use. Fights where you only pulled aggro are skipped. You can also open it by left-clicking the bars or the minimap icon.")
        ActionButton(pCoach, "Use Litter Box", function()
            if _G.FurballShowReport then _G.FurballShowReport("last") end
        end, { width = 170 })
        Toggle(pCoach, "Keep the last 10 fights between sessions",
            function() return C.keepHistory end,
            function(v) C.keepHistory = v end)
        SliderPair(pCoach,
            { "Grade fights longer than", 5, 60, 1, "%d sec",
              { function() return C.minFightSeconds end, function(v) C.minFightSeconds = v end } },
            { "Shifting Power below energy", 20, 90, 5, "%d",
              { function() return C.shiftThreshold end, function(v) C.shiftThreshold = v; RefreshIntel() end } })

        Section(pCoach, "Durations (0 = read from the game)")
        Note(pCoach, "Furball reads these from your spellbook. Only change them if a timer is clearly wrong. Forever wiki: Rip 12 sec, Shifting Power 8 sec cooldown.")
        SliderPair(pCoach,
            { "Rip duration", 0, 30, 1, "%d sec",
              { function() return C.ripDuration end, function(v) C.ripDuration = v end } },
            { "Rake duration", 0, 30, 1, "%d sec",
              { function() return C.rakeDuration end, function(v) C.rakeDuration = v end } })
        SliderPair(pCoach,
            { "Shifting Power cooldown", 0, 30, 1, "%d sec",
              { function() return C.shiftCooldown end, function(v) C.shiftCooldown = v end } },
            { "Faerie Fire duration", 0, 60, 1, "%d sec",
              { function() return C.ffDuration end, function(v) C.ffDuration = v end } })
        pCoach:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Gear
    ---------------------------------------------------------------------------
    local pGear = NewPage("Gear")
    do
        local G = setmetatable({}, { __index = function(_, k) return ns.gear[k] end,
            __newindex = function(_, k, v) ns.gear[k] = v end })
        local weightNote
        local function GToggle(label, key, opts)
            return Toggle(pGear, label, function() return G[key] and true or false end, function(v) G[key] = v end, opts)
        end
        Section(pGear, "Item Tooltips")
        Note(pGear, "Tooltips show whether an item is a cat upgrade over what you're wearing. The Catwalk tab in The Litter Box lists your gear, caps and bag upgrades.")
        GToggle("Show cat EP on item tooltips", "tooltip", LEFT)
        GToggle("Compare with equipped item", "tooltipUpgrade", RIGHT)
        GToggle("Show stat changes", "tooltipDiff", LEFT)
        GToggle("Show % change", "tooltipPct", RIGHT)
        GToggle("Say \"Not cat gear\" / \"Druids can't use this\"", "tooltipNotCat", LEFT)
        GToggle("Only while holding Shift", "tooltipShiftOnly", RIGHT)
        GToggle("Compact (one short line)", "tooltipCompact", LEFT)
        GToggle("Rank vs the gear you own", "tooltipRank", RIGHT)
        Toggle(pGear, "Count enchants", function() return G.countEnchants ~= false end, function(v)
            G.countEnchants = v
            ns.Gear.ClearCache()
        end)
        ActionButton(pGear, "Open the Catwalk", function()
            if _G.FurballShowReport then _G.FurballShowReport("gear") end
        end, { width = 170 })

        Section(pGear, "Caps")
        Note(pGear, "Once you reach a cap, that stat counts as 0 in EP. Defaults: 8% hit vs raid bosses, 6.5% expertise (dodge removed when attacking from behind).")
        SliderPair(pGear,
            { "Hit cap", 0, 12, 0.5, "%.1f%%",
              { function() return G.hitCap end, function(v) G.hitCap = v; ns.Gear.ClearCache() end } },
            { "Expertise cap", 0, 15, 0.5, "%.1f%%",
              { function() return G.expertiseCap end, function(v) G.expertiseCap = v; ns.Gear.ClearCache() end } })

        Section(pGear, "Stat Weights")
        Note(pGear, "Paste a Pawn string (the sim people post these in Discord), then click Apply. Default is the pinned Phase 1 Cat set.")
        local box = TextBox(pGear, 78, function() return G.weightsString end)
        ActionButton(pGear, "Apply Weights", function()
            local ok, msg = ns.Gear.ApplyWeights(box.edit:GetText() or "")
            box.edit:ClearFocus()
            if weightNote then weightNote:SetText(ok and ("|cff33ff66" .. msg .. "|r") or ("|cffff6666" .. msg .. "|r")) end
        end, { width = 150, inline = true })
        ActionButton(pGear, "Reset to Phase 1 Cat", function()
            local _, msg = ns.Gear.ApplyWeights(FurballConfig.defaultWeightsString)
            box.edit:SetText(FurballConfig.defaultWeightsString)
            if weightNote then weightNote:SetText("|cff33ff66" .. msg .. "|r") end
        end, { x = 162, width = 180 })
        weightNote = Note(pGear, "")
        pGear:Finish()
    end

    ---------------------------------------------------------------------------
    -- Page: Settings
    ---------------------------------------------------------------------------
    local pSettings = NewPage("Settings")
    do
        local PF = ns.Profiles
        local profileNote, nameBox, ioBox
        local function Say(msg) if profileNote then profileNote:SetText(msg or "") end end
        local function Confirm(text, fn)
            StaticPopupDialogs.FURBALL_CONFIRM = StaticPopupDialogs.FURBALL_CONFIRM or {
                text = "%s", button1 = YES or "Yes", button2 = NO or "No",
                OnAccept = function(_, data) if data then data() end end,
                timeout = 0, whileDead = true, hideOnEscape = true, preferredIndex = 3,
            }
            local dlg = StaticPopup_Show("FURBALL_CONFIRM", text, nil, fn)
            if dlg then dlg:SetFrameStrata("FULLSCREEN_DIALOG") end
        end
        local function After(msg) RefreshAllControls(); Say(msg) end

        Section(pSettings, "Profiles")
        if PF and PF.Available() then
            LiveNote(pSettings, function()
                return "Using profile: |cffffc34d" .. PF.Current() .. "|r. HUD, Litter Box and gear settings are saved in the profile; fight history stays with each character."
            end, 2)
            Dropdown(pSettings, "Switch to profile", function() return PF.List(false) end,
                function() return PF.Current() end,
                function(v) PF.Switch(v); After("Switched to " .. v .. ".") end, LEFT)
            Dropdown(pSettings, "Copy settings from", function() return PF.List(true) end,
                function() return nil end,
                function(v)
                    Confirm("Copy all settings from \"" .. v .. "\" into \"" .. PF.Current() .. "\"? This replaces the current profile's settings.",
                        function() PF.CopyFrom(v); After("Copied " .. v .. " into " .. PF.Current() .. ".") end)
                end, RIGHT)
            Note(pSettings, "New profile name:")
            nameBox = TextBox(pSettings, 26, function() return "" end)
            ActionButton(pSettings, "Create & Switch", function()
                local name = strtrim(nameBox.edit:GetText() or "")
                if name == "" then Say("|cffff6666Type a name first.|r") return end
                nameBox.edit:SetText(""); nameBox.edit:ClearFocus()
                PF.Switch(name)
                After("Created and switched to " .. name .. ". It starts with default settings; use Copy settings from to start from another.")
            end, { width = 150, inline = true })
            ActionButton(pSettings, "Profile for this character only", function()
                local key = PF.CharKey()
                if key then PF.Switch(key); After("Switched to " .. key .. ".") end
            end, { x = 162, width = 230, inline = true })
            ActionButton(pSettings, "Use shared Default", function()
                PF.Switch("Default"); After("Switched to Default.")
            end, { x = 404, width = 160 })
            Dropdown(pSettings, "Delete a profile", function() return PF.List(true) end,
                function() return nil end,
                function(v)
                    Confirm("Delete the profile \"" .. v .. "\"? This can't be undone.",
                        function() PF.Delete(v); After("Deleted " .. v .. ".") end)
                end, LEFT)
            local y0 = pSettings.y
            pSettings.y = y0 - 18   -- line the button up with the dropdown beside it
            ActionButton(pSettings, "Reset This Profile", function()
                Confirm("Reset \"" .. PF.Current() .. "\" to Furball's default settings?",
                    function() PF.Reset(); After(PF.Current() .. " reset to defaults.") end)
            end, { x = HALF + 32, width = 170, inline = true })
            pSettings.y = y0 - 54

            Section(pSettings, "Share a Profile")
            Note(pSettings, "Export makes a text string of the current profile you can paste to a friend or into Discord. Import replaces the current profile with a pasted string (your minimap button stays where it is).")
            ioBox = TextBox(pSettings, 70, function() return "" end)
            ActionButton(pSettings, "Export", function()
                local str, err = PF.Export()
                if not str then Say("|cffff6666" .. tostring(err) .. "|r") return end
                ioBox.edit:SetText(str)
                ioBox.edit:SetFocus()
                ioBox.edit:HighlightText()
                Say("Exported " .. PF.Current() .. ". Press Ctrl+C to copy it.")
            end, { width = 120, inline = true })
            ActionButton(pSettings, "Import", function()
                local text = ioBox.edit:GetText() or ""
                local data, err = PF.Decode(text)
                if not data then Say("|cffff6666" .. tostring(err) .. "|r") return end
                Confirm("Import " .. (data.name and ("\"" .. tostring(data.name) .. "\" ") or "") .. "into \"" .. PF.Current() .. "\"? This replaces its settings.",
                    function()
                        local ok, msg = PF.Import(text)
                        ioBox.edit:SetText(""); ioBox.edit:ClearFocus()
                        After(ok and msg or ("|cffff6666" .. tostring(msg) .. "|r"))
                    end)
            end, { x = 132, width = 120 })
            profileNote = Note(pSettings, "")
        else
            Note(pSettings, "Profiles need AceDB-3.0, which ships in Furball's Libs folder. It didn't load, so settings are saved per character.")
        end

        Section(pSettings, "Save & Reset")
        Note(pSettings, "Settings save automatically. Use the button below to put the HUD back to how Furball looks out of the box.")
        ActionButton(pSettings, "Reset HUD Settings", function()
            if _G.FurballResetIntelligenceSettings then _G.FurballResetIntelligenceSettings() end
            RefreshAllControls()
            RefreshIntel()
            if statusNote then statusNote:SetText("|cffffd100HUD settings reset to defaults.|r") end
        end, { width = 180 })
        statusNote = Note(pSettings, "")
        pSettings:Finish()
    end

    win:SetScript("OnShow", function() ShowPage(win.pages[1]) end)
    win:SetScript("OnHide", function()
        if colorPopup then colorPopup:Hide() end
        if ddList then ddList:Hide() end
    end)
    optionsWin = win
end

local function ToggleConfig()
    if not optionsWin then CreateOptionsWindow() end
    optionsWin:SetShown(not optionsWin:IsShown())
end

_G.FurballToggleConfig = ToggleConfig

ns.OnReady(function() db = ns.db end)
ns.Command("config", ToggleConfig, "Open options (also right-click the HUD)")
ns.Command("options", ToggleConfig)
