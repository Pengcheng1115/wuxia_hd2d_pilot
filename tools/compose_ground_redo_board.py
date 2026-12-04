"""Compose Redesigned Ground Comparison Board:
Outputs stage2_地面重做对比板.png at project root and in deliverables/stage2_compare/.
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"E:\Antigravity_Projects\wuxia_hd2d_pilot"
SHOT_DIR = os.path.join(ROOT, "deliverables", "stage2_compare")
FONT_PATH = os.path.join(ROOT, "godot_project", "assets", "fonts", "LXGWWenKaiGB-Medium.ttf")
OUT_ROOT = os.path.join(ROOT, "stage2_地面重做对比板.png")
OUT_DELIV = os.path.join(SHOT_DIR, "stage2_地面重做对比板.png")

COL_HEADERS = [
    "旧版（1024px 写实贴图 + 旧绿苔斑）",
    "重做方案 A · 宋韵素青（冷青黛条石主路 / 素青正方砖广场 / 深青路缘 / 碎石墙边）",
    "重做方案 B · 沧州古砌（深冷大条石主路 / 暖灰 45° 古方砖广场 / 风化花岗路缘 / 粗碎石）",
]

ROWS = [
    ("机位 1 · 青溪渡拱桥前广场 + 中轴主路交界（白天干地 · 同机位无 HUD）", "gredo_1_qingxi_plaza"),
    ("机位 2 · 画舫渡西水街 + 当铺广场分界（白天干地 · 同机位无 HUD）", "gredo_2_yanyu_street_dry"),
    ("机位 3 · 画舫渡西水街烟雨夜景（已选烟雨 A + 水面 B + 湿街反光 · 无 HUD）", "gredo_3_yanyu_street_rainA"),
]


def load_font(sz: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_PATH, sz)


def main():
    mpath = os.path.join(SHOT_DIR, "ground_redo_metrics.json")
    metrics = {}
    if os.path.exists(mpath):
        with open(mpath, "r", encoding="utf-8") as f:
            metrics = json.load(f)

    cell_w, cell_h = 760, 428
    pad_x = 24
    gap_x = 18
    gap_y = 20
    top_h = 90
    col_h = 44
    row_lbl_h = 34
    total_w = pad_x * 2 + cell_w * 3 + gap_x * 2
    total_h = top_h + col_h + len(ROWS) * (row_lbl_h + cell_h + gap_y) + 22

    canvas = Image.new("RGB", (total_w, total_h), (16, 20, 24))
    draw = ImageDraw.Draw(canvas)
    f_big = load_font(32)
    f_sub = load_font(18)
    f_col = load_font(17)
    f_row = load_font(19)
    f_badge = load_font(15)

    draw.rectangle([0, 0, total_w, top_h], fill=(20, 27, 33))
    draw.line([0, top_h - 2, total_w, top_h - 2], fill=(198, 168, 108), width=3)
    draw.text((pad_x, 12), "《青溪寒刃》共享地面重做同机位对比板（待选定，尚未全量替换）", font=f_big, fill=(248, 236, 204))
    draw.text((pad_x, 54), "条石主路 / 方砖广场 / 碎石边巷三分区  |  边缘路缘石收口  |  苔藓仅限水岸与墙根台阶砖缝，彻底消除大块绿斑", font=f_sub, fill=(162, 208, 198))

    y_col = top_h + 8
    col_colors = [(198, 150, 138), (132, 224, 196), (238, 202, 128)]
    for ci, ch in enumerate(COL_HEADERS):
        cx = pad_x + ci * (cell_w + gap_x)
        draw.rectangle([cx, y_col, cx + cell_w, y_col + col_h - 6], fill=(26, 34, 40), outline=col_colors[ci], width=1)
        draw.text((cx + 10, y_col + 9), ch, font=f_col, fill=col_colors[ci])

    y_cur = y_col + col_h + 4
    tags = ["old", "optA", "optB"]
    for r_lbl, prefix in ROWS:
        draw.text((pad_x, y_cur + 4), r_lbl, font=f_row, fill=(220, 228, 226))
        y_img = y_cur + row_lbl_h
        for ci, tg in enumerate(tags):
            cx = pad_x + ci * (cell_w + gap_x)
            fn = f"{prefix}_{tg}.png"
            fp = os.path.join(SHOT_DIR, fn)
            if os.path.exists(fp):
                im = Image.open(fp).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
                canvas.paste(im, (cx, y_img))
            else:
                draw.rectangle([cx, y_img, cx + cell_w, y_img + cell_h], fill=(60, 22, 22))
                draw.text((cx + 20, y_img + 20), f"MISSING: {fn}", font=f_row, fill=(255, 180, 180))
            draw.rectangle([cx, y_img, cx + cell_w, y_img + cell_h], outline=col_colors[ci], width=2)
            m = metrics.get(fn)
            if isinstance(m, dict):
                luma = m.get("mean_luma", 0.0)
                blow = m.get("roi_blowout_pct", 0.0)
                btxt = f"luma={luma:.3f} | ROI>0.96={blow:.2f}%"
                bw, bh = 248, 24
                draw.rectangle([cx + cell_w - bw - 8, y_img + cell_h - bh - 8, cx + cell_w - 8, y_img + cell_h - 8], fill=(12, 16, 20))
                ok_col = (145, 232, 190) if (luma >= 0.16 and blow < 1.5) else (245, 150, 120)
                draw.text((cx + cell_w - bw - 2, y_img + cell_h - bh - 5), btxt, font=f_badge, fill=ok_col)
        y_cur = y_img + cell_h + gap_y

    canvas.save(OUT_ROOT, optimize=True)
    canvas.save(OUT_DELIV, optimize=True)
    print(f"[OK] saved ground redo compare board: {OUT_ROOT} size={canvas.size}")


if __name__ == "__main__":
    main()
