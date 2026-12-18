-- Furball configuration defaults.
-- Saved settings are stored per character in FurballDB.

FurballConfig = {
    version = "1.0.3",
    subtitle = "Claws & Effect",

    -- Legacy glow defaults kept only so old saved variables don't error.
    defaults = {
        enabled = true,
        locked = true,
        point = nil,
        x = nil,
        y = nil,
    },

    intelligenceDefaults = {
        enabled = true,
        hudEnabled = true,
        minimap = true,
        minimapAngle = 220,
        historyLimit = 10,

        -- Elements & Readouts
        showEnergy = true,
        showCombo = true,
        showMana = true,
        showPoised = true,
        showShiftingPower = true,
        showBarText = true,
        showTicks = true,
        tickCount = 4,
        dotSize = 9,
        energyAsPercent = true,
        manaExact = true,

        -- Coach HUD pieces
        showTimers = true,          -- Rip / Rake / Shifting Power timer icons
        showShiftMarker = true,     -- line on the energy bar at the Shifting Power threshold
        shiftMarkerColor = { 0.72, 0.55, 1.00 },
        shiftMarkerAlpha = 0.95,
        shiftMarkerWidth = 2,

        -- Visibility, scale, anchoring
        hudScale = 1.0,
        clickThrough = false,       -- locked HUD ignores the mouse
        visibility = "always",      -- always | cat | combat | catcombat
        oocAlpha = 1.0,             -- alpha out of combat
        anchorTo = "screen",        -- bars frame: screen | target | targethealth | player
        anchorSide = "above",       -- above | below | left | right | center
        anchorX = 0,
        anchorY = 0,

        -- Bars
        barTexture = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill",
        barTextureName = "Raid",
        barLayout = "stacked",      -- stacked | manaTop | sideBySide | energyOnly
        manaRatio = 0.34,
        barGap = 1,
        barPad = 2,
        reverseFill = false,
        gradient = true,
        energyColor2 = { 1.00, 0.50, 0.08 },
        energyAlpha2 = 1.0,
        manaColor2 = { 0.12, 0.34, 0.85 },
        manaAlpha2 = 1.0,
        showRage = false,           -- Bear Form: the energy bar shows rage
        rageColor = { 0.86, 0.14, 0.12 },
        rageAlpha = 1.0,
        rageColor2 = { 1.00, 0.38, 0.22 },
        rageAlpha2 = 1.0,
        emptyColor = { 0, 0, 0 },
        emptyAlpha = 0.35,
        bgColor = { 0.045, 0.048, 0.058 },
        borderSize = 1,

        -- Text
        font = "Fonts\\FRIZQT__.TTF",
        fontName = "Friz Quadrata",
        fontOutline = "OUTLINE",    -- NONE | OUTLINE | THICKOUTLINE | MONOCHROME
        fontShadow = true,
        energyTextPos = "left",     -- left | center | right | hidden
        manaTextPos = "right",
        flagsTextPos = "center",    -- center | above | below

        -- Combo points
        cpShape = "square",
        cpSpacing = 3,              -- 0 = automatic
        cpMatchWidth = true,        -- plain shapes stretch to the width of what they attach to
        cpOrientation = "horizontal",
        cpReverse = false,
        cpAttach = "bars",          -- bars | screen | target | targethealth | player
        cpSide = "above",           -- above | below | left | right | center
        cpX = 0,
        cpY = 0,
        cpScale = 1.0,
        cpHideNoTarget = true,      -- when attached to the target, hide with no target
        cpGradient = false,
        cpFullChange = true,
        cpFullColor = { 1.00, 0.28, 0.18 },
        cpFullAlpha = 1.0,
        cpSockets = true,
        socketColor = { 0.16, 0.17, 0.20 },
        socketAlpha = 0.85,
        cpOutline = true,
        cpPulse = false,
        cpHideEmpty = false,

        -- Timer icons
        timerIconSize = 30,
        timerSpacing = 4,
        timerAttach = "bars",       -- bars | screen | target | targethealth | player
        timerSide = "below",
        timerX = 0,
        timerY = 0,
        timerScale = 1.0,
        timerNumbers = true,
        timerSwipe = true,
        timerBorder = true,
        timerZoom = true,
        timerBorderSize = 2,        -- screen pixels
        timerHideOOC = false,       -- timers only show in combat
        timerOnlyApplied = false,   -- Rip/Rake/Faerie Fire only show while up on the target
        timerShiftOnlyReady = false, -- Shifting Power only shows when it's off cooldown
        timerWarnTime = 3,          -- seconds left when a debuff timer warns (gold border, blink)
        timerBlink = true,          -- blink during the warning time
        timerDownMark = true,       -- red ! on a timer when its debuff is down mid-fight
        timerFF = false,            -- optional Faerie Fire timer
        timerShift = true,          -- Shifting Power timer
        timerClickCast = true,      -- clicking a timer casts its spell (secure button)
        timerHotkeys = true,        -- show bound keys on the timer icons
        timerBorderColor = { 0, 0, 0 },
        timerBorderAlpha = 1.0,
        timerReadyColor = { 0.72, 0.55, 1.00 },   -- Shifting Power ready
        timerReadyAlpha = 1.0,
        timerEndingColor = { 1.00, 0.82, 0.20 },  -- bleed has 2 sec or less left
        timerEndingAlpha = 1.0,
        timerDownColor = { 1.00, 0.25, 0.20 },    -- bleed down mid-fight
        timerDownAlpha = 1.0,

        -- Layout & Frame
        locked = true,
        point = "CENTER",
        x = 0,
        y = -170,
        width = 230,
        height = 24,
        fontSize = 12,
        opacity = 0.84,
        background = true,
        border = true,

        -- Colors & Alpha (RGB 0..1 + Alpha 0.05..1)
        energyColor = { 0.96, 0.72, 0.16 },
        energyAlpha = 1.0,
        manaColor = { 0.25, 0.58, 0.98 },
        manaAlpha = 1.0,
        cpColor = { 1.00, 0.76, 0.22 },
        cpAlpha = 1.00,
        textColor = { 0.93, 0.94, 0.96 },
        textAlpha = 1.00,
        outlineColor = { 0, 0, 0 },
        outlineAlpha = 0.9,
        logoColor = { 1.00, 0.62, 0.20 },   -- Furball cat head icon (minimap, window titles)
        logoAlpha = 1.0,
    },

    coachDefaults = {
        shiftThreshold = 50,        -- "Cast Shifting Power on cooldown, provided you are below 50 Energy"
        shiftCooldown = 0,          -- 0 = learn from the game (wiki: 8 sec)
        ripDuration = 0,            -- 0 = read from the spell text (wiki: 12 sec)
        rakeDuration = 0,
        ffDuration = 0,           -- 0 = read from the spell text
        minFightSeconds = 15,       -- shorter fights are logged but not graded
        keepHistory = true,         -- keep the last fights between sessions
    },

    gearDefaults = {
        tooltip = true,             -- EP line on item tooltips
        tooltipUpgrade = true,      -- "+X over equipped" on item tooltips
        tooltipDiff = true,         -- stat changes line
        tooltipPct = true,          -- % change of your total
        tooltipNotCat = true,       -- "Not cat gear" / "Druids can't use this" lines
        tooltipShiftOnly = false,   -- only while holding Shift
        tooltipCompact = false,     -- one line, no label
        tooltipRank = true,         -- bar: how it ranks against the best you own
        countEnchants = true,       -- permanent enchants count toward EP
        hitCap = 8,                 -- % melee hit vs raid bosses (Icy Veins, Forever)
        expertiseCap = 6.5,         -- % dodge removed by expertise (attacking from behind)
        weightsName = "Phase 1 Cat",
        weightsString = '( Pawn: v1: "Phase 1 Cat": Class=Druid,Strength=0.685,Agility=0.788,Intellect=0.055,Ap=0.284,FeralAp=0.283,HitRating=6.813,ExpertiseRating=6.598,CritRating=8.661,HasteRating=3.825,Mp5=0.091,ArmorPenetration=0.106,MeleeDps=2.476 )',
    },

    -- The pinned Discord weights, used by "Reset weights".
    defaultWeightsString = '( Pawn: v1: "Phase 1 Cat": Class=Druid,Strength=0.685,Agility=0.788,Intellect=0.055,Ap=0.284,FeralAp=0.283,HitRating=6.813,ExpertiseRating=6.598,CritRating=8.661,HasteRating=3.825,Mp5=0.091,ArmorPenetration=0.106,MeleeDps=2.476 )',

    colorPresets = {
        { name = "Nature", color = { 0.20, 1.00, 0.40 } },
        { name = "Aqua",   color = { 0.10, 0.80, 1.00 } },
        { name = "Violet", color = { 0.72, 0.30, 1.00 } },
        { name = "Gold",   color = { 1.00, 0.68, 0.12 } },
        { name = "Red",    color = { 1.00, 0.18, 0.18 } },
        { name = "White",  color = { 1.00, 1.00, 1.00 } },
    },
}
