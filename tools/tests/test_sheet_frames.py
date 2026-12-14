"""角色多格图拆帧测试：背景抠除、脚下阴影去除、噪点丢弃、分格顺序、脚底线对齐。

不依赖真实素材：现场合成一张 2×2 的假图，每格放一个高低不同的黑块当角色，
底下压一个浅灰椭圆当阴影，再撒一个格内编号、一条分隔线和一个远离角色的噪点。
"""
from __future__ import annotations

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools" / "art"))

import sheet_frames as sf

CELL = (120, 160)
COLS, ROWS = 2, 2
GROUND = 150
CANVAS = (113, 200)
MARGIN = 4
DUST = (10, 40)          # 第一格左上角附近的孤立噪点，位置固定便于断言


def make_sheet(path: Path) -> Path:
    img = Image.new("RGB", (CELL[0] * COLS, CELL[1] * ROWS), (250, 250, 250))
    d = ImageDraw.Draw(img)
    heights = [70, 84, 76, 88]          # 四格的身体高度故意不一样，用来检验统一高度
    for i, h in enumerate(heights):
        cx = (i % COLS) * CELL[0]
        cy = (i // COLS) * CELL[1]
        top = cy + CELL[1] - 20 - h
        d.rectangle([cx + 40, top, cx + 80, cy + CELL[1] - 20], fill=(8, 8, 10))
        # 脚下的软阴影：中性浅灰椭圆，比背景暗、比身体亮
        d.ellipse([cx + 28, cy + CELL[1] - 26, cx + 94, cy + CELL[1] - 8], fill=(205, 200, 203))
        # 格内编号 + 分隔线 + 远处噪点：都不是角色，必须被丢掉
        d.text((cx + 10, cy + 8), str(i + 1), fill=(20, 20, 20))
    d.line([0, CELL[1], img.width, CELL[1]], fill=(60, 60, 60))
    d.rectangle([DUST[0], DUST[1], DUST[0] + 2, DUST[1] + 2], fill=(8, 8, 10))
    img.save(path)
    return path


def run_pipeline(path: Path):
    """照 sheet_frames 主流程走一遍，返回 (rgba, alpha, 每格信息)。"""
    rgb = np.asarray(Image.open(path).convert("RGB"))
    alpha, _bg, bg_rgb = sf.neutral_bg_key(rgb)
    alpha = sf.drop_soft_shadow(rgb, alpha, COLS, ROWS)
    infos, keep = sf.frame_content(alpha, COLS, ROWS)
    alpha = np.where(keep, alpha, 0.0)
    rgb, alpha = sf.fill_enclosed_holes(rgb, alpha)
    rgba = Image.fromarray(np.dstack([sf.cut_out(rgb, alpha, bg_rgb), (alpha * 255).astype(np.uint8)]), "RGBA")
    return rgba, alpha, infos


def test_background_and_shadow_removed(tmp_path):
    _rgba, alpha, _infos = run_pipeline(make_sheet(tmp_path / "sheet.png"))
    # 画面四角是纯背景
    assert alpha[2, 2] == 0.0
    # 阴影椭圆露在角色两侧，被抠干净 —— 角色本体只占每格中间 40 像素宽
    cy = CELL[1] - 18
    for x in range(30, 40):
        assert alpha[cy, x] == 0.0, "脚下阴影没去掉（x=%d）" % x
        assert alpha[cy, CELL[0] + x] == 0.0


def test_noise_and_labels_dropped(tmp_path):
    _rgba, alpha, _infos = run_pipeline(make_sheet(tmp_path / "sheet.png"))
    # 远离角色的噪点、格内编号、分隔线都不该留下不透明像素
    assert alpha[DUST[1] + 1, DUST[0] + 1] == 0.0, "孤立噪点没被丢掉"
    assert alpha[CELL[1] - 1, CELL[0] + 4] == 0.0, "分隔线没被丢掉"


def test_cells_split_in_reading_order(tmp_path):
    _rgba, _alpha, infos = run_pipeline(make_sheet(tmp_path / "sheet.png"))
    assert all(i is not None for i in infos), "有格没找到角色"
    # 编号和分隔线比角色小得多，不该把包围盒撑到格顶
    for i, info in enumerate(infos):
        cell_x = (i % COLS) * CELL[0]
        cell_y = (i // COLS) * CELL[1]
        assert info["box"][0] >= cell_x + 35, "左边界把编号算进去了"
        assert info["box"][1] >= cell_y + CELL[1] - 25 - 95, "上边界把编号算进去了"
    # 行优先：第一格在最左、第三格在第二行
    assert infos[0]["box"][0] < infos[1]["box"][0]
    assert infos[0]["box"][1] < infos[2]["box"][1]


def test_common_height_limited_by_width_and_cap():
    infos = [{"w": 200, "h": 100}, {"w": 300, "h": 100}]
    # 最宽那一帧决定上限：105 像素可用宽度 × 100 高 ÷ 300 宽 = 35
    assert sf.common_height(infos, 186, 105) == 35
    # 宽度都够时按给定高度封顶
    assert sf.common_height([{"w": 40, "h": 100}], 186, 105) == 186


def test_helmet_scale_equalizes_head_keeps_pose(tmp_path):
    """头盔当基准：四格整副角色画得大小不一，缩放后头和身子都要一样大。"""
    img = Image.new("RGB", (CELL[0] * COLS, CELL[1] * ROWS), (250, 250, 250))
    d = ImageDraw.Draw(img)
    head_sizes = [24, 32, 28, 36]
    for i, hh in enumerate(head_sizes):
        cx = (i % COLS) * CELL[0]
        cy = (i // COLS) * CELL[1]
        # 每一格整副角色按同一比例放大缩小，头和身子一起变 —— 这才对应生成图的实际偏差
        body_h = int(hh * 2.2)
        body_w = int(hh * 1.3)
        bottom = cy + CELL[1] - 20
        d.rectangle([cx + 40, bottom - body_h, cx + 40 + body_w, bottom], fill=(8, 8, 10))
        # 头盔：淡紫灰，蓝高于红、红高于绿
        d.rectangle([cx + 44, bottom - body_h - hh, cx + 44 + body_w - 8, bottom - body_h + 2],
                    fill=(210, 204, 222))
    img.save(tmp_path / "head_sheet.png")

    rgb = np.asarray(Image.open(tmp_path / "head_sheet.png").convert("RGB"))
    alpha, _bg, bg_rgb = sf.neutral_bg_key(rgb)
    infos, keep = sf.frame_content(alpha, COLS, ROWS)
    alpha = np.where(keep, alpha, 0.0)
    rgb, _alpha = sf.fill_enclosed_holes(rgb, alpha)
    rgba = Image.fromarray(np.dstack([sf.cut_out(rgb, alpha, bg_rgb), (alpha * 255).astype(np.uint8)]), "RGBA")

    for info in infos:
        hb = sf.helmet_box(rgb, info["box"])
        assert hb is not None, "合成图上没量到头盔"
        info["head_h"] = hb[1] - hb[0] + 1

    head = sf.common_head(infos, 40, CANVAS[0] - 2 * MARGIN)
    heads, bodies, bottoms = [], [], []
    for info in infos:
        img_out = sf.render_frame(rgba, info, head / float(info["head_h"]), CANVAS, GROUND, MARGIN)
        bb = img_out.split()[3].getbbox()
        hb = sf.helmet_box(np.asarray(img_out), bb)
        heads.append(hb[1] - hb[0] + 1)
        bodies.append(bb[3] - bb[1])
        bottoms.append(bb[3])
    assert max(heads) - min(heads) <= 1, "各帧头盔高度不一致：%s" % heads
    # 合成图的身高是按“头盔×2.2”取整画出来的，比例本来就有零点几的差，
    # 缩放后落到几像素误差是正常的；这里只防“根本没按头盔对齐”那种大偏差。
    assert max(bodies) - min(bodies) <= 6, "各帧身子高度不一致：%s" % bodies
    assert all(b == GROUND for b in bottoms), "脚底线没对齐：%s" % bottoms


def test_frames_share_height_and_sit_on_ground(tmp_path):
    rgba, _alpha, infos = run_pipeline(make_sheet(tmp_path / "sheet.png"))
    usable_w = CANVAS[0] - 2 * MARGIN
    common = float(sf.common_height(infos, 141, usable_w))
    boxes = []
    for info in infos:
        img = sf.render_frame(rgba, info, common / float(info["h"]), CANVAS, GROUND, MARGIN)
        boxes.append(img.split()[3].getbbox())
    bottoms = [bb[3] for bb in boxes]
    heights = [bb[3] - bb[1] for bb in boxes]
    assert all(b == GROUND for b in bottoms), "脚底线没对齐：%s" % bottoms
    assert len(set(heights)) == 1, "各帧高度不一致：%s" % heights
    assert all(bb[0] >= 0 and bb[2] <= CANVAS[0] for bb in boxes), "有帧横向溢出画布"
