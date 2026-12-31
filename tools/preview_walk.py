# Cek pose jalan: meniru rumus ghost_model.gd + ghost_mesh.gdshader. Pakai: python3 tools/preview_walk.py DIR
import sys, numpy as np
from PIL import Image
import make_ghosts as G
def rot(x, y, z):
    cx, sx, cy, sy, cz, sz = np.cos(x), np.sin(x), np.cos(y), np.sin(y), np.cos(z), np.sin(z)
    X = np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]]); Y = np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]]); Z = np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
    return Y @ X @ Z
def pose(parts, kind, phase, gait=1.0):
    R = {}
    for k, side, off in (("l", -1, 0), ("r", 1, np.pi)):
        p = phase + off
        if kind == 0:
            R["hip_"+k] = (np.sin(p)*0.42+0.05, 0, 0); R["knee_"+k] = (-(max(np.cos(p),0)**2*0.85+0.06), 0, 0)
            R["arm_"+k] = ((0.7 if side>0 else 0.45)-np.sin(p)*0.22, 0, 0.09*side); R["elbow_"+k] = (0.42-np.sin(p-0.9)*0.2, 0, 0)
        elif kind == 1:
            l = max(np.cos(p),0); b = max(-np.cos(p),0)
            R["arm_"+k] = (np.sin(p)*0.45, 0, l*l*0.35*side); R["elbow_"+k] = (-l*0.35+np.sin(p-0.7)*0.12, 0, -l*0.25*side)
            R["hip_"+k] = (-np.sin(p)*0.4, 0, b*b*0.3*side); R["knee_"+k] = (b*0.45-np.sin(p-0.7)*0.1, 0, 0)
    if kind == 0: R["body"] = (-0.13+np.sin(phase*2)*0.025, np.sin(phase)*0.11, -np.sin(phase)*0.05)
    elif kind == 1: R["body"] = (np.sin(phase*2)*0.04, np.sin(phase)*0.17, -np.sin(phase)*0.08)
    R["head"] = (0.1, -np.sin(phase)*0.12, 0.2)
    world = {}; out = []
    for name, parent, pivot, (v, n, c, f) in parts:
        v = v.copy()
        if name == "body" and kind == 0:
            low = (1 - np.clip((v[:,1]-0.35)/0.6, 0, 1)**2*(3-2*np.clip((v[:,1]-0.35)/0.6, 0, 1))) * 0.22 * gait
            v[:,2] -= np.sin(phase)*np.clip(v[:,0]*6,-1,1)*low*0.8
            v[:,2] += low*0.45 + np.sin(phase*2+v[:,0]*9)*low*0.2
        M = rot(*R.get(name, (0,0,0)))
        PM, PT = world.get(parent, (np.eye(3), np.zeros(3)))
        WM = PM @ M; WT = PM @ np.array(pivot, float) + PT
        world[name] = (WM, WT)
        out.append([v @ WM.T + WT, n @ WM.T, c, f])
    return [("body", "", (0,0,0), G.merge(*out))]
if __name__ == "__main__":
    sheet = Image.new("RGB", (1600, 1200))
    for row, (fn, kind, cam) in enumerate([(G.kunti, 0, ((2.2,1.3,-2.6),(0,1.0,0))), (G.crawler, 1, ((1.7,1.2,-2.0),(0,0.45,0)))]):
        parts = fn()
        for i in range(4):
            im = G.render(pose(parts, kind, i*np.pi/2+0.3), cam[0], cam[1], (400, 600), 42)
            sheet.paste(im, (i*400, row*600))
    sheet.save(sys.argv[1] + "/walk.png")
