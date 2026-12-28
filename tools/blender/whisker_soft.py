"""Whisker Alley's soft things for the photographic look: the washing (thin cloth hanging in folds from wooden pegs), the
velvet heart cushions with their piping, the canary (the game uses its spread wings) and the tank's ribbon weed.
Deterministic; output CC BY-SA 4.0; provenance: this script.
Run: blender -b --factory-startup -P tools/blender/whisker_soft.py -- godot/games/whisker/art/models
1 unit = 1 m, Z up, fronts face -Y. Materials are named after the kinds of view3d/whisker_photo.gd.
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, noise

OUT = sys.argv[sys.argv.index("--") + 1]
S, C, TAU = math.sin, math.cos, 2 * math.pi
MATS = {}


def mat(name):
    if name not in MATS:
        MATS[name] = bpy.data.materials.new(name)
        MATS[name].use_nodes = True
    return MATS[name]


def mesh(name, verts, faces, material, uvs=None, cols=None, thick=0.0, smooth=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(material))
    if uvs:
        uv = me.uv_layers.new(name="UVMap")
        for l in me.loops:
            uv.data[l.index].uv = uvs[l.vertex_index]
    if cols:
        ca = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        ca.data.foreach_set("color", [x for c in cols for x in (*c, 1.0)])
        nt = MATS[material].node_tree
        if not any(n.type == "VERTEX_COLOR" for n in nt.nodes):
            vc = nt.nodes.new("ShaderNodeVertexColor")
            vc.layer_name = "Col"
            nt.links.new(vc.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    if thick:
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("t", "SOLIDIFY")
        m.thickness = thick
        m.offset = 0
        bpy.ops.object.modifier_apply(modifier="t")
    for p in me.polygons:
        p.use_smooth = smooth
    return o


def grid(fn, nu, nv, name, material, cols=None, thick=0.0, uvscale=(1, 1)):
    vs, uv, cc = [], [], []
    for j in range(nv + 1):
        for i in range(nu + 1):
            u, v = i / nu, j / nv
            vs.append(Vector(fn(u, v)))
            uv.append((u * uvscale[0], v * uvscale[1]))
            if cols:
                cc.append(cols(u, v))
    fs = [(j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i) for j in range(nv) for i in range(nu)]
    return mesh(name, vs, fs, material, uv, cc or None, thick)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    obs = list(bpy.context.selected_objects)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True, export_yup=True)
    print("SOFT", name, sum(len(p.vertices) - 2 for p in o.data.polygons), "triangles")
    bpy.ops.object.delete()


def pegs(xs):
    for x in xs:
        for s in (-1, 1):       # two sprung halves, gripping the line
            grid(lambda u, v, s=s, x=x: (x + 0.011 * C(TAU * u), 0.012 * s + 0.007 * S(TAU * u) + s * 0.006 * abs(v - 0.55), 0.045 - 0.12 * v), 8, 5, "peg", "peg")


def folds(x, z, seed, n=5.0, deep=0.03):
    """Cloth hung from its pegs: folds that start at the line and open downwards, and small creases."""
    k = min(1.0, z * 2.2)
    return deep * k * S(x * TAU * n * (1 - 0.25 * z) + seed + 1.3 * S(z * 3 + seed)) + 0.035 * k * noise.noise(Vector((x * 5, z * 4, seed))) + 0.008 * noise.noise(Vector((x * 22, z * 17, seed)))


def sag(x, xs, amount):
    """How far the top edge drops between the pegs that hold it."""
    a = max([p for p in xs if p <= x], default=None)
    b = min([p for p in xs if p > x], default=None)
    if a is None or b is None:
        return amount * min(1.0, abs(x - (b if a is None else a)) * 5) * 1.3
    t = (x - a) / (b - a)
    return amount * 4 * t * (1 - t)


def washing():
    P = (-0.19, 0.19)
    # shirt: a body that narrows at the shoulders, hung by its hem (upside down), sleeves dangling
    def body(u, v):
        x = (u - 0.5) * (0.56 - 0.05 * S(math.pi * v))
        z = v * 0.62
        return (x, folds(x, z, 1.0), -sag(x, P, 0.035) * (1 - v) - z)
    grid(body, 34, 30, "shirt", "cloth_shirt", thick=0.005)
    for s in (-1, 1):
        def sleeve(u, v, s=s):
            a = TAU * u
            w = 0.085 - 0.02 * v
            x = s * (0.25 + 0.1 * S(v * 1.7)) + w * C(a)
            return (x, 0.3 * w * S(a) + folds(x, 0.3 + v * 0.2, 4.0 + s, 3) * 0.6, -0.5 - 0.02 * C(a) * s - v * 0.3)
        grid(sleeve, 18, 12, "sleeve", "cloth_shirt")
    pegs(P)
    export("shirt")
    # socks: a pair, each by its toe
    for k, x0 in enumerate((-0.13, 0.12)):
        def sock(u, v, x0=x0, k=k):
            a = TAU * u
            r = 0.05 * (0.55 + 0.6 * min(1, v * 3)) * (1 - 0.12 * S(v * 9))
            bend = 0.09 * math.exp(-((v - 0.3) / 0.12) ** 2)
            return (x0 + r * C(a) * 1.15 + bend * (1 if k else -1), 0.4 * r * S(a) + 0.02 * S(v * 5 + k), -0.46 * v)
        grid(sock, 16, 24, "sock", "cloth_socks")
        grid(lambda u, v, x0=x0, k=k: Vector(sock(u, 0.9 + v * 0.105)) + Vector(((sock(u, 0.95)[0] - x0) * 0.06, 0.006 * S(TAU * u), 0)), 16, 4, "band", "sock_band")
    pegs((-0.13, 0.12))
    export("socks")
    # towel: folded over the line, a stripe at each end
    Q = (-0.24, 0.0, 0.24)
    def towel(u, v, d=0.0):
        x = (u - 0.5) * 0.58
        z = v * 0.84
        return (x, folds(x, z, 2.2, 3.5, 0.026) - d, -sag(x, Q, 0.02) * (1 - v) - z)
    grid(towel, 34, 34, "towel", "cloth_towel", thick=0.009)
    for a, b in ((0.8, 0.86), (0.89, 0.91)):
        grid(lambda u, v: towel(0.002 + u * 0.996, a + (b - a) * v, 0.0055), 34, 2, "stripe", "towel_stripe", thick=0.002)
    pegs(Q)
    export("towel")
    # dress: straps, a gathered waist and a full skirt in deep folds
    def dress(u, v):
        a = TAU * u
        w = 0.13 + 0.02 * S(v * 8) if v < 0.36 else 0.115 + 0.25 * ((v - 0.36) / 0.64) ** 0.8
        n = 9
        pleat = 1 + (0.13 * max(0, v - 0.36) / 0.64) * C(a * n + S(v * 4)) + 0.03 * noise.noise(Vector((C(a) * 2, S(a) * 2, v * 5)))
        return (w * C(a) * pleat * 1.15, w * S(a) * pleat * 0.42, -0.07 - v * 0.78)
    grid(dress, 90, 28, "dress", "cloth_dress")
    for s in (-1, 1):
        grid(lambda u, v, s=s: (s * (0.1 + 0.02 * v) + (u - 0.5) * 0.03, -0.01 + 0.004 * S(v * 3), -0.09 * v), 3, 5, "strap", "cloth_dress", thick=0.004)
    pegs((-0.105, 0.105))
    export("dress")


def heart():
    """A velvet cushion 1.8 m wide, flat on top where the cat stands (z = 0), corded along its seam."""
    pts = []
    for i in range(160):
        t = TAU * i / 160
        pts.append(Vector((16 * S(t) ** 3 / 18 * 0.9, (13 * C(t) - 5 * C(2 * t) - 2 * C(3 * t) - C(4 * t)) / 18 * 0.9)))
    for _ in range(5):          # the cleft and the point are sewn, not cut: rounded
        pts = [(pts[i - 1] + pts[i] * 2 + pts[(i + 1) % 160]) / 4 for i in range(160)]
    mid = Vector((0, 0.06))
    top = max(p.y for p in pts)
    R = 14
    vs, fs, uv = [], [], []
    for side in (-1, 1):
        base = len(vs)
        for j in range(R + 1):
            k = j / R
            for p in pts:
                q = mid + (p - mid) * (1 - k)
                puff = 0.2 * math.sqrt(max(0.0, 1 - (1 - k) ** 2.6)) * (1 - 0.12 * k)
                a = math.atan2(p.y, p.x)
                puff *= 1 + 0.13 * S(a * 23 + 2 * S(a * 5)) * (1 - k) ** 2 * (k > 0)      # gathers along the seam
                vs.append(Vector((q.x, side * puff, q.y - top + 0.02)))
                uv.append((q.x, q.y))
        for j in range(R):
            for i in range(160):
                a, b = base + j * 160 + i, base + j * 160 + (i + 1) % 160
                f = (a, b, b + 160, a + 160)
                fs.append(f if side < 0 else f[::-1])
    o = mesh("heart", vs, fs, "heart_velvet", uv)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    n = len(pts)
    def cord(u, v):
        i = int(round(u * n)) % n
        d = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        a = TAU * v
        p = pts[i] + Vector((d.y, -d.x)) * 0.02 * C(a)
        return (p.x, 0.02 * S(a), p.y - top + 0.02)
    grid(cord, n, 8, "cord", "heart_cord")
    export("heart")


def weed():
    """A clump of ribbon weed about 1 m tall (the game scales and sways it)."""
    rnd = random.Random(4)
    for k in range(13):
        h = rnd.uniform(0.45, 1.0); a = rnd.uniform(0, TAU); ph = rnd.uniform(0, 6); w = rnd.uniform(0.022, 0.036)
        x0, y0 = 0.09 * C(a) * rnd.random(), 0.09 * S(a) * rnd.random()
        lean = rnd.uniform(0.05, 0.3)
        t = rnd.uniform(0.7, 1.15)
        def leaf(u, v):
            tw = ph + v * 2.4
            ww = w * min(1.0, 0.45 + 2.2 * v) * (1 - v ** 1.6) * (u - 0.5) * 2 * (1 + 0.12 * S(v * 40))
            return (x0 + C(a) * lean * v * v + ww * C(tw) + 0.03 * S(v * 7 + ph), y0 + S(a) * lean * v * v * 0.6 + ww * S(tw) + 0.01 * S(u * 6) * (1 - v ** 1.6), v * h)
        grid(leaf, 4, 30, "leaf", "weed_vc", lambda u, v: (0.03 * t + 0.05 * v, (0.12 + 0.13 * v) * t, 0.02 + 0.015 * v), uvscale=(1, 6))
    export("weed")


def feathers(name, items, material, cols, bend=0.18):
    """Little curved leaves, one per item (root, direction, outward normal, length, width), overlapping like tiles."""
    vs, fs, cc, uv = [], [], [], []
    for k, (r, d, n, l, w) in enumerate(items):
        d, n = Vector(d).normalized(), Vector(n).normalized()
        side = d.cross(n).normalized()
        base = len(vs)
        for j in range(5):
            v = j / 4
            ww = w * (0.55 + 0.45 * S(math.pi * min(1, v * 1.25))) * (1 if j < 4 else 0.25)
            for i in (-1, 0, 1):
                vs.append(Vector(r) + d * l * v + side * ww * i + n * (l * bend * S(v * 2.2) * 0.35 - 0.12 * ww * abs(i) + 0.002))
                cc.append(cols(k, v, i))
                uv.append((0.5 + 0.5 * i, v))
        for j in range(4):
            for i in range(2):
                a = base + j * 3 + i
                q = (a, a + 1, a + 4, a + 3)
                nn = (vs[q[1]] - vs[q[0]]).cross(vs[q[3]] - vs[q[0]])
                fs.append(q if nn.dot(n) > 0 else q[::-1])
    return mesh(name, vs, fs, material, uv, cc)


def canary():
    """Faces -X. The body is clothed in small overlapping feathers; the wings are nodes of their own (WingL, WingR), folded
    along the back and hinged at the shoulder so that the game can spread and beat them."""
    rnd = random.Random(8)
    prof = [(-0.245, 0.01), (-0.225, 0.045), (-0.18, 0.075), (-0.13, 0.082), (-0.08, 0.09), (0.0, 0.118), (0.08, 0.112), (0.15, 0.075), (0.21, 0.035), (0.23, 0.02)]
    mid = [0.105, 0.105, 0.108, 0.1, 0.07, 0.01, -0.015, -0.01, 0.005, 0.01]
    def at(t):
        k = min(t, 0.9999) * (len(prof) - 1); i = int(k); f = k - i; f = f * f * (3 - 2 * f)
        return [a + (b - a) * f for a, b in zip((*prof[i], mid[i]), (*prof[i + 1], mid[i + 1]))]
    def body(u, v):
        x, r, z = at(v); a = TAU * u
        return Vector((x, S(a) * r * 0.92, z + C(a) * r))
    def tone(p, k):
        c = Vector((0.86, 0.56, 0.05)).lerp(Vector((0.9, 0.74, 0.28)), max(0, min(1, 0.5 - p.z * 5)))
        if p.x > -0.05 and p.z > 0.02:
            c = c.lerp(Vector((0.5, 0.4, 0.08)), 0.45)
        return c * (0.86 + 0.24 * ((k * 0.618) % 1))
    grid(body, 24, 24, "body", "bird_vc", lambda u, v: tuple(tone(body(u, v), 3) * 0.7))
    items, tint = [], []
    for row in range(30):
        v = 0.985 - row * 0.031
        n = max(6, int(at(v)[1] * 260))
        for i in range(n):
            u = (i + 0.5 * (row % 2) + rnd.uniform(-0.15, 0.15)) / n
            p = body(u, v); e = 1e-3
            along = body(u, min(0.999, v + 0.01)) - body(u, v - 0.01)
            nor = along.cross(body(u + e, v) - body(u - e, v))
            if nor.dot(p - Vector((p.x, 0, at(v)[2]))) < 0:
                nor = -nor
            small = 0.55 if v < 0.36 else 1.0
            if v < 0.1:
                continue
            items.append((p, along, nor, 0.052 * small * rnd.uniform(0.85, 1.15), 0.014 * small)); tint.append(tone(p, len(tint)))
    feathers("down", items, "feather_vc", lambda k, v, i: tuple(tint[k] * (0.62 + 0.42 * v) * (0.92 if i == 0 else 1)))
    items = [((0.19, 0.008 * t, 0.008), (1, 0.11 * t, -0.12), (0, 0, 1), 0.2 - 0.006 * abs(t), 0.013) for t in range(-4, 5)]
    feathers("tail", items, "feather_vc", lambda k, v, i: (0.55 - 0.3 * v, 0.42 - 0.22 * v, 0.1), 0.05)
    # beak, eyes, legs
    for s in (1, -1):
        grid(lambda u, v, s=s: (-0.225 - 0.052 * v, 0.02 * S(TAU * u) * (1 - v) ** 0.8, 0.104 + s * 0.004 - 0.01 * v + max(0, s * C(TAU * u)) * s * 0.018 * (1 - v) ** 0.7), 12, 6, "beak", "beak")
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=10, radius=0.0135, location=(-0.196, 0.059 * s, 0.128))
        bpy.context.active_object.data.materials.append(mat("fish_eye")); bpy.ops.object.shade_smooth()
        rod = lambda a, b, r: grid(lambda u, v: Vector(a).lerp(Vector(b), v) + Vector((C(TAU * u) * r, S(TAU * u) * r, 0.3 * r * S(TAU * u))), 6, 2, "leg", "beak")
        rod((0.02, 0.04 * s, -0.1), (0.0, 0.042 * s, -0.165), 0.0055)
        for dx, dy in ((-0.045, -0.014), (-0.05, 0.0), (-0.045, 0.014), (0.035, 0)):
            rod((0.0, 0.042 * s, -0.163), (dx, 0.042 * s + dy, -0.172), 0.0042)
    bodyparts = list(bpy.context.scene.objects)
    wings = []
    for s, name in ((1, "WingL"), (-1, "WingR")):
        before = set(bpy.context.scene.objects)
        n = (0, s, 0.25)
        rows = [((0.02 + 0.012 * i, 0.1 * s, 0.03 - 0.0085 * i), (1, 0.0, -0.18 + 0.045 * i), n, 0.2 - 0.008 * i, 0.015) for i in range(9)]   # flight feathers
        feathers("prim", [(Vector(r) + Vector((0, 0.0012 * i * s, 0)), d, nn, l, w) for i, (r, d, nn, l, w) in enumerate(rows)], "feather_vc",
                 lambda k, v, i: (0.16, 0.13, 0.05) if i <= 0 else (0.75, 0.6, 0.15), 0.05)
        for row, (x0, ln) in enumerate(((0.0, 0.085), (-0.035, 0.065), (-0.065, 0.05))):  # coverts
            feathers("cov", [((x0 + 0.004 * i, (0.108 + 0.003 * row) * s, 0.055 - 0.0125 * i), (1, 0, -0.12), n, ln, 0.013) for i in range(8)], "feather_vc",
                     lambda k, v, i, row=row: tuple(x * (0.6 + 0.45 * v) for x in ((0.62, 0.5, 0.1) if row else (0.4, 0.34, 0.1))), 0.12)
        mine = [o for o in bpy.context.scene.objects if o not in before]
        bpy.ops.object.select_all(action="DESELECT")
        for o in mine: o.select_set(True)
        bpy.context.view_layer.objects.active = mine[0]
        bpy.ops.object.join()
        w = bpy.context.active_object
        w.name = name
        bpy.context.scene.cursor.location = (-0.04, 0.09 * s, 0.06)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
        wings.append(w)
    bpy.ops.object.select_all(action="DESELECT")
    for o in bodyparts: o.select_set(True)
    bpy.context.view_layer.objects.active = bodyparts[0]
    bpy.ops.object.join()
    b = bpy.context.active_object
    b.name = "canary"
    for w in wings: w.parent = b
    b.data.clear_geometry()                      # the game only spreads its wings; the bird itself is a scan
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "canary.glb"), export_format="GLB", use_selection=True, export_yup=True)
    print("SOFT canary", sum(len(p.vertices) - 2 for o in [b, *wings] for p in o.data.polygons), "triangles")
    bpy.ops.object.delete()


bpy.ops.object.select_all(action="SELECT")
bpy.ops.object.delete()
ONLY = sys.argv[sys.argv.index("--") + 2:]
for f in (washing, heart, weed, canary):   # further arguments: only these
    if not ONLY or f.__name__ in ONLY:
        f()
