"""Tumbletop (game 22) as an old fairground automaton: everything turned, sawn, painted or cast, with wear masks baked by photoreal.py.
Blender axes here: z up, the toys face +Y (Godot -Z). One cube of the pyramid = 1 x 1 x 1, origin at its centre.
  cube        a painted box in a wooden frame with brass corners; its top is open: the game lays six three-sided slats in it
  pip         a wind-up toy: children body (pivot at its middle), lids, key, spring_l, spring_r, foot_l, foot_r
  serpent     a hinged wooden head (child jaw); serpent_segment  one link of its body, along Y
  red, green, purple   a lacquered ball, a lamp of green glass in a brass cage, an egg with a seam
  imp         a jack on a spring (children head, spring, base)
  disc        a music-box disc hanging from three wires
  gear_0..2   cast gears, flat (axis z)
  wave        a long board of painted waves
  bulb, cloud_0..2, sun, moon, star, curtain, swag, post   the little theatre around
Run: blender -b --factory-startup -P tools/blender/tumbletop_automaton.py -- godot/games/tumbletop/art/models [name ...]"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import brassflow_models as W
from brassflow_models import cyl, sphere, torus, rod, join, box, gear, K, P, empty, finish, link, turned, arc, screw, mat

TAU = math.tau
Y = (0, 1, 0); Z = (0, 0, 1)


def M(name, c, r=0.5, m=0.0, **k): return mat(name, c, r, m, **k)
def brass(): return M("brass", (0.8, 0.58, 0.26), 0.28, 1.0)
def dark(): return M("dark", (0.02, 0.02, 0.02), 0.8)
def wood(): return M("frame_wood", (0.3, 0.18, 0.1), 0.6)


def helix(r, h, turns, wire, material, z=0.0, n=22):
    k = int(turns * n)
    pts = [(r * math.cos(TAU * i / n), r * math.sin(TAU * i / n), z + h * i / k) for i in range(k + 1)]
    return W.sweep(pts, W.ring_profile(wire, 8), material)


def put(o, loc=(0, 0, 0), rot=None):
    o.matrix_world = Matrix.Translation(loc) @ (rot if rot else Matrix()) @ o.matrix_world
    return o


def R(axis, deg): return Matrix.Rotation(math.radians(deg), 4, axis)


def plank_shape(pts, thick, material, bevel=0.01):
    """A flat shape sawn from a board, standing in XZ and facing -Y... and +Y."""
    bm = bmesh.new(); a = [bm.verts.new((x, -thick / 2, z)) for x, z in pts]; b = [bm.verts.new((x, thick / 2, z)) for x, z in pts]; n = len(pts)
    bm.faces.new(a); bm.faces.new(b[::-1])
    for i in range(n): bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("plank"); bm.to_mesh(me); bm.free()
    return finish(link(me, "plank"), material, bevel=bevel, segs=2, smooth=35)


def cube():
    w, b, side, face, d = wood(), brass(), M("side_paint", (0.3, 0.35, 0.6), 0.5), M("side_face", (0.4, 0.45, 0.7), 0.5), dark()
    p = [box((0.90, 0.90, 0.80), (0, 0, -0.085), side, bevel=0.004)]
    p.append(box((0.9, 0.9, 0.01), (0, 0, 0.32), d))
    for s in (-1, 1):
        for q in (-1, 1): p.append(box((0.085, 0.085, 0.985), (s * 0.4475, q * 0.4475, 0), w, bevel=0.010, segs=2))
        for z, h in ((0.452, 0.088), (-0.440, 0.105)):
            p.append(box((0.82, 0.045, h), (0, s * 0.4655, z), w, bevel=0.008, segs=2)); p.append(box((0.045, 0.82, h), (s * 0.4655, 0, z), w, bevel=0.008, segs=2))
        for rot in (0, 90):                       # a raised lozenge with a brass stud on each side
            o = box((0.44, 0.02, 0.44), (0, 0, 0), face, rot=(0, math.radians(45), 0), bevel=0.007, segs=2); o.data.transform(o.matrix_world); o.matrix_world = Matrix()
            o.data.transform(Matrix.Scale(1.12, 4, (1, 0, 0)))
            p.append(put(o, (0, 0, 0), R("Z", rot) @ Matrix.Translation((0, s * 0.455, 0.0))))
            p.append(put(turned((0, 0, 0), (0, s, 0), [(0, 0.052), (0.012, 0.052)] + arc(0.012, 0.030, 0.016, 60, 0, 4) + [(0.034, 0.0)], b, segs=24), (0, 0, 0), R("Z", rot) @ Matrix.Translation((0, s * 0.463, 0))))
    for sx in (-1, 1):
        for sy in (-1, 1):
            for z in (0.44, -0.44):               # brass shoes on the corners
                c = (sx * 0.4475, sy * 0.4475, z); p.append(box((0.097, 0.097, 0.115), c, b, bevel=0.008, segs=2))
                for ax in ("x", "y"):
                    at = (sx * 0.4955, sy * 0.4475, z) if ax == "x" else (sx * 0.4475, sy * 0.4955, z)
                    p.append(sphere(0.011, at, b, scale=(0.5, 1, 1) if ax == "x" else (1, 0.5, 1)))
    W.export(join(p, "cube"), "cube")


def eye(x, y, z, r, iris, white, pupil):
    """A glass eye looking along +Y and a little to the middle."""
    d = Vector((-x * 0.25, 1, 0.02)).normalized(); c = Vector((x, y, z))
    o = [sphere(r, c, white), turned(c + d * r * 0.90, d, [(0, r * 0.46), (r * 0.06, r * 0.45), (r * 0.10, r * 0.40)], iris, segs=28), turned(c + d * r * 0.95, d, [(0, r * 0.25), (r * 0.075, r * 0.24), (r * 0.09, r * 0.2)], pupil, segs=24)]
    o.append(sphere(r * 0.09, c + d * r * 1.02 + Vector((r * 0.16, 0, r * 0.18)), white))
    return o


def pip():
    o_, b, cream, red, d = M("pip_orange", (0.95, 0.4, 0.06), 0.3), brass(), M("pip_cream", (0.9, 0.8, 0.6), 0.4), M("pip_felt", (0.45, 0.03, 0.05), 0.9), dark()
    white, iris, pupil = M("eye_white", (0.92, 0.9, 0.84), 0.1), M("eye_iris", (0.1, 0.3, 0.5), 0.15), M("eye_black", (0.01, 0.01, 0.01), 0.1)
    C = Vector((0, 0, 0.40)); r = 0.255
    prof = [(r - r * 0.96 * math.cos(a), r * math.sin(a) * (1.0 + 0.04 * math.cos(a))) for a in np_lin(0, math.pi, 30)]
    body = [turned(C - Vector((0, 0, r)), Z, prof, o_)]
    body.append(torus(r + 0.002, 0.011, C, b)); body += [sphere(0.0105, C + Vector((math.cos(a), math.sin(a), 0)) * (r + 0.012), b) for a in np_lin(0, TAU, 17)[:-1]]
    bell = [(0.17, 0.105), (0.215, 0.100), (0.222, 0.108), (0.235, 0.108), (0.242, 0.100), (0.31, 0.083), (0.317, 0.091), (0.33, 0.091), (0.337, 0.082), (0.40, 0.071)]
    body.append(turned(C + Vector((0, 0, -0.035)), (0, 1, -0.16), bell, o_))
    body.append(turned(C + Vector((0, 0, -0.035)), (0, 1, -0.16), [(0.395, 0.070), (0.41, 0.080), (0.45, 0.105), (0.475, 0.128), (0.482, 0.130), (0.480, 0.122), (0.45, 0.092), (0.40, 0.055)], b))
    body.append(turned(C + Vector((0, 0, -0.035)), (0, 1, -0.16), [(0.41, 0.060), (0.412, 0.0)], d))
    for z in (0.225, 0.323): body.append(turned(C + Vector((0, 0, -0.035)) + Vector((0, 1, -0.16)).normalized() * (z - 0.004), (0, 1, -0.16), [(0, 0.108 if z < 0.3 else 0.091), (0.003, 0.112 if z < 0.3 else 0.095), (0.014, 0.112 if z < 0.3 else 0.095), (0.017, 0.10 if z < 0.3 else 0.085)], b))
    for s in (1, -1):
        body += eye(s * 0.093, 0.165, 0.525, 0.080, iris, white, pupil)
        ck = Vector((s * 0.19, 0.155, 0.385)); body.append(turned(ck, (s * 0.72, 0.66, -0.05), [(0, 0.040), (0.006, 0.038), (0.009, 0.0)], M("pip_cheek", (0.85, 0.12, 0.08), 0.35), segs=24))
    hat = Matrix.Translation(C + Vector((0.03, -0.05, 0.235))) @ R("Y", 12) @ R("X", 8)
    body.append(put(turned((0, 0, 0), Z, [(0, 0.108), (0.012, 0.112), (0.02, 0.105), (0.12, 0.082), (0.128, 0.076), (0.13, 0.0)], red), rot=hat)); body.append(put(torus(0.109, 0.010, (0, 0, 0.012), b), rot=hat)); body.append(put(sphere(0.018, (0, 0, 0.135), b), rot=hat))
    tas = [hat @ Vector(q) for q in ((0, 0, 0.14), (0.05, -0.01, 0.138), (0.088, -0.015, 0.105), (0.098, -0.018, 0.05))]; body.append(W.sweep(P.bend(tas, 6), W.ring_profile(0.005, 6), b)); body.append(put(turned((0, 0, -0.06), Z, [(0, 0.022), (0.045, 0.014), (0.06, 0.006)], b, segs=20), tas[-1]))
    body = join(body, "body", C)
    lids = []
    for s in (1, -1):
        h = sphere(0.088, (s * 0.093, 0.165, 0.525), o_)
        bm = bmesh.new(); bm.from_mesh(h.data); bm.transform(h.matrix_world); bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < 0.525 - 0.001], context="VERTS"); h.matrix_world = Matrix(); bm.to_mesh(h.data); bm.free(); lids.append(h)
    lids = join(lids, "lids", (0, 0.165, 0.525))
    kp = Vector((0, -0.25, 0.42)); k = [turned(kp, (0, -1, 0), [(0, 0.028), (0.012, 0.028), (0.016, 0.014), (0.11, 0.014), (0.115, 0.022), (0.135, 0.022), (0.14, 0.0)], b, segs=24)]
    for s in (1, -1): k.append(put(torus(0.050, 0.013, (0, 0, 0), b, scale=(1.15, 1, 1)), kp + Vector((s * 0.062, -0.125, 0)), R("X", 90)))
    key = join(k, "key", kp)
    ch = [(body, None), (lids, None), (key, None)]
    for s, n in ((1, "l"), (-1, "r")):
        x = s * 0.115; sp = join([helix(0.036, 0.15, 4, 0.0075, M("steel", (0.6, 0.6, 0.62), 0.3, 1.0))], "spring_" + n, (0, 0, 0)); sp.data.transform(Matrix.Translation((x, 0, 0.06))); pivot(sp, (x, 0, 0.06))
        shoe = [turned((x, 0, 0.045), Z, [(0, 0.052), (0.012, 0.052), (0.02, 0.046), (0.022, 0.0)], b, segs=24)]
        f = sphere(0.1, (x + s * 0.012, 0.045, 0.0), red, scale=(0.80, 1.35, 0.75)); bm = bmesh.new(); bm.from_mesh(f.data); bm.transform(f.matrix_world); f.matrix_world = Matrix()
        for v in bm.verts: v.co.z = max(v.co.z, 0.012)
        bm.to_mesh(f.data); bm.free(); shoe.append(f); shoe.append(turned((x + s * 0.012, 0.045, 0), Z, [(0, 0.079), (0.014, 0.081), (0.018, 0.076)], wood(), segs=40)); shoe[-1].data.transform(Matrix.Translation((0, 0.045, 0)) @ Matrix.Scale(1.62, 4, (0, 1, 0)) @ Matrix.Translation((0, -0.045, 0)))
        ch += [(sp, None), (join(shoe, "foot_" + n, (x, 0, 0)), None)]
    root = empty("pip"); W.export(root, "pip", [(c, root) for c, _ in ch])


def np_lin(a, b, n): return [a + (b - a) * i / (n - 1) for i in range(n)]


def pivot(o, p):
    o.data.transform(o.matrix_world); o.matrix_world = Matrix(); o.data.transform(Matrix.Translation(-Vector(p))); o.matrix_world = Matrix.Translation(p)


def serpent_mats(): return M("snake_purple", (0.35, 0.08, 0.5), 0.35), M("snake_cream", (0.85, 0.72, 0.5), 0.4), brass()


def serpent():
    p, c, b = serpent_mats(); red = M("pip_felt", (0.45, 0.03, 0.05), 0.9); gold, pupil, white = M("eye_gold", (0.95, 0.6, 0.05), 0.1), M("eye_black", (0.01, 0.01, 0.01), 0.1), M("eye_white", (0.92, 0.9, 0.84), 0.1)
    prof = [(-0.20, 0.0), (-0.19, 0.07), (-0.16, 0.115), (-0.10, 0.155), (-0.02, 0.175), (0.06, 0.168), (0.14, 0.140), (0.21, 0.118), (0.27, 0.105), (0.31, 0.080), (0.325, 0.040), (0.33, 0.0)]
    def half(up):
        o = turned((0, 0, 0), Y, [(y + 0.2, r) for y, r in prof], p if up else c, segs=40); o.data.transform(Matrix.Translation((0, -0.2, 0)))
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, 0, 0), plane_no=(0, 0, -1 if up else 1), clear_outer=True)
        e = [x for x in bm.edges if x.is_boundary]; bmesh.ops.holes_fill(bm, edges=e, sides=200); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for v in bm.verts:
            v.co.x *= 1.12; v.co.z *= 1.05 if up else 0.62
        bm.to_mesh(o.data); bm.free(); return o
    top = [half(True)]
    for s in (1, -1):
        top += eye(s * 0.098, 0.03, 0.155, 0.060, gold, white, pupil)
        top.append(turned((s * 0.098, 0.022, 0.155), (0, -1, 0.35), [(-0.02, 0.066), (0.02, 0.066), (0.06, 0.03), (0.065, 0)], p, segs=24))
        top.append(sphere(0.012, (s * 0.04, 0.315, 0.055), M("eye_black", (0.01, 0.01, 0.01), 0.1)))
        top.append(turned((s * 0.155, -0.10, -0.01), (s, 0, 0), [(0, 0.045), (0.035, 0.045), (0.045, 0.036), (0.047, 0)], b, segs=24))
        t = turned((s * 0.055, 0.26, 0.0), (0, 0, -1), [(0, 0.016), (0.03, 0.011), (0.075, 0.001)], c, segs=14); top.append(t)
    for i in range(4): top.append(plank_shape([(-0.035 + 0.006 * i, 0), (0.035 - 0.006 * i, 0), (0, 0.05 - 0.007 * i)], 0.014, b, 0.003)); put(top[-1], (0, -0.13 + 0.07 * i, 0.158 - 0.004 * i), R("Z", 90))
    jaw = [half(False)]
    tongue = [(-0.018, 0), (0.018, 0), (0.018, 0.22), (0.05, 0.31), (0.03, 0.315), (0, 0.25), (-0.03, 0.315), (-0.05, 0.31), (-0.018, 0.22)]
    t = plank_shape(tongue, 0.010, red, 0.002); jaw.append(put(t, (0, 0.10, 0.006), R("X", -90)))
    head = join(top, "head"); j = join(jaw, "jaw", (0, -0.10, -0.01)); root = empty("serpent"); W.export(root, "serpent", [(head, root), (j, root)])


def serpent_segment():
    p, c, b = serpent_mats()
    o = [turned((0, -0.09, 0), Y, [(0, 0.10), (0.006, 0.108), (0.04, 0.150), (0.062, 0.156), (0.118, 0.156), (0.14, 0.150), (0.174, 0.108), (0.18, 0.10)], p), turned((0, -0.014, 0), Y, [(0, 0.157), (0.002, 0.163), (0.026, 0.163), (0.028, 0.157)], b), turned((0, -0.13, 0), Y, [(0, 0.05), (0.26, 0.05)], dark(), segs=20)]
    for i in range(10):
        a = TAU * i / 10; o.append(sphere(0.021, (0.151 * math.cos(a), -0.048, 0.151 * math.sin(a)), c, scale=(1, 1, 1)))
    o = join(o, "serpent_segment"); W.export(o, "serpent_segment")


def ball(name, parts): W.export(join(parts, name), name)


def red():
    r, b, c = M("ball_red", (0.75, 0.03, 0.02), 0.2), brass(), M("ball_cream", (0.9, 0.8, 0.6), 0.3); C = Vector((0, 0, 0.22))
    o = [sphere(0.22, C, r)]
    for s in (1, -1): o.append(turned(C + Vector((0, 0, s * 0.055)), (0, 0, s), [(0, 0.2145), (0.002, 0.2165), (0.022, 0.2075), (0.024, 0.20)], c, segs=56)); o.append(turned(C + Vector((0, 0, s * 0.205)), (0, 0, s), [(0, 0.07), (0.010, 0.066), (0.02, 0.03), (0.022, 0)], b, segs=28))
    ball("red", o)


def green():
    g, b = M("lamp_glow", (0.15, 1.0, 0.35), 0.2, emit=1.5), brass(); C = Vector((0, 0, 0.23)); o = [sphere(0.19, C, g)]
    for k in range(4): o.append(put(torus(0.205, 0.0085, (0, 0, 0), b), C, R("Z", 45 * k) @ R("X", 90)))
    o.append(torus(0.205, 0.011, C, b))
    for s in (1, -1): o.append(turned(C + Vector((0, 0, s * 0.185)), (0, 0, s), [(0, 0.075), (0.016, 0.075), (0.03, 0.045), (0.045, 0.02), (0.047, 0)], b, segs=28))
    ball("green", o)


def purple():
    p, c, b = serpent_mats(); C = Vector((0, 0, 0))
    o = [turned(C, Z, [(0.26 - 0.26 * math.cos(a), 0.205 * math.sin(a) * (1 + 0.14 * math.cos(a))) for a in np_lin(0, math.pi, 30)], p)]
    o.append(turned((0, 0, 0.235), Z, [(0, 0.209), (0.002, 0.217), (0.022, 0.216), (0.024, 0.205)], b, segs=56))
    for j, z in enumerate((0.12, 0.33, 0.41)):
        a0 = math.acos(1 - z / 0.26); r = 0.205 * math.sin(a0) * (1 + 0.14 * math.cos(a0)); n = (12, 11, 7)[j]
        for i in range(n): a = TAU * (i + 0.5 * j) / n; o.append(sphere(0.024 - 0.004 * j, (r * math.cos(a) * 0.985, r * math.sin(a) * 0.985, z), c, scale=(1, 1, 1)))
    ball("purple", o)


def imp():
    g, b, c = M("imp_green", (0.15, 0.5, 0.08), 0.35), brass(), M("imp_cream", (0.9, 0.8, 0.6), 0.4); white, pupil = M("eye_white", (0.92, 0.9, 0.84), 0.1), M("eye_black", (0.01, 0.01, 0.01), 0.1); red_ = M("pip_felt", (0.45, 0.03, 0.05), 0.9)
    base = join([turned((0, 0, 0), Z, [(0, 0.15), (0.02, 0.155), (0.05, 0.14), (0.07, 0.10), (0.072, 0)], red_), turned((0, 0, 0.018), Z, [(0, 0.157), (0.012, 0.157)], b)], "base")
    sp = join([helix(0.075, 0.16, 4, 0.011, M("steel", (0.6, 0.6, 0.62), 0.3, 1.0))], "spring"); sp.data.transform(Matrix.Translation((0, 0, 0.06))); pivot(sp, (0, 0, 0.06))
    C = Vector((0, 0, 0.36)); h = [turned(C - Vector((0, 0, 0.165)), Z, [(0.165 - 0.165 * math.cos(a), 0.175 * math.sin(a) * (1 - 0.10 * math.cos(a))) for a in np_lin(0, math.pi, 26)], g)]
    h.append(turned((0, 0, 0.205), Z, [(0, 0.11), (0.012, 0.13), (0.03, 0.12)], b))
    for s in (1, -1):
        h += eye(s * 0.066, 0.115, 0.405, 0.050, M("eye_gold", (0.95, 0.6, 0.05), 0.1), white, pupil)
        h.append(W.sweep(P.bend([(s * 0.09, -0.01, 0.49), (s * 0.15, -0.015, 0.545), (s * 0.155, -0.02, 0.62)], 6), W.ring_profile(0.018, 10), c)); h.append(turned((s * 0.155, -0.02, 0.615), (0, 0, 1), [(0, 0.018), (0.01, 0.017), (0.05, 0.001)], c, segs=12))
        e = plank_shape([(0, -0.045), (0.12, 0.02), (0.15, 0.075), (0.06, 0.05), (0, 0.045)], 0.022, g, 0.006); e.data.transform(Matrix.Scale(s, 4, (1, 0, 0))); h.append(put(e, (s * 0.155, 0, 0.37)))
    h.append(turned((0, 0.155, 0.345), Y, [(0, 0.028), (0.03, 0.026), (0.045, 0.014), (0.048, 0)], g, segs=20))
    m = [(0.11 * math.sin(a), 0.178 * math.cos(a) * 0.96, 0.285 + 0.055 * (a / 0.66) ** 2) for a in np_lin(-0.66, 0.66, 13)]; h.append(W.sweep(m, W.ring_profile(0.016, 8), pupil))
    for i in range(1, 12, 2): q = Vector(m[i]); h.append(box((0.018, 0.012, 0.022), q + Vector((0, 0.012, 0.004)), c, bevel=0.002))
    root = empty("imp"); W.export(root, "imp", [(x, root) for x in (base, sp, join(h, "head", (0, 0, 0.22)))])


def disc():
    b, g = brass(), M("disc_lamp_glow", (0.5, 0.8, 1.0), 0.2, emit=1.2); wire = M("steel", (0.6, 0.6, 0.62), 0.3, 1.0); o = []
    o.append(turned((0, 0, -0.012), Z, [(0, 0.43), (0.002, 0.44), (0.020, 0.44), (0.022, 0.43)], b, segs=64))
    for r in (0.40, 0.30, 0.20): o.append(torus(r, 0.010, (0, 0, 0.012), b))
    rnd = random.Random(4)
    for r in (0.37, 0.335, 0.265, 0.235):         # the tune: rows of raised pins and slots
        for i in range(int(r * 90)):
            if rnd.random() < 0.55: a = TAU * i / int(r * 90); o.append(box((0.030, 0.014, 0.012), (r * math.cos(a), r * math.sin(a), 0.014), b if rnd.random() < 0.5 else dark(), rot=(0, 0, a + math.pi / 2), bevel=0.003))
    o.append(turned((0, 0, 0.01), Z, [(0, 0.15), (0.015, 0.148), (0.022, 0.13), (0.024, 0)], M("pip_felt", (0.45, 0.03, 0.05), 0.9)))
    for i in range(12): a = TAU * i / 12; o.append(sphere(0.022, (0.44 * math.cos(a), 0.44 * math.sin(a), 0.0), g))
    d = join(o, "plate"); w = []
    for i in range(3):
        a = TAU * i / 3 + 0.5; e = Vector((0.41 * math.cos(a), 0.41 * math.sin(a), 0.01)); w.append(rod(e, (0, 0, 1.15), 0.005, wire, verts=6)); w.append(sphere(0.016, e, b))
    w.append(sphere(0.022, (0, 0, 1.15), b)); w.append(rod((0, 0, 1.15), (0, 0, 14), 0.0055, wire, verts=6)); w = join(w, "wires")
    root = empty("disc"); W.export(root, "disc", [(d, root), (w, root)])


def gears():
    for i, (r, n, s) in enumerate(((1.0, 24, 5), (0.62, 15, 4), (1.5, 36, 6))):
        m = brass() if i != 2 else M("iron", (0.2, 0.2, 0.21), 0.5, 1.0); o = gear(r, n, 0.16, m, hub=brass(), spokes=s, name="gear_%d" % i); W.export(o, "gear_%d" % i)


def bulb():
    o = [turned((0, 0, 0), Z, [(0, 0.055), (0.02, 0.060), (0.03, 0.045), (0.06, 0.042), (0.065, 0.036), (0.066, 0)], brass(), segs=20)]
    o.append(turned((0, 0, 0.06), Z, [(0, 0.030), (0.03, 0.045), (0.07, 0.068), (0.105, 0.066), (0.135, 0.044), (0.15, 0.012), (0.151, 0)], M("bulb_glow", (1.0, 0.7, 0.35), 0.2, emit=2.0), segs=20)); W.export(join(o, "bulb"), "bulb")


def clouds():
    sets = (((0, 0.1, 0.55), (-0.75, 0.0, 0.40), (0.72, -0.02, 0.44), (-0.35, 0.28, 0.42), (0.38, 0.25, 0.40), (1.1, -0.1, 0.26), (-1.15, -0.1, 0.25)),
            ((0, 0.05, 0.42), (-0.5, -0.02, 0.32), (0.52, 0.02, 0.36), (0.15, 0.25, 0.32), (0.92, -0.1, 0.22)), ((0, 0.0, 0.36), (-0.42, 0.02, 0.28), (0.44, -0.05, 0.25), (-0.15, 0.2, 0.28)))
    for i, c in enumerate(sets):
        def outline(grow):
            pts = []
            for k in range(160):
                a = TAU * k / 160; d = Vector((math.cos(a), math.sin(a))); t = 0
                for x, z, r in c:
                    r += grow; b_ = x * d.x + z * d.y; q = b_ * b_ - (x * x + z * z - r * r)
                    if q > 0: t = max(t, b_ + math.sqrt(q))
                pts.append((d.x * t, max(d.y * t, -0.22 - grow)))
            return pts
        o = [plank_shape(outline(0), 0.05, M("cloud_paint", (0.9, 0.85, 0.75), 0.6), 0.008)]; b = plank_shape(outline(-0.07), 0.03, M("cloud_light", (1, 1, 1), 0.6), 0.008); o.append(put(b, (0, -0.03, -0.012)))
        o.append(rod((0, 0.05, 0), (0, 0.05, -7), 0.022, brass())); o.append(box((0.5, 0.03, 0.07), (0, 0.035, -0.08), wood(), bevel=0.005)); W.export(join(o, "cloud_%d" % i), "cloud_%d" % i)


def star_shape(n, a, b, turn=math.pi / 2):
    return [((a if k % 2 == 0 else b) * math.cos(turn + math.pi * k / n), (a if k % 2 == 0 else b) * math.sin(turn + math.pi * k / n)) for k in range(2 * n)]


def face(o, z, gold, ink):
    for s in (1, -1):
        o.append(put(torus(0.115, 0.016, (0, 0, 0), ink, scale=(1, 0.55, 1)), (s * 0.24, -0.06, z + 0.13), R("X", 90))); o.append(sphere(0.045, (s * 0.24, -0.055, z + 0.13), ink, scale=(1, 0.5, 1)))
        o.append(W.sweep(P.bend([(s * 0.11, -0.065, z + 0.25), (s * 0.24, -0.07, z + 0.30), (s * 0.38, -0.062, z + 0.24)], 6), W.ring_profile(0.016, 8), ink)); o.append(sphere(0.10, (s * 0.37, -0.04, z - 0.10), M("sun_cheek", (0.8, 0.2, 0.08), 0.4), scale=(1, 0.28, 1)))
    o.append(turned((0, -0.03, z + 0.02), (0, -1, 0.0), [(0, 0.06), (0.06, 0.05), (0.09, 0.02), (0.092, 0)], gold, segs=20)); o.append(W.sweep(P.bend([(-0.2, -0.06, z - 0.16), (0, -0.07, z - 0.255), (0.2, -0.06, z - 0.16)], 8), W.ring_profile(0.018, 8), ink))


def sky_things():
    gold, ink = M("sun_gold", (1.0, 0.68, 0.18), 0.35, 1.0), M("sun_ink", (0.16, 0.07, 0.03), 0.5)
    o = [plank_shape(star_shape(16, 1.15, 0.78), 0.05, M("sun_ray", (0.9, 0.4, 0.1), 0.5), 0.006), put(plank_shape(star_shape(8, 1.3, 0.55, math.pi / 2), 0.03, gold, 0.005), (0, -0.03, 0))]
    o.append(turned((0, -0.02, 0), (0, -1, 0), [(0, 0.66), (0.02, 0.67), (0.035, 0.65), (0.05, 0.62), (0.085, 0.35), (0.092, 0)], gold, segs=64)); n = len(o); face(o, 0, gold, ink)
    for q in o[n:]: q.matrix_world = Matrix.Translation((0, -0.045, 0)) @ q.matrix_world
    W.export(join(o, "sun"), "sun")
    K.reset(); gold, ink = M("sun_gold", (1.0, 0.68, 0.18), 0.35, 1.0), M("sun_ink", (0.16, 0.07, 0.03), 0.5); pts = [(math.cos(a), math.sin(a)) for a in np_lin(math.radians(50), math.radians(310), 50)] + [(0.34 + 0.79 * math.cos(a), 0.79 * math.sin(a)) for a in np_lin(math.radians(284), math.radians(76), 40)]
    o = [plank_shape(pts, 0.09, M("moon_silver", (0.85, 0.85, 0.9), 0.3, 1.0), 0.014)]; o.append(sphere(0.045, (-0.62, -0.05, 0.22), ink, scale=(1, 0.5, 1))); o.append(W.sweep(P.bend([(-0.40, -0.05, -0.25), (-0.52, -0.055, -0.33), (-0.60, -0.05, -0.28)], 6), W.ring_profile(0.016, 8), ink)); W.export(join(o, "moon"), "moon")
    K.reset(); o = [plank_shape(star_shape(5, 0.3, 0.13), 0.04, M("sun_gold", (1.0, 0.68, 0.18), 0.35, 1.0), 0.008), rod((0, 0, 0.3), (0, 0, 9), 0.006, M("steel", (0.6, 0.6, 0.62), 0.3, 1.0), verts=6)]; W.export(join(o, "star"), "star")


def drape(w, h, nx, nz, f, material, name):
    bm = bmesh.new(); g = [[bm.verts.new(f(i / nx, j / nz)) for i in range(nx + 1)] for j in range(nz + 1)]; uv = bm.loops.layers.uv.new("UVMap")
    for j in range(nz):
        for i in range(nx):
            q = bm.faces.new((g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]))
            for l, (a, b) in zip(q.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))): l[uv].uv = (a / nx, b / nz)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); o = finish(link(me, name), material, smooth=80)
    if sum(p.normal.y for p in o.data.polygons) > 0: o.data.flip_normals()
    return o


def cloths():
    """curtain: 4 wide (x 0..4), 12 high (z -12..0), deep pleats; it opens by being squeezed in x. swag: 4 wide, hanging from z = 0."""
    v, g = M("velvet_red", (0.4, 0.02, 0.03), 0.9), M("fringe_gold", (0.8, 0.55, 0.2), 0.5); rnd = random.Random(2); ph = [rnd.uniform(0, 6) for _ in range(6)]
    def pl(u, k): return 0.17 * math.sin(u * TAU * 7 + 0.5 * math.sin(u * 9 + ph[0]) + 0.35 * k * math.sin(u * 23 + ph[1])) * (0.8 + 0.3 * k) + 0.05 * math.sin(u * TAU * 15 + ph[2] + k)
    o = [drape(4, 12, 220, 24, lambda u, k: (4 * u, pl(u, k), -12 * k), v, "curtain"), drape(4, 0.3, 220, 2, lambda u, k: (4 * u, pl(u, 1) * 1.02 - 0.02, -11.72 - 0.34 * k), g, "fringe")]; W.P.export_glb(join(o, "curtain"), "curtain", ())
    K.reset(); v, g = M("velvet_red", (0.4, 0.02, 0.03), 0.9), M("fringe_gold", (0.8, 0.55, 0.2), 0.5)
    def sw(u, k):
        dip = 1 - (2 * u - 1) ** 2; z = -k * (0.45 + 1.0 * dip); return (4 * u, -0.10 * math.sin(k * 15 + 1.5 * (2 * u - 1) ** 2) * (0.25 + dip) - 0.28 * dip * math.sin(k * math.pi * 0.9), z)
    o = [drape(4, 1, 60, 60, sw, v, "swag"), drape(4, 1, 60, 2, lambda u, k: (lambda q: (q[0], q[1] - 0.012, q[2] - 0.17 * k))(sw(u, 1)), g, "fr")]; W.P.export_glb(join(o, "swag"), "swag", ())


def post():
    """A turned and gilded column, 12 tall, its top at z = 0, with sockets for bulbs down its front every 0.75."""
    g, p = M("sun_gold", (1.0, 0.68, 0.18), 0.35, 1.0), M("post_paint", (0.45, 0.06, 0.05), 0.4); o = [turned((0, 0, -12), Z, [(0, 0.34), (12, 0.34)], p, segs=40)]
    for i in range(17): o.append(turned((0, 0, -0.06 - 0.75 * i), (0, 0, -1), [(0, 0.345), (0.01, 0.39), (0.05, 0.41), (0.09, 0.39), (0.10, 0.345)], g, segs=40))
    for i in range(16):
        for a in (-50, 50): o.append(put(plank_shape([(-0.10, 0), (0, 0.24), (0.10, 0), (0, -0.24)], 0.03, g, 0.006), (0, 0, 0), Matrix.Translation((0.335 * math.sin(math.radians(a)), -0.335 * math.cos(math.radians(a)), -0.48 - 0.75 * i)) @ R("Z", a)))
    W.P.export_glb(join(o, "post"), "post", ())


def wave():
    """A board of painted waves, 24 wide, 1.6 deep below its crests (crests at z = 0), which the game rocks to and fro."""
    pts = []
    for k in range(20):                            # each crest curls over to the right
        x = -12 + 1.2 * k
        pts += [(x + 1.2 * u, z) for u, z in ((0.0, -0.36), (0.16, -0.345), (0.34, -0.28), (0.52, -0.16), (0.66, -0.05), (0.80, 0.0), (0.93, -0.02), (1.01, -0.09), (1.0, -0.165), (0.94, -0.17), (0.955, -0.12), (0.91, -0.085), (0.85, -0.12), (0.84, -0.21), (0.89, -0.305))]
    o = [plank_shape(pts + [(12, -1.6), (-12, -1.6)], 0.05, M("wave_paint", (0.1, 0.35, 0.5), 0.5), 0.0)]
    for dz, r in ((-0.10, 0.011), (-0.22, 0.007)):
        for k in range(20):
            x = -12 + 1.2 * k; q = [(x + 1.2 * u, -0.028, z + dz) for u, z in ((0.05, -0.36), (0.30, -0.30), (0.52, -0.18), (0.68, -0.07), (0.80, -0.03))]
            o.append(W.sweep(P.bend(q, 4), W.ring_profile(r, 6), M("wave_foam", (0.9, 0.9, 0.82), 0.5)))
    W.P.export_glb(join(o, "wave"), "wave", ())


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]; K.OUT = os.path.abspath(a[0]); want = a[1:]
    for f in (cube, pip, serpent, serpent_segment, red, green, purple, imp, disc, gears, bulb, clouds, sky_things, cloths, post, wave):
        if not want or f.__name__ in want:
            K.reset(); f(); print("made", f.__name__)
