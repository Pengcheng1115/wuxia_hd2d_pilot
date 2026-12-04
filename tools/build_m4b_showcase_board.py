#!/usr/bin/env python3
"""Build M4-B Final Showcase Board (M4B_实机大改与强特征人物总展板.png) for 《青溪寒刃》."""

from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SHOTS = ROOT / "deliverables" / "m4b_shots"
PORTS = ROOT / "godot_project" / "assets" / "characters" / "portraits"
OUT_PATH = ROOT / "M4B_实机大改与强特征人物总展板.png"

CHARS = [
    ("shenjuan", "沈倦 · 灰道仵作", "银发残披风 + 断刀 + 验尸暖灯"),
    ("subanxia", "苏半夏 · 药王谷毒医", "翡翠银铃双髻 + 采药竹篓 + 毒葫芦"),
    ("luqingshuang", "陆青霜 · 断剑女侠", "霜白靛蓝鹤氅 + 高马尾 + 断重剑"),
    ("boss_cao", "黑面曹 · 盐帮头目", "玄铁半面具 + 虎皮敞怀 + 鬼头环刀"),
    ("spy_archer", "提刑司暗卫弩手", "超宽黑竹斗笠 + 飞鱼披风 + 寒铁臂弩"),
]


def font(sz: int, brush: bool = False):
    cands = [
        ROOT / "godot_project/assets/fonts/MaShanZheng-Regular.ttf",
        ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ] if brush else [
        ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf",
        ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Regular.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ]
    for p in cands:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def paste_fit(cv: Image.Image, img_path: Path, box: tuple[int, int, int, int], dr: ImageDraw.ImageDraw, title: str, f_t) -> None:
    x0, y0, x1, y1 = box
    bw, bh = x1 - x0, y1 - y0
    im = Image.open(img_path).convert("RGB")
    im = im.resize((bw, bh), Image.Resampling.LANCZOS)
    cv.paste(im, (x0, y0))
    dr.rectangle([x0, y0, x1, y1], outline=(112, 152, 158), width=2)
    # Crisp dark title pill top-left
    tw = int(dr.textlength(title, font=f_t)) + 20
    dr.rectangle([x0 + 8, y0 + 8, x0 + 8 + tw, y0 + 36], fill=(10, 20, 26), outline=(212, 194, 148), width=1)
    dr.text((x0 + 18, y0 + 13), title, fill=(246, 234, 198), font=f_t)


def main() -> None:
    W, H = 2240, 1560
    cv = Image.new("RGB", (W, H), (11, 19, 24))
    dr = ImageDraw.Draw(cv)

    f_title = font(40, brush=True)
    f_sub = font(18)
    f_sec = font(20)
    f_lbl = font(15)
    f_sm = font(13)

    # Top Header Bar
    dr.rectangle([0, 0, W, 86], fill=(15, 27, 34))
    dr.line([(0, 86), (W, 86)], fill=(140, 178, 180), width=2)
    dr.text((28, 16), "《青溪寒刃》M4-B 实机全面大改验收展板", fill=(244, 236, 214), font=f_title)
    dr.text((640, 32), "方案 B2 玄铁冰裂玉匣实装  |  战斗手感与音效重构  |  5位3.2头身强特征人物重塑(0点数Flow)  |  35名活人生态NPC与核心密建", fill=(140, 214, 196), font=f_sub)

    # Row 1 (y=104..520): Left = 5 Redesigned Portraits, Right = Live 3D Bridge Close-Up (2D vs In-Game Recognition Gate!)
    dr.text((28, 98), "一、5 位 3.2 头身强特征人物重塑：2D 工笔立绘 vs 实机 3D 拱桥并排辨识度验收（独立视觉总监 9.5/10 · 5/5 一眼认出）", fill=(234, 212, 156), font=f_sec)

    px = 28
    for cid, cname, cdesc in CHARS:
        card_w, card_h = 208, 372
        dr.rectangle([px, 132, px + card_w, 132 + card_h], fill=(18, 30, 38), outline=(92, 132, 138), width=2)
        im_p = Image.open(PORTS / f"{cid}_portrait.png").convert("RGB").resize((196, 262), Image.Resampling.LANCZOS)
        cv.paste(im_p, (px + 6, 138))
        dr.text((px + 10, 408), cname, fill=(248, 230, 178), font=f_lbl)
        dr.text((px + 10, 434), cdesc[:15], fill=(166, 214, 206), font=f_sm)
        if len(cdesc) > 15:
            dr.text((px + 10, 454), cdesc[15:], fill=(166, 214, 206), font=f_sm)
        px += card_w + 12

    paste_fit(cv, SHOTS / "m4b_04_b2_combat_closeup_chars.png", (1136, 132, W - 28, 504), dr, "实机 3D 拱桥近景：沈倦 / 苏半夏 / 陆青霜 / 黑面曹 / 暗卫弩手（5/5 一眼辨识）", f_lbl)

    # Row 2 (y=524..1030): Full-Width Hero Live B2 Combat Screenshot + Key Controls Callout Strip
    dr.text((28, 520), "二、B2「玄铁冰裂玉匣」实机战斗 HUD + DOS2 一键近身出招 / 精灵屏选 / 0 AP 剩余步数结转 / 15 种武侠音效 / 远程弩手 AI", fill=(234, 212, 156), font=f_sec)
    paste_fit(cv, SHOTS / "m4b_03_b2_combat_auto_approach.png", (28, 552, 1492, 1028), dr, "实机 1080p Vulkan Forward+：B2 八格图标玉匣 + 菱形气力预扣 + 一键自动近身出招路径", f_lbl)

    # Right summary card next to combat shot
    cx0, cy0, cx1, cy1 = 1510, 552, W - 28, 1028
    dr.rectangle([cx0, cy0, cx1, cy1], fill=(16, 28, 35), outline=(140, 178, 180), width=2)
    dr.text((cx0 + 20, cy0 + 18), "M4-B 实机自动化门禁 & 视觉验收摘要", fill=(246, 224, 166), font=f_sec)
    bullets = [
        "1. 首回合纯正 4 AP（可存至 6 AP）+ 8 格 B2 手绘图标玉匣",
        "   [1-4] 专属武学 + [5-8] 掷酒囊/金疮散/凝神/待机守势",
        "2. 精准精灵包围盒屏选：点头部/胸口 100% 命中目标",
        "3. DOS2 一键自动近身出招：点敌自动 A* 绕障走近并挥刀",
        "4. 剩余移动力结转：走 1.5m 余 2.0m 免费微调（0 AP）",
        "5. 敌方差异化 AI：暗卫弩手 8.5m 远程拉扯放冷箭，",
        "   黑面曹蓄力【断江重劈】+ 台词气泡，镜头全程跟随",
        "6. 内置 15 种程序化武侠战斗音效（刀剑/掌劲/弩弦/破势锣）",
        "7. 探索支持左键点地走位/直达对话 + WASD 随时接管",
        "8. 35 名活人 NPC 各司其职 + 江南坡檐茶亭与落地灯笼串",
        "9. 全程 RTX 3060 实机 0 报错 | Google Flow 0 点数生图",
        "10. 独立视觉总监终审 VERDICT: PASS（0 项 P0 缺陷）",
    ]
    by = cy0 + 60
    for b in bullets:
        col = (146, 232, 206) if b.startswith(("1.", "3.", "6.", "10.")) else (218, 228, 226)
        dr.text((cx0 + 20, by), b, fill=col, font=f_lbl)
        by += 33

    # Row 3 (y=1048..1536): Core Qingxi Market Plaza + Qingfeng Wuguan Courtyard Live Renders
    dr.text((28, 1044), "三、220m×220m 青溪核心片区实体密建 + 35 名各司其职活人 NPC 实机（江南坡檐茶亭、落地灯杆灯笼串、武馆打木人桩与对练）", fill=(234, 212, 156), font=f_sec)
    paste_fit(cv, SHOTS / "m4b_01_town_core_living_npcs.png", (28, 1076, 1110, 1536), dr, "青溪西广场与拱桥核心区：坡檐茶亭、落地灯笼串、摊贩吆喝气泡与 B2 连阵探索 HUD", f_lbl)
    paste_fit(cv, SHOTS / "m4b_02_wuguan_disciples_wharf.png", (1130, 1076, W - 28, 1536), dr, "清风武馆庭院：6 名弟子打木人桩与院中对练、兵器架与活人情景气泡", f_lbl)

    cv.save(OUT_PATH)
    print(f"[SHOWCASE_OK] {OUT_PATH} ({cv.size})")


if __name__ == "__main__":
    main()
