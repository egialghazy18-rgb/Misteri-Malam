# Tekstur permukaan 512px yang menyambung mulus. Jalankan: python3 tools/make_surfaces.py
import os
import numpy as np
from PIL import Image

N = 512
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "tex")
y, x = np.mgrid[0:N, 0:N].astype(float)
R = np.random.default_rng(31)

def noise(cx, cy=None, seed=0, px=None, py=None):
    cy = cy or cx
    grid = np.random.default_rng(seed).random((cy, cx))
    u = (x if px is None else px) / N * cx
    v = (y if py is None else py) / N * cy
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    fu, fv = u - i, v - j
    fu, fv = fu * fu * (3 - 2 * fu), fv * fv * (3 - 2 * fv)
    a = grid[j % cy, i % cx] * (1 - fu) + grid[j % cy, (i + 1) % cx] * fu
    b = grid[(j + 1) % cy, i % cx] * (1 - fu) + grid[(j + 1) % cy, (i + 1) % cx] * fu
    return a * (1 - fv) + b * fv

def fbm(cx, cy=None, seed=0, octaves=5, **kw):
    cy = cy or cx
    total, amp, norm = 0, 1.0, 0
    for o in range(octaves):
        total = total + noise(min(cx << o, N), min(cy << o, N), seed + o * 11, **kw) * amp
        norm += amp
        amp *= 0.55
    return total / norm

def blend(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + np.array(b, float) * t

def fill(color):
    return np.ones((N, N, 3)) * np.array(color, float)

def voronoi(count, seed, wobble=14):
    r = np.random.default_rng(seed)
    px = x + (fbm(8, seed=seed + 1) - 0.5) * wobble * 2
    py = y + (fbm(8, seed=seed + 2) - 0.5) * wobble * 2
    first = np.full((N, N), 1e9); second = np.full((N, N), 1e9); owner = np.zeros((N, N), int)
    for k, (cx, cy) in enumerate(r.uniform(0, N, (count, 2))):
        dx = (px - cx + N / 2) % N - N / 2
        dy = (py - cy + N / 2) % N - N / 2
        d = np.hypot(dx, dy)
        closer = d < first
        second = np.where(closer, first, np.minimum(second, d))
        owner = np.where(closer, k, owner)
        first = np.minimum(first, d)
    return first, second - first, owner

def save(name, img):
    img = img + (R.random((N, N, 1)) - 0.5) * 9
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(f"{OUT}/{name}.png", optimize=True)

def wood():
    plank = (x // 64).astype(int)
    tone = R.uniform(0.7, 1.2, 8)[plank]
    shift = R.uniform(0, N, 8)[plank]
    warp = (fbm(6, 3, 2) - 0.5) * 38
    grain = fbm(48, 3, 5, 4, px=x + warp, py=y + shift)
    lines = np.abs(np.sin((grain * 13 + x / 64) * np.pi)) ** 6
    img = fill((112, 76, 47)) * (tone * (0.72 + 0.55 * fbm(20, 4, 8, py=y + shift)))[..., None]
    img = blend(img, (44, 28, 18), lines * 0.75)
    for k in range(9):
        cx, cy = R.uniform(0, N, 2)
        d = np.hypot((x - cx + 256) % N - 256, ((y - cy + 256) % N - 256) * 0.45)
        img = blend(img, (34, 20, 12), (11 - d) / 5)
        img = blend(img, (60, 38, 22), (1 - np.abs(d - 15) / 3) * 0.7)
    gap = np.minimum(x % 64, 64 - x % 64)
    img = blend(img, (10, 7, 5), (3.2 - gap) / 2)
    img *= (1 + 0.16 * np.clip(1 - np.abs(x % 64 - 6) / 3, 0, 1))[..., None]
    img = blend(img, (96, 92, 82), (fbm(5, seed=14) - 0.58) * 2.2)
    for k in range(8):
        for ny in R.uniform(0, N, 2):
            img = blend(img, (30, 24, 20), 4 - np.hypot(x - (k * 64 + 32), y - ny))
    save("wood", img)

def stone():
    d, edge, owner = voronoi(34, 3, 18)
    tone = R.uniform(0.65, 1.2, 34)[owner]
    img = fill((118, 116, 108)) * (tone * (0.55 + 0.9 * fbm(10, seed=4)))[..., None]
    img *= (0.82 + 0.34 * fbm(90, seed=5, octaves=2))[..., None]
    crack = np.clip(1 - np.abs(fbm(7, seed=21) - 0.5) * 90, 0, 1)
    img = blend(img, (28, 28, 26), crack * 0.8)
    img *= (0.72 + 0.28 * np.clip(edge / 22, 0, 1))[..., None]
    img = blend(img, (34, 32, 28), (7 - edge) / 4)
    img = blend(img, (58, 76, 40), (fbm(9, seed=9) - 0.56) * 5 * (0.5 + noise(128, seed=2)))
    save("stone", img)

def dirt():
    img = blend(fill((78, 56, 38)), (126, 98, 68), (fbm(6, seed=1) - 0.4) * 3)
    img *= (0.68 + 0.62 * fbm(48, seed=2, octaves=3))[..., None]
    for count, seed, size, color in ((420, 6, 5, (130, 118, 100)), (150, 7, 9, (100, 90, 78))):
        d, edge, owner = voronoi(count, seed, 5)
        pick = np.random.default_rng(seed).random(count)[owner]
        radius = size * (0.4 + pick)
        on = (pick > 0.66) & (d < radius)
        light = np.clip(1.15 - d / np.maximum(radius, 1) * 0.6, 0, 1.2)
        shadow = (pick > 0.66) & (d >= radius) & (d < radius + 3)
        img[shadow] *= 0.55
        img[on] = (np.array(color) * (light * (0.7 + pick * 0.5))[..., None])[on]
    img = blend(img, (38, 30, 22), (fbm(5, seed=12) - 0.6) * 3.5)
    save("dirt", img)

def roof():
    rows, cols, h, w = 8, 8, N // 8, N // 8
    row = (y // h).astype(int)
    xs = (x + (row % 2) * (w // 2)) % N
    col = (xs // w).astype(int)
    u, v = (xs % w) / w, (y % h) / h
    tone = R.uniform(0.6, 1.2, (rows, cols))[row, col]
    curve = 0.55 + 0.55 * np.sin(u * np.pi) ** 0.6
    img = fill((132, 66, 42)) * (tone * curve * (0.6 + 0.55 * v) * (0.6 + 0.75 * fbm(16, seed=4)))[..., None]
    lip = 0.86 - 0.14 * np.sin(u * np.pi)
    img = blend(img, (24, 12, 9), (v - lip) * 14)
    img = blend(img, (24, 12, 9), (0.06 - np.minimum(u, 1 - u)) * 18)
    img = blend(img, (62, 72, 40), (fbm(7, seed=8) - 0.57) * 4.5)
    save("roof", img)

def bark():
    warp = (fbm(8, 4, 2) - 0.5) * 60
    ridge = 1 - np.abs(fbm(20, 4, 3, 4, px=x + warp) - 0.5) * 2
    img = blend(fill((104, 82, 60)), (30, 22, 16), (ridge - 0.72) * 4.2)
    img *= (0.55 + 0.9 * fbm(40, 14, 6))[..., None]
    img = blend(img, (96, 106, 78), (fbm(8, seed=15) - 0.6) * 3.5)
    save("bark", img)

def plaster():
    img = fill((186, 186, 170)) * (0.76 + 0.4 * fbm(5, seed=3))[..., None]
    img *= (0.9 + 0.2 * fbm(96, seed=4, octaves=2))[..., None]
    img *= (1 - 0.34 * np.clip((fbm(24, 2, 7) - 0.52) * 3.5, 0, 1))[..., None]
    peel = fbm(6, seed=5, octaves=6) - 0.6
    brick_row = (y // 32).astype(int)
    bx = (x + (brick_row % 2) * 32) % 64
    brick = fill((128, 78, 56)) * (0.65 + 0.7 * fbm(30, seed=11))[..., None]
    brick = blend(brick, (122, 112, 98), np.maximum(4 - bx, 4 - y % 32) / 2)
    mask = np.clip(peel * 60, 0, 1)[..., None]
    img = img * (1 - mask) + brick * mask
    img = blend(img, (52, 46, 38), (1 - np.abs(peel * 60 + 0.4) / 1.2) * 0.8)
    crack = np.clip(1 - np.abs(fbm(5, seed=17) - 0.47) * 130, 0, 1) * (noise(6, seed=18) > 0.45)
    img = blend(img, (50, 46, 40), crack)
    save("plaster", img)

def cloth():
    weave = (np.sin(x * np.pi / 3) * np.sin(y * np.pi / 3))
    img = fill((212, 206, 190)) * (0.9 + 0.1 * weave)[..., None]
    img *= (0.78 + 0.38 * fbm(7, seed=2))[..., None]
    img *= (0.88 + 0.22 * fbm(128, 12, 4, 2))[..., None]
    img = blend(img, (138, 118, 84), (fbm(5, seed=9) - 0.55) * 2.6)
    save("cloth", img)

def tile():
    tx, ty = (x // 128).astype(int), (y // 128).astype(int)
    tone = R.uniform(0.8, 1.15, (4, 4))[ty, tx] * np.where((tx + ty) % 2 == 0, 1.0, 0.8)
    img = fill((168, 176, 166)) * (tone * (0.78 + 0.34 * fbm(9, seed=1)))[..., None]
    img *= (0.94 + 0.12 * noise(192, seed=3))[..., None]
    gap = np.minimum(np.minimum(x % 128, 128 - x % 128), np.minimum(y % 128, 128 - y % 128))
    img *= (0.8 + 0.2 * np.clip(gap / 12, 0, 1))[..., None]
    img = blend(img, (52, 48, 40), (3.5 - gap) / 2)
    img = blend(img, (96, 82, 56), (fbm(6, seed=5) - 0.56) * 3)
    crack = np.clip(1 - np.abs(fbm(5, seed=27) - 0.5) * 120, 0, 1) * (noise(4, seed=8) > 0.5)
    img = blend(img, (48, 46, 40), crack)
    save("tile", img)

def grass():
    img = blend(fill((30, 44, 20)), (70, 78, 38), (fbm(6, seed=1) - 0.4) * 3)
    img *= (0.65 + 0.7 * fbm(64, seed=2, octaves=3))[..., None]
    for k in range(9000):
        px, py = R.uniform(0, N, 2)
        dx, length = R.uniform(-0.5, 0.5), int(R.uniform(7, 19))
        base = np.array([(84, 112, 46), (112, 124, 58), (60, 88, 34), (132, 112, 66)][R.integers(4)], float)
        t = np.arange(length)
        xx = ((px + dx * t).astype(int)) % N
        yy = ((py - t).astype(int)) % N
        img[yy, xx] = base * (0.55 + 0.7 * t / length)[:, None]
        img[yy, (xx + 1) % N] *= 0.6
    img = blend(img, (82, 62, 40), (fbm(5, seed=12) - 0.62) * 4)
    save("grass", img)

if __name__ == "__main__":
    for make in (wood, stone, dirt, roof, bark, plaster, cloth, tile, grass):
        make()
        print(make.__name__)
