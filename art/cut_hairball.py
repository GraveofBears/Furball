# Cuts art/hairball_sheet.png (4 x 2 frames, white on dark) into a 512x256 white-on-transparent
# sprite sheet of 128px cells, keeping every frame in the same window so the motion stays put.
import sys
from PIL import Image
import numpy as np
SHEET, OUT = sys.argv[1], sys.argv[2]
X, Y, PANEL = [25, 353, 681, 1009], [59, 387], 310
WX, WY, WIN = 24, 32, 252          # common window inside each panel (covers all 8 frames)
CELL, INNER = 128, 120
L = np.asarray(Image.open(SHEET).convert("L")).astype(float)
BG, FG = 19.0, 235.0
alpha = Image.new("L", (CELL * 4, CELL * 2), 0)
for r in range(2):
    for c in range(4):
        x0, y0 = X[c] + WX, Y[r] + WY
        a = np.clip((L[y0:y0 + WIN, x0:x0 + WIN] - BG) / (FG - BG), 0, 1)
        img = Image.fromarray((a * 255).astype(np.uint8), "L").resize((INNER, INNER), Image.LANCZOS)
        pad = (CELL - INNER) // 2
        alpha.paste(img, (c * CELL + pad, r * CELL + pad))
out = Image.new("RGBA", alpha.size, (255, 255, 255, 0))
out.putalpha(alpha)
out.save(OUT)
print("saved", OUT, out.size)
