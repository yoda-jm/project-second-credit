"""What the Frostpeak athletes wear, over a real body (mh_body.py, MakeHuman, CC0): the suit with its folds, hood, bibs,
gloves, boots, helmets, goggles, a knitted hat. Used by frostpeak_athletes.py. The suit's first UV is the resting
place (x, z) in metres and its second (y, folds), so the game's suit shader can draw panels, seams and numbers on it."""
import bpy, bmesh, math
import numpy as np
from mathutils import Vector
from humanoid import mat, tag, tube, box, sphere, smoothstep
import mh_body

BUILD = {"skater": {"caucasian-male-young": 1.0, "universal-male-young-maxmuscle-averageweight": 0.75},
         "jumper": {"caucasian-male-young": 1.0, "universal-male-young-maxmuscle-minweight": 0.8},
         "biathlete": {"caucasian-male-young": 1.0, "universal-male-young-maxmuscle-minweight": 0.45, "universal-male-young-maxmuscle-averageweight": 0.2},
         "bobber": {"caucasian-male-young": 1.0, "universal-male-young-maxmuscle-averageweight": 1.0}}
CURL = {"skater": (28, 35, 22), "jumper": (16, 22, 14), "biathlete": (62, 82, 48), "bobber": (45, 62, 40)}
LOOSE = {"skater": 0.003, "jumper": 0.018, "biathlete": 0.005, "bobber": 0.004}
BOOT = {"skater": 0.155, "jumper": 0.19, "biathlete": 0.2, "bobber": 0.13}


def _soften(o, times, keep=None, factor=0.5):
    bm = bmesh.new(); bm.from_mesh(o.data); bm.verts.ensure_lookup_table()
    edge = {v.index for v in bm.verts if v.is_boundary}
    vs = [v for v in bm.verts if v.index not in edge and (keep is None or keep(v.co))]
    for _ in range(times):
        bmesh.ops.smooth_vert(bm, verts=vs, factor=factor, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(o.data); bm.free()


def _swell(o, f):
    o.data.update()
    ps = [(v.co.copy(), v.normal.copy()) for v in o.data.vertices]
    for v, (p, n) in zip(o.data.vertices, ps):
        v.co = p + n * f(p)


def on_arm(o):
    """For each vertex: does it follow an arm rather than the trunk?"""
    arm = {g.index for g in o.vertex_groups if g.name.split(".")[0] in ("arm", "forearm", "hand")}
    return [sum(g.weight for g in v.groups if g.group in arm) > 0.5 for v in o.data.vertices]


def _cut(o, field):
    """Cuts the mesh cleanly along field(point) = 0 and keeps the positive side (weights and UVs follow)."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if min(field(v.co) for v in f.verts) < 0 < max(field(v.co) for v in f.verts)])
    val = {v: field(v.co) for v in bm.verts}
    fresh = []
    for e in list(bm.edges):
        a, b = e.verts
        if val[a] * val[b] < 0:
            t = val[a] / (val[a] - val[b])
            _, v = bmesh.utils.edge_split(e, a, min(max(t, 0.02), 0.98))
            val[v] = 0.0; fresh.append(v)
    faces = [f for f in bm.faces if sum(val[v] == 0.0 for v in f.verts) == 2 and len(f.verts) > 3]
    for f in faces:
        z = [v for v in f.verts if val[v] == 0.0]
        try:
            bmesh.utils.face_split(f, z[0], z[1])
        except ValueError:
            pass
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if sum(val[v] for v in f.verts) < 0], context="FACES")
    for _ in range(2):   # the cut itself, evened out
        rim = [v for v in fresh if v.is_valid and v.is_boundary]
        q = {v: sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary), Vector()) / 2 for v in rim if sum(e.is_boundary for e in v.link_edges) == 2}
        for v in q:
            v.co = v.co.lerp(q[v], 0.5)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    for f in bm.faces:
        f.smooth = True
    bm.to_mesh(o.data); bm.free()


def _still(o, much=0.8):
    """A bib is tied to the chest: most of what the arms would pull goes to the trunk instead."""
    name = {g.index: g.name for g in o.vertex_groups}
    chest = o.vertex_groups["chest"]
    for v in o.data.vertices:
        w = sum(g.weight for g in v.groups if name[g.group][:3] in ("arm", "cla"))
        have = sum(g.weight for g in v.groups if g.group == chest.index)
        for g in list(v.groups):
            if name[g.group][:3] in ("arm", "cla"):
                g.weight *= 1 - much
        chest.add([v.index], have + w * much, "REPLACE")


def _follow(h, o):
    """h moves with the nearest bit of the cloth o."""
    from mathutils.kdtree import KDTree
    tree = KDTree(len(o.data.vertices))
    for v in o.data.vertices:
        tree.insert(v.co, v.index)
    tree.balance()
    to = {g.index: h.vertex_groups.new(name=g.name) for g in o.vertex_groups}
    for v in h.data.vertices:
        for g in o.data.vertices[tree.find(h.matrix_world @ v.co)[1]].groups:
            to[g.group].add([v.index], g.weight, "REPLACE")
    h["bone"] = "="


def _hem(o, r, material, bone, pick=lambda p: True, ell=(1, 1)):
    """A rolled hem along the open edges of a cloth."""
    bm = bmesh.new(); bm.from_mesh(o.data)
    todo = {e for e in bm.edges if e.is_boundary and pick((e.verts[0].co + e.verts[1].co) / 2)}
    while todo:
        e = todo.pop(); line = [e.verts[0], e.verts[1]]
        while True:
            nx = next((x for x in line[-1].link_edges if x in todo), None)
            if nx is None:
                break
            todo.discard(nx); line.append(nx.other_vert(line[-1]))
        if len(line) > 6:
            pts = [Vector(v.co) for v in line]
            keep = [pts[0]]
            for p in pts[1:]:
                if (p - keep[-1]).length > 0.007:
                    keep.append(p)
            before = set(bpy.context.scene.objects)
            tube([(p.x, p.y, p.z, r) for p in keep], bone, material, 6, 0.012, ell=ell)
            if o.get("bone") == "=":
                for h in set(bpy.context.scene.objects) - before:
                    _follow(h, o)
    bm.free()


def ski(x, bone, w, n0, n1, thick, tip, material, edge, stripe, waist=0.88):
    """A ski under the boot at x, from the tail n1 to where the tip starts to turn up n0 (y); w wide, the tip a smooth curve."""
    ys = list(np.linspace(n1, n0, 26)); pts = [(y, 0.0) for y in ys]
    y, z = n0, 0.0
    for i in range(12):
        a = 0.02 + (i + 1) / 12 * tip[1]
        y -= tip[0] / 12 * math.cos(a); z += tip[0] / 12 * math.sin(a)
        pts.append((y, z))
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); rows = []
    L = len(pts)
    for i, (y, z) in enumerate(pts):
        t = (y - n1) / (n0 - n1)
        k = waist + (1 - waist) * (2 * min(t, 1) - 1) ** 2
        if i > L - 9:
            k *= math.sqrt(max(1 - ((i - (L - 9)) / 8.6) ** 2, 0.02))
        if i < 2:
            k *= 0.86 + 0.07 * i
        h = w * k / 2
        rows.append([bm.verts.new((x + sx * h * (0.93 if up else 1.0), y, z - 0.022 + (thick if up else 0.0))) for sx, up in ((-1, 0), (-1, 1), (1, 1), (1, 0))])
    for i in range(L - 1):
        for j in range(4):
            a, b_ = rows[i], rows[i + 1]
            f = bm.faces.new((a[j], a[(j + 1) % 4], b_[(j + 1) % 4], b_[j]))
            f.material_index = 0 if j == 1 else 1
            f.smooth = j in (1, 3)
            us = [(0.0 if j == 1 else 0.5, i / L), (1.0 if j == 1 else 0.5, i / L), (1.0 if j == 1 else 0.5, (i + 1) / L), (0.0 if j == 1 else 0.5, (i + 1) / L)]
            for l, u in zip(f.loops, us):
                l[uv].uv = u
    bm.faces.new(rows[0]); bm.faces.new(list(reversed(rows[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("ski"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("ski", me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(material); me.materials.append(edge); o["bone"] = bone


def _rest_uv(o, fold):
    me = o.data
    a = me.uv_layers["UVMap"] if "UVMap" in me.uv_layers else me.uv_layers.new(name="UVMap")
    b = me.uv_layers.new(name="UV2")
    for l in me.loops:
        p = me.vertices[l.vertex_index].co
        a.data[l.index].uv = (p.x, p.z)
        b.data[l.index].uv = (p.y, fold(p))


def _solid(o, thick, bevel=False):
    m = o.modifiers.new("s", "SOLIDIFY"); m.thickness = thick; m.offset = 1.0; m.use_rim = True
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier="s")


def folds(sk):
    """How much the cloth bunches: at the elbows, knees, hips, armpits, waist and above the boots (0 to 1)."""
    at = []
    for X in "LR":
        at += [(sk.head("forearm." + X), 0.09, 1.0), (sk.head("shin." + X), 0.11, 1.0), (sk.head("arm." + X), 0.1, 0.8),
               (sk.head("thigh." + X), 0.12, 0.8), (sk.head("hand." + X), 0.05, 0.9), (sk.head("foot." + X) + Vector((0, 0, 0.12)), 0.09, 0.8)]
    at.append((Vector((0, 0, sk.P["waist_h"])), 0.13, 0.7))
    def f(p):
        k = 0.12
        for c, r, w in at:
            d = (p - c).length / r
            k = max(k, w * math.exp(-d * d * 0.7))
        return min(k, 1.0)
    return f


def boots(b, sk, kind, material, sole_m, lace_m):
    top, bone = BOOT[kind], b.bone()
    for X in "LR":
        keep = np.array([n in ("foot." + X, "toe." + X, "shin." + X) for n in bone]) & (b.v[:, 2] < top)
        o = b.mesh("boot." + X, keep, material)
        for g in list(o.vertex_groups):
            o.vertex_groups.remove(g)
        _swell(o, lambda p: 0.013 if p.z < 0.1 else 0.012)
        bm = bmesh.new(); bm.from_mesh(o.data)
        bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary])
        bm.to_mesh(o.data); bm.free()
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("r", "REMESH"); m.mode = "VOXEL"; m.voxel_size = 0.008; m.use_smooth_shade = True
        bpy.ops.object.modifier_apply(modifier="r")
        x0 = sk.head("foot." + X).x
        # toes drawn into one round cap, the sole flat
        for v in o.data.vertices:
            v.co.z = max(v.co.z, 0.0)
        _soften(o, 9, lambda p: p.z < 0.12)
        _soften(o, 3)
        for v in o.data.vertices:
            if v.co.z < 0.014:
                v.co.z = 0.0
        while len(o.data.uv_layers):
            o.data.uv_layers.remove(o.data.uv_layers[0])
        o.data.uv_layers.new(name="UVMap")
        for l in o.data.loops:
            p = o.data.vertices[l.vertex_index].co
            o.data.uv_layers[0].data[l.index].uv = (p.y * 4, p.z * 4)
        o.data.materials.clear(); o.data.materials.append(material); o.data.materials.append(sole_m)
        for p in o.data.polygons:
            p.material_index = 1 if p.center.z < 0.018 else 0
        tag(o, "~foot." + X, None) if False else o.__setitem__("bone", "~foot." + X)
        # laces, or straps on the tall boots
        ps = np.array([v.co for v in o.data.vertices])
        rows = 5 if kind != "jumper" else 7
        for i in range(rows):
            y = -0.125 + i * 0.022 if i < 4 else None
            if y is not None:
                near = ps[np.abs(ps[:, 1] - y) < 0.012]
                z = near[:, 2].max()
                tube([(x0 - 0.024, y - 0.004, z - 0.004, 0.0026), (x0, y, z + 0.0015, 0.0026), (x0 + 0.024, y + 0.004, z - 0.004, 0.0026)], "~foot." + X, lace_m, 6, 0.01)
            elif kind in ("jumper", "biathlete") and 0.11 + (i - 4) * 0.05 < top - 0.02:
                z = 0.11 + (i - 4) * 0.05
                ring = ps[np.abs(ps[:, 2] - z) < 0.008]
                c = ring.mean(0); rx, ry = np.ptp(ring[:, 0]) / 2 + 0.002, np.ptp(ring[:, 1]) / 2 + 0.002
                tube([(c[0] + rx * math.cos(t), c[1] + ry * math.sin(t), z, 0.005) for t in np.linspace(0, math.tau, 17)], "~foot." + X, lace_m, 6, 0.02, ell=(2.4, 0.5))


def _lens(c, rx, ry, z0, z1, half, material, thick, nose=0.012, bone="head", n=22, m=6, bulge=0.006):
    """A curved lens in front of the eyes, from angle -half to half (degrees), notched over the nose."""
    bm = bmesh.new(); uv = bm.loops.layers.uv.new("UVMap"); rows = []
    for j in range(m + 1):
        v = j / m; row = []
        for i in range(n + 1):
            u = i / n * 2 - 1
            a = math.radians(-90 + half * u)
            edge = abs(u) ** 5
            lo = z0 + nose * math.exp(-(u * half / 11) ** 2) + (z1 - z0) * 0.32 * edge
            hi = z1 - (z1 - z0) * 0.22 * edge
            z = lo + (hi - lo) * v
            k = 1 + bulge * 10 * (1 - (2 * v - 1) ** 2)
            row.append(bm.verts.new((c[0] + rx * k * math.cos(a), c[1] + ry * k * math.sin(a), z)))
        rows.append(row)
    for j in range(m):
        for i in range(n):
            f = bm.faces.new((rows[j][i], rows[j][i + 1], rows[j + 1][i + 1], rows[j + 1][i])); f.smooth = True
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = (a / n, b / m)
    rim = [r.co.copy() for r in rows[0]] + [rows[j][-1].co.copy() for j in range(1, m)] + [r.co.copy() for r in reversed(rows[-1])] + [rows[j][0].co.copy() for j in range(m - 1, 0, -1)]
    me = bpy.data.meshes.new("lens"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("lens", me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(material); o["bone"] = bone
    _solid(o, thick)
    return rim + [rim[0]]


def _shell(c, r, material, hole, thick=0.016, sq=2.25, bone="head", low=None):
    """A helmet: a rounded shell about c, radii r, open where hole(direction) is negative; thick, with rolled edges."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=56, v_segments=36, radius=1.0)
    for v in bm.verts:
        d = v.co.normalized()
        k = (abs(d.x) ** sq + abs(d.y) ** sq + abs(d.z) ** sq) ** (-1 / sq)
        v.co = d * k
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        f.smooth = True
        for l in f.loops:
            p = l.vert.co
            l[uv].uv = (math.atan2(p.x, -p.y) / math.tau * 3.0 if abs(p.x) + abs(p.y) > 1e-4 else 0.0, p.z)
    # cut along hole() = 0: move the crossing vertices onto the line, drop the rest
    val = {v: hole(v.co) for v in bm.verts}
    for v in list(bm.verts):
        if val[v] < 0:
            near = [e.other_vert(v) for e in v.link_edges if val[e.other_vert(v)] >= 0]
            if near:
                w = max(near, key=lambda q: val[q])
                t = val[v] / (val[v] - val[w])
                v.co = v.co.lerp(w.co, t); v.tag = True
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if val[v] < 0 and not v.tag], context="VERTS")
    for _ in range(3):
        rim = [v for v in bm.verts if v.is_boundary]
        q = {v: sum((e.other_vert(v).co for e in v.link_edges if e.is_boundary), Vector()) / 2 for v in rim}
        for v in rim:
            v.co = v.co.lerp(q[v], 0.5)
    for v in bm.verts:
        v.co = Vector(c) + Vector((v.co.x * r[0], v.co.y * r[1], v.co.z * r[2]))
    loop = []
    edges = [e for e in bm.edges if e.is_boundary]
    if edges:
        start = edges[0].verts[0]; cur, prev = start, None
        while True:
            loop.append(cur.co.copy())
            nx = [e.other_vert(cur) for e in cur.link_edges if e.is_boundary and e.other_vert(cur) is not prev]
            prev, cur = cur, nx[0]
            if cur is start or len(loop) > 900:
                break
        loop.append(loop[0])
    me = bpy.data.meshes.new("shell"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("shell", me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(material); o["bone"] = bone
    _solid(o, thick)
    return loop


def _line(pts, r, material, bone="head", every=1, step=0.006, ell=(1, 1), lat=(1, 0, 0)):
    tube([(p[0], p[1], p[2], r) for p in pts[::every]] , bone, material, 8, step, ell=ell, lateral=lat)


def dress(kind, sk):
    b = mh_body.Body(sk, BUILD[kind], curl=CURL[kind])
    V, bone = b.v, b.bone()
    suit = mat("suit", (0.85, 0.15, 0.15), 0.4); skin = mat("skin", (0.9, 0.68, 0.54), 0.5); glove = mat("gloves", (0.05, 0.05, 0.06), 0.6)
    boot = mat("athlete_boot", (0.05, 0.05, 0.06), 0.4); sole = mat("boot_sole", (0.02, 0.02, 0.02), 0.8); lace = mat("laces", (0.75, 0.75, 0.75), 0.8)
    lens = mat("goggles", (0.2, 0.32, 0.4), 0.04, 0.9); frame = mat("goggle_frame", (0.04, 0.04, 0.045), 0.35); strap = mat("strap", (0.07, 0.07, 0.08), 0.8)
    eye = mat("eye", (0.9, 0.9, 0.88), 0.1)
    head = np.isin(bone, ["head"]); handL = np.isin(bone, ["hand.L", "hand.R"]); foot = np.isin(bone, ["foot.L", "foot.R", "toe.L", "toe.R"])
    inner = np.zeros(len(V), bool)
    body_i = np.array(sorted({i for g, f, _ in b.faces if g == "body" for i in f}))
    hv = V[body_i][head[body_i]]
    lo, hi = hv.min(0), hv.max(0)
    eyes = np.array([V[[i for g, f, _ in b.faces if g == "helper-%s-eye" % s for i in f]].mean(0) for s in "lr"])
    ez, ey = eyes[:, 2].mean(), eyes[:, 1].mean()
    nose = hv[np.argmin(hv[:, 1])]
    c = Vector((0, (lo[1] + hi[1]) / 2 + 0.006, 0))
    hw, hd = (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2
    print("head", lo.round(3), hi.round(3), "eyes", ez.round(3), ey.round(3), "nose", nose.round(3))
    trouser = {"skater": 0.128, "jumper": 0.098, "biathlete": 0.165, "bobber": 0.108}[kind]     # where the suit ends over the boot
    collar = lambda p, up=0.0: max(1.512 + up + p.y * 0.6 - p.z, (math.hypot(p.x, p.y - 0.005) - 0.1) * 0.7)    # positive below the collar's line
    zc, zh = (lo[2] + 0.024 + ez + 0.05) / 2, (ez + 0.05 - lo[2] - 0.024) / 2
    def window(p):    # the hood's opening: negative over the face
        return ((abs(p.x) / 0.067) ** 2.4 + (abs(p.z - zc) / zh) ** 2.4 - 1.0) if p.y < ey + 0.075 and p.z > lo[2] - 0.02 else 1.0
    wrist = lambda p: p.z - 0.897 if abs(p.x) > 0.21 else 1.0
    # the suit: smoothed over the body, a little off it
    limbs = ~foot & (V[:, 2] > trouser - 0.04) & (~handL | (V[:, 2] > 0.86)) & (~head | (kind == "skater") | ((kind == "bobber") & (V[:, 2] < 1.56)))
    s = b.mesh("suit", limbs, suit)
    f = folds(sk)
    _soften(s, 5, lambda p: 0.85 < p.z < 1.42)
    _soften(s, 2, lambda p: p.z < 1.45)
    loose = LOOSE[kind]
    if kind == "skater":
        _soften(s, 14, lambda p: abs(p.x) > 0.052 and 1.55 < p.z < ez + 0.06)
        _soften(s, 3, lambda p: p.z > 1.45)
    if kind == "jumper":      # thick foam cloth, cut wide: it hangs off the body and gathers over the boots
        from mathutils import noise
        _swell(s, lambda p: loose * (1.0 if p.z < 1.36 else 0.55) + 0.012 * smoothstep(0.4, 0.15, p.z) + 0.007 * noise.noise(Vector((p.x * 9, p.y * 9, p.z * 22))) * f(p) + 0.004 * noise.noise(p * 14))
    else:
        _swell(s, lambda p: loose + (0.010 * smoothstep(trouser + 0.05, trouser, p.z)) + (0.003 if p.z > 1.5 else 0.0))
    cut = lambda p: min(p.z - trouser, wrist(p), window(p) if kind == "skater" else (collar(p) if kind != "bobber" else 1.56 - p.z))
    _cut(s, cut)
    _rest_uv(s, f)
    seam = mat("seam", (0.03, 0.03, 0.035), 0.7)
    _hem(s, 0.0022, seam, "~body", lambda p: p.z > 1.4)
    for X, sg in (("L", 1), ("R", -1)):
        _hem(s, 0.0022, seam, "~arm." + X, lambda p: p.x * sg > 0.2 and p.z > 0.7)
        _hem(s, 0.0024, seam, "~leg." + X, lambda p: p.x * sg > 0 and p.z < 0.4)
    # the hands in gloves, the face
    g = b.mesh("gloves", handL | (np.isin(bone, ["forearm.L", "forearm.R"]) & (V[:, 2] < 0.97)), glove)
    _swell(g, lambda p: 0.0055 if kind != "jumper" and p.z < 0.89 else (0.006 if p.z < 0.88 else loose + 0.004))
    _cut(g, lambda p: 0.925 - p.z)
    for X, sg in (("L", 1), ("R", -1)):
        _hem(g, 0.0035, glove, "~arm." + X, lambda p: p.x * sg > 0)
    face = head | (np.isin(bone, ["neck", "chest"]) & (V[:, 2] > 1.47) & (np.hypot(V[:, 0], V[:, 1]) < 0.1))
    b.mesh("skin", face, skin)
    b.mesh("eyes", np.ones(len(V), bool), eye, groups=("helper-l-eye", "helper-r-eye"))
    boots(b, sk, kind, boot, sole, lace)
    if kind == "jumper" or kind == "biathlete":    # a turned-up collar of the same cloth
        o = b.mesh("collar", np.isin(bone, ["neck", "chest", "clavicle.L", "clavicle.R"]) & (V[:, 2] > 1.42) & (V[:, 2] < 1.6) & (np.abs(V[:, 0]) < 0.13), mat("suit_accent", (0.1, 0.2, 0.6), 0.5))
        _soften(o, 3)
        _swell(o, lambda p: loose * 0.55 + 0.004)
        _cut(o, lambda p: min(collar(p, 0.028), 0.006 - collar(p)))
        _rest_uv(o, lambda p: 0.3)
        _solid(o, 0.0025)
    if kind == "skater":
        rim = _lens((0, ey + 0.062, 0), 0.072, 0.093, ez - 0.021, ez + 0.02, 78, lens, 0.0022, bulge=0.002)
        _line(rim, 0.0022, frame)
        for s_ in (1, -1):
            _line([(s_ * 0.071, ey + 0.05, ez + 0.006), (s_ * 0.079, ey + 0.09, ez + 0.006), (s_ * 0.081, ey + 0.125, ez + 0.0)], 0.003, frame, ell=(0.6, 1.6))
    if kind == "biathlete":
        # a thin knitted hat pulled over the ears, a wide lens
        r = (hw * 0.93 + 0.008, hd + 0.014, hi[2] - ez + 0.012)
        rim = _shell((0, c.y, ez - 0.004), (hw + 0.004, hd + 0.012, hi[2] - ez + 0.022), mat("hat", (0.95, 0.95, 0.96), 0.95),
                     lambda d: d.z - (0.26 if d.y < 0 else 0.26 - 0.55 * smoothstep(0.0, 0.75, d.y)), thick=0.005, sq=2.1)
        rim = _lens((0, ey + 0.064, 0), 0.074, 0.096, ez - 0.026, ez + 0.022, 80, lens, 0.0022, bulge=0.002)
        _line(rim[len(rim) // 2 - 4:-5], 0.003, frame)
        for s_ in (1, -1):
            _line([(s_ * 0.073, ey + 0.05, ez + 0.012), (s_ * 0.083, ey + 0.09, ez + 0.012), (s_ * 0.088, ey + 0.125, ez + 0.006)], 0.003, frame, ell=(0.6, 1.6))
    if kind == "jumper":
        cz = ez + 0.012
        shell = mat("helmet", (0.94, 0.94, 0.95), 0.18)
        def hole(d):    # the face, and everything under the ears
            faceo = max(abs(math.atan2(d.x, -d.y)) - 1.12, (d.z - 0.30) * 1.0)
            return min(max(faceo, 0) if faceo > 0 else faceo, d.z + 0.62 + 0.12 * d.y)
        rim = _shell((0, c.y + 0.004, cz), (hw + 0.012, hd + 0.02, hi[2] - cz + 0.022), shell, hole)
        _line(rim, 0.006, frame, every=2)
        rim = _lens((0, ey + 0.055, 0), 0.081, 0.103, ez - 0.045, ez + 0.043, 66, lens, 0.003, nose=0.018, bulge=0.012)
        _line(rim, 0.0065, frame, every=2, ell=(1.0, 1.5))
        for s_ in (1, -1):    # the strap round the shell, a clip at the side
            sup = lambda t: (abs(math.sin(t)) ** 2.25 + abs(math.cos(t)) ** 2.25) ** (-1 / 2.25)
            pts = [(s_ * (hw + 0.0335) * sup(t) * math.sin(t), c.y + 0.004 - (hd + 0.0415) * sup(t) * math.cos(t), ez + 0.004 + 0.012 * t / 3.14) for t in np.linspace(1.2, math.pi, 14)]
            _line(pts, 0.009, strap, step=0.012, ell=(1.3, 0.4), lat=(0, 0, 1))
            _line([(s_ * (hw + 0.004), c.y - 0.01, ez - 0.05), (s_ * 0.058, c.y - 0.045, lo[2] + 0.02), (0, c.y - 0.06, lo[2] - 0.006)], 0.005, strap, ell=(1.6, 0.4), step=0.012)
    if kind == "bobber":
        cz = ez - 0.012
        shell = mat("helmet", (0.94, 0.94, 0.95), 0.14)
        def hole(d):    # the visor's window, and the neck
            a = abs(math.atan2(d.x, -d.y))
            win = max(a - 1.18, d.z - 0.52, -0.2 - d.z + 0.10 * (a / 1.18) ** 2)
            return min(win if win < 0 else max(win, 0.0), d.z + 0.80 - 0.10 * d.y)
        R = (hw + 0.013, hd + 0.019, hi[2] - cz + 0.018)
        _shell((0, c.y + 0.004, cz), R, shell, hole, thick=0.02, sq=2.35)
        C = (0, c.y + 0.004, 0)
        rim = _lens(C, R[0] + 0.012, R[1] + 0.012, cz - 0.24 * R[2], cz + 0.56 * R[2], 74, lens, 0.003, nose=0.0, bulge=0.004)
        _line(rim, 0.0045, frame, every=2)
        for s_ in (1, -1):
            a = 1.32
            sphere(0.013, (s_ * (R[0] + 0.021) * math.sin(a), c.y + 0.004 - (R[1] + 0.021) * math.cos(a), cz + 0.02), "head", frame, (0.6, 1, 1), 16, 10)
        box((0.004, 0.1, 0.012), (0, c.y + 0.05, hi[2] + (0.036 if kind != "bobber" else 0.02)), "head", frame, bevel=0.002)
    # bibs: the chest's own surface again, over the suit, cut straight
    if kind in ("jumper", "biathlete"):
        bib = mat("bib", (0.95, 0.95, 0.95), 0.75)
        low = 1.06 if kind == "jumper" else 1.0
        k = np.isin(bone, ["chest", "spine", "hips", "clavicle.L", "clavicle.R", "neck", "arm.L", "arm.R"]) & (V[:, 2] > low - 0.05) & (V[:, 2] < 1.56) & (np.abs(V[:, 0]) < 0.2) & (~np.isin(bone, ["arm.L", "arm.R"]) | (V[:, 2] > 1.35))
        o = b.mesh("bib", k, bib)
        _still(o)
        _soften(o, 7)
        _swell(o, lambda p: LOOSE[kind] + 0.011)
        # straight below, cut away round the arms and the neck
        arm = lambda p: 0.152 - abs(p.x) if p.z > 1.33 else 0.152 + (1.33 - p.z) * 1.6 - abs(p.x)
        _cut(s, lambda p: -min(p.z - low - 0.05, 0.13 - abs(p.x), arm(p) - 0.03, collar(p, -0.06)))      # nothing under it to poke through
        _cut(o, lambda p: min(p.z - low, arm(p), collar(p, -0.045)))
        _rest_uv(o, lambda p: 0.12 + 0.55 * f(p))
        _hem(o, 0.0024, seam, "~body")
        _solid(o, 0.0015)
    return b, dict(boot=boot, frame=frame, strap=strap, lace=lace)
