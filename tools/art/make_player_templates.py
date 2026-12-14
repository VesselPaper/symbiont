"""生成人物分层模板和极简定位模板。

两张图都按 113x200 的游戏画布放大 10 倍绘制，图上是精确的区域框、坐标与枢轴，
不是把 113x200 的小图放大，所以放大后边缘和文字都是原生分辨率，不会糊。

用法：
    python tools/art/make_player_templates.py
"""

import os
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame_from_image import bg_color, build_alpha, clean_alpha, decontaminate, detect_bg, load_rgb

OUT = os.path.join("art", "sprites_src", "player")
REF_CANDIDATES = [
    os.path.join(OUT, "_incoming", "idle_1.jpg"),
    os.path.join(OUT, "目标形象参考.jpg"),
]

SCALE = 10
UNITS = (113, 200)
AREA = (UNITS[0] * SCALE, UNITS[1] * SCALE)
LEGEND_W = 360
CANVAS = (AREA[0] + LEGEND_W, AREA[1])
LEGEND_X = AREA[0] + 26

GROUND_Y = 190
PIVOTS = (103, 106, 110)

BG = (247, 245, 249)
GRID = (233, 229, 239)
GRID_MAJOR = (216, 210, 226)
INK = (28, 25, 34)
MUTED = (108, 101, 120)
GROUND_C = (192, 57, 43)
PIVOT_C = (96, 136, 184)
RULE = (222, 217, 230)

PARTS = [
    ("后斗篷", (54, 96, 113, 196), (122, 102, 106), (78, 121, 167)),
    ("黑影身体", (30, 70, 95, 192), (88, 82, 96), (89, 161, 79)),
    ("前襟下摆", (4, 135, 62, 190), (146, 124, 127), (224, 150, 64)),
    ("前襟上身", (20, 100, 60, 140), (168, 146, 148), (142, 110, 180)),
    ("头盔", (18, 4, 100, 100), (206, 198, 213), (64, 160, 160)),
    ("眼睛", (62, 72, 84, 80), (110, 155, 232), (214, 96, 140)),
    ("武器", (10, 55, 42, 115), (161, 154, 172), (140, 120, 90)),
]


def font(size):
    return ImageFont.truetype(r"C:\Windows\Fonts\msyh.ttc", size)


def base_canvas():
    img = Image.new("RGB", CANVAS, BG)
    d = ImageDraw.Draw(img)
    for u in range(0, UNITS[0] + 1, 10):
        x = u * SCALE
        major = u % 50 == 0
        d.line([(x, 0), (x, AREA[1])], fill=GRID_MAJOR if major else GRID, width=2 if major else 1)
    for v in range(0, UNITS[1] + 1, 10):
        y = v * SCALE
        major = v % 50 == 0
        d.line([(0, y), (AREA[0], y)], fill=GRID_MAJOR if major else GRID, width=2 if major else 1)
    d.line([(AREA[0], 0), (AREA[0], AREA[1])], fill=GRID_MAJOR, width=2)
    return img


def dashed_h(d, y, color, width=4, dash=26, gap=14):
    x = 0
    while x < AREA[0]:
        d.line([(x, y), (min(x + dash, AREA[0]), y)], fill=color, width=width)
        x += dash + gap


def draw_regions(img, filled=True, badges=True):
    for i, (name, bb, art, key) in enumerate(PARTS, start=1):
        x0, y0, x1, y1 = [v * SCALE for v in bb]
        if filled:
            overlay = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
            ImageDraw.Draw(overlay).rectangle([x0, y0, x1, y1], fill=key + (46,))
            img.paste(Image.alpha_composite(img.convert("RGBA"), overlay).convert("RGB"), (0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle([x0, y0, x1, y1], outline=key, width=3)
        if badges:
            cx, cy, r = x0 + 26, y0 + 26, 21
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=key)
            text = str(i)
            f = font(26)
            tw = d.textlength(text, font=f)
            d.text((cx - tw / 2, cy - 17), text, font=f, fill=(255, 255, 255))


def draw_pivots(img):
    d = ImageDraw.Draw(img)
    for y in PIVOTS:
        py = y * SCALE
        d.line([(0, py), (AREA[0], py)], fill=PIVOT_C, width=2)
        d.text((AREA[0] - 206, py - 36), "枢轴 y=%d" % y, font=font(24), fill=PIVOT_C,
               stroke_width=3, stroke_fill=(255, 255, 255))


def draw_ground(img):
    d = ImageDraw.Draw(img)
    py = GROUND_Y * SCALE
    dashed_h(d, py, GROUND_C)
    d.text((26, py - 44), "脚底线 y=190", font=font(26), fill=GROUND_C, stroke_width=3, stroke_fill=(255, 255, 255))


def draw_legend(img, title_text, sub_lines, numbered=True, thumb=False):
    d = ImageDraw.Draw(img)
    d.text((LEGEND_X, 24), title_text, font=font(38), fill=INK)
    y = 76
    for line in sub_lines:
        d.text((LEGEND_X, y), line, font=font(23), fill=MUTED)
        y += 30

    f_name = font(28)
    f_coord = font(22)
    top = 200
    step = 92
    for i, (name, bb, art, key) in enumerate(PARTS, start=1):
        row_y = top + (i - 1) * step
        if numbered:
            cx, cy, r = LEGEND_X + 16, row_y + 20, 16
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=key)
            text = str(i)
            tw = d.textlength(text, font=font(22))
            d.text((cx - tw / 2, cy - 15), text, font=font(22), fill=(255, 255, 255))
            text_x = LEGEND_X + 44
        else:
            text_x = LEGEND_X
        d.rectangle([text_x, row_y + 6, text_x + 26, row_y + 32], fill=art, outline=key, width=2)
        d.text((text_x + 36, row_y), name, font=f_name, fill=INK)
        d.text((text_x + 36, row_y + 34), "%d..%d / %d..%d" % bb, font=f_coord, fill=MUTED)

    if thumb:
        ref = load_reference()
        if ref is not None:
            cap_y = top + len(PARTS) * step + 14
            d.line([(LEGEND_X, cap_y), (CANVAS[0] - 26, cap_y)], fill=RULE, width=2)
            d.text((LEGEND_X, cap_y + 14), "目标形象参考", font=font(26), fill=INK)
            w = 300
            h = int(ref.height * w / float(ref.width))
            small = ref.resize((w, h), Image.LANCZOS)
            pos = (LEGEND_X, cap_y + 54)
            img.paste(small, pos, small)
            d.rectangle([pos[0], pos[1], pos[0] + w, pos[1] + h], outline=RULE, width=1)
            d.text((LEGEND_X, pos[1] + h + 10), "形象与上面区域框比例不一致", font=font(21), fill=MUTED)


def load_reference():
    for path in REF_CANDIDATES:
        if not os.path.exists(path):
            continue
        im = load_rgb(path)
        mode = detect_bg(im)
        alpha = clean_alpha(build_alpha(im, mode))
        rgb = decontaminate(im, alpha, mode, bg_color(im, mode))
        rgba = Image.merge("RGBA", (rgb.split() + (alpha,)))
        bb = alpha.getbbox()
        if bb:
            rgba = rgba.crop(bb)
        return rgba
    return None


def make_layered():
    img = base_canvas()
    draw_regions(img, filled=True, badges=True)
    draw_ground(img)
    draw_pivots(img)
    draw_legend(
        img,
        "人物分层模板",
        ["画布 113x200，本图放大 10 倍", "色块只定各层占位范围", "上下顺序见素材规范的分层顺序"],
        numbered=True,
        thumb=True,
    )
    return img


def make_anchor():
    img = base_canvas()
    draw_regions(img, filled=False, badges=False)
    draw_ground(img)
    draw_pivots(img)
    draw_legend(
        img,
        "极简定位模板",
        ["画布 113x200，本图放大 10 倍", "只留区域框、脚底线、枢轴", "用于取坐标与对齐"],
        numbered=False,
        thumb=False,
    )
    return img


def main():
    os.makedirs(OUT, exist_ok=True)
    a = make_layered()
    a.save(os.path.join(OUT, "分层模板_1130x2000.png"))
    b = make_anchor()
    b.save(os.path.join(OUT, "极简定位模板_1130x2000.png"))
    print("已生成", a.size, b.size)


if __name__ == "__main__":
    main()
