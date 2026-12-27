"""Relic Run's temple, photographic: hand-cut blocks with worn and chipped edges, a wall in real relief, the carved
boulder, cracked blocks that break along their cracks, the doorway, the traps, and the scanned plants and props.
Our own shapes (CC BY-SA 4.0); the wall's relief, the plants, mossy rocks, tin, crate and vase are CC0 scans (Poly Haven).
Run: blender -b --factory-startup -P tools/blender/relic_stone.py -- <out dir> <folder of Poly Haven downloads> [name ...]
Models go to <out dir>, wear masks to <out dir>/../textures. Same axes and origins as relic_models.py.
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
from blastyard_models import mat, box, cyl, tube, join
import photoreal as PH

OUT, SRC = sys.argv[sys.argv.index("--") + 1:][:2]
TEX = os.path.join(OUT, "..", "textures")
R90 = math.pi / 2


def obj(bm, name, material, smooth=50):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return K.finish(o, material, smooth=smooth)


def apply(o, kind, **kw):
    K.select(o)
    m = o.modifiers.new("m", kind)
    for a, v in kw.items():
        setattr(m, a, v)
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def fbm(p, f, n=4):
    s, a = 0.0, 1.0
    for _ in range(n):
        s += a * noise.noise(p * f)
        f, a = f * 2.1, a * 0.5
    return s


def smooth(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------------ stone

def cuts(half, step):
    """Where to slice a side: fine near the edges, even between."""
    c = [half - d for d in (0.015, 0.04, 0.075, 0.12)]
    n = max(1, round(2 * c[-1] / step))
    return [-v for v in c] + [-c[-1] + 2 * c[-1] * k / n for k in range(1, n)] + c


def stone(w, h, seed, material, d=1.0, step=0.07, carve=None, wear=1.0, joint=0.012, keep_back=False, at=(0, 0, 0)):
    """A hand-cut block w x h, d deep: rounded unevenly, chipped at the edges, its faces dressed by hand. The front is
    at -d/2. carve(x, z) -> depth cut into the front face."""
    half = Vector((w / 2 - joint, d / 2, h / 2 - joint))
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co = Vector((v.co.x * 2 * half.x, v.co.y * 2 * half.y, v.co.z * 2 * half.z))
    for ax, st in ((0, step), (2, step), (1, 0.16)):
        for c in cuts(half[ax], st):
            n = Vector((0, 0, 0))
            n[ax] = 1
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=n * c, plane_no=n)
    off = Vector((seed * 7.3, seed * 3.1, seed * 5.7))
    for v in bm.verts:
        p = v.co.copy()
        q = p + off
        chip = max(0.0, noise.noise(q * 2.7) - 0.22) * 0.3 + max(0.0, noise.noise(q * 6.1) - 0.3) * 0.12
        r = (0.022 + 0.018 * noise.noise(q * 1.7) + chip) * wear
        r = min(max(r, 0.008), 0.16)
        inner = Vector([max(-half[i] + r, min(half[i] - r, p[i])) for i in range(3)])
        e = p - inner
        if e.length > 1e-6:
            n = e.normalized()
            p = inner + n * r
        else:
            n = Vector((0, 0, 0))
        front = smooth(-half.y + 0.02, -half.y, v.co.y)
        lump = 0.022 * fbm(q, 1.6, 3) + 0.006 * fbm(q, 9.0, 2)
        if e.length > 1e-6:
            p += n * (lump - 0.008) * wear
        if carve and front > 0:
            p.y += front * carve(v.co.x, v.co.z)
        v.co = p + Vector(at)
    if not keep_back:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.y > 0.9 and f.calc_center_median().y > at[1] + half.y - 0.06], context="FACES")
    return obj(bm, "stone", material)


def groove(d, w, deep):
    return deep * (1 - smooth(w * 0.5, w, d))


def sun_carving(x, z, R=0.72):
    """A made-up sun: a spiral in a sunken disc, a ring of rays round it, a sunken frame."""
    r = math.hypot(x, z) / R
    a = math.atan2(z, x)
    dep = 0.0
    if r < 0.62:
        t = (r - 0.06) / 0.17                       # a spiral groove: one turn every 0.17
        dd = abs((t - a / (2 * math.pi)) % 1.0 - 0.5) * 0.17 * R
        dep += groove(dd, 0.03, 0.045) if r < 0.52 else 0
    dep += groove(abs(r - 0.62) * R, 0.03, 0.05)
    if 0.7 < r < 1.0:
        k = abs(((a / (2 * math.pi) * 12) % 1.0) - 0.5) * 2 * math.pi * r * R / 12
        dep += groove(k, 0.035 * (1.25 - r) * 3, 0.045) * smooth(0.69, 0.73, r) * (1 - smooth(0.94, 1.0, r))
    m = max(abs(x), abs(z)) / R
    dep += groove(abs(m - 1.16) * R, 0.03, 0.05)
    return dep


def bake_out(parts, name, size=512, children=(), extra=(), **kw):
    """Joins, bakes the mask with whatever `extra` stands near, exports."""
    o = join(K.flatten(parts), name)
    PH.bake([o] + [c for c, _ in children], os.path.join(TEX, "mask_%s.jpg" % name), size, **kw)
    PH.export_glb(o, name, children)


SIZES = {"a1": (1, 1), "b1": (1, 1), "a2": (2, 1), "b2": (2, 1), "a3": (3, 1), "v2": (1, 2), "q2": (2, 2)}


def block(key):
    w, h = SIZES[key]
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    o = stone(w, h, 11 + 13 * list(SIZES).index(key), m, d=1.42, at=(0, 0.21, 0))
    bake_out([o], "block_" + key, 512, wide=0.3, edge=0.03, tight=0.05)


def block_sun():
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    o = stone(2, 2, 5, m, step=0.021, carve=sun_carving, d=1.42, at=(0, 0.21, 0))
    apply(o, "DECIMATE", ratio=0.42)
    bake_out([o], "block_sun", 1024, wide=0.14, edge=0.02, tight=0.045)


def wall():
    """The inner wall, 3 x 3 tiles, seamless: the scan's own height map as true relief. The front at Godot z = 0."""
    import numpy as np
    im = bpy.data.images.load(os.path.join(SRC, "medieval_blocks_05_disp.png"))
    im.colorspace_settings.name = "Non-Color"
    W, H = im.size
    a = np.empty(W * H * im.channels, dtype=np.float32)
    im.pixels.foreach_get(a)
    a = a.reshape(H, W, im.channels)[:, :, 0]
    n, k = 88, W // 88
    at = (np.arange(n) * W // n)
    g = sum(a[np.ix_((at + i) % H, (at + j) % W)] for i in range(0, k, 3) for j in range(0, k, 3))      # wraps: no seam
    lo, hi = np.percentile(g, 2), np.percentile(g, 98)
    g = np.clip((g - lo) / (hi - lo), 0, 1)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    dec = bm.loops.layers.uv.new("Decal")
    vs = [[bm.verts.new((3 * i / n - 1.5, 0.2 * (1 - g[j % n, i % n]), 3 * j / n - 1.5)) for i in range(n + 1)] for j in range(n + 1)]
    for j in range(n):
        for i in range(n):
            f = bm.faces.new((vs[j][i], vs[j][i + 1], vs[j + 1][i + 1], vs[j + 1][i]))
            for l, (u, v) in zip(f.loops, ((i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1))):
                l[uv].uv = l[dec].uv = (u / n, v / n)
    o = obj(bm, "wall", mat("wall_stone", (0.6, 0.5, 0.4), 0.9), smooth=180)
    PH.export_glb(o, "wall")


def shatter(seed, n=9, gap=0.012, w=1.0, h=1.0, d=1.0):
    """A block broken into n chunks (Voronoi cells): a list of objects in place."""
    rnd = random.Random(seed)
    pts = [Vector((rnd.uniform(-0.45, 0.45) * w, rnd.uniform(-0.45, 0.1) * d, rnd.uniform(-0.45, 0.45) * h)) for _ in range(n)]
    out = []
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    for i, p in enumerate(pts):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co = Vector((v.co.x * (w - 0.02), v.co.y * d, v.co.z * (h - 0.02)))
        for j, q in enumerate(pts):
            if i == j:
                continue
            nn = (q - p).normalized()
            r = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(p + q) / 2 - nn * gap,
                                       plane_no=nn, clear_outer=True)
            ed = [e for e in r["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            if ed:
                bmesh.ops.contextual_create(bm, geom=ed)
        if len(bm.faces) < 4:
            bm.free()
            continue
        o = obj(bm, "chunk", m, smooth=40)
        apply(o, "BEVEL", width=0.012, segments=1)
        apply(o, "REMESH", mode="VOXEL", voxel_size=0.028)
        off = Vector((seed + i * 3.3, i * 1.7, 0))
        for v in o.data.vertices:
            v.co += v.normal * (0.012 * fbm(v.co + off, 5.0, 3))
        apply(o, "DECIMATE", ratio=0.22)
        o.data.materials.clear()
        o.data.materials.append(m)
        K.finish(o, m, smooth=45)
        out.append(o)
    return out


def breakable():
    """breakable.glb: the cracked block, one mesh; rubble.glb: the very chunks it breaks into, each about its own centre."""
    for tag, seed in (("a", 80), ("b", 91)):
        K.reset()
        bake_out(shatter(seed), "breakable_" + tag, 512, wide=0.16, edge=0.02, tight=0.045)
    K.reset()
    parts = shatter(80)
    root = bpy.data.objects.new("rubble", None)
    bpy.context.scene.collection.objects.link(root)
    kids = []
    for i, o in enumerate(parts):
        c = sum((v.co for v in o.data.vertices), Vector()) / len(o.data.vertices)
        o.data.transform(Matrix.Translation(-c))
        o.location = c
        o.name = "rubble_%d" % i
        kids.append((o, root))
    bpy.context.view_layer.update()
    for o, _ in kids:
        PH._prepare(o)
    PH.export_glb(root, "rubble", kids)


def boulder():
    """The stone ball, 1.8 across, turning about Godot Z: carved rings and a spiral on each face so its roll reads."""
    R = 0.9
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=7, radius=R)
    for v in bm.verts:
        n = v.co.normalized()
        rr = math.hypot(n.x, n.z)                    # 0 at the middle of a face
        a = math.atan2(n.z, n.x)
        side = 1 if n.y < 0 else -1
        dep = groove(abs(rr - 0.8) * R, 0.055, 0.05) + groove(abs(rr - 0.42) * R, 0.045, 0.045)
        if rr < 0.4:
            t = rr / 0.16
            dep += groove(abs((t - side * a / (2 * math.pi)) % 1.0 - 0.5) * 0.16 * R, 0.03, 0.045)
        elif 0.45 < rr < 0.77:
            k = abs(((a / (2 * math.pi) * 8) % 1.0) - 0.5) * 2 * math.pi * rr * R / 8
            dep += groove(k, 0.04, 0.045) * smooth(0.46, 0.5, rr) * (1 - smooth(0.73, 0.77, rr))
        elif rr > 0.83:
            dep += groove(abs(n.y) * R, 0.05, 0.05)
        p = v.co
        hurt = max(0.0, fbm(p + Vector((3, 1, 7)), 1.9, 3) - 0.35)
        dep = dep * (1 - min(1, hurt * 3)) + 0.12 * hurt
        v.co = n * (R - 0.012 - dep + 0.018 * fbm(p, 2.2, 3) + 0.005 * fbm(p, 14, 2))
    o = obj(bm, "boulder", mat("ball_stone", (0.6, 0.47, 0.34), 0.8), smooth=80)
    apply(o, "DECIMATE", ratio=0.12)
    bake_out([o], "boulder", 1024, wide=0.14, edge=0.022, tight=0.05)


def exit_door():
    """The way out: a stepped doorway 2 wide and 3 tall, stairs climbing towards daylight (exit_glow)."""
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    dk = mat("gap_dark", (0.02, 0.015, 0.01), 1.0)
    parts = []
    for s in (-1, 1):
        z = 0.0
        for k, h in enumerate((0.72, 0.5, 0.66, 0.52)):
            w = 0.46 - 0.03 * (k % 2)
            parts.append(stone(w, h, 200 + k + 9 * s, m, d=0.75, step=0.08, at=(s * (0.54 + w / 2), 0.0, z + h / 2)))
            z += h
    def lintel(x, z):
        d = 0.0
        for cx in (-0.62, 0.0, 0.62):
            r = math.hypot(x - cx, z)
            R = 0.15 if cx else 0.19
            d += groove(abs(r - R), 0.025, 0.04)
            t = r / 0.07
            d += groove(abs((t - math.atan2(z, x - cx) / (2 * math.pi)) % 1.0 - 0.5) * 0.07, 0.018, 0.03) if r < R - 0.03 else 0
        return d
    parts.append(stone(2.1, 0.5, 230, m, d=0.85, step=0.025, carve=lintel, at=(0, -0.02, 2.65)))
    parts.append(stone(1.5, 0.3, 231, m, d=0.7, step=0.08, at=(0.03, 0.0, 3.04)))
    for k in range(4):   # the stairs
        parts.append(stone(1.08, 0.2, 240 + k, m, d=0.24, step=0.09, joint=0.004, at=(0, -0.2 + 0.17 * k, 0.0 + 0.2 * k)))
    for s in (-1, 1):
        parts.append(box((0.04, 0.8, 2.4), (0.56 * s, 0.05, 1.2), m, bevel=0.005))
    o = join(parts, "exit_door")
    glow = box((1.1, 0.02, 1.9), (0, 0.46, 1.5), mat("exit_glow", (1, 0.95, 0.85), 0.5, emit=1.6), bevel=0.0)
    glow.name = "daylight"
    PH.bake([o], os.path.join(TEX, "mask_exit_door.jpg"), 1024, wide=0.3, edge=0.025, tight=0.05)
    PH.export_glb(o, "exit_door", [(glow, o)])


def face_carving(x, z):
    """The crusher's scowl: brows, eye sockets, a wide mouth full of teeth."""
    z = z + 0.02
    d = 0.0
    for s in (-1, 1):
        u, v = x - s * 0.22, z - 0.12
        d += 0.09 * (1 - smooth(0.7, 1.0, math.hypot(u / 0.15, (v + 0.25 * s * u) / 0.085)))
        d -= 0.05 * (1 - smooth(0.6, 1.0, math.hypot(u / 0.07, v / 0.055)))
        b = z - 0.27 - 0.35 * s * (x - s * 0.22)
        d -= 0.045 * (1 - smooth(0.03, 0.06, abs(b))) * (1 - smooth(0.14, 0.2, abs(u)))
    d -= 0.06 * (1 - smooth(0.05, 0.1, abs(x) + 0.35 * max(0, z - 0.0))) * (1 - smooth(0.12, 0.2, abs(z + 0.04)))
    mz = z + 0.3
    if abs(x) < 0.36 and abs(mz) < 0.12:
        e = min(0.36 - abs(x), 0.12 - abs(mz))
        d += 0.1 * smooth(0.0, 0.03, e)
        t = abs(((x / 0.12) % 1.0) - 0.5) * 0.12
        d -= 0.075 * smooth(0.0, 0.02, 0.05 - t) * (1 if abs(mz) > 0.012 else 0.2)
    return d


def crusher():
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    iron = mat("spike_iron", (0.4, 0.4, 0.42), 0.35, 0.85)
    o = stone(0.98, 1.2, 70, m, d=0.92, step=0.024, carve=face_carving, at=(0, 0, -0.6))
    apply(o, "DECIMATE", ratio=0.4)
    parts = [o]
    for z in (-0.09, -1.1):
        parts.append(box((1.0, 0.95, 0.075), (0, 0, z), iron, bevel=0.012))
        for x in (-0.38, -0.13, 0.13, 0.38):
            parts.append(PH.turned((x, -0.475, z), (0, -1, 0), [(0, 0.024), (0.008, 0.022), (0.016, 0.012)], iron, segs=12))
    rnd = random.Random(3)
    for x in (-0.36, -0.12, 0.12, 0.36):
        for y in (-0.24, 0.12):
            parts.append(spike_at((x + (0.06 if y > 0 else 0), y, -1.13), -0.37 + rnd.uniform(0, 0.03), 0.06, iron, rnd))
    bake_out(parts, "crusher", 1024, wide=0.18, edge=0.018, tight=0.04)


def spike_at(p, h, r, material, rnd):
    """A forged spike: four hammered sides, a little bent, its point blunted."""
    n, rows = 8, 9
    bm = bmesh.new()
    bend = (rnd.uniform(-0.03, 0.03), rnd.uniform(-0.02, 0.02))
    turn = rnd.uniform(0, 1.5)
    rings = []
    for j in range(rows + 1):
        t = j / rows
        rr = r * (1 - t) ** 0.8 + 0.003
        ring = []
        for i in range(n):
            a = 2 * math.pi * i / n + turn
            sq = 1.0 / max(abs(math.cos(a - turn)), abs(math.sin(a - turn))) * 0.82
            q = Vector((rr * sq * math.cos(a) + bend[0] * t * t, rr * sq * math.sin(a) + bend[1] * t * t, h * t))
            q.x += 0.05 * r * noise.noise(Vector((q.x * 40, q.y * 40, t * 9 + p[0] * 20)))
            ring.append(bm.verts.new(q + Vector(p)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return obj(bm, "spike", material, smooth=40)


def spikes():
    iron = mat("spike_iron", (0.42, 0.4, 0.4), 0.35, 0.85)
    rnd = random.Random(9)
    parts = [box((0.96, 0.62, 0.05), (0, 0, 0.0), iron, bevel=0.008)]
    for y, n, h in ((-0.2, 5, 0.8), (0.02, 4, 0.74), (0.22, 5, 0.78)):
        for k in range(n):
            x = (k - (n - 1) / 2) * 0.19 + rnd.uniform(-0.015, 0.015)
            parts.append(spike_at((x, y, 0.02), h - rnd.uniform(0, 0.07), 0.034, iron, rnd))
            parts.append(PH.turned((x, y, 0.02), (0, 0, 1), [(0, 0.05), (0.018, 0.048), (0.03, 0.035)], iron, segs=12))
    bake_out(parts, "spikes", 512, wide=0.16, edge=0.012, tight=0.03)


def serpent(x, z):
    """A serpent's head in low relief, jaws open at the right edge around the bore."""
    d = 0.05                                       # the sunken panel
    e = min(0.46 - abs(x), 0.46 - abs(z))
    d *= smooth(0.0, 0.03, e)
    def cap(ax, az, bx, bz, r0, r1, up):
        t = max(0, min(1, ((x - ax) * (bx - ax) + (z - az) * (bz - az)) / ((bx - ax) ** 2 + (bz - az) ** 2)))
        r = r0 + (r1 - r0) * t
        q = math.hypot(x - ax - t * (bx - ax), z - az - t * (bz - az)) / r
        return up * math.sqrt(max(0.0, 1 - q * q))
    up = max(cap(-0.2, 0.12, 0.42, 0.2, 0.17, 0.09, 0.17), cap(-0.22, 0.02, 0.4, -0.08, 0.13, 0.05, 0.13))
    for k in range(26):                            # the coiled neck
        t = k / 25
        a = 2.2 + 5.2 * t
        rr = 0.27 * (1 - 0.72 * t)
        up = max(up, 0.1 * math.sqrt(max(0.0, 1 - (math.hypot(x + 0.16 - rr * math.cos(a), z + 0.2 - rr * math.sin(a)) / 0.075) ** 2)))
    d -= up
    eye = math.hypot(x - 0.12, (z - 0.2) * 1.2)
    d += groove(abs(eye - 0.05), 0.02, 0.03)
    if x > 0.02:
        d += 0.09 * (1 - smooth(0.02, 0.05, abs(z - 0.06 - 0.02 * x))) * smooth(0.02, 0.12, x)
    return d


def dart_hole():
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    dk = mat("gap_dark", (0.03, 0.02, 0.02), 1.0)
    o = stone(1, 1, 40, m, step=0.019, carve=serpent)
    apply(o, "DECIMATE", ratio=0.4)
    parts = [o, PH.turned((0.47, 0.0, 0.06), (1, 0, 0), [(0, 0.09), (0.045, 0.1), (0.055, 0.09), (0.055, 0.065), (0.03, 0.06)], m, segs=20),
             PH.turned((0.46, 0.0, 0.06), (1, 0, 0), [(0, 0.062), (0.045, 0.062)], dk, segs=16)]
    bake_out(parts, "dart_hole", 1024, wide=0.14, edge=0.018, tight=0.04)


# ------------------------------------------------------------------ timber

def lay(o, axis, rnd, k=0.55):
    """Grain along `axis` (0 x, 2 z), a different plank of the scan for each piece."""
    ox, oy = rnd.random(), rnd.random()
    def uv(p, n):
        s = p[axis]
        t = [p[i] for i in range(3) if i != axis]
        return ox + s * k, oy + (t[0] + t[1]) * k * 0.9
    PH.decal(o, uv)
    v = rnd.uniform(0.72, 1.05)
    return PH.shade(o, (v, v * rnd.uniform(0.94, 1.0), v * rnd.uniform(0.86, 0.97)))


def pole(a, b, r, material, rnd, segs=12):
    """A trimmed branch: nearly round, a little crooked, knots where twigs were cut."""
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    q = Vector((0, 0, 1)).rotation_difference((b - a).normalized())
    off = Vector((rnd.random() * 90, rnd.random() * 90, 0))
    n = max(6, int(L / 0.06))
    bm = bmesh.new()
    rings = []
    knots = [(rnd.uniform(0.1, 0.9) * L, rnd.uniform(0, 6.28)) for _ in range(max(1, int(L * 2.5)))]
    for j in range(n + 1):
        z = L * j / n
        ring = []
        for i in range(segs):
            an = 2 * math.pi * i / segs
            rr = r * (1 + 0.12 * noise.noise(Vector((math.cos(an), math.sin(an), z * 3)) + off))
            for kz, ka in knots:
                dd = math.hypot((z - kz) / 0.035, (((an - ka + math.pi) % 6.283) - math.pi) / 0.6)
                rr += r * 0.3 * max(0, 1 - dd)
            bx = r * 0.35 * noise.noise(Vector((z * 1.3, 0, 0)) + off) * (4 * j / n * (1 - j / n))
            ring.append(bm.verts.new(a + q @ Vector((rr * math.cos(an) + bx, rr * math.sin(an), z))))
        rings.append(ring)
    for s, t in zip(rings, rings[1:]):
        for i in range(segs):
            bm.faces.new((s[i], s[(i + 1) % segs], t[(i + 1) % segs], t[i]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    o = obj(bm, "pole", material, smooth=50)
    ox, oy = rnd.random(), rnd.random()
    inv = q.inverted()
    PH.decal(o, lambda p, nn: (ox + (inv @ (p - a)).z * 0.55, oy + math.atan2((inv @ (p - a)).y, (inv @ (p - a)).x) * r * 0.55))
    return o


def rope(points, r, material, segs=8, fine=6):
    """A rope along the points, UV2: along (one tile = one lay) and round."""
    pts = PH.bend(points, fine) if fine > 1 else [Vector(p) for p in points]
    o = tube([tuple(p) for p in pts], [r] * len(pts), material, verts=segs)
    acc = [0.0]
    for a, b in zip(pts, pts[1:]):
        acc.append(acc[-1] + (b - a).length)
    def uv(p, n):
        i = min(range(len(pts)), key=lambda k: (pts[k] - p).length_squared)
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        x = d.orthogonal().normalized()
        y = d.cross(x)
        w = p - pts[i]
        return acc[i] / (r * 7), math.atan2(w.dot(y), w.dot(x)) / (2 * math.pi)
    return PH.decal(o, uv)


def lashing(c, r, material, rnd, axis="cross"):
    """Turns of rope binding a rung to a pole at c."""
    out = []
    for s in (-1, 1):
        pts = []
        for k in range(25):
            a = 2 * math.pi * 3 * k / 24
            pts.append((c[0] + (r + 0.012) * math.cos(a) * 1.05, c[1] - 0.02 + (r + 0.035) * math.sin(a), c[2] + s * 0.035 * math.cos(a) + 0.012 * (k / 24 - 0.5)))
        out.append(rope(pts, 0.0085, material, 5, 1))
    return out


def ladder():
    wood = mat("pole_wood", (0.5, 0.36, 0.22), 0.8)
    rp = mat("rope_lay", (0.7, 0.58, 0.38), 0.9)
    for tag, seed in (("a", 4), ("b", 17)):
        K.reset()
        wood = mat("pole_wood", (0.5, 0.36, 0.22), 0.8)
        rp = mat("rope_lay", (0.7, 0.58, 0.38), 0.9)
        rnd = random.Random(seed)
        parts = [pole((x, 0, -0.01), (x, 0, 1.01), 0.043, wood, rnd, 14) for x in (-0.32, 0.32)]
        for k in range(4):
            z = 0.125 + 0.25 * k
            parts.append(pole((-0.4 - rnd.uniform(0, 0.03), -0.055, z + rnd.uniform(-0.015, 0.015)), (0.4 + rnd.uniform(0, 0.03), -0.055, z + rnd.uniform(-0.015, 0.015)), 0.027, wood, rnd, 10))
            for x in (-0.32, 0.32):
                parts += lashing((x, -0.02, z), 0.045, rp, rnd)
        bake_out(parts, "ladder_" + tag, 512, wide=0.12, edge=0.01, tight=0.03)


def platform():
    for tag, seed in (("a", 30), ("b", 37)):
        K.reset()
        wood = mat("plank_wood", (0.5, 0.36, 0.22), 0.8)
        iron = mat("nail_iron", (0.3, 0.3, 0.32), 0.4, 0.8)
        rnd = random.Random(seed)
        parts = []
        y = -0.47
        for w in (0.22, 0.26, 0.2, 0.24):
            o = box((0.995, w - 0.014, 0.075), (rnd.uniform(-0.004, 0.004), y + w / 2, 0.462 + rnd.uniform(-0.006, 0.0)), wood, bevel=0.007)
            parts.append(lay(o, 0, rnd))
            for x in (-0.4, 0.4):
                parts.append(PH.turned((x + rnd.uniform(-0.01, 0.01), y + w / 2, 0.498), (0, 0, 1), [(0, 0.012), (0.003, 0.011), (0.005, 0.005)], iron, segs=8))
            y += w
        for x in (-0.4, 0.4):
            parts.append(lay(box((0.1, 0.9, 0.11), (x, 0, 0.365), wood, bevel=0.01), 0, rnd))
        parts.append(lay(box((1.0, 0.05, 0.13), (0, -0.44, 0.36), wood, bevel=0.01), 0, rnd))
        bake_out(parts, "platform_" + tag, 512, wide=0.14, edge=0.012, tight=0.03)


def torch():
    """A wall torch: a forged bracket (the origin, on the wall), a pole wound with burnt cloth. The fire is the game's.
    Its foot burns at (0, -0.2, 0.5)."""
    iron = mat("spike_iron", (0.3, 0.3, 0.32), 0.4, 0.8)
    wood = mat("pole_wood", (0.45, 0.28, 0.12), 0.8)
    cloth = mat("burnt_cloth", (0.12, 0.09, 0.07), 0.95)
    rnd = random.Random(2)
    parts = [box((0.11, 0.025, 0.3), (0, 0.0, 0.02), iron, bevel=0.006)]
    for z in (-0.09, 0.13):
        parts.append(PH.turned((0, -0.012, z), (0, -1, 0), [(0, 0.02), (0.01, 0.018), (0.014, 0.008)], iron, segs=10))
    parts.append(tube([tuple(p) for p in PH.bend([(0, -0.01, -0.05), (0, -0.08, -0.07), (0, -0.13, -0.02), (0, -0.14, 0.05)], 6)], [0.014] * 19, iron, verts=8))
    for z, y in ((0.06, -0.135), (0.2, -0.16)):
        parts.append(PH.turned((0, y, z - 0.012), (0, -0.17, 0.98), [(0, 0.044), (0, 0.052), (0.024, 0.052), (0.024, 0.044)], iron, segs=20))
        parts.append(tube([(0, 0, z), (0, y + 0.05, z)], [0.012, 0.012], iron, verts=8))
    parts.append(pole((0, -0.1, -0.16), (0, -0.2, 0.4), 0.033, wood, rnd, 12))
    pts = []
    for k in range(60):
        t = k / 59
        a = 2 * math.pi * 6 * t
        r = 0.052 + 0.014 * math.sin(math.pi * t)
        pts.append((r * math.cos(a), -0.19 - 0.02 * t + r * math.sin(a), 0.33 + 0.17 * t))
    w = tube(pts, [0.021] * 60, cloth, verts=6)
    PH.decal(w, lambda p, n: (p.x * 4, p.z * 4))
    parts.append(w)
    core = PH.turned((0, -0.19, 0.34), (0, -0.1, 1), [(0, 0.05), (0.08, 0.062), (0.15, 0.055), (0.18, 0.03)], cloth, segs=16)
    PH.decal(core, lambda p, n: (p.x * 4, p.z * 4))
    parts.append(core)
    bake_out(parts, "torch", 512, wide=0.12, edge=0.008, tight=0.03)


def pillar():
    """An engaged column 1.1 wide and 4 tall made of worn drums, base and capital."""
    m = mat("block_stone", (0.7, 0.55, 0.38), 0.9)
    parts = [stone(1.2, 0.36, 300, m, d=0.8, step=0.09, at=(0, 0, 0.18)), stone(1.0, 0.22, 301, m, d=0.66, step=0.09, at=(0, 0, 0.47)),
             stone(1.04, 0.24, 302, m, d=0.7, step=0.09, at=(0, 0, 3.52)), stone(1.24, 0.36, 303, m, d=0.84, step=0.09, at=(0, 0, 3.82))]
    z = 0.58
    for k, h in enumerate((0.78, 0.66, 0.74, 0.64)):
        bm = bmesh.new()
        n, rows = 72, 14
        rings = []
        for j in range(rows + 1):
            t = j / rows
            ed = min(t, 1 - t) * h
            ring = []
            for i in range(n):
                a = 2 * math.pi * i / n
                r = 0.4 - 0.012 * k - 0.022 * abs(math.sin(a * 8)) ** 0.6 * 1.0
                q = Vector((math.cos(a), math.sin(a), 0)) * r + Vector((0, 0, z + h * t))
                o_ = q + Vector((k * 5.1, 0, 0))
                r2 = -0.03 * (1 - smooth(0, 0.03, ed)) - 0.14 * max(0, noise.noise(o_ * 3.1) - 0.3) * (1 - smooth(0.02, 0.16, ed)) - 0.1 * max(0, noise.noise(o_ * 1.7) - 0.35) + 0.007 * fbm(o_, 6, 2)
                ring.append(bm.verts.new(q + Vector((math.cos(a), math.sin(a) * 0.9, 0)) * r2))
            rings.append(ring)
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                if math.sin(2 * math.pi * (i + 0.5) / n) < 0.45:
                    bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        parts.append(obj(bm, "drum", m, smooth=60))
        z += h
    bake_out(parts, "pillar", 1024, wide=0.3, edge=0.022, tight=0.05)


# ------------------------------------------------------------------ gold

def idol():
    """A chubby golden guardian (made up), 0.6 tall, cast in one piece."""
    gold = mat("gold_cast", (1.0, 0.74, 0.25), 0.28, 1.0)
    dark = mat("ruby_glass", (0.5, 0.02, 0.04), 0.1)
    S = K.sphere
    p = [K.box((0.36, 0.28, 0.07), (0, 0, 0.035), gold, bevel=0.012), K.box((0.3, 0.23, 0.05), (0, 0, 0.085), gold, bevel=0.01),
         S(0.145, (0, 0.01, 0.23), gold, scale=(1.0, 0.86, 0.98), segs=32, rings=20), S(0.125, (0, 0.0, 0.42), gold, scale=(1.08, 0.92, 0.94), segs=32, rings=20)]
    for s in (-1, 1):
        p += [S(0.05, (0.135 * s, 0.0, 0.41), gold, scale=(0.45, 0.7, 1.25), segs=16, rings=10), S(0.024, (0.137 * s, -0.02, 0.345), gold, segs=12, rings=8),
              S(0.05, (0.13 * s, -0.02, 0.27), gold, scale=(0.9, 0.9, 1.5), segs=16, rings=10), S(0.042, (0.07 * s, -0.115, 0.23), gold, scale=(1.4, 0.8, 0.8), segs=16, rings=10),
              S(0.066, (0.09 * s, -0.075, 0.125), gold, scale=(1.2, 1.35, 0.6), segs=16, rings=10), K.box((0.075, 0.03, 0.018), (0.05 * s, -0.108, 0.468), gold, rot=(0, 0.25 * s, 0), bevel=0.006),
              K.torus(0.026, 0.008, (0.048 * s, -0.112, 0.432), gold, rot=(R90, 0, 0), verts=20, minor=8)]
    p += [S(0.022, (0, -0.128, 0.405), gold, scale=(1.1, 0.9, 1.3), segs=12, rings=8), K.box((0.09, 0.02, 0.012), (0, -0.112, 0.363), gold, bevel=0.004), K.box((0.075, 0.02, 0.011), (0, -0.108, 0.345), gold, bevel=0.004),
          K.torus(0.118, 0.014, (0, 0.0, 0.5), gold, verts=36, minor=10, scale=(1.05, 0.9, 1))]
    for k in range(7):
        a = math.radians(-72 + 24 * k)
        p.append(K.cyl(0.026, 0.1, (0.105 * math.sin(a), 0.0, 0.515 + 0.055 * math.cos(a)), gold, r2=0.008, rot=(0, a, 0), verts=10))
    o = join(p, "gold")
    K.finish(o, gold, smooth=70)
    e = [S(0.017, (0.048 * s, -0.11, 0.432), dark, scale=(1, 0.7, 1), segs=14, rings=8) for s in (-1, 1)] + [S(0.022, (0, -0.128, 0.27), dark, scale=(1, 0.6, 1.2), segs=14, rings=8)]
    bake_out([o] + e, "treasure_idol", 512, wide=0.06, edge=0.008, tight=0.018)


def coin():
    """A hoard: a small heap of struck coins."""
    gold = mat("gold_cast", (1.0, 0.74, 0.25), 0.28, 1.0)
    rnd = random.Random(8)
    parts = []
    def one(c, rot):
        q = [PH.turned((0, 0, -0.007), (0, 0, 1), [(0, 0.05), (0.002, 0.056), (0.012, 0.056), (0.014, 0.05), (0.011, 0.047), (0.011, 0.0)], gold, segs=18)]
        q += [K.torus(0.02, 0.003, (0, 0, 0.005), gold, verts=10, minor=4)]
        for k in range(6):
            a = math.pi * k / 3
            q.append(K.box((0.012, 0.004, 0.004), (0.032 * math.cos(a), 0.032 * math.sin(a), 0.005), gold, rot=(0, 0, a), bevel=0.001))
        o = join(q, "coin%d" % len(parts))
        o.data.transform(Matrix.Translation(Vector(c)) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Rotation(rot[1], 4, "Y"))
        return o
    for lvl, n, r in ((0, 13, 0.17), (1, 8, 0.1), (2, 4, 0.05)):
        for k in range(n):
            a = 2 * math.pi * k / n + lvl
            rr = r * rnd.uniform(0.55, 1.0)
            parts.append(one((rr * math.cos(a), rr * math.sin(a) * 0.8, 0.012 + 0.024 * lvl + rnd.uniform(0, 0.012)), (rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 6))))
    parts.append(one((0.02, -0.12, 0.065), (1.2, 0.0, 0.3)))
    bake_out(parts, "treasure_coin", 512, wide=0.05, edge=0.005, tight=0.012)


def gem():
    """A cut ruby in a gold mount standing on its claw foot."""
    gold = mat("gold_cast", (1.0, 0.74, 0.25), 0.28, 1.0)
    ruby = mat("ruby_glass", (0.6, 0.02, 0.05), 0.05)
    bm = bmesh.new()
    n = 10
    rows = []
    for rr, z, tw in ((0.075, 0.31, 0), (0.125, 0.275, 0.5), (0.145, 0.235, 0), (0.09, 0.15, 0.5), (0.02, 0.09, 0)):
        rows.append([bm.verts.new((rr * math.cos(2 * math.pi * (k + tw) / n), rr * math.sin(2 * math.pi * (k + tw) / n), z)) for k in range(n)])
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[k]))
            bm.faces.new((b[k], a[(k + 1) % n], b[(k + 1) % n]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    g = obj(bm, "gem", ruby, smooth=0)
    parts = [g, PH.turned((0, 0, 0), (0, 0, 1), [(0, 0.1), (0.012, 0.105), (0.024, 0.095), (0.034, 0.04), (0.06, 0.025), (0.085, 0.045), (0.1, 0.06)], gold, segs=32)]
    for k in range(5):
        a = 2 * math.pi * k / 5 + 0.3
        c, s = math.cos(a), math.sin(a)
        parts.append(tube([tuple(p) for p in PH.bend([(0.04 * c, 0.04 * s, 0.08), (0.1 * c, 0.1 * s, 0.13), (0.15 * c, 0.15 * s, 0.22), (0.135 * c, 0.135 * s, 0.27)], 5)], [0.011] * 16, gold, verts=8))
    bake_out(parts, "treasure_gem", 512, wide=0.05, edge=0.006, tight=0.015)


def dynamite():
    """Three sticks in waxed paper bound with twine; child "spark" at the fuse's tip."""
    red = mat("stick_paper", (0.6, 0.12, 0.08), 0.6)
    cord = mat("rope_lay", (0.4, 0.34, 0.26), 0.9)
    parts = []
    for x, y in ((-0.062, 0.0), (0.062, 0.0), (0.0, 0.07)):
        o = PH.turned((x, y, 0), (0, 0, 1), [(0, 0.03), (0.004, 0.056), (0.01, 0.06), (0.35, 0.06), (0.356, 0.055), (0.35, 0.04), (0.352, 0.0)], red, segs=24)
        PH.decal(o, lambda p, n, x=x, y=y: (math.atan2(p.y - y, p.x - x) * 0.2, p.z * 2.2))
        parts.append(o)
    for z in (0.085, 0.1, 0.255, 0.27):
        ring = [(0.128 * math.cos(a) * 1.0, 0.025 + 0.112 * math.sin(a), z) for a in [2 * math.pi * k / 14 for k in range(15)]]
        parts.append(rope(ring, 0.0075, cord, 6))
    parts.append(rope([(0.0, 0.07, 0.35), (0.02, 0.06, 0.41), (0.07, 0.03, 0.44), (0.1, 0.0, 0.42)], 0.009, cord, 6))
    body = join(parts, "dynamite")
    sp = K.sphere(0.018, (0, 0, 0), mat("fuse_glow", (1, 0.75, 0.25), 0.3, emit=12.0), segs=8, rings=5)
    sp.name = "spark"
    sp.location = (0.1, 0.0, 0.42)
    PH.bake([body], os.path.join(TEX, "mask_dynamite.jpg"), 512, wide=0.08, edge=0.006, tight=0.02)
    PH.export_glb(body, "dynamite", [(sp, body)])


def dart():
    wood = mat("pole_wood", (0.6, 0.42, 0.22), 0.6)
    iron = mat("spike_iron", (0.5, 0.5, 0.52), 0.3, 0.9)
    fe = mat("feather_quill", (0.6, 0.12, 0.08), 0.8)
    parts = [PH.turned((-0.17, 0, 0), (1, 0, 0), [(0, 0.008), (0.27, 0.009)], wood, segs=10), PH.turned((0.09, 0, 0), (1, 0, 0), [(0, 0.012), (0.02, 0.013), (0.035, 0.018), (0.1, 0.001)], iron, segs=8)]
    PH.decal(parts[0], lambda p, n: (p.x * 0.6, p.y))
    for a in range(3):
        o = K.prism([(-0.17, 0.006), (-0.05, 0.006), (-0.08, 0.036), (-0.16, 0.042), (-0.18, 0.03)], 0.002, (0, 0, 0), fe, bevel=0.0)
        o.data.transform(Matrix.Rotation(a * 2 * math.pi / 3 + 0.3, 4, "X"))
        parts.append(o)
    bake_out(parts, "dart", 256, wide=0.05, edge=0.004, tight=0.01)


# ------------------------------------------------------------------ scanned models (Poly Haven, CC0)

def scan(asset, pick, name, size, faces, ground=0.0, spin=0.0, axis="x", tidy=True):
    """Brings one scanned model in: scaled so its `axis` measures `size`, set on the ground, cut to about `faces` triangles."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, "models", asset, asset + ".gltf"))
    new = [o for o in bpy.data.objects if o not in before and o.type == "MESH"]
    use = [o for o in new if any(o.name == p or (p.endswith("*") and o.name.startswith(p[:-1])) for p in pick)]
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
    o.data.transform(Matrix.Rotation(spin, 4, "Z"))
    lo = Vector([min(v.co[i] for v in o.data.vertices) for i in range(3)])
    hi = Vector([max(v.co[i] for v in o.data.vertices) for i in range(3)])
    k = size / (hi - lo)["xyz".index(axis)]
    o.data.transform(Matrix.Scale(k, 4) @ Matrix.Translation(-Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))))
    o.data.transform(Matrix.Translation((0, 0, ground)))
    n = K.tris(o)
    if n > faces:
        apply(o, "DECIMATE", ratio=faces / n)
    m = bpy.data.materials.new("scan_" + asset)      # the game puts the pictures on
    o.data.materials.clear()
    o.data.materials.append(m)
    o.name = o.data.name = name
    for x in list(bpy.data.objects):
        if x is not o:
            bpy.data.objects.remove(x, do_unlink=True)
    PH.export_glb(o, name)


def scans():
    for i, l in enumerate("abcd"):
        scan("fern_02", ["fern_02_" + l], "fern_" + l, (0.75, 1.15, 1.0, 0.7)[i], 2600)
    for i, l in enumerate("abc"):
        scan("calathea_orbifolia_01", ["calathea_orbifolia_01_" + l], "calathea_" + l, (0.95, 0.62, 0.6)[i], 3000)
    for i, r in enumerate(("07", "09", "11", "13")):
        scan("rock_moss_set_02", ["rock_moss_set_02_rock" + r], "rock_" + "abcd"[i], (0.7, 0.62, 0.8, 0.9)[i], 1500, ground=-0.03)
    scan("ammo_box", ["ammo_box*"], "ammo_box", 0.5, 4000, spin=R90)
    scan("old_military_crate", ["old_military_crate_a", "old_military_crate_lid_a", "old_military_crate_latch_a", "old_military_crate_loop_a"], "dynamite_box", 0.68, 6000)
    scan("brass_vase_03", ["brass_vase_03"], "vase", 0.62, 2600, axis="z")


JOBS = {"block_" + k: (lambda k=k: block(k)) for k in SIZES}
JOBS.update(block_sun=block_sun, wall=wall, breakable=breakable, boulder=boulder, exit_door=exit_door, crusher=crusher, spikes=spikes, dart_hole=dart_hole,
            ladder=ladder, platform=platform, torch=torch, pillar=pillar, idol=idol, coin=coin, gem=gem, dynamite=dynamite, dart=dart, scans=scans)

if __name__ == "__main__":
    K.OUT = OUT
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TEX, exist_ok=True)
    want = sys.argv[sys.argv.index("--") + 3:]
    for k, fn in JOBS.items():
        if not want or k in want:
            K.reset()
            fn()
