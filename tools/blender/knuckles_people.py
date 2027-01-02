"""Neon Knuckles' people on real bodies (mh_body.py, MakeHuman, CC0), dressed by Ingot Run's tailor (ingot_people.py):
  hero_a   a denim waistcoat over a white T-shirt, jeans, white trainers, a brown quiff
  hero_b   a red waistcoat over a black T-shirt, black jeans, a headband, black spikes
  thug     a leather bomber, work trousers, a red cap
  knifer   a hooded top, the hood up, a scarf over the mouth
  bruiser  bare arms, a vest, braces, a bald head, a beard
  boss     a long leather coat over a red shirt, dark glasses, a gold chain, hair combed back
The moves are those of knuckles_fighters.py (same rig, names and timing). UV2 is the cloth's resting place (metres x 3), so
scans stay put on a moving body; on skin it is (beard, red) for shaders/skin.gdshader. Deterministic; output CC BY-SA 4.0.
Run: MH_SRC=... blender -b --factory-startup -P tools/blender/knuckles_people.py -- <models dir> [names]"""
import bpy, math, os, sys
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from humanoid import *
import fourtorches_heroes as H
import ingot_people as T
import frostpeak_dress as D
import knuckles_fighters as F

OUT, WANT, K = T.OUT, T.WANT, T.K
YM, OM, AM = "caucasian-male-young", "caucasian-male-old", "african-male-young"
LEAN, FIT, HEAVY = "universal-male-young-averagemuscle-averageweight", "universal-male-young-maxmuscle-averageweight", "universal-male-young-averagemuscle-maxweight"
T.BUILD.update({"hero_a": ({YM: 1.0, FIT: 0.75}, "shirt"), "hero_b": ({YM: 0.75, OM: 0.25, FIT: 0.85}, "shirt"),
                "thug": ({YM: 0.5, OM: 0.5, LEAN: 0.6, HEAVY: 0.3}, "tunic"), "knifer": ({AM: 1.0, LEAN: 0.9}, "tunic"),
                "bruiser": ({OM: 0.6, YM: 0.4, FIT: 1.0, HEAVY: 0.75}, "shirt"), "boss": ({OM: 0.8, YM: 0.2, FIT: 0.6}, "tunic")})
SCALE = {"bruiser": 1.16, "boss": 1.08, "knifer": 0.97}
TRIANGLES = 24000
_body = T.mh_body.Body
T.mh_body.Body = lambda sk, targets, **k: _body(sk, targets, curl=(92, 108, 74), thumb=0.9, across_palm=(-1.0, 0.25))       # fists


def rest_uv(o):
    """UV2: each face laid flat from where it rests; skin keeps its own. Scans the leather, denim and cotton lie on."""
    T.cut_threads(o)
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    m = o.modifiers.new("less", "DECIMATE"); m.ratio = min(1.0, TRIANGLES / n)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_move_to_index(modifier="less", index=0)
    bpy.ops.object.modifier_apply(modifier="less")
    me = o.data; skin = {i for i, m in enumerate(me.materials) if m and m.name.endswith("_skin")}
    old = me.uv_layers.get("UV2"); kept = {}
    if old:
        for p in me.polygons:
            if p.material_index in skin:
                for l in p.loop_indices: kept[l] = tuple(old.data[l].uv)
    while len(me.uv_layers) > 1: me.uv_layers.remove(me.uv_layers[-1])
    u = me.uv_layers.new(name="UV2").data
    for p in me.polygons:
        a = [abs(x) for x in p.normal]; ax = a.index(max(a)); i, j = [(1, 2), (0, 2), (0, 1)][ax]
        for l in p.loop_indices:
            c = me.vertices[me.loops[l].vertex_index].co
            u[l].uv = kept.get(l, (c[i] * 3, c[j] * 3))


def save(t, kind):
    t.finish()
    for m in list(bpy.data.materials):
        if not m.name.startswith(kind): m.name = kind + "_" + m.name
    rig_export(kind, OUT, F.actions(), SCALE.get(kind, 1.0), skeleton=t.sk, fps=F.FPS, on_mesh=rest_uv)


def girdle(t, name, z, r, material, lift=0.004, ell=(2.6, 0.5)):
    """A belt or a rib round the trunk alone: the arms hanging beside it are left out."""
    o = bpy.data.objects[name]; me = o.data; V = [v.co.copy() for v in me.vertices]
    F_ = [tuple(p.vertices) for p in me.polygons if all(abs(V[i].x) < 0.205 for i in p.vertices)]
    return t.around(BVHTree.FromPolygons(V, F_), z, r, material, lift, ell=ell)


def sheet(f, n, m, bone, material, thick=0.004):
    """A sheet of cloth or card: f(u, v), both 0 to 1."""
    import bmesh
    bm = bmesh.new(); g = [[bm.verts.new(f(i / n, j / m)) for i in range(n + 1)] for j in range(m + 1)]
    for j in range(m):
        for i in range(n): bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("sheet"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("sheet", me); bpy.context.scene.collection.objects.link(o)
    tag(o, bone, material); D._solid(o, thick); return o


def jacket(t, cloth, hem, loose, more):
    """A coat whose sleeves are made apart, each let fall on its own arm: nothing to tear when a fist goes out."""
    o = t.coat("tunic", 1.275, hem, loose, more); V = t.V; c = o.data.materials[0]
    for X in "LR":
        s = t.b.mesh("sleeve", np.isin(t.bone, ["arm." + X, "forearm." + X, "clavicle." + X]) & (np.abs(V[:, 0]) > 0.13) & (V[:, 2] > 0.86), c)
        D._soften(s, 5); t.finer(s); D._swell(s, lambda p: loose * 0.85 + 0.005 * noise.noise(p * 11 + t.seed))
        t.drape(s, lambda p: max(K(1.33, 1.40, p.z), K(0.97, 0.93, p.z)), more * 0.9, 22)
        D._cut(s, lambda p: p.z - 0.90); D._hem(s, 0.007, c, "~arm." + X, lambda p: p.z < 0.95)
    H.repaint(cloth, "tunic"); return o


def face(t, hair, bare):
    """The head, and the arms as far up as they are bare."""
    t.kind = "runner"; was = t.elbow; t.elbow = bare - 0.08
    t.face(hair); t.elbow = was


def trainers(t, kind, high, upper, sole):
    D.BOOT[kind] = high
    D.boots(t.b, t.sk, kind, mat(kind + "_" + upper, (0.8, 0.8, 0.8), 0.5), mat(kind + "_" + sole, (0.8, 0.8, 0.8), 0.8), mat(kind + "_lace", (0.7, 0.7, 0.7), 0.9))


def waistcoat(t, s, name, gap):
    """Denim or leather over the T-shirt, sleeveless, hanging open."""
    c = mat(name, (0.3, 0.3, 0.3), 0.8)
    w = s.copy(); w.data = s.data.copy(); w.name = w.data.name = "waistcoat"; bpy.context.scene.collection.objects.link(w)
    w.data.materials.clear(); w.data.materials.append(c)
    D._soften(w, 14, lambda p: True)
    D._swell(w, lambda p: 0.022 + 0.014 * K(1.09, 1.0, p.z))
    arm = t.arms_apart(w)
    def cut(p):
        front = abs(p.x) - gap - 0.20 * max(p.z - 1.10, 0.0) - 0.05 * K(1.05, 0.93, p.z) if p.y < 0.0 else 1.0
        side = 0.168 + 0.05 * K(1.30, 1.225, p.z) ** 2 - abs(p.x) if p.z > 1.17 else 1.0
        return min(p.z - 0.955, front, side, math.hypot(p.x, p.y - 0.005) - 0.092)
    D._cut(w, lambda p: -1.0 if arm(p) or (p.z > 1.2 and abs(p.x) > 0.20) else 1.0)
    w = T.tailored(w, bpy.data.objects["trousers"], c, cut, t.f)
    tree = BVHTree.FromObject(w, bpy.context.evaluated_depsgraph_get())
    for v in s.data.vertices:                    # the shirt stays inside it
        if abs(v.co.x) < 0.2 and 0.95 < v.co.z < 1.46 and not arm(v.co) and cut(v.co) > -0.01:
            hit, n, _, d = tree.find_nearest(v.co)
            if hit is not None and d < 0.05:
                o = Vector((0, 0.01, 0)); a = Vector((v.co.x, v.co.y, 0)) - o; h = Vector((hit.x, hit.y, 0)) - o
                if a.length > h.length - 0.010:
                    q = h * max(1 - 0.012 / max(h.length, 0.02), 0.5) + o; v.co = Vector((q.x, q.y, v.co.z))
    s.data.update()
    metal = mat("steel", (0.6, 0.6, 0.6), 0.3, 1.0)
    for sg in (1, -1):
        for i in range(5):                       # studs down both edges
            z = 1.0 + 0.055 * i; h = tree.ray_cast(Vector((sg * (gap + 0.022 + 0.05 * K(1.05, 0.93, z) + 0.20 * max(z - 1.10, 0)), -0.6, z)), Vector((0, 1, 0)))
            if h[0]: sphere(0.007, (h[0].x, h[0].y - 0.002, z), "~body", metal, (1, 0.5, 1), 10, 6)
        pts = []                                 # a chest pocket's flap
        for i in range(9):
            x = sg * (0.072 + 0.06 * i / 8); h = tree.ray_cast(Vector((x, -0.6, 1.285)), Vector((0, 1, 0)))
            if h[0]: pts.append((x, h[0].y - 0.002, 1.285, 0.012))
        if len(pts) > 3: tube(pts, "~body", c, 6, 0.01, ell=(1.2, 0.3), lateral=(0, 0, 1))
    return w


def locks(t, hair, n, flow, long, lift, front=-0.30, seed=1.0, r=0.0085):
    """Hair, lock by lock: each grows from the scalp and lies the way flow(d) says."""
    c = Vector((0, t.cy + 0.006, t.ez + 0.01)); ax = Vector((t.hw + 0.001, t.hd + 0.002, t.hi[2] - t.ez - 0.008))
    g = math.pi * (3 - math.sqrt(5)); k = 0
    for i in range(n * 3):
        z = 1 - 1.15 * (i + 0.5) / (n * 3); q = math.sqrt(max(1 - z * z, 0)); d = Vector((q * math.cos(i * g), q * math.sin(i * g), z))
        line = 0.34 if d.y < front else 0.34 - 0.62 * K(front, 0.35, d.y)      # the hairline: brow, temples, nape
        if d.z < line: continue
        k += 1; p = c + Vector((d.x * ax.x, d.y * ax.y, d.z * ax.z)); nrm = Vector((d.x / ax.x, d.y / ax.y, d.z / ax.z)).normalized()
        f = Vector(flow(d)); f = (f - nrm * f.dot(nrm)).normalized(); w = 0.8 + 0.4 * abs(noise.noise(d * 3 + Vector((seed, 0, 0)))) * 2
        L = long(d) * w; U = lift(d); side = nrm.cross(f) * 0.010 * math.sin(i * 2.7)
        tube([(*(p - nrm * 0.006), r), (*(p + nrm * (0.55 * U + 0.002) + f * L * 0.28), r * 1.1), (*(p + nrm * (U + 0.001) + f * L * 0.65 + side), r * 0.85), (*(p + nrm * (0.75 * U - 0.002 - 0.10 * L) + f * L + side * 1.6), 0.0014)], "head", hair, 5, 0.016, ell=(1.3, 0.55))
    print("locks", k)


def tape(t, X, material, lo, hi, swell=0.004):
    """Bandage or a wristband round a forearm."""
    V = t.V; H.plate(t, "tape", np.isin(t.bone, ["forearm." + X]) & (V[:, 2] > lo) & (V[:, 2] < hi), swell, material, 4, 0.003)


def jeans(t, name, hem=0.10):
    o = t.trousers("trousers", hem, 0.020, "tucked"); H.repaint(name, "trousers"); return o


def belt(t):
    tt = BVHTree.FromObject(bpy.data.objects["trousers"], bpy.context.evaluated_depsgraph_get())
    t.around(tt, 1.03, 0.015, mat("leather_dark", (0.06, 0.05, 0.04), 0.5), 0.004)
    h = tt.ray_cast(Vector((0, -0.6, 1.03)), Vector((0, 1, 0)))
    if h[0]: box((0.055, 0.012, 0.042), (0, h[0].y - 0.014, 1.03), "~body", mat("steel", (0.6, 0.6, 0.6), 0.3, 1.0), bevel=0.005)


def hero(kind, shirt, over, legs):
    t = T.Tailor(kind)
    s = t.coat("shirt", 1.275, 1.0, 0.012, 0.08); jeans(t, kind + "_" + legs)
    waistcoat(t, s, kind + "_" + over, 0.045)
    H.repaint(kind + "_" + shirt, "shirt"); belt(t)
    V = t.V; ct = mat(kind + "_" + shirt, (0.5, 0.5, 0.5), 0.9)
    for X in "LR":                               # short sleeves, a little wide, with a turned hem
        o = t.b.mesh("sleeve", np.isin(t.bone, ["arm." + X, "clavicle." + X]) & (V[:, 2] > 1.15) & (np.abs(V[:, 0]) > 0.13), ct)
        D._soften(o, 5); t.finer(o); D._swell(o, lambda p: 0.013 + 0.014 * K(1.34, 1.20, p.z) + 0.004 * noise.noise(p * 14))
        D._cut(o, lambda p: p.z - 1.195); D._hem(o, 0.004, ct, "~arm." + X, lambda p: p.z < 1.22)
    t.b.mesh("lining", np.isin(t.bone, ["clavicle.L", "clavicle.R", "chest", "spine"]) & (V[:, 2] > 1.0) & (V[:, 2] < 1.43), mat(kind + "_" + shirt, (0.5, 0.5, 0.5), 0.9))
    trainers(t, kind, 0.15, "white" if kind == "hero_a" else "red_trainer", "rubber_white")
    return t


def hero_a():
    t = hero("hero_a", "cotton_white", "denim_blue", "denim_dark")
    hair = mat("hair_brown", (0.2, 0.1, 0.05), 0.6); face(t, hair, 1.25)
    for X in "LR": tape(t, X, mat("leather_dark", (0.06, 0.05, 0.04), 0.5), 0.90, 0.965)
    brow = lambda d: K(-0.1, -0.75, d.y) * K(0.1, 0.5, d.z)
    locks(t, hair, 330, lambda d: (d.x * 0.35 + 0.12, 1.0, 0.15 * brow(d) - 0.45 * K(0.2, 0.8, d.y)), lambda d: 0.060 + 0.035 * brow(d), lambda d: 0.004 + 0.030 * brow(d), seed=2.0)
    save(t, "hero_a")


def hero_b():
    t = hero("hero_b", "cotton_black", "red_leather", "denim_black")
    hair = mat("hair_black", (0.03, 0.02, 0.02), 0.6); face(t, hair, 1.25)
    for X in "LR": tape(t, X, mat("gauze", (0.7, 0.65, 0.55), 0.9), 0.80, 0.985)
    up = lambda d: K(0.2, 0.8, d.z)
    locks(t, hair, 300, lambda d: (d.x * 0.8 + 0.2 * math.sin(d.y * 9), 0.7 + d.y * 0.4, -0.5 * K(0.0, 0.7, d.y)), lambda d: 0.055 + 0.01 * up(d), lambda d: 0.006 + 0.024 * up(d), seed=5.0)
    red = mat("red_cloth", (0.7, 0.05, 0.05), 0.9)
    ring = [((t.hw + 0.010) * math.sin(a), t.cy + 0.004 - (t.hd + 0.012) * math.cos(a), t.ez + 0.058 - 0.012 * math.cos(a) * -1, 0.016) for a in np.linspace(0, math.tau, 41)]
    tube(ring, "head", red, 8, 0.012, ell=(1.25, 0.35), lateral=(0, 0, 1))
    y = t.cy + t.hd + 0.016; z = t.ez + 0.046
    sphere(0.016, (0.012, y, z), "head", red, (1, 0.8, 1), 12, 8)
    for sg in (1, -1): tube([(0.012, y, z, 0.006), (0.012 + 0.03 * sg, y + 0.035, z - 0.05, 0.017), (0.012 + 0.045 * sg, y + 0.03, z - 0.13 - 0.03 * (sg > 0), 0.018)], "head", red, 8, 0.015, ell=(1.2, 0.2))
    save(t, "hero_b")


def thug():
    t = T.Tailor("thug"); kind = "thug"
    jacket(t, "thug_leather_brown", 0.965, 0.022, 0.08)
    t.trousers("slacks", 0.10, 0.026, ""); H.repaint("thug_work", "slacks")
    tree = BVHTree.FromObject(bpy.data.objects["tunic"], bpy.context.evaluated_depsgraph_get())
    rib = mat("rib", (0.1, 0.1, 0.1), 0.9); girdle(t, "tunic", 0.985, 0.022, rib, -0.006, (1.9, 0.35))
    zip_ = []
    for i in range(22):
        z = 0.97 + 0.47 * i / 21; h = tree.ray_cast(Vector((0, -0.6, z)), Vector((0, 1, 0)))
        if h[0]: zip_.append((0, h[0].y - 0.001, z, 0.006))
    if len(zip_) > 4: tube(zip_, "~body", mat("steel", (0.6, 0.6, 0.6), 0.3, 1.0), 6, 0.02, ell=(1.0, 0.5))
    H.lathe([(0.088, -0.03), (0.098, 0.0), (0.100, 0.035), (0.096, 0.055), (0.088, 0.045), (0.084, 0.0)], (0, 0.012, 1.475), "chest", rib, 40, 0.9)
    trainers(t, kind, 0.22, "leather_dark", "sole")
    hair = mat("hair_dark", (0.06, 0.04, 0.03), 0.8); t.face(hair)
    cap = mat("red_cap", (0.7, 0.06, 0.05), 0.9); ez, cy, hw, hd = t.ez, t.cy, t.hw, t.hd
    D._shell((0, cy + 0.004, ez + 0.03), (hw + 0.013, hd + 0.015, t.hi[2] - ez - 0.012), cap, lambda d: d.z - 0.0, thick=0.004)
    tube([((hw + 0.015) * math.sin(a), cy + 0.004 - (hd + 0.017) * math.cos(a), ez + 0.034, 0.008) for a in np.linspace(0, math.tau, 37)], "head", cap, 8, 0.012, ell=(1.5, 0.4), lateral=(0, 0, 1))
    def peak(u, v):                             # bent down at its sides
        a = (u - 0.5) * 2.1; k = v * (0.085 * math.cos(a * 0.85) ** 0.6)
        return ((hw + 0.010) * math.sin(a) * (1 + 0.10 * v), cy + 0.004 - (hd + 0.012) * math.cos(a) - k, ez + 0.036 - 0.014 * v - 0.030 * (a / 1.05) ** 2 * (0.3 + 0.7 * v))
    sheet(peak, 20, 7, "head", cap, 0.005)
    sphere(0.008, (0, cy, t.hi[2] + 0.018), "head", cap, (1, 1, 0.6), 10, 6)
    save(t, kind)


def knifer():
    t = T.Tailor("knifer"); kind = "knifer"
    jacket(t, "knifer_fleece", 0.93, 0.024, 0.09)
    t.trousers("slacks", 0.10, 0.016, ""); H.repaint("knifer_denim_black", "slacks")
    fleece = mat("knifer_fleece", (0.3, 0.3, 0.3), 0.9); ez, hair = 0, mat("hair_black", (0.03, 0.02, 0.02), 0.8)
    t.face(hair); ez, cy, hw, hd, hi = t.ez, t.cy, t.hw, t.hd, t.hi
    D._shell((0, cy + 0.016, ez + 0.006), (hw + 0.036, hd + 0.040, hi[2] - ez + 0.032), fleece, lambda d: max(0.50 + d.y, abs(d.x) * 1.10 - 0.58 if d.y < 0 else 1, d.z - 0.66) if d.z > -0.9 else -1, thick=0.012)
    H.lathe([(0.100, 0.055), (0.118, 0.02), (0.135, -0.01), (0.155, -0.045), (0.165, -0.075)], (0, 0.014, 1.535), "chest", fleece, 48, 0.86, lambda a, k: 1 + 0.045 * (1 - k) * math.sin(a * 7 + 1.2 * math.sin(a * 2)))
    for sg in (1, -1):
        tube([(sg * 0.035, -0.115, 1.50, 0.004), (sg * 0.045, -0.145, 1.42, 0.004), (sg * 0.043, -0.150, 1.32 - 0.02 * sg, 0.004), (sg * 0.043, -0.150, 1.30 - 0.02 * sg, 0.007)], "chest", mat("cotton_white", (0.8, 0.8, 0.8), 0.9), 6, 0.02)
    scarf = mat("red_scarf", (0.4, 0.05, 0.05), 0.9)
    D._shell((0, cy - 0.004, ez - 0.055), (hw + 0.006, hd + 0.014, 0.088), scarf, lambda d: min(0.30 - d.z - 0.25 * max(-d.y, 0) ** 3 + 0.25, 0.25 - d.y), thick=0.004)
    trainers(t, kind, 0.15, "white", "rubber_white")
    save(t, kind)


def bruiser():
    t = T.Tailor("bruiser"); kind = "bruiser"; V, bone = t.V, t.bone
    vest = mat("bruiser_cotton_white", (0.8, 0.8, 0.8), 0.9)
    s = t.b.mesh("shirt", np.isin(bone, ["chest", "spine", "hips", "clavicle.L", "clavicle.R"]) & (V[:, 2] > 0.96) & (V[:, 2] < 1.5) & (np.abs(V[:, 0]) < 0.24), vest)
    D._soften(s, 3); t.finer(s); D._swell(s, lambda p: 0.007 + 0.004 * noise.noise(Vector((p.x * 6, p.y * 6, p.z * 16))))
    D._cut(s, lambda p: min(p.z - 1.0, 0.135 + 0.075 * K(1.30, 1.17, p.z) - abs(p.x), (math.hypot(p.x, (p.z - 1.49) * (1.0 if p.y < 0 else 1.5)) - 0.088)))
    D._rest_uv(s, t.f); D._hem(s, 0.005, vest, "~body", lambda p: p.z > 1.03)
    jeans(t, "bruiser_camo"); belt(t)
    tree = BVHTree.FromObject(s, bpy.context.evaluated_depsgraph_get()); red = mat("red_cloth", (0.6, 0.05, 0.05), 0.9)
    body = BVHTree.FromObject(t.flesh, bpy.context.evaluated_depsgraph_get())
    for sg in (1, -1):                          # braces, over the shoulders
        pts = []
        for y0, zs in ((-0.7, np.linspace(1.03, 1.46, 12)), (0.7, np.linspace(1.46, 1.03, 12))):
            for z in zs:
                x = sg * (0.085 + 0.01 * K(1.1, 1.4, z)); o = Vector((x, y0, z)); d = Vector((0, 1 if y0 < 0 else -1, 0))
                hs = [h[0].y for h in (q.ray_cast(o, d) for q in (tree, body)) if h[0]]
                if hs: pts.append((x, (min(hs) - 0.006) if y0 < 0 else (max(hs) + 0.006), z, 0.016))
        tube(pts, "~body", red, 8, 0.02, ell=(1.1, 0.2))
    hair = mat("hair_dark", (0.06, 0.04, 0.03), 0.8); face(t, hair, 1.47)
    dome = [o for o in bpy.context.scene.objects if o.type == "MESH" and o.data.materials and o.data.materials[0] == hair]
    for o in sorted(dome, key=lambda o: -len(o.data.vertices))[:1]: bpy.data.objects.remove(o)           # bald
    t.b.mesh("skin2", np.isin(bone, ["chest", "clavicle.L", "clavicle.R", "arm.L", "arm.R", "spine"]) & (V[:, 2] > 1.1) & (V[:, 2] <= 1.49), mat("skin", (0.8, 0.6, 0.5), 0.6))
    for i in range(80):                         # a beard
        u = ((i * 0.618) % 1) * 2 - 1; q = i / 80; a = u * 1.35
        c = Vector((math.sin(a) * (t.hw - 0.014), t.cy - math.cos(a) * (t.hd - 0.014), t.ez - 0.066 - 0.045 * q - 0.018 * (1 - abs(u)))); ln = (0.075 - 0.035 * abs(u)) * (0.75 + 0.5 * ((i * 0.37) % 1))
        tube([(*c, 0.010), (c.x * 0.97, c.y - 0.014, c.z - ln * 0.5, 0.011), (c.x * 0.85, c.y - 0.012, c.z - ln, 0.002)], "head", hair, 6, 0.012)
    for sg in (1, -1): tube([(0.003 * sg, t.lo[1] + 0.010, t.ez - 0.056, 0.008), (0.028 * sg, t.lo[1] + 0.013, t.ez - 0.066, 0.009), (0.046 * sg, t.lo[1] + 0.026, t.ez - 0.100, 0.003)], "head", hair, 8, 0.008)
    for X in "LR": tape(t, X, mat("leather_dark", (0.06, 0.05, 0.04), 0.5), 0.88, 1.0, 0.007)
    trainers(t, kind, 0.30, "leather_dark", "sole")
    save(t, kind)


def boss():
    t = T.Tailor("boss"); kind = "boss"; V, bone = t.V, t.bone
    coat = jacket(t, "boss_leather_black", 0.93, 0.032, 0.05)
    vee = lambda p: abs(p.x) - 0.012 - 0.36 * max(p.z - 1.14, 0.0) if p.y < 0.03 and p.z > 1.10 else 1.0
    D._cut(coat, vee); D._hem(coat, 0.007, coat.data.materials[0], "~body", lambda p: p.y < 0.03 and abs(p.x) < 0.17 and p.z > 1.10)
    leather = mat("boss_leather_black", (0.05, 0.05, 0.05), 0.4)
    red = mat("red_silk", (0.5, 0.03, 0.03), 0.4)
    H.plate(t, "silk", np.isin(bone, ["chest", "spine", "neck", "clavicle.L", "clavicle.R"]) & (V[:, 2] > 1.05) & (V[:, 2] < 1.475), 0.006, red, 3, 0.002)
    D._cut(next(o for o in bpy.context.scene.objects if o.name.startswith("silk")), lambda p: min(0.03 + 0.36 * max(p.z - 1.14, 0.0) - abs(p.x), 0.02 - p.y))
    t.trousers("slacks", 0.09, 0.016, ""); H.repaint("boss_suit", "slacks")
    tail = H.skirt(leather, 1.0, 0.46, 0.170, 0.212, 5, 2.0, 0.86)
    import bmesh
    bm = bmesh.new(); bm.from_mesh(tail.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < 0 and abs(f.calc_center_median().x) < 0.012 + 0.10 * K(0.98, 0.5, f.calc_center_median().z)], context="FACES"); bm.to_mesh(tail.data); bm.free()
    tree = BVHTree.FromObject(coat, bpy.context.evaluated_depsgraph_get()); girdle(t, "tunic", 1.02, 0.016, leather, 0.0); box((0.06, 0.012, 0.05), (0, -0.175, 1.02), "~body", mat("gold", (0.9, 0.7, 0.3), 0.3, 1.0), bevel=0.006)
    for sg in (1, -1):                          # lapels, and the collar turned up behind
        H.extrude([(0.0, 0.0), (0.095, 0.27), (0.150, 0.235), (0.128, 0.20), (0.155, 0.185)], (sg * 0.016, -0.172, 1.16), (sg, 0.10, 0), (0, 0.16, 1.0), 0.010, "chest", leather)
    col = H.lathe([(0.100, 0.0), (0.112, 0.03), (0.122, 0.075), (0.126, 0.082), (0.118, 0.078), (0.102, 0.02)], (0, 0.014, 1.470), "chest", leather, 48, 0.92)
    bm = bmesh.new(); bm.from_mesh(col.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -0.055], context="FACES"); bm.to_mesh(col.data); bm.free()
    gold = mat("gold", (0.9, 0.7, 0.3), 0.3, 1.0)
    chest = BVHTree.FromObject(next(o for o in bpy.context.scene.objects if o.name.startswith("silk")), bpy.context.evaluated_depsgraph_get())
    for i in range(33):                         # a chain of links
        a = -1 + 2 * i / 32; x = 0.085 * math.sin(a * 1.45); z = 1.465 - 0.15 * math.cos(a * 1.45); h = chest.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))
        if h[0]: sphere(0.0075, (x, h[0].y - 0.005, z), "chest", gold, (1.2, 0.7, 0.8) if i % 2 else (0.8, 0.7, 1.2), 8, 6)
    hair = mat("hair_grey", (0.12, 0.12, 0.12), 0.5); t.face(hair)
    locks(t, hair, 330, lambda d: (d.x * 0.15, 1.0, -0.15 - 0.6 * K(0.3, 0.9, d.y)), lambda d: 0.085, lambda d: 0.003, seed=8.0, r=0.0075)
    dark = mat("shades", (0.01, 0.01, 0.01), 0.05); y = t.lo[1] + 0.012; z = t.ez
    for sg in (1, -1):
        sphere(0.026, (sg * 0.033, y + 0.006, z), "head", dark, (1.12, 0.22, 0.82), 22, 12)
        tube([(sg * 0.060, y + 0.010, z + 0.006, 0.003), (sg * (t.hw + 0.004), y + 0.05, z + 0.006, 0.0028), (sg * (t.hw + 0.003), t.cy, z + 0.004, 0.0028)], "head", gold, 6, 0.01)
    tube([(-0.012, y - 0.001, z + 0.008, 0.0028), (0, y - 0.005, z + 0.011, 0.003), (0.012, y - 0.001, z + 0.008, 0.0028)], "head", gold, 6, 0.005)
    trainers(t, kind, 0.16, "leather_dark", "sole")
    save(t, kind)


if __name__ == "__main__":
    for k, f in {"hero_a": hero_a, "hero_b": hero_b, "thug": thug, "knifer": knifer, "bruiser": bruiser, "boss": boss}.items():
        if not WANT or k in WANT:
            clear(); f()
