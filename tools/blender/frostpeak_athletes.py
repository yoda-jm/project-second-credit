"""Frostpeak Games athletes on the shared humanoid rig (smooth skin, IK feet): the speed skater (skin suit, hood,
glasses, clap skates), the ski jumper (suit, helmet, goggles, long skis on their own bones under the feet, so they
open into a V) and the biathlete (race suit and bib, a knitted hat, sports glasses, narrow skating skis; the rifle
and the poles are props of their own, "rifle" and "ski_pole", which the game puts in the hands or on the back) and the
bobsledder (a speed suit, a bob helmet with its visor, spiked sprint shoes; pushing, jumping in, seated in the sled).
The materials "suit" and "suit_accent" are recoloured per nation in the game. One glTF animation per action, 30 fps.
Deterministic; output CC BY-SA 4.0; provenance: this script.
Run: blender -b --factory-startup -P tools/blender/frostpeak_athletes.py -- godot/games/frostpeak/art/models [names]
(names: skater, jumper, biathlete, bobber, rifle, ski_pole; all when none are given)
About 1.8 m tall, facing -Y; the skater's blades and the skis stand on z = 0 in every animation.
"""
import bpy, math, os, sys
from mathutils import Vector

out_dir = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "."
os.makedirs(out_dir, exist_ok=True)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from humanoid import *
from humanoid import _interp, _tangents
from frostpeak_dress import dress, ski as ski_board

FPS = 30
SKATE_Z = 0.075   # the blade lifts the skater's boot off the ice
SKI_Z = 0.025     # the ski under the jumper's boot
H = (0, -0.012, 1.665)  # the head's centre


def P(base, **kw):
    d = dict(base)
    d.update(kw)
    return d


def grown(rings, k=1.035, zlo=-1.0, zhi=9.0):
    return [(z, rx * k + 0.002, ry * k + 0.002, cy) for z, rx, ry, cy, sq in rings if zlo <= z <= zhi]


def arc(center, rx, ry, z, a0, a1, n=9):
    """Points round the head at height z, for visors and bands."""
    cx, cy = center
    return [(cx + rx * math.cos(math.radians(a0 + (a1 - a0) * i / (n - 1))), cy + ry * math.sin(math.radians(a0 + (a1 - a0) * i / (n - 1))), z) for i in range(n)]


def stripe(path, s, off, r):
    """A stripe down the outside of a limb path [(x, y, z, radius)]."""
    return [(x + s * (rad + off), y, z, r) for x, y, z, rad in path]


def body(kind, sk):
    """The person and their clothes come from frostpeak_dress (a real body); here what they stand on."""
    _b, m = dress(kind, sk)
    trim = m["lace"]
    if kind == "skater":
        # clap skates: a long blade on a tube under each boot, the hinge under the toe (rigid on the foot)
        blade = mat("blade", (0.88, 0.9, 0.93), 0.1, 1.0)
        holder = mat("blade_holder", (0.2, 0.2, 0.22), 0.3, 0.6)
        for X in "LR":
            x = sk.head("foot." + X).x
            f = "foot." + X
            box((0.006, 0.46, 0.03), (x, -0.08, -SKATE_Z + 0.015), f, blade, bevel=0.002)
            sphere(0.015, (x, -0.31, -SKATE_Z + 0.022), f, blade, (0.35, 1.0, 1.0), 10, 8)
            tube([(x, -0.28, -SKATE_Z + 0.04, 0.011), (x, 0.13, -SKATE_Z + 0.04, 0.011)], f, holder, 8, 0.04)
            box((0.034, 0.05, 0.05), (x, -0.13, -0.012), f, holder, bevel=0.008)   # the clap hinge
            box((0.03, 0.04, 0.05), (x, 0.06, -0.012), f, holder, bevel=0.008)    # the heel post
    elif kind == "bobber":
        # the spiked sprint shoes: a spike plate under the ball of the foot
        spikes = mat("spikes", (0.7, 0.72, 0.75), 0.3, 0.9)
        for X in "LR":
            x = sk.head("foot." + X).x
            box((0.085, 0.13, 0.012), (x, -0.13, 0.004), "~foot." + X, spikes, bevel=0.003)
            for i in range(3):
                box((0.07, 0.012, 0.02), (x, -0.08 - i * 0.05, 0.034 + 0.004 * i), "~foot." + X, trim, bevel=0.003)
    elif kind == "biathlete":
        # narrow skating skis: a thin ski, its edge, a stripe, a gently turned-up tip, a small binding
        ski = mat("ski", (0.08, 0.1, 0.14), 0.25, coat=0.8)
        ski_edge = mat("ski_edge", (0.75, 0.77, 0.8), 0.3, 0.8)
        stripe_m = mat("ski_stripe", (0.95, 0.45, 0.08), 0.3, coat=0.8)
        binding = mat("binding", (0.2, 0.2, 0.22), 0.3, 0.6)
        for X in "LR":
            x = sk.head("foot." + X).x
            b = "ski." + X
            ski_board(x, b, 0.046, -0.88, 0.73, 0.017, (0.26, 0.75), ski, ski_edge, stripe_m)
            box((0.05, 0.16, 0.02), (x, -0.08, 0.006), b, binding, bevel=0.006)
    else:
        ski = mat("ski", (0.95, 0.78, 0.1), 0.25, coat=0.8)
        ski_edge = mat("ski_edge", (0.1, 0.1, 0.12), 0.3)
        stripe_m = mat("ski_stripe", (0.85, 0.12, 0.1), 0.3, coat=0.8)
        binding = mat("binding", (0.2, 0.2, 0.22), 0.3, 0.6)
        for X in "LR":
            x = sk.head("foot." + X).x
            b = "ski." + X
            ski_board(x, b, 0.112, -1.5, 0.66, 0.018, (0.36, 0.62), ski, ski_edge, stripe_m)
            box((0.07, 0.1, 0.02), (x, -0.15, 0.004), b, binding, bevel=0.005)    # toe piece
            box((0.075, 0.08, 0.012), (x, 0.13, 0.0), b, binding, bevel=0.004)   # heel plate


# ------------------------------------------------------------------ animation

def stand(z0, spread=0.11):
    return {"ik_foot.L": (spread, 0.0, 0.09 + z0, 0, 6), "ik_foot.R": (-spread, 0.0, 0.09 + z0, 0, 6), "ikw.L": 1.0, "ikw.R": 1.0}


def idle(z0):
    k = {}
    base = P(stand(z0), **{"arm.L": (4, 0, 8), "arm.R": (4, 0, 8), "forearm.L": (14, 0, 0), "forearm.R": (14, 0, 0),
                           "hand.L": (0, 0, -6), "hand.R": (0, 0, -6), "clavicle.L": (0, 0, -3), "clavicle.R": (0, 0, -3)})
    for i in range(0, 61, 5):
        t = i / 60.0
        br = math.sin(2 * math.pi * t * 2)          # two breaths
        w = math.sin(2 * math.pi * t)                # the weight drifts from foot to foot
        k[i + 1] = P(base, **{"root": (0.03 * w, 0, z0 - 0.012 - 0.006 * abs(w)), "hips": (0, 3 * w, -3 * w),
                              "spine": (1, -1 * w, 1.5 * w), "chest": (1.5 + 1.2 * br, -1 * w, 1.2 * w),
                              "clavicle.L": (0, 0, -3 + 1.5 * br), "clavicle.R": (0, 0, -3 + 1.5 * br),
                              "neck": (0, 4 * math.sin(2 * math.pi * (t - 0.2)), 0), "head": (-2, 6 * math.sin(2 * math.pi * (t - 0.25)), 0.5 * w)})
    return Anim(k, loop=True)


def wave(z0):
    k = {}
    base = P(stand(z0), **{"arm.L": (4, 0, 8), "forearm.L": (14, 0, 0), "arm.R": (20, -30, 128), "clavicle.R": (0, 0, 12),
                           "chest": (0, -6, -3), "head": (-4, -8, 0), "root": (-0.02, 0, z0 - 0.01), "hand.R": (0, 0, 0)})
    for i in range(0, 21, 5):
        t = i / 20.0
        s = math.sin(2 * math.pi * t)
        k[i + 1] = P(base, **{"forearm.R": (25, 0, 28 * s), "hand.R": (0, 0, 12 * s), "arm.R": (20, -30, 128 + 4 * s)})
    return Anim(k, loop=True)


def celebrate(z0):
    low = P(stand(z0, 0.13), **{"root": (0, 0, z0 - 0.1), "arm.L": (26, -30, 108), "arm.R": (26, -30, 108), "forearm.L": (40, 0, 0),
                                "forearm.R": (40, 0, 0), "clavicle.L": (0, 0, 24), "clavicle.R": (0, 0, 24), "chest": (-6, 0, 0),
                                "head": (-18, 0, 0), "hips": (6, 0, 0)})
    high = P(low, **{"root": (0, 0, z0), "arm.L": (18, -30, 122), "arm.R": (18, -30, 122), "forearm.L": (8, 0, 0),
                     "forearm.R": (8, 0, 0), "chest": (-10, 0, 0), "head": (-25, 0, 0), "hips": (0, 0, 0)})
    return Anim({1: low, 5: high, 8: P(high, **{"root": (0, 0, z0 - 0.02)}), 12: P(low, **{"root": (0, 0, z0 - 0.07)}), 17: low}, loop=True)


def skater_actions(sk):
    z0 = SKATE_Z
    ank = 0.09 + z0
    crouch = {"hips": (40, 0, 0), "spine": (14, 0, 0), "chest": (10, 0, 0), "neck": (-26, 0, 0), "head": (-26, 0, 0),
              "clavicle.L": (6, 0, 0), "clavicle.R": (6, 0, 0), "ikw.L": 1.0, "ikw.R": 1.0,
              "hand.L": (0, 0, -10), "hand.R": (0, 0, -10)}
    # the stride: a foot's path through one cycle (phase: position left/fwd/up, blade roll), mirrored for the right
    path = [(0.0, (0.55, -0.1, 0.0, 22)), (0.12, (0.4, -0.3, 0.1, 10)), (0.25, (0.2, -0.22, 0.12, 0)),
            (0.36, (0.07, 0.08, 0.0, -4)), (0.5, (0.05, 0.06, 0.0, -6)), (0.7, (0.06, 0.0, 0.0, -2)),
            (0.86, (0.14, -0.04, 0.0, 8)), (1.0, (0.55, -0.1, 0.0, 22))]

    def foot_at(ph):
        ph %= 1.0
        for (a, pa), (b, pb) in zip(path, path[1:]):
            if a <= ph <= b:
                u = smoothstep(0, 1, (ph - a) / (b - a))
                return tuple(pa[i] + (pb[i] - pa[i]) * u for i in range(4))
    skate = {}
    for i in range(0, 21, 2):
        t = i / 20.0
        k = dict(crouch)
        for X, s, off in (("L", 1, 0.0), ("R", -1, 0.5)):
            x, y, z, roll = foot_at(t + off)
            k["ik_foot." + X] = (x * s, y, ank + z, 0, 4)
            k["foot." + X] = (0, roll, 0)
        sw = math.sin(2 * math.pi * (t - 0.4))        # +1 when the weight is over the left blade
        k["root"] = (0.11 * sw, 0.0, -0.3 + 0.02 * math.cos(4 * math.pi * (t - 0.1)))
        k["hips"] = (40, 4 * sw, -5 * sw)
        k["spine"] = (14, -3 * sw, 4 * sw)
        k["chest"] = (10, -4 * sw, 2 * sw)
        k["head"] = (-26, 5 * sw, -4 * sw)
        a = math.cos(2 * math.pi * (t + 0.02))       # the left arm swings back as the left leg pushes
        k["arm.L"] = (8 - 48 * a, -10, 16 + 10 * max(0, a), 18 * max(0, -a))
        k["arm.R"] = (8 + 48 * a, -10, 16 + 10 * max(0, -a), 18 * max(0, a))
        k["forearm.L"] = (20 + 25 * max(0, -a), 0, 0)
        k["forearm.R"] = (20 + 25 * max(0, a), 0, 0)
        skate[i + 1] = k
    # the curve: crossovers, turning left (the ice is skated anticlockwise). The body leans in; the right foot, its
    # push done out on the right, comes forward over the left and lands on its far side; the left pushes on its outside
    # edge, under the body and out behind the right leg, then swings back behind it. Same phases as the stride:
    # 0 is the end of the left push, 0.5 the end of the right. Points: where the blade is (left, forward, up), toes down
    lean, hx, hz = 32.0, 0.31, 0.56      # degrees, the hips over the ice
    cross_l = [(0.0, (-0.27, -0.26, 0.0, 14)), (0.1, (-0.25, -0.44, 0.1, 26)), (0.24, (0.0, -0.42, 0.17, 20)), (0.37, (0.2, -0.02, 0.08, 4)),
               (0.47, (0.22, 0.17, 0.0, 0)), (0.75, (0.02, 0.06, 0.0, 0)), (1.0, (-0.27, -0.26, 0.0, 14))]
    cross_r = [(0.0, (-0.44, -0.18, 0.0, 14)), (0.11, (-0.42, -0.2, 0.09, 16)), (0.24, (-0.2, 0.2, 0.16, 2)), (0.36, (0.08, 0.36, 0.11, -4)),
               (0.47, (0.13, 0.3, 0.0, 0)), (0.75, (-0.12, 0.1, 0.0, 0)), (1.0, (-0.44, -0.18, 0.0, 14))]
    cross = {}
    for i in range(0, 21):
        t = i / 20.0
        k = dict(crouch)
        rise = 0.015 * math.cos(4 * math.pi * t)          # up a little as each leg straightens
        for X, s, pts, off in (("L", 1, cross_l, 0.0), ("R", -1, cross_r, 0.5)):
            fr = [q for q, _ in pts]
            v = [_interp(fr, [p[j] for _, p in pts], _tangents(fr, [p[j] for _, p in pts], True), (t + off) % 1.0) for j in range(4)]
            tilt = math.atan2(hx - v[0], hz)              # the blade stands in line with the shank
            tilt *= 1.0 - 0.4 * smoothstep(0.0, 0.1, v[2])
            k["ik_foot." + X] = (v[0] + ank * math.sin(tilt), v[1], v[2] + ank * math.cos(tilt) + 0.0022 * max(0.0, v[3]), -v[3], 2)
            k["foot." + X] = (0, -s * math.degrees(tilt), 0)
        a = math.cos(2 * math.pi * (t + 0.02))            # +1 as the left leg pushes: the right arm is forward
        k["turn"] = (0, 0, -lean)
        k["root"] = (hx - 0.93 * math.sin(math.radians(lean)), 0.0, hz - 0.93 * math.cos(math.radians(lean)) + rise)
        k["hips"] = (50, 5 * a, 9 - 3 * a)                # the pelvis stays flatter than the body
        k["spine"] = (15, 2 - 3 * a, 2)
        k["chest"] = (10, 4 - 4 * a, 1)
        k["neck"] = (-30, 6, 5)
        k["head"] = (-30, 10, 7)
        k["arm.R"] = (4 + 52 * a, -10, 16 + 12 * max(0, -a), 22 * max(0, a))    # the outside arm swings wide
        k["forearm.R"] = (22 + 26 * max(0, a), 0, 0)
        k["arm.L"] = (-6 - 24 * a, -10, 8, 10 * max(0, -a))                     # the inside one stays close
        k["forearm.L"] = (42 + 14 * max(0, -a), 0, 0)
        cross[i + 1] = k
    glide = {}
    for i in range(0, 21, 5):
        t = i / 20.0
        s = math.sin(2 * math.pi * t)
        glide[i + 1] = P(crouch, **{"ik_foot.L": (0.12, 0.03, ank, 0, 4), "ik_foot.R": (-0.12, -0.03, ank, 0, 4),
                                    "root": (0.03 * s, 0, -0.29), "hips": (42, 2 * s, -2 * s), "spine": (14, 0, 0),
                                    "arm.L": (-30, 92, 4), "arm.R": (-30, 92, 4), "forearm.L": (108, 0, 0),
                                    "forearm.R": (108, 0, 0), "hand.L": (0, 0, 0), "hand.R": (0, 0, 0),
                                    "head": (-26, -3 * s, 0)})
    ready = {}
    for i in range(0, 21, 5):
        t = i / 20.0
        br = math.sin(2 * math.pi * t)
        ready[i + 1] = P(crouch, **{"ik_foot.L": (0.12, 0.22, ank, 0, 12), "ik_foot.R": (-0.2, -0.22, ank, 0, 50),
                                    "root": (0.0, 0.06, -0.3 - 0.006 * br), "hips": (46, -10, 0), "spine": (12, -4, 0),
                                    "chest": (8 + 1.5 * br, 0, 0), "arm.L": (30, 0, 10), "forearm.L": (40, 0, 0),
                                    "arm.R": (-45, 0, 14), "forearm.R": (20, 0, 0), "head": (-30, 10, 0)})
    return {"idle": idle(z0), "wave": wave(z0), "celebrate": celebrate(z0), "skate": Anim(skate, loop=True),
            "cross": Anim(cross, loop=True), "glide": Anim(glide, loop=True), "ready": Anim(ready, loop=True)}


def jumper_actions(sk):
    z0 = SKI_Z
    ank = 0.09 + z0
    tuck = {}
    for i in range(0, 21, 5):
        t = i / 20.0
        s = math.sin(2 * math.pi * t)
        tuck[i + 1] = {"ik_foot.L": (0.1, 0.0, ank, 0, 0), "ik_foot.R": (-0.1, 0.0, ank, 0, 0), "ikw.L": 1.0, "ikw.R": 1.0,
                       "root": (0, -0.06, -0.47 - 0.005 * s), "hips": (70, 0, 0), "spine": (12 + s, 0, 0), "chest": (6, 0, 0),
                       "neck": (-32, 0, 0), "head": (-34, 0, 0), "arm.L": (6, -30, 8), "arm.R": (6, -30, 8),
                       "forearm.L": (6, 0, 0), "forearm.R": (6, 0, 0), "hand.L": (0, 0, 10), "hand.R": (0, 0, 10)}
    # on the bar at the gate, in the in-run's frame (35 degrees steep, so upright is leaning back): the hips on the
    # beam behind, the skis in the track ahead, the hands on the beam; then off it, up into a low crouch
    seat = {"ikw.L": 1.0, "ikw.R": 1.0, "ik_foot.L": (0.13, 0.22, ank, 0, 0), "ik_foot.R": (-0.13, 0.22, ank, 0, 0),
            "root": (0, -0.29, -0.335), "hips": (-16, 0, 0), "spine": (8, 0, 0), "chest": (8, 0, 0), "neck": (4, 0, 0), "head": (2, 0, 0),
            "ikh.L": 1.0, "ikh.R": 1.0, "ik_hand.L": (0.36, -0.31, 0.53), "ik_hand.R": (-0.36, -0.31, 0.53),
            "hand.L": (0, 0, 0), "hand.R": (0, 0, 0), "clavicle.L": (0, 0, 4), "clavicle.R": (0, 0, 4)}
    sit = {}
    for i in range(0, 61, 10):
        br = math.sin(4 * math.pi * i / 60.0)
        sit[i + 1] = P(seat, **{"chest": (8 + 1.4 * br, 0, 0), "head": (2 - br, 3 * math.sin(2 * math.pi * i / 60.0), 0), "clavicle.L": (0, 0, 4 + br), "clavicle.R": (0, 0, 4 + br)})
    off = {1: seat,
           6: P(seat, **{"root": (0, -0.25, -0.32), "hips": (2, 0, 0), "spine": (14, 0, 0), "chest": (10, 0, 0), "neck": (-8, 0, 0), "head": (-10, 0, 0)}),
           12: P(seat, **{"root": (0, -0.1, -0.33), "hips": (30, 0, 0), "spine": (14, 0, 0), "chest": (8, 0, 0), "neck": (-18, 0, 0), "head": (-20, 0, 0),
                          "ik_foot.L": (0.11, 0.1, ank, 0, 0), "ik_foot.R": (-0.11, 0.1, ank, 0, 0), "ikh.L": 0.35, "ikh.R": 0.35,
                          "arm.L": (-34, -10, 16), "arm.R": (-34, -10, 16)}),
           20: {"ik_foot.L": (0.1, 0.0, ank, 0, 0), "ik_foot.R": (-0.1, 0.0, ank, 0, 0), "ikw.L": 1.0, "ikw.R": 1.0, "root": (0, -0.05, -0.36),
                "hips": (54, 0, 0), "spine": (12, 0, 0), "chest": (6, 0, 0), "neck": (-28, 0, 0), "head": (-28, 0, 0), "arm.L": (-2, -20, 10),
                "arm.R": (-2, -20, 10), "forearm.L": (10, 0, 0), "forearm.R": (10, 0, 0), "ikh.L": 0.0, "ikh.R": 0.0}}
    fly = {"ikw.L": 0.0, "ikw.R": 0.0, "hips": (60, 0, 0), "spine": (4, 0, 0), "chest": (2, 0, 0), "neck": (-24, 0, 0),
           "head": (-32, 0, 0), "arm.L": (-16, -40, 16), "arm.R": (-16, -40, 16), "forearm.L": (4, 0, 0), "forearm.R": (4, 0, 0),
           "hand.L": (0, 0, 12), "hand.R": (0, 0, 12), "thigh.L": (0, -8, 6), "thigh.R": (0, -8, 6), "shin.L": (4, 0, 0),
           "shin.R": (4, 0, 0), "foot.L": (28, 0, 0), "foot.R": (28, 0, 0), "ski.L": (40, 0, 20), "ski.R": (40, 0, 20),
           "root": (0, 0, -0.1)}
    flight = {}
    for i in range(0, 61, 10):
        t = i / 60.0
        s, c = math.sin(2 * math.pi * t), math.sin(2 * math.pi * (t * 2 + 0.3))
        flight[i + 1] = P(fly, **{"hips": (60 + 1.5 * s, 0, 0), "arm.L": (-16 + 2 * c, -40, 16 + 2 * s), "arm.R": (-16 - 2 * c, -40, 16 - 2 * s),
                                  "ski.L": (40 + c, 0, 20 + s), "ski.R": (40 - c, 0, 20 - s), "head": (-32 + s, 0, 0)})
    tele_base = {"ikw.L": 1.0, "ikw.R": 1.0, "spine": (10, 0, 0), "chest": (6, 0, 0), "neck": (-8, 0, 0), "head": (-10, 0, 0),
                 "arm.L": (14, -20, 62), "arm.R": (14, -20, 62), "forearm.L": (18, 0, 0), "forearm.R": (18, 0, 0),
                 "hand.L": (0, 0, 20), "hand.R": (0, 0, 20), "clavicle.L": (0, 0, 6), "clavicle.R": (0, 0, 6)}
    back = foot_ground(-0.1, -0.34, -32, sk)
    tele = {}
    for i in range(0, 21, 5):
        t = i / 20.0
        s = math.sin(2 * math.pi * t)
        tele[i + 1] = P(tele_base, **{"ik_foot.L": (0.1, 0.34, ank, 0, 0), "ik_foot.R": (back[0], back[1], back[2] + z0, -32, 0),
                                      "ski.R": (32, 0, 0), "toe.R": (32, 0, 0), "root": (0, 0.0, -0.3 - 0.015 * s),
                                      "arm.L": (14, -20, 62 + 3 * s), "arm.R": (14, -20, 62 - 3 * s), "hips": (8, 0, 2 * s)})
    stand_ = stand(z0)
    fall = {1: P(tele[1]),
            5: P(tele_base, **{"ik_foot.L": (0.1, 0.34, ank, 0, 0), "ik_foot.R": (back[0], back[1], back[2] + z0, -32, 0),
                               "ski.R": (32, 0, 0), "root": (0.04, -0.05, -0.22), "turn": (-14, 0, 8), "spine": (-12, 0, 0),
                               "arm.L": (150, 0, 50), "arm.R": (40, 0, 90), "forearm.L": (30, 0, 0), "head": (-10, 0, 10)}),
            9: {"ikw.L": 0.5, "ikw.R": 0.3, "ik_foot.L": (0.1, 0.34, ank, 0, 0), "ik_foot.R": (back[0], back[1], back[2] + z0, -32, 0),
                "turn": (-40, 0, 25), "root": (0.1, -0.1, 0.0), "spine": (-10, 0, 10), "chest": (-6, 0, 0),
                "arm.L": (160, 0, 40), "arm.R": (90, 0, 80), "forearm.L": (40, 0, 0), "forearm.R": (30, 0, 0),
                "thigh.L": (40, 0, 10), "shin.L": (60, 0, 0), "thigh.R": (10, 0, 5), "shin.R": (50, 0, 0), "ski.L": (0, 0, -15),
                "ski.R": (10, 0, 15), "head": (10, 0, 20)},
            14: {"ikw.L": 0.0, "ikw.R": 0.0, "turn": (-82, 0, 30), "root": (0.2, -0.3, 0.14), "spine": (-6, 0, 12), "chest": (-4, 0, 6),
                 "arm.L": (120, 0, 60), "arm.R": (40, 0, 80), "forearm.L": (40, 0, 0), "forearm.R": (30, 0, 0),
                 "thigh.L": (22, 0, 12), "shin.L": (35, 0, 0), "thigh.R": (12, 0, 8), "shin.R": (20, 0, 0), "foot.L": (-25, 0, 0),
                 "foot.R": (-25, 0, 0), "ski.L": (-55, 0, -25), "ski.R": (-60, 0, 22), "head": (20, 20, 10)},
            17: {"ikw.L": 0.0, "ikw.R": 0.0, "turn": (-88, 0, 34), "root": (0.2, -0.32, 0.18), "spine": (-4, 0, 12), "chest": (-2, 0, 6),
                 "arm.L": (110, 0, 70), "arm.R": (30, 0, 70), "forearm.L": (30, 0, 0), "forearm.R": (20, 0, 0),
                 "thigh.L": (18, 0, 12), "shin.L": (30, 0, 0), "thigh.R": (10, 0, 8), "shin.R": (16, 0, 0), "foot.L": (-25, 0, 0),
                 "foot.R": (-25, 0, 0), "ski.L": (-58, 0, -28), "ski.R": (-62, 0, 24), "head": (14, 25, 10)},
            20: {"ikw.L": 0.0, "ikw.R": 0.0, "turn": (-86, 0, 32), "root": (0.2, -0.32, 0.15), "spine": (-4, 0, 12), "chest": (-2, 0, 6),
                 "arm.L": (110, 0, 72), "arm.R": (28, 0, 72), "forearm.L": (30, 0, 0), "forearm.R": (20, 0, 0),
                 "thigh.L": (16, 0, 12), "shin.L": (28, 0, 0), "thigh.R": (9, 0, 8), "shin.R": (15, 0, 0), "foot.L": (-25, 0, 0),
                 "foot.R": (-25, 0, 0), "ski.L": (-58, 0, -28), "ski.R": (-62, 0, 24), "head": (10, 30, 10)}}
    return {"idle": idle(z0), "wave": wave(z0), "celebrate": celebrate(z0), "tuck": Anim(tuck, loop=True),
            "flight": Anim(flight, loop=True), "telemark": Anim(tele, loop=True), "fall": Anim(fall),
            "sit": Anim(sit, loop=True), "off": Anim(off)}


def biathlete_actions(sk):
    z0 = SKI_Z
    ank = 0.09 + z0
    # skating on skis with a double push of both poles on every stride (the V2): the skis angle out in a V, each
    # pushes out and back and lifts to come round; the arms swing up together, plant and push through behind
    crouch = {"hips": (26, 0, 0), "spine": (10, 0, 0), "chest": (6, 0, 0), "neck": (-18, 0, 0), "head": (-16, 0, 0),
              "ikw.L": 1.0, "ikw.R": 1.0, "hand.L": (0, 0, 0), "hand.R": (0, 0, 0)}
    path = [(0.0, (0.3, 0.08, 0.0, 14, 16)), (0.18, (0.38, -0.05, 0.0, 10, 16)), (0.34, (0.46, -0.2, 0.05, 0, 14)),
            (0.44, (0.3, -0.12, 0.09, -2, 10)), (0.56, (0.14, 0.12, 0.03, -4, 6)), (0.7, (0.14, 0.2, 0.0, -2, 8)),
            (0.86, (0.22, 0.16, 0.0, 6, 12)), (1.0, (0.3, 0.08, 0.0, 14, 16))]

    def foot_at(ph):
        ph %= 1.0
        for (a, pa), (b, pb) in zip(path, path[1:]):
            if a <= ph <= b:
                u = smoothstep(0, 1, (ph - a) / (b - a))
                return tuple(pa[i] + (pb[i] - pa[i]) * u for i in range(5))
    # the poles, twice a leg cycle: [phase, (arm flex, arm out, forearm bend, trunk crunch)]
    pole = [(0.0, (62, 12, 58, 0)), (0.16, (40, 10, 44, 10)), (0.32, (-4, 8, 22, 18)), (0.46, (-42, 12, 8, 8)),
            (0.66, (-18, 12, 30, 0)), (0.84, (38, 12, 60, -2)), (1.0, (62, 12, 58, 0))]

    def pole_at(ph):
        ph %= 1.0
        for (a, pa), (b, pb) in zip(pole, pole[1:]):
            if a <= ph <= b:
                u = smoothstep(0, 1, (ph - a) / (b - a))
                return tuple(pa[i] + (pb[i] - pa[i]) * u for i in range(4))
    skate = {}
    for i in range(0, 31, 2):
        t = i / 30.0
        k = dict(crouch)
        for X, sgn, off in (("L", 1, 0.0), ("R", -1, 0.5)):
            x, y, z, roll, yaw = foot_at(t + off)
            k["ik_foot." + X] = (x * sgn, y, ank + z, 0, yaw)
            k["foot." + X] = (0, roll, 0)
        sw = math.sin(2 * math.pi * (t - 0.3))      # +1 with the weight over the left ski
        a, w, fa, crunch = pole_at(2.0 * t)
        k["root"] = (0.1 * sw, 0.0, -0.16 - 0.035 * crunch / 18.0 + 0.012 * math.cos(4 * math.pi * t))
        k["hips"] = (26 + crunch * 0.9, 3 * sw, -4 * sw)
        k["spine"] = (10 + crunch * 0.5, -2 * sw, 3 * sw)
        k["chest"] = (6 + crunch * 0.3, -3 * sw, 2 * sw)
        k["head"] = (-16 - crunch * 0.9, 4 * sw, -3 * sw)
        for X in "LR":
            k["arm." + X] = (a, -6, w)
            k["forearm." + X] = (fa, 0, 0)
            k["clavicle." + X] = (4 + a * 0.08, 0, 2)
        skate[i + 1] = k
    tuck = {}
    for i in range(0, 21, 5):
        t = i / 20.0
        s = math.sin(2 * math.pi * t)
        tuck[i + 1] = {"ik_foot.L": (0.13, 0.02, ank, 0, 0), "ik_foot.R": (-0.13, -0.02, ank, 0, 0), "ikw.L": 1.0, "ikw.R": 1.0,
                       "root": (0, -0.04, -0.46 - 0.006 * s), "hips": (68, 0, 0), "spine": (14 + s, 0, 0), "chest": (8, 0, 0),
                       "neck": (-34, 0, 0), "head": (-30, 0, 0), "arm.L": (52, -20, 12), "arm.R": (52, -20, 12),
                       "forearm.L": (92, 0, 0), "forearm.R": (92, 0, 0), "clavicle.L": (8, 0, 0), "clavicle.R": (8, 0, 0)}
    ready = {}
    for i in range(0, 21, 5):
        t = i / 20.0
        br = math.sin(2 * math.pi * t)
        ready[i + 1] = {"ik_foot.L": (0.13, 0.05, ank, 0, 4), "ik_foot.R": (-0.13, -0.05, ank, 0, 4), "ikw.L": 1.0, "ikw.R": 1.0,
                        "root": (0, 0.0, -0.12 - 0.006 * br), "hips": (22, 0, 0), "spine": (8, 0, 0), "chest": (4 + 1.5 * br, 0, 0),
                        "neck": (-14, 0, 0), "head": (-12, 0, 0), "arm.L": (48, -6, 12), "arm.R": (48, -6, 12),
                        "forearm.L": (56, 0, 0), "forearm.R": (56, 0, 0), "clavicle.L": (6, 0, 2), "clavicle.R": (6, 0, 2)}
    # prone at the range: lying along the mat on the elbows, the left hand forward under the rifle, the right at the
    # grip, cheek down on the stock; the legs apart, the skis flat behind
    prone = {}
    for i in range(0, 41, 10):
        t = i / 40.0
        br = math.sin(2 * math.pi * t)
        prone[i + 1] = {"ikw.L": 0.0, "ikw.R": 0.0, "turn": (84, 0, 0), "root": (0, 0.0, 0.2 + 0.004 * br),
                        "hips": (-4, 0, 0), "spine": (-12 - 0.8 * br, 0, 0), "chest": (-14 - 0.8 * br, 0, 0),
                        "neck": (-26, 0, 0), "head": (-22, -4, 0), "thigh.L": (-2, 0, 9), "thigh.R": (-2, 0, 9),
                        "shin.L": (4, 0, 0), "shin.R": (4, 0, 0), "foot.L": (-96, 0, 6), "foot.R": (-96, 0, 6),
                        "clavicle.L": (14, 0, 10), "clavicle.R": (10, 0, 6), "arm.L": (150, -10, 4), "forearm.L": (38, 0, 0),
                        "arm.R": (128, 10, -6), "forearm.R": (96, 0, 0), "hand.L": (0, 0, 0), "hand.R": (-10, 0, 0)}
    return {"idle": idle(z0), "wave": wave(z0), "celebrate": celebrate(z0), "skate": Anim(skate, loop=True),
            "tuck": Anim(tuck, loop=True), "ready": Anim(ready, loop=True), "prone": Anim(prone, loop=True)}


def bobber_actions(sk):
    z0 = 0.0
    ank = 0.09
    # beside the sled the hand next to it drives the handle and the other arm runs
    # where the hands grip, by where the runner pushes from (character space: left, forward, up): at the rear bar
    # straight ahead; on a side handle (the sled to the runner's right when they run on its left) one hand behind
    # the other on the grip that points back along the sled
    grips = {"": ((0.19, 0.8, 0.5), (-0.19, 0.8, 0.5)),
             "_l": ((-0.19, 0.38, 0.48), (-0.27, 0.56, 0.48)),
             "_r": ((0.27, 0.56, 0.48), (0.19, 0.38, 0.48))}
    acts = {}
    for suffix, (hl, hr) in grips.items():
        lean = 3 if suffix else 0
        twist = {"": 0, "_l": -8, "_r": 8}[suffix]
        # the set position at the sled: crouched, one foot forward, both hands on the grip, looking down the track
        ready = {}
        for i in range(0, 21, 5):
            t = i / 20.0
            br = math.sin(2 * math.pi * t)
            ready[i + 1] = {"ik_foot.L": (0.14, 0.28, ank, 0, 6), "ik_foot.R": (-0.14, -0.3, ank, -20, 6), "ikw.L": 1.0, "ikw.R": 1.0,
                            "root": (0.0, 0.1, -0.3 - 0.01 * br), "hips": (48, twist * 0.5, 0), "spine": (20, twist, lean),
                            "chest": (12 + 1.5 * br, twist * 0.5, 0), "neck": (-34, -twist, 0), "head": (-30, -twist, 0),
                            "ik_hand.L": hl, "ik_hand.R": hr, "ikh.L": 0.0 if suffix == "_l" else 1.0, "ikh.R": 0.0 if suffix == "_r" else 1.0, "hand.L": (0, 0, 0), "hand.R": (0, 0, 0),
                            "arm.L": (18, 0, 14), "arm.R": (18, 0, 14), "forearm.L": (52, 0, 0), "forearm.R": (52, 0, 0)}
        # the push: sprinting bent low beside or behind the sled, the hands staying on the grip as the body drives
        base = {"hips": (46, twist * 0.5, 0), "spine": (20, twist, lean), "chest": (12, twist * 0.5, 0), "neck": (-36, -twist, 0),
                "head": (-30, -twist, 0), "ik_hand.L": hl, "ik_hand.R": hr, "ikh.L": 0.0 if suffix == "_l" else 1.0, "ikh.R": 0.0 if suffix == "_r" else 1.0, "root": (0, 0.16, 0)}
        push = gait(sk, 16, 2.6, 0.36, lift=0.18, lift_at=0.4, strike=6.0, push=40.0, bob=-0.05, drop=-0.2, toe_out=2.0,
                    pelvis_yaw=5.0, pelvis_roll=3.0, sway=0.006, shoulder_yaw=3.0, lean=6.0, arm_swing=34.0 if suffix else 0.0, arm_out=8.0 if suffix else 0.0,
                    elbow=70.0 if suffix else 0.0, elbow_swing=12.0 if suffix else 0.0, base=base, step=2)
        acts["ready" + suffix] = Anim(ready, loop=True)
        acts["push" + suffix] = push
    # seated in the sled: on its floor, knees up, feet forward; the pilot upright with the hands on the steering
    # rings at the sides, the crew behind tucked down with their heads between their shoulders
    seat = {"ikw.L": 0.0, "ikw.R": 0.0, "root": (0, 0, 0.2 - 0.93), "hips": (0, 0, 0), "thigh.L": (104, 0, 8),
            "thigh.R": (104, 0, 8), "shin.L": (122, 0, 0), "shin.R": (122, 0, 0), "foot.L": (10, 0, 0), "foot.R": (10, 0, 0)}

    def seated(n, fn):
        keys = {}
        for i in range(0, n + 1, max(1, n // 4)):
            keys[i + 1] = P(seat, **fn(i / n))
        return Anim(keys, loop=True)
    br = lambda t: math.sin(2 * math.pi * t)
    acts["sit"] = seated(20, lambda t: {"spine": (14 + br(t), 0, 0), "chest": (10, 0, 0), "neck": (-18, 0, 0), "head": (-14, 0, 0),
                                        "arm.L": (40, 0, 14), "arm.R": (40, 0, 14), "forearm.L": (58, 0, 0), "forearm.R": (58, 0, 0),
                                        "hand.L": (0, 0, 0), "hand.R": (0, 0, 0)})
    acts["tuck"] = seated(20, lambda t: {"spine": (40 + br(t), 0, 0), "chest": (30, 0, 0), "neck": (18, 0, 0), "head": (16, 0, 0),
                                         "arm.L": (44, 0, 30), "arm.R": (44, 0, 30), "forearm.L": (96, 0, 0), "forearm.R": (96, 0, 0),
                                         "clavicle.L": (10, 0, -4), "clavicle.R": (10, 0, -4)})
    # the brakeman past the line: sitting up, leaning back, both hands hauling the lever at his side
    acts["brake"] = seated(20, lambda t: {"spine": (-12 + 2 * br(t), 0, 0), "chest": (-6, 0, 0), "neck": (-4, 0, 0), "head": (-8, 0, 0),
                                          "arm.L": (-20, 0, 18), "arm.R": (-20, 0, 18), "forearm.L": (70 + 6 * br(t), 0, 0),
                                          "forearm.R": (70 + 6 * br(t), 0, 0), "clavicle.L": (-6, 0, 0), "clavicle.R": (-6, 0, 0)})
    # the joy at the bottom, each their own way: both arms up, a fist pumped, a hug for the one in front, a wave
    acts["cheer"] = seated(16, lambda t: {"spine": (-4, 0, 3 * br(t)), "chest": (-6, 0, 0), "head": (-16, 10 * br(t), 0),
                                          "arm.L": (160, -20, 30 + 8 * br(t)), "arm.R": (160, -20, 30 - 8 * br(t)), "forearm.L": (20, 0, 0),
                                          "forearm.R": (20, 0, 0), "clavicle.L": (0, 0, 14), "clavicle.R": (0, 0, 14)})
    acts["pump"] = seated(12, lambda t: {"spine": (4 + 6 * max(0.0, br(t)), 8, 0), "chest": (2, 6, 0), "head": (-10 - 8 * max(0.0, br(t)), -6, 0),
                                         "arm.R": (120 + 40 * max(0.0, br(t)), -10, 20), "forearm.R": (70 - 50 * max(0.0, br(t)), 0, 0),
                                         "arm.L": (30, 0, 14), "forearm.L": (60, 0, 0), "clavicle.R": (0, 0, 10 + 8 * max(0.0, br(t)))})
    acts["hug"] = seated(20, lambda t: {"spine": (32 + 4 * br(t), 4 * br(t * 2), 0), "chest": (20, 0, 3 * br(t)), "neck": (4, 0, 0),
                                        "head": (-6, 10, 0), "arm.L": (80, 20, 40), "arm.R": (80, 20, 40), "forearm.L": (80, 0, 0),
                                        "forearm.R": (80, 0, 0), "clavicle.L": (14, 0, 0), "clavicle.R": (14, 0, 0)})
    acts["wave_seat"] = seated(16, lambda t: {"spine": (2, 24, -4), "chest": (0, 16, 0), "head": (-14, 20, 0),
                                              "arm.L": (150, -30, 40), "forearm.L": (30, 0, 26 * br(t)), "hand.L": (0, 0, 14 * br(t)),
                                              "arm.R": (30, 0, 14), "forearm.R": (60, 0, 0)})
    acts.update({"idle": idle(z0), "wave": wave(z0), "celebrate": celebrate(z0)})
    return acts


def build(kind):
    clear()
    sk = Skeleton(proportions(), skis=(kind not in ("skater", "bobber")))
    body(kind, sk)
    acts = {"skater": skater_actions, "jumper": jumper_actions, "biathlete": biathlete_actions, "bobber": bobber_actions}[kind](sk)
    rig_export(kind, out_dir, acts, skeleton=sk, fps=FPS)


def export_static(name):
    """Joins the scene's meshes and exports them as a plain model (no rig)."""
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for x in bpy.context.selected_objects:
        x.select_set(False)
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    o = active()
    o.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(out_dir, name + ".glb"), use_selection=True, export_format="GLB",
                              export_yup=True, export_apply=True)
    print("exported", name, "tris", sum(len(p.vertices) - 2 for p in o.data.polygons))


def rifle():
    """The small-bore biathlon rifle, about 1.1 m: the butt plate at the origin, the muzzle along -Y (so +Z in the
    game), the sights on top. A dark composite stock with a big cheek piece, spare magazines in the fore-end, a
    diopter sight at the back and a hooded front sight, the sling and the hand stop under the fore-end."""
    clear()
    stock = mat("rifle_stock", (0.1, 0.11, 0.13), 0.45, coat=0.4)
    wood = mat("rifle_wood", (0.42, 0.24, 0.12), 0.5, coat=0.5)
    steel = mat("rifle_steel", (0.2, 0.21, 0.23), 0.3, 0.9)
    bright = mat("rifle_bright", (0.75, 0.77, 0.8), 0.25, 1.0)
    mag = mat("rifle_mag", (0.85, 0.12, 0.1), 0.4)
    box((0.04, 0.03, 0.14), (0, -0.015, -0.01), "", stock, bevel=0.01)               # the butt plate
    box((0.036, 0.36, 0.1), (0, -0.19, 0.0), "", wood, bevel=0.012)                  # the butt
    box((0.034, 0.2, 0.05), (0, -0.2, 0.07), "", wood, bevel=0.012)                  # the cheek piece
    box((0.034, 0.12, 0.09), (0, -0.39, -0.04), "", wood, rot=(0.5, 0, 0), bevel=0.012)   # the pistol grip
    box((0.04, 0.38, 0.06), (0, -0.56, 0.02), "", stock, bevel=0.01)                 # the fore-end
    for i in range(4):                                                               # spare magazines
        box((0.012, 0.022, 0.05), (0.024 - (i % 2) * 0.048, -0.48 - (i // 2) * 0.05, 0.0), "", mag, bevel=0.003)
    box((0.03, 0.2, 0.035), (0, -0.44, 0.07), "", steel, bevel=0.005)                # the action
    box((0.018, 0.03, 0.05), (0, -0.37, 0.11), "", steel, bevel=0.004)               # the diopter
    sphere(0.012, (0, -0.35, 0.125), "", steel, (1, 0.6, 1), 12, 8)
    tube([(0, -0.54, 0.075, 0.009), (0, -1.06, 0.075, 0.008)], "", steel, 12, 0.02)  # the barrel
    tube([(0, -1.02, 0.1, 0.012), (0, -1.08, 0.1, 0.012)], "", steel, 12, 0.01)      # the front sight's hood
    box((0.008, 0.02, 0.025), (0, -1.05, 0.085), "", steel, bevel=0.002)
    box((0.004, 0.04, 0.006), (0, -0.42, 0.095), "", bright, bevel=0.001)            # the bolt handle
    box((0.02, 0.03, 0.04), (0, -0.64, -0.03), "", steel, bevel=0.004)               # the hand stop
    tube([(0, -0.64, -0.05, 0.004), (0, -0.4, -0.12, 0.004), (0, -0.12, -0.08, 0.004)], "", steel, 6, 0.02)
    export_static("rifle")


def ski_pole():
    """A skating pole, 1.6 m: the grip at the origin, the shaft down -Z, a strap, a small basket and a steel tip."""
    clear()
    shaft = mat("pole_shaft", (0.12, 0.13, 0.16), 0.3, 0.2, coat=0.8)
    grip = mat("pole_grip", (0.1, 0.1, 0.1), 0.6)
    accent = mat("pole_accent", (0.95, 0.45, 0.08), 0.4)
    steel = mat("pole_tip", (0.7, 0.72, 0.75), 0.3, 1.0)
    tube([(0, 0, 0.06, 0.016), (0, 0, -0.05, 0.015), (0, 0, -0.1, 0.012)], "", grip, 12, 0.01)
    tube([(0, 0, -0.1, 0.009), (0, 0, -1.55, 0.006)], "", shaft, 10, 0.05)
    tube([(0, 0, -0.12, 0.0095), (0, 0, -0.22, 0.0095)], "", accent, 10, 0.02)
    tube([(0.015, 0, 0.04, 0.004), (0.04, -0.02, -0.03, 0.004), (0.02, -0.01, -0.08, 0.004)], "", grip, 6, 0.01)
    bpy.ops.mesh.primitive_cone_add(vertices=12, radius1=0.035, radius2=0.012, depth=0.025, location=(0, 0, -1.48))
    tag(active(), "", accent)
    tube([(0, 0, -1.55, 0.006), (0, 0, -1.6, 0.002)], "", steel, 8, 0.01)
    export_static("ski_pole")


only = sys.argv[sys.argv.index("--") + 2:] if "--" in sys.argv else []
for k in ("skater", "jumper", "biathlete", "bobber"):
    if not only or k in only:
        build(k)
if not only or "rifle" in only:
    rifle()
if not only or "ski_pole" in only:
    ski_pole()
