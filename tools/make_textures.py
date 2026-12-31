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

def noise(k, seed):
    r = np.random.default_rng(seed)
    return np.array(Image.fromarray((r.random((k, k)) * 255).astype(np.uint8)).resize((256, 256), Image.BICUBIC)) / 255.0
# keramik tua
tile = np.ones((256, 256, 1)) * np.array([168, 176, 168]) * (0.72 + 0.4 * noise(12, 1) + 0.1 * noise(64, 2))[..., None]
tile *= np.where(((x // 64 + y // 64) % 2 == 0), 1.0, 0.82)[..., None]
tile[(x % 64 < 2) | (y % 64 < 2)] *= 0.45
Image.fromarray(np.clip(tile, 0, 255).astype(np.uint8)).save(out + "/tile.png")
# tembok kusam mengelupas
wall = np.ones((256, 256, 3)) * np.array([186, 190, 172]) * (0.8 + 0.25 * noise(8, 3) + 0.08 * noise(90, 4))[..., None]
peel = (noise(10, 5) * 0.7 + noise(40, 6) * 0.3) > 0.66
wall[peel] *= np.array([0.66, 0.56, 0.45])
wall *= (1.0 - 0.3 * np.clip(noise(16, 7) - 0.55, 0, 1) * 2.2)[..., None]
Image.fromarray(np.clip(wall, 0, 255).astype(np.uint8)).save(out + "/plaster.png")
# bercak darah
d = np.hypot(x - 128, y - 128) / 128
blob = (noise(14, 8) * 0.55 + noise(40, 9) * 0.45) - d * 0.75
alpha = np.where(blob > 0.12, 255, 0).astype(np.uint8)
col = np.ones((256, 256, 3)) * np.array([78, 6, 8]) * (0.6 + 0.8 * noise(20, 10))[..., None]
Image.fromarray(np.dstack([np.clip(col, 0, 255).astype(np.uint8), alpha]), "RGBA").save(out + "/blood.png")

def banana():
    r = np.random.default_rng(21)
    im = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    d.polygon([(482, 1023), (542, 1023), (526, 470), (498, 470)], fill=(62, 70, 34, 255))
    for i, (dx, dy) in enumerate([(-470, -40), (-380, -300), (-190, -430), (40, -450), (250, -400), (420, -250), (470, 40), (-330, 130), (320, 170)]):
        base = np.array([512, 520.0]); tip = base + [dx, dy]
        mid = base + np.array([dx * 0.45, dy * 0.75 - 150])
        t = np.linspace(0, 1, 40)[:, None]
        spine = (1 - t) ** 2 * base + 2 * (1 - t) * t * mid + t ** 2 * tip
        tang = np.gradient(spine, axis=0); tang /= np.linalg.norm(tang, axis=1, keepdims=True)
        side = np.c_[-tang[:, 1], tang[:, 0]]
        width = (np.sin(np.clip(t[:, 0] * 0.92 + 0.04, 0, 1) * np.pi) ** 0.7 * r.uniform(62, 92))
        g = int(r.uniform(66, 104))
        for s, shade in ((1, 1.0), (-1, 0.72)):
            edge = spine + side * (s * width * (1 - 0.45 * (r.random(40) > 0.86)))[:, None]
            d.polygon([tuple(p) for p in spine] + [tuple(p) for p in edge[::-1]], fill=(int(g * 0.42 * shade), int(g * shade), int(g * 0.34 * shade), 255))
        for k in range(3, 36, 4):
            for s in (1, -1):
                d.line([tuple(spine[k]), tuple(spine[k + 3] + side[k] * s * width[k] * 0.9)], fill=(30, int(g * 0.6), 24, 255), width=3)
        d.line([tuple(p) for p in spine], fill=(128, 138, 60, 255), width=8)
    im.resize((256, 256), Image.LANCZOS).save(out + "/banana.png")
banana()
