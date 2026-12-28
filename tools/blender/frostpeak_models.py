"""Props for game 5 (Frostpeak Games): podium on a medal stage, flagpole, spectators (tinted per instance), snowy
pine and spruce, torch cauldron, floodlight mast, finish arch, start gate, grandstand section and its end wall,
scoreboard, TV camera tower, judges' tower, the jump's start house and the four-man bobsled (its push handles and
brake lever apart, so the game can move them). Deterministic; output
CC BY-SA 4.0;
provenance: this script.
Run: blender -b --factory-startup -P tools/blender/frostpeak_models.py -- godot/games/frostpeak/art/models [names]
(names: the functions below to run, e.g. bobsled; all when none are given)
1 unit = 1 m, Z up in Blender, fronts face -Y. The ice oval and the jump hill are built by the game from the
events' own geometry, so what you see is what the physics uses.
Materials the game recolours or replaces by name: "coat" (spectator, instance colour), "hat" and "scarf" (instance
custom colour), "face" (skin tones), "pine_needles" (snow-on-branches shader).
"""
import bpy, bmesh, math, os, sys, random
from mathutils import Matrix, Vector

out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
os.makedirs(out_dir, exist_ok=True)
MATS = {}


def mat(name, color, rough=0.6, metal=0.0, emit=0.0, coat=0.0, alpha=1.0):
    if name in MATS:
        return MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*color, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if coat:
        b.inputs["Coat Weight"].default_value = coat
    if emit:
        b.inputs["Emission Color"].default_value = (*color, 1)
        b.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    MATS[name] = m
    return m


def active():
    return bpy.context.active_object


def reset():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def put(o, material, smooth=False, bevel=0.0):
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width = bevel
        b.segments = 2
        b.limit_method = "ANGLE"
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier=b.name)
    o.data.materials.clear()
    o.data.materials.append(material)
    if smooth:
        bpy.ops.object.shade_smooth()
    return o


def box(size, loc, material, rot=(0, 0, 0), bevel=0.02):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = active()
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return put(o, material, bevel=bevel)


def cyl(r, depth, loc, material, rot=(0, 0, 0), r2=None, verts=20, smooth=True):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=depth, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=depth, location=loc, rotation=rot)
    return put(active(), material, smooth)


def sphere(r, loc, material, scale=(1, 1, 1), segs=16, rings=10):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc)
    o = active()
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    return put(o, material, True)


class Kit:
    """Many simple parts gathered into one bmesh per material (fast: no operator per part). obj() turns each
    material's bmesh into an object, ready to join and export."""

    def __init__(self):
        self.bms = {}
        self.smooth = {}

    def _bm(self, m, smooth=False):
        if m.name not in self.bms:
            self.bms[m.name] = (bmesh.new(), m)
        if smooth:
            self.smooth[m.name] = True
        return self.bms[m.name][0]

    def box(self, m, center, size, rz=0.0, rx=0.0, ry=0.0):
        mt = (Matrix.Translation(center) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y")
              @ Matrix.Rotation(rx, 4, "X") @ Matrix.Diagonal((*size, 1)))
        bmesh.ops.create_cube(self._bm(m), size=1.0, matrix=mt)

    def bar(self, m, a, b, w, h=None):
        """A square beam from point a to point b."""
        a, b = Vector(a), Vector(b)
        d = b - a
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        mt = Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4() @ Matrix.Diagonal((w, h or w, d.length, 1))
        bmesh.ops.create_cube(self._bm(m), size=1.0, matrix=mt)

    def tube(self, m, a, b, r, r2=None, segs=8, smooth=True):
        a, b = Vector(a), Vector(b)
        d = b - a
        q = Vector((0, 0, 1)).rotation_difference(d.normalized())
        mt = Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4()
        bmesh.ops.create_cone(self._bm(m, smooth), cap_ends=True, segments=segs, radius1=r,
                              radius2=r if r2 is None else r2, depth=d.length, matrix=mt)

    def ball(self, m, center, r, scale=(1, 1, 1), segs=10, rings=6):
        mt = Matrix.Translation(center) @ Matrix.Diagonal((*scale, 1))
        bmesh.ops.create_uvsphere(self._bm(m, True), u_segments=segs, v_segments=rings, radius=r, matrix=mt)

    def rings(self, m, rings, smooth=True, cap=True):
        """A lofted surface through rings of points (same count each), bottom to top; capped."""
        bm = self._bm(m, smooth)
        vs = [[bm.verts.new(p) for p in ring] for ring in rings]
        n = len(vs[0])
        for k in range(len(vs) - 1):
            for i in range(n):
                j = (i + 1) % n
                bm.faces.new((vs[k][i], vs[k][j], vs[k + 1][j], vs[k + 1][i]))
        if cap:
            bm.faces.new(list(reversed(vs[0])))
            bm.faces.new(vs[-1])

    def obj(self):
        out = []
        for name, (bm, m) in self.bms.items():
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new(name)
            bm.to_mesh(me)
            bm.free()
            if self.smooth.get(name):
                me.shade_smooth()
            o = bpy.data.objects.new(name, me)
            bpy.context.collection.objects.link(o)
            o.data.materials.append(m)
            out.append(o)
        self.bms = {}
        self.smooth = {}
        return out


def export(parts, name):
    for x in bpy.context.selected_objects:
        x.select_set(False)
    for o in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    active().name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), use_selection=True,
                              export_format="GLB", export_yup=True, export_apply=True)
    print("exported", name)
    reset()


SNOW = mat("snow", (0.95, 0.97, 1.0), 0.6)
WOOD = mat("wood", (0.5, 0.35, 0.22), 0.8)
STEEL = mat("steel", (0.7, 0.72, 0.76), 0.35, 0.9)
DARK_STEEL = mat("dark_steel", (0.22, 0.24, 0.28), 0.45, 0.8)
CONCRETE = mat("stand_concrete", (0.66, 0.67, 0.7), 0.85)
GLASS = mat("glass", (0.55, 0.75, 0.9), 0.05, 0.2, alpha=0.35)
WINDOW = mat("window", (0.28, 0.42, 0.55), 0.08, 0.4, coat=1.0)
LAMP = mat("flood_lamp", (1.0, 0.97, 0.9), 0.3, emit=6.0)
RED = mat("venue_red", (0.78, 0.1, 0.12), 0.45)
WHITE = mat("venue_white", (0.93, 0.94, 0.96), 0.5)
BLUE = mat("venue_blue", (0.1, 0.25, 0.62), 0.5)


def podium():
    """The medal stage: a raised platform with steps, the three blocks, a curved backdrop with bands of colour."""
    white = mat("podium", (0.95, 0.95, 0.97), 0.4, coat=0.3)
    gold = mat("podium_gold", (1.0, 0.8, 0.3), 0.3, 1.0)
    silver = mat("podium_silver", (0.8, 0.82, 0.86), 0.3, 1.0)
    bronze = mat("podium_bronze", (0.8, 0.5, 0.3), 0.35, 1.0)
    carpet = mat("stage_carpet", (0.12, 0.2, 0.45), 0.9)
    parts = [box((1.4, 1.2, 1.2), (0, 0, 0.6), white), box((1.4, 1.2, 0.85), (-1.45, 0, 0.425), white),
             box((1.4, 1.2, 0.55), (1.45, 0, 0.275), white)]
    for x, z, m in ((0, 1.2, gold), (-1.45, 0.85, silver), (1.45, 0.55, bronze)):
        parts.append(box((1.3, 0.04, 0.3), (x, -0.61, z - 0.3), m, bevel=0.01))
        parts.append(box((1.36, 1.16, 0.03), (x, 0, z + 0.005), m, bevel=0.005))  # a metal cap on each block
    k = Kit()
    # numbers on the fronts: 1 = one bar, 2 = two, 3 = three (plain bars, readable from afar)
    for x, n, z in ((0, 1, 0.6), (-1.45, 2, 0.42), (1.45, 3, 0.26)):
        for i in range(n):
            k.box(BLUE, (x + (i - (n - 1) / 2) * 0.16, -0.605, z), (0.07, 0.02, 0.34))
    # the stage under the podium: carpeted top, white skirt, two steps at the front
    k.box(carpet, (0, 0.6, -0.02), (7.0, 4.6, 0.04))
    k.box(WHITE, (0, 0.6, -0.25), (7.1, 4.7, 0.42))
    for i in range(2):
        k.box(WHITE, (0, -1.85 - i * 0.35, -0.3 - i * 0.14), (3.0, 0.35, 0.3))
    # the backdrop: a curve of panels in the games' colours, a white band with a blue stripe on top
    for i in range(11):
        a = math.radians(-50 + i * 10)
        r = 6.0
        x, y = math.sin(a) * r, 2.9 - math.cos(a) * r + r - 3.0
        cm = (BLUE, WHITE, RED)[i % 3] if i not in (4, 5, 6) else BLUE
        k.box(cm, (x, y + 3.0, 1.9), (1.05, 0.12, 3.8), rz=a)
        k.box(WHITE, (x, y + 3.0, 3.95), (1.05, 0.16, 0.3), rz=a)
        k.box(DARK_STEEL, (x, y + 3.15, 1.9), (0.08, 0.08, 3.9), rz=a)
    # the games' emblem on the backdrop: a white peak with a snow-cap on the blue centre panels
    em = k
    em.rings(WHITE, [[(-1.2, 2.84, 1.9), (1.2, 2.84, 1.9), (0.0, 2.84, 3.4)], [(-1.2, 2.8, 1.9), (1.2, 2.8, 1.9), (0.0, 2.8, 3.4)]], smooth=False)
    em.rings(BLUE, [[(-0.55, 2.78, 2.35), (0.55, 2.78, 2.35), (0.0, 2.78, 2.95)], [(-0.55, 2.76, 2.35), (0.55, 2.76, 2.35), (0.0, 2.76, 2.95)]], smooth=False)
    parts += k.obj()
    export(parts, "podium")


def flagpole():
    k = Kit()
    k.tube(STEEL, (0, 0, 0), (0, 0, 8.0), 0.06, 0.04, 12)
    k.tube(DARK_STEEL, (0, 0, 0), (0, 0, 0.5), 0.12, 0.1, 12)
    k.ball(mat("pole_ball", (1.0, 0.8, 0.3), 0.3, 1.0), (0, 0, 8.06), 0.09)
    k.tube(mat("halyard", (0.9, 0.9, 0.9), 0.8), (0.07, 0, 0.9), (0.07, 0, 7.95), 0.008, segs=4)
    export(k.obj(), "flagpole")


def _person(k, coat, face, dark, hat, scarf, boots, pose):
    """One spectator in a padded coat, trousers, boots, a scarf and a bobble hat. pose: "cheer" (arms up), "clap"
    (hands together in front), "flag" (one arm up holding a small flag on a stick)."""
    for s in (-1, 1):  # legs and boots
        k.tube(dark, (0.1 * s, 0, 0.1), (0.1 * s, 0, 0.8), 0.075, 0.085, 8)
        k.ball(boots, (0.1 * s, -0.04, 0.07), 0.08, (0.9, 1.4, 0.7), 8, 5)
    # the coat: a padded loft from hip to shoulder, a little wider at the chest
    rings = []
    for z, rx, ry in ((0.72, 0.19, 0.14), (0.82, 0.21, 0.15), (1.0, 0.22, 0.16), (1.18, 0.23, 0.16), (1.32, 0.21, 0.14), (1.4, 0.12, 0.09)):
        rings.append([(rx * math.cos(2 * math.pi * i / 10), ry * math.sin(2 * math.pi * i / 10), z) for i in range(10)])
    k.rings(coat, rings)
    k.box(dark, (0, -0.155, 1.05), (0.025, 0.02, 0.6))  # the zip
    # scarf round the neck, one end hanging down the front
    k.tube(scarf, (0, 0, 1.36), (0, 0, 1.46), 0.1, 0.085, 10)
    k.box(scarf, (0.07, -0.13, 1.2), (0.09, 0.03, 0.3), rx=-0.15)
    k.ball(face, (0, -0.01, 1.56), 0.115, (0.9, 0.95, 1.05), 12, 8)
    k.ball(face, (0, -0.12, 1.55), 0.022, (0.9, 1, 1), 6, 4)  # nose
    # hat with a folded brim and a bobble
    k.tube(hat, (0, 0.005, 1.58), (0, 0.005, 1.7), 0.118, 0.1, 12)
    k.tube(scarf, (0, 0.005, 1.58), (0, 0.005, 1.63), 0.122, 0.122, 12)
    k.ball(scarf, (0, 0.01, 1.76), 0.055, (1, 1, 1), 8, 5)
    glove = dark
    for s in (-1, 1):
        sh = Vector((0.23 * s, 0, 1.32))
        if pose == "cheer" or (pose == "flag" and s > 0):
            el = sh + Vector((0.12 * s, -0.02, 0.26))
            hd = el + Vector((0.02 * s, -0.03, 0.28))
        elif pose == "clap":
            el = sh + Vector((0.04 * s, -0.2, -0.2))
            hd = Vector((0.03 * s, -0.36, 1.2))
        else:
            el = sh + Vector((0.06 * s, 0.02, -0.28))
            hd = el + Vector((0.0, -0.08, -0.26))
        k.tube(coat, sh, el, 0.07, 0.065, 8)
        k.tube(coat, el, hd, 0.062, 0.055, 8)
        k.ball(glove, hd, 0.05, (1, 1, 1), 8, 5)
        if pose == "flag" and s > 0:
            k.tube(DARK_STEEL, hd - Vector((0, 0, 0.1)), hd + Vector((0, 0, 0.55)), 0.01, segs=4)
            k.box(hat, hd + Vector((-0.2, 0, 0.42)), (0.4, 0.01, 0.26))


def spectator():
    """Three spectator poses; the game tints the coat (instance colour), hat and scarf (instance custom) per person."""
    coat = mat("coat", (1, 1, 1), 0.85)
    face = mat("face", (0.92, 0.72, 0.58), 0.6)
    dark = mat("trousers", (0.13, 0.13, 0.17), 0.85)
    hat = mat("hat", (1, 1, 1), 0.9)
    scarf = mat("scarf", (1, 1, 1), 0.9)
    boots = mat("spectator_boots", (0.2, 0.14, 0.1), 0.7)
    for name, pose in (("spectator", "cheer"), ("spectator_clap", "clap"), ("spectator_flag", "flag")):
        k = Kit()
        _person(k, coat, face, dark, hat, scarf, boots, pose)
        export(k.obj(), name)


def _tree(k, needles, trunk, height, tiers, spread, rng, slender=1.0):
    """A conifer of drooping tiers: each tier a jagged skirt of branch tips (flat on top, where the snow lies, and
    steep at the tips), smaller towards the top, with a crooked leader."""
    k.tube(trunk, (0, 0, 0), (0, 0, height * 0.35), 0.1 * spread, 0.07 * spread, 7)
    for t in range(tiers):
        f = t / (tiers - 1)
        z = height * (0.18 + 0.74 * f)
        r = spread * (1.0 - 0.82 * f) * (1.0 + rng.uniform(-0.08, 0.08))
        h = height * 0.22 * (1.0 - 0.4 * f)
        n = 14
        ring_top, ring_mid, ring_tip, ring_under = [], [], [], []
        rot = rng.uniform(0, 6.28)
        for i in range(n):
            a = rot + 2 * math.pi * i / n
            tip = 1.0 if i % 2 == 0 else 0.72
            tip *= 1.0 + rng.uniform(-0.12, 0.12)
            ca, sa = math.cos(a) * slender, math.sin(a) * slender
            ring_top.append((ca * r * 0.12, sa * r * 0.12, z + h))
            ring_mid.append((ca * r * 0.62 * tip, sa * r * 0.62 * tip, z + h * 0.42 + rng.uniform(-0.05, 0.05)))
            ring_tip.append((ca * r * tip, sa * r * tip, z - h * 0.08 * tip))
            ring_under.append((ca * r * 0.35, sa * r * 0.35, z + h * 0.05))
        k.rings(needles, [ring_under, ring_tip, ring_mid, ring_top], smooth=True)
    k.tube(needles, (0, 0, height * 0.9), (rng.uniform(-0.05, 0.05), 0, height * 1.02), 0.08 * spread, 0.0, 6)


def trees():
    """Two conifers: a broad pine and a tall, slender spruce. Snow on the branches comes from the game's shader
    (white where a surface faces up), so the same model sits in any light."""
    needles = mat("pine_needles", (0.1, 0.26, 0.16), 0.85)
    trunk = mat("bark", (0.3, 0.2, 0.14), 0.9)
    rng = random.Random(7)
    k = Kit()
    _tree(k, needles, trunk, 5.2, 7, 1.7, rng)
    export(k.obj(), "snowy_pine")
    k = Kit()
    _tree(k, needles, trunk, 7.0, 10, 1.15, rng, 1.0)
    export(k.obj(), "snowy_spruce")


def cauldron():
    """The torch cauldron on a flared column with a ring of stone steps; the flame is emissive tongues."""
    bronze = mat("cauldron", (0.75, 0.5, 0.25), 0.35, 1.0)
    flame = mat("flame", (1.0, 0.55, 0.15), 0.5, emit=8.0)
    core = mat("flame_core", (1.0, 0.85, 0.5), 0.5, emit=12.0)
    stone = mat("plinth", (0.8, 0.8, 0.82), 0.7)
    k = Kit()
    for i in range(3):
        k.tube(stone, (0, 0, i * 0.2), (0, 0, i * 0.2 + 0.2), 2.2 - i * 0.5, segs=32, smooth=False)
    k.tube(STEEL, (0, 0, 0.6), (0, 0, 2.3), 0.28, 0.2, 16)
    for i in range(6):  # a flared tripod-like cradle
        a = i * math.pi / 3
        k.tube(bronze, (0.3 * math.cos(a), 0.3 * math.sin(a), 1.6), (0.85 * math.cos(a), 0.85 * math.sin(a), 2.9), 0.05, segs=6)
    bowl = []
    for z, r in ((2.35, 0.25), (2.5, 0.65), (2.75, 0.95), (3.05, 1.08), (3.12, 1.1), (3.1, 0.98), (2.95, 0.9)):
        bowl.append([(r * math.cos(2 * math.pi * i / 28), r * math.sin(2 * math.pi * i / 28), z) for i in range(28)])
    k.rings(bronze, bowl)
    k.tube(mat("cauldron_rim", (1.0, 0.8, 0.35), 0.25, 1.0), (0, 0, 3.08), (0, 0, 3.16), 1.12, segs=28)
    for i in range(7):
        a = i * 2 * math.pi / 7
        k.tube(flame, (0.4 * math.cos(a), 0.4 * math.sin(a), 3.0), (0.3 * math.cos(a + 0.3), 0.3 * math.sin(a + 0.3), 4.6 - (i % 3) * 0.35), 0.32, 0.01, 8)
    for i in range(3):
        a = i * 2 * math.pi / 3
        k.tube(core, (0.15 * math.cos(a), 0.15 * math.sin(a), 3.0), (0.05 * math.cos(a), 0.05 * math.sin(a), 4.0), 0.25, 0.01, 8)
    export(k.obj(), "cauldron")


def floodlight():
    """A lattice mast with a service ladder, a head frame of twelve lamps in hoods, and a small platform."""
    hood = mat("lamp_hood", (0.2, 0.21, 0.24), 0.4, 0.8)
    k = Kit()
    h = 18.0
    for s in ((-1, -1), (1, -1), (1, 1), (-1, 1)):  # the tapering lattice
        k.tube(STEEL, (0.6 * s[0], 0.6 * s[1], 0), (0.3 * s[0], 0.3 * s[1], h), 0.05, segs=6)
    for i in range(12):
        z0, z1 = i * h / 12, (i + 1) * h / 12
        w0, w1 = 0.6 - 0.3 * z0 / h, 0.6 - 0.3 * z1 / h
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            k.tube(STEEL, (w0 * a[0], w0 * a[1], z0), (w1 * b[0], w1 * b[1], z1), 0.025, segs=4)
            k.tube(STEEL, (w1 * a[0], w1 * a[1], z1), (w1 * b[0], w1 * b[1], z1), 0.025, segs=4)
    k.box(DARK_STEEL, (0, 0.2, h - 0.2), (2.4, 1.6, 0.1))  # platform
    for x in (-1.2, 1.2):
        k.bar(DARK_STEEL, (x, -0.6, h - 0.2), (x, -0.6, h + 0.8), 0.05)
    k.bar(DARK_STEEL, (-1.2, 1.0, h + 0.8), (1.2, 1.0, h + 0.8), 0.05)
    # the head frame, tilted down towards the venue (+Y in Blender is the back, lamps face -Y)
    tilt = 0.35
    k.box(DARK_STEEL, (0, 0.3, h + 1.8), (3.6, 0.15, 2.6), rx=tilt)
    for i in range(4):
        for j in range(3):
            c = Vector((-1.25 + i * 0.83, 0.0, h + 0.95 + j * 0.85))
            c.y = 0.3 - (c.z - h - 1.8) * math.sin(tilt) - 0.25
            k.box(hood, c, (0.7, 0.35, 0.7), rx=tilt)
            k.box(LAMP, c + Vector((0, -0.19, 0)), (0.58, 0.04, 0.58), rx=tilt)
    export(k.obj(), "floodlight")


def finish_arch():
    """An inflated finish arch: one tube bent over the course, its cloth bulging between welded seams, a white span,
    straps to weights at its feet, and a clock hung on top."""
    red = mat("arch_red", (0.85, 0.1, 0.12), 0.5); white = mat("arch_white", (1, 1, 1), 0.5)
    strap = mat("rubber", (0.05, 0.05, 0.055), 0.8)
    k = Kit()
    path = [((-5.5, 0.0), (0, 1))]                    # (x, z), direction; a step every 9 cm
    def add(x, z, dx, dz):
        path.append(((x, z), (dx, dz)))
    for i in range(1, 46):
        add(-5.5, i * 0.09, 0, 1)
    for i in range(1, 15):
        t = i / 14 * math.pi / 2
        add(-4.25 - 1.25 * math.cos(t), 4.05 + 1.25 * math.sin(t), math.sin(t), math.cos(t))
    for i in range(1, 48):
        add(-4.25 + 8.5 * i / 94, 5.3, 1, 0)
    full = path + [((-x, z), (dx, -dz)) for (x, z), (dx, dz) in reversed(path[:-1])]
    rows, along = [], 0.0
    for i, ((x, z), (dx, dz)) in enumerate(full):
        if i:
            along += math.hypot(x - full[i - 1][0][0], z - full[i - 1][0][1])
        t = (along % 0.86) / 0.86
        r = 0.4 + 0.055 * abs(math.sin(math.pi * t)) ** 0.45      # tight at the seams, full between them
        ring = []
        for q in range(20):
            c, s_ = math.cos(q * math.pi / 10), math.sin(q * math.pi / 10)
            pucker = 1 - 0.02 * (1 - abs(math.sin(math.pi * t))) * (q % 2)
            ring.append((x - dz * c * r * pucker, s_ * r * pucker, z + dx * c * r * pucker))
        rows.append(ring)
    lo = next(i for i, ((x, z), _) in enumerate(full) if x > -3.4); hi = len(full) - lo
    k.rings(red, rows[:lo + 1]); k.rings(white, rows[lo:hi]); k.rings(red, rows[hi - 1:])
    for sx in (-1, 1):
        k.box(DARK_STEEL, (sx * 5.5, 0, 0.05), (1.15, 1.15, 0.1))
        for sy in (-1, 1):
            k.box(strap, (sx * 5.5, sy * 0.68, 0.14), (0.8, 0.26, 0.24))       # sandbags on its base
            for h in (1.2, 2.9):
                k.box(strap, (sx * 5.5, sy * 0.43, h), (0.09, 0.05, 0.3))
    k.box(DARK_STEEL, (0, 0, 6.3), (2.6, 0.36, 0.94))
    face = mat("bob_carbon", (0.05, 0.05, 0.06), 0.35, coat=0.6)
    led = mat("clock_face", (1.0, 0.45, 0.08), 0.3, emit=2.0)
    seg = {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd"}
    at = {"a": (0, 0.24, 1), "g": (0, 0, 1), "d": (0, -0.24, 1), "b": (0.13, 0.12, 0), "c": (0.13, -0.12, 0), "f": (-0.13, 0.12, 0), "e": (-0.13, -0.12, 0)}
    for sy in (-1, 1):
        k.box(face, (0, sy * 0.185, 6.3), (2.4, 0.02, 0.76))
        for i, ch in enumerate("24:31"):
            x = (i - 2) * 0.44
            if ch == ":":
                for dz in (-0.11, 0.11):
                    k.box(led, (0, sy * 0.198, 6.3 + dz), (0.06, 0.01, 0.06))
                continue
            for q in seg[ch]:
                dx, dz, flat = at[q]
                k.box(led, ((x + dx) * -sy, sy * 0.198, 6.3 + dz), (0.2, 0.01, 0.045) if flat else (0.045, 0.01, 0.19))
    for x in (-0.9, 0.9):
        k.box(DARK_STEEL, (x, 0, 5.78), (0.08, 0.3, 0.14))
    export(k.obj(), "finish_arch")


def start_gate():
    """The bar the jumpers sit on: a padded beam across the track, held by an arm at each side, with the start
    lights on a post and the stand they step across from."""
    grey, dark = STEEL, mat("dark_steel", (0.25, 0.27, 0.3), 0.5, 0.7)
    pad = mat("gate_bar", (0.75, 0.75, 0.77), 0.6)
    blue = mat("gate_blue", (0.1, 0.3, 0.8), 0.4)
    k = Kit()
    k.tube(grey, (-1.65, 0.05, 0.5), (1.65, 0.05, 0.5), 0.045, 0.045, 14)       # the beam
    for x in (-0.95, 0.0, 0.95):                                                # its pads
        k.tube(pad, (x - 0.43, 0.05, 0.52), (x + 0.43, 0.05, 0.52), 0.085, 0.085, 16)
        k.box(dark, (x - 0.46, 0.05, 0.5), (0.03, 0.15, 0.15)); k.box(dark, (x + 0.46, 0.05, 0.5), (0.03, 0.15, 0.15))
    for s_ in (-1, 1):
        k.box(grey, (s_ * 1.68, 0.25, 0.36), (0.09, 0.62, 0.12))                # the arms, their feet and bolts
        k.box(grey, (s_ * 1.68, 0.5, 0.2), (0.12, 0.12, 0.42))
        k.box(dark, (s_ * 1.68, 0.5, 0.0), (0.26, 0.3, 0.03))
        for dx, dy in ((-0.09, -0.1), (0.09, -0.1), (-0.09, 0.1), (0.09, 0.1)):
            k.tube(dark, (s_ * 1.68 + dx, 0.5 + dy, 0.01), (s_ * 1.68 + dx, 0.5 + dy, 0.045), 0.016, 0.016, 6)
    k.box(blue, (-1.95, 0.45, 1.05), (0.07, 0.07, 2.1))                         # the lights
    k.box(dark, (-1.95, 0.36, 1.85), (0.2, 0.12, 0.56))
    for i, m in enumerate((mat("lamp_red", (0.5, 0.05, 0.04), 0.3), mat("lamp_amber", (0.5, 0.3, 0.04), 0.3), mat("lamp_green", (0.1, 1.0, 0.3), 0.3, emit=3.0))):
        k.tube(m, (-1.95, 0.3, 2.03 - i * 0.18), (-1.95, 0.27, 2.03 - i * 0.18), 0.065, 0.06, 18)
    export(k.obj(), "start_gate")


# --------------------------------------------------------------------------- the grandstand
# One 24 m section; the game lines several up. Tiers rise to the back (+Y); the front wall stands at y = 0.
SEC = 24.0
ROWS = 12
Y0, TREAD, Z0, RISE = 0.6, 0.85, 1.0, 0.42  # row i: tread from Y0 + i * TREAD, top at Z0 + i * RISE


def grandstand():
    seat_a = mat("seat_blue", (0.1, 0.3, 0.75), 0.45, coat=0.4)
    seat_b = mat("seat_white", (0.92, 0.93, 0.95), 0.45, coat=0.4)
    roof = mat("roof", (0.9, 0.91, 0.93), 0.4, 0.6)
    fascia = mat("fascia", (0.1, 0.22, 0.55), 0.5)
    clad = mat("cladding", (0.32, 0.38, 0.48), 0.6, 0.3)
    k = Kit()
    half = SEC / 2
    # the front wall with a glass balustrade on steel posts
    k.box(CONCRETE, (0, 0.15, 0.6), (SEC, 0.3, 1.2))
    k.box(GLASS, (0, 0.3, 1.55), (SEC, 0.03, 0.7))
    k.box(STEEL, (0, 0.3, 1.92), (SEC, 0.08, 0.06))
    for i in range(13):
        k.box(STEEL, (-half + i * 2.0, 0.3, 1.55), (0.06, 0.06, 0.75))
    # the tiers, with seats in two colours making a chevron pattern, and half an aisle at each end
    for r in range(ROWS):
        y = Y0 + r * TREAD
        z = Z0 + r * RISE
        k.box(CONCRETE, (0, y + TREAD / 2, z / 2), (SEC, TREAD, z))
        k.box(CONCRETE, (0, y + 0.02, z + 0.005), (SEC, 0.04, 0.01))
        n = 40
        for s in range(n):
            x = -half + 1.2 + (s + 0.5) * (SEC - 2.4) / n
            m = seat_b if (abs(((s + r) % 10) - 5) == 0 or (s - r) % 20 == 0) else seat_a
            k.box(m, (x, y + 0.36, z + 0.4), (0.46, 0.4, 0.06))
            k.box(m, (x, y + 0.6, z + 0.66), (0.46, 0.05, 0.46), rx=-0.12)
            k.box(DARK_STEEL, (x, y + 0.38, z + 0.2), (0.06, 0.3, 0.4))
        for side in (-1, 1):  # aisle steps: two per tier
            for st in range(2):
                k.box(CONCRETE, (side * (half - 0.35), y + st * TREAD / 2 + TREAD / 4, (z - RISE / 2 + st * RISE / 2) / 2 + 0.1),
                      (0.7, TREAD / 2, z - RISE / 2 + st * RISE / 2 + 0.2))
            k.box(STEEL, (side * (half - 0.72), y + 0.4, z + 0.95), (0.05, 0.05, 1.0))
    top_y = Y0 + ROWS * TREAD
    top_z = Z0 + (ROWS - 1) * RISE
    for side in (-1, 1):  # the aisle handrails
        k.bar(STEEL, (side * (half - 0.72), Y0 + 0.4, Z0 + 1.45), (side * (half - 0.72), top_y - 0.45, top_z + 1.45), 0.05)
    # the back wall and the concourse behind, clad in ribbed panels up to the roof
    k.box(CONCRETE, (0, top_y + 0.25, (top_z + 1.4) / 2), (SEC, 0.5, top_z + 1.4))
    k.box(clad, (0, top_y + 0.6, 9.9), (SEC, 0.2, 5.8))
    for i in range(24):
        k.box(clad, (-half + 0.5 + i, top_y + 0.72, 9.9), (0.12, 0.08, 5.8))
    k.box(CONCRETE, (0, top_y + 0.6, (top_z + 1.4) / 2 - 0.3), (SEC, 0.3, top_z + 0.8))
    for i in range(7):  # pilasters on the outside
        k.box(CONCRETE, (-half + 2 + i * 3.333, top_y + 0.85, 3.5), (0.5, 0.4, 7.0))
    k.box(LAMP, (0, top_y + 0.05, top_z + 1.2), (SEC, 0.05, 0.08))  # the concourse light strip
    # the roof: steel columns at the back, cantilevered trusses, a ribbed sheet on top, a fascia at the front
    back, front = top_y + 0.9, -2.0
    for x in (-half / 2, half / 2):
        k.box(DARK_STEEL, (x, back, 6.4), (0.5, 0.5, 12.8))
        tb, tf = Vector((x, back, 13.0)), Vector((x, front, 12.25))
        bb, bf = Vector((x, back, 9.8)), Vector((x, front, 11.7))
        k.bar(DARK_STEEL, tb, tf, 0.3)
        k.bar(DARK_STEEL, bb, bf, 0.25)
        n = 7
        for i in range(n + 1):
            f0, f1 = i / n, min(1.0, (i + 0.5) / n)
            top0, bot0 = tb.lerp(tf, f0), bb.lerp(bf, f0)
            k.bar(DARK_STEEL, top0, bot0, 0.12)
            if i < n:
                k.bar(DARK_STEEL, bot0, tb.lerp(tf, (i + 1) / n), 0.1)
    slope = math.atan2(13.0 - 12.25, back - front)
    mid = Vector((0, (back + front) / 2, (13.0 + 12.25) / 2 + 0.25))
    length = math.hypot(back - front, 13.0 - 12.25) + 0.6
    k.box(roof, mid, (SEC, length, 0.14), rx=slope)
    for i in range(int(SEC / 0.8)):  # standing seams on the roof sheet
        k.box(roof, (-half + 0.4 + i * 0.8, mid.y, mid.z + 0.1), (0.06, length, 0.08), rx=slope)
    for x in (-half, 0.0, half):  # purlins under the sheet
        pass
    for j in range(6):
        f = j / 5
        p = Vector((0, back, 13.1)).lerp(Vector((0, front, 12.35)), f)
        k.box(DARK_STEEL, (0, p.y, p.z), (SEC, 0.14, 0.2))
    k.box(fascia, (0, front - 0.3, 12.0), (SEC, 0.25, 1.3))
    k.box(WHITE, (0, front - 0.44, 12.62), (SEC, 0.04, 0.1))
    k.box(WHITE, (0, front - 0.44, 11.38), (SEC, 0.04, 0.1))
    for i in range(8):  # lamps under the roof edge, lighting the stand
        k.box(LAMP, (-half + 1.5 + i * 3.0, front + 0.6, 11.55), (1.2, 0.3, 0.06))
    export(k.obj(), "grandstand")


def grandstand_end():
    """The side wall that closes a row of sections: stepped along the tiers, rising to the roof."""
    k = Kit()
    for r in range(ROWS):
        y = Y0 + r * TREAD
        z = Z0 + r * RISE
        k.box(CONCRETE, (0, y + TREAD / 2, (z + 1.1) / 2), (0.4, TREAD, z + 1.1))
    k.box(CONCRETE, (0, 0.15, 0.95), (0.4, 0.3, 1.9))
    top_y = Y0 + ROWS * TREAD
    k.box(mat("cladding", (0.32, 0.38, 0.48), 0.6, 0.3), (0, top_y + 0.4, 6.8), (0.4, 1.2, 13.6))
    k.box(STEEL, (0, Y0 + 0.3, Z0 + 1.2), (0.45, 0.06, 0.06))
    export(k.obj(), "grandstand_end")


def scoreboard():
    """A big screen on two legs: a dark frame, a black face (the game writes on it), a coloured crown."""
    k = Kit()
    for x in (-3.2, 3.2):
        k.box(DARK_STEEL, (x, 0.3, 3.0), (0.5, 0.5, 6.0))
    k.box(DARK_STEEL, (0, 0.3, 8.6), (9.4, 0.9, 5.4))
    k.box(mat("screen", (0.02, 0.03, 0.05), 0.2, coat=1.0), (0, -0.16, 8.5), (8.8, 0.04, 4.6))
    k.box(BLUE, (0, 0.3, 11.6), (9.6, 1.0, 0.7))
    k.box(WHITE, (0, -0.21, 11.6), (9.6, 0.02, 0.12))
    k.box(DARK_STEEL, (0, 0.3, 0.2), (7.4, 1.2, 0.4))
    export(k.obj(), "scoreboard")


def tv_tower():
    """A scaffold TV tower: a platform on a braced frame with a ladder, a camera on a tripod, the operator under
    a little canopy."""
    k = Kit()
    h = 5.0
    tube = mat("scaffold", (0.72, 0.74, 0.78), 0.35, 0.9)
    for x in (-1.0, 1.0):
        for y in (-1.0, 1.0):
            k.tube(tube, (x, y, 0), (x, y, h + 1.1), 0.04, segs=6)
    for z in (0.1, 1.7, 3.3, h):
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            k.tube(tube, (a[0], a[1], z), (b[0], b[1], z), 0.035, segs=6)
    for (a, b) in (((-1, -1), (1, -1)), ((1, 1), (-1, 1)), ((1, -1), (1, 1)), ((-1, 1), (-1, -1))):
        k.tube(tube, (a[0], a[1], 0.1), (b[0], b[1], 3.3), 0.03, segs=6)
    for z in (h + 0.5, h + 1.05):  # railings
        for a, b in (((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            k.tube(tube, (a[0], a[1], z), (b[0], b[1], z), 0.03, segs=6)
    k.box(WOOD, (0, 0, h + 0.05), (2.2, 2.2, 0.1))
    k.box(mat("tower_skirt", (0.1, 0.25, 0.62), 0.6), (0, -1.03, h - 0.3), (2.1, 0.03, 0.6))
    for i in range(10):  # the ladder at the back
        k.box(tube, (0, 1.05, 0.4 + i * 0.5), (0.5, 0.04, 0.04))
    for x in (-0.25, 0.25):
        k.tube(tube, (x, 1.05, 0), (x, 1.05, h), 0.025, segs=4)
    # the camera: tripod, a long body with a lens hood, a viewfinder
    cam_body = mat("tv_camera", (0.12, 0.12, 0.14), 0.4, 0.3)
    for a in range(3):
        ang = a * 2 * math.pi / 3
        k.tube(DARK_STEEL, (0, -0.3, h + 1.2), (0.45 * math.cos(ang), -0.3 + 0.45 * math.sin(ang), h + 0.1), 0.02, segs=4)
    k.box(cam_body, (0, -0.35, h + 1.35), (0.3, 0.7, 0.35))
    k.tube(cam_body, (0, -0.7, h + 1.35), (0, -1.05, h + 1.35), 0.12, 0.15, 12)
    k.tube(mat("lens", (0.3, 0.4, 0.6), 0.05, 0.5), (0, -1.05, h + 1.35), (0, -1.07, h + 1.35), 0.13, segs=12)
    k.box(cam_body, (0.2, -0.2, h + 1.55), (0.12, 0.18, 0.12))
    # the operator, in a padded jacket and a beanie
    jacket = mat("crew_jacket", (0.9, 0.45, 0.1), 0.8)
    k.tube(mat("trousers", (0.13, 0.13, 0.17), 0.85), (0.1, 0.35, h + 0.1), (0.1, 0.3, h + 0.9), 0.14, 0.16, 8)
    k.tube(jacket, (0.1, 0.25, h + 0.9), (0.1, 0.1, h + 1.55), 0.22, 0.17, 10)
    k.ball(mat("face", (0.92, 0.72, 0.58), 0.6), (0.1, 0.05, h + 1.72), 0.11)
    k.ball(mat("beanie", (0.1, 0.1, 0.12), 0.9), (0.1, 0.07, h + 1.78), 0.115, (1, 1, 0.8))
    k.tube(jacket, (0.3, 0.1, h + 1.45), (0.2, -0.2, h + 1.4), 0.06, segs=6)
    # the canopy on a pole
    k.tube(tube, (0.9, 0.9, h), (0.9, 0.9, h + 2.6), 0.03, segs=6)
    k.tube(mat("canopy", (0.95, 0.95, 0.97), 0.6), (0.9, 0.9, h + 2.3), (0.9, 0.9, h + 2.75), 1.4, 0.05, 12, smooth=False)
    export(k.obj(), "tv_tower")


def judges_tower():
    """The judges' tower: a concrete shaft with stepped, glazed boxes facing the hill (-Y), a flat roof with
    antennae, an outside stair."""
    k = Kit()
    k.box(CONCRETE, (0, 0.5, 6.0), (4.2, 4.2, 12.0))
    for i in range(3):  # three judges' floors stepping forward as they go up
        z = 8.0 + i * 2.6
        y = -1.0 - i * 0.4
        k.box(WHITE, (0, y, z), (5.6, 4.0, 2.5))
        k.box(WINDOW, (0, y - 2.01, z + 0.15), (5.3, 0.04, 1.6))
        for x in (-1.8, -0.6, 0.6, 1.8):
            k.box(WHITE, (x, y - 2.03, z + 0.15), (0.08, 0.04, 1.6))
        k.box(RED, (0, y - 2.05, z - 1.05), (5.6, 0.06, 0.25))
    k.box(DARK_STEEL, (0, -1.2, 15.2), (6.2, 5.0, 0.3))
    for x in (-1.5, 1.8):
        k.tube(STEEL, (x, 0.5, 15.3), (x, 0.5, 17.8), 0.04, segs=6)
    # the stair up the side
    for i in range(24):
        k.box(DARK_STEEL, (2.6, 1.8 - (i % 12) * 0.3, 0.3 + i * 0.5), (1.0, 0.3, 0.06))
    for i in range(2):
        k.box(DARK_STEEL, (2.6, -2.0 + i * 4.2, 6.0), (1.0, 0.3, 0.06))
    k.bar(STEEL, (3.1, 1.8, 1.0), (3.1, -1.8, 6.5), 0.05)
    k.bar(STEEL, (3.1, 1.8, 7.0), (3.1, -1.8, 12.5), 0.05)
    k.box(BLUE, (0, 2.62, 6.0), (4.2, 0.04, 1.2))
    export(k.obj(), "judges_tower")


def start_house():
    """The start house at the top of the in-run: a timber-clad cabin with a pitched, snowy roof, a glazed front
    looking down the track, a balcony and the coaches' platform."""
    timber = mat("timber", (0.45, 0.28, 0.16), 0.8)
    k = Kit()
    k.box(timber, (0, 0, 2.2), (6.0, 6.0, 4.4))
    for i in range(10):  # cladding boards
        k.box(timber, (-3.02, -2.7 + i * 0.6, 2.2), (0.05, 0.12, 4.4))
        k.box(timber, (3.02, -2.7 + i * 0.6, 2.2), (0.05, 0.12, 4.4))
    k.box(WINDOW, (0, -3.02, 2.6), (4.6, 0.05, 1.8))
    for x in (-1.5, 0.0, 1.5):
        k.box(WHITE, (x, -3.05, 2.6), (0.1, 0.05, 1.9))
    k.box(WINDOW, (3.03, 0, 2.6), (0.05, 3.0, 1.4))
    k.box(WINDOW, (-3.03, 0, 2.6), (0.05, 3.0, 1.4))
    # the pitched roof, with snow on it
    for s in (-1, 1):
        k.box(RED, (s * 1.7, 0, 5.15), (3.8, 7.0, 0.2), ry=s * 0.45)
        k.box(SNOW, (s * 1.66, 0, 5.3), (3.6, 6.8, 0.14), ry=s * 0.45)
    for y in (-3.0, 2.9):  # the gables
        k.rings(timber, [[(-3.0, y, 4.4), (3.0, y, 4.4), (0.0, y, 5.85)], [(-3.0, y + 0.1, 4.4), (3.0, y + 0.1, 4.4), (0.0, y + 0.1, 5.85)]], smooth=False)
    # the balcony
    k.box(DARK_STEEL, (0, -3.8, 1.2), (6.0, 1.6, 0.12))
    for x in range(7):
        k.box(STEEL, (-3.0 + x, -4.55, 1.7), (0.05, 0.05, 1.0))
    k.box(STEEL, (0, -4.55, 2.2), (6.0, 0.06, 0.06))
    k.box(BLUE, (0, -4.57, 1.6), (6.0, 0.04, 0.6))
    k.tube(STEEL, (2.7, 2.7, 5.0), (2.7, 2.7, 8.5), 0.04, segs=6)
    export(k.obj(), "start_house")


def boulder():
    """A weathered block, broken along flat faces, snow lying thick on top of it."""
    rock = mat("rock_grey", (0.36, 0.36, 0.38), 0.9)
    from mathutils import noise
    rng = random.Random(3)
    cuts = [(Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, 0.7))).normalized(), rng.uniform(0.62, 0.95)) for _ in range(17)]
    objs = []
    for snow in (False, True):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=5 if not snow else 4, radius=1.3)
        for v in bm.verts:
            p = v.co.copy()
            for n, d in cuts:
                over = p.dot(n) - d
                if over > 0:
                    p -= n * over
            p += p.normalized() * (0.07 * noise.fractal(p * 2.3, 1.0, 2.0, 5) + 0.03 * abs(noise.noise(p * 5.0)))
            v.co = Vector((p.x * 1.35, p.y, p.z * 0.85 + 0.45))
        bm.normal_update()
        if snow:
            up = {v: v.normal.z + 0.25 * noise.noise(v.co * 2.0) for v in bm.verts}
            for v in bm.verts:
                v.co.z += 0.16 * max(0.0, min(1.0, (up[v] - 0.45) * 2.5)) - 0.05
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if up[v] < 0.4], context="VERTS")
        me = bpy.data.meshes.new("rock")
        bm.to_mesh(me)
        bm.free()
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        me.materials.append(SNOW if snow else rock)
        o = bpy.data.objects.new("rock", me)
        bpy.context.scene.collection.objects.link(o)
        if not snow:
            md = o.modifiers.new("d", "DECIMATE")
            md.ratio = 0.15
            bpy.context.view_layer.objects.active = o
            bpy.ops.object.modifier_apply(modifier="d")
        objs.append(o)
    export(objs, "boulder")


def bobsled():
    """The four-man bob, 3.8 m: a fibreglass cowling (a closed nose over the pilot's legs, an open tub behind for
    the crew), four steel runners on their mounts, the folding push handles at the sides, the push bar and the
    brake at the tail, rubber bumpers and the start number. The cowling is "suit" and its stripes "suit_accent",
    so the game paints the sled in the crew's colours. Origin on the ice under the sled's middle, nose to -Y."""
    shell = mat("suit", (0.8, 0.12, 0.12), 0.25, coat=1.0)
    stripe = mat("suit_accent", (0.1, 0.2, 0.6), 0.25, coat=1.0)
    white = mat("bob_white", (0.95, 0.95, 0.96), 0.3, coat=0.8)
    carbon = mat("bob_carbon", (0.05, 0.05, 0.06), 0.35, coat=0.6)
    runner = mat("runner", (0.85, 0.87, 0.9), 0.12, 1.0)
    rubber = mat("bumper", (0.04, 0.04, 0.04), 0.8)
    k = Kit()

    def fair(rows, per=5):
        """More sections between the given ones, on a smooth curve."""
        out = []
        for i in range(len(rows) - 1):
            p = [rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]]
            for j in range(per):
                t = j / per
                out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(*p)))
        return out + [rows[-1]]

    def sell(w, top, bot, n=3.2, cnt=40, x0=0.0):
        """A closed superellipse section: half-width w, from bot to top."""
        zc = (top + bot) * 0.5
        h = (top - bot) * 0.5
        out = []
        for i in range(cnt):
            a = 2 * math.pi * i / cnt
            c, sn = math.cos(a), math.sin(a)
            out.append((x0 + w * math.copysign(abs(c) ** (2 / n), c), 0.0, zc + h * math.copysign(abs(sn) ** (2 / n), sn)))
        return out

    # the nose: from the rounded tip back to the bulkhead in front of the pilot
    nose = []
    for y, w, top, bot in fair([(-1.985, 0.02, 0.27, 0.23), (-1.97, 0.075, 0.325, 0.19), (-1.92, 0.15, 0.385, 0.155), (-1.82, 0.22, 0.45, 0.135), (-1.66, 0.28, 0.515, 0.12),
                                (-1.45, 0.32, 0.57, 0.12), (-1.2, 0.34, 0.615, 0.12), (-1.02, 0.345, 0.66, 0.12), (-0.93, 0.345, 0.685, 0.12)]):
        nose.append([(x, y, z) for x, _, z in sell(w, top, bot)])
    k.rings(shell, nose)
    # the tub: a thick U, open on top, its rim dipping towards the tail

    def ush(w, rim, bot, n=4.0, cnt=23, th=0.025):
        outer = []
        inner = []
        for i in range(cnt):
            a = math.pi + math.pi * i / (cnt - 1)
            c, sn = math.cos(a), math.sin(a)
            ex = math.copysign(abs(c) ** (2 / n), c)
            ez = abs(sn) ** (2 / n)
            outer.append((w * ex, rim - (rim - bot) * ez))
            inner.append(((w - th) * ex, rim - (rim - bot - th) * ez))
        return outer + list(reversed(inner))
    tub = []
    for y, w, rim in fair([(-0.95, 0.345, 0.64), (-0.6, 0.345, 0.57), (0.0, 0.34, 0.5), (0.8, 0.335, 0.46), (1.5, 0.315, 0.44),
                      (1.8, 0.27, 0.43), (1.9, 0.22, 0.42)]):
        tub.append([(x, y, z) for x, z in ush(w, rim, 0.12)])
    k.rings(shell, tub, smooth=True)
    # the cockpit's coaming: a dark rim round the opening; the stripes along the sides; the bulkhead's top
    for sgn in (-1, 1):
        rim = fair([(-0.94, 0.333, 0.65), (-0.6, 0.333, 0.575), (0.0, 0.328, 0.505), (0.8, 0.323, 0.465), (1.5, 0.303, 0.445), (1.8, 0.258, 0.435), (1.89, 0.21, 0.425)], 3)
        k.rings(carbon, [[(sgn * x + 0.021 * math.cos(q * 0.6283), y, z + 0.021 * math.sin(q * 0.6283)) for q in range(10)] for y, x, z in rim])
        # a splitter along the foot of the cowling, a row of screws, the vent beside the pilot
        k.bar(carbon, (sgn * 0.33, -1.55, 0.135), (sgn * 0.335, 1.6, 0.135), 0.03, 0.022)
        for i in range(13):
            k.ball(DARK_STEEL, (sgn * 0.3455, -0.88 + i * 0.19, 0.2), 0.0075, (0.5, 1, 1))
        for i in range(3):
            k.box(carbon, (sgn * 0.342, -1.1 + i * 0.05, 0.42), (0.012, 0.022, 0.09))
    # the coaming's front edge and a low clear screen
    arc = [math.pi * i / 16 for i in range(17)]
    k.rings(carbon, [[((0.333 + 0.02 * math.cos(q * 0.6283)) * math.cos(a), -0.945 + 0.02 * math.sin(q * 0.6283), 0.64 + (0.05 + 0.02 * math.cos(q * 0.6283)) * math.sin(a)) for q in range(10)] for a in arc])
    # the runners: steel blades on mounts, their fronts curled up
    for sgn in (-1, 1):
        for y0, y1 in ((-1.45, -0.55), (0.55, 1.55)):
            k.box(runner, (sgn * 0.33, (y0 + y1) * 0.5, 0.035), (0.018, y1 - y0, 0.05))
            for q in range(5):     # the front rolls up in a curve
                t0, t1 = q * 0.26, (q + 1) * 0.26
                k.bar(runner, (sgn * 0.33, y0 - 0.12 * math.sin(t0), 0.035 + 0.12 * (1 - math.cos(t0))), (sgn * 0.33, y0 - 0.12 * math.sin(t1), 0.035 + 0.12 * (1 - math.cos(t1))), 0.018, 0.05)
            k.box(carbon, (sgn * 0.33, (y0 + y1) * 0.5, 0.09), (0.05, (y1 - y0) * 0.7, 0.06))
            for y in (y0 + 0.15, y1 - 0.15):
                k.box(DARK_STEEL, (sgn * 0.3, y, 0.11), (0.08, 0.08, 0.05))
        # the housings the push handles slide out of (the handles are a model of their own, "bob_handle")
        for y in (-0.6, 0.6):
            k.box(DARK_STEEL, (sgn * 0.335, y, 0.46 if y < 0 else 0.42), (0.03, 0.09, 0.07))
        # the rear push bar's posts
        k.tube(DARK_STEEL, (sgn * 0.18, 1.86, 0.3), (sgn * 0.22, 2.02, 0.47), 0.02, segs=8)
    k.tube(DARK_STEEL, (-0.26, 2.02, 0.47), (0.26, 2.02, 0.47), 0.02, segs=8)
    k.tube(rubber, (-0.2, 2.02, 0.47), (0.2, 2.02, 0.47), 0.026, segs=8)
    k.box(DARK_STEEL, (0, 1.75, 0.1), (0.14, 0.22, 0.1))                      # the brake's housing (the lever is "bob_brake")
    k.ball(rubber, (0, -1.97, 0.26), 0.07, (1.4, 0.6, 0.9))                   # the bumpers
    k.box(rubber, (0, 1.93, 0.2), (0.4, 0.06, 0.12))
    export(k.obj(), "bobsled")


def bob_handle():
    """A push handle that slides out of the bob's side: a steel bar out from the housing, a grip along the sled
    (pointing back) with a rubber sleeve. Origin at the housing, the bar out along +X (the game mirrors it for the
    other side and slides it in after the push)."""
    rubber = mat("bumper", (0.04, 0.04, 0.04), 0.8)
    k = Kit()
    k.tube(STEEL, (0.0, 0.0, 0.0), (0.3, 0.0, 0.0), 0.016, segs=10)
    k.tube(STEEL, (0.3, 0.02, 0.0), (0.3, -0.06, 0.0), 0.018, segs=10)
    k.tube(rubber, (0.3, 0.0, 0.0), (0.3, 0.2, 0.0), 0.024, segs=10)
    k.ball(STEEL, (0.3, 0.21, 0.0), 0.026)
    export(k.obj(), "bob_handle")


def bob_brake():
    """The brake lever at the tail: a bar up from its pivot with a T grip; the brakeman pulls it back past the
    finish. Pivot at the origin, the lever up +Z, leaning forward (-Y) at rest."""
    rubber = mat("bumper", (0.04, 0.04, 0.04), 0.8)
    k = Kit()
    k.bar(DARK_STEEL, (0, 0, 0), (0, -0.1, 0.38), 0.03)
    k.tube(rubber, (-0.09, -0.1, 0.38), (0.09, -0.1, 0.38), 0.022, segs=10)
    k.box(STEEL, (0, 0.02, -0.06), (0.05, 0.08, 0.1))       # the claw's arm
    export(k.obj(), "bob_brake")


if __name__ == "__main__":  # frostpeak_valley.py imports the helpers above
    reset()
    only = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []
    if only:
        for name in only:
            globals()[name]()
        sys.exit(0)
    podium()
    flagpole()
    spectator()
    trees()
    cauldron()
    floodlight()
    finish_arch()
    start_gate()
    grandstand()
    grandstand_end()
    scoreboard()
    tv_tower()
    judges_tower()
    start_house()
    boulder()
    bobsled()
    bob_handle()
    bob_brake()
