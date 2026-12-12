# Cuts art/shape_sheet.png (8 x 5 white icons on dark) into 64x64 white-on-transparent TGAs.
import sys, os
from PIL import Image
import numpy as np
SHEET, OUT = sys.argv[1], sys.argv[2]
NAMES = [
    ["catface", "paw", "claw", None, None, None, "triangle", "star"],
    ["heart", "moon", "plus", "hexagon", "octagon", "oval", "pentagon", "ring"],
    ["drop", "arrow", "lightning", "fishbone", "yarn", "bell", "bone", "mouse"],
    ["sittingcat", "feather", "leaf", "crown", "cloud", "key", "spiral", "clover"],
    ["skull", "gem", "shield", "hourglass", "target", "sun", "cathead", "pawswipe"],
]
ROWS = [(164, 267), (308, 411), (452, 557), (597, 699), (739, 845)]
COLS = [(14, 129), (165, 265), (310, 409), (450, 557), (593, 702), (739, 845), (885, 986), (1026, 1134)]
L = np.asarray(Image.open(SHEET).convert("L")).astype(float)
BG, FG = 20.0, 235.0
os.makedirs(OUT, exist_ok=True)
SIZE, INNER = 64, 60
for r, (y0, y1) in enumerate(ROWS):
    for c, (x0, x1) in enumerate(COLS):
        name = NAMES[r][c]
        if not name:
            continue
        a = np.clip((L[y0 - 4:y1 + 5, x0 - 4:x1 + 5] - BG) / (FG - BG), 0, 1)
        ys, xs = np.where(a > 0.05)
        a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        h, w = a.shape
        k = INNER / max(h, w)
        img = Image.fromarray((a * 255).astype(np.uint8), "L").resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
        alpha = Image.new("L", (SIZE, SIZE), 0)
        alpha.paste(img, ((SIZE - img.width) // 2, (SIZE - img.height) // 2))
        out = Image.new("RGBA", (SIZE, SIZE), (255, 255, 255, 0))
        out.putalpha(alpha)
        out.save(os.path.join(OUT, name + ".tga"))
        print(name, img.size)
