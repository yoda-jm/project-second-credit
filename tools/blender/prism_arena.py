"""Prism Breaker (game 13) models: an arena of dark metal, black glass and light, hung high over a city. Our own designs.
The materials are only names: view3d/prism_look.gd gives "hull_dark", "hull_light" and "hull_warm" their metal and "glow_a",
"glow_b", "glow_w" their light (the wall's two colours, and white).      Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/prism_arena.py -- godot/games/prism/art [name ...]

Units: 1 = one brick's length. Blender X right, Y away from the player, Z up (Godot: X, -Z, Y). The floor's top is 0.
frame.glb    round a field of 13 x 17, middle at the origin; children "gate_0", "gate_1", "exit" (doors that sink)
paddle.glb   "mid" (one long, stretches along X), "end_l", "end_r"         drone_0..2.glb  "spin" turns about Z
capsule.glb  a cell of light between two caps, axis along X               metal.glb       the bricks that are armour
brick.glb    crystal         chip_0..3.glb  what a broken brick leaves (their shapes also go to view3d/chip_shapes.gd)
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
from blastyard_models import mat, box, join
import photoreal as P

TAU = 2 * math.pi
W, H = 13.0, 17.0
HIGH = 0.62                        # a brick's height
ART = "."


def M(name):
    return mat(name, (0.5, 0.5, 0.5))


def save(objs, name):
    """The first is the root; the others hang from it."""
    P.export_glb(objs[0], name, [(o, objs[0]) for o in objs[1:]])


def finish(o, bevel=0.0, segs=2, angle=35):
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bevel, segs, "ANGLE", math.radians(angle)
        b.harden_normals = False
    bpy.context.view_layer.objects.active = o
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)
    for p in o.data.polygons:
        p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(40))
    return o


def solid(outline, a, b, axis, material, bevel=0.012, segs=2):
    """An outline (u, v) drawn out from a to b. axis x: (u, v) = (y, z); y: (x, z); z: (x, y)."""
    def at(u, v, t):
        return {"x": (t, u, v), "y": (u, t, v), "z": (u, v, t)}[axis]
    n = len(outline)
    vs = [at(u, v, a) for u, v in outline] + [at(u, v, b) for u, v in outline]
    fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    me = bpy.data.meshes.new("s")
    me.from_pydata(vs, [], fs)
    o = bpy.data.objects.new("s", me)
    bpy.context.collection.objects.link(o)
    me.materials.append(M(material))
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.select_set(False)
    return finish(o, bevel, segs)


def turned(profile, material, steps=40, at=(0, 0, 0), about="z"):
    """(radius, height) spun round an axis."""
    vs, fs = [], []
    n = len(profile)
    for i in range(steps):
        a = TAU * i / steps
        for r, h in profile:
            p = (r * math.cos(a), r * math.sin(a), h)
            vs.append(p if about == "z" else (p[2], p[0], p[1]))
    for i in range(steps):
        for k in range(n - 1):
            a, b = i * n + k, ((i + 1) % steps) * n + k
            fs.append((a, b, b + 1, a + 1))
    me = bpy.data.meshes.new("t")
    me.from_pydata(vs, [], fs)
    o = bpy.data.objects.new("t", me)
    bpy.context.collection.objects.link(o)
    me.materials.append(M(material))
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=0.0004)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    o.select_set(False)
    o.location = at
    bpy.context.view_layer.update()
    o.data.transform(o.matrix_world)
    o.matrix_world = Matrix()
    return finish(o)


def ring(r, t, material, h=0.0, steps=48):
    return turned([(r + t * math.cos(TAU * k / 10), h + t * math.sin(TAU * k / 10)) for k in range(11)], material, steps)


def bar(size, loc, material, bevel=0.012):
    return box(size, loc, M(material), bevel=bevel, segs=2, smooth=40)


def moved(o, m):
    o.data.transform(m)
    return o


# ---------------------------------------------------------------------------------------------------------------- frame

def rail(a, b, side, skip=()):
    """A rail along Y at x = side * 6.5, in lengths with a seam between; the light runs in a groove along its inner edge."""
    out = []
    s = side
    base = [(s * 6.52, -1.0), (s * 6.52, 0.30), (s * 6.60, 0.30), (s * 6.60, 0.40), (s * 6.52, 0.40), (s * 6.52, 0.50), (s * 6.62, 0.60), (s * 7.02, 0.60),
            (s * 7.34, 0.34), (s * 7.34, -0.30), (s * 7.10, -0.62), (s * 7.10, -1.0)]
    y = a
    k = 0
    while y < b - 0.01:
        n = min(b, y + 2.0)
        if not any(lo < (y + n) / 2 < hi for lo, hi in skip):
            out.append(solid(base, y + 0.012, n - 0.012, "y", "hull_dark"))
            mid = (y + n) / 2
            out.append(bar((0.26, 1.30, 0.05), (s * 6.83, mid, 0.605), "hull_light", 0.016))
            out.append(bar((0.05, 0.62, 0.02), (s * 6.83, mid, 0.632), "glow_b" if k % 2 else "glow_a", 0.006))
            for q in (-0.8, 0.8):
                out.append(turned([(0, 0.625), (0.045, 0.625), (0.055, 0.615), (0.055, 0.59)], "hull_light", 12, (s * 6.83, mid + q, 0)))
            for q in (-0.55, 0.0, 0.55):                                    # cooling fins outside
                out.append(bar((0.10, 0.34, 0.42), (s * 7.36, mid + q, 0.0), "hull_light", 0.02))
        y = n
        k += 1
    for lo, hi in [(a, b)] if not skip else [(a, skip[0][0]), (skip[0][1], b)]:
        if hi - lo > 0.05:
            out.append(bar((0.035, hi - lo, 0.07), (s * 6.575, (lo + hi) / 2, 0.35), "glow_a", 0.0))
            out.append(bar((0.03, hi - lo, 0.03), (s * 7.345, (lo + hi) / 2, 0.30), "glow_b", 0.0))
    return out


def frame():
    parts = []
    top, low = 8.5, -8.5
    # the break door: field y 15..17, on the right
    dl, dh = 8.5 - 17.0, 8.5 - 15.0
    parts += rail(low, top, -1)
    parts += rail(dh, top, 1)
    # the far rail, open at the two gates (2 wide, at field x 4 and 9)
    gx = [4.0 - 6.5, 9.0 - 6.5]
    base = [(8.52, -1.0), (8.52, 0.30), (8.60, 0.30), (8.60, 0.40), (8.52, 0.40), (8.52, 0.50), (8.62, 0.60), (9.02, 0.60), (9.34, 0.34), (9.34, -0.30), (9.10, -0.62), (9.10, -1.0)]
    for a, b in ((-6.5, gx[0] - 1), (gx[0] + 1, gx[1] - 1), (gx[1] + 1, 6.5)):
        parts.append(solid(base, a + 0.012, b - 0.012, "x", "hull_dark"))
        parts.append(bar((b - a - 0.7, 0.26, 0.05), ((a + b) / 2, 8.83, 0.605), "hull_light", 0.016))
        parts.append(bar((b - a - 1.5, 0.05, 0.02), ((a + b) / 2, 8.83, 0.632), "glow_a", 0.006))
        parts.append(bar((b - a, 0.035, 0.07), ((a + b) / 2, 8.575, 0.35), "glow_a", 0.0))
        parts.append(bar((b - a, 0.03, 0.03), ((a + b) / 2, 9.345, 0.30), "glow_b", 0.0))
    for x in gx:                                                              # the gates' posts and lintel
        for q in (-1, 1):
            parts.append(bar((0.10, 0.80, 0.72), (x + q * 1.0, 8.92, 0.30), "hull_light", 0.02))
            parts.append(bar((0.03, 0.5, 0.02), (x + q * 1.0, 8.92, 0.665), "glow_w", 0.0))
        parts.append(bar((2.0, 0.22, 0.10), (x, 9.22, 0.60), "hull_dark", 0.02))
        parts.append(bar((2.0, 0.9, 0.05), (x, 8.95, -0.03), "hull_dark", 0.0))
    # corners: eight-sided towers with a ring of light
    for sx, y in ((-1, 8.92), (1, 8.92), (-1, -8.75)) + ((1, -8.75),):
        c = (sx * 6.92, y, 0)
        r = 0.62
        parts.append(turned([(0, 0.72), (r * .62, 0.72), (r * .72, 0.66), (r * .72, 0.60), (r, 0.52), (r, -0.5), (r * .7, -1.0), (0, -1.0)], "hull_dark", 8, c))
        parts.append(turned([(r * .50, 0.722), (r * .50, 0.75), (r * .42, 0.75), (r * .42, 0.722)], "glow_w", 32, c))
        parts.append(turned([(0, 0.76), (r * .2, 0.76), (r * .26, 0.73), (r * .26, 0.70)], "hull_light", 24, c))
        parts.append(turned([(r * 1.02, 0.30), (r * 1.02, 0.36), (r * .9, 0.36)], "glow_b", 8, c))
    # the apron under the paddle: the ball falls past it into the dark
    parts.append(solid([(-8.62, -1.0), (-8.62, -0.12), (-8.70, -0.04), (-8.92, -0.04), (-9.10, -0.30), (-9.10, -1.0)], -6.4, 6.4, "x", "hull_dark"))
    parts.append(bar((12.6, 0.05, 0.03), (0, -8.80, -0.035), "glow_r", 0.0))
    for i in range(12):
        parts.append(bar((0.5, 0.08, 0.2), (-5.5 + i, -9.12, -0.5), "hull_light", 0.015))
    # the door's sill and post
    parts.append(bar((0.82, 0.10, 0.72), (6.93, dh, 0.30), "hull_light", 0.02))
    parts.append(bar((0.9, 2.0, 0.05), (6.95, (dl + dh) / 2, -0.03), "hull_dark", 0.0))
    body = join(parts, "frame")
    kids = [body]
    for i, x in enumerate(gx):
        g = join([bar((1.88, 0.20, 0.50), (x, 8.64, 0.25), "hull_light", 0.02)] + [bar((0.03, 0.02, 0.34), (x + q, 8.535, 0.25), "glow_w", 0.0) for q in (-.6, -.3, 0, .3, .6)], "gate_%d" % i)
        kids.append(g)
    e = join([bar((0.20, 1.9, 0.50), (6.64, (dl + dh) / 2, 0.25), "hull_light", 0.02)] + [bar((0.02, 0.03, 0.34), (6.535, (dl + dh) / 2 + q, 0.25), "glow_w", 0.0) for q in (-.6, -.3, 0, .3, .6)], "exit")
    kids.append(e)
    save(kids, "frame")


# --------------------------------------------------------------------------------------------------------------- paddle

def paddle():
    """It floats: a bar of light held by two pods. y+ is the side the ball meets."""
    prof = [(-0.15, 0.13), (-0.15, 0.26), (-0.06, 0.36), (0.06, 0.36), (0.12, 0.30), (0.12, 0.12), (0.02, 0.06), (-0.08, 0.06)]
    mid = join([solid(prof, -0.5, 0.5, "x", "hull_light", 0.014), bar((1.0, 0.05, 0.10), (0, 0.13, 0.21), "glow_a", 0.0), bar((1.0, 0.05, 0.02), (0, -0.01, 0.362), "glow_w", 0.0)], "mid")
    out = [mid]
    for name, s in (("end_l", -1), ("end_r", 1)):
        pod = [(0.02 * s, -0.17), (0.02 * s, 0.17), (0.30 * s, 0.17), (0.46 * s, 0.06), (0.46 * s, -0.10), (0.30 * s, -0.22), (0.12 * s, -0.22)]
        a = [solid(pod, 0.05, 0.40, "z", "hull_dark", 0.03, 3)]
        a.append(turned([(0, 0.43), (0.06, 0.43), (0.075, 0.415), (0.075, 0.38)], "hull_light", 24, (0.22 * s, 0, 0)))
        a.append(turned([(0.095, 0.40), (0.095, 0.418), (0.125, 0.418), (0.125, 0.40)], "glow_a", 32, (0.22 * s, 0, 0)))
        a.append(bar((0.06, 0.36, 0.06), (0.05 * s, 0, 0.385), "hull_light", 0.012))
        a.append(bar((0.12, 0.04, 0.12), (0.16 * s, 0.165, 0.21), "glow_w", 0.0))
        jet = turned([(0.05, 0.0), (0.075, 0.0), (0.095, -0.10), (0.075, -0.10), (0.06, -0.02)], "hull_light", 24)
        a.append(moved(jet, Matrix.Translation((0.20 * s, -0.21, 0.21)) @ Matrix.Rotation(-math.pi / 2, 4, "X")))
        core = turned([(0, -0.03), (0.062, -0.03)], "glow_a", 24)
        a.append(moved(core, Matrix.Translation((0.20 * s, -0.21, 0.21)) @ Matrix.Rotation(-math.pi / 2, 4, "X")))
        out.append(join(a, name))
    root = bpy.data.objects.new("paddle", None)
    bpy.context.collection.objects.link(root)
    save([root] + out, "paddle")


# --------------------------------------------------------------------------------------------------------------- drones

def drone(k):
    still, spin = [], []
    if k == 0:                                   # an eye in a ring
        still.append(turned([(0, 0.50), (0.10, 0.49), (0.17, 0.42), (0.19, 0.33), (0.17, 0.24), (0.10, 0.17), (0, 0.16)], "hull_dark", 32))
        still.append(turned([(0, 0.512), (0.05, 0.51), (0.08, 0.498)], "glow_r", 24))
        still.append(ring(0.192, 0.012, "glow_r", 0.33))
        spin.append(ring(0.32, 0.035, "hull_dark", 0.33))
        spin.append(ring(0.32, 0.012, "glow_r", 0.366))
        for i in range(3):
            m = Matrix.Rotation(TAU * i / 3, 4, "Z")
            spin.append(moved(bar((0.16, 0.10, 0.09), (0.33, 0, 0.33), "hull_dark", 0.02), m))
            spin.append(moved(bar((0.05, 0.06, 0.02), (0.35, 0, 0.378), "glow_r", 0.0), m))
    elif k == 1:                                 # blades
        still.append(turned([(0, 0.44), (0.08, 0.43), (0.13, 0.37), (0.13, 0.25), (0.06, 0.16), (0, 0.15)], "hull_dark", 28))
        still.append(turned([(0.045, 0.446), (0.045, 0.456), (0.085, 0.445), (0.085, 0.43)], "glow_o", 24))
        for i in range(3):
            m = Matrix.Rotation(TAU * i / 3, 4, "Z")
            blade = [(0.10, -0.06), (0.24, -0.13), (0.40, -0.05), (0.33, 0.02), (0.20, 0.03), (0.12, 0.07)]
            spin.append(moved(solid(blade, 0.29, 0.34, "z", "hull_dark", 0.012), m))
            spin.append(moved(bar((0.26, 0.045, 0.02), (0.25, -0.05, 0.347), "glow_o", 0.0), m))
    else:                                        # a crystal in a cage
        still.append(turned([(0, 0.56), (0.13, 0.34), (0, 0.10)], "glow_v", 6))
        for q in (0.20, 0.47):
            still.append(ring(0.16, 0.018, "hull_light", q, 32))
        for i in range(4):
            m = Matrix.Rotation(TAU * i / 4, 4, "Z")
            spin.append(moved(solid([(0.17, 0.12), (0.30, 0.24), (0.30, 0.44), (0.17, 0.56), (0.20, 0.44), (0.24, 0.40), (0.24, 0.28), (0.20, 0.24)], -0.03, 0.03, "y", "hull_dark", 0.01), m))
            spin.append(moved(bar((0.012, 0.02, 0.16), (0.305, 0, 0.34), "glow_v", 0.0), m))
    save([join(still, "still"), join(spin, "spin")], "drone_%d" % k)


def capsule():
    parts = [turned([(0.13, -0.24), (0.17, -0.20), (0.18, 0.0), (0.17, 0.20), (0.13, 0.24)], "cell", 32, about="x")]
    for s in (-1, 1):
        parts.append(turned([(0, s * 0.40), (0.09, s * 0.39), (0.16, s * 0.34), (0.19, s * 0.27), (0.19, s * 0.21), (0.15, s * 0.20)], "hull_dark", 32, about="x"))
        parts.append(turned([(0.192, s * 0.255), (0.197, s * 0.250), (0.197, s * 0.235), (0.192, s * 0.23)], "glow_a", 32, about="x"))
    P.export_glb(join(parts, "capsule"), "capsule")


def metal():
    """Armour: a hull with a seam of light round it and a plate let into the top."""
    top = 0.62
    parts = [bar((0.955, 0.455, 0.30), (0, 0, 0.15), "hull", 0.03), bar((0.955, 0.455, 0.26), (0, 0, 0.49), "hull", 0.03), bar((0.90, 0.40, 0.10), (0, 0, 0.33), "glow_seam", 0.0)]
    parts.append(solid([(-.34, -.10), (-.40, 0), (-.34, .10), (.34, .10), (.40, 0), (.34, -.10)], top - 0.01, top + 0.018, "z", "hull_plate", 0.012))
    for x in (-0.42, 0.42):
        for y in (-0.17, 0.17):
            parts.append(turned([(0, top + .008), (.018, top + .008), (.024, top - .002)], "hull_plate", 10, (x, y, 0)))
    P.export_glb(join(parts, "metal"), "metal")


# -------------------------------------------------------------------------------------------------------------- crystal

def brick(name="brick"):
    o = box((0.955, 0.455, HIGH), (0, 0, HIGH / 2), M("brick_glass"), bevel=0.032, segs=4, smooth=60)
    P.export_glb(o, name)


def chips():
    """Pieces of cast glass, each the space inside a few planes (the block's own polished faces, and flat breaks) and outside a
    few balls (the hollows a break leaves). The same numbers go to view3d/chip_shapes.gd, so the shader follows light through
    the very shape we see. Everything is written the game's way: y up."""
    def unit(v):
        return tuple(Vector(v).normalized())
    #      planes: outward normal, distance              balls: middle, radius
    kinds = [([((0, 1, 0), .34), ((1, 0, 0), .40), ((-.8, .3, -.4), .52), ((.3, -.85, .4), .48), ((-.2, .1, 1), .50)],
              [((-.75, .95, .85), 1.0), ((.55, -.95, -.55), .92), ((-.75, -.75, .25), .82), ((.1, .15, -1.15), .84)]),
             ([((0, 0, 1), .30), ((0, 1, 0), .30), ((.75, -.5, .1), .50), ((-.3, .2, -.95), .42), ((0, -1, .1), .44)],
              [((1.0, .7, .3), .86), ((-1.0, .4, .45), .80), ((-.55, -.85, -.35), .80), ((.6, .1, -1.0), .86)]),
             ([((0, 1, 0), .10), ((.12, -1, .06), .12), ((.8, .1, .5), .56), ((-.95, .1, -.1), .52), ((.1, .05, -1), .42)],
              [((-.1, -1.75, .3), 1.68), ((.95, .2, .85), .92), ((-.65, .1, .9), .80), ((.75, .1, -.95), .88)]),
             ([((0, 1, .15), .13), ((.05, -.6, .8), .14), ((.96, .2, .15), .80), ((-.9, -.35, .2), .74)],
              [((.4, .25, -1.35), 1.26), ((-.35, -1.25, -.3), 1.20), ((.2, .5, 1.5), 1.42)])]
    out = ["class_name PrismShapes", "extends RefCounted", "## The pieces of a broken brick (tools/blender/prism_arena.py): planes (outward normal, distance) and the balls their hollows are cut with.", "",
           "const PLANES := ["]
    for flats, _ in kinds:
        out.append("\t[" + ", ".join("Vector4(%.4f, %.4f, %.4f, %.3f)" % (*unit(q), h) for q, h in flats) + "],")
    out += ["]", "const BALLS := ["]
    for _, balls in kinds:
        out.append("\t[" + ", ".join("Vector4(%.3f, %.3f, %.3f, %.3f)" % (*c, r) for c, r in balls) + "],")
    out += ["]", ""]
    open(os.path.join(os.path.dirname(ART), "view3d", "chip_shapes.gd"), "w").write("\n".join(out))
    for k, (flats, balls) in enumerate(kinds):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=6, radius=1)
        o = K.active()
        me = o.data
        F = [(Vector(q).normalized(), h) for q, h in flats]
        B = [(Vector(c), r) for c, r in balls]
        for v in me.vertices:
            d = Vector((v.co.x, v.co.z, -v.co.y)).normalized()              # Blender's way to the game's
            best = 1.2
            for q, h in F:
                c = q.dot(d)
                if c > 1e-3:
                    best = min(best, h / c)
            for c, r in B:
                b = c.dot(d)
                disc = b * b - c.length_squared + r * r
                if b > 0 and disc > 0:
                    best = min(best, b - math.sqrt(disc))
            p = d * best
            v.co = Vector((p.x, -p.z, p.y))
        o.modifiers.new("d", "DECIMATE").ratio = 0.035
        bpy.ops.object.modifier_apply(modifier="d")
        me = o.data
        me.materials.clear()
        me.materials.append(M("chip_glass"))
        for p in me.polygons:
            p.use_smooth = False
        P.export_glb(o, "chip_%d" % k)


def ball():
    P.export_glb(turned([(0.15 * math.sin(math.pi * i / 24), 0.15 * math.cos(math.pi * i / 24)) for i in range(25)], "plasma", 48), "ball")


ALL = {"brick": brick, "chips": chips, "frame": frame, "paddle": paddle, "drone_0": lambda: drone(0), "drone_1": lambda: drone(1), "drone_2": lambda: drone(2), "capsule": capsule, "metal": metal, "ball": ball}

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:]
    ART = os.path.abspath(argv[0])
    K.OUT = os.path.join(ART, "models")
    K.reset()
    for name in argv[1:] or ALL:
        ALL[name]()
