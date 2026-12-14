"""量头盔尺寸，并据此把各套动作的缩放校准到同一物理尺度。

为什么需要它：四张源图的画布尺寸、人物像素尺度都不一样，靠"内容高度归一"
或者手工塞放大系数都不准 —— 蜷缩的姿势会被过度放大，猜出来的系数还各套不同。
头盔是刚性件，姿势怎么变它都不变，拿它的宽度当基准才是一次性解决。

判据按新美术的实际配色：头盔是冷蓝灰（蓝明显高于红、且不低于绿）；
披风是暖灰（蓝低于红），剑是中性灰但细长，所以再用面积和长宽比把剑排除。

用法（库）：
    from head_measure import helmet_box, median_helmet_width, scale_to_match
"""

import numpy as np

import sheet_frames as sf


def helmet_box(frame):
    """在一帧成品图上找头盔，返回 (宽, 高)；找不到返回 None。"""
    found = _helmet_bbox(frame)
    if found is None:
        return None
    return found[2] - found[0] + 1, found[3] - found[1] + 1


def helmet_center(frame):
    """头盔的中心坐标 (x, y)，用来给各帧统一对齐。

    姿势怎么变，头盔位置都是角色的"头"，拿它当各帧的对齐点，
    人就不会随姿势上下乱跳。
    """
    found = _helmet_bbox(frame)
    if found is None:
        return None
    return ((found[0] + found[2]) / 2.0, (found[1] + found[3]) / 2.0)


def _helmet_bbox(frame):
    """头盔的包围盒 (x0, y0, x1, y1)，找不到返回 None。"""
    arr = np.asarray(frame.convert("RGBA")).astype(np.int32)
    rgb = arr[:, :, :3]
    alpha = arr[:, :, 3]
    b = rgb[:, :, 2]
    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    mask = (b - r >= 5) & (b >= g) & (alpha > 128)
    if not mask.any():
        return None
    best = None
    for area, bb, _pix in sf.label_blobs(mask):
        if area < 150:
            continue
        w = bb[2] - bb[0] + 1
        h = bb[3] - bb[1] + 1
        ratio = w / float(h)
        # 头盔接近方形；细长的多半是背后那把剑
        if ratio < 0.55 or ratio > 2.2:
            continue
        if best is None or area > best[0]:
            best = (area, bb)
    if best is None:
        return None
    return best[1]


def median_helmet_width(frames):
    """一组帧里头盔宽度的中位数，量不到的帧跳过。"""
    widths = []
    for f in frames:
        got = helmet_box(f)
        if got:
            widths.append(got[0])
    if not widths:
        return 0.0
    widths.sort()
    mid = len(widths) // 2
    if len(widths) % 2:
        return float(widths[mid])
    return (widths[mid - 1] + widths[mid]) / 2.0


def reference_helmet_width(frames):
    """一组帧里"头盔最完整可见"的那个宽度，作为这一组头盔的真实尺寸。

    为什么不用中位数：被披风挡住的帧会量出偏窄的头盔，帧一多就把中位数带偏。
    取偏上分位（75%）更接近"没被挡时"的真值，又不会被个别误判的离群值顶上去。
    """
    widths = []
    for f in frames:
        got = helmet_box(f)
        if got:
            widths.append(got[0])
    if not widths:
        return 0.0
    widths.sort()
    idx = min(len(widths) - 1, int(round((len(widths) - 1) * 0.75)))
    return float(widths[idx])


def per_frame_scales(frames, target, outlier_ratio=1.45):
    """逐帧算缩放：让每一帧的头盔宽度都等于 target。

    同一张图里不同帧的头盔像素宽度并不一致（生成时每格重画，头部会差三四十个百分点），
    所以只能逐帧校准 —— 统一一个系数会让"头盔画得大的那几帧"被压小，
    而那些恰恰是站直、露得最全的帧。
    量不到、或明显偏离多数的帧，退回用中位数，避免被个别误判带飞。
    """
    widths = []
    for f in frames:
        got = helmet_box(f)
        widths.append(got[0] if got else 0)
    valid = sorted(w for w in widths if w > 0)
    if not valid:
        return [1.0] * len(frames)
    mid = valid[len(valid) // 2]
    scales = []
    for w in widths:
        if w <= 0 or w > mid * outlier_ratio or w < mid / outlier_ratio:
            scales.append(target / float(mid))
        else:
            scales.append(target / float(w))
    return scales


def scale_to_match(frames_at_scale, current_scale, target_head_w, rounds=2):
    """给定"已经在 current_scale 下渲染好的帧"，算出让它头盔宽等于目标值的缩放。

    缩放是线性的，所以一次测量就能得出系数；rounds 只是留一次复测的余量，
    实际用一次就够。返回新的缩放值。
    """
    scale = current_scale
    for i in range(max(1, rounds)):
        got = median_helmet_width(frames_at_scale)
        if got <= 0:
            return scale
        if abs(got - target_head_w) <= max(1.0, target_head_w * 0.02):
            break
        scale *= target_head_w / got
        if i + 1 < max(1, rounds):
            # 需要复测时调用方重新渲染；这里只在最后一轮返回修正后的值
            break
    return scale
