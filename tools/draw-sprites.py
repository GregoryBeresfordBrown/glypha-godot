#!/usr/bin/env python3
"""Draws everything that moves in the new look: the rider on the bird, the
three beasts, the egg, the eye and the hand, as pictures eight times the size
of the original's.

Like the hall (draw-hall.py) it is all drawn here, as SVG, and turned into PNG
files by a browser. Every pose is the original's: the same size, the head, the
lance and the feet in the same place, so that what is seen is what the rules
play with. Lengths below are in the original's pixels, in a frame facing right;
the frames facing left are the same ones turned round.

    PYTHONPATH=~/.claude-tools/playwright/lib/python3.9/site-packages \\
        python3 tools/draw-sprites.py [folder for the PNG files] [picture ...]

Without a folder the pictures go to assets/hall. The picture "preview" shows
every frame on stone, to look at; it is only drawn when asked for by name.

A sheet holds its frames one under the other, each in a cell with MARGIN
pixels of room all round (game/hall_sprites.gd knows the same numbers).
"""

import json
import math
import os
import random
import sys

FINE = 8  # how many pixels of picture for one of the original's
MARGIN = 4  # room round every frame, in the original's pixels

OUT = "#15111b"  # the outline of nearly everything
IVORY = "#f3ead2"
STEEL = ("#ffffff", "#aebccf")
GOLD = "#e3b44c"

GRADIENTS = {}


def grad(top, bottom):
    """A fill that goes from one colour at the top of a shape to another at its bottom."""
    key = (top, bottom)
    if key not in GRADIENTS:
        GRADIENTS[key] = f"g{len(GRADIENTS)}"
    return f"url(#{GRADIENTS[key]})"


def smooth(points, closed=True):
    """A path through the points, rounded. A point with a third value is a sharp corner."""
    n = len(points)
    at = [(p[0], p[1]) for p in points]
    sharp = [len(p) > 2 for p in points]

    def lean(i):
        if sharp[i]:
            return (0.0, 0.0)
        if closed:
            a, b = at[(i - 1) % n], at[(i + 1) % n]
        else:
            a, b = at[max(i - 1, 0)], at[min(i + 1, n - 1)]
        return ((b[0] - a[0]) / 6.0, (b[1] - a[1]) / 6.0)

    d = [f"M{at[0][0]:.2f} {at[0][1]:.2f}"]
    for i in range(n if closed else n - 1):
        j = (i + 1) % n
        a, b = lean(i), lean(j)
        d.append(f"C{at[i][0] + a[0]:.2f} {at[i][1] + a[1]:.2f} {at[j][0] - b[0]:.2f} {at[j][1] - b[1]:.2f} "
                 f"{at[j][0]:.2f} {at[j][1]:.2f}")
    if closed:
        d.append("Z")
    return "".join(d)


def shape(points, fill, line=OUT, wide=0.7, more=""):
    return (f'<path d="{smooth(points)}" fill="{fill}" stroke="{line}" stroke-width="{wide}" '
            f'stroke-linejoin="round" {more}/>')


def stroke(points, colour, wide, more=""):
    return (f'<path d="{smooth(points, False)}" fill="none" stroke="{colour}" stroke-width="{wide:.2f}" '
            f'stroke-linecap="round" stroke-linejoin="round" {more}/>')


def limb(points, wide, colour, line=OUT, edge=0.65):
    """A thick line with an outline: an arm, a leg, a shaft."""
    return stroke(points, line, wide + 2 * edge) + stroke(points, colour, wide)


def dot(x, y, r, fill, line=None, wide=0.5):
    edge = f' stroke="{line}" stroke-width="{wide}"' if line else ""
    return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r:.2f}" fill="{fill}"{edge}/>'


def oval(x, y, rx, ry, fill, line=None, wide=0.5, more=""):
    edge = f' stroke="{line}" stroke-width="{wide}"' if line else ""
    return f'<ellipse cx="{x:.2f}" cy="{y:.2f}" rx="{rx:.2f}" ry="{ry:.2f}" fill="{fill}"{edge} {more}/>'


def group(inside, move="", more=""):
    transform = f' transform="{move}"' if move else ""
    return f"<g{transform} {more}>{inside}</g>"


def blade(tip, y, long, half, towards):
    """A spearhead whose tip is at `tip`, pointing right (towards 1) or left (-1)."""
    back = tip - towards * long
    belly = tip - towards * long * 0.62
    return shape([(tip, y, 1), (belly, y - half), (back, y, 1), (belly, y + half)], grad(*STEEL), OUT, 0.5)


# ---- The wing all the fliers share ----

def wing(long, wide, colours, line, feathers=5):
    """A wing lying level, its shoulder at 0,0 and its tip `long` to the left."""
    top, bottom, quill = colours
    points = [(1.2, -wide * 0.2), (-long * 0.3, -wide * 0.52), (-long * 0.66, -wide * 0.56),
              (-long, -wide * 0.36, 1)]
    # The trailing edge: feather tips with notches between them, back to the shoulder.
    for i in range(1, feathers):
        along = 1.0 - i / (feathers + 0.6)
        down = -wide * 0.36 + wide * 0.98 * (i / feathers) ** 0.8
        points.append((-long * (along - 0.01), down - wide * 0.13))
        points.append((-long * (along + 0.06), down + wide * 0.05, 1))
    points += [(-long * 0.3, wide * 0.6), (-long * 0.06, wide * 0.42), (1.6, wide * 0.16)]
    out = [shape(points, grad(top, bottom), line, 0.6)]
    # The quills, from near the shoulder out to each notch.
    for i in range(feathers):
        part = (i + 0.5) / feathers
        out.append(stroke([(-long * 0.14, wide * (-0.16 + 0.34 * part)),
                           (-long * (0.9 - 0.42 * part), wide * (-0.3 + 0.78 * part))], quill, 0.32,
                          'opacity="0.75"'))
    # The small feathers over the shoulder.
    out.append(shape([(1.0, -wide * 0.18), (-long * 0.24, -wide * 0.44), (-long * 0.44, -wide * 0.3),
                      (-long * 0.3, wide * 0.08), (-long * 0.08, wide * 0.2)], top, line, 0.35, 'opacity="0.9"'))
    return "".join(out)


# ---- The rider on the bird ----

BIRD = ("#ffffff", "#848a98")
BIRD_WING = ("#c3c6ff", "#6468dc", "#2c3596")
BIRD_WING_LINE = "#1c2668"
BEAK = "#f47216"
MASK = "#a3161b"
LEG = "#ee7418"
SKIN = "#f6cda4"
HAIR = ("#a8662a", "#6f3d14")
TUNIC = ("#ecb650", "#b27a22")
BOOT = "#6b3f1a"
BLANKET = "#1b2573"
LANCE_Y = 17.6


def bird_body():
    out = []
    # The tail's feathers, then the body and the neck in one piece.
    out.append(shape([(0.3, 26.4, 1), (5.0, 24.6), (9.0, 27.6), (4.4, 28.0)], "#b9bfcb", OUT, 0.5))
    out.append(shape([(0.2, 23.4, 1), (5.0, 22.6), (9.0, 25.6), (4.0, 25.6)], "#dfe3ea", OUT, 0.5))
    out.append(shape([(0.8, 20.2, 1), (6.0, 22.6), (12.0, 24.8), (19.0, 25.0), (24.2, 24.0), (26.6, 20.4),
                      (28.7, 15.7), (31.6, 11.4), (35.6, 13.8), (33.7, 17.6), (32.4, 21.5), (31.7, 25.5),
                      (30.4, 29.6), (27.0, 33.0), (21.0, 35.2), (13.0, 35.4), (7.0, 33.3), (3.6, 29.2),
                      (3.0, 24.6)], grad(*BIRD)))
    # The shade under the belly and up the breast.
    out.append(f'<path d="{smooth([(5, 30.6), (12, 33.4), (21, 33.6), (27, 31), (30, 26), (30.6, 29.6), (27, 33), (21, 35.2), (13, 35.4), (7, 33.3)])}" '
               f'fill="#565b6b" opacity="0.35"/>')
    # The head: a red mask round the eye, an orange bill.
    out.append(shape([(40.8, 9.7, 1), (47.2, 12.0, 1), (40.8, 14.0, 1)], grad("#ffa030", "#e2560c"), OUT, 0.55))
    out.append(stroke([(41.2, 12.0), (46.2, 12.1)], "#9a3606", 0.3))
    out.append(oval(36.9, 11.4, 4.7, 3.4, grad("#ffffff", "#b9bec9"), OUT, 0.7))
    out.append(shape([(36.9, 10.4), (39.0, 9.2), (41.3, 10.0), (41.5, 13.0), (39.0, 13.6), (37.2, 12.5)],
                     grad("#c42026", "#7d0f14"), "#4d090c", 0.35))
    out.append(dot(39.4, 11.1, 0.95, "#fff8e0"))
    out.append(dot(39.6, 11.1, 0.5, "#120c10"))
    return "".join(out)


def bird_legs(stride):
    """The bird's legs when it walks: a stride, or passing each other."""
    if stride:
        far = [(17.5, 35.0), (22.0, 40.0), (27.2, 45.2)]
        far_foot = [(27.2, 45.2), (32.6, 46.9)]
        near = [(11.5, 35.0), (7.0, 40.0), (4.6, 45.2)]
        near_foot = [(4.6, 45.2), (9.8, 46.9)]
    else:
        far = [(15.5, 35.0), (17.0, 40.0), (18.0, 45.2)]
        far_foot = [(18.0, 45.2), (22.8, 46.9)]
        near = [(12.5, 35.0), (13.6, 40.0), (14.6, 45.2)]
        near_foot = [(14.6, 45.2), (19.6, 46.9)]
    out = [limb(far, 1.5, "#c9590e"), limb(far_foot, 1.5, "#c9590e"),
           limb(near, 1.6, LEG), limb(near_foot, 1.6, LEG)]
    # The toe behind.
    out.append(limb([near[-1], (near[-1][0] - 2.4, 46.9)], 1.3, LEG))
    return "".join(out)


def lance():
    """A lance with a point at both ends: the rules let either end win."""
    shaft = [(5.0, LANCE_Y), (43.0, LANCE_Y)]
    out = [limb(shaft, 1.0, IVORY, OUT, 0.45)]
    out.append(blade(48.0, LANCE_Y, 6.4, 1.55, 1))
    out.append(blade(0.2, LANCE_Y, 5.8, 1.45, -1))
    for x in (41.0, 6.2):
        out.append(f'<rect x="{x}" y="{LANCE_Y - 1.0}" width="1.1" height="2.0" rx="0.3" fill="{GOLD}" '
                   f'stroke="{OUT}" stroke-width="0.35"/>')
    return "".join(out)


def rider_leg():
    out = [limb([(16.5, 20.8), (21.8, 23.4), (20.2, 29.4)], 2.9, grad("#8f5a26", "#70421a"))]
    out.append(limb([(20.2, 29.6), (22.6, 31.2)], 2.3, BOOT))
    return "".join(out)


def rider_body():
    out = [shape([(13.0, 10.4), (18.6, 9.9), (20.6, 13.2), (20.4, 20.2), (12.2, 20.6), (11.6, 14.2)],
                 grad(*TUNIC))]
    out.append(stroke([(12.2, 19.0), (20.4, 18.7)], "#7a4a16", 0.8))  # a belt
    return "".join(out)


def rider_front():
    """The lance under the arm, the arm, the head."""
    out = [lance()]
    out.append(limb([(15.8, 12.0), (18.0, 16.6), (23.4, 17.5)], 2.7, grad("#f3c260", "#c08628")))
    out.append(dot(24.4, 17.5, 1.45, SKIN, OUT, 0.5))
    # The neck, the face with its nose, the hair blown back.
    out.append(f'<rect x="15.4" y="7.6" width="3.0" height="3.4" fill="#e2b088" stroke="{OUT}" stroke-width="0.5"/>')
    out.append(shape([(14.0, 4.6), (15.0, 1.6), (18.6, 0.9), (21.0, 2.8), (21.5, 4.6), (22.5, 5.9, 1),
                      (21.4, 6.5), (21.1, 8.0), (18.6, 9.2), (15.6, 8.4)], grad("#fbd9b6", "#e9b98c")))
    out.append(shape([(21.4, 2.6), (19.6, 0.3), (15.4, 0.0), (12.2, 1.8), (10.2, 2.6, 1), (11.6, 4.4),
                      (10.6, 6.2, 1), (12.8, 6.6), (13.6, 9.0), (15.6, 7.6), (15.9, 5.0), (17.4, 3.4),
                      (19.6, 3.5)], grad(*HAIR)))
    out.append(oval(19.9, 4.7, 0.45, 0.75, "#2a1a10"))
    return "".join(out)


def player(wing_at, walking=None):
    """The rider on the bird. wing_at: 'up', 'down' or 'folded'. walking: None, 'stride' or 'pass'."""
    drop = 2.0 if walking == "stride" else 0.0
    out = []
    if walking:
        out.append(bird_legs(walking == "stride"))
    out.append(f'<rect x="12.2" y="19.8" width="13.6" height="4.0" rx="1.2" fill="{BLANKET}" stroke="{OUT}" '
               f'stroke-width="0.6" transform="translate(0 {drop})"/>')
    feathers = wing(20.0, 10.5, BIRD_WING, BIRD_WING_LINE)
    if wing_at == "up":
        placed = group(feathers, "translate(25.4 22.6) rotate(22)")
    elif wing_at == "down":
        placed = group(feathers, "translate(24.4 26.4) rotate(-27)")
    else:
        placed = group(wing(17.5, 8.0, BIRD_WING, BIRD_WING_LINE), "translate(23.6 29.2) rotate(-3)")
    # The wing lies over the rider's leg and body; the arm and the lance lie over the wing.
    parts = [bird_body(), rider_leg(),
             f'<path d="M12.6 22.9H25.4" stroke="{GOLD}" stroke-width="0.5" fill="none"/>',
             rider_body(), placed, rider_front()]
    out.append(group("".join(parts), f"translate(0 {drop})"))
    return "".join(out)


# ---- What is left of them ----

BONE = "#f3efe3"
HOLLOW = "#1b1521"


def bone(a, b, wide=1.2):
    out = [limb([a, b], wide, BONE, OUT, 0.45)]
    for x, y in (a, b):
        out.append(dot(x, y, wide * 0.85, BONE, OUT, 0.45))
    out.append(stroke([a, b], BONE, wide))
    return "".join(out)


def bird_skull(x, y):
    out = [shape([(x + 3.4, y - 1.5, 1), (x + 9.4, y + 0.6, 1), (x + 3.4, y + 2.4, 1)],
                 grad("#ffa030", "#e2560c"), OUT, 0.55)]
    out.append(oval(x, y, 4.3, 3.1, BONE, OUT, 0.6))
    out.append(dot(x + 1.7, y - 0.2, 1.35, HOLLOW))
    return "".join(out)


def skull(x, y, facing_us=False):
    out = [f'<rect x="{x - 1.4:.2f}" y="{y + 2.0:.2f}" width="3.6" height="2.6" rx="0.7" fill="{BONE}" '
           f'stroke="{OUT}" stroke-width="0.5"/>']
    out.append(dot(x, y, 3.8, BONE, OUT, 0.6))
    if facing_us:
        out.append(dot(x - 1.5, y + 0.2, 1.05, HOLLOW) + dot(x + 1.5, y + 0.2, 1.05, HOLLOW))
        out.append(shape([(x, y + 1.6, 1), (x + 0.6, y + 2.7), (x - 0.6, y + 2.7)], HOLLOW, HOLLOW, 0.1))
    else:
        out.append(dot(x + 1.6, y - 0.2, 1.2, HOLLOW))
        out.append(stroke([(x + 0.2, y + 3.6), (x + 2.2, y + 3.6)], HOLLOW, 0.35))
    return "".join(out)


def skeleton():
    """The rider and the bird as bones, falling."""
    out = []
    for x in (8.5, 11.5, 14.5, 17.5, 20.5, 23.5):
        out.append(limb([(x, 25.6), (x - 0.9, 30.0), (x + 0.3, 33.8)], 0.9, BONE, OUT, 0.4))
    out.append(limb([(2.5, 22.8), (10.0, 25.2), (20.0, 25.7), (27.0, 25.0)], 1.4, BONE, OUT, 0.45))
    out.append(limb([(27.0, 25.0), (29.2, 19.8), (31.4, 15.4), (34.0, 12.8)], 1.6, BONE, OUT, 0.45))
    out.append(stroke([(27.0, 25.0), (29.2, 19.8), (31.4, 15.4), (34.0, 12.8)], HOLLOW, 1.7,
                      'stroke-dasharray="0.35 1.5" stroke-linecap="butt" opacity="0.8"'))
    out.append(bird_skull(37.0, 11.4))
    out.append(lance())
    out.append(limb([(17.2, 8.6), (16.4, 14.0), (16.0, 20.0)], 1.2, BONE, OUT, 0.45))
    for y in (10.8, 13.0, 15.2):
        out.append(limb([(13.2, y + 0.8), (16.4, y), (19.8, y + 0.8)], 0.9, BONE, OUT, 0.4))
    out.append(oval(16.2, 20.6, 2.7, 1.3, BONE, OUT, 0.5))
    out.append(bone((16.4, 10.4), (18.6, 15.6), 1.0) + bone((18.6, 15.6), (23.8, 17.4), 1.0))
    out.append(bone((16.6, 21.0), (21.6, 23.8), 1.1) + bone((21.6, 23.8), (20.2, 29.8), 1.1))
    out.append(skull(17.6, 4.6))
    return "".join(out)


def pile():
    """A heap of bones, on the ground at the bottom of a frame 22 tall."""
    out = [bone((4.0, 19.6), (21.0, 12.4)), bone((27.0, 12.6), (44.4, 19.8)), bone((9.0, 12.8), (25.0, 20.2))]
    for x in (22.5, 25.0, 27.5):
        out.append(limb([(x, 20.6), (x + 1.2, 17.6), (x + 3.6, 16.6)], 0.9, BONE, OUT, 0.4))
    out.append(bone((30.0, 20.4), (43.0, 13.0), 1.1))
    out.append(group(bird_skull(0, 0), "translate(33.4 17.8) rotate(8)"))
    out.append(skull(15.6, 15.4, True))
    return "".join(out)


def ghost():
    """The rider and the bird in pale light: how they look until the first move."""
    return group(player("folded", "pass"), more='filter="url(#ghost)"')


# ---- The three beasts ----

# The two dark ones are kept a shade off the stone they fly in front of.
BEASTS = {
    "owl": {"body": ("#858a9f", "#434657"), "stripe": "#4674ff", "wing": ("#ff6a55", "#b8161d", "#6b0a10"),
            "wing_line": "#4d080c", "feet": "#f58a1e"},
    "wolf": {"body": ("#4a63ee", "#1b2590"), "stripe": "#10186a", "wing": ("#74ee7c", "#17992e", "#0b5c18"),
             "wing_line": "#07400f", "feet": "#e63b2c"},
    "jackal": {"body": ("#7c69ab", "#372b54"), "stripe": "#9a9db3", "wing": ("#6fa6ff", "#2048d8", "#102a8c"),
               "wing_line": "#0b1d63", "feet": "#f6d42a"},
}


def mask(cx, cy, top, bottom):
    """A mask over the face, seen from the side: a brow, a nose, a chin, a slit to see through."""
    dark = "#140e16"
    out = [shape([(cx - 1.4, cy - 3.5), (cx + 1.2, cy - 4.1), (cx + 3.0, cy - 2.9), (cx + 3.3, cy - 1.0),
                  (cx + 5.1, cy + 0.9, 1), (cx + 3.5, cy + 1.6), (cx + 3.6, cy + 2.7), (cx + 2.6, cy + 4.1),
                  (cx + 0.2, cy + 4.4), (cx - 1.7, cy + 2.6), (cx - 2.1, cy - 0.6)], grad(top, bottom), OUT, 0.55)]
    out.append(f'<path d="M{cx + 0.7:.2f} {cy - 1.1:.2f} Q{cx + 1.9:.2f} {cy - 2.2:.2f} {cx + 3.0:.2f} {cy - 1.4:.2f} '
               f'Q{cx + 1.9:.2f} {cy - 0.5:.2f} {cx + 0.7:.2f} {cy - 1.1:.2f}Z" fill="{dark}"/>')
    out.append(stroke([(cx + 2.1, cy + 2.5), (cx + 3.5, cy + 2.3)], dark, 0.3))
    return "".join(out)


# The rules call the three kinds owl, wolf and jackal. The original's pictures
# show birds in masks: a white one, a brown one under a headdress, a jackal's.

def head_owl(cx, cy, c):
    """A dark hood with a crest, and a white mask."""
    body = grad(*c["body"])
    out = [shape([(cx - 3.4, cy - 2.6), (cx - 1.4, cy - 8.8, 1), (cx + 0.6, cy - 3.8)], body),
           dot(cx - 0.9, cy + 0.2, 4.8, body, OUT, 0.7),
           stroke([(cx - 1.5, cy - 8.2), (cx - 3.6, cy - 4.2), (cx - 5.5, cy - 0.4), (cx - 4.9, cy + 3.2)],
                  c["stripe"], 0.9),
           mask(cx, cy, "#ffffff", "#d3d1ca")]
    return "".join(out)


def head_wolf(cx, cy, c):
    """A striped headdress that falls behind the neck, and a brown mask."""
    cloth = grad("#3142c4", "#121a66")
    out = [shape([(cx + 2.2, cy - 3.6), (cx + 0.2, cy - 5.7), (cx - 3.2, cy - 5.1), (cx - 5.7, cy - 1.6),
                  (cx - 6.3, cy + 3.6), (cx - 4.4, cy + 5.8, 1), (cx - 2.0, cy + 4.4), (cx - 1.6, cy + 0.6),
                  (cx - 0.6, cy - 2.6)], cloth),
           stroke([(cx - 0.3, cy - 5.1), (cx - 2.9, cy - 1.0), (cx - 3.4, cy + 4.2)], GOLD, 0.45),
           stroke([(cx - 2.7, cy - 4.7), (cx - 4.7, cy - 0.6), (cx - 5.2, cy + 3.8)], GOLD, 0.45),
           mask(cx, cy, "#dea055", "#99611f"),
           stroke([(cx - 1.3, cy - 3.3), (cx + 1.2, cy - 3.9), (cx + 2.8, cy - 2.9)], GOLD, 0.7)]
    return "".join(out)


def head_jackal(cx, cy, c):
    fur = grad("#74639c", "#2c2244")
    out = [shape([(cx - 4.0, cy - 1.8), (cx - 3.6, cy - 10.4, 1), (cx - 0.8, cy - 3.6)], fur),
           shape([(cx - 3.3, cy - 3.4), (cx - 3.25, cy - 8.2, 1), (cx - 1.8, cy - 3.9)], "#9a5aa8", "#9a5aa8", 0.1),
           shape([(cx - 1.6, cy - 3.2), (cx - 0.2, cy - 9.8, 1), (cx + 1.6, cy - 3.0)], fur),
           shape([(cx - 4.2, cy + 0.6), (cx - 2.6, cy - 3.2), (cx + 0.8, cy - 3.8), (cx + 3.2, cy - 2.0),
                  (cx + 8.9, cy + 0.2), (cx + 9.3, cy + 1.3, 1), (cx + 7.4, cy + 2.1), (cx + 2.6, cy + 3.2),
                  (cx - 1.4, cy + 4.2), (cx - 3.8, cy + 3.2)], fur),
           stroke([(cx + 3.6, cy + 2.2), (cx + 8.0, cy + 1.6)], "#0b0810", 0.3),
           dot(cx + 1.5, cy - 0.9, 1.7, "#ff3a20", None, 0, ) ,
           dot(cx + 1.5, cy - 0.9, 0.95, "#ffd0a0")]
    return "".join(out)


HEADS = {"owl": head_owl, "wolf": head_wolf, "jackal": head_jackal}


def collar(kind, a, b):
    """The broad collar the wolf and the jackal wear, across the neck from a to b."""
    if kind == "owl":
        return ""
    return (limb([a, b], 2.3, GOLD, OUT, 0.5) + stroke([a, b], "#35b7ad" if kind == "wolf" else "#d8352a", 0.7))


def claws(x, y, colour, curled=False):
    """A foot: on the ground under x,y, or held curled in the air."""
    if curled:
        toes = [(x + 3.2, y - 1.4), (x + 3.4, y + 1.2), (x + 1.2, y + 2.6)]
    else:
        toes = [(x + 4.4, y + 1.7), (x + 1.3, y + 1.9), (x - 2.9, y + 1.7)]
    return "".join(limb([(x, y), toe], 1.25, colour, OUT, 0.5) for toe in toes)


def beast_walk(kind, step):
    c = BEASTS[kind]
    body = grad(*c["body"])
    out = []
    if step:
        out.append(limb([(26.0, 37.6), (30.6, 39.6)], 1.6, c["feet"]) + claws(30.6, 39.6, c["feet"], True))
        out.append(limb([(20.4, 40.4), (20.2, 45.3)], 1.6, c["feet"]) + claws(20.2, 45.3, c["feet"]))
    else:
        out.append(limb([(24.6, 39.6), (24.8, 45.3)], 1.6, c["feet"]) + claws(24.8, 45.3, c["feet"]))
        out.append(limb([(21.0, 40.4), (20.8, 45.3)], 1.6, c["feet"]) + claws(20.8, 45.3, c["feet"]))
    back = [(26.4, 18.6), (21.2, 20.4), (15.4, 25.8), (9.6, 32.8), (4.4, 40.4), (1.0, 47.0)]
    out.append(shape([(27.0, 18.4), (31.6, 20.6), (33.4, 25.6), (32.0, 31.5), (28.0, 37.0), (22.5, 41.2),
                      (15.0, 43.8), (8.0, 45.4), (1.0, 47.0, 1), (4.4, 40.4), (9.6, 32.8), (15.4, 25.8),
                      (21.2, 20.4)], body))
    out.append(stroke(back, c["stripe"], 1.0))
    out.append(group(wing(27.5, 10.0, c["wing"], c["wing_line"], 6), "translate(26 23.4) rotate(-49)"))
    out.append(collar(kind, (27.2, 18.8), (32.4, 21.0)))
    out.append(HEADS[kind](31.3, 13.8, c))
    return "".join(out)


def beast_fly(kind, wing_up):
    c = BEASTS[kind]
    body = grad(*c["body"])
    drop = 2.6 if wing_up else 0.0
    out = []
    # The tail: a whip with a barb at its end, for the same reason the rider's lance has two points.
    if wing_up:
        tail = [(15.0, 22.0 + drop), (9.0, 19.6), (4.4, 18.4)]
        barb = "translate(0.4 18.0) rotate(8)"
    else:
        tail = [(15.0, 22.0), (9.0, 27.0), (4.6, 31.2)]
        barb = "translate(1.0 34.2) rotate(-40)"
    out.append(limb(tail, 1.7, c["body"][1]))
    out.append(stroke(tail, c["stripe"], 0.6))
    out.append(group(blade(0.0, 0.0, 5.0, 1.35, -1), barb))
    # The feet tucked under, the body, the stripe down its back.
    out.append(limb([(38.0, 25.8 + drop), (42.8, 28.2 + drop * 0.8)], 1.6, c["feet"]))
    out.append(claws(42.8, 28.2 + drop * 0.8, c["feet"], True))
    out.append(group(shape([(34.5, 14.8), (40.5, 17.4), (41.2, 22.2), (37.5, 26.4), (30.0, 28.2), (22.0, 27.6),
                            (15.5, 24.8), (13.2, 21.6), (17.0, 17.8), (24.0, 15.4), (30.0, 14.4)], body)
                     + stroke([(33.5, 14.5), (26.0, 14.9), (18.2, 17.2), (13.8, 21.2)], c["stripe"], 1.0),
                     f"translate(0 {drop})"))
    # The neck up to the head, which stays where it is.
    out.append(limb([(36.4, 17.6 + drop), (38.6, 15.4)], 4.6, c["body"][0]))
    out.append(collar(kind, (35.6, 15.0 + drop * 0.5), (40.8, 18.0 + drop * 0.5)))
    # The arm and the lance.
    out.append(limb([(52.2, 23.7), (60.0, 23.7)], 1.0, IVORY, OUT, 0.45))
    out.append(blade(64.0, 23.7, 6.0, 1.5, 1))
    out.append(limb([(46.2, 23.7), (51.0, 23.7)], 1.3, "#8a5a2b", OUT, 0.45))
    out.append(f'<rect x="51.0" y="22.1" width="1.2" height="3.2" rx="0.4" fill="{GOLD}" stroke="{OUT}" '
               f'stroke-width="0.4"/>')
    out.append(limb([(37.6, 21.4 + drop), (42.6, 23.6), (47.0, 23.7)], 1.9, c["body"][0]))
    if wing_up:
        out.append(group(wing(25.5, 10.0, c["wing"], c["wing_line"], 6), "translate(27.4 23.4) rotate(54)"))
    else:
        out.append(group(wing(30.0, 10.5, c["wing"], c["wing_line"], 6), "translate(25.4 18.8) rotate(41) scale(-1 1)"))
    out.append(HEADS[kind](40.6, 13.4, c))
    return "".join(out)


# ---- The egg, the eye, the hand ----

def egg():
    rng = random.Random(4)
    outline = [(12.0, 1.0), (17.2, 5.2), (20.8, 12.4), (20.6, 17.8), (17.0, 22.4), (12.0, 23.5), (7.0, 22.4),
               (3.4, 17.8), (3.2, 12.4), (6.8, 5.2)]
    out = [f'<path d="{smooth(outline)}" fill="url(#eggshell)" stroke="#6a4a22" stroke-width="0.7"/>']
    for _ in range(26):
        turn, far = rng.uniform(0, math.tau), rng.uniform(0.0, 0.82) ** 0.6
        x, y = 12.0 + math.cos(turn) * far * 8.0, 13.2 + math.sin(turn) * far * 9.6
        out.append(dot(x, y, rng.uniform(0.25, 0.6), "#a9803c") .replace("/>", f' opacity="{rng.uniform(0.35, 0.7):.2f}"/>'))
    out.append(oval(8.6, 8.0, 2.6, 3.8, "#ffffff", more='opacity="0.55" transform="rotate(24 8.6 8.0)"'))
    return "".join(out)


EYE_BLUE = "#2b44dd"
EYE_LINE = "#0c1244"
EYE_MIDDLE = (24.0, 6.8)
EYE_OPEN = (1.0, 0.62, 0.3, 0.0)  # how far open each of the eye's pictures is; the rules number them
IRIS_BOX = 14.0  # the iris has a picture of its own, this wide and tall, with the iris in its middle
# The snakes that hang from the eye, at rest: each from behind the eye down to
# its head. The game makes them wave (game/hall_eye.gd).
SNAKES = [
    [(13.0, 7.0), (12.4, 12.0), (10.2, 16.4), (8.8, 20.4), (6.6, 24.2)],
    [(24.0, 7.0), (24.6, 13.0), (23.2, 18.4), (24.6, 23.4), (24.0, 27.8)],
    [(35.0, 7.0), (35.6, 12.0), (37.8, 16.4), (39.2, 20.4), (41.4, 24.2)],
]
SNAKE = (24.0, 5.2)  # a snake's picture: it lies straight, its head to the right; how long, how wide
SNAKE_BODY = 22.0  # how much of that is snake; the rest is its tongue


def cubic(a, b, c, d, t):
    """The point at part t of a curve from a to d that leans to b and c."""
    u = 1.0 - t
    return tuple(u * u * u * a[i] + 3 * u * u * t * b[i] + 3 * u * t * t * c[i] + t * t * t * d[i] for i in (0, 1))


def curve_points(points, per=4):
    """Points along the rounded line that smooth() draws through `points`, `per` to each stretch."""
    n = len(points)

    def lean(i):
        a, b = points[max(i - 1, 0)], points[min(i + 1, n - 1)]
        return ((b[0] - a[0]) / 6.0, (b[1] - a[1]) / 6.0)

    out = []
    for i in range(n - 1):
        a, d = points[i], points[i + 1]
        la, ld = lean(i), lean(i + 1)
        b, c = (a[0] + la[0], a[1] + la[1]), (d[0] - ld[0], d[1] - ld[1])
        out += [cubic(a, b, c, d, step / per) for step in range(per)]
    return out + [tuple(points[-1])]


def lid_curves(open_part):
    """The eye's two lids, open by a part from 0 (shut) to 1: the upper from the
    left corner to the right, the lower back again."""
    left, right, middle = (1.6, 7.0), (46.4, 6.2), EYE_MIDDLE[1]
    up, down = middle - 5.9 * open_part, middle + 5.9 * open_part
    return [(left, (12.0, up - 0.4), (34.0, up - 0.8), right), (right, (36.0, down + 0.6), (13.0, down + 0.4), left)]


def lid_path(open_part):
    upper, lower = lid_curves(open_part)
    return (f"M{upper[0][0]} {upper[0][1]} " + " ".join(
        f"C{b[0]} {b[1]:.2f} {c[0]} {c[1]:.2f} {d[0]} {d[1]}" for _, b, c, d in (upper, lower)) + " Z")


def lid_points(open_part, per=14):
    """The same outline as points, for the game to cut the iris to."""
    return [cubic(*curve, step / per) for curve in lid_curves(open_part) for step in range(per)]


def eye_lids(open_part):
    """The lids alone, to lie over the iris: their line, and their shadow on the eye."""
    path = lid_path(open_part)
    name = f"lids{int(open_part * 100)}"
    out = []
    if open_part > 0.0:
        out.append(f'<clipPath id="{name}"><path d="{path}"/></clipPath>')
        out.append(f'<path d="{path}" fill="none" stroke="#000000" stroke-opacity="0.28" stroke-width="2.4" '
                   f'clip-path="url(#{name})"/>')
    out.append(f'<path d="{path}" fill="none" stroke="{EYE_LINE}" stroke-width="2.6" stroke-linejoin="round"/>')
    out.append(f'<path d="{path}" fill="none" stroke="{EYE_BLUE}" stroke-width="1.5" stroke-linejoin="round"/>')
    return "".join(out)


def eye(open_part):
    """The eye without what lives in it, open by a part from 0 (shut) to 1.
    The iris and the snakes have pictures of their own: the game moves them."""
    white = f'<path d="{lid_path(open_part)}" fill="url(#eyewhite)"/>' if open_part > 0.0 else ""
    return white + eye_lids(open_part)


def iris():
    middle = IRIS_BOX / 2.0
    return (dot(middle, middle, 5.6, "url(#iris)", "#3a0508", 0.5) + dot(middle, middle, 2.4, "#0b0508")
            + dot(middle - 1.6, middle - 2.0, 0.9, "#ffffff"))


def snake():
    """A snake lying straight, its tail at the left and its head at the right.
    The game lays it along a line that waves."""
    long, wide = SNAKE
    mid = wide / 2.0
    out = []
    # The tongue first: the head lies over where it starts.
    out.append(f'<path d="M{SNAKE_BODY - 0.6} {mid} H{long - 0.9} M{long - 1.0} {mid} l0.9 -0.6 M{long - 1.0} {mid} '
               f'l0.9 0.6" fill="none" stroke="#e8283a" stroke-width="0.34" stroke-linecap="round"/>')
    spine = [(x, mid) for x in (0.4, 3.0, 8.0, 13.0, 16.6, 18.2, 19.6, 21.0, SNAKE_BODY - 0.2)]
    body = taper(spine, [0.3, 0.7, 0.95, 1.0, 0.82, 1.0, 1.75, 1.45, 0.5])
    out.append(shape(body, grad("#5a74ff", "#1c2bb0"), EYE_LINE, 0.5))
    # Bands across the back, and the eyes.
    for x in (3.4, 5.6, 7.8, 10.0, 12.2, 14.4, 16.4):
        out.append(f'<path d="M{x} {mid - 0.62} l0.5 0.62 l-0.5 0.62" fill="none" stroke="{EYE_LINE}" '
                   f'stroke-opacity="0.5" stroke-width="0.3" stroke-linecap="round" stroke-linejoin="round"/>')
    for side in (-1.0, 1.0):
        out.append(dot(19.9, mid + side * 0.92, 0.42, "#ffe14a", "#3a2a00", 0.14))
    return "".join(out)


def eye_shapes():
    """What the game has to know to move what lives in the eye, in the eye's own frame."""
    def rounded(points):
        return [[round(x, 3), round(y, 3)] for x, y in points]
    return {
        "lids": [rounded(lid_points(part)) if part > 0.0 else [] for part in EYE_OPEN],
        "middle": list(EYE_MIDDLE),
        "snakes": [rounded(curve_points(line)) for line in SNAKES],
    }


# The hand: rock that the lava has grown a crust on, cracked, the fire showing
# through, with claws that are still white hot.
CRUST_LINE = "#0c0504"
CRUST = ("#4a241b", "#1c0c0a")
EMBER = "#ff5a10"
EMBER_CORE = "#ffe07a"
MOLTEN = ("#ffc14a", "#ff6a10")


def taper(spine, half_widths):
    """The outline of something long round a line down its middle, as wide as told at each point."""
    left, right = [], []
    for i, (x, y) in enumerate(spine):
        ax, ay = spine[max(i - 1, 0)]
        bx, by = spine[min(i + 1, len(spine) - 1)]
        long = math.hypot(bx - ax, by - ay)
        nx, ny = -(by - ay) / long, (bx - ax) / long
        left.append((x + nx * half_widths[i], y + ny * half_widths[i]))
        right.append((x - nx * half_widths[i], y - ny * half_widths[i]))
    return left + right[::-1]


def crack(points, wide=1.0):
    """A crack in the crust with the fire in it."""
    d = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in points)
    return (f'<path d="{d}" fill="none" stroke="{EMBER}" stroke-width="{wide * 1.3:.2f}" stroke-linejoin="round" '
            f'stroke-linecap="round"/>'
            f'<path d="{d}" fill="none" stroke="{EMBER_CORE}" stroke-width="{wide * 0.5:.2f}" stroke-linejoin="round" '
            f'stroke-linecap="round"/>')


def clawed_finger(base, knuckle, tip, wide=3.6):
    """A bony finger of two joints that ends in a claw."""
    spine = [base, knuckle, tip]
    outline = taper(spine, [wide / 2.0, wide * 0.4, 0.05])
    outline[2] = (*outline[2], 1)  # the point of the claw
    outline[3] = (*outline[3], 1)
    out = [shape(outline, grad(*CRUST), CRUST_LINE, 0.7)]
    # The claw itself, white hot, over the last part of the finger.
    from_x = knuckle[0] + (tip[0] - knuckle[0]) * 0.42
    from_y = knuckle[1] + (tip[1] - knuckle[1]) * 0.42
    claw = taper([(from_x, from_y), tip], [wide * 0.27, 0.05])
    claw[1] = (*claw[1], 1)
    claw[2] = (*claw[2], 1)
    out.append(shape(claw, grad("#fff6c8", "#ffa020"), "#7a1c08", 0.4))
    # The fire in the knuckle.
    out.append(dot(knuckle[0], knuckle[1], wide * 0.3, EMBER) + dot(knuckle[0], knuckle[1], wide * 0.14, EMBER_CORE))
    return "".join(out)


def hanging_drop(x, y, long, wide=1.0):
    """Lava about to let go: a neck and a bead, hanging from x,y."""
    return shape([(x - wide * 0.45, y, 1), (x + wide * 0.45, y, 1), (x + wide * 0.3, y + long * 0.5),
                  (x + wide, y + long * 0.82), (x, y + long), (x - wide, y + long * 0.82),
                  (x - wide * 0.3, y + long * 0.5)], grad(*MOLTEN), "#7a1c08", 0.45)


# The arm, in the hand's frame. It is much longer than the frame: the hand's
# picture shows its upper end, and the picture "hand_arm" the rest, down to
# the lava however high the hand has come.
ARM_SPINE = [(21.6, 21.6), (31.5, 32.0), (42.5, 46.0), (50.5, 64.0), (60.0, 90.0), (70.0, 126.0)]
ARM_HALF_WIDE = [3.9, 4.7, 5.9, 7.2, 9.2, 11.0]
ARM_REST = (30, 44, 60, 80)  # the part of the hand's frame that "hand_arm" shows: left, top, width, height


def arm():
    """The whole arm: crust at the wrist, still molten where it leaves the lava."""
    rng = random.Random(8)
    out = [f'<path d="{smooth(taper(ARM_SPINE, ARM_HALF_WIDE))}" fill="url(#lavaarm)" stroke="{CRUST_LINE}" '
           f'stroke-width="0.9"/>']
    # Crust still adrift on the molten part.
    for _ in range(9):
        along = rng.uniform(0.0, 1.0)
        x = 50.0 + along * 17.0 + rng.uniform(-5.0, 5.0)
        y = 62.0 + along * 52.0
        out.append(oval(x, y, rng.uniform(1.0, 2.4), rng.uniform(0.6, 1.1), "#5a1608",
                        more=f'opacity="{0.55 - along * 0.3:.2f}" transform="rotate(68 {x:.1f} {y:.1f})"'))
    out.append(stroke([(48.0, 60.0), (54.0, 76.0), (60.5, 96.0), (66.0, 118.0)], "#ffd27a", 1.6, 'opacity="0.5"'))
    return "".join(out)


def arm_rest():
    left, top, _, _ = ARM_REST
    return group(arm(), f"translate({-left} {-top})")


def hand(shut):
    """A clawed hand of cracked, glowing rock reaching up to the left out of the lava, open or shut."""
    out = []
    # Lava that hangs from it, about to fall (game/hall_view.gd lets drops fall from the same places).
    out.append(hanging_drop(12.8, 23.6, 5.2, 0.9) + hanging_drop(21.8, 26.8, 6.0, 1.1)
               + hanging_drop(26.6, 32.4, 4.2, 0.8) + hanging_drop(32.6, 40.4, 6.6, 1.25))
    # Spines along the outside of the arm.
    for spine in ([(26.6, 24.2), (31.4, 21.2, 1), (30.2, 27.4)], [(33.8, 31.0), (39.6, 29.2, 1), (37.2, 34.8)],
                  [(40.6, 39.4), (46.8, 38.6, 1), (43.6, 43.6)]):
        out.append(shape(spine, grad(*CRUST), CRUST_LINE, 0.7))
    out.append(arm())
    out.append(crack([(22.6, 23.6), (26.6, 26.0), (27.8, 30.2), (32.4, 32.6), (33.6, 37.6), (38.6, 40.4),
                      (40.6, 46.4), (45.2, 50.4), (46.6, 56.0)], 1.1))
    out.append(crack([(27.8, 30.2), (24.8, 32.4)], 0.8) + crack([(33.6, 37.6), (37.6, 35.8)], 0.8)
               + crack([(38.6, 40.4), (36.2, 44.6)], 0.8) + crack([(45.2, 50.4), (49.6, 49.2)], 0.8))
    palm = (f'<path d="{smooth([(24.6, 17.6), (21.6, 11.4), (16.6, 9.0), (11.0, 10.8), (7.8, 15.6), (9.4, 21.2), (14.6, 25.6), (20.6, 26.4)])}" '
            f'fill="{grad(*CRUST)}" stroke="{CRUST_LINE}" stroke-width="0.9"/>')
    # The fire at the heart of the hand, and the cracks that run out of it.
    heart = (oval(15.6, 17.4, 4.4, 3.6, "url(#ember)", more='transform="rotate(-40 15.6 17.4)"')
             + crack([(15.6, 17.4), (12.4, 14.6), (11.6, 12.0)], 0.8) + crack([(15.6, 17.4), (18.6, 14.2), (19.0, 11.6)], 0.8)
             + crack([(15.6, 17.4), (12.0, 19.6), (10.6, 22.0)], 0.8) + crack([(15.6, 17.4), (19.4, 20.6), (20.6, 24.6)], 0.8))
    if shut:
        out.append(palm + heart)
        for base, knuckle, tip in (((10.0, 20.8), (4.6, 18.0), (10.2, 15.0)), ((9.0, 15.8), (5.0, 10.4), (11.6, 10.6)),
                                   ((11.8, 11.6), (10.0, 5.2), (15.6, 8.6)), ((16.6, 9.8), (17.6, 3.8), (20.6, 9.4)),
                                   ((23.4, 13.2), (21.4, 20.0), (14.4, 19.2))):
            out.append(clawed_finger(base, knuckle, tip, 3.8))
    else:
        for base, knuckle, tip in (((9.4, 19.0), (3.8, 19.2), (0.8, 14.4)), ((8.8, 14.0), (3.6, 10.8), (2.2, 5.0)),
                                   ((11.8, 10.6), (8.2, 5.4), (9.2, 0.6)), ((16.4, 9.4), (15.6, 4.2), (18.6, 0.6)),
                                   ((22.6, 12.6), (27.0, 8.6), (26.6, 3.2))):
            out.append(clawed_finger(base, knuckle, tip))
        out.append(palm + heart)
    return "".join(out)


# ---- The sheets ----

def flying_up():
    return player("up")


def flying_down():
    return player("down")


def both_ways(*draws):
    """Each drawing facing right, then each facing left."""
    return [(draw, False) for draw in draws] + [(draw, True) for draw in draws]


def of_every_beast(draw, one, other):
    frames = []
    for kind in BEASTS:
        frames += both_ways(lambda kind=kind: draw(kind, one), lambda kind=kind: draw(kind, other))
    return frames


# name: (frame width, frame height, how the frames are lit, [(what to draw, turned round), ...])
# The frames are in the order of the original's pictures, which is the rules' numbering.
SHEETS = {
    "player": (48, 48, "", [(flying_up, False), (flying_down, False), (flying_down, True), (flying_up, True),
                               (lambda: player("folded", "stride"), False),
                               (lambda: player("folded", "pass"), False),
                               (lambda: player("folded", "pass"), True),
                               (lambda: player("folded", "stride"), True),
                               (skeleton, False), (skeleton, True), (pile, False)]),
    "player_idle": (48, 48, "", [(ghost, False)]),
    "enemy_walk": (48, 48, "", of_every_beast(beast_walk, False, True)),
    "enemy_fly": (64, 40, "", of_every_beast(beast_fly, False, True)),
    "egg": (24, 24, "", [(egg, False)]),
    "eye": (48, 31, "eyeglow", [(lambda part=part: eye(part), False) for part in EYE_OPEN]),
    "eye_lids": (48, 31, "", [(lambda part=part: eye_lids(part), False) for part in EYE_OPEN]),
    "eye_iris": (IRIS_BOX, IRIS_BOX, "", [(iris, False)]),
    "snake": (SNAKE[0], SNAKE[1], "", [(snake, False)]),
    "hand": (56, 57, "heat", [(lambda: hand(False), False), (lambda: hand(True), False)]),
    "hand_arm": (ARM_REST[2], ARM_REST[3], "heat", [(arm_rest, False)]),
}

def halo(name, colour, opacity, spread):
    """A filter that puts a soft light of one colour round whatever it is given."""
    return f'''
<filter id="{name}" x="-6" y="-6" width="110" height="110" filterUnits="userSpaceOnUse">
  <feMorphology in="SourceAlpha" operator="dilate" radius="0.35" result="fat"/>
  <feGaussianBlur in="fat" stdDeviation="{spread}" result="soft"/>
  <feFlood flood-color="{colour}" flood-opacity="{opacity}"/>
  <feComposite in2="soft" operator="in" result="glow"/>
  <feMerge><feMergeNode in="glow"/><feMergeNode in="SourceGraphic"/></feMerge>
</filter>'''


# Only what gives light has light round it: the eye and the hand of lava.
FILTERS = halo("eyeglow", "#6f8cff", 0.8, 1.3) + halo("heat", "#ff8a1e", 0.8, 1.4) + '''
<filter id="ghost" x="-6" y="-6" width="90" height="80" filterUnits="userSpaceOnUse">
  <feColorMatrix in="SourceGraphic" type="matrix"
    values="0.25 0.25 0.25 0 0.58  0.25 0.25 0.25 0 0.66  0.25 0.25 0.25 0 0.78  0 0 0 0.92 0" result="pale"/>
  <feGaussianBlur in="pale" stdDeviation="1.3" result="soft"/>
  <feMerge><feMergeNode in="soft"/><feMergeNode in="pale"/></feMerge>
</filter>
<radialGradient id="eggshell" cx="0.36" cy="0.3" r="0.8">
  <stop offset="0" stop-color="#fffbe2"/><stop offset="0.55" stop-color="#f1e2a4"/><stop offset="1" stop-color="#b98f4c"/>
</radialGradient>
<radialGradient id="eyewhite" cx="0.5" cy="0.5" r="0.6">
  <stop offset="0" stop-color="#fffef0"/><stop offset="1" stop-color="#f0e27c"/>
</radialGradient>
<radialGradient id="iris" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0.3" stop-color="#ff5a3a"/><stop offset="1" stop-color="#9c0d10"/>
</radialGradient>
<linearGradient id="lavaarm" gradientUnits="userSpaceOnUse" x1="21" y1="21" x2="56" y2="78">
  <stop offset="0" stop-color="#3d1d16"/><stop offset="0.36" stop-color="#541a0d"/>
  <stop offset="0.7" stop-color="#c9400e"/><stop offset="1" stop-color="#ff9a2a"/>
</linearGradient>
<radialGradient id="ember" cx="0.5" cy="0.5" r="0.5">
  <stop offset="0" stop-color="#fff0a0"/><stop offset="0.45" stop-color="#ff8a1e"/>
  <stop offset="1" stop-color="#b8300a" stop-opacity="0"/>
</radialGradient>
'''


def cell(x, y, wide, tall, light, draw, turned):
    """One frame in its cell, which cuts off whatever reaches over its edge."""
    move = f"translate({MARGIN + wide} {MARGIN}) scale(-1 1)" if turned else f"translate({MARGIN} {MARGIN})"
    lit = f' filter="url(#{light})"' if light else ""
    return (f'<svg x="{x}" y="{y}" width="{wide + 2 * MARGIN}" height="{tall + 2 * MARGIN}">'
            f'<g{lit}><g transform="{move}">{draw()}</g></g></svg>')


def cells(name):
    wide, tall, light, frames = SHEETS[name]
    cell_wide, cell_tall = wide + 2 * MARGIN, tall + 2 * MARGIN
    out = [cell(0, i * cell_tall, wide, tall, light, draw, turned) for i, (draw, turned) in enumerate(frames)]
    return cell_wide, cell_tall * len(frames), "".join(out)


def defs():
    out = [FILTERS]
    for (top, bottom), name in GRADIENTS.items():
        out.append(f'<linearGradient id="{name}" x1="0" y1="0" x2="0" y2="1">'
                   f'<stop offset="0" stop-color="{top}"/><stop offset="1" stop-color="{bottom}"/></linearGradient>')
    return "<defs>" + "".join(out) + "</defs>"


def sheet(name):
    wide, tall, inside = cells(name)
    return wide, tall, (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {wide} {tall}" width="{wide}" '
                        f'height="{tall}">{defs()}{inside}</svg>')


def preview():
    """Every frame of every sheet side by side on stone, to look at."""
    across = 6
    out, y, most_wide = [], 0, 0
    for name, (wide, tall, light, frames) in SHEETS.items():
        cell_wide, cell_tall = wide + 2 * MARGIN, tall + 2 * MARGIN
        for i, (draw, turned) in enumerate(frames):
            out.append(cell((i % across) * cell_wide, y + (i // across) * cell_tall, wide, tall, light, draw, turned))
        y += ((len(frames) - 1) // across + 1) * cell_tall
        most_wide = max(most_wide, min(len(frames), across) * cell_wide)
    return most_wide, y, (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {most_wide} {y}" '
                          f'width="{most_wide}" height="{y}">{defs()}'
                          f'<rect width="{most_wide}" height="{y}" fill="#3a3c45"/>'
                          f'<rect width="{most_wide / 2}" height="{y}" fill="#24252c"/>{"".join(out)}</svg>')


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else "assets/hall"
    only = sys.argv[2:] or list(SHEETS)
    os.makedirs(folder, exist_ok=True)
    from playwright.sync_api import sync_playwright

    shell = os.path.expanduser("~/Library/Caches/ms-playwright/chromium_headless_shell-1259/"
                               "chrome-headless-shell-mac-arm64/chrome-headless-shell")
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=shell if os.path.exists(shell) else None)
        for name in only:
            GRADIENTS.clear()
            wide, tall, drawing = preview() if name == "preview" else sheet(name)
            page = browser.new_page(viewport={"width": math.ceil(wide), "height": math.ceil(tall)},
                                    device_scale_factor=3 if name == "preview" else FINE)
            page.set_content(f'<body style="margin:0;background:transparent">{drawing}</body>')
            page.screenshot(path=os.path.join(folder, name + ".png"), omit_background=True,
                            clip={"x": 0, "y": 0, "width": wide, "height": tall})
            page.close()
            print(name)
        browser.close()
    if "eye" in only:
        with open(os.path.join(folder, "eye_shapes.json"), "w") as out:
            json.dump(eye_shapes(), out, separators=(",", ":"))
            out.write("\n")
        print("eye_shapes")


if __name__ == "__main__":
    main()
