"""What lies on the bench round Prism Breaker's tray, from CC0 scans (Poly Haven models, glTF 1k): each becomes one light mesh
in bricks (1 = 50 mm, so 1 m = 20), its pictures beside it. view3d/prism_bench.gd sets them out.
Run: blender -b --factory-startup -P tools/blender/prism_scans.py -- <art dir> <Poly Haven downloads> [name ...]
Writes <art>/models/set_<name>.glb (materials named scan_<picture>) and <art>/textures/scan_<picture>_{col,nrm,arm}.jpg.
Origin: the middle of the foot, on the ground.
"""
import bpy, os, sys
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv
sys.argv = argv[:argv.index("--") + 3] + ["(none)"]      # whisker_scans runs its own list: ask it for nothing
from whisker_scans import picture, source, bounds
ART, SRC = argv[argv.index("--") + 1:][:2]
WANT = argv[argv.index("--") + 3:]
UNIT = 20.0

# name: scan, triangles, picture size
JOBS = {
    "blowtorch": ("brass_blowtorch", 9000, 1024), "lens": ("magnifying_glass_01", 3000, 512), "microscope": ("vintage_microscope", 14000, 1024),
    "gloves": ("garden_gloves_01", 7000, 1024), "pencils": ("stationery_supplies", 9000, 1024), "mallet": ("wooden_hammer_01", 3000, 512),
    "pliers": ("tongue_groove_pliers", 5000, 512), "bowl": ("wooden_bowl_01", 4000, 1024),
}


def strew(me):
    """The pencils come laid out like a catalogue: some go into the cup, the others lie about it."""
    import math, random
    from mathutils import Vector
    rnd = random.Random(3)
    cup = max(me, key=lambda o: bounds(o)[1].z - bounds(o)[0].z if (bounds(o)[1].x - bounds(o)[0].x) > 0.04 and (bounds(o)[1].y - bounds(o)[0].y) > 0.04 else -1)
    lo, hi = bounds(cup)
    c = (lo + hi) / 2
    n = 0
    for o in me:
        if o is cup:
            continue
        a, b = bounds(o)
        o.data.transform(Matrix.Translation(-(a + b) / 2))
        a, b = bounds(o)
        size = b - a
        k = max(range(3), key=lambda i: size[i])
        o.data.transform(Vector([1.0 if i == k else 0.0 for i in range(3)]).rotation_difference(Vector((1, 0, 0))).to_matrix().to_4x4())      # along X
        a, b = bounds(o)
        long = b.x - a.x
        if long > 0.09 and n < 4:                           # standing, leaning on the rim
            n += 1
            tilt = Matrix.Rotation(rnd.uniform(0, 6.28), 4, "Z") @ Matrix.Rotation(-math.pi / 2 + 0.24, 4, "Y")
            o.data.transform(tilt)
            a, b = bounds(o)
            o.data.transform(Matrix.Translation((c.x, c.y, lo.z + 0.004 - a.z)))
        else:
            o.data.transform(Matrix.Rotation(rnd.uniform(-0.5, 0.9) + 1.2, 4, "Z"))
            a, b = bounds(o)
            o.data.transform(Matrix.Translation((c.x - 0.09 - 0.022 * n + rnd.uniform(-0.01, 0.01), c.y + rnd.uniform(-0.05, 0.05), lo.z - a.z)))
            n += 1


def bearings(bowl):
    """Steel balls poured into the bowl: pushed apart, and let down on it until they lie still."""
    import math, random
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    R = 0.15
    tree = BVHTree.FromPolygons([v.co.copy() for v in bowl.data.vertices], [tuple(p.vertices) for p in bowl.data.polygons])
    rnd = random.Random(2)
    size = [rnd.choice((0.15, 0.15, 0.12, 0.105)) for i in range(105)]
    P = [Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), 1.2 + 0.05 * i)) for i in range(105)]
    for step in range(260):
        for p in P:
            p.z -= 0.03
            p.x *= 0.985
            p.y *= 0.985
        for it in range(3):
            for i in range(len(P)):
                for j in range(i):
                    d = P[i] - P[j]
                    l = d.length
                    w = size[i] + size[j]
                    if 1e-6 < l < w:
                        d *= (w - l) / l / 2
                        P[i] += d
                        P[j] -= d
            for p, R in zip(P, size):
                q, n, _, l = tree.find_nearest(p)
                hit = tree.ray_cast(Vector((p.x, p.y, 5)), Vector((0, 0, -1)))[0]
                if hit and p.z < hit.z + R * 0.6:
                    p.z = hit.z + R * 0.6
                elif q and l < R:
                    up = (p - q).normalized()
                    p += up * (R - l)
    me = bpy.data.meshes.new("bearings")
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=1)
    ball = bpy.context.view_layer.objects.active
    vs, fs = [], []
    for p, R in zip(P, size):
        k = len(vs)
        vs += [tuple(v.co * R + p) for v in ball.data.vertices]
        fs += [tuple(i + k for i in f.vertices) for f in ball.data.polygons]
    me.from_pydata(vs, [], fs)
    for f in me.polygons:
        f.use_smooth = True
    bpy.data.objects.remove(ball)
    me.materials.append(bpy.data.materials.new("bearing_steel"))
    o = bpy.data.objects.new("bearings", me)
    bpy.context.scene.collection.objects.link(o)
    return o


def build(name, scan, tris, size):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, scan, scan + ".gltf"))
    me = [o for o in bpy.data.objects if o.type == "MESH"]
    bpy.context.view_layer.update()
    for o in me:
        w = o.matrix_world.copy()
        o.data = o.data.copy()
        o.data.transform(w)
        o.parent = None
        o.matrix_world = Matrix()
    for o in list(bpy.data.objects):
        if o not in me:
            bpy.data.objects.remove(o)
    if name == "pencils":
        strew(me)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = me[0]
    if len(me) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > tris:
        m = o.modifiers.new("less", "DECIMATE")
        m.ratio = tris / n
        bpy.ops.object.modifier_apply(modifier="less")
    lo, hi = bounds(o)
    o.data.transform(Matrix.Scale(UNIT, 4) @ Matrix.Translation((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z)))
    for slot in o.material_slots:
        mat = slot.material
        pic = mat.name.split(".")[0].lower()
        bsdf = next((x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
        got = []
        for key, sock in (("col", "Base Color"), ("nrm", "Normal"), ("arm", "Roughness")):
            img = source(bsdf.inputs[sock]) if bsdf and not pic.endswith(("_glass", "_lens")) else None      # plain glass in the game
            if img:
                cut = key == "col" and bsdf.inputs["Alpha"].is_linked
                picture(img, os.path.join(ART, "textures", "scan_%s_%s.%s" % (pic, key, "png" if cut else "jpg")), size if key != "arm" else size // 2)
                got.append(key + ("(cut)" if cut else ""))
        clean = bpy.data.materials.new("scan_" + pic)
        slot.material = clean
        print("   ", clean.name, got)
    o.name = o.data.name = "set_" + name
    more = bearings(o) if name == "bowl" else None
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    if more:
        more.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "models", "set_" + name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="NONE", export_yup=True, export_tangents=False)
    lo, hi = bounds(o)
    print("SCAN %s: %.1f x %.1f x %.1f, %d triangles, %d parts" % (name, *(hi - lo), sum(len(p.vertices) - 2 for p in o.data.polygons), len(me)))


for k, a in JOBS.items():
    if not WANT or k in WANT:
        build(k, *a)
