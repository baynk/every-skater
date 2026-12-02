"""Does edges.py see what it is to see? On pictures made here: letters with an edge of their own, with a cloud behind them, with nothing."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import edges  # noqa: E402

FONT = os.path.join(edges.ROOT, "game", "fonts", "DINishCondensed-Medium.ttf")
W, H = 640, 360
WORD = [60.0, 200.0, 190.0, 34.0]
CREAM = (241, 236, 223)


def display(edge=2, cloud=0.0, at=(60, 200), dark=(11, 10, 8), alpha=0.92, rect=None):
    """The display alone, on black and on white."""
    out = []
    for bg in (0, 255):
        im = Image.new("RGB", (W, H), (bg, bg, bg))
        if cloud > 0.0:
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).rectangle([at[0] - 20, at[1] - 10, at[0] + 220, at[1] + 60], fill=int(255 * cloud))
            m = m.filter(ImageFilter.GaussianBlur(24))
            im.paste((5, 4, 4), (0, 0), m)
        if rect:
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).rectangle(rect, fill=int(255 * 0.76))
            im.paste(dark, (0, 0), m)
        f = ImageFont.truetype(FONT, 34)
        if edge > 0:
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).text(at, "Backside 5-0 Grind", font=f, fill=255, stroke_width=edge, stroke_fill=255)
            m = m.point(lambda v: int(v * alpha))
            im.paste(dark, (0, 0), m)
        ImageDraw.Draw(im).text(at, "Backside 5-0 Grind", font=f, fill=CREAM)
        out.append(np.asarray(im))
    return out


def test_an_edge_is_clean():
    b, w = display()
    r = edges.touched(b, w, 1.0, [])
    assert r["letters"] > 1000
    assert r["outside"] == 0 and r["strongest"] == 0.0


def test_thin_small_letters_are_letters():
    """A stroke that is thinner than a pixel is a quarter there: what is round it is its edge, and nothing outside."""
    out = []
    for p in display():
        out.append(np.asarray(Image.fromarray(p).resize((W * 3 // 8, H * 3 // 8), Image.BOX)))
    r = edges.touched(out[0], out[1], 3 / 8, [])
    assert r["outside"] == 0, r


def test_a_cloud_is_seen():
    b, w = display(cloud=0.5)
    r = edges.touched(b, w, 1.0, [])
    assert r["outside"] > 5000 and r["strongest"] > 0.2
    b, w = display(cloud=0.03)
    assert edges.touched(b, w, 1.0, [])["outside"] > 1000, "a thin one too"


def test_a_wide_edge_is_seen():
    b, w = display(edge=7)
    assert edges.touched(b, w, 1.0, [])["outside"] > 100
    b, w = display(edge=5)
    assert edges.touched(b, w, 1.0, [])["outside"] > 100, "five pixels are too many"


def test_large_letters_have_wider_edges_and_only_they():
    b, w = display(edge=5)
    whole = [[0, 0, W, H]]
    assert edges.touched(b, w, 1.0, [], whole)["outside"] == 0, "five round large ones are two of shadow and three of edge"
    b, w = display(edge=9)
    assert edges.touched(b, w, 1.0, [], whole)["outside"] > 100, "nine are too many for them too"
    b, w = display(edge=5)
    assert edges.touched(b, w, 1.0, [], [[0, 0, 4, 4]])["outside"] > 100, "nor where there are none"


def test_a_plate_is_allowed_where_it_is_told_and_only_there():
    b, w = display(rect=[300, 100, 340, 130])
    assert edges.touched(b, w, 1.0, [])["outside"] > 900
    assert edges.touched(b, w, 1.0, [[299, 99, 43, 33]])["outside"] == 0


def test_the_inside_of_a_key_is_part_of_it():
    out = []
    for p in display(rect=[300, 100, 340, 130]):
        im = Image.fromarray(p)
        ImageDraw.Draw(im).rectangle([299, 99, 341, 131], outline=(160, 158, 150), width=2)
        out.append(np.asarray(im))
    assert edges.touched(out[0], out[1], 1.0, [])["outside"] == 0


def test_contrast_is_that_of_letters_and_their_edge():
    b, w = display()
    m = edges.masks(b, w)
    for p in (b, w):
        assert edges.word(p, m, WORD, 1.0) > 8.0
    b, w = display(edge=0)
    m = edges.masks(b, w)
    assert edges.word(w, m, WORD, 1.0) < 1.5, "cream on white"
    assert edges.word(b, m, WORD, 1.0) > 10.0, "cream on black"
    b, w = display(alpha=0.45)
    assert edges.word(w, edges.masks(b, w), WORD, 1.0) < 4.5, "an edge that is half there"


def test_contrast_is_found_in_small_pictures_too():
    b, w = [np.asarray(Image.fromarray(p).resize((W * 2 // 3, H * 2 // 3), Image.LANCZOS)) for p in display()]
    m = edges.masks(b, w)
    assert edges.word(w, m, [v * 2 / 3 for v in WORD], 2 / 3) > 4.5
    assert edges.word(w, m, [400.0, 20.0, 100.0, 30.0], 1.0) is None, "there is nothing"


def test_how_much_darker_a_third_is():
    bare = np.full((H, W, 3), 200, np.uint8)
    r = edges.darker(bare, bare)
    assert r == 0.0
    p = bare.copy()
    p[:, :W // 3] = 180
    assert abs(edges.darker(bare, p) - 0.1) < 1e-6
    p[:, W // 3:] = 0
    assert abs(edges.darker(bare, p) - 0.1) < 1e-6, "of the left third only"
    p = bare.copy()
    p[:] = 220
    assert edges.darker(bare, p) < 0.0, "brighter"
