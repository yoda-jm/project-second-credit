"""Whisker Alley's furniture and street things, from CC0 scans (Poly Haven models, glTF 1k): each becomes one light mesh
at the size of the game's platforms, its pictures beside it. The view gives them their materials (view3d/whisker_photo.gd).
Run: blender -b --factory-startup -P tools/blender/whisker_scans.py -- <art dir> <Poly Haven downloads> [name ...]
Writes <art>/models/<name>.glb (materials named scan_<picture>) and <art>/textures/scan_<picture>_{col,nrm,arm}.jpg.
Origin: the middle of the foot, on the floor (wall things: the middle of the back). Front towards -Y.
"""
import bpy, os, sys
from mathutils import Matrix, Vector

ART, SRC = sys.argv[sys.argv.index("--") + 1:][:2]
WANT = sys.argv[sys.argv.index("--") + 3:]

# name: scan, target width and height in metres (None: keep the proportions), triangles, picture size, options
#   parts: only the meshes whose name contains one of these; seat: the height given is the seat's, at this share of the whole
JOBS = {
    "chair": ("dining_chair_02", None, 1.8, 5000, 1024, {"seat": 0.515}),
    "cabinet": ("GothicCabinet_01", 1.75, 3.4, 6000, 1024, {}),
    "dresser": ("GothicCommode_01", 2.4, 2.4, 3897, 1024, {}),
    "nightstand": ("ClassicNightstand_01", 1.7, 2.4, 2002, 1024, {}),
    "bookcase": ("wooden_bookshelf_worn", 1.55, 3.0, 4000, 1024, {}),
    "console": ("ClassicConsole_01", 2.6, 1.5, 6000, 1024, {}),
    "bench": ("WoodenTable_01", 3.6, 1.0, 952, 1024, {}),
    "stool": ("Ottoman_01", 1.6, 1.4, 4000, 1024, {}),
    "books": ("book_encyclopedia_set_01", None, 0.42, 5000, 1024, {}),
    "vase": ("antique_ceramic_vase_01", None, 0.62, 1800, 512, {}),
    "brass_vase": ("brass_vase_01", None, 0.6, 2200, 512, {}),
    "plant": ("potted_plant_02", None, 2.3, 16000, 1024, {}),
    "chandelier": ("Chandelier_01", None, 1.7, 14000, 1024, {}),
    "frame_wide": ("fancy_picture_frame_01", None, 1.35, 938, 1024, {"wall": True}),
    "frame_tall": ("fancy_picture_frame_02", None, 1.75, 6000, 1024, {"wall": True}),
    "trash_can": ("metal_trash_can", None, 1.15, 6000, 1024, {"pick_x": 1}),
    "lamp": ("street_lamp_01", None, 4.3, 9000, 1024, {}),
    "broom": ("wooden_broom", None, 1.7, 5000, 512, {}),
    "boot": ("rubber_boots", None, 0.42, 3000, 512, {"pick_x": 0}),
    "trashbag": ("trashbag", None, 0.8, 2500, 512, {}),
}


def picture(img, path, size):
    im = img.copy()
    k = size / max(im.size)
    if k < 1:
        im.scale(max(1, round(im.size[0] * k)), max(1, round(im.size[1] * k)))
    sc = bpy.context.scene
    has_alpha = path.endswith(".png")
    sc.render.image_settings.file_format = "PNG" if has_alpha else "JPEG"
    sc.render.image_settings.color_mode = "RGBA" if has_alpha else "RGB"
    sc.render.image_settings.quality = 88
    sc.view_settings.view_transform = "Standard"
    im.save_render(path, scene=sc)      # im.save() keeps the source's format whatever the name says
    bpy.data.images.remove(im)


def source(sock, seen=0):
    """The image feeding a socket, through whatever stands between."""
    for l in sock.links:
        n = l.from_node
        if n.type == "TEX_IMAGE":
            return n.image
        for s in n.inputs:
            if seen < 5 and s.is_linked:
                r = source(s, seen + 1)
                if r:
                    return r
    return None


def bounds(o):
    pts = [o.matrix_world @ v.co for v in o.data.vertices]
    return [Vector([f(p[k] for p in pts) for k in range(3)]) for f in (min, max)]


def build(name, scan, w, h, tris, size, opt):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, scan, scan + ".gltf"))
    me = [o for o in bpy.data.objects if o.type == "MESH"]
    for o in me:
        o.data = o.data.copy()
        bpy.context.view_layer.update()
        o.data.transform(o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix()
    if "pick_x" in opt:      # several copies side by side: the ones standing round the n-th place
        mid = lambda o: sum(bounds(o), Vector()).x / 2
        lo, hi = min(bounds(o)[0].x for o in me), max(bounds(o)[1].x for o in me)
        half = [o for o in me if (mid(o) > (lo + hi) / 2) == bool(opt["pick_x"])]
        me = half
    if "parts" in opt:
        me = [o for o in me if any(p in o.name for p in opt["parts"])]
    for o in list(bpy.data.objects):
        if o not in me:
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="DESELECT")
    for o in me:
        o.select_set(True)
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
    d = hi - lo
    kz = h / (d.z * opt.get("seat", 1.0))
    kx = w / d.x if w else kz
    foot = Vector(((lo.x + hi.x) / 2, hi.y if opt.get("wall") else (lo.y + hi.y) / 2, (lo.z + hi.z) / 2 if opt.get("wall") else lo.z))
    o.data.transform(Matrix.Diagonal((kx, min(kx, kz), kz, 1)) @ Matrix.Translation(-foot))
    bpy.ops.object.shade_smooth()
    for i, slot in enumerate(o.material_slots):
        mat = slot.material
        pic = mat.name.split(".")[0].lower()
        bsdf = next((x for x in mat.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
        got = []
        if bsdf:
            for key, sock in (("col", "Base Color"), ("nrm", "Normal"), ("arm", "Roughness")):
                img = source(bsdf.inputs[sock])
                if img:
                    cut = key == "col" and bsdf.inputs["Alpha"].is_linked
                    picture(img, os.path.join(ART, "textures", "scan_%s_%s.%s" % (pic, key, "png" if cut else "jpg")), size if key != "arm" else size // 2)
                    got.append(key + ("(cut)" if cut else ""))
            flat = tuple(round(x, 2) for x in bsdf.inputs["Base Color"].default_value[:3])
        clean = bpy.data.materials.new("scan_" + pic)
        slot.material = clean
        print("   ", clean.name, got, flat)
    o.name = o.data.name = name
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ART, "models", name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="NONE", export_yup=True, export_tangents=False)
    lo, hi = bounds(o)
    print("SCAN %s: %.2f x %.2f x %.2f, %d triangles" % (name, *(hi - lo), sum(len(p.vertices) - 2 for p in o.data.polygons)))


for k, (scan, w, h, tris, size, opt) in JOBS.items():
    if not WANT or k in WANT:
        build(k, scan, w, h, tris, size, opt)
