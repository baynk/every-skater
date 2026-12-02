#!/usr/bin/env python3
"""Ten routes that all begin where the two-minute run of the menus begins (Headworks), each another way through the place: writes routes_ten.json.
A goal: "Name" | "Name kind" | "Name kind secs" with by (seconds) and worth. Kept as a program because it is easier to read than the list.
"""
import json
import os

KINDS = ("air", "grind", "wall", "manual")


def goal(text, by, worth=1.0, **more):
    g = {}
    if isinstance(text, (list, tuple)):
        g["pos"] = list(text)
        g["r"] = more.pop("r", 4.0)
    elif text.startswith("@"):
        g["zone"] = text[1:]
        g["r"] = more.pop("r", 1)
    else:
        w = text.split(" ")
        if len(w) > 2 and w[-2] in KINDS:
            g["secs"] = float(w.pop())
        if w[-1] in KINDS:
            g["kind"] = w.pop()
        g["spot"] = " ".join(w)
    g["by"] = by
    if worth != 1.0:
        g["worth"] = worth
    g.update(more)
    return g


DOOR = [-7.0, 2.6, 0.0]                      # the hall's west door
R = {
    # the film (rounds/02/director/film_plan.md)
    "film": [goal("Rake Kerb grind", 4), goal("gap Off the Slip", 9, 1.8), goal("Basin East Wall air 1.45", 13.5, 2.2, give_up=4), goal("Basin South-east Corner air 1.3", 19, 1.6, give_up=4), goal("Overflow Sill", 25, 1.6, give_up=5), goal("Walk Ledge North grind 4.5", 36, 2.8),
             goal("@Turbine hall", 42), goal("Pit Two air 1.2", 47, 1.6), goal("Number Three", 51), goal("Pit One air 1.2", 55, 1.6), goal("Marble One grind 1.5", 60, 1.3), goal(DOOR, 63), goal("The Mosaic", 67), goal("Gable Quarter air 1.3", 74, 1.8), goal("gap Off the Forecourt", 81, 1.4),
             goal("The Elbow air 1.3", 87, 1.8), goal("Pipe Bridge grind", 93), goal("The Weir", 99), goal("Viaduct Pier Three air 1.1", 104, 1.4), goal("Outfall East Wall air 1.4", 117.5, 2.8, not_before=112)],
    # ... with another end: back west along the river, Pier One, and the Landing Stage with the river behind it
    "film2": [goal("Rake Kerb grind", 4), goal("gap Off the Slip", 9, 1.8), goal("Basin East Wall air 1.45", 13.5, 2.2, give_up=4), goal("Basin South-east Corner air 1.3", 19, 1.6, give_up=4), goal("Overflow Sill", 25, 1.6, give_up=5), goal("Walk Ledge North grind 4.5", 36, 2.8),
              goal("@Turbine hall", 42), goal("Pit Two air 1.2", 47, 1.6), goal("Number Three", 51), goal("Pit One air 1.2", 55, 1.6), goal("Marble One grind 1.5", 60, 1.3), goal(DOOR, 63), goal("The Mosaic", 67), goal("Gable Quarter air 1.5", 74, 2.0), goal("gap Off the Forecourt", 81, 1.4),
              goal("Pipe Bridge grind", 87), goal("The Weir", 93), goal("Viaduct Pier Two air 1.2", 99, 1.4), goal("Viaduct Pier One air 1.5", 107, 2.0), goal("Landing Stage air 1.6", 117.5, 3.0, not_before=112)],
    # the pools, then down through the hall to the river
    "pools": [goal("Rake Kerb grind", 4), goal("gap Over the Pool", 10, 1.5), goal("Gauge Pool air", 15, 1.3), goal("gap Basin Hip Transfer", 23, 1.5), goal("Basin North-east Corner air 1.2", 28, 1.5),
              goal("Basin East Wall air 1.3", 34, 1.8), goal("Gate Pier air 1.2", 40, 1.5), goal("Intake Nose", 46), goal([29.0, 2.4, -25.5], 51, r=4.0), goal("The Headrace", 56, 1.3), goal("Pit Two air 1.2", 63, 1.6), goal("Pit One air 1.2", 69, 1.6),
              goal("Number Three", 75), goal("Marble One grind", 80), goal("gap Off the Terrace", 89, 1.3), goal("The Weir", 96), goal("Viaduct Pier Two air 1.1", 101, 1.4), goal("The Elbow air 1.3", 111, 1.8), goal("Viaduct Pier One air 1.2", 118, 2.2, not_before=112)],
    # handrails and steps, the forecourt, the hall, ledges to the river
    "stairs": [goal("Planter One grind", 4), goal("Upper Handrail grind", 10, 1.4), goal("Lower Handrail grind", 14, 1.4), goal("The Mosaic", 20), goal("Bus Rail grind", 26), goal("Transformer Pads", 31), goal("Gable Quarter air 1.2", 40, 1.6), goal(DOOR, 46),
               goal("Marble One grind 1.5", 52, 1.2), goal("Crane Rail grind", 58), goal("Pit Two air 1.2", 64, 1.5), goal("Terrace Ledge Two grind", 73), goal("Middle Draft Hubba East grind", 79, 1.3), goal("The Weir", 85), goal("Viaduct Pier Three air 1.1", 91, 1.3),
               goal("Outfall Corner air 1.2", 101, 1.5), goal("River Parapet 2 grind 3", 117, 2.4, not_before=108)],
    # what is long: ledges and walls that go on
    "long": [goal("Guide Wall grind 2.5", 8, 1.6), goal("Basin Hubba South grind", 14), goal("Basin East Wall air 1.2", 20, 1.4), goal("Overflow Sill", 26, 1.4), goal("Walk Ledge North grind 4", 37, 2.5), goal("Walk Ledge South grind 2", 46, 1.6), goal("East Wing Wall grind", 50),
             goal("Viaduct Pier Four air 1.1", 57, 1.3), goal("Landing Parapet grind 2", 67, 1.5), goal("Outfall East Wall air 1.2", 76, 1.5), goal("Outfall South Wall air", 82), goal("River Parapet 1 grind 3", 93, 1.8), goal("River Parapet 3 grind 3", 104, 1.5), goal("River Parapet 4 grind 3", 117, 2.2, not_before=108)],
    # west: the long wall over the forecourt, the Elbow, and back
    "west": [goal("West Bench grind", 5), goal("Plaza Parapet grind 2.5", 13, 1.8), goal("Retaining Wall Ledge grind 2", 24, 1.6), goal("The Elbow air 1.2", 33, 1.6), goal("Forecourt Bank West", 39), goal("Pallets", 46), goal("Bus Rail grind", 51), goal("The Mosaic", 56),
             goal("gap Off the Forecourt", 64, 1.5), goal("Pipe Bridge grind", 70), goal("Viaduct Pier One air 1.3", 76, 1.6), goal("Landing Stage air 1.2", 84, 1.8), goal("Levee Bank Five", 92), goal("River Parapet 5 grind 3", 102, 1.6), goal("Viaduct Pier Two air 1.2", 117, 2.2, not_before=110)],
    # the fish ladder: the long rail down, the steps of pools, and the piers
    "eel": [goal("Screens Quarter air", 8, 1.3), goal("Eel Rail grind 4", 18, 2.5), goal("Fish Steps Six", 26), goal("Landing Stage air 1.2", 34, 1.6), goal("Viaduct Pier One air 1.2", 41, 1.5), goal("Pipe Bridge grind", 46), goal("The Weir", 52), goal("Viaduct Pier Three air 1.2", 58, 1.5),
            goal("Baffle 5", 63), goal("East Draft Bank", 70), goal("Terrace Ledge Three grind", 76), goal("Marble Two grind", 84), goal("Pit Two air 1.2", 91, 1.5), goal("Number Three", 96), goal("Pit One air 1.2", 102, 1.6), goal("The Headrace air 1.3", 117, 2.4, not_before=108)],
    # the hall, for a long time
    "hall": [goal("West Tree Planter grind", 6), goal("East Hubba grind 1.5", 13, 1.5), goal("Gable Quarter air 1.2", 23, 1.5), goal(DOOR, 29), goal("Marble One grind 1.5", 35, 1.2), goal("Number Three", 41), goal("Pit Two air 1.3", 47, 1.6), goal("Generator Plinth", 54), goal("Bus Gallery", 61),
             goal("The Headrace air 1.3", 67, 1.8), goal("Pit One air 1.2", 73, 1.5), goal("Crane Rail grind", 80), goal("Marble Two grind 1.5", 87, 1.2), goal("Walk Ledge South grind 2", 95, 1.6), goal("East Draft Hubba East grind", 102, 1.3), goal("Viaduct Pier Three air 1.2", 109, 1.5), goal("Viaduct Pier Four air 1.3", 117, 2.2, not_before=111)],
    # what is far down: the Slip, the Sill, the bucket, the terrace
    "drops": [goal("gap Off the Slip", 9, 1.8), goal("Basin East Wall air 1.4", 14, 2.0), goal("Basin South-east Corner air 1.3", 20, 1.6), goal("gap Off the Sill", 32, 1.8), goal("gap Flip Gap", 40, 1.6), goal("Outfall East Wall air 1.2", 47, 1.6), goal("gap Outfall Hip Transfer", 54, 1.5),
              goal("Viaduct Pier Four air 1.2", 62, 1.5), goal("East Draft Bank", 69), goal("Terrace Ledge Four grind 2", 75, 1.4), goal("gap Off the Terrace", 84, 1.5), goal("Viaduct Pier Three air 1.1", 90, 1.3), goal("gap Over the Weir", 96, 1.3), goal("Pipe Bridge grind", 102), goal("The Elbow air 1.4", 117, 2.4, not_before=110)],
    # the crest, the haul road, the outfall
    "haul": [goal("Gauge Rail grind", 5), goal("Basin Hubba North grind", 11), goal("Basin North-east Corner air 1.2", 18, 1.5), goal("Overflow Sill", 26, 1.4), goal("Sluice Gates wall", 33, 1.6), goal("Training Wall grind 2.5", 42, 2.0), goal("Lane Ledge grind", 48), goal("Landing Ledge grind 1.5", 54, 1.2),
             goal("Outfall Corner air 1.2", 63, 1.5), goal("Road Barriers", 72), goal("Landing Parapet grind 2", 79, 1.4), goal("Outfall North Wall air 1.2", 87, 1.6), goal("Outfall South Wall air 1.1", 94, 1.4), goal("Baffle 2", 101), goal("Viaduct Pier Four air 1.2", 106, 1.5), goal("Outfall East Wall air 1.4", 117, 2.4, not_before=110)],
    # down to the river and along it, pier after pier
    "river": [goal("The Weighbridge manual", 6), goal("Corner Parapet grind", 11), goal("East Brick Bank", 16), goal("Transformer Pads", 23), goal("Forecourt Bank East", 29), goal("The Elbow air 1.3", 36, 1.6), goal("Viaduct Pier One air 1.2", 43, 1.6), goal("Pipe Bridge grind", 48), goal("Viaduct Pier Two air 1.2", 54, 1.6),
              goal("The Weir", 59), goal("Viaduct Pier Three air 1.2", 65, 1.6), goal("Baffle 4", 69), goal("Viaduct Pier Four air 1.2", 75, 1.6), goal("Outfall Corner air 1.2", 83, 1.5), goal("Levee Bank One", 90), goal("River Parapet 2 grind 2.5", 99, 1.6), goal("Landing Stage air 1.4", 117.5, 2.6, not_before=110)],
    # under the hall: the basin's far side, the pipes, the undercroft
    "under": [goal("Planter Two grind", 8), goal("The Slip", 13), goal("Basin North Wall air 1.1", 20, 1.4), goal("Gate Pier air 1.2", 26, 1.5), goal("West Mouth", 33), goal([17.5, 2.4, -25.5], 37, r=4.0), goal("Pit One air 1.2", 44, 1.5), goal("Pit One Spout", 50), goal("Crane Rail grind", 56),
              goal("Walk Ledge South grind 2", 64, 1.6), goal("Undercroft Ledge East grind", 74, 1.4), goal("Undercroft Ledge West grind", 80, 1.4), goal("Stoplogs", 86), goal("West Draft Bank", 93), goal("Terrace Ledge One grind", 98), goal("gap Off the Terrace", 106, 1.4), goal("Viaduct Pier Two air 1.3", 117, 2.4, not_before=110)],
}

# for the critic's pairs of round 2: what skilled players' clips of the other games show, from different starts
R2 = {
    # steps and hubbas, the forecourt on two wheels, up the gable, the hall, out of the spout, the undercroft and into the sun
    "stairs2": ("Head of the steps", [goal("gap Upper Eight", 3.5, 1.5), goal("Lower Handrail grind", 8, 1.4), goal("The Mosaic", 13, 1.2), goal("Transformer Pads manual", 19, 1.4), goal("Bus Rail grind", 25, 1.2), goal("Gable Quarter air 1.4", 33, 2.2), goal(DOOR, 39), goal("Marble One grind 1.5", 44, 1.4),
                                      goal("Pit One air 1.2", 50, 1.6), goal("The Headrace air 1.3", 57, 1.8), goal("Pit Two air 1.3", 63, 1.8), goal("gap Spout Gap", 70, 2.0), goal("@Undercroft", 77, 1.2, r=1), goal("Undercroft Ledge West grind", 82, 1.3), goal("West Draft Hubba West grind", 89, 1.5),
                                      goal("Viaduct Pier Two air 1.2", 96, 1.5), goal("Pipe Bridge grind", 102, 1.2), goal("The Elbow air 1.4", 110, 2.0), goal("Viaduct Pier One air 1.5", 117.5, 2.8, not_before=112)]),
    # indoors first: rail and hubba off the balcony, the pits with a hand on the board, the spout, out to the river, the long rail of the parapet
    "balcony2": ("Control balcony", [goal("Balcony Handrail grind", 4.5, 1.4), goal("Marble One grind 1.5", 11, 1.4), goal("Number Three manual", 16, 1.2), goal("Pit Two air 1.3", 22, 2.0), goal("Generator Plinth", 28), goal("The Headrace air 1.4", 35, 2.0), goal("Pit One air 1.3", 41, 1.8), goal("gap Spout Gap", 48, 2.0),
                                     goal("Undercroft Ledge East grind", 55, 1.3), goal("Middle Draft Hubba West grind", 62, 1.5), goal("The Weir", 68), goal("Viaduct Pier Three air 1.3", 74, 1.6), goal("Viaduct Pier Four air 1.3", 81, 1.6), goal("Outfall East Wall air 1.4", 88, 2.0), goal("gap Outfall Hip Transfer", 94, 1.6),
                                     goal("Landing Parapet grind 2", 102, 1.6), goal("Outfall South Wall air 1.2", 109, 1.5), goal("River Parapet 2 grind 3", 117.5, 2.4, not_before=110)]),
    # the basin as a bowl, with the bent wall first; then the long way down the spillway
    "bowl2": ("The Wave", [goal("Gauge Rail grind", 6, 1.2), goal("Guide Wall grind 3", 14, 2.2), goal("Basin East Wall air 1.45", 20, 2.2), goal("Gate Pier air 1.3", 25, 1.8), goal("Basin North-east Corner air 1.3", 31, 1.8), goal("gap Basin Hip Transfer", 37, 1.8), goal("Basin South-east Corner air 1.3", 43, 1.8), goal("Sluice Gates wall", 50, 1.8),
                           goal("Training Wall grind 3", 58, 2.2), goal("gap Flip Gap", 65, 1.8), goal("Outfall Corner air 1.3", 72, 1.8), goal("Viaduct Pier Four air 1.3", 79, 1.6), goal("East Draft Hubba West grind", 86, 1.5), goal("Crane Rail grind", 93, 1.2), goal("Pit One air 1.2", 99, 1.5), goal("Walk Ledge South grind 2", 107, 1.6), goal("gap Off the Terrace", 117, 2.2, not_before=110)]),
}

# ten from ten different starts of the title (Nov 27: main lets a two-minute run begin at any of them), with half as many goals: what is between them is for the
# judge to say (pairs of round 2: rolling to the next goal past everything that lies there is what was lost)
def far(text, by, worth=1.4, **more):
    more.setdefault("give_up", 5)
    return goal(text, by, worth, **more)


STARTS = {
    "s_headworks": ("Headworks", [far("gap Off the Slip", 8), far("Basin East Wall air 1.4", 13, 1.8, give_up=3), far("gap Off the Sill", 29, 1.6), far("gap Flip Gap", 36), far("@Turbine hall", 46, 1.2), far("Pit Two air 1.2", 52), far("gap Spout Gap", 62), far("The Mosaic", 70, 1.2),
                                  far("Gable Quarter air 1.2", 77, 1.6), far("gap Off the Forecourt", 83), far("The Elbow air 1.3", 91, 1.8), far("Pipe Bridge grind", 98, 1.2), far("Viaduct Pier Three air 1.2", 107), far("Outfall East Wall air 1.3", 117, 2.4, not_before=110)]),
    "s_steps": ("Head of the steps", [far("gap Upper Eight", 3.5, 1.5), far("Lower Handrail grind", 8), far("Bus Rail grind", 17), far("Gable Quarter air 1.2", 26, 1.6), far("@Turbine hall", 35, 1.2), far("Pit Two air 1.2", 46, 1.6), far("gap Spout Gap", 56), far("gap Off the Terrace", 66),
                                      far("Viaduct Pier Two air 1.2", 74), far("The Elbow air 1.3", 86, 1.8), far("Viaduct Pier One air 1.3", 95, 1.6), far("The Weir", 104, 1.2), far("Viaduct Pier Three air 1.3", 117, 2.2, not_before=110)]),
    "s_wave": ("The Wave", [far("Gauge Pool air", 8), far("gap Over the Pool", 14, 1.5), far("gap Basin Hip Transfer", 24), far("Basin East Wall air 1.3", 32, 1.8), far("Gate Pier air 1.2", 38), far("Overflow Sill", 48, 1.2), far("Walk Ledge North grind", 56), far("@Turbine hall", 66, 1.2),
                            far("Pit One air 1.2", 74, 1.6), far("gap Off the Terrace", 88), far("Viaduct Pier Two air 1.2", 97), far("Pipe Bridge grind", 104, 1.2), far("The Elbow air 1.3", 117, 2.2, not_before=109)]),
    "s_rim": ("Basin rim", [far("gap Basin Hip Transfer", 7, 1.5), far("Basin North-east Corner air 1.2", 13), far("Basin East Wall air 1.4", 19, 1.8), far("Intake Nose", 28, 1.2), far("Pit One air 1.2", 42, 1.6), far("Number Three", 50, 1.2), far("Pit Two air 1.2", 56, 1.6), far("Marble One grind", 64, 1.2),
                            far("Gable Quarter air 1.2", 78, 1.6), far("Bus Rail grind", 86), far("gap Off the Forecourt", 93), far("The Elbow air 1.3", 102, 1.8), far("Viaduct Pier One air 1.3", 117, 2.2, not_before=109)]),
    "s_door": ("West door", [far("Marble One grind", 6), far("Pit Two air 1.2", 14, 1.6), far("The Headrace air 1.2", 24, 1.6), far("Pit One air 1.2", 32, 1.6), far("gap Spout Gap", 40), far("Crane Rail grind", 48, 1.2), far("Walk Ledge South grind", 60), far("East Draft Hubba East grind", 70, 1.2),
                             far("Viaduct Pier Three air 1.2", 80), far("Viaduct Pier Four air 1.2", 90), far("gap Outfall Hip Transfer", 102, 1.6), far("Outfall East Wall air 1.3", 117, 2.4, not_before=110)]),
    "s_crest": ("Crest", [far("Sluice Gates wall", 6, 1.6), far("gap Off the Sill", 10, 1.6), far("gap Flip Gap", 17), far("Outfall East Wall air 1.2", 25, 1.6), far("gap Outfall Hip Transfer", 33), far("Viaduct Pier Four air 1.2", 43), far("Baffle 4", 50, 1.0), far("gap Over the Weir", 60),
                          far("Pipe Bridge grind", 70, 1.2), far("The Elbow air 1.4", 80, 1.8), far("Forecourt Bank West", 90, 1.2), far("Bus Rail grind", 98), far("Gable Quarter air 1.2", 117, 2.2, not_before=108)]),
    "s_ladder": ("Head of the fish ladder", [far("Eel Rail grind 1.5", 8, 2.0), far("Fish Steps Six", 18, 1.0), far("Landing Stage air 1.2", 28, 1.6), far("Viaduct Pier One air 1.2", 38, 1.6), far("The Elbow air 1.3", 48, 1.8), far("Forecourt Bank West", 57, 1.0), far("The Mosaic", 64, 1.2),
                                             far("Transformer Pads", 70, 1.2), far("Gable Quarter air 1.2", 78, 1.6), far("@Turbine hall", 87, 1.2), far("Pit One air 1.2", 96, 1.6), far("gap Spout Gap", 105), far("gap Off the Terrace", 117, 2.2, not_before=109)]),
    "s_balcony": ("Control balcony", [far("Balcony Handrail grind", 4.5), far("Pit Two air 1.3", 12, 1.8), far("The Headrace air 1.3", 22, 1.8), far("Pit One air 1.3", 30, 1.8), far("gap Spout Gap", 38, 1.6), far("Undercroft Ledge East grind", 50, 1.2), far("Middle Draft Hubba West grind", 58, 1.2),
                                      far("Viaduct Pier Three air 1.3", 68, 1.6), far("Viaduct Pier Four air 1.3", 77, 1.6), far("Outfall Corner air 1.2", 87, 1.5), far("gap Outfall Hip Transfer", 95), far("Landing Parapet grind", 104, 1.2), far("Outfall South Wall air 1.2", 117, 2.2, not_before=109)]),
    "s_outfall": ("Outfall", [far("Outfall East Wall air 1.2", 8, 1.6), far("gap Outfall Hip Transfer", 16), far("Viaduct Pier Four air 1.2", 26, 1.6), far("Viaduct Pier Three air 1.2", 35, 1.6), far("gap Over the Weir", 43), far("Viaduct Pier Two air 1.2", 50), far("Pipe Bridge grind", 57, 1.2),
                              far("The Elbow air 1.4", 66, 1.8), far("Viaduct Pier One air 1.3", 75, 1.6), far("Landing Stage air 1.2", 85, 1.6), far("River Parapet 2 grind", 98, 1.4), far("Levee Bank Three", 106, 1.0), far("Viaduct Pier Two air 1.3", 117, 2.2, not_before=110)]),
    "s_undercroft": ("Undercroft", [far("Undercroft Ledge East grind", 6), far("Stoplogs", 14, 1.0), far("West Draft Bank", 22, 1.0), far("Terrace Ledge One grind", 29, 1.2), far("@Turbine hall", 37, 1.2), far("Pit Two air 1.2", 43, 1.6), far("Pit One air 1.2", 52, 1.6), far("West Mouth", 61, 1.0),
                                    far("Basin North Wall air 1.1", 70), far("Gate Pier air 1.2", 77, 1.5), far("Basin East Wall air 1.3", 84, 1.8), far("Walk Ledge North grind", 98, 1.4), far("gap Off the Sill", 110, 1.6), far("Training Wall grind", 117, 1.6, not_before=109)]),
    "s_towpath": ("Foot of the towpath", [far("Landing Stage air 1.2", 8, 1.6), far("Viaduct Pier One air 1.3", 17, 1.6), far("The Elbow air 1.3", 27, 1.8), far("Forecourt Bank West", 36, 1.0), far("Bus Rail grind", 44), far("The Mosaic", 50, 1.2), far("Gable Quarter air 1.2", 58, 1.6), far("@Turbine hall", 67, 1.2),
                                          far("Pit Two air 1.2", 75, 1.6), far("gap Spout Gap", 84), far("Crane Rail grind", 92, 1.2), far("gap Off the Terrace", 102), far("Viaduct Pier Two air 1.3", 117, 2.2, not_before=109)]),
    "s_levee": ("Levee path", [far("Outfall South Wall air", 8), far("Outfall Corner air 1.1", 15), far("gap Outfall Hip Transfer", 23), far("Landing Parapet grind", 34, 1.2), far("Viaduct Pier Four air 1.2", 46, 1.6), far("East Draft Hubba East grind", 56, 1.2), far("@Turbine hall", 66, 1.2), far("Pit One air 1.2", 74, 1.6),
                               far("gap Spout Gap", 83), far("gap Off the Terrace", 94), far("Viaduct Pier Three air 1.2", 103), far("Outfall East Wall air 1.3", 117, 2.2, not_before=110)]),
}

if __name__ == "__main__":
    json.dump([{"name": n, "start": st, "goals": g} for n, (st, g) in R2.items()], open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "routes_r2.json"), "w"), indent=1)
    json.dump([{"name": n, "start": st, "goals": g} for n, (st, g) in STARTS.items()], open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "routes_starts.json"), "w"), indent=1)
    out = [{"name": n, "start": "Headworks", "goals": g} for n, g in R.items()]
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "routes_ten.json")
    json.dump(out, open(p, "w"), indent=1)
    print("%d routes in %s" % (len(out), p))
