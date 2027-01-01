"""Four Torches' monsters on real bodies (mh_body.py, MakeHuman, CC0), made with the heroes' tools (fourtorches_heroes.py):
  ghost       a torn shroud with reaching arms and a hollow face; the game gives it mist for a surface
  grunt       a heavy green brute: tusks, long ears, a loincloth, leather on one shoulder, a spiked club
  imp         small, lean and red: horns, bat wings, a tail, fire in one hand
  skeleton    bone by bone: ribs, spine, a rusty kettle hat, a rag and a bow
  sorcerer    a violet robe, a deep hood with two eyes in the dark, a hooked staff
  deathshade  a tall black robe in rags, a skull under an iron crown, long hands of bone
They come in hordes: 5000 to 9000 triangles each. One action, "walk" (and "idle", its first instant held).
Run: MH_SRC=... blender -b --factory-startup -P tools/blender/fourtorches_monsters.py -- <models dir> [names]"""
import math, os, sys
import numpy as np
from mathutils import Vector, Matrix, noise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fourtorches_heroes as H
from fourtorches_heroes import *

T.BUILD.update({
    "ghost": ({OM: 1.0, "universal-male-old-averagemuscle-averageweight": 1.0}, "tunic"),
    "grunt": ({YM: 0.5, OM: 0.5, "universal-male-young-maxmuscle-averageweight": 0.9, "universal-male-young-averagemuscle-maxweight": 0.5}, "tunic"),
    "imp": ({YM: 0.4, OM: 0.6, "universal-male-young-maxmuscle-minweight": 1.0}, "tunic"),
    "skeleton": ({OM: 1.0, "universal-male-young-maxmuscle-minweight": 0.9}, "tunic"),
    "sorcerer": ({OM: 1.0, "universal-male-old-averagemuscle-averageweight": 1.0}, "tunic"),
    "deathshade": ({OM: 1.0, "universal-male-young-maxmuscle-minweight": 0.9}, "tunic")})


def out(t, kind, arms, scale, tris, walk):
    bpy.data.objects.remove(t.flesh)
    for m in list(bpy.data.materials):
        if not m.name.startswith(kind): m.name = kind + "_" + m.name
    H.TRIANGLES = tris
    rig_export(kind, OUT, {"walk": walk(arms)}, scale, skeleton=t.sk, fps=30, on_mesh=rest_uv)


def stride(frames, length, lean, swing, width, drop=-0.06):
    return lambda arms: gait(C.SK, frames, length, 0.55, lift=0.15, lift_at=0.42, strike=12, push=34, bob=0.02, drop=drop, lean=lean, arm_swing=swing, arm_out=6, elbow=0, elbow_swing=8,
                             pelvis_yaw=8, pelvis_roll=5, shoulder_yaw=9, reach=0.5, width=width, base=arms)


def drift(arms):
    """Legs unseen: it glides, swaying."""
    def f(u):
        w, b = math.sin(math.tau * u), math.sin(math.tau * u * 2)
        p = {"root": (0.03 * w, 0, 0.015 * b), "hips": (6, 4 * w, 3 * w), "spine": (6, 3 * w, 0), "chest": (8 + 3 * b, -6 * w, 0), "head": (-10, 8 * w, 3 * w), "ikw.L": 0.0, "ikw.R": 0.0,
             "thigh.L": (-8, 0, 0), "thigh.R": (-8, 0, 0), "shin.L": (14, 0, 0), "shin.R": (14, 0, 0)}
        for k, v in arms.items(): p[k] = (v[0] + 7 * (w if k.endswith("L") else b), v[1], v[2])
        return p
    return Anim(C.cycle(48, f, 4), loop=True)


def ragged(o, z0, deep, seed, teeth=13):
    """The hem torn into tongues."""
    for v in o.data.vertices:
        k = K(z0 + 0.35, z0, v.co.z)
        if k > 0:
            a = math.atan2(v.co.x, v.co.y)
            v.co.z += k * deep * (0.5 + 0.5 * math.sin(a * teeth + 2 * math.sin(a * 3 + seed))) * (0.6 + 0.4 * noise.noise(Vector((a * 4, seed, 0))))
    o.data.update()


def pick(t, *names):
    return np.isin(t.bone, names)


def sleeves(cloth, length, wide, t, rag=0.0):
    for X in "LR":
        w, e = t.sk.tail("forearm." + X), t.sk.head("forearm." + X)
        o = lathe([(0.056, 0.03), (0.066, -0.10), (wide * 0.8, -length * 0.75), (wide, -length), (wide * 0.9, -length * 0.97), (0.05, -0.12)], (0, 0, 0), "forearm." + X, cloth, 20, 1.15, lambda a, k: 1 + 0.08 * k * math.sin(a * 5 + 1))
        if rag: ragged(o, -length, rag, 2.0, 7)
        o.data.transform(Matrix.Translation(e) @ Vector((0, 0, -1)).rotation_difference((w - e).normalized()).to_matrix().to_4x4())


def measure(t):
    i = np.array(sorted({i for g, q, _ in t.b.faces if g == "body" for i in q})); h = t.V[i][t.head[i]]
    e = t.V[[i for g, q, _ in t.b.faces if g == "helper-l-eye" for i in q]]
    lo, hi = h.min(0), h.max(0)
    return lo, hi, (lo[1] + hi[1]) / 2, (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2, e[:, 2].mean(), e[:, 0].mean(), e[:, 1].min()


def eyes(m, color, kind, r=0.014, power=1.1, out_=0.004):
    lo, hi, cy, hw, hd, ez, ex, ey = m
    for s in (1, -1): sphere(r, (s * ex, ey - out_, ez), "head", glow(kind + "_eye_glow", color, power), (1.2, 0.7, 0.8), 10, 8)


def ghost():
    t = T.Tailor("ghost"); m = measure(t); lo, hi, cy, hw, hd, ez, ex, ey = m
    mist = glow("ghost_glow", (0.7, 0.9, 1.0), 1.0); dark = mat("ghost_hollow", (0.01, 0.02, 0.04), 1.0)
    fold = lambda a, k: 1 + 0.09 * max(k - 0.35, 0) * (math.sin(a * 7 + 1) + 0.6 * math.sin(a * 12))
    o = lathe([(0.001, hi[2] + 0.03), (0.07, hi[2] + 0.015), (0.115, hi[2] - 0.05), (0.13, ez), (0.11, ez - 0.12), (0.16, 1.47), (0.225, 1.40), (0.21, 1.22), (0.18, 1.02), (0.21, 0.78), (0.26, 0.52), (0.31, 0.26)], (0, 0.0, 0), "=", mist, 40, 0.86, fold)
    for n in ("head", "chest", "hips"): o.vertex_groups.new(name=n)
    for v in o.data.vertices:
        a, b = K(1.46, 1.56, v.co.z), K(1.25, 0.95, v.co.z)
        for n, w in (("head", a), ("chest", (1 - a) * (1 - b)), ("hips", b)):
            if w > 0.004: o.vertex_groups[n].add([v.index], w, "REPLACE")
    ragged(o, 0.26, 0.36, 1.0, 9)
    plate(t, "arms", pick(t, "arm.L", "arm.R", "forearm.L", "forearm.R", "hand.L", "hand.R"), 0.004, mist, 2, 0.001)
    sleeves(mist, 0.34, 0.10, t, 0.14)
    for s in (1, -1): sphere(0.028, (s * 0.046, -0.105, ez + 0.005), "head", dark, (0.85, 0.5, 1.35), 14, 10)
    sphere(0.030, (0, -0.108, ez - 0.095), "head", dark, (0.8, 0.5, 1.7), 14, 10)
    for s in (1, -1): sphere(0.008, (s * 0.046, -0.121, ez + 0.003), "head", glow("ghost_eye_glow", (0.8, 1.0, 1.0), 2.0), segs=8, rings=6)
    out(t, "ghost", {"arm.L": (72, 0, 14), "forearm.L": (24, 0, 0), "arm.R": (62, 0, 16), "forearm.R": (34, 0, 0)}, 0.56, 6000, drift)


def grunt():
    t = T.Tailor("grunt"); V = t.V; m = measure(t); lo, hi, cy, hw, hd, ez, ex, ey = m
    skin, hide, iron, bone_, wood = mat("grunt_skin", (0.25, 0.4, 0.15), 0.6), mat("grunt_hide", (0.2, 0.12, 0.07), 0.8), mat("grunt_iron", (0.3, 0.3, 0.3), 0.6, 0.9), mat("grunt_tusk", (0.8, 0.75, 0.6), 0.5), mat("grunt_wood", (0.3, 0.2, 0.1), 0.8)
    o = plate(t, "flesh2", np.ones(len(V), bool), 0.0, skin, 0, 0.001)
    for v in o.data.vertices:               # broader and heavier than any man: shoulders, arms, jaw, brow
        p = v.co; g = K(1.0, 1.35, p.z) * K(1.62, 1.48, p.z)
        p.y -= 0.05 * K(1.35, 1.15, p.z) * K(0.9, 1.05, p.z) * K(0.05, -0.1, p.y)
        if p.z > ez - 0.16 and abs(p.x) < 0.14:
            jaw = K(ez - 0.04, ez - 0.10, p.z) * K(cy + 0.03, cy - 0.05, p.y); p.y -= 0.022 * jaw; p.x *= 1 + 0.22 * jaw
            p.y -= 0.014 * K(0.016, 0.0, abs(p.z - ez - 0.022)) * K(cy, cy - 0.08, p.y)
    o.data.update()
    eyes(m, (1.0, 0.75, 0.2), "grunt", 0.011, 1.2)
    for s in (1, -1):
        tube([(s * 0.026, lo[1] + 0.004, ez - 0.088, 0.008), (s * 0.032, lo[1] - 0.016, ez - 0.075, 0.008), (s * 0.033, lo[1] - 0.020, ez - 0.045, 0.002)], "head", bone_, 8, 0.008)
        tube([(s * (hw - 0.01), cy + 0.01, ez, 0.02), (s * (hw + 0.06), cy + 0.03, ez + 0.03, 0.022), (s * (hw + 0.135), cy + 0.05, ez + 0.055, 0.003)], "head", skin, 8, 0.015, ell=(0.45, 1.1))
    skirt(hide, 1.0, 0.60, 0.19, 0.25, 6, 2.0); ragged(bpy.context.scene.objects[-1], 0.60, 0.16, 4.0, 8)
    tube([(0.205 * math.sin(a), 0.01 - 0.175 * math.cos(a), 1.0, 0.026) for a in np.linspace(0, math.tau, 31)], "hips", hide, 8, 0.03, lateral=(0, 0, 1))
    sphere(0.04, (0, -0.18, 1.0), "hips", iron, (1, 0.4, 1), 12, 8)
    a = t.sk.head("arm.R")
    for i in range(2): sphere(0.125 - 0.012 * i, (a.x - 0.016 - 0.014 * i, a.y, a.z + 0.02 - 0.06 * i), "~arm.R", hide, (1, 1.05, 0.75), 18, 12)
    for i in range(3):
        c = Vector((a.x - 0.05 - 0.035 * i, a.y, a.z + 0.10 - 0.028 * i)); tube([(*c, 0.016), (*(c + Vector((-0.03 - 0.015 * i, 0, 0.065 - 0.012 * i))), 0.002)], "~arm.R", iron, 8, 0.03)
    tube([(-0.15, -0.03, 1.47, 0.02), (-0.06, -0.165, 1.33, 0.02), (0.08, -0.185, 1.18, 0.02), (0.18, -0.12, 1.05, 0.02)], "~body", hide, 8, 0.03, ell=(1.2, 0.3))
    for X in "LR": plate(t, "cuff", pick(t, "forearm." + X) & (V[:, 2] > 0.92) & (V[:, 2] < 1.05), 0.014, hide, 4)
    g = weapon(t, "R")
    tube([(g.x, g.y + 0.14, g.z, 0.018), (g.x, g.y - 0.2, g.z, 0.024), (g.x, g.y - 0.42, g.z, 0.05), (g.x, g.y - 0.62, g.z, 0.058), (g.x, g.y - 0.66, g.z, 0.03)], "hand.R", wood, 10, 0.05)
    for i in range(12):
        b = i * 2.4; c = Vector((g.x + 0.05 * math.cos(b), g.y - 0.42 - 0.017 * i, g.z + 0.05 * math.sin(b))); tube([(*c, 0.011), (*(c + Vector((math.cos(b), 0, math.sin(b))) * 0.05), 0.001)], "hand.R", iron, 6, 0.03)
    for i in range(7):                      # a strip of stiff hair
        q = i / 6; c = Vector((0, cy - hd * 0.5 + hd * 1.3 * q, hi[2] - 0.012 - 0.05 * q * q)); tube([(*c, 0.014), (*(c + Vector((0, 0.03, 0.065 - 0.02 * q))), 0.002)], "head", hide, 6, 0.03)
    out(t, "grunt", {"arm.R": (14, 0, 24), "forearm.R": (56, 0, 0), "arm.L": (10, 0, 26), "forearm.L": (36, 0, 0), "head": (-10, 0, 0), "neck": (14, 0, 0)}, 0.60, 9000, stride(24, 1.0, 18, 22, 0.17, -0.10))


def imp():
    t = T.Tailor("imp"); V = t.V; m = measure(t); lo, hi, cy, hw, hd, ez, ex, ey = m
    skin, horn, web = mat("imp_skin", (0.6, 0.1, 0.05), 0.6), mat("imp_horn", (0.3, 0.25, 0.2), 0.5), mat("imp_wing", (0.5, 0.08, 0.05), 0.6)
    o = plate(t, "flesh2", np.ones(len(V), bool), 0.0, skin, 0, 0.001)
    for v in o.data.vertices:               # a head too large for it, with a chin
        k = K(1.50, 1.58, v.co.z)
        c = Vector((0, cy, ez - 0.05)); v.co = v.co.lerp(c + (v.co - c) * 1.28, k)
        v.co.y -= 0.03 * K(ez - 0.08, ez - 0.14, v.co.z) * K(cy, cy - 0.1, v.co.y) * k
    o.data.update()
    big = lambda p: Vector((0, cy, ez - 0.05)) + (Vector(p) - Vector((0, cy, ez - 0.05))) * 1.28
    for s in (1, -1):
        e = big((s * ex, ey - 0.003, ez)); sphere(0.017, e, "head", glow("imp_eye_glow", (1.0, 0.8, 0.2), 1.4), (1.2, 0.7, 0.75), 10, 8)
        b = [big((s * 0.045, cy - 0.06, hi[2] - 0.03)) + Vector(q) for q in ((0, 0, 0), (s * 0.05, -0.02, 0.07), (s * 0.075, 0.0, 0.16), (s * 0.05, 0.03, 0.235))]
        tube([(*b[0], 0.026), (*b[1], 0.022), (*b[2], 0.014), (*b[3], 0.002)], "head", horn, 10, 0.02)
        b = big((s * hw, cy, ez)); tube([(*b, 0.022), (*(b + Vector((s * 0.07, 0.02, 0.03))), 0.022), (*(b + Vector((s * 0.15, 0.05, 0.06))), 0.002)], "head", skin, 8, 0.02, ell=(0.4, 1.1))
        # a wing: four fingers, skin between them
        root = Vector((s * 0.06, 0.10, 1.38)); tips = [Vector((s * 0.50, 0.30, 1.86)), Vector((s * 0.74, 0.34, 1.52)), Vector((s * 0.66, 0.32, 1.16)), Vector((s * 0.34, 0.24, 0.96))]; wrist = Vector((s * 0.30, 0.22, 1.72))
        tube([(*root, 0.024), (*wrist, 0.018)], "chest", skin, 8, 0.05)
        for q in tips: tube([(*wrist, 0.013), (*((wrist + q) / 2 + Vector((0, 0.03, 0.02))), 0.010), (*q, 0.003)], "chest", horn, 6, 0.05)
        bm = bmesh.new(); w = bm.verts.new(wrist); ring = []
        pts = tips + [root]
        for i, q in enumerate(pts):
            ring.append(bm.verts.new(q))
            if i < len(pts) - 1: ring.append(bm.verts.new(((q + pts[i + 1]) / 2).lerp(wrist, 0.28) + Vector((0, 0.03, 0))))
        for p_, q in zip(ring, ring[1:]): bm.faces.new((w, p_, q))
        bmesh.ops.subdivide_edges(bm, edges=bm.edges[:], cuts=2, use_grid_fill=True)
        me = bpy.data.meshes.new("web"); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new("web", me); bpy.context.scene.collection.objects.link(ob); tag(ob, "chest", web); D._solid(ob, 0.006)
    hide = mat("imp_leather", (0.2, 0.12, 0.07), 0.8)
    ragged(skirt(hide, 1.02, 0.72, 0.15, 0.19, 6, 1.0), 0.72, 0.14, 2.0, 7)
    tube([(0.158 * math.sin(a), 0.01 - 0.135 * math.cos(a), 1.02, 0.018) for a in np.linspace(0, math.tau, 31)], "hips", hide, 8, 0.03, lateral=(0, 0, 1))
    tail = [(0.05 * math.sin(i * 0.6), 0.10 + 0.052 * i, 0.98 - 0.16 * math.sin(i * 0.28) * i * 0.35, 0.026 * (1 - i / 13) + 0.005) for i in range(11)]
    tube(tail, "hips", skin, 8, 0.03); q = Vector(tail[-1][:3]); extrude([(0, -0.05), (0.10, 0), (0, 0.05), (0.025, 0)], q, (0, 1, 0.5), (1, 0, 0), 0.016, "hips", horn)
    g = weapon(t, "R"); n0 = set(bpy.context.scene.objects)
    flame((0, 0, 0), "hand.R", 0.26, glow("imp_torch_core_glow", (1.0, 0.75, 0.3), 2.0), glow("imp_torch_glow", (1.0, 0.35, 0.05), 1.1))
    for ob in set(bpy.context.scene.objects) - n0: ob.data.transform(Matrix.Translation(g + Vector((0, -0.03, 0))) @ Vector((0, 0, 1)).rotation_difference(Vector((0, -1, 0))).to_matrix().to_4x4())
    out(t, "imp", {"arm.R": (20, 0, 30), "forearm.R": (84, 0, 0), "arm.L": (24, 0, 26), "forearm.L": (60, 0, 0), "neck": (10, 0, 0), "head": (-12, 0, 0)}, 0.47, 8000, stride(18, 1.1, 22, 20, 0.14, -0.12))


def robed(t, kind, cloth, hem, wide, rag, hood_mat):
    V = t.V; lo, hi, cy, hw, hd, ez, ex, ey = measure(t)
    plate(t, "bodice", pick(t, "chest", "spine", "hips", "clavicle.L", "clavicle.R", "arm.L", "arm.R", "forearm.L", "forearm.R", "neck") & (V[:, 2] > 0.95), 0.030, cloth, 10, 0.002)
    o = skirt(cloth, 1.12, hem, 0.17, wide, 10, 2.5)
    if rag: ragged(o, hem, rag, 3.0)
    sleeves(cloth, 0.36, 0.13, t, rag * 0.5)
    D._shell((0, cy + 0.016, ez + 0.006), (hw + 0.045, hd + 0.050, hi[2] - ez + 0.055), hood_mat, lambda d: max(0.66 + d.y, abs(d.x) * 1.1 - 0.50 if d.y < 0 else 1, d.z - 0.66) if d.z > -0.9 else -1, thick=0.010)
    for v in bpy.context.view_layer.objects.active.data.vertices:      # the point of the hood, falling back
        k = K(ez + 0.04, hi[2] + 0.06, v.co.z); v.co.z += 0.10 * k ** 2; v.co.y += 0.05 * k ** 2
    lathe([(0.10, 0.0), (0.13, -0.02), (0.19, -0.06), (0.245, -0.14), (0.265, -0.24)], (0, 0.008, 1.57), "chest", cloth, 40, 0.84, lambda a, k: 1 + 0.06 * k * math.sin(a * 9 + 1.2 * math.sin(a * 2)))


def sorcerer():
    t = T.Tailor("sorcerer"); m = measure(t); lo, hi, cy, hw, hd, ez, ex, ey = m
    cloth, gold, dark, wood = mat("sorcerer_robe", (0.25, 0.08, 0.4), 0.8), mat("sorcerer_trim", (0.9, 0.65, 0.2), 0.3, 0.9), mat("sorcerer_hood_dark", (0.0, 0.0, 0.0), 1.0), mat("sorcerer_wood", (0.3, 0.2, 0.1), 0.8)
    robed(t, "sorcerer", cloth, 0.05, 0.32, 0.0, cloth)
    sphere(0.1, (0, cy, ez - 0.02), "head", dark, (hw / 0.1 + 0.15, hd / 0.1 + 0.1, 1.35), 20, 14)
    for s in (1, -1): sphere(0.015, (s * 0.034, cy - hd - 0.012, ez), "head", glow("sorcerer_eye_glow", (0.9, 0.35, 1.0), 2.0), (1.3, 0.6, 0.6), 10, 8)
    t.b.mesh("hands", t.hand, mat("sorcerer_skin", (0.6, 0.5, 0.45), 0.6))
    tube([(0.222 * math.sin(a), 0.005 - 0.205 * math.cos(a), 1.06, 0.028) for a in np.linspace(0, math.tau, 31)], "~body", gold, 8, 0.03, ell=(1.3, 0.5), lateral=(0, 0, 1))
    g = weapon(t, "R")
    tube([(g.x, g.y + 0.6 - 0.12 * i, g.z + 0.008 * math.sin(i * 2), 0.016) for i in range(11)] + [(g.x, g.y - 0.72, g.z + 0.03, 0.014), (g.x, g.y - 0.80, g.z + 0.10, 0.012), (g.x, g.y - 0.77, g.z + 0.17, 0.010), (g.x, g.y - 0.69, g.z + 0.17, 0.005)], "hand.R", wood, 8, 0.03)
    sphere(0.035, (g.x, g.y - 0.73, g.z + 0.10), "hand.R", glow("sorcerer_rune_glow", (0.8, 0.25, 1.0), 1.6), (1, 1, 1), 10, 8)
    out(t, "sorcerer", {"arm.R": (20, 0, 16), "forearm.R": (62, 0, 0), "arm.L": (46, 0, 20), "forearm.L": (50, 0, 0)}, 0.61, 9000, stride(26, 0.8, 8, 6, 0.11))


def skull(t, m, bone_, dark, light):
    lo, hi, cy, hw, hd, ez, ex, ey = m
    o = t.b.mesh("skull", t.head, bone_)
    for v in o.data.vertices:               # flesh gone: sunken cheeks, no nose, no ears
        p = v.co; f = K(cy + 0.01, cy - 0.05, p.y)
        p.x *= 1 - 0.20 * f * K(0.05, 0.0, abs(p.z - ez + 0.065)) ; p.x = max(-hw * 0.86, min(hw * 0.86, p.x))
        if p.y < lo[1] + 0.020 and ez - 0.06 < p.z < ez + 0.01: p.y = lo[1] + 0.022
    o.data.update()
    for s in (1, -1):
        sphere(0.021, (s * ex, ey + 0.004, ez), "head", dark, (1.1, 0.7, 1.0), 14, 10); sphere(0.007, (s * ex, ey - 0.011, ez), "head", light, segs=8, rings=6)
        tube([(s * 0.005, lo[1] + 0.018, ez - 0.026, 0.005), (s * 0.010, lo[1] + 0.020, ez - 0.046, 0.007)], "head", dark, 6, 0.01)
    for i in range(9): box((0.0075, 0.008, 0.02), ((i - 4) * 0.0085, lo[1] + 0.016 + 0.0009 * (i - 4) ** 2, ez - 0.074), "head", bone_, bevel=0.002)
    box((0.085, 0.006, 0.0035), (0, lo[1] + 0.016, ez - 0.074), "head", dark)


def skeleton():
    """Bone by bone along the rig, every one a little thicker than life so it reads from above."""
    t = T.Tailor("skeleton"); m = measure(t); lo, hi, cy, hw, hd, ez, ex, ey = m; J = t.sk
    bone_, dark, rag, rust, wood = mat("skeleton_bone", (0.8, 0.75, 0.62), 0.6), mat("skeleton_dark", (0.0, 0.0, 0.0), 1.0), mat("skeleton_rag", (0.25, 0.17, 0.1), 0.9), mat("skeleton_rust", (0.35, 0.2, 0.12), 0.8, 0.6), mat("skeleton_wood", (0.3, 0.2, 0.1), 0.8)
    def long(a, b, r, name, off=(0, 0, 0)):        # a shaft with a knuckle at each end
        a, b = Vector(a) + Vector(off), Vector(b) + Vector(off)
        tube([(*a.lerp(b, q), r * k) for q, k in ((0.0, 0.9), (0.04, 1.7), (0.13, 1.25), (0.3, 0.85), (0.6, 0.8), (0.86, 1.2), (0.96, 1.65), (1.0, 0.9))], name, bone_, 8, 0.02)
    sphere(0.1, (0, cy + 0.012, ez + 0.012), "head", bone_, (hw * 8.6, hd * 8.4, 0.92), 18, 12); sphere(0.03, (0, cy - 0.01, ez - 0.075), "head", dark, (1.1, 1.5, 0.9), 12, 8)
    skull(t, m, bone_, dark, glow("skeleton_eye_glow", (1.0, 0.45, 0.15), 2.0))
    for X in "LR":
        s = 1 if X == "L" else -1
        long(J.head("arm." + X), J.tail("arm." + X), 0.020, "arm." + X)
        long(J.head("forearm." + X), J.tail("forearm." + X), 0.012, "forearm." + X, (0, 0.014, 0)); long(J.head("forearm." + X), J.tail("forearm." + X), 0.012, "forearm." + X, (0, -0.014, 0))
        long(J.head("thigh." + X), J.tail("thigh." + X), 0.027, "thigh." + X)
        long(J.head("shin." + X), J.tail("shin." + X), 0.022, "shin." + X); long(J.head("shin." + X), J.tail("shin." + X), 0.010, "shin." + X, (s * 0.030, 0.008, 0))
        sphere(0.030, J.head("shin." + X) + Vector((0, -0.028, 0)), "shin." + X, bone_, (1, 0.6, 1.1), 10, 8)
        f = J.head("foot." + X); sphere(0.030, (f.x, f.y + 0.035, 0.032), "foot." + X, bone_, (0.9, 1.2, 1), 10, 8)
        for i in range(5):
            x = f.x + s * (i - 2) * 0.014; L = 0.155 - 0.012 * i
            tube([(f.x + s * (i - 2) * 0.006, f.y + 0.01, 0.055, 0.012), (x, f.y - L * 0.55, 0.030, 0.010), (x * 1.0 + s * (i - 2) * 0.004, f.y - L, 0.014, 0.006)], "foot." + X, bone_, 6, 0.02)
        a = J.head("arm." + X); tube([(s * 0.012, -0.075, 1.425, 0.012), (s * 0.09, -0.085, 1.455, 0.010), (a.x, a.y - 0.01, a.z + 0.03, 0.014)], "chest", bone_, 8, 0.02)
        extrude([(0, 0.085), (0.075, 0.06), (0.03, -0.09), (0.005, -0.08)], Vector((s * 0.065, 0.105, 1.35)), (s, 0.12, 0), (0, 0, 1), 0.012, "chest", bone_)
        for i in range(8):                          # ribs: from the spine round to the breastbone
            z = 1.415 - 0.040 * i; wide = 0.085 + 0.055 * math.sin(min(1.0, (i + 1) / 5) * math.pi / 2) - 0.012 * max(0, i - 5); far = 1.0 if i < 6 else 0.62
            tube([(s * wide * math.sin(a_), 0.005 + 0.098 * math.cos(a_), z + 0.012 - 0.050 * (a_ / math.pi), 0.0095) for a_ in np.linspace(0.12, math.pi * far - 0.1, 12)], "chest" if i < 6 else "spine", bone_, 6, 0.03, ell=(1.3, 0.8), lateral=(0, 0, 1))
        tube([(s * 0.03, 0.07, 1.02, 0.022), (s * 0.10, 0.04, 1.045, 0.024), (s * 0.135, -0.02, 1.01, 0.020), (s * 0.10, -0.055, 0.945, 0.020), (s * 0.02, -0.075, 0.90, 0.018)], "hips", bone_, 8, 0.03, ell=(1.5, 0.7))
    tube([(0, -0.092, 1.41, 0.018), (0, -0.100, 1.30, 0.016), (0, -0.096, 1.19, 0.010)], "chest", bone_, 8, 0.03, ell=(1.3, 0.5))
    n = 17
    for i in range(n):                              # the spine, vertebra by vertebra
        q = i / (n - 1); z = 0.98 + 0.60 * q; y = 0.075 + 0.020 * math.sin(q * math.tau) - 0.045 * K(0.75, 1.0, q); g = "hips" if z < 1.04 else "spine" if z < 1.20 else "chest" if z < 1.47 else "neck"
        sphere(0.024 - 0.006 * q, (0, y, z), g, bone_, (1.15, 0.95, 0.98), 10, 6); tube([(0, y + 0.01, z, 0.008), (0, y + 0.045, z - 0.012, 0.005)], g, bone_, 5, 0.03)
    t.b.mesh("hands", t.hand, bone_)
    ragged(skirt(rag, 1.0, 0.62, 0.155, 0.20, 7, 1.5), 0.62, 0.22, 5.0, 7)
    tube([(0.162 * math.sin(a), 0.01 - 0.14 * math.cos(a), 0.995, 0.020) for a in np.linspace(0, math.tau, 31)], "hips", rag, 8, 0.03, lateral=(0, 0, 1))
    for v in lathe([(hw + 0.055, ez + 0.030), (hw + 0.030, ez + 0.045), (hw + 0.022, ez + 0.075), (hw * 0.75, hi[2] + 0.012), (0.012, hi[2] + 0.035), (0.010, hi[2] + 0.060), (0.001, hi[2] + 0.064)], (0, 0, 0), "head", rust, 28, (hd + 0.02) / (hw + 0.02)).data.vertices: v.co.y += cy + 0.012
    g = weapon(t, "L"); bow = lambda q: (g.x, g.y + 0.56 * q, g.z + 0.17 * q * q)
    tube([(*bow(q), 0.016 - 0.009 * abs(q)) for q in np.linspace(-1, 1, 15)], "hand.L", wood, 8, 0.03)
    tube([(*bow(-1), 0.003), (*bow(1), 0.003)], "hand.L", rag, 5, 0.03)
    out(t, "skeleton", {"arm.L": (48, 0, 22), "forearm.L": (20, 0, 0), "arm.R": (26, 0, 22), "forearm.R": (70, 0, 0), "head": (-4, 0, 0), "neck": (6, 0, 0)}, 0.60, 11000, stride(24, 1.0, 8, 12, 0.10, -0.05))


def deathshade():
    t = T.Tailor("deathshade"); m = measure(t); lo, hi, cy, hw, hd, ez, ex, ey = m
    cloth, dark, bone_, iron = mat("deathshade_robe", (0.03, 0.02, 0.04), 0.9), mat("deathshade_dark", (0.0, 0.0, 0.0), 1.0), mat("deathshade_bone", (0.75, 0.7, 0.6), 0.5), mat("deathshade_iron", (0.3, 0.3, 0.33), 0.5, 0.9)
    robed(t, "deathshade", cloth, 0.03, 0.36, 0.34, cloth)
    skull(t, m, bone_, dark, glow("deathshade_eye_glow", (0.6, 1.0, 0.7), 2.5))
    top = hi[2] + 0.022
    tube([((hw + 0.055) * math.sin(a), cy + 0.016 - (hd + 0.060) * math.cos(a), top - 0.03, 0.015) for a in np.linspace(0, math.tau, 33)], "head", iron, 8, 0.02, ell=(1.5, 0.5), lateral=(0, 0, 1))
    for i in range(9):
        a = math.tau * i / 9; c = Vector(((hw + 0.055) * math.sin(a), cy + 0.016 - (hd + 0.060) * math.cos(a), top - 0.03)); h = 0.13 if i % 2 == 0 else 0.085
        tube([(*c, 0.015), (c.x * 1.12, cy + (c.y - cy) * 1.12, c.z + h * 0.6, 0.010), (c.x * 1.16, cy + (c.y - cy) * 1.16, c.z + h, 0.001)], "head", iron, 6, 0.03)
    for X in "LR":                          # long hands of bone: each finger knuckle by knuckle
        h, w = t.sk.head("hand." + X), t.sk.tail("hand." + X); d = (w - h).normalized(); s = 1 if X == "L" else -1
        tube([(*(h - d * 0.06), 0.014), (*(h + d * 0.02), 0.020), (*(h + d * 0.07), 0.024)], "hand." + X, bone_, 8, 0.02, ell=(1.3, 0.6), lateral=(0, 1, 0))
        for i in range(5):
            y = -0.032 + 0.016 * i; a = h + d * 0.07 + Vector((0, y, 0)); L = 0.15 - 0.014 * abs(i - 2.4) * 2
            b = a + d * L * 0.5 + Vector((0, y * 0.8, 0)); c = a + d * L + Vector((-s * 0.045, y * 1.3, 0))
            tube([(*a, 0.010), (*((a + b) / 2), 0.006), (*b, 0.010), (*((b + c) / 2), 0.0055), (*c, 0.002)], "hand." + X, bone_, 6, 0.012)
    out(t, "deathshade", {"arm.R": (58, 0, 22), "forearm.R": (44, 0, 0), "arm.L": (44, 0, 26), "forearm.L": (58, 0, 0)}, 0.72, 11000, drift)


if __name__ == "__main__":
    for k, f in {"ghost": ghost, "grunt": grunt, "imp": imp, "skeleton": skeleton, "sorcerer": sorcerer, "deathshade": deathshade}.items():
        if not WANT or k in WANT:
            clear()
            f()
