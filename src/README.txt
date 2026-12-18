FURBALL - CLAWS & EFFECT v1.0.3
By Gravebear
For WoW Forever (client 1.60.1 / Interface 16001)

WHAT IT DOES
Forever hides energy, mana and buffs from addons during combat and blocks the combat
log. Furball only shows what it can actually see: your own casts, combo points, and
spell, stat and gear data read outside combat. Nothing is estimated.

1. The Litter Box - fight review (left-click the HUD or minimap icon, or /furball report)
   - Only counts fights where you used a cat ability. Pulling aggro alone isn't logged.
   - Rip and Rake uptime on your main target, and how often they fell off.
   - Clipped bleeds: Rip or Rake re-cast while still running.
   - Rips cast with fewer than 5 combo points (only when the game shows combo points).
   - Shifting Power used vs possible, and how long it sat ready.
   - How many times you powershifted (re-cast Cat Form in combat).
   - Coach tips graded against the pinned priority list:
     Shifting Power on CD below 50 energy > Rip at 5 CP, never clip > Rake, never clip > Shred/Claw.
   - Keeps the last 10 fights between sessions (History tab).

2. The Catwalk - cat gear (item tooltips, Gear tab in The Litter Box, /furball gear)
   - Every item tooltip says CAT UPGRADE / Cat downgrade / Not cat gear / Druids can't use this,
     in a framed box: EP change and %, a bar ranking it against the best you own for that slot,
     and each stat change on its own line. Enchants and green "Equip:" bonuses (+% crit, +% hit,
     attack power) count; procs like Crusader and "vs Giants" bonuses are listed as Not counted.
   - Gear tab: hit and expertise vs caps, what stat to look for next, your gear by EP,
     and upgrades sitting in your bags.
   - Weights: the pinned "Phase 1 Cat" Pawn string by default. Paste a new one in
     Options > Gear. Stats you're capped on count as 0.

3. HUD (Options: HUD, Bars, Combo Points, Text, Timers, Colors)
   - Every setting has a ? next to it: hover it for what the setting does.
   - Combo points stretch to the width of the bars (or target health bar) by default.
   - Three separate frames: bars, combo points, timers. Unlock and drag any of them.
   - Each one attaches to the screen, the bars, your target frame, target health bar or
     player frame, or your target's floating nameplate (Blizzard, ElvUI, SUF, or any frame with a health bar), on any side, with
     nudge sliders and its own scale. /furball anchors shows what Furball can find.
   - Show always / only in Cat Form / only in combat; opacity out of combat; click-through.
   - Bars: any texture (plus ElvUI/SharedMedia ones), four layouts, gradients, reverse fill,
     mana share, gaps, padding, border thickness, empty-bar color.
   - Combo points: 41 shapes (circle, box, diamond, segments, and 37 white icons: cat faces,
     paws, claws, fish bones, yarn, mice...) tinted with your colors, any size/spacing,
     vertical, reversed, gradient, a 5-point color, pulse at 5, hide at 0, on your target's
     nameplate or health bar, or anywhere you drag them.
   - Text: any font, outline style, shadow, size, placement (every number, label and key can be hidden).
   - Timers: size, spacing, side, nudge, numbers, swipe, border, zoom, hide out of combat.
   - Optional Faerie Fire timer (off by default; from your own casts only).
   - Only show when applied (Rip/Rake/Faerie Fire); Shifting Power on/off, or only when ready.
   - Warning time: gold border and blink before a debuff falls off; a fallen-off debuff keeps its red ! mid-fight.
   - Energy, mana and combo points (these work in combat even though the numbers are hidden).
   - Rip / Rake / Shifting Power timer icons under the bar. A red ! means a bleed is down
     mid-fight. Shifting Power glows purple when ready and dims while you're above 50 energy.
   - Purple line on the energy bar at the Shifting Power threshold.
   - Optional rage bar in Bear Form, in the energy bar's spot, with its own color.
   - POISED (full energy, out of combat).

SLASH COMMANDS
/furball config    Options (also right-click the HUD or minimap icon)
/furball report    Last fight
/furball history   Saved fights
/furball gear      Gear review
/furball hud       Toggle the HUD
/furball minimap   Toggle the minimap button

NOTES
- Bleed timers start when you cast, so a dodged Rip still counts as applied.
- Set bonuses and on-use trinket effects aren't part of EP.

CLICK & HOTKEYS (Options > Timers)
   - Click the Rip, Rake, Shifting Power or Faerie Fire timer to cast it (secure action buttons).
   - Set a key for each from Furball (warns before taking a key something else uses; press
     again to override; Backspace clears; Clear All Furball Keys resets), or in the game's
     Key Bindings > AddOns > Furball. Keys show on the timers and are re-applied at login.

PROFILES (Options > Settings)
   - HUD, Litter Box and gear settings are saved in profiles (AceDB-3.0), shared by all your
     characters as "Default" unless a character picks its own. Fight history stays per character.
   - Switch, create, copy from, reset and delete profiles.
   - Export a profile as a text string to share; Import replaces the current profile with one.

MINIMAP BUTTON
   - Uses LibDBIcon (like Questie), so it follows square/custom minimaps and works with
     minimap button collectors. Its color is the "Furball icon" row on the Colors page.
   - Click it (or the cat head in a window title) and the cat coughs up a hairball.

LIBRARIES (in Libs\, each under its own license): LibStub, CallbackHandler-1.0,
LibDataBroker-1.1, LibDBIcon-1.0, AceDB-3.0, LibSharedMedia-3.0, LibDeflate.
