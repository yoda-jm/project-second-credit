"""Frostpeak's snowy spruces, grown from photographed sprigs (Poly Haven fir_tree_01, CC0).
A bough is a curved stem with side shoots of sprig cards and lumps of snow lying on them; a tree is whorls of boughs on
a scanned trunk. Two things come out of each tree:
  spruce_<n>.glb   the tree for close by: bent cards wearing pictures of the boughs (boughs_col, boughs_nrm)
  spruces_col, spruces_nrm   the same tree photographed from 8 sides at 2 heights, for everything further away
Normals are in the picture's own frame (right, up, towards the viewer), with the crown's shade in blue.
Usage: blender -b --factory-startup -P frostpeak_trees.py -- <sprig pictures> <out> [look]   (pictures go to <out>/tmp as PNG;
tools/art_frostpeak_textures.py packs them)"""
import bpy, bmesh, math, os, random, sys
import numpy as np
from mathutils import Matrix, Vector

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
LOOK = sys.argv[-1] == "look"
TMP = os.path.join(OUT, "tmp")
os.makedirs(TMP, exist_ok=True)
# the sprigs in their picture: x0, y0, x1, y1, foot x (thousandths), size in metres of 100 thousandths
SPRIGS = [(300, 398, 645, 776, 484), (630, 450, 962, 832, 789), (648, 36, 940, 370, 808), (185, 44, 430, 312, 305), (494, 258, 634, 400, 540)]
UNIT = 0.00125  # metres a thousandth: the big sprig is 47 cm long
VIEWS, RISES = 8, (6.0, 42.0)
CELL = (320, 640)
TREES = [  # name, height, reach of the lowest boughs, whorls, snow, seed
    ("a", 11.0, 2.35, 25, 0.62, 3), ("b", 12.5, 1.5, 33, 0.5, 11), ("c", 9.0, 2.2, 19, 0.75, 23), ("d", 12.0, 2.0, 28, 0.36, 31)]

bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene


# ---------------------------------------------------------------- materials: one shows its colour, its normal or its shade
PASS = bpy.data.node_groups.new("pass", "ShaderNodeTree")
PASS.interface.new_socket("v", in_out="OUTPUT", socket_type="NodeSocketFloat")
_v = PASS.nodes.new("ShaderNodeValue")
PASS.interface.new_socket("gap", in_out="OUTPUT", socket_type="NodeSocketFloat")
AXIS = PASS.nodes.new("ShaderNodeValue")   # the copies photographed together stand this far apart
AXIS.outputs[0].default_value = 1e4
_o = PASS.nodes.new("NodeGroupOutput")
PASS.links.new(_v.outputs[0], _o.inputs[0]); PASS.links.new(AXIS.outputs[0], _o.inputs[1])


def material(name, kind):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    N = lambda k, **a: [n := t.nodes.new("ShaderNode" + k), [setattr(n, i, j) for i, j in a.items()]][0]
    L = t.links.new
    geo, coord = N("NewGeometry"), N("TexCoord")
    alpha = None
    if kind == "sprig":
        im = N("TexImage", image=bpy.data.images.load(os.path.join(SRC, "twig_diff.jpg"), check_existing=True))
        al = N("TexImage", image=bpy.data.images.load(os.path.join(SRC, "twig_alpha.png"), check_existing=True))
        al.image.colorspace_settings.name = "Non-Color"
        # each sprig its own green; fresh snow dust on what faces up
        hs = N("HueSaturation")
        rnd = N("ObjectInfo")
        L(im.outputs[0], hs.inputs["Color"])
        hs.inputs["Saturation"].default_value = 0.78
        hs.inputs["Value"].default_value = 0.62
        noise = N("TexNoise")
        noise.inputs["Scale"].default_value = 11.0
        L(coord.outputs["Object"], noise.inputs["Vector"])
        ramp = N("MapRange")
        ramp.inputs[1].default_value, ramp.inputs[2].default_value = 0.52, 0.64
        ramp.inputs[4].default_value = 0.8
        L(noise.outputs[0], ramp.inputs[0])
        nz = N("SeparateXYZ"); L(geo.outputs["Normal"], nz.inputs[0])      # only on what faces up
        flat = N("MapRange"); L(nz.outputs[2], flat.inputs[0]); flat.inputs[1].default_value, flat.inputs[2].default_value = 0.35, 0.8
        dust = N("Math", operation="MULTIPLY"); L(ramp.outputs[0], dust.inputs[0]); L(flat.outputs[0], dust.inputs[1])
        mix = N("MixRGB")
        L(dust.outputs[0], mix.inputs[0]); L(hs.outputs[0], mix.inputs[1])
        mix.inputs[2].default_value = (0.78, 0.82, 0.88, 1)
        col, alpha = mix.outputs[0], al.outputs[0]
    elif kind == "bark":
        im = N("TexImage", image=bpy.data.images.load(os.path.join(SRC, "bark_diff.jpg"), check_existing=True))
        hs = N("HueSaturation")
        hs.inputs["Value"].default_value = 0.6
        L(im.outputs[0], hs.inputs["Color"])
        col = hs.outputs[0]
    else:
        rgb = N("RGB")
        rgb.outputs[0].default_value = (0.86, 0.885, 0.92, 1)
        col = rgb.outputs[0]
    # the normal: the surface's own, leaning on the crown's round shape so that a flat sprig is not lit like a sheet
    pos = N("SeparateXYZ"); L(geo.outputs["Position"], pos.inputs[0])
    grp = N("Group"); grp.node_tree = PASS
    # x from its own trunk: the copies stand at odd halves of the gap
    own = N("Math", operation="WRAP"); L(pos.outputs[0], own.inputs[0]); L(grp.outputs[1], own.inputs[1]); own.inputs[2].default_value = 0
    half = N("Math", operation="MULTIPLY_ADD"); L(grp.outputs[1], half.inputs[0]); half.inputs[1].default_value = -0.5; L(own.outputs[0], half.inputs[2]); own = half
    out = N("CombineXYZ"); L(own.outputs[0], out.inputs[0]); L(pos.outputs[1], out.inputs[1])
    no = N("VectorMath", operation="NORMALIZE"); L(out.outputs[0], no.inputs[0])
    up = N("VectorMath", operation="ADD"); L(no.outputs[0], up.inputs[0]); up.inputs[1].default_value = (0, 0, 0.55)
    s1 = N("VectorMath", operation="SCALE"); L(up.outputs[0], s1.inputs[0]); s1.inputs["Scale"].default_value = 0.4 if kind == "snow" else 0.8
    face = N("VectorMath", operation="SCALE"); L(geo.outputs["Normal"], face.inputs[0]); face.inputs["Scale"].default_value = 0.8 if kind == "snow" else 0.5
    add = N("VectorMath", operation="ADD"); L(s1.outputs[0], add.inputs[0]); L(face.outputs[0], add.inputs[1])
    nn = N("VectorMath", operation="NORMALIZE"); L(add.outputs[0], nn.inputs[0])
    vt = N("VectorTransform", vector_type="NORMAL", convert_from="WORLD", convert_to="CAMERA"); L(nn.outputs[0], vt.inputs["Vector"])
    en = N("VectorMath", operation="MULTIPLY_ADD"); L(vt.outputs[0], en.inputs[0])
    en.inputs[1].default_value, en.inputs[2].default_value = (0.5, 0.5, 0), (0.5, 0.5, 0)
    # shade: the deeper in the crown the darker (measured shade is no use, cut-out sprigs count as whole cards)
    rad = N("VectorMath", operation="LENGTH"); L(out.outputs[0], rad.inputs[0])
    room = N("Math", operation="MULTIPLY_ADD"); L(pos.outputs[2], room.inputs[0]); room.inputs[1].default_value, room.inputs[2].default_value = -0.19, 2.35
    lim = N("Math", operation="MAXIMUM"); L(room.outputs[0], lim.inputs[0]); lim.inputs[1].default_value = 0.3
    dv = N("Math", operation="DIVIDE"); L(rad.outputs["Value"], dv.inputs[0]); L(lim.outputs[0], dv.inputs[1])
    sep = N("SeparateXYZ"); L(en.outputs[0], sep.inputs[0])
    com = N("CombineXYZ"); L(sep.outputs[0], com.inputs[0]); L(sep.outputs[1], com.inputs[1]); L(dv.outputs[0], com.inputs[2])
    pick = N("MixRGB"); L(grp.outputs[0], pick.inputs[0]); L(col, pick.inputs[1]); L(com.outputs[0], pick.inputs[2])
    em = N("Emission"); L(pick.outputs[0], em.inputs[0])
    o = N("OutputMaterial")
    if alpha:
        tr, mx = N("BsdfTransparent"), N("MixShader")
        L(alpha, mx.inputs[0]); L(tr.outputs[0], mx.inputs[1]); L(em.outputs[0], mx.inputs[2]); L(mx.outputs[0], o.inputs[0])
    else:
        L(em.outputs[0], o.inputs[0])
    return m


MATS = {k: material(k, k) for k in ("sprig", "bark", "snow")}


# ---------------------------------------------------------------- boughs
def stem(t, length, droop, lift):
    """The bough's line: out along x, sagging under the snow, the tip turning up again."""
    x = t * length
    return Vector((x * (1 - 0.06 * droop * t), 0, -droop * length * 0.42 * t * t + lift * length * 0.2 * t ** 4))


def bough(i, length, seed, snow):
    rng = random.Random(seed)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    lumps = []
    fit = min(1.0, 0.3 + length * 0.55)  # small boughs have smaller sprigs
    droop, lift = rng.uniform(0.5, 0.95), rng.uniform(0.5, 1.0)

    def sprig(foot, along, up, size, k):
        size *= fit
        x0, y0, x1, y1, fx = SPRIGS[k]
        side = along.cross(up).normalized()
        up = side.cross(along).normalized()
        w, h = (x1 - x0) * UNIT * size, (y1 - y0) * UNIT * size
        rows = []
        for b in range(4):
            v = b / 3
            sag = -0.16 * h * v * v
            rows.append([(bm.verts.new(foot + along * (h * v) + side * ((u - (fx - x0) / (x1 - x0)) * w) + up * (sag - 0.10 * w * abs(2 * u - 1))),
                          ((x0 + (x1 - x0) * u) / 1000, 1 - (y1 - (y1 - y0) * v) / 1000)) for u in (0, 0.5, 1)])
        for b in range(3):
            for a in range(2):
                q = [rows[b][a], rows[b][a + 1], rows[b + 1][a + 1], rows[b + 1][a]]
                f = bm.faces.new([p for p, _ in q])
                f.smooth = True
                for l, (_, c) in zip(f.loops, q):
                    l[uv].uv = c
        if rng.random() < snow * 0.62:   # snow caught in the fork of the sprig
            a, b, k = rng.uniform(0.05, 0.3), rng.uniform(0.4, 0.85), rng.randint(4, 7)
            for q in range(k):
                v = a + (b - a) * q / k
                lumps.append((foot + along * h * v + side * w * rng.uniform(-0.05, 0.05) + up * (0.008 - 0.16 * h * v * v), rng.uniform(0.014, 0.034) * size))

    def line(a, b, r):   # a thin stem, three sided
        d = (b - a).normalized(); s = d.orthogonal().normalized(); q = d.cross(s)
        ring = [[bm.verts.new(p + (s * math.cos(k * 2.094) + q * math.sin(k * 2.094)) * r) for k in range(3)] for p in (a, b)]
        for k in range(3):
            f = bm.faces.new((ring[0][k], ring[0][(k + 1) % 3], ring[1][(k + 1) % 3], ring[1][k])); f.material_index = 1

    n = max(6, int(length / 0.075))
    prev = stem(0, length, droop, lift)
    for s in range(1, n + 1):
        t = s / n
        p = stem(t, length, droop, lift)
        line(prev, p, 0.011 * (1.15 - t) * length ** 0.8)
        d = (p - prev).normalized()
        prev_p, prev = prev, p
        if t < (0.16 if length > 1 else 0.05):
            continue
        env = min(1.0, (t - 0.08) * 3.2) * (1 - t) ** 0.62
        side = 1 if s % 2 else -1
        reach = length * 0.42 * env * rng.uniform(0.75, 1.15) + 0.1
        a = math.radians(rng.uniform(42, 60))
        out = (d * math.cos(a) + Vector((0, side, 0)) * math.sin(a) + Vector((0, 0, rng.uniform(-0.28, 0.02)))).normalized()
        m = max(1, round(reach / 0.2))
        q0 = p
        for j in range(m):
            q = p + out * reach * (j + 1) / m + Vector((0, 0, -0.10 * reach * ((j + 1) / m) ** 2))
            line(q0, q, 0.004 * fit)
            if j < m - 1:
                for sd in (-1, 1):
                    b = math.radians(rng.uniform(35, 60)) * sd
                    v = (out * math.cos(b) + Vector((0, 0, 1)).cross(out) * math.sin(b) + Vector((0, 0, rng.uniform(-0.35, 0.05)))).normalized()
                    sprig(q0.lerp(q, 0.5), v, Vector((rng.uniform(-.25, .25), rng.uniform(-.25, .25), 1)), rng.uniform(0.7, 1.05), rng.choice((2, 3, 1, 0)))
            q0 = q
        sprig(q0 - out * 0.05, (out + Vector((0, 0, rng.uniform(-0.2, 0.12)))).normalized(), Vector((rng.uniform(-.3, .3), 0, 1)), rng.uniform(0.8, 1.15), rng.choice((0, 1, 2, 0)))
        if rng.random() < snow * 0.7:
            for q in range(5):
                lumps.append((p.lerp(prev_p, q / 5) + Vector((0, rng.uniform(-.02, .02), 0.012)), rng.uniform(0.02, 0.045) * fit))
        if rng.random() < 0.85:   # a sprig hanging under the stem
            sprig(p, (d * 0.5 + Vector((0, side * 0.35, -0.8))).normalized(), Vector((1, 0, 0.3)), rng.uniform(0.6, 0.95), rng.choice((2, 3, 0)))
    sprig(prev - d * 0.05, (d + Vector((0, 0, 0.15))).normalized(), Vector((0, 0, 1)), 0.9, 0)
    me = bpy.data.meshes.new("bough%d" % i)
    bm.to_mesh(me); bm.free()
    me.materials.append(MATS["sprig"]); me.materials.append(MATS["bark"])
    # the snow: flattened balls run together, then roughened
    bm = bmesh.new()
    for c, r in lumps:
        bmesh.ops.create_icosphere(bm, subdivisions=2, radius=r, matrix=Matrix.Translation(c) @ Matrix.Rotation(rng.uniform(0, 3), 4, "Z") @ Matrix.Diagonal((1.6, 1.2, 0.75, 1)))
    sm = bpy.data.meshes.new("snow%d" % i)
    bm.to_mesh(sm); bm.free()
    so = bpy.data.objects.new("snow%d" % i, sm)
    sc.collection.objects.link(so)
    md = so.modifiers.new("r", "REMESH"); md.mode = "VOXEL"; md.voxel_size = 0.01; md.use_smooth_shade = True
    tex = bpy.data.textures.new("n%d" % i, "CLOUDS"); tex.noise_scale = 0.05
    dm = so.modifiers.new("d", "DISPLACE"); dm.texture = tex; dm.strength = 0.022; dm.mid_level = 0.55
    dg = bpy.context.evaluated_depsgraph_get()
    sn = bpy.data.meshes.new_from_object(so.evaluated_get(dg))
    sn.name = "snow_%d" % i
    sn.materials.clear(); sn.materials.append(MATS["snow"])
    bpy.data.objects.remove(so)
    return me, sn, (droop, lift)


SIZES = [(2.3, 0.7), (2.0, 0.5), (1.35, 0.7), (1.15, 0.45), (0.62, 0.65), (0.5, 0.4)]
BOUGHS = [bough(i, l, 50 + i, s) + (l,) for i, (l, s) in enumerate(SIZES)]
print("TREES boughs", [len(b[0].polygons) for b in BOUGHS], "snow", [len(b[1].polygons) for b in BOUGHS])


# ---------------------------------------------------------------- trees
def plan(h, reach, whorls, snow, seed):
    """Every bough's place: (which, matrix)."""
    rng = random.Random(seed)
    out = []
    z0 = 0.07 * h
    lean = [rng.uniform(0.82, 1.12) for _ in range(5)]   # one side fuller than the other
    for w in range(whorls):
        t = w / (whorls - 1)
        z = z0 + (h * 0.965 - z0) * (1 - (1 - t) ** 1.42)
        u = (h * 0.965 - z) / (h * 0.965 - z0)     # how far below the tip: a straight-sided spire, thin at the top
        l = (reach * u ** 0.88 * (0.78 + 0.22 * min(1, t * 9)) + 0.05) * rng.uniform(0.8, 1.12)
        n = 8 if t < 0.55 else (9 if t < 0.9 else 7)
        a0 = rng.uniform(0, 6.28)
        for k in range(n):
            ll = l * rng.uniform(0.72, 1.16) * lean[k * 5 // n]
            if rng.random() < 0.09:
                continue
            pair = 0 if ll > 1.65 else (2 if ll > 0.85 else 4)
            which = pair + (0 if rng.random() < snow else 1)
            s = ll / BOUGHS[which][3]
            pitch = math.radians(-22 + 66 * t ** 1.6 + rng.uniform(-7, 7))   # low boughs hang, the top ones reach up
            m = Matrix.Translation((0, 0, z + rng.uniform(-0.12, 0.12))) @ Matrix.Rotation(a0 + 6.283 * k / n + rng.uniform(-.25, .25), 4, "Z") @ Matrix.Rotation(-pitch, 4, "Y") @ Matrix.Rotation(rng.uniform(-.2, .2), 4, "X") @ Matrix.Diagonal((s, s, s, 1))
            out.append((which, m))
    return out


def trunk(h, sides=10):
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    rings = []
    for k in range(9):
        t = k / 8
        r = 0.021 * h * (1 - t) ** 1.25 * 0.75 + 0.008 + 0.07 * max(0, 1 - t * 12)
        rings.append([bm.verts.new((math.cos(6.283 * a / sides) * r, math.sin(6.283 * a / sides) * r, h * 0.95 * t)) for a in range(sides)])
    for k in range(8):
        for a in range(sides):
            f = bm.faces.new((rings[k][a], rings[k][(a + 1) % sides], rings[k + 1][(a + 1) % sides], rings[k + 1][a]))
            f.smooth = True
            for l, (u, v) in zip(f.loops, ((a, k), (a + 1, k), (a + 1, k + 1), (a, k + 1))):
                l[uv].uv = (u / sides, v * h / 16)
    me = bpy.data.meshes.new("trunk"); bm.to_mesh(me); bm.free()
    me.materials.append(MATS["bark"])
    return me


def grow(places, h):
    col = bpy.data.collections.new("tree")
    for which, m in places:
        for me in BOUGHS[which][:2]:
            o = bpy.data.objects.new("b", me); o.matrix_world = m; col.objects.link(o)
    col.objects.link(bpy.data.objects.new("t", trunk(h)))
    return col


# ---------------------------------------------------------------- pictures
sc.render.engine = "CYCLES"
p = bpy.context.preferences.addons["cycles"].preferences
p.compute_device_type = "CUDA"; p.get_devices()
for d in p.devices:
    d.use = True
sc.cycles.device = "GPU"
sc.cycles.samples = 24
sc.cycles.use_denoising = False
sc.cycles.use_adaptive_sampling = False
sc.cycles.max_bounces = 0
sc.cycles.transparent_max_bounces = 48
sc.render.use_persistent_data = True
sc.render.film_transparent = True
sc.render.image_settings.file_format = "PNG"
sc.render.image_settings.color_mode = "RGBA"
sc.render.image_settings.color_depth = "8"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = "ORTHO"; cam.data.clip_end = 200


def shoot(name, at, back, up, wide, w, h):  # wide: metres across the longer side
    """One picture, colours then normals, looking along -back at `at`, `wide` metres across the longer side."""
    back = Vector(back).normalized(); right = Vector(up).cross(back).normalized(); u = back.cross(right)
    cam.matrix_world = Matrix.Translation(Vector(at) + back * 60) @ Matrix((right, u, back)).transposed().to_4x4()
    cam.data.ortho_scale = wide
    sc.render.resolution_x, sc.render.resolution_y = w, h
    res = []
    for k, vt in ((0, "Standard"), (1, "Raw")):
        _v.outputs[0].default_value = k
        sc.view_settings.view_transform = vt
        f = os.path.join(TMP, "%s_%d.png" % (name, k))
        sc.render.filepath = f
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(f); im.colorspace_settings.name = "Non-Color"
        a = np.empty(w * h * 4, np.float32); im.pixels.foreach_get(a); bpy.data.images.remove(im)
        a = a.reshape(h, w, 4)[::-1].copy()
        if k:   # the picture is saved for a screen: back to plain numbers
            a[..., :3] = np.where(a[..., :3] <= 0.04045, a[..., :3] / 12.92, ((a[..., :3] + 0.055) / 1.055) ** 2.4)
        res.append(a)
    return res


def bleed(a, cover):
    """Spreads colours into the clear parts, so that smaller mipmaps carry no dark rim."""
    c = a * cover[..., None]; w = cover.copy(); out = a.copy(); done = cover > 0.5
    for _ in range(9):
        cc, ww = c.copy(), w.copy()
        for ax, sh in ((0, 1), (0, -1), (1, 1), (1, -1)):
            cc += np.roll(c, sh, ax); ww += np.roll(w, sh, ax)
        c, w = cc, ww
        c /= 5; w /= 5
        fill = (~done) & (w > 1e-4)
        out[fill] = c[fill] / w[fill][:, None]; done |= fill
    out[~done] = a[cover > 0.5].mean(0) if (cover > 0.5).any() else 0.5
    return out


def save(name, a, alpha=None):
    h, w = a.shape[:2]
    px = np.ones((h, w, 4), np.float32); px[..., :3] = a[..., :3]
    if alpha is not None:
        px[..., 3] = alpha
    im = bpy.data.images.new(name, w, h, alpha=alpha is not None); im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(px[::-1].ravel())
    im.filepath_raw = os.path.join(TMP, name); im.file_format = "PNG"
    im.save(); bpy.data.images.remove(im)


# the boughs, from above and from the side
if not LOOK:
    W, H = 512, 384
    col, nrm = np.zeros((H * 6 // 1, W * 2, 4), np.float32), np.zeros((H * 6, W * 2, 4), np.float32)
    for i, (me, sn, _, l) in enumerate(BOUGHS):
        os_ = [bpy.data.objects.new("x", m) for m in (me, sn)]
        for o in os_: sc.collection.objects.link(o)
        wide = l * 1.24
        for k, (back, up) in enumerate((((0, 0, 1), (0, 1, 0)), ((0, -1, 0), (0, 0, 1)))):
            c, n = shoot("bough%d%d" % (i, k), (wide * 0.5 - 0.03 * l, 0, 0 if k == 0 else -0.14 * l), back, up, wide, W, H)
            col[i * H:(i + 1) * H, k * W:(k + 1) * W], nrm[i * H:(i + 1) * H, k * W:(k + 1) * W] = c, n
        for o in os_: bpy.data.objects.remove(o)
    al = col[..., 3]
    save("boughs_col.png", bleed(col[..., :3], al), al)
    save("boughs_nrm.png", bleed(nrm[..., :3], al))

# the trees
n = len(TREES) if not LOOK else 1
col, nrm = (np.zeros((CELL[1] * 2 * n, CELL[0] * VIEWS, 4), np.float32) for _ in range(2))
for i, (name, h, reach, whorls, snow, seed) in enumerate(TREES[:n]):
    places = plan(h, reach, whorls, snow, seed)
    tree = grow(places, h)
    print("TREES", name, len(places), "boughs")
    tall = h * 1.04
    for r, rise in enumerate(RISES):
        e = math.radians(rise)
        pitch = tall * CELL[0] / CELL[1]
        copies = []
        for v in range(VIEWS):   # turned the other way, seen from the front: the same as walking round it
            o = bpy.data.objects.new("i", None); o.instance_type = "COLLECTION"; o.instance_collection = tree
            o.matrix_world = Matrix.Translation(((v - VIEWS / 2 + 0.5) * pitch, 0, 0)) @ Matrix.Rotation(-2 * math.pi * v / VIEWS, 4, "Z")
            sc.collection.objects.link(o); copies.append(o)
        AXIS.outputs[0].default_value = pitch
        c, m = shoot("tree%s%d" % (name, r), (0, 0, h * 0.5), (0, -math.cos(e), math.sin(e)), (0, 0, 1), pitch * VIEWS, CELL[0] * VIEWS, CELL[1])
        y = (i * 2 + r) * CELL[1]
        col[y:y + CELL[1]], nrm[y:y + CELL[1]] = c, m
        for o in copies: bpy.data.objects.remove(o)
    AXIS.outputs[0].default_value = 1e4
    for o in list(tree.objects): bpy.data.objects.remove(o)
    if LOOK:
        continue
    # the tree for close by: each bough a folded card from above and a hanging one from the side
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    nl = bm.verts.layers.float_vector.new("n")
    def quad(pts, uvs, mat):
        f = bm.faces.new([bm.verts.new(q) for q in pts]); f.material_index = mat; f.smooth = True
        for l, c in zip(f.loops, uvs): l[uv].uv = c
    for which, m in places:
        _, _, (droop, lift), l = BOUGHS[which]
        wide, x0 = l * 1.24, -0.03 * l
        hw = wide * H / W * 0.5
        segs = 4 if l > 1 else 2
        for k in range(segs):
            t0, t1 = k / segs, (k + 1) / segs
            for sd in (-1, 1):
                pts, uvs = [], []
                for t, y in ((t0, 0), (t1, 0), (t1, sd), (t0, sd)):
                    q = stem(min(1, max(0, (x0 + wide * t) / l)), l, droop, lift)
                    pts.append(m @ Vector((x0 + wide * t, y * hw, q.z - 0.16 * hw * abs(y))))
                    uvs.append((t * 0.5, 1 - (which + 0.5 - y * 0.5) / 6))
                quad(pts, uvs, 0)
        pts, uvs = [], []
        for u, v in ((0, 0), (1, 0), (1, 1), (0, 1)):
            pts.append(m @ Vector((x0 + wide * u, 0, -0.14 * l + (v - 0.5) * 2 * hw))); uvs.append((0.5 + u * 0.5, 1 - (which + 1 - v) / 6))
        quad(pts, uvs, 0)
    tk = trunk(h, 8)
    bm2 = bmesh.new(); bm2.from_mesh(tk); u2 = bm2.loops.layers.uv.active
    for f in bm2.faces:
        quad([v.co for v in f.verts], [l[u2].uv for l in f.loops], 1)
    bm2.free()
    me = bpy.data.meshes.new("spruce_" + name); bm.to_mesh(me); bm.free()
    for k in ("boughs", "trunk"):
        me.materials.append(bpy.data.materials.get("card_" + k) or bpy.data.materials.new("card_" + k))
    # round normals: out from the trunk and up, as the pictures expect
    norm = [Vector((v.co.x, v.co.y, 0)).normalized() + Vector((0, 0, 0.55)) if v.co.xy.length > 0.02 else Vector((0, 0, 1)) for v in me.vertices]
    me.normals_split_custom_set_from_vertices([x.normalized() for x in norm])
    o = bpy.data.objects.new("spruce_" + name, me); sc.collection.objects.link(o)
    bpy.ops.object.select_all(action="DESELECT"); o.select_set(True); bpy.context.view_layer.objects.active = o
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "spruce_%s.glb" % name), export_format="GLB", use_selection=True, export_yup=True, export_tangents=True)
    print("TREES card", name, sum(len(f.vertices) - 2 for f in me.polygons), "triangles")
    bpy.data.objects.remove(o)
al = col[..., 3]
save("spruces_col.png", bleed(col[..., :3], al), al)
save("spruces_nrm.png", bleed(nrm[..., :3], al))
print("TREES done")
