"""按 player_shape.json 重绘角色并按姿势导出帧。

形状全部来自代码里的多边形，改坐标或姿势参数就能改动作，不依赖出图模型。
绘制按四倍超采样再缩回 113x200，边缘与旧素材一样是抗锯齿的软边。

用法：
    python tools/art/render_shape.py --preview
    python tools/art/render_shape.py --demo
"""

import argparse
import json
import math
import os

from PIL import Image, ImageDraw

SHAPE = os.path.join("art", "sprites_src", "player", "player_shape.json")
PREVIEW = os.path.join("art", "sprites_src", "player", "_distill_preview.png")
DEMO = os.path.join("art", "sprites_src", "player", "_pose_demo.png")
FRAMES = os.path.join("art", "sprites_src", "player", "frames")

SUPERSAMPLE = 4
GROW = 0.45

MATERIAL_COLORS = {
    "cloth": (0, 0, 0),
    "steel": (161, 154, 172),
    "cloak_dark": (94, 76, 80),
    "cloak_light": (146, 124, 127),
    "helmet_dark": (110, 100, 120),
    "helmet_side": (161, 154, 172),
    "helmet_light": (206, 198, 213),
    "eye_ring": (110, 155, 232),
    "eye_core": (221, 238, 255),
}

DRAW_ORDER = [
    "steel", "cloth", "cloak_dark", "cloak_light",
    "helmet_side", "helmet_light", "helmet_dark",
    "eye_ring", "eye_core",
]

HEAD = ("helmet_side", "helmet_light", "helmet_dark", "eye_ring", "eye_core")
BASE_MATERIALS = ("cloth", "cloak_dark", "cloak_light")


def load_shape(path=SHAPE):
    with open(path, "r", encoding="utf-8") as fh:
        return json.load(fh)


def normalize(vx, vy):
    length = math.hypot(vx, vy)
    if length < 1e-9:
        return 0.0, 0.0
    return vx / length, vy / length


def grow(points, distance):
    """沿外法线外扩，用来吃掉相邻材质之间的一像素缝。外法线按多边形绕向取。"""
    n = len(points)
    if n < 3 or distance <= 0:
        return points
    signed = 0.0
    for i in range(n):
        x1, y1 = points[i]
        x2, y2 = points[(i + 1) % n]
        signed += x1 * y2 - x2 * y1
    sign = 1.0 if signed > 0 else -1.0
    normals = []
    for i in range(n):
        ax, ay = points[i]
        bx, by = points[(i + 1) % n]
        nx, ny = normalize((by - ay) * sign, -(bx - ax) * sign)
        normals.append((nx, ny))
    out = []
    for i in range(n):
        nx1, ny1 = normals[i - 1]
        nx2, ny2 = normals[i]
        dx, dy = normalize(nx1 + nx2, ny1 + ny2)
        dot = dx * nx2 + dy * ny2
        scale = distance / dot if dot > 0.25 else distance / 0.25
        out.append((points[i][0] + dx * scale, points[i][1] + dy * scale))
    return out


def rotate(points, degrees, pivot):
    if not degrees:
        return points
    rad = math.radians(degrees)
    cos, sin = math.cos(rad), math.sin(rad)
    px, py = pivot
    out = []
    for x, y in points:
        dx, dy = x - px, y - py
        out.append((px + dx * cos - dy * sin, py + dx * sin + dy * cos))
    return out


def apply_pose(part, pose):
    spec = pose.get(part["material"])
    pts = list(part["points"])
    if not spec:
        return pts
    pivot = spec.get("pivot", (56, 120))
    pts = rotate(pts, spec.get("rot", 0.0), pivot)
    scale = spec.get("scale", 1.0)
    if scale != 1.0:
        px, py = pivot
        pts = [(px + (x - px) * scale, py + (y - py) * scale) for x, y in pts]
    dx = spec.get("dx", 0.0)
    dy = spec.get("dy", 0.0)
    if dx or dy:
        pts = [(x + dx, y + dy) for x, y in pts]
    return pts


def render(shape, pose=None, include_props=False, background=None):
    pose = pose or {}
    w, h = shape["canvas"]
    size = (w * SUPERSAMPLE, h * SUPERSAMPLE)
    img = Image.new("RGBA", size, (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    parts = list(shape["parts"])
    if include_props:
        parts += shape.get("props", [])
    posed = [(p, apply_pose(p, pose)) for p in parts]
    posed.sort(key=lambda pp: DRAW_ORDER.index(pp[0]["material"]) if pp[0]["material"] in DRAW_ORDER else 99)

    def paint(part, pts, grow_by):
        if len(pts) < 3:
            return
        color = part.get("color") or MATERIAL_COLORS.get(part["material"], (255, 0, 255))
        color = tuple(int(v) for v in color)
        grown = grow(pts, grow_by)
        d.polygon([(x * SUPERSAMPLE, y * SUPERSAMPLE) for x, y in grown], fill=color + (255,))

    for part, pts in posed:
        if part["material"] in BASE_MATERIALS:
            paint(part, pts, GROW * 3.0)
    for part, pts in posed:
        paint(part, pts, GROW)

    img = img.resize((w, h), Image.LANCZOS)
    if background is not None:
        base = Image.new("RGBA", img.size, background + (255,))
        base.alpha_composite(img)
        return base
    return img


POSES = [
    ("idle_1", {}),
    ("idle_2", {
        "cloth": {"dy": -1.5},
        "helmet_light": {"dy": -1.5}, "helmet_side": {"dy": -1.5}, "helmet_dark": {"dy": -1.5},
        "eye_ring": {"dy": -1.5}, "eye_core": {"dy": -1.5},
        "cloak_light": {"rot": 4.0, "pivot": (46, 104)},
        "cloak_dark": {"rot": -3.0, "pivot": (74, 100)},
    }),
    ("idle_3", {
        "cloth": {"dy": -2.5},
        "helmet_light": {"dy": -2.5}, "helmet_side": {"dy": -2.5}, "helmet_dark": {"dy": -2.5},
        "eye_ring": {"dy": -2.5}, "eye_core": {"dy": -2.5},
        "cloak_light": {"rot": 7.0, "pivot": (46, 104)},
        "cloak_dark": {"rot": -5.0, "pivot": (74, 100)},
    }),
]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--preview", action="store_true")
    parser.add_argument("--demo", action="store_true")
    parser.add_argument("--export", action="store_true")
    parser.add_argument("--scale", type=int, default=8)
    args = parser.parse_args()

    shape = load_shape()
    if args.preview:
        frame = render(shape, background=(247, 245, 249))
        big = frame.resize((frame.width * args.scale, frame.height * args.scale), Image.NEAREST)
        big.save(PREVIEW)
        print("已写出", PREVIEW, big.size)
    if args.demo:
        tiles = []
        for _, pose in POSES:
            frame = render(shape, pose=pose, background=(247, 245, 249))
            tiles.append(frame.resize((frame.width * args.scale // 2,
                                       frame.height * args.scale // 2), Image.LANCZOS))
        w, h = tiles[0].size
        strip = Image.new("RGBA", (w * len(tiles), h), (247, 245, 249, 255))
        for i, tile in enumerate(tiles):
            strip.alpha_composite(tile, (i * w, 0))
        strip.save(DEMO)
        print("已写出", DEMO, strip.size)
    if args.export:
        os.makedirs(FRAMES, exist_ok=True)
        for name, pose in POSES:
            frame = render(shape, pose=pose)
            path = os.path.join(FRAMES, name + ".png")
            frame.save(path)
            print("已写出", path, frame.size)


if __name__ == "__main__":
    main()
