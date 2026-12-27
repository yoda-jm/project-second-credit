"""Bastion Coast's photographic models: a siege table-top. Walls are laid stone by stone, castles have slated towers, the
cannon is bronze on an oak carriage, the ships are planked, rigged and canvassed. Surfaces are CC0 scans mapped by
core/art/photo.gd; this script makes the shapes, a tone per stone, plank or slate, and one baked wear mask per model.
Original designs. Deterministic; output CC BY-SA 4.0. (bastion_models.py made the first, plain versions.)
Run: blender -b --factory-startup -P tools/blender/bastion_siege.py -- <out models dir> <out textures dir> [name ...]

One map cell = 1 unit; Blender Z up, exported Y up; the front faces Blender -Y = Godot +Z. Origins on the ground.
  wall_top.glb           the rampart's walk, flagged, 1 x 1 at 0.6 up (and the body under it)
  wall_face_a/b/c.glb    one outer side of a rampart cell, on the +Z edge: coursed stones 0.6 high and the merlons
  rubble_a/b.glb         a breached cell
  castle.glb             2 x 2 cells; children flag (pivot on its pole), the rest in one mesh
  cannon.glb             platform; child carriage (turns about Y) with child gun (pivot at its trunnions, slides on -Z)
  ship_small/medium/large.glb   waterline at y = 0, bow at +Z; child sails, child pennant
"""
import bpy, bmesh, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector, Matrix, Euler
import blastyard_models as K
import photoreal as PH

TAU = 2 * math.pi
TEX = "."


def m(name):
    return K.mat(name, (0.6, 0.6, 0.6))


class Pile:
    """Many small chamfered blocks in one mesh: each has its own tone and slightly knocked corners."""

    def __init__(self, name, seed=1):
        self.bm = bmesh.new()
        self.tone = self.bm.loops.layers.color.new("Shade")
        self.rnd = random.Random(seed)
        self.mats, self.name = [], name

    def block(self, size, loc, mat, rot=(0, 0, 0), ch=0.012, jit=0.006, tone=None, warm=0.0, base=None):
        r = self.rnd
        if mat not in self.mats:
            self.mats.append(mat)
        k = self.mats.index(mat)
        M = (base or Matrix()) @ Matrix.Translation(loc) @ Euler(rot).to_matrix().to_4x4()
        h = [s / 2 for s in size]
        ch = min(ch, min(h) * 0.6)
        off = {}
        V = {}
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    o = Vector((r.uniform(-jit, jit), r.uniform(-jit, jit), r.uniform(-jit, jit)))
                    c = Vector((sx * h[0], sy * h[1], sz * h[2])) + o
                    for a in range(3):                       # the corner's three points, one on each face
                        q = Vector((-sx * ch, -sy * ch, -sz * ch))
                        q[a] = 0
                        V[sx, sy, sz, a] = self.bm.verts.new(M @ (c + q))
        faces = []
        for a in range(3):
            b, c = (a + 1) % 3, (a + 2) % 3
            for s in (-1, 1):
                key = lambda u, v: tuple(s if i == a else (u if i == b else v) for i in range(3)) + (a,)
                f = [V[key(-1, -1)], V[key(1, -1)], V[key(1, 1)], V[key(-1, 1)]]
                faces.append(f if s > 0 else f[::-1])
        for a in range(3):                                   # edges along axis a
            b, c = (a + 1) % 3, (a + 2) % 3
            for u in (-1, 1):
                for v in (-1, 1):
                    key = lambda s, w: tuple(s if i == a else (u if i == b else v) for i in range(3)) + (w,)
                    f = [V[key(-1, b)], V[key(1, b)], V[key(1, c)], V[key(-1, c)]]
                    faces.append(f if u * v > 0 else f[::-1])
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    f = [V[sx, sy, sz, a] for a in range(3)]
                    faces.append(f if sx * sy * sz > 0 else f[::-1])
        t = tone if tone is not None else r.uniform(0.68, 1.0)
        w = r.uniform(-1, 1) * (warm or 0.05)
        col = (min(1, t * (1 + w)), t, min(1, t * (1 - w)), 1)
        for f in faces:
            g = self.bm.faces.new(f)
            g.material_index = k
            for l in g.loops:
                l[self.tone] = col

    def done(self, smooth=32):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        for x in self.mats:
            me.materials.append(x)
        K.select(o)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
        return o


def flat_map(o, size):
    """Coursed masonry or planking by the wall it is on, the courses level."""
    def f(p, n):
        if abs(n.z) > 0.75:
            return (p.x / size, p.y / size)
        if abs(n.x) > abs(n.y):
            return (p.y / size * (1 if n.x > 0 else -1), p.z / size)
        return (-p.x / size * (1 if n.y > 0 else -1), p.z / size)
    return PH.decal(o, f)


def round_map(o, size, c, r):
    def f(p, n):
        d = p - Vector((c[0], c[1], 0))
        if abs(n.z) > 0.8:
            return (p.x / size, p.y / size)
        a, b = math.atan2(d.y, d.x), math.atan2(n.y, n.x)
        while a - b > math.pi: a -= TAU
        while b - a > math.pi: a += TAU
        return (a * r / size, p.z / size)
    return PH.decal(o, f)


ASH = 0.62   # units covered by one repeat of the ashlar scan


# ------------------------------------------------------------------ ramparts

WALL_H = 0.6


def courses(P, x0, x1, y, z0, z1, mat, rows, deep=0.14, lens=(0.13, 0.3), base=None):
    """Rows of dressed stones along X with their faces at y (facing -Y)."""
    r = P.rnd
    h = (z1 - z0) / rows
    for k in range(rows):
        x = x0
        while x < x1 - 1e-4:
            w = r.uniform(*lens)
            if x1 - x - w < lens[0] * 0.75:
                w = x1 - x
            out = r.uniform(0.0, 0.024)
            P.block((w - 0.013, deep, h - 0.013), (x + w / 2, y + deep / 2 - out, z0 + h * (k + 0.5)), mat, ch=0.022, jit=0.009, tone=r.uniform(0.58, 1.0), warm=0.1)
            x += w


def wall_face(name, seed):
    P = Pile(name, seed)
    s = m("stone_wall")
    courses(P, -0.5, 0.5, -0.49, -0.06, WALL_H + 0.06, s, 5, deep=0.17)          # the last course is the low parapet between the merlons
    courses(P, -0.5, 0.5, -0.5, -0.55, -0.06, s, 2, deep=0.2, lens=(0.25, 0.5))          # footings, seen where the coast falls away
    for x, w in ((-0.415, 0.17), (0.0, 0.27), (0.415, 0.17)):          # merlons: halves at the ends meet the next cell's
        z = WALL_H - 0.02
        P.block((w + 0.02, 0.2, 0.05), (x, -0.4, z + 0.02), s, ch=0.012)
        P.block((w, 0.17, 0.1), (x + P.rnd.uniform(-0.006, 0.006), -0.4, z + 0.09), s, ch=0.014)
        P.block((w - 0.01, 0.165, 0.075), (x, -0.4, z + 0.175), s, ch=0.014)
        P.block((w + 0.015, 0.2, 0.035), (x, -0.4, z + 0.228), s, ch=0.014, tone=P.rnd.uniform(0.85, 1.0))
    o = P.done()
    PH.bake([o], os.path.join(TEX, "mask_" + name + ".jpg"), 1024, wide=0.12, edge=0.014, tight=0.03)
    PH.export_glb(o, name)


def wall_quoin():
    """The corner of a wall: dressed blocks laid long side one way, then the other, a finger proud of the courses."""
    P = Pile("wall_quoin", 21)
    n = 5
    h = (WALL_H + 0.12) / n
    for k in range(-2, n):
        a, b = (0.3, 0.19) if k % 2 else (0.19, 0.3)
        j = P.rnd.uniform(0.0, 0.006)
        P.block((a, b, h - 0.012), (0.523 + j - a / 2, 0.523 + j - b / 2, -0.06 + h * (k + 0.5)), m("stone_wall"), ch=0.02, jit=0.007, tone=P.rnd.uniform(0.82, 1.0))
    o = P.done()
    PH.bake([o], os.path.join(TEX, "mask_wall_quoin.jpg"), 512, wide=0.1, edge=0.014, tight=0.03)
    PH.export_glb(o, "wall_quoin")


def wall_top():
    P = Pile("wall_top", 4)
    s = m("stone_flag")
    r = P.rnd
    P.block((0.93, 0.93, WALL_H - 0.03), (0, 0, (WALL_H - 0.03) / 2), s, ch=0.001, jit=0, tone=0.35)
    y = -0.5
    rows = (0.21, 0.27, 0.24, 0.28)
    for h in rows:
        x = -0.5
        while x < 0.499:
            w = r.uniform(0.2, 0.42)
            if 0.5 - x - w < 0.16:
                w = 0.5 - x
            P.block((w - 0.012, h - 0.012, 0.05), (x + w / 2, y + h / 2, WALL_H - 0.02 + r.uniform(-0.007, 0.007)), s, ch=0.01, jit=0.005,
                    rot=(r.uniform(-0.012, 0.012), r.uniform(-0.012, 0.012), 0))
            x += w
        y += h
    o = P.done()
    PH.bake([o], os.path.join(TEX, "mask_wall_top.jpg"), 512, wide=0.08, edge=0.012, tight=0.025)
    PH.export_glb(o, "wall_top")


def rubble(name, seed):
    P = Pile(name, seed)
    r = P.rnd
    for k in range(34):
        a, d = r.uniform(0, TAU), 0.47 * r.random() ** 0.6
        s = r.uniform(0.09, 0.22) * (1.15 - 0.5 * d)
        z = max(0.0, 0.2 * (1 - d / 0.45)) * r.random()
        P.block((s, s * r.uniform(0.6, 0.9), s * r.uniform(0.45, 0.75)), (d * math.cos(a), d * math.sin(a), z + s * 0.22), m("stone_burnt" if r.random() < 0.45 else "stone_wall"),
                rot=(r.uniform(-0.6, 0.6), r.uniform(-0.6, 0.6), r.uniform(0, 3)), ch=0.02, jit=0.018)
    for k in range(3):
        a = r.uniform(0, TAU)
        P.block((0.5, 0.045, 0.045), (0.1 * math.cos(a), 0.1 * math.sin(a), 0.13 + 0.04 * k), m("oak_char"), rot=(0, r.uniform(-0.35, 0.35), a), ch=0.006)
    o = P.done()
    PH.bake([o], os.path.join(TEX, "mask_" + name + ".jpg"), 512, wide=0.14, edge=0.014, tight=0.04)
    PH.export_glb(o, name)


# ------------------------------------------------------------------ the castle

def slates(P, c, r0, r1, z0, z1, mat, rows, gap=0.052, sides=None, flare=0.12):
    """A roof of separate slates from the eaves (r0, z0) up to (r1, z1), round or with flat `sides`."""
    r = P.rnd
    for k in range(rows):
        t, t2 = k / rows, (k + 1.35) / rows
        f = lambda t: max(0.004, r0 + (r1 - r0) * t - flare * r0 * math.sin(math.pi * min(t, 1)) * 0.6)
        ra, rb = f(t), f(min(t2, 1.0))
        za, zb = z0 + (z1 - z0) * t, z0 + (z1 - z0) * min(t2, 1.0)
        n = max(6, int(TAU * ra / gap))
        slope = math.atan2(zb - za, ra - rb)
        ln = math.hypot(zb - za, ra - rb)
        for i in range(n):
            a = TAU * (i + 0.5 * (k % 2)) / n
            rm, zm = (ra + rb) / 2, (za + zb) / 2
            w = TAU * ra / n
            B = Matrix.Translation((c[0], c[1], 0)) @ Matrix.Rotation(a, 4, "Z")
            P.block((ln, w * 0.95, 0.011), (rm + 0.004, 0, zm + 0.006), mat, rot=(r.uniform(-0.05, 0.05), slope + r.uniform(-0.03, 0.05), 0), ch=0.003, jit=0.003, base=B, warm=0.1)


def gable(P, x0, x1, y0, y1, z0, z1, mat, along="y", rows=7):
    """Two slated slopes meeting in a ridge along Y (or X)."""
    r = P.rnd
    a0, a1, b0, b1 = (x0, x1, y0, y1) if along == "y" else (y0, y1, x0, x1)
    mid, half = (a0 + a1) / 2, (a1 - a0) / 2
    ln = math.hypot(half, z1 - z0)
    slope = math.atan2(z1 - z0, half)
    for s in (-1, 1):
        for k in range(rows):
            t = (k + 0.6) / rows
            n = int((b1 - b0) / 0.05)
            for i in range(n):
                b = b0 + (b1 - b0) * (i + 0.5 + 0.25 * (k % 2)) / n
                a = mid + s * half * (1 - t)
                z = z0 + (z1 - z0) * t + 0.008
                rot = (0, slope * s + r.uniform(-0.04, 0.04), 0) if along == "y" else (-slope * s, 0, 0)
                size = (ln / rows * 1.35, 0.048, 0.011) if along == "y" else (0.048, ln / rows * 1.35, 0.011)
                P.block(size, (a, b, z) if along == "y" else (b, a, z), mat, rot=rot, ch=0.003, jit=0.003, warm=0.1)
    for i in range(int((b1 - b0) / 0.08)):
        b = b0 + 0.08 * (i + 0.5)
        P.block((0.05, 0.078, 0.022) if along == "y" else (0.078, 0.05, 0.022), (mid, b, z1 + 0.014) if along == "y" else (b, mid, z1 + 0.014), mat, ch=0.008)


def merlons_round(P, c, r, z, n, mat, h=0.07):
    for i in range(n):
        B = Matrix.Translation((c[0], c[1], 0)) @ Matrix.Rotation(TAU * (i + 0.5) / n, 4, "Z")
        P.block((0.055, TAU * r / n * 0.58, h), (r, 0, z + h / 2), mat, base=B, ch=0.008)


def merlons_line(P, a, b, z, mat, step=0.115, h=0.075, w=0.05):
    a, b = Vector(a), Vector(b)
    n = max(2, round((b - a).length / step))
    ang = math.atan2((b - a).y, (b - a).x)
    for i in range(n):
        p = a.lerp(b, (i + 0.5) / n)
        P.block(((b - a).length / n * 0.58, w, h), (p.x, p.y, z + h / 2), mat, rot=(0, 0, ang), ch=0.008)


def corbels_round(P, c, r, z, n, mat):
    for i in range(n):
        B = Matrix.Translation((c[0], c[1], 0)) @ Matrix.Rotation(TAU * i / n, 4, "Z")
        P.block((0.05, 0.03, 0.045), (r, 0, z), mat, base=B, ch=0.008)


def tower(P, parts, x, y, r, h, roof_h, slits=3, face=None):
    ash, cut, sl = m("ashlar"), m("stone_cut"), m("slate")
    o = PH.turned((x, y, -0.05), (0, 0, 1), [(0, r * 1.18), (0.12, r * 1.12), (0.26, r * 1.01), (h * 0.55, r * 0.98), (h - 0.06, r), (h - 0.03, r * 1.12), (h + 0.08, r * 1.13), (h + 0.08, r * 0.9), (h + 0.05, r * 0.88)], ash, segs=36)
    parts.append(round_map(o, ASH, (x, y), r))
    ring = PH.turned((x, y, h * 0.52), (0, 0, 1), [(0, r * 0.99), (0.006, r * 1.045), (0.024, r * 1.045), (0.03, r * 0.99)], cut, segs=36)
    parts.append(ring)
    corbels_round(P, (x, y), r * 1.06, h - 0.1, int(r * 64), cut)
    merlons_round(P, (x, y), r * 1.08, h + 0.03, max(8, int(r * 46)), cut)
    if roof_h:
        drum = PH.turned((x, y, h), (0, 0, 1), [(0, r * 0.82), (0.12, r * 0.82)], ash, segs=28)
        parts.append(round_map(drum, ASH, (x, y), r))
        slates(P, (x, y), r * 1.0, 0.006, h + 0.1, h + 0.1 + roof_h, sl, max(6, int(roof_h / 0.055)))
        parts.append(PH.turned((x, y, h + 0.08 + roof_h), (0, 0, 1), [(0, 0.022), (0.02, 0.016), (0.03, 0.006), (0.05, 0.016), (0.065, 0.014), (0.075, 0.004), (0.13, 0.002)], m("lead"), segs=10))
    a0 = math.atan2(y, x) if face is None else face
    for k in range(slits):
        a = a0 + (k - (slits - 1) / 2) * 0.85
        for z in (h * 0.36, h * 0.72):
            B = Matrix.Translation((x, y, 0)) @ Matrix.Rotation(a, 4, "Z")
            P.block((0.03, 0.02, 0.1), (r * 0.985 - 0.026 + (0.012 if z < h * 0.5 else 0.0), 0, z), m("dark_hole"), base=B, ch=0.002, jit=0)
            P.block((0.03, 0.05, 0.018), (r * 1.0 + (0.012 if z < h * 0.5 else 0.0), 0, z + 0.06), cut, base=B, ch=0.004)


def wall_box(parts, x0, x1, y0, y1, z0, z1, mat="ashlar"):
    o = K.box((x1 - x0, y1 - y0, z1 - z0), ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), m(mat), bevel=0.006, segs=1)
    parts.append(flat_map(o, ASH))


def quoins(P, x, y, z0, z1, sx, sy, mat, h=0.055):
    n = int((z1 - z0) / h)
    for k in range(n):
        a, b = (0.09, 0.05) if k % 2 else (0.05, 0.09)
        P.block((a, b, h - 0.005), (x - sx * (a / 2 - 0.008), y - sy * (b / 2 - 0.008), z0 + h * (k + 0.5)), mat, ch=0.007, jit=0.003)


def window(P, p, n, w=0.055, h=0.1):
    """A dressed opening in a flat wall whose outward normal is n (an axis)."""
    a = math.atan2(n[1], n[0])
    B = Matrix.Translation(p) @ Matrix.Rotation(a, 4, "Z")
    c = m("stone_cut")
    P.block((0.012, w, h), (0.0, 0, 0), m("dark_hole"), base=B, ch=0.002, jit=0)
    for s in (-1, 1):
        P.block((0.03, 0.02, h), (0.003, s * (w / 2 + 0.008), 0), c, base=B, ch=0.004, jit=0.002)
    P.block((0.034, w + 0.05, 0.024), (0.003, 0, h / 2 + 0.01), c, base=B, ch=0.004, jit=0.002)
    P.block((0.05, w + 0.05, 0.018), (0.008, 0, -h / 2 - 0.008), c, base=B, ch=0.004, jit=0.002)


def flag_mesh(name, w, h, mat, nx=14, nz=6, taper=0.0):
    """Cloth in the XZ plane from the pole at the origin towards +X; the view's shader makes it fly."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    g = [[bm.verts.new((w * i / nx, 0, h * (j / nz - 1) * (1 - taper * i / nx) - h * 0.5 * taper * i / nx)) for j in range(nz + 1)] for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            f = bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
            for l, (a, b) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = (a / nx, b / nz)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return o


def castle():
    P = Pile("bits", 11)
    parts = []
    cut, sl, oak = m("stone_cut"), m("slate"), m("oak_door")
    r = P.rnd
    # the rock it stands on, broken stones at its foot
    for k in range(46):
        a = TAU * k / 46 + r.uniform(-0.05, 0.05)
        d = 0.9 / max(abs(math.cos(a)), abs(math.sin(a))) ** 0.75
        s = r.uniform(0.09, 0.17)
        P.block((s, s * 0.8, s * 0.6), (min(0.95, max(-0.95, d * math.cos(a))), min(0.95, max(-0.95, d * math.sin(a))), 0.01), m("stone_wall"), rot=(r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3), a), ch=0.02, jit=0.014)
    wall_box(parts, -0.72, 0.72, -0.72, 0.72, -0.05, 0.1)
    # curtain walls with their walks
    H, T, E = 0.66, 0.13, 0.7
    for x0, x1, y0, y1 in ((-E, E, E - T, E), (-E, -E + T, -E, E), (E - T, E, -E, E), (-E, E, -E, -E + T)):
        wall_box(parts, x0, x1, y0, y1, 0, H)
        lng = x1 - x0 > y1 - y0
        P.block((x1 - x0, y1 - y0 + 0.02, 0.025) if lng else (x1 - x0 + 0.02, y1 - y0, 0.025), ((x0 + x1) / 2, (y0 + y1) / 2, H), cut, ch=0.006, tone=0.85)
    for a, b in (((-0.5, E - 0.02), (0.5, E - 0.02)), ((-E + 0.02, -0.5), (-E + 0.02, 0.5)), ((E - 0.02, -0.5), (E - 0.02, 0.5)), ((-0.5, -E + 0.02), (-0.24, -E + 0.02)), ((0.24, -E + 0.02), (0.5, -E + 0.02))):
        merlons_line(P, (*a, 0), (*b, 0), H + 0.01, cut)
    # corner towers, none the same height
    tower(P, parts, -0.68, -0.68, 0.205, 0.98, 0.5)
    tower(P, parts, 0.68, -0.68, 0.205, 0.92, 0.46)
    tower(P, parts, 0.67, 0.67, 0.22, 1.1, 0.56)
    tower(P, parts, -0.67, 0.67, 0.215, 1.02, 0.0)
    # gatehouse
    wall_box(parts, -0.16, 0.16, -0.86, -0.56, 0, 0.72)
    for s in (-1, 1):
        tower(P, parts, s * 0.2, -0.8, 0.105, 0.8, 0.0, slits=1, face=-math.pi / 2)
    P.block((0.17, 0.02, 0.27), (0, -0.862, 0.14), m("dark_hole"), ch=0.002, jit=0)
    for k in range(5):                                      # the leaves of the gate, ajar behind the portcullis
        P.block((0.03, 0.02, 0.25), (-0.066 + 0.033 * k, -0.866, 0.125), oak, ch=0.004)
    for z in (0.06, 0.19):
        P.block((0.17, 0.012, 0.016), (0, -0.88, z), m("iron_band"), ch=0.003)
    for k in range(9):                                      # the arch's stones
        a = math.pi * k / 8
        P.block((0.045, 0.05, 0.042), (0.1 * math.cos(a), -0.87, 0.27 + 0.1 * math.sin(a)), cut, rot=(0, -a, 0), ch=0.006)
    P.block((0.16, 0.012, 0.09), (0, -0.866, 0.3), m("dark_hole"), ch=0.002, jit=0)
    merlons_line(P, (-0.12, -0.84, 0), (0.12, -0.84, 0), 0.72, cut, step=0.08)
    for k in range(6):                                      # the bridge of planks before it
        P.block((0.24, 0.045, 0.02), (0, -0.9 - 0.046 * k + 0.02, 0.012), oak, ch=0.004)
    # the great tower
    kx, ky, kw, kd, kh = 0.12, 0.2, 0.31, 0.28, 1.42
    wall_box(parts, kx - kw - 0.03, kx + kw + 0.03, ky - kd - 0.03, ky + kd + 0.03, 0, 0.24)
    wall_box(parts, kx - kw, kx + kw, ky - kd, ky + kd, 0.2, kh)
    wall_box(parts, kx - kw - 0.05, kx + kw + 0.05, ky - kd - 0.05, ky + kd + 0.05, kh, kh + 0.12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            quoins(P, kx + sx * kw, ky + sy * kd, 0.24, kh - 0.06, sx, sy, cut)
    for n, a, b in (((0, -1), kw, kd), ((0, 1), kw, kd), ((1, 0), kd, kw), ((-1, 0), kd, kw)):
        for i in range(9):                                  # corbels under the fighting gallery
            t = (i - 4) / 4 * a * 0.94
            p = (kx + n[0] * (b + 0.02) + (t if n[0] == 0 else 0), ky + n[1] * (b + 0.02) + (t if n[1] == 0 else 0), kh - 0.03)
            P.block((0.032, 0.06, 0.06) if n[0] == 0 else (0.06, 0.032, 0.06), p, cut, ch=0.008)
        for z in (0.52, 0.86, 1.16):
            for t in (-0.12, 0.12):
                window(P, (kx + n[0] * (b + 0.003) + (t if n[0] == 0 else 0), ky + n[1] * (b + 0.003) + (t if n[1] == 0 else 0), z), n)
    e = 0.03
    for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
        merlons_line(P, (kx + a[0] * (kw + e), ky + a[1] * (kd + e), 0), (kx + b[0] * (kw + e), ky + b[1] * (kd + e), 0), kh + 0.11, cut)
    gable(P, kx - kw + 0.05, kx + kw - 0.05, ky - kd + 0.05, ky + kd - 0.05, kh + 0.1, kh + 0.36, sl)
    for s in (-1, 1):                                       # its gables
        bpy.ops.mesh.primitive_cylinder_add(vertices=3, radius=1, depth=0.03, location=(kx, ky + s * (kd - 0.08), kh + 0.19), rotation=(R90, 0, 0))
        g = K.active()
        g.scale = ((kw - 0.05) / 0.866, 0.17, 1)
        bpy.ops.object.transform_apply(scale=True, rotation=True)
        parts.append(flat_map(K.finish(g, m("ashlar"), smooth=0), ASH))
    tower(P, parts, kx + kw, ky + kd, 0.1, 1.62, 0.34, slits=1)
    # the hall along the west wall, a kitchen chimney, the yard
    wall_box(parts, -0.56, -0.3, -0.42, 0.42, 0, 0.42)
    gable(P, -0.6, -0.26, -0.46, 0.46, 0.41, 0.68, sl)
    for k in range(4):
        window(P, (-0.297, -0.3 + 0.2 * k, 0.26), (1, 0), 0.05, 0.12)
    wall_box(parts, -0.5, -0.4, 0.2, 0.3, 0.4, 0.86)
    P.block((0.13, 0.13, 0.03), (-0.45, 0.25, 0.86), cut)
    yard = K.box((1.1, 1.1, 0.04), (0, 0, 0.1), m("yard"), bevel=0.0)
    parts.append(PH.shade(yard, 0.8))
    for k in range(5):                                      # barrels and crates in the yard
        x, y = 0.42 - 0.09 * (k % 3), -0.42 + 0.1 * (k // 3)
        parts.append(PH.turned((x, y, 0.12), (0, 0, 1), [(0, 0.028), (0.045, 0.036), (0.09, 0.028)], m("oak_barrel"), segs=12))
    top = kh + 0.36
    pole = PH.turned((kx, ky, top - 0.08), (0, 0, 1), [(0, 0.014), (0.62, 0.009), (0.63, 0.02), (0.65, 0.022), (0.67, 0.012), (0.675, 0.0)], m("oak_pole"), segs=10)
    parts.append(pole)
    for o in parts:
        if not o.data.color_attributes.get("Shade"):
            PH.shade(o, 0.95)
    body = K.join([P.done()] + parts, "castle")
    PH.bake([body], os.path.join(TEX, "mask_castle.jpg"), 2048, wide=0.2, edge=0.01, tight=0.03)
    fl = flag_mesh("flag", 0.5, 0.3, m("flag_cloth"))
    fl.location = (kx + 0.01, ky, top + 0.53)
    PH.export_glb(body, "castle", [(fl, body)])


R90 = math.pi / 2


# ------------------------------------------------------------------ the cannon

def cannon():
    P = Pile("bits", 21)
    r = P.rnd
    s = m("stone_wall")
    n = 22
    for i in range(n):                                      # a ring of wedges, flags inside
        B = Matrix.Rotation(TAU * (i + 0.5) / n, 4, "Z")
        P.block((0.2, TAU * 0.8 / n - 0.012, 0.15), (0.79, 0, 0.055), s, base=B, ch=0.016)
    for rr, k in ((0.56, 13), (0.31, 8), (0.09, 3)):
        for i in range(k):
            B = Matrix.Rotation(TAU * (i + 0.3 * k % 1) / k, 4, "Z")
            P.block((0.235, TAU * rr / k - 0.012, 0.12), (rr, 0, 0.05 + r.uniform(-0.006, 0.006)), m("stone_flag"), base=B, ch=0.012)
    disc = PH.turned((0, 0, -0.02), (0, 0, 1), [(0, 0.86), (0.115, 0.86)], m("yard"), segs=32)
    # the shot pile and a powder keg stand on the platform
    balls = []
    for lay, c in enumerate(((-1, 0, 1), (-0.5, 0.5), (0,))):
        for i, u in enumerate(c):
            for v in (c if lay < 2 else (0,)):
                balls.append(K.sphere(0.052, (0.6 + 0.1 * u * 0.98, 0.12 + 0.1 * v * 0.98, 0.155 + 0.075 * lay), m("iron_shot"), segs=14, rings=8))
    keg = PH.turned((-0.62, 0.2, 0.1), (0, 0, 1), [(0, 0.075), (0.03, 0.083), (0.1, 0.092), (0.17, 0.083), (0.2, 0.075), (0.19, 0.068)], m("oak_barrel"), segs=20)
    hoops = [PH.turned((-0.62, 0.2, 0.1 + z), (0, 0, 1), [(0, q), (0.004, q + 0.004), (0.016, q + 0.005), (0.02, q + 0.001)], m("iron_band"), segs=20) for z, q in ((0.022, 0.081), (0.155, 0.083))]
    base_parts = [disc, keg] + balls + hoops
    for o in base_parts:
        PH.shade(o, 0.9)
    base = K.join([P.done()] + base_parts, "cannon")
    # the carriage
    oak, iron = m("oak_beam"), m("iron_band")
    C = []
    for sx in (-1, 1):                                      # stepped cheeks
        poly = [(-0.34, 0.2), (0.42, 0.2), (0.42, 0.29), (0.3, 0.29), (0.3, 0.355), (0.16, 0.355), (0.16, 0.42), (0.0, 0.42), (-0.1, 0.49), (-0.3, 0.49), (-0.34, 0.45)]
        bm = bmesh.new()
        a = [bm.verts.new((sx * 0.115, y, z)) for y, z in poly]
        b = [bm.verts.new((sx * 0.175, y, z)) for y, z in poly]
        bm.faces.new(a); bm.faces.new(b[::-1])
        for i in range(len(poly)):
            j = (i + 1) % len(poly)
            bm.faces.new((a[i], b[i], b[j], a[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("cheek"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("cheek", me); bpy.context.scene.collection.objects.link(o)
        C.append(PH.decal(K.finish(o, oak, 0.008, 2, 30), lambda p, n: (p.y / 0.5 + 0.3, p.z / 0.5)))
        for y in (-0.22, 0.27):                             # trucks with iron tyres
            C.append(PH.decal(PH.turned((sx * 0.19, y, 0.225), (sx, 0, 0), [(0, 0.03), (0, 0.108), (0.006, 0.112), (0.056, 0.112), (0.062, 0.106), (0.062, 0.045), (0.078, 0.042), (0.078, 0.0)], oak, segs=28), lambda p, n: (p.y / 0.4, p.z / 0.4)))
            C.append(PH.turned((sx * 0.198, y, 0.225), (sx, 0, 0), [(0, 0.111), (0.002, 0.121), (0.04, 0.121), (0.042, 0.111)], iron, segs=28))
            C.append(K.cyl(0.02, 0.05, (sx * 0.285, y, 0.225), iron, rot=(0, R90, 0), verts=10, bevel=0.004))
        for y, z in ((-0.26, 0.4), (-0.05, 0.36), (0.2, 0.28)):
            C.extend(PH.nut((sx * 0.175, y, z), (sx, 0, 0), 0.013, iron, segs=10))
        C.append(K.box((0.066, 0.13, 0.012), (sx * 0.145, -0.2, 0.497), iron, bevel=0.003))
    for y, z, hh in ((-0.22, 0.225, 0.05), (0.27, 0.225, 0.05), (-0.27, 0.32, 0.12), (0.12, 0.28, 0.06)):
        C.append(PH.decal(K.box((0.36 if hh < 0.06 else 0.24, 0.06, hh), (0, y, z), oak, bevel=0.005), lambda p, n: (p.y / 0.4 + p.z / 0.4, p.x / 0.5)))
    C.append(PH.decal(K.prism([(-0.09, 0), (0.09, 0), (0.09, 0.05), (-0.09, 0.02)], 0.09, (0, 0.2, 0.325), oak, rot=(R90, 0, R90), bevel=0.004), lambda p, n: (p.x / 0.4, p.y / 0.4)))
    rope = [(0.2, 0.33, 0.33), (0.3, 0.42, 0.2), (0.22, 0.52, 0.14), (0.0, 0.56, 0.135), (-0.22, 0.52, 0.14), (-0.3, 0.42, 0.2), (-0.2, 0.33, 0.33)]
    pts = PH.bend(rope, 6)
    C.append(K.tube(pts, [0.013] * len(pts), m("rope"), verts=8))
    for o in C:
        PH.shade(o, r.uniform(0.82, 1.0))
    car = K.join(C, "carriage")
    # the gun: cast bronze, bands and mouldings
    q, t = Vector((0, 0.36, 0.47)), Vector((0, -math.cos(0.14), math.sin(0.14)))
    prof = [(-0.13, 0.0), (-0.128, 0.022), (-0.11, 0.036), (-0.085, 0.036), (-0.066, 0.022), (-0.05, 0.022), (-0.03, 0.07), (-0.012, 0.098), (0.0, 0.118), (0.012, 0.124), (0.034, 0.124), (0.04, 0.112),
            (0.2, 0.108), (0.205, 0.117), (0.222, 0.119), (0.24, 0.117), (0.245, 0.106), (0.43, 0.096), (0.435, 0.105), (0.45, 0.107), (0.468, 0.105), (0.473, 0.092),
            (0.78, 0.074), (0.784, 0.084), (0.8, 0.085), (0.806, 0.074), (0.86, 0.078), (0.89, 0.094), (0.905, 0.1), (0.925, 0.098), (0.93, 0.088), (0.93, 0.05), (0.86, 0.048), (0.7, 0.048)]
    G = [PH.turned(q, t, prof, m("bronze_gun"), segs=44, smooth=35)]
    tr = q + t * 0.4
    G.append(K.cyl(0.036, 0.35, tr - Vector((0, 0, 0.012)), m("bronze_gun"), rot=(0, R90, 0), verts=20, bevel=0.005))
    for sx in (-1, 1):                                      # lifting handles
        up = Vector((0, math.sin(0.14), math.cos(0.14)))
        a = [q + t * d + up * h + Vector((sx * 0.045, 0, 0)) for d, h in ((0.33, 0.095), (0.345, 0.135), (0.4, 0.15), (0.455, 0.135), (0.47, 0.09))]
        pp = PH.bend(a, 5)
        G.append(K.tube(pp, [0.011] * len(pp), m("bronze_gun"), verts=8))
    G.append(K.cyl(0.012, 0.03, q + t * 0.03 + Vector((0, 0.0, 0.125)), m("iron_band"), verts=10))
    G.append(PH.turned(q + t * 0.927, t, [(0, 0.05), (0.002, 0.0)], m("dark_hole"), segs=20))
    for o in G:
        PH.shade(o, 1.0)
    gun = K.join(G, "gun", pivot=tuple(tr))
    # the carriage turns: its shade must not stay behind on the platform, so each is baked without the other
    for o in (car, gun):
        o.hide_render = True
    PH.bake([base], os.path.join(TEX, "mask_cannon.jpg"), 1024, wide=0.14, edge=0.009, tight=0.028)
    for o in (car, gun):
        o.hide_render = False
    base.hide_render = True
    PH.bake([car, gun], os.path.join(TEX, "mask_carriage.jpg"), 2048, wide=0.18, edge=0.009, tight=0.028)
    base.hide_render = False
    PH.export_glb(base, "cannon", [(car, base), (gun, car)])


# ------------------------------------------------------------------ the fleet

def ship(name, L, masts, guns, seed):
    P = Pile("bits", seed)
    r = P.rnd
    W = L * 0.145 + 0.035                                    # half breadth
    hull, deck, oak = m("hull_plank"), m("deck_plank"), m("oak_spar")
    fb = 0.12 + 0.055 * L                                   # freeboard amidships

    def half(v):                                            # v 0 at the bow, 1 at the stern
        return W * (math.sin(math.pi * min(1.0, 0.03 + v * 0.86) ** 0.62) ** 0.75 if v < 0.55 else 1.0 - 0.3 * ((v - 0.55) / 0.45) ** 2)

    def rail(v):
        z = fb * (1.0 + 0.55 * (2 * v - 0.95) ** 2)
        if v > 0.66: z += fb * 0.42 * min(1, (v - 0.66) / 0.012)
        if v > 0.85: z += fb * 0.36 * min(1, (v - 0.85) / 0.012)
        if v < 0.2: z += fb * 0.3 * min(1, (0.2 - v) / 0.012)
        return z

    def side(v, s):                                         # s 0 at the rail, 1 at the keel
        z = rail(v) + (-0.16 - rail(v)) * s
        wl = max(0.0, min(1.0, (z + 0.16) / 0.26))
        b = (0.0 if v <= 0 else 1.0) * half(v) * (wl ** (0.42 + 0.25 * v)) * (1.0 - 0.13 * max(0, (z - fb * 0.4)) / fb)
        y = L * (v - 0.5) + (0.1 * L * max(0, 0.22 - v) * (-(z / fb)) * 1.4 if v < 0.22 else 0.0)
        return b, y, z

    vs = sorted(set([i / 30 for i in range(31)] + [0.199, 0.2, 0.188, 0.66, 0.672, 0.85, 0.862]))
    ss = [0, 0.06, 0.14, 0.24, 0.36, 0.5, 0.64, 0.78, 0.9, 1.0]
    parts = []
    bm = bmesh.new()
    lay = bm.loops.layers.uv.new("Decal")
    for sx in (-1, 1):
        g = [[bm.verts.new((sx * side(v, s)[0], side(v, s)[1], side(v, s)[2])) for s in ss] for v in vs]
        for i in range(len(vs) - 1):
            for j in range(len(ss) - 1):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                f = bm.faces.new([g[a][b] for a, b in q])
                for l, (a, b) in zip(f.loops, q):
                    l[lay].uv = (side(vs[a], ss[b])[2] / 0.34, vs[a] * L / 0.7 + sx * 0.23)
        # the inside of the bulwark
        h2 = [[bm.verts.new((sx * max(0.0, side(v, 0)[0] - 0.012), side(v, 0)[1], side(v, 0)[2] - d)) for d in (0.0, 0.07)] for v in vs]
        for i in range(len(vs) - 1):
            for a, b in ((g[i][0], g[i + 1][0]),):
                f = bm.faces.new((a, h2[i][0], h2[i + 1][0], b))
            f = bm.faces.new((h2[i][0], h2[i][1], h2[i + 1][1], h2[i + 1][0]))
            for l in f.loops:
                l[lay].uv = (l.vert.co.z / 0.34, l.vert.co.y / 0.7)
        if sx < 0: left = g
        else: right = g
    for j in range(len(ss) - 1):                             # the transom
        f = bm.faces.new((left[-1][j], right[-1][j], right[-1][j + 1], left[-1][j + 1]))
        for l in f.loops:
            l[lay].uv = (l.vert.co.z / 0.34, l.vert.co.x / 0.7)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("hull"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("hull", me); bpy.context.scene.collection.objects.link(o)
    wide = [p for p in o.data.polygons if abs(p.normal.x) > 0.6 and abs(p.center.x) > W * 0.5 and p.center.z < fb * 0.4]
    if sum(p.normal.x * p.center.x for p in wide) < 0:       # a closed shell: make sure that it faces outwards
        o.data.flip_normals()
    parts.append(PH.shade(K.finish(o, hull, smooth=28), 0.85))

    # decks, stepped with the rail
    def deck_run(v0, v1, drop):
        bm = bmesh.new()
        lay = bm.loops.layers.uv.new("Decal")
        n = 10
        rows = []
        for i in range(n + 1):
            v = v0 + (v1 - v0) * i / n
            b, y, z = side(v, 0.0)
            z = side((v0 + v1) / 2 if v1 - v0 < 0.3 else v, 0.0)[2] - drop
            rows.append([bm.verts.new((sx * max(0.001, b - 0.008), y, z)) for sx in (-1, 1)])
        for a, b in zip(rows, rows[1:]):
            f = bm.faces.new((a[0], a[1], b[1], b[0]))
            for l in f.loops:
                l[lay].uv = (l.vert.co.x / 0.4, l.vert.co.y / 0.7)
        for e in (rows[0], rows[-1]):                       # the bulkhead down to the next deck
            d = [bm.verts.new(v.co - Vector((0, 0, fb * 0.5))) for v in e]
            f = bm.faces.new((e[0], e[1], d[1], d[0]))
            for l in f.loops:
                l[lay].uv = (l.vert.co.x / 0.4, l.vert.co.z / 0.5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("deck"); bm.to_mesh(me); bm.free()
        o = bpy.data.objects.new("deck", me); bpy.context.scene.collection.objects.link(o)
        if o.data.polygons[0].normal.z < 0:
            o.data.flip_normals()
        parts.append(PH.shade(K.finish(o, deck, smooth=0), 0.95))
    deck_run(0.03, 0.201, 0.035)
    deck_run(0.199, 0.673, 0.055)
    deck_run(0.671, 0.863, 0.045)
    deck_run(0.861, 1.0, 0.045)

    # wales, rail caps and the painted strake: strips that follow the side
    def strake(s0, s1, out, mat, tone, v0=0.0, v1=1.0):
        for sx in (-1, 1):
            bm = bmesh.new()
            pv = None
            for v in [x for x in vs if v0 <= x <= v1]:
                a, b = side(v, s0), side(v, s1)
                ring = [bm.verts.new((sx * (a[0] - 0.004), a[1], a[2])), bm.verts.new((sx * (a[0] + out), a[1], a[2])), bm.verts.new((sx * (b[0] + out), b[1], b[2])), bm.verts.new((sx * (b[0] - 0.004), b[1], b[2]))]
                if pv:
                    for i in range(3):
                        bm.faces.new((pv[i], pv[i + 1], ring[i + 1], ring[i]))
                pv = ring
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new("strake"); bm.to_mesh(me); bm.free()
            o = bpy.data.objects.new("strake", me); bpy.context.scene.collection.objects.link(o)
            f0 = o.data.polygons[len(o.data.polygons) // 2]
            K.finish(o, mat, smooth=30)
            mid = [p for p in o.data.polygons if abs(p.normal.x) > 0.5]
            if mid and mid[len(mid) // 2].normal.x * sx < 0:
                o.data.flip_normals()
            parts.append(PH.shade(PH.decal(o, lambda p, n: (p.z / 0.3, p.y / 0.7)), tone))
    strake(0.0, 0.035, 0.012, oak, 0.75)
    strake(0.17, 0.27, 0.004, m("paint_strake"), 1.0, 0.04)
    strake(0.3, 0.335, 0.01, m("hull_wale"), 0.7)
    strake(0.43, 0.465, 0.01, m("hull_wale"), 0.7)

    # guns run out through their ports, lids up
    for sx in (-1, 1):
        for k in range(guns):
            v = 0.27 + 0.42 * k / max(1, guns - 1) if guns > 1 else 0.45
            b, y, z = side(v, 0.225)
            z = fb * 0.72
            s = (rail(v) - z) / (rail(v) + 0.16)
            b = side(v, s)[0]
            P.block((0.012, 0.05, 0.045), (sx * (b + 0.002), y, z), m("dark_hole"), ch=0.002, jit=0)
            P.block((0.045, 0.054, 0.008), (sx * (b + 0.022), y, z + 0.034), m("paint_strake"), rot=(0, sx * 0.35, 0), ch=0.002, jit=0.001, tone=0.8)
            parts.append(PH.shade(K.cyl(0.011, 0.06, (sx * (b + 0.02), y, z), m("iron_band"), rot=(0, R90, 0), verts=10, bevel=0.002), 0.8))
    # stern: gallery, windows, lanterns; the beakhead and bowsprit
    zt = rail(1.0)
    ty = L * 0.5
    for row, z in enumerate((zt * 0.52, zt * 0.76)):
        for k in range(4 if L > 1.4 else 3):
            nn = 4 if L > 1.4 else 3
            x = (k - (nn - 1) / 2) * W * 1.1 / nn
            P.block((W * 0.19, 0.012, zt * 0.13), (x, ty + 0.003, z), m("glass_stern"), ch=0.002, jit=0)
            P.block((W * 0.03, 0.018, zt * 0.16), (x + W * 0.55 / nn, ty + 0.004, z), m("gilt"), ch=0.003, jit=0.001)
        P.block((W * 1.36, 0.03, 0.014), (0, ty + 0.008, z - zt * 0.095), m("gilt"), ch=0.004, jit=0.001)
    P.block((W * 1.2, 0.02, 0.02), (0, ty + 0.004, zt + 0.004), m("gilt"), ch=0.006, jit=0.001)
    for sx in ((-1, 1) if L > 1.4 else (0,)):
        parts.append(PH.shade(PH.turned((sx * W * 0.5, ty - 0.01, zt), (0, 0, 1), [(0, 0.004), (0.05, 0.004), (0.052, 0.014), (0.056, 0.019), (0.09, 0.022), (0.094, 0.026), (0.112, 0.006), (0.12, 0.0)], m("gilt"), segs=10), 1.0))
    zb = rail(0.0)
    parts.append(PH.shade(K.rod((0, -L * 0.44, zb * 0.9), (0, -L * 0.5 - L * 0.24, zb * 0.9 + L * 0.13), 0.016 + 0.004 * L, oak, r2=0.008, verts=10), 0.85))
    beak = PH.bend([(0, -L * 0.47, zb * 0.35), (0, -L * 0.54, zb * 0.45), (0, -L * 0.6, zb * 0.75), (0, -L * 0.585, zb * 0.98)], 5)
    parts.append(PH.shade(K.tube(beak, [0.022 - 0.012 * i / len(beak) for i in range(len(beak))], m("hull_wale"), verts=8), 0.8))
    parts.append(PH.shade(K.sphere(0.02, beak[-1], m("gilt"), segs=10, rings=7), 1.0))
    # hatches, boats, deck clutter
    zd = side(0.45, 0)[2] - 0.055
    P.block((W * 0.7, L * 0.09, 0.02), (0, -L * 0.02, zd + 0.01), m("hull_wale"), ch=0.004)
    if L > 1.4:
        for i in range(3):
            P.block((W * 0.5, 0.02, 0.03), (0, L * (0.08 + 0.02 * i), zd + 0.02), oak, ch=0.006)

    # masts, yards, sails, rigging
    sail_objs = []

    def rope(a, b, q=0.0032):
        parts.append(PH.shade(K.rod(a, b, q, m("rope_tar"), verts=4), 0.7))

    spots = {1: [0.47], 2: [0.34, 0.68], 3: [0.24, 0.5, 0.79]}[masts]
    tops = []
    for i, v in enumerate(spots):
        y = L * (v - 0.5)
        z0 = side(v, 0)[2] - 0.06
        main = (masts == 1) or (i == (0 if masts == 2 else 1))
        H = (0.62 + 0.42 * L) * (1.0 if main else 0.84) + (0.08 if masts == 1 else 0)
        rk = 0.02 * L * (i - 0.5)
        at = lambda t: Vector((0, y + rk * t, z0 + H * t))
        parts.append(PH.shade(K.rod(at(0), at(0.6), 0.017 + 0.005 * L, oak, r2=0.013 + 0.003 * L, verts=12), 0.9))
        parts.append(PH.shade(K.rod(at(0.56), at(1.0), 0.012 + 0.002 * L, oak, r2=0.006, verts=10), 0.95))
        parts.append(PH.shade(PH.turned(at(0.565), (0, 0, 1), [(0, 0.02), (0.014, 0.045 + 0.012 * L), (0.022, 0.048 + 0.012 * L), (0.03, 0.045 + 0.012 * L), (0.03, 0.02)], oak, segs=16), 0.8))
        tops.append(at(1.0))
        bw = W * 2.55 * (1.0 if main else 0.82)             # half length of the lower yard... full span is twice this /2
        for lo, hi, wl, wh in ((0.2, 0.54, bw * 0.5, bw * 0.5), (0.6, 0.9, bw * 0.47, bw * 0.36)):
            f = Vector((0, -0.028, 0))
            zc = at(hi) + f
            parts.append(PH.shade(K.rod(zc - Vector((wh * 1.12, 0, 0)), zc, 0.005, oak, r2=0.011, verts=8), 0.8))
            parts.append(PH.shade(K.rod(zc, zc + Vector((wh * 1.12, 0, 0)), 0.011, oak, r2=0.005, verts=8), 0.8))
            # the sail: hung from the yard, bellied by the wind, its foot arched
            bm = bmesh.new()
            lay = bm.loops.layers.uv.new("Decal")
            col = bm.loops.layers.color.new("Shade")
            nx, nz = 12, 9
            sh = (hi - lo) * H - 0.012
            grid = []
            for a in range(nx + 1):
                u = a / nx * 2 - 1
                c = []
                for b in range(nz + 1):
                    t = b / nz                              # 0 at the yard
                    w = wh + (wl - wh) * t
                    belly = 0.3 * sh * math.sin(math.pi * min(1.0, 0.08 + t * 0.8)) * (1 - 0.72 * u * u) + 0.012 * math.sin(u * 9 + t * 4)
                    z = -0.012 - sh * t + 0.13 * sh * t ** 3 * (1 - u * u)
                    c.append(bm.verts.new(zc + Vector((u * w, -belly - 0.004, z))))
                grid.append(c)
            for a in range(nx):
                for b in range(nz):
                    q = [(a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1)]
                    fc = bm.faces.new([grid[i2][j2] for i2, j2 in q])
                    red = main and hi < 0.6 and a in (2, 3, 8, 9)
                    fc.material_index = 1 if red else 0
                    for l, (i2, j2) in zip(fc.loops, q):
                        l[lay].uv = (i2 / nx * wh * 2 / 0.13, j2 / nz * sh / 0.13)
                        k = 0.9 - 0.1 * abs(i2 / nx * 2 - 1) - (0.1 if j2 == 0 else 0) + r.uniform(-0.03, 0.03)
                        l[col] = (k, k, k, 1)
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new("sail"); bm.to_mesh(me); bm.free()
            o = bpy.data.objects.new("sail", me); bpy.context.scene.collection.objects.link(o)
            me.materials.append(m("sail_cloth")); me.materials.append(m("sail_red"))
            K.select(o)
            sd = o.modifiers.new("s", "SOLIDIFY"); sd.thickness = 0.004; sd.offset = 0
            bpy.ops.object.modifier_apply(modifier=sd.name)
            bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
            sail_objs.append(o)
            for sx in (-1, 1):                              # sheets and braces
                rope(zc + Vector((sx * wl, -0.02, -sh)), at(lo) + Vector((sx * W * 0.8, 0.06, -(at(lo).z - rail(v)) if lo < 0.3 else 0)))
                rope(zc + Vector((sx * wh * 1.05, 0, 0)), at(min(1.0, hi + 0.1)))
        for sx in (-1, 1):                                  # shrouds and ratlines
            b = side(v, 0)
            feet = [Vector((sx * (side(v + dv, 0)[0] + 0.01), L * (v + dv - 0.5), side(v + dv, 0)[2])) for dv in (0.0, 0.035, 0.07)]
            hd = at(0.56)
            for ft in feet:
                rope(ft, hd)
            for k in range(1, 8):
                t = k / 9
                rope(feet[0].lerp(hd, t), feet[-1].lerp(hd, t), 0.0024)
            rope(Vector((sx * side(min(0.99, v + 0.12), 0)[0], L * (min(0.99, v + 0.12) - 0.5), side(min(0.99, v + 0.12), 0)[2])), at(0.97))
    # stays and the jib
    tip = Vector((0, -L * 0.5 - L * 0.22, zb * 0.9 + L * 0.12))
    rope(tip, tops[0]); rope(tip.lerp(Vector((0, -L * 0.44, zb)), 0.5), tops[0].lerp(Vector((0, tops[0].y, 0)), 0.44))
    for a, b in zip(tops, tops[1:]):
        rope(a, b.lerp(Vector((0, b.y, 0)), 0.4))
    a, b, c = tip.lerp(tops[0], 0.08), tip.lerp(tops[0], 0.72), Vector((0.02, tops[0].y - 0.06 * L, zb + 0.16))
    bm = bmesh.new()
    n = 8
    lay = bm.loops.layers.uv.new("Decal")
    g = {}
    for i in range(n + 1):
        for j in range(n + 1 - i):
            u, w = i / n, j / n
            p = a * (1 - u - w) + b * u + c * w
            p.x += 0.12 * L * (u * w * 3 + (1 - u - w) * w * 1.6)
            g[i, j] = bm.verts.new(p)
    for i in range(n):
        for j in range(n - i):
            fs = [(g[i, j], g[i + 1, j], g[i, j + 1])]
            if j < n - i - 1:
                fs.append((g[i + 1, j], g[i + 1, j + 1], g[i, j + 1]))
            for f in fs:
                ff = bm.faces.new(f)
                for l in ff.loops:
                    l[lay].uv = (l.vert.co.y / 0.13, l.vert.co.z / 0.13)
    me = bpy.data.meshes.new("jib"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("jib", me); bpy.context.scene.collection.objects.link(o)
    K.finish(o, m("sail_cloth"), smooth=0)
    K.select(o)
    sd = o.modifiers.new("s", "SOLIDIFY"); sd.thickness = 0.004; sd.offset = 0
    bpy.ops.object.modifier_apply(modifier=sd.name)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(50))
    sail_objs.append(PH.shade(o, 0.88))

    for o in parts:
        if not o.data.color_attributes.get("Shade"):
            PH.shade(o, 0.9)
    body = K.join([P.done()] + parts, name)
    sails = K.join(sail_objs, "sails")
    PH.bake([sails], "", dry=True)
    PH.bake([body], os.path.join(TEX, "mask_" + name + ".jpg"), 2048, wide=0.12, edge=0.008, tight=0.025)
    pn = flag_mesh("pennant", 0.2 + 0.1 * L, 0.075, m("flag_enemy"), nx=16, nz=3, taper=0.75)
    top = max(tops, key=lambda p: p.z)
    pn.location = top + Vector((0, 0, 0.0))
    PH.export_glb(body, name, [(sails, body), (pn, body)])


def ball():
    o = K.sphere(0.13, (0, 0, 0), m("iron_shot"), segs=20, rings=12)
    PH.shade(o, 1.0)
    PH.bake([o], "", dry=True)
    PH.export_glb(o, "ball")


def tuft():
    """A pinch of static grass: thin blades leaning out from a point."""
    rnd = random.Random(7)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    for k in range(34):
        a, d = rnd.uniform(0, TAU), 0.24 * rnd.random() ** 0.6
        p = Vector((d * math.cos(a), d * math.sin(a), 0))
        b = rnd.uniform(0, TAU)
        lean = Vector((math.cos(a), math.sin(a), 0)) * rnd.uniform(0.0, 0.05) + Vector((math.cos(b), math.sin(b), 0)) * 0.025
        side = Vector((-math.sin(b), math.cos(b), 0)) * 0.0042
        h = rnd.uniform(0.04, 0.095)
        q = [p - side, p + side, p + side * 0.7 + lean * 0.4 + Vector((0, 0, h * 0.6)), p - side * 0.7 + lean * 0.4 + Vector((0, 0, h * 0.6)), p + lean + Vector((0, 0, h))]
        v = [bm.verts.new(x) for x in q]
        for idx in ((0, 1, 2, 3), (3, 2, 4)):
            f = bm.faces.new([v[i] for i in idx])
            for l, i in zip(f.loops, idx):
                l[uv].uv = (0.5, (0, 0, 0.6, 0.6, 1)[i])
    me = bpy.data.meshes.new("tuft"); bm.to_mesh(me); bm.free()
    me.materials.append(m("grass_fibre"))
    o = bpy.data.objects.new("tuft", me)
    bpy.context.scene.collection.objects.link(o)
    PH.export_glb(o, "tuft")


JOBS = {
    "wall_quoin": wall_quoin,
    "tuft": tuft,
    "wall_top": wall_top,
    "wall_face_a": lambda: wall_face("wall_face_a", 1),
    "wall_face_b": lambda: wall_face("wall_face_b", 2),
    "wall_face_c": lambda: wall_face("wall_face_c", 3),
    "rubble_a": lambda: rubble("rubble_a", 5),
    "rubble_b": lambda: rubble("rubble_b", 6),
    "ball": ball,
    "castle": castle,
    "cannon": cannon,
    "ship_small": lambda: ship("ship_small", 1.35, 1, 3, 31),
    "ship_medium": lambda: ship("ship_medium", 1.8, 2, 5, 32),
    "ship_large": lambda: ship("ship_large", 2.35, 3, 7, 33),
}

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    K.OUT, TEX = a[0], a[1]
    K.reset()
    K.MATS.clear()
    for k, fn in JOBS.items():
        if len(a) < 3 or k in a[2:]:
            K.MATS.clear()
            K.reset()
            fn()
