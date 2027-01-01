"""Four Torches' heroes on real bodies (mh_body.py, MakeHuman, CC0), dressed by Ingot Run's tailor (ingot_people.py):
  knight        plate over a red surcoat and mail, a great helm with a crest, a cape, a battle axe and a torch
  shieldmaiden  a blue tunic, a fur collar, mail sleeves, a nasal helm with wings, braids, a sword and a round shield
  mage          a long yellow robe, a broad pointed hat, a white beard, a staff with a burning crystal
  ranger        a green tunic and hood, leather bracers, a quiver, a longbow
Actions: idle, run, attack (0.3 s), hurt, die, cheer. UV2 is the cloth's resting place (metres x 3), for scans that stay
put on a moving body. Deterministic; output CC BY-SA 4.0.
Run: MH_SRC=... blender -b --factory-startup -P tools/blender/fourtorches_heroes.py -- <models dir> [names]"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from humanoid import *
import ingot_characters as C
import ingot_people as T
import frostpeak_dress as D

OUT = T.OUT
WANT = T.WANT
SCALE = 0.62
TRIANGLES = 34000
K = T.K
YM, OM, FM = "caucasian-male-young", "caucasian-male-old", "caucasian-female-young"
T.BUILD.update({
    "knight": ({YM: 0.6, OM: 0.4, "universal-male-young-maxmuscle-averageweight": 0.8}, "tunic"),
    "shieldmaiden": ({FM: 1.0, "universal-female-young-averagemuscle-averageweight": 1.0}, "tunic"),
    "mage": ({OM: 1.0, "universal-male-old-averagemuscle-averageweight": 1.0}, "tunic"),
    "ranger": ({YM: 1.0, "universal-male-young-averagemuscle-averageweight": 1.0}, "tunic")})
GRIP = {}


def glow(name, color, power):
    m = mat(name, color, 0.4)
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Emission Color"].default_value = (*color, 1)
    b.inputs["Emission Strength"].default_value = power
    return m


def lathe(prof, c, bone, material, segs=32, sy=1.0, fold=None):
    """A turned shape about the vertical through c; fold(angle, k) -> a factor on the radius."""
    bm = bmesh.new(); rows = []
    for j, (r, z) in enumerate(prof):
        k = j / (len(prof) - 1)
        rows.append([bm.verts.new((c[0] + r * (fold(a, k) if fold else 1) * math.sin(a), c[1] - r * sy * (fold(a, k) if fold else 1) * math.cos(a), c[2] + z))
                     for a in (math.tau * i / segs for i in range(segs))])
    for p, q in zip(rows, rows[1:]):
        for i in range(segs):
            bm.faces.new((p[i], p[(i + 1) % segs], q[(i + 1) % segs], q[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("lathe"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("lathe", me); bpy.context.scene.collection.objects.link(o)
    return tag(o, bone, material)


def skirt(material, top, hem, r0, r1, folds, seed, sy=0.8):
    """Cloth hanging from the waist in deep, uneven folds; it follows both thighs."""
    def fold(a, k):
        w = math.sin(a * folds + 1.3 * math.sin(a * 2 + seed)) + 0.5 * math.sin(a * (folds * 2 - 3) + seed * 2)
        return 1 + 0.075 * k ** 0.8 * w
    n = 14
    o = lathe([(r0 + (r1 - r0) * (i / n) ** 0.85, top + (hem - top) * i / n) for i in range(n + 1)], (0, 0.01, 0), "~skirt", material, 72, sy, fold)
    D._solid(o, 0.008)
    return o


def plate(t, name, pick, swell, material, soft=8, thick=0.006):
    """Hammered plate: the body's own shape under it, smoothed, standing off it, with a turned edge."""
    o = t.b.mesh(name, pick, material)
    D._soften(o, soft)
    t.finer(o)
    D._swell(o, lambda p: swell)
    D._solid(o, thick)
    return o


def weapon(t, X):
    """Where a closed hand holds a haft: the middle of the fist. At rest hafts point forward (-Y): a bent elbow raises them."""
    V = t.V[t.bone == "hand." + X]
    c = Vector(((V.min(0) + V.max(0)) / 2).tolist())
    return c + Vector((0, -0.005, -0.012))


def flame(c, bone, h, hot, soft):
    for r, k, m in ((0.30, 1.0, soft), (0.17, 0.62, hot)):
        lathe([(0.001, 0), (r * h * 0.8, 0.12 * h * k), (r * h, 0.3 * h * k), (r * h * 0.6, 0.62 * h * k), (0.001, h * k)], c, bone, m, 12)


def torch(kind, a, d, bone, long=0.44):
    wood, wrap = mat(kind + "_torch_wood", (0.3, 0.2, 0.1), 0.8), mat(kind + "_torch_wrap", (0.2, 0.15, 0.1), 0.9)
    a = Vector(a); d = Vector(d).normalized(); b = a + d * long
    tube([(*(a - d * 0.1), 0.014), (*b, 0.019)], bone, wood, 10)
    tube([(*(b - d * 0.07), 0.02), (*(b - d * 0.05), 0.032), (*(b + d * 0.03), 0.036), (*(b + d * 0.05), 0.02)], bone, wrap, 12)
    flame_at = []
    for o_ in range(1):
        before = set(bpy.context.scene.objects)
        flame((0, 0, 0), bone, 0.2, glow(kind + "_torch_core_glow", (1.0, 0.72, 0.3), 2.2), glow(kind + "_torch_glow", (1.0, 0.36, 0.06), 1.1))
        M = Matrix.Translation(b + d * 0.02) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4()
        for o in set(bpy.context.scene.objects) - before:
            o.data.transform(M)


def extrude(poly, c, u, v, thick, bone, material):
    """A flat shape of outline poly (in u, v about c), sharpened at its rim."""
    c, u, v = Vector(c), Vector(u).normalized(), Vector(v).normalized(); n = u.cross(v)
    bm = bmesh.new()
    mid = [Vector((0, 0))] ; m = sum((Vector(p) for p in poly), Vector((0, 0))) / len(poly)
    ring = [bm.verts.new(c + u * x + v * y) for x, y in poly]
    for s in (-1, 1):
        inner = [bm.verts.new(c + u * (m.x + (x - m.x) * 0.72) + v * (m.y + (y - m.y) * 0.72) + n * s * thick / 2) for x, y in poly]
        for i in range(len(poly)):
            j = (i + 1) % len(poly)
            bm.faces.new((ring[i], ring[j], inner[j], inner[i]))
        bm.faces.new(inner)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("blade"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("blade", me); bpy.context.scene.collection.objects.link(o)
    return tag(o, bone, material, smooth=False)


def cape(t, material, top, hem, wide, seed):
    """Hangs from the shoulders down the back in folds: the chest carries its top, the hips and the legs its hem."""
    bm = bmesh.new(); n, m = 40, 18; g = []
    for j in range(m + 1):
        k = j / m; row = []
        for i in range(n + 1):
            u = i / n * 2 - 1; a = u * (1.5 - 0.25 * k)
            r = 0.165 + (wide - 0.165) * k ** 0.9
            f = 0.016 * k ** 0.6 * (math.sin(u * 15 + seed) + 0.5 * math.sin(u * 27 + 2 * seed))
            row.append(bm.verts.new(((r + f) * math.sin(a) * 1.12, 0.03 + 0.05 * k + (r * 0.82 + f) * math.cos(a), top + (hem - top) * k - 0.03 * abs(u) ** 2 * (1 - k))))
        g.append(row)
    for j in range(m):
        for i in range(n): bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("cape"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("cape", me); bpy.context.scene.collection.objects.link(o)
    tag(o, "=", material); D._solid(o, 0.008)
    for name in ("chest", "hips", "thigh.L", "thigh.R"): o.vertex_groups.new(name=name)
    for v in o.data.vertices:
        k = K(1.35, 0.75, v.co.z); leg = K(0.95, 0.35, v.co.z) * 0.3; side = K(-0.1, 0.1, v.co.x)
        for name, w in (("chest", 1 - k), ("hips", k * (1 - leg)), ("thigh.L", k * leg * side), ("thigh.R", k * leg * (1 - side))):
            if w > 0.004: o.vertex_groups[name].add([v.index], w, "REPLACE")
    return o


def repaint(to, of="tunic"):
    """What the tailor made in his own cloth (hems too) takes the hero's."""
    for o in bpy.context.scene.objects:
        if o.type == "MESH":
            for i, m in enumerate(o.data.materials):
                if m and m.name == of: o.data.materials[i] = mat(to, (0.5, 0.5, 0.5), 0.9)


def dress(t, cloth, cuff, hem, loose=0.016):
    """The tunic: the tailor's coat down to the hips, in this hero's cloth."""
    s = t.coat("tunic", cuff, 0.90, loose, 0.05)
    repaint(cloth)
    return s, BVHTree.FromObject(s, bpy.context.evaluated_depsgraph_get())


def hose(t, cloth, hem):
    o = t.trousers("slacks", hem, 0.014, "")
    repaint(cloth, "slacks")
    return o


def boots(t, kind, high):
    D.BOOT[kind] = high
    D.boots(t.b, t.sk, kind, mat(kind + "_leather", (0.2, 0.12, 0.07), 0.6), mat(kind + "_leather_sole", (0.05, 0.04, 0.03), 0.9), mat(kind + "_leather_lace", (0.15, 0.1, 0.06), 0.9))


# ------------------------------------------------------------------ the movements

def actions(hold, style):
    """hold: how the arms carry what they carry, added to everything."""
    st = {"heavy": style == "chop", "arms": lambda br: {k: (v[0] + (2 * br if k.startswith("forearm") else 0), v[1], v[2]) for k, v in hold.items()}}
    a = {"idle": C.idle(st)}
    base = dict(hold); base["head"] = (-6, 0, 0)
    a["run"] = gait(C.SK, 14, 2.0, 0.36, lift=0.24, lift_at=0.38, strike=10, push=42, bob=-0.03, drop=-0.06, lean=13, arm_swing=18, arm_out=8, elbow=0, elbow_swing=10,
                    pelvis_yaw=10, pelvis_roll=4, shoulder_yaw=10, reach=0.42, width=0.12, base=base)
    lunge = {"ik_foot.L": (0.13, 0.34, 0.09, 0, 8), "ik_foot.R": (-0.13, -0.26, 0.10, -14, 24), "ikw.L": 1.0, "ikw.R": 1.0, "root": (0, 0.10, -0.10)}
    rest = C.P(lunge, **hold)
    if style in ("chop", "slash"):
        x = 1 if style == "chop" else 2
        wind = C.P(rest, **{"root": (0, 0.0, -0.07), "spine": (-6, -14 * x, 0), "chest": (-10, -16 * x, 0), "arm.R": (150 if x == 1 else 118, 0, 24 * x), "forearm.R": (88, 0, 0), "clavicle.R": (0, 0, 16), "head": (2, 12 * x, 0)})
        blow = C.P(rest, **{"root": (0, 0.20, -0.15), "spine": (16, 14 * x, 0), "chest": (18, 16 * x, 0), "arm.R": (72, 0, 8 - 24 * (x - 1)), "forearm.R": (14, 0, 0), "hand.R": (-34, 0, 0), "clavicle.R": (14, 0, 0), "head": (-14, -14 * x, 0)})
        after = C.P(blow, **{"arm.R": (46, 0, 0 - 24 * (x - 1)), "root": (0, 0.20, -0.17)})
    elif style == "cast":
        wind = C.P(rest, **{"root": (0, -0.02, -0.05), "spine": (-6, 0, 0), "chest": (-10, -8, 0), "arm.R": (62, 0, 14), "forearm.R": (78, 0, 0), "arm.L": (50, 0, 30), "forearm.L": (100, 0, 0)})
        blow = C.P(rest, **{"root": (0, 0.16, -0.10), "spine": (10, 4, 0), "chest": (12, 8, 0), "arm.R": (84, 0, 4), "forearm.R": (16, 0, 0), "hand.R": (22, 0, 0), "arm.L": (92, 0, 6), "forearm.L": (10, 0, 0), "head": (-10, 0, 0)})
        after = C.P(blow, **{"arm.R": (80, 0, 4)})
    else:
        aim = {"spine": (0, -22, 0), "chest": (0, -30, 0), "neck": (0, 20, 0), "head": (0, 28, 0), "arm.L": (70, 0, 52), "forearm.L": (4, 0, 0), "hand.L": (0, 0, 0)}
        wind = C.P(rest, **aim, **{"arm.R": (64, 0, 78), "forearm.R": (138, 0, 0)})
        blow = C.P(rest, **aim, **{"arm.R": (50, 0, 92), "forearm.R": (116, 0, 0)})
        after = C.P(blow, **{"arm.R": (44, 0, 96), "forearm.R": (104, 0, 0)})
    a["attack"] = Anim({1: after, 4: wind, 6: blow, 7: after, 10: after}, loop=True)
    ready = C.P(C.stand(1.1), **hold)
    jolt = C.P(ready, **{"root": (0, -0.09, -0.05), "spine": (-12, 0, 0), "chest": (-14, 8, 0), "neck": (-6, 0, 0), "head": (-16, 0, 0)})
    a["hurt"] = Anim({1: ready, 3: jolt, 8: ready})
    a["die"] = C.die(st)
    a["cheer"] = Anim({f: C.P(k, **{b: v for b, v in hold.items() if b.endswith(".L")}) for f, k in C.cheer(st).keys.items()}, loop=True)
    return a


def rest_uv(o):
    """UV2: each face laid flat from where it rests, along the axis it faces."""
    T.cut_threads(o)
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    m = o.modifiers.new("less", "DECIMATE"); m.ratio = min(1.0, TRIANGLES / n)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_move_to_index(modifier="less", index=0)
    bpy.ops.object.modifier_apply(modifier="less")
    me = o.data
    while len(me.uv_layers) > 1: me.uv_layers.remove(me.uv_layers[-1])
    if not me.uv_layers: me.uv_layers.new(name="UVMap")
    u = me.uv_layers.new(name="UV2").data
    for p in me.polygons:
        n = [abs(x) for x in p.normal]; ax = n.index(max(n)); i, j = [(1, 2), (0, 2), (0, 1)][ax]
        for l in p.loop_indices:
            c = me.vertices[me.loops[l].vertex_index].co
            u[l].uv = (c[i] * 3, c[j] * 3)


def save(t, kind, hold, style):
    t.finish()
    for m in list(bpy.data.materials):              # every surface says whose it is: torch_photo.gd reads the names
        if not m.name.startswith(kind): m.name = kind + "_" + m.name
    rig_export(kind, OUT, actions(hold, style), SCALE, skeleton=t.sk, fps=30, on_mesh=rest_uv)


# ------------------------------------------------------------------ the four

def knight():
    t = T.Tailor("knight"); sk, V, bone = t.sk, t.V, t.bone
    steel, gold, red = mat("knight_steel", (0.6, 0.62, 0.66), 0.3, 0.9), mat("knight_gold", (0.9, 0.65, 0.2), 0.3, 0.9), mat("knight_team", (0.7, 0.05, 0.04), 0.7)
    mail, leather, dark = mat("knight_mail", (0.3, 0.3, 0.33), 0.5, 0.8), mat("knight_leather", (0.2, 0.12, 0.07), 0.6), mat("knight_slit", (0.01, 0.01, 0.01), 0.9)
    is_ = lambda *n: np.isin(bone, n)
    s, tree = dress(t, "knight_team", t.elbow + 0.02, 0.9)
    skirt(red, 1.03, 0.56, 0.165, 0.265, 9, 1.0)
    plate(t, "mail", (is_("arm.L", "arm.R", "forearm.L", "forearm.R", "thigh.L", "thigh.R", "shin.L", "shin.R", "hips", "neck", "hand.L", "hand.R")), 0.007, mail, 2, 0.002)
    plate(t, "cuirass", is_("chest", "spine") & (V[:, 2] > 1.06) & (V[:, 2] < 1.47), 0.042, steel, 14)
    for X in "LR":
        plate(t, "vambrace", is_("forearm." + X) & (V[:, 2] > 0.93), 0.016, steel, 6)
        plate(t, "greave", is_("shin." + X) & (V[:, 2] < 0.49) & (V[:, 2] > 0.13), 0.02, steel, 8)
        sg = 1 if X == "L" else -1; k = sk.head("shin." + X); a = sk.head("arm." + X)
        sphere(0.072, (k.x, k.y - 0.03, k.z), "~leg." + X, steel, (0.9, 0.75, 1.0), 20, 12)
        for i in range(3):                  # shoulder plates, one under the other
            sphere(0.108 - 0.011 * i, (a.x + sg * (0.012 + 0.014 * i), a.y, a.z + 0.012 - 0.052 * i), "arm." + X if i else "~arm." + X, steel, (1.0, 1.05, 0.72), 26, 14)
        e = sk.head("forearm." + X); sphere(0.056, (e.x, e.y + 0.012, e.z), "~arm." + X, steel, (0.9, 1, 1), 18, 10)
    t.around(tree, 1.035, 0.02, leather, 0.008); box((0.06, 0.014, 0.05), (0, -0.165, 1.035), "~body", gold, bevel=0.005)
    boots(t, "knight", 0.2)
    b = t.b; body_i = np.array(sorted({i for g, q, _ in b.faces if g == "body" for i in q})); hv = V[body_i][t.head[body_i]]; lo, hi = hv.min(0), hv.max(0)
    cy, r = (lo[1] + hi[1]) / 2 + 0.002, (hi[1] - lo[1]) / 2 + 0.026; z0 = lo[2] - 0.015; h = hi[2] - z0 + 0.03
    def snout(a, k): return 1 + 0.10 * max(math.cos(a), 0) ** 5 * K(0.9, 0.3, abs(k - 0.35) * 2)
    lathe([(r * 0.80, 0), (r * 0.93, h * 0.12), (r * 0.98, h * 0.45), (r * 1.0, h * 0.62), (r * 0.97, h * 0.80), (r * 0.80, h * 0.94), (r * 0.45, h * 0.995), (0.001, h)], (0, cy, z0), "head", steel, 40, 1.05, snout)
    eye = z0 + h * 0.56
    for sg in (1, -1):
        tube([(sg * 0.014, cy - r * 1.145, eye, 0.006), (sg * 0.045, cy - r * 1.07, eye, 0.006), (sg * 0.08, cy - r * 0.84, eye, 0.005)], "head", dark, 8, 0.01, ell=(1, 0.8))
        for i in range(4):
            sphere(0.0045, (sg * (0.022 + 0.014 * (i % 2)), cy - r * (1.10 - 0.02 * (i % 2)), z0 + h * (0.22 + 0.06 * (i // 2))), "head", dark, segs=8, rings=6)
    tube([(0, cy - r * 1.17, z0 + h * q, 0.009) for q in (0.08, 0.3, 0.5, 0.66)] + [(0, cy - r * 1.06, z0 + h * 0.8, 0.008)], "head", gold, 8, 0.02)
    tube([(r * 1.02 * math.sin(a), cy - r * 1.07 * (1 + 0.06 * max(math.cos(a), 0) ** 5) * math.cos(a), eye + 0.02, 0.008) for a in np.linspace(0, math.tau, 41)], "head", gold, 8, 0.012, lateral=(0, 0, 1))
    for i in range(17):                     # the crest: horsehair, tuft by tuft
        q = i / 16; a = math.radians(-50 + 175 * q); c = Vector((0, cy + r * 0.9 * math.sin(a), z0 + h * 0.62 + (h * 0.40) * math.cos(a))); d = Vector((0, math.sin(a) * 0.8 + 0.25, math.cos(a) + 0.15)).normalized()
        ln = 0.075 + 0.02 * math.sin(i * 2.4)
        tube([(*c, 0.016), (*(c + d * ln * 0.6), 0.019), (*(c + d * ln + Vector((0, 0.025, -0.01))), 0.004)], "head", red, 8, 0.015, ell=(0.7, 1.2))
    cape(t, red, 1.49, 0.22, 0.34, 0.7)
    for sg in (1, -1): sphere(0.026, (sg * 0.135, -0.055, 1.47), "chest", gold, (1, 0.6, 1), 14, 10)
    g = weapon(t, "R"); wood = mat("knight_wood", (0.3, 0.2, 0.1), 0.8)
    tube([(g.x, g.y + 0.30, g.z, 0.017), (g.x, g.y - 0.62, g.z, 0.015)], "hand.R", wood, 10)
    for y in (0.29, -0.50, -0.63): tube([(g.x, g.y + y + 0.02, g.z, 0.022), (g.x, g.y + y - 0.02, g.z, 0.022)], "hand.R", steel, 12)
    for sg in (1, -1):                      # two blades, edge up and edge down: whichever way the arm swings, one leads
        extrude([(-0.03, 0.02), (0.03, 0.02), (0.06, 0.09), (0.13, 0.17), (0.05, 0.205), (-0.05, 0.205), (-0.13, 0.17), (-0.06, 0.09)], (g.x, g.y - 0.565, g.z), (0, 1, 0), (0, 0, sg), 0.022, "hand.R", steel)
    l = weapon(t, "L"); torch("knight", l, (0, -1, 0.05), "hand.L")
    hold = {"arm.R": (10, 0, 14), "forearm.R": (40, -18, 0), "arm.L": (12, 0, 24), "forearm.L": (48, -24, 0)}
    save(t, "knight", hold, "chop")


def shieldmaiden():
    t = T.Tailor("shieldmaiden"); sk, V, bone = t.sk, t.V, t.bone
    steel, gold, blue = mat("shieldmaiden_steel", (0.6, 0.62, 0.66), 0.3, 0.9), mat("shieldmaiden_gold", (0.9, 0.65, 0.2), 0.3, 0.9), mat("shieldmaiden_team", (0.05, 0.15, 0.7), 0.7)
    mail, leather, fur, white = mat("shieldmaiden_mail", (0.3, 0.3, 0.33), 0.5, 0.8), mat("shieldmaiden_leather", (0.2, 0.12, 0.07), 0.6), mat("shieldmaiden_fur", (0.5, 0.4, 0.3), 0.9), mat("shieldmaiden_white", (0.85, 0.83, 0.78), 0.8)
    is_ = lambda *n: np.isin(bone, n)
    s, tree = dress(t, "shieldmaiden_team", t.elbow + 0.06, 0.9, 0.013)
    hose(t, "shieldmaiden_legging", 0.33)
    skirt(blue, 1.05, 0.60, 0.15, 0.25, 8, 2.0)
    plate(t, "mail", is_("arm.L", "arm.R", "forearm.L", "forearm.R") & (V[:, 2] > 0.99), 0.008, mail, 2, 0.002)
    plate(t, "bodice", is_("chest", "spine") & (V[:, 2] > 1.06) & (V[:, 2] < 1.36), 0.030, leather, 12)
    for X in "LR":
        plate(t, "bracer", is_("forearm." + X) & (V[:, 2] > 0.93) & (V[:, 2] < 1.06), 0.014, leather, 6)
    t.around(tree, 1.05, 0.02, leather, 0.02); sphere(0.036, (0, -0.165, 1.05), "~body", gold, (1, 0.4, 1), 18, 10)
    boots(t, "shieldmaiden", 0.36)
    for j in range(3):                      # a collar of fur, lock upon lock
        for i in range(34):
            a = math.tau * (i + 0.5 * j) / 34; r = 0.095 + 0.045 * j
            c = Vector((r * 1.25 * math.sin(a), 0.012 - r * 0.95 * math.cos(a), 1.535 - 0.026 * j)); d = Vector((math.sin(a) * 1.0, -math.cos(a) * 0.9, -0.75)).normalized()
            w = 0.055 + 0.015 * math.sin(i * 3.7 + j)
            tube([(*c, 0.015), (*(c + d * w * 0.6), 0.016), (*(c + d * w), 0.003)], "chest", fur, 6, 0.02)
    hair = mat("shieldmaiden_hair", (0.6, 0.4, 0.15), 0.7)
    t.face(hair)
    ez, cy, hw, hd, hi, lo = t.ez, t.cy, t.hw, t.hd, t.hi, t.lo
    D._shell((0, cy, ez + 0.03), (hw + 0.018, hd + 0.022, hi[2] - ez - 0.008), steel, lambda d: d.z + 0.06, thick=0.006)
    tube([((hw + 0.02) * math.sin(a), cy - (hd + 0.024) * math.cos(a), ez + 0.034, 0.012) for a in np.linspace(0, math.tau, 37)], "head", gold, 8, 0.012, ell=(1.3, 0.5), lateral=(0, 0, 1))
    tube([(0, lo[1] - 0.012, ez + 0.04, 0.010), (0, lo[1] - 0.016, ez - 0.02, 0.009)], "head", gold, 8, 0.01, ell=(1.2, 0.5))
    tube([(0, cy - (hd + 0.02) * math.cos(a), ez + 0.03 + (hi[2] - ez + 0.0) * math.sin(a), 0.009) for a in np.linspace(0.05, math.pi - 0.05, 17)], "head", gold, 8, 0.012, ell=(1.5, 0.5))
    for sg in (1, -1):                      # wings: five feathers a side
        for i in range(5):
            a0 = Vector((sg * (hw + 0.018), cy + 0.01 + 0.012 * i, ez + 0.045)); d = Vector((sg * 0.28, 0.20 + 0.17 * i, 1.0 - 0.13 * i)).normalized(); ln = 0.20 - 0.022 * i
            tube([(*a0, 0.010), (*(a0 + d * ln * 0.5), 0.019), (*(a0 + d * ln * 0.85), 0.014), (*(a0 + d * ln), 0.002)], "head", white, 8, 0.02, ell=(0.25, 1.1))
        bx = []                             # a braid over each shoulder
        for i in range(25):
            q = i / 24; bx.append((sg * (hw - 0.004 + 0.045 * K(0, 0.5, q)), cy - 0.02 - 0.115 * K(0.25, 0.7, q), ez - 0.05 - 0.34 * q, 0.019 * (1 + 0.22 * math.sin(i * 2.1)) * (1 - 0.5 * K(0.85, 1, q))))
        tube(bx, "chest", hair, 8, 0.008)
    g = weapon(t, "R")
    tube([(g.x, g.y + 0.085, g.z, 0.014), (g.x, g.y - 0.075, g.z, 0.013)], "hand.R", leather, 10); sphere(0.026, (g.x, g.y + 0.105, g.z), "hand.R", gold, segs=14, rings=10)
    box((0.03, 0.026, 0.19), (g.x, g.y - 0.085, g.z), "hand.R", gold, bevel=0.008)
    extrude([(0.0, -0.030), (0.0, 0.030), (-0.66, 0.022), (-0.76, 0.0), (-0.66, -0.022)], (g.x, g.y - 0.09, g.z), (0, 1, 0), (0, 0, 1), 0.012, "hand.R", steel)
    f = (sk.head("forearm.L") + sk.tail("forearm.L")) / 2; c = Vector((f.x + 0.075, f.y, f.z - 0.03))      # the shield, on the forearm, facing out
    before = set(bpy.context.scene.objects)
    lathe([(0.055, 0.050), (0.06, 0.02), (0.18, 0.012), (0.29, -0.012), (0.30, -0.03), (0.17, -0.014), (0.001, -0.012)], (0, 0, 0), "forearm.L", blue, 48)
    sphere(0.062, (0, 0, 0.02), "forearm.L", gold, (1, 1, 0.75), 22, 12)
    tube([(0.297 * math.sin(a), 0.297 * math.cos(a), -0.018, 0.013) for a in np.linspace(0, math.tau, 49)], "forearm.L", steel, 8, 0.02, lateral=(0, 0, 1))
    for i in range(8):
        a = math.tau * i / 8
        extrude([(0.07, -0.014), (0.07, 0.014), (0.275, 0.030), (0.275, -0.030)], (0, 0, 0.008), (math.cos(a), math.sin(a), -0.09), (-math.sin(a), math.cos(a), 0), 0.018, "forearm.L", white)
    Mx = Matrix.Translation(c) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    for o in set(bpy.context.scene.objects) - before:
        o.data.transform(Mx @ o.matrix_world); o.matrix_world.identity()
    hold = {"arm.R": (8, 0, 16), "forearm.R": (64, 0, 0), "arm.L": (22, 50, 20), "forearm.L": (78, 0, 0)}
    save(t, "shieldmaiden", hold, "slash")


def mage():
    t = T.Tailor("mage"); sk, V, bone = t.sk, t.V, t.bone
    cloth, trim, gold, leather = mat("mage_team", (0.85, 0.65, 0.1), 0.8), mat("mage_trim", (0.8, 0.75, 0.6), 0.8), mat("mage_gold", (0.9, 0.65, 0.2), 0.3, 0.9), mat("mage_leather", (0.2, 0.12, 0.07), 0.6)
    s, tree = dress(t, "mage_team", 0.95, 0.9, 0.022)
    skirt(cloth, 1.05, 0.06, 0.165, 0.33, 11, 3.0, 0.86)
    tube([(0.335 * math.sin(a) * (1 + 0.075 * (math.sin(a * 11 + 1.3 * math.sin(a * 2 + 3)) + 0.5 * math.sin(a * 19 + 6))), 0.01 - 0.335 * 0.86 * math.cos(a) * (1 + 0.075 * (math.sin(a * 11 + 1.3 * math.sin(a * 2 + 3)) + 0.5 * math.sin(a * 19 + 6))), 0.07, 0.012) for a in np.linspace(0, math.tau, 145)], "~skirt", trim, 6, 0.01, ell=(1.6, 0.6), lateral=(0, 0, 1))
    for X in "LR":                          # wide sleeves
        w, e = sk.tail("forearm." + X), sk.head("forearm." + X); d = (w - e).normalized()
        o = lathe([(0.055, 0.0), (0.066, -0.10), (0.088, -0.19), (0.108, -0.25), (0.102, -0.245), (0.06, -0.12)], (0, 0, 0), "forearm." + X, cloth, 28, 1.15, lambda a, k: 1 + 0.06 * k * math.sin(a * 5 + 1))
        o.data.transform(Matrix.Translation(e) @ Vector((0, 0, -1)).rotation_difference(d).to_matrix().to_4x4())
    t.around(tree, 1.055, 0.016, leather, 0.006)
    tube([(0.03, -0.185, 1.05, 0.013), (0.045, -0.215, 0.85, 0.012), (0.04, -0.24, 0.62, 0.014)], "~skirt", leather, 8, 0.02)
    box((0.09, 0.06, 0.11), (0.2, -0.05, 0.98), "hips", leather, bevel=0.02)
    boots(t, "mage", 0.14)
    white = mat("mage_beard", (0.85, 0.85, 0.82), 0.8)
    t.face(white)
    ez, cy, hw, hd, hi, lo = t.ez, t.cy, t.hw, t.hd, t.hi, t.lo
    for i in range(46):                     # the beard, lock by lock
        u = ((i * 0.618) % 1) * 2 - 1; q = i / 46; a = u * 1.25
        c = Vector((math.sin(a) * (hw - 0.012), cy - math.cos(a) * (hd - 0.012), ez - 0.070 - 0.035 * q - 0.02 * (1 - abs(u)))); ln = (0.30 - 0.17 * abs(u)) * (0.75 + 0.35 * ((i * 0.37) % 1))
        tube([(*c, 0.013), (c.x * 0.85, c.y - 0.028, c.z - ln * 0.4, 0.017), (c.x * 0.5 + 0.01 * math.sin(i), c.y - 0.030, c.z - ln * 0.8, 0.012), (c.x * 0.35, c.y - 0.018, c.z - ln, 0.002)], "head", white, 7, 0.02)
    for sg in (1, -1):
        tube([(0.003 * sg, lo[1] + 0.012, ez - 0.058, 0.010), (0.03 * sg, lo[1] + 0.014, ez - 0.072, 0.012), (0.055 * sg, lo[1] + 0.028, ez - 0.12, 0.003)], "head", white, 8, 0.008)
        for i in range(9):                  # hair at the back and the sides
            a = sg * (1.5 + 0.19 * i); c = Vector((math.sin(a) * (hw + 0.002), cy - math.cos(a) * (hd + 0.002), ez + 0.02))
            tube([(*c, 0.014), (c.x * 1.1, c.y * 1.0 + 0.01, c.z - 0.11, 0.016), (c.x * 1.05, c.y + 0.02, c.z - 0.2 - 0.02 * (i % 3), 0.003)], "head", white, 7, 0.02)
    z = ez + 0.046; rim = [(hw + 0.155, 0.0), (hw + 0.156, 0.007), (hw + 0.02, 0.016)]           # the hat: a wide, waving brim, a bent and creased crown
    brim = lathe([(hw + 0.006, -0.002), (hw + 0.09, -0.012)] + rim, (0, cy, z), "head", cloth, 48, 1.1)
    for v in brim.data.vertices:
        a = math.atan2(v.co.x, -(v.co.y - cy)); r = math.hypot(v.co.x, v.co.y - cy); v.co.z += K(hw, hw + 0.16, r) * (0.022 * math.sin(a * 2 + 0.6) + 0.012 * math.sin(a * 5) - 0.016)
    crown = lathe([((hw + 0.014) * (1 - q) ** 0.85 * (1 + 0.05 * math.sin(q * 26)) + 0.004, 0.40 * q) for q in np.linspace(0, 1, 22)], (0, cy, z), "head", cloth, 32, 1.14, lambda a, k: 1 + 0.03 * math.sin(a * 3 + k * 9))
    for v in crown.data.vertices:
        q = (v.co.z - z) / 0.40; v.co.y += 0.16 * q ** 2.2; v.co.x += 0.05 * q ** 2 * math.sin(q * 4); v.co.z -= 0.07 * q ** 4
    tube([((hw + 0.016) * math.sin(a), cy - (hw + 0.016) * 1.14 * math.cos(a), z + 0.026, 0.018) for a in np.linspace(0, math.tau, 37)], "head", leather, 8, 0.012, ell=(1.3, 0.35), lateral=(0, 0, 1))
    g = weapon(t, "R"); wood = mat("mage_wood", (0.3, 0.2, 0.1), 0.8)
    tube([(g.x + 0.008 * math.sin(i), g.y + 0.62 - 1.32 * i / 12, g.z + 0.008 * math.cos(i * 1.7), 0.017 + 0.003 * math.sin(i * 2.3)) for i in range(13)], "hand.R", wood, 10, 0.03)
    for i in range(4):                      # roots closing round the crystal
        a = math.tau * i / 4 + 0.4; p = lambda r, y: (g.x + r * math.cos(a), g.y - y, g.z + r * math.sin(a))
        tube([(*p(0.008, 0.66), 0.013), (*p(0.048, 0.72), 0.011), (*p(0.055, 0.79), 0.008), (*p(0.03, 0.85), 0.004)], "hand.R", wood, 8, 0.015)
    sphere(0.036, (g.x, g.y - 0.775, g.z), "hand.R", glow("mage_staff_core_glow", (1.0, 0.72, 0.3), 2.2), (1, 1.35, 1), 10, 6)
    hold = {"arm.R": (16, 0, 18), "forearm.R": (70, 0, 0), "arm.L": (10, 0, 12), "forearm.L": (40, 0, 0)}
    save(t, "mage", hold, "cast")


def ranger():
    t = T.Tailor("ranger"); sk, V, bone = t.sk, t.V, t.bone
    green, leather, brass, pale = mat("ranger_team", (0.08, 0.4, 0.1), 0.8), mat("ranger_leather", (0.2, 0.12, 0.07), 0.6), mat("ranger_brass", (0.9, 0.65, 0.2), 0.3, 0.9), mat("ranger_cloth", (0.7, 0.65, 0.5), 0.8)
    is_ = lambda *n: np.isin(bone, n)
    s, tree = dress(t, "ranger_team", 0.99, 0.9, 0.014)
    hose(t, "ranger_lining", 0.35)
    skirt(green, 1.03, 0.66, 0.155, 0.235, 8, 4.0)
    plate(t, "jerkin", is_("chest", "spine") & (V[:, 2] > 1.05) & (V[:, 2] < 1.40), 0.032, leather, 12)
    for X in "LR":
        plate(t, "bracer", is_("forearm." + X) & (V[:, 2] > 0.93) & (V[:, 2] < 1.09), 0.016, leather, 6)
    t.around(tree, 1.035, 0.017, leather, 0.012); box((0.05, 0.014, 0.045), (0, -0.17, 1.035), "~body", brass, bevel=0.005)
    boots(t, "ranger", 0.38)
    hair = mat("ranger_leather_hair", (0.2, 0.12, 0.06), 0.9)
    t.face(hair)
    ez, cy, hw, hd, hi, lo = t.ez, t.cy, t.hw, t.hd, t.hi, t.lo
    hood = D._shell((0, cy + 0.012, ez + 0.004), (hw + 0.032, hd + 0.034, hi[2] - ez + 0.030), green, lambda d: max(0.62 + d.y, abs(d.x) * 1.15 - 0.55 if d.y < 0 else 1, d.z - 0.60) if d.z > -0.9 else -1, thick=0.008)
    lathe([(0.095, 0.0), (0.12, -0.02), (0.165, -0.05), (0.205, -0.11), (0.225, -0.19)], (0, 0.008, 1.555), "chest", green, 48, 0.82, lambda a, k: 1 + 0.05 * k * math.sin(a * 9 + 1.2 * math.sin(a * 2)))
    q0 = Vector((-0.06, 0.20, 1.08)); q1 = Vector((0.10, 0.19, 1.50))        # the quiver, across the back
    tube([(*q0, 0.040), (*q1, 0.052)], "chest", leather, 16)
    d = (q1 - q0).normalized()
    for i in range(7):
        o = Vector((0.026 * math.cos(i * 2.4), 0.026 * math.sin(i * 2.4), 0)); e = q1 + d * (0.10 + 0.02 * (i % 3)) + o
        tube([(*(q1 + o), 0.004), (*e, 0.004)], "chest", pale, 6); tube([(*(e - d * 0.06), 0.003), (*(e - d * 0.03), 0.014), (*e, 0.010)], "chest", green if i % 2 else pale, 6, 0.01, ell=(0.3, 1.2))
    l = weapon(t, "L"); wood = mat("ranger_wood", (0.35, 0.2, 0.1), 0.6)
    pts = []
    for i in range(33):
        u = i / 32 * 2 - 1
        pts.append((l.x, l.y + 0.70 * u, l.z + 0.20 * u * u - 0.05 * K(0.8, 1.0, abs(u)), 0.016 - 0.008 * abs(u)))
    tube(pts, "hand.L", wood, 10, 0.02); tube([(l.x, l.y - 0.06, l.z + 0.001, 0.02), (l.x, l.y + 0.06, l.z + 0.001, 0.02)], "hand.L", leather, 10)
    tube([(l.x, l.y - 0.69, l.z + 0.15, 0.0025), (l.x, l.y + 0.69, l.z + 0.15, 0.0025)], "hand.L", pale, 6)
    hold = {"arm.L": (10, 0, 16), "forearm.L": (52, 0, 0), "arm.R": (6, 0, 10), "forearm.R": (38, 0, 0)}
    save(t, "ranger", hold, "draw")


if __name__ == "__main__":
    for k, f in {"knight": knight, "shieldmaiden": shieldmaiden, "mage": mage, "ranger": ranger}.items():
        if not WANT or k in WANT:
            clear()
            f()
