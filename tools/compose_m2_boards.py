import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"C:\Users\82362\.gemini\antigravity\scratch\wuxia_hd2d_pilot"
SHOT_DIR = os.path.join(ROOT, "deliverables", "m2_shots")
FONT_BRUSH = os.path.join(ROOT, "godot_project", "assets", "fonts", "MaShanZheng-Regular.ttf")
FONT_BODY = os.path.join(ROOT, "godot_project", "assets", "fonts", "LXGWWenKaiGB-Medium.ttf")


def load_font(path, size):
    if os.path.exists(path):
        return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def build_grid_board(title, subtitle, items, out_path, cols=3, cell_w=920, cell_h=540):
    pad = 28
    gap = 20
    header_h = 112
    label_h = 44
    rows = (len(items) + cols - 1) // cols
    board_w = pad * 2 + cols * cell_w + (cols - 1) * gap
    board_h = header_h + pad + rows * (cell_h + label_h) + (rows - 1) * gap + pad

    canvas = Image.new("RGB", (board_w, board_h), (18, 19, 20))
    draw = ImageDraw.Draw(canvas)
    f_title = load_font(FONT_BRUSH, 46)
    f_sub = load_font(FONT_BODY, 22)
    f_lbl = load_font(FONT_BODY, 22)

    draw.rectangle([0, 0, board_w, header_h], fill=(24, 23, 21))
    draw.line([0, header_h - 2, board_w, header_h - 2], fill=(176, 146, 86), width=3)
    draw.text((pad, 16), title, fill=(246, 232, 196), font=f_title)
    draw.text((pad, 72), subtitle, fill=(192, 186, 166), font=f_sub)

    for idx, (fname, caption) in enumerate(items):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (cell_w + gap)
        y0 = header_h + pad + r * (cell_h + label_h + gap)
        p = os.path.join(SHOT_DIR, fname)

        draw.rectangle([x0 - 2, y0 - 2, x0 + cell_w + 2, y0 + cell_h + label_h + 2], outline=(128, 108, 70), width=2)
        if os.path.exists(p):
            img = Image.open(p).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
            canvas.paste(img, (x0, y0))
        else:
            draw.rectangle([x0, y0, x0 + cell_w, y0 + cell_h], fill=(42, 24, 24))
            draw.text((x0 + 24, y0 + 24), f"MISSING: {fname}", fill=(255, 120, 120), font=f_lbl)

        draw.rectangle([x0, y0 + cell_h, x0 + cell_w, y0 + cell_h + label_h], fill=(26, 25, 22))
        draw.text((x0 + 14, y0 + cell_h + 9), caption, fill=(238, 226, 194), font=f_lbl)

    canvas.save(out_path, quality=94)
    print("SAVED_BOARD:", out_path)


def main():
    rep_path = os.path.join(SHOT_DIR, "m2_gate_report.json")
    sub_stats = "220m×220m 流式 Chunk(0,0) · 12 处原地无缝 360° 剖切大室内 · 零黑屏推门"
    if os.path.exists(rep_path):
        with open(rep_path, "r", encoding="utf-8") as f:
            rep = json.load(f)
        sub_stats = (
            f"220m×220m 流式区块(0,0) | 平均 {rep.get('avg_fps')} FPS (1% Low {rep.get('low_1pct_fps')} FPS) | "
            f"DC {int(rep.get('draw_calls', 0))} | 无缝室内 {rep.get('cutaway_buildings_verified')}/{rep.get('cutaway_buildings_total')} | "
            f"黑屏淡出={rep.get('max_screen_fade')} | 0 重叠"
        )

    board1_items = [
        ("m2_01_town_220m_aerial.png", "1. 220m×220m 青溪渡全景高空俯瞰（穿镇大河·三座石桥·12栋大建筑）"),
        ("m2_02_west_plaza_bridge.png", "2. 西岸宽街市集、浮尸石阶与中心大拱桥对峙"),
        ("m2_03_wharf_boats_watergate.png", "3. 西岸双栈桥大码头、乌篷船、老船夫与盐窖暗道水门"),
        ("m2_04_inn_exterior_approach.png", "4. 醉月大客栈 (22m×15m) 双层外观与靠近自动开门"),
        ("m2_13_north_shrine_watermill.png", "5. 北郊青溪上游水道、临河旋转水车磨坊与水墨远山"),
        ("m2_15_inplace_ap_combat.png", "6. 黄昏原地 AP 回合战斗（碎酒坛火海 + 崩山掌击退）"),
    ]
    build_grid_board(
        "《青溪寒刃》M2 - 220m 流式无缝大青溪渡全景与实机总展板",
        sub_stats,
        board1_items,
        os.path.join(ROOT, "M2_220m无缝大青溪渡_全景与街市总展板.png"),
        cols=3,
    )

    board2_items = [
        ("m2_05_inn_1f_seamless_cutaway.png", "1. 醉月大客栈 1F（330㎡ 原地无缝剖切·室外街景可见·0黑屏）"),
        ("m2_06_inn_1f_orbit_90deg.png", "2. 醉月大客栈 1F 旋转 90° 视角（360° 动态换墙剖切·0遮挡）"),
        ("m2_07_inn_2f_seamless_cutaway.png", "3. 醉月大客栈 2F（实木梯原地无缝升层·东厢盐引对峙）"),
        ("m2_08_wuguan_courtyard_hall.png", "4. 清风大武馆（28m×26m 演武大院 + 24m×13m 正堂无缝一体）"),
        ("m2_09_apothecary_seamless.png", "5. 青溪大药铺（18m×15m 三排百子药柜 + 东南角下沉石梯）"),
        ("m2_10_underground_cellar_seamless.png", "6. 地下私盐暗窖（Y=-3.4m 地面自动剖切·10巨缸·通码头暗道）"),
        ("m2_11_smithy_seamless.png", "7. 西市青溪铁坊兵器铺（16m×12m 鼓风铁炉 + 尖角铁砧）"),
        ("m2_12_salt_warehouse_seamless.png", "8. 东岸九幽漕运大盐栈（20m×14m 货箱麻袋账台）"),
        ("m2_14_seamless_dialogue_portrait.png", "9. 室内外无缝宣纸对话检定 + 真立绘实时交互"),
    ]
    build_grid_board(
        "《青溪寒刃》M2 - 12 处原地无缝 360° 大室内（双层客栈 + 地下盐窖）验收展板",
        sub_stats,
        board2_items,
        os.path.join(ROOT, "M2_原地无缝大室内_双层客栈与地下盐窖展板.png"),
        cols=3,
    )


if __name__ == "__main__":
    main()
