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
            img = source(bsdf.inputs[sock]) if bsdf and not any(g in pic for g in ("glass", "alpha")) else None      # plain glass in the game
            if img:
                cut = key == "col" and bsdf.inputs["Alpha"].is_linked
                picture(img, os.path.join(ART, "textures", "scan_%s_%s.%s" % (pic, key, "png" if cut else "jpg")), size if key != "arm" else size // 2)
                got.append(key + ("(cut)" if cut else ""))
        clean = bpy.data.materials.new("scan_" + pic)
        slot.material = clean
        print("   ", clean.name, got)
    o.name = o.data.name = "set_" + name
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "models", "set_" + name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="NONE", export_yup=True, export_tangents=False)
    lo, hi = bounds(o)
    print("SCAN %s: %.1f x %.1f x %.1f, %d triangles, %d parts" % (name, *(hi - lo), sum(len(p.vertices) - 2 for p in o.data.polygons), len(me)))


for k, a in JOBS.items():
    if not WANT or k in WANT:
        build(k, *a)
