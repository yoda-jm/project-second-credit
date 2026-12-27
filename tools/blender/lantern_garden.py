"""Lantern Links' garden, from CC0 scans (Poly Haven) made light enough for a game:
trees and shrubs: millions of leaves become a few hundred cards. Clusters of the scan's own twigs are photographed here
(colour with their inner shade, and a cut-out) into one sheet per plant, then set over the scan's own crown, their
normals leaning outwards so the crown is lit as one mass; the trunk and boughs are the scan's, thinned.
flowers, ground cover, grass, bench, rocks: the scan itself, thinned.
Run: blender -b --factory-startup -P tools/blender/lantern_garden.py -- <out models dir> <Poly Haven downloads> [name ...]
Pictures go to <out>/../textures (leaf_<name>.png). Origins at the ground, metres.
"""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
import photoreal as PH

OUT, SRC = sys.argv[sys.argv.index("--") + 1:][:2]
TEX = os.path.join(OUT, "..", "textures")
SHEET = 1024


def load(asset, pick=None):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, "models", asset, asset + ".gltf"))
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    use = new if pick is None else [new[i] for i in pick]
    K.deselect()
    for o in use:
        o.select_set(True)
    bpy.context.view_layer.objects.active = use[0]
    if len(use) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.parent = None
    o.data = o.data.copy()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for x in list(bpy.data.objects):
        if x is not o:
            bpy.data.objects.remove(x, do_unlink=True)
    return o


def verts_of(o):
    a = np.empty(len(o.data.vertices) * 3, dtype=np.float32)
    o.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def settle(o, size, axis=2, spin=0.0):
    """Scaled so that it measures `size` along the axis, standing on the ground at the origin."""
    v = verts_of(o)
    lo, hi = v.min(0), v.max(0)
    foot = v[v[:, 2] < lo[2] + 0.03 * (hi[2] - lo[2])].mean(0) if axis == 2 else (lo + hi) / 2
    k = size / (hi[axis] - lo[axis])
    o.data.transform(Matrix.Rotation(spin, 4, "Z") @ Matrix.Scale(k, 4) @ Matrix.Translation((-foot[0], -foot[1], -lo[2])))


def cutout(asset, m):
    """The cut-out picture for a material of a downloaded plant (the .gltf leaves it out)."""
    if asset in ("jacaranda_tree", "island_tree_02", "tree_small_02") and "leaves" not in m.name:
        return None
    if asset.startswith("fir_") and "twigs" not in m.name:
        return None
    d = os.path.join(SRC, "models", asset)
    for f in ("leaves_alpha.png", "twigs_alpha.png", "Alpha.png", "opacity.png", "Mask.png", "opacity.jpg", "Mask.jpg"):
        if os.path.exists(os.path.join(d, f)):
            return os.path.join(d, f)
    return None


def bare(m, alpha=None, shade=True):
    """The material as a flat picture: its colour, darkened where leaf hides leaf, and its cut-out."""
    nt = m.node_tree
    p = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    col = p.inputs["Base Color"].links[0].from_socket if p.inputs["Base Color"].links else None
    alp = p.inputs["Alpha"].links[0].from_socket if p.inputs["Alpha"].links else None
    if alpha:
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(alpha, check_existing=True)
        t.image.colorspace_settings.name = "Non-Color"
        alp = t.outputs[0]
    em = nt.nodes.new("ShaderNodeEmission")
    ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.25
    ao.samples = 8
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 0.8 if shade else 0.0
    cs = [i for i in mix.inputs if i.type == "RGBA"]
    if col:
        nt.links.new(col, cs[0])
    nt.links.new(ao.outputs["AO"], cs[1])
    nt.links.new([o for o in mix.outputs if o.type == "RGBA"][0], em.inputs[0])
    tr = nt.nodes.new("ShaderNodeBsdfTransparent")
    ms = nt.nodes.new("ShaderNodeMixShader")
    if alp:
        nt.links.new(alp, ms.inputs[0])
    else:
        ms.inputs[0].default_value = 1.0
    nt.links.new(tr.outputs[0], ms.inputs[1])
    nt.links.new(em.outputs[0], ms.inputs[2])
    out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
    nt.links.new(ms.outputs[0], out.inputs[0])


def sheet(o, asset, name, centres, r):
    """Photographs a ball of twigs round each centre: four pictures on one sheet, [0..1] squares of half a sheet."""
    for m in o.data.materials:
        bare(m, cutout(asset, m))
    sc = bpy.context.scene
    PH._device()
    sc.cycles.samples = 24
    sc.cycles.use_denoising = False
    sc.cycles.transparent_max_bounces = 24
    sc.render.film_transparent = True
    sc.view_settings.view_transform = "Standard"
    sc.render.resolution_x = sc.render.resolution_y = SHEET // 2
    sc.render.image_settings.file_format = "PNG"
    sc.render.image_settings.color_mode = "RGBA"
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    sc.collection.objects.link(cam)
    sc.camera = cam
    cam.data.type = "ORTHO"
    cam.data.ortho_scale = 2 * r
    full = np.zeros((SHEET, SHEET, 4), dtype=np.float32)
    v = verts_of(o)
    src = o.data
    for i, c in enumerate(centres):
        # keep only the twigs in the ball
        me = src.copy()
        o.data = me
        d = np.linalg.norm(v - np.array(c, dtype=np.float32), axis=1)
        jag = d + 0.12 * r * np.sin(v[:, 0] * 23 / r * 0.3) * np.cos(v[:, 2] * 19 / r * 0.3)
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.verts.ensure_lookup_table()
        far = np.nonzero(jag > r * 0.97)[0]
        bmesh.ops.delete(bm, geom=[bm.verts[k] for k in far], context="VERTS")
        bm.to_mesh(me)
        bm.free()
        a = math.atan2(c[1], c[0])
        out = Vector((math.cos(a), math.sin(a), 0.25)).normalized()
        cam.location = Vector(c) + out * (r * 6)
        cam.rotation_euler = out.to_track_quat("Z", "Y").to_euler()
        cam.data.clip_end = r * 20
        f = os.path.join(TEX, "_c.png")
        sc.render.filepath = f
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(f)
        a4 = np.empty((SHEET // 2) ** 2 * 4, dtype=np.float32)
        im.pixels.foreach_get(a4)
        a4 = a4.reshape(SHEET // 2, SHEET // 2, 4)
        bpy.data.images.remove(im)
        os.remove(f)
        y, x = divmod(i, 2)
        h = SHEET // 2
        full[y * h:(y + 1) * h, x * h:(x + 1) * h] = a4
        o.data = src
        bpy.data.meshes.remove(me)
        print("  picture %d of %s: %.0f%% covered" % (i, name, 100 * (a4[:, :, 3] > 0.5).mean()))
    # colour bleeds under the cut-out, so no dark rim shows when it shrinks
    rgb, al = full[:, :, :3].copy(), full[:, :, 3]
    solid = al > 0.35
    mean = rgb[solid].mean(0)
    fill = np.where(solid[..., None], rgb, 0)
    w = solid.astype(np.float32)
    for _ in range(24):
        nb = sum(np.roll(fill * w[..., None], s, ax) for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)))
        nw = sum(np.roll(w, s, ax) for s, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)))
        grow = (w == 0) & (nw > 0)
        fill[grow] = nb[grow] / nw[grow][:, None]
        w[grow] = 1
    fill[w == 0] = mean
    full[:, :, :3] = fill
    im = bpy.data.images.new("sheet", SHEET, SHEET, alpha=True)
    im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(full.ravel())
    im.filepath_raw = os.path.join(TEX, "leaf_%s.png" % name)
    im.file_format = "PNG"
    im.save()


def plant(asset, name, size, r, cards, wood_tris, leaf_words=("leaves",), pick=None, seed=1, spin=0.0, low=0.0):
    """A tree or shrub `size` tall. r: the radius of a photographed cluster; cards: how many go on."""
    rnd = random.Random(seed)
    o = load(asset, pick)
    settle(o, size, spin=spin)
    v = verts_of(o)
    mi = np.empty(len(o.data.polygons), dtype=np.int32)
    o.data.polygons.foreach_get("material_index", mi)
    names = [m.name for m in o.data.materials]
    leaf_m = [i for i, n in enumerate(names) if any(w in n for w in leaf_words)] or list(range(len(names)))
    cen = np.empty(len(o.data.polygons) * 3, dtype=np.float32)
    o.data.polygons.foreach_get("center", cen)
    cen = cen.reshape(-1, 3)
    leaves = cen[np.isin(mi, leaf_m)]
    # cards sit where the leaves are, evenly
    np.random.seed(seed)
    pool = leaves[np.random.choice(len(leaves), min(60000, len(leaves)), replace=False)]
    spots = [pool[0]]
    dist = np.linalg.norm(pool - spots[0], axis=1)
    while len(spots) < cards:                             # farthest first
        k = int(np.argmax(dist * (0.75 + 0.5 * np.random.rand(len(pool)))))
        spots.append(pool[k])
        dist = np.minimum(dist, np.linalg.norm(pool - pool[k], axis=1))
    mid = leaves.mean(0)
    ext = np.percentile(np.abs(leaves - mid), 97, axis=0)
    # photograph the four densest balls near the outside
    best = []
    for s in spots:
        q = (s - mid) / ext
        if np.linalg.norm(q) < 0.45:
            continue
        best.append((int((np.linalg.norm(pool - s, axis=1) < r * 0.8).sum()), tuple(s)))
    best.sort(reverse=True)
    chosen = []
    for n, s in best:
        if all(np.linalg.norm(np.array(s) - np.array(c)) > r * 1.2 for c in chosen):
            chosen.append(s)
        if len(chosen) == 4:
            break
    while len(chosen) < 4:
        chosen.append(chosen[0])
    sheet(o, asset, name, chosen, r)
    # the wood
    wood = None
    if wood_tris:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in leaf_m], context="FACES")
        # twigs that the pictures carry already: loose pieces too small to matter
        seen, drop = set(), []
        for f in bm.faces:
            if f in seen:
                continue
            st, isl = [f], []
            seen.add(f)
            while st:
                g = st.pop()
                isl.append(g)
                for e in g.edges:
                    for h in e.link_faces:
                        if h not in seen:
                            seen.add(h)
                            st.append(h)
            zs = [p.co for g in isl for p in g.verts]
            sp = max(max(p[i] for p in zs) - min(p[i] for p in zs) for i in range(3))
            if sp < size * 0.09:
                drop += isl
        bmesh.ops.delete(bm, geom=drop, context="FACES")
        me = bpy.data.meshes.new("wood")
        bm.to_mesh(me)
        bm.free()
        wood = bpy.data.objects.new("wood", me)
        bpy.context.scene.collection.objects.link(wood)
        K.select(wood)
        n = K.tris(wood)
        if n > wood_tris:
            m = wood.modifiers.new("d", "DECIMATE")
            m.ratio = wood_tris / n
            bpy.ops.object.modifier_apply(modifier=m.name)
        me.materials.clear()
        me.materials.append(bpy.data.materials.new("bark"))
        bpy.ops.object.shade_smooth()
    # the cards: two crossed, bowed squares each
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    nrm = []
    for i, s in enumerate(spots):
        s = Vector(s)
        q = Vector([(s[k] - mid[k]) / max(ext[k], 1e-3) for k in range(3)])
        outw = Vector((q.x, q.y, q.z * 0.8 + 0.35)).normalized()
        cell = rnd.randrange(4)
        cx, cy = cell % 2 * 0.5, cell // 2 * 0.5
        rr = r * rnd.uniform(0.85, 1.2)
        flip = rnd.random() < 0.5
        roll = rnd.uniform(-0.5, 0.5)
        for t in range(2):
            face = (outw + Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.uniform(-0.3, 0.3)))).normalized()
            if t:
                face = face.cross(Vector((0, 0, 1))).normalized() * 0.9 + Vector((0, 0, rnd.uniform(-0.3, 0.3)))
                face.normalize()
            side = Vector((0, 0, 1)).cross(face)
            side = side.normalized() if side.length > 0.05 else Vector((1, 0, 0))
            up = face.cross(side)
            side, up = side * math.cos(roll) + up * math.sin(roll), up * math.cos(roll) - side * math.sin(roll)
            g = {}
            for a in range(3):
                for b in range(3):
                    u, w = a - 1, b - 1
                    p = s + side * (u * rr) + up * (w * rr) - face * (0.22 * rr * (u * u + w * w))
                    p.z = max(p.z, low)
                    vv = bm.verts.new(p)
                    g[a, b] = vv
            for a in range(2):
                for b in range(2):
                    f = bm.faces.new((g[a, b], g[a + 1, b], g[a + 1, b + 1], g[a, b + 1]))
                    for l, (x, y) in zip(f.loops, ((a, b), (a + 1, b), (a + 1, b + 1), (a, b + 1))):
                        xx = 2 - x if flip else x
                        l[uv].uv = (cx + xx * 0.25 * 0.996 + 0.001, cy + y * 0.25 * 0.996 + 0.001)
                        pq = l.vert.co - Vector(mid)
                        nrm.append((outw * 0.75 + Vector([pq[k] / max(ext[k], 1e-3) for k in range(3)]) * 0.5 + Vector((0, 0, 0.25))).normalized())
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    leaf = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(leaf)
    me.materials.append(bpy.data.materials.new("leaf_" + name))
    # how deep inside the crown: the heart of it is dark
    ca = me.color_attributes.new("Shade", "BYTE_COLOR", "CORNER")
    for l in me.loops:
        p = me.vertices[l.vertex_index].co
        q = Vector([(p[k] - mid[k]) / max(ext[k], 1e-3) for k in range(3)])
        k = min(1.0, 0.35 + 0.6 * q.length + 0.15 * max(-1, min(1, q.z)))
        ca.data[l.index].color = (k, k, k, 1)
    me.normals_split_custom_set(nrm)
    bpy.data.objects.remove(o, do_unlink=True)
    if wood:
        PH.shade(wood, 1.0)
        wood.name = "wood"
        PH.export_glb(leaf, name, [(wood, leaf)])
    else:
        PH.export_glb(leaf, name)


def small(asset, pick, name, size, tris, axis=2):
    o = load(asset, pick)
    settle(o, size, axis)
    n = K.tris(o)
    if n > tris:
        m = o.modifiers.new("d", "DECIMATE")
        m.ratio = tris / n
        K.select(o)
        bpy.ops.object.modifier_apply(modifier=m.name)
    o.data.materials.clear()
    o.data.materials.append(bpy.data.materials.new("scan_" + asset))
    for p in o.data.polygons:
        p.material_index = 0
    o.name = o.data.name = name
    PH.export_glb(o, name)


JOBS = {
    "tree_jacaranda": lambda: plant("jacaranda_tree", "tree_jacaranda", 6.0, 0.85, 330, 5000, seed=3),
    "tree_oak": lambda: plant("island_tree_02", "tree_oak", 5.2, 0.75, 330, 6000, seed=5),
    "tree_slim": lambda: plant("tree_small_02", "tree_slim", 5.6, 0.6, 260, 4000, seed=7),
    "bush_round": lambda: plant("searsia_burchellii", "bush_round", 0.85, 0.2, 170, 0, pick=[1], seed=9),
    "bush_tall": lambda: plant("searsia_lucida", "bush_tall", 1.15, 0.22, 130, 0, pick=[1], seed=11),
    "gazania_a": lambda: small("flower_gazania", [3], "gazania_a", 0.3, 900, axis=0),
    "gazania_b": lambda: small("flower_gazania", [2], "gazania_b", 0.26, 752, axis=0),
    "periwinkle_a": lambda: small("periwinkle_plant", [1], "periwinkle_a", 0.24, 900),
    "periwinkle_b": lambda: small("periwinkle_plant", [4], "periwinkle_b", 0.28, 1300),
    "mauve_a": lambda: small("leipoldtia_schultzei", [2], "mauve_a", 0.3, 3000, axis=0),
    "clover_a": lambda: small("celandine_01", [2], "clover_a", 0.42, 1500, axis=0),
    "clover_b": lambda: small("celandine_01", [3], "clover_b", 0.36, 1200, axis=0),
    "grass_a": lambda: small("grass_medium_01", [0], "grass_a", 0.12, 260),
    "grass_b": lambda: small("grass_medium_01", [2], "grass_b", 0.13, 330),
    "grass_c": lambda: small("grass_medium_01", [6], "grass_c", 0.11, 260),
    "bench": lambda: small("painted_wooden_bench", None, "bench", 1.3, 700, axis=0),
    "rock_a": lambda: small("rock_moss_set_02", [0], "rock_a", 0.6, 1800, axis=0),
    "rock_b": lambda: small("rock_moss_set_02", [2], "rock_b", 0.75, 1800, axis=0),
    "rock_c": lambda: small("rock_moss_set_02", [4], "rock_c", 0.5, 1500, axis=0),
}

if __name__ == "__main__":
    K.OUT = OUT
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TEX, exist_ok=True)
    want = sys.argv[sys.argv.index("--") + 3:]
    for k, fn in JOBS.items():
        if not want or k in want:
            K.reset()
            fn()
