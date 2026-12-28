"""Frostpeak's crowd: twelve people in winter clothes over real bodies (mh_body.py, MakeHuman, CC0), in four poses.
Two things come out:
  fan_<n>.glb                one person at a few thousand triangles, for those near the camera
  tmp/fans_col, fans_nrm     everyone photographed from 8 sides in each pose (32 columns, 12 rows)
In the second picture red and green are the surface's direction and blue says what the game may dye: 1 the coat, 0.5 the hat.
Usage: MH_SRC=... blender -b --factory-startup -P frostpeak_crowd.py -- <out> <skins folder>"""
import bpy, bmesh, math, os, random, sys, glob
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Matrix, Vector, noise
from humanoid import *
import humanoid, mh_body
import frostpeak_dress as D

OUT, SKINS = sys.argv[sys.argv.index("--") + 1:][:2]
os.makedirs(OUT + "/tmp", exist_ok=True)
CELL, WIDE, TALL, RISE = (96, 176), 1.2, 2.2, 10.0
M, F = "caucasian-male-young", "caucasian-female-young"
PEOPLE = [  # targets, height, skin, coat (hem, quilting, puff), what they wear, trousers
    ({M: 1}, 1.80, "young_caucasian_male", (0.80, 1, 0.034), "beanie scarf", (0.05, 0.055, 0.08)),
    ({F: 1}, 1.67, "young_caucasian_female", (0.74, 1, 0.030), "pompom hair", (0.03, 0.03, 0.035)),
    ({M: 1, "universal-male-young-averagemuscle-maxweight": 0.7}, 1.76, "middleage_caucasian_male", (0.78, 0, 0.026), "beanie", (0.10, 0.09, 0.08)),
    ({F: 1, "universal-female-young-averagemuscle-maxweight": 0.35}, 1.64, "middleage_caucasian_female", (0.72, 1, 0.034), "beanie scarf hair", (0.06, 0.07, 0.11)),
    ({"african-male-young": 1}, 1.84, "young_african_male", (0.82, 0, 0.026), "pompom scarf", (0.12, 0.11, 0.10)),
    ({"asian-female-young": 1}, 1.62, "young_asian_female", (0.76, 1, 0.030), "pompom scarf hair", (0.05, 0.05, 0.06)),
    ({M: 1, "universal-male-young-averagemuscle-maxweight": 0.35}, 1.78, "young_caucasian_male2", (0.80, 1, 0.036), "hood shades", (0.03, 0.03, 0.035)),
    ({F: 1}, 1.70, "young_caucasian_female2", (0.80, 0, 0.022), "band hair shades", (0.55, 0.55, 0.57)),
    ({M: 1}, 1.36, "young_caucasian_male", (0.80, 1, 0.036), "pompom scarf", (0.08, 0.12, 0.25)),
    ({F: 1}, 1.30, "young_caucasian_female", (0.78, 1, 0.036), "pompom hair", (0.35, 0.08, 0.18)),
    ({M: 1}, 1.74, "young_asian_male", (0.80, 1, 0.030), "beanie shades", (0.06, 0.06, 0.07)),
    ({M: 1}, 1.82, "middleage_caucasian_male", (0.76, 0, 0.024), "hood scarf", (0.07, 0.08, 0.06))]
STAND = {"ik_foot.L": (0.12, 0.0, 0.09, 0, 8), "ik_foot.R": (-0.12, 0.0, 0.09, 0, 8), "ikw.L": 1.0, "ikw.R": 1.0}
POSES = [
    {"arm.L": (16, 44, 4), "forearm.L": (78, 0, 0), "arm.R": (20, 38, 4), "forearm.R": (62, 0, 0), "head": (4, 6, 0)},      # hands in front
    {"arm.L": (44, 18, 10), "forearm.L": (72, 0, 0), "arm.R": (44, 18, 10), "forearm.R": (72, 0, 0), "chest": (-3, 0, 0)},  # clapping, open
    {"arm.L": (46, 52, 0), "forearm.L": (76, 0, 0), "arm.R": (46, 52, 0), "forearm.R": (76, 0, 0), "chest": (-3, 0, 0)},    # and shut
    {"arm.L": (150, 0, 30), "forearm.L": (22, 0, 0), "arm.R": (156, 0, 26), "forearm.R": (18, 0, 0), "chest": (-6, 0, 0), "head": (-8, 0, 0)}]  # arms up


def wipe():
    """An empty scene; the frozen people stay."""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    humanoid.MATS.clear()


def emissive(name, col, dye, image=None):
    """Shows its colour with the shade of its folds, or its direction and what may be dyed (the pass value picks)."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    t = m.node_tree; t.nodes.clear(); L = t.links.new
    N = lambda k: t.nodes.new("ShaderNode" + k)
    geo = N("NewGeometry")
    if image:
        im = N("TexImage"); im.image = bpy.data.images.load(image, check_existing=True); c = im.outputs[0]
    else:
        rgb = N("RGB"); rgb.outputs[0].default_value = (*col, 1); c = rgb.outputs[0]
    ao = N("AmbientOcclusion"); ao.inputs["Distance"].default_value = 0.16; ao.samples = 8
    pw = N("Math"); pw.operation = "POWER"; L(ao.outputs["AO"], pw.inputs[0]); pw.inputs[1].default_value = 1.3
    mul = N("VectorMath"); mul.operation = "SCALE"; L(c, mul.inputs[0]); L(pw.outputs[0], mul.inputs["Scale"])
    vt = N("VectorTransform"); vt.vector_type = "NORMAL"; vt.convert_from = "WORLD"; vt.convert_to = "CAMERA"; L(geo.outputs["Normal"], vt.inputs["Vector"])
    en = N("VectorMath"); en.operation = "MULTIPLY_ADD"; L(vt.outputs[0], en.inputs[0]); en.inputs[1].default_value = (0.5, 0.5, 0); en.inputs[2].default_value = (0.5, 0.5, dye)
    g = N("Group"); g.node_tree = PASS
    mx = N("MixRGB"); L(g.outputs[0], mx.inputs[0]); L(mul.outputs[0], mx.inputs[1]); L(en.outputs[0], mx.inputs[2])
    e = N("Emission"); L(mx.outputs[0], e.inputs[0]); o = N("OutputMaterial"); L(e.outputs[0], o.inputs[0])
    m.diffuse_color = (*col, 1)
    return m


def person(i):
    targets, height, skin_name, (hem, quilt, puff), wear, trousers = PEOPLE[i]
    wipe()
    sk = Skeleton(proportions())
    b = mh_body.Body(sk, targets, curl=(35, 45, 30))
    V, bone = b.v, b.bone()
    f = D.folds(sk)
    rng = random.Random(i)
    mk = lambda n, c: mat(n, c, 0.8)
    coat, trou, hat, skin = mk("coat", (0.8, 0.8, 0.8)), mk("trousers", trousers), mk("hat", (0.8, 0.8, 0.8)), mk("skin", (0.8, 0.6, 0.5))
    glove, boot, sole, lace = mk("gloves", (0.04, 0.04, 0.05)), mk("boots", [(0.05, 0.045, 0.04), (0.22, 0.13, 0.07), (0.12, 0.12, 0.13)][i % 3]), mk("sole", (0.03, 0.03, 0.03)), mk("laces", (0.3, 0.28, 0.25))
    hairc = mk("hair", [(0.05, 0.03, 0.02), (0.22, 0.12, 0.05), (0.42, 0.28, 0.13)][i % 3] if "asian" not in skin_name else (0.02, 0.016, 0.014))
    seed = Vector((i * 7.1, 3.0, 1.0))
    head = bone == "head"; hand = np.isin(bone, ["hand.L", "hand.R"]); foot = np.isin(bone, ["foot.L", "foot.R", "toe.L", "toe.R"])
    legs = np.isin(bone, ["thigh.L", "thigh.R", "shin.L", "shin.R", "hips"]) & (V[:, 2] < hem + 0.12)
    t = b.mesh("trousers", legs, trou)
    D._soften(t, 3)
    D._swell(t, lambda p: (0.017 if p.z < hem - 0.05 else 0.004) + 0.012 * noise.noise(Vector((p.x * 9, p.y * 9, p.z * 20)) + seed) * f(p) + 0.006 * noise.noise(p * 12 + seed))
    D._cut(t, lambda p: p.z - 0.105)
    # the coat: down or cloth, quilted across, drawn in at the waist and cuffs
    c = b.mesh("coat", ~head & ~foot & (V[:, 2] > hem - 0.06) & (~hand | (V[:, 2] > 0.86)), coat)
    D._soften(c, 8, lambda p: p.z < 1.46)
    def swell(p, arm):
        k = (puff * 1.25 + 0.012) * (0.8 if arm else 1.0) * (0.5 if p.z > 1.45 else 1.0)
        if not arm:
            k += 0.034 * smoothstep(hem + 0.3, hem, p.z)
        if quilt:
            k += 0.013 * (abs(math.sin(p.z * math.pi / (0.075 if not arm else 0.06))) ** 0.6 - 0.6)
        k += 0.022 * noise.noise(Vector((p.x * 7, p.y * 7, p.z * 15)) + seed) * (0.35 + f(p))
        return k
    # sleeves and skirt are cut while they still hang apart, then the coat is filled out
    of_arm = D.on_arm(c)
    from mathutils.kdtree import KDTree
    kd = KDTree(len(of_arm))
    for q, v in enumerate(c.data.vertices):
        kd.insert(v.co, q)
    kd.balance()
    arm_at = lambda p: of_arm[kd.find(p)[1]]
    D._cut(c, lambda p: min(p.z - (0.9 if arm_at(p) else hem), 1.535 + p.y * 0.5 - p.z))
    D._swell(c, lambda p: swell(p, arm_at(p)))
    dark = mk("seam", (0.05, 0.05, 0.055))
    D._hem(c, 0.007, dark, "~body", lambda p: p.z < hem + 0.045)
    D._hem(c, 0.010, coat, "~body", lambda p: p.z > 1.4)
    for X, sg in (("L", 1), ("R", -1)):
        D._hem(c, 0.007, dark, "~arm." + X, lambda p: p.x * sg > 0.1 and 0.86 < p.z < 1.0)
    ys = [(z, min((v.co.y for v in c.data.vertices if abs(v.co.x) < 0.03 and abs(v.co.z - z) < 0.025), default=-0.12)) for z in np.arange(hem + 0.02, 1.5, 0.05)]
    tube([(0, y - 0.002, z, 0.0045) for z, y in ys], "~body", dark, 6, 0.03)
    g = b.mesh("gloves", hand | (np.isin(bone, ["forearm.L", "forearm.R"]) & (V[:, 2] < 0.95)), glove)
    D._swell(g, lambda p: 0.009)
    b.mesh("skin", head | (np.isin(bone, ["neck"]) & (V[:, 2] > 1.47)), skin)
    b.mesh("eyes", np.ones(len(V), bool), mk("eye", (0.7, 0.7, 0.7)), groups=("helper-l-eye", "helper-r-eye"))
    D.boots(b, sk, "biathlete", boot, sole, lace)
    body_i = np.array(sorted({k for gr, q, _ in b.faces if gr == "body" for k in q}))
    hv = V[body_i][head[body_i]]; lo, hi = hv.min(0), hv.max(0)
    ez = V[[k for gr, q, _ in b.faces if gr == "helper-l-eye" for k in q]][:, 2].mean(); ey = V[[k for gr, q, _ in b.faces if gr == "helper-l-eye" for k in q]][:, 1].mean()
    cy = (lo[1] + hi[1]) / 2 + 0.006; hw, hd = (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2
    if "hair" in wear:    # long hair out from under the hat, over the collar
        D._shell((0, cy + 0.016, ez - 0.03), (hw + 0.010, hd + 0.006, 0.17), hairc, lambda d: min(0.2 - d.z, d.y * 0.9 + 0.12 + 0.25 * max(d.z, 0), 0.9 - abs(d.z + 0.1)), thick=0.012)
    else:
        D._shell((0, cy + 0.004, ez), (hw * 0.94, hd + 0.003, hi[2] - ez + 0.004), hairc, lambda d: d.z + 0.55 * smoothstep(-0.1, 0.5, d.y) - 0.22, thick=0.004)
    if "beanie" in wear or "pompom" in wear:
        D._shell((0, cy, ez + 0.012), (hw + 0.013, hd + 0.022, hi[2] - ez + 0.036), hat, lambda d: d.z - (0.16 - 0.3 * smoothstep(-0.2, 0.8, d.y)), thick=0.01, sq=2.15)
        a = [(math.cos(q) * (hw + 0.014), cy + math.sin(q) * (hd + 0.021), ez + 0.034 - 0.038 * smoothstep(-0.2, 0.8, math.sin(q)), 0.012) for q in np.linspace(0, math.tau, 25)]
        tube(a, "head", hat, 8, 0.02, ell=(1.7, 0.7), lateral=(0, 0, 1))
        if "pompom" in wear:
            s = sphere(0.034, (0, cy, hi[2] + 0.065), "head", hat, (1, 1, 0.9), 16, 12)
    if "band" in wear:
        a = [(math.cos(q) * (hw + 0.008), cy + math.sin(q) * (hd + 0.012), ez + 0.05 - 0.05 * smoothstep(-0.2, 0.8, math.sin(q)), 0.02) for q in np.linspace(0, math.tau, 25)]
        tube(a, "head", hat, 8, 0.02, ell=(1.6, 0.35), lateral=(0, 0, 1))
        D._shell((0, cy + 0.004, ez), (hw + 0.002, hd + 0.006, hi[2] - ez + 0.008), hairc, lambda d: d.z - 0.3 + 0.8 * smoothstep(-0.1, 0.5, d.y), thick=0.006)
    if "hood" in wear:    # the coat's own hood, up
        D._shell((0, cy + 0.02, ez - 0.022), (hw + 0.03, hd + 0.03, hi[2] - ez + 0.055), coat, lambda d: max(d.y + 0.52, abs(math.atan2(d.x, -d.y)) - 0.86, abs(d.z + 0.05) - 0.72), thick=0.016)
    if "scarf" in wear:
        for k in range(2):
            a = [(math.cos(q) * (0.083 + 0.006 * k), 0.0 + math.sin(q) * (0.088 + 0.006 * k) - 0.008, 1.505 + 0.034 * k + 0.02 * math.sin(q) + 0.006 * math.sin(q * 3 + k), 0.021 + 0.003 * math.sin(q * 5 + k)) for q in np.linspace(0, math.tau, 25)]
            tube(a, "~body", hat, 8, 0.02, lateral=(0, 0, 1))
        tube([(0.05, -0.115, 1.5, 0.018), (0.06, -0.165, 1.42, 0.02), (0.065, -0.172, 1.3, 0.021), (0.06, -0.168, 1.18, 0.02)], "~body", hat, 8, 0.03, ell=(1.9, 0.5))
    if "shades" in wear:
        D._lens((0, ey + 0.062, 0), 0.074, 0.095, ez - 0.022, ez + 0.018, 74, mk("shades", (0.02, 0.02, 0.025)), 0.003, bulge=0.002)
    # the rig, posed and frozen
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.armature_add(enter_editmode=True, location=(0, 0, 0))
    arm = humanoid.active(); eb = arm.data.edit_bones; eb.remove(eb[0])
    for n, (h, tl, p, axis) in sk.bones.items():
        q = eb.new(n); q.head, q.tail = h, tl; q.align_roll((0, -1, 0) if axis == "fwd" else (0, 0, 1))
        if p:
            q.parent = eb[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    humanoid._bind(meshes, sk)
    for x in bpy.context.selected_objects:
        x.select_set(False)
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    mesh = humanoid.active()
    md = mesh.modifiers.new("rig", "ARMATURE"); md.object = arm
    for q in arm.pose.bones:
        q.rotation_mode = "QUATERNION"
    poser = Poser(arm, sk)
    K = height / 1.8
    out = []
    for p in POSES:
        vals = {}
        for k, x in dict(STAND, **p).items():
            for j, y in enumerate(x if isinstance(x, tuple) else (x,)):
                vals[(k, j)] = y
        basis = poser.pose(vals, type("A", (), {"hand_on": {}, "arm_pole": None})())
        for n in sk.order:
            arm.pose.bones[n].rotation_quaternion = basis[n].to_quaternion()
            arm.pose.bones[n].location = basis[n].translation if n == "root" else (0, 0, 0)
        bpy.context.view_layer.update()
        ev = mesh.evaluated_get(bpy.context.evaluated_depsgraph_get())
        me = bpy.data.meshes.new_from_object(ev); me.transform(Matrix.Scale(K, 4)); me.name = "P%d_%d" % (i, len(out)); me.use_fake_user = True
        out.append(me)
    # threads caught between a sleeve and the skirt, drawn out as the arm lifts: cut them
    rest = [v.co.copy() for v in mesh.data.vertices]
    if all(len(me.vertices) == len(rest) for me in out):
        bad = {f.index for me in out for f in me.polygons
               if any((me.vertices[p].co - me.vertices[q].co).length > 0.05 + 2.2 * (rest[p] - rest[q]).length for p, q in f.edge_keys)}
        for me in out:
            bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
            bmesh.ops.delete(bm, geom=[bm.faces[q] for q in bad], context="FACES")
            bm.to_mesh(me); bm.free()
        print("FAN threads", len(bad))
    return out


PASS = bpy.data.node_groups.new("pass", "ShaderNodeTree")
PASS.interface.new_socket("v", in_out="OUTPUT", socket_type="NodeSocketFloat")
_v = PASS.nodes.new("ShaderNodeValue"); _o = PASS.nodes.new("NodeGroupOutput"); PASS.links.new(_v.outputs[0], _o.inputs[0]); PASS.use_fake_user = True

clear()
NEAR_ONLY = "NEAR" in os.environ     # the models without the pictures
n = int(os.environ.get("FANS", len(PEOPLE)))
ALL = []
for i in range(n):
    ALL.append(person(i))
    print("FAN", i, len(ALL[-1][0].polygons))
wipe()
sc = bpy.context.scene
# the near models: fewer triangles, three poses shared out
for i, ms in enumerate(ALL):
    o = bpy.data.objects.new("fan_%d" % i, ms[[0, 2, 0, 3][i % 4]].copy()); sc.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    tri = sum(len(p.vertices) - 2 for p in o.data.polygons)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = 5200 / tri
    bpy.ops.object.modifier_apply(modifier="d")
    # how much sky each vertex sees, kept in the colour's alpha
    from mathutils.bvhtree import BVHTree
    o.data.calc_loop_triangles()
    tree = BVHTree.FromPolygons([v.co for v in o.data.vertices], [t.vertices for t in o.data.loop_triangles])
    rays = [Vector((math.cos(a * 2.4) * math.sqrt(1 - z * z), math.sin(a * 2.4) * math.sqrt(1 - z * z), z)) for a, z in ((q, 1 - (q + 0.5) / 14) for q in range(28))]
    shade = []
    for v in o.data.vertices:
        w = hit = 0.0
        for r in rays:
            k = v.normal.dot(r) + 0.15
            if k > 0:
                w += k
                hit += k if tree.ray_cast(v.co + v.normal * 0.006 + r * 0.004, r, 0.45)[0] else 0.0
        shade.append(1 - hit / max(w, 1e-4))
    ca = o.data.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i_, s_ in enumerate(shade):
        ca.data[i_].color = (1, 1, 1, s_)
    o.data.color_attributes.active_color = ca
    bpy.ops.export_scene.gltf(export_vertex_color="ACTIVE", export_all_vertex_colors=False, filepath="%s/fan_%d.glb" % (OUT, i), use_selection=True, export_format="GLB", export_yup=True)
    bpy.data.objects.remove(o)
if NEAR_ONLY:
    sys.exit()
# the pictures: everyone at once, a cell each, tilted towards a camera a little above them
for i, ms in enumerate(ALL):
    skin = glob.glob(os.path.join(SKINS, PEOPLE[i][2], "*.png"))[0]
    for me in ms:
        for s, m in enumerate(me.materials):
            k = m.name.split(".")[0]
            me.materials[s] = emissive(k, m.diffuse_color[:3] if not m.use_nodes else m.node_tree.nodes["Principled BSDF"].inputs[0].default_value[:3], {"coat": 1.0, "hat": 0.5}.get(k, 0.0), skin if k == "skin" else None)
    for p, me in enumerate(ms):
        for v in range(8):
            o = bpy.data.objects.new("c", me); sc.collection.objects.link(o)
            o.matrix_world = Matrix.Translation(((p * 8 + v + 0.5) * WIDE, 0, -(i + 1) * TALL + 0.06)) @ Matrix.Rotation(math.radians(RISE), 4, "X") @ Matrix.Rotation(-v * math.pi / 4, 4, "Z")
sc.render.engine = "CYCLES"; sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.render.film_transparent = True; sc.render.use_persistent_data = True
pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = "CUDA"; pr.get_devices()
for d in pr.devices:
    d.use = True
sc.cycles.device = "GPU"
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam")); sc.collection.objects.link(cam); sc.camera = cam
W, H = 32 * WIDE, n * TALL
cam.data.type = "ORTHO"; cam.data.ortho_scale = max(W, H); cam.location = (W / 2, -30, -H / 2); cam.rotation_euler = (math.pi / 2, 0, 0)
sc.render.resolution_x, sc.render.resolution_y = CELL[0] * 32, CELL[1] * n
sc.render.image_settings.file_format = "PNG"; sc.render.image_settings.color_mode = "RGBA"; sc.render.image_settings.color_depth = "16"
for k, vt, name in ((0, "Standard", "fans_col"), (1, "Raw", "fans_nrm")):
    _v.outputs[0].default_value = k
    sc.view_settings.view_transform = vt
    sc.render.filepath = "%s/tmp/%s.png" % (OUT, name)
    bpy.ops.render.render(write_still=True)
print("CROWD done")
