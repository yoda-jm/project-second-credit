"""Inkstorm (game 14) models: a cartographer's table. The frame of the board with its brass rule, what lies about it, the pen, the
embers that run on the edge, and the small carved pieces that are set down on the map. Our own designs. Materials are names:
view3d/ink_photo.gd gives them scanned wood, brass and paper; one wear mask is baked per model (photoreal.py).
Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/inkstorm_table.py -- godot/games/inkstorm/art/models [name ...]

Blender X right, Y away from the player, Z up; 1 = ten cells of the board, which is 12.8 x 9.6 about the origin, its top at 0.
table.glb   planks, their top at -0.35            frame.glb   round the board          things.glb  instruments on the table
pen.glb     "pen", its tip at 0     spark.glb, spark_super.glb  "spin" turns about Z
pieces: tree, pine, house, tower, mill (and mill_sails, turning about Y at its own origin), ship, stone
"""
import math, os, random, sys
import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import prism_arena as A
from prism_arena import K, P, TAU, solid, turned, ring, bar

BX, BY, TOP = 6.4, 4.8, -0.35
_n = 0


def join(parts):
    global _n
    _n += 1
    return K.join(parts, "part_%d" % _n)


def at(o, x=0.0, y=0.0, z=0.0, turn=0.0, tilt=None):
    m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(turn, 4, "Z")
    if tilt:
        m = m @ Matrix.Rotation(tilt[0], 4, tilt[1])
    o.data.transform(m)
    return o


def face_up(o):
    if o.data.polygons[0].normal.z < 0:
        o.data.flip_normals()
    return o


def grain(o, along="x", size=3.2, seed=0.0):
    """Lays the wood's grain along a direction of the part."""
    def f(p, n):
        a, b = (p.x, p.y) if along == "x" else (p.y, p.x) if along == "y" else (p.z, p.x)
        c = p.z if along != "z" else p.y
        return (seed + a / size, seed * 1.7 + (b + c) / size * 1.4)
    return P.decal(o, f)


def out(name, parts, size=1024, dry=False):
    e = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(e)
    solids = [o for o in parts if not any("glow" in s.material.name for s in o.material_slots)]
    if size and solids:
        P.bake(solids, os.path.join(K.OUT, "..", "textures", "mask_%s.jpg" % name), size, samples=24)
    P.export_glb(e, name, [(o, e) for o in parts])


def named(o, name, pivot=(0, 0, 0)):
    o.name = name
    o.data.transform(Matrix.Translation(-Vector(pivot)))
    o.location = pivot
    return o


def screw(x, y, z, r=0.045, turn=0.3):
    a = turned([(0, 0.020), (r * 0.6, 0.017), (r, 0.0), (r, -0.02)], "brass_screw", 18, (x, y, z))
    b = at(bar((r * 1.7, r * 0.22, 0.004), (0, 0, 0), "iron_slot", 0.0), x, y, z + 0.021, turn)
    return [a, b]


# ------------------------------------------------------------------------------------------------------------- the table

def table():
    rnd = random.Random(3)
    o = []
    y = -15.0
    while y < 12.0:
        w = rnd.uniform(1.9, 2.5)
        x = -22.0 - rnd.uniform(0, 6)
        while x < 22.0:
            l = rnd.uniform(14, 22)
            p = bar((l - 0.02, w - 0.025, 0.3), (x + l / 2, y + w / 2, TOP - 0.15), "plank", 0.015)
            grain(p, "x", 4.6, rnd.uniform(0, 9))
            v = rnd.uniform(0.78, 1.0)
            P.shade(p, (v, v * rnd.uniform(0.95, 1.0), v * rnd.uniform(0.90, 1.0)))
            o.append(p)
            x += l
        y += w
    t = named(join(o), "table")
    # what stands on it leaves its shade there
    keep = [bar((2 * BX + 1.5, 2 * BY + 1.5, 0.5), (0, 0, TOP + 0.25), "none", 0.0)]
    e = bpy.data.objects.new("root", None)
    bpy.context.collection.objects.link(e)
    P.bake([t], os.path.join(K.OUT, "..", "textures", "mask_table.jpg"), 2048, wide=0.8, samples=24)
    bpy.data.objects.remove(keep[0])
    P.export_glb(e, "table", [(t, e)])


# ------------------------------------------------------------------------------------------------------------- the frame

def frame():
    o = []
    # walnut, mitred at the corners: an outline (outwards from the board, height)
    prof = [(0.17, -0.35), (0.17, 0.10), (0.42, 0.10), (0.47, 0.15), (0.60, 0.17), (0.72, 0.12), (0.76, 0.02), (0.76, -0.20), (0.82, -0.24), (0.82, -0.35)]
    for sx, sy, half, off in ((0, -1, BX, BY), (0, 1, BX, BY), (-1, 0, BY, BX), (1, 0, BY, BX)):
        vs, fs = [], []
        n = len(prof)
        for end in (-1, 1):
            for d, z in prof:
                a, b = end * (half + d), off + d
                vs.append((a, sy * b, z) if sy else (sx * b, a, z))
        fs = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
        me = bpy.data.meshes.new("side")
        me.from_pydata(vs, [], fs)
        s = bpy.data.objects.new("side", me)
        bpy.context.collection.objects.link(s)
        me.materials.append(A.M("walnut"))
        bpy.context.view_layer.objects.active = s
        s.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        s.select_set(False)
        A.finish(s, 0.008, 2)
        grain(s, "x" if sy else "y", 3.6, 0.31 * (sx + 2 * sy + 3))
        o.append(s)
    # the brass rule let into it, all the way round, and its marks
    for sy in (-1, 1):
        o.append(bar((2 * BX + 0.34, 0.17, 0.42), (0, sy * (BY + 0.085), -0.13), "brass_rule", 0.012))
    for sx in (-1, 1):
        o.append(bar((0.17, 2 * BY + 0.02, 0.42), (sx * (BX + 0.085), 0, -0.13), "brass_rule", 0.012))
    marks = []
    for k in range(-63, 64):
        l = 0.12 if k % 10 == 0 else 0.085 if k % 5 == 0 else 0.05
        for sy in (-1, 1):
            marks.append(bar((0.010, l, 0.004), (k * 0.1, sy * (BY + 0.16 - l / 2), 0.081), "iron_mark", 0.0))
        if abs(k) < 48:
            for sx in (-1, 1):
                marks.append(bar((l, 0.010, 0.004), (sx * (BX + 0.16 - l / 2), k * 0.1, 0.081), "iron_mark", 0.0))
    o += marks
    # corner plates, screwed down
    for sx in (-1, 1):
        for sy in (-1, 1):
            c = [(0.20, 0.20), (0.20, -0.75), (0.38, -0.86), (0.60, -0.70), (0.68, -0.40), (0.79, -0.10), (0.79, 0.79), (-0.10, 0.79), (-0.40, 0.68), (-0.70, 0.60), (-0.86, 0.38), (-0.75, 0.20)]
            pts = [(sx * (BX + u), sy * (BY + v)) for u, v in c]
            o.append(solid(pts, 0.165, 0.195, "z", "brass_plate", 0.010))
            for u, v in ((0.62, 0.62), (0.42, -0.62), (-0.62, 0.42)):
                o += screw(sx * (BX + u), sy * (BY + v), 0.196, 0.055, u * 3 + v)
            o.append(turned([(0, 0.13), (0.05, 0.12), (0.085, 0.07), (0.06, 0.03), (0.12, 0.012), (0.13, 0.0)], "brass_knob", 32, (sx * (BX + 0.40), sy * (BY + 0.40), 0.195)))
    # a plate for the maker, and one across from it
    for sy in (-1, 1):
        y = sy * (BY + 0.60)
        o.append(bar((1.7, 0.22, 0.03), (0, y, 0.175), "brass_plate", 0.010))
        for x in (-0.76, 0.76):
            o += screw(x, y, 0.19, 0.035, x)
    f = named(join(o), "frame")
    out("frame", [f], 2048)


# ------------------------------------------------------------------------------------------------ what lies on the table

def scroll(l, r, seed):
    """A rolled chart tied with a ribbon, its axis along X, lying at 0."""
    rnd = random.Random(seed)
    o = []
    pts = []
    turns = 3.2
    n = 90
    for i in range(n + 1):
        a = TAU * turns * i / n
        rr = r * (0.55 + 0.45 * i / n)
        pts.append((rr * math.cos(a), r + rr * math.sin(a)))
    t = 0.012
    outer = pts
    inner = []
    for i, (y, z) in enumerate(pts):
        d = math.hypot(y, z - r)
        inner.append((y * (d - t) / d, r + (z - r) * (d - t) / d))
    o.append(solid(outer + inner[::-1], -l / 2, l / 2, "x", "paper_roll", 0.0))
    o.append(turned([(r + 0.012, -0.09), (r + 0.018, -0.08), (r + 0.018, 0.08), (r + 0.012, 0.09)], "ribbon", 40))
    o[-1].data.transform(Matrix.Translation((rnd.uniform(-0.2, 0.2), 0, r)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
    return join(o)


def compass():
    o = [turned([(0, 0.0), (0.92, 0.0), (0.98, 0.04), (0.98, 0.14), (0.94, 0.17), (0.96, 0.20), (0.92, 0.26), (0.80, 0.28), (0.76, 0.25), (0.76, 0.12), (0, 0.12)], "brass_case", 72),
         turned([(0.76, 0.125), (0.70, 0.14), (0.66, 0.125)], "brass_case", 72)]
    d = turned([(0, 0.112), (0.70, 0.112), (0.70, 0.130), (0, 0.130)], "card", 64)      # with a thickness, so that it faces up
    P.decal(d, lambda p, n: (0.5 + p.x / 1.42, 0.5 + p.y / 1.42))
    o.append(d)
    needle = solid([(0, 0.56), (0.055, 0.0), (0, -0.56), (-0.055, 0.0)], 0.185, 0.20, "z", "steel_needle", 0.004)
    o.append(at(needle, turn=0.5))
    o.append(turned([(0, 0.25), (0.03, 0.24), (0.055, 0.19), (0.055, 0.13)], "brass_case", 24))
    for k in range(36):
        a = TAU * k / 36
        l = 0.07 if k % 3 == 0 else 0.04
        o.append(at(bar((l, 0.008, 0.004), (0.86, 0, 0.272), "iron_mark", 0.0), turn=a))
    # the ring it hangs by
    o.append(at(ring(0.17, 0.028, "brass_case", 0.0, 36), 0, 1.18, 0.09))
    o.append(at(turned([(0, 0.0), (0.05, 0.0), (0.05, 0.12), (0.03, 0.14), (0, 0.14)], "brass_case", 20), 0, 0.92, 0.09, 0, (-math.pi / 2, "X")))
    return join(o)


def dividers():
    o = []
    for s in (-1, 1):
        leg = []
        leg.append(at(solid([(-0.045, 0.0), (0.045, 0.0), (0.035, -1.25), (-0.035, -1.25)], -0.03, 0.03, "z", "brass_leg", 0.012), 0, 0, 0))
        leg.append(at(turned([(0.03, 0.0), (0.028, 0.25), (0.012, 0.75), (0.0, 0.95)], "steel_point", 14), 0, -1.22, 0, 0, (math.pi / 2, "X")))
        g = join(leg)
        g.data.transform(Matrix.Rotation(s * 0.24, 4, "Z"))
        o.append(at(g, 0, 0, 0.09 + s * 0.012))
    o.append(turned([(0, 0.17), (0.07, 0.165), (0.10, 0.14), (0.10, 0.04), (0.07, 0.015), (0, 0.01)], "brass_leg", 28))
    o.append(at(turned([(0.02, 0.0), (0.02, 0.12), (0.05, 0.16), (0.05, 0.30), (0.02, 0.34), (0, 0.34)], "brass_leg", 20), 0, 0.06, 0.09, 0, (-math.pi / 2, "X")))
    return join(o)


def loupe():
    o = [turned([(0.66, 0.03), (0.70, 0.02), (0.75, 0.06), (0.75, 0.13), (0.70, 0.17), (0.66, 0.16), (0.64, 0.10)], "brass_rim", 72)]
    h = turned([(0.0, 0.0), (0.045, 0.0), (0.05, 0.14), (0.085, 0.18), (0.085, 0.24), (0.07, 0.27), (0.075, 0.5), (0.10, 0.85), (0.085, 1.10), (0.04, 1.18), (0, 1.19)], "walnut_handle", 32)
    grain(h, "z", 1.5, 0.4)
    o.append(at(h, 0, -0.98, 0.10, 0, (math.pi / 2, "X")))
    o.append(at(turned([(0.05, -0.02), (0.06, 0.0), (0.06, 0.26), (0.05, 0.28)], "brass_rim", 24), 0, -0.72, 0.10, 0, (math.pi / 2, "X")))
    return join(o)


def inkwell():
    o = [turned([(0, 0.0), (0.62, 0.0), (0.66, 0.03), (0.66, 0.08), (0.60, 0.11), (0.52, 0.12), (0, 0.12)], "brass_foot", 64),
         turned([(0, 0.12), (0.46, 0.12), (0.50, 0.16), (0.50, 0.40), (0.44, 0.52), (0.24, 0.60), (0.20, 0.64), (0.20, 0.74), (0.24, 0.76)], "inkglass", 64),
         turned([(0.17, 0.72), (0.26, 0.72), (0.28, 0.76), (0.26, 0.80), (0.17, 0.80), (0.15, 0.76), (0.17, 0.72)], "brass_foot", 48),
         face_up(turned([(0, 0.70), (0.17, 0.70)], "ink", 32))]
    # the lid, thrown back
    lid = turned([(0, 0.16), (0.04, 0.15), (0.05, 0.11), (0.03, 0.08), (0.12, 0.07), (0.25, 0.03), (0.27, 0.0), (0, 0.0)], "brass_foot", 48)
    o.append(at(lid, 0, 0.37, 0.98, 0, (-1.75, "X")))
    o.append(at(bar((0.14, 0.05, 0.05), (0, 0, 0), "brass_foot", 0.008), 0, 0.29, 0.76))
    return join(o)


def quill():
    """A goose feather standing in the well."""
    n = 26
    pts = []
    for i in range(n + 1):
        u = i / n
        pts.append(Vector((0.10 + 1.15 * u ** 1.25, 0.05 + 0.22 * u, 0.62 + 2.1 * u - 0.35 * u * u)))
    o = [K.tube(pts, [0.028 * (1 - 0.85 * i / n) for i in range(n + 1)], A.M("quill"), verts=8)]
    rnd = random.Random(8)
    vs, fs = [], []
    for s in (-1, 1):
        prev = None
        split = 1.0
        for i in range(int(n * 0.26), n * 6 + 1):
            u = i / (n * 6)
            if u < 0.26:
                continue
            k = min(n - 1, int(u * n))
            p = pts[k].lerp(pts[k + 1], u * n - k)
            t = (pts[k + 1] - pts[k]).normalized()
            side = t.cross(Vector((0, 1, 0))).normalized() * s
            v = (u - 0.26) / 0.74
            w = (0.27 if s > 0 else 0.17) * min(1.0, v * 6) ** 0.6 * (1 - v ** 3) ** 0.7
            if rnd.random() < 0.035:
                split = rnd.uniform(0.45, 0.75)
            split = min(1.0, split + 0.10)
            tip = p + side * w * split - t * -0.16 * min(1.0, w * 5) + Vector((0, -0.10 * w, 0))
            a = len(vs)
            vs += [p, p.lerp(tip, 0.5) + Vector((0, 0.018, 0)), tip]
            if prev is not None:
                fs += [(prev, prev + 1, a + 1, a), (prev + 1, prev + 2, a + 2, a + 1)]
            prev = a
    me = bpy.data.meshes.new("vane")
    me.from_pydata(vs, [], fs)
    f = bpy.data.objects.new("vane", me)
    bpy.context.collection.objects.link(f)
    me.materials.append(A.M("feather"))
    m = f.modifiers.new("s", "SOLIDIFY")
    m.thickness = 0.006
    P.decal(A.finish(f), lambda p, n: (p.x * 0.8, p.z * 0.8))
    o.append(f)
    return join(o)


def things():
    o = [at(compass(), -9.3, 1.5, TOP, 0.3),
         at(dividers(), -8.6, -1.0, TOP, -0.5),
         at(scroll(5.2, 0.33, 1), -10.1, -3.6, TOP, 1.15), at(scroll(4.4, 0.27, 2), -11.0, -2.6, TOP, 1.32), at(scroll(4.6, 0.24, 3), 11.6, -4.4, TOP, -1.25),
         at(inkwell(), 9.0, 2.7, TOP), at(quill(), 9.0, 2.7, TOP), at(loupe(), 8.75, -0.9, TOP, 0.35)]
    t = named(join(o), "things")
    ground = bar((40, 30, 0.2), (0, 0, TOP - 0.1), "none", 0.0)
    e = bpy.data.objects.new("root", None)
    bpy.context.collection.objects.link(e)
    P.bake([t], os.path.join(K.OUT, "..", "textures", "mask_things.jpg"), 2048, samples=24)
    bpy.data.objects.remove(ground)
    # the loupe's lens is laid in by the game: here only the metal
    P.export_glb(e, "things", [(t, e)])


# --------------------------------------------------------------------------------------------------- what moves on the edge

def pen():
    """A dip pen, leaning back from us, its nib on the line."""
    o = []
    vs, fs = [], []
    n, m = 18, 10
    for i in range(n + 1):
        u = i / n
        w = 0.085 * (u ** 0.62) * (1.0 if u < 0.75 else 1.0 - 0.25 * (u - 0.75) / 0.25) + 0.003
        for k in range(m + 1):
            a = (k / m - 0.5) * 2.5
            vs.append((w * math.sin(a), -0.055 * u ** 0.5 * math.cos(a) + 0.03 * u, 0.42 * u))
    for i in range(n):
        for k in range(m):
            q = i * (m + 1) + k
            fs.append((q, q + 1, q + m + 2, q + m + 1))
    me = bpy.data.meshes.new("nib")
    me.from_pydata(vs, [], fs)
    f = bpy.data.objects.new("nib", me)
    bpy.context.collection.objects.link(f)
    me.materials.append(A.M("brass_nib"))
    s = f.modifiers.new("s", "SOLIDIFY")
    s.thickness = 0.010
    o.append(A.finish(f))
    o.append(turned([(0.05, 0.36), (0.082, 0.38), (0.086, 0.42), (0.086, 0.56), (0.075, 0.58), (0.083, 0.60), (0.083, 0.64), (0.062, 0.66)], "steel_ferrule", 32, (0, 0.0, 0)))
    h = turned([(0.058, 0.64), (0.070, 0.70), (0.075, 0.85), (0.055, 1.05), (0.042, 1.30), (0.036, 1.60), (0.030, 1.90), (0.014, 1.95), (0, 1.955)], "lacquer", 32)
    grain(h, "z", 1.2, 0.2)
    o.append(h)
    o.append(turned([(0.044, 1.27), (0.052, 1.28), (0.052, 1.33), (0.043, 1.34)], "brass_nib", 28))
    p = join(o)
    p.data.transform(Matrix.Rotation(-0.42, 4, "X") @ Matrix.Rotation(0.10, 4, "Y"))
    out("pen", [named(p, "pen")], 512)


def ember(bars, r):
    o = [ring(r, 0.016, "brass_cage", 0.0, 32)]
    for k in range(bars):
        a = ring(r, 0.012, "brass_cage", 0.0, 28)
        a.data.transform(Matrix.Rotation(TAU * k / (2 * bars), 4, "Z") @ Matrix.Rotation(math.pi / 2, 4, "X"))
        o.append(a)
    for s in (-1, 1):
        o.append(turned([(0, r + 0.05), (0.018, r + 0.03), (0.030, r), (0, r - 0.01)] if s > 0 else [(0, -r - 0.05), (0.018, -r - 0.03), (0.030, -r), (0, -r + 0.01)], "brass_cage", 16))
    c = join(o)
    g = turned([(0, r * 0.70)] + [(r * 0.70 * math.cos(b), r * 0.70 * math.sin(b)) for b in [math.pi / 2 - math.pi * i / 12 for i in range(1, 12)]] + [(0, -r * 0.70)], "glow_ember", 24)
    return join([c, g])


def spark():
    out("spark", [named(ember(3, 0.12), "spin")], 0)


def spark_super():
    o = [ember(4, 0.16)]
    for k in range(6):
        a = turned([(0.022, 0.0), (0.012, 0.09), (0, 0.13)], "steel_point", 12)
        a.data.transform(Matrix.Rotation(TAU * k / 6, 4, "Z") @ Matrix.Translation((0.17, 0, 0)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        o.append(a)
    out("spark_super", [named(join(o), "spin")], 0)


# ------------------------------------------------------------------------------------------------- the pieces on the map

def tree():
    o = [turned([(0.0, 0.0), (0.055, 0.0), (0.055, 0.012), (0.016, 0.025), (0.013, 0.12)], "boxwood", 20),
         turned([(0.0, 0.10), (0.06, 0.105), (0.105, 0.14), (0.125, 0.20), (0.115, 0.26), (0.080, 0.315), (0.035, 0.345), (0.0, 0.35)], "green", 28),
         turned([(0.1255, 0.194), (0.1275, 0.20), (0.1255, 0.206)], "boxwood", 28)]
    out("tree", [named(join(o), "tree")], 256)


def pine():
    o = [turned([(0.0, 0.0), (0.055, 0.0), (0.055, 0.012), (0.018, 0.022), (0.016, 0.08)], "boxwood", 20),
         turned([(0.0, 0.07), (0.115, 0.075), (0.12, 0.085), (0.060, 0.18), (0.095, 0.185), (0.097, 0.195), (0.045, 0.28), (0.070, 0.285), (0.072, 0.295), (0.012, 0.42), (0.0, 0.43)], "green", 26)]
    out("pine", [named(join(o), "pine")], 256)


def house():
    w, d, h = 0.26, 0.17, 0.12
    b = bar((w, d, h), (0, 0, h / 2), "ivory", 0.006)
    r = solid([(-d / 2 - 0.022, h - 0.004), (d / 2 + 0.022, h - 0.004), (0, h + 0.115)], -w / 2 - 0.018, w / 2 + 0.018, "x", "red", 0.005)
    o = [b, r, bar((0.035, 0.035, 0.09), (0.07, 0.03, h + 0.085), "boxwood", 0.004), bar((0.045, 0.012, 0.07), (0.03, -d / 2, 0.035), "boxwood", 0.003)]
    for x in (-0.07, 0.09):
        o.append(bar((0.035, 0.010, 0.035), (x, -d / 2, 0.072), "iron_pane", 0.002))
    out("house", [named(join(o), "house")], 256)


def tower():
    o = [turned([(0.0, 0.0), (0.085, 0.0), (0.085, 0.02), (0.065, 0.03), (0.055, 0.27), (0.075, 0.285), (0.075, 0.33), (0.0, 0.33)], "ivory", 28),
         turned([(0.0, 0.33), (0.066, 0.332), (0.040, 0.40), (0.010, 0.47), (0.0, 0.52)], "brass_roof", 28)]
    for k in range(8):
        a = TAU * k / 8
        o.append(at(bar((0.02, 0.026, 0.028), (0.066, 0, 0.342), "ivory", 0.003), turn=a))
    o.append(bar((0.03, 0.010, 0.05), (0, -0.060, 0.17), "iron_pane", 0.002))
    out("tower", [named(join(o), "tower")], 256)


def mill():
    o = [turned([(0.0, 0.0), (0.105, 0.0), (0.105, 0.015), (0.090, 0.025), (0.060, 0.26), (0.066, 0.265), (0.066, 0.28), (0.050, 0.315), (0.022, 0.34), (0, 0.345)], "ivory", 24),
         turned([(0.067, 0.262), (0.0705, 0.272), (0.067, 0.283)], "red", 24),
         at(turned([(0, 0.0), (0.012, 0.0), (0.012, 0.09), (0, 0.095)], "boxwood", 12), 0, -0.02, 0.285, 0, (math.pi / 2, "X")),
         bar((0.045, 0.012, 0.075), (0, -0.088, 0.045), "boxwood", 0.003)]
    out("mill", [named(join(o), "mill")], 256)
    s = [at(turned([(0, 0.02), (0.018, 0.012), (0.018, -0.012), (0, -0.012)], "brass_hub", 16), tilt=(math.pi / 2, "X"))]
    for k in range(4):
        b = [bar((0.010, 0.010, 0.22), (0, 0, 0.11), "boxwood", 0.0), bar((0.055, 0.005, 0.16), (0.030, 0.0, 0.135), "paper_sail", 0.0)]
        for q in range(4):
            b.append(bar((0.058, 0.008, 0.005), (0.030, 0, 0.065 + q * 0.045), "boxwood", 0.0))
        g = join(b)
        g.data.transform(Matrix.Rotation(TAU * k / 4, 4, "Y"))
        s.append(g)
    out("mill_sails", [named(join(s), "mill_sails")], 256)


def ship():
    vs, fs = [], []
    secs = [(-0.19, 0.045, 0.10), (-0.14, 0.060, 0.085), (-0.05, 0.068, 0.065), (0.05, 0.064, 0.065), (0.13, 0.040, 0.080), (0.20, 0.004, 0.105)]
    m = 9
    for x, w, z in secs:
        for k in range(m):
            a = math.pi * k / (m - 1)
            vs.append((x, w * math.cos(a) * (0.75 + 0.25 * (1 - math.sin(a))), z - z * 0.95 * math.sin(a) ** 0.7))
    for i in range(len(secs) - 1):
        for k in range(m - 1):
            q = i * m + k
            fs.append((q, q + 1, q + m + 1, q + m))
        fs.append((i * m, (i + 1) * m, (i + 1) * m + m - 1, i * m + m - 1))
    fs.append(tuple(range(m)))
    me = bpy.data.meshes.new("hull")
    me.from_pydata(vs, [], fs)
    h = bpy.data.objects.new("hull", me)
    bpy.context.collection.objects.link(h)
    me.materials.append(A.M("boxwood_dark"))
    bpy.context.view_layer.objects.active = h
    h.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    h.select_set(False)
    o = [A.finish(h, 0.003, 1), bar((0.09, 0.10, 0.035), (-0.145, 0, 0.105), "boxwood", 0.004)]
    for x, t in ((-0.10, 0.33), (0.0, 0.42), (0.10, 0.34)):
        o.append(turned([(0.007, 0.06), (0.005, t), (0, t + 0.005)], "boxwood", 8, (x, 0, 0)))
        for z0, z1, w in ((0.13, 0.13 + (t - 0.13) * 0.48, 0.085), (0.13 + (t - 0.13) * 0.54, t - 0.02, 0.062)):
            q = []
            n = 6
            for i in range(n + 1):
                u = i / n
                for s in (-1, 1):
                    q.append((x + 0.012 + 0.035 * math.sin(u * math.pi), s * w * (1 - 0.12 * u), z0 + (z1 - z0) * u))
            me = bpy.data.meshes.new("sail")
            me.from_pydata(q, [], [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n)])
            f = bpy.data.objects.new("sail", me)
            bpy.context.collection.objects.link(f)
            me.materials.append(A.M("paper_sail"))
            s = f.modifiers.new("s", "SOLIDIFY")
            s.thickness = 0.005
            o.append(A.finish(f))
    o.append(bar((0.06, 0.003, 0.022), (-0.03, 0, 0.415), "red", 0.0))
    b = turned([(0.006, 0.0), (0.003, 0.11), (0, 0.112)], "boxwood", 8)
    o.append(at(b, 0.18, 0, 0.10, 0, (1.2, "Y")))
    out("ship", [named(join(o), "ship")], 512)


def stone():
    rnd = random.Random(5)
    o = []
    for x, y, r in ((0, 0, 0.085), (0.09, 0.03, 0.055), (-0.06, 0.06, 0.05)):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=r, location=(0, 0, 0))
        s = bpy.context.active_object
        for v in s.data.vertices:
            v.co *= rnd.uniform(0.84, 1.10)
            v.co.z *= 1.25
        s.data.materials.append(A.M("pewter"))
        A.finish(s, 0.004, 1)
        o.append(at(s, x, y, r * 0.55))
    out("stone", [named(join(o), "stone")], 256)


ALL = {"table": table, "frame": frame, "things": things, "pen": pen, "spark": spark, "spark_super": spark_super, "tree": tree, "pine": pine,
       "house": house, "tower": tower, "mill": mill, "ship": ship, "stone": stone}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    K.OUT = os.path.abspath(argv[0])
    K.reset()
    for k, f in ALL.items():
        if len(argv) == 1 or k in argv[1:]:
            f()
            K.reset()
