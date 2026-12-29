"""What hangs on the wall round Nightbite's sign, from CC0 scans (Poly Haven models, glTF 1k): each becomes one light mesh in
cells of the maze (1 = 60 mm), its pictures beside it. view3d/night_wall.gd sets them out.
Run: blender -b --factory-startup -P tools/blender/nightbite_scans.py -- <art dir> <Poly Haven downloads> [name ...]
Writes <art>/models/set_<name>.glb (materials named scan_<picture>) and <art>/textures/scan_<picture>_{col,nrm,arm}.jpg.
Origin: the middle of its back, against the wall; Y up, facing Z.
"""
import bpy, os, sys
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv
sys.argv = argv[:argv.index("--") + 3] + ["(none)"]      # whisker_scans runs its own list: ask it for nothing
from whisker_scans import picture, source, bounds
ART, SRC = argv[argv.index("--") + 1:][:2]
WANT = argv[argv.index("--") + 3:]
UNIT = 1000.0 / 60.0

# name: scan, triangles, picture size
JOBS = {
    "sconce": ("industrial_wall_sconce", 7000, 1024), "lamp": ("industrial_wall_lamp", 4500, 1024), "power": ("power_box_01", 12000, 1024),
    "box": ("utility_box_01", 4500, 1024), "cables": ("modular_electric_cables", 40000, 1024), "pipes": ("modular_industrial_pipes_01", 12000, 1024),
    "camera": ("security_camera_01", 8000, 1024), "hose": ("garden_hose_wall_mounted_01", 20000, 1024), "caged": ("caged_hanging_light", 12000, 1024),
}


KEEP = {"cable_straight_long": "cable_long", "cable_straight_medium": "cable_mid", "cable_turn_short": "cable_turn", "cable_switch": "cable_switch", "cable_box_3way": "cable_box",
        "pipe02": "pipe_long", "pipe03": "pipe_bend", "pipe04": "pipe_elbow"}          # the pieces used, of the two kits


def write(o, name):
    lo, hi = bounds(o)
    o.data.transform(Matrix.Scale(UNIT, 4) @ Matrix.Translation((-(lo.x + hi.x) / 2, -hi.y, -(lo.z + hi.z) / 2)))
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "models", "set_" + name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="NONE", export_yup=True, export_tangents=False)
    lo, hi = bounds(o)
    print("SCAN %s: %.1f x %.1f x %.1f, %d triangles" % (name, *(hi - lo), sum(len(p.vertices) - 2 for p in o.data.polygons)))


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
    done = {}
    n = sum(len(p.vertices) - 2 for o in me for p in o.data.polygons)
    for o in me:
        if n > tris:
            m = o.modifiers.new("less", "DECIMATE")
            m.ratio = tris / n
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier="less")
        for slot in o.material_slots:
            mat = slot.material
            if mat.name in done or mat.name.startswith("scan_"):
                continue
            pic = mat.name.split(".")[0].lower()
            bsdf = next((x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
            got = []
            for key, sock in (("col", "Base Color"), ("nrm", "Normal"), ("arm", "Roughness")):
                img = source(bsdf.inputs[sock]) if bsdf and "glass" not in pic else None
                if img:
                    picture(img, os.path.join(ART, "textures", "scan_%s_%s.jpg" % (pic, key)), size if key == "col" else size // 2)
                    got.append(key)
            print("   ", pic, got)
            done[mat.name] = True
            mat.name = "scan_" + pic
    parts = name in ("cables", "pipes")
    if parts:                                    # a kit: every piece on its own
        for o in me:
            for k, as_name in KEEP.items():
                if o.name == k or o.name.endswith("_" + k):
                    write(o, as_name)
        return
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = me[0]
    if len(me) > 1:
        bpy.ops.object.join()
    write(bpy.context.view_layer.objects.active, name)


for k, a in JOBS.items():
    if not WANT or k in WANT:
        build(k, *a)
