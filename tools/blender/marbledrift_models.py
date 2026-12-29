"""Marble Drift (game 27) models: the wooden toys and fittings of a marble run built by a cabinet maker. Our own designs:
the hopper (a turned, lacquered peg on a steel spring), the goal arch (bent laminated wood with a cloth banner and a brass
bell), the checkpoint's brass post with a filament bulb, the head and foot of the posts that carry the run, a wood shaving,
a glass shard and a hex nut. Each has a baked wear mask (photoreal.py); the wood, lacquer and brass are CC0 scans laid on by
view3d/drift_photo.gd according to the materials' names.
Deterministic; output CC BY-SA 4.0.
Run: blender -b --factory-startup -P tools/blender/marbledrift_models.py -- godot/games/marbledrift/art [name ...]

Units: 1 = one course cell (about 27 mm: the marble is a 16 mm one, radius 0.3). Built facing -Y with Z up (Godot +Z, +Y up).
hopper.glb     root "hopper" with "foot", "spring", "head", "feeler" and the animation "hop" (1.0 s)
goal_arch.glb  "goal_arch", 3.0 wide, 3.1 tall; children "banner" (pivot: its top edge, y 2.98) and "bell" (pivot: its hook)
beacon.glb     "beacon", 1.05 tall, material beacon_glow (the filament) and beacon_glass
post_head.glb  the corbel under the course, its top at the origin, 0.62 down; post_foot.glb: standing on the ground, 0.5 up
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
from blastyard_models import mat, tube, join, reset
from prism_models import animate, export_anim, empty
from hopline_models import ell
import photoreal as P

TAU = 2 * math.pi
FPS = 30
ART = "."


def M(name):
    return mat(name, (0.5, 0.5, 0.5))


def up(profile, material, segs=48, at=(0, 0, 0), smooth=35):
    return P.turned(at, (0, 0, 1), profile, material, segs=segs, smooth=smooth)


def mesh(name, verts, faces, mats, which=None, smooth=40, weld=False):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    K.finish(o, mats[0], smooth=smooth)
    for m in mats[1:]:
        o.data.materials.append(m)
    if which:
        for p, k in zip(o.data.polygons, which):
            p.material_index = k
    return o


def bake(objs, name, size=512, **kw):
    P.bake(objs, os.path.join(ART, "textures", "mask_%s.jpg" % name), size, **{**dict(wide=0.12, edge=0.01, tight=0.02, samples=32), **kw})


# ------------------------------------------------------------------ the hopper

FOOT_TOP, SPRING_TOP = 0.05, 0.27


def hop_pose(t):
    """(height of the foot, spring stretch, feeler swing) at t in 0..1: lands at 0, squashes, leaves at 0.24."""
    if t < 0.12:
        s = 1 - 0.45 * math.sin(math.pi / 2 * t / 0.12)
        return 0.0, s, 0.35 * t / 0.12
    if t < 0.24:
        u = (t - 0.12) / 0.12
        return 0.0, 0.55 + 0.7 * u * u, 0.35 - 0.7 * u
    u = (t - 0.24) / 0.76
    ring = math.exp(-3.0 * u) * math.cos(u * 16)
    return 0.32 * 4 * u * (1 - u), 1 + 0.25 * ring, -0.35 * ring


def hopper():
    lac, wood, steel, brass, felt, black, white = (M(n) for n in ("lacquer_red", "wood_light", "steel_spring", "brass_fit", "felt_pad", "lacquer_black", "lacquer_white"))
    foot = join([up([(0, 0), (0.118, 0), (0.122, 0.006), (0.118, 0.012), (0, 0.012)], felt),
                 up([(0.012, 0.0), (0.012, 0.128), (0.018, 0.136), (0.028, 0.136), (0.034, 0.128), (0.036, 0.112), (0.042, 0.106), (FOOT_TOP, 0.092), (FOOT_TOP, 0)], wood)], "foot")
    pts, n = [], 200
    for i in range(n + 1):
        u = i / n
        z = FOOT_TOP + 0.006 + (SPRING_TOP - FOOT_TOP - 0.012) * min(1, max(0, u + 0.06 * math.sin(TAU * u)))
        a = TAU * 5.5 * u
        pts.append((0.07 * math.cos(a), 0.07 * math.sin(a), z))
    spring = join([tube(pts, [0.0105] * len(pts), steel, verts=8, name="s")], "spring", pivot=(0, 0, FOOT_TOP))
    z0 = SPRING_TOP
    body = [up([(z0 - 0.012, 0), (z0 - 0.012, 0.088), (z0 - 0.006, 0.094), (z0 + 0.012, 0.094), (z0 + 0.018, 0.088), (z0 + 0.018, 0)], brass),
            # one piece of turned beech: skirt, waist, a round head
            up([(z0 + 0.018, 0), (z0 + 0.018, 0.112), (z0 + 0.024, 0.12), (z0 + 0.04, 0.124), (z0 + 0.075, 0.118), (z0 + 0.105, 0.102), (z0 + 0.125, 0.084), (z0 + 0.132, 0.076), (z0 + 0.138, 0.08), (z0 + 0.144, 0.076)], lac),
            up([(z0 + 0.144, 0.076)] + [(z0 + 0.235 + 0.115 * math.cos(a), 0.115 * math.sin(a)) for a in [math.radians(180 - 41 - k * (139 - 78) / 9) for k in range(10)]], wood),
            up([(z0 + 0.235 + 0.115 * math.cos(math.radians(78)), 0.115 * math.sin(math.radians(78))), (z0 + 0.258, 0.121), (z0 + 0.266, 0.124), (z0 + 0.272, 0.122)] +
               [(z0 + 0.235 + 0.12 * math.cos(math.radians(a)), 0.12 * math.sin(math.radians(a))) for a in (66, 54, 42, 30, 18, 9)] + [(z0 + 0.356, 0)], lac)]
    for s in (1, -1):
        d = Vector((0.36 * s, -0.93, 0.05)).normalized()
        body.append(ell(Vector((0, 0, z0 + 0.235)) + d * 0.113, (0.017, 0.0075, 0.021), black, segs=20, rings=12, yaw=21 * s))
        body.append(ell(Vector((0, 0, z0 + 0.235)) + d * 0.119 + Vector((0.004, -0.001, 0.008)), (0.005, 0.0025, 0.006), white, segs=10, rings=6, yaw=21 * s))
    arc = [Vector((0, 0, z0 + 0.235)) + Vector((math.sin(a) * 0.93, -math.cos(a) * 0.93, -0.37 + 0.1 * (abs(a) / 0.36) ** 2)).normalized() * 0.1155 for a in [(-0.36 + 0.72 * i / 12) for i in range(13)]]
    body.append(tube(arc, [0.0035] * 13, black, verts=6, name="m"))
    head = join(body, "head", pivot=(0, 0, z0))
    top = z0 + 0.352
    wire = P.bend([(0, 0, top), (0, 0.006, top + 0.05), (0, -0.012, top + 0.1), (0, -0.04, top + 0.125)], 5)
    feeler = join([tube(wire, [0.0055] * len(wire), brass, verts=8, name="w"),
                   ell(wire[-1], (0.026, 0.026, 0.024), lac, segs=20, rings=12)], "feeler", pivot=(0, 0, top))
    objs = [foot, spring, head, feeler]
    for i, o in enumerate(objs):          # apart while the mask bakes: they move against each other
        o.location.x += i * 3
    bpy.context.view_layer.update()
    bake(objs, "hopper", 1024, edge=0.006, tight=0.012, wide=0.06)
    for i, o in enumerate(objs):
        o.location.x -= i * 3
    keys = {o.name: {} for o in objs}
    for f in range(FPS + 1):
        y, s, sw = hop_pose(f / FPS)
        keys["foot"][f] = {"loc": (0, 0, y)}
        keys["spring"][f] = {"loc": (0, 0, y), "scale": (1, 1, s)}
        dz = y + (SPRING_TOP - FOOT_TOP) * (s - 1)
        keys["head"][f] = {"loc": (0, 0, dz)}
        keys["feeler"][f] = {"loc": (0, 0, dz), "rot": (sw, 0, 0)}
    for o in objs:
        animate(o, "hop", keys[o.name], linear=True)
    print("hopper", sum(K.tris(o) for o in objs), "tris")
    export_anim(empty("hopper"), "hopper", [(o, bpy.data.objects["hopper"]) for o in objs])


# ------------------------------------------------------------------ the goal

def goal_arch():
    dark, light, brass, black, ivory, cord = (M(n) for n in ("wood_dark", "wood_light", "brass_fit", "cloth_black", "cloth_ivory", "cord"))
    X0, Z0, RZ = 1.27, 1.45, 0.78
    n = 64

    def line(u, off):
        """The bent strip's path (off: out from its centre line), u 0..1 from foot to foot."""
        L2 = math.pi * (X0 + RZ) / 2 * 1.02
        tot = 2 * (Z0 - 0.3) + L2
        s = u * tot
        if s < Z0 - 0.3:
            return Vector((-X0 - off, 0, 0.3 + s))
        if s > Z0 - 0.3 + L2:
            return Vector((X0 + off, 0, 0.3 + tot - s))
        a = math.pi * (1 - (s - Z0 + 0.3) / L2)
        nn = Vector((math.cos(a) / X0, 0, math.sin(a) / RZ)).normalized()
        return Vector((X0 * math.cos(a), 0, Z0 + RZ * math.sin(a))) + nn * off

    parts = []
    # five veneers glued over a former: dark and light in turn, their edges showing on the faces
    lam = [(-0.10, -0.062, dark), (-0.060, -0.034, light), (-0.032, 0.032, dark), (0.034, 0.060, light), (0.062, 0.10, dark)]
    for a, b, m in lam:
        W = 0.17 if m is dark else 0.166
        prof = [(a, -W), (a, W), (b, W), (b, -W)]
        vs, fs = [], []
        for i in range(n + 1):
            for o, y in prof:
                p = line(i / n, o)
                vs.append((p.x, y, p.z))
        for i in range(n):
            for k in range(4):
                q, r = i * 4 + k, i * 4 + (k + 1) % 4
                fs.append((q, q + 4, r + 4, r))
        fs += [(0, 1, 2, 3), tuple(n * 4 + k for k in (3, 2, 1, 0))]
        o = mesh("lam", vs, fs, [m], smooth=30)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(o.data)
        bm.free()
        parts.append(K.finish(o, m, 0.007, 2, 30))
    for s in (1, -1):
        parts += [K.box((0.46, 0.60, 0.10), (s * X0, 0, 0.05), dark, bevel=0.018, segs=3),
                  K.box((0.36, 0.48, 0.22), (s * X0, 0, 0.20), light, bevel=0.014, segs=3),
                  K.box((0.38, 0.50, 0.025), (s * X0, 0, 0.318), brass, bevel=0.006)]
        for y in (-0.243, 0.243):
            for dx in (-0.11, 0.11):
                parts += P.screw((s * X0 + dx, y, 0.2), 0.026, brass, brass, turn=dx * 9 + y, up=(0, 1 if y > 0 else -1, 0))
        # an upright let into the shoulder of the arch, for the banner
        parts.append(up([(1.98, 0), (1.98, 0.05), (2.0, 0.055), (2.02, 0.05), (2.04, 0.024), (2.9, 0.022), (2.92, 0.034), (2.94, 0.036), (3.02, 0.036), (3.04, 0.03), (3.06, 0.024), (3.075, 0.04), (3.1, 0.05), (3.125, 0.04), (3.14, 0.0)], brass, 24, at=(s * 1.08, 0, 0)))
    # the hook for the bell
    top = Z0 + RZ - 0.10
    parts.append(up([(top - 0.02, 0.05), (top + 0.004, 0.05)], brass, 24))
    hook = P.bend([(0, 0, top), (0, 0, top - 0.05), (0.022, 0, top - 0.075), (0, 0, top - 0.098), (-0.018, 0, top - 0.08)], 6)
    parts.append(tube(hook, [0.008] * len(hook), brass, verts=8, name="h"))
    arch = join(parts, "goal_arch")
    # the bell: a lathe-turned skirt with thickness, a loop, a clapper
    zb = top - 0.09
    skirt = [(zb - 0.03, 0.0), (zb - 0.03, 0.03), (zb - 0.045, 0.062), (zb - 0.075, 0.078), (zb - 0.13, 0.088), (zb - 0.175, 0.108), (zb - 0.2, 0.135), (zb - 0.21, 0.14), (zb - 0.214, 0.134),
             (zb - 0.18, 0.098), (zb - 0.13, 0.078), (zb - 0.075, 0.068), (zb - 0.05, 0.03), (zb - 0.05, 0)]
    loop = [(0.024 * math.cos(a), 0, zb - 0.012 + 0.022 * math.sin(a)) for a in [TAU * i / 20 for i in range(21)]]
    bell = join([up(skirt, brass, 48), tube(loop, [0.007] * 21, brass, verts=8, name="l"), ell((0, 0, zb - 0.2), (0.028, 0.028, 0.028), brass, segs=16, rings=10),
                 K.rod((0, 0, zb - 0.05), (0, 0, zb - 0.2), 0.006, brass, verts=8)], "bell", pivot=(0, 0, zb))
    # the banner: hemmed cloth on a brass rod, chequered, hanging in its own folds
    BW, BH, BZ = 2.0, 0.44, 2.98
    rod = K.rod((-1.08, 0, BZ), (1.08, 0, BZ), 0.018, brass, verts=16)
    nx, nz = 120, 24
    vs, fs, fm = [], [], []
    rnd = random.Random(4)
    ph = [rnd.uniform(0, TAU) for _ in range(4)]
    for j in range(nz + 1):
        v = j / nz
        for i in range(nx + 1):
            u = i / nx
            x = -BW / 2 + BW * u
            f = 0.030 * math.sin(u * 37 + ph[0]) + 0.018 * math.sin(u * 61 + ph[1] + v * 1.2) + 0.012 * math.sin(u * 17 + ph[2] + v)
            z = BZ + 0.014 - BH * v + 0.006 * math.sin(u * 23 + ph[3]) * v
            if v < 0.09:
                y = -0.021 - 0.004 * math.sin(u * 70)
            else:
                y = -0.02 * (1 - v) + f * min(1.0, 0.25 + v)
            vs.append((x, y, z))
    for j in range(nz):
        for i in range(nx):
            a = j * (nx + 1) + i
            fs.append((a, a + nx + 1, a + nx + 2, a + 1))
            fm.append((i // 10 + (j - 2) // 11) % 2 if j >= 2 else 1)
    cloth = mesh("cloth", vs, fs, [ivory, black], fm, smooth=80)
    back = mesh("back", [(x, y + 0.006, z) for x, y, z in vs], [f[::-1] for f in fs], [ivory, black], fm, smooth=80)
    banner = join([rod, cloth, back], "banner", pivot=(0, 0, BZ))
    bake([arch, bell, banner], "goal", 2048, wide=0.2, edge=0.012, tight=0.03, samples=24)
    P.export_glb(arch, "goal_arch", [(banner, arch), (bell, arch)])


# ------------------------------------------------------------------ the checkpoint's lamp

def beacon():
    brass, wood, glow, glass = M("brass_fit"), M("wood_dark"), M("beacon_glow"), M("beacon_glass")
    parts = [up([(0, 0), (0, 0.155), (0.012, 0.165), (0.05, 0.165), (0.062, 0.155), (0.066, 0.13), (0.08, 0.122), (0.095, 0.105), (0.1, 0.0)], wood),
             up([(0.1, 0.0), (0.1, 0.07), (0.106, 0.074), (0.116, 0.074), (0.122, 0.066), (0.135, 0.04), (0.17, 0.028), (0.24, 0.024), (0.3, 0.026), (0.32, 0.036), (0.33, 0.04), (0.342, 0.036), (0.36, 0.026),
                 (0.5, 0.022), (0.6, 0.026), (0.615, 0.04), (0.625, 0.046), (0.64, 0.046), (0.65, 0.058), (0.665, 0.062), (0.72, 0.062), (0.726, 0.066), (0.738, 0.066), (0.744, 0.058), (0.75, 0.045), (0.75, 0)], brass)]
    for k in range(3):           # the ridges of the socket
        parts.append(K.torus(0.062, 0.004, (0, 0, 0.678 + 0.014 * k), brass, verts=32, minor=6))
    # the bulb: an old filament lamp
    bulb = up([(0.745, 0.044), (0.77, 0.046), (0.8, 0.062), (0.84, 0.092), (0.88, 0.108), (0.915, 0.112), (0.95, 0.106), (0.985, 0.088), (1.01, 0.06), (1.022, 0.03), (1.026, 0.012), (1.036, 0.006), (1.04, 0)], glass, 40)
    fil = []
    for i in range(81):
        u = i / 80
        a = TAU * (u * 1.0 + 0.1)
        zig = 0.5 + 0.5 * math.cos(u * TAU * 5)
        fil.append((0.045 * math.cos(a), 0.045 * math.sin(a), 0.855 + 0.09 * zig))
    fila = [tube(fil, [0.0042] * len(fil), glow, verts=6, name="f")]
    for a in (0.6, 2.9):
        fila.append(K.rod((0.012 * math.cos(a), 0.012 * math.sin(a), 0.75), (0.045 * math.cos(a), 0.045 * math.sin(a), 0.86), 0.003, brass, verts=6))
    o = join(parts, "beacon")
    bake([o], "beacon", 512, edge=0.008)
    b = join(fila, "filament")
    g = join([bulb], "bulb")
    P.export_glb(o, "beacon", [(b, o), (g, o)])


# ------------------------------------------------------------------ the posts

def post_head():
    dark, light, brass = M("wood_dark"), M("wood_light"), M("brass_fit")
    parts = [K.box((0.86, 0.86, 0.09), (0, 0, -0.045), dark, bevel=0.016, segs=3),
             K.box((0.62, 0.62, 0.05), (0, 0, -0.115), light, bevel=0.014, segs=3),
             up([(-0.62, 0), (-0.62, 0.175), (-0.61, 0.185), (-0.5, 0.185), (-0.49, 0.175), (-0.48, 0)], brass),
             up([(-0.49, 0.15), (-0.44, 0.165), (-0.36, 0.19), (-0.28, 0.24), (-0.23, 0.275), (-0.2, 0.28), (-0.18, 0.27), (-0.14, 0.26), (-0.14, 0)], dark)]
    for a in range(4):
        x, y = (0.36 if a % 2 else -0.36), (0.36 if a // 2 else -0.36)
        parts += P.screw((x, y, -0.09), 0.03, brass, brass, turn=a * 1.3, up=(0, 0, -1))
    o = join(parts, "post_head")
    bake([o], "post_head", 512)
    P.export_glb(o, "post_head")


def post_foot():
    dark, brass, felt = M("wood_dark"), M("brass_fit"), M("felt_pad")
    o = join([up([(0, 0), (0, 0.4), (0.02, 0.4), (0.02, 0)], felt),
              up([(0.02, 0.0), (0.02, 0.43), (0.035, 0.445), (0.09, 0.445), (0.11, 0.43), (0.12, 0.4), (0.15, 0.36), (0.2, 0.27), (0.26, 0.215), (0.32, 0.2), (0.34, 0.21), (0.355, 0.205), (0.37, 0.18), (0.37, 0)], dark),
              up([(0.36, 0.0), (0.36, 0.175), (0.37, 0.185), (0.49, 0.185), (0.5, 0.175), (0.5, 0)], brass)], "post_foot")
    bake([o], "post_foot", 512)
    P.export_glb(o, "post_foot")


# ------------------------------------------------------------------ small things

def shaving():
    """A plane shaving: a paper-thin ribbon of wood curled on itself."""
    for idx, (turns, r0, r1, w, tilt) in enumerate(((2.3, 0.42, 0.75, 1.1, 0.5), (1.2, 0.6, 1.5, 0.8, 0.9), (3.1, 0.25, 0.6, 0.7, 1.4))):
        reset()
        m = M("shaving")
        rnd = random.Random(idx + 3)
        n, nw = 72, 6
        vs, fs = [], []
        for i in range(n + 1):
            u = i / n
            a = TAU * turns * u
            r = r0 + (r1 - r0) * u + 0.03 * math.sin(a * 2.3)
            for j in range(nw + 1):
                v = j / nw - 0.5
                ww = w * (0.55 + 0.45 * min(1, 6 * u, 6 * (1 - u) + 0.3)) + rnd.uniform(-0.01, 0.01)
                vs.append((r * math.cos(a) + 0.04 * v * v, v * ww + tilt * u, r * math.sin(a) + 0.05 * math.cos(v * 5 + a)))
        for i in range(n):
            for j in range(nw):
                a = i * (nw + 1) + j
                fs.append((a, a + 1, a + nw + 2, a + nw + 1))
        o = mesh("shaving_%d" % idx, vs, fs, [m], smooth=80)
        lay = o.data.uv_layers.new(name="UVMap")
        for l in o.data.loops:
            i, j = divmod(l.vertex_index, nw + 1)
            lay.data[l.index].uv = (i / n * 3.0, j / nw)
        zmin = min(v.co.z for v in o.data.vertices)
        o.data.transform(Matrix.Translation((0, -tilt / 2, -zmin)))
        P.export_glb(o, "shaving_%d" % idx)


def shard():
    glass = M("shard_glass")
    rnd = random.Random(2)
    bm = bmesh.new()
    pts = [Vector((rnd.uniform(-1, 1) * 0.10, rnd.uniform(-1, 1) * 0.05, rnd.uniform(-1, 1) * 0.07)) for _ in range(11)]
    for p in pts:
        bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    me = bpy.data.meshes.new("shard")
    bm.to_mesh(me)
    o = bpy.data.objects.new("shard", me)
    bpy.context.scene.collection.objects.link(o)
    K.finish(o, glass, smooth=0)
    P.export_glb(o, "shard")


def hexnut():
    steel = M("steel_nut")
    o = K.active() if False else None
    bpy.ops.mesh.primitive_cylinder_add(vertices=6, radius=0.52, depth=0.42, location=(0, 0, 0.21))
    nut = K.finish(K.active(), steel, 0.03, 3, 30)
    cut = up([(-0.1, 0.27), (0.6, 0.27)], steel, 32)
    m = nut.modifiers.new("hole", "BOOLEAN")
    m.object, m.operation = cut, "DIFFERENCE"
    K.select(nut)
    bpy.ops.object.modifier_apply(modifier="hole")
    bpy.data.objects.remove(cut)
    thread = []
    for i in range(121):
        a = TAU * 5 * i / 120
        thread.append((0.268 * math.cos(a), 0.268 * math.sin(a), 0.03 + 0.36 * i / 120))
    o = join([nut, tube(thread, [0.018] * 121, steel, verts=5, name="t")], "hexnut")
    bake([o], "hexnut", 512)
    P.export_glb(o, "hexnut")


def marble():
    """The player's marble for the launcher's shelf: in the game it is a sphere of its own."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=0.5)
    o = bpy.context.active_object
    bpy.ops.object.shade_smooth()
    o.data.materials.append(M("cats_eye"))
    P.export_glb(o, "marble")


JOBS = {"marble": marble, "hopper": hopper, "goal_arch": goal_arch, "beacon": beacon, "post_head": post_head, "post_foot": post_foot, "shaving": shaving, "shard": shard, "hexnut": hexnut}

if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    ART = args[0]
    K.OUT = os.path.join(ART, "models")
    os.makedirs(os.path.join(ART, "textures"), exist_ok=True)
    bpy.context.scene.render.fps = FPS
    for k, fn in JOBS.items():
        if not args[1:] or k in args[1:]:
            reset()
            fn()
