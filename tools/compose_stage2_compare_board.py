"""Compose Stage 2 Visual Polish Comparison Boards:
- Master combined comparison board at project root: stage2_视觉收口对比板.png
- Per-group zoom boards in deliverables/stage2_compare/
"""
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"E:\Antigravity_Projects\wuxia_hd2d_pilot"
SHOT_DIR = os.path.join(ROOT, "deliverables", "stage2_compare")
FONT_PATH = os.path.join(ROOT, "godot_project", "assets", "fonts", "LXGWWenKaiGB-Medium.ttf")
MASTER_OUT = os.path.join(ROOT, "stage2_视觉收口对比板.png")

GROUPS = [
    {
        "id": "group1_ground_compare.png",
        "title": "一、共享地面（1024px 写实贴图 -> 256px 风格化 Pixel-AA + 砖色/碎石/苔藓去重复）",
        "col_headers": [
            "旧版（1024px 写实重复贴图）",
            "方案 A · 青石润墨（256px 细腻水墨青石 + 柔和砖差）",
            "方案 B · 古镇斑驳（256px 硬朗手绘块面 + 强砖差苔藓）",
        ],
        "rows": [
            ("机位 1A · 青溪渡拱桥前广场", "g1_qingxi_plaza"),
            ("机位 1B · 画舫渡西水街", "g1_yanyu_street"),
        ],
    },
    {
        "id": "group2_water_compare.png",
        "title": "二、水面着色器（去白天晚霞噪点 -> DEPTH 水深吸收 + 昼夜天光 + 岸边白沫 + 低频像素波纹）",
        "col_headers": [
            "旧版（白天映晚霞橘噪点）",
            "方案 A · 清溪碧玉（低频像素网格静水 + 通透浅滩）",
            "方案 B · 水墨青澜（经典 HD-2D 横向阶梯像素波纹）",
        ],
        "rows": [
            ("机位 2A · 青溪渡拱桥（白天）", "g2_qingxi_bridge_water"),
            ("机位 2B · 画舫渡运河（白天）", "g2_yanyu_canal_water"),
        ],
    },
    {
        "id": "group3_rain_compare.png",
        "title": "三、画舫渡烟雨（屏幕细雨 + 低空雾 + 湿地面变暗反光 + 灯笼雨雾光晕 · 严守双向曝光）",
        "col_headers": [
            "旧版（无雨无雾 / 西水街晴天）",
            "方案 A · 清润细雨（轻岚细雨 + 柔灯晕 + 高可读）",
            "方案 B · 烟锁画舫（浓雾斜雨 + 湿街强反光 + 暖灯晕）",
        ],
        "rows": [
            ("机位 3A · 画舫渡运河夜景", "g3_yanyu_canal_night"),
            ("机位 3B · 画舫渡西水街烟雨", "g3_yanyu_street_rain"),
        ],
    },
]


def load_font(sz: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(FONT_PATH, sz)


def render_group_board(group: dict, metrics: dict, cell_w: int = 800, cell_h: int = 450) -> Image.Image:
    pad_x = 22
    gap_x = 16
    gap_y = 18
    hdr_h = 64
    col_hdr_h = 38
    row_lbl_h = 32
    total_w = pad_x * 2 + cell_w * 3 + gap_x * 2
    total_h = hdr_h + col_hdr_h + len(group["rows"]) * (row_lbl_h + cell_h + gap_y) + 18

    canvas = Image.new("RGB", (total_w, total_h), (18, 22, 26))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(26)
    f_col = load_font(19)
    f_row = load_font(18)
    f_badge = load_font(15)

    # Header bar
    draw.rectangle([0, 0, total_w, hdr_h], fill=(24, 32, 38))
    draw.line([0, hdr_h - 1, total_w, hdr_h - 1], fill=(178, 152, 98), width=2)
    draw.text((pad_x, 16), group["title"], font=f_title, fill=(244, 232, 198))

    # Column headers
    y_col = hdr_h + 6
    col_colors = [(196, 150, 138), (132, 220, 196), (235, 200, 128)]
    for ci, ch in enumerate(group["col_headers"]):
        cx = pad_x + ci * (cell_w + gap_x)
        draw.rectangle([cx, y_col, cx + cell_w, y_col + col_hdr_h - 4], fill=(28, 36, 42), outline=col_colors[ci], width=1)
        draw.text((cx + 12, y_col + 6), ch, font=f_col, fill=col_colors[ci])

    y_cur = hdr_h + col_hdr_h + 6
    tags = ["old", "optA", "optB"]
    for r_label, prefix in group["rows"]:
        draw.text((pad_x, y_cur + 4), r_label, font=f_row, fill=(215, 224, 222))
        y_img = y_cur + row_lbl_h
        for ci, tg in enumerate(tags):
            cx = pad_x + ci * (cell_w + gap_x)
            fn = f"{prefix}_{tg}.png"
            fp = os.path.join(SHOT_DIR, fn)
            if os.path.exists(fp):
                im = Image.open(fp).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
                canvas.paste(im, (cx, y_img))
            else:
                draw.rectangle([cx, y_img, cx + cell_w, y_img + cell_h], fill=(60, 24, 24))
                draw.text((cx + 20, y_img + 20), f"MISSING: {fn}", font=f_row, fill=(255, 180, 180))
            draw.rectangle([cx, y_img, cx + cell_w, y_img + cell_h], outline=col_colors[ci], width=2)
            # Telemetry badge (especially informative for rain bidirectional exposure!)
            m = metrics.get(fn)
            if isinstance(m, dict):
                luma = m.get("mean_luma", 0.0)
                blow = m.get("roi_blowout_pct", 0.0)
                btxt = f"luma={luma:.3f} | ROI>0.96={blow:.2f}%"
                bw = 248
                bh = 24
                draw.rectangle([cx + cell_w - bw - 8, y_img + cell_h - bh - 8, cx + cell_w - 8, y_img + cell_h - 8], fill=(12, 16, 20))
                ok_col = (145, 232, 190) if (luma >= 0.16 and blow < 1.5) else (245, 150, 120)
                draw.text((cx + cell_w - bw - 2, y_img + cell_h - bh - 5), btxt, font=f_badge, fill=ok_col)
        y_cur = y_img + cell_h + gap_y

    return canvas


def main():
    mpath = os.path.join(SHOT_DIR, "stage2_compare_metrics.json")
    metrics = {}
    if os.path.exists(mpath):
        with open(mpath, "r", encoding="utf-8") as f:
            metrics = json.load(f)

    # Save per-group high-res boards (800x450 cells -> 2476x1096 each)
    for grp in GROUPS:
        g_img = render_group_board(grp, metrics, cell_w=800, cell_h=450)
        g_img.save(os.path.join(SHOT_DIR, grp["id"]), optimize=True)
        print(f"[OK] saved {grp['id']} {g_img.size}")

    # Compose master combined board at project root (640x360 cells -> 2000px wide, crisp & readable!)
    master_sections = [render_group_board(grp, metrics, cell_w=640, cell_h=360) for grp in GROUPS]
    top_banner_h = 84
    mw = master_sections[0].width
    mh = top_banner_h + sum(s.height for s in master_sections) + 20
    master = Image.new("RGB", (mw, mh), (14, 18, 22))
    mdraw = ImageDraw.Draw(master)
    f_big = load_font(32)
    f_sub = load_font(18)

    mdraw.rectangle([0, 0, mw, top_banner_h], fill=(16, 22, 28))
    mdraw.line([0, top_banner_h - 2, mw, top_banner_h - 2], fill=(208, 174, 108), width=3)
    perf_fps = metrics.get("_perf_rain_optB_fps", "N/A")
    mdraw.text((22, 12), "《青溪寒刃》阶段 2 画面收口总对比板（地面 · 水面 · 画舫渡烟雨）", font=f_big, fill=(248, 236, 202))
    mdraw.text((22, 52), f"全部为同机位无 HUD 1080p 真 GPU 实拍  |  每组请选 A / B（或组合）  |  烟雨最重档实测帧率: {perf_fps} FPS", font=f_sub, fill=(162, 206, 198))

    y = top_banner_h + 6
    for sec in master_sections:
        master.paste(sec, (0, y))
        y += sec.height + 4

    master.save(MASTER_OUT, optimize=True)
    print(f"[OK] saved master board: {MASTER_OUT} size={master.size}")


if __name__ == "__main__":
    main()
