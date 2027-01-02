#!/usr/bin/env python3
"""Draws the hall the game is played in, as pictures four times the size of
the original's 640 x 460 screen.

Everything is drawn here, as SVG, and turned into PNG files by a browser
(Chromium through Playwright), which knows how to grain stone and blur light.
Nothing is drawn by hand, so a change of mind is a change of a number.

    PYTHONPATH=~/.claude-tools/playwright/lib/python3.9/site-packages \\
        python3 tools/draw-hall.py [folder for the PNG files] [picture ...]

Without a folder the pictures go to assets/hall. The picture "sample" is the
whole hall at once, to look at; it is only drawn when asked for by name. So
is "launch", the name alone, which iOS shows while the game starts: it goes
into the folder launch (tools/export_presets.template.cfg names it there).

The layout is the game's, to the pixel: the ledges are where the rules have
them (platform_rects in core/rules.gd), the obelisks, the wall and the flames
where the original draws them. Lengths below are in the original's pixels.
"""

import importlib.util
import math
import os
import random
import sys

W, H = 640, 460
SCALE = 4

# ---- Colours ----

STONE = (58, 60, 68)  # the wall's blocks, before the light
MORTAR = "#15161a"
LAPIS = "#16204a"
GOLD = "#d2a94e"
GOLD_DIM = "#8f7434"
TURQUOISE = "#3aa79d"
TERRACOTTA = "#b4553d"
LEDGE_TOP = "#fff8de"
LEDGE_FACE_TOP = "#e6dcb6"
LEDGE_FACE_BOTTOM = "#a59c78"
SANDSTONE_LIGHT = "#d6c79a"
SANDSTONE = "#b3a377"
SANDSTONE_DARK = "#6f6547"

# ---- Where things are (from the rules and the original's draw code) ----

UPPER_LEFT = (0, 105, 149, 119)  # left, top, right, bottom
UPPER_RIGHT = (490, 105, 640, 119)
MIDDLE = (233, 190, 407, 204)
LOWER_LEFT = (0, 284, 149, 298)
LOWER_RIGHT = (490, 284, 640, 298)
BOTTOM = (206, 424, 433, 438)
WALL = (204, 171, 231, 199)  # left, top, width, height: the part that sinks
OBELISKS = (161, 457)  # left edges; each is 21 wide, tip at y 250
FLAMES = ((95, 333), (543, 333))  # centres
LAVA_TOP = 450


def rgb(colour, factor=1.0):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(c * factor))) for c in colour)


DEFS = f"""
<defs>
  <!-- Grain and small bumps, lit from the upper left, for anything of stone. -->
  <filter id="stone" x="-20" y="-20" width="{W + 40}" height="{H + 40}" filterUnits="userSpaceOnUse"
      color-interpolation-filters="sRGB">
    <feTurbulence type="fractalNoise" baseFrequency="0.9 1.1" numOctaves="5" seed="11" result="noise"/>
    <feColorMatrix in="noise" type="matrix"
        values="0 0 0 0 0  0 0 0 0 0  0 0 0 0 0  0.5 0.3 0.2 0 0" result="height"/>
    <feDiffuseLighting in="height" surfaceScale="1.15" diffuseConstant="1.1" lighting-color="#ffffff" result="light">
      <feDistantLight azimuth="225" elevation="64"/>
    </feDiffuseLighting>
    <feTurbulence type="fractalNoise" baseFrequency="0.012 0.02" numOctaves="3" seed="5" result="blotch"/>
    <feColorMatrix in="blotch" type="matrix"
        values="0 0 0 0 0.5  0 0 0 0 0.5  0 0 0 0 0.5  0 0 0 0.55 0" result="stain"/>
    <feBlend in="SourceGraphic" in2="light" mode="multiply" result="lit"/>
    <feBlend in="lit" in2="stain" mode="soft-light" result="stained"/>
    <feComposite in="stained" in2="SourceGraphic" operator="in"/>
  </filter>
  <filter id="grain" x="-20" y="-20" width="{W + 40}" height="{H + 40}" filterUnits="userSpaceOnUse"
      color-interpolation-filters="sRGB">
    <feTurbulence type="fractalNoise" baseFrequency="1.3 0.5" numOctaves="4" seed="23" result="noise"/>
    <feColorMatrix in="noise" type="matrix"
        values="0 0 0 0 0.5  0 0 0 0 0.5  0 0 0 0 0.5  0 0 0 0.9 -0.22" result="speckle"/>
    <feBlend in="SourceGraphic" in2="speckle" mode="soft-light" result="grained"/>
    <feComposite in="grained" in2="SourceGraphic" operator="in"/>
  </filter>
  <clipPath id="doorClip"><rect x="0" y="0" width="{WALL[2]}" height="{WALL[3]}"/></clipPath>
  <filter id="soft06" x="-20" y="{LAVA_TOP - 6}" width="{W + 40}" height="30" filterUnits="userSpaceOnUse">
    <feGaussianBlur stdDeviation="0.6"/></filter>
  <linearGradient id="lavaHeat" x1="0" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="#ffc85a" stop-opacity="0.6"/><stop offset="1" stop-color="#ff9a30" stop-opacity="0"/>
  </linearGradient>
  <filter id="soft2" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="2"/></filter>
  <filter id="soft4" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="4"/></filter>
  <filter id="soft9" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="9"/></filter>
  <filter id="glow" x="-100%" y="-100%" width="300%" height="300%">
    <feGaussianBlur stdDeviation="2.2" result="b"/>
    <feMerge><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge>
  </filter>

  <linearGradient id="ledgeFace" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="{LEDGE_FACE_TOP}"/><stop offset="1" stop-color="{LEDGE_FACE_BOTTOM}"/>
  </linearGradient>
  <linearGradient id="shaft" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0" stop-color="{SANDSTONE_LIGHT}"/><stop offset="0.45" stop-color="{SANDSTONE}"/>
    <stop offset="1" stop-color="{SANDSTONE_DARK}"/>
  </linearGradient>
  <linearGradient id="shaftLit" x1="0" y1="0" x2="1" y2="0">
    <stop offset="0" stop-color="#ffffff"/><stop offset="0.5" stop-color="#fff6c8"/>
    <stop offset="1" stop-color="#f1dc8a"/>
  </linearGradient>
  <linearGradient id="goldCap" x1="0" y1="0" x2="1" y2="1">
    <stop offset="0" stop-color="#fff0b0"/><stop offset="0.5" stop-color="{GOLD}"/>
    <stop offset="1" stop-color="#7a5a1c"/>
  </linearGradient>
  <linearGradient id="lava" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffe078"/><stop offset="0.2" stop-color="#ff9a24"/>
    <stop offset="0.6" stop-color="#e4471a"/><stop offset="1" stop-color="#9c1a0c"/>
  </linearGradient>
  <linearGradient id="lavaLight" x1="0" y1="1" x2="0" y2="0">
    <stop offset="0" stop-color="#ff6a1c" stop-opacity="0.62"/>
    <stop offset="0.3" stop-color="#ff5a14" stop-opacity="0.26"/>
    <stop offset="1" stop-color="#ff4a10" stop-opacity="0"/>
  </linearGradient>
  <linearGradient id="dusk" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#05060c" stop-opacity="0.55"/>
    <stop offset="0.4" stop-color="#05060c" stop-opacity="0"/>
  </linearGradient>
  <radialGradient id="torchLight">
    <stop offset="0" stop-color="#ffc878" stop-opacity="0.75"/>
    <stop offset="0.25" stop-color="#ff9a3c" stop-opacity="0.34"/>
    <stop offset="1" stop-color="#ff7a20" stop-opacity="0"/>
  </radialGradient>
  <radialGradient id="corners" cx="0.5" cy="0.55" r="0.75">
    <stop offset="0.55" stop-color="#000" stop-opacity="0"/>
    <stop offset="1" stop-color="#000" stop-opacity="0.5"/>
  </radialGradient>
  <radialGradient id="flame" cx="0.5" cy="0.72" r="0.6">
    <stop offset="0" stop-color="#fffbe0"/><stop offset="0.35" stop-color="#ffd24a"/>
    <stop offset="0.75" stop-color="#ff7a1a"/><stop offset="1" stop-color="#d8300c" stop-opacity="0.85"/>
  </radialGradient>
  <linearGradient id="niche" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#050507"/><stop offset="1" stop-color="#15141a"/>
  </linearGradient>
</defs>
"""


# ---- The wall ----

def blocks(top, bottom, course, block, seed):
    """Courses of stone blocks, each a little lighter or darker than the next,
    with a lit edge above and to the left and a shaded one below and right."""
    rng = random.Random(seed)
    out = []
    y = top
    row = 0
    while y < bottom:
        tall = min(course, bottom - y)
        x = -(block // 2) if row % 2 else 0
        while x < W:
            tone = rgb(STONE, rng.uniform(0.86, 1.12))
            out.append(f'<rect x="{x + 0.5}" y="{y + 0.5}" width="{block - 1}" height="{tall - 1}" fill="{tone}"/>')
            out.append(f'<path d="M{x + 0.5},{y + tall - 0.5} V{y + 0.9} H{x + block - 0.5}" fill="none" '
                       f'stroke="#fff" stroke-opacity="0.13" stroke-width="0.8"/>')
            out.append(f'<path d="M{x + 0.9},{y + tall - 0.9} H{x + block - 0.9} V{y + 0.9}" fill="none" '
                       f'stroke="#000" stroke-opacity="0.4" stroke-width="0.8"/>')
            x += block
        y += tall
        row += 1
    return "".join(out)


def stripe(y):
    """The band of lapis between two gold lines that runs round the hall."""
    return (f'<rect x="0" y="{y}" width="{W}" height="9" fill="{LAPIS}"/>'
            f'<rect x="0" y="{y}" width="{W}" height="1.6" fill="{GOLD}"/>'
            f'<rect x="0" y="{y + 7.4}" width="{W}" height="1.6" fill="{GOLD_DIM}"/>'
            f'<rect x="0" y="{y + 9}" width="{W}" height="1.5" fill="#000" opacity="0.5"/>')


# ---- The signs of the friezes, each drawn in a box of 24 by 24 ----

def sign_ankh(c):
    return (f'<g fill="none" stroke="{c}" stroke-width="2.4" stroke-linecap="round">'
            f'<ellipse cx="12" cy="7" rx="3.6" ry="5"/><path d="M12,12 V23 M5.5,14.5 H18.5"/></g>')


def sign_eye(c):
    return (f'<g fill="none" stroke="{c}" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round">'
            f'<path d="M2,11 Q12,3 22,11 Q12,17 2,11 Z"/><path d="M1,7 Q12,0 23,7"/>'
            f'<path d="M12,15 V21 M15,14.5 Q18,22 23,20"/></g><circle cx="12" cy="10.6" r="2.7" fill="{c}"/>')


def sign_water(c):
    rows = "".join(f'<path d="M1,{y} l3.6,-3 l3.6,3 l3.6,-3 l3.6,3 l3.6,-3 l3.6,3"/>' for y in (8, 14, 20))
    return f'<g fill="none" stroke="{c}" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round">{rows}</g>'


def sign_falcon(c):
    return (f'<path fill="{c}" d="M7,3 Q11,1 13,4 L16,5.5 L13,6.5 Q14,10 18,14 L23,21 L18,19 L13,20.5 L12,23.5 '
            f'H9.5 L10,20 Q5,17 5.5,10 Q5.5,6 7,3 Z"/>')


def sign_sun(c):
    return (f'<circle cx="12" cy="12" r="4.6" fill="{c}"/>'
            f'<path fill="none" stroke="{c}" stroke-width="1.8" stroke-linecap="round" '
            f'd="M2,13 Q7,6 7.4,12 M22,13 Q17,6 16.6,12 M3,17 H9 M15,17 H21"/>')


def sign_reed(c):
    return (f'<path fill="{c}" d="M11,23 V9 Q7,7 9,1 Q15,3 13,9 V23 Z"/>'
            f'<path fill="none" stroke="{c}" stroke-width="1.6" stroke-linecap="round" d="M6,23 H18"/>')


SIGNS = (
    (sign_falcon, GOLD), (sign_falcon, GOLD), (sign_water, TURQUOISE), (sign_eye, GOLD),
    (sign_ankh, TERRACOTTA), (sign_reed, TURQUOISE), (sign_sun, GOLD), (sign_falcon, GOLD),
    (sign_water, TURQUOISE), (sign_ankh, TURQUOISE), (sign_eye, TERRACOTTA), (sign_reed, GOLD),
)


def frieze(top, tall, opacity, shift):
    """A band of signs. `tall` is the band's height; the signs take most of it."""
    size = tall - 8
    step = size + 9
    out = [f'<rect x="0" y="{top}" width="{W}" height="{tall}" fill="#0c0f1c"/>',
           f'<rect x="0" y="{top}" width="{W}" height="1.6" fill="{GOLD_DIM}"/>',
           f'<rect x="0" y="{top + tall - 1.6}" width="{W}" height="1.6" fill="{GOLD_DIM}"/>',
           f'<g opacity="{opacity}">']
    x = shift
    i = 0
    while x < W:
        draw, colour = SIGNS[i % len(SIGNS)]
        out.append(f'<g transform="translate({x},{top + 4}) scale({size / 24})">{draw(colour)}</g>')
        x += step
        i += 1
    out.append("</g>")
    return "".join(out)


# ---- Ledges ----

def ledge_shadow(box):
    left, top, right, bottom = box
    return (f'<rect x="{left + 5}" y="{bottom - 2}" width="{right - left - 2}" height="11" fill="#000" '
            f'opacity="0.55" filter="url(#soft4)"/>')


def ledge(box):
    """A slab of pale stone: the lit top the birds stand on, and its face."""
    left, top, right, bottom = box
    wide = right - left
    out = [
        f'<rect x="{left}" y="{top}" width="{wide}" height="{bottom - top}" rx="1.2" fill="url(#ledgeFace)"/>',
        f'<rect x="{left}" y="{top}" width="{wide}" height="3.4" rx="1.2" fill="{LEDGE_TOP}"/>',
        f'<rect x="{left}" y="{top + 3.4}" width="{wide}" height="0.9" fill="#fff" opacity="0.35"/>',
        f'<rect x="{left}" y="{top + 7}" width="{wide}" height="1.1" fill="#000" opacity="0.16"/>',
        f'<rect x="{left}" y="{bottom - 1.6}" width="{wide}" height="1.6" fill="#000" opacity="0.4"/>',
    ]
    for end in (left, right):
        if 0 < end < W:
            x = end - 1.6 if end == right else end
            out.append(f'<rect x="{x}" y="{top + 3.4}" width="1.6" height="{bottom - top - 3.4}" fill="#000" '
                       f'opacity="0.25"/>')
    return f'<g filter="url(#grain)">{"".join(out)}</g>'


# ---- Niches, torches, statues ----

def niche(cx, top, wide, tall):
    """An arched recess in the wall, with its frame."""
    left = cx - wide / 2
    arch = wide / 2
    d = (f'M{left},{top + tall} V{top + arch} A{arch},{arch} 0 0 1 {left + wide},{top + arch} '
         f'V{top + tall} Z')
    frame_left = left - 5
    frame = (f'<rect x="{frame_left}" y="{top - 6}" width="{wide + 10}" height="{tall + 11}" rx="1" '
             f'fill="{rgb(STONE, 1.18)}"/>'
             f'<rect x="{frame_left}" y="{top - 6}" width="{wide + 10}" height="{tall + 11}" rx="1" fill="none" '
             f'stroke="#000" stroke-opacity="0.5" stroke-width="1"/>')
    inside = (f'<path d="{d}" fill="url(#niche)"/>'
              f'<path d="{d}" fill="none" stroke="#000" stroke-width="2.4" stroke-opacity="0.8"/>'
              f'<path d="M{left + wide},{top + arch} V{top + tall} H{left}" fill="none" stroke="#fff" '
              f'stroke-opacity="0.12" stroke-width="0.8"/>')
    return f'<g filter="url(#stone)">{frame}</g>{inside}'


def statue(cx, bottom, facing):
    """A falcon of dark blue stone, standing in its niche."""
    flip = -1 if facing < 0 else 1
    return (f'<g transform="translate({cx},{bottom}) scale({flip * 1.35},1.35) translate(-12,-24)">'
            f'<path fill="#1c2a6a" d="M7,3 Q11,1 13,4 L16,5.5 L13,6.5 Q14,10 18,14 L23,21 L18,19 L13,20.5 '
            f'L12,23.5 H9.5 L10,20 Q5,17 5.5,10 Q5.5,6 7,3 Z"/>'
            f'<path fill="none" stroke="#5a74d8" stroke-opacity="0.55" stroke-width="0.7" '
            f'd="M7,3 Q5.5,6 5.5,10 Q5,17 10,20"/><circle cx="10.6" cy="4.3" r="0.8" fill="{GOLD}"/></g>')


def torch(cx, cy):
    """A bronze torch on a staff. The flame itself is drawn by the game."""
    return (f'<rect x="{cx - 1.3}" y="{cy + 6}" width="2.6" height="26" rx="1" fill="#5d3b1c"/>'
            f'<rect x="{cx - 1.3}" y="{cy + 6}" width="0.9" height="26" fill="#c08a4a" opacity="0.7"/>'
            f'<path d="M{cx - 5.5},{cy + 3} H{cx + 5.5} L{cx + 3},{cy + 9} H{cx - 3} Z" fill="#8a5a22"/>'
            f'<path d="M{cx - 5.5},{cy + 3} H{cx + 5.5}" stroke="#f0c070" stroke-width="1.1"/>')


def flame(cx, cy, size=1.0):
    return (f'<g transform="translate({cx},{cy}) scale({size})" filter="url(#glow)">'
            f'<path fill="url(#flame)" d="M0,-10 C3,-5 6.5,-2 5.6,3 C5,6.6 2.6,8 0,8 C-2.6,8 -5,6.6 -5.6,3 '
            f'C-6.2,-0.6 -2.6,-3.4 0,-10 Z"/>'
            f'<path fill="#fffde8" opacity="0.9" d="M0,-2 C1.6,0.6 2.8,2 2.4,4.4 C2,6.2 1,6.8 0,6.8 '
            f'C-1,6.8 -2,6.2 -2.4,4.4 C-2.8,2.6 -1.2,1 0,-2 Z"/></g>')


# ---- The wall that sinks, and what is carved above it ----

def door_frame():
    left, top, wide, tall = WALL
    rim = 11  # how wide the moulding is
    outer = (left - rim, top - rim, wide + 2 * rim, tall + 2 * rim)
    out = [
        # Its shadow on the wall.
        f'<rect x="{outer[0] + 3}" y="{outer[1] + 4}" width="{outer[2]}" height="{outer[3]}" fill="#000" '
        f'opacity="0.5" filter="url(#soft4)"/>',
        f'<g filter="url(#stone)"><rect x="{outer[0]}" y="{outer[1]}" width="{outer[2]}" height="{outer[3]}" '
        f'fill="{rgb(STONE, 1.32)}"/></g>',
        # Lit above and to the left, shaded below and to the right.
        f'<path d="M{outer[0]},{outer[1] + outer[3]} V{outer[1]} H{outer[0] + outer[2]}" fill="none" stroke="#fff" '
        f'stroke-opacity="0.3" stroke-width="1.2"/>',
        f'<path d="M{outer[0]},{outer[1] + outer[3]} H{outer[0] + outer[2]} V{outer[1]}" fill="none" stroke="#000" '
        f'stroke-opacity="0.55" stroke-width="1.2"/>',
        f'<rect x="{left - 4}" y="{top - 4}" width="{wide + 8}" height="{tall + 8}" fill="none" stroke="#000" '
        f'stroke-opacity="0.35" stroke-width="1"/>',
        # What is behind the wall when it has sunk: the dark.
        f'<rect x="{left}" y="{top}" width="{wide}" height="{tall}" fill="#08080b"/>',
        f'<rect x="{left}" y="{top}" width="{wide}" height="7" fill="#000" opacity="0.6"/>',
    ]
    return "".join(out)


def door():
    """The slab itself, drawn at 0,0: the game moves it."""
    _, _, wide, tall = WALL
    rng = random.Random(4)
    out = ['<g clip-path="url(#doorClip)"><g filter="url(#stone)">',
           f'<rect x="0" y="0" width="{wide}" height="{tall}" fill="{rgb(STONE, 1.06)}"/>']
    # Four courses of large blocks.
    course = tall / 4
    for row in range(4):
        y = row * course
        x = -38 if row % 2 else 0
        while x < wide:
            tone = rgb(STONE, rng.uniform(0.98, 1.16))
            out.append(f'<rect x="{x + 0.5}" y="{y + 0.5}" width="76" height="{course - 1}" fill="{tone}"/>')
            out.append(f'<path d="M{x + 0.5},{y + course - 0.5} V{y + 0.9} H{x + 76.5}" fill="none" stroke="#fff" '
                       f'stroke-opacity="0.14" stroke-width="0.8"/>')
            out.append(f'<path d="M{x + 0.9},{y + course - 0.9} H{x + 76.1} V{y + 0.9}" fill="none" stroke="#000" '
                       f'stroke-opacity="0.4" stroke-width="0.8"/>')
            x += 77
    out.append("</g></g>")
    out.append(name_plate())
    out.append(f'<rect x="0" y="0" width="{wide}" height="{tall}" fill="none" stroke="#000" stroke-opacity="0.6" '
               f'stroke-width="1.6"/>')
    return "".join(out)


NAME_PLATE = (26, 26, WALL[2] - 52, 62)  # left, top, width, height, on the slab


def name_plate():
    """The name, and under it which Glypha this is, inlaid in gold, in a border."""
    left, top, wide, tall = NAME_PLATE
    return (f'<rect x="{left}" y="{top}" width="{wide}" height="{tall}" rx="3" fill="#0d1022" opacity="0.82"/>'
            f'<rect x="{left}" y="{top}" width="{wide}" height="{tall}" rx="3" fill="none" stroke="{GOLD}" '
            f'stroke-width="1.4"/>'
            f'<rect x="{left + 3}" y="{top + 3}" width="{wide - 6}" height="{tall - 6}" rx="2" fill="none" '
            f'stroke="{GOLD_DIM}" stroke-width="0.7"/>'
            f'<text x="{left + wide / 2 + 2.5}" y="{top + 33}" text-anchor="middle" '
            f'font-family="Avenir Next, Helvetica Neue, Arial" font-weight="800" font-size="27" letter-spacing="5" '
            f'fill="{GOLD}">GLYPHA</text>'
            f'<text x="{left + wide / 2 + 1.2}" y="{top + 50}" text-anchor="middle" '
            f'font-family="Avenir Next, Helvetica Neue, Arial" font-weight="700" font-size="11.5" letter-spacing="2.4" '
            f'fill="{GOLD}">TEMPLE LANCERS</text>')


def figures():
    """tools/draw-sprites.py, for a shape the hall shares with a figure."""
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "draw-sprites.py")
    spec = importlib.util.spec_from_file_location("draw_sprites", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


EYE_HOME = (296, 97)  # where the Eye appears (_init_eye in core/rules.gd)


def carved_eye():
    """The eye over the wall, cut into the stone: the Eye that hunts comes out
    of it, so it has the Eye's own lines, in the place where the Eye appears."""
    sprites = figures()
    lids = sprites.lid_path(1.0)

    def cut(colour):
        out = [f'<path d="{lids}" fill="none" stroke="{colour}" stroke-width="2.3" stroke-linejoin="round"/>',
               sprites.dot(*sprites.EYE_MIDDLE, 3.6, colour), '<g clip-path="url(#underTheEye)">']
        for line in sprites.SNAKES:
            along = sprites.curve_points(line)
            d = "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in along)
            out.append(f'<path d="{d}" fill="none" stroke="{colour}" stroke-width="2.0" stroke-linecap="round" '
                       f'stroke-linejoin="round"/>')
            out.append(sprites.dot(*along[-1], 1.8, colour))
        return "".join(out) + "</g>"

    # The snakes hang from behind the eye: they are cut only where the eye is not.
    return (f'<clipPath id="underTheEye"><path clip-rule="evenodd" d="M-8 -8 H56 V40 H-8 Z {lids}"/></clipPath>'
            f'<g transform="translate({EYE_HOME[0]},{EYE_HOME[1]})">'
            f'<g transform="translate(0.45,0.55)" opacity="0.2">{cut("#ffffff")}</g>'
            f'<g opacity="0.5">{cut("#0a0b10")}</g></g>')


# ---- Obelisks ----

def obelisk(left, lit):
    right = left + 21
    cx = left + 10.5
    shaft = "url(#shaftLit)" if lit else "url(#shaft)"
    out = []
    body = (f'<path d="M{left},460 V269 L{cx},250 L{right},269 V460 Z" fill="{shaft}"/>')
    out.append(body if lit else f'<g filter="url(#grain)">{body}</g>')
    # The cap of gold.
    out.append(f'<path d="M{left},269 L{cx},250 L{right},269 Z" fill="{"#ffffff" if lit else "url(#goldCap)"}"/>')
    out.append(f'<path d="M{left},269 H{right}" stroke="#000" stroke-opacity="0.35" stroke-width="0.8"/>')
    # Panels cut into the shaft, a sign in each.
    signs = (sign_ankh, sign_falcon, sign_water, sign_eye, sign_reed)
    ink = "#e9d488" if lit else "#3d3524"
    for i, draw in enumerate(signs):
        top = 276 + i * 36
        out.append(f'<rect x="{left + 3}" y="{top}" width="15" height="30" rx="1.5" fill="#000" '
                   f'opacity="{0.06 if lit else 0.2}"/>')
        out.append(f'<rect x="{left + 3}" y="{top}" width="15" height="30" rx="1.5" fill="none" stroke="#000" '
                   f'stroke-opacity="{0.15 if lit else 0.4}" stroke-width="0.7"/>')
        out.append(f'<g transform="translate({left + 4.5},{top + 9}) scale(0.5)">{draw(ink)}</g>')
    out.append(f'<path d="M{left + 0.5},460 V269.5" stroke="#fff" stroke-opacity="0.35" stroke-width="0.9"/>')
    out.append(f'<path d="M{right - 0.5},460 V269.5" stroke="#000" stroke-opacity="0.4" stroke-width="0.9"/>')
    if lit:
        return f'<g filter="url(#glow)">{"".join(out)}</g>'
    return "".join(out)


def obelisk_shadow(left):
    return (f'<path d="M{left + 21},460 V276 L{left + 40},300 V460 Z" fill="#000" opacity="0.42" '
            f'filter="url(#soft4)"/>')


# ---- Lava ----

def lava_strip():
    """The lava's surface, the whole width of the screen: flat and thick, with a
    bright rim, hot streaks under it and darker crust adrift lower down. What
    lies near an end is drawn again at the other, so the game can slide the
    picture sideways for ever. The bubbles are the game's."""
    rng = random.Random(9)
    out = [f'<rect x="0" y="{LAVA_TOP}" width="{W}" height="{H - LAVA_TOP + 2}" fill="url(#lava)"/>']

    def adrift(cx, cy, rx, ry, colour, opacity):
        for x in (cx - W, cx, cx + W):
            if -rx < x < W + rx:
                out.append(f'<ellipse cx="{x:.1f}" cy="{cy:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{colour}" '
                           f'opacity="{opacity:.2f}"/>')

    out.append('<g filter="url(#soft06)">')
    for _ in range(36):
        adrift(rng.uniform(0, W), rng.uniform(454.5, 459.5), rng.uniform(5, 17), rng.uniform(0.9, 2.1),
               "#6e1206", rng.uniform(0.3, 0.6))
    for _ in range(20):
        adrift(rng.uniform(0, W), rng.uniform(451.6, 453.4), rng.uniform(4, 12), rng.uniform(0.45, 0.9),
               "#fff3b0", rng.uniform(0.3, 0.65))
    out.append("</g>")
    # The rim, and the heat just above it.
    out.append(f'<rect x="0" y="{LAVA_TOP - 3}" width="{W}" height="3" fill="url(#lavaHeat)"/>')
    out.append(f'<rect x="0" y="{LAVA_TOP}" width="{W}" height="1.1" fill="#fff6c0"/>')
    return "".join(out)


def lava():
    """The lava as the game shows it: left and right of the plate, which stands in it."""
    return (f'<clipPath id="lavaSides"><rect x="0" y="{LAVA_TOP - 4}" width="214" height="20"/>'
            f'<rect x="425" y="{LAVA_TOP - 4}" width="215" height="20"/></clipPath>'
            f'<g clip-path="url(#lavaSides)">{lava_strip()}</g>')


# ---- The plate that shows lives, score and level ----

def plate():
    left, right = 214, 425
    top = 440
    out = [f'<g filter="url(#stone)"><rect x="{left}" y="{top}" width="{right - left}" height="18" rx="2" '
           f'fill="{SANDSTONE}"/></g>',
           f'<rect x="{left}" y="{top}" width="{right - left}" height="18" rx="2" fill="none" stroke="#000" '
           f'stroke-opacity="0.55" stroke-width="1"/>']
    for cell_left, cell_wide in ((219, 44), (269, 80), (355, 65)):
        out.append(f'<rect x="{cell_left}" y="{top + 2.5}" width="{cell_wide}" height="13" rx="1.5" fill="#14110b" '
                   f'opacity="0.86"/>')
    out.append(f'<g transform="translate(248,{top + 3.4}) scale(0.47)">{sign_ankh(GOLD)}</g>')
    out.append(f'<path d="M409,{top + 13} l5,-9 l5,9 Z" fill="none" stroke="{GOLD}" stroke-width="1.2" '
               f'stroke-linejoin="round"/>')
    return "".join(out)


# ---- The pictures ----

def hall():
    """Everything that stands still behind the birds."""
    out = [f'<rect width="{W}" height="{H}" fill="{MORTAR}"/>']
    wall = [blocks(96, 416, 32, 64, 1), blocks(54, 70, 16, 64, 2), blocks(82, 96, 14, 64, 3)]
    out.append(f'<g filter="url(#stone)">{"".join(wall)}</g>')
    # The moulding under the upper frieze, and the stripes round the hall.
    out.append(f'<g filter="url(#stone)"><rect x="0" y="47" width="{W}" height="7" fill="{rgb(STONE, 1.5)}"/></g>')
    out.append(f'<rect x="0" y="54" width="{W}" height="2.5" fill="#000" opacity="0.55"/>')
    out.append(stripe(71))
    out.append(stripe(326))
    out.append(f'<rect x="0" y="0" width="{W}" height="12" fill="#07080d"/>')
    out.append(frieze(12, 35, 0.9, -6))
    out.append(frieze(416, 31, 0.5, 4))

    out.append(door_frame())
    out.append(carved_eye())

    for cx, facing in ((95, 1), (543, -1)):
        out.append(niche(cx, 236, 30, 46))
        out.append(statue(cx, 281, facing))
        out.append(niche(cx, 310, 30, 60))
        out.append(torch(cx, 337))

    for left in OBELISKS:
        out.append(obelisk_shadow(left))
    for box in (LOWER_LEFT, LOWER_RIGHT, BOTTOM):
        out.append(ledge_shadow(box))
    for box in (LOWER_LEFT, LOWER_RIGHT, BOTTOM):
        out.append(ledge(box))
    out.append(plate())

    # The light: dark above, the torches' pools, the lava's glow from below, dark corners.
    out.append(f'<rect width="{W}" height="{H}" fill="url(#dusk)"/>')
    for cx, cy in FLAMES:
        out.append(f'<circle cx="{cx}" cy="{cy}" r="118" fill="url(#torchLight)" style="mix-blend-mode:screen"/>')
    out.append(f'<rect x="0" y="330" width="{W}" height="130" fill="url(#lavaLight)" style="mix-blend-mode:screen"/>')
    out.append(f'<rect width="{W}" height="{H}" fill="url(#corners)"/>')
    return "".join(out)


def upper_ledge(box):
    """A ledge that is not there on every level, with its shadow, on nothing."""
    return ledge_shadow(box) + ledge(box)


# The perch a rider comes back on when many birds are out: a short slab let
# down from above on two chains. Drawn where its picture's corner is the
# screen's top; the game puts it over the rider's place.
PERCH = (6, 47, 66, 55)  # the slab: left, top, right, bottom
PERCH_CHAINS = (13, 59)
PERCH_PICTURE = (84, 72)


def chain(x, top, bottom):
    """Links of bronze, one seen from the front, the next from its side."""
    out = []
    y = bottom
    front = True
    while y > top - 4:
        if front:
            out.append(f'<ellipse cx="{x}" cy="{y - 2.1}" rx="1.45" ry="2.5" fill="none" stroke="#3b2f14" '
                       f'stroke-width="1.5"/>'
                       f'<ellipse cx="{x}" cy="{y - 2.1}" rx="1.45" ry="2.5" fill="none" stroke="{GOLD_DIM}" '
                       f'stroke-width="0.85"/>'
                       f'<path d="M {x - 1.45} {y - 3.3} A 1.45 2.5 0 0 1 {x} {y - 4.6}" fill="none" '
                       f'stroke="{GOLD}" stroke-width="0.5" stroke-linecap="round"/>')
        else:
            out.append(f'<rect x="{x - 0.75}" y="{y - 4.6}" width="1.5" height="5" rx="0.7" fill="#3b2f14"/>'
                       f'<rect x="{x - 0.4}" y="{y - 4.3}" width="0.8" height="4.4" rx="0.4" fill="{GOLD_DIM}"/>')
        y -= 3.5
        front = not front
    return "".join(out)


def perch():
    left, top, right, bottom = PERCH
    rings = "".join(f'<circle cx="{x}" cy="{top + 0.6}" r="1.5" fill="#3b2f14"/>'
                    f'<circle cx="{x}" cy="{top + 0.6}" r="0.8" fill="{GOLD_DIM}"/>' for x in PERCH_CHAINS)
    return (ledge_shadow(PERCH) + "".join(chain(x, 0, top + 0.6) for x in PERCH_CHAINS)
            + ledge(PERCH) + rings)


def sample():
    """The whole hall at once, to look at: as in a game with every ledge."""
    out = [hall()]
    for box in (UPPER_LEFT, UPPER_RIGHT, MIDDLE):
        out.append(upper_ledge(box))
    left, top, _, _ = WALL
    out.append(f'<g transform="translate({left},{top})">{door()}</g>')
    for cx, cy in FLAMES:
        out.append(flame(cx, cy))
    for x in OBELISKS:
        out.append(obelisk(x, False))
    out.append(lava())
    return "".join(out)


# name: (what to draw, left, top, width, height)
PICTURES = {
    "hall": (hall, 0, 0, W, H),
    "ledge_upper_left": (lambda: upper_ledge(UPPER_LEFT), 0, 100, 170, 40),
    "ledge_upper_right": (lambda: upper_ledge(UPPER_RIGHT), 470, 100, 170, 40),
    "ledge_middle": (lambda: upper_ledge(MIDDLE), 223, 185, 200, 40),
    "door": (door, 0, 0, WALL[2], WALL[3]),
    "obelisks": (lambda: "".join(obelisk(x, False) for x in OBELISKS), 150, 240, 340, 220),
    "obelisks_lit": (lambda: "".join(obelisk(x, True) for x in OBELISKS), 150, 240, 340, 220),
    "lava": (lava_strip, 0, 446, W, 14),
    "flame": (lambda: flame(16, 18), 0, 0, 32, 32),
    "perch": (perch, 0, 0, PERCH_PICTURE[0], PERCH_PICTURE[1]),
    "sample": (sample, 0, 0, W, H),
    "launch": (name_plate, NAME_PLATE[0] - 2, NAME_PLATE[1] - 2, NAME_PLATE[2] + 4, NAME_PLATE[3] + 4),
}
ONLY_BY_NAME = {"sample", "launch"}


def svg(name):
    draw, left, top, wide, tall = PICTURES[name]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{left} {top} {wide} {tall}" '
            f'width="{wide}" height="{tall}">{DEFS}{draw()}</svg>')


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else "assets/hall"
    only = sys.argv[2:] or [name for name in PICTURES if name not in ONLY_BY_NAME]
    os.makedirs(folder, exist_ok=True)
    from playwright.sync_api import sync_playwright

    shell = os.path.expanduser("~/Library/Caches/ms-playwright/chromium_headless_shell-1259/"
                               "chrome-headless-shell-mac-arm64/chrome-headless-shell")
    with sync_playwright() as p:
        browser = p.chromium.launch(executable_path=shell if os.path.exists(shell) else None)
        for name in only:
            _, _, _, wide, tall = PICTURES[name]
            page = browser.new_page(viewport={"width": math.ceil(wide), "height": math.ceil(tall)},
                                    device_scale_factor=SCALE)
            page.set_content(f'<body style="margin:0;background:transparent">{svg(name)}</body>')
            page.screenshot(path=os.path.join(folder, name + ".png"), omit_background=True,
                            clip={"x": 0, "y": 0, "width": wide, "height": tall})
            page.close()
            print(name)
        browser.close()


if __name__ == "__main__":
    main()
