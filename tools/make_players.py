# Karakter pemain (cowok/cewek), desain sendiri. Jalankan: python3 tools/make_players.py
import os, sys
from make_ghosts import *

SKINC = V(0.72, 0.50, 0.38)

def flat(color, grain=0.25, scale=30):
    def paint(v):
        c = np.tile(color, (len(v), 1))
        c = mix(c, color * 0.7, (noise(v, scale, 2) - 0.5) * grain * 4)
        return c, np.zeros(len(v))
    return paint

def tube(points, radii, color, step=0.012):
    pts = [V(*p) for p in points]
    def field(p):
        d = cone(p, pts[0], pts[1], radii[0], radii[1])
        for i in range(1, len(pts) - 1):
            d = smin(d, cone(p, pts[i], pts[i + 1], radii[i], radii[i + 1]), 0.025)
        return d
    return sculpt(field, np.min(pts, 0) - max(radii) * 1.5, np.max(pts, 0) + max(radii) * 1.5, step, flat(color))

def blob(c, r, color, step=0.009):
    c, r = V(*c), V(*r)
    return sculpt(lambda p: ell(p, c, r), c - r - 0.02, c + r + 0.02, step, flat(color))

def head(girl):
    hairc = V(0.05, 0.035, 0.03)
    def field(p):
        d = ell(p, V(0, 0.02, 0), V(0.098, 0.12, 0.105))
        d = smin(d, ell(p, V(0, -0.045, -0.02), V(0.07, 0.065, 0.075)), 0.035)
        d = smin(d, cone(p, V(0, 0.0, -0.1), V(0, -0.025, -0.118), 0.01, 0.016), 0.012)
        return d
    def paint(v):
        c = np.tile(SKINC, (len(v), 1))
        for s in (-1, 1):
            c = mix(c, V(0.04, 0.025, 0.02), (1 - np.linalg.norm((v - V(s * 0.038, 0.012, -0.096)) / V(0.017, 0.01, 0.03), axis=1)) * 5)
            c = mix(c, hairc, (1 - np.linalg.norm((v - V(s * 0.04, 0.04, -0.096)) / V(0.028, 0.007, 0.03), axis=1)) * 5)
        c = mix(c, V(0.45, 0.18, 0.17), (1 - np.linalg.norm((v - V(0, -0.05, -0.092)) / V(0.028, 0.009, 0.04), axis=1)) * 4)
        return c, np.zeros(len(v))
    face = sculpt(field, (-0.13, -0.15, -0.15), (0.13, 0.17, 0.13), 0.007, paint)
    def cap(p):
        d = ell(p, V(0, 0.035, 0.012), V(0.112, 0.128, 0.118))
        if girl:
            d = smin(d, cone(p, V(0, -0.02, 0.06), V(0, -0.24, 0.05), 0.095, 0.06), 0.05)
            for x in (-1, 1):
                d = smin(d, cone(p, V(x * 0.09, 0.03, -0.01), V(x * 0.125, -0.23, -0.02), 0.045, 0.02), 0.03)
        cut = ell(p, V(0, -0.045, -0.105), V(0.094, 0.118, 0.095))
        d = smax(d, -cut, 0.01)
        return d + (noise(p * V(1, 0.2, 1), 90, 4) - 0.5) * 0.007
    parts = [face, sculpt(cap, (-0.15, -0.28, -0.14), (0.15, 0.2, 0.16), 0.0085, flat(hairc, 0.5, 60))]
    if girl:
        parts.append(tube([(0, 0.05, 0.11), (0, -0.08, 0.17), (0, -0.26, 0.14)], [0.04, 0.045, 0.012], hairc, 0.01))
        parts.append(blob((0, 0.05, 0.115), (0.03, 0.022, 0.022), V(0.55, 0.06, 0.08), 0.007))
    return merge(*parts)

def person(girl):
    top = V(0.40, 0.09, 0.10) if girl else V(0.11, 0.17, 0.25)
    pants = V(0.06, 0.07, 0.11) if girl else V(0.17, 0.15, 0.11)
    shoe = V(0.05, 0.045, 0.045)
    bag = V(0.10, 0.12, 0.07)
    wide, waist = (0.15, 0.105) if girl else (0.19, 0.135)
    P = []
    def add(name, parent, pivot, mesh): P.append((name, parent, pivot, mesh))
    def torso(p):
        q = p * V(1, 1, 1.45)
        d = cone(q, V(0, 0.93, 0), V(0, 1.12, 0), waist + 0.015, waist)
        d = smin(d, cone(q, V(0, 1.12, 0), V(0, 1.34, 0), waist, wide), 0.05)
        d = smin(d, cone(p, V(-wide * 0.85, 1.41, 0), V(wide * 0.85, 1.41, 0), 0.07, 0.07), 0.05)
        return d + (noise(p, 14, 1) - 0.5) * 0.008
    def cloth(v):
        c, g = flat(top)(v)
        c = mix(c, top * 0.35, (1 - np.abs(v[:, 0]) / 0.006) * (v[:, 2] < 0) * (v[:, 1] < 1.43))
        c = mix(c, pants, (1.0 - v[:, 1]) * 60)
        c = mix(c, V(0.03, 0.02, 0.015), (0.018 - np.abs(v[:, 1] - 1.0)) * 300)
        c = mix(c, top * 1.5, (0.016 - np.abs(v[:, 1] - 1.44 + np.abs(v[:, 0]) * 0.3)) * 200 * (v[:, 2] < 0) * (np.abs(v[:, 0]) < 0.09))
        return c, g
    chest = sculpt(torso, (-0.3, 0.84, -0.18), (0.3, 1.52, 0.18), 0.011, cloth)
    pack = sculpt(lambda p: ell(p, V(0, 1.23, 0.155), V(0.12, 0.17, 0.08)), (-0.15, 1.03, 0.05), (0.15, 1.43, 0.26), 0.011, flat(bag, 0.5))
    straps = [tube([(s * 0.09, 1.46, 0.04), (s * 0.1, 1.38, -0.095), (s * 0.1, 1.12, -0.085)], [0.011, 0.011, 0.01], bag * 0.8, 0.007) for s in (-1, 1)]
    neck = tube([(0, 1.44, 0), (0, 1.57, -0.005)], [0.048, 0.043], SKINC, 0.009)
    add("body", "", (0, 0, 0), merge(chest, pack, neck, *straps))
    add("head", "body", (0, 1.66, -0.005), head(girl))
    for s, k in ((-1, "l"), (1, "r")):
        sh = (s * (wide + 0.04), 1.41, 0)
        el = (s * 0.025, -0.29, 0.01)
        add("arm_" + k, "body", sh, tube([(0, 0, 0), el], [0.058, 0.04], top))
        wr = (s * 0.008, -0.25, -0.02)
        add("elbow_" + k, "arm_" + k, el, merge(tube([(0, 0, 0), wr], [0.038, 0.025], top if girl else SKINC, 0.009),
            blob((s * 0.01, -0.3, -0.025), (0.026, 0.052, 0.035), SKINC, 0.008)))
        add("hip_" + k, "body", (s * 0.085, 0.94, 0), tube([(0, 0, 0), (0, -0.45, 0)], [0.083, 0.055], pants))
        add("knee_" + k, "hip_" + k, (0, -0.45, 0), merge(tube([(0, 0, 0), (0, -0.42, 0.01)], [0.056, 0.042], pants),
            tube([(0, -0.445, 0.03), (0, -0.46, -0.11)], [0.05, 0.04], shoe, 0.01)))
    return P

if __name__ == "__main__":
    from PIL import Image
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    preview = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
    sheet = Image.new("RGB", (960, 720), (8, 10, 16))
    for i, (name, girl) in enumerate((("cowok", False), ("cewek", True))):
        parts = person(girl)
        save(f"{root}/assets/models/{name}.ghost", parts)
        print(name, sum(len(p[3][3]) for p in parts), "segitiga")
        if preview:
            sheet.paste(render(parts, (0.7, 1.35, -3.2), (0, 0.95, 0), (480, 720), 34), (i * 480, 0))
    if preview:
        sheet.save(f"{preview}/players.png")
