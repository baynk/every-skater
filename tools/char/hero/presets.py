"""Who the characters are. Body sliders are MakeHuman's (0..1)."""
PRESETS = {
    # Athletic-slim man of about 22, 1.79 m.
    "hero": dict(
        stature=1.79,
        macro=dict(gender=1.0, age=0.49, muscle=0.56, weight=0.36, proportions=0.62),
        race=dict(asian=0.0, caucasian=0.35, african=0.65),
        targets={},
        tshirt=dict(nw=.180, ndf=.086, ndb=.024),
        denim=dict(mid="#4a5a75", light="#a4aebb", dark="#222b3d", thread="#9c7a4c", wash=.40, crumple=.15, dirt=.5, knee_top=-.40, knee_bot=-.83),
        jersey=dict(colour="#c9bfa9", fade=.10, crumple=.12, dirt=.15),
        hat=dict(scan="assets_src/characters/objaverse/beanie_grey_arkify/beanie_grey_arkify.glb", light="work/hero/beanie30k.npz", unit=.001, origin=(.005, .037, .0206), rz=180, rx=-14, scale=1.03, pos=(-.004, -.050, 1.700), cy=.0, clear=.0035, label=((-.029, .085, .034), (.029, .2, .069)), label_rgb=(.018, .018, .019),
                 tab=dict(text="TAILRACE", size=(.044, .0165), cloth="#d3cbb9", ink="#2b2a29")),
        head=dict(avatar="Male_Adult_04", scale=.975, offset=(0, .008, 0), skull=(1.04, 1.0, 1.0), crop=.004, hair_lum=.14, neck_top=.105, neck_bot=.165, nape=.068,
                  # where the lashes of the left upper lid grow, inner corner to outer, mm from the eye's centre (right is the mirror image)
                  lash=((-13.2, -16.1, -.9), (-8.8, -18.9, 1.3), (-4.7, -20.1, 3.8), (1.4, -21.1, 4.7), (6.4, -20.6, 4.6), (10.6, -18.0, 3.2), (15.3, -13.2, .2))),
    ),
}

# The same recipe into another folder, to prove the build script reruns: tools/char/build_hero.sh check work/hero/check/check.glb
PRESETS["check"] = PRESETS["hero"]
