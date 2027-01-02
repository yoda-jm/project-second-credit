"""Neon Knuckles' street things and weapons, from CC0 scans (Poly Haven models, glTF 1k): each becomes one light mesh in
metres, its pictures beside it.
Run: blender -b --factory-startup -P tools/blender/knuckles_scans.py -- <art dir> <Poly Haven downloads> [name ...]
Writes <art>/models/<name>.glb (materials named scan_<picture>) and <art>/textures/scan_<picture>_{col,nrm,arm}.jpg.
Origin: the middle of the foot; wall things: the middle of the back; weapons: the grip, pointing up. Front towards -Y.
"""
import bpy, math, os, sys
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
argv = sys.argv
sys.argv = argv[:argv.index("--") + 3] + ["(none)"]      # whisker_scans runs its own list: ask it for nothing
from whisker_scans import picture, source, bounds
ART, SRC = argv[argv.index("--") + 1:][:2]
WANT = argv[argv.index("--") + 3:]

# name: scan, height in metres (None: its own), triangles, picture size, how: a name to leave out / keep, wall, hold (grip's share of its length)
JOBS = {
    "hydrant": ("fire_hydrant", 0.85, 7000, 1024, {"not": "aged"}), "bin": ("metal_trash_can", 0.95, 5000, 1024, {"not": "rust"}),
    "trash_bags": ("trashbag", 0.62, 2500, 512, {}), "bat": ("baseball_bat", None, 1400, 512, {"hold": 0.12, "long": 0.86}),
    "knife": ("machete", None, 1500, 512, {"hold": 0.13, "long": 0.52}), "covered_car": ("covered_car", 1.5, 9000, 1024, {}),
    "utility_box": ("utility_box_01", 0.9, 2500, 512, {"wall": True}), "ac_unit": ("exterior_aircon_unit", 0.95, 6000, 1024, {"not": "rust"}),
    "carton": ("cardboard_box_01", 0.5, 3000, 1024, {}), "manhole": ("water_manhole_cover", None, 2500, 1024, {}),
    "barrier": ("concrete_road_barrier", 0.85, 5000, 1024, {}), "crate": ("wooden_crate_01", 0.32, 3500, 1024, {}),
    "barrel": ("barrel_03", 0.9, 1473, 1024, {}), "camera": ("security_camera_01", 0.4, 4000, 512, {"wall": True}),
    "shutter_door": ("rollershutter_door", 2.6, 1104, 1024, {"only": "graffiti"}),
}


def build(name, scan, high, tris, size, how):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, scan, scan + ".gltf"))
    bpy.context.view_layer.update()
    me = [o for o in bpy.data.objects if o.type == "MESH" and not ("not" in how and how["not"] in o.name) and how.get("only", "") in o.name]
    for o in me:
        w = o.matrix_world.copy(); o.data = o.data.copy(); o.data.transform(w); o.parent = None; o.matrix_world = Matrix()
    for o in list(bpy.data.objects):
        if o not in me: bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="SELECT"); bpy.context.view_layer.objects.active = me[0]
    if len(me) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    n = sum(len(p.vertices) - 2 for p in o.data.polygons)
    if n > tris:
        m = o.modifiers.new("less", "DECIMATE"); m.ratio = tris / n; bpy.ops.object.modifier_apply(modifier="less")
    for slot in o.material_slots:
        mat = slot.material; pic = mat.name.split(".")[0].lower()
        if pic.startswith("scan_"): continue
        b = next((x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
        for key, sock in (("col", "Base Color"), ("nrm", "Normal"), ("arm", "Roughness")):
            img = source(b.inputs[sock]) if b and "glass" not in pic else None
            if img: picture(img, os.path.join(ART, "textures", "scan_%s_%s.jpg" % (pic, key)), size if key == "col" else size // 2)
        mat.name = "scan_" + pic
    lo, hi = bounds(o)
    if "hold" in how:                            # stood on end, the grip at the origin
        d = hi - lo; ax = max(range(3), key=lambda i: d[i])
        o.data.transform(Matrix.Translation(-(lo + hi) / 2))
        if ax != 2: o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y" if ax == 0 else "X"))
        o.data.transform(Matrix.Scale(how["long"] / d[ax], 4))
        V = [v.co for v in o.data.vertices]; L = how["long"]
        thick = lambda a, b: max([math.hypot(v.x, v.y) for v in V if a < v.z / L < b] or [0])
        if thick(-0.5, -0.2) > thick(0.2, 0.5): o.data.transform(Matrix.Rotation(math.pi, 4, "X"))
        o.data.transform(Matrix.Translation((0, 0, L * (0.5 - how["hold"]))))
    else:
        k = high / (hi.z - lo.z) if high else 1.0
        o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation((-(lo.x + hi.x) / 2, -hi.y if "wall" in how else -(lo.y + hi.y) / 2, -lo.z)))
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "models", name + ".glb"), export_format="GLB", use_selection=True, export_image_format="NONE", export_yup=True, export_tangents=False)
    lo, hi = bounds(o)
    print("SCAN %s: %.2f x %.2f x %.2f, %d triangles" % (name, *(hi - lo), sum(len(p.vertices) - 2 for p in o.data.polygons)))


for k, a in JOBS.items():
    if not WANT or k in WANT: build(k, *a)
