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
    web = [f for f in bm.faces if max(v.co.z for v in f.verts) < 1.22 and max(w[v.index] for v in f.verts) - min(w[v.index] for v in f.verts) > 0.45]
    cloth = {i for i, m in enumerate(o.data.materials) if m and m.name.split(".")[0] == "shirt"}
    if cloth:         # under the waistcoat there is nothing to see; and what hangs between sleeve and trunk goes
        def gone(f):
            c = f.calc_center_median(); k = sum(w[v.index] for v in f.verts) / len(f.verts)
            return (k < 0.5 and c.z < 1.17) or (c.z < 1.25 and abs(c.x) > 0.13 and 0.10 < k < 0.90) or (c.z < 1.21 and k < 0.10 and abs(c.x) > 0.165)
        web = list(set(web) | {f for f in bm.faces if f.material_index in cloth and gone(f)})
    print("threads", len(web)); old = {v for v in bm.verts if v.is_boundary}
    bmesh.ops.delete(bm, geom=web, context="FACES")
    for _ in range(3):         # no loose teeth along the cut
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in cloth and sum(e.is_boundary for e in f.edges) > 1 and not all(v in old for v in f.verts)], context="FACES")
    seen = set(); scraps = []
    for f in bm.faces:         # nor scraps left on their own
        if f in seen or f.material_index not in cloth: continue
        isle, todo = [], [f]; seen.add(f)
        while todo:
            q = todo.pop(); isle.append(q)
            for e in q.edges:
                for g in e.link_faces:
                    if g not in seen: seen.add(g); todo.append(g)
        if len(isle) < 220 and all(v.co.z < 1.32 for v in isle[0].verts): scraps += isle
    print("scraps", len(scraps)); bmesh.ops.delete(bm, geom=scraps, context="FACES")
    old = {v for v in old if v.is_valid}
    rim = [v for v in bm.verts if v.is_boundary and v not in old and v.link_faces and v.link_faces[0].material_index in cloth]
    for _ in range(14):
        at = {v: [e.other_vert(v).co for e in v.link_edges if e.is_boundary] for v in rim}
        new = {v: v.co.lerp(sum(q, Vector()) / len(q), 0.5) for v, q in at.items() if len(q) == 2}
        for v, c in new.items(): v.co = c
    bm.to_mesh(o.data); bm.free()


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
        web = [f for f in bm.faces if len({bool(of_arm[v.index]) for v in f.verts}) > 1 and max(v.co.z for v in f.verts) < 1.21]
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
        sk_ = bpy.data.objects["skin"]; uv2 = sk_.data.uv_layers.new(name="UV2")
        mouth, chin = self.ez - 0.076, lo[2]
        def blush(p):
            side = abs(p.x)
            beard = K(mouth + 0.022 + 0.05 * K(0.02, 0.085, p.y - lo[1]), mouth + 0.010 + 0.05 * K(0.02, 0.085, p.y - lo[1]), p.z) * K(chin - 0.045, chin - 0.005, p.z) * K(self.cy + 0.02, self.cy - 0.01, p.y)
            red = max(K(0.03, 0.012, (p - Vector((0, lo[1] + 0.006, self.ez - 0.036))).length), 0.8 * K(self.hw - 0.012, self.hw, side), 0.45 * K(0.034, 0.010, (Vector((side, p.y, p.z)) - Vector((0.046, lo[1] + 0.034, self.ez - 0.034))).length))
            if p.z < 1.3: beard, red = 0.0, 0.35 * K(0.90, 0.80, p.z)
            return beard, red
        for l in sk_.data.loops:
            uv2.data[l.index].uv = blush(sk_.data.vertices[l.vertex_index].co)
        D._shell((0, self.cy + 0.006, self.ez), (self.hw + 0.003, self.hd + 0.005, hi[2] - self.ez + 0.004), hair, lambda d: d.z + 0.50 * K(-0.02, 0.45, d.y) + 0.30 * K(0.20, 0.10, abs(d.y + 0.10)) * K(0.6, 0.8, abs(d.x)) - 0.14, thick=0.003)
        for s in (-1, 1):            # eyebrows
            tube([(s * 0.014, lo[1] + 0.022, self.ez + 0.020, 0.0030), (s * 0.030, lo[1] + 0.025, self.ez + 0.026, 0.0038), (s * 0.047, lo[1] + 0.037, self.ez + 0.021, 0.0022)], "head", hair, 6, 0.006, ell=(1.3, 0.8))

    def finish(self):
        bpy.data.objects.remove(self.flesh)
        for n, k in (("shirt", 0.45), ("tunic", 0.45), ("trousers", 0.35), ("slacks", 0.35)):      # the folds stay, the points between them go; not at the edges
            o = bpy.data.objects.get(n)
            if o:
                bm = bmesh.new(); bm.from_mesh(o.data); rim = {v.index for v in bm.verts if v.is_boundary}; bm.free()
                g = o.vertex_groups.new(name="less"); g.add([v.index for v in o.data.vertices if v.index not in rim], 1.0, "REPLACE")
                bpy.context.view_layer.objects.active = o
                m = o.modifiers.new("less", "DECIMATE"); m.ratio = k; m.vertex_group = "less"; m.vertex_group_factor = 10.0
                bpy.ops.object.modifier_apply(modifier="less")
                o.vertex_groups.remove(o.vertex_groups["less"])
        for o in bpy.context.scene.objects:       # what was made of tubes and shells gets its resting place as well
            if o.type == "MESH" and o.name.split(".")[0] not in ("skin", "eyes", "shirt", "tunic", "trousers", "slacks", "waistcoat"):
                m = o.data.materials[0].name.split(".")[0] if o.data.materials else ""
                if m in ("leather", "black", "sole", "lace", "scarf", "lining", "cap", "bag", "shirt", "tunic", "trousers", "slacks", "waistcoat"):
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
                    "arm.R": (58 + 3 * w, 0, 24), "forearm.R": (76 - 4 * w, 0, 0), "hand.R": (-14, 18 * w, 0), "arm.L": (-14, 36, 34), "forearm.L": (84, 0, 0), "hand.L": (0, 0, -10)}
    return Anim(k, loop=True)


def tailored(like, below, material, cut, fold):
    """A garment cut from new cloth over an older, rougher one: an even net thrown from inside, drawn smooth, cut and bound."""
    trees = [BVHTree.FromObject(o, bpy.context.evaluated_depsgraph_get()) for o in (like, below)]
    n, m = 120, 76; O, U, R = [], [], np.full((m, n), np.nan)
    for j in range(m):
        q = j / (m - 1); z = 0.90 + 0.34 * min(q / 0.55, 1.0); up = math.radians(80) * max(q - 0.55, 0) / 0.45
        for i in range(n):
            a = math.tau * i / n; d = Vector((math.sin(a) * math.cos(up), -math.cos(a) * math.cos(up), math.sin(up))); o = Vector((0, 0.012, z))
            O.append(o); U.append(d); far = []
            for k, tr in enumerate(trees):
                if k and z > 1.06: continue
                h = tr.ray_cast(o, d, 0.45)
                at = o
                while h[0]:
                    far.append((h[0] - o).length + (0.012 if k else 0.0)); at = h[0] + d * 0.002; h = tr.ray_cast(at, d, 0.3)
            if far: R[j, i] = max(far)
    from mathutils import noise as ns
    hole = np.isnan(R); R[hole] = np.nanmean(R)
    near = lambda A: (np.roll(A, 1, 1) + np.roll(A, -1, 1) + np.vstack([A[:1], A[:-1]]) + np.vstack([A[1:], A[-1:]])) / 4
    for _ in range(600): R[hole] = near(R)[hole]          # the armholes, closed over
    for _ in range(5): R = np.maximum(near(R), R - 0.002)     # drawn tight over the creases
    for _ in range(4): R = near(R)
    for j in range(m):          # it pulls at the buttons and gathers at the waist
        for i in range(n):
            p = O[j * n + i] + U[j * n + i] * R[j, i]; lowq = K(1.32, 1.12, p.z)
            R[j, i] += 0.0065 * lowq * (1 - abs(ns.noise(Vector((p.x * 5 + 2, p.y * 5, p.z * 17 + abs(p.x) * 9)))) * 2.6) * K(0.93, 1.0, p.z)
    bm = bmesh.new(); vs = [bm.verts.new(O[k] + U[k] * (R[k // n, k % n] + 0.003)) for k in range(n * m)]
    for j in range(m - 1):
        for i in range(n):
            bm.faces.new((vs[j * n + i], vs[j * n + (i + 1) % n], vs[(j + 1) * n + (i + 1) % n], vs[(j + 1) * n + i])).smooth = True
    me = bpy.data.meshes.new("waistcoat"); bm.to_mesh(me); bm.free()
    kd = KDTree(len(like.data.vertices)); names = {g.index: g.name for g in like.vertex_groups}
    for v in like.data.vertices: kd.insert(v.co, v.index)
    kd.balance(); ws = [{names[g.group]: g.weight for g in v.groups} for v in like.data.vertices]
    tag = like.get("bone", "~body"); bpy.data.objects.remove(like)
    o = bpy.data.objects.new("waistcoat", me); o["bone"] = tag; bpy.context.scene.collection.objects.link(o); me.materials.append(material)
    groups = {}
    for v in me.vertices:
        got = {}
        for _, i, d in kd.find_n(v.co, 8):
            for g, x in ws[i].items():
                if v.co.z < 1.32 and g.startswith(("arm.", "forearm.", "hand.")): continue
                got[g] = got.get(g, 0.0) + x / (d + 0.01)
        t = sum(got.values())
        for g, x in (got.items() if t else [("chest", 1.0)]):
            if g not in groups: groups[g] = o.vertex_groups.new(name=g)
            groups[g].add([v.index], x / (t or 1.0), "REPLACE")
    D._cut(o, cut)
    D._rest_uv(o, fold)
    D._hem(o, 0.0046, material, "~body")
    D._solid(o, 0.0028)
    return o


def runner():
    t = Tailor("runner"); sk = t.sk
    s = t.coat("shirt", t.elbow - 0.03, 1.0, 0.012, 0.1)
    t.trousers("trousers", 0.13, 0.024, "tucked")
    dg = bpy.context.evaluated_depsgraph_get()
    # the waistcoat: the shirt's own fall again, a finger outside it, cut to a V in front and round the arms
    wc = mat("waistcoat", (0.3, 0.12, 0.1), 0.9)
    w = s.copy(); w.data = s.data.copy(); w.name = w.data.name = "waistcoat"; bpy.context.scene.collection.objects.link(w)
    w.data.materials.clear(); w.data.materials.append(wc)
    D._soften(w, 14, lambda p: True)
    D._swell(w, lambda p: 0.016 + 0.012 * K(1.09, 1.04, p.z))
    arm = t.arms_apart(w)
    def cut(p):
        front = p.y < 0.0
        vee = abs(p.x) - 0.30 * max(p.z - 1.20, 0.0) if front and p.z > 1.20 else 1.0
        hem = p.z - (0.985 - 0.045 * K(0.075, 0.03, abs(abs(p.x) - 0.045)) * front)
        side = 0.150 + 0.05 * K(1.30, 1.225, p.z) ** 2 - abs(p.x) if p.z > 1.17 else 1.0
        return min(hem, vee, side, math.hypot(p.x, p.y - 0.005) - 0.088)
    D._cut(w, lambda p: -1.0 if arm(p) or (p.z > 1.2 and abs(p.x) > 0.185) else 1.0)
    w = tailored(w, bpy.data.objects["trousers"], wc, cut, t.f)
    tree = BVHTree.FromObject(w, bpy.context.evaluated_depsgraph_get())
    for v in s.data.vertices:         # what the waistcoat covers stays well inside it
        if abs(v.co.x) < 0.2 and 0.97 < v.co.z < 1.46:
            hit, n, _, d = tree.find_nearest(v.co)
            if hit is not None and d < 0.05:
                out = Vector((v.co.x, v.co.y - 0.01, 0)).length - Vector((hit.x, hit.y - 0.01, 0)).length
                if out > -0.012 and not arm(v.co):
                    c = Vector((hit.x, hit.y - 0.01, 0)); c = c * max(1 - 0.014 / max(c.length, 0.02), 0.5)
                    v.co = v.co.lerp(Vector((c.x, c.y + 0.01, v.co.z)), smoothstep(0.03, 0.0, d) if cut(v.co) < 0.004 else 1.0)
    s.data.update()
    horn, brass = mat("black", (0.05, 0.04, 0.03), 0.4), mat("brass", (0.6, 0.45, 0.2), 0.3, 1.0)
    for i in range(5):
        z = 1.165 - 0.04 * i
        hit = tree.ray_cast(Vector((0.004, -0.6, z)), Vector((0, 1, 0)))
        if hit[0]: sphere(0.0085, (0.004, hit[0].y - 0.002, z), "~body", horn, (1, 0.4, 1), 12, 8)
    pts = []                   # the edge where it buttons
    for i in range(14):
        z = 1.20 - 0.235 * i / 13; hit = tree.ray_cast(Vector((0.022, -0.6, z)), Vector((0, 1, 0)))
        if hit[0]: pts.append((0.022 * min(1, i / 2), hit[0].y - 0.0005, z, 0.0034))
    if len(pts) > 3: tube(pts, "~body", wc, 6, 0.01, ell=(1.2, 0.6))
    for sg in (-1, 1):         # welted pockets
        pts = []
        for i in range(9):
            x = sg * (0.055 + 0.062 * i / 8); z = 1.035 + 0.012 * i / 8
            hit = tree.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))
            if hit[0]: pts.append((x, hit[0].y - 0.001, z, 0.006))
        if len(pts) > 3: tube(pts, "~body", wc, 6, 0.01, ell=(1.3, 0.5), lateral=(0, 0, 1))
    pts = []                   # a watch chain from the third button to the pocket
    for i in range(25):
        q = i / 24; x = 0.006 - 0.078 * q; z = 1.085 - 0.045 * q - 0.034 * math.sin(math.pi * q)
        hit = tree.ray_cast(Vector((x, -0.6, z)), Vector((0, 1, 0)))
        if hit[0]: pts.append((x, hit[0].y - 0.004, z, 0.0024 + 0.0012 * (i % 2)))
    if len(pts) > 3: tube(pts, "~body", brass, 6, 0.002)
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
        for _ in range(60):         # drawn tight: no wobble
            ys = [q[1] for q in pts]
            pts = [pts[0]] + [(pts[i][0], min(pts[i][1], (ys[i - 1] + ys[i + 1]) / 2) if front else max(pts[i][1], (ys[i - 1] + ys[i + 1]) / 2), pts[i][2], pts[i][3]) for i in range(1, len(pts) - 1)] + [pts[-1]]
        pts = [(-0.105, 0.0, 1.527, 0.016)] + pts + [(0.24, -0.06 if front else 0.12, 0.985, 0.014)]
        tube(pts, "~body", leather, 8, 0.02, ell=(1.2, 0.2))
    # a lining under the shirt: the body itself, in the shirt's colour, for where the sleeves part from the trunk
    V = t.V; t.b.mesh("lining", np.isin(t.bone, ["arm.L", "arm.R", "clavicle.L", "clavicle.R", "chest", "spine"]) & (V[:, 2] > t.elbow + 0.05) & (V[:, 2] < 1.43), mat("lining", (0.5, 0.46, 0.4), 0.9))
    hair = mat("hair", (0.12, 0.07, 0.04), 0.9)
    t.face(hair)
    # the flat cap, pulled forward
    cap = mat("cap", (0.3, 0.27, 0.23), 0.9)
    ez, cy, hw, hd, hi = t.ez, t.cy, t.hw, t.hd, t.hi
    D._shell((0, cy + 0.002, ez + 0.036), (hw + 0.020, hd + 0.026, hi[2] - ez - 0.024), cap, lambda d: d.z + 0.10 - 0.16 * max(-d.y, 0), thick=0.008, sq=2.3)
    top = [((hw + 0.012) * math.sin(q) , cy - (hd + 0.016) * math.cos(q), ez + 0.033 + 0.006 * math.cos(q), 0.009) for q in np.linspace(0, math.tau, 33)]
    tube(top, "head", cap, 8, 0.014, ell=(1.4, 0.6), lateral=(0, 0, 1))
    peak(cap, (0, cy, ez + 0.032), hw + 0.006, hd + 0.014, 0.060, 0.020, 74)
    # the neckerchief: two turns round the collar, a knot, two short ends of folded cloth
    scarf = mat("scarf", (0.45, 0.08, 0.06), 0.9)
    for q, (r, up) in enumerate(((0.019, 0.004), (0.016, 0.022))):
        a = [((0.094 - 0.004 * q) * math.sin(u), 0.004 - (0.106 - 0.004 * q) * math.cos(u), 1.492 + up + 0.036 * (0.5 - 0.5 * math.cos(u)) + 0.004 * math.sin(u * 5 + q), r * (1 + 0.12 * math.sin(u * 7 + q))) for u in np.linspace(0, math.tau, 41)]
        tube(a, "~body", scarf, 12, 0.01, ell=(0.7, 1.15), lateral=(0, 0, 1))
    tube([(-0.020, -0.120, 1.497, 0.012), (-0.010, -0.130, 1.496, 0.019), (0.004, -0.132, 1.494, 0.020), (0.018, -0.122, 1.490, 0.012)], "chest", scarf, 14, 0.006, ell=(1.05, 0.8), lateral=(0, 0, 1))
    for sg, L in ((1, 0.092), (-1, 0.076)):
        pts = []
        for i in range(9):
            q = i / 8; x = sg * (0.006 + 0.034 * q); z = 1.485 - L * q
            hit = min((h[0].y for h in (g.ray_cast(Vector((x, -0.7, z)), Vector((0, 1, 0))) for g in (tree, BVHTree.FromObject(s, bpy.context.evaluated_depsgraph_get()))) if h[0]), default=-0.12)
            pts.append((x, min(hit - 0.006, -0.122 - 0.006 * (1 - q) * 2), z, 0.010 + 0.017 * q ** 0.7 if i < 8 else 0.022))
        tube(pts, "chest", scarf, 10, 0.008, ell=(1.1, 0.24))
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
            k = j / m; g = (0.004 + out * max(math.cos(a * 90 / half), 0.0) ** 0.8) * k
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


for k, f in {"runner": runner, "guard": guard}.items() if __name__ == "__main__" else ():      # (fourtorches_heroes.py borrows the tailor)
    if not WANT or k in WANT:
        clear()
        f()
