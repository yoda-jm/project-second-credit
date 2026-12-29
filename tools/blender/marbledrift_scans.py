"""The things standing round Marble Drift's courses, from CC0 scans (Poly Haven models, glTF 1k): each becomes one light mesh
in course units (1 = 27 mm, so 1 m = 37), its pictures beside it. view3d/drift_place.gd sets them out.
Run: blender -b --factory-startup -P tools/blender/marbledrift_scans.py -- <art dir> <Poly Haven downloads> [name ...]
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
UNIT = 37.0

# name: scan, triangles, picture size
JOBS = {
    "plane": ("hand_plane_no4", 9000, 1024), "saw": ("handsaw_wood", 4000, 1024), "mallet": ("wooden_hammer_01", 3000, 512),
    "tape": ("measuring_tape_01", 5000, 512), "drill": ("vintage_hand_drill", 9000, 1024), "screwdriver": ("screwdriver", 2500, 512),
    "tea": ("tea_set_01", 12000, 1024), "chess": ("chess_set", 26000, 1024), "duck": ("rubber_duck_toy", 4000, 512),
    "clock": ("alarm_clock_01", 7000, 512), "sungka": ("sungka_board", 7000, 512), "spectacles": ("round_spectacles", 5000, 512),
    "pot": ("planter_pot_clay", 4000, 1024), "watering": ("watering_can_metal_01", 8000, 1024), "gnome": ("garden_gnome", 9000, 1024),
    "trowel": ("trowel_01", 3000, 512), "gloves": ("garden_gloves_01", 7000, 512), "apple": ("food_apple_01", 1500, 512), "fern": ("fern_02", 14000, 1024),
    "goblets": ("brass_goblets", 8000, 512), "lemon": ("lemon", 2000, 512), "lighter": ("vintage_lighter", 4000, 512),
    "candle": ("brass_candleholders", 8000, 512), "watch": ("vintage_pocket_watch", 7000, 512),
    "wrench": ("adjustable_wrench", 4000, 512), "spanner": ("combination_wrench", 2500, 512), "vice": ("bench_vice_01", 9000, 1024), "pipe_wrench": ("pipe_wrench", 5000, 512),
    "hammer": ("cross_pein_hammer", 3000, 512), "oil": ("small_oil_can_01", 5000, 512),
    "lantern": ("wooden_lantern_01", 8000, 1024), "branches": ("dry_branches_medium_01", 9000, 512), "stone": ("stone_01", 3000, 512), "bucket": ("wooden_bucket_01", 5000, 1024),
    "bark": ("bark_debris_01", 5000, 512), "bowl": ("wooden_bowl_01", 2500, 512),
}


def build(name, scan, tris, size):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, scan, scan + ".gltf"))
    me = [o for o in bpy.data.objects if o.type == "MESH"]
    if name == "fern":                       # four plants: the fullest one
        me = [max(me, key=lambda o: len(o.data.polygons))]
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
