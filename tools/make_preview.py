# Gambar kartu pilihan map Rumah Sakit.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
like = Image.open(root + "/assets/maps/hutan.png")
W, H = 800, 460
R = np.random.default_rng(3)
im = Image.new("RGB", (W, H), (8, 14, 14)); d = ImageDraw.Draw(im)
cx, cy = 400, 205
def pt(x, y, z): return (cx + x * 330 / z, cy + y * 330 / z)
for i in range(12, 0, -1):
    z0, z1 = 1.0 + i * 0.75, 1.0 + (i - 1) * 0.75
    k = max(0.12, 1.1 - i * 0.085)
    def c(r, g, b): return (int(r * k), int(g * k), int(b * k))
    d.polygon([pt(-2, 1.4, z1), pt(2, 1.4, z1), pt(2, 1.4, z0), pt(-2, 1.4, z0)], fill=c(96, 108, 100) if i % 2 else c(70, 80, 76))
    d.polygon([pt(-2, -1.4, z1), pt(2, -1.4, z1), pt(2, -1.4, z0), pt(-2, -1.4, z0)], fill=c(44, 52, 50))
    for s in (-2, 2):
        d.polygon([pt(s, -1.4, z1), pt(s, -1.4, z0), pt(s, 1.4, z0), pt(s, 1.4, z1)], fill=c(128, 142, 126))
        d.polygon([pt(s, 0.5, z1), pt(s, 0.5, z0), pt(s, 1.4, z0), pt(s, 1.4, z1)], fill=c(50, 92, 80))
        if i % 3 == 1:
            d.polygon([pt(s, -0.6, z1 + 0.1), pt(s, -0.6, z0 - 0.1), pt(s, 1.4, z0 - 0.1), pt(s, 1.4, z1 + 0.1)], fill=c(34, 20, 14))
    if i % 4 == 2:
        d.polygon([pt(-0.4, -1.38, z1), pt(0.4, -1.38, z1), pt(0.4, -1.38, z0), pt(-0.4, -1.38, z0)], fill=(190, 245, 220))
import sys
sys.path.insert(0, root + "/tools")
import make_ghosts as G
ghost = G.render(G.kunti(), (0.3, 1.35, -3.0), (0, 1.05, 0), (240, 320), 42, bg=False, pose_head=0.16)
im.paste(ghost, (280, 70), ghost)
d = ImageDraw.Draw(im)
for _ in range(14):
    x, y = R.uniform(150, 650), R.uniform(335, 440)
    k = (y - 205) / 200
    a_ = np.linspace(0, 6.28, 14)
    d.polygon([(x + np.cos(t) * 30 * k * R.uniform(0.4, 1.3), y + np.sin(t) * 8 * k * R.uniform(0.4, 1.3)) for t in a_], fill=(52, 5, 7))
a = np.array(im.filter(ImageFilter.GaussianBlur(0.7))).astype(float)
yy, xx = np.mgrid[0:H, 0:W]
a *= np.clip(1.25 - np.hypot((xx - 400) / 520, (yy - 230) / 330), 0.15, 1)[..., None]
a += R.normal(0, 6, a.shape)
Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).resize(like.size, Image.LANCZOS).save(root + "/assets/maps/rumahsakit.png")
