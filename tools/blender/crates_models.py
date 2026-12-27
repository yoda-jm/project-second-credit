"""Crate Keeper (game 11) props, photographic: every board is a separate piece showing its own plank of a scanned wall,
nailed, strapped and worn; the wear masks are baked (photoreal.py), the surfaces come from CC0 scans in Godot
(godot/games/crates/view3d/crates_photo.gd). The walls, the floor and the quay are built by the view from the puzzle.
Original designs. Deterministic; output CC BY-SA 4.0; provenance: this script; scans: the textures' README.
Run: blender -b --factory-startup -P tools/blender/crates_models.py -- <out>/models [name ...] [--nobake]

One grid cell = 1 unit, the front faces -Y, the origin at the cell's centre on the floor. One node per file.
  crate_0..2   0.86 x 0.86 x 0.74: boards on battens, steel straps ("strap_band"), corner irons, a stencil, rope
               handles, a signal lamp on the top and one on the front ("lamp_lens": the view lights it on a goal)
  goal         a steel plate let into the floor with an inset ring of amber glass ("goal_glow"), 0.012 tall
  dressing     barrel, rope_coil, sack_pile, pallet, crate_stack, tarp_stack, anchor, bollard, lamp_post (its glass
               "lamp_glow", the light at z = 1.86)
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix, noise

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blastyard_models as K
import photoreal as P
from blastyard_models import mat, prism, finish, join, reset
from photoreal import turned, arc, nut, screw, decal, shade, bend, stamp

TAU = 2 * math.pi
BAKE = "--nobake" not in sys.argv
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

# the planks of the scan (pixels of its 2048 square: rows between the seams, and the butt joints along each row)
ROWS = [48, 159, 257, 371, 487, 605, 715, 818, 928, 1030, 1138, 1241, 1353, 1457, 1558, 1665, 1773, 1881, 1984]
JOINTS = [[1223, 1621], [133, 1411], [331, 1596], [665, 1928], [117, 1460], [1057, 1451], [244, 1521], [560, 1062, 1991], [995],
          [852, 1529], [992], [1444, 2046], [978], [308, 1582], [309, 1026], [699, 1864], [255, 1521], [907]]
PLANKS = []
for _i, _j in enumerate(JOINTS):
    for _a, _b in zip(_j, _j[1:] + [_j[0] + 2048]):
        if _b - _a > 640:
            PLANKS.append((ROWS[_i] + 9, ROWS[_i + 1] - 9, _a + 12, _b - 12, _i))
GREY = {4, 9, 10, 15}            # rows of weathered boards
PX = 0.0016                      # world units per pixel of the scan

wood = lambda: mat("plank_wood", (0.6, 0.45, 0.3), 0.7)
dark = lambda: mat("gap_dark", (0.02, 0.015, 0.01), 0.95)
nail_m = lambda: mat("nail_iron", (0.2, 0.18, 0.17), 0.5, 0.8)


def board(rnd, c, along, normal, L, W, T, material=None, plank=None, tone=None, warp=0.0, nails=(), bevel=0.0035, px=PX):
    """A sawn board centred at c: L along, W across, T thick, its face towards `normal`; its own plank of the scan."""
    c, u, n = Vector(c), Vector(along).normalized(), Vector(normal).normalized()
    w = n.cross(u)
    y0, y1, x0, x1, row = plank or rnd.choice(PLANKS)
    ln = L / px
    s = rnd.uniform(x0, max(x0, x1 - ln))
    ppl = px if ln < x1 - x0 else L / (x1 - x0)
    flip = rnd.random() < 0.5
    bm = bmesh.new()
    nu = max(2, int(L / 0.09))
    e = [rnd.uniform(-1, 1) for _ in range(4)]
    grid = {}
    for i in range(nu + 1):
        for a in (-1, 1):
            for b in (-1, 1):
                t = i / nu
                wob = noise.noise(Vector((t * 5 + e[0] * 9, a * 3, e[1] * 7))) * 0.0022
                lift = warp * ((2 * t - 1) ** 2 - 0.3) + noise.noise(Vector((t * 3 + e[2] * 9, 2, e[3] * 7))) * 0.0012
                grid[i, a, b] = bm.verts.new(c + u * (L * (t - 0.5)) + w * (a * W / 2 + wob) + n * (b * T / 2 + lift))
    for i in range(nu):
        for q in (((-1, 1), (1, 1)), ((1, -1), (-1, -1)), ((1, 1), (1, -1)), ((-1, -1), (-1, 1))):
            (a, b), (a2, b2) = q
            bm.faces.new((grid[i, a, b], grid[i + 1, a, b], grid[i + 1, a2, b2], grid[i, a2, b2]))
    for i in (0, nu):
        bm.faces.new((grid[i, -1, -1], grid[i, 1, -1], grid[i, 1, 1], grid[i, -1, 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    sharp = [ed for ed in bm.edges if len(ed.link_faces) == 2 and ed.calc_face_angle() > 1.0]
    bmesh.ops.bevel(bm, geom=sharp, offset=min(bevel, T * 0.3), segments=2, affect="EDGES", profile=0.6)
    for v_ in bm.verts:                      # no arris stays straight for long
        q = v_.co * 14 + Vector((e[1] * 7, e[2] * 7, e[0] * 7))
        v_.co += Vector((noise.noise(q), noise.noise(q + Vector((7, 0, 0))), noise.noise(q + Vector((0, 7, 0))))) * 0.0022
    me = bpy.data.meshes.new("board")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("board", me)
    bpy.context.scene.collection.objects.link(o)
    finish(o, material or wood(), smooth=35)

    def uv(p, nn):
        d = p - c
        a = d.dot(u) + L / 2
        k = d.dot(w) / W + 0.5
        if abs(nn.dot(w)) > 0.7:
            k = 0.12 + 0.2 * (d.dot(n) / T + 0.5) if nn.dot(w) < 0 else 0.68 + 0.2 * (d.dot(n) / T + 0.5)
        elif abs(nn.dot(u)) > 0.7:
            a = a * 0.2 + d.dot(n)
        if flip:
            k = 1 - k
        return (s + a / ppl) / 2048, 1 - (y0 + (y1 - y0) * min(1, max(0, k))) / 2048
    decal(o, uv)
    v = rnd.uniform(0.82, 1.06) if tone is None else tone * rnd.uniform(0.92, 1.05)
    shade(o, v)
    if px == PX:                             # damp and boot marks climb from the floor, unevenly
        for lp, d in zip(me.loops, me.color_attributes["Shade"].data):
            q = me.vertices[lp.vertex_index].co
            z = q.z + 0.07 * noise.noise(q * 6)
            k = v * (0.36 + 0.64 * min(1, max(0, z / 0.26))) * (0.93 + 0.2 * noise.noise(q * 4 + Vector((e[0] * 5, 0, 0))))
            d.color = (min(1, k * 1.01), min(1, k), min(1, k * 0.98), 1)
    out = [o]
    for a, b in nails:                       # nail heads, driven a hair under the face
        p = c + u * (a - 0.5) * L + w * (b - 0.5) * W + n * (T / 2 + warp * ((2 * a - 1) ** 2 - 0.3))
        out.append(turned(p, n, [(-0.002, 0.0062), (0.0009, 0.0062), (0.0014, 0.0045)], nail_m(), segs=8))
    return out


def two(*at):
    return [(a, b) for a in at for b in (0.24, 0.77)]


def rope(points, r, name="rope", lay=None):
    """A laid rope along the points; UV2: U along by the lay, V round it."""
    pts = [Vector(p) for p in points]
    m, seg = mat("rope_lay", (0.7, 0.57, 0.38), 0.9), 10
    lay = lay or r * 7
    bm = bmesh.new()
    L = bm.loops.layers.uv.new("Decal")
    rings, d, ref = [], 0.0, None
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if ref is None:
            ref = t.orthogonal().normalized()
        ref = (ref - t * ref.dot(t)).normalized()
        b = t.cross(ref)
        if i:
            d += (p - pts[i - 1]).length
        rings.append(([bm.verts.new(p + (ref * math.cos(TAU * k / seg) + b * math.sin(TAU * k / seg)) * r) for k in range(seg)], d / lay))
    for (a, da), (b, db) in zip(rings, rings[1:]):
        for k in range(seg):
            j = (k + 1) % seg
            f = bm.faces.new((a[k], a[j], b[j], b[k]))
            for lo, uv in zip(f.loops, ((da, k / seg), (da, (k + 1) / seg), (db, (k + 1) / seg), (db, k / seg))):
                lo[L].uv = uv
    for r_ in (rings[0][0][::-1], rings[-1][0]):
        bm.faces.new(r_)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    return finish(o, m, smooth=80)


def move(parts, R=None, t=(0, 0, 0)):
    M = Matrix.Translation(t) @ (R.to_4x4() if R else Matrix.Identity(4))
    for o in parts:
        o.data.transform(M @ o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
    return parts


def rz(a):
    return Matrix.Rotation(a, 3, "Z")


def out(parts, name, size=1024, wide=0.2, edge=0.012, tight=0.03, bake=True, only=None):
    """Joins, bakes the wear mask and writes the .glb."""
    ps = K.flatten(parts)
    ink = [p for p in ps if p.data.materials and p.data.materials[0].name.startswith("ink")]   # paint casts no shade: kept out of the bake
    o = join([p for p in ps if p not in ink], name)
    for p in ink:
        p.hide_render = True
    P.bake([o], os.path.join(K.OUT, "..", "textures", "mask_%s.jpg" % name), size, wide=wide, edge=edge, tight=tight,
           samples=24, dry=not (BAKE and bake))
    if ink:
        for p in ink:
            P._prepare(p)
        o = join([o] + ink, name)
    P.export_glb(o, name)


# ------------------------------------------------------------------ the crate

CS, CH = 0.86, 0.74


def crate_parts(rnd, s=CS, h=CH, straps=True, text="S.C.", number="042", lamps=True, grey=0.25):
    ps = []
    t = 0.022                                  # board thickness
    pick = lambda: rnd.choice([p for p in PLANKS if (p[4] in GREY) == (rnd.random() < grey)])
    ps.append(K.box((s - 0.07, s - 0.07, h - 0.05), (0, 0, h / 2), dark(), bevel=0.0))
    n = max(3, round(h / 0.17))
    bw = (h - 0.02) / n
    for side in range(4):                      # four walls of boards, a batten up each end
        R = rz(side * math.pi / 2)
        nn, al = R @ -Y, R @ X
        ln = s - 0.036 if side % 2 == 0 else s - 0.036 - 2 * t
        for k in range(n):
            c = nn * (s / 2 - 0.018 - t / 2) + Z * (0.01 + bw * (k + 0.5))
            ps += board(rnd, c, al, nn, ln, bw - rnd.uniform(0.004, 0.009), t, plank=pick(), warp=rnd.uniform(-0.002, 0.003))
        for sg in (-1, 1):
            c = nn * (s / 2 - 0.009) + al * sg * (s / 2 - 0.052) + Z * h / 2
            ps += board(rnd, c, Z, nn, h - 0.012, 0.085, 0.018, plank=pick(), tone=0.9,
                        nails=[((k + 0.5) / n + d, b) for k in range(n) for d, b in ((-0.03, 0.3), (0.035, 0.7))])
        if side % 2 == 1:                      # a brace across two sides
            a = math.atan2(h - 0.1, s - 0.22)
            ps += board(rnd, nn * (s / 2 - 0.010) + Z * h / 2, al * math.cos(a) + Z * math.sin(a), nn, math.hypot(h, s) * 0.78, 0.075,
                        0.016, plank=pick(), tone=0.92, nails=two(0.06, 0.5, 0.94))
    m = max(3, round(s / 0.165))
    bw = s / m
    for k in range(m):                         # the lid
        ps += board(rnd, (0, -s / 2 + bw * (k + 0.5), h - t / 2), X, Z, s - 0.004, bw - rnd.uniform(0.004, 0.009), t, plank=pick(),
                    warp=rnd.uniform(0, 0.002), nails=two(0.055, 0.945) + (two(0.5) if k % 2 else []))
    if straps:
        steel = mat("strap_band", (0.5, 0.2, 0.1), 0.45, 0.7)
        for x in (-0.24 * s, 0.24 * s):
            q = s / 2 + 0.004
            path = [(-q + 0.03, 0.001), (-q, 0.004), (-q, h - 0.014), (-q + 0.012, h + 0.0035), (q - 0.012, h + 0.0035), (q, h - 0.014), (q, 0.004), (q - 0.03, 0.001)]
            for (y0, z0), (y1, z1) in zip(path, path[1:]):
                d = Vector((0, y1 - y0, z1 - z0))
                nrm = Vector((0, -d.z, d.y)).normalized()
                o = K.box((0.046, d.length + 0.002, 0.0028), (0, 0, 0), steel, bevel=0.0008, segs=1)
                B = Matrix((X, d.normalized(), X.cross(d.normalized()))).transposed()
                ps += move([o], B, Vector((x, (y0 + y1) / 2, (z0 + z1) / 2)))
            for yy in (-0.36 * s, 0.36 * s, 0.02):
                ps.append(turned((x, yy, h + 0.004), Z, [(0, 0.011), (0.003, 0.0105), (0.0055, 0.006), (0.006, 0)], nail_m(), segs=12))
            ps.append(K.box((0.06, 0.05, 0.006), (x, -0.16 * s, h + 0.0065), nail_m(), bevel=0.002, segs=2))   # the crimped seal
            ps.append(K.box((0.064, 0.006, 0.008), (x, -0.16 * s, h + 0.007), nail_m(), bevel=0.002, segs=2))
    irons = mat("corner_iron", (0.2, 0.19, 0.18), 0.5, 0.8)
    a = 0.085 * s / CS
    for sx in (-1, 1):                         # pressed corner irons, three leaves each
        for sy in (-1, 1):
            q = s / 2 + 0.002
            ps.append(K.box((a, a, 0.004), (sx * (q - a / 2), sy * (q - a / 2), h + 0.002), irons, bevel=0.0015, segs=2))
            ps.append(K.box((a, 0.004, a), (sx * (q - a / 2), sy * q, h + 0.004 - a / 2), irons, bevel=0.0015, segs=2))
            ps.append(K.box((0.004, a, a), (sx * q, sy * (q - a / 2), h + 0.004 - a / 2), irons, bevel=0.0015, segs=2))
            ps.append(turned((sx * (q - a * 0.6), sy * (q - a * 0.6), h + 0.004), Z, [(0, 0.012), (0.003, 0.011), (0.006, 0.006), (0.0064, 0)], irons, segs=12))
    ink = mat("ink_stencil", (0.05, 0.045, 0.04), 0.8)
    if text:
        for body, size, y in ((text, 0.15, 0.075), (number, 0.11, -0.085)):
            o = stamp(body, size * s, 0.0004, ink)
            ps += move([o], None, (0, y * s, h + 0.0012))
        o = stamp("THIS SIDE UP", 0.052 * s, 0.0004, ink)
        ps += move([o], Matrix.Rotation(math.pi / 2, 3, "X"), (0, -s / 2 + 0.0165, h * 0.62))
        for o in ps[-3:]:
            decal(o, lambda p, nn: (p.x * 0.45, p.y * 0.45 + p.z * 0.45))
    if lamps:
        bez = mat("lamp_bezel_iron", (0.3, 0.3, 0.3), 0.5, 0.8)
        lens = mat("lamp_lens", (0.1, 0.2, 0.12), 0.1)
        for p, d in (((0.0, -0.3 * s, h + 0.001), Z),):
            ps.append(turned(p, d, [(0, 0.043), (0.006, 0.043), (0.009, 0.039), (0.012, 0.034), (0.018, 0.033), (0.02, 0.03), (0.016, 0.0275), (0.008, 0.027)], bez, segs=36))
            ps.append(turned(p, d, [(0.004, 0.0272)] + [(0.010 + 0.011 * math.sin(k * math.pi / 12), 0.0272 * math.cos(k * math.pi / 12)) for k in range(6)] + [(0.021, 0)], lens, segs=32))
            for k in range(3):
                q = Vector((0, 0, 1)).rotation_difference(Vector(d))
                e = Vector(p) + q @ Vector((math.cos(k * TAU / 3 + 0.5) * 0.0385, math.sin(k * TAU / 3 + 0.5) * 0.0385, 0.008))
                ps.append(turned(e, d, [(0, 0.0036), (0.002, 0.003), (0.0025, 0)], nail_m(), segs=8))
    for sg in (-1, 1):                         # rope handles on the braced sides
        x = sg * (s / 2 + 0.006)
        pts = bend([(x - sg * 0.02, -0.11 * s, h * 0.72), (x + sg * 0.012, -0.10 * s, h * 0.71), (x + sg * 0.02, -0.06 * s, h * 0.63), (x + sg * 0.022, 0, h * 0.60),
                    (x + sg * 0.02, 0.06 * s, h * 0.63), (x + sg * 0.012, 0.10 * s, h * 0.71), (x - sg * 0.02, 0.11 * s, h * 0.72)], 6)
        ps.append(rope(pts, 0.011))
    return ps


def crate(v):
    text, number, grey = (("S.C.", "042", 0.25), ("PORT", "117", 0.55), ("TEA", "No 9", 0.1))[v]
    out(crate_parts(random.Random(11 + v * 7), text=text, number=number, grey=grey), "crate_%d" % v, 2048)


def crate_stack():
    r = random.Random(5)
    a = crate_parts(r, lamps=False, text="COFFEE", number="60 KG", grey=0.5)
    b = move(crate_parts(r, 0.7, 0.56, straps=False, lamps=False, text="TEA", number="No 7", grey=0.1), rz(0.3), (0.04, 0.02, CH + 0.008))
    c = move(crate_parts(r, 0.46, 0.36, straps=False, lamps=False, text="", grey=0.7), rz(-0.35), (-0.04, 0.03, CH + 0.572))
    out(a + b + c, "crate_stack", 2048)


def goal():
    """A chequer-plate hatch let into the boards, a thin ring of amber glass round its rim."""
    st = mat("plate_iron", (0.3, 0.29, 0.28), 0.5, 0.8)
    glow = mat("goal_glow", (1.0, 0.6, 0.2), 0.3, emit=0.35, emit_color=(1.0, 0.36, 0.05))
    ps = [turned((0, 0, 0), Z, [(0.0006, 0.345), (0.0012, 0.342), (0.0012, 0.0)], dark(), segs=96),
          turned((0, 0, 0), Z, [(0.0, 0.336), (0.004, 0.336), (0.0065, 0.332), (0.0065, 0.302), (0.0045, 0.299), (0.001, 0.299)], st, segs=96),
          turned((0, 0, 0), Z, [(0.001, 0.2985), (0.0042, 0.2975), (0.0052, 0.294), (0.0052, 0.283), (0.0042, 0.2795), (0.001, 0.2785)], glow, segs=96),
          turned((0, 0, 0), Z, [(0.001, 0.278), (0.0045, 0.278), (0.0062, 0.275), (0.0062, 0.262), (0.004, 0.259), (0.0032, 0.259), (0.0032, 0.0)], st, segs=96)]
    for k in range(8):
        a = k * TAU / 8 + 0.2
        ps += screw((math.cos(a) * 0.317, math.sin(a) * 0.317, 0.0058), 0.0105, nail_m(), dark(), turn=k * 1.3)
    g = 0.036
    for i in range(-7, 8):                     # the raised lozenges, each at right angles to the next
        for j in range(-7, 8):
            if math.hypot(i * g, j * g) > 0.24:
                continue
            o = K.sphere(1.0, (0, 0, 0), st, segs=10, rings=6)
            o.data.transform(Matrix.Diagonal((0.0165, 0.0052, 0.0036, 1)))
            ps += move([o], rz(math.pi / 4 if (i + j) % 2 else -math.pi / 4), (i * g, j * g, 0.0032))
    for x in (-0.09, 0.09):                    # two finger holes to lift it by
        ps.append(turned((x, 0, 0.0034), Z, [(0, 0.017), (0.0034, 0.017), (0.0044, 0.0145), (0.002, 0.013), (0.002, 0)], st, segs=24))
        ps.append(turned((x, 0, 0.0034), Z, [(0.0021, 0.0125), (0.0024, 0.0)], dark(), segs=20))
    out(ps, "goal", 1024, edge=0.005)


# ------------------------------------------------------------------ dressing

def barrel():
    r = random.Random(8)
    h, r0, r1, n = 0.74, 0.225, 0.275, 20
    prof = lambda z: r0 + (r1 - r0) * max(0.0, math.sin(math.pi * z / h)) ** 0.9
    ps = []
    for k in range(n):                         # staves
        y0, y1, x0, x1, row = r.choice([p for p in PLANKS if p[3] - p[2] > 640])
        a0, a1 = TAU * k / n, TAU * (k + 1) / n
        g = 0.0016
        bm = bmesh.new()
        L = bm.loops.layers.uv.new("Decal")
        rows, s = [], r.uniform(x0, x1 - 480)
        lift = r.uniform(-0.0012, 0.0012)
        for i in range(17):
            z = h * i / 16
            R = prof(z) + lift
            row_ = []
            for q in range(4):
                a = a0 + (a1 - a0) * q / 3 + (g / R if q == 0 else -g / R if q == 3 else 0)
                row_.append(bm.verts.new((R * math.cos(a), R * math.sin(a), z)))
            for a in (a1 - g / R, a0 + g / R):
                row_.append(bm.verts.new(((R - 0.024) * math.cos(a), (R - 0.024) * math.sin(a), z)))
            rows.append(row_)
        vv = [0, 1 / 3, 2 / 3, 1, 0.8, 0.2, 0]
        for i in range(16):
            for q in range(6):
                j = (q + 1) % 6
                f = bm.faces.new((rows[i][q], rows[i][j], rows[i + 1][j], rows[i + 1][q]))
                for lo, (ii, vq) in zip(f.loops, ((i, vv[q]), (i, vv[q + 1]), (i + 1, vv[q + 1]), (i + 1, vv[q]))):
                    lo[L].uv = ((s + ii * 28) / 2048, 1 - (y0 + (y1 - y0) * vq) / 2048)
        for q in (rows[0][::-1], rows[-1]):
            f = bm.faces.new(q)
            for lo in f.loops:
                lo[L].uv = ((s + 20 + lo.vert.co.x * 300) / 2048, 1 - (y0 + 30 + lo.vert.co.y * 80) / 2048)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("stave")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new("stave", me)
        bpy.context.scene.collection.objects.link(o)
        finish(o, mat("oak_wood", (0.4, 0.25, 0.14), 0.7), smooth=35)
        ps.append(shade(o, r.uniform(0.8, 1.1)))
    ps.append(turned((0, 0, 0.03), Z, [(0, r0 - 0.03), (h - 0.08, r0 - 0.03)], dark(), segs=32))
    oak = mat("oak_wood", (0.4, 0.25, 0.14), 0.7)
    for k in range(5):                         # the head: five boards cut round
        w = 2 * (r0 - 0.022) / 5
        x = -(r0 - 0.022) + w * (k + 0.5)
        half = math.sqrt(max(0.004, (r0 - 0.022) ** 2 - (abs(x) - w * 0.25) ** 2))
        ps += board(r, (x, 0, h - 0.022), Y, Z, half * 2, w - 0.003, 0.02, material=oak)
    hoop = mat("hoop_rust", (0.3, 0.18, 0.12), 0.7, 0.7)
    for z, w in ((0.03, 0.036), (0.15, 0.03), (0.25, 0.028), (h - 0.25, 0.028), (h - 0.15, 0.03), (h - 0.03, 0.036)):
        a, b = z - w / 2, z + w / 2
        ps.append(turned((0, 0, 0), Z, [(a, prof(max(0, a)) - 0.002), (a, prof(max(0, a)) + 0.004), (b, prof(min(h, b)) + 0.004), (b, prof(min(h, b)) - 0.002)], hoop, segs=64))
        q = r.uniform(0, TAU)
        for d in (-0.05, 0.05):
            d_ = Vector((math.cos(q + d), math.sin(q + d), 0))
            ps.append(turned(d_ * (prof(z) + 0.003) + Z * z, d_, [(0, 0.008), (0.003, 0.007), (0.005, 0)], hoop, segs=10))
    ps.append(turned((0.09, 0.02, h - 0.013), Z, [(0, 0.026), (0.012, 0.024), (0.014, 0.02), (0.014, 0)], oak, segs=20))
    for o in ps:
        if not o.data.uv_layers.get("Decal"):
            decal(o, lambda p, nn: (p.x * 0.3 + 0.1, p.y * 0.3 + p.z * 0.2 + 0.2))
    out(ps, "barrel", 1024)


def rope_coil():
    R = 0.034
    pts = []
    for lay_, (ra, rb, turns) in enumerate(((0.33, 0.13, 2.9), (0.15, 0.31, 2.4), (0.29, 0.17, 1.9))):
        n = int(turns * 30)
        for i in range(n):
            u = i / n
            a = TAU * (turns * u) + lay_ * 2.1
            r = ra + (rb - ra) * u + 0.006 * math.sin(a * 2.3 + lay_)
            pts.append((r * math.cos(a), r * math.sin(a), R + lay_ * R * 1.72 + 0.004 * math.sin(a * 1.7)))
    a = [(0.33, 0.0, R), (0.36, -0.16, R), (0.32, -0.33, R), (0.40, -0.46, R), (0.54, -0.5, R)]
    tail = bend(a[::-1], 10)
    o1 = rope(tail + pts[1:], R)
    whip = turned((0.525, -0.497, R), (1, -0.2, 0), [(0, R * 1.05), (0.03, R * 1.05)], mat("whipping_iron", (0.2, 0.15, 0.1), 0.8), segs=16)
    decal(whip, lambda p, n: (p.y * 3, p.z * 3))
    out([o1, whip], "rope_coil", 1024, tight=0.05)


def sack(rnd, L=0.54, W=0.34, T=0.2):
    """A full, tied burlap sack lying on its side: slumped, creased towards the neck."""
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=84, v_segments=52, radius=1)
    e = rnd.uniform(0, 50)
    pw = lambda v, p: math.copysign(abs(v) ** p, v)
    for v in bm.verts:
        d = v.co.normalized()
        ax = d.x                                    # -1 the bottom seam .. +1 the neck
        neck = max(0.0, (ax - 0.55) / 0.45)
        p = Vector((pw(d.x, 0.72) * L / 2, pw(d.y, 0.62) * W / 2, pw(d.z, 0.8) * T / 2))
        k = 1 - 0.86 * neck ** 1.3
        p.y *= k
        p.z *= k
        p.x += neck ** 1.6 * 0.045
        ang = math.atan2(d.z, d.y)
        p += d * (0.012 * noise.noise(d * 2.2 + Vector((e, 0, 0))) + 0.005 * noise.noise(d * 6 + Vector((0, e, 0))))
        crease = math.sin(ang * 9 + 2 * noise.noise(d * 2 + Vector((e, e, 0)))) * max(0, ax - 0.1) ** 1.2 * (1 - neck * 0.5)
        p += Vector((0, d.y, d.z)) * 0.018 * crease
        fold = 1 - abs(noise.noise(Vector((p.x * 9 + e, p.y * 5 + p.z * 7, e)))) * 2    # slack cloth: sharp ridges
        p += d * 0.006 * max(0, fold - 0.55) / 0.45 * (1 - neck)
        p.z -= 0.034 * max(0, 1 - (p.x / (L * 0.3)) ** 2) * max(0, d.z)                      # the top sags
        if ax < -0.82:                              # the sewn bottom: pinched corners
            p.z *= 0.75
        p.z = max(p.z, -T * 0.42) + T * 0.42        # sits flat
        v.co = p
    me = bpy.data.meshes.new("sack")
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new("sack", me)
    bpy.context.scene.collection.objects.link(o)
    finish(o, mat("burlap", (0.55, 0.47, 0.35), 0.9), smooth=180)
    sx, sy = rnd.random(), rnd.random()
    decal(o, lambda p, n: (p.x * 2.4 + sx, (p.y + math.copysign(p.z, p.y)) * 2.4 + sy))
    shade(o, rnd.uniform(0.85, 1.08))
    ps = [o]
    nx, nz = L / 2 + 0.012, T * 0.42
    ps.append(rope([(nx, 0.03 * math.cos(a), nz + 0.026 * math.sin(a)) for a in [k * TAU / 16 for k in range(17)]], 0.0055))
    ps.append(rope([(nx + 0.006, 0.03 * math.cos(a), nz + 0.026 * math.sin(a)) for a in [k * TAU / 16 for k in range(17)]], 0.0055))
    fl = turned((nx + 0.002, 0, nz), X, [(0, 0.022), (0.03, 0.036), (0.05, 0.05), (0.052, 0.046), (0.03, 0.028)], mat("burlap", (0.55, 0.47, 0.35), 0.9), segs=28, smooth=80)
    for v in fl.data.vertices:
        if v.co.x > nx + 0.02:
            a = math.atan2(v.co.z - nz, v.co.y)
            f = 1 + 0.28 * math.sin(a * 5 + e) + 0.1 * math.sin(a * 11)
            v.co.y *= f
            v.co.z = nz + (v.co.z - nz) * f * 0.8
            v.co.x += 0.008 * math.sin(a * 3 + e)
    decal(fl, lambda p, n: (p.y * 1.5, p.x * 1.5))
    ps.append(shade(fl, 0.9))
    ink = mat("ink_stencil", (0.05, 0.045, 0.04), 0.8)
    return ps


def sack_pile():
    r = random.Random(21)
    ps = []
    for (x, y, z), yaw, roll in (((-0.2, 0.16, 0), 0.12, 0), ((0.22, 0.12, 0), 3.0, 0), ((0.0, -0.2, 0), 0.28, 0), ((0.03, 0.03, 0.155), 1.35, 0.05)):
        ps += move(sack(r), rz(yaw) @ Matrix.Rotation(roll, 3, "X"), (x, y, z))
    out(ps, "sack_pile", 1024, tight=0.05, edge=0.004)


def pallet():
    r = random.Random(5)
    ps = []
    for y in (-0.4, 0.0, 0.4):
        for x in (-0.38, 0.0, 0.38):
            ps += board(r, (x, y, 0.055), X, Z, 0.13, 0.09, 0.075, tone=0.75)
        ps += board(r, (0, y, 0.009), X, Z, 0.9, 0.09, 0.018, tone=0.7)
        ps += board(r, (0, y, 0.102), X, Z, 0.9, 0.09, 0.018, tone=0.75)
    for i in range(7):
        ps += board(r, (-0.4 + i * 0.1333, 0, 0.12), Y, Z, 0.9, 0.092 if i % 2 else 0.1, 0.018, warp=r.uniform(-0.002, 0.004), tone=0.82,
                    plank=r.choice([p for p in PLANKS if (p[4] in GREY) == (r.random() < 0.6)]), nails=two(0.055, 0.5, 0.945))
    out(ps, "pallet", 1024)


def tarp_stack():
    """Goods under a tarpaulin: the canvas is a cloth simulation dropped over three cases, then roped down."""
    sc = bpy.context.scene
    tmp = mat("tmp", (0.5, 0.5, 0.5))
    cases = [K.box((0.62, 0.5, 0.42), (-0.1, 0.05, 0.21), tmp, rot=(0, 0, 0.12), bevel=0.02), K.box((0.4, 0.36, 0.3), (-0.12, 0.04, 0.57), tmp, rot=(0, 0, 0.5), bevel=0.02),
             K.box((0.3, 0.42, 0.26), (0.36, -0.04, 0.13), tmp, rot=(0, 0, -0.2), bevel=0.02)]
    bpy.ops.mesh.primitive_plane_add(size=6)
    ground = K.active()
    for o in cases + [ground]:
        m = o.modifiers.new("c", "COLLISION")
        o.collision.thickness_outer = 0.008
        o.collision.cloth_friction = 12
    bpy.ops.mesh.primitive_grid_add(x_subdivisions=76, y_subdivisions=66, size=1, location=(0.04, 0, 0.78))
    t = K.active()
    t.data.transform(Matrix.Diagonal((1.62, 1.36, 1, 1)) )
    for v in t.data.vertices:
        v.co.z += 0.012 * noise.noise(v.co * 3)
    decal(t, lambda p, n: (p.x * 4, p.y * 4))
    c = t.modifiers.new("cloth", "CLOTH")
    c.settings.quality = 5
    c.settings.mass = 0.35
    c.settings.tension_stiffness = c.settings.compression_stiffness = 25
    c.settings.shear_stiffness = 12
    c.settings.bending_stiffness = 0.35
    c.collision_settings.distance_min = 0.006
    c.collision_settings.use_self_collision = True
    c.collision_settings.self_distance_min = 0.004
    c.point_cache.frame_end = 46
    for f in range(1, 47):
        sc.frame_set(f)
        bpy.context.view_layer.update()
    K.select(t)
    bpy.ops.object.modifier_apply(modifier=c.name)
    for o in cases + [ground]:
        bpy.data.objects.remove(o)
    u_ = t.modifiers.new("u", "SUBSURF")
    u_.levels = 1
    bpy.ops.object.modifier_apply(modifier=u_.name)
    s_ = t.modifiers.new("s", "SOLIDIFY")
    s_.thickness = 0.004
    bpy.ops.object.modifier_apply(modifier=s_.name)
    t.data.transform(t.matrix_world)
    t.matrix_world = Matrix.Identity(4)
    finish(t, mat("tarp_canvas", (0.3, 0.33, 0.27), 0.85), smooth=180)
    sc.frame_set(1)
    ps = [t]
    # two lashings that follow the canvas over the heap
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromObject(t, bpy.context.evaluated_depsgraph_get())
    for (x0, y0), (x1, y1) in (((-0.3, -0.62), (-0.1, 0.62)), ((0.12, -0.62), (0.02, 0.62))):
        pts, last = [], None
        for k in range(61):
            x, y = x0 + (x1 - x0) * k / 60, y0 + (y1 - y0) * k / 60
            hit = bvh.ray_cast(Vector((x, y, 2)), Vector((0, 0, -1)))[0]
            pts.append(Vector((x, y, (hit.z if hit else 0.0) + 0.011)))
        top = [p.z for p in pts]                 # taut: the upper hull of the profile
        for i in range(61):
            for a in range(0, i + 1, 3):
                for b_ in range(i, 61, 3):
                    if b_ > a:
                        z = top[a] + (top[b_] - top[a]) * (i - a) / (b_ - a)
                        pts[i].z = max(pts[i].z, z - 0.004 - 0.0 * z)
        ps.append(rope(pts, 0.0095))
    out(ps, "tarp_stack", 2048, wide=0.25, edge=0.004, tight=0.04)


def anchor():
    m = mat("anchor_rust", (0.3, 0.18, 0.12), 0.8, 0.5)
    ps = [turned((0, -0.4, 0.05), Y, [(0, 0.03), (0.02, 0.05), (0.08, 0.05), (0.2, 0.038), (0.78, 0.03), (0.8, 0.045), (0.86, 0.045), (0.88, 0.03)], m, segs=24)]
    ps.append(K.torus(0.075, 0.014, (0, 0.53, 0.05), m, rot=(0, 0.5, 0), verts=40, minor=12))
    ps.append(turned((-0.3, 0.36, 0.05), X, [(0, 0.012), (0.01, 0.022), (0.3, 0.028), (0.59, 0.022), (0.6, 0.012)], m, segs=18))
    for sx in (-1, 1):
        ps.append(K.sphere(0.036, (sx * 0.3, 0.36, 0.05), m, segs=18, rings=12))
        pts = [(sx * 0.42 * math.sin(a), -0.4 + 0.42 * (1 - math.cos(a)) * 0.95, 0.05) for a in [k * 1.15 / 12 for k in range(13)]]
        ps.append(K.tube(pts, [0.05 - 0.024 * k / 12 for k in range(13)], m, verts=14))
        tip = Vector(pts[-1])
        a = 1.15
        d = Vector((sx * math.cos(a), math.sin(a), 0))
        f = prism([(-0.085, -0.1), (0.085, -0.1), (0.05, 0.03), (0.0, 0.13), (-0.05, 0.03)], 0.022, (0, 0, 0), m, bevel=0.006)
        B = Matrix((Z, d, Z.cross(d))).transposed()
        ps += move([f], B @ Matrix.Rotation(0.0, 3, "X"), tip - d * 0.03)
    for o in ps:
        for v in o.data.vertices:                    # scaled by years of rust
            v.co += Vector((noise.noise(v.co * 30), noise.noise(v.co * 30 + Vector((9, 0, 0))), noise.noise(v.co * 30 + Vector((0, 9, 0))))) * 0.003
    out(move(ps, rz(0.5)), "anchor", 1024)


def bollard():
    """A cast-iron mooring bollard with a hawser thrown round it."""
    m = mat("bollard_paint", (0.1, 0.12, 0.12), 0.5, 0.3)
    prof = [(0, 0.27), (0.03, 0.27)] + [(0.03 + 0.012 * math.sin(k * math.pi / 8), 0.258 + 0.012 * math.cos(k * math.pi / 8)) for k in range(1, 5)]
    prof += [(0.05, 0.19), (0.09, 0.155), (0.16, 0.14), (0.3, 0.135), (0.38, 0.145), (0.42, 0.175), (0.45, 0.205), (0.48, 0.213), (0.52, 0.2), (0.55, 0.16), (0.565, 0.09), (0.57, 0)]
    ps = [turned((0, 0, 0), Z, prof, m, segs=64, smooth=50)]
    for k in range(6):
        a = k * TAU / 6
        ps += nut((math.cos(a) * 0.225, math.sin(a) * 0.225, 0.042), Z, 0.022, mat("nut_rust", (0.3, 0.2, 0.14), 0.7, 0.6), turn=k * 0.7)
    R = 0.026
    pts = []
    for i in range(76):
        a = i * TAU / 24
        pts.append(((0.142 + R + 0.003 * math.sin(a * 2)) * math.cos(a), (0.142 + R) * math.sin(a), 0.14 + i * 0.0021 * 1.06 + 0.004 * math.sin(a * 1.3)))
    end = Vector(pts[-1])
    pts += bend([end, end + Vector((-0.09, 0.12, -0.05)), (0.05, 0.42, 0.06), (0.16, 0.56, R), (0.36, 0.6, R), (0.5, 0.5, R)], 9)[1:]
    ps.append(rope(pts, R))
    for o in ps:
        if not o.data.uv_layers.get("Decal"):
            decal(o, lambda p, n: (p.x, p.y))
    out(ps, "bollard", 1024)


def lamp_post():
    m = mat("post_paint", (0.07, 0.1, 0.09), 0.45, 0.3)
    brass = mat("post_brass", (0.7, 0.5, 0.25), 0.4, 1.0)
    glass = mat("lamp_glow", (1.0, 0.75, 0.42), 0.2, emit=5.0, emit_color=(1.0, 0.72, 0.36))
    ps = [turned((0, 0, 0), Z, [(0, 0.17), (0.05, 0.17), (0.06, 0.16), (0.075, 0.135), (0.09, 0.13), (0.25, 0.115), (0.265, 0.125), (0.285, 0.125), (0.3, 0.11),
                                (0.33, 0.075), (0.42, 0.055), (0.44, 0.066), (0.46, 0.066), (0.48, 0.05), (1.45, 0.034), (1.46, 0.045), (1.48, 0.048), (1.5, 0.045), (1.51, 0.034),
                                (1.6, 0.03), (1.64, 0.06), (1.67, 0.075), (1.69, 0.075)], m, segs=48)]
    for k in range(12):                              # flutes on the shaft
        a = k * TAU / 12
        d = Vector((math.cos(a), math.sin(a), 0))
        ps.append(K.rod(d * 0.05 + Z * 0.5, d * 0.034 + Z * 1.43, 0.0075, m, r2=0.005, verts=8))
    for k in range(8):
        a = k * TAU / 8
        d = Vector((math.cos(a), math.sin(a), 0))
        o = K.box((0.012, 0.05, 0.12), (0, 0, 0), m, bevel=0.005, segs=2)
        ps += move([o], rz(a), d * 0.12 + Z * 0.17)
    ps.append(K.rod((-0.2, 0, 1.54), (0.2, 0, 1.54), 0.011, m, verts=14))
    for s in (-1, 1):
        ps.append(K.sphere(0.02, (s * 0.2, 0, 1.54), brass, segs=18, rings=12))
    # the lantern: tapered, six panes in an iron frame, a vented roof
    z0, z1, a0, a1 = 1.7, 1.98, 0.085, 0.135
    for k in range(6):
        a, b = k * TAU / 6, (k + 1) * TAU / 6
        p = [Vector((r * math.cos(t), r * math.sin(t), z)) for r, t, z in ((a0, a, z0), (a0, b, z0), (a1, b, z1), (a1, a, z1))]
        ps.append(K.rod(p[0], p[3], 0.0065, m, verts=8))
        ps.append(K.rod(p[3], p[2], 0.008, m, verts=8))
        ps.append(K.rod(p[0], p[1], 0.008, m, verts=8))
        me = bpy.data.meshes.new("pane")
        me.from_pydata([v * 0.985 + Z * (v.z * 0.015) for v in p], [], [(0, 1, 2, 3)])
        o = bpy.data.objects.new("pane", me)
        bpy.context.scene.collection.objects.link(o)
        ps.append(finish(o, mat("lamp_pane_glass", (1.0, 0.85, 0.6), 0.1, alpha=0.3), smooth=0))
    ps.append(turned((0, 0, z1), Z, [(-0.004, 0.142), (0.004, 0.158), (0.012, 0.158), (0.05, 0.105), (0.09, 0.07), (0.1, 0.05), (0.13, 0.05), (0.135, 0.062), (0.15, 0.055), (0.165, 0.02)], m, segs=6, smooth=20))
    ps.append(turned((0, 0, z1 + 0.16), Z, [(0, 0.012), (0.012, 0.022), (0.03, 0.022), (0.045, 0.01), (0.07, 0)], brass, segs=20))
    ps.append(turned((0, 0, 1.69), Z, [(0, 0.03), (0.05, 0.03), (0.055, 0.02)], brass, segs=20))
    ps.append(turned((0, 0, 1.745), Z, [(0, 0.012), (0.03, 0.028), (0.08, 0.036), (0.12, 0.03), (0.15, 0.012), (0.155, 0)], glass, segs=20, smooth=80))
    for o in ps:
        decal(o, lambda p, n: (p.x, p.z))
    out(ps, "lamp_post", 1024)


JOBS = dict(crate_0=lambda: crate(0), crate_1=lambda: crate(1), crate_2=lambda: crate(2), crate_stack=crate_stack, goal=goal, barrel=barrel, rope_coil=rope_coil, sack_pile=sack_pile, pallet=pallet,
            tarp_stack=tarp_stack, anchor=anchor, bollard=bollard, lamp_post=lamp_post)

if __name__ == "__main__":
    args = [a for a in sys.argv[sys.argv.index("--") + 1:] if not a.startswith("--")]
    K.OUT = args[0]
    os.makedirs(K.OUT, exist_ok=True)
    os.makedirs(os.path.join(K.OUT, "..", "textures"), exist_ok=True)
    for name, fn in JOBS.items():
        if len(args) == 1 or name in args[1:]:
            reset()
            fn()
