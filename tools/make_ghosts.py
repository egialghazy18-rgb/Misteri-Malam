# Pembuat model hantu (desain sendiri). Jalankan: python3 tools/make_ghosts.py
# Menghasilkan assets/models/*.ghost; --preview DIR untuk render gambar.
import struct, sys, os
import numpy as np
from skimage.measure import marching_cubes

R = np.random.default_rng(13)
def V(*a): return np.array(a, float)

# ---------- SDF ----------
def cone(p, a, b, r0, r1):
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (r0 + (r1 - r0) * t)
def ell(p, c, r):
    q = (p - c) / r
    k = np.linalg.norm(q, axis=-1)
    return (k - 1) * min(r)
def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)
def smax(a, b, k): return -smin(-a, -b, k)

def noise(p, scale, seed=0):
    q = p * scale + seed * 17.13
    i = np.floor(q); f = q - i; f = f * f * (3 - 2 * f)
    def h(o):
        n = i + o
        return np.modf(np.abs(np.sin(n @ V(127.1, 311.7, 74.7)) * 43758.5453))[0]
    out = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                w = (f[..., 0] if x else 1 - f[..., 0]) * (f[..., 1] if y else 1 - f[..., 1]) * (f[..., 2] if z else 1 - f[..., 2])
                out = out + w * h(V(x, y, z))
    return out

def mix(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + np.asarray(b) * t

def sculpt(field, lo, hi, step, paint):
    step *= 1.6
    lo, hi = V(*lo), V(*hi)
    axes = [np.arange(lo[i], hi[i] + step, step) for i in range(3)]
    grid = np.stack(np.meshgrid(*axes, indexing="ij"), -1)
    d = field(grid)
    v, f, _, _ = marching_cubes(d, 0.0, spacing=(step,) * 3)
    v = v + lo
    e = 0.004
    n = np.stack([field(v + o) - field(v - o) for o in np.eye(3) * e], -1)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-9
    # Urutan segitiga searah jarum jam (depan menurut Godot).
    face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    wrong = np.einsum("ij,ij->i", face, n[f].mean(1)) > 0
    f[wrong] = f[wrong][:, [0, 2, 1]]
    c, glow = paint(v)
    return [v, n, np.c_[c, glow], f]

def merge(*meshes):
    out = [[], [], [], []]; base = 0
    for v, n, c, f in meshes:
        out[0].append(v); out[1].append(n); out[2].append(c); out[3].append(f + base); base += len(v)
    return [np.concatenate(x) for x in out]

# ---------- pita: rambut, kain sobek, tali ----------
def ribbon(points, widths, color, side=None):
    pts = np.array(points, float); n = len(pts)
    v = []; nn = []
    for i in range(n):
        t = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        out = pts[i] * V(1, 0, 1)
        if np.linalg.norm(out) < 1e-4: out = V(0, 0, -1)
        out /= np.linalg.norm(out)
        s = np.cross(t, out) if side is None else V(*side)
        s /= np.linalg.norm(s) + 1e-9
        v += [pts[i] - s * widths[i] / 2, pts[i] + s * widths[i] / 2]
        nn += [out, out]
    f = []
    for i in range(n - 1):
        a = i * 2
        f += [[a, a + 1, a + 3], [a, a + 3, a + 2]]
    c = np.tile(np.r_[color, 0.0], (len(v), 1))
    return [np.array(v), np.array(nn), c, np.array(f)]

def bez(p, t):
    p = [V(*x) for x in p]
    while len(p) > 1:
        p = [a * (1 - t) + b * t for a, b in zip(p, p[1:])]
    return p[0]

def hair(count, length, face_open, lift=0.0, strays=True):
    out = []
    for i in range(count):
        a = R.uniform(0, 2 * np.pi)
        x, z = np.cos(a), np.sin(a)
        front = z < -0.45
        if front and abs(x) < face_open + 0.12 and R.random() < 0.97:
            continue
        r = R.uniform(0.92, 1.04)
        L = length * R.uniform(0.6, 1.15) * (0.75 if front else 1.0)
        root = (x * 0.04, 0.165, z * 0.04 + 0.01)
        ctrl = (x * 0.2 * r, 0.16, z * 0.22 * r)
        drop = (x * 0.17 * r, -0.12 + lift, z * 0.19 * r)
        end = (x * R.uniform(0.1, 0.27), -L, z * R.uniform(0.1, 0.27) + 0.03)
        pts = [bez([root, ctrl, drop, end], t) for t in np.linspace(0, 1, 9)]
        pts = [p + R.normal(0, 0.006, 3) * (k / 8) for k, p in enumerate(pts)]
        w = R.uniform(0.028, 0.055)
        shade = R.uniform(0.008, 0.05)
        out.append(ribbon(pts, [w * (1 - 0.55 * k / 8) for k in range(9)], V(shade, shade, shade * 1.15)))
    if strays:
        for x0 in (-0.092, 0.008, 0.093):
            for j in range(2):
                x = x0 + R.uniform(-0.012, 0.012)
                pts = [bez([(x * 0.3, 0.17, -0.03), (x, 0.17, -0.19), (x * 1.35, 0.02, -0.18),
                            (x * 1.5 + R.uniform(-0.05, 0.05), -R.uniform(0.2, length * 0.8), -0.14)], t) for t in np.linspace(0, 1, 10)]
                out.append(ribbon(pts, [0.009 * (1 - 0.6 * k / 9) for k in range(10)], V(0.012, 0.012, 0.015)))
    return merge(*out)

# ---------- kepala ----------
SKIN = V(0.60, 0.63, 0.60)
GAPE = 1.0
def head_part(skin=SKIN, gape=1.0):
    gape *= GAPE
    eyes = [V(-0.052, 0.022, -0.105), V(0.052, 0.022, -0.105)]
    mouth = V(0, -0.098 - 0.02 * gape, -0.112)
    def field(p):
        d = ell(p, V(0, 0.035, 0.012), V(0.118, 0.14, 0.13))
        d = smin(d, ell(p, V(0, -0.055, -0.03), V(0.083, 0.1, 0.092)), 0.04)
        d = smin(d, cone(p, V(0, -0.07, -0.02), V(0, -0.19 - 0.035 * gape, -0.075), 0.062, 0.03), 0.035)
        for s in (-1, 1):
            d = smin(d, ell(p, V(s * 0.07, -0.022, -0.085), V(0.036, 0.022, 0.032)), 0.022)
            d = smax(d, -ell(p, V(s * 0.063, -0.075, -0.102), V(0.033, 0.042, 0.042)), 0.025)
        d = smin(d, ell(p, V(0, 0.062, -0.1), V(0.092, 0.022, 0.034)), 0.022)
        for e in eyes:
            d = smax(d, -ell(p, e, V(0.037, 0.031, 0.052)), 0.012)
        d = smin(d, cone(p, V(0, 0.028, -0.115), V(0, -0.033, -0.138), 0.009, 0.016), 0.014)
        for s in (-1, 1):
            d = smax(d, -ell(p, V(s * 0.01, -0.042, -0.14), V(0.006, 0.008, 0.016)), 0.004)
        d = smax(d, -ell(p, mouth, V(0.042, 0.03 + 0.032 * gape, 0.075)), 0.01)
        return d - (noise(p, 55, 2) - 0.5) * 0.006
    def paint(v):
        c = np.tile(skin, (len(v), 1))
        c = mix(c, skin * 0.55, (noise(v, 22, 1) - 0.45) * 2.6)
        c = mix(c, V(0.3, 0.2, 0.3), (noise(v, 40, 4) - 0.62) * 3)
        vein = 1 - np.abs(noise(v, 26, 7) - 0.5) * 16
        c = mix(c, V(0.16, 0.19, 0.27), vein * (noise(v, 9, 3) - 0.35) * 2.5)
        for e in eyes:
            k = np.linalg.norm((v - e) / V(0.056, 0.05, 0.075), axis=1)
            c = mix(c, V(0.09, 0.02, 0.045), (1.5 - k) * 1.7)
            c = mix(c, V(0.004, 0, 0), (0.92 - k) * 4)
        km = np.linalg.norm((v - mouth) / V(0.058, 0.05 + 0.036 * gape, 0.1), axis=1)
        c = mix(c, V(0.19, 0.04, 0.045), (1.12 - km) * 3.2)
        c = mix(c, V(0.022, 0, 0), (0.9 - km) * 3)
        # darah mengalir dari mata dan mulut
        for x, top, bot, w in [(-0.056, -0.005, -0.085, 0.007), (0.047, -0.005, -0.12, 0.006), (0.064, -0.01, -0.06, 0.004),
                               (-0.016, mouth[1] - 0.04, -0.23, 0.012), (0.022, mouth[1] - 0.045, -0.2, 0.007)]:
            wob = (noise(v * V(0, 1, 0), 30, 5) - 0.5) * 0.018
            line = (1 - np.abs(v[:, 0] - x - wob) / w) * (v[:, 1] < top) * (v[:, 1] > bot) * (v[:, 2] < -0.04)
            c = mix(c, V(0.2, 0.006, 0.01), line * 1.6)
        return c, np.zeros(len(v))
    skull = sculpt(field, (-0.15, -0.29, -0.18), (0.15, 0.2, 0.17), 0.0085, paint)
    bits = [skull]
    # pupil kecil menyala di dalam rongga mata
    for i, e in enumerate(eyes):
        c0 = e + V(0, -0.003, 0.018)
        r = 0.0075 if i == 0 else 0.0055
        bits.append(sculpt(lambda p: ell(p, c0, V(r, r, r)), c0 - 0.014, c0 + 0.014, 0.0035,
                           lambda v: (np.tile(V(0.95, 0.93, 0.8), (len(v), 1)), np.ones(len(v)))))
    # gigi tidak rata
    for row, sign in ((mouth[1] + 0.025 + 0.028 * gape, -1), (mouth[1] - 0.025 - 0.027 * gape, 1)):
        for x in np.linspace(-0.028, 0.028, 7):
            h = R.uniform(0.011, 0.025)
            a = V(x, row - sign * 0.004, -0.108 + abs(x) * 0.45)
            b = a + V(R.uniform(-0.004, 0.004), sign * h, R.uniform(-0.006, 0.002))
            bits.append(sculpt(lambda p: cone(p, a, b, 0.0052, 0.0006), np.minimum(a, b) - 0.01, np.maximum(a, b) + 0.01, 0.0028,
                               lambda v: (mix(np.tile(V(0.62, 0.55, 0.36), (len(v), 1)), V(0.2, 0.05, 0.02), (noise(v, 90, 6) - 0.5) * 3), np.zeros(len(v)))))
    return merge(*bits)

# ---------- anggota badan kurus ----------
def skin_paint(base, hands_from=None):
    def paint(v):
        c = np.tile(base, (len(v), 1))
        c = mix(c, base * 0.5, (noise(v, 20, 1) - 0.45) * 2.6)
        vein = 1 - np.abs(noise(v, 24, 8) - 0.5) * 15
        c = mix(c, V(0.16, 0.18, 0.26), vein * 0.8)
        if hands_from is not None:
            c = mix(c, V(0.1, 0.03, 0.03), (hands_from - v[:, 1]) * 9 + (noise(v, 35, 9) - 0.5))
        return c, np.zeros(len(v))
    return paint

def limb(points, radii, base, step=0.011, extra=None, hands_from=None, knob=1.18):
    pts = [V(*p) for p in points]
    def field(p):
        d = cone(p, pts[0], pts[1], radii[0], radii[1])
        for i in range(1, len(pts) - 1):
            d = smin(d, cone(p, pts[i], pts[i + 1], radii[i], radii[i + 1]), 0.02)
        for i, q in enumerate(pts[:-1]):
            d = smin(d, ell(p, q, V(1, 1, 1) * radii[i] * knob), 0.012)
        return d
    lo = np.min(pts, 0) - max(radii) * 1.6
    hi = np.max(pts, 0) + max(radii) * 1.6
    return sculpt(field, lo, hi, step, skin_paint(base, hands_from))

def hand(at, direction, spread_axis, base, length=0.2):
    at = V(*at); d = V(*direction); d /= np.linalg.norm(d); s = V(*spread_axis)
    fingers = []
    for i, k in enumerate((-1.5, -0.5, 0.5, 1.5)):
        a = at + s * k * 0.021
        L = length * (0.85 if i in (0, 3) else 1.0)
        m = a + d * L * 0.55 + s * k * 0.022 + V(0, 0, -0.028)
        t = m + d * L * 0.45 + s * k * 0.008 + V(0, 0, 0.022)
        fingers.append((a, m, t))
    fingers.append((at - s * 0.03, at - s * 0.085 + d * 0.04, at - s * 0.095 + d * 0.11))
    def field(p):
        dist = ell(p, at - d * 0.012, V(0.04, 0.05, 0.022))
        for a, m, t in fingers:
            f = smin(cone(p, a, m, 0.014, 0.0095), cone(p, m, t, 0.0095, 0.0022), 0.006)
            dist = smin(dist, smin(f, ell(p, m, V(1, 1, 1) * 0.0125), 0.005), 0.012)
        return dist
    pts = np.array([q for f in fingers for q in f] + [at - d * 0.06])
    def paint(v):
        c, g = skin_paint(base)(v)
        far = ((v - at) @ d) / length
        c = mix(c, V(0.16, 0.05, 0.04), (far - 0.35) * 1.6)
        c = mix(c, V(0.02, 0.012, 0.01), (far - 0.82) * 7)
        return c, g
    return sculpt(field, pts.min(0) - 0.035, pts.max(0) + 0.035, 0.0065, paint)

# ---------- gaun compang-camping ----------
def gown(rows, color, stain=V(0.23, 0.02, 0.02), seg=72, ragged=0.16, depth=0.72, blood=True):
    ys = np.array([r[1] for r in rows]); rs = np.array([r[0] for r in rows])
    yy = np.concatenate([np.linspace(ys[i], ys[i + 1], 6)[:-1] for i in range(len(ys) - 1)] + [ys[-1:]])
    rr = np.interp(yy, ys, rs)
    a = np.linspace(0, 2 * np.pi, seg, endpoint=False)
    tear = (noise(np.c_[np.cos(a) * 3, a * 0, np.sin(a) * 3], 2.6, 3) - 0.3) * ragged + R.uniform(-1, 1, seg) * ragged * 0.45
    v = []
    low = ys[0]
    for y, r in zip(yy, rr):
        t = np.clip((y - low) / (ys[-1] - low), 0, 1)
        fold = 1 + (np.sin(a * 9 + y * 4) * 0.13 + np.sin(a * 17 - y * 7) * 0.06) * (1 - t) ** 0.8
        yk = y + tear * np.clip(1 - t * 5, 0, 1)
        v.append(np.c_[np.cos(a) * r * fold, yk, np.sin(a) * r * fold * depth])
    v = np.array(v); m = len(yy)
    du = np.roll(v, -1, 1) - np.roll(v, 1, 1)
    dv = np.gradient(v, axis=0)
    n = np.cross(dv, du)
    n /= np.linalg.norm(n, axis=2, keepdims=True) + 1e-9
    n *= np.sign((n[..., 0] * v[..., 0] + n[..., 2] * v[..., 2]))[..., None] + 1e-9
    v = v.reshape(-1, 3); n = n.reshape(-1, 3)
    f = []
    for j in range(m - 1):
        for i in range(seg):
            p0, p1, p2, p3 = j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i
            hole = R.random() < max(0, 0.05 - j * 0.008)
            if not hole:
                f += [[p0, p2, p1], [p0, p3, p2]]
    c = np.tile(color, (len(v), 1))
    c = mix(c, color * 0.55, (noise(v, 7, 2) - 0.45) * 2.4)
    c = mix(c, V(0.14, 0.1, 0.06), (low + 0.6 - v[:, 1]) * 1.5 + (noise(v, 13, 4) - 0.6) * 2.5)
    if blood:
        drip = noise(v * V(1, 0.12, 1), 17, 9)
        c = mix(c, stain, (drip - 0.55) * 4 * np.clip((v[:, 1] - 0.45) * 1.6, 0, 1) * (v[:, 2] < 0.02))
        c = mix(c, stain * 0.8, (0.2 - np.linalg.norm((v - V(0.03, ys[-1] - 0.14, -0.14)) * V(1.3, 0.8, 1), axis=1)) * 12 * noise(v, 20, 1) * 1.6)
    return [v, n, np.c_[c, np.zeros(len(v))], np.array(f)]

# ---------- tiga hantu ----------
def kunti():
    P = []
    def add(name, parent, pivot, mesh): P.append((name, parent, pivot, mesh))
    cloth = V(0.66, 0.66, 0.62)
    body = [gown([(0.4, 0.2), (0.3, 0.55), (0.2, 0.9), (0.135, 1.14), (0.19, 1.34), (0.215, 1.47), (0.13, 1.55), (0.055, 1.6)], cloth),
            limb([(0, 1.5, 0.02), (0, 1.66, -0.02), (0, 1.76, -0.09)], [0.052, 0.038, 0.045], SKIN * 0.9, 0.008)]
    for s in (-1, 1):
        body.append(limb([(0, 1.53, 0.02), (s * 0.23, 1.5, 0.02)], [0.05, 0.045], cloth * 0.9, 0.012))
    add("body", "", (0, 0, 0), merge(*body))
    add("head", "body", (0, 1.83, -0.11), merge(head_part(), hair(240, 1.0, 0.55)))
    for s, k in ((-1, "l"), (1, "r")):
        sh = (s * 0.23, 1.49, 0.02); el = (s * 0.1, -0.44, 0.03)
        sleeve = gown([(0.095, -0.36), (0.062, -0.2), (0.052, 0.02)], cloth, seg=24, ragged=0.12, depth=1.0, blood=False)
        sleeve[0][:, 0] += s * 0.1 * np.clip(-sleeve[0][:, 1] / 0.44, 0, 1)
        add("arm_" + k, "body", sh, merge(limb([(0, 0, 0), el], [0.042, 0.027], SKIN, 0.009), sleeve))
        wr = (s * 0.025, -0.45, -0.05)
        add("elbow_" + k, "arm_" + k, el, merge(limb([(0, 0, 0), wr], [0.03, 0.019], SKIN, 0.008, hands_from=-0.3),
            hand((s * 0.028, -0.5, -0.056), (0, -1, -0.06), (1, 0, 0), SKIN, 0.23)))
        add("hip_" + k, "body", (s * 0.09, 0.95, 0), limb([(0, 0, 0), (0, -0.46, -0.02)], [0.062, 0.035], SKIN * 0.8, 0.012))
        add("knee_" + k, "hip_" + k, (0, -0.46, -0.02), merge(limb([(0, 0, 0), (0, -0.44, 0.02)], [0.036, 0.022], SKIN * 0.8, 0.01, hands_from=-0.25),
            limb([(0, -0.44, 0.02), (s * 0.015, -0.485, -0.13)], [0.028, 0.012], SKIN * 0.55, 0.008)))
    return P

def crawler():
    P = []
    def add(name, parent, pivot, mesh): P.append((name, parent, pivot, mesh))
    skin = V(0.56, 0.55, 0.52)
    spine = [(0, 0.5, 0.45), (0, 0.66, 0.2), (0, 0.66, -0.08), (0, 0.58, -0.32)]
    torso = limb(spine, [0.09, 0.075, 0.14, 0.085], skin, 0.012)
    ribs = []
    for i in range(6):
        z = -0.28 + i * 0.07
        for s in (-1, 1):
            ribs.append(limb([(0, 0.71 - abs(i - 2) * 0.008, z), (s * 0.13, 0.66, z - 0.01), (s * 0.115, 0.54, z - 0.03)], [0.018, 0.016, 0.011], skin * 0.85, 0.008))
    knobs = [limb([(0, 0.74 - abs(i - 5) * 0.012, -0.3 + i * 0.075), (0, 0.775 - abs(i - 5) * 0.012, -0.29 + i * 0.075)], [0.024, 0.008], skin * 0.7, 0.007) for i in range(10)]
    rags = []
    for i in range(46):
        z = R.uniform(-0.2, 0.45); x = R.uniform(-0.15, 0.15)
        y = 0.7 - abs(x) * 0.6 - (z > 0.25) * 0.08
        end = (x * 1.8, y - R.uniform(0.2, 0.5), z + R.uniform(0.02, 0.2))
        pts = [bez([(x, y, z), (x * 1.9, y - 0.02, z + 0.03), end], t) for t in np.linspace(0, 1, 6)]
        sh = R.uniform(0.1, 0.24)
        rags.append(ribbon(pts, [R.uniform(0.03, 0.08) * (1 - 0.7 * k / 5) for k in range(6)], V(sh, sh * 0.95, sh * 0.85), side=(1, 0, R.uniform(-0.4, 0.4))))
    neck = limb([(0, 0.6, -0.3), (0, 0.53, -0.44), (0, 0.55, -0.54)], [0.06, 0.038, 0.045], skin, 0.008)
    add("body", "", (0, 0, 0), merge(torso, neck, *ribs, *knobs, *rags))
    head = merge(head_part(skin, 1.25), hair(200, 0.72, 0.62))
    add("head", "body", (0, 0.58, -0.6), head)
    for s, k in ((-1, "l"), (1, "r")):
        el = (s * 0.42, 0.2, 0.03)
        add("arm_" + k, "body", (s * 0.11, 0.62, -0.24), limb([(0, 0, 0), el], [0.052, 0.033], skin, 0.01))
        wr = (s * 0.08, -0.72, -0.3)
        add("elbow_" + k, "arm_" + k, el, merge(limb([(0, 0, 0), wr], [0.036, 0.02], skin, 0.009, hands_from=-0.5),
            hand((s * 0.085, -0.755, -0.335), (s * 0.1, -0.22, -1), (1, 0, 0), skin, 0.23)))
        kn = (s * 0.34, 0.24, 0.02)
        add("hip_" + k, "body", (s * 0.09, 0.52, 0.42), limb([(0, 0, 0), kn], [0.062, 0.036], skin, 0.011))
        add("knee_" + k, "hip_" + k, kn, merge(limb([(0, 0, 0), (s * 0.06, -0.72, 0.16)], [0.04, 0.022], skin * 0.85, 0.01, hands_from=-0.5),
            limb([(s * 0.06, -0.72, 0.16), (s * 0.09, -0.755, 0.01)], [0.03, 0.012], skin * 0.5, 0.008)))
    return P

def pocong():
    P = []
    def add(name, parent, pivot, mesh): P.append((name, parent, pivot, mesh))
    cloth = V(0.56, 0.52, 0.4)
    def paint(v):
        c = np.tile(cloth, (len(v), 1))
        c = mix(c, V(0.3, 0.23, 0.12), (noise(v, 4, 2) - 0.45) * 1.6)
        c = mix(c, V(0.16, 0.13, 0.08), (noise(v, 22, 5) - 0.62) * 2.4)
        c = mix(c, cloth * 0.55, np.maximum(0, np.sin(v[:, 1] * 46 + v[:, 0] * 30) - 0.55) * 1.2)
        c = mix(c, V(0.11, 0.075, 0.035), (0.75 - v[:, 1]) * 1.3 + (noise(v, 10, 3) - 0.5) * 2)
        c = mix(c, V(0.2, 0.015, 0.012), (0.17 - np.linalg.norm((v - V(0.05, 1.3, -0.17)) * V(1.2, 0.65, 0.8), axis=1) + (noise(v, 25, 8) - 0.5) * 0.13) * 14)
        return c, np.zeros(len(v))
    def wrinkle(p, d):
        ang = np.arctan2(p[..., 2], p[..., 0])
        return d + np.sin(p[..., 1] * 46 + ang * 3 + noise(p, 6, 1) * 6) * 0.006 + (noise(p, 24, 4) - 0.5) * 0.012
    spine = [(0, 0.09, 0), (0, 0.45, 0.0), (0, 0.92, 0.01), (0, 1.36, 0.0), (0, 1.56, -0.01)]
    rad = [0.075, 0.13, 0.17, 0.235, 0.08]
    def bf(p):
        q = p * V(1, 1, 1.3)
        d = cone(q, V(*spine[0]), V(*spine[1]), rad[0], rad[1])
        for i in range(1, 4):
            d = smin(d, cone(q, V(*spine[i]), V(*spine[i + 1]), rad[i], rad[i + 1]), 0.08)
        d = smin(d, ell(p, V(0, 0.1, -0.05), V(0.09, 0.075, 0.13)), 0.05)
        for y in (0.17, 0.72, 1.53):
            d = smax(d, -(np.abs(p[..., 1] - y) - 0.02 + 0.0 * d) - 0.0 if False else d, 0.001)
        return wrinkle(p, d / 1.0)
    body = sculpt(bf, (-0.3, -0.02, -0.24), (0.3, 1.66, 0.22), 0.0135, paint)
    ropes = []
    def loop(y, rx, rz, thick, tilt=0.0):
        a = np.linspace(0, 2 * np.pi, 26)
        pts = [(np.cos(t) * rx, y + np.cos(t) * tilt, np.sin(t) * rz) for t in a]
        for i in range(25):
            ropes.append(limb([pts[i], pts[i + 1]], [thick, thick], V(0.3, 0.24, 0.13), 0.007, knob=0.9))
    loop(0.17, 0.095, 0.078, 0.014); loop(0.72, 0.158, 0.125, 0.015, 0.02); loop(1.2, 0.215, 0.168, 0.012, -0.05); loop(1.535, 0.135, 0.105, 0.016)
    tail = [ribbon([(x, 0.19, -0.09), (x * 2, 0.08, -0.13), (x * 3.4, -0.02, -0.15)], [0.04, 0.03, 0.01], cloth * 0.55, side=(1, 0, 0)) for x in (-0.03, 0.04)]
    add("body", "", (0, 0, 0), merge(body, *ropes, *tail))
    face = head_part(V(0.3, 0.33, 0.24), 0.7)
    face[0] = face[0] * 0.98
    def hood_field(p):
        d = ell(p, V(0, 0.015, 0.028), V(0.158, 0.205, 0.158))
        d = smin(d, cone(p, V(0, -0.16, 0.02), V(0, -0.25, 0.01), 0.1, 0.085), 0.05)
        d = d + (noise(p, 26, 6) - 0.5) * 0.014 + np.sin(np.arctan2(p[..., 1], p[..., 0]) * 16) * 0.004
        d = smax(d, -ell(p, V(0, -0.028, -0.15), V(0.102, 0.158, 0.2)), 0.014)
        return d
    hood = sculpt(hood_field, (-0.2, -0.32, -0.17), (0.2, 0.25, 0.21), 0.01, paint)
    knot = [limb([(0, 0.2, 0.03), (0, 0.27, 0.035)], [0.05, 0.028], cloth * 0.8, 0.008)]
    for i in range(16):
        a = i / 16 * 2 * np.pi
        end = (np.cos(a) * R.uniform(0.09, 0.15), R.uniform(0.32, 0.43), 0.035 + np.sin(a) * R.uniform(0.07, 0.12))
        knot.append(ribbon([(0, 0.27, 0.035), (end[0] * 0.55, 0.34, end[2] * 0.6 + 0.01), end], [0.03, 0.075, 0.012], cloth * R.uniform(0.55, 0.95), side=(-np.sin(a), 0, np.cos(a))))
    wisps = [ribbon([(x, 0.13, -0.11), (x * 1.3, 0.0, -0.14), (x * 1.1 + R.uniform(-0.03, 0.03), -R.uniform(0.1, 0.22), -0.135)], [0.007, 0.005, 0.001], V(0.015, 0.012, 0.01), side=(1, 0, 0)) for x in (-0.06, -0.04, 0.035, 0.055, 0.07)]
    add("head", "body", (0, 1.76, -0.015), merge(face, hood, *knot, *wisps))
    return P

def save(path, parts):
    with open(path, "wb") as out:
        def s(t):
            b = t.encode(); out.write(struct.pack("<I", len(b)) + b)
        out.write(struct.pack("<I", len(parts)))
        for name, parent, pivot, (v, n, c, f) in parts:
            s(name); s(parent); out.write(struct.pack("<3f", *pivot))
            out.write(struct.pack("<II", len(v), f.size))
            for arr in (v, n, c): out.write(arr.astype("<f4").tobytes())
            out.write(f.astype("<i4").tobytes())

# ---------- render pratinjau / gambar jumpscare ----------
def world(parts):
    off = {}; meshes = []
    for name, parent, pivot, (v, n, c, f) in parts:
        off[name] = off.get(parent, V(0, 0, 0)) + V(*pivot)
        meshes.append([v + off[name], n, c, f])
    return merge(*meshes)

def render(parts, eye, target, size, fov, bg=True, pose_head=0.0):
    if pose_head:
        ca, sa = np.cos(pose_head), np.sin(pose_head)
        rot = np.array([[ca, -sa, 0], [sa, ca, 0], [0, 0, 1]])
        parts = [(a, b, p, [m[0] @ rot.T, m[1] @ rot.T, m[2], m[3]] if a == "head" else m) for a, b, p, m in parts]
    v, n, c, f = world(parts)
    W, H = size[0] * 2, size[1] * 2
    eye, target = V(*eye), V(*target)
    fw = target - eye; fw /= np.linalg.norm(fw)
    rt = np.cross(fw, V(0, 1, 0)); rt /= np.linalg.norm(rt)
    up = np.cross(rt, fw)
    q = v - eye
    z = q @ fw
    k = H / 2 / np.tan(np.radians(fov) / 2)
    sx = W / 2 + (q @ rt) / z * k; sy = H / 2 - (q @ up) / z * k
    zb = np.full((H, W), 1e9); img = np.zeros((H, W, 3)); alpha = np.zeros((H, W))
    # cahaya senter dari bawah-depan, plus rim kebiruan
    light = eye + V(0.15, -0.28, 0.0)
    ld = light - v; ld /= np.linalg.norm(ld, axis=1, keepdims=True)
    view = eye - v; view /= np.linalg.norm(view, axis=1, keepdims=True)
    nn = n * np.sign(np.einsum("ij,ij->i", n, view) + 1e-9)[:, None]
    diff = np.clip(np.einsum("ij,ij->i", nn, ld), 0, 1)
    rim = (1 - np.clip(np.einsum("ij,ij->i", nn, view), 0, 1)) ** 3
    col = c[:, :3] * (V(0.09, 0.12, 0.19) + V(1.25, 1.1, 0.92) * diff[:, None] ** 1.4) + rim[:, None] * V(0.04, 0.09, 0.17)
    col = np.where(c[:, 3:] > 0.5, c[:, :3] * 1.4, col)
    for tri in f:
        if z[tri].min() < 0.05: continue
        x, y = sx[tri], sy[tri]
        x0, x1 = max(int(x.min()), 0), min(int(x.max()) + 2, W)
        y0, y1 = max(int(y.min()), 0), min(int(y.max()) + 2, H)
        if x0 >= x1 or y0 >= y1: continue
        gx, gy = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        den = (y[1] - y[2]) * (x[0] - x[2]) + (x[2] - x[1]) * (y[0] - y[2])
        if abs(den) < 1e-9: continue
        a = ((y[1] - y[2]) * (gx - x[2]) + (x[2] - x[1]) * (gy - y[2])) / den
        b = ((y[2] - y[0]) * (gx - x[2]) + (x[0] - x[2]) * (gy - y[2])) / den
        g = 1 - a - b
        inside = (a >= -1e-4) & (b >= -1e-4) & (g >= -1e-4)
        if not inside.any(): continue
        depth = a * z[tri[0]] + b * z[tri[1]] + g * z[tri[2]]
        sub = zb[y0:y1, x0:x1]
        hit = inside & (depth < sub)
        sub[hit] = depth[hit]
        img[y0:y1, x0:x1][hit] = (a[..., None] * col[tri[0]] + b[..., None] * col[tri[1]] + g[..., None] * col[tri[2]])[hit]
        alpha[y0:y1, x0:x1][hit] = 1
    img = np.clip(img / (1 + img * 0.18), 0, 1)
    if bg:
        yy = np.linspace(0, 1, H)[:, None, None]
        back = V(0.015, 0.025, 0.045) * (1 - yy) + V(0.05, 0.065, 0.085) * yy
        img = img * alpha[..., None] + back * (1 - alpha[..., None])
    from PIL import Image
    if bg:
        return Image.fromarray((img * 255).astype(np.uint8)).resize(size, Image.LANCZOS)
    return Image.fromarray((np.dstack([img, alpha]) * 255).astype(np.uint8), "RGBA").resize(size, Image.LANCZOS)

if __name__ == "__main__":
    from PIL import Image
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    os.makedirs(root + "/assets/models", exist_ok=True)
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    # nama, fungsi, kamera badan, kamera wajah
    specs = [("kunti", kunti, ((0.5, 1.3, -3.0), (0, 1.05, 0), 40), (0, 1.83, -0.11)),
             ("merangkak", crawler, ((1.1, 1.05, -2.1), (0, 0.45, -0.05), 40), (0, 0.58, -0.6)),
             ("pocong", pocong, ((0.5, 1.3, -3.0), (0, 1.05, 0), 40), (0, 1.76, -0.02))]
    for name, fn, cam, hp in specs:
        state = R.bit_generator.state
        parts = fn()
        save(f"{root}/assets/models/{name}.ghost", parts)
        print(name, sum(len(p[3][3]) for p in parts), "segitiga")
        def closeup(p):
            return render(p, (hp[0] + 0.05, hp[1] - 0.1, hp[2] - 0.68), (hp[0], hp[1] - 0.04, hp[2]), (640, 800), 40, bg=False, pose_head=0.16)
        face = closeup(parts)
        face.save(f"{root}/assets/ghosts/{name}.png")
        # bingkai kedua: mulut menganga lebih lebar (untuk jumpscare)
        after = R.bit_generator.state
        R.bit_generator.state = state
        GAPE = 1.35 if name == "pocong" else 1.75
        closeup(fn()).save(f"{root}/assets/ghosts/{name}_2.png")
        GAPE = 1.0
        R.bit_generator.state = after
        # cakar
        tone = {"kunti": SKIN, "merangkak": V(0.56, 0.55, 0.52), "pocong": V(0.34, 0.37, 0.27)}[name]
        claw = merge(limb([(0, -0.5, 0), (0, 0, 0)], [0.05, 0.022], tone, 0.007),
                     hand((0, 0.01, 0), (0, 1, -0.12), (1, 0, 0), tone, 0.24))
        render([("body", "", (0, 0, 0), claw)], (0, -0.02, -0.82), (0, 0.01, 0), (640, 640), 40, bg=False).save(f"{root}/assets/ghosts/{name}_hand.png")
        if preview:
            full = render(parts, *cam, (480, 640), pose_head=0.16) if False else render(parts, cam[0], cam[1], (480, 640), cam[2], pose_head=0.16)
            sheet = Image.new("RGB", (960, 640), (8, 10, 16))
            sheet.paste(full, (0, 0))
            f2 = face.resize((480, 600))
            sheet.paste(f2, (480, 20), f2)
            sheet.save(f"{preview}/{name}.png")
