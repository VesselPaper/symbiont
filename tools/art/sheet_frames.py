"""把一张多格角色图拆成游戏可用的逐帧透明图。

生成模型一次出四到六帧拼成一张图，背景是纯白、浅灰或棋盘格，格角常带编号，格间有分隔线。
脚本按顺序做这几件事：按背景实际色值判定并抠掉背景；去掉踩在脚下的软阴影；
按行列切格，只留角色本体，编号、分隔线、噪点一并丢弃；补掉头盔里的抠底小洞；
一组帧缩放到同一角色高度；脚底线对齐到画布固定行。

用法：
    python tools/art/sheet_frames.py --src art/sprites_src/player/frames_src/idle_sheet.jpg \\
        --cols 2 --rows 2 --prefix idle --out art/sprites_src/player/frames --head-height 40
"""

import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from frame_from_image import CANVAS, GROUND_Y, load_rgb

# 背景判定：三种底色（纯白、浅灰、棋盘两档灰）都是中性色，靠彩度而非亮度区分。
# 彩度阈值必须小：头盔亮面是偏蓝的浅灰（彩度十几），放宽就会把头冠一起抠掉。
CHROMA = 10
MIN_BRIGHT = 195
# 边缘软化带宽：只有贴着背景的一两像素才按亮度做半透明，内部像素一律实心，
# 否则头盔的亮面会在内部莫名其妙地变半透明。
EDGE_PAD = 5
EDGE_RAMP = 22


def drop_soft_shadow(rgb, alpha, cols, rows, chroma=14, min_bright=180, tol=2,
                     band_ratio=0.18, loose_chroma=20, loose_tol=8):
    """去掉角色脚下的软阴影椭圆。

    生成图常在脚下压一个中性灰椭圆，它比黑布亮、比背景暗，靠背景连通抠不掉 ——
    布摆压住的那一段成了孤岛，直接留在画面里就是脚下一圈浅色亮边。
    判据是中性且偏红：头盔亮面偏蓝（蓝通道高于红），斗篷是褐色（彩度大），都不会被这条规则吃掉。
    往下的容差只在每格“内容底边以上一小段”里放宽：阴影一定贴地，头冠一定在顶上，
    用高度限制代替更精细的选色，才敢把浅色容忍度开到能吃掉阴影的脏边。
    """
    arr = rgb.astype(np.int16)
    lo = arr.min(axis=2)
    hi = arr.max(axis=2)
    chroma_v = hi - lo
    kick = arr[:, :, 2]

    h, w = lo.shape
    cell_w = w // cols
    cell_h = h // rows
    band = np.zeros(lo.shape, dtype=bool)
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * cell_w, r * cell_h
            cell_alpha = alpha[y0:y0 + cell_h, x0:x0 + cell_w]
            ys = np.where((cell_alpha > 0.3).any(axis=1))[0]
            if not len(ys):
                continue
            bottom = y0 + int(ys.max())
            top_of_band = max(y0, bottom - int(cell_h * band_ratio))
            band[top_of_band:bottom + 1, x0:x0 + cell_w] = True

    strict = (chroma_v <= chroma) & (lo >= min_bright) & (kick <= arr[:, :, 0] + tol)
    loose = (chroma_v <= loose_chroma) & (lo >= min_bright) & (kick <= arr[:, :, 0] + loose_tol)
    shadow = strict | (loose & band)
    return np.where(shadow, 0.0, alpha)


def box_mean(values, mask, radius, fallback):
    """掩码内的局部均值：积分图求窗口和，窗口里没有背景像素的地方回落到全图均值。"""
    h, w = values.shape
    ii = np.zeros((h + 1, w + 1), dtype=np.float64)
    ii[1:, 1:] = values.cumsum(0).cumsum(1)
    mm = np.zeros((h + 1, w + 1), dtype=np.float64)
    mm[1:, 1:] = mask.astype(np.float64).cumsum(0).cumsum(1)
    ys = np.arange(h)
    xs = np.arange(w)
    y0, y1 = np.clip(ys - radius, 0, h), np.clip(ys + radius + 1, 0, h)
    x0, x1 = np.clip(xs - radius, 0, w), np.clip(xs + radius + 1, 0, w)
    num = ii[y1][:, x1] - ii[y0][:, x1] - ii[y1][:, x0] + ii[y0][:, x0]
    den = mm[y1][:, x1] - mm[y0][:, x1] - mm[y1][:, x0] + mm[y0][:, x0]
    return np.where(den > 0.5, num / np.maximum(den, 1e-9), fallback)


def bg_tones(rgb, band=6, step=3):
    """从画面边缘取样，猜出这张图的背景是哪几个色。

    纯白底是一个色；棋盘格是深浅两档灰，所以最多给两个色。取候选像素的亮度两端，
    间隔够大就当成两档，否则并成一个。后面所有“是不是背景”的判断都以这几个色为准，
    不再用“够亮就算背景”这种阈值 —— 浅色头盔和浅色底只差一点彩度，靠亮度分不开。
    """
    arr = rgb.astype(np.int16)
    h, w = arr.shape[:2]
    samples = []
    for x in range(0, w, step):
        for y in list(range(band)) + list(range(h - band, h)):
            samples.append(arr[y, x])
    for y in range(0, h, step):
        for x in list(range(band)) + list(range(w - band, w)):
            samples.append(arr[y, x])
    vals = np.array(samples, dtype=np.float64)
    lum = vals.min(axis=1)
    dark = np.median(vals[lum <= np.percentile(lum, 15)], axis=0)
    light = np.median(vals[lum >= np.percentile(lum, 85)], axis=0)
    if float(np.abs(light - dark).max()) >= 12.0:
        return [dark, light]
    return [np.median(vals, axis=0)]


def neutral_bg_key(rgb, chroma=CHROMA, min_bright=MIN_BRIGHT, tone_tol=14,
                   edge_pad=EDGE_PAD, ramp=EDGE_RAMP, tones=None):
    """浅色或棋盘格背景 -> alpha。返回 (alpha 浮点数组 0..1, 背景掩码 bool, 局部背景色数组)。"""
    arr = rgb.astype(np.int16)
    lo = arr.min(axis=2)
    hi = arr.max(axis=2)
    if tones is None:
        tones = bg_tones(rgb)
    neutral = (hi - lo) <= chroma
    near_tone = np.zeros(lo.shape, dtype=bool)
    for tone in tones:
        delta = arr.astype(np.int32) - np.round(tone).astype(np.int32)
        dist = np.sqrt((delta * delta).sum(axis=2))
        near_tone |= dist <= tone_tol
    candidate = neutral & (lo >= min_bright) & near_tone

    # 从边框连通：棋盘格的深灰和浅白都是候选，只认“连到画面边上”的那片。
    bg = candidate & flood_from_border(candidate)

    # 局部背景亮度：贴着角色的半透明边缘要按“它旁边那块底”的颜色解混，
    # 棋盘格一深一浅，用全图平均值会把边缘染脏。
    lo_f = lo.astype(np.float64)
    local_min = box_mean(lo_f, bg, edge_pad, float(lo[bg].mean() if bg.any() else 240.0))

    bands = Image.fromarray(bg.astype(np.uint8) * 255, "L").filter(ImageFilter.MaxFilter(edge_pad))
    near_bg = (np.array(bands) > 0) & (~bg)
    alpha = np.ones(lo.shape, dtype=np.float32)
    alpha[bg] = 0.0
    edge = near_bg & (lo < local_min - 1.0)
    if edge.any():
        k = (local_min - lo.astype(np.float32)) / float(ramp)
        alpha[edge] = np.clip(k[edge], 0.0, 1.0)

    # 局部背景色（三通道），用来把边缘的底色减掉，去掉白边灰边
    bg_rgb = np.zeros(arr.shape, dtype=np.float64)
    for c in range(3):
        bg_rgb[:, :, c] = box_mean(rgb[:, :, c].astype(np.float64), bg, edge_pad, 240.0)
    return alpha, bg, bg_rgb


def cut_out(rgb, alpha, bg_rgb):
    """半透明像素按背景色解混：像素 = 前景*a + 背景*(1-a)，反解前景。"""
    a = alpha[:, :, None]
    out = np.zeros(rgb.shape, dtype=np.float32)
    solid = alpha >= 0.999
    out[solid] = rgb[solid].astype(np.float32)
    soft = ~solid & (alpha > 0.02)
    if soft.any():
        unmixed = (rgb[soft].astype(np.float32) - (1.0 - a[soft]) * bg_rgb[soft]) / a[soft]
        out[soft] = np.clip(unmixed, 0, 255)
    return out.astype(np.uint8)


def flood_from_border(mask):
    """从画面四边出发，填掉 mask 里连通的那一片。返回被填到的像素。

    自己写是因为 Pillow 的 ImageDraw.floodfill 在 12.x 上对大图静默不生效，
    换版本又会变，抠底这种基础步骤不能押在它的行为上。
    用行扫描填充：一行的连续段一次填完，再往上下两行丢种子，比逐像素塞队列快得多。
    """
    h, w = mask.shape
    filled = np.zeros((h, w), dtype=bool)
    stack = []
    for x in range(w):
        for y in (0, h - 1):
            if mask[y, x]:
                stack.append((x, y))
    for y in range(h):
        for x in (0, w - 1):
            if mask[y, x]:
                stack.append((x, y))
    while stack:
        x, y = stack.pop()
        if filled[y, x] or not mask[y, x]:
            continue
        x0 = x
        while x0 > 0 and mask[y, x0 - 1] and not filled[y, x0 - 1]:
            x0 -= 1
        x1 = x
        while x1 + 1 < w and mask[y, x1 + 1] and not filled[y, x1 + 1]:
            x1 += 1
        filled[y, x0:x1 + 1] = True
        for ny in (y - 1, y + 1):
            if ny < 0 or ny >= h:
                continue
            row = mask[ny, x0:x1 + 1] & ~filled[ny, x0:x1 + 1]
            if not row.any():
                continue
            idx = np.where(row)[0]
            prev = -2
            for i in idx:
                if i != prev + 1:
                    stack.append((x0 + int(i), ny))
                prev = int(i)
    return filled


def fill_holes(mask):
    """把被 mask 完全包住的空洞补上：补完就是一块实心剪影。"""
    holes = ~mask
    reached = flood_from_border(holes)
    return mask | (holes & ~reached)


def label_blobs(mask):
    """连通块列表：[(面积, (x0, y0, x1, y1), 像素坐标)]，4 连通。区域很小，纯 Python 也够快。"""
    h, w = mask.shape
    seen = np.zeros((h, w), dtype=bool)
    out = []
    for y0 in range(h):
        row = mask[y0]
        for x0 in range(w):
            if row[x0] and not seen[y0, x0]:
                stack = [(x0, y0)]
                seen[y0, x0] = True
                n = 0
                xa, ya, xb, yb = x0, y0, x0, y0
                pts = []
                while stack:
                    x, y = stack.pop()
                    n += 1
                    pts.append((x, y))
                    xa = min(xa, x)
                    xb = max(xb, x)
                    ya = min(ya, y)
                    yb = max(yb, y)
                    if x > 0 and mask[y, x - 1] and not seen[y, x - 1]:
                        seen[y, x - 1] = True
                        stack.append((x - 1, y))
                    if x + 1 < w and mask[y, x + 1] and not seen[y, x + 1]:
                        seen[y, x + 1] = True
                        stack.append((x + 1, y))
                    if y > 0 and mask[y - 1, x] and not seen[y - 1, x]:
                        seen[y - 1, x] = True
                        stack.append((x, y - 1))
                    if y + 1 < h and mask[y + 1, x] and not seen[y + 1, x]:
                        seen[y + 1, x] = True
                        stack.append((x, y + 1))
                out.append((n, (xa, ya, xb, yb), np.array(pts, dtype=np.int32)))
    return out


def helmet_box(rgb, box, row_ratio=0.35):
    """在包围盒里找头盔，返回它的上下沿；找不到返回 None。

    头盔是唯一不形变的部件，拿它当缩放基准最稳：布怎么摆、刀怎么甩都不影响头的大小。
    判据按色相走，中等以上亮度、蓝高于红、红略高于绿，也就是那身淡紫灰。
    刀是高光中性灰（红绿几乎相等），斗篷偏红，黑布亮度不够，都不在这条判据里。

    只按最大连通块还不够：刀尖和角尖这类细长突起会被连进来，把上下沿撑出去十几像素。
    所以再按行宽收一次：每行少于最宽一行三成的一律不算头盔，剩下的上下沿才是头的高度。
    """
    sub = rgb[box[1]:box[3], box[0]:box[2]].astype(np.int16)
    mask = ((sub[:, :, 2] - sub[:, :, 0]) >= 4) & ((sub[:, :, 0] - sub[:, :, 1]) >= 3) & (sub.min(axis=2) >= 80)
    blobs = label_blobs(mask)
    if not blobs:
        return None
    _area, blob, _pixels = max(blobs, key=lambda b: b[0])
    rows = mask[:, blob[0]:blob[2] + 1].sum(axis=1)
    rows = rows[blob[1]:blob[3] + 1]
    if rows.max() <= 0:
        return None
    keep = np.where(rows >= rows.max() * row_ratio)[0]
    if not len(keep):
        return None
    # 返回的是整张图的行号，要加上包围盒与 blob 的偏移
    return int(box[1] + blob[1] + keep[0]), int(box[1] + blob[1] + keep[-1])


def frame_content(alpha, cols, rows, keep_ratio=0.02):
    """逐格找出角色本体，返回 (每格包围盒与脚点, 只含角色的掩码)。

    只留够大的连通块：格内编号、分隔线和背景残留的零星亮点都在这一关被丢掉，
    否则它们会跟着角色一起被缩放贴进画布，变成角色身边飘的碎屑。
    """
    h, w = alpha.shape
    cell_w = w // cols
    cell_h = h // rows
    min_area = max(100, int(keep_ratio * cell_w * cell_h))
    frames = []
    keep = np.zeros(alpha.shape, dtype=bool)
    for r in range(rows):
        for c in range(cols):
            x0, y0 = c * cell_w, r * cell_h
            cell = alpha[y0:y0 + cell_h, x0:x0 + cell_w] > 0.35
            kept = []
            for area, (xa, ya, xb, yb), pixels in label_blobs(cell):
                if area < min_area:
                    continue
                # 横竖占满整格的多半是网格线，不是角色
                if (xb - xa + 1) >= cell_w * 0.96 and (yb - ya + 1) >= cell_h * 0.96:
                    continue
                keep[y0 + pixels[:, 1], x0 + pixels[:, 0]] = True
                kept.append(((xa, ya, xb, yb), area))
            if not kept:
                frames.append(None)
                continue
            xs = [min(b[0][0] for b in kept)]
            ys = [min(b[0][1] for b in kept)]
            xe = [max(b[0][2] for b in kept)]
            ye = [max(b[0][3] for b in kept)]
            box = (x0 + min(xs), y0 + min(ys), x0 + max(xe) + 1, y0 + max(ye) + 1)
            # 脚点：以最下 12% 那一层的不透明像素的水平重心为准。
            # 用整个包围盒的中线会把斗篷和背后的刀算进去，切换帧时人会左右抖。
            bottom = int(box[3] - max(4, (box[3] - box[1]) * 0.12))
            band = alpha[bottom:box[3], box[0]:box[2]] > 0.35
            cols_idx = np.where(band.any(axis=0))[0]
            if len(cols_idx):
                weight = band.sum(axis=0).astype(np.float32)
                foot_x = box[0] + float((cols_idx * weight[cols_idx]).sum() / weight[cols_idx].sum())
            else:
                foot_x = (box[0] + box[2]) / 2.0
            frames.append({"box": box, "foot_x": foot_x,
                           "w": box[2] - box[0], "h": box[3] - box[1], "area": sum(b[1] for b in kept)})
    return frames, keep


def fill_enclosed_holes(rgb, alpha, passes=6):
    """把角色内部的透明小洞补上。

    浅色头盔压在浅色棋盘上时，抠底会在头冠里留下几个像素的洞 —— 放大以后就是
    头盔上一条条黑缝。洞被角色包住，颜色就取周围实心像素的均值，alpha 一并立起来。
    """
    hole = alpha < 0.5
    if not hole.any():
        return rgb, alpha
    reached = flood_from_border(hole)
    enclosed = hole & ~reached
    if not enclosed.any():
        return rgb, alpha
    known = ~enclosed
    out = rgb.copy()
    todo = enclosed.copy()
    for _ in range(passes):
        if not todo.any():
            break
        cnt = box_mean(np.ones(todo.shape, dtype=np.float64), known, 1, 0.0)
        for ch in range(3):
            mean_ch = box_mean(out[:, :, ch].astype(np.float64), known, 1, 0.0)
            take = todo & (cnt > 0.5)
            out[take, ch] = np.clip(mean_ch[take], 0, 255).astype(np.uint8)
        cnt_ok = todo & (cnt > 0.5)
        known |= cnt_ok
        todo &= ~cnt_ok
    alpha = np.where(enclosed, 1.0, alpha)
    return out, alpha


def render_frame(rgba, info, scale, canvas, ground, margin):
    box = info["box"]
    crop = rgba.crop(box)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    # 预乘后再缩，透明边缘不会带出白边
    small = crop.convert("RGBa").resize((nw, nh), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", canvas, (0, 0, 0, 0))
    x = int(round(canvas[0] / 2.0 - (info["foot_x"] - box[0]) * scale))
    y = ground - nh
    x = min(max(x, margin), canvas[0] - nw - margin)
    out.paste(small, (x, y), small)
    return out


def contact_sheet(frames, path, scale=4):
    if not frames:
        return
    w = sum(f.width * scale for _n, f in frames) + 8 * (len(frames) + 1)
    h = max(f.height * scale for _n, f in frames) + 16
    sheet = Image.new("RGBA", (w, h), (24, 28, 32, 255))
    x = 8
    for _name, fr in frames:
        big = fr.resize((fr.width * scale, fr.height * scale), Image.NEAREST)
        sheet.paste(big, (x, 8), big)
        x += big.width + 8
    sheet.save(path)


def common_height(infos, height_arg, usable_w):
    """一组帧共用的画布内高度。

    逐帧各自缩放到同一高度，角色在待机时不会一胀一缩；高度取本组能共同达到的最大值：
    不超过 height_arg，也不让任何一帧横向溢出画布。换一套帧（走路、攻击）时把上一次
    打印出来的可用高度传回 --height，两组的绝对尺度才对得上，切动作时角色不会忽大忽小。
    """
    fits = [usable_w * i["h"] / float(i["w"]) for i in infos]
    return int(min(height_arg, *fits))


def common_head(infos, head_arg, usable_w):
    """一组帧共用的头盔高度。

    head_arg 为正就用它（两套帧传同一个值，跨套切换时头才一样大）；为 0 就取本组上限，
    也就是不让任何一帧横向溢出的最大头盔高度。头盔一致以后，身子高低由各自画的姿势决定。

    显式值超上限时直接报错而不是偷偷缩小：悄悄缩会让这一组和别的组取到不同尺度，
    正好破坏这个函数要保证的东西。
    """
    cap = min(usable_w * i["head_h"] / float(i["w"]) for i in infos)
    if head_arg > 0:
        if float(head_arg) > cap:
            raise ValueError("头盔高度 %d 会横向溢出，本组上限 %.1f" % (head_arg, cap))
        return float(head_arg)
    return float(int(cap))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", required=True, help="整张多格图")
    ap.add_argument("--out", required=True)
    ap.add_argument("--cols", type=int, required=True)
    ap.add_argument("--rows", type=int, required=True)
    ap.add_argument("--prefix", required=True, help="输出文件名前缀，按行列顺序编号")
    ap.add_argument("--start", type=int, default=1)
    ap.add_argument("--height", type=int, default=186, help="uniform 模式下的角色像素高度")
    ap.add_argument("--head-height", type=int, default=0,
                    help="head 模式下的头盔像素高度，两套帧要传同一个值；0 表示按本组上限自动取")
    ap.add_argument("--ground", type=int, default=GROUND_Y, help="脚底线所在的画布行")
    ap.add_argument("--canvas", default="%dx%d" % CANVAS)
    ap.add_argument("--margin", type=int, default=4)
    ap.add_argument("--scale-mode", choices=["head", "uniform", "per-frame"], default="head")
    ap.add_argument("--debug", default=None, help="输出一张四倍放大的拼图，便于目视")
    args = ap.parse_args()

    cw, ch = [int(v) for v in args.canvas.lower().split("x")]
    canvas = (cw, ch)
    rgb = np.asarray(load_rgb(args.src))
    alpha, _bg, bg_rgb = neutral_bg_key(rgb)
    alpha = drop_soft_shadow(rgb, alpha, args.cols, args.rows)
    infos, keep = frame_content(alpha, args.cols, args.rows)
    if any(i is None for i in infos):
        print("有空格：请检查 --cols / --rows / --start")
        return 1
    # 只保留角色本体：编号、网格线、背景亮点的 alpha 在这里一次性抹掉
    alpha = np.where(keep, alpha, 0.0)
    rgb, alpha = fill_enclosed_holes(rgb, alpha)
    rgba = Image.fromarray(np.dstack([cut_out(rgb, alpha, bg_rgb), (alpha * 255).astype(np.uint8)]), "RGBA")

    usable_w = cw - 2 * args.margin
    for info in infos:
        hb = helmet_box(rgb, info["box"])
        info["head_h"] = 0 if hb is None else hb[1] - hb[0] + 1

    # 缩放基准取头盔，不取整体高度：整体高度里混着斗篷开合和身子起伏，
    # 同一套待机里也会差出十个百分点，拿它归一会让角色的头一胀一缩。
    if args.scale_mode == "head":
        if any(i["head_h"] <= 0 for i in infos):
            print("有帧找不到头盔，检查配色是否偏离素材规范")
            return 1
        try:
            head = common_head(infos, args.head_height, usable_w)
        except ValueError as exc:
            print(exc)
            return 1
        scales = [head / float(i["head_h"]) for i in infos]
        print("本组头盔高度 %.0fpx（换算后角色约 %.0f 像素高）"
              % (head, sum(i["h"] * s for i, s in zip(infos, scales)) / len(infos)))
    elif args.scale_mode == "uniform":
        common = float(common_height(infos, args.height, usable_w))
        scales = [common / float(i["h"]) for i in infos]
        print("本组共用高度 %.0fpx（上限 %s）" % (common, args.height))
    else:
        scales = [min(args.height / float(i["h"]), usable_w / float(i["w"])) for i in infos]
        print("逐帧缩放：高度会随帧变化，仅用于单张补图")

    os.makedirs(args.out, exist_ok=True)
    written = []
    for n, (info, scale) in enumerate(zip(infos, scales), start=args.start):
        img = render_frame(rgba, info, scale, canvas, args.ground, args.margin)
        name = "%s_%d.png" % (args.prefix, n)
        img.save(os.path.join(args.out, name))
        written.append((name, img))
        bb = img.split()[3].getbbox()
        print("%-12s 源 %3dx%-3d 缩放 %.3f 画布内 %3dx%-3d bbox=%s"
              % (name, info["w"], info["h"], scale,
                 bb[2] - bb[0] if bb else 0, bb[3] - bb[1] if bb else 0, bb))
    if args.debug:
        contact_sheet(written, args.debug)
        print("拼图 -> %s" % args.debug)
    return 0


if __name__ == "__main__":
    sys.exit(main())
