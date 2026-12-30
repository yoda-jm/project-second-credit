"""Slipfloe's otter and its crabs: bodies from slipfloe_bodies.py on our own skeletons, animated here.
  otter.glb   idle, walk, push, kick_wall, die, cheer (sitting up); its fur is grown in the game (shaders/fur.gdshader) from the vertex
              colours painted here, their alpha how long the hair is
  crab.glb    walk (sideways, towards +X), chew, stunned (on its back), hatch; pictures crab_col.jpg and crab_nrm.jpg
Feet at z = 0, facing -Y. Deterministic. Run:
ANIMALS_SRC=<folder> blender -b --factory-startup -P tools/blender/slipfloe_animals.py -- <models> <textures> <otter|crab|both>"""
import bpy, math, os, sys
from mathutils import Vector, Euler

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
out_dir, tex_dir, only = sys.argv[sys.argv.index("--") + 1:][:3]
argv, sys.argv = sys.argv, ["x", "--", out_dir, "none"]      # the helpers of Whisker Alley's animals, none of the animals
import whisker_animals as W
sys.argv = argv
import creature_kit as K
import slipfloe_bodies as B
from creature_kit import mat, sphere, tube, Rig, smooth01, ss, mix

S, C, TAU = math.sin, math.cos, 2 * math.pi
V = Vector
OTTER = {
    "root_len": 0.09, "cog": V((0, 0.43, 0.25)), "rump": V((0, 0.60, 0.215)), "mid": V((0, 0.28, 0.235)), "withers": V((0, 0.12, 0.275)),
    "skull": V((0, -0.03, 0.40)), "snout": V((0, -0.16, 0.405)), "jaw": V((0, -0.06, 0.375)), "chin": V((0, -0.14, 0.36)),
    "ear0": V((0.07, -0.02, 0.45)), "ear1": V((0.08, -0.02, 0.475)), "eye": V((0.0390, -0.1025, 0.4265)),
    "scap": V((0.055, 0.17, 0.27)), "shoulder": V((0.08, 0.14, 0.19)), "elbow": V((0.085, 0.205, 0.125)), "wrist": V((0.078, 0.18, 0.032)), "ftoe": V((0.078, 0.12, 0.008)),
    "hip": V((0.085, 0.50, 0.22)), "knee": V((0.10, 0.43, 0.135)), "hock": V((0.092, 0.575, 0.092)), "ankle": V((0.09, 0.56, 0.026)), "btoe": V((0.09, 0.485, 0.008)),
    "tail": [V((0, y, z)) for y, z in ((0.62, 0.205), (0.70, 0.172), (0.78, 0.168), (0.86, 0.182), (0.93, 0.202), (0.985, 0.222))],
}


def even(skin):
    """The sculptor's otter looks aside and leans: brings each slice back to the middle, then makes both sides alike."""
    import bmesh
    mids, step = {}, 0.02
    for v in skin.data.vertices:
        if v.co.z > 0.13:
            lo, hi = mids.get(round(v.co.y / step), (9, -9))
            mids[round(v.co.y / step)] = (min(lo, v.co.x), max(hi, v.co.x))

    def mid(y):
        s = w = 0.0
        for k, (lo, hi) in mids.items():
            g = math.exp(-((k * step - y) / 0.022) ** 2)
            s, w = s + g * (lo + hi) / 2, w + g
        return s / w
    for v in skin.data.vertices:
        v.co.x -= mid(v.co.y) * ss(v.co.z, 0.05, 0.16)
    bm = bmesh.new()
    bm.from_mesh(skin.data)
    bmesh.ops.symmetrize(bm, input=bm.verts[:] + bm.edges[:] + bm.faces[:], direction="-X", dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(skin.data)
    bm.free()


def build_otter():
    K.clear_scene()
    K.MATS.clear()
    skin = B.otter()
    P = OTTER
    even(skin)
    for v in skin.data.vertices:                               # a river otter's ears are small and lie low
        s = 1 if v.co.x > 0 else -1
        at = V((0.066 * s, -0.020, 0.452))
        w = ss(v.co.z, 0.462, 0.476) * ss(abs(v.co.x), 0.030, 0.044) * ss(v.co.y, -0.09, -0.06)
        if w:
            v.co = v.co.lerp(at + (v.co - at) * 0.30, w)
        c = v.co                                                # a broad flat head, a wide muzzle
        k = ss(-c.y, -0.02, 0.05) * ss(c.z, 0.33, 0.37)
        v.co = V((c.x * (1 + 0.10 * k + 0.16 * ss(-c.y, 0.10, 0.15) * k), c.y, c.z - k * (0.10 * max(c.z - 0.43, 0) + 0.55 * max(abs(c.x) - 0.030, 0) * ss(c.z, 0.425, 0.455))))
    for name, toe, y0, y1 in (("wrist", "ftoe", 0.09, 0.25), ("ankle", "btoe", 0.45, 0.60)):      # where its paws really are
        paw = [v.co for v in skin.data.vertices if v.co.z < 0.03 and v.co.x > 0 and y0 < v.co.y < y1]
        x, front = sum(c.x for c in paw) / len(paw), min(c.y for c in paw)
        print("PAW", name, "x %.3f front %.3f back %.3f" % (x, front, max(c.y for c in paw)))
        dy = front - 0.004 - P[toe].y
        P[name], P[toe] = V((x, P[name].y + dy, P[name].z)), V((x, P[toe].y + dy, P[toe].z))
        for joint, k in ((("elbow", 0.7), ("shoulder", 0.3)) if name == "wrist" else (("hock", 0.8), ("knee", 0.3))):
            P[joint] = V((mix((P[joint].x,), (x,), k)[0], P[joint].y + dy * k, P[joint].z))
    m = skin.modifiers.new("d", "DECIMATE")
    m.ratio = 0.5
    bpy.context.view_layer.objects.active = skin
    bpy.ops.object.modifier_apply(modifier="d")
    nose = min((v.co for v in skin.data.vertices), key=lambda c: c.y).copy()
    fur_m = K.vc_mat("otter_fur", 0.85)
    eye = P["eye"]

    def length(c, n):
        l = 0.75 + 0.25 * ss(c.y, 0.05, 0.3)
        l *= mix((1,), (0.30,), ss(-c.y, 0.02, 0.10))[0]       # the face
        l *= mix((1,), (0.35,), ss(-c.y, 0.115, 0.15))[0]
        l *= mix((1,), (0.45,), ss(c.z, 0.13, 0.08))[0]        # the legs
        l *= mix((1,), (0.15,), ss(c.z, 0.03, 0.015))[0]
        l *= mix((1,), (0.35,), ss(c.z, 0.445, 0.460) * ss(abs(c.x), 0.035, 0.05))[0]                 # its ears
        e = min((c - V((eye.x * s, eye.y, eye.z))).length for s in (-1, 1))
        return l * ss(e, 0.017, 0.030) * ss((c - nose - V((0, 0.012, 0))).length, 0.017, 0.028)

    def colour(c, n):
        back, belly, pale = (0.078, 0.052, 0.037), (0.19, 0.145, 0.112), (0.46, 0.39, 0.31)
        under = ss(-n.z, -0.1, 0.55) * ss(c.z, 0.05, 0.12)
        throat = ss(-c.y, -0.14, 0.02) * max(ss(0.405 - c.z + 0.35 * max(-c.y - 0.06, 0), 0.0, 0.045), ss(-n.z, 0.1, 0.6))
        o = mix(back, belly, min(1.0, under * 0.9))
        o = mix(o, pale, min(1.0, throat) * 0.85)
        o = mix(o, (0.050, 0.036, 0.029), ss(c.z, 0.08, 0.03) * 0.9)
        wet = 0.93 + 0.12 * S(c.y * 41 + c.x * 23) * S(c.z * 57 + c.x * 31)
        e = min((c - V((eye.x * s, eye.y, eye.z))).length for s in (-1, 1))
        o = mix((0.035, 0.022, 0.016), o, ss(e, 0.013, 0.022))
        return (*(a * wet for a in o), length(c, n))

    K.paint_vc(skin, colour, fur_m)
    W.leather(skin, lambda c: (c - nose - V((0, 0.012, 0))).length < 0.0185 and c.z > nose.z - 0.012, (0.045, 0.03, 0.028))
    parts, skin_m, whisk = [], K.vc_mat("skin", 0.35), mat("whisker", (0.85, 0.8, 0.7), 0.4)
    for s, side in ((1, "L"), (-1, "R")):
        look = (0.62 * s, -1, 0.18)
        c = V((eye.x * s, eye.y, eye.z))
        parts.append(W.eyeball(c, 0.0130, look, "eye_" + side, (0.055, 0.028, 0.012), 0.8, white=(0.05, 0.03, 0.02), iris_r=1.0))
        parts.append(W.closed_eye(c, 0.0121, look, (0.09, 0.055, 0.035)))
        for low, cov in ((False, 34), (True, 36)):
            parts.append(W.lid(c, 0.0136, look, "head", skin_m, cov, tilt=14 * s, lower=low, colour=(0.03, 0.02, 0.016), back=90))
        for row in range(4):                                   # thick whiskers
            for j in range(4):
                o, _ = K.surface(skin, (0.016 * s + 0.0035 * j * s, -1, 0.385 + 0.006 * row), (0, 1, 0))
                L = 0.075 - 0.008 * abs(j - 2)
                a = math.radians(-30 + 14 * row + 5 * j)
                d = V((s * C(a) * 0.9, -0.05 + 0.16 * j, S(a)))
                w = tube([o + V((0, 0.003, 0)), o + d * L * 0.5 + V((0, 0, -0.002)), o + d * L + V((0, 0.012, -0.018))], [0.00045, 0.00035, 0.0001], "whisker", res=2, bevel_res=0)
                w["bone"] = "head"
                w.data.materials.clear()
                w.data.materials.append(whisk)
                parts.append(w)
    toe_m = K.vc_mat("skin", 0.35)
    for s, side in ((1, "L"), (-1, "R")):                       # toes
        for toe, bone, r in ((P["ftoe"], "paw_f", 0.0062), (P["btoe"], "paw_b", 0.0072)):
            for k in range(5):
                a = (k - 2) * 0.42
                o = V((toe.x * s + 2.9 * r * S(a), toe.y + 0.014 - 2.6 * r * C(a), r * 0.75))
                q = sphere(r, o, bone + side, toe_m, (0.80, 1.7, 0.80), rot=(8, 0, math.degrees(a)))
                K.paint_vc(q, lambda c, n: (0.050, 0.034, 0.028, 0.0), toe_m)
                parts.append(q)
    rig = W.make_quad_rig("otter", P)
    ex = W.side_exclude(rig)
    for t in W.tail_names(P):
        ex[t] = lambda co: co.y < 0.58
    for b in ("head", "neck"):
        ex[b] = lambda co: co.y > 0.16
    ex["pelvis"] = lambda co: co.y < 0.3
    for b, was in list(ex.items()):                             # the belly goes with the back, not with the forelegs
        if b[:-1] in ("shoulder_f", "upper_f", "lower_f", "paw_f", "ik_f"):
            ex[b] = lambda co, was=was: was(co) or co.y > 0.235 or (abs(co.x) < 0.028 and co.z > 0.055) or (co.y > 0.20 and co.z > 0.11) or co.z > 0.27
        elif b[:-1] in ("upper_b", "lower_b", "foot_b"):
            ex[b] = lambda co, was=was: was(co) or (abs(co.x) < 0.03 and co.z > 0.08)
    K.skin(skin, rig, smooth_iter=12, exclude=ex)
    W.jaw_weights(skin, lambda c: ss(c.z, 0.382, 0.374) * ss(-c.y, 0.05, 0.10))
    otter_actions(rig, P)
    body = K.assemble("otter", skin, rig, parts)
    K.export("otter", rig, body, out_dir)


def otter_actions(rig, P):
    q = W.Quad(rig)
    tails = W.tail_names(P)

    def walk(t):                                               # a scamper: the back arches at every stride
        p = {"ik": 1.0}
        duty, stride = 0.56, 0.21
        for leg, ph, lift in (("bL", 0.0, 0.05), ("fL", 0.28, 0.055), ("bR", 0.5, 0.05), ("fR", 0.78, 0.055)):
            u = (t - ph) % 1.0
            if u < duty:
                s = u / duty
                fwd, up, pitch = -stride / 2 + stride * s, 0.0, 50 * smooth01((s - 0.7) / 0.3)
            else:
                s = (u - duty) / (1 - duty)
                fwd, up = stride / 2 - stride * smooth01(s), lift * S(math.pi * s) ** 1.2
                pitch = max(-14, 50 + 35 * S(math.pi * min(1, s * 1.6)) - 60 * smooth01(s * 1.2))
            q.plant(p, leg, fwd=fwd, up=up, pitch=pitch)
        p["@body"] = (0.008 * S(TAU * t), 0, 0.010 * C(TAU * 2 * t) - 0.008)
        p["body"] = (0, 4 * S(TAU * t), 5 * S(TAU * t + 0.6))
        p["pelvis"] = (0, 5 * S(TAU * t), 7 * S(TAU * t))
        p["spine1"] = (3 * C(TAU * 2 * t), 0, -6 * S(TAU * t + 0.25))
        p["spine2"] = (3 * C(TAU * 2 * t + 1), -4 * S(TAU * (t + 0.25)), -5 * S(TAU * t + 0.25))
        p["neck"] = (14 + 4 * C(TAU * 2 * t + 0.4), 0, 6 * S(TAU * t))
        p["head"] = (-14 - 3 * C(TAU * 2 * t + 0.4), 0, -5 * S(TAU * t))
        W.tail_pose(p, tails, t, sway=34, lift=6, curl=6, lag=0.13, wave_up=10)
        return p

    def idle(t):
        p = {"ik": 1.0}
        br = S(TAU * 2 * t)
        p["@body"] = (0, 0, 0.002 * br - 0.004)
        p["spine1"], p["spine2"] = (1.2 * br, 0, 0), (1.5 * br, 0, 0)
        look = S(TAU * t) * smooth01(abs(S(TAU * t)) * 1.5)
        p["neck"], p["head"] = (-2 * br, 0, 16 * look), (2 + 4 * S(TAU * 3 * t) * 0.4, 7 * S(TAU * t + 0.5), 14 * look)
        blink = max(math.exp(-((t - 0.6) * 55) ** 2), math.exp(-((t - 0.1) * 55) ** 2))
        for s in ("L", "R"):
            p["%eye_" + s] = (1, 1, 1 - 0.9 * blink)
        W.tail_pose(p, tails, t, sway=22, lift=2, curl=4, lag=0.1, wave_up=6)
        for leg in q.LEGS:
            q.plant(p, leg)
        return p

    def shove(k, lean=1.0):
        """k 0: all fours; 1: reared, both forepaws against what is ahead."""
        p = {"ik": 1.0}
        p["body"] = (-24 * k, 0, 0)
        p["@body"] = (0, -0.05 * k * lean, 0.03 * k)
        p["spine2"] = (-6 * k, 0, 0)
        p["neck"], p["head"] = (22 * k, 0, 0), (6 * k, 0, 0)
        for s in ("L", "R"):
            q.plant(p, "b" + s, pitch=18 * k)
            q.plant(p, "f" + s, fwd=(-0.16 - 0.04 * lean) * k, up=0.24 * k, pitch=-62 * k)
        W.tail_pose(p, tails, 0.2, sway=6, lift=14 * k, curl=0)
        return p

    def sit(t):                                                # up on its haunches, forepaws at its chest, looking round
        br = S(TAU * 3 * t)
        p = W.seat({}, P, -54, (0.50, 0.165))
        p["ik"] = {"fL": 0.0, "fR": 0.0}
        p["@body"] = tuple(V(p["@body"]) + V((0, 0, 0.004 * br)))
        p["spine1"], p["spine2"] = (10 + 1.0 * br, 0, 4 * S(TAU * t)), (10 + 1.5 * br, 0, 0)
        look = S(TAU * t)
        p["neck"], p["head"] = (20, 0, 14 * look), (22 + 5 * S(TAU * 2 * t), 9 * S(TAU * t + 0.7), 20 * look)
        for s, sx in (("L", 1), ("R", -1)):
            q.plant(p, "b" + s, fwd=-0.05, side=0.012 * sx)
            rub = S(TAU * 6 * t + (0 if s == "L" else math.pi)) * (0.5 + 0.5 * S(TAU * t - 1))
            p["shoulder_f" + s] = (4, 0, 0)
            p["upper_f" + s] = (34 + 5 * rub, 0, -8 * sx)
            p["lower_f" + s] = (-64 + 8 * rub, 0, 14 * sx)
            p["paw_f" + s] = (48, 0, 0)
        blink = max(math.exp(-((t - 0.35) * 60) ** 2), math.exp(-((t - 0.8) * 60) ** 2))
        for s in ("L", "R"):
            p["%eye_" + s] = (1, 1, 1 - 0.9 * blink)
        W.tail_pose(p, tails, t, sway=18, lift=70, curl=-5, lag=0.1)
        return p

    def die(t):                                                # over on its side, still
        k = smooth01(t * 1.6)
        p = {"ik": 1.0 - k}
        for leg in q.LEGS:
            q.plant(p, leg)
        p["body"] = (0, 84 * k, 0)
        p["@body"] = (0, 0, -0.14 * k + 0.10 * S(math.pi * min(1, t * 1.6)))
        p["neck"], p["head"] = (14 * k, 0, 0), (10 * k, 0, 0)
        for s in ("L", "R"):
            p["%eye_" + s] = (1, 1, 1 - 0.9 * k)
            p["upper_f" + s] = (14 * k, 0, 0)
            p["upper_b" + s] = (-10 * k, 0, 0)
        W.tail_pose(p, tails, 0, sway=14 * k, lift=0, curl=0)
        return p

    rig.cycle("walk", 12, walk)
    rig.cycle("idle", 90, idle, step=2)
    rig.cycle("push", 10, lambda t: shove(smooth01(min(t * 3.2, 1.0)) * (1 - smooth01((t - 0.55) / 0.45))), loop=False)
    rig.cycle("kick_wall", 16, lambda t: shove(smooth01(min(t * 4, 1.0)) * (1 - smooth01((t - 0.7) / 0.3)), 0.6 + 0.6 * abs(S(TAU * 1.5 * t))), loop=False)
    rig.cycle("die", 24, die, loop=False)
    rig.cycle("cheer", 120, sit, step=2)


def picture(o, sock):
    b = next(n for n in o.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")

    def up(s, d=0):
        for l in s.links:
            if l.from_node.type == "TEX_IMAGE":
                return l.from_node.image
            for i in l.from_node.inputs if d < 5 else []:
                r = up(i, d + 1)
                if r:
                    return r
    return up(b.inputs[sock])


def build_crab():
    import numpy as np
    K.clear_scene()
    K.MATS.clear()
    o, P = B.crab()
    for sock, name in (("Base Color", "crab_col"), ("Normal", "crab_nrm")):
        old = picture(o, sock)
        if old:
            im = bpy.data.images.new("copy", *old.size)
            im.colorspace_settings.name = old.colorspace_settings.name
            px = np.empty(len(old.pixels), np.float32)
            old.pixels.foreach_get(px)
            im.pixels.foreach_set(px)
            im.filepath_raw = os.path.join(tex_dir, name + ".jpg")
            im.file_format = "JPEG"
            im.save()
    o.data.materials.clear()
    o.data.materials.append(bpy.data.materials.new("crab_shell"))
    body = sum((l[0] for l in P["legs"]), V()) / 8
    bones = {"root": (V((0, 0, 0)), V((0, 0, 0.05)), None, {"nodeform"}), "body": (body, body + V((0, -0.1, 0)), "root")}
    for i, (h, k, f) in enumerate(P["legs"]):
        bones["thigh_%d" % i] = (h, k, "body")
        bones["shin_%d" % i] = (k, f, "thigh_%d" % i, {"connect"})
        bones["ik_%d" % i] = (f, f + V((0, 0, 0.05)), "root", {"nodeform"})
    for n in ("big", "small"):
        a, b = P["arm_" + n], P["claw_" + n]
        bones["arm_" + n] = (a, b, "body")
        bones["claw_" + n] = (b, b + (b - a).normalized() * 0.1, "arm_" + n, {"connect"})
    for n in "ab":
        bones["eye_" + n] = (*P["eye_" + n], "body")
    rig = Rig("crab", bones)
    for i in range(8):
        rig.ik("shin_%d" % i, "ik_%d" % i, 2)
    feet = [f for _, _, f in P["legs"]]

    def stand(p, t, stride=0.0, lift=0.0, speed=1):
        for i, f in enumerate(feet):
            ph = (0.5 if i % 2 else 0.0) + (0.25 if f.x > 0 else 0.0) + 0.06 * i
            u = (speed * t + ph) % 1.0
            if u < 0.6:
                x, z = stride * (0.5 - u / 0.6), 0.0
            else:
                s = (u - 0.6) / 0.4
                x, z = stride * (smooth01(s) - 0.5), lift * S(math.pi * s)
            p["@ik_%d" % i] = (x, 0.0, z)
        p["eye_a"], p["eye_b"] = (4 * S(TAU * t), 3 * S(TAU * t + 1), 0), (4 * S(TAU * t + 0.8), -3 * S(TAU * t), 0)
        return p

    def walk(t):
        p = stand({"ik": 1.0}, t, 0.17, 0.05)
        p["@body"] = (0, 0, 0.008 * C(TAU * 2 * t) - 0.005)
        p["body"] = (0, 3 * S(TAU * t), 2 * S(TAU * t))
        p["arm_big"] = (4 * S(TAU * t), 0, 3)
        return p

    def chew(t):                                               # hacking at the ice with the big claw
        p = stand({"ik": 1.0}, t, 0.0, 0.0)
        hit = max(0.0, S(TAU * 2 * t)) ** 2
        p["@body"] = (0, -0.02 * hit, 0.01)
        p["body"] = (-8 + 14 * hit, 0, 0)
        p["arm_big"] = (-26 + 40 * hit, 0, 8 * S(TAU * t))
        p["claw_big"] = (-14 + 26 * hit, 0, 0)
        p["arm_small"] = (12 * S(TAU * 4 * t), 0, 0)
        p["claw_small"] = (18 * S(TAU * 4 * t + 1), 0, 0)
        return p

    def stunned(t):                                            # on its back, legs paddling
        p = {"ik": 0.0, "body": (0, 172 + 5 * S(TAU * t), 6 * S(TAU * t)), "@body": (0, 0, -0.06)}
        for i, f in enumerate(feet):
            sx = 1 if f.x > 0 else -1
            j = S(TAU * (2 * t + i * 0.23)) * (0.4 + 0.6 * abs(S(TAU * t + i)))
            p["thigh_%d" % i] = (0, sx * (-16 + 12 * j), 6 * j)
            p["shin_%d" % i] = (0, sx * (26 + 14 * j), 0)
        p["arm_big"] = (10 * S(TAU * t), 0, 6)
        return p

    def hatch(t):
        k = smooth01(t)
        p = stand({"ik": 1.0}, t * 0.99, 0.05 * (1 - k), 0.05 * (1 - k), 3)
        p["%root"] = (0.25 + 0.75 * k,) * 3
        p["body"] = (0, 14 * S(TAU * 3 * t) * (1 - k), 0)
        return p

    rig.cycle("walk", 12, walk)
    rig.cycle("chew", 30, chew)
    rig.cycle("stunned", 40, stunned)
    rig.cycle("hatch", 24, hatch, loop=False)
    o["keep_uv"] = 1
    for n in list(rig.pb):
        if o.vertex_groups.get(n.name) is None:
            o.vertex_groups.new(name=n.name)
    body = K.assemble("crab", o, rig, [])
    K.export("crab", rig, body, out_dir)


if only in ("otter", "both"):
    build_otter()
if only in ("crab", "both"):
    build_crab()
