"""按"看图"的方式切主角动作整图：不假设齐整网格，靠空白间隔把每个完整角色分出来。

生成模型的排版是松散的：有的格挨得近、有人的脚伸到下一行、还有一个人横跨两列。
硬套网格必然切掉东西。这里改成分两遍做：

第一遍，先按行找空白把图分成几条横带；
第二遍，在每条带里按列找空白把人切开，再把"几乎连在一起"的几块并成一个人
  ——判据是两块的间隙很窄、而且高度接近，说明它们本来就是同一个人的披风和身体。

输出 113x200、脚底线在第 190 行的成品帧，白色由内往外只清边缘连通的那一片，
角色身上的浅色和黑块都不动。

用法：
    python tools/art/sheet_see.py --src art/动作帧/主角/跳跃.png --prefix jump \
        --out art/sprites_src/player/frames --debug tmp/jump_preview.png
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame_from_image import CANVAS, GROUND_Y
from sheet_frames import label_blobs

STAND_HEIGHT = 130
MARGIN = 4
# 白色判定：RGB 三通道都接近 235 以上、且三通道差很小
WHITE_LEVEL = 232
WHITE_CHROMA = 22


def content_mask(path):
    im = Image.open(path).convert("RGBA")
    a = np.asarray(im).astype(np.int32)
    alpha = a[:, :, 3]
    rgb = a[:, :, :3]
    lo = rgb.min(axis=2)
    hi = rgb.max(axis=2)
    white = (lo >= WHITE_LEVEL) & ((hi - lo) <= WHITE_CHROMA)
    return im, (alpha > 8) & ~white


def runs_of(flags, min_len):
    out = []
    start = None
    for i, v in enumerate(flags):
        if v and start is None:
            start = i
        elif not v and start is not None:
            if i - start >= min_len:
                out.append((start, i - 1))
            start = None
    if start is not None and len(flags) - start >= min_len:
        out.append((start, len(flags) - 1))
    return out


def find_people(content, min_h=40, min_w=25, join_gap_ratio=0.06, join_height_ratio=0.55,
                typical_h=460, tall_ratio=1.45, merge_ratio=0.06):
    """返回 [(框, 主体掩码)]，按从上到下、从左到右排。

    做法是"看图"式的：把前景像素当成连成片的东西，8 邻接分块，
    每个块就是一个人的完整轮廓（头、披风、腿、背后的剑连在一起）。

    关键一步是把主体和杂块分开：相邻两帧在画面上会互相侵入 ——
    上面那一行的人脚踩进这一帧的取景范围，或者旁边那人的披风角飘过来。
    这些块自己也是完整的一块，但比 "这个人" 小一个数量级，
    所以按面积只认主体，杂块一律不算进这个人，抠图时也一并抹掉。

    为什么不用"先切行再切列"：跳跃图第三段里上下两三个人叠得很近，
    横带里所有行都有内容、列方向又全是人，按网格切会把人切成一条竖条。
    """
    blobs = label_blobs(content)
    if not blobs:
        return []
    areas = sorted((b[0] for b in blobs), reverse=True)
    biggest = areas[0]
    # 主体判定：面积够大、宽高都够一个人
    main_blocks = []
    for area, bb, pixels in blobs:
        bw = bb[2] - bb[0] + 1
        bh = bb[3] - bb[1] + 1
        if bw < min_w or bh < min_h or area < biggest * merge_ratio:
            continue
        main_blocks.append((area, bb, pixels))

    people = []
    for area, bb, pixels in main_blocks:
        box = (bb[0], bb[1], bb[2] + 1, bb[3] + 1)
        # 只保留主体自身的像素：同一取景范围里别的块（侵入的脚、飘来的披风角）全部丢掉
        mask = np.zeros(content.shape, dtype=bool)
        mask[bb[1]:bb[3] + 1, bb[0]:bb[2] + 1] = True
        body = np.zeros(content.shape, dtype=bool)
        body[pixels[:, 1], pixels[:, 0]] = True
        people.append((box, body))
    people.sort(key=lambda p: (p[0][1] // 200, p[0][0]))
    return people


def despeckle(img, min_area=6):
    """去掉成品的零碎噪点：面积很小的孤立小块一律抹掉。"""
    arr = np.asarray(img).copy()
    mask = arr[:, :, 3] > 40
    if not mask.any():
        return img
    keep = np.zeros(mask.shape, dtype=bool)
    for area, _bb, pixels in label_blobs(mask):
        if area >= min_area:
            keep[pixels[:, 1], pixels[:, 0]] = True
    arr[~keep, 3] = 0
    return Image.fromarray(arr, "RGBA")


def clear_border_white(img):
    """白底还原成透明：只清从画面四边连通进去的那片白。"""
    arr = np.asarray(img).copy()
    rgb = arr[:, :, :3].astype(np.int32)
    lo = rgb.min(axis=2)
    hi = rgb.max(axis=2)
    # 白底与半透过渡都算"背景那一侧"：过渡像素是被白底染亮的中性色
    whiteish = (lo >= WHITE_LEVEL - 18) & ((hi - lo) <= WHITE_CHROMA + 10)
    if not whiteish.any():
        return img
    import sheet_frames as sf
    arr[sf.flood_from_border(whiteish | (arr[:, :, 3] == 0)), 3] = 0
    return Image.fromarray(arr, "RGBA")


def native_canvas(crops, margin=MARGIN):
    """按"不缩放"的口径算五套动作共用的画布。

    宽取最宽的一帧，高取最高的一帧，四周各留 margin 像素，脚底线落在
    画布顶部往下 max_h + margin 那一行。

    为什么必须共用一张画布：帧精灵的左上角是对齐点，各帧尺寸不一样的话，
    换帧时整幅画会跟着尺寸平移，角色看起来一帧一帧地跳。画布只决定取景框，
    不改变任何一帧的像素大小。
    """
    w = max(c.width for c in crops)
    h = max(c.height for c in crops)
    return (w + 2 * margin, h + 2 * margin), h + margin


def paste_native(crop, canvas, ground, margin=MARGIN):
    """把一帧原始尺寸的裁图贴到共用画布上：脚底线贴 ground，左右居中。"""
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    x = int(round(canvas[0] / 2.0 - crop.width / 2.0))
    x = min(max(x, margin), canvas[0] - crop.width - margin)
    out.paste(crop, (x, ground - crop.height))
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True)
    ap.add_argument("--prefix", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--debug", help="拼一张预览，方便肉眼验收")
    args = ap.parse_args()

    im, content = content_mask(args.src)
    people = find_people(content)
    if not people:
        print("没找到角色")
        return 1
    # 每帧只保留主体块：相邻帧踩进来的脚、飘过来的披风角都在这一步去掉
    crops = []
    for box, body in people:
        crop = im.crop(box).convert("RGBA")
        arr = np.asarray(crop).copy()
        arr[~body[box[1]:box[3], box[0]:box[2]], 3] = 0
        crops.append(clear_border_white(Image.fromarray(arr, "RGBA")))
    crops = [despeckle(c) for c in crops]
    tallest = max(c.size[1] for c in crops)
    scale = STAND_HEIGHT / float(tallest)
    print("%s：分到 %d 个人，最高 %d 像素，缩放 %.5f" % (os.path.basename(args.src), len(crops), tallest, scale))

    os.makedirs(args.out, exist_ok=True)
    frames = []
    for i, c in enumerate(crops, start=1):
        bb = c.split()[3].getbbox()
        if bb:
            c = c.crop(bb)
        nw = max(1, int(round(c.width * scale)))
        nh = max(1, int(round(c.height * scale)))
        small = c.convert("RGBa").resize((nw, nh), Image.LANCZOS).convert("RGBA")
        out = Image.new("RGBA", CANVAS, (0, 0, 0, 0))
        x = int(round(CANVAS[0] / 2.0 - nw / 2.0))
        x = min(max(x, MARGIN), CANVAS[0] - nw - MARGIN)
        out.paste(small, (x, GROUND_Y - nh), small)
        # 缩放之后再过一遍去噪：缩采样会在边缘留下零星半透明点
        out = despeckle(out, min_area=4)
        name = "%s_%d.png" % (args.prefix, i)
        out.save(os.path.join(args.out, name))
        gb = out.split()[3].getbbox()
        print("%-12s 源 %3dx%-3d 画布内 %3dx%-3d" % (name, c.width, c.height, gb[2] - gb[0], gb[3] - gb[1]))
        frames.append(out)

    if args.debug:
        S = 2
        cols = min(5, len(frames))
        rows = (len(frames) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * (CANVAS[0] * S + 4) + 4, rows * (CANVAS[1] * S + 4) + 4), (60, 62, 66, 255))
        for i, f in enumerate(frames):
            big = f.resize((CANVAS[0] * S, CANVAS[1] * S), Image.LANCZOS)
            sheet.alpha_composite(big, (4 + (i % cols) * (CANVAS[0] * S + 4), 4 + (i // cols) * (CANVAS[1] * S + 4)))
        sheet.convert("RGB").save(args.debug)
        print("预览 -> %s" % args.debug)
    return 0


if __name__ == "__main__":
    sys.exit(main())
