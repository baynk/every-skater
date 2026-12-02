"""The standard skeleton used by the fit: a 1.78 m adult, joint-centre lengths in metres.

Sources for proportions: Drillis & Contini segment ratios as tabulated by Winter (thigh .245 H, shank .246 H, ankle
height .039 H, forearm .146 H, trunk hip-to-shoulder .288 H). Shoulder and hip joint spacing, head and foot key points
are set to what the key point detectors mark on a person of that height (measured on our own clips).
"""
import numpy as np

H = 1.78
NAMES = ["pelvis", "spine", "neck", "head", "headtop", "nose", "lear", "rear", "lsho", "rsho", "lelb", "relb", "lwri", "rwri",
         "lhand", "rhand", "lhip", "rhip", "lkne", "rkne", "lank", "rank", "lheel", "rheel", "ltoe", "rtoe", "nose_b", "tail_b"]
J = {n: i for i, n in enumerate(NAMES)}
NJ = len(NAMES)
BODY = [i for i, n in enumerate(NAMES) if n not in ("nose_b", "tail_b", "lear", "rear", "headtop")]

HIP_HALF, SHO_HALF = 0.090, 0.175
THIGH, SHANK = 0.436, 0.425
ANK_H, HEEL_B, HEEL_H, TOE_F, TOE_H = 0.085, 0.050, 0.040, 0.160, 0.022      # heights above the sole of the shoe
PEL_SPI, SPI_NECK, NECK_HEAD, HEAD_TOP, HEAD_NOSE, EAR_HALF = 0.240, 0.270, 0.200, 0.130, 0.112, 0.075
UARM, FARM, WRI_HAND = 0.298, 0.258, 0.090
BOARD_L = 0.80                # real board nose to tail, before scaling to the 1.78 m person
DECK_H = 0.110                # deck top above ground at the middle of a rolling board
DROP = 0.028                  # the nose and tail tips stand this far above the flat of the deck


def deck_drop(x, L=BOARD_L):
    """How far the deck surface lies below the line between the tips, at distance x along the board from its middle."""
    a = np.abs(x) / L * 0.80
    return DROP * (1 - np.clip((a - 0.23) / 0.17, 0, 1)) * (L / 0.80)


def _h(*a):
    return float(np.sqrt(sum(x * x for x in a)))


# (joint a, joint b, length, multiplier group, stiffness sigma in metres)
_B = [
    ("pelvis", "lhip", HIP_HALF, "hips", .004), ("pelvis", "rhip", HIP_HALF, "hips", .004), ("lhip", "rhip", 2 * HIP_HALF, "hips", .004),
    ("lhip", "lkne", THIGH, "thigh", .004), ("rhip", "rkne", THIGH, "thigh", .004),
    ("lkne", "lank", SHANK, "shank", .004), ("rkne", "rank", SHANK, "shank", .004),
    ("lank", "lheel", _h(HEEL_B, ANK_H - HEEL_H), "foot", .004), ("rank", "rheel", _h(HEEL_B, ANK_H - HEEL_H), "foot", .004),
    ("lank", "ltoe", _h(TOE_F, ANK_H - TOE_H), "foot", .006), ("rank", "rtoe", _h(TOE_F, ANK_H - TOE_H), "foot", .006),
    ("lheel", "ltoe", HEEL_B + TOE_F, "foot", .006), ("rheel", "rtoe", HEEL_B + TOE_F, "foot", .006),
    ("pelvis", "spine", PEL_SPI, "trunk", .006), ("spine", "neck", SPI_NECK, "trunk", .006),
    ("spine", "lhip", _h(PEL_SPI, HIP_HALF), "trunk", .020), ("spine", "rhip", _h(PEL_SPI, HIP_HALF), "trunk", .020),
    ("neck", "lsho", SHO_HALF, "shoulders", .012), ("neck", "rsho", SHO_HALF, "shoulders", .012),
    ("lsho", "rsho", 2 * SHO_HALF, "shoulders", .012),
    ("spine", "lsho", _h(SPI_NECK, SHO_HALF), "trunk", .025), ("spine", "rsho", _h(SPI_NECK, SHO_HALF), "trunk", .025),
    ("lsho", "lelb", UARM, "uarm", .004), ("rsho", "relb", UARM, "uarm", .004),
    ("lelb", "lwri", FARM, "farm", .004), ("relb", "rwri", FARM, "farm", .004),
    ("lwri", "lhand", WRI_HAND, "hand", .006), ("rwri", "rhand", WRI_HAND, "hand", .006),
    ("neck", "head", NECK_HEAD, "headlen", .010),
    ("head", "lear", EAR_HALF, "headlen", .004), ("head", "rear", EAR_HALF, "headlen", .004), ("lear", "rear", 2 * EAR_HALF, "headlen", .004),
    ("head", "nose", HEAD_NOSE, "headlen", .006), ("nose", "lear", _h(HEAD_NOSE, EAR_HALF), "headlen", .008), ("nose", "rear", _h(HEAD_NOSE, EAR_HALF), "headlen", .008),
    ("head", "headtop", HEAD_TOP, "headlen", .008), ("headtop", "lear", _h(HEAD_TOP, EAR_HALF), "headlen", .010),
    ("headtop", "rear", _h(HEAD_TOP, EAR_HALF), "headlen", .010), ("headtop", "nose", _h(HEAD_NOSE + .0, HEAD_TOP + .02), "headlen", .012),
    ("nose_b", "tail_b", BOARD_L, "board", .003),
]
BONES = [(J[a], J[b]) for a, b, *_ in _B]
LEN = np.array([b[2] for b in _B])
GROUP = [b[3] for b in _B]
SIG = np.array([b[4] for b in _B])
GROUPS = sorted(set(GROUP))
# distances that are one bone in a real body (the others only keep the trunk and head in shape)
RIGID = [i for i, b in enumerate(_B) if b[3] in ("hips", "thigh", "shank", "foot", "uarm", "farm", "hand", "board")]
# how far each person may differ from the standard proportions (1 sigma)
GROUP_SIG = {"hips": .15, "thigh": .05, "shank": .05, "foot": .08, "trunk": .05, "shoulders": .10, "uarm": .07, "farm": .07,
             "hand": .15, "headlen": .08, "board": .04}


def standing_height():
    return ANK_H + SHANK + THIGH + PEL_SPI + SPI_NECK + NECK_HEAD + HEAD_TOP


def bone_lengths(X):
    X = np.asarray(X)
    a = [b[0] for b in BONES]
    c = [b[1] for b in BONES]
    return np.linalg.norm(X[..., a, :] - X[..., c, :], axis=-1)


def ik2(A, C, l1, l2, bend):
    """Middle joint of a two-bone chain from A to C, bending towards `bend`."""
    d = C - A
    n = np.linalg.norm(d)
    n2 = min(n, (l1 + l2) * 0.9995)
    u = d / max(n, 1e-9)
    b = bend - (bend @ u) * u
    b = b / max(np.linalg.norm(b), 1e-9)
    x = (l1 ** 2 - l2 ** 2 + n2 ** 2) / (2 * n2)
    y = np.sqrt(max(l1 ** 2 - x ** 2, 0))
    return A + u * x + b * y


def make_pose(D, ax, n, hip, lean, yaw, arm=0.5):
    """A plain skating stance for tests. D deck middle, ax board axis, n deck normal, hip height over deck (m),
    trunk lean (rad, towards the toes), yaw of the shoulder line away from the board's normal... 90 deg = along the board."""
    P = np.zeros((NJ, 3))
    z = np.cross(ax, n)
    up = np.array([0, 1.0, 0])
    for s, sg in (("l", 1), ("r", -1)):
        c = D + ax * (0.20 * sg) + 0 * n
        P[J[s + "ank"]] = c + n * ANK_H - z * 0.02
        P[J[s + "heel"]] = P[J[s + "ank"]] - z * HEEL_B - n * (ANK_H - HEEL_H)
        P[J[s + "toe"]] = P[J[s + "ank"]] + z * TOE_F - n * (ANK_H - TOE_H)
    pel = D + up * hip + np.array([0, 0, 1.0]) * (-0.35 * np.sin(lean))
    P[J["pelvis"]] = pel
    hy = np.radians(90) * 0.5 + 0.5 * yaw
    hd = np.array([np.sin(hy), 0, -np.cos(hy)])           # towards the left hip
    P[J["lhip"]], P[J["rhip"]] = pel + hd * HIP_HALF, pel - hd * HIP_HALF
    for s, sg in (("l", 1), ("r", -1)):
        P[J[s + "kne"]] = ik2(P[J[s + "hip"]], P[J[s + "ank"]], THIGH, SHANK, np.array([0.5 * sg, 0, 1.0]))
        # if the leg is out of reach, pull the pelvis is not attempted: tests keep hips within reach
    sd = np.array([np.sin(yaw), 0, -np.cos(yaw)])
    fwd = np.array([np.cos(yaw), 0, np.sin(yaw)])         # chest direction, right of the shoulder line
    fwd = np.cross(sd, up)
    fwd = fwd if fwd[2] > 0 else -fwd
    t = up * np.cos(lean) + fwd * np.sin(lean)
    P[J["spine"]] = pel + (up * np.cos(lean * .7) + fwd * np.sin(lean * .7)) * PEL_SPI
    P[J["neck"]] = P[J["spine"]] + t * SPI_NECK
    P[J["lsho"]], P[J["rsho"]] = P[J["neck"]] + sd * SHO_HALF, P[J["neck"]] - sd * SHO_HALF
    tr = up * np.cos(lean * .5) + fwd * np.sin(lean * .5)
    P[J["head"]] = P[J["neck"]] + tr * NECK_HEAD
    P[J["headtop"]] = P[J["head"]] + tr * HEAD_TOP
    hf = np.cross(sd, tr)
    hf = hf if hf @ fwd > 0 else -hf
    P[J["nose"]] = P[J["head"]] + hf * HEAD_NOSE - tr * .02
    P[J["nose"]] = P[J["head"]] + (P[J["nose"]] - P[J["head"]]) / np.linalg.norm(P[J["nose"]] - P[J["head"]]) * HEAD_NOSE
    P[J["lear"]], P[J["rear"]] = P[J["head"]] + sd * EAR_HALF, P[J["head"]] - sd * EAR_HALF
    for s, sg in (("l", 1), ("r", -1)):
        d = -up * np.cos(arm + .3) + sd * sg * np.sin(arm + .3)
        P[J[s + "elb"]] = P[J[s + "sho"]] + d * UARM
        d2 = -up * np.cos(arm) + sd * sg * np.sin(arm) * .6 + fwd * .5
        d2 /= np.linalg.norm(d2)
        P[J[s + "wri"]] = P[J[s + "elb"]] + d2 * FARM
        P[J[s + "hand"]] = P[J[s + "wri"]] + d2 * WRI_HAND
    P[J["nose_b"]], P[J["tail_b"]] = D + ax * BOARD_L / 2 + n * DROP, D - ax * BOARD_L / 2 + n * DROP
    return P


# drawing: limb list and colours (BGR); left = orange, right = blue
LIMBS = [("pelvis", "spine"), ("spine", "neck"), ("neck", "head"), ("head", "headtop"), ("head", "nose"),
         ("neck", "lsho"), ("lsho", "lelb"), ("lelb", "lwri"), ("lwri", "lhand"),
         ("neck", "rsho"), ("rsho", "relb"), ("relb", "rwri"), ("rwri", "rhand"),
         ("pelvis", "lhip"), ("lhip", "lkne"), ("lkne", "lank"), ("lank", "lheel"), ("lank", "ltoe"), ("lheel", "ltoe"),
         ("pelvis", "rhip"), ("rhip", "rkne"), ("rkne", "rank"), ("rank", "rheel"), ("rank", "rtoe"), ("rheel", "rtoe"),
         ("nose_b", "tail_b")]


def limb_colour(a, b):
    if "nose_b" in (a, b):
        return (60, 60, 230)
    s = b[0] if b in J and b[0] in "lr" and b not in ("head",) else a[0]
    for q in (b, a):
        if q[0] == "l" and q[1:] in ("sho", "elb", "wri", "hand", "hip", "kne", "ank", "heel", "toe", "ear"):
            return (40, 150, 255)
        if q[0] == "r" and q[1:] in ("sho", "elb", "wri", "hand", "hip", "kne", "ank", "heel", "toe", "ear"):
            return (255, 130, 40)
    return (230, 230, 230)
