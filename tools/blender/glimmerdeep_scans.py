"""Glimmerdeep's scanned things, made light enough for the game:
  boulder_0..3, pebble_0..4, shovel, lantern   CC0 scans (Poly Haven); a boulder is rounded to fill its cell
  trolley, helmet                              CC BY 4.0, "Mining trolley" and "Miners helmet with carbide lamp" by shannen_art
  butterfly                                    CC BY 4.0, "Animated Flying Fluttering Butterfly Loop" by LasquetiSpice
  firefly                                      CC BY 4.0, "Firefly" by 1catalogue
(the last four from the Objaverse mirror of Sketchfab, see CREDITS.md). Every model is one mesh whose materials are named
scan_<name>; their pictures go to <textures>/scan_<name>_col.jpg|png, _nrm.jpg and _arm.jpg (shade, roughness, metal).
Insects: vertex colour R says how much a point belongs to a wing (the game beats them in a shader), G to the lantern.
Run: blender -b --factory-startup -P tools/blender/glimmerdeep_scans.py -- <models> <textures> <Poly Haven folder> <CC BY folder> [name ...]
"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector

OUT, TEX, PH, CC = sys.argv[sys.argv.index("--") + 1:][:4]
WANT = sys.argv[sys.argv.index("--") + 5:]


def load(path, frame=None, keep=lambda o: True):
    """Every mesh of a file, posed at a frame, joined in world space."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    if frame is not None:
        bpy.context.scene.frame_set(frame)
    dg = bpy.context.evaluated_depsgraph_get()
    parts = []
    for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere" and "LOD1" not in o.name and "LOD2" not in o.name and "LOD3" not in o.name and keep(o)]:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        me.transform(o.matrix_world)
        n = bpy.data.objects.new("part", me)
        n["from"] = o.name
        parts.append(n)
    for o in list(bpy.data.objects):
        if o not in parts:
            bpy.data.objects.remove(o)
    for n in parts:
        bpy.context.scene.collection.objects.link(n)
    return parts


def join(parts):
    bpy.ops.object.select_all(action="DESELECT")
    for p in parts:
        p.select_set(True)
        while len(p.data.uv_layers) > 1:
            p.data.uv_layers.remove(p.data.uv_layers[-1])
        if p.data.uv_layers:
            p.data.uv_layers[0].name = "UVMap"
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def thin(o, faces):
    n = len(o.data.polygons)
    if n > faces:
        bpy.context.view_layer.objects.active = o
        m = o.modifiers.new("d", "DECIMATE")
        m.ratio = faces / n
        bpy.ops.object.modifier_apply(modifier="d")
    for p in o.data.polygons:
        p.use_smooth = True


def pts(o):
    a = np.empty(len(o.data.vertices) * 3)
    o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def put(o, a):
    o.data.vertices.foreach_set("co", a.ravel())
    o.data.update()


def pictures(mat, name, size, alpha=False):
    """Saves what the material uses; the size of each picture is limited."""
    found = {}
    for n in mat.node_tree.nodes:
        if n.type != "TEX_IMAGE" or n.image is None:
            continue
        seen, todo = set(), [l.to_socket for l in mat.node_tree.links if l.from_node == n]
        while todo:
            s = todo.pop()
            if s.node.type == "BSDF_PRINCIPLED":
                k = {"Base Color": "col", "Normal": "nrm", "Roughness": "arm", "Metallic": "arm", "Emission Color": "glow"}.get(s.name)
                if k and k not in found:
                    found[k] = n.image
            elif s.node not in seen:
                seen.add(s.node)
                todo += [l.to_socket for l in mat.node_tree.links if l.from_node == s.node]
    for k, im in found.items():
        w = min(size if k != "arm" else size // 2, im.size[0])
        if tuple(im.size) != (w, w):
            im.scale(w, w)
        png = alpha and k == "col"
        sc = bpy.context.scene
        sc.view_settings.view_transform = "Standard" if k in ("col", "glow") else "Raw"
        sc.render.image_settings.file_format = "PNG" if png else "JPEG"
        sc.render.image_settings.color_mode = "RGBA" if png else "RGB"
        sc.render.image_settings.quality = 90
        im.save_render(os.path.join(TEX, "scan_%s_%s.%s" % (name, k, "png" if png else "jpg")), scene=sc)
    print("  pictures", name, sorted(found))


def rename(o, names):
    """Materials become scan_<name>, without their pictures."""
    for i, s in enumerate(o.material_slots):
        s.material = bpy.data.materials.new("scan_" + names[min(i, len(names) - 1)])


def export(o, name):
    o.name = o.data.name = name
    for m in list(o.modifiers):
        o.modifiers.remove(m)
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), use_selection=True, export_apply=True, export_animations=False,
                              export_yup=True, export_tangents=True, export_normals=True, export_vertex_color="ACTIVE" if o.data.color_attributes else "NONE")
    print("exported", name, len(o.data.polygons))


def boulder(name, asset, faces, rounder, turn=(0, 0, 0)):
    o = join(load(os.path.join(PH, asset, asset + ".gltf")))
    pictures(o.data.materials[0], name, 1024)
    thin(o, faces)
    o.data.transform(Matrix.Rotation(turn[0], 4, "X") @ Matrix.Rotation(turn[1], 4, "Y") @ Matrix.Rotation(turn[2], 4, "Z"))
    a = pts(o)
    a -= (a.max(0) + a.min(0)) / 2
    a /= (a.max(0) - a.min(0)) / 2                 # as wide as it is tall and deep
    r = np.linalg.norm(a, axis=1, keepdims=True)
    a = a / r * (r * (1 - rounder) + rounder)      # and most of the way to a ball
    put(o, a * 0.53)
    rename(o, [name])
    export(o, name)


def simple(name, path, faces, size=1024, axis=2, length=1.0, base=True, turn=None, frame=None, keep=lambda o: True, mats=None):
    o = join(load(path, frame, keep))
    names = mats or [name]
    for m, n in zip(o.data.materials, names):
        pictures(m, n, size)
    thin(o, faces)
    if turn:
        o.data.transform(turn)
    a = pts(o)
    lo, hi = a.min(0), a.max(0)
    c = (lo + hi) / 2
    if base:
        c[2] = lo[2]
    put(o, (a - c) * (length / (hi - lo)[axis]))
    rename(o, names)
    export(o, name)


def pebbles():
    f = os.path.join(PH, "namaqualand_stones_01/namaqualand_stones_01.gltf")
    names = sorted(o["from"] for o in load(f))
    for i, n in enumerate(names[:5]):
        o = join(load(f, keep=lambda q: q.name == n))
        if i == 0:
            pictures(o.data.materials[0], "pebble", 1024)
        thin(o, 90)
        a = pts(o)
        put(o, (a - (a.max(0) + a.min(0)) / 2) / (a.max(0) - a.min(0)).max())
        rename(o, ["pebble"])
        export(o, "pebble_%d" % i)


def colours(o, wing, light):
    c = o.data.color_attributes.new("Part", "FLOAT_COLOR", "POINT")
    c.data.foreach_set("color", np.stack([wing, light, np.zeros(len(wing)), np.ones(len(wing))], 1).ravel())
    o.data.color_attributes.active_color = c


def butterfly():
    """Taken where its wings lie flattest, then laid flat by hand: the shader does the beating."""
    path = os.path.join(CC, "bf_flut.glb")
    best = None
    load(path)
    bpy.ops.import_scene.gltf(filepath=path)
    end = int(max(a.frame_range[1] for a in bpy.data.actions))
    for f in range(0, end, 3):
        a = np.concatenate([pts(p) for p in load(path, f)])
        w = np.ptp(a, 0)
        k = max(w[0], w[1]) / w[2]
        if best is None or k > best[0]:
            best = (k, f, w)
    print("butterfly: frame", best)
    o = join(load(path, best[1]))
    for i, m in enumerate(o.data.materials):
        pictures(m, "butterfly" if i == 0 else "butterfly%d" % i, 1024, alpha=True)
    print("  materials", [m.name for m in o.data.materials])
    a = pts(o)
    np.save("/tmp/bf.npy", a) if os.environ.get("KEEP") else None
    c = (a.max(0) + a.min(0)) / 2
    a = (a - c) / max(np.ptp(a, 0)[:2])
    put(o, a)
    colours(o, np.clip((np.abs(a[:, 0]) - 0.03) / 0.03, 0, 1), np.zeros(len(a)))
    rename(o, ["butterfly" if i == 0 else "butterfly%d" % i for i in range(len(o.data.materials))])
    export(o, "butterfly")


def firefly():
    parts = load(os.path.join(CC, "ff_cat.glb"), 0)
    print("firefly parts", [(p["from"], len(p.data.vertices), [m.name for m in p.data.materials], pts(p).min(0).round(2), pts(p).max(0).round(2)) for p in parts])
    o = join(parts)
    names = ["firefly" if i == 0 else "firefly%d" % i for i in range(len(o.data.materials))]
    for m, n in zip(o.data.materials, names):
        pictures(m, n, 1024, alpha=True)
    a = pts(o)
    a = (a - (a.max(0) + a.min(0)) / 2) / max(np.ptp(a, 0))
    put(o, a)
    colours(o, np.clip((np.abs(a[:, 0]) - 0.07) / 0.05, 0, 1), np.zeros(len(a)))
    rename(o, names)
    export(o, "firefly")


g = lambda n: os.path.join(PH, n, n + ".gltf")
JOBS = {
    "boulder_0": lambda: boulder("boulder_0", "namaqualand_boulder_06", 2600, 0.5),
    "boulder_1": lambda: boulder("boulder_1", "namaqualand_boulder_04", 2600, 0.5),
    "boulder_2": lambda: boulder("boulder_2", "moon_rock_02", 2600, 0.45),
    "boulder_3": lambda: boulder("boulder_3", "namaqualand_boulder_03", 2600, 0.5),
    "pebbles": pebbles,
    "shovel": lambda: simple("shovel", g("rusted_spade_01"), 1800, length=1.0),
    "lantern": lambda: simple("lantern", g("Lantern_01"), 9000, length=0.62),
    "trolley": lambda: simple("trolley", os.path.join(CC, "trolley.glb"), 16000, axis=1, length=1.9, mats=["trolley", "trolley1", "trolley2"]),
    "helmet": lambda: simple("helmet", os.path.join(CC, "helmet.glb"), 7000, axis=1, length=0.31, mats=["helmet", "helmet1"]),
    "butterfly": butterfly,
    "firefly": firefly,
}
for k, fn in JOBS.items():
    if not WANT or k in WANT:
        fn()
