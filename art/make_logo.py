# Makes src/Media/logo.tga from hairball frame 1 (same art and scale as the animation), and
# prints where that logo square sits inside a 128px animation cell so the overlay can line up.
import sys
from PIL import Image
import numpy as np
SHEET, OUT = sys.argv[1], sys.argv[2]
PX, PY = 25, 59                     # frame 1 panel
WX, WY, WIN = 24, 32, 252           # same window as cut_hairball.py
CELL, INNER = 128, 120
L = np.asarray(Image.open(SHEET).convert("L")).astype(float)
a = np.clip((L[PY + WY:PY + WY + WIN, PX + WX:PX + WX + WIN] - 19.0) / (235.0 - 19.0), 0, 1)
ys, xs = np.where(a > 0.05)
cx, cy = (xs.min() + xs.max() + 1) / 2, (ys.min() + ys.max() + 1) / 2
side = max(xs.max() - xs.min() + 1, ys.max() - ys.min() + 1) * 1.06   # 3% breathing room each side
x0, y0 = cx - side / 2, cy - side / 2
img = Image.fromarray((a * 255).astype(np.uint8), "L")
crop = img.crop((round(x0), round(y0), round(x0 + side), round(y0 + side))).resize((64, 64), Image.LANCZOS)
crop = np.asarray(crop).copy()
crop[0, :] = crop[-1, :] = crop[:, 0] = crop[:, -1] = 0   # clear edge: sampling past it stays empty
out = Image.new("RGBA", (64, 64), (255, 255, 255, 0))
out.putalpha(Image.fromarray(crop, "L"))
out.save(OUT)
k, pad = INNER / WIN, (CELL - INNER) / 2
# logo square in cell pixels: left, top, side
print("LOGO_IN_CELL = { %.3f, %.3f, %.3f }" % (pad + round(x0) * k, pad + round(y0) * k, round(side) * k))
