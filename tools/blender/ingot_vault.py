"""Ingot Run's building, piece by piece (1 unit = one cell of the grid, 1.55 m to the eye; Blender z is up, -y faces the player):
  brick_0..2, half_0..1   worn hand-made bricks, 1/3 (1/6) of a cell long and 1/6 high, laid one by one by view3d/ingot_walls.gd
  plain, plain_half       the same for the rows behind
  ladder, ladder_exit     one cell of ladder: two rails and four rungs (timber; polished brass for the way out)
  pipe, clamp             one cell of the iron pipe to hang from; what holds its ends to the wall
  ingot, stack            a cast bar of bullion, stamped; six of them piled
  block                   a dressed block of granite, what cannot be dug
  pot                     what crowns a chimney
  safe, vault, window     a strongbox, the round door of the vault, an iron window
Deterministic; output CC BY-SA 4.0; provenance: this script.
Run: blender -b --factory-startup -P tools/blender/ingot_vault.py -- <art dir> [name ...]"""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector, noise

OUT = sys.argv[sys.argv.index("--") + 1]
WANT = sys.argv[sys.argv.index("--") + 2:]
os.makedirs(OUT + "/models", exist_ok=True)
TAU = math.tau


def mat(n):
    m = bpy.data.materials.get(n) or bpy.data.materials.new(n)
    m.use_nodes = True
    return m


def obj(bm, name, material, smooth=40, bevel=0.0, segs=2):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(material))
    bpy.context.view_layer.objects.active = o
    for q in bpy.context.selected_objects:
        q.select_set(False)
    o.select_set(True)
    if bevel:
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = segs; m.limit_method = "ANGLE"; m.angle_limit = math.radians(30); m.harden_normals = False
        bpy.ops.object.modifier_apply(modifier="b")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(smooth))
    return o


def box(size, at, material, bevel=0.006, rot=(0, 0, 0), segs=2):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    R = Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
    bm.transform(Matrix.Translation(at) @ R @ Matrix.Diagonal((*size, 1)))
    return obj(bm, "box", material, 40, bevel, segs)


def turn(p, axis, prof, material, segs=32, smooth=40):
    """A turned part: prof = (along, radius) from p along the axis."""
    q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
    bm = bmesh.new(); rings = []
    for z, r in prof:
        rings.append([bm.verts.new(Vector(p) + q @ Vector((r * math.cos(TAU * i / segs), r * math.sin(TAU * i / segs), z))) for i in range(segs if r > 1e-6 else 1)])
    for a, b in zip(rings, rings[1:]):
        for i in range(segs):
            f = []
            for v in (a[i % len(a)], a[(i + 1) % len(a)], b[(i + 1) % len(b)], b[i % len(b)]):
                if v not in f: f.append(v)
            if len(f) > 2: bm.faces.new(f)
    for r in (rings[0], rings[-1]):
        if len(r) > 1: bm.faces.new(r)
    return obj(bm, "turn", material, smooth)


def rod(a, b, r, material, segs=14, ch=None):
    a, b = Vector(a), Vector(b); L = (b - a).length; c = r * 0.2 if ch is None else ch
    return turn(a, b - a, [(0, r - c), (c, r), (L - c, r), (L, r - c)], material, segs)


def ring(at, axis, R, r, material, segs=32, side=10):
    q = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized())
    bm = bmesh.new()
    vs = [[bm.verts.new(Vector(at) + q @ Vector(((R + r * math.cos(TAU * j / side)) * math.cos(TAU * i / segs), (R + r * math.cos(TAU * j / side)) * math.sin(TAU * i / segs), r * math.sin(TAU * j / side)))) for j in range(side)] for i in range(segs)]
    for i in range(segs):
        for j in range(side):
            bm.faces.new((vs[i][j], vs[(i + 1) % segs][j], vs[(i + 1) % segs][(j + 1) % side], vs[i][(j + 1) % side]))
    return obj(bm, "ring", material, 60)


def grainy(o, along=2):
    """UV2 for timber: the grain runs along the part's length (metres), each part from its own place in the photograph."""
    rnd = random.Random(hash(tuple(round(c, 3) for c in o.data.vertices[0].co)) & 0xffff)
    a, b = rnd.random() * 3, rnd.random() * 3
    for n in ("UVMap", "Grain"):
        if n not in o.data.uv_layers: o.data.uv_layers.new(name=n)
    uv = o.data.uv_layers["Grain"].data
    other = [i for i in range(3) if i != along]
    for f in o.data.polygons:
        n = f.normal; k = other[0] if abs(n[other[0]]) < abs(n[other[1]]) else other[1]
        if abs(n[along]) > 0.7: k = other[0]
        for l in f.loop_indices:
            p = o.data.vertices[o.data.loops[l].vertex_index].co
            uv[l].uv = (p[k] * 1.55 + a, (p[along] if abs(n[along]) < 0.7 else p[other[1]]) * 1.55 + b)
    return o


def rough(o, amp, scale, seed=0.0, keep=None):
    off = Vector((seed * 3.1, seed * 7.7, seed))
    for v in o.data.vertices:
        if keep is None or keep(v.co):
            v.co += v.normal * noise.noise(v.co * scale + off) * amp
    return o


def save(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        for n in ("UVMap", "Grain"):
            if n not in o.data.uv_layers: o.data.uv_layers.new(name=n)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active; o.name = o.data.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "models", name + ".glb"), export_format="GLB", use_selection=True, export_yup=True, export_image_format="NONE")
    print("PIECE %s: %d triangles, %s" % (name, sum(len(p.vertices) - 2 for p in o.data.polygons), [round(a, 3) for a in o.dimensions]))
    bpy.data.objects.remove(o)


# ---------------------------------------------------------------- bricks
def brick(name, length, seed):
    rnd = random.Random(seed)
    w, h, d = length - 0.013, 1 / 6 - 0.014, 0.24
    r = 0.011
    nx = 6 if length > 0.2 else 4
    xs = [-w / 2, -w / 2 + r] + [-w / 2 + r + (w - 2 * r) * (i + 1) / (nx - 1) for i in range(nx - 2)] + [w / 2 - r, w / 2]
    zs = [-h / 2, -h / 2 + r, 0.0, h / 2 - r, h / 2]
    ys = [-d / 2, -d / 2 + r, 0.0, d / 2 - r, d / 2]
    bm = bmesh.new(); grid = {}
    uv = bm.loops.layers.uv.new("UVMap")
    I, J, K = len(xs) - 1, len(zs) - 1, len(ys) - 1
    def v(i, j, k):
        if (i, j, k) not in grid: grid[i, j, k] = bm.verts.new((xs[i], ys[k], zs[j]))
        return grid[i, j, k]
    def face(q, flat):
        f = bm.faces.new([v(*c) for c in q])
        for l in f.loops: l[uv].uv = flat(l.vert.co)
    front = lambda p: (p.x / w + 0.5, p.z / h + 0.5)
    top = lambda p: (p.x / w + 0.5, (p.y + d / 2) / d * 0.9 + 0.05)
    side = lambda p: ((p.y + d / 2) / d * 0.9 + 0.05, p.z / h + 0.5)
    for i in range(I):
        for j in range(J):
            face(((i, j, 0), (i + 1, j, 0), (i + 1, j + 1, 0), (i, j + 1, 0)), front)
            face(((i, j, K), (i, j + 1, K), (i + 1, j + 1, K), (i + 1, j, K)), front)
        for k in range(K):
            face(((i, J, k), (i + 1, J, k), (i + 1, J, k + 1), (i, J, k + 1)), top)
            face(((i, 0, k + 1), (i + 1, 0, k + 1), (i + 1, 0, k), (i, 0, k)), top)
    for j in range(J):
        for k in range(K):
            face(((I, j, k), (I, j, k + 1), (I, j + 1, k + 1), (I, j + 1, k)), side)
            face(((0, j, k + 1), (0, j, k), (0, j + 1, k), (0, j + 1, k + 1)), side)
    off = Vector([rnd.uniform(0, 90) for _ in range(3)])
    for (i, j, k), q in grid.items():
        p = q.co.copy()
        n = (i in (0, I)) + (j in (0, J)) + (k in (0, K))
        if n >= 2:
            s = r * (0.5 + 0.35 * noise.noise(p * 14 + off)) + 0.06 * max(0.0, noise.noise(p * 8 + off * 2) - 0.22)
            if i in (0, I): q.co.x -= math.copysign(s, p.x) * 0.7
            if j in (0, J): q.co.z -= math.copysign(s, p.z) * 0.7
            if k in (0, K): q.co.y -= math.copysign(s, p.y) * 0.7
        q.co += Vector([noise.noise(p * 9 + off + Vector((a * 5.0, 0, 0))) for a in range(3)]) * 0.0045
    save([obj(bm, name, "brick", 50)], name)


def plain(name, length):
    """The same brick for the rows further back: six faces, its edges only drawn."""
    w, h, d = length - 0.013, 1 / 6 - 0.014, 0.24
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0); uv = bm.loops.layers.uv.new("UVMap")
    bm.normal_update()
    for f in bm.faces:
        for l in f.loops:
            p, n = l.vert.co, f.normal
            l[uv].uv = (p.x + 0.5, p.z + 0.5) if abs(n.y) > 0.5 else (p.x + 0.5, (p.y + 0.5) * 0.9 + 0.05) if abs(n.z) > 0.5 else ((p.y + 0.5) * 0.9 + 0.05, p.z + 0.5)
    bm.transform(Matrix.Diagonal((w, d, h, 1)))
    save([obj(bm, name, "brick", 20, 0.007, 1)], name)


# ---------------------------------------------------------------- what is climbed
def ladder():
    out = []
    for s in (-1, 1):
        o = box((0.055, 0.075, 1.0), (s * 0.29, 0, 0), "timber", 0.007)
        out.append(grainy(o, 2))
    for i in range(4):
        z = -0.375 + 0.25 * i
        o = turn((-0.315, 0, z), (1, 0, 0), [(0, 0.017), (0.02, 0.022), (0.3, 0.0215 - 0.003), (0.33, 0.0215 - 0.003), (0.61, 0.022), (0.63, 0.017)], "timber", 12)      # trodden thin in the middle
        out.append(grainy(o, 0))
        for s in (-1, 1):
            out.append(turn((s * 0.317, 0, z), (s, 0, 0), [(0, 0.013), (0.004, 0.013), (0.007, 0.006)], "iron", 8))
    save(out, "ladder")


def ladder_exit():
    out = []
    for s in (-1, 1):
        out.append(rod((s * 0.28, 0, -0.5), (s * 0.28, 0, 0.5), 0.03, "brass", 20, 0.0))
        out.append(turn((s * 0.28, 0, -0.03), (0, 0, 1), [(0, 0.03), (0.004, 0.038), (0.056, 0.038), (0.06, 0.03)], "brass", 20))
    for i in range(4):
        z = -0.375 + 0.25 * i
        out.append(rod((-0.28, 0, z), (0.28, 0, z), 0.018, "brass", 14, 0.0))
        for s in (-1, 1):
            out.append(turn((s * 0.252, 0, z), (-s, 0, 0), [(0, 0.03), (0.012, 0.027), (0.018, 0.019)], "brass", 14))
    save(out, "ladder_exit")


def pipe():
    save([rod((-0.5, 0, 0), (0.5, 0, 0), 0.034, "iron", 18, 0.0), turn((0.44, 0, 0), (1, 0, 0), [(0, 0.034), (0.003, 0.045), (0.02, 0.047), (0.1, 0.047), (0.117, 0.045), (0.12, 0.034)], "iron", 18)], "pipe")


def clamp():
    """Holds a pipe to the wall behind: a split collar on an arm, a flange with four bolts."""
    out = [turn((-0.035, 0, 0), (1, 0, 0), [(0, 0.036), (0.002, 0.05), (0.068, 0.05), (0.07, 0.036)], "iron", 20), rod((0, 0.045, 0), (0, 1.18, 0), 0.026, "iron", 14),
           turn((0, 1.16, 0), (0, 1, 0), [(0, 0.03), (0.0, 0.085), (0.008, 0.09), (0.03, 0.09)], "iron", 24), box((0.05, 0.02, 0.04), (0, -0.005, 0.058), "iron", 0.004)]
    for a in range(4):
        q = TAU * (a + 0.5) / 4
        out.append(turn((0.062 * math.cos(q), 1.16, 0.062 * math.sin(q)), (0, -1, 0), [(0, 0.014), (0.012, 0.014), (0.015, 0.01)], "iron", 6, 20))
    out.append(turn((0, -0.005, 0.078), (0, 0, 1), [(0, 0.012), (0.012, 0.012), (0.015, 0.008)], "iron", 6, 20))
    save(out, "clamp")


# ---------------------------------------------------------------- the gold
def bar(at=(0, 0, 0), yaw=0.0, seed=0, stamped=True):
    """A cast bar: sloping sides, soft edges, a sunk top where the metal shrank."""
    L, W, H, k = 0.40, 0.15, 0.085, 0.022
    bm = bmesh.new(); nx, ny = 12, 6
    top, bot = {}, {}
    def sq(u, n=5.0): return math.copysign(abs(u), u)
    for i in range(nx + 1):
        for j in range(ny + 1):
            u, v = 2 * i / nx - 1, 2 * j / ny - 1
            e = max(abs(u) ** 7, abs(v) ** 5)
            x, y = u * (L / 2 - k), v * (W / 2 - k)
            sink = 0.0065 * (1 - max(abs(u) ** 4, abs(v) ** 4)) + 0.0012 * noise.noise(Vector((x * 30, y * 30, seed)))
            top[i, j] = bm.verts.new((x, y, H - sink - 0.004 * e))
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((top[i, j], top[i + 1, j], top[i + 1, j + 1], top[i, j + 1]))
    rim = [top[i, 0] for i in range(nx)] + [top[nx, j] for j in range(ny)] + [top[i, ny] for i in range(nx, 0, -1)] + [top[0, j] for j in range(ny, 0, -1)]
    last = rim
    for t in (0.06, 0.35, 0.7, 0.95, 1.0):
        ringv = []
        for q in rim:
            sx, sy = q.co.x / (L / 2 - k), q.co.y / (W / 2 - k)
            g = k * t if t < 1 else k * 0.95 - 0.004
            p = Vector((q.co.x + sx * g * 1.0, q.co.y + sy * g, (H - 0.004) * (1 - t) if t < 1 else 0.0))
            p += Vector((sx, sy, 0)) * 0.0012 * noise.noise(p * 40 + Vector((0, 0, seed)))
            ringv.append(bm.verts.new(p))
        for i in range(len(rim)):
            bm.faces.new((last[i], last[(i + 1) % len(rim)], ringv[(i + 1) % len(rim)], ringv[i]))
        last = ringv
    bm.faces.new(last)
    out = [obj(bm, "bar", "gold", 55)]
    if stamped:
        for text, size, x, y in (("SC", 0.05, -0.115, 0.0), ("FINE GOLD", 0.03, 0.045, 0.018), ("999.9", 0.03, 0.045, -0.022)):
            bpy.ops.object.text_add(location=(x, y, H - 0.0062)); t = bpy.context.object
            t.data.body = text; t.data.size = size; t.data.extrude = 0.0022; t.data.align_x = "CENTER"; t.data.align_y = "CENTER"; t.data.bevel_depth = 0.0006; t.data.resolution_u = 1; t.data.bevel_resolution = 0
            bpy.ops.object.convert(target="MESH"); t = bpy.context.object; t.data.materials.clear(); t.data.materials.append(mat("gold")); out.append(t)
    M = Matrix.Translation(at) @ Matrix.Rotation(yaw, 4, "Z")
    for o in out: o.data.transform(o.matrix_world); o.matrix_world = Matrix(); o.data.transform(M)
    return out


def stack():
    out = []
    H = 0.081
    for x, y, z, a, s in ((-0.005, -0.165, 0, 0.02, 1), (0.0, 0.0, 0, -0.03, 2), (0.01, 0.162, 0, 0.015, 3), (0.012, -0.088, 1, -0.05, 4), (-0.012, 0.078, 1, 0.06, 5), (0.01, -0.01, 2, 0.17, 6)):
        out += bar((x, y, z * H), a, s, s > 3)
    save(out, "stack")


def block(name, seed):
    """Granite, the face hammered and the edges drafted."""
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
    bm.transform(Matrix.Diagonal((0.986, 0.986, 0.986, 1)))
    o = obj(bm, name, "granite", 60, 0.022, 3)
    m = o.modifiers.new("s", "SUBSURF"); m.subdivision_type = "SIMPLE"; m.levels = 3
    bpy.ops.object.modifier_apply(modifier="s")
    off = Vector((seed * 9.0, 2.0, 5.0))
    for v in o.data.vertices:
        p = v.co.copy()
        a = sorted((abs(p.x), abs(p.y), abs(p.z)))
        inner = max(0.0, min(1.0, (0.43 - a[1]) / 0.05))
        v.co += v.normal * (0.016 * inner * (0.6 + noise.noise(p * 5 + off)) + 0.006 * noise.noise(p * 14 + off))
        v.co -= Vector([math.copysign(1, c) if abs(c) > 0.42 else 0 for c in p]) * 0.05 * max(0, noise.noise(p * 4 + off * 2) - 0.3) * (a[1] > 0.42)
    save([o], name)


# ---------------------------------------------------------------- the rooms
def safe():
    """A strongbox of the old kind: 0.78 wide, 1.02 high, its foot on z = 0, its door toward the player."""
    out = [box((0.78, 0.6, 0.98), (0, 0, 0.53), "enamel", 0.022, segs=4)]
    for x in (-0.33, 0.33):
        for y in (-0.22, 0.22):
            out.append(turn((x, y, 0), (0, 0, 1), [(0, 0.03), (0.03, 0.036), (0.05, 0.02)], "iron", 16))
    out.append(box((0.64, 0.035, 0.84), (0, -0.305, 0.53), "enamel", 0.012, segs=3))
    out.append(box((0.54, 0.014, 0.74), (0, -0.325, 0.53), "enamel", 0.006))
    for z in (0.26, 0.80):
        out.append(rod((-0.345, -0.315, z - 0.055), (-0.345, -0.315, z + 0.055), 0.024, "brass", 16))
        for d in (-0.063, 0.063):
            out.append(turn((-0.345, -0.315, z + d), (0, 0, math.copysign(1, d)), [(0, 0.02), (0.01, 0.022), (0.022, 0.008), (0.024, 0)], "brass", 16))
    c = (0.03, -0.33, 0.56)
    out.append(turn(c, (0, -1, 0), [(0, 0.075), (0.006, 0.075), (0.012, 0.055), (0.03, 0.03), (0.06, 0.026)], "brass", 32))
    for a in range(5):
        q = TAU * a / 5 + 0.3
        e = (c[0] + 0.13 * math.cos(q), c[1] - 0.05, c[2] + 0.13 * math.sin(q))
        out.append(rod((c[0], c[1] - 0.05, c[2]), e, 0.0095, "brass", 10))
        out.append(turn(e, (math.cos(q), 0, math.sin(q)), [(-0.008, 0.008), (0.0, 0.016), (0.012, 0.019), (0.024, 0.016), (0.031, 0.0)], "brass", 14))
    out.append(turn((0.0, -0.33, 0.74), (0, -1, 0), [(0, 0.06), (0.01, 0.06), (0.012, 0.048), (0.03, 0.046), (0.033, 0.042), (0.033, 0.0)], "brass", 40))
    out.append(turn((0.19, -0.33, 0.66), (0, -1, 0), [(0, 0.022), (0.006, 0.022), (0.009, 0.016)], "brass", 20))
    out.append(box((0.2, 0.006, 0.05), (0.0, -0.334, 0.27), "brass", 0.003))
    save(out, "safe")


def vault():
    """The round door, 2.7 across, half open would hide the wall: shut, its bolts and wheel toward the player. Centre at 0, back on y = 0."""
    out = [turn((0, 0, 0), (0, -1, 0), [(0, 1.5), (0.06, 1.5), (0.1, 1.46), (0.1, 1.27), (0.07, 1.24)], "steel_dark", 72),
           turn((0, 0, 0), (0, -1, 0), [(0.02, 1.225), (0.15, 1.225), (0.18, 1.19), (0.18, 1.02), (0.165, 1.0), (0.165, 0.62), (0.185, 0.6), (0.215, 0.58), (0.215, 0.32), (0.2, 0.3), (0.2, 0.0)], "steel", 72)]
    for i in range(24):
        q = TAU * i / 24
        out.append(turn((1.385 * math.cos(q), -0.095, 1.385 * math.sin(q)), (0, -1, 0), [(0, 0.036), (0.02, 0.036), (0.028, 0.026), (0.028, 0.0)], "steel_dark", 6, 20))
    for i in range(12):
        q = TAU * (i + 0.5) / 12; a, b = 0.66, 1.17
        u = Vector((math.cos(q), 0, math.sin(q)))
        out.append(rod(u * a + Vector((0, -0.215, 0)), u * b + Vector((0, -0.215, 0)), 0.042, "steel", 18))
        for r in (0.8, 1.06):
            o = box((0.07, 0.075, 0.125), (0, 0, 0), "steel_dark", 0.01)
            o.data.transform(Matrix.Translation(u * r + Vector((0, -0.2, 0))) @ Matrix.Rotation(-q, 4, "Y"))
            out.append(o)
    out.append(turn((0, -0.2, 0), (0, -1, 0), [(0, 0.16), (0.02, 0.16), (0.03, 0.12), (0.12, 0.075), (0.21, 0.07), (0.23, 0.05), (0.23, 0)], "brass", 40))
    out.append(ring((0, -0.38, 0), (0, 1, 0), 0.43, 0.026, "brass", 64, 14))
    for i in range(6):
        q = TAU * i / 6 + 0.2; u = Vector((math.cos(q), 0, math.sin(q)))
        out.append(rod(Vector((0, -0.38, 0)), u * 0.52 + Vector((0, -0.38, 0)), 0.018, "brass", 12))
        out.append(turn(u * 0.5 + Vector((0, -0.38, 0)), u, [(0, 0.018), (0.02, 0.03), (0.06, 0.032), (0.085, 0.022), (0.09, 0)], "brass", 16))
    for z in (0.62, -0.62):      # the hinge
        out.append(rod((-1.56, -0.15, z - 0.2), (-1.56, -0.15, z + 0.2), 0.085, "steel_dark", 24))
        out.append(box((0.5, 0.1, 0.24), (-1.28, -0.17, z), "steel_dark", 0.02))
    save(out, "vault")


def window():
    """An iron window, 1.5 by 2.1 with a round head, its glass at y = 0; the sill sticks out to y = -0.12."""
    out = []; W, H, R = 0.75, 0.62, 0.75
    def bar_(a, b, r=0.017, m="iron_paint"): out.append(rod(a, b, r, m, 8, 0.0))
    arch = [(W * math.cos(t), 0, H + R * math.sin(t)) for t in [math.pi * i / 20 for i in range(21)]]
    pts = [(W, 0, -0.75)] + arch + [(-W, 0, -0.75)]
    for a, b in zip(pts, pts[1:]): bar_(a, b, 0.032)
    bar_((-W, 0, -0.75), (W, 0, -0.75), 0.032)
    for x in (-0.375, 0, 0.375): bar_((x, 0, -0.75), (x, 0, H + math.sqrt(R * R - x * x)))
    for z in (-0.3, 0.16, 0.62): bar_((-W, 0, z), (W, 0, z))
    bm = bmesh.new()
    vs = [bm.verts.new((x, 0.004, z)) for x, _, z in pts]; bm.faces.new(vs)
    uv = bm.loops.layers.uv.new("UVMap")
    for f in bm.faces:
        for l in f.loops: l[uv].uv = (l.vert.co.x / 1.5 + 0.5, (l.vert.co.z + 0.75) / 2.12)
    o = obj(bm, "pane", "pane"); out.append(o)
    out.append(rough(box((1.72, 0.2, 0.09), (0, -0.05, -0.81), "granite", 0.012), 0.004, 12))
    save(out, "window")


def pot():
    """A chimney pot of fired clay, 0.55 tall, sooty inside."""
    save([turn((0, 0, 0), (0, 0, 1), [(0, 0.17), (0.04, 0.17), (0.055, 0.155), (0.40, 0.125), (0.42, 0.15), (0.47, 0.155), (0.49, 0.14), (0.55, 0.14), (0.55, 0.115), (0.3, 0.105), (0.3, 0.0)], "clay", 32, 50)], "pot")


JOBS = {"pot": pot, "plain": lambda: plain("plain", 1 / 3), "plain_half": lambda: plain("plain_half", 1 / 6), "brick_0": lambda: brick("brick_0", 1 / 3, 1), "brick_1": lambda: brick("brick_1", 1 / 3, 2), "brick_2": lambda: brick("brick_2", 1 / 3, 3), "half_0": lambda: brick("half_0", 1 / 6, 4),
        "half_1": lambda: brick("half_1", 1 / 6, 5), "ladder": ladder, "ladder_exit": ladder_exit, "pipe": pipe, "clamp": clamp, "stack": stack, "ingot": lambda: save(bar(), "ingot"),
        "block_0": lambda: block("block_0", 1), "block_1": lambda: block("block_1", 2), "safe": safe, "vault": vault, "window": window}
bpy.ops.wm.read_factory_settings(use_empty=True)
for k, f in JOBS.items():
    if not WANT or k in WANT:
        f()
