"""从成品帧里切出空头盔，做成死亡时掉在地上的道具图。

角色改成整帧以后，"把头盔摘下来"这件事没有可拆的节点了，只能从帧里取。
取法是先按色相找到头盔这块（和缩放基准用的是同一套判据），补上被面甲开口咬掉的洞，
再按它的包围盒从帧里裁出来，保留原色。

用法：
    python tools/art/make_helmet_prop.py --src art/sprites_src/player/frames/idle_1.png \
        --out client/assets/art/player/helmet_prop.png
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import sheet_frames as sf


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, help="任意一张成品帧")
    ap.add_argument("--out", required=True)
    ap.add_argument("--pad", type=int, default=1, help="裁切时四周多留的像素")
    args = ap.parse_args()

    rgba = Image.open(args.src).convert("RGBA")
    arr = np.asarray(rgba)
    box = rgba.split()[3].getbbox()
    if box is None:
        print("源帧是空的")
        return 1

    # 头盔这块按色相找：蓝高于红、红略高于绿、亮度够
    sub = arr[box[1]:box[3], box[0]:box[2]].astype(np.int16)
    mask = ((sub[:, :, 2] - sub[:, :, 0]) >= 4) & ((sub[:, :, 0] - sub[:, :, 1]) >= 3) & (sub.min(axis=2) >= 80)
    blobs = sf.label_blobs(mask)
    if not blobs:
        print("这张帧里没找到头盔")
        return 1
    _area, blob, pixels = max(blobs, key=lambda b: b[0])
    x0, y0 = box[0] + blob[0], box[1] + blob[1]
    x1, y1 = box[0] + blob[2] + 1, box[1] + blob[3] + 1

    # 头冠里面甲开口是黑的，按色相找不到，会被当成洞；补洞后才是一整只盔
    helmet = np.zeros(arr.shape[:2], dtype=bool)
    helmet[box[1] + pixels[:, 1], box[0] + pixels[:, 0]] = True
    filled = sf.fill_holes(helmet)
    out = arr[y0:y1, x0:x1].copy()
    out[:, :, 3] = np.where(filled[y0:y1, x0:x1], 255, 0)
    out[~filled[y0:y1, x0:x1]] = 0

    if args.pad:
        out = np.pad(out, ((args.pad, args.pad), (args.pad, args.pad), (0, 0)))

    os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
    Image.fromarray(out, "RGBA").save(args.out)
    print("头盔道具 %dx%d -> %s" % (out.shape[1], out.shape[0], args.out))
    print("源帧里头盔左上角 (%d, %d)，画布中心 (%0.1f, %0.1f)"
          % (x0, y0, (x0 + x1 - 1) / 2.0, (y0 + y1 - 1) / 2.0))
    return 0


if __name__ == "__main__":
    sys.exit(main())
