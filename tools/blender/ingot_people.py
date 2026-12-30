"""Ingot Run's people on real bodies (mh_body.py, MakeHuman, CC0), their clothes let fall on them by a cloth simulation:
  runner  a burglar in a flat cap, a collarless shirt with rolled sleeves, a waistcoat, a neckerchief, a satchel for the gold
  guard   a night watchman: long tunic (the game picks its colour), brass buttons, a belt, a peaked cap, a moustache
The movements are those of ingot_characters.py (same rig, same names, same scale). Cloth: UV is the resting place (x, z) in
metres, UV2 (y, how much it bunches there), for shaders/cloth.gdshader. Deterministic; output CC BY-SA 4.0.
Run: MH_SRC=... blender -b --factory-startup -P tools/blender/ingot_people.py -- <models dir> [runner guard]"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, noise
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from humanoid import *
import ingot_characters as C
import mh_body
import frostpeak_dress as D

OUT = sys.argv[sys.argv.index("--") + 1]
WANT = sys.argv[sys.argv.index("--") + 2:]
M, O = "caucasian-male-young", "caucasian-male-old"
BUILD = {"runner": ({M: 0.8, O: 0.2, "universal-male-young-maxmuscle-averageweight": 0.45}, "shirt"),
         "guard": ({M: 0.35, O: 0.65, "universal-male-young-averagemuscle-maxweight": 0.5}, "tunic")}
K = lambda a, b, x: smoothstep(a, b, x)


def cut_threads(o):
    """Whatever still joins an arm to the trunk below the armpit would be drawn out into a thread when the arm lifts."""
    arm = {g.index for g in o.vertex_groups if g.name.startswith(("arm.", "forearm.", "hand."))}
    w = [sum(g.weight for g in v.groups if g.group in arm) for v in o.data.vertices]
    bm = bmesh.new(); bm.from_mesh(o.data)
    web = [f for f in bm.faces if max(v.co.z for v in f.verts) < 1.26 and max(w[v.index] for v in f.verts) - min(w[v.index] for v in f.verts) > 0.45]
    print("threads", len(web)); bmesh.ops.delete(bm, geom=web, context="FACES"); bm.to_mesh(o.data); bm.free()


class Tailor:
    def __init__(self, kind):
        self.kind = kind; self.sk = sk = C.SK
        targets, self.top = BUILD[kind]
        self.b = mh_body.Body(sk, targets, curl=(52, 66, 44), thumb=0.6, across_palm=(-1.0, 0.25))
        self.V, self.bone = self.b.v, self.b.bone()
        self.f = D.folds(sk)
        self.seed = Vector((3.1, 8.2, 1.7)) if kind == "runner" else Vector((9.4, 1.2, 6.6))
        is_ = lambda *n: np.isin(self.bone, n)
        self.head = self.bone == "head"; self.hand = is_("hand.L", "hand.R"); self.foot = is_("foot.L", "foot.R", "toe.L", "toe.R")
        self.legs = is_("thigh.L", "thigh.R", "shin.L", "shin.R", "hips", "spine")
        self.elbow = sk.head("forearm.L").z
        self.flesh = self.b.mesh("flesh", np.ones(len(self.V), bool), mat("skin", (0.8, 0.6, 0.5), 0.6))
        self.flesh.modifiers.new("c", "COLLISION"); self.flesh.collision.thickness_outer = 0.004; self.flesh.collision.cloth_friction = 12

    def finer(self, o):
        bpy.context.view_layer.objects.active = o
        o.modifiers.new("s", "SUBSURF").levels = 1
        bpy.ops.object.modifier_apply(modifier="s")

    def drape(self, o, held, more, frames=34):
        """The garment, cut a little too long, falls on the body and finds its own folds. held(p): 0 to 1."""
        g = o.vertex_groups.new(name="held")
        for v in o.data.vertices:
            g.add([v.index], min(max(held(v.co), 0.0), 1.0), "REPLACE")
        c = o.modifiers.new("cloth", "CLOTH"); q = c.settings
        q.quality = 7; q.mass = 0.35; q.air_damping = 2.0
        q.tension_stiffness = q.compression_stiffness = 22; q.shear_stiffness = 8; q.bending_stiffness = 0.35
        q.vertex_group_mass = "held"; q.pin_stiffness = 1.0; q.shrink_min = q.shrink_max = -more
        c.collision_settings.distance_min = 0.004; c.collision_settings.collision_quality = 3; c.collision_settings.use_self_collision = False
        c.point_cache.frame_start = 1; c.point_cache.frame_end = frames
        for i in range(1, frames + 1):
            bpy.context.scene.frame_set(i)
        new = [v.co.copy() for v in o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.vertices]
        o.modifiers.remove(c); o.vertex_groups.remove(o.vertex_groups["held"])
        for v, w in zip(o.data.vertices, new):
            v.co = w
        o.data.update(); bpy.context.scene.frame_set(1)

    def arms_apart(self, s):
        """Below the armpits sleeves and trunk are separate tubes: told apart by what is joined to what."""
        vs, near = s.data.vertices, {}
        for e in s.data.edges:
            a, c = e.vertices
            if vs[a].co.z < 1.27 and vs[c].co.z < 1.27:
                near.setdefault(a, []).append(c); near.setdefault(c, []).append(a)
        arm_of, seen = [abs(v.co.x) > 0.19 for v in vs], set()
        for q in near:
            if q in seen: continue
            seen.add(q); tube_, todo = [q], [q]
            while todo:
                for w in near[todo.pop()]:
                    if w not in seen:
                        seen.add(w); tube_.append(w); todo.append(w)
            low = [abs(vs[w].co.x) for w in tube_ if vs[w].co.z < 1.2] or [0]
            for w in tube_:
                arm_of[w] = min(low) > 0.1
        kd = KDTree(len(arm_of))
        for q, v in enumerate(vs): kd.insert(v.co, q)
        kd.balance()
        return lambda p: p.z < 1.26 and arm_of[kd.find(p)[1]]

    def part(self, s, of_arm, trunk=False):
        """Below the armpits a sleeve follows the arm alone and the trunk never does: no threads between them."""
        names = {g.index: g.name for g in s.vertex_groups}
        limb = lambda n: n.startswith(("arm.", "forearm.", "hand."))
        arm_g = {n: s.vertex_groups[n] for n in names.values() if limb(n)}
        for v, on in zip(s.data.vertices, of_arm):
            on = on and not trunk
            if v.co.z > (1.30 if trunk else 1.255): continue
            for g in list(v.groups):
                if limb(names[g.group]) != bool(on):
                    s.vertex_groups[names[g.group]].remove([v.index])
            if on and not v.groups: arm_g["arm." + ("L" if v.co.x > 0 else "R")].add([v.index], 1.0, "REPLACE")
            elif not v.groups: s.vertex_groups["chest" if v.co.z > 1.15 else "spine"].add([v.index], 1.0, "REPLACE")
        bm = bmesh.new(); bm.from_mesh(s.data); bm.verts.ensure_lookup_table()
        web = [f for f in bm.faces if len({bool(of_arm[v.index]) for v in f.verts}) > 1 and max(v.co.z for v in f.verts) < 1.25]
        print("webs", len(web)); bmesh.ops.delete(bm, geom=web, context="FACES"); bm.to_mesh(s.data); bm.free()

    def coat(self, name, cuff, hem, loose, more, neck=1.505):
        """Shirt or tunic: sleeves down to `cuff`, the trunk to `hem`."""
        V, f, seed = self.V, self.f, self.seed
        cloth = mat(name, (0.5, 0.5, 0.5), 0.9)
        s = self.b.mesh(name, ~self.head & ~self.foot & (~self.hand | (V[:, 2] > 0.86)) & (V[:, 2] > hem - 0.08) & (V[:, 2] < 1.56), cloth)
        D._soften(s, 6, lambda p: p.z < 1.45)
        self.finer(s)
        D._swell(s, lambda p: loose + 0.022 * K(1.0, hem, p.z) * (abs(p.x) < 0.2) + 0.006 * noise.noise(p * 9 + seed))
        arm = self.arms_apart(s)
        D._cut(s, lambda p: min(p.z - (cuff if arm(p) else hem), max(neck + p.y * 0.6 - p.z, (math.hypot(p.x, p.y - 0.005) - 0.092) * 0.7)))
        label = [bool(arm(v.co)) for v in s.data.vertices]
        self.drape(s, lambda p: max(K(1.42, 1.5, p.z), 0.9 * K(hem + 0.05, hem - 0.03, p.z) * (abs(p.x) < 0.19) if name == "shirt" else 0.8 * K(1.0, 1.03, p.z) * K(1.07, 1.04, p.z) * (abs(p.x) < 0.19),
                                    0.97 * K(cuff + 0.105, cuff + 0.03, p.z) * (abs(p.x) > 0.19)), more)
        for v, on in zip(s.data.vertices, label):
            k = K(1.27, 1.2, v.co.z); x = abs(v.co.x)
            x += k * (max(0.176 - x, 0.0) if on else min(0.163 + 0.03 * K(1.0, 0.9, v.co.z) - x, 0.0))
            v.co.x = math.copysign(x, v.co.x)
        self.part(s, label)
        D._rest_uv(s, f)
        for X, sg in (("L", 1), ("R", -1)):
            D._hem(s, 0.0075, cloth, "~arm." + X, lambda p: p.x * sg > 0.13 and cuff - 0.05 < p.z < cuff + 0.05 and p.z < 1.3, ell=(1.6, 0.8))
        D._hem(s, 0.006, cloth, "~body", lambda p: p.z > 1.42)
        if name == "tunic":
            D._hem(s, 0.006, cloth, "~body", lambda p: abs(p.x) < 0.24 and p.z < hem + 0.05)
        return s

    def trousers(self, name, hem, loose, over):
        def apart(t):
            side = {g.index: (1 if g.name.endswith(".L") else -1) for g in t.vertex_groups if g.name[:5] in ("thigh", "shin.", "foot.")}
            for v in t.data.vertices:
                k = max(v.groups, key=lambda g: g.weight).group if v.groups else -1
                if v.co.z < 0.76 and k in side:
                    v.co.x = side[k] * max(v.co.x * side[k], 0.007 * K(0.76, 0.6, v.co.z) + 0.024 * K(0.5, 0.25, v.co.z))
        cloth = mat(name, (0.2, 0.2, 0.2), 0.9)
        t = self.b.mesh(name, self.legs & (self.V[:, 2] < 1.14), cloth)
        D._still(t); D._soften(t, 6); self.finer(t)
        D._swell(t, lambda p: loose * (0.6 if p.z > 0.98 else 1.0) + 0.007 * noise.noise(p * 8 + self.seed))
        apart(t)
        self.drape(t, lambda p: K(0.96, 1.02, p.z), 0.07)
        apart(t)
        D._soften(t, 7, lambda p: 0.66 < p.z < 0.9 and abs(p.x) < 0.075)
        D._cut(t, lambda p: min(p.z - hem, 1.055 - p.z))
        D._rest_uv(t, self.f)
        D._hem(t, 0.005, cloth, "~body", lambda p: p.z > 0.95)
        for X, sg in (("L", 1), ("R", -1)):
            D._hem(t, 0.006, cloth, "~leg." + X, lambda p: p.x * sg > 0 and p.z < 0.35, ell=(1.8, 0.7))
        tree = BVHTree.FromObject(t, bpy.context.evaluated_depsgraph_get())
        if over == "tucked":               # the shirt goes in, nowhere through the cloth
            s = bpy.data.objects["shirt"]
            for v in s.data.vertices:
                if v.co.z < 1.07 and abs(v.co.x) < 0.2:
                    hit, n, _, d = tree.find_nearest(v.co)
                    if hit is not None and d < 0.06 and (v.co - hit).dot(n) > -0.007:
                        v.co = hit - n * 0.007
            s.data.update()
        return t

    def around(self, tree, z, r, material, lift=0.004, tilt=0.0, ell=(2.6, 0.5), bone="~body", steps=48):
        """A belt lying on what is under it."""
        pts = []
        for i in range(steps + 1):
            a = math.tau * i / steps; d = Vector((math.sin(a), -math.cos(a), 0)); zz = z + tilt * math.sin(a)
            hit = tree.ray_cast(Vector((0, 0.01, zz)) + d * 0.6, -d)
            if hit[0]: pts.append((*(hit[0] + d * lift), r))
        for k in range(2):
            pts = [tuple((np.array(pts[q - 1 if q else -2][:3]) + 2 * np.array(pts[q][:3]) + np.array(pts[q + 1 if q < len(pts) - 1 else 1][:3])) / 4) + (r,) for q in range(len(pts))]
        tube(pts, bone, material, 8, 0.02, ell=ell, lateral=(0, 0, 1))
        return pts

    def face(self, hair):
        b, V, bone, seed = self.b, self.V, self.bone, self.seed
        skin = mat("skin", (0.8, 0.6, 0.5), 0.6)
        low = self.elbow + 0.08 if self.kind == "runner" else 0.98
        b.mesh("skin", self.head | self.hand | (np.isin(bone, ["neck", "chest", "clavicle.L", "clavicle.R"]) & (V[:, 2] > 1.44)) | (np.isin(bone, ["forearm.L", "forearm.R", "arm.L", "arm.R"]) & (V[:, 2] < low)), skin)
        b.mesh("eyes", np.ones(len(V), bool), mat("eye", (0.9, 0.9, 0.9), 0.1), groups=("helper-l-eye", "helper-r-eye"))
        body_i = np.array(sorted({i for g, q, _ in b.faces if g == "body" for i in q}))
        hv = V[body_i][self.head[body_i]]; lo, hi = hv.min(0), hv.max(0)
        ev = V[[i for g, q, _ in b.faces if g == "helper-l-eye" for i in q]]
        self.ez, self.ey = ev[:, 2].mean(), ev[:, 1].mean()
        self.lo, self.hi, self.cy, self.hw, self.hd = lo, hi, (lo[1] + hi[1]) / 2 + 0.006, (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2
        D._shell((0, self.cy + 0.006, self.ez), (self.hw + 0.003, self.hd + 0.005, hi[2] - self.ez + 0.004), hair, lambda d: d.z + 0.62 * K(-0.05, 0.4, d.y) - 0.20, thick=0.006)
        for s in (-1, 1):            # eyebrows
            tube([(s * 0.014, lo[1] + 0.022, self.ez + 0.020, 0.0030), (s * 0.030, lo[1] + 0.025, self.ez + 0.026, 0.0038), (s * 0.047, lo[1] + 0.037, self.ez + 0.021, 0.0022)], "head", hair, 6, 0.006, ell=(1.3, 0.8))

    def finish(self):
        bpy.data.objects.remove(self.flesh)
        for n, k in (("shirt", 0.4), ("tunic", 0.45), ("trousers", 0.35), ("slacks", 0.35), ("waistcoat", 0.4)):      # the folds stay, the points between them go
            o = bpy.data.objects.get(n)
            if o:
                bpy.context.view_layer.objects.active = o
                o.modifiers.new("less", "DECIMATE").ratio = k
                bpy.ops.object.modifier_apply(modifier="less")
        for o in bpy.context.scene.objects:       # what was made of tubes and shells gets its resting place as well
            if o.type == "MESH" and o.name.split(".")[0] not in ("skin", "eyes", "shirt", "tunic", "trousers", "slacks", "waistcoat"):
                m = o.data.materials[0].name.split(".")[0] if o.data.materials else ""
                if m in ("leather", "black", "sole", "lace", "scarf", "cap", "bag", "shirt", "tunic", "trousers", "slacks", "waistcoat"):
                    o.data.transform(o.matrix_world); o.matrix_world.identity()
                    D._rest_uv(o, lambda p: 0.2)
        print("PEOPLE", self.kind, sum(len(p.vertices) - 2 for o in bpy.context.scene.objects if o.type == "MESH" for p in o.data.polygons), "triangles")


def show():
    """On the roof: the bar weighed in the right hand, held up and turned to the light, the head following it."""
    k = {}
    for i in range(0, 121, 8):
        a = i / 120; w = math.sin(math.tau * a); br = math.sin(math.tau * a * 3)
        k[i + 1] = {"ik_foot.L": (0.13, 0.03, 0.09, 0, 16), "ik_foot.R": (-0.12, -0.05, 0.09, 0, 26), "ikw.L": 1.0, "ikw.R": 1.0, "root": (0.018 + 0.012 * w, 0, -0.025), "hips": (0, -4, 3), "spine": (1, -3 + w, 0),
                    "chest": (1 + 1.1 * br, -5 + 1.5 * w, 0), "neck": (4, -9, 0), "head": (7 + 2 * w, -17 + 3 * w, -4), "clavicle.R": (0, 0, 6 + br), "clavicle.L": (0, 0, br),
                    "arm.R": (62 + 3 * w, 0, 18), "forearm.R": (88 - 4 * w, 0, 0), "hand.R": (-14, 18 * w, 0), "arm.L": (-14, 36, 34), "forearm.L": (84, 0, 0), "hand.L": (0, 0, -10)}
    return Anim(k, loop=True)


def runner():
    t = Tailor("runner"); sk = t.sk
    s = t.coat("shirt", t.elbow - 0.03, 1.0, 0.012, 0.1)
    t.trousers("trousers", 0.13, 0.024, "tucked")
    dg = bpy.context.evaluated_depsgraph_get()
    # the waistcoat: the shirt's own fall again, a finger outside it, cut to a V in front and round the arms
    wc = mat("waistcoat", (0.3, 0.12, 0.1), 0.9)
    w = s.copy(); w.data = s.data.copy(); w.name = w.data.name = "waistcoat"; bpy.context.scene.collection.objects.link(w)
    w.data.materials.clear(); w.data.materials.append(wc)
    D._soften(w, 5, lambda p: True)
    D._swell(w, lambda p: 0.013)
    arm = t.arms_apart(w)
    def cut(p):
        if arm(p): return -1.0
        front = p.y < 0.0
        vee = abs(p.x) - 0.92 * max(p.z - 1.20, 0.0) * 0.55 if front and p.z > 1.20 else 1.0
        hem = p.z - (0.985 - 0.05 * K(0.09, 0.0, abs(p.x)) * front)
        side = 0.158 - 0.035 * K(1.25, 1.4, p.z) - abs(p.x) if p.z > 1.2 else 1.0
        return min(hem, vee, side, 1.485 - p.z)
    D._cut(w, cut)
    t.part(w, [False] * len(w.data.vertices), True)
    D._rest_uv(w, t.f)
    D._hem(w, 0.0035, wc, "~body")
    tree = BVHTree.FromObject(w, bpy.context.evaluated_depsgraph_get())
    horn, brass = mat("black", (0.05, 0.04, 0.03), 0.4), mat("brass", (0.6, 0.45, 0.2), 0.3, 1.0)
    for i in range(5):
        z = 1.165 - 0.04 * i
        hit = tree.ray_cast(Vector((0.004, -0.6, z)), Vector((0, 1, 0)))
        if hit[0]: sphere(0.0085, (0.004, hit[0].y - 0.002, z), "~body", horn, (1, 0.4, 1), 12, 8)
    leather = mat("leather", (0.2, 0.12, 0.07), 0.6)
    tt = BVHTree.FromObject(bpy.data.objects["trousers"], dg)
    t.around(tt, 1.025, 0.014, leather, 0.004)
    # the satchel at the left hip, its strap over the right shoulder
    bag = mat("bag", (0.4, 0.33, 0.2), 0.9)
    box((0.10, 0.24, 0.20), (0.245, 0.03, 0.90), "hips", bag, bevel=0.03)
    box((0.108, 0.25, 0.11), (0.247, 0.03, 0.952), "hips", bag, bevel=0.026)
    for y in (-0.05, 0.11):
        box((0.008, 0.02, 0.12), (0.302, y, 0.915), "hips", leather, bevel=0.003)
        sphere(0.009, (0.306, y, 0.872), "hips", brass, (0.5, 1, 1), 10, 8)
    both = [tree, BVHTree.FromObject(s, bpy.context.evaluated_depsgraph_get()), tt]
    for front in (True, False):
        pts = []
        for i in range(24):
            a = i / 23
            x = -0.105 + 0.30 * a; z = 1.50 - 0.50 * a
            o = Vector((x, -0.7 if front else 0.7, z)); d = Vector((0, 1 if front else -1, 0))
            hs = [h[0].y for h in (q.ray_cast(o, d) for q in both) if h[0]]
            if hs: pts.append((x, (min(hs) - 0.006) if front else (max(hs) + 0.006), z, 0.016))
        pts = [(-0.105, 0.0, 1.527, 0.016)] + pts + [(0.24, -0.06 if front else 0.12, 0.985, 0.014)]
        tube(pts, "~body", leather, 8, 0.02, ell=(1.2, 0.2))
    hair = mat("hair", (0.12, 0.07, 0.04), 0.9)
    t.face(hair)
    # the flat cap, pulled forward
    cap = mat("cap", (0.3, 0.27, 0.23), 0.9)
    ez, cy, hw, hd, hi = t.ez, t.cy, t.hw, t.hd, t.hi
    D._shell((0, cy + 0.002, ez + 0.044), (hw + 0.026, hd + 0.030, hi[2] - ez - 0.026), cap, lambda d: d.z + 0.10 - 0.16 * max(-d.y, 0), thick=0.008, sq=2.3)
    top = [((hw + 0.012) * math.sin(q) , cy - (hd + 0.016) * math.cos(q), ez + 0.041 + 0.006 * math.cos(q), 0.009) for q in np.linspace(0, math.tau, 33)]
    tube(top, "head", cap, 8, 0.014, ell=(1.4, 0.6), lateral=(0, 0, 1))
    peak(cap, (0, cy, ez + 0.040), hw + 0.010, hd + 0.014, 0.060, 0.020, 62)
    # the neckerchief
    scarf = mat("scarf", (0.45, 0.08, 0.06), 0.9)
    for q, (r, up) in enumerate(((0.016, 0.0), (0.013, 0.014))):
        a = [(0.074 * math.sin(u), 0.004 - 0.084 * math.cos(u), 1.497 + up + 0.034 * (0.5 - 0.5 * math.cos(u)) + 0.004 * math.sin(u * 5 + q), r) for u in np.linspace(0, math.tau, 29)]
        tube(a, "~body", scarf, 10, 0.014, ell=(0.75, 1.1), lateral=(0, 0, 1))
    sphere(0.018, (0.0, -0.1, 1.483), "chest", scarf, (1.1, 0.8, 0.9), 16, 10)
    for sg in (1, -1):
        tube([(0.004 * sg, -0.102, 1.48, 0.012), (0.022 * sg, -0.115, 1.45, 0.018), (0.032 * sg, -0.128, 1.42, 0.012), (0.036 * sg, -0.132, 1.40, 0.003)], "chest", scarf, 10, 0.01, ell=(1.2, 0.3))
    D.BOOT["runner"] = 0.17
    D.boots(t.b, sk, "runner", leather, mat("sole", (0.03, 0.03, 0.03), 0.9), mat("lace", (0.2, 0.17, 0.12), 0.9))
    t.finish()
    acts = C.actions({"heavy": False, "arms": C.runner_arms}, "runner")
    acts["show"] = show()
    rig_export("runner", OUT, acts, C.SCALE, skeleton=sk, fps=C.FPS, on_mesh=cut_threads)


def peak(material, c, rx, ry, out, drop, half):
    """The peak of a cap: from the band forward and a little down, thin."""
    bm = bmesh.new(); n, m = 24, 5; top = []
    for i in range(n + 1):
        a = math.radians(-half + 2 * half * i / n); row = []
        for j in range(m + 1):
            k = j / m; g = out * math.cos(a * 90 / half * 0.96) ** 0.7 * k
            row.append(bm.verts.new((c[0] + (rx + g * 0.45) * math.sin(a), c[1] - (ry + g) * math.cos(a), c[2] + 0.004 - drop * k ** 1.5 - 0.012 * (abs(a) / math.radians(half)) ** 2 * k)))
        top.append(row)
    for i in range(n):
        for j in range(m): bm.faces.new((top[i][j], top[i + 1][j], top[i + 1][j + 1], top[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("peak"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("peak", me); bpy.context.scene.collection.objects.link(o); me.materials.append(material); o["bone"] = "head"
    for f in me.polygons: f.use_smooth = True
    D._solid(o, 0.006)


def guard():
    t = Tailor("guard"); sk = t.sk
    s = t.coat("tunic", 0.93, 0.80, 0.017, 0.05)
    t.trousers("slacks", 0.12, 0.022, "")
    tree = BVHTree.FromObject(s, bpy.context.evaluated_depsgraph_get())
    black, brass, cloth = mat("black", (0.04, 0.04, 0.04), 0.4), mat("brass", (0.6, 0.45, 0.2), 0.3, 1.0), mat("tunic", (0.1, 0.13, 0.22), 0.9)
    belt = t.around(tree, 1.045, 0.021, black, 0.005)
    fy = min(p[1] for p in belt)
    box((0.056, 0.008, 0.050), (0, fy - 0.006, 1.045), "~body", brass, bevel=0.004)
    for i in range(6):
        z = 1.43 - 0.058 * i - (0.03 if i > 5 else 0)
        hit = tree.ray_cast(Vector((0.012, -0.7, z)), Vector((0, 1, 0)))
        if hit[0] and z > 1.08: sphere(0.0115, (0.012, hit[0].y - 0.003, z), "~body", brass, (1, 0.5, 1), 14, 10)
    for i in range(2):
        z = 0.97 - 0.07 * i
        hit = tree.ray_cast(Vector((0.012, -0.7, z)), Vector((0, 1, 0)))
        if hit[0]: sphere(0.0115, (0.012, hit[0].y - 0.003, z), "~body", brass, (1, 0.5, 1), 14, 10)
    for sg in (1, -1):         # breast pockets, shoulder straps
        pts = []
        for i in range(9):
            x = sg * (0.055 + 0.075 * i / 8)
            hit = tree.ray_cast(Vector((x, -0.7, 1.345)), Vector((0, 1, 0)))
            if hit[0]: pts.append((x, hit[0].y - 0.003, 1.345 - 0.006 * math.sin(math.pi * i / 8), 0.018))
        if len(pts) > 3: tube(pts, "~body", cloth, 8, 0.012, ell=(0.9, 0.22), lateral=(0, 0, 1))
        sphere(0.009, (sg * 0.09, pts[len(pts) // 2][1] - 0.004, 1.335), "~body", brass, (1, 0.5, 1), 12, 8)
        st = []
        for i in range(8):
            x = sg * (0.085 + 0.10 * i / 7)
            hit = tree.ray_cast(Vector((x, 0.0, 1.9)), Vector((0, 0, -1)))
            if hit[0]: st.append((x, 0.0, hit[0].z + 0.004, 0.02))
        if len(st) > 3: tube(st, "~body", cloth, 8, 0.012, ell=(1.0, 0.22), lateral=(0, 1, 0))
    # the stand-up collar
    for up in (0.0, 0.018):
        a = [(0.071 * math.sin(u), 0.006 - 0.079 * math.cos(u), 1.492 + up + 0.030 * (0.5 - 0.5 * math.cos(u)), 0.013) for u in np.linspace(0, math.tau, 33)]
        tube(a, "~body", cloth, 8, 0.014, ell=(1.5, 0.5), lateral=(0, 0, 1))
    hair = mat("hair", (0.12, 0.09, 0.07), 0.9)
    t.face(hair)
    ez, cy, hw, hd, hi, lo = t.ez, t.cy, t.hw, t.hd, t.hi, t.lo
    for sg in (1, -1):         # the moustache
        y = lo[1] + 0.020
        tube([(0.002 * sg, y - 0.004, ez - 0.063, 0.006), (0.016 * sg, y - 0.001, ez - 0.066, 0.0075), (0.032 * sg, y + 0.010, ez - 0.072, 0.0055), (0.043 * sg, y + 0.022, ez - 0.077, 0.002)], "head", hair, 8, 0.006, ell=(1.1, 0.9))
    # the peaked cap: a band, a wide flat crown, a hard black peak, a badge
    band = [((hw + 0.012) * math.sin(q), cy - (hd + 0.016) * math.cos(q), ez + 0.052 + 0.004 * math.cos(q), 0.019) for q in np.linspace(0, math.tau, 41)]
    tube(band, "head", black, 10, 0.012, ell=(1.2, 0.35), lateral=(0, 0, 1))
    D._shell((0, cy + 0.004, ez + 0.092), (hw + 0.040, hd + 0.044, 0.036), cloth, lambda d: d.z + 0.92, thick=0.006, sq=2.5)
    D._shell((0, cy + 0.002, ez + 0.070), (hw + 0.014, hd + 0.018, 0.040), cloth, lambda d: 0.55 - abs(d.z), thick=0.004)
    peak(black, (0, cy, ez + 0.036), hw + 0.010, hd + 0.014, 0.052, 0.030, 58)
    sphere(0.017, (0, cy - hd - 0.030, ez + 0.075), "head", brass, (0.9, 0.3, 1.15), 16, 10)
    D.BOOT["guard"] = 0.16
    D.boots(t.b, sk, "guard", black, mat("sole", (0.03, 0.03, 0.03), 0.9), mat("lace", (0.05, 0.05, 0.05), 0.9))
    t.finish()
    rig_export("guard", OUT, C.actions({"heavy": True, "arms": C.guard_arms}, "guard"), C.SCALE, skeleton=sk, fps=C.FPS, on_mesh=cut_threads)


for k, f in {"runner": runner, "guard": guard}.items():
    if not WANT or k in WANT:
        clear()
        f()
