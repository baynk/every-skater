"""Heights and lines shared by more than one zone. Plan metres: x east, y north, z up."""
import numpy as np

import geo

ZP = 5.0        # plaza, forebay rim, crest, top of the haul road
ZF = 2.6        # forecourt, hall, terrace, east walk
ZB = 2.4        # basin floor
ZC = 0.4        # tailrace channel: 2.2 m below the terrace, which a hard push (7 m/s) can just climb
ZL = 3.2        # levee path
ZR = -2.2       # river surface
ZBED = -3.6     # river bed (collision)
DEEP = 0.05     # how far solids stand into the ground

# plan limits
X_W, X_E = -51.5, 67.0
Y_S, Y_N = -37.0, 55.0

# double set
SET_X0, SET_X1 = -24.0, -14.0
SET_TOP = 24.0
RISE, TREAD, STEPS = 0.15, 0.34, 8
LAND_Y0 = SET_TOP - (STEPS - 1) * TREAD             # 21.62, foot of the first flight
LAND_LEN = 8.0
LAND_Y1 = LAND_Y0 - LAND_LEN                        # 13.62
ZLAND = ZP - STEPS * RISE                           # 3.8
SET_FOOT = LAND_Y1 - (STEPS - 1) * TREAD            # 11.24
SET_BANK = geo.prof_apron(ZP - ZF, 0.5, 4.5, 28.0, 2.5, 1.5)                    # half a metre of apron, then 1.9 m of bank
SET_BANK_FOOT = SET_TOP - float(SET_BANK[-1][0])    # about 12.9

# the wall between the fish steps and everything east of it
FW_X0, FW_X1 = -37.0, -36.0

# forecourt south bank and the elbow
FC_S = -8.0
ELBOW_QR = (ZF - ZC) / (1 - np.cos(np.radians(84.0)))
ELBOW_R = 7.0
ELBOW_X0, ELBOW_X1 = -28.9, -21.0                   # the quarter becomes the brick bank between these
ELBOW_END = -20.0
WING_X = -8.0
WING_Y, WING_H = -8.4, 0.42                         # its wall is level to here, this much above the forecourt, then goes down at 30 degrees
SPLAY_X, SPLAY_Y = -7.5, WING_Y - WING_H / np.tan(np.radians(30.0))     # the terrace's corner beside it is cut off along the same slope

# hall
HX0, HX1, HY0, HY1 = -4.0, 44.0, -4.0, 20.0
WALL = 0.6
BAYS = [-1.0 + 6.0 * i for i in range(8)]
PORTALS = [5.0, 17.0, 29.0]
PIPES = [17.0, 29.0]
DOOR_Y0, DOOR_Y1 = -1.2, 4.8
EAVES = 13.0

# terrace and undercroft
TER_S = -10.0
SOFFIT = 2.25
DRAFT_W = 6.0
DRAFT_BANK = geo.prof_bank(ZF - ZC, 30.0, 2.0, 1.2)
DRAFT_FOOT = TER_S - float(DRAFT_BANK[-1][0])
WALK_X0, WALK_X1 = 44.0, 47.0
WALK_GAP = (-0.5, 3.8)

# basin
BX0, BX1 = 10.0, 40.0
BQ_R = (ZP - ZB) / (1 - np.cos(np.radians(84.0)))
PIPE_R = 1.5

# spillway, haul road
SP_X0, SP_X1 = 47.0, 60.0
HR_X0, HR_X1 = 61.0, 67.0

# south side
EMB_CREST = -33.2
EMB = geo.prof_bank(ZL - ZC, 34.0, 2.0, 1.2)
EMB_FOOT = EMB_CREST + float(EMB[-1][0])            # about -27.5
LEVEE_S = -37.0
OUT_LIP_Y = -17.5


def lower_first(a, b):
    return (a, b) if a <= b else (b, a)


def elbow_path():
    """Lip of the elbow and the forecourt bank, from the apron end round to the wing wall; left is the deck."""
    xs = [round(float(x), 5) for x in geo.stations(ELBOW_X0, ELBOW_X1, 84.0, 2.3)]
    return geo.path([(-36.0, ELBOW_END), (-36.0, FC_S, ELBOW_R)] + [(x, FC_S) for x in xs] + [(-15.0, FC_S), (WING_X, FC_S)])

Z_UC = -0.6         # undercroft floor: low enough for 2.4 m of air over its ledges
UC_N = -0.5         # its back wall
UC_S = TER_S + 0.5
UC_W, UC_E = -7.5, 43.5
BALC = (-3.4, 12.0, 4.0, 19.4)
P1, P2, PIT_R = (17.0, 9.0), (29.0, 9.0), 4.8


# haul road and the chute, as heights over y
HAUL = geo.prof_bank(ZP - ZC, 4.84, 12.0, 12.0, step=0.5)
HAUL_N = 46.4
HAUL_S = HAUL_N - float(HAUL[-1][0])                # about -9
CHUTE = geo.prof_bank(ZP - ZC, 18.0, 8.0, 6.0)
CHUTE_N = 47.0
CHUTE_S = CHUTE_N - float(CHUTE[-1][0])             # about 29.4
BUCKET_R, BUCKET_DEG, LIP_H, LIP_Y = 6.0, 30.0, 1.5, 3.8
LIP_Z = ZC + LIP_H
BUCKET = geo.prof_quarter(BUCKET_R, BUCKET_DEG, (LIP_H - BUCKET_R * (1 - np.cos(np.radians(BUCKET_DEG)))) / np.sin(np.radians(BUCKET_DEG)))
BUCKET_S = LIP_Y + float(BUCKET[-1][0])
TRAIN_X0, TRAIN_X1 = 52.0, 52.4                     # training wall between the lane and the bucket
SILL_Y = 43.2                                       # the crest's apron, level with the haul road, ends there: a sill over the chute
PIER_S = 45.5                                   # the pier at the head of the haul road ends there: from it down to the sill road and apron are one
TOW = geo.prof_bank(ZP - ZC, 4.97, 10.0, 10.0, step=0.5)
TOW_N = 33.0
TOW_S = TOW_N - float(TOW[-1][0])                   # about -20.8
TOW_X0, TOW_X1 = X_W, -47.0
POOL_X0, POOL_X1 = -47.0, -42.0
STEP_X0, STEP_X1 = -42.0, FW_X0


def haul_z(y):
    return ZC + float(np.interp(y - HAUL_S, HAUL[:, 0], HAUL[:, 1]))


def chute_z(y):
    return ZC + float(np.interp(y - CHUTE_S, CHUTE[:, 0], CHUTE[:, 1]))


def tow_z(y):
    return ZC + float(np.interp(y - TOW_S, TOW[:, 0], TOW[:, 1]))
