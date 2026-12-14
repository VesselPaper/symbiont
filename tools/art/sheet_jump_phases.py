"""把跳跃图按五行拆成五套动作：起跳、上升、最高点、下落循环、落地。

这张图的五行分别是一个阶段，行与行贴得很近、有时脚会踩进下一行的取景范围，
所以先按连通块把每个角色单独抠出来（主体之外的侵入物一并去掉），
再按每个角色中心的纵坐标归到五行，最后按行内从左到右排序。

这里不缩放：每一帧都用它在源图里的原始像素，直接贴到五套动作共用的画布上。
画布尺寸从这批裁图里量出来（最宽的一帧、最高的一帧），四周各留几个像素，
脚底线统一落在画布底部上方同样的距离，所以换帧时角色既不位移也不改大小。

用法：
    python tools/art/sheet_jump_phases.py --src "art/动作帧/主角/跳跃.png" \
        --out art/sprites_src/player/frames
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sheet_see

# 五行对应的动作名，顺序和图上从上到下一致
ROW_NAMES = ["jump_start", "jump_rise", "jump_apex", "jump_fall", "jump_land"]
# 出图时丢掉的帧：行号从 0 起（起跳 0、上升 1、最高点 2、下落 3、落地 4），帧号从 1 起。
# 上升的第二帧和第一第四帧几乎一样，最高点的第四帧和第三帧几乎一样，
# 留在循环里会让动作停一拍再走，丢掉这两帧循环才顺。
ROW_SKIP = {1: {2}, 2: {4}}
# 画布四周留的像素：留着是为了缩放后的边缘不被画布边界裁掉
MARGIN = 4
# 归行时相邻两人中心纵坐标超过这个距离就算换行
ROW_GAP = 120


def crop_person(im, box, body):
    """裁出一个人：只保留主体自身的像素，再把白底还原成透明。"""
    crop = im.crop(box).convert("RGBA")
    arr = np.asarray(crop).copy()
    arr[~body[box[1]:box[3], box[0]:box[2]], 3] = 0
    frame = sheet_see.clear_border_white(Image.fromarray(arr, "RGBA"))
    frame = sheet_see.despeckle(frame)
    bb = frame.split()[3].getbbox()
    return frame.crop(bb) if bb else frame


def group_rows(people, im):
    """按每个角色中心的纵坐标归行，返回每行按从左到右排好的裁图。"""
    rows = sorted(((b[1] + b[3]) / 2.0, b, m) for b, m in people)
    groups = []
    prev = None
    for cy, box, body in rows:
        if prev is None or cy - prev > ROW_GAP:
            groups.append([])
        groups[-1].append((cy, box, body))
        prev = cy
    out = []
    for group in groups:
        group.sort(key=lambda g: g[1][0])
        out.append([crop_person(im, box, body) for _cy, box, body in group])
    return out


def main(src, out_dir, margin=MARGIN):
    im, content = sheet_see.content_mask(src)
    people = sheet_see.find_people(content)
    if not people:
        print("没找到角色")
        return 1

    groups = group_rows(people, im)
    if len(groups) != len(ROW_NAMES):
        print("聚类出 %d 行，和预期的 %d 行不一致，先别用" % (len(groups), len(ROW_NAMES)))
        return 1
    # 丢掉不要的帧，剩下的按顺序重新编号
    groups = [[frame for i, frame in enumerate(row, start=1) if i not in ROW_SKIP.get(r, set())]
              for r, row in enumerate(groups)]

    flat = [frame for row in groups for frame in row]
    canvas, ground = sheet_see.native_canvas(flat, margin)
    print("共用画布 %dx%d，脚底线 %d，四周留 %d 像素" % (canvas[0], canvas[1], ground, margin))

    os.makedirs(out_dir, exist_ok=True)
    total = 0
    for name, row in zip(ROW_NAMES, groups):
        for i, frame in enumerate(row, start=1):
            out = sheet_see.paste_native(frame, canvas, ground, margin)
            out.save(os.path.join(out_dir, "%s_%d.png" % (name, i)))
            print("  %-14s 源 %3dx%-3d" % ("%s_%d" % (name, i), frame.width, frame.height))
            total += 1
        print("  -> %s 共 %d 帧" % (name, len(row)))
    print("合计 %d 帧，全部 %dx%d" % (total, canvas[0], canvas[1]))
    return 0


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default="art/动作帧/主角/跳跃.png")
    ap.add_argument("--out", default="art/sprites_src/player/frames")
    ap.add_argument("--margin", type=int, default=MARGIN)
    args = ap.parse_args()
    sys.exit(main(args.src, args.out, args.margin))
