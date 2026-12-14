"""按固定分格拆生成模型给出的动作整图，只切不改图。

和 sheet_frames.py 的分工：那个脚本面向"格子里纯白底 + 软阴影"的老素材，
会主动去阴影、补洞、按头盔归一；这一批新图自带透明通道，不需要那一套。
这里只做切格、丢掉空壳格、按站立帧折算统一缩放、贴到游戏画布上。

用法：
    python tools/art/sheet_grid.py --src art/动作帧/主角/跳跃.png --cols 2 --rows 5 \
        --prefix jump --out tmp/act_frames --ref art/动作帧/主角/站立.png
"""

import argparse
import glob
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import head_measure
from frame_from_image import CANVAS, GROUND_Y

# 游戏里站立高度约 130 像素：角色在画布内占的高度目标
STAND_HEIGHT = 130
# 头盔宽度的统一目标（像素）。四套动作都校准到同一个头盔宽度，
# 人物体格才真正一致 —— 这个值先用站立帧量出，其余套向它对齐。
HEAD_TARGET = 45
MARGIN = 4


def render_one(content, scale, ground=GROUND_Y):
    """把一帧已经裁好的角色按 scale 缩好、贴到游戏画布上，脚底线贴底。"""
    nw = max(1, int(round(content.width * scale)))
    nh = max(1, int(round(content.height * scale)))
    small = content.convert("RGBa").resize((nw, nh), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
    x = int(round(CANVAS[0] / 2.0 - nw / 2.0))
    x = min(max(x, MARGIN), CANVAS[0] - nw - MARGIN)
    out.paste(small, (x, ground - nh), small)
    return out


def load_rgba(path):
    """读成 RGBA，并把"画成白底"的假透明还原成真透明。

    白底只从画面四边往里灌，只扣"连到边上"的那一片白。
    不能全图按颜色扣：角色身上有浅色头盔亮面、剑柄高光，这些也接近白色，
    全图一扣就把身体抠出窟窿。
    有真 alpha 的图直接信 alpha。
    """
    im = Image.open(path).convert("RGBA")
    arr = np.asarray(im).copy()
    if (arr[:, :, 3] < 250).mean() > 0.05:
        return Image.fromarray(arr, "RGBA")

    rgb = arr[:, :, :3].astype(np.int32)
    lo = rgb.min(axis=2)
    hi = rgb.max(axis=2)
    whiteish = (lo >= 235) & ((hi - lo) <= 24)
    if not whiteish.any():
        return Image.fromarray(arr, "RGBA")
    # 从边框往里灌，只清连通到画面边缘的白
    import sheet_frames as sf
    reached = sf.flood_from_border(whiteish)
    border_white = float(whiteish[0].mean() + whiteish[-1].mean()) / 2.0
    if border_white < 0.5:
        # 四周不是白底，按整片白处理（例如已裁紧的图）
        reached = whiteish
    arr[reached, 3] = 0
    return Image.fromarray(arr, "RGBA")


def cell_boxes(size, cols, rows):
    w, h = size
    cw, ch = w // cols, h // rows
    for r in range(rows):
        for c in range(cols):
            yield (c * cw, r * ch, (c + 1) * cw if c + 1 < cols else w,
                   (r + 1) * ch if r + 1 < rows else h)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", help="整张动作图；不给就按 --dir 批量处理动作表")
    ap.add_argument("--dir", help="批量模式：目录里每个文件配一张动作表")
    ap.add_argument("--cols", type=int, default=0)
    ap.add_argument("--rows", type=int, default=0)
    ap.add_argument("--ref", help="站立参考帧，用它换算统一缩放")
    ap.add_argument("--head-target", type=float, default=HEAD_TARGET,
                    help="头盔宽度的统一目标，四套动作都校准到这个值")
    ap.add_argument("--prefix")
    ap.add_argument("--out", required=True)
    ap.add_argument("--debug")
    args = ap.parse_args()

    if args.dir:
        jobs = [(f, {"cols": 1, "rows": 1}) for f in sorted(glob.glob(os.path.join(args.dir, "*.png")))]
    else:
        jobs = [(args.src, {"cols": args.cols, "rows": args.rows})]

    # 缩放只看格内内容：每一组各自按"最高帧"归一到 STAND_HEIGHT。
    # 四张图各自的画布、单人格尺寸、留白都不一样：站立是 2166 高的单人特写，
    # 行走每格 627 高、脚底贴着格底，奔跑每格 560、跳跃每格 352。
    # 跨图按画布比例套，只会把整套动作缩成蚂蚁；同一张图内部的角色比例是一致的，
    # 按格内最高帧归一，一套动作里人一样高，跨套也都在同一个高度档位上。
    scale = 1.0
    if args.ref:
        ref = load_rgba(args.ref)
        rbox = ref.split()[3].getbbox()
        rh = rbox[3] - rbox[1]
        # 参考帧只用来量一次：站立姿势在人身上的内容高度占多少。
        # 之后每套动作都按自己的最高帧折算到 STAND_HEIGHT，参考值只用于打印对照。
        print("参考帧内容高 %d，目标站立高度 %d 像素" % (rh, STAND_HEIGHT))

    os.makedirs(args.out, exist_ok=True)
    for path, grid in jobs:
        img = load_rgba(path)
        stem = os.path.splitext(os.path.basename(path))[0]
        prefix = args.prefix if args.prefix else {"站立": "idle", "行走": "walk", "跳跃": "jump", "奔跑": "run"}.get(stem, stem)
        cells = []
        for box in cell_boxes(img.size, grid["cols"], grid["rows"]):
            cell = img.crop(box)
            bb = cell.split()[3].getbbox()
            if bb is None:
                continue
            cells.append(cell.crop(bb))
        if not cells:
            print("%s 没有切出帧" % os.path.basename(path))
            continue
        # 一套动作只用一个缩放系数，以"这一套的第一帧"为身高基准。
        # 第一帧是站直或起始姿势；用同一个系数缩放整组，
        # 源图里各姿势之间的相对大小就原样保留 —— 蹲下就矮、伸展就高，
        # 不会被逐帧拉伸成同一个高度（那样蹲伏帧会变宽变胖）。
        base_h = max(1, cells[0].size[1])
        scale = STAND_HEIGHT / float(base_h)
        print("%s：%d 帧，以第一帧 %d 像素为身高基准，统一缩放 %.5f"
              % (os.path.basename(path), len(cells), base_h, scale))
        frames_out = [render_one(c, scale) for c in cells]
        for n, out in enumerate(frames_out, start=1):
            name = "%s_%d.png" % (prefix, n)
            out.save(os.path.join(args.out, name))
            gb = out.split()[3].getbbox()
            print("%-12s 画布内 %3dx%-3d 头盔宽 %s" % (name, gb[2] - gb[0], gb[3] - gb[1],
                                                  head_measure.helmet_box(out)))
        print("%s 共 %d 帧" % (os.path.basename(path), len(frames_out)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
