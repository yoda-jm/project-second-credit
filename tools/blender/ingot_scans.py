"""What furnishes Ingot Run's strongroom, from CC0 scans (Poly Haven, glTF 1k): each becomes one light mesh in metres, its
pictures beside it. view3d/ingot_rooms.gd sets them out.
Run: blender -b --factory-startup -P tools/blender/ingot_scans.py -- <art dir> <downloads> [name ...]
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

# name: folder, its longest side in metres (0: as it is), triangles, picture size, parts left out
JOBS = {
    "lantern": ("Lantern_01", 0, 3000, 512, ()),
    "lamp": ("hanging_industrial_lamp", 0, 3000, 512, ()), "sconce": ("industrial_caged_sconce", 0, 4000, 1024, ()),
    "shelf": ("steel_frame_shelves_01", 0, 4000, 1024, ()), "rack": ("worn_metal_rack", 0, 4000, 1024, ()), "truck": ("hand_truck", 0, 5000, 1024, ()),
    "crate": ("wooden_crate_01", 0, 2500, 1024, ()), "case": ("wooden_military_crate", 0, 3000, 1024, ()), "drum": ("Barrel_01", 0, 2500, 1024, ()),
    "tools": ("metal_tool_chest", 0, 4000, 1024, ()), "drawers": ("drawer_cabinet", 0, 4000, 1024, ()), "chair": ("WoodenChair_01", 0, 3000, 1024, ()),
    "suitcase": ("vintage_suitcase", 0, 3000, 512, ()), "clock": ("wall_clock", 0, 2500, 512, ()), "bin": ("metal_trash_can", 0, 3000, 512, ()),
    "bucket": ("wooden_bucket_02", 0, 2500, 512, ()), "cement": ("cement_bag", 0, 2000, 512, ()), "sledge": ("sledgehammer_01", 0, 2500, 512, ()),
    "pick": ("picke_dirty_01", 0, 2500, 512, ()), "till": ("CashRegister_01", 0, 5000, 1024, ()), "desk": ("metal_office_desk", 0, 4000, 1024, ()),
    "fuses": ("power_box_01", 0, 3000, 1024, ()), "trolley": ("industrial_storage_cart", 0, 5000, 1024, ()), "desklamp": ("desk_lamp_arm_01", 0, 4000, 512, ()),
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
