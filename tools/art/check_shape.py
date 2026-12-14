"""对比蒸馏结果与参考图，把漏掉的区域标出来。

用法：
    python tools/art/check_shape.py
"""

import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame_from_image import load_rgb, build_alpha, clean_alpha, decontaminate, detect_bg, bg_color
import render_shape

OUT = os.path.join("art", "sprites_src", "player")
REF = os.path.join(OUT, "目标形象参考.jpg")
DIFF = os.path.join(OUT, "_shape_diff.png")


def reference_on_canvas(shape):
    im = load_rgb(REF)
    mode = detect_bg(im)
    alpha = clean_alpha(build_alpha(im, mode))
    rgb = decontaminate(im, alpha, mode, bg_color(im, mode))
    rgba = Image.merge("RGBA", (rgb.split() + (alpha,)))
    x0, y0, x1, y1 = shape["source_bbox"]
    box = (int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1)))
    crop = rgba.crop(box)
    s = shape["scale"]
    cw, ch = shape["canvas"]
    w = max(1, int(round(crop.width * s)))
    h = max(1, int(round(crop.height * s)))
    small = crop.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
    canvas = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    ox = cw / 2.0 - (x0 + (x1 - x0) / 2.0) * s
    oy = shape["ground"] - y1 * s
    paste = (int(round(x0 * s + ox)), int(round(y0 * s + oy)))
    canvas.paste(small, paste, small)
    return canvas


def main():
    shape = render_shape.load_shape()
    ref = reference_on_canvas(shape)
    out = render_shape.render(shape)

    a_ref = np.asarray(ref.split()[3]) > 60
    a_out = np.asarray(out.split()[3]) > 60
    missing = a_ref & ~a_out
    extra = a_out & ~a_ref
    inter = (a_ref & a_out).sum()
    union = (a_ref | a_out).sum()
    print("参考像素 %d  结果像素 %d  交并比 %.3f" % (a_ref.sum(), a_out.sum(), inter / max(1, union)))
    print("漏画 %d  多画 %d" % (missing.sum(), extra.sum()))

    cw, ch = shape["canvas"]
    vis = Image.new("RGBA", (cw, ch), (255, 255, 255, 255))
    base = out.copy()
    tint = Image.new("RGBA", (cw, ch), (0, 0, 0, 0))
    d = ImageDraw.Draw(tint)
    for y in range(ch):
        for x in range(cw):
            if missing[y, x]:
                d.point((x, y), fill=(220, 40, 40, 255))
            elif extra[y, x]:
                d.point((x, y), fill=(40, 120, 220, 255))
    vis.alpha_composite(base)
    vis.alpha_composite(tint)
    vis.resize((cw * 8, ch * 8), Image.NEAREST).save(DIFF)
    print("已写出", DIFF)

    labels, count = __import__("distill_reference").label_components(missing)
    blobs = []
    for i in range(1, count + 1):
        ys, xs = np.nonzero(labels == i)
        if len(ys) < 12:
            continue
        blobs.append((len(ys), xs.min(), xs.max(), ys.min(), ys.max()))
    blobs.sort(reverse=True)
    print("漏画块数", len(blobs))
    for area, xa, xb, ya, yb in blobs[:10]:
        print("  面积 %4d  x %d..%d  y %d..%d" % (area, xa, xb, ya, yb))


if __name__ == "__main__":
    main()
