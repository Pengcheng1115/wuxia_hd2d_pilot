"""Compose confirmation board showing Water Option B + Yanyu Default Misty Rain Option A
(night & daytime canal + street vs original old shots)."""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"E:\Antigravity_Projects\wuxia_hd2d_pilot"
SHOT_DIR = os.path.join(ROOT, "deliverables", "stage2_compare")
FONT_PATH = os.path.join(ROOT, "godot_project", "assets", "fonts", "LXGWWenKaiGB-Medium.ttf")
OUT_ROOT = os.path.join(ROOT, "stage2_水面B_烟雨A_确认板.png")
OUT_DIR_COPY = os.path.join(SHOT_DIR, "stage2_水面B_烟雨A_确认板.png")


def load_font(sz: int):
    return ImageFont.truetype(FONT_PATH, sz)


def main():
    m_old = {}
    m_new = {}
    p_old = os.path.join(SHOT_DIR, "stage2_compare_metrics.json")
    p_new = os.path.join(SHOT_DIR, "rain_waterb_confirm_metrics.json")
    if os.path.exists(p_old):
        with open(p_old, "r", encoding="utf-8") as f:
            m_old = json.load(f)
    if os.path.exists(p_new):
        with open(p_new, "r", encoding="utf-8") as f:
            m_new = json.load(f)
    metrics = {**m_old, **m_new}

    rows = [
        (
            "机位 3A · 画舫渡运河（左：旧版晚霞噪点夜景 | 中：新版 水面B + 烟雨A 夜景 | 右：新版 水面B + 烟雨A 昼景）",
            [
                ("旧版 · 晚霞噪点夜景", "g3_yanyu_canal_night_old.png", (196, 150, 138)),
                ("新版 · 水面 B（水墨青澜）+ 烟雨 A 夜景", "confirm_3a_canal_night_waterB_rainA.png", (132, 220, 196)),
                ("新版 · 水面 B + 烟雨 A 白天默认态", "confirm_3c_canal_day_waterB_rainA.png", (235, 200, 128)),
            ],
        ),
        (
            "机位 3B · 画舫渡西水街（左：旧版晴天无雨 | 中：新版 烟雨A 夜景 | 右：新版 烟雨A 白天默认态）",
            [
                ("旧版 · 晴天无雨无雾", "g3_yanyu_street_rain_old.png", (196, 150, 138)),
                ("新版 · 水面 B + 烟雨 A 夜景（湿街灯晕）", "confirm_3b_street_night_waterB_rainA.png", (132, 220, 196)),
                ("新版 · 水面 B + 烟雨 A 白天默认态", "confirm_3b_street_day_waterB_rainA.png", (235, 200, 128)),
            ],
        ),
    ]

    cell_w, cell_h = 800, 450
    pad_x, gap_x, gap_y = 22, 16, 20
    hdr_h = 74
    row_lbl_h = 34
    col_lbl_h = 34
    w = pad_x * 2 + cell_w * 3 + gap_x * 2
    h = hdr_h + len(rows) * (row_lbl_h + col_lbl_h + cell_h + gap_y) + 18

    canvas = Image.new("RGB", (w, h), (16, 20, 24))
    draw = ImageDraw.Draw(canvas)
    f_big = load_font(28)
    f_row = load_font(19)
    f_col = load_font(17)
    f_badge = load_font(15)

    draw.rectangle([0, 0, w, hdr_h], fill=(22, 30, 36))
    draw.line([0, hdr_h - 2, w, hdr_h - 2], fill=(208, 174, 108), width=3)
    draw.text((pad_x, 18), "《青溪寒刃》水面 B（水墨青澜）全量替换 + 画舫渡默认烟雨 A（清润细雨）确认板", font=f_big, fill=(246, 234, 200))

    y = hdr_h + 10
    for r_title, cols in rows:
        draw.text((pad_x, y + 4), r_title, font=f_row, fill=(220, 228, 226))
        y += row_lbl_h
        for ci, (ctitle, fn, col_c) in enumerate(cols):
            cx = pad_x + ci * (cell_w + gap_x)
            draw.rectangle([cx, y, cx + cell_w, y + col_lbl_h - 4], fill=(26, 34, 40), outline=col_c, width=1)
            draw.text((cx + 10, y + 5), ctitle, font=f_col, fill=col_c)
            y_img = y + col_lbl_h
            fp = os.path.join(SHOT_DIR, fn)
            if os.path.exists(fp):
                im = Image.open(fp).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
                canvas.paste(im, (cx, y_img))
            draw.rectangle([cx, y_img, cx + cell_w, y_img + cell_h], outline=col_c, width=2)
            m = metrics.get(fn)
            if isinstance(m, dict):
                luma = m.get("mean_luma", 0.0)
                blow = m.get("roi_blowout_pct", 0.0)
                btxt = f"luma={luma:.3f} | ROI>0.96={blow:.2f}%"
                bw, bh = 248, 24
                draw.rectangle([cx + cell_w - bw - 8, y_img + cell_h - bh - 8, cx + cell_w - 8, y_img + cell_h - 8], fill=(12, 16, 20))
                ok_col = (145, 232, 190) if (luma >= 0.16 and blow < 1.5) else (245, 150, 120)
                draw.text((cx + cell_w - bw - 2, y_img + cell_h - bh - 5), btxt, font=f_badge, fill=ok_col)
        y += col_lbl_h + cell_h + gap_y

    canvas.save(OUT_ROOT, optimize=True)
    canvas.save(OUT_DIR_COPY, optimize=True)
    print(f"[OK] saved {OUT_ROOT} {canvas.size}")


if __name__ == "__main__":
    main()
