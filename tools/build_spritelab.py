#!/usr/bin/env python3
"""Pack the SpriteLab source art (art_src/spritelab/) into game-ready assets.

    python3 tools/build_spritelab.py

- characters: one horizontal sheet per fighter, 24 frames in Fighter.FRAME_NAMES
  order, feet aligned on a common baseline and bodies anchored on the head
- props / pickups: scaled to real-world size at 34 px per metre
- ui: title logo, integer-scaled 2x
- env: building facades, warehouse wall and skyline copied as textures
Writes matching .import files (lossless, no mipmaps) next to every PNG.
"""
import json
import os

from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SRC = os.path.join(ROOT, "art_src", "spritelab")
DST = os.path.join(ROOT, "assets")

FRAMES = ["idle0", "idle1", "walk0", "walk1", "walk2", "walk3",
          "punch1", "punch2", "punch3", "jump", "jumpkick", "hurt",
          "fall", "down", "getup", "grab", "knee", "throw",
          "special0", "special1", "windup", "kick", "win", "grabbed"]

HERO_MAP = {"idle0": "base", "idle1": "@breathe", "walk0": "walk0", "walk1": "pass_a", "walk2": "walk2",
            "walk3": "pass_b", "punch1": "punch1", "punch2": "punch2", "punch3": "punch3", "jump": "jump",
            "jumpkick": "jumpkick", "hurt": "hurt", "fall": "fall", "down": "down", "getup": "getup",
            "grab": "grab", "knee": "knee", "throw": "throw", "special0": "special0", "special1": "@mirror:special0",
            "windup": "grab", "kick": "knee", "win": "win", "grabbed": "hurt"}
ENEMY_MAP = {"idle0": "base", "idle1": "@breathe", "walk0": "walk0", "walk1": "pass_a", "walk2": "walk2",
             "walk3": "pass_b", "punch1": "punch1", "punch2": "punch2", "punch3": "punch2", "jump": "fall",
             "jumpkick": "kick", "hurt": "hurt", "fall": "fall", "down": "down", "getup": "getup",
             "grab": "windup", "knee": "kick", "throw": "punch2", "special0": "base", "special1": "base",
             "windup": "windup", "kick": "kick", "win": "base", "grabbed": "grabbed"}
# stage 2 crew: fewer source poses, the walk reuses one passing frame
def _map2(**over):
    m = dict(ENEMY_MAP, walk1="pass_a", walk3="pass_a", grabbed="hurt")
    m.update(over)
    return m


WELDER_MAP = _map2(kick="punch1", jumpkick="punch1", knee="punch1")
DRONE_MAP = {f: "base" for f in FRAMES}
DRONE_MAP.update({"punch1": "punch1", "punch2": "punch1", "kick": "punch1", "hurt": "hurt", "grabbed": "hurt",
                  "fall": "hurt", "jump": "hurt", "down": "down", "getup": "down"})
CHARS = {"welder": ("welder", WELDER_MAP), "wrench": ("wrench", _map2()), "vulka": ("vulka", _map2()),
         "drone": ("drone", DRONE_MAP),
         "dex": ("hero", HERO_MAP), "punk": ("punk", ENEMY_MAP), "punk2": ("punk2", ENEMY_MAP),
         "slick": ("slick", ENEMY_MAP), "bruiser": ("bruiser", ENEMY_MAP), "boss": ("boss", ENEMY_MAP)}
# frames whose pose is not upright: anchor on the bounding box instead of the head
BOX_ANCHOR = {"down", "fall", "getup", "special0", "jumpkick"}
# poses where something other than the head is on top (raised hammer, torch, wrench)
BOX_ANCHOR_EXTRA = {"welder": {"windup"}, "wrench": {"windup", "base"}, "vulka": {"windup", "punch2", "kick"},
                    "drone": {"base", "punch1", "hurt"}}
TOP_ALIGN = {"drone"}  # flyers hang from the top of the cell (the zap bolt grows downwards)
FEET_GAP = 4  # empty rows under the feet (Fighter expects 4)

IMPORT = """[remap]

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


def save(img, rel):
    p = os.path.join(DST, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    img.save(p)
    if not os.path.exists(p + ".import"):
        with open(p + ".import", "w") as f:
            f.write(IMPORT.format(src="assets/" + rel))


def clean_alpha(img):
    """SpriteLab output is already crisp; just make alpha strictly binary."""
    img = img.convert("RGBA")
    px = img.load()
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = px[x, y]
            px[x, y] = (r, g, b, 255) if a >= 128 else (0, 0, 0, 0)
    return img


def head_anchor(img):
    bb = img.getbbox()
    if not bb:
        return img.width / 2
    xs = []
    px = img.load()
    for y in range(bb[1], min(bb[3], bb[1] + 12)):
        for x in range(bb[0], bb[2]):
            if px[x, y][3]:
                xs.append(x)
    return sum(xs) / len(xs) if xs else (bb[0] + bb[2]) / 2


def place(img, cw, ch, anchor_x, use_box, top=False):
    bb = img.getbbox()
    out = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    if not bb:
        return out
    crop = img.crop(bb)
    ax = (bb[0] + bb[2]) / 2 if use_box else head_anchor(img)
    x = round(anchor_x - (ax - bb[0]))
    y = 0 if top else ch - FEET_GAP - crop.height
    out.alpha_composite(crop, (max(-crop.width + 1, x), max(0, y)))
    return out


def breathe(img):
    """idle1: shift everything above the waist down one pixel."""
    bb = img.getbbox()
    if not bb:
        return img
    waist = bb[1] + int((bb[3] - bb[1]) * 0.5)
    out = img.copy()
    top = img.crop((0, 0, img.width, waist))
    clear = Image.new("RGBA", (img.width, waist + 1), (0, 0, 0, 0))
    out.paste(clear, (0, 0))
    out.alpha_composite(top, (0, 1))
    return out


def build_characters():
    meta = {}
    for name, (folder, fmap) in CHARS.items():
        d = os.path.join(SRC, folder)
        raw = {f[:-4]: clean_alpha(Image.open(os.path.join(d, f))) for f in os.listdir(d) if f.endswith(".png")}
        base = raw["base"]
        cw = max(i.width for i in raw.values())
        ch = max(i.height for i in raw.values())
        anchor_x = cw / 2 + (head_anchor(base) - (base.getbbox()[0] + base.getbbox()[2]) / 2)
        if "base" in BOX_ANCHOR_EXTRA.get(folder, ()):
            anchor_x = cw / 2
        cells = {}
        for k, v in raw.items():
            cells[k] = place(v, cw, ch, anchor_x, k in BOX_ANCHOR or k in BOX_ANCHOR_EXTRA.get(folder, ()),
                             folder in TOP_ALIGN and k != "down")
        sheet = Image.new("RGBA", (cw * len(FRAMES), ch), (0, 0, 0, 0))
        for i, fr in enumerate(FRAMES):
            src = fmap[fr]
            if src == "@breathe":
                cell = breathe(cells["base"])
            elif src.startswith("@mirror:"):
                cell = cells[src[8:]].transpose(Image.FLIP_LEFT_RIGHT)
            else:
                cell = cells[src]
            sheet.alpha_composite(cell, (i * cw, 0))
        save(sheet, f"sprites/{name}.png")
        meta[name] = {"frame_w": cw, "frame_h": ch}
        print(f"{name}: {cw}x{ch} x {len(FRAMES)} frames")
    with open(os.path.join(DST, "sprites", "characters.json"), "w") as f:
        json.dump(meta, f, indent=1)


def fit_height(img, h):
    img = clean_alpha(img)
    img = img.crop(img.getbbox())
    w = max(1, round(img.width * h / img.height))
    # area-average down, then binarise alpha so edges stay pixel-sharp
    small = img.resize((w, h), Image.BOX)
    return clean_alpha(small)


PROPS = {  # pack index -> (asset name, target height in px)
    0: ("barrel", 30), 1: ("trashcan", 27), 2: ("crate", 24), 3: ("boxes", 24), 4: ("hydrant", 26),
    5: ("cone", 20), 6: ("newsbox", 36), 7: ("woodbarrel", 30), 8: ("dumpster", 44),
}
PICKUPS = {
    0: ("food_big", 20), 1: ("food_small", 18), 2: ("soda", 18), 3: ("cash", 16), 4: ("watch", 18),
    5: ("gem", 18), 6: ("sushi", 16), 7: ("apple", 16), 8: ("goldbar", 14),
}


# stage 2 (Krome Steelworks): source file name -> target height in px
PROPS2 = {"oildrum": 30, "steelcrate": 26, "locker": 44, "cylinders": 40, "hazbarrel": 30, "ingots": 22,
          "toolbox": 30, "anvil": 26, "cart": 28}
PICKUPS2 = {"lunchbox": 16, "thermos": 20, "donut": 14, "silver": 14, "trophy": 20, "oneup": 18, "rage": 20,
            "clock": 18, "turkey": 18}
ITEMS2 = {"pipe": 12, "hammer": 18, "rivetgun": 16, "wrench_proj": 9, "rivet": 6}


def build_items():
    for table, folder in ((PROPS, "props"), (PICKUPS, "pickups")):
        for i, (name, h) in table.items():
            img = Image.open(os.path.join(SRC, folder, f"{i}.png"))
            save(fit_height(img, h), f"sprites/{name}.png")
    for table, folder in ((PROPS2, "props2"), (PICKUPS2, "pickups2"), (ITEMS2, "items")):
        for name, h in table.items():
            img = Image.open(os.path.join(SRC, folder, f"{name}.png"))
            save(fit_height(img, h), f"sprites/{name}.png")
    # explosion: four frames on one strip
    cell = 64
    strip = Image.new("RGBA", (cell * 4, cell), (0, 0, 0, 0))
    for i in range(4):
        fr = clean_alpha(Image.open(os.path.join(SRC, "items", f"boom{i}.png")))
        fr = fr.crop(fr.getbbox())
        k = (cell - 4) / max(fr.size)
        fr = clean_alpha(fr.resize((max(1, round(fr.width * k)), max(1, round(fr.height * k))), Image.BOX))
        strip.alpha_composite(fr, (i * cell + (cell - fr.width) // 2, (cell - fr.height) // 2))
    save(strip, "fx/boom.png")


def mirror_tile(img):
    """2x2 mirrored copy: any texture becomes seamless."""
    w, h = img.size
    out = Image.new("RGBA", (w * 2, h * 2))
    out.paste(img, (0, 0))
    out.paste(img.transpose(Image.FLIP_LEFT_RIGHT), (w, 0))
    out.paste(img.transpose(Image.FLIP_TOP_BOTTOM), (0, h))
    out.paste(img.transpose(Image.ROTATE_180), (w, h))
    return out


def build_env2():
    d = os.path.join(SRC, "env2")
    for f in sorted(os.listdir(d)):
        if not f.endswith(".png"):
            continue
        img = Image.open(os.path.join(d, f)).convert("RGBA")
        name = f[:-4]
        if name == "tex_conveyor":
            img = img.crop((0, 0, 64, 43)).resize((64, 48), Image.NEAREST)  # one chevron cell
        elif name.startswith("tex_"):
            side = {"tex_lava": 128, "tex_plate": 192}.get(name, img.width)
            img = mirror_tile(img.resize((side, side), Image.NEAREST) if img.width != side else img)
        elif name in ("far_hall", "roof_sky", "shaft"):
            img = mirror_tile(img).crop((0, 0, img.width * 2, img.height)) if name != "shaft" else \
                mirror_tile(img).crop((0, 0, img.width, img.height * 2))
        save(img, f"env/s2_{name}.png")


def build_env():
    meta = {}
    d = os.path.join(SRC, "env")
    for f in sorted(os.listdir(d)):
        if not f.endswith(".png"):
            continue
        img = Image.open(os.path.join(d, f)).convert("RGBA")
        save(img, f"env/sl_{f}")
        # average colour (for side walls / roofs), darkened
        small = img.convert("RGB").resize((1, 1), Image.BOX).getpixel((0, 0))
        meta[f[:-4]] = {"w": img.width, "h": img.height, "avg": [c / 255 for c in small]}
    with open(os.path.join(DST, "env", "sl_env.json"), "w") as fo:
        json.dump(meta, fo, indent=1)


def build_logo():
    # title logo: SpriteLab native-pixel art, integer 2x for the 400x225 title screen
    img = Image.open(os.path.join(SRC, "ui", "logo.png")).convert("RGBA")
    save(img.resize((img.width * 2, img.height * 2), Image.NEAREST), "ui/logo.png")


if __name__ == "__main__":
    build_logo()
    build_characters()
    build_items()
    build_env()
    build_env2()
