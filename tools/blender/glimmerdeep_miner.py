"""Glimmerdeep's miner: a real body (mh_body.py, MakeHuman, CC0) in denim dungarees, a linen shirt with rolled sleeves,
hobnailed boots, a neckerchief and a beard. Helmet, shovel and lantern are scans the game puts on the head, back and hands.
Cloth: UV is the resting place (x, z) in metres, UV2 (y, how much it bunches there), for shaders/cloth.gdshader.
Skin and beard keep the MakeHuman unwrap. Actions: idle, tap, run, climb, push, dig, cheer, lamp. 1.8 m tall, facing -Y.
Deterministic; output CC BY-SA 4.0; provenance: this script.
Run: MH_SRC=... blender -b --factory-startup -P tools/blender/glimmerdeep_miner.py -- <models>
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, noise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from humanoid import *
import mh_body
import frostpeak_dress as D

OUT = sys.argv[sys.argv.index("--") + 1]
FPS = 30


def person(sk):
    b = mh_body.Body(sk, {"caucasian-male-young": 0.45, "caucasian-male-old": 0.55, "universal-male-young-maxmuscle-averageweight": 0.8,
                          "universal-male-young-averagemuscle-maxweight": 0.12}, curl=(66, 84, 58), thumb=0.6, across_palm=(-1.0, 0.25))
    V, bone = b.v, b.bone()
    f = D.folds(sk)
    seed = Vector((3.1, 8.2, 1.7))
    denim, linen, skin, beard = mat("denim", (0.1, 0.14, 0.25), 0.9), mat("linen", (0.6, 0.55, 0.45), 0.9), mat("skin", (0.8, 0.6, 0.5), 0.6), mat("beard", (0.25, 0.2, 0.16), 0.9)
    leather, sole, lace, scarf, brass = mat("leather", (0.2, 0.12, 0.07), 0.6), mat("sole", (0.03, 0.03, 0.03), 0.9), mat("lace", (0.2, 0.17, 0.12), 0.9), mat("scarf", (0.4, 0.08, 0.06), 0.9), mat("brass", (0.6, 0.45, 0.2), 0.3, 1.0)
    head = bone == "head"; hand = np.isin(bone, ["hand.L", "hand.R"]); foot = np.isin(bone, ["foot.L", "foot.R", "toe.L", "toe.R"])
    arms = np.isin(bone, ["arm.L", "arm.R", "forearm.L", "forearm.R", "clavicle.L", "clavicle.R"])
    legs = np.isin(bone, ["thigh.L", "thigh.R", "shin.L", "shin.R", "hips", "spine", "chest"])
    crease = lambda p, k=1.0: k * (0.013 * noise.noise(Vector((p.x * 8, p.y * 8, p.z * 19)) + seed) * f(p) + 0.005 * noise.noise(p * 13 + seed))
    def finer(o):      # enough points for real folds
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("s", "SUBSURF"); m.levels = 1
        bpy.ops.object.modifier_apply(modifier="s")
    def pleats(p, k, long=(0, 0, 1)):
        """Folds where the cloth is squeezed: ridges across the limb, sharp on top and soft below, never straight."""
        q = p + noise.noise_vector(p * 7 + seed) * 0.035
        r = 1.0 - abs(noise.noise(Vector((q.x * 6, q.y * 6, q.z * 24)) + seed)) * 2.4
        t = 1.0 - abs(noise.noise(Vector((q.x * 15, q.y * 11, q.z * 9)) - seed)) * 2.6
        return k * (0.011 * max(r, -0.6) * (0.25 + f(p)) + 0.005 * max(t, -0.6))
    def drape(o, body, held, more, frames=36):
        """Lets a garment fall on the body: cut a little too long for its shape, it finds its own folds. held(p): 0 to 1."""
        g = o.vertex_groups.new(name="held")
        for v in o.data.vertices:
            g.add([v.index], min(max(held(v.co), 0.0), 1.0), "REPLACE")
        c = o.modifiers.new("cloth", "CLOTH"); q = c.settings
        q.quality = 7; q.mass = 0.35; q.air_damping = 2.0
        q.tension_stiffness = q.compression_stiffness = 22; q.shear_stiffness = 8; q.bending_stiffness = 0.35
        q.vertex_group_mass = "held"; q.pin_stiffness = 1.0; q.shrink_min = -more; q.shrink_max = -more
        c.collision_settings.distance_min = 0.004; c.collision_settings.collision_quality = 3
        c.collision_settings.use_self_collision = False
        c.point_cache.frame_start = 1; c.point_cache.frame_end = frames
        for i in range(1, frames + 1):
            bpy.context.scene.frame_set(i)
        e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        assert len(e.vertices) == len(o.data.vertices)
        new = [v.co.copy() for v in e.vertices]
        o.modifiers.remove(c); o.vertex_groups.remove(o.vertex_groups["held"])
        for v, w in zip(o.data.vertices, new):
            v.co = w
        o.data.update()
        bpy.context.scene.frame_set(1)
    flesh = b.mesh("flesh", np.ones(len(V), bool), skin)
    flesh.modifiers.new("c", "COLLISION"); flesh.collision.thickness_outer = 0.004; flesh.collision.cloth_friction = 12
    elbow = sk.head("forearm.L").z
    # the shirt, sleeves rolled above the elbow
    s = b.mesh("shirt", ~head & ~foot & ~hand & (V[:, 2] > 0.95) & (V[:, 2] < 1.56), linen)
    D._soften(s, 5, lambda p: p.z < 1.45)
    finer(s)
    D._swell(s, lambda p: 0.013 + 0.006 * noise.noise(p * 9 + seed))
    # below the armpits the sleeves and the trunk are three separate tubes: told apart by what is joined to what, and cut
    # before the cloth falls, while they do not touch yet
    vs, near = s.data.vertices, {}
    for e in s.data.edges:
        a, c = e.vertices
        if vs[a].co.z < 1.27 and vs[c].co.z < 1.27:
            near.setdefault(a, []).append(c); near.setdefault(c, []).append(a)
    arm_of, seen = [abs(v.co.x) > 0.19 for v in vs], set()
    for q in near:
        if q not in seen:
            seen.add(q); tube_, todo = [q], [q]
            while todo:
                for w in near[todo.pop()]:
                    if w not in seen:
                        seen.add(w); tube_.append(w); todo.append(w)
            low = [abs(vs[w].co.x) for w in tube_ if vs[w].co.z < 1.2] or [0]
            print("tube", len(tube_), round(min(low), 3), round(max(low), 3))
            for w in tube_:
                arm_of[w] = min(low) > 0.1
    from mathutils.kdtree import KDTree
    kd = KDTree(len(arm_of))
    for q, v in enumerate(vs):
        kd.insert(v.co, q)
    kd.balance()
    is_arm = lambda p: p.z < 1.26 and arm_of[kd.find(p)[1]]
    D._cut(s, lambda p: min(p.z - (elbow - 0.03 if is_arm(p) else 1.03), max(1.505 + p.y * 0.6 - p.z, (math.hypot(p.x, p.y - 0.005) - 0.092) * 0.7)))
    drape(s, flesh, lambda p: max(smoothstep(1.42, 1.5, p.z), 0.9 * smoothstep(1.08, 1.0, p.z) * (abs(p.x) < 0.19), 0.97 * smoothstep(0.075, 0.0, p.z - elbow) * (abs(p.x) > 0.19)), 0.1)
    for v, on in zip(s.data.vertices, D.on_arm(s)):     # sleeve and side stay apart, so that the cuff follows the arm alone
        k = smoothstep(1.27, 1.2, v.co.z)
        x = abs(v.co.x)
        x += k * (max(0.172 + 0.018 * smoothstep(0.06, 0.02, v.co.z - elbow) - x, 0.0) if on else min(0.163 - x, 0.0))
        v.co.x = math.copysign(x, v.co.x)
    D._rest_uv(s, f)
    for X, sg in (("L", 1), ("R", -1)):      # the rolls
        for r, up in ((0.008, 0.0), (0.012, 0.02)):
            D._hem(s, r, linen, "~arm." + X, lambda p: p.x * sg > 0.13 and elbow - 0.06 < p.z < elbow + 0.04, ell=(1.6, 0.8))
            break
    D._hem(s, 0.006, linen, "~body", lambda p: p.z > 1.42)
    def apart(t):                            # wide legs, but each on its own side
        side = {g.index: (1 if g.name.endswith(".L") else -1) for g in t.vertex_groups if g.name[:5] in ("thigh", "shin.", "foot.")}
        for v in t.data.vertices:
            k = max(v.groups, key=lambda g: g.weight).group if v.groups else -1
            if v.co.z < 0.76 and k in side:
                v.co.x = side[k] * max(v.co.x * side[k], 0.007 * smoothstep(0.76, 0.6, v.co.z) + 0.024 * smoothstep(0.5, 0.25, v.co.z))
    # dungarees: legs, seat and bib in one, cut out under the arms and low at the back
    t = b.mesh("dungarees", legs | (np.isin(bone, ["clavicle.L", "clavicle.R"]) & (V[:, 2] < 1.4)), denim)
    D._still(t)
    D._soften(t, 6)
    finer(t)
    D._swell(t, lambda p: 0.03 + 0.01 * smoothstep(0.95, 0.75, p.z) + 0.007 * noise.noise(p * 8 + seed))
    apart(t)
    drape(t, flesh, lambda p: smoothstep(0.98, 1.06, p.z), 0.075)
    apart(t)
    D._soften(t, 7, lambda p: 0.66 < p.z < 0.9 and abs(p.x) < 0.075)      # where the legs meet
    from mathutils.bvhtree import BVHTree
    over = BVHTree.FromObject(t, bpy.context.evaluated_depsgraph_get())
    for v in s.data.vertices:                # the shirt is tucked in: nowhere through the denim
        if v.co.z < 1.36 and abs(v.co.x) < 0.2:
            hit, n, _, d = over.find_nearest(v.co)
            if hit is not None and d < 0.05 and (v.co - hit).dot(n) > -0.007:
                v.co = hit - n * 0.007
    s.data.update()
    def bib(p):
        front = p.y < 0.0
        top = 1.315 if front else 1.14
        side = (0.125 if front else 0.15) + 1.5 * max(1.1 - p.z, 0.0) - abs(p.x)
        return min(p.z - 0.125, top - p.z, side if p.z > 1.0 else 1.0)
    D._cut(t, bib)
    D._rest_uv(t, f)
    D._hem(t, 0.0045, denim, "~body", lambda p: p.z > 0.95)
    for X, sg in (("L", 1), ("R", -1)):      # turned-up legs
        D._hem(t, 0.010, denim, "~leg." + X, lambda p: p.x * sg > 0 and p.z < 0.3, ell=(2.2, 0.7))
    # braces over the shoulders: on the shirt's surface
    from mathutils.bvhtree import BVHTree
    dg = bpy.context.evaluated_depsgraph_get()
    tree = BVHTree.FromObject(s, dg)
    for sg in (1, -1):
        pts = []
        for i in range(25):
            a = i / 24
            ang = math.radians(-10 + 200 * a)
            x = sg * (0.085 + 0.02 * math.sin(math.pi * a) - 0.05 * smoothstep(0.6, 1.0, a))
            o = Vector((x, -math.cos(ang) * 0.4, 1.28 + math.sin(ang) * 0.42))
            c = Vector((x, 0.0, 1.29))
            hit = tree.ray_cast(o, (c - o).normalized())
            if hit[0]:
                pts.append((*(hit[0] + hit[1] * 0.007), 0.019))
        tube(pts, "~body", denim, 8, 0.02, ell=(1.0, 0.16))
        sphere(0.012, (sg * 0.085, pts[0][1] - 0.006, pts[0][2] + 0.0), "chest", brass, (1, 0.35, 1), 14, 8)
    bpy.data.objects.remove(flesh)
    # skin: head, neck, forearms and hands
    k = b.mesh("skin", head | hand | (np.isin(bone, ["neck", "chest", "clavicle.L", "clavicle.R"]) & (V[:, 2] > 1.44)) | (np.isin(bone, ["forearm.L", "forearm.R", "arm.L", "arm.R"]) & (V[:, 2] < elbow + 0.08)), skin)
    b.mesh("eyes", np.ones(len(V), bool), mat("eye", (0.9, 0.9, 0.9), 0.1), groups=("helper-l-eye", "helper-r-eye"))
    body_i = np.array(sorted({i for g, q, _ in b.faces if g == "body" for i in q}))
    hv = V[body_i][head[body_i]]; lo, hi = hv.min(0), hv.max(0)
    ev = V[[i for g, q, _ in b.faces if g == "helper-l-eye" for i in q]]
    ez, ey = ev[:, 2].mean(), ev[:, 1].mean()
    cy = (lo[1] + hi[1]) / 2 + 0.006; hw, hd = (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2
    print("head", lo.round(3), hi.round(3), "eyes", ez.round(3), ey.round(3))
    # a full beard: the jaw's own surface again, standing off it, thinning toward the cheeks (vertex height kept in the UV2)
    chin = lo[2]
    o = b.mesh("beard", head | (bone == "neck"), beard)
    mouth = ez - 0.076
    def field(p):
        up = smoothstep(0.02, 0.085, p.y - lo[1])            # how far round to the ear
        top = mouth + 0.017 + 0.045 * up
        low = chin - 0.02
        lip = math.hypot(p.x / 0.026, (p.z - mouth + 0.002) / 0.0065) - 1.0
        nose = 0.05 if p.z < mouth + 0.02 or abs(p.x) > 0.02 else -1.0
        return min(top - p.z, p.z - low, (cy + 0.002) - p.y, lip * 0.02, nose, (abs(p.x) - 0.012) * 0.0 + 1.0)
    D._cut(o, field)
    def grow(p):
        e = smoothstep(0.0, 0.05, field(p))
        lengthen = smoothstep(mouth - 0.01, chin, p.z) * smoothstep(0.075, 0.01, p.y - lo[1])
        return 0.0012 + e * (0.007 + 0.02 * lengthen) + e * 0.004 * noise.noise(p * 55 + seed)
    D._swell(o, grow)
    b2 = o.data.uv_layers.new(name="UV2")
    for l in o.data.loops:
        p = o.data.vertices[l.vertex_index].co
        b2.data[l.index].uv = (smoothstep(0.0, 0.06, field(p)), 0.0)
    # four layers of it, from the skin to the tips: the shader keeps fewer hairs in each
    full = [v.co.copy() for v in o.data.vertices]
    root = [v.co - v.normal * grow(v.co) for v in o.data.vertices]
    for q in range(1, 5):
        c = o.copy(); c.data = o.data.copy(); bpy.context.scene.collection.objects.link(c)
        for v, a, r in zip(c.data.vertices, full, root):
            v.co = r.lerp(a, 0.35 + 0.2 * q) + Vector((0, 0, -0.0012 * q))
        for l in c.data.uv_layers["UV2"].data:
            l.uv = (l.uv[0], q / 4)
    for v, a, r in zip(o.data.vertices, full, root):
        v.co = r.lerp(a, 0.3)
    # hair at the back and sides, under the helmet
    D._shell((0, cy + 0.006, ez), (hw + 0.002, hd + 0.004, hi[2] - ez + 0.003), beard, lambda d: min(d.z + 0.62 * smoothstep(-0.05, 0.4, d.y) - 0.16, 0.34 - d.z), thick=0.006)
    # neckerchief
    for q, (r, up) in enumerate(((0.017, 0.0), (0.014, 0.014))):
        a = []
        for i in range(29):
            w = math.tau * i / 28
            a.append((0.074 * math.sin(w), 0.004 - 0.084 * math.cos(w), 1.497 + up + 0.034 * (0.5 - 0.5 * math.cos(w)) + 0.004 * math.sin(w * 5 + q), r))
        tube(a, "~body", scarf, 10, 0.014, ell=(0.75, 1.1), lateral=(0, 0, 1))
    sphere(0.02, (0.0, -0.1, 1.483), "chest", scarf, (1.1, 0.8, 0.9), 16, 10)
    for sg in (1, -1):
        tube([(0.004 * sg, -0.102, 1.48, 0.013), (0.024 * sg, -0.113, 1.45, 0.02), (0.036 * sg, -0.12, 1.415, 0.013), (0.04 * sg, -0.12, 1.395, 0.003)], "chest", scarf, 10, 0.01, ell=(1.2, 0.3))
    D.BOOT["miner"] = 0.2
    D.boots(b, sk, "miner", leather, sole, lace)
    for o in bpy.context.scene.objects:       # what was modelled from tubes and shells gets its place as well
        if o.type == "MESH" and o.name.split(".")[0] not in ("skin", "eyes", "beard", "shirt", "dungarees"):
            m = o.data.materials[0].name if o.data.materials else ""
            if m.split(".")[0] in ("denim", "linen", "scarf", "leather", "sole", "lace", "brass"):
                o.data.transform(o.matrix_world); o.matrix_world.identity()
                D._rest_uv(o, lambda p: 0.2)


def P(base, **kw):
    d = dict(base); d.update({k.replace("_", ".") if k[-2:] in ("_L", "_R") and not k.startswith("ik") else k: v for k, v in kw.items()})
    return d


def feet(l, r):
    return {"ik_foot.L": l, "ik_foot.R": r, "ikw.L": 1.0, "ikw.R": 1.0}


def actions(sk):
    stand = {**feet((0.13, 0.05, 0.09, 0, 14), (-0.13, -0.04, 0.09, 0, 10)), "root": (0, 0, -0.03), "hips": (3, 0, 0), "spine": (5, 0, 0), "chest": (6, 0, 0), "neck": (-4, 0, 0), "head": (-6, 0, 0),
             "arm.L": (6, 0, 12), "arm.R": (6, 0, 12), "forearm.L": (28, 0, 0), "forearm.R": (28, 0, 0)}
    A = {}
    k = {}
    for i in range(0, 91, 5):
        t = i / 90; w = math.sin(math.tau * t); br = math.sin(math.tau * t * 3)
        k[i + 1] = {**stand, "root": (0.02 * w, 0, -0.03 - 0.004 * abs(w)), "chest": (6 + 1.3 * br, 2 * w, 0), "spine": (5, 2 * w, 0),
                    "neck": (-4, 8 * math.sin(math.tau * t - 0.6), 0), "head": (-6 + 2 * w, 16 * math.sin(math.tau * t - 0.8), 0), "clavicle.L": (0, 0, br), "clavicle.R": (0, 0, br)}
    A["idle"] = Anim(k, loop=True)
    k = {}
    for i in range(0, 13, 3):        # waiting, a boot tapping, hands on hips
        u = math.sin(math.pi * i / 12)
        k[i + 1] = {**stand, "ik_foot.R": (-0.14, 0.05, 0.09 + 0.018 * u, 20 * u, 16), "arm.L": (-18, 40, 42), "arm.R": (-18, 40, 42), "forearm.L": (92, 0, 0), "forearm.R": (92, 0, 0),
                    "head": (-4 + 2 * u, -14, 0), "chest": (0, -5, 0), "spine": (0, -4, 0)}
    A["tap"] = Anim(k, loop=True)
    base = {"spine": (9, 0, 0), "chest": (9, 0, 0), "neck": (-9, 0, 0), "head": (-12, 0, 0), "root": (0, 0, -0.05)}
    A["run"] = gait(sk, 18, 2.3, 0.4, lift=0.24, strike=6, push=42, bob=-0.035, drop=-0.05, arm_swing=44, elbow=72, elbow_swing=22, lean=8, base=base, step=1)
    k = {}
    for i in range(0, 21, 2):        # up or down a shaft: hands and boots on its wall in turn
        a = math.tau * i / 20; u, d = math.sin(a), -math.sin(a)
        L = lambda q: max(math.cos(a) * q, 0.0)
        k[i + 1] = {"root": (0.02 * u, 0.0, -0.1 + 0.02 * math.cos(2 * a)), "hips": (12, 0, 5 * u), "spine": (4, 4 * u, -5 * u), "chest": (0, 6 * u, -5 * u), "neck": (-8, 0, 0), "head": (-22, -5 * u, 0),
                    **feet((0.17, 0.2, 0.25 - 0.17 * u, -30, 22), (-0.17, 0.2, 0.25 - 0.17 * d, -30, 22)),
                    "arm.L": (128 + 26 * u, 0, 22), "arm.R": (128 + 26 * d, 0, 22), "forearm.L": (52 - 30 * u, 0, 0), "forearm.R": (52 - 30 * d, 0, 0), "hand.L": (-25, 0, 0), "hand.R": (-25, 0, 0)}
    A["climb"] = Anim(k, loop=True)
    push = {"spine": (22, 0, 0), "chest": (16, 0, 0), "neck": (-16, 0, 0), "head": (-14, 0, 0), "root": (0, 0.0, -0.13), "arm.L": (70, 0, 10), "arm.R": (70, 0, 10), "hand.L": (-50, 0, 0), "hand.R": (-50, 0, 0)}
    g = gait(sk, 22, 1.2, 0.62, lift=0.1, strike=2, push=40, bob=0.01, drop=-0.13, arm_swing=0, elbow=42, elbow_swing=0, lean=0, base=push, step=1, reach=0.25)
    A["push"] = g
    k = {}
    for i, (rt, sp, tw, up, fo) in enumerate([(0.0, 8, 22, 28, 88), (0.02, 16, 0, 52, 52), (0.07, 24, -14, 66, 22), (0.03, 14, 2, 50, 56), (0.0, 8, 22, 28, 88)]):
        k[1 + i * 3] = {**feet((0.15, 0.24, 0.09, 0, 10), (-0.15, -0.2, 0.09, 0, 30)), "root": (0, rt, -0.12), "hips": (8, tw * 0.3, 0), "spine": (sp, tw * 0.4, 0), "chest": (sp * 0.7, tw * 0.5, 0), "neck": (-sp * 0.5, -tw * 0.5, 0),
                        "head": (-sp * 0.6, -tw * 0.5, 0), "arm.R": (up, 0, 14), "arm.L": (up + 10, 20, 6), "forearm.R": (fo, 0, 0), "forearm.L": (fo * 0.8, 0, 0), "hand.R": (-20, 0, 0), "hand.L": (-20, 0, 0)}
    A["dig"] = Anim(k, loop=True)
    low = {**stand, "root": (0, 0, -0.1), "arm.L": (150, 0, 26), "arm.R": (150, 0, 26), "forearm.L": (46, 0, 0), "forearm.R": (46, 0, 0), "chest": (-6, 0, 0), "head": (-14, 0, 0), "spine": (-2, 0, 0)}
    high = {**low, "root": (0, 0, -0.01), "arm.L": (168, 0, 20), "arm.R": (168, 0, 20), "forearm.L": (10, 0, 0), "forearm.R": (10, 0, 0), "head": (-22, 0, 0)}
    A["cheer"] = Anim({1: low, 6: high, 10: {**high, "root": (0, 0, -0.02)}, 19: low}, loop=True)
    k = {}
    for i in range(0, 121, 10):       # holding the lantern up over the trolley, leaning in to see
        t = i / 120; w = math.sin(math.tau * t); br = math.sin(math.tau * t * 3)
        k[i + 1] = {**feet((0.12, 0.12, 0.09, 0, 8), (-0.13, -0.1, 0.09, 0, 24)), "root": (0.01 * w, 0.03, -0.045), "hips": (6, 6, 0), "spine": (10, 4 + w, 0), "chest": (8 + br, 4, 0), "neck": (4, -4, 0), "head": (8 + 2 * w, -6 + 7 * w, 3),
                    "arm.L": (98 + 2 * w, 0, 14), "forearm.L": (34 + 2 * w, 45, 0), "hand.L": (-10, 35, 0), "arm.R": (4, 0, 10), "forearm.R": (24 + br, 0, 0)}
    A["lamp"] = Anim(k, loop=True)
    return A


clear()
sk = Skeleton(proportions())
person(sk)
rig_export("miner", OUT, actions(sk), skeleton=sk, fps=FPS)
