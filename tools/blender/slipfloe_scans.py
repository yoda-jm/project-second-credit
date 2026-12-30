"""What stands round Slipfloe's lake, from CC0 scans (Poly Haven, glTF 1k) and CC BY models (Sketchfab, authors in CREDITS.md):
each becomes one light mesh in metres, its pictures beside it. view3d/floe_shore.gd sets them out.
Run: blender -b --factory-startup -P tools/blender/slipfloe_scans.py -- <art dir> <downloads> [name ...]
Writes <art>/models/set_<name>.glb (materials named scan_<picture>) and <art>/textures/scan_<picture>_{col,nrm,arm}.jpg.
Origin: the middle of the foot, on the ground."""
import bpy, os, sys
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv
sys.argv = argv[:argv.index("--") + 3] + ["(none)"]      # whisker_scans runs its own list: ask it for nothing
from whisker_scans import picture, source, bounds
ART, SRC = argv[argv.index("--") + 1:][:2]
WANT = argv[argv.index("--") + 3:]

# name: file, its longest side in metres (0: as it is), triangles, picture size, parts left out
JOBS = {
    "stump": ("tree_stump_01", 0, 6000, 1024, ()), "crate": ("wooden_crate_02", 0, 3000, 1024, ()), "barrel": ("wine_barrel_01", 0, 4000, 1024, ()),
    "lifebuoy": ("lifebuoy", 0, 3000, 512, ()),
    "sled": ("sled.glb", 1.5, 6000, 1024, ("pDisc",)), "lamp": ("lamp.glb", 0.46, 6000, 1024, ()), "lamp2": ("lamp2.glb", 0.46, 6000, 1024, ()),
}


def build(name, scan, long, tris, size, without):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, scan if scan.endswith(".glb") else os.path.join(scan, scan + ".gltf")))
    me = [o for o in bpy.data.objects if o.type == "MESH" and not o.name.startswith(("Icosphere",) + without) and not (o.parent and o.parent.name.startswith(without or ("~",)))]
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
    print("   parts", [(o.name, [round(a, 2) for a in bounds(o)[1] - bounds(o)[0]]) for o in me][:12])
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
    k = long / max(hi - lo) if long else 1.0
    o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z)))
    for i, slot in enumerate(o.material_slots):
        mat = slot.material
        pic = name if len(o.material_slots) == 1 else "%s_%d" % (name, i)
        bsdf = next((x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
        glass = bsdf and (bsdf.inputs["Transmission Weight"].default_value > 0.3 or "glass" in mat.name.lower())
        got = []
        for key, sock in (("col", "Base Color"), ("nrm", "Normal"), ("arm", "Roughness")):
            img = source(bsdf.inputs[sock]) if bsdf and not glass else None
            if img:
                picture(img, os.path.join(ART, "textures", "scan_%s_%s.jpg" % (pic, key)), size if key != "arm" else size // 2)
                got.append(key)
        clean = bpy.data.materials.new("scan_" + pic + ("_glass" if glass else ""))
        slot.material = clean
        print("   ", mat.name, "->", clean.name, got, [round(a, 2) for a in bsdf.inputs["Base Color"].default_value] if bsdf else "")
    o.name = o.data.name = "set_" + name
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "models", "set_" + name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="NONE", export_yup=True, export_tangents=False)
    lo, hi = bounds(o)
    print("SCAN %s: %.2f x %.2f x %.2f, %d triangles, %d parts" % (name, *(hi - lo), sum(len(p.vertices) - 2 for p in o.data.polygons), len(me)))


for k, a in JOBS.items():
    if not WANT or k in WANT:
        build(k, *a)
