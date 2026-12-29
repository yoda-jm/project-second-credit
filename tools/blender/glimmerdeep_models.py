"""Glimmerdeep's own models: what is built rather than scanned.
  brick_0..2, half_0..1  hand-made bricks with worn, chipped edges, one course high (0.2) and half a cell long, laid by the game
  tubbing                a cast-iron panel of the shaft's lining: flanges, ribs and bolts, with its baked wear mask
  portal, leaf           the way out: a timber set (posts, cap, sill, wedges) and its plank door with iron straps
  rail, post, sleeper    for the gallery of the last scene
  gem                    a round brilliant (57 facets, the numbers of shaders/gem.gdshader), girdle radius 1, table up
Everything faces -Y (the camera), a cell is 1 x 1 x 1 about the origin. Surfaces: UV2 for boards, scans by name in the game.
Deterministic; output CC BY-SA 4.0; provenance: this script.
Run: blender -b --factory-startup -P tools/blender/glimmerdeep_models.py -- <models> <textures> [name ...]
"""
import bpy, bmesh, math, os, random, sys
from mathutils import Matrix, Vector, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
import photoreal as P

OUT, TEX = sys.argv[sys.argv.index("--") + 1:][:2]
WANT = sys.argv[sys.argv.index("--") + 3:]
K.OUT = OUT


def mat(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def obj(bm, name, material, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(mat(material))
    for p in me.polygons:
        p.use_smooth = smooth
    return o


def join(parts, name):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    return o


def save(o, name, colours=False):
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_apply=True, export_animations=False, export_yup=True,
                              export_normals=True, export_tangents=False, export_vertex_color="ACTIVE" if colours else "NONE")
    print("exported", name, len(o.data.polygons))


# ---------------------------------------------------------------- bricks

def brick(name, length, seed):
    rnd = random.Random(seed)
    w, h, d = length - 0.016, 0.2 - 0.017, 0.25 - 0.012     # two deep: a wall's top shows brick after brick
    bm = bmesh.new()
    nx = 7 if length > 0.3 else 4
    # a box whose faces carry a few points near the edges, so they can wear unevenly
    r = 0.014
    xs = [-w / 2, -w / 2 + r] + [-w / 2 + r + (w - 2 * r) * (i + 1) / (nx - 1) for i in range(nx - 2)] + [w / 2 - r, w / 2]
    zs = [-h / 2, -h / 2 + r, 0.0, h / 2 - r, h / 2]
    ys = [-d / 2, -d / 2 + r, -d / 6, d / 2]
    grid = {}
    def v(i, j, k):
        if (i, j, k) not in grid:
            grid[i, j, k] = bm.verts.new((xs[i], ys[k], zs[j]))
        return grid[i, j, k]
    I, J, L = len(xs) - 1, len(zs) - 1, len(ys) - 1
    uv = bm.loops.layers.uv.new("UVMap")
    def face(q, flat):
        f = bm.faces.new([v(*c) for c in q])
        for l in f.loops:
            p = l.vert.co
            l[uv].uv = flat(p)
    front = lambda p: (p.x / w + 0.5, p.z / h + 0.5)
    top = lambda p: (p.x / w + 0.5, (p.y + d / 2) / d * 0.9 + 0.05)
    side = lambda p: ((p.y + d / 2) / d * 0.9 + 0.05, p.z / h + 0.5)
    for i in range(I):
        for j in range(J):
            face(((i, j, 0), (i + 1, j, 0), (i + 1, j + 1, 0), (i, j + 1, 0)), front)
        for k in range(L):
            face(((i, J, k), (i + 1, J, k), (i + 1, J, k + 1), (i, J, k + 1)), top)
            face(((i, 0, k + 1), (i + 1, 0, k + 1), (i + 1, 0, k), (i, 0, k)), top)
    for j in range(J):
        for k in range(L):
            face(((I, j, k), (I, j, k + 1), (I, j + 1, k + 1), (I, j + 1, k)), side)
            face(((0, j, k + 1), (0, j, k), (0, j + 1, k), (0, j + 1, k + 1)), side)
    off = Vector((rnd.uniform(0, 90), rnd.uniform(0, 90), rnd.uniform(0, 90)))
    for (i, j, k), q in grid.items():
        n = (i in (0, I)) + (j in (0, J)) + (k == 0)
        p = q.co.copy()
        wear = 0.5 + 0.5 * noise.noise(p * 11 + off)
        chip = max(0.0, noise.noise(p * 6 + off * 2) - 0.28)
        if n >= 2:         # rounded edges, knocked about here and there
            s = r * (0.45 + 0.6 * wear) + 0.05 * chip
            if i in (0, I): q.co.x -= math.copysign(s, p.x) * 0.7
            if j in (0, J): q.co.z -= math.copysign(s, p.z) * 0.7
            if k == 0: q.co.y += s * 0.7
        elif n == 1:
            b = 0.004 * noise.noise(p * 9 + off * 3)
            if k == 0: q.co.y += b + 0.012 * chip
            elif j in (0, J): q.co.z += b
            else: q.co.x += b
    twin = bm.copy()
    bmesh.ops.translate(bm, vec=(0, -0.125, 0), verts=bm.verts)
    bmesh.ops.rotate(twin, cent=(0, 0, 0), matrix=Matrix.Rotation(math.pi, 3, "Z"), verts=twin.verts)
    bmesh.ops.translate(twin, vec=(0, 0.125, 0), verts=twin.verts)
    save(join([obj(bm, name, "brick"), obj(twin, "twin", "brick")], name), name)


# ---------------------------------------------------------------- the iron lining

def tubbing():
    parts = []
    def bar(x0, x1, z0, z1, y0, y1, bevel=0.012):
        bpy.ops.mesh.primitive_cube_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2))
        o = bpy.context.object
        o.scale = (x1 - x0, y1 - y0, z1 - z0)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        m = o.modifiers.new("b", "BEVEL"); m.width = bevel; m.segments = 2; m.limit_method = "ANGLE"
        bpy.ops.object.modifier_apply(modifier="b")
        o.data.materials.append(mat("iron"))
        parts.append(o)
    e = 0.497
    bar(-e, e, -e, e, -0.33, 0.5)                          # the skin of the panel
    for s in (-1, 1):                                      # flanges all round, a cross of ribs
        a, b = sorted((s * e, s * (e - 0.075)))
        bar(a, b, -e, e, -0.5, -0.3)
        bar(-e, e, a, b, -0.498, -0.3)
    bar(-0.025, 0.025, -0.43, 0.43, -0.42, -0.3)
    bar(-0.43, 0.43, -0.025, 0.025, -0.415, -0.3)
    for sx in (-1, 1):                                     # gussets in the corners
        for sz in (-1, 1):
            bm = bmesh.new()
            c = [Vector((sx * 0.43, 0, sz * 0.43)), Vector((sx * 0.43, 0, sz * 0.27)), Vector((sx * 0.27, 0, sz * 0.43))]
            lo = [bm.verts.new(p + Vector((0, -0.31, 0))) for p in c]
            hi = [bm.verts.new(p + Vector((0, -0.385, 0))) for p in c]
            bm.faces.new(lo); bm.faces.new(hi)
            for i in range(3):
                bm.faces.new((lo[i], lo[(i + 1) % 3], hi[(i + 1) % 3], hi[i]))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            parts.append(obj(bm, "gusset", "iron", False))
    k = 0
    for s in (-1, 1):                                      # bolts along the flanges
        for t in (-0.33, 0.0, 0.33):
            for p in ((s * 0.459, t), (t, s * 0.459)):
                parts += P.nut((p[0], -0.497, p[1]), (0, -1, 0), 0.024, mat("iron"), turn=k * 0.7, segs=10)
                k += 1
    for o in parts:
        o.data.materials.clear(); o.data.materials.append(mat("iron"))
    P.bake(parts, os.path.join(TEX, "mask_tubbing.jpg"), size=512, edge=0.02)
    o = join(parts, "tubbing")
    save(o, "tubbing")


# ---------------------------------------------------------------- the way out

def beam(size, loc, rot=(0, 0, 0), along=0, seed=0, material="timber", rough=0.012):
    """A hewn beam: a bevelled box with wavering faces; UV2 runs along the grain."""
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.scale = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bm = bmesh.new(); bm.from_mesh(o.data)
    n = max(3, int(size[along] / 0.09))
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co)[along]) > 1e-4], cuts=n)
    bm.to_mesh(o.data); bm.free()
    m = o.modifiers.new("b", "BEVEL"); m.width = min(size) * 0.12; m.segments = 2; m.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier="b")
    off = Vector((seed * 3.7, seed * 1.3, seed * 7.1))
    for v in o.data.vertices:
        d = noise.noise_vector(v.co * 5 + off) * rough
        d[along] *= 0.3
        v.co += d
    lay = o.data.uv_layers.new(name="Decal", do_init=False)
    a, (b, c) = along, [i for i in range(3) if i != along]
    for poly in o.data.polygons:
        side = b if abs(poly.normal[c]) > abs(poly.normal[b]) else c
        for li in poly.loop_indices:
            p = o.data.vertices[o.data.loops[li].vertex_index].co
            lay.data[li].uv = (p[a] * 0.75 + seed * 0.37, p[side] * 0.75 + seed * 0.61 + 0.2 * (side == b))
        poly.use_smooth = True
    o.data.materials.clear(); o.data.materials.append(mat(material))
    o.matrix_world = Matrix.Translation(loc) @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[2], 4, "Z")
    return o


def flat(o):
    """Boards everywhere else: UV2 straight from the front."""
    P.decal(o, lambda p, n: (p.x * 0.75, p.z * 0.75) if abs(n.y) > 0.5 else (p.y * 0.75, (p.x + p.z) * 0.75))
    return o


def portal():
    parts = [beam((0.15, 0.17, 0.86), (-0.42, -0.34, -0.06), (0, 0.03, 0), 2, 1), beam((0.15, 0.17, 0.86), (0.42, -0.34, -0.06), (0, -0.035, 0), 2, 2),
             beam((1.06, 0.2, 0.15), (0.0, -0.36, 0.43), (0, 0.008, 0), 0, 3), beam((0.98, 0.16, 0.07), (0.0, -0.33, -0.47), (0, 0, 0), 0, 4),
             beam((0.13, 0.15, 0.86), (-0.41, 0.2, -0.06), (0, 0, 0), 2, 5), beam((0.13, 0.15, 0.86), (0.41, 0.2, -0.06), (0, 0, 0), 2, 6),
             beam((1.0, 0.16, 0.13), (0.0, 0.2, 0.43), (0, 0, 0), 0, 7)]
    for i in range(5):     # lagging over the caps
        parts.append(beam((0.17, 0.75, 0.035), (-0.4 + i * 0.2, -0.05, 0.515 - 0.008 * (i % 2)), (0, 0, 0), 1, 8 + i, rough=0.006))
    for s in (-1, 1):      # wedges and iron dogs at the joints
        parts.append(beam((0.05, 0.15, 0.03), (s * 0.4, -0.36, 0.362), (0, s * 0.15, 0), 0, 14 + s, rough=0.004))
        d = [flat(o) for o in P.nut((s * 0.42, -0.462, 0.43), (0, -1, 0), 0.028, mat("iron_dark"), turn=s, segs=12)]
        parts += d
    P.bake(parts, os.path.join(TEX, "mask_portal.jpg"), size=1024, edge=0.02)
    save(join(parts, "portal"), "portal")


def rail():
    """Six metres of flat-bottomed rail, spiked down: rusty, its head polished by wheels (material rail_top)."""
    half = [(0.0, 0.0), (0.05, 0.0), (0.05, 0.008), (0.012, 0.02), (0.0075, 0.03), (0.0075, 0.068), (0.022, 0.078), (0.024, 0.098), (0.019, 0.104), (0.0, 0.106)]
    ring = half + [(-x, z) for x, z in reversed(half[1:-1])]
    bm = bmesh.new(); rows = []
    n = 120
    for i in range(n + 1):
        x = -3.25 + 6.5 * i / n
        dip = 0.003 * noise.noise(Vector((x * 0.7, 1.0, 0.0)))
        rows.append([bm.verts.new((x, y + 0.002 * noise.noise(Vector((x * 6, y * 40, z * 30))), z + dip)) for y, z in ring])
    m = len(ring)
    for i in range(n):
        for j in range(m):
            f = bm.faces.new((rows[i][j], rows[i][(j + 1) % m], rows[i + 1][(j + 1) % m], rows[i + 1][j]))
            f.material_index = 1 if min(half[-3][1], 0.0975) - 1e-4 <= min(ring[j][1], ring[(j + 1) % m][1]) else 0
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    o = obj(bm, "rail", "iron_dark"); o.data.materials.append(mat("rail_top"))
    parts = [o]
    for i in range(10):
        for s in (-1, 1):
            bpy.ops.mesh.primitive_cube_add(size=1, location=(-2.97 + i * 0.66, s * 0.056, 0.012))
            q = bpy.context.object; q.scale = (0.028, 0.03, 0.024); q.rotation_euler = (s * 0.2, 0, 0.1 * s)
            b = q.modifiers.new("b", "BEVEL"); b.width = 0.1; b.segments = 2
            bpy.ops.object.modifier_apply(modifier="b")
            q.data.materials.append(mat("iron_dark")); parts.append(q)
    save(join(parts, "rail"), "rail")


def post():
    """A squared log, 2.9 m, standing."""
    save(join([beam((0.21, 0.2, 2.9), (0, 0, 0), (0, 0, 0), 2, 21, rough=0.02)], "post"), "post")


def sleeper():
    save(join([beam((0.18, 1.1, 0.12), (0, 0, 0), (0, 0, 0), 1, 22, rough=0.016)], "sleeper"), "sleeper")


def leaf():
    parts = []
    for i in range(5):
        parts.append(beam((0.136, 0.045, 0.79 - 0.01 * (i % 2)), (-0.276 + i * 0.138, 0, 0.0), (0, 0.004 * (i - 2), 0), 2, 20 + i, rough=0.005))
    for z in (0.24, -0.24):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.032, z))
        o = bpy.context.object; o.scale = (0.67, 0.018, 0.07)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        m = o.modifiers.new("b", "BEVEL"); m.width = 0.005; m.segments = 2
        bpy.ops.object.modifier_apply(modifier="b")
        o.data.materials.append(mat("iron_dark")); parts.append(flat(o))
        for i in range(5):
            parts += [flat(q) for q in P.nut((-0.276 + i * 0.138, -0.041, z), (0, -1, 0), 0.016, mat("iron_dark"), turn=i, segs=10)]
    pts = P.bend([(0.24, -0.03, 0.07), (0.24, -0.085, 0.05), (0.24, -0.085, -0.05), (0.24, -0.03, -0.07)], 5)
    cu = bpy.data.curves.new("handle", "CURVE"); cu.dimensions = "3D"; cu.bevel_depth = 0.011; cu.bevel_resolution = 3
    sp = cu.splines.new("POLY"); sp.points.add(len(pts) - 1)
    for q, p in zip(sp.points, pts):
        q.co = (*p, 1)
    h = bpy.data.objects.new("handle", cu); bpy.context.scene.collection.objects.link(h)
    bpy.ops.object.select_all(action="DESELECT"); h.select_set(True); bpy.context.view_layer.objects.active = h
    bpy.ops.object.convert(target="MESH")
    h = bpy.context.object; h.data.materials.append(mat("iron_dark")); parts.append(flat(h))
    P.bake(parts, os.path.join(TEX, "mask_leaf.jpg"), size=512, edge=0.015)
    save(join(parts, "leaf"), "leaf")


# ---------------------------------------------------------------- the diamond

def gem():
    """Facets as planes (n, d), cut out of a block one after the other. Keep in step with gem.gdshader."""
    planes = [((0, 0, 1), 0.302)]
    def ring(n, start, slope, d):
        for i in range(n):
            a = (i + start) * math.tau / n
            planes.append(((math.sin(slope) * math.cos(a), math.sin(slope) * math.sin(a), math.cos(slope)), d))
    rad = math.radians
    ring(8, 0.0, rad(34.0), math.sin(rad(34.0)) * 1.0 + math.cos(rad(34.0)) * 0.02)          # bezels
    ring(8, 0.5, rad(21.0), 0.4905)                                                            # stars
    ring(16, 0.5, rad(41.5), math.sin(rad(41.5)) * 0.985 + math.cos(rad(41.5)) * 0.02)       # upper halves
    ring(8, 0.0, rad(180 - 41.0), math.sin(rad(41.0)) * 1.0 + math.cos(rad(41.0)) * 0.02)    # pavilion mains
    ring(16, 0.5, rad(180 - 42.6), math.sin(rad(42.6)) * 0.985 + math.cos(rad(42.6)) * 0.02) # lower halves
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=48, radius1=1.0, radius2=1.0, depth=3.0)
    for n, d in planes:
        r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=Vector(n) * d, plane_no=n, clear_outer=True, dist=1e-5)
        e = [x for x in r["geom_cut"] if isinstance(x, bmesh.types.BMEdge)]
        if e:
            bmesh.ops.contextual_create(bm, geom=e)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    zs = [v.co.z for v in bm.verts]
    print("gem: height", round(min(zs), 3), round(max(zs), 3), "faces", len(bm.faces))
    save(obj(bm, "gem", "gem", False), "gem")


JOBS = {"brick_0": lambda: brick("brick_0", 0.5, 1), "brick_1": lambda: brick("brick_1", 0.5, 2), "brick_2": lambda: brick("brick_2", 0.5, 3),
        "half_0": lambda: brick("half_0", 0.25, 4), "half_1": lambda: brick("half_1", 0.25, 5), "tubbing": tubbing, "portal": portal, "leaf": leaf, "rail": rail, "post": post, "sleeper": sleeper, "gem": gem}
for k, fn in JOBS.items():
    if not WANT or k in WANT:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        fn()
