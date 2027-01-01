# Karakter pemain (cowok/cewek), desain sendiri. Jalankan: python3 tools/make_players.py
# Alpha warna = jenis bahan (dipakai shaders/character.gdshader):
# 0 kain, 0.25 kulit samak/rambut, 0.5 kulit tubuh, 0.75 logam/kaca.
import os, sys
from make_ghosts import *

CLOTH, LEATHER, SKIN_M, METAL = 0.0, 0.25, 0.5, 0.75
SKINC = V(0.70, 0.49, 0.37)
HAIRC = V(0.075, 0.05, 0.04)

_sculpt = sculpt
def sculpt(field, lo, hi, step, paint):
    # Rapatkan titik yang berdekatan supaya ringan di HP.
    v, n, c, f = _sculpt(field, lo, hi, step, paint)
    cell = min(step * 2.1, 0.015)
    key = np.c_[np.floor(v / cell), np.round(c[:, 3] * 4)]
    _, index, count = np.unique(key, axis=0, return_inverse=True, return_counts=True)
    index = index.ravel()
    def avg(a):
        out = np.zeros((len(count), a.shape[1]))
        np.add.at(out, index, a)
        return out / count[:, None]
    nn = avg(n)
    nn /= np.linalg.norm(nn, axis=1, keepdims=True) + 1e-9
    f = index[f]
    f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
    return [avg(v), nn, avg(c), f]

def flat(color, mat=CLOTH, grain=0.2, scale=30):
    def paint(v):
        c = np.tile(color, (len(v), 1))
        c = mix(c, color * 0.7, (noise(v, scale, 2) - 0.5) * grain * 4)
        c = mix(c, color * 1.35, (noise(v, scale * 0.35, 7) - 0.55) * grain * 2)
        return c, np.full(len(v), mat)
    return paint

def tube(points, radii, color, mat=CLOTH, step=0.0095, fold=0.0):
    pts = [V(*p) for p in points]
    def field(p):
        d = cone(p, pts[0], pts[1], radii[0], radii[1])
        for i in range(1, len(pts) - 1):
            d = smin(d, cone(p, pts[i], pts[i + 1], radii[i], radii[i + 1]), 0.02)
        if fold:
            d = d + (noise(p * V(1, 2.4, 1), 26, 5) - 0.5) * fold
        return d
    m = max(radii) * 1.5 + fold
    return sculpt(field, np.min(pts, 0) - m, np.max(pts, 0) + m, step, flat(color, mat))

def blob(c, r, color, mat=CLOTH, step=0.006):
    c, r = V(*c), V(*r)
    return sculpt(lambda p: ell(p, c, r), c - r - 0.012, c + r + 0.012, step, flat(color, mat))

def box(c, half, color, mat=LEATHER, round_=0.012, step=0.0065):
    c, half = V(*c), V(*half)
    def field(p):
        q = np.abs(p - c) - half + round_
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - round_
    return sculpt(field, c - half - 0.015, c + half + 0.015, step, flat(color, mat))

def ring(y, rx, rz, thick, color, mat=LEATHER, cz=0.0, tilt=0.0, x0=0.0):
    a = np.linspace(0, 2 * np.pi, 21)
    pts = [(x0 + np.cos(t) * rx, y + np.sin(t) * tilt, cz + np.sin(t) * rz) for t in a]
    return merge(*[tube([pts[i], pts[i + 1]], [thick, thick], color, mat, 0.0055) for i in range(20)])

def strand(points, width, color):
    m = ribbon([V(*p) for p in points], width, color)
    m[2][:, 3] = LEATHER
    return m

def head(girl):
    def field(p):
        d = ell(p, V(0, 0.02, 0), V(0.096, 0.118, 0.103))
        d = smin(d, ell(p, V(0, -0.042, -0.022), V(0.068 if girl else 0.076, 0.062, 0.072)), 0.035)
        d = smin(d, ell(p, V(0, -0.082, -0.062), V(0.026 if girl else 0.038, 0.022, 0.026)), 0.022)
        d = smin(d, cone(p, V(0, 0.012, -0.095), V(0, -0.022, -0.118), 0.007, 0.013), 0.012)
        for s in (-1, 1):
            d = smax(d, -ell(p, V(s * 0.036, 0.012, -0.104), V(0.021, 0.012, 0.022)), 0.008)
            d = smin(d, ell(p, V(s * 0.097, 0.002, 0.008), V(0.012, 0.03, 0.019)), 0.006)
        d = smin(d, ell(p, V(0, -0.047, -0.094), V(0.022, 0.009, 0.012)), 0.007)
        return d
    def paint(v):
        c = np.tile(SKINC, (len(v), 1))
        c = mix(c, SKINC * 0.88, (noise(v, 45, 3) - 0.5) * 2)
        for s in (-1, 1):
            c = mix(c, V(0.72, 0.40, 0.32), (0.45 - np.linalg.norm((v - V(s * 0.055, -0.025, -0.08)) / V(0.03, 0.022, 0.04), axis=1)))
            brow = np.abs(v[:, 1] - (0.037 - (np.abs(v[:, 0]) - 0.04) ** 2 * 6))
            c = mix(c, HAIRC, (0.0055 if girl else 0.008) * 180 * ((brow < (0.0035 if girl else 0.0055)) & (np.abs(v[:, 0] - s * 0.04) < 0.023) & (v[:, 2] < -0.075)))
        lip = V(0.60, 0.24, 0.24) if girl else V(0.52, 0.28, 0.25)
        c = mix(c, lip, (1 - np.linalg.norm((v - V(0, -0.047, -0.103)) / V(0.027, 0.011, 0.03), axis=1)) * 4)
        c = mix(c, V(0.25, 0.08, 0.08), (0.0018 - np.abs(v[:, 1] + 0.047)) * 500 * ((np.abs(v[:, 0]) < 0.02) & (v[:, 2] < -0.09)))
        if not girl:
            c = mix(c, V(0.30, 0.24, 0.21), (-0.04 - v[:, 1]) * 14 * (v[:, 2] < -0.04) * noise(v, 190, 8))
        return c, np.full(len(v), SKIN_M)
    parts = [sculpt(field, (-0.125, -0.13, -0.135), (0.125, 0.15, 0.115), 0.0045, paint)]
    for s in (-1, 1):
        parts.append(blob((s * 0.036, 0.012, -0.088), (0.0145, 0.0072, 0.011), V(0.74, 0.72, 0.69), SKIN_M, 0.0028))
        parts.append(blob((s * 0.036, 0.012, -0.0995), (0.0058, 0.0062, 0.003), V(0.12, 0.06, 0.03), METAL, 0.0022))
        parts.append(strand([(s * 0.056, 0.018, -0.094), (s * 0.036, 0.027, -0.104), (s * 0.016, 0.019, -0.098)], [0.002, 0.0055 if girl else 0.004, 0.002], HAIRC))
    # kelopak mata
    for s in (-1, 1):
        lid = m = ribbon([V(s * 0.053, 0.0125, -0.096), V(s * 0.036, 0.0195, -0.1035), V(s * 0.019, 0.0125, -0.1)], [0.0045, 0.0085, 0.0045], SKINC * 0.82)
        lid[2][:, 3] = SKIN_M
        parts.append(lid)
        parts.append(strand([(s * 0.054, 0.0135, -0.098), (s * 0.036, 0.0165, -0.105), (s * 0.019, 0.0125, -0.102)], [0.0015, 0.0028 if girl else 0.002, 0.0012], HAIRC * 0.6))
    def cap(p):
        d = ell(p, V(0, 0.034, 0.012), V(0.107, 0.122, 0.114))
        if girl:
            d = smin(d, cone(p, V(0, -0.02, 0.055), V(0, -0.12, 0.06), 0.08, 0.045), 0.05)
        d = smax(d, -ell(p, V(0, -0.045, -0.105), V(0.092, 0.117, 0.095)), 0.01)
        return d + (noise(p * V(1, 0.22, 1), 110, 4) - 0.5) * 0.007
    parts.append(sculpt(cap, (-0.13, -0.19, -0.12), (0.13, 0.18, 0.15), 0.006, flat(HAIRC, LEATHER, 0.55, 90)))
    rr = np.random.default_rng(5 if girl else 9)
    if girl:
        # poni, helai samping, dan kuncir kuda
        for i in range(22):
            x = -0.075 + i * 0.007
            parts.append(strand([(x * 0.4, 0.145, -0.04), (x * 0.95, 0.115, -0.108), (x * 1.15 + 0.018, 0.065 + rr.uniform(-0.012, 0.012), -0.112)], [0.012, 0.011, 0.002], HAIRC * rr.uniform(0.7, 1.5)))
        for s in (-1, 1):
            for j in range(8):
                o = rr.uniform(-0.012, 0.012)
                parts.append(strand([(s * 0.075, 0.1, -0.06 + o), (s * 0.107, 0.0, -0.055 + o), (s * (0.09 + o), -0.16 - rr.uniform(0, 0.07), -0.06 + o)], [0.012, 0.009, 0.001], HAIRC * rr.uniform(0.7, 1.5)))
        for i in range(46):
            a, b = rr.uniform(-0.035, 0.035), rr.uniform(-0.03, 0.03)
            parts.append(strand([(a * 0.3, 0.085, 0.112), (a, 0.07 + b, 0.18), (a * 1.6, -0.08, 0.19 + b), (a * 1.2, -0.25 - rr.uniform(0, 0.09), 0.14 + b)], [0.01, 0.017, 0.012, 0.001], HAIRC * rr.uniform(0.7, 1.6)))
        red = V(0.55, 0.05, 0.07)
        parts.append(ring(0.082, 0.109, 0.116, 0.011, red, CLOTH, 0.01, 0.012))
        parts.append(blob((0, 0.088, 0.118), (0.026, 0.022, 0.022), red))
        parts.append(box((0, 0.09, -0.112), (0.024, 0.017, 0.014), V(0.12, 0.12, 0.13), METAL, 0.006, 0.004))
        parts.append(blob((0, 0.09, -0.127), (0.012, 0.011, 0.005), V(1.0, 0.92, 0.65), METAL, 0.003))
        for s in (-1, 1):
            parts.append(blob((s * 0.108, -0.035, 0.004), (0.005, 0.008, 0.005), V(0.85, 0.68, 0.3), METAL, 0.0028))
    else:
        for i in range(30):
            x = -0.08 + i * 0.0055
            parts.append(strand([(x * 0.6, 0.12, -0.07), (x, 0.092, -0.108), (x * 1.1 + 0.015, 0.055 + rr.uniform(-0.008, 0.015), -0.108)], [0.01, 0.008, 0.001], HAIRC * rr.uniform(0.7, 1.6)))
        green = V(0.11, 0.14, 0.09)
        def hat(p):
            d = ell(p, V(0, 0.082, 0.012), V(0.116, 0.085, 0.122))
            return smax(d, 0.085 - p[..., 1], 0.006)
        parts.append(sculpt(hat, (-0.14, 0.07, -0.13), (0.14, 0.19, 0.16), 0.0065, flat(green, CLOTH, 0.25)))
        def brim(p):
            d = ell(p, V(0, 0.09 - 0.0, -0.105), V(0.088, 0.008, 0.08))
            return smax(d, p[..., 2] + 0.075, 0.004)
        parts.append(sculpt(brim, (-0.1, 0.07, -0.2), (0.1, 0.11, -0.065), 0.0045, flat(green * 0.75, CLOTH, 0.2)))
        parts.append(ring(0.094, 0.115, 0.121, 0.0055, V(0.05, 0.045, 0.04), LEATHER, 0.012))
        parts.append(box((0, 0.125, -0.103), (0.018, 0.014, 0.006), V(0.75, 0.55, 0.2), METAL, 0.004, 0.0035))
    return merge(*parts)

def person(girl):
    jacket = V(0.34, 0.07, 0.09) if girl else V(0.10, 0.17, 0.24)
    inner = V(0.72, 0.70, 0.64) if girl else V(0.22, 0.22, 0.23)
    pants = V(0.07, 0.08, 0.12) if girl else V(0.20, 0.17, 0.11)
    boot = V(0.17, 0.09, 0.05) if girl else V(0.09, 0.065, 0.045)
    bag = V(0.36, 0.23, 0.12) if girl else V(0.13, 0.15, 0.09)
    brass, steel, dark = V(0.78, 0.6, 0.28), V(0.55, 0.57, 0.6), V(0.05, 0.05, 0.055)
    wide, waist = (0.148, 0.103) if girl else (0.188, 0.132)
    P = []
    def add(name, parent, pivot, mesh): P.append((name, parent, pivot, mesh))
    def torso(p):
        q = p * V(1, 1, 1.45)
        d = cone(q, V(0, 0.93, 0), V(0, 1.12, 0), waist + 0.014, waist)
        d = smin(d, cone(q, V(0, 1.12, 0), V(0, 1.34, 0), waist, wide), 0.05)
        d = smin(d, cone(p, V(-wide * 0.85, 1.41, 0), V(wide * 0.85, 1.41, 0), 0.068, 0.068), 0.05)
        if girl:
            for s in (-1, 1):
                d = smin(d, ell(p, V(s * 0.055, 1.27, -0.055), V(0.052, 0.05, 0.048)), 0.045)
        return d + (noise(p * V(1, 2.6, 1), 24, 1) - 0.5) * 0.009
    def paint(v):
        c, a = flat(jacket)(v)
        x, y, z = v[:, 0], v[:, 1], v[:, 2]
        front = z < 0
        opening = front & (np.abs(x) < 0.012 + np.maximum(y - 1.08, 0) * 0.14)
        c[opening] = inner * (0.9 + 0.2 * noise(v[opening], 60, 3))[:, None]
        edge = front & (np.abs(np.abs(x) - (0.012 + np.maximum(y - 1.08, 0) * 0.14)) < 0.006)
        c[edge] = jacket * 0.6
        for s in (-1, 1):
            for py in (1.06, 1.27):
                flap = front & (np.abs(x - s * 0.083) < 0.04) & (np.abs(y - py) < 0.005)
                c[flap] = jacket * 0.4
        c[np.abs(y - 0.985) < 0.022] = dark
        a[np.abs(y - 0.985) < 0.022] = LEATHER
        below = y < 0.962
        c[below] = pants * (0.85 + 0.3 * noise(v[below], 40, 2))[:, None]
        return c, a
    body = [sculpt(torso, (-0.28, 0.84, -0.17), (0.28, 1.52, 0.17), 0.0085, paint),
            tube([(0, 1.44, 0), (0, 1.57, -0.005)], [0.046, 0.041], SKINC, SKIN_M, 0.0065),
            box((0, 0.985, -0.103 if girl else -0.118), (0.028, 0.021, 0.008), brass, METAL, 0.005, 0.004)]
    # ritsleting mengikuti permukaan dada, sekaligus merapikan tepi jaket
    def front(x, y):
        z = np.linspace(-0.2, 0.0, 200)
        d = torso(np.c_[np.full(200, x), np.full(200, y), z])
        return z[np.argmax(d < 0)] - 0.002
    for s in (-1, 1):
        ys = np.linspace(0.99, 1.43, 12)
        xs = s * (0.012 + np.maximum(ys - 1.08, 0) * 0.14)
        pts = [(x, y, front(x, y)) for x, y in zip(xs, ys)]
        for a_, b_ in zip(pts, pts[1:]):
            body.append(tube([a_, b_], [0.0095, 0.0095], jacket * 0.55, CLOTH, 0.005))
    # kerah
    for s in (-1, 1):
        body.append(tube([(s * 0.01, 1.505, 0.055), (s * 0.075, 1.49, -0.01), (s * 0.05, 1.42, -0.09)], [0.022, 0.024, 0.008], jacket * 1.25, CLOTH, 0.007))
    for s in (-1, 1):
        body.append(box((s * (waist + 0.018), 0.95, -0.02), (0.026, 0.045, 0.045), bag * 0.8))
        body.append(blob((s * (waist + 0.046), 0.975, -0.02), (0.005, 0.008, 0.008), brass, METAL, 0.0035))
    if girl:
        red = V(0.50, 0.05, 0.08)
        body.append(ring(1.485, 0.062, 0.062, 0.026, V(0.16, 0.17, 0.2), CLOTH, -0.004, -0.012))
        body.append(tube([(-0.02, 1.47, -0.07), (-0.05, 1.37, -0.115), (-0.045, 1.28, -0.115)], [0.022, 0.017, 0.008], V(0.16, 0.17, 0.2)))
        # kamera di dada
        for s in (-1, 1):
            body.append(tube([(s * 0.055, 1.49, -0.035), (s * 0.075, 1.34, -0.105), (s * 0.05, 1.17, -0.118)], [0.006, 0.006, 0.006], dark, LEATHER, 0.0045))
        body.append(box((0, 1.15, -0.128), (0.062, 0.04, 0.026), dark, LEATHER, 0.01, 0.005))
        body.append(box((0, 1.178, -0.128), (0.062, 0.012, 0.027), steel, METAL, 0.005, 0.004))
        body.append(blob((0, 1.14, -0.158), (0.026, 0.026, 0.012), V(0.08, 0.14, 0.25), METAL, 0.004))
        a = np.linspace(0, 2 * np.pi, 17)
        for i in range(16):
            body.append(tube([(np.cos(a[i]) * 0.029, 1.14 + np.sin(a[i]) * 0.029, -0.16), (np.cos(a[i + 1]) * 0.029, 1.14 + np.sin(a[i + 1]) * 0.029, -0.16)], [0.006, 0.006], steel, METAL, 0.004))
        # tas selempang
        body.append(tube([(0.12, 1.47, 0.0), (0.03, 1.28, -0.112), (-0.13, 0.98, -0.08)], [0.011, 0.011, 0.011], bag * 0.65, LEATHER, 0.006))
        body.append(tube([(0.12, 1.47, 0.0), (0.02, 1.24, 0.1), (-0.14, 0.98, 0.05)], [0.011, 0.011, 0.011], bag * 0.65, LEATHER, 0.006))
        body.append(box((-0.19, 0.89, 0.01), (0.05, 0.09, 0.085), bag))
        body.append(box((-0.22, 0.93, 0.01), (0.026, 0.048, 0.09), bag * 0.7))
        body.append(blob((-0.248, 0.915, 0.01), (0.006, 0.013, 0.013), brass, METAL, 0.0035))
        # tudung jaket di punggung
        body.append(blob((0, 1.39, 0.095), (0.095, 0.085, 0.045), jacket * 0.8, CLOTH, 0.008))
    else:
        # ransel, matras gulung, dan walkie-talkie
        body.append(box((0, 1.22, 0.17), (0.135, 0.175, 0.07), bag, CLOTH, 0.045, 0.009))
        body.append(box((0, 1.14, 0.245), (0.095, 0.075, 0.025), bag * 0.75, CLOTH, 0.018, 0.007))
        for s in (-1, 1):
            body.append(box((s * 0.148, 1.15, 0.17), (0.028, 0.085, 0.05), bag * 0.85, CLOTH, 0.018, 0.007))
            body.append(tube([(s * 0.09, 1.47, 0.05), (s * 0.105, 1.40, -0.095), (s * 0.108, 1.14, -0.098)], [0.017, 0.017, 0.015], bag * 0.6, LEATHER, 0.007))
            body.append(box((s * 0.108, 1.2, -0.11), (0.021, 0.014, 0.008), steel, METAL, 0.004, 0.0035))
            body.append(box((s * 0.085, 1.425, 0.17), (0.012, 0.062, 0.062), dark, LEATHER, 0.008, 0.006))
        body.append(tube([(-0.17, 1.43, 0.17), (0.17, 1.43, 0.17)], [0.055, 0.055], V(0.22, 0.28, 0.33), CLOTH, 0.008, 0.004))
        body.append(box((0.108, 1.31, -0.125), (0.027, 0.048, 0.018), dark, METAL, 0.007, 0.0045))
        body.append(tube([(0.124, 1.35, -0.125), (0.128, 1.44, -0.125)], [0.0055, 0.004], dark, METAL, 0.0035))
        body.append(blob((0.097, 1.34, -0.143), (0.005, 0.005, 0.003), V(0.2, 0.95, 0.3), METAL, 0.0025))
    add("body", "", (0, 0, 0), merge(*body))
    add("head", "body", (0, 1.66, -0.005), head(girl))
    for s, k in ((-1, "l"), (1, "r")):
        sh = (s * (wide + 0.038), 1.41, 0)
        el = (s * 0.025, -0.29, 0.01)
        add("arm_" + k, "body", sh, merge(tube([(0, 0, 0), el], [0.056, 0.04], jacket, CLOTH, 0.0085, 0.008),
            box((s * 0.052, -0.09, 0.0), (0.008, 0.03, 0.026), V(0.75, 0.62, 0.2) if s < 0 else V(0.55, 0.05, 0.05), CLOTH, 0.004, 0.0045)))
        wr = (s * 0.008, -0.25, -0.02)
        fore = [tube([(0, 0, 0), (s * 0.006, -0.19, -0.015)], [0.041, 0.034], jacket, CLOTH, 0.0085, 0.008),
                ring(-0.19, 0.033, 0.033, 0.008, jacket * 0.6, CLOTH, -0.015, 0.0, s * 0.006),
                tube([(s * 0.006, -0.19, -0.015), wr], [0.027, 0.022], SKINC, SKIN_M, 0.0065),
                blob((s * 0.009, -0.285, -0.022), (0.02, 0.042, 0.032), SKINC, SKIN_M, 0.0045),
                box((s * 0.009, -0.282, -0.022), (0.023, 0.025, 0.034), dark, LEATHER, 0.012, 0.0045),
                tube([(-s * 0.002, -0.265, -0.045), (-s * 0.005, -0.31, -0.058)], [0.011, 0.007], SKINC, SKIN_M, 0.004)]
        for j in range(4):
            z = -0.045 + j * 0.016
            fore.append(tube([(s * 0.009, -0.315, z), (s * 0.002, -0.365 + abs(j - 1.5) * 0.007, z - 0.004)], [0.0085, 0.0065], SKINC, SKIN_M, 0.0038))
        if s < 0:
            fore.append(ring(-0.225, 0.027, 0.027, 0.009, dark, LEATHER, -0.019, 0.0, s * 0.007))
            fore.append(box((s * 0.035, -0.225, -0.019), (0.008, 0.019, 0.019), steel, METAL, 0.007, 0.0035))
        add("elbow_" + k, "arm_" + k, el, merge(*fore))
        add("hip_" + k, "body", (s * 0.085, 0.94, 0), merge(tube([(0, 0, 0), (0, -0.45, 0)], [0.08, 0.055], pants, CLOTH, 0.0095, 0.008),
            box((s * 0.07, -0.25, 0.0), (0.022, 0.065, 0.05), pants * 0.8, CLOTH, 0.012, 0.006),
            box((s * 0.072, -0.19, 0.0), (0.026, 0.014, 0.054), pants * 0.6, CLOTH, 0.006, 0.0045)))
        knee = [tube([(0, 0, 0), (0, -0.3, 0.008)], [0.055, 0.046], pants, CLOTH, 0.0095, 0.009),
                box((0, -0.015, -0.048), (0.038, 0.05, 0.012), pants * 0.65, LEATHER, 0.01, 0.005),
                tube([(0, -0.27, 0.008), (0, -0.43, 0.012)], [0.056, 0.048], boot, LEATHER, 0.008),
                tube([(0, -0.44, 0.025), (0, -0.455, -0.1)], [0.05, 0.043], boot, LEATHER, 0.007),
                box((0, -0.5, -0.037), (0.052, 0.016, 0.115), dark, LEATHER, 0.012, 0.007),
                ring(-0.285, 0.058, 0.058, 0.009, boot * 0.6, LEATHER, 0.008)]
        for j in range(4):
            y = -0.32 - j * 0.03
            for d in (-1, 1):
                knee.append(tube([(-0.02 * d, y, -0.046), (0.02 * d, y - 0.022, -0.049)], [0.0042, 0.0042], V(0.7, 0.62, 0.45), CLOTH, 0.003))
        add("knee_" + k, "hip_" + k, (0, -0.45, 0), merge(*knee))
    return P

if __name__ == "__main__":
    from PIL import Image
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    sheet = Image.new("RGB", (1440, 900), (8, 10, 16))
    for i, (name, girl) in enumerate((("cowok", False), ("cewek", True))):
        parts = person(girl)
        save(f"{root}/assets/models/{name}.ghost", parts)
        print(name, sum(len(p[3][3]) for p in parts), "segitiga")
        if preview:
            # alpha = bahan, jangan dianggap menyala oleh perender pratinjau
            shown = [(a, b, c, [m[0], m[1], np.c_[m[2][:, :3], np.zeros(len(m[0]))], m[3]]) for a, b, c, m in parts]
            sheet.paste(render(shown, (0.8, 1.35, -3.0), (0, 0.93, 0), (480, 900), 36), (i * 960, 0))
            sheet.paste(render(shown, (0.22, 1.62, -0.95), (0, 1.5, 0), (480, 450), 36), (480, i * 450))
    if preview:
        sheet.save(f"{preview}/players.png")
