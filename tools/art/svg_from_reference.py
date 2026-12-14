"""把参考图转成矢量图，同时导出一张高分辨率 PNG。

思路：抠底 -> 按最近颜色归类 -> 闭运算合缝 -> 每块连通域描边 -> 输出 SVG 路径。
SVG 是矢量的，放大不会糊；PNG 是从同一批路径渲染出来的位图母版。

用法：
    python tools/art/svg_from_reference.py
    python tools/art/svg_from_reference.py --png-width 2260
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import distill_reference as dr

OUT = os.path.join("art", "sprites_src", "player")
SVG = os.path.join(OUT, "player_vector.svg")
PNG = os.path.join(OUT, "player_vector.png")

MIN_AREA = 60
EPS = 0.8
SEAM = 1.6
CLOSE = 7

FIXED_COLORS = {
    "eye_ring": (110, 155, 232),
    "eye_core": (221, 238, 255),
}


def close_mask(comp, size=CLOSE):
    """先闭运算，把细缝和窄裂口合上，再描轮廓，避免成图里出现白线。"""
    img = Image.fromarray((comp * 255).astype(np.uint8))
    img = img.filter(ImageFilter.MaxFilter(size)).filter(ImageFilter.MinFilter(size))
    return np.asarray(img) > 127


def collect():
    rgb, alpha = dr.load_reference()
    mask = alpha > 128
    code = dr.smooth_codes(dr.build_codes(rgb, mask), mask)
    shapes = []
    for name, value in dr.CODES.items():
        cm = code == value
        if not cm.any():
            continue
        labels, count = dr.label_components(cm)
        for i in range(1, count + 1):
            comp = labels == i
            area = int(comp.sum())
            if area < MIN_AREA:
                continue
            contour = dr.trace_boundary(dr.fill_holes(close_mask(comp)))
            simplified = dr.rdp(contour, EPS)
            if len(simplified) < 3:
                continue
            if name in FIXED_COLORS:
                color = list(FIXED_COLORS[name])
            else:
                color = [int(round(v)) for v in rgb[comp].mean(axis=0)]
            shapes.append({
                "area": area,
                "color": color,
                "points": simplified,
                "material": name,
            })
    shapes.sort(key=lambda s: -s["area"])
    return shapes


def bounds(shapes):
    xs = [p[0] for s in shapes for p in s["points"]]
    ys = [p[1] for s in shapes for p in s["points"]]
    return min(xs), min(ys), max(xs), max(ys)


def write_svg(shapes, path):
    x0, y0, x1, y1 = bounds(shapes)
    w, h = x1 - x0, y1 - y0
    parts = [
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %.1f %.1f" width="%.1f" height="%.1f">'
        % (w, h, w, h),
    ]
    for s in shapes:
        r, g, b = s["color"]
        hexc = "#%02X%02X%02X" % (r, g, b)
        d = "M " + " L ".join("%.2f %.2f" % (x - x0, y - y0) for x, y in s["points"]) + " Z"
        parts.append(
            '<path d="%s" fill="%s" stroke="%s" stroke-width="%.2f" stroke-linejoin="round"/>'
            % (d, hexc, hexc, SEAM)
        )
    parts.append("</svg>")
    with open(path, "w", encoding="utf-8") as fh:
        fh.write("\n".join(parts))
    return w, h


def render_png(shapes, path, target_width):
    x0, y0, x1, y1 = bounds(shapes)
    w, h = x1 - x0, y1 - y0
    k = target_width / float(w)
    size = (int(round(w * k)), int(round(h * k)))
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    seam = max(1, int(round(SEAM / 2.0 * k)))
    for s in shapes:
        r, g, b = s["color"]
        pts = [((x - x0) * k, (y - y0) * k) for x, y in s["points"]]
        d.polygon(pts, fill=(r, g, b, 255), outline=(r, g, b, 255), width=seam)
    img.save(path)
    return img.size


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--png-width", type=int, default=1130)
    args = parser.parse_args()

    shapes = collect()
    w, h = write_svg(shapes, SVG)
    print("已写出", SVG, "路径数 %d 尺寸 %.1f x %.1f" % (len(shapes), w, h))
    size = render_png(shapes, PNG, args.png_width)
    print("已写出", PNG, size)


if __name__ == "__main__":
    main()
