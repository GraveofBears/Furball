# Builds the CurseForge page art (banner, section headers, shape showcase, divider) from the
# addon's own art sheets, into ../curseforge/.  Run from the art folder:  python make_curse_art.py
import os, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "curseforge")
os.makedirs(OUT, exist_ok=True)
FONTS = "C:/Windows/Fonts/"
BLACK, BOLD, REG = FONTS + "seguibl.ttf", FONTS + "segoeuib.ttf", FONTS + "segoeui.ttf"
SERIF = FONTS + "georgiab.ttf"   # matches the serif FURBALL on the icon

# copper, sampled from the user's icon (art/icon.png)
COPPER_HI, COPPER, COPPER_LO = (255, 231, 192), (255, 174, 73), (176, 92, 14)
ORANGE = COPPER
PURPLE = (170, 110, 255)
GOLD = (255, 209, 0)
CREAM = (245, 236, 225)
MUTED = (170, 160, 180)
BG_TOP, BG_BOT = (26, 20, 16), (8, 8, 8)
W = 1200

# --- art masks (white-on-dark sheets -> alpha) ------------------------------------------
def sheet_alpha(path, bg, fg):
    L = np.asarray(Image.open(path).convert("L")).astype(float)
    return np.clip((L - bg) / (fg - bg), 0, 1)

SHAPE_L = sheet_alpha(os.path.join(HERE, "shape_sheet.png"), 20.0, 235.0)
NAMES = [
    ["catface", "paw", "claw", None, None, None, "triangle", "star"],
    ["heart", "moon", "plus", "hexagon", "octagon", "oval", "pentagon", "ring"],
    ["drop", "arrow", "lightning", "fishbone", "yarn", "bell", "bone", "mouse"],
    ["sittingcat", "feather", "leaf", "crown", "cloud", "key", "spiral", "clover"],
    ["skull", "gem", "shield", "hourglass", "target", "sun", "cathead", "pawswipe"],
]
ROWS = [(164, 267), (308, 411), (452, 557), (597, 699), (739, 845)]
COLS = [(14, 129), (165, 265), (310, 409), (450, 557), (593, 702), (739, 845), (885, 986), (1026, 1134)]

def trim(a):
    ys, xs = np.where(a > 0.05)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]

ICONS = {}
for r, (y0, y1) in enumerate(ROWS):
    for c, (x0, x1) in enumerate(COLS):
        if NAMES[r][c]:
            ICONS[NAMES[r][c]] = trim(SHAPE_L[y0 - 4:y1 + 5, x0 - 4:x1 + 5])

def cat_head():
    L = sheet_alpha(os.path.join(HERE, "hairball_sheet.png"), 19.0, 235.0)
    PX, PY, WX, WY, WIN = 25, 59, 24, 32, 252          # frame 1, as in make_logo.py
    return trim(L[PY + WY:PY + WY + WIN, PX + WX:PX + WX + WIN])
CATHEAD = cat_head()

def mask(a, size):
    """alpha array -> L image fitted inside size x size (keeps aspect)."""
    h, w = a.shape
    k = size / max(h, w)
    return Image.fromarray((a * 255).astype(np.uint8), "L").resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)

def paste_tinted(img, m, xy, color, alpha=1.0, glow=0, angle=0):
    if angle:
        m = m.rotate(angle, resample=Image.BICUBIC, expand=True)
    if alpha < 1:
        m = m.point(lambda v: int(v * alpha))
    if glow:
        pad = glow * 3
        g = Image.new("L", (m.width + pad * 2, m.height + pad * 2), 0)
        g.paste(m, (pad, pad))
        g = g.filter(ImageFilter.GaussianBlur(glow)).point(lambda v: int(v * 0.85))
        layer = Image.new("RGBA", g.size, color + (0,))
        layer.putalpha(g)
        img.alpha_composite(layer, (xy[0] - pad, xy[1] - pad))
    layer = Image.new("RGBA", m.size, color + (0,))
    layer.putalpha(m)
    img.alpha_composite(layer, xy)

def metal_layer(m, stops=(COPPER_HI, COPPER, COPPER_LO)):
    """RGBA layer shaped like mask m, filled top-to-bottom with a copper gradient and a sheen."""
    w, h = m.size
    t = np.linspace(0, 1, h)[:, None]
    a, b, c = (np.array(x, float) for x in stops)
    top = a + (b - a) * np.clip(t / 0.45, 0, 1)
    col = np.where(t < 0.45, top, b + (c - b) * np.clip((t - 0.45) / 0.55, 0, 1))
    arr = np.repeat(col[:, None, :], w, axis=1)
    # soft diagonal sheen
    yy, xx = np.mgrid[0:h, 0:w]
    sheen = np.exp(-(((xx / max(w, 1)) - (yy / max(h, 1)) * 0.6 - 0.25) ** 2) / 0.02) * 40
    arr = np.clip(arr + sheen[..., None], 0, 255).astype(np.uint8)
    layer = Image.fromarray(arr, "RGB").convert("RGBA")
    layer.putalpha(m)
    return layer

def paste_metal(img, m, xy, glow=0, outline=0):
    if glow:
        pad = glow * 3
        g = Image.new("L", (m.width + pad * 2, m.height + pad * 2), 0)
        g.paste(m, (pad, pad))
        g = g.filter(ImageFilter.GaussianBlur(glow)).point(lambda v: int(v * 0.6))
        layer = Image.new("RGBA", g.size, COPPER + (0,)); layer.putalpha(g)
        img.alpha_composite(layer, (xy[0] - pad, xy[1] - pad))
    if outline:
        o = m.filter(ImageFilter.MaxFilter(outline * 2 + 1))
        layer = Image.new("RGBA", o.size, (20, 10, 4, 0)); layer.putalpha(o)
        img.alpha_composite(layer, xy)
    img.alpha_composite(metal_layer(m), xy)

def metal_text(img, xy, s, font, glow=0, outline=2, spacing=0):
    """Copper text; xy is the top-left of the text box."""
    widths = [font.getbbox(ch)[2] for ch in s]
    w = sum(widths) + spacing * (len(s) - 1) + outline * 4 + 8
    asc, desc = font.getmetrics()
    m = Image.new("L", (w, asc + desc + outline * 4), 0)
    d = ImageDraw.Draw(m)
    x = outline * 2
    for ch, cw in zip(s, widths):
        d.text((x, outline * 2), ch, font=font, fill=255)
        x += cw + spacing
    bb = m.getbbox()
    m = m.crop(bb)
    paste_metal(img, m, (xy[0], xy[1]), glow=glow, outline=outline)
    return m.size

def gradient(w, h, top, bot):
    t = np.linspace(0, 1, h)[:, None, None]
    arr = (np.array(top)[None, None, :] * (1 - t) + np.array(bot)[None, None, :] * t)
    arr = np.repeat(arr, w, axis=1).astype(np.uint8)
    return Image.fromarray(arr, "RGB").convert("RGBA")

def text(d, xy, s, font, fill, anchor="la", shadow=True):
    if shadow:
        d.text((xy[0] + 2, xy[1] + 3), s, font=font, fill=(0, 0, 0, 160), anchor=anchor)
    d.text(xy, s, font=font, fill=fill, anchor=anchor)

def glow_text(img, xy, s, font, fill, glow_color, radius=10, anchor="la"):
    g = Image.new("L", img.size, 0)
    ImageDraw.Draw(g).text(xy, s, font=font, fill=255, anchor=anchor)
    g = g.filter(ImageFilter.GaussianBlur(radius)).point(lambda v: int(v * 0.7))
    layer = Image.new("RGBA", img.size, glow_color + (0,))
    layer.putalpha(g)
    img.alpha_composite(layer)
    d = ImageDraw.Draw(img)
    text(d, xy, s, font, fill, anchor)

def scatter_paws(img, n, seed, alpha=0.05, size=(26, 46)):
    rnd = random.Random(seed)
    for _ in range(n):
        s = rnd.randint(*size)
        x, y = rnd.randint(-20, img.width), rnd.randint(-20, img.height)
        paste_tinted(img, mask(ICONS["paw"], s), (x, y), CREAM, alpha, angle=rnd.randint(-40, 40))

def round_rect(d, box, r, fill=None, outline=None, width=1):
    d.rounded_rectangle(box, r, fill=fill, outline=outline, width=width)

def bar(img, box, frac, c1, c2):
    x0, y0, x1, y1 = box
    d = ImageDraw.Draw(img)
    round_rect(d, box, 5, fill=(16, 12, 20, 255), outline=(0, 0, 0, 255), width=2)
    fw = int((x1 - x0 - 6) * frac)
    if fw > 0:
        g = Image.new("RGBA", (fw, y1 - y0 - 6))
        for i in range(fw):
            t = i / max(1, fw - 1)
            col = tuple(int(c1[k] * (1 - t) + c2[k] * t) for k in range(3))
            ImageDraw.Draw(g).line([(i, 0), (i, g.height)], fill=col + (255,))
        sheen = Image.new("RGBA", g.size, (255, 255, 255, 0))
        ImageDraw.Draw(sheen).rectangle([0, 0, g.width, g.height // 2], fill=(255, 255, 255, 38))
        g.alpha_composite(sheen)
        m = Image.new("L", g.size, 0)
        ImageDraw.Draw(m).rounded_rectangle([0, 0, g.width - 1, g.height - 1], 3, fill=255)
        img.paste(g, (x0 + 3, y0 + 3), m)

def frame(img, inset=8):
    """Thin double copper frame, like the border on the icon."""
    d = ImageDraw.Draw(img)
    w, h = img.size
    d.rectangle([inset, inset, w - 1 - inset, h - 1 - inset], outline=COPPER_LO + (255,), width=2)
    d.rectangle([inset + 6, inset + 6, w - 1 - inset - 6, h - 1 - inset - 6], outline=(110, 58, 12, 255), width=1)

# --- banner -------------------------------------------------------------------------------
def banner():
    H = 400
    img = gradient(W, H, BG_TOP, BG_BOT)
    # soft orange light behind the cat
    light = Image.new("L", (W, H), 0)
    ImageDraw.Draw(light).ellipse([40, 20, 420, 400], fill=110)
    light = light.filter(ImageFilter.GaussianBlur(70))
    layer = Image.new("RGBA", (W, H), ORANGE + (0,)); layer.putalpha(light); img.alpha_composite(layer)
    light = Image.new("L", (W, H), 0)
    ImageDraw.Draw(light).ellipse([760, 60, 1260, 420], fill=70)
    light = light.filter(ImageFilter.GaussianBlur(90))
    layer = Image.new("RGBA", (W, H), COPPER_LO + (0,)); layer.putalpha(light); img.alpha_composite(layer)
    scatter_paws(img, 34, 7, 0.04)

    # the user's icon, whole and square, with a soft copper glow and a drop shadow
    icon = Image.open(os.path.join(HERE, "icon.png")).convert("RGBA").resize((300, 300), Image.LANCZOS)
    ix, iy = 70, 50
    halo = Image.new("L", (W, H), 0)
    ImageDraw.Draw(halo).rounded_rectangle([ix - 10, iy - 10, ix + 310, iy + 310], 18, fill=130)
    halo = halo.filter(ImageFilter.GaussianBlur(22))
    layer = Image.new("RGBA", (W, H), COPPER + (0,)); layer.putalpha(halo); img.alpha_composite(layer)
    shadow = Image.new("L", (W, H), 0)
    ImageDraw.Draw(shadow).rectangle([ix + 6, iy + 10, ix + 306, iy + 310], fill=200)
    shadow = shadow.filter(ImageFilter.GaussianBlur(8))
    layer = Image.new("RGBA", (W, H), (0, 0, 0, 0)); layer.putalpha(shadow); img.alpha_composite(layer)
    img.alpha_composite(icon, (ix, iy))
    ImageDraw.Draw(img).rectangle([ix - 1, iy - 1, ix + 300, iy + 300], outline=COPPER_LO + (255,), width=1)

    size = 108
    while ImageFont.truetype(SERIF, size).getbbox("FURBALL")[2] + 6 * 6 > 880 - 410 - 40:
        size -= 2
    metal_text(img, (412, 96), "FURBALL", ImageFont.truetype(SERIF, size), glow=10, outline=3, spacing=6)
    metal_text(img, (416, 214), "CLAWS  &  EFFECT", ImageFont.truetype(SERIF, 30), outline=2, spacing=3)
    d = ImageDraw.Draw(img)
    text(d, (416, 272), "The feral cat coach & HUD for WoW Forever", ImageFont.truetype(REG, 24), MUTED)

    # little HUD: combo paws, energy, mana
    x0, y0 = 912, 118
    for i in range(5):
        lit = i < 4
        if lit:
            paste_metal(img, mask(ICONS["paw"], 34), (x0 + i * 52, y0), glow=5)
        else:
            paste_tinted(img, mask(ICONS["paw"], 34), (x0 + i * 52, y0), (90, 70, 60), 0.6)
    bar(img, (x0 - 6, y0 + 52, x0 + 254, y0 + 84), 0.72, (255, 196, 40), (255, 232, 110))
    bar(img, (x0 - 6, y0 + 88, x0 + 254, y0 + 104), 0.46, (40, 110, 255), (90, 170, 255))
    # timers
    for i, (name, col, num) in enumerate((("claw", (220, 60, 50), "9"), ("pawswipe", (230, 120, 40), "2"), ("lightning", PURPLE, ""))):
        bx, by = x0 + i * 62, y0 + 124
        border = GOLD if num == "2" else (PURPLE if not num else (0, 0, 0))
        round_rect(d, (bx, by, bx + 50, by + 50), 4, fill=(24, 18, 30, 255), outline=border + (255,), width=3)
        paste_tinted(img, mask(ICONS[name], 32), (bx + 9, by + 9), col)
        if num:
            text(d, (bx + 25, by + 25), num, ImageFont.truetype(BLACK, 22), CREAM, anchor="mm")
    frame(img)
    img.convert("RGB").save(os.path.join(OUT, "furball-banner.png"))

# --- section headers ----------------------------------------------------------------------
SECTIONS = [
    ("honest", "shield", "Honest by Design", "Only what the game really shows. Nothing guessed."),
    ("litterbox", "fishbone", "The Litter Box", "Your fight review, scooped fresh after every pull"),
    ("catwalk", "crown", "The Catwalk", "Is this drop actually a cat upgrade?"),
    ("hud", "paw", "The HUD", "Energy, mana, combo points. Anywhere you want them."),
    ("timers", "claw", "Timers, Clicks & Hotkeys", "Rip, Rake, Shifting Power and Faerie Fire"),
    ("profiles", "key", "Profiles & Sharing", "One look for every alt, or one each"),
    ("minimap", "yarn", "Minimap Button", "Square maps, collectors, and one very sick cat"),
    ("commands", "lightning", "Slash Commands", "/furball and friends"),
]

def header(slug, icon, title, sub, idx):
    H = 120
    img = gradient(W, H, (24, 19, 15), (9, 9, 9))
    scatter_paws(img, 10, 100 + idx, 0.03, (20, 34))
    d = ImageDraw.Draw(img)
    # copper underline with a soft glow
    line = Image.new("L", (W, H), 0)
    ImageDraw.Draw(line).line([(130, H - 16), (W - 40, H - 16)], fill=255, width=3)
    line = line.filter(ImageFilter.GaussianBlur(3))
    layer = Image.new("RGBA", (W, H), COPPER + (0,)); layer.putalpha(line); img.alpha_composite(layer)
    lm = Image.new("L", (W - 170, 2), 255)
    img.alpha_composite(metal_layer(lm), (130, H - 17))
    # icon in a small copper ring, like the logo
    ring = Image.new("L", (92 * 4, 92 * 4), 0)
    ImageDraw.Draw(ring).ellipse([6, 6, 362, 362], outline=255, width=10)
    ring = ring.resize((92, 92), Image.LANCZOS)
    paste_metal(img, ring, (22, 14))
    m = mask(ICONS[icon], 54)
    paste_metal(img, m, (22 + 46 - m.width // 2, 14 + 46 - m.height // 2), glow=5)
    metal_text(img, (134, 18), title, ImageFont.truetype(SERIF, 40), outline=2, spacing=1)
    d = ImageDraw.Draw(img)
    text(d, (136, 70), sub, ImageFont.truetype(REG, 22), MUTED)
    frame(img, 3)
    img.convert("RGB").save(os.path.join(OUT, "header-%s.png" % slug))

# --- the 41 combo point shapes -----------------------------------------------------------
def shapes():
    names = ["circle", "box", "diamond", "segment"] + [n for row in NAMES for n in row if n]
    cols, cell = 14, 76
    rows = math.ceil(len(names) / cols)
    H = 70 + rows * cell + 20
    img = gradient(W, H, (24, 19, 15), (9, 9, 9))
    d = ImageDraw.Draw(img)
    tf = ImageFont.truetype(SERIF, 26)
    tw = tf.getbbox("41 combo point shapes, in any color you like")[2]
    metal_text(img, ((W - tw) // 2, 20), "41 combo point shapes, in any color you like", tf, outline=2)
    ox = (W - cols * cell) // 2
    palette = [(255, 158, 51), (255, 96, 64), (255, 209, 0), (170, 110, 255), (90, 200, 255), (120, 230, 120)]
    for i, n in enumerate(names):
        r, c = divmod(i, cols)
        cx, cy = ox + c * cell + cell // 2, 70 + r * cell + cell // 2
        col = palette[(r + c) % len(palette)]
        if n == "circle":
            m = Image.new("L", (44, 44), 0); ImageDraw.Draw(m).ellipse([2, 2, 41, 41], fill=255)
        elif n == "box":
            m = Image.new("L", (40, 40), 0); ImageDraw.Draw(m).rectangle([2, 2, 37, 37], fill=255)
        elif n == "diamond":
            m = Image.new("L", (46, 46), 0); ImageDraw.Draw(m).polygon([(23, 1), (45, 23), (23, 45), (1, 23)], fill=255)
        elif n == "segment":
            m = Image.new("L", (56, 18), 0); ImageDraw.Draw(m).rounded_rectangle([1, 1, 54, 16], 3, fill=255)
        else:
            m = mask(ICONS[n], 46)
        paste_tinted(img, m, (cx - m.width // 2, cy - m.height // 2), col, glow=5)
    frame(img, 3)
    img.convert("RGB").save(os.path.join(OUT, "shapes.png"))

# --- divider ------------------------------------------------------------------------------
def divider():
    H = 50
    img = Image.new("RGBA", (W, H), BG_BOT + (255,))
    d = ImageDraw.Draw(img)
    d.line([(60, H // 2), (W // 2 - 70, H // 2)], fill=COPPER_LO + (255,), width=2)
    d.line([(W // 2 + 70, H // 2), (W - 60, H // 2)], fill=COPPER_LO + (255,), width=2)
    for i in range(3):
        if i == 1:
            paste_metal(img, mask(ICONS["paw"], 24), (W // 2 - 50 + i * 38, 12), glow=4)
        else:
            paste_tinted(img, mask(ICONS["paw"], 20), (W // 2 - 50 + i * 38 + 2, 15), COPPER_LO, 0.8)
    img.convert("RGB").save(os.path.join(OUT, "divider.png"))

banner()
for i, s in enumerate(SECTIONS):
    header(*s, i)
shapes()
divider()
print("wrote", sorted(os.listdir(OUT)))
