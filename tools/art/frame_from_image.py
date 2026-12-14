"""把生成模型输出的单张角色图转成游戏用的透明帧。

支持三种来源背景：浅色或棋盘格底、绿幕、洋红底。
输出 113x200 的 RGBA 帧，脚底线对齐到 y=190，与现有分层素材同一画布。

用法：
    python tools/art/frame_from_image.py --src frames_src --out frames_out --ref frames_src/idle_1.png
"""

import argparse
import glob
import os
import sys

from PIL import Image, ImageFilter

CANVAS = (113, 200)
# 脚底线取 190，和 art/sprites_src/player/极简定位模板 里标的那一条对齐。
# 旧版这里写的是 198，比现有分层素材的底边低八像素，接进游戏会整体浮起。
GROUND_Y = 190
STAND_HEIGHT = 186

LIGHT_SOLID = 230.0
LIGHT_CLEAR = 241.0
KEY_LOW = 10.0
KEY_HIGH = 46.0


def load_rgb(path):
    return Image.open(path).convert("RGB")


def border_pixels(im, band=4):
    w, h = im.size
    px = im.load()
    out = []
    step_x = max(1, w // 64)
    step_y = max(1, h // 64)
    for x in range(0, w, step_x):
        for y in list(range(band)) + list(range(h - band, h)):
            out.append(px[x, y])
    for y in range(0, h, step_y):
        for x in list(range(band)) + list(range(w - band, w)):
            out.append(px[x, y])
    return out


def detect_bg(im):
    ps = border_pixels(im)
    total = float(len(ps))
    light = sum(1 for r, g, b in ps if min(r, g, b) >= 225) / total
    green = sum(1 for r, g, b in ps if g >= 90 and g - max(r, b) >= 45) / total
    magenta = sum(1 for r, g, b in ps if r >= 150 and b >= 150 and g <= 110) / total
    if green >= 0.5:
        return "green"
    if magenta >= 0.5:
        return "magenta"
    if light >= 0.5:
        return "light"
    return "light"


def bg_color(im, mode, band=4):
    ps = border_pixels(im, band)
    if mode == "light":
        ps = [p for p in ps if min(p) >= 200] or ps
    elif mode == "green":
        ps = [p for p in ps if p[1] - max(p[0], p[2]) >= 30] or ps
    elif mode == "magenta":
        ps = [p for p in ps if min(p[0], p[2]) - p[1] >= 30] or ps
    n = float(len(ps))
    return tuple(sum(p[i] for p in ps) / n for i in range(3))


def build_alpha(im, mode):
    w, h = im.size
    src = im.load()
    alpha = Image.new("L", (w, h))
    dst = alpha.load()
    for y in range(h):
        for x in range(w):
            r, g, b = src[x, y]
            if mode == "light":
                v = min(r, g, b)
                if v >= LIGHT_CLEAR:
                    a = 0.0
                elif v <= LIGHT_SOLID:
                    a = 1.0
                else:
                    a = (LIGHT_CLEAR - v) / (LIGHT_CLEAR - LIGHT_SOLID)
            elif mode == "green":
                k = g - max(r, b)
                key = 0.0 if k <= KEY_LOW else (1.0 if k >= KEY_HIGH else (k - KEY_LOW) / (KEY_HIGH - KEY_LOW))
                a = 1.0 - key
            else:
                k = min(r, b) - g
                key = 0.0 if k <= KEY_LOW else (1.0 if k >= KEY_HIGH else (k - KEY_LOW) / (KEY_HIGH - KEY_LOW))
                a = 1.0 - key
            dst[x, y] = int(round(a * 255))
    return alpha


def decontaminate(im, alpha, mode, bg):
    """按背景色回收边缘像素，去掉白边和绿边。"""
    w, h = im.size
    src = im.load()
    av = alpha.load()
    out = Image.new("RGB", (w, h))
    dst = out.load()
    br, bgc, bb = bg
    for y in range(h):
        for x in range(w):
            a = av[x, y]
            if a == 0:
                dst[x, y] = (0, 0, 0)
                continue
            r, g, b = src[x, y]
            if a == 255:
                dst[x, y] = (r, g, b)
                continue
            k = a / 255.0
            nr = (r - (1.0 - k) * br) / k
            ng = (g - (1.0 - k) * bgc) / k
            nb = (b - (1.0 - k) * bb) / k
            if mode == "green":
                ng = min(ng, max(nr, nb))
            elif mode == "magenta":
                nr = min(nr, ng)
                nb = min(nb, ng)
            dst[x, y] = (
                max(0, min(255, int(round(nr)))),
                max(0, min(255, int(round(ng)))),
                max(0, min(255, int(round(nb)))),
            )
    return out


def clean_alpha(alpha, floor=64):
    """去掉背景残留的零星噪点，避免外框被撑大。"""
    alpha = alpha.point(lambda v: 0 if v < floor else v)
    alpha = alpha.filter(ImageFilter.MedianFilter(3))
    return alpha.point(lambda v: 0 if v < floor else v)


def content_height(alpha):
    bb = alpha.getbbox()
    return 0 if bb is None else bb[3] - bb[1]


def to_frame(rgb, alpha, scale, canvas=CANVAS, ground=GROUND_Y):
    rgba = Image.merge("RGBA", (*rgb.split(), alpha))
    bb = alpha.getbbox()
    if bb is None:
        return Image.new("RGBA", canvas, (0, 0, 0, 0)), 0
    crop = rgba.crop(bb)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    small = crop.convert("RGBa").resize((nw, nh), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    x = int(round(canvas[0] / 2.0 - nw / 2.0))
    y = ground - nh
    out.paste(small, (x, y), small)
    return out, nh


def process(path, out_dir, mode, scale, canvas, ground):
    im = load_rgb(path)
    if mode == "auto":
        mode = detect_bg(im)
    bg = bg_color(im, mode)
    alpha = clean_alpha(build_alpha(im, mode))
    rgb = decontaminate(im, alpha, mode, bg)
    frame, nh = to_frame(rgb, alpha, scale, canvas, ground)
    name = os.path.splitext(os.path.basename(path))[0] + ".png"
    target = os.path.join(out_dir, name)
    frame.save(target)
    print("%s  背景=%s  内容=%spx  输出=%s" % (os.path.basename(path), mode, nh, target))
    return alpha


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--src", required=True, help="单张图片或目录")
    parser.add_argument("--out", required=True, help="输出目录")
    parser.add_argument("--bg", default="auto", choices=["auto", "light", "green", "magenta"])
    parser.add_argument("--ref", default=None, help="站立参考帧，用它推导统一缩放")
    parser.add_argument("--height", type=int, default=STAND_HEIGHT, help="站立时在画布上的像素高度")
    parser.add_argument("--fit", action="store_true", help="按画布宽度总图缩放，防止超出左右边界")
    parser.add_argument("--ground", type=int, default=GROUND_Y)
    parser.add_argument("--canvas", default="%dx%d" % CANVAS)
    args = parser.parse_args()

    cw, ch = [int(v) for v in args.canvas.lower().split("x")]
    canvas = (cw, ch)

    if os.path.isdir(args.src):
        files = sorted(
            p for p in glob.glob(os.path.join(args.src, "*"))
            if os.path.splitext(p)[1].lower() in (".png", ".jpg", ".jpeg", ".webp")
        )
    else:
        files = [args.src]
    if not files:
        print("没有找到图片")
        return 1

    os.makedirs(args.out, exist_ok=True)

    scale = 1.0
    if args.ref:
        ref = load_rgb(args.ref)
        ref_mode = detect_bg(ref) if args.bg == "auto" else args.bg
        ref_alpha = clean_alpha(build_alpha(ref, ref_mode))
        ref_h = content_height(ref_alpha)
        ref_bb = ref_alpha.getbbox()
        if ref_h <= 0:
            print("参考帧没有内容")
            return 1
        scale = args.height / float(ref_h)
        if args.fit:
            ref_w = ref_bb[2] - ref_bb[0]
            scale = min(scale, (cw - 2) / float(ref_w))
        print("参考帧 %sx%s，缩放 %.4f" % (ref_bb[2] - ref_bb[0], ref_h, scale))

    for p in files:
        process(p, args.out, args.bg, scale, canvas, args.ground)
    return 0


if __name__ == "__main__":
    sys.exit(main())
