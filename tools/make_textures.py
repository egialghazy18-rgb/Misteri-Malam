# Tekstur tambahan: dinding anyaman bambu, daun kering, genangan.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
R = np.random.default_rng(7)
out = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "tex")
# anyaman bambu 2-2
n, cell = 256, 16
y, x = np.mgrid[0:n, 0:n]
cx, cy = x // cell, y // cell
vert = ((cx + cy) // 2) % 2 == 0
across = np.where(vert, x % cell, y % cell) / cell
along = np.where(vert, (y + cx % 2 * cell) % (cell * 2), (x + cy % 2 * cell) % (cell * 2)) / (cell * 2)
shade = 0.45 + 0.55 * np.sin(across * np.pi) ** 0.5
shade *= 0.65 + 0.35 * np.sin(along * np.pi) ** 0.3
strip = R.uniform(0.75, 1.15, 64)[np.where(vert, cx, cy + 32)]
big = np.array(Image.fromarray((R.random((8, 8)) * 255).astype(np.uint8)).resize((n, n), Image.BICUBIC)) / 255
img = np.array([150, 112, 66]) * (shade * strip * (0.65 + 0.6 * big))[..., None] + R.normal(0, 7, (n, n, 1))
Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(out + "/weave.png")
def scatter(name, colors, count, size, spread):
    im = Image.new("RGBA", (512, 512), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    for _ in range(count):
        while True:
            px, py = R.uniform(30, 482, 2)
            if np.hypot(px - 256, py - 256) < spread: break
        a = R.uniform(0, 6.28); L = R.uniform(size * 0.6, size * 1.4); W = L * 0.42
        dx, dy = np.cos(a), np.sin(a)
        pts = [(px - dx * L, py - dy * L), (px - dy * W, py + dx * W), (px + dx * L, py + dy * L), (px + dy * W, py - dx * W)]
        c = colors[R.integers(len(colors))]
        d.polygon(pts, fill=c + (255,))
        d.line([pts[0], pts[2]], fill=tuple(int(v * 0.6) for v in c) + (255,), width=2)
    im.resize((256, 256), Image.LANCZOS).save(out + "/" + name + ".png")
scatter("litter", [(104, 70, 34), (132, 94, 40), (76, 54, 30), (96, 86, 38), (60, 40, 26)], 260, 15, 235)
