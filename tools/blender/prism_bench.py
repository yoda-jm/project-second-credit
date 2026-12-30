"""Prism Breaker (game 13) models: a table game a cabinet maker and a glassmaker might have built together. Our own designs. A
walnut tray lined with brass holds a slab of stone; on it stand cast glass bricks, and a steel ball knocks them to pieces.
Wood, brass and steel are CC0 scans laid on by view3d/prism_photo.gd by the materials' names, with a baked wear mask
(photoreal.py); the glass and the ball are worked out in shaders/.   Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/prism_bench.py -- godot/games/prism/art [name ...]

Units: 1 = one brick's length, about 50 mm. Blender X right, Y away from the player, Z up (Godot: X, -Z, Y). The stone's top is 0.
frame.glb    the tray round a field of 13 x 17, middle at the origin; children "gate_0", "gate_1", "exit" (doors that sink)
brick.glb    glass          brick_steel.glb, brick_gold.glb  solid metal         chip_0..3.glb  what a broken brick leaves
ball.glb     steel          paddle.glb   "mid" (stretches along X), "end_l", "end_r", "grip"
top_0..2.glb spinning tops, turning about Z       capsule_<w l c s m p b>.glb  enamelled barrels, axis along X, a letter four times round
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
from blastyard_models import mat, box, join
import photoreal as P

TAU = 2 * math.pi
ART = "."
HIGH = 0.62                        # a brick's height
W, H, T = 13.0, 17.0, 0.8
RAIL = 0.62


def M(name):
    return mat(name, (0.5, 0.5, 0.5))


def bake(objs, name, size=256, **k):
    P.bake(objs, os.path.join(ART, "textures", "mask_%s.jpg" % name), size, **{**dict(wide=0.2, edge=0.012, tight=0.03, samples=32), **k})


def brick(name="brick"):
    o = box((0.955, 0.455, HIGH), (0, 0, HIGH / 2), M("brick_glass"), bevel=0.032, segs=4, smooth=60)
    P.export_glb(o, name)


def metal_brick(name, material):
    m = M(material)
    o = box((0.95, 0.45, HIGH), (0, 0, HIGH / 2), m, bevel=0.022, segs=3)
    parts = [o]
    for x in (-0.36, 0.36):                                 # two blind screws hold it to the stone
        for q in P.screw((x, 0, HIGH - 0.004), 0.055, m, m, turn=0.7 + x, up=(0, 0, 1)):
            parts.append(q)
    o = join(parts, name)
    bake([o], name, 256)
    P.export_glb(o, name)


def chips():
    """Pieces of cast glass: what is left between the block's own polished faces (flat) and the hollows of the break (balls pressed
    into it, with the ripples a break leaves). Each is seen from its middle, so its skin is a distance in every direction."""
    #        polished faces: normal, distance        hollows: how many, radius, how deep      stretched
    kinds = [([((0, 0, 1), 0.30), ((1, 0, 0), 0.42), ((0, -1, 0), 0.36)], 6, (0.8, 1.6), (0.24, 0.40), (1, 1, 1), 4),
             ([((0, 0, 1), 0.34), ((-1, 0, 0), 0.40)], 7, (0.7, 1.8), (0.22, 0.42), (1.15, 0.9, 0.9), 4),
             ([((0, 0, 1), 0.10), ((0, 0, -1), 0.10)], 6, (0.9, 2.4), (0.26, 0.52), (1.2, 0.9, 1), 4),
             ([((0, 0.2, 1), 0.12)], 6, (0.8, 2.0), (0.12, 0.22), (2.3, 0.8, 0.7), 4)]
    for k, (flats, n, rad, deep, st, sub) in enumerate(kinds):
        rnd = random.Random(70 + k)
        hollows = []
        for i in range(n):
            d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
            r = rnd.uniform(*rad)
            hollows.append((d * (r + rnd.uniform(*deep)), r, rnd.uniform(16, 26)))
        for i in range(6):                                  # plain breaks all round, where nothing else has cut it
            h = 1 - (i + 0.5) / 3
            a = i * 2.4 + k
            flats = flats + [((math.sqrt(1 - h * h) * math.cos(a), math.sqrt(1 - h * h) * math.sin(a), h), rnd.uniform(0.50, 0.66))]
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub, radius=1)
        o = K.active()
        me = o.data

        def skin(d):
            best, nrm = 1.2, d
            for q, h in flats:
                q = Vector(q).normalized()
                c = q.dot(d)
                if c > 1e-3 and h / c < best:
                    best, nrm = h / c, q
            for c, r, w in hollows:
                b = c.dot(d)
                disc = b * b - c.length_squared + r * r
                if b > 0 and disc > 0 and b - math.sqrt(disc) < best:
                    best = b - math.sqrt(disc)
                    p = d * best
                    side = p - c.normalized() * p.dot(c.normalized())
                    ripple = 0.10 * math.sin(side.length * w * 2.2) * min(1.0, side.length * 4)
                    nrm = ((c - p).normalized() + side.normalized() * ripple).normalized()
            return best, nrm
        dirs = [v.co.normalized() for v in me.vertices]
        for v, d in zip(me.vertices, dirs):
            p = d * skin(d)[0]
            v.co = Vector((p.x * st[0], p.y * st[1], p.z * st[2]))
        nr = []
        for p in me.polygons:                                # one surface a face: the edges between them stay sharp
            mid = sum((dirs[v] for v in p.vertices), Vector()).normalized()
            near = [skin((dirs[me.loops[l].vertex_index] * 0.97 + mid * 0.03).normalized())[1] for l in p.loop_indices]
            m = skin(mid)[1]
            nr += [tuple(Vector((q.x / st[0], q.y / st[1], q.z / st[2])).normalized()) for q in (x if x.dot(m) > 0.9 else m for x in near)]
        for p in me.polygons:
            p.use_smooth = True
        me.materials.clear()
        me.materials.append(M("chip_glass"))
        me.normals_split_custom_set(nr)
        P.export_glb(o, "chip_%d" % k)


def ball():
    o = K.sphere(0.15, (0, 0, 0), M("ball_glass"), segs=40, rings=24)
    P.export_glb(o, "ball")


# ------------------------------------------------------------------ the tray

def run(a, b, prof, material, name="run", smooth=30):
    """A moulding: the outline (across, up) carried from a to b along X or Y; "across" is to the left of the way."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    left = Vector((-d.y, d.x, 0))
    n = len(prof)
    vs = [p + left * u + Vector((0, 0, v)) for p in (a, b) for u, v in prof]
    fs = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)] + [tuple(range(n))[::-1], tuple(range(n, 2 * n))]
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in vs], [], fs)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.calc_volume(signed=True) < 0:               # a hollow outline may be turned inside out
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    o = K.finish(o, material, smooth=smooth)
    along = 1 if abs(d.y) > 0.5 else 0
    P.decal(o, lambda p, q: (p[along] * 0.16 + a.x * 0.03, ((p[1 - along] if abs(q.z) > 0.5 else p.z) * 0.16 + a.y * 0.07)))
    return o


def moulding(w, top, low=-0.6):
    """Outline of a rail, from the field's side (0) outwards (w): a small round inside, a wide ogee outside."""
    p = [(0.0, low), (0.0, top - 0.03), (0.012, top - 0.009), (0.034, top)]
    p += [(0.20, top), (0.205, top - 0.018), (0.225, top - 0.018), (0.23, top)]        # a groove for the brass line
    p += [(w - 0.2, top)] + [(w - 0.2 + 0.13 * math.sin(a), top - 0.13 + 0.13 * math.cos(a)) for a in (0.4, 0.8, 1.2, TAU / 4)]
    p += [(w - 0.05, top - 0.17), (w - 0.012, top - 0.2), (w, top - 0.24), (w, low)]
    return p


def frame():
    wood, brass, dark = M("walnut"), M("brass_fit"), M("baize")
    parts = []
    hw, hh = W / 2, H / 2
    prof = moulding(T, RAIL)
    gate_y, gates = hh, (4.0 - hw, 9.0 - hw)
    exit_y = hh - 16.0                                    # the way out, in the right rail, 2 long
    # rails, mitred by laying the corner blocks over their ends
    def rail(a, b):
        parts.append(run(a, b, prof, wood))
        d = (Vector(b) - Vector(a)).normalized()
        left = Vector((-d.y, d.x, 0))
        parts.append(run(Vector(a) + left * 0.2175, Vector(b) + left * 0.2175, [(-0.011, RAIL - 0.02), (-0.011, RAIL + 0.002), (0.011, RAIL + 0.002), (0.011, RAIL - 0.02)], brass))
    front = -hh - 1.15
    rail((-hw, hh, 0), (-hw, front, 0)) if False else rail((-hw, front, 0), (-hw, hh, 0))
    rail((hw, hh, 0), (hw, exit_y + 1.0, 0))
    rail((hw, exit_y - 1.0, 0), (hw, front, 0))
    xs = [-hw, gates[0] - 1, gates[0] + 1, gates[1] - 1, gates[1] + 1, hw]
    for a, b in ((0, 1), (2, 3), (4, 5)):
        rail((xs[a], hh, 0), (xs[b], hh, 0))
    # the openings: a brass arch let into the rail, a dark way behind it, and the wood going on over it
    lintel = [(0.0, 0.48), (0.0, RAIL - 0.03), (0.012, RAIL - 0.009), (0.034, RAIL)] + prof[4:-2] + [(T, RAIL - 0.24), (T, 0.48)]
    back = [(0.55, -0.6), (0.55, 0.5), (T, 0.5), (T, -0.6)]
    doors = []

    def opening(a, b, name):
        a, b = Vector(a), Vector(b)
        d = (b - a).normalized()
        left = Vector((-d.y, d.x, 0))
        parts.append(run(a, b, lintel, wood))
        parts.append(run(a, b, back, dark))
        parts.append(run(a + left * 0.2175, b + left * 0.2175, [(-0.011, RAIL - 0.02), (-0.011, RAIL + 0.002), (0.011, RAIL + 0.002), (0.011, RAIL - 0.02)], brass))
        parts.append(run(a, b, [(-0.012, -0.1), (-0.012, 0.004), (0.56, 0.004), (0.56, -0.1)], brass))
        for q, s in ((a, 1), (b, -1)):                      # jambs
            parts.append(run(q, q + d * 0.07 * s, [(-0.03, 0.0), (-0.03, 0.55), (0.10, 0.55), (0.10, 0.0)] if s > 0 else [(0.03, 0.0), (0.03, 0.55), (-0.10, 0.55), (-0.10, 0.0)], brass))
        parts.append(run(a, b, [(-0.03, 0.46), (-0.03, 0.55), (0.10, 0.55), (0.10, 0.46)], brass))
        for f in (0.12, 0.5, 0.88):                         # rivets over the way
            c = a.lerp(b, f) - left * 0.028 + Vector((0, 0, 0.505))
            parts.append(P.turned(c, -left, [(0, 0.028), (0.008, 0.028), (0.018, 0.018), (0.022, 0.0)], brass, segs=14))
        door = [run(a + d * 0.075, b - d * 0.075, [(0.02, 0.006), (0.02, 0.458), (0.05, 0.458), (0.05, 0.006)], brass)]
        n = 9
        for i in range(n):                                  # reeded, to take hold of
            c = a + d * (0.18 + (2.0 - 0.36) * i / (n - 1)) + left * 0.018
            door.append(K.rod(c + Vector((0, 0, 0.06)), c + Vector((0, 0, 0.40)), 0.022, brass, verts=8))
        doors.append(join(door, name))
    opening((gates[0] - 1, hh, 0), (gates[0] + 1, hh, 0), "gate_0")
    opening((gates[1] - 1, hh, 0), (gates[1] + 1, hh, 0), "gate_1")
    opening((hw, exit_y + 1.0, 0), (hw, exit_y - 1.0, 0), "exit")
    # brass lines the inside, where the ball knocks
    lining = [(-0.004, 0.0), (-0.004, 0.36), (0.006, 0.372), (0.006, 0.0)]
    strip = M("brass_strip")
    parts.append(run((-hw, front + 0.9, 0), (-hw, hh, 0), lining, strip))
    parts.append(run((hw, hh, 0), (hw, exit_y + 1.0, 0), lining, strip))
    for a, b in ((0, 1), (2, 3), (4, 5)):
        parts.append(run((xs[a], hh, 0), (xs[b], hh, 0), lining, strip))
    # corners: a square of wood, and a brass plate let into it with three screws
    for sx in (-1, 1):
        for y in (hh + T / 2, front - 0.3):
            tall = RAIL if y > 0 else 0.30
            c = (sx * (hw + T / 2), y, (tall - 0.6) / 2)
            b = box((T + 0.004, T + 0.004 if y > 0 else 0.604, tall + 0.6), c, wood, bevel=0.05, segs=4)
            parts.append(P.decal(b, lambda p, q: (p.y * 0.16 + sx * 0.3, (p.x if abs(q.z) > 0.5 else p.z) * 0.16)))
            if y > 0:
                parts.append(box((0.58, 0.58, 0.02), (c[0], y, tall + 0.004), brass, bevel=0.008))
                for px, py, t in ((-0.19, -0.19, 0.3), (0.19, -0.19, 1.4), (0.0, 0.19, 2.2)):
                    parts += P.screw((c[0] + px * sx, y + py, tall + 0.012), 0.05, brass, brass, turn=t)
        # the side rails step down where the gutter starts
        parts.append(box((T, 0.02, 0.2), (sx * (hw + T / 2), front - 0.005, 0.4), wood, bevel=0.0))
    # the gutter in front: baize below the stone's edge, a brass sill, a low rail
    parts.append(box((W, 1.0, 0.1), (0, -hh - 0.62, -0.30), dark, bevel=0.0))
    parts.append(run((hw, -hh - 0.13, 0), (-hw, -hh - 0.13, 0), [(-0.03, -0.35), (-0.03, -0.012), (-0.018, 0.0), (0.05, 0.0), (0.07, -0.02), (0.07, -0.35)], brass))
    parts.append(run((hw, front, 0), (-hw, front, 0), moulding(0.6, 0.30), wood))
    parts.append(run((hw, front - 0.2175, 0), (-hw, front - 0.2175, 0), [(-0.011, 0.28), (-0.011, 0.302), (0.011, 0.302), (0.011, 0.28)], brass))
    body = join(parts, "tray")
    bake([body] + doors, "frame", 2048, wide=0.45, edge=0.02, tight=0.05, margin=0.003, bleed=3)
    P.export_glb(body, "frame", [(d, body) for d in doors])


# ------------------------------------------------------------------ what moves

def paddle():
    """A straight-edge on wheels: a brass rail with a rubber lip in front, a walnut grip on its back, turned ends."""
    brass, steel, rubber, wood = M("brass_fit"), M("steel_part"), M("rubber"), M("walnut_fine")
    mid = [box((1.0, 0.24, 0.17), (0, -0.05, 0.155), brass, bevel=0.016, segs=2),
           run((-0.5, 0.05, 0), (0.5, 0.05, 0), [(0.02, 0.05), (0.075, 0.06), (0.105, 0.10), (0.115, 0.15), (0.105, 0.20), (0.075, 0.24), (0.02, 0.25)], rubber, smooth=60),
           K.rod((-0.5, -0.20, 0.155), (0.5, -0.20, 0.155), 0.042, steel, verts=16),
           box((1.0, 0.20, 0.012), (0, -0.05, 0.244), steel, bevel=0.0)]
    mid = join(mid, "mid")
    ends = []
    for s, name in ((-1, "end_l"), (1, "end_r")):
        ax = (s, 0, 0)
        p = [box((0.30, 0.24, 0.17), (s * 0.12, -0.05, 0.155), brass, bevel=0.016, segs=2),
             P.turned((s * 0.02, 0.04, 0.155), ax, [(0, 0.135), (0.02, 0.145), (0.10, 0.145), (0.12, 0.135), (0.12, 0.10), (0.15, 0.10), (0.15, 0.142)] +
                      [(0.15 + 0.012 * i, 0.142 if i % 2 else 0.150) for i in range(1, 19)] + [(0.37, 0.142), (0.40, 0.125), (0.42, 0.10), (0.42, 0.055), (0.455, 0.05), (0.47, 0.03), (0.475, 0.0)], brass, segs=36),
             P.turned((s * 0.05, -0.20, 0.155), ax, [(0, 0.06), (0.10, 0.06), (0.12, 0.05), (0.12, 0.0)], steel, segs=20),
             # the barrel the light comes out of
             P.turned((s * 0.28, 0.04, 0.27), (0, 1, 0), [(-0.10, 0.0), (-0.10, 0.045), (0.12, 0.045), (0.14, 0.038), (0.14, 0.026), (0.12, 0.022), (0.12, 0.0)], steel, segs=20)]
        p += P.screw((s * 0.03, -0.07, 0.238), 0.032, steel, brass, turn=0.5 + s)
        ends.append(join(p, name))
    grip = [run((-0.30, -0.04, 0), (0.30, -0.04, 0), [(-0.09, 0.24), (-0.10, 0.30), (-0.075, 0.36), (-0.02, 0.385), (0.03, 0.38), (0.07, 0.35), (0.085, 0.29), (0.08, 0.24)], wood, smooth=70)]
    for s in (-1, 1):
        grip.append(P.turned((s * 0.30, -0.045, 0.31), (s, 0, 0), [(-0.005, 0.092), (0.02, 0.092), (0.03, 0.08), (0.034, 0.0)], brass, segs=28))
    grip = join(grip, "grip")
    bake([mid] + ends + [grip], "paddle", 512, margin=0.012, bleed=3)
    root = bpy.data.objects.new("paddle", None)
    bpy.context.scene.collection.objects.link(root)
    P.export_glb(root, "paddle", [(mid, root)] + [(e, root) for e in ends] + [(grip, root)])


def tops():
    """Spinning tops: turned maple with painted rings, brass, and a tin one. The point on the stone, turning about Z."""
    up = (0, 0, 1)
    a = lambda: [P.turned((0, 0, 0), up, [(0, 0.0), (0.004, 0.012), (0.05, 0.02)], M("steel_part"), segs=12),
         P.turned((0, 0, 0), up, [(0.045, 0.02), (0.06, 0.05), (0.14, 0.16), (0.21, 0.27)], M("maple_turned"), segs=40),
         P.turned((0, 0, 0), up, [(0.21, 0.27), (0.24, 0.30), (0.27, 0.31), (0.30, 0.30)], M("paint_red"), segs=40),
         P.turned((0, 0, 0), up, [(0.30, 0.30), (0.33, 0.27), (0.345, 0.22)], M("maple_turned"), segs=40),
         P.turned((0, 0, 0), up, [(0.345, 0.22), (0.355, 0.17)], M("paint_blue"), segs=40),
         P.turned((0, 0, 0), up, [(0.355, 0.17), (0.365, 0.08), (0.40, 0.045), (0.48, 0.032), (0.56, 0.036), (0.585, 0.048), (0.61, 0.04), (0.62, 0.0)], M("maple_turned"), segs=28)]
    b = lambda: [P.turned((0, 0, 0), up, [(0, 0.0), (0.004, 0.012), (0.05, 0.022), (0.09, 0.05), (0.15, 0.09), (0.18, 0.20), (0.20, 0.31), (0.215, 0.325), (0.275, 0.325), (0.29, 0.31), (0.295, 0.24), (0.285, 0.23), (0.285, 0.10),
                                  (0.31, 0.055), (0.36, 0.035), (0.50, 0.032)] + [(0.50 + 0.011 * i, 0.046 if i % 2 else 0.040) for i in range(10)] + [(0.615, 0.03), (0.62, 0.0)], M("brass_fit"), segs=48)]
    c = lambda: [P.turned((0, 0, 0), up, [(0, 0.0), (0.004, 0.012), (0.06, 0.02), (0.07, 0.06), (0.12, 0.17), (0.19, 0.29), (0.225, 0.325)], M("paint_green"), segs=44),
         P.turned((0, 0, 0), up, [(0.225, 0.325), (0.235, 0.335), (0.245, 0.325)], M("steel_part"), segs=44),
         P.turned((0, 0, 0), up, [(0.245, 0.325), (0.29, 0.28), (0.325, 0.20)], M("paint_yellow"), segs=44),
         P.turned((0, 0, 0), up, [(0.325, 0.20), (0.35, 0.12), (0.37, 0.05), (0.38, 0.026), (0.58, 0.026)], M("paint_red"), segs=44),
         K.sphere(0.055, (0, 0, 0.60), M("paint_red"), segs=20, rings=12)]
    for i, p in enumerate((a, b, c)):
        o = join(p(), "top_%d" % i)
        # a nick of paint gone, so that the turning shows
        bake([o], "top_%d" % i, 256)
        P.export_glb(o, "top_%d" % i)


def capsules():
    """An enamelled barrel between two brass caps, its letter let into the enamel."""
    R, L = 0.25, 0.42
    for ch, name in (("W", "w"), ("L", "l"), ("C", "c"), ("S", "s"), ("M", "m"), ("+", "p"), ("B", "b")):
        o = [P.turned((-L - 0.03, 0, 0), (1, 0, 0), [(0.02, R - 0.012), (0.03, R), (2 * L + 0.03, R), (2 * L + 0.04, R - 0.012)], M("enamel_band"), segs=48)]
        for s in (-1, 1):
            o.append(P.turned((s * (L - 0.09), 0, 0), (s, 0, 0), [(0, R - 0.02), (0, R + 0.018), (0.02, R + 0.026), (0.06, R + 0.026), (0.075, R + 0.012), (0.10, R + 0.012), (0.13, R - 0.01), (0.145, R - 0.05), (0.145, 0.11),
                                                                  (0.13, 0.10), (0.13, 0.045), (0.16, 0.035), (0.16, 0.0)], M("brass_fit"), segs=48))
        cu = bpy.data.curves.new("t", "FONT")
        cu.body, cu.size, cu.align_x, cu.align_y, cu.resolution_u = ch, 0.44 if ch != "+" else 0.6, "CENTER", "CENTER", 4
        cu.offset = 0.012
        t = bpy.data.objects.new("t", cu)
        bpy.context.scene.collection.objects.link(t)
        K.select(t)
        bpy.ops.object.convert(target="MESH")
        t = K.active()
        c = [min(v.co.y for v in t.data.vertices), max(v.co.y for v in t.data.vertices)]
        x = [min(v.co.x for v in t.data.vertices), max(v.co.x for v in t.data.vertices)]
        bm = bmesh.new()
        bm.from_mesh(t.data)
        for i in range(1, 16):                             # fine enough across to lie on the round
            y = c[0] + (c[1] - c[0]) * i / 16
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(0, y, 0), plane_no=(0, 1, 0))
        mid = (c[0] + c[1]) / 2
        wide = (x[0] + x[1]) / 2
        for k in range(4):
            b2 = bm.copy()
            for v in b2.verts:
                a = (v.co.y - mid) / R + k * TAU / 4
                v.co = Vector((v.co.x - wide, (R + 0.003) * math.sin(a), (R + 0.003) * math.cos(a)))
            me = bpy.data.meshes.new("letter")
            b2.to_mesh(me)
            b2.free()
            q = bpy.data.objects.new("letter", me)
            bpy.context.scene.collection.objects.link(q)
            for p in me.polygons:                            # letters face outwards
                if p.normal.dot(Vector((0, p.center.y, p.center.z))) < 0:
                    p.flip()
            o.append(K.finish(q, M("enamel_white"), smooth=60))
        bm.free()
        bpy.data.objects.remove(t)
        o = join(o, "capsule_" + name)
        bake([o], "capsule_" + name, 256)
        P.export_glb(o, "capsule_" + name)


JOBS = {"brick": brick, "brick_steel": lambda: metal_brick("brick_steel", "steel_part"), "brick_gold": lambda: metal_brick("brick_gold", "brass_fit"),
        "chips": chips, "ball": ball, "frame": frame, "paddle": paddle, "tops": tops, "capsules": capsules}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    ART = os.path.abspath(argv[0])
    K.OUT = os.path.join(ART, "models")
    os.makedirs(os.path.join(ART, "textures"), exist_ok=True)
    K.reset()
    for k, f in JOBS.items():
        if len(argv) == 1 or k in argv[1:]:
            f()
