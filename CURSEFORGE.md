![Furball - Claws & Effect](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/furball-banner.png)

> **Your cat has been playing badly. Furball knows. Furball will tell you.**
>
> A feral cat druid coach, gear checker and HUD built for **WoW Forever** (client 1.60.1).

**Furball watches every fight you have in Cat Form.** Afterwards it tells you what went right, what fell off, and what to fix next time. Meanwhile it keeps your energy, combo points and bleeds right where your eyes are, and tells you whether that shiny drop is actually a cat upgrade.

![](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/divider.png)

![Honest by Design](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-honest.png)

Forever hides **energy, mana and buffs** from addons during combat, and blocks the **combat log**. Lots of addons quietly guess their way around that.

**Furball doesn't guess.** It only shows what it can really see:

- Your own casts
- Combo points
- Spell, stat and gear data read outside combat

Nothing is estimated, so **you can trust every number it shows you.**

![The Litter Box](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-litterbox.png)

After a fight, **left-click the HUD or the minimap button**, or type `/furball report`. Then see what your cat left behind.

| What it checks | Why it matters |
|---|---|
| **Rip & Rake uptime** | How long your bleeds were actually ticking on your main target |
| **Clipped bleeds** | Re-casting Rip or Rake while it was still running wastes energy |
| **Weak Rips** | Rips cast with fewer than 5 combo points |
| **Shifting Power** | Casts used vs casts possible, and how long it sat ready |
| **Powershifts** | How often you re-cast Cat Form in combat |
| **History** | Your last 10 fights, kept between sessions |

**Coach tips** grade you against the feral priority list pinned in the feral Discord:

1. **Shifting Power** on cooldown, below 50 energy
2. **Rip** at 5 combo points, and never clip it
3. **Rake**, and never clip it
4. **Shred** (or Claw) to spend spare energy

Only fights where you used a cat ability count. Getting jumped while you're travelling won't clutter your history.

![The Catwalk](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-catwalk.png)

**Every item tooltip tells you straight away:**

> **CAT UPGRADE** · **Cat downgrade** · **Not cat gear** · **Druids can't use this**

...all in a neat framed box on the tooltip:

- the **EP change** and **% change**, and what it's compared against
- a **bar** showing how it ranks against the best you own for that slot
- **each stat that goes up or down**, one per line, in green or red
- **enchants and green "Equip:" bonuses counted** (+% crit, +% hit, attack power), so the comparison is what you'd really gain or lose
- anything EP can't price honestly, like **Crusader** or **attack power vs Giants**, listed under *Not counted* instead of guessed

The **Gear tab** (`/furball gear`) shows:

- **Hit and expertise** against their caps
- **Which stat to chase next**
- **Your gear ranked by EP**
- **Upgrades already sitting in your bags**

Stat weights start from the pinned **Phase 1 Cat** Pawn string. You can paste in a newer one any time, and stats you've already capped count as zero.

![The HUD](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-hud.png)

Three separate pieces: **bars**, **combo points** and **timers**. **Unlock and drag** each one anywhere, or **attach** it to:

- the screen, or the bars
- your target frame or its health bar
- your player frame
- **your target's floating nameplate** (Blizzard, ElvUI, SUF, or any nameplate with a health bar)

Each piece can go on any side, with nudge sliders and its own scale. It can show **always**, **only in Cat Form** or **only in combat**, fade out of combat, and be click-through.

**Bars**

- Energy and mana that **keep working in combat** even though Forever hides the numbers
- Any bar texture, including **ElvUI and SharedMedia** ones
- Four layouts, gradients, reverse fill, gaps, padding, borders and empty-bar colors
- A **purple line** at your Shifting Power energy threshold
- **POISED** when you're at full energy out of combat
- Optional **rage bar in Bear Form**, in the energy bar's spot with its own color

**Combo points**

![41 combo point shapes](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/shapes.png)

- **41 shapes**, including 37 hand-drawn icons: cat faces, paws, claws, fish bones, yarn balls, mice and more
- Any color, size and spacing; vertical or reversed; gradients
- A special **5-point color**, a **pulse at 5**, and hidden at 0
- They **follow your target**: a new or friendly target shows 0, and tabbing back shows that mob's points again
- They **stretch to match your bars** by default, or sit right on **your target's nameplate**

**Text:** any font, outline, shadow, size and placement. **Every number, label and key on the bars and timers can be hidden.**

> **Every single setting has a little ? next to it.** Hover it to see what it does.

![Timers, Clicks & Hotkeys](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-timers.png)

**Rip**, **Rake**, **Shifting Power**, and an optional **Faerie Fire** timer (it's free in Cat Form, a handy filler while you wait on energy).

- Countdown numbers, clock swipe, borders and zoom
- **Warning time:** a gold border and a **blink** just before a bleed falls off
- A **red !** when a bleed drops mid-fight
- Shifting Power **glows purple** when it's ready
- **Only show when applied** for debuffs, and **only show when ready** for Shifting Power
- **Hide out of combat**, if you only want them in a fight

**Click a timer to cast that spell**, just like an action button.

**Give each timer its own hotkey.** Set it in Furball's options or in *Key Bindings → AddOns → Furball*.

- Furball **warns you** before taking a key something else already uses; press the key again to take it anyway
- **Backspace** clears a key, and **Clear All Furball Keys** resets them all
- Your keys **show on the timers** like on action bars, and **come back every time you log in**

![Profiles & Sharing](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-profiles.png)

- Share one setup across **all your characters**, or give a character **its own**
- Switch, create, copy, reset and delete profiles
- **Export** your setup as a text string to share, and **Import** a friend's

Your fight history always stays with each character.

![Minimap Button](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-minimap.png)

- Works with **square and custom minimaps** and **minimap button collectors** (it uses LibDBIcon, like Questie)
- Recolor it to match your UI
- **Click it and the cat coughs up a hairball.** You'll see.

![Slash Commands](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/header-commands.png)

| Command | What it does |
|---|---|
| `/furball config` | Options (or **right-click** the HUD or minimap button) |
| `/furball report` | Your last fight in The Litter Box |
| `/furball history` | Your saved fights |
| `/furball gear` | Gear review |
| `/furball hud` | Show or hide the HUD |
| `/furball minimap` | Show or hide the minimap button |
| `/furball anchors` | Lists which frames Furball can attach to |

![](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/divider.png)

### Good to know

- Bleed timers start when you cast, so a **dodged Rip still counts** as applied.
- Faerie Fire is timed from **your own casts only**. If another druid keeps it up, Furball can't see theirs during combat.
- Set bonuses, on-use and on-hit effects **aren't part of the EP math**. The tooltip lists them under *Not counted*.
- Clicking a timer to cast doesn't work while timers sit on a **nameplate**, because nameplates move during combat and the click areas can't follow. **Hotkeys always work.**

### Libraries

Furball bundles these, each under its own license: LibStub, CallbackHandler-1.0, LibDataBroker-1.1, LibDBIcon-1.0, AceDB-3.0, LibSharedMedia-3.0, LibDeflate.

![](https://raw.githubusercontent.com/GraveofBears/Furball/main/curseforge/divider.png)

**Made by Gravebear.** Found a bug or have an idea? Leave a comment. The cat is listening.
