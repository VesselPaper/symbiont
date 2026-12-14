"""把目标参考图蒸馏成可编排的代码形状。

流程：抠底 -> 按材质归类 -> 众数平滑 -> 连通域 -> 轮廓跟踪 -> 折线简化 -> 写成 JSON。
之后由 render_shape.py 读这份 JSON 重绘，改坐标就能改动作，不需要出图模型。

用法：
    python tools/art/distill_reference.py --analyze
    python tools/art/distill_reference.py
"""

import argparse
import json
import os
import sys
from collections import deque

import numpy as np
from PIL import Image, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame_from_image import bg_color, build_alpha, clean_alpha, decontaminate, detect_bg, load_rgb

OUT = os.path.join("art", "sprites_src", "player")
REF = os.path.join(OUT, "目标形象参考.jpg")
SHAPE = os.path.join(OUT, "player_shape.json")

CANVAS = (113, 200)
GROUND = 190
TOP_MARGIN = 4

CODES = {
    "cloth": 1,
    "cloak_dark": 2,
    "cloak_light": 3,
    "helmet_dark": 4,
    "helmet_side": 5,
    "helmet_light": 6,
    "eye_ring": 7,
    "eye_core": 8,
}
CODE_TO_NAME = {v: k for k, v in CODES.items()}

DRAW_ORDER = [
    "cloth", "cloak_dark", "cloak_light",
    "helmet_side", "helmet_light", "helmet_dark",
    "eye_ring", "eye_core",
]

SWORD_X_MAX = 0.36
MIN_AREA = {"eye_ring": 150, "eye_core": 150}
DEFAULT_MIN_AREA = 700
MAX_PER_MATERIAL = 6
RDP_EPS = 2.0


def load_reference():
    im = load_rgb(REF)
    mode = detect_bg(im)
    alpha = clean_alpha(build_alpha(im, mode))
    rgb = decontaminate(im, alpha, mode, bg_color(im, mode))
    rgb = rgb.filter(ImageFilter.MedianFilter(3))
    return np.asarray(rgb, dtype=np.int16), np.asarray(alpha)


PALETTE = [
    ("cloth", (0, 0, 0)),
    ("cloak_dark", (108, 95, 105)),
    ("cloak_light", (152, 132, 141)),
    ("helmet_dark", (71, 62, 72)),
    ("helmet_side", (146, 137, 154)),
    ("helmet_light", (214, 209, 222)),
]


def build_codes(rgb, mask):
    """按最近颜色归类，边界上的过渡像素不会被误判成浅色，成图里就不会出现白缝。"""
    r = rgb[:, :, 0].astype(np.int16)
    g = rgb[:, :, 1].astype(np.int16)
    b = rgb[:, :, 2].astype(np.int16)

    code = np.zeros(r.shape, dtype=np.uint8)
    eye = mask & (b - r > 45) & (b > 120)
    code[eye] = CODES["eye_ring"]
    code[eye & (b > 205) & (r > 150)] = CODES["eye_core"]

    rest = mask & ~eye
    flat = rgb[rest].astype(np.int32)
    best = np.zeros(len(flat), dtype=np.int32)
    bestd = np.full(len(flat), 1 << 30, dtype=np.int64)
    for name, color in PALETTE:
        pal = np.array(color, dtype=np.int32)
        dist = ((flat - pal) ** 2).sum(axis=1)
        closer = dist < bestd
        bestd[closer] = dist[closer]
        best[closer] = CODES[name]
    code[rest] = best.astype(np.uint8)
    return code


def smooth_codes(code, mask, size=5):
    img = Image.fromarray(code, mode="L").filter(ImageFilter.ModeFilter(size))
    smoothed = np.array(img, dtype=np.uint8)
    smoothed[~mask] = 0
    return smoothed


def label_components(mask):
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    current = 0
    ys, xs = np.nonzero(mask)
    for y0, x0 in zip(ys, xs):
        if labels[y0, x0]:
            continue
        current += 1
        labels[y0, x0] = current
        q = deque([(y0, x0)])
        while q:
            y, x = q.popleft()
            for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ny, nx = y + dy, x + dx
                if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not labels[ny, nx]:
                    labels[ny, nx] = current
                    q.append((ny, nx))
    return labels, current


def fill_holes(comp):
    """把被自身包住的空洞补上，避免轮廓跟踪绕进内边界，闭合后中间漏底。"""
    ys, xs = np.nonzero(comp)
    if len(ys) == 0:
        return comp
    y0, y1 = int(ys.min()), int(ys.max()) + 1
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    sub = comp[y0:y1, x0:x1]
    inv = ~sub
    labels, count = label_components(inv)
    if count == 0:
        return comp
    edge = set(labels[0, :].tolist()) | set(labels[-1, :].tolist())
    edge |= set(labels[:, 0].tolist()) | set(labels[:, -1].tolist())
    holes = np.zeros_like(sub)
    for i in range(1, count + 1):
        if i in edge:
            continue
        holes |= labels == i
    out = comp.copy()
    out[y0:y1, x0:x1] = sub | holes
    return out


def trace_boundary(comp):
    h, w = comp.shape
    ys, xs = np.nonzero(comp)
    start = (int(ys.min()), int(xs[ys == ys.min()].min()))
    dirs = [(-1, 0), (-1, 1), (0, 1), (1, 1), (1, 0), (1, -1), (0, -1), (-1, -1)]

    def inside(y, x):
        return 0 <= y < h and 0 <= x < w and comp[y, x]

    contour = [start]
    cur = start
    back = 6
    for _ in range(400000):
        moved = False
        for k in range(8):
            d = (back + k) % 8
            dy, dx = dirs[d]
            ny, nx = cur[0] + dy, cur[1] + dx
            if inside(ny, nx):
                back = (d + 5) % 8
                cur = (ny, nx)
                contour.append(cur)
                moved = True
                break
        if not moved:
            break
        if cur == start and len(contour) > 8:
            break
    return [(x, y) for y, x in contour]


def rdp(points, eps):
    if len(points) < 3:
        return points
    pts = np.array(points, dtype=float)
    keep = np.zeros(len(pts), dtype=bool)
    keep[0] = keep[-1] = True
    stack = [(0, len(pts) - 1)]
    while stack:
        i, j = stack.pop()
        if j <= i + 1:
            continue
        a, b = pts[i], pts[j]
        ab = b - a
        norm = float(np.hypot(ab[0], ab[1]))
        seg = pts[i + 1:j]
        if norm == 0:
            dist = np.hypot(seg[:, 0] - a[0], seg[:, 1] - a[1])
        else:
            dist = np.abs(ab[0] * (seg[:, 1] - a[1]) - ab[1] * (seg[:, 0] - a[0])) / norm
        k = int(np.argmax(dist))
        if dist[k] > eps:
            keep[i + 1 + k] = True
            stack.append((i, i + 1 + k))
            stack.append((i + 1 + k, j))
    return [tuple(float(v) for v in p) for p in pts[keep]]


def analyze():
    rgb, alpha = load_reference()
    mask = alpha > 128
    code = smooth_codes(build_codes(rgb, mask), mask)
    total = int(mask.sum())
    print("有效像素", total)
    for name in DRAW_ORDER:
        cnt = int((code == CODES[name]).sum())
        print("%-14s %7d  %5.1f%%" % (name, cnt, 100.0 * cnt / total))
    print("未归类", int(((code == 0) & mask).sum()))


def collect_parts():
    rgb, alpha = load_reference()
    mask = alpha > 128
    code = smooth_codes(build_codes(rgb, mask), mask)
    h, w = mask.shape

    parts = []
    for name in DRAW_ORDER:
        cm = code == CODES[name]
        if not cm.any():
            continue
        labels, count = label_components(cm)
        min_area = MIN_AREA.get(name, DEFAULT_MIN_AREA)
        for i in range(1, count + 1):
            comp = labels == i
            area = int(comp.sum())
            if area < min_area:
                continue
            ys, xs = np.nonzero(comp)
            material = name
            if name in ("helmet_side", "helmet_light", "helmet_dark") and float(xs.max()) / w < SWORD_X_MAX:
                material = "steel"
            parts.append({"material": material, "comp": comp, "area": area})
    return parts, mask, rgb


def distill():
    parts, mask, rgb = collect_parts()
    if not parts:
        raise SystemExit("没有提取到任何形状")

    body = [p for p in parts if p["material"] != "steel"]
    if not body:
        raise SystemExit("没有提取到身体形状")

    allx, ally = [], []
    for p in body:
        ys, xs = np.nonzero(p["comp"])
        allx.append(xs)
        ally.append(ys)
    xs_cat = np.concatenate(allx)
    ys_cat = np.concatenate(ally)
    x0, x1 = float(xs_cat.min()), float(xs_cat.max())
    y0, y1 = float(ys_cat.min()), float(ys_cat.max())
    bw, bh = x1 - x0, y1 - y0

    kept = sorted(body, key=lambda p: (DRAW_ORDER.index(p["material"]), -p["area"]))
    limited, seen = [], {}
    for p in kept:
        name = p["material"]
        seen[name] = seen.get(name, 0) + 1
        if seen[name] > MAX_PER_MATERIAL:
            continue
        limited.append(p)
    body = limited

    props = [p for p in parts if p["material"] == "steel"]

    scale = min((GROUND - TOP_MARGIN) / bh, (CANVAS[0] - 2) / bw)
    ox = CANVAS[0] / 2.0 - (x0 + bw / 2.0) * scale
    oy = GROUND - y1 * scale

    def emit(poly_list):
        out = []
        for p in poly_list:
            contour = trace_boundary(fill_holes(p["comp"]))
            simplified = rdp(contour, RDP_EPS)
            if len(simplified) < 3:
                continue
            pts = [[round(px * scale + ox, 1), round(py * scale + oy, 1)] for px, py in simplified]
            sel = p["comp"]
            mean = rgb[sel].mean(axis=0) if sel.any() else np.array([0, 0, 0])
            color = [int(round(v)) for v in mean]
            out.append({"material": p["material"], "color": color, "points": pts})
        return out

    data = {
        "canvas": list(CANVAS),
        "ground": GROUND,
        "source": os.path.basename(REF),
        "scale": round(scale, 5),
        "source_bbox": [x0, y0, x1, y1],
        "parts": emit(body),
        "props": emit(props),
    }
    with open(SHAPE, "w", encoding="utf-8") as fh:
        json.dump(data, fh, ensure_ascii=False, indent=1)

    print("已写出", SHAPE)
    print("缩放 %.4f 画布内 %.1f x %.1f" % (scale, bw * scale, bh * scale))
    print("身体形状 %d 个，点数 %d" % (len(data["parts"]), sum(len(p["points"]) for p in data["parts"])))
    print("武器形状 %d 个，点数 %d" % (len(data["props"]), sum(len(p["points"]) for p in data["props"])))
    for p in data["parts"]:
        print("  %-13s 点数 %3d" % (p["material"], len(p["points"])))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--analyze", action="store_true")
    args = parser.parse_args()
    if args.analyze:
        analyze()
    else:
        distill()


if __name__ == "__main__":
    main()
