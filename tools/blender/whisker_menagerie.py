"""Whisker Alley's small animals and the ornament of the fish tank, made light enough for the game from models and scans
published under CC BY 4.0 or CC0 (Objaverse mirror of Sketchfab; authors in CREDITS.md and art/textures/README.md):
  ryukin.glb, comet.glb  goldfish by somitsu           eel.glb       giant mottled eel by ffishAsia-and-floraZia (CC0)
  parakeet.glb           monk parakeet, MUVHN          mouse.glb     house mouse by jc.sekinger
  castle.glb             Clifford's Tower by chrisbibb
Everything faces -X (the castle faces -Y), z up; materials are named pet_<name>[_fins], their pictures saved as
pet_<name>[_fins]_col.jpg/png and _nrm.jpg.
Run: ANIMALS_SRC=<folder> blender -b --factory-startup -P tools/blender/whisker_menagerie.py -- <models> <textures> <name>"""
import bpy, bmesh, math, os, sys
import numpy as np
from mathutils import Matrix, Vector

models, textures, name = sys.argv[sys.argv.index("--") + 1:][:3]
SRC = os.environ.get("ANIMALS_SRC", ".")
FACES = {"ryukin": 0, "comet": 0, "eel": 7000, "parakeet": 14000, "mouse": 12000, "castle": 16000}[name]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name + ".glb"))
dg = bpy.context.evaluated_depsgraph_get()
parts = []
for o in [o for o in bpy.data.objects if o.type == "MESH" and o.name != "Icosphere"]:
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    me.transform(o.matrix_world)
    n = bpy.data.objects.new("part", me)
    n["fins"] = int("Fins" in me.materials[0].name or (name == "comet" and "Eyes" not in me.materials[0].name and len(me.polygons) != 2256))
    parts.append(n)


def picture(socket, depth=0):
    """The first picture upstream of a socket."""
    for l in socket.links:
        if l.from_node.type == "TEX_IMAGE":
            return l.from_node.image
        for s in l.from_node.inputs if depth < 5 else []:
            im = picture(s, depth + 1)
            if im:
                return im


def save(mat, suffix):
    """The colour (with its alpha) and the normal map of a material."""
    b = next(n for n in mat.node_tree.nodes if n.type in ("BSDF_PRINCIPLED", "EMISSION"))
    for kind, socket in (("col", "Base Color"), ("col", "Emission Color"), ("col", "Color"), ("nrm", "Normal")):
        im = picture(b.inputs[socket]) if socket in b.inputs else None
        if im is None or kind == "col" and b.get("saved"):
            continue
        b["saved"] = 1
        png = kind == "col" and "fins" in suffix
        old, im = im, bpy.data.images.new("copy", im.size[0], im.size[1], alpha=png)   # a copy of a packed picture keeps its format
        im.colorspace_settings.name = old.colorspace_settings.name
        px = np.empty(len(old.pixels), np.float32)
        old.pixels.foreach_get(px)
        im.pixels.foreach_set(px)
        im.filepath_raw = os.path.join(textures, "pet_%s%s_%s.%s" % (name, suffix, kind, "png" if png else "jpg"))
        im.file_format = "PNG" if png else "JPEG"
        im.save()


out, plain = {}, []
for p in parts:
    suffix = "_fins" if p["fins"] else "_eyes" if "Eyes" in p.data.materials[0].name else ""
    if not suffix:                              # a scan in several pictures: pet_eel, pet_eel_2, pet_eel_3
        src = p.data.materials[0].name
        plain += [] if src in plain else [src]
        suffix = "" if plain.index(src) == 0 else "_%d" % (plain.index(src) + 1)
    if suffix not in out:
        save(p.data.materials[0], suffix)
        out[suffix] = bpy.data.materials.new("pet_" + name + suffix)
    p.data.materials.clear()
    p.data.materials.append(out[suffix])
for o in list(bpy.data.objects):
    if o not in parts:
        bpy.data.objects.remove(o)
for p in parts:
    bpy.context.scene.collection.objects.link(p)
    p.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
if len(parts) > 1:
    bpy.ops.object.join()
o = bpy.context.view_layer.objects.active
me = o.data
if FACES:
    bm = bmesh.new()
    bm.from_mesh(me)
    size = max(np.ptp([v.co[i] for v in bm.verts]) for i in range(3))
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=size * 1e-6)
    bm.verts.ensure_lookup_table()
    seen, best = set(), []                      # keep the largest piece: scans carry a colour chart or a scale beside them
    for v in bm.verts:
        if v in seen:
            continue
        stack, piece = [v], []
        seen.add(v)
        while stack:
            a = stack.pop()
            piece.append(a)
            for e in a.link_edges:
                b = e.other_vert(a)
                if b not in seen:
                    seen.add(b)
                    stack.append(b)
        best.append(piece)
    best.sort(key=len, reverse=True)
    keep = set(best[0]) if name in ("eel", "parakeet") else {v for p in best for v in p}
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v not in keep], context="VERTS")
    bm.to_mesh(me)
    bm.free()


def co():
    a = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


V = co()
if name in ("ryukin", "comet", "parakeet"):     # they face -Y
    V = V[:, [1, 0, 2]] * (1, -1, 1)
    if name == "parakeet":
        xy = V[:, :2] - V[:, :2].mean(0)
        f = np.linalg.eigh(np.cov(xy.T))[1][:, 1]
        f = f if f[0] > 0 else -f
        c, s = f
        V[:, :2] = V[:, :2] @ np.array([[c, -s], [s, c]])
if name == "eel":
    m = V.mean(0)
    f = np.linalg.eigh(np.cov((V - m)[::7].T))[1][:, 2]
    t = (V - m) @ f
    if np.ptp(((V - m) @ np.array([0, 0, 1]))[t > np.quantile(t, 0.93)]) < np.ptp(((V - m) @ np.array([0, 0, 1]))[t < np.quantile(t, 0.07)]):
        f = -f                                  # the tail is the deep end
    up = np.array([0, 0, 1.0]) - f * f[2]
    up /= np.linalg.norm(up)
    V = (V - m) @ np.stack([f, np.cross(up, f), up]).T
if name == "castle":                            # the keep on a little of its mound
    c = V[V[:, 2] > np.quantile(V[:, 2], 0.9)].mean(0)
    V = V - (c[0], c[1], V[:, 2].min())
lo, hi = V.min(0), V.max(0)
k = {"ryukin": 0.085, "comet": 0.1}.get(name) or {"eel": 1.25, "mouse": 0.5, "castle": 3.6}.get(name, 0) / (hi - lo)[0] or 0.47 / (hi - lo)[2]
V = V * k
lo, hi = lo * k, hi * k
if name in ("ryukin", "comet"):
    V -= ((0.0 if name == "comet" else 0.08) + lo[0] + 0.42, 0, 0)
    V[:, 2] += 0.04
elif name == "parakeet":
    V -= ((lo[0] + hi[0]) / 2 - 0.04, (lo[1] + hi[1]) / 2, lo[2] + 0.172 + 0.0)
    feet = V[(V[:, 2] < -0.0) & (V[:, 0] < 0.05)]
    V[:, 2] += -0.172 - np.quantile(feet[:, 2], 0.03)
elif name == "mouse":
    V -= (lo[0] + 0.16, (lo[1] + hi[1]) / 2, lo[2] + 0.055)
elif name == "eel":
    V -= ((lo[0] + hi[0]) / 2, 0, 0)
me.vertices.foreach_set("co", V.ravel())
me.update()
if name == "castle":
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if math.hypot(v.co.x, v.co.y) > 1.05], context="VERTS")
    bm.to_mesh(me)
    bm.free()
if FACES and len(me.polygons) > FACES:
    m = o.modifiers.new("d", "DECIMATE")
    m.ratio = FACES / len(me.polygons)
    bpy.ops.object.modifier_apply(modifier="d")
for p in o.data.polygons:
    p.use_smooth = True
if name in ("ryukin", "comet"):                 # the eyes look out sideways: their picture laid flat on each side
    centre, me = {"ryukin": (0.39, 0.222), "comet": (0.65, 0.084)}[name], o.data
    slot = [m.name for m in me.materials].index("pet_%s_eyes" % name)
    for side in (-1, 1):
        fs = [p for p in me.polygons if p.material_index == slot and p.center.y * side > 0]
        P = np.array([me.vertices[v].co[:] for p in fs for v in p.vertices])
        m, r = (P.min(0) + P.max(0)) / 2, np.ptp(P[:, [0, 2]], axis=0).max() / 2
        for p in fs:
            for l in p.loop_indices:
                c = me.vertices[me.loops[l].vertex_index].co
                me.uv_layers[0].data[l].uv = (centre[0] + (c.x - m[0]) / r * 0.07, centre[1] + (c.z - m[2]) / r * 0.07)
for uv in list(o.data.uv_layers)[1:]:           # spare ones from the source
    o.data.uv_layers.remove(uv)
o.name = o.data.name = name
V = np.array([v.co[:] for v in o.data.vertices])
print("pet", name, len(o.data.polygons), V.min(0).round(3), V.max(0).round(3), [m.name for m in o.data.materials])
bpy.ops.object.select_all(action="DESELECT")
o.select_set(True)
bpy.ops.export_scene.gltf(filepath=os.path.join(models, "pet_%s.glb" % name), use_selection=True, export_format="GLB", export_yup=True, export_image_format="NONE", export_vertex_color="NONE")
