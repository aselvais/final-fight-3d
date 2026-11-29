#!/usr/bin/env python3
"""Procedural asset generator for STEEL JAW.

Generates every sprite sheet, texture, font and sound used by the game, so
the art style can be tweaked from code.  Run from the project root:

    python3 tools/gen_assets.py

Outputs go to res://assets/ along with matching .import files that keep
pixel art crisp (lossless, no mipmaps, no VRAM compression).
"""
import json
import math
import os
import random
import struct
import wave

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
ASSETS = os.path.join(ROOT, "assets")
OUTLINE = (22, 14, 30, 255)

random.seed(7)


def out(*parts):
    p = os.path.join(ASSETS, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


TEX_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://{src}"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=0
"""

WAV_IMPORT = """[remap]

importer="wav"
type="AudioStreamWAV"

[deps]

source_file="res://{src}"

[params]

force/8_bit=false
force/mono=false
force/max_rate=false
force/max_rate_hz=44100
edit/trim=false
edit/normalize=false
edit/loop_mode={loop}
edit/loop_begin=0
edit/loop_end=-1
compress/mode=0
"""


# Characters, props and pickups now come from SpriteLab (tools/build_spritelab.py);
# the procedural versions are only written when this is True.
LEGACY_SPRITES = False
SPRITELAB_OWNED = {"barrel.png", "trashcan.png", "crate.png", "food_big.png", "food_small.png", "cash.png", "gem.png"}


def save_png(img, *parts):
    if not LEGACY_SPRITES and parts[0] == "sprites" and (parts[-1] in SPRITELAB_OWNED or parts[-1][:-4] in CHAR_NAMES):
        return
    p = out(*parts)
    img.save(p)
    rel = os.path.relpath(p, ROOT).replace(os.sep, "/")
    imp = p + ".import"
    if not os.path.exists(imp):
        with open(imp, "w") as f:
            f.write(TEX_IMPORT.format(src=rel))


# ---------------------------------------------------------------- colours
def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3]) + (255,)


def lerp_c(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3)) + (255,)


def post_process(img):
    """Bevel shading + 1px dark outline, classic arcade sprite look."""
    w, h = img.size
    src = img.load()
    res = img.copy()
    dst = res.load()
    for y in range(h):
        for x in range(w):
            c = src[x, y]
            if c[3] == 0:
                continue
            up = src[x, y - 1][3] if y > 0 else 0
            lf = src[x - 1, y][3] if x > 0 else 0
            dn = src[x, y + 1][3] if y < h - 1 else 0
            rt = src[x + 1, y][3] if x < w - 1 else 0
            if up == 0 or lf == 0:
                dst[x, y] = shade(c, 1.22)
            elif dn == 0 or rt == 0:
                dst[x, y] = shade(c, 0.72)
    final = res.copy()
    fd = final.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] != 0:
                    fd[x, y] = OUTLINE
                    break
    return final


# ---------------------------------------------------------------- font
GLYPHS = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01111"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    "J": ["00111", "00010", "00010", "00010", "00010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "10101", "01010"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10001", "10011", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00010", "00100", "01000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["00110", "01000", "10000", "11110", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ",": ["00000", "00000", "00000", "00000", "01100", "00100", "01000"],
    "!": ["00100", "00100", "00100", "00100", "00100", "00000", "00100"],
    "?": ["01110", "10001", "00001", "00010", "00100", "00000", "00100"],
    ":": ["00000", "01100", "01100", "00000", "01100", "01100", "00000"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    "'": ["00100", "00100", "01000", "00000", "00000", "00000", "00000"],
    "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    "(": ["00010", "00100", "01000", "01000", "01000", "00100", "00010"],
    ")": ["01000", "00100", "00010", "00010", "00010", "00100", "01000"],
    ">": ["01000", "00100", "00010", "00001", "00010", "00100", "01000"],
    "<": ["00010", "00100", "01000", "10000", "01000", "00100", "00010"],
    "=": ["00000", "00000", "11111", "00000", "11111", "00000", "00000"],
    "x": ["00000", "00000", "10001", "01010", "00100", "01010", "10001"],
    "#": ["01010", "01010", "11111", "01010", "11111", "01010", "01010"],
    "%": ["11001", "11010", "00010", "00100", "01000", "01011", "10011"],
    "*": ["00000", "10101", "01110", "11111", "01110", "10101", "00000"],
    "@": ["01110", "10001", "10111", "10101", "10111", "10000", "01110"],
}
FONT_CHARS = " ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789.,!?:-+'/()><=x#%*@"


def gen_font():
    cw, ch = 6, 8
    img = Image.new("RGBA", (cw * len(FONT_CHARS), ch), (0, 0, 0, 0))
    px = img.load()
    for i, c in enumerate(FONT_CHARS):
        g = GLYPHS.get(c)
        if not g:
            continue
        for y, row in enumerate(g):
            for x, bit in enumerate(row):
                if bit == "1":
                    px[i * cw + x, y] = (255, 255, 255, 255)
    save_png(img, "ui", "font.png")
    with open(out("ui", "font_chars.txt"), "w") as f:
        f.write(FONT_CHARS)


def draw_text(d, x, y, text, col, scale=1):
    for c in text.upper():
        g = GLYPHS.get(c)
        if g:
            for gy, row in enumerate(g):
                for gx, bit in enumerate(row):
                    if bit == "1":
                        d.rectangle([x + gx * scale, y + gy * scale,
                                     x + gx * scale + scale - 1, y + gy * scale + scale - 1], fill=col)
        x += 6 * scale


# ---------------------------------------------------------------- puppets
FRAMES = ["idle0", "idle1", "walk0", "walk1", "walk2", "walk3",
          "punch1", "punch2", "punch3", "jump", "jumpkick", "hurt",
          "fall", "down", "getup", "grab", "knee", "throw",
          "special0", "special1", "windup", "kick", "win", "grabbed"]


def V(a, length):
    r = math.radians(a)
    return (math.sin(r) * length, math.cos(r) * length)


def pose(**kw):
    base = dict(bob=0, lean=6, th_f=8, kn_f=14, th_b=-8, kn_b=12,
                sh_f=40, el_f=95, sh_b=30, el_b=100, tilt=0, mouth=False)
    base.update(kw)
    return base


POSES = {
    "idle0": pose(),
    "idle1": pose(bob=1, kn_f=22, kn_b=20, th_f=12, th_b=-4, sh_f=36, sh_b=26),
    "walk0": pose(th_f=24, kn_f=8, th_b=-22, kn_b=20),
    "walk1": pose(bob=-1, th_f=4, kn_f=20, th_b=-4, kn_b=4),
    "walk2": pose(th_f=-22, kn_f=20, th_b=24, kn_b=8, sh_f=30, sh_b=40),
    "walk3": pose(bob=-1, th_f=-4, kn_f=4, th_b=4, kn_b=20),
    "punch1": pose(lean=12, sh_f=88, el_f=4, th_f=20, kn_f=10, th_b=-18, mouth=True),
    "punch2": pose(lean=16, sh_f=20, el_f=110, sh_b=88, el_b=4, th_f=22, th_b=-20, mouth=True),
    "punch3": pose(bob=-3, lean=-4, sh_f=160, el_f=15, sh_b=10, el_b=90, th_f=10, kn_f=0, th_b=-30, kn_b=20, mouth=True),
    "jump": pose(bob=-2, th_f=50, kn_f=80, th_b=10, kn_b=90, sh_f=120, el_f=40, sh_b=100, el_b=50),
    "jumpkick": pose(lean=-14, th_f=88, kn_f=4, th_b=20, kn_b=95, sh_f=-40, el_f=60, sh_b=60, el_b=60, mouth=True),
    "hurt": pose(lean=-22, tilt=-20, sh_f=-25, el_f=40, sh_b=-45, el_b=30, th_f=14, kn_f=24, th_b=-20, kn_b=10, mouth=True),
    "getup": pose(bob=10, lean=34, th_f=70, kn_f=120, th_b=40, kn_b=120, sh_f=40, el_f=30, sh_b=30, el_b=30),
    "grab": pose(lean=12, sh_f=80, el_f=35, sh_b=70, el_b=45, th_f=16, th_b=-14),
    "knee": pose(lean=10, sh_f=75, el_f=50, sh_b=65, el_b=55, th_f=95, kn_f=120, th_b=-6, kn_b=6, mouth=True),
    "throw": pose(lean=-18, sh_f=165, el_f=10, sh_b=150, el_b=20, th_f=20, th_b=-28, mouth=True),
    "special0": pose(bob=-4, lean=0, sh_f=95, el_f=0, sh_b=-95, el_b=0, th_f=40, kn_f=60, th_b=-10, kn_b=40, mouth=True),
    "windup": pose(lean=-6, sh_f=-35, el_f=120, sh_b=20, el_b=90, th_f=14, th_b=-20),
    "kick": pose(lean=-12, th_f=90, kn_f=6, th_b=-6, kn_b=6, sh_f=30, el_f=80, sh_b=-30, el_b=50, mouth=True),
    "win": pose(sh_f=172, el_f=0, sh_b=20, el_b=80, th_f=10, th_b=-10),
    "grabbed": pose(lean=-10, tilt=-10, sh_f=-10, el_f=20, sh_b=-20, el_b=20, th_f=4, kn_f=8, th_b=-4, kn_b=8, mouth=True),
    "lying": pose(lean=0, sh_f=170, el_f=0, sh_b=150, el_b=10, th_f=6, kn_f=10, th_b=-6, kn_b=6, tilt=0),
}


class Spec:
    def __init__(self, name, **kw):
        self.name = name
        self.scale = 1.0
        self.fw, self.fh = 64, 64
        self.torso_w = 12
        self.leg_w = 5
        self.arm_w = 4
        self.head_r = 5
        self.skin = (232, 170, 120)
        self.hair = (40, 30, 30)
        self.top = (240, 240, 230)
        self.sleeve = None
        self.jacket = None  # open jacket colour over top
        self.pants = (50, 80, 160)
        self.shoes = (70, 40, 30)
        self.gloves = None
        self.belt = (60, 40, 30)
        self.hair_style = "spiky"
        self.band = None
        self.beard = None
        self.shades = False
        self.chain = None
        self.coat = None
        self.__dict__.update(kw)


def render_pose(spec, p):
    s = spec.scale
    W, H = spec.fw, spec.fh
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    thigh, shin = 11 * s, 11 * s
    torso, upper, fore = 15 * s, 8 * s, 8 * s
    ground = H - 4
    cx = W / 2
    hip = (cx, ground - thigh - shin + 2 + p["bob"] * s)
    up = V(180 + p["lean"], torso)  # torso axis (pointing up)
    sh = (hip[0] + up[0], hip[1] + up[1])

    def line(a, b, w, col):
        d.line([a, b], fill=col, width=max(1, int(round(w))))
        r = w / 2
        for q in (a, b):
            d.ellipse([q[0] - r + 0.5, q[1] - r + 0.5, q[0] + r - 0.5, q[1] + r - 0.5], fill=col)

    def leg(th, kn, dark):
        f = 0.78 if dark else 1.0
        knee = (hip[0] + V(th, thigh)[0], hip[1] + V(th, thigh)[1])
        sa = th - kn
        ank = (knee[0] + V(sa, shin)[0], knee[1] + V(sa, shin)[1])
        pc = shade(spec.pants, f)
        line(hip, knee, spec.leg_w * s, pc)
        line(knee, ank, (spec.leg_w - 0.5) * s, pc)
        toe = (ank[0] + V(sa + 90, 4 * s)[0], ank[1] + V(sa + 90, 4 * s)[1])
        line(ank, toe, 3 * s, shade(spec.shoes, f))

    def arm(sa, el, dark):
        f = 0.78 if dark else 1.0
        elb = (sh[0] + V(sa, upper)[0], sh[1] + V(sa, upper)[1])
        fa = sa + el
        hand = (elb[0] + V(fa, fore)[0], elb[1] + V(fa, fore)[1])
        sl = spec.sleeve or spec.skin
        line(sh, elb, spec.arm_w * s, shade(sl, f))
        line(elb, hand, (spec.arm_w - 0.5) * s, shade(spec.skin, f))
        g = spec.gloves or spec.skin
        r = (spec.arm_w / 2 + 1) * s
        d.ellipse([hand[0] - r, hand[1] - r, hand[0] + r, hand[1] + r], fill=shade(g, f))

    def torso_poly():
        nx, ny = math.cos(math.radians(p["lean"])), -math.sin(math.radians(p["lean"]))
        hw, sw = spec.torso_w * 0.42 * s, spec.torso_w * 0.55 * s
        poly = [(hip[0] - nx * hw, hip[1] - ny * hw), (hip[0] + nx * hw, hip[1] + ny * hw),
                (sh[0] + nx * sw, sh[1] + ny * sw), (sh[0] - nx * sw, sh[1] - ny * sw)]
        if spec.coat:
            tail = [(hip[0] - nx * hw * 1.4 - 2, hip[1] - ny * hw + 9 * s), (hip[0] + nx * hw * 1.3, hip[1] + ny * hw + 9 * s),
                    (hip[0] + nx * hw, hip[1]), (hip[0] - nx * hw, hip[1])]
            d.polygon(tail, fill=shade(spec.coat, 0.85))
        d.polygon(poly, fill=spec.top + (255,))
        if spec.jacket:
            # open jacket: back half + front panel edge, shirt visible in the middle
            j = spec.jacket + (255,)
            d.polygon([poly[0], (hip[0] - nx * hw * 0.1, hip[1] - ny * hw * 0.1),
                       (sh[0] - nx * sw * 0.15, sh[1] - ny * sw * 0.15), poly[3]], fill=j)
            d.polygon([(hip[0] + nx * hw * 0.55, hip[1] + ny * hw * 0.55), poly[1], poly[2],
                       (sh[0] + nx * sw * 0.6, sh[1] + ny * sw * 0.6)], fill=j)
        if spec.chain:
            c0 = (sh[0] - nx * sw * 0.5 + up[0] * -0.1, sh[1] + 1)
            d.line([(sh[0] - nx * 3 * s, sh[1] + 2), (sh[0] + nx * 1 * s + V(p["lean"], 5 * s)[0] * 0 , sh[1] + 6 * s),
                    (sh[0] + nx * 4 * s, sh[1] + 2)], fill=spec.chain + (255,), width=1)
        # belt
        bp = (hip[0] + up[0] * 0.12, hip[1] + up[1] * 0.12)
        d.line([(bp[0] - nx * hw * 1.05, bp[1] - ny * hw), (bp[0] + nx * hw * 1.05, bp[1] + ny * hw)],
               fill=spec.belt + (255,), width=max(2, int(2 * s)))

    def head():
        hd = V(180 + p["lean"] + p["tilt"], (2 + spec.head_r) * s)
        hc = (sh[0] + hd[0], sh[1] + hd[1])
        r = spec.head_r * s
        line(sh, hc, 3 * s, spec.skin + (255,))
        hs = spec.hair_style
        hair = spec.hair + (255,)
        if hs == "long":
            d.rectangle([hc[0] - r - 1, hc[1] - 1, hc[0] - 1, hc[1] + r + 4 * s], fill=hair)
        d.ellipse([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], fill=spec.skin + (255,))
        # hair cap
        if hs in ("spiky", "slick", "long", "mohawk", "afro"):
            if hs == "afro":
                d.ellipse([hc[0] - r - 2, hc[1] - r - 3, hc[0] + r, hc[1] + 1], fill=hair)
            elif hs == "mohawk":
                d.rectangle([hc[0] - r, hc[1] - r + 1, hc[0] + r * 0.2, hc[1] - r + 2], fill=shade(spec.hair, 0.5))
                for i in range(5):
                    xx = hc[0] - r * 0.7 + i * r * 0.32
                    d.polygon([(xx - 1.5, hc[1] - r + 1), (xx + 1.5, hc[1] - r + 1), (xx - 1, hc[1] - r - 5 * s + abs(i - 2))],
                              fill=hair)
            else:
                d.chord([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], 180, 360, fill=hair)
                d.rectangle([hc[0] - r, hc[1] - 1, hc[0] - r * 0.4, hc[1] + r * 0.4], fill=hair)
                if hs == "spiky":
                    for i in range(4):
                        bx = hc[0] - r + i * r * 0.55
                        d.polygon([(bx, hc[1] - r + 2), (bx + 3, hc[1] - r + 1), (bx - 3, hc[1] - r - 3)], fill=hair)
                if hs == "slick":
                    d.polygon([(hc[0] - r, hc[1] - r * 0.4), (hc[0] - r - 3, hc[1] + 1), (hc[0] - r, hc[1] + 2)], fill=hair)
        elif hs == "bald":
            d.point((hc[0] + r * 0.2, hc[1] - r + 2), fill=(255, 240, 220, 255))
        if spec.beard:
            d.chord([hc[0] - r, hc[1] - r, hc[0] + r, hc[1] + r], 10, 120, fill=spec.beard + (255,))
        ex, ey = hc[0] + r * 0.5, hc[1] - r * 0.15
        if spec.shades:
            d.rectangle([ex - 2 * s, ey - 1, ex + 2 * s, ey], fill=(20, 20, 30, 255))
            d.point((ex + 1, ey - 1), fill=(120, 220, 255, 255))
        else:
            d.point((ex, ey), fill=(20, 15, 25, 255))
            d.point((ex - 1, ey - 2), fill=shade(spec.hair, 0.6))
            d.point((ex, ey - 2), fill=shade(spec.hair, 0.6))
        if p["mouth"]:
            d.point((hc[0] + r * 0.65, hc[1] + r * 0.45), fill=(120, 30, 30, 255))
        if spec.band:
            b = spec.band + (255,)
            d.line([(hc[0] - r, hc[1] - r * 0.45), (hc[0] + r, hc[1] - r * 0.45)], fill=b, width=2)
            d.line([(hc[0] - r, hc[1] - r * 0.4), (hc[0] - r - 5 * s, hc[1] + 1 - p["lean"] * 0.05)], fill=b, width=1)
            d.line([(hc[0] - r, hc[1] - r * 0.3), (hc[0] - r - 4 * s, hc[1] + 3)], fill=b, width=1)

    arm(p["sh_b"], p["el_b"], True)
    leg(p["th_b"], p["kn_b"], True)
    leg(p["th_f"], p["kn_f"], False)
    torso_poly()
    head()
    arm(p["sh_f"], p["el_f"], False)
    return img


def rot_about(img, angle, cx, cy, dx=0, dy=0):
    r = img.rotate(angle, resample=Image.NEAREST, center=(cx, cy), translate=(dx, dy))
    return r


def gen_character(spec):
    W, H = spec.fw, spec.fh
    sheet = Image.new("RGBA", (W * len(FRAMES), H), (0, 0, 0, 0))
    for i, name in enumerate(FRAMES):
        if name == "fall":
            fr = rot_about(render_pose(spec, POSES["hurt"]), 40, W / 2, H - 4, 4, -6)
        elif name == "down":
            body = 46 * spec.scale
            fr = rot_about(render_pose(spec, POSES["lying"]), 90, W / 2, H - 4, body * 0.45, -spec.torso_w * 0.5 * spec.scale)
        elif name == "special1":
            fr = render_pose(spec, POSES["special0"]).transpose(Image.FLIP_LEFT_RIGHT)
        else:
            fr = render_pose(spec, POSES[name])
        sheet.paste(post_process(fr), (i * W, 0))
    save_png(sheet, "sprites", spec.name + ".png")
    return {"frame_w": W, "frame_h": H, "frames": FRAMES}


CHARACTERS = [
    Spec("dex", top=(236, 232, 214), jacket=(196, 58, 40), sleeve=(196, 58, 40), pants=(52, 74, 140),
         shoes=(88, 52, 30), gloves=(40, 40, 46), hair=(36, 28, 26), band=(240, 200, 40), torso_w=13,
         hair_style="spiky"),
    Spec("punk", top=(36, 34, 44), sleeve=None, pants=(70, 120, 60), shoes=(30, 30, 30),
         hair=(220, 60, 200), hair_style="mohawk", skin=(220, 160, 120), torso_w=10, leg_w=4.5, arm_w=3.6),
    Spec("punk2", top=(200, 180, 40), sleeve=None, pants=(40, 40, 50), shoes=(150, 30, 30),
         hair=(60, 220, 120), hair_style="mohawk", skin=(160, 105, 70), torso_w=10, leg_w=4.5, arm_w=3.6),
    Spec("slick", top=(240, 236, 228), jacket=(150, 30, 60), sleeve=(150, 30, 60), pants=(150, 30, 60),
         shoes=(20, 20, 20), hair=(20, 20, 24), hair_style="slick", shades=True, skin=(225, 180, 140),
         torso_w=10, leg_w=4.2, arm_w=3.4, chain=(240, 210, 60)),
    Spec("bruiser", scale=1.18, fw=80, fh=76, top=(220, 170, 40), pants=(90, 70, 50), shoes=(40, 30, 25),
         hair_style="bald", skin=(200, 140, 100), beard=(80, 50, 30), torso_w=17, leg_w=6.5, arm_w=5.5,
         gloves=(60, 60, 60), belt=(30, 30, 30)),
    Spec("boss", scale=1.32, fw=88, fh=84, top=(40, 30, 50), coat=(90, 40, 120), jacket=(90, 40, 120),
         sleeve=(90, 40, 120), pants=(30, 26, 40), shoes=(10, 10, 10), hair=(220, 220, 230), hair_style="slick",
         skin=(210, 160, 120), torso_w=15, leg_w=5.5, arm_w=5, gloves=(220, 200, 80), chain=(250, 220, 70),
         shades=True, beard=(200, 200, 210)),
]


# ---------------------------------------------------------------- props / fx
def gen_props():
    # oil drum
    img = Image.new("RGBA", (22, 30), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([2, 3, 19, 28], fill=(180, 70, 40, 255))
    for y in (8, 16, 23):
        d.line([(2, y), (19, y)], fill=(120, 40, 25, 255))
    d.ellipse([2, 1, 19, 6], fill=(100, 40, 30, 255))
    d.rectangle([5, 10, 9, 14], fill=(230, 200, 60, 255))
    save_png(post_process(img), "sprites", "barrel.png")
    # trash can
    img = Image.new("RGBA", (20, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([3, 6, 16, 24], fill=(130, 140, 150, 255))
    for x in (6, 9, 12, 15):
        d.line([(x, 7), (x, 23)], fill=(100, 110, 120, 255))
    d.rectangle([1, 3, 18, 6], fill=(150, 160, 170, 255))
    d.rectangle([8, 1, 11, 3], fill=(150, 160, 170, 255))
    save_png(post_process(img), "sprites", "trashcan.png")
    # wooden crate
    img = Image.new("RGBA", (26, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([1, 1, 24, 22], fill=(170, 120, 60, 255))
    d.rectangle([3, 3, 22, 20], outline=(120, 80, 40, 255))
    d.line([(3, 3), (22, 20)], fill=(120, 80, 40, 255), width=2)
    save_png(post_process(img), "sprites", "crate.png")
    # debris chunk
    img = Image.new("RGBA", (6, 6), (0, 0, 0, 0))
    ImageDraw.Draw(img).polygon([(0, 2), (3, 0), (5, 3), (2, 5)], fill=(150, 90, 50, 255))
    save_png(img, "sprites", "debris.png")
    # food: roast drumstick plate / burger / soda / cash / gem
    img = Image.new("RGBA", (20, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([1, 8, 18, 13], fill=(230, 230, 240, 255))
    d.ellipse([3, 2, 14, 10], fill=(190, 110, 50, 255))
    d.line([(13, 4), (17, 1)], fill=(245, 240, 220, 255), width=2)
    save_png(post_process(img), "sprites", "food_big.png")
    img = Image.new("RGBA", (16, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.chord([1, 1, 14, 10], 180, 360, fill=(220, 150, 60, 255))
    d.rectangle([1, 6, 14, 7], fill=(80, 170, 60, 255))
    d.rectangle([1, 8, 14, 9], fill=(120, 60, 40, 255))
    d.rectangle([2, 10, 13, 12], fill=(220, 150, 60, 255))
    save_png(post_process(img), "sprites", "food_small.png")
    img = Image.new("RGBA", (14, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.rectangle([1, 2, 12, 10], fill=(60, 150, 70, 255))
    d.rectangle([4, 4, 9, 8], outline=(200, 240, 200, 255))
    d.point((6, 6), fill=(200, 240, 200, 255))
    save_png(post_process(img), "sprites", "cash.png")
    img = Image.new("RGBA", (12, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.polygon([(6, 1), (11, 5), (6, 11), (1, 5)], fill=(60, 220, 240, 255))
    d.line([(1, 5), (11, 5)], fill=(180, 250, 255, 255))
    save_png(post_process(img), "sprites", "gem.png")
    # shadow blob
    img = Image.new("RGBA", (32, 10), (0, 0, 0, 0))
    ImageDraw.Draw(img).ellipse([0, 0, 31, 9], fill=(0, 0, 0, 150))
    save_png(img, "sprites", "shadow.png")
    # hit spark (3 frames)
    sheet = Image.new("RGBA", (32 * 3, 32), (0, 0, 0, 0))
    for f in range(3):
        fr = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        d = ImageDraw.Draw(fr)
        r = [7, 12, 14][f]
        col = [(255, 255, 220), (255, 220, 80), (255, 140, 40)][f]
        pts = []
        for k in range(16):
            a = k * math.pi / 8
            rr = r if k % 2 == 0 else r * 0.38
            pts.append((16 + math.cos(a) * rr, 16 + math.sin(a) * rr))
        if f < 2:
            d.polygon(pts, fill=col + (255,))
            d.ellipse([16 - r * 0.3, 16 - r * 0.3, 16 + r * 0.3, 16 + r * 0.3], fill=(255, 255, 255, 255))
        else:
            for k in range(8):
                a = k * math.pi / 4 + 0.3
                d.point((16 + math.cos(a) * r, 16 + math.sin(a) * r), fill=col + (255,))
                d.point((16 + math.cos(a) * (r - 2), 16 + math.sin(a) * (r - 2)), fill=col + (255,))
        sheet.paste(fr, (f * 32, 0))
    save_png(sheet, "fx", "spark.png")
    # dust puff (4 frames)
    sheet = Image.new("RGBA", (24 * 4, 16), (0, 0, 0, 0))
    for f in range(4):
        d = ImageDraw.Draw(sheet)
        for k in range(3):
            r = 3 + f * 1.5
            x = f * 24 + 6 + k * 6
            a = 220 - f * 50
            d.ellipse([x - r / 2, 12 - r, x + r / 2, 12], fill=(200, 190, 170, a))
    save_png(sheet, "fx", "dust.png")
    # GO arrow
    img = Image.new("RGBA", (40, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    draw_text(d, 1, 5, "GO", (255, 230, 60, 255))
    d.polygon([(16, 4), (28, 4), (28, 0), (38, 9), (28, 17), (28, 13), (16, 13)], fill=(255, 230, 60, 255))
    save_png(post_process(img), "ui", "go.png")


# ---------------------------------------------------------------- environment textures
def noise_fill(img, base, amount, rnd):
    px = img.load()
    for y in range(img.size[1]):
        for x in range(img.size[0]):
            n = rnd.uniform(-amount, amount)
            px[x, y] = shade(base, 1 + n)


def brick(w, h, mortar, colors, rnd, bh=4, bw=10):
    img = Image.new("RGBA", (w, h), mortar + (255,))
    d = ImageDraw.Draw(img)
    for row in range(h // bh):
        off = (bw // 2) if row % 2 else 0
        for col in range(-1, w // bw + 1):
            x0 = col * bw + off
            c = rnd.choice(colors)
            c = shade(c, rnd.uniform(0.88, 1.08))
            d.rectangle([x0, row * bh, x0 + bw - 2, row * bh + bh - 2], fill=c)
    return img


def window(d, x, y, w, h, lit, rnd, frame=(60, 50, 50)):
    d.rectangle([x - 1, y - 1, x + w, y + h], fill=frame + (255,))
    if lit:
        top = rnd.choice([(255, 220, 140), (255, 200, 110), (200, 230, 255), (255, 160, 200)])
        for yy in range(h):
            d.line([(x, y + yy), (x + w - 1, y + yy)], fill=lerp_c(top, shade(top, 0.7), yy / h))
        # silhouette / curtain
        if rnd.random() < 0.4:
            d.rectangle([x, y, x + w // 3, y + h - 1], fill=shade(top, 0.55))
    else:
        d.rectangle([x, y, x + w - 1, y + h - 1], fill=(30, 36, 60, 255))
        d.line([(x + 1, y + 1), (x + 3, y + 1)], fill=(70, 80, 120, 255))
    d.line([(x + w // 2, y), (x + w // 2, y + h - 1)], fill=frame + (255,))
    d.rectangle([x - 2, y + h, x + w + 1, y + h + 1], fill=(150, 140, 130, 255))


def gen_env():
    rnd = random.Random(42)
    # facades: one 64x64 tile = 2x2m, contains one window
    sets = {
        "facade_red": ((90, 60, 55), [(150, 60, 45), (140, 55, 40), (160, 70, 50)]),
        "facade_brown": ((70, 60, 55), [(120, 85, 60), (110, 80, 55), (130, 92, 66)]),
        "facade_teal": ((40, 60, 66), [(60, 110, 120), (55, 100, 112), (66, 118, 126)]),
        "facade_gray": ((70, 70, 78), [(120, 118, 125), (112, 110, 118), (128, 126, 132)]),
    }
    for name, (mortar, cols) in sets.items():
        for variant in range(2):
            img = brick(64, 64, mortar, cols, rnd)
            d = ImageDraw.Draw(img)
            window(d, 22, 16 if variant == 0 else 18, 20, 26, rnd.random() < 0.6, rnd)
            save_png(img, "env", f"{name}_{variant}.png")
    # plain brick wall
    save_png(brick(64, 64, (80, 58, 54), [(140, 66, 50), (128, 60, 46), (150, 72, 52)], rnd), "env", "brick.png")
    # concrete
    img = Image.new("RGBA", (64, 64))
    noise_fill(img, (120, 120, 128), 0.05, rnd)
    d = ImageDraw.Draw(img)
    d.line([(0, 0), (63, 0)], fill=(90, 90, 100, 255))
    d.line([(0, 0), (0, 63)], fill=(90, 90, 100, 255))
    for _ in range(6):
        x, y = rnd.randrange(64), rnd.randrange(64)
        d.line([(x, y), (x + rnd.randint(-4, 4), y + rnd.randint(2, 8))], fill=(90, 90, 100, 255))
    save_png(img, "env", "concrete.png")
    # asphalt
    img = Image.new("RGBA", (64, 64))
    noise_fill(img, (58, 56, 66), 0.12, rnd)
    d = ImageDraw.Draw(img)
    for _ in range(3):
        x, y = rnd.randrange(64), rnd.randrange(64)
        d.line([(x, y), (x + rnd.randint(4, 12), y + rnd.randint(-3, 3))], fill=(36, 34, 42, 255))
    save_png(img, "env", "asphalt.png")
    # sidewalk tiles 32px = 1m
    img = Image.new("RGBA", (64, 64))
    noise_fill(img, (140, 132, 128), 0.05, rnd)
    d = ImageDraw.Draw(img)
    for k in (0, 32):
        d.line([(k, 0), (k, 63)], fill=(100, 94, 92, 255))
        d.line([(0, k), (63, k)], fill=(100, 94, 92, 255))
    save_png(img, "env", "sidewalk.png")
    # curb
    img = Image.new("RGBA", (64, 16))
    noise_fill(img, (170, 165, 160), 0.04, rnd)
    ImageDraw.Draw(img).line([(0, 0), (63, 0)], fill=(210, 205, 200, 255))
    save_png(img, "env", "curb.png")
    # shop fronts: 128x64 tile (4m x 2m)
    shop_cols = [(40, 90, 70), (110, 40, 50), (40, 50, 100), (90, 70, 30), (60, 40, 90)]
    for i, wall in enumerate(shop_cols):
        img = Image.new("RGBA", (128, 64), wall + (255,))
        d = ImageDraw.Draw(img)
        noise = rnd
        # big window
        d.rectangle([8, 14, 78, 58], fill=(30, 30, 40, 255))
        d.rectangle([10, 16, 76, 56], fill=(60, 80, 110, 255))
        for y in range(16, 57):
            t = (y - 16) / 40
            d.line([(10, y), (76, y)], fill=lerp_c((120, 160, 190), (40, 60, 90), t))
        # shelves/goods
        for sy in (30, 44):
            d.line([(12, sy), (74, sy)], fill=(40, 40, 50, 255))
            for k in range(8):
                c = rnd.choice([(220, 80, 60), (240, 200, 60), (80, 200, 120), (230, 230, 230)])
                d.rectangle([14 + k * 8, sy - 5, 18 + k * 8, sy - 1], fill=c + (255,))
        d.line([(12, 18), (30, 40)], fill=(200, 230, 255, 255))
        # door
        d.rectangle([90, 14, 116, 63], fill=(30, 25, 25, 255))
        d.rectangle([92, 16, 114, 63], fill=shade(wall, 0.6))
        d.rectangle([95, 20, 111, 40], fill=(90, 120, 150, 255))
        d.point((110, 46), fill=(240, 220, 120, 255))
        # sign band
        d.rectangle([0, 0, 127, 10], fill=shade(wall, 0.5))
        save_png(img, "env", f"shop_{i}.png")
    # shutter
    img = Image.new("RGBA", (64, 64), (130, 130, 136, 255))
    d = ImageDraw.Draw(img)
    for y in range(0, 64, 4):
        d.line([(0, y), (63, y)], fill=(90, 90, 98, 255))
        d.line([(0, y + 1), (63, y + 1)], fill=(160, 160, 166, 255))
    for _ in range(3):  # graffiti
        x, y = rnd.randrange(50), rnd.randrange(50)
        c = rnd.choice([(230, 60, 160), (60, 200, 230), (240, 220, 60)])
        d.arc([x, y, x + 14, y + 10], 0, 300, fill=c + (255,), width=2)
    save_png(img, "env", "shutter.png")
    # corrugated metal (warehouse)
    img = Image.new("RGBA", (64, 64))
    d = ImageDraw.Draw(img)
    for x in range(64):
        v = 0.8 + 0.25 * math.sin(x / 64 * math.pi * 16)
        d.line([(x, 0), (x, 63)], fill=shade((90, 110, 120), v))
    for _ in range(40):
        d.point((rnd.randrange(64), rnd.randrange(64)), fill=(140, 90, 60, 255))
    save_png(img, "env", "metal.png")
    # awning stripes
    for i, (a, b) in enumerate([((200, 40, 50), (240, 230, 220)), ((40, 120, 80), (230, 230, 210)), ((40, 70, 160), (240, 210, 60))]):
        img = Image.new("RGBA", (32, 32))
        d = ImageDraw.Draw(img)
        for x in range(32):
            d.line([(x, 0), (x, 31)], fill=(a if (x // 8) % 2 == 0 else b) + (255,))
        save_png(img, "env", f"awning_{i}.png")
    # water (docks)
    img = Image.new("RGBA", (64, 64))
    noise_fill(img, (20, 40, 70), 0.08, rnd)
    d = ImageDraw.Draw(img)
    for _ in range(14):
        x, y = rnd.randrange(64), rnd.randrange(64)
        d.line([(x, y), (x + rnd.randint(3, 8), y)], fill=(90, 130, 180, 255))
    save_png(img, "env", "water.png")
    # wood planks (pier)
    img = Image.new("RGBA", (64, 64))
    noise_fill(img, (110, 80, 55), 0.07, rnd)
    d = ImageDraw.Draw(img)
    for y in range(0, 64, 8):
        d.line([(0, y), (63, y)], fill=(60, 40, 30, 255))
        d.point((rnd.randrange(64), y + 4), fill=(60, 40, 30, 255))
    save_png(img, "env", "planks.png")
    # roof / dark
    img = Image.new("RGBA", (64, 64))
    noise_fill(img, (50, 44, 56), 0.06, rnd)
    save_png(img, "env", "roof.png")

    # neon signs
    signs = [("NOODLE", (255, 80, 160)), ("HOTEL", (80, 220, 255)), ("BAR", (255, 220, 60)),
             ("PAWN", (120, 255, 120)), ("24H", (255, 120, 60)), ("ARCADE", (200, 120, 255)),
             ("DOCKS", (80, 220, 255)), ("CLUB", (255, 80, 160))]
    meta = {}
    for text, col in signs:
        w = len(text) * 12 + 10
        img = Image.new("RGBA", (w, 24), (16, 10, 24, 255))
        d = ImageDraw.Draw(img)
        d.rectangle([1, 1, w - 2, 22], outline=col + (255,))
        glow = shade(col, 0.45)
        for ox, oy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            draw_text(d, 5 + ox, 5 + oy, text, glow, 2)
        draw_text(d, 5, 5, text, (255, 255, 255, 255), 2)
        # tint core lightly
        px = img.load()
        for y in range(24):
            for x in range(w):
                if px[x, y][:3] == (255, 255, 255):
                    px[x, y] = lerp_c((255, 255, 255), col, 0.35)
        save_png(img, "env", f"neon_{text.lower()}.png")
        meta[text.lower()] = {"w": w, "h": 24, "color": [c / 255 for c in col]}
    with open(out("env", "neon.json"), "w") as f:
        json.dump(meta, f, indent=1)

    # night sky backdrop with distant skyline
    W, H = 512, 200
    img = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(img)
    for y in range(H):
        t = y / H
        if t < 0.6:
            c = lerp_c((14, 10, 34), (70, 30, 90), t / 0.6)
        else:
            c = lerp_c((70, 30, 90), (220, 90, 110), (t - 0.6) / 0.4)
        d.line([(0, y), (W, y)], fill=c)
    for _ in range(120):
        x, y = rnd.randrange(W), rnd.randrange(int(H * 0.55))
        d.point((x, y), fill=(255, 255, 255, rnd.randint(120, 255)))
    d.ellipse([400, 22, 428, 50], fill=(250, 240, 210, 255))
    d.ellipse([408, 20, 432, 46], fill=lerp_c((14, 10, 34), (70, 30, 90), 0.08))
    # far skyline
    x = 0
    while x < W:
        bw = rnd.randint(14, 40)
        bh = rnd.randint(40, 120)
        col = (38, 22, 58, 255)
        d.rectangle([x, H - bh, x + bw, H], fill=col)
        if rnd.random() < 0.3:
            d.rectangle([x + bw // 2 - 1, H - bh - 12, x + bw // 2, H - bh], fill=col)
            d.point((x + bw // 2, H - bh - 13), fill=(255, 60, 60, 255))
        for wy in range(H - bh + 4, H - 4, 6):
            for wx in range(x + 3, x + bw - 3, 5):
                if rnd.random() < 0.25:
                    d.point((wx, wy), fill=rnd.choice([(255, 220, 140, 255), (140, 220, 255, 255), (255, 140, 200, 255)]))
        x += bw + rnd.randint(0, 4)
    save_png(img, "env", "sky.png")


# ---------------------------------------------------------------- title logo
def gen_logo():
    text1, text2 = "STEEL", "JAW"
    img = Image.new("RGBA", (220, 80), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for ox, oy in ((3, 3), (2, 2)):
        draw_text(d, 8 + ox, 4 + oy, text1, (60, 10, 30, 255), 6)
    draw_text(d, 8, 4, text1, (255, 255, 255, 255), 6)
    for ox, oy in ((3, 3), (2, 2)):
        draw_text(d, 60 + ox, 46 + oy, text2, (60, 10, 30, 255), 5)
    draw_text(d, 60, 46, text2, (255, 255, 255, 255), 5)
    px = img.load()
    for y in range(80):
        for x in range(220):
            if px[x, y] == (255, 255, 255, 255):
                t = (y % 42) / 42
                px[x, y] = lerp_c((255, 240, 120), (255, 70, 40), t)
    save_png(post_process(img), "ui", "logo.png")


# ---------------------------------------------------------------- audio
SR = 22050


def write_wav(samples, name, loop=False):
    p = out("audio", name + ".wav")
    with wave.open(p, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32000)) for s in samples))
    rel = os.path.relpath(p, ROOT).replace(os.sep, "/")
    with open(p + ".import", "w") as f:
        f.write(WAV_IMPORT.format(src=rel, loop=2 if loop else 0))


def env_ad(i, n, attack=0.005, curve=2.0):
    t = i / SR
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * (1 - i / n) ** curve


def sfx():
    rnd = random.Random(3)

    def noise_burst(dur, lp=0.5, curve=2.0, vol=0.8):
        n = int(SR * dur)
        o, prev = [], 0.0
        for i in range(n):
            prev = prev + lp * (rnd.uniform(-1, 1) - prev)
            o.append(prev * env_ad(i, n, 0.001, curve) * vol)
        return o

    def tone(freq0, freq1, dur, wave_="sin", curve=2.0, vol=0.6):
        n = int(SR * dur)
        o, ph = [], 0.0
        for i in range(n):
            f = freq0 + (freq1 - freq0) * i / n
            ph += f / SR
            if wave_ == "sin":
                v = math.sin(ph * 2 * math.pi)
            elif wave_ == "sq":
                v = 1 if (ph % 1) < 0.5 else -1
            else:
                v = 2 * (ph % 1) - 1
            o.append(v * env_ad(i, n, 0.002, curve) * vol)
        return o

    def mix(*tracks):
        n = max(len(t) for t in tracks)
        return [sum(t[i] for t in tracks if i < len(t)) for i in range(n)]

    write_wav(mix(noise_burst(0.12, 0.25, 3, 0.5)), "whoosh")
    write_wav(mix(noise_burst(0.09, 0.7, 3, 0.9), tone(180, 60, 0.12, "sin", 2, 0.9)), "hit")
    write_wav(mix(noise_burst(0.18, 0.6, 2.5, 1.0), tone(140, 40, 0.22, "sin", 1.5, 1.0)), "hit_heavy")
    write_wav(mix(noise_burst(0.25, 0.15, 2, 0.9), tone(90, 30, 0.3, "sin", 1.5, 1.0)), "thud")
    write_wav(tone(220, 660, 0.14, "sq", 1.2, 0.25), "jump")
    write_wav(mix(tone(880, 880, 0.06, "sq", 1, 0.25), [0] * int(SR * 0.06) + tone(1320, 1320, 0.1, "sq", 1.5, 0.25)), "pickup")
    write_wav(mix(noise_burst(0.3, 0.8, 1.5, 0.9), tone(300, 80, 0.2, "sq", 2, 0.2)), "break")
    write_wav(tone(400, 300, 0.05, "sq", 1, 0.2), "grab")
    seq = []
    for f in (523, 659, 784, 1046):
        seq += tone(f, f, 0.09, "sq", 0.8, 0.22)
    write_wav(seq, "go")
    seq = []
    for f in (392, 330, 262, 196):
        seq += tone(f, f * 0.98, 0.18, "sq", 0.6, 0.25)
    write_wav(seq, "lose")
    write_wav(mix(noise_burst(0.5, 0.4, 1.2, 0.6), tone(600, 100, 0.5, "saw", 1.2, 0.3)), "special")
    seq = []
    for f in (523, 523, 659, 784, 1046, 784, 1046):
        seq += tone(f, f, 0.1, "sq", 0.5, 0.22)
    write_wav(seq, "clear")
    write_wav(tone(1000, 1000, 0.04, "sq", 1, 0.15), "blip")


def note_hz(n):
    return 440.0 * 2 ** ((n - 69) / 12)


def music(name, bpm, prog, lead_pat, bass_oct=36, swing=0.0, intensity=1.0):
    rnd = random.Random(name)
    beat = 60 / bpm
    step = beat / 4
    bars = len(prog) * 2
    total = int(SR * step * 16 * bars)
    buf = [0.0] * total

    def add(start, samples):
        for i, s in enumerate(samples):
            j = start + i
            if j < total:
                buf[j] += s

    def osc(freq, dur, kind, vol, decay=2.0, duty=0.5):
        n = int(SR * dur)
        o, ph = [], 0.0
        for i in range(n):
            ph += freq / SR
            if kind == "sq":
                v = 1 if (ph % 1) < duty else -1
            elif kind == "tri":
                v = 4 * abs((ph % 1) - 0.5) - 1
            else:
                v = 2 * (ph % 1) - 1
            o.append(v * vol * (1 - i / n) ** decay)
        return o

    kick = [math.sin(2 * math.pi * (60 + 120 * (1 - i / 3000) ** 3) * i / SR) * (1 - i / 3000) ** 2 * 0.7 for i in range(3000)]
    snare_n = int(SR * 0.12)
    snare = [rnd.uniform(-1, 1) * (1 - i / snare_n) ** 2 * 0.35 for i in range(snare_n)]
    hat_n = int(SR * 0.03)
    hat = [rnd.uniform(-1, 1) * (1 - i / hat_n) ** 3 * 0.12 for i in range(hat_n)]

    for bar in range(bars):
        root = prog[(bar // 2) % len(prog)]
        for s in range(16):
            t = int(SR * step * (bar * 16 + s))
            if s in (0, 6, 8, 10) or (intensity > 1 and s == 14):
                add(t, kick)
            if s in (4, 12):
                add(t, snare)
            if s % 2 == 0:
                add(t, hat)
            # bass: driving 8ths with octave jumps
            if s % 2 == 0:
                n = root + bass_oct + (12 if s in (6, 14) else 0)
                add(t, osc(note_hz(n), step * 1.8, "tri", 0.38, 1.0))
            # arpeggio chord pad
            chord = [0, 3, 7] if root in prog[:1] or (root % 12) in (9, 4) else [0, 4, 7]
            if s % 2 == 1:
                n = root + 60 + chord[(s // 2) % 3]
                add(t, osc(note_hz(n), step * 0.9, "sq", 0.06, 2.0, 0.25))
        # lead melody
        pat = lead_pat[bar % len(lead_pat)]
        for s, (off, ln) in pat.items():
            t = int(SR * step * (bar * 16 + s))
            add(t, osc(note_hz(root + 72 + off), step * ln, "sq", 0.11, 0.6, 0.5))
    peak = max(abs(v) for v in buf) or 1
    buf = [v / peak * 0.85 for v in buf]
    write_wav(buf, name, loop=True)


def gen_music():
    lead_a = [
        {0: (0, 3), 4: (3, 2), 6: (7, 2), 8: (10, 3), 12: (7, 4)},
        {0: (12, 2), 2: (10, 2), 4: (7, 4), 10: (5, 2), 12: (3, 4)},
        {0: (0, 2), 2: (0, 2), 4: (3, 2), 6: (5, 2), 8: (7, 6), 14: (5, 2)},
        {0: (3, 4), 4: (2, 4), 8: (0, 8)},
    ]
    music("stage", 140, [9, 5, 7, 4], lead_a)  # Am F G E
    lead_b = [
        {0: (0, 2), 2: (0, 2), 4: (1, 2), 6: (0, 2), 8: (7, 4), 12: (6, 4)},
        {0: (0, 2), 2: (0, 2), 4: (1, 2), 6: (0, 2), 8: (10, 4), 12: (8, 4)},
    ]
    music("boss", 158, [4, 4, 5, 3], lead_b, bass_oct=36, intensity=2)
    lead_t = [
        {0: (7, 4), 4: (12, 4), 8: (10, 2), 10: (7, 2), 12: (5, 4)},
        {0: (3, 4), 4: (5, 4), 8: (7, 8)},
    ]
    music("title", 120, [0, 8, 3, 10], lead_t)


CHAR_NAMES = {"dex", "punk", "punk2", "slick", "bruiser", "boss"}


def main():
    gen_font()
    if LEGACY_SPRITES:
        for spec in CHARACTERS:
            gen_character(spec)
    gen_props()
    gen_env()
    # title logo now comes from SpriteLab (tools/build_spritelab.py)
    sfx()
    gen_music()
    print("assets generated in", os.path.normpath(ASSETS))


if __name__ == "__main__":
    main()
