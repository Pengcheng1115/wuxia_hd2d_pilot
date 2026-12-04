"""Compose 《青溪寒刃》收口轮交接板.

Sections (per docs/handoff/给Antigravity_收口轮_20261204.md 四-4):
  新旧对比：地面、水面、烟雨、任务栏、文案示例各一组 + 6 张最新实机图 + 门禁/审查结论。

Outputs:
  <root>/收口轮_交接板.png
  <root>/deliverables/closeout_review_20261204/收口轮_交接板.png

Gate / review summary text is read from deliverables/closeout_review_20261204/board_summary.json
(written after the cold-start review). Missing file -> placeholder line.
"""
import json
import os

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
DELIV = os.path.join(ROOT, "deliverables")
REVIEW = os.path.join(DELIV, "closeout_review_20261204")
FONT_M = os.path.join(ROOT, "godot_project", "assets", "fonts", "LXGWWenKaiGB-Medium.ttf")
FONT_R = os.path.join(ROOT, "godot_project", "assets", "fonts", "LXGWWenKaiGB-Regular.ttf")

W = 2000
PAD = 28
BG = (18, 22, 26)
PANEL = (28, 34, 39)
FG = (226, 230, 228)
MUTED = (150, 160, 162)
GOLD = (214, 180, 120)
TEAL = (120, 180, 186)
RED = (220, 120, 105)
GREEN = (120, 196, 140)


def font(sz, medium=True):
    return ImageFont.truetype(FONT_M if medium else FONT_R, sz)


def p(*parts):
    return os.path.join(DELIV, *parts)


def fit(img, w):
    return img.resize((w, round(img.height * w / img.width)), Image.LANCZOS)


def luma_stats(path):
    import numpy as np
    a = np.asarray(Image.open(path).convert("RGB")).astype("float32") / 255.0
    l = a @ [0.2126, 0.7152, 0.0722]
    return float(l.mean()), float((l > 0.96).mean() * 100.0)


class Board:
    def __init__(self):
        self.blocks = []  # (height, draw_fn)

    def add(self, h, fn):
        self.blocks.append((h, fn))

    def render(self):
        total = sum(h for h, _ in self.blocks) + PAD
        im = Image.new("RGB", (W, total), BG)
        d = ImageDraw.Draw(im)
        y = 0
        for h, fn in self.blocks:
            fn(im, d, y)
            y += h
        return im


def section_title(board, text, sub=""):
    def draw(im, d, y):
        d.rectangle([PAD, y + 18, W - PAD, y + 20], fill=(60, 70, 76))
        d.text((PAD, y + 30), text, font=font(34), fill=GOLD)
        if sub:
            d.text((PAD, y + 76), sub, font=font(22, False), fill=MUTED)
    board.add(112 if sub else 84, draw)


def pair_row(board, label, left, right, ltag, rtag, measure=True):
    cw = (W - PAD * 3) // 2
    li = fit(Image.open(left).convert("RGB"), cw)
    ri = fit(Image.open(right).convert("RGB"), cw)
    ih = max(li.height, ri.height)
    lstat = luma_stats(left) if measure else None
    rstat = luma_stats(right) if measure else None

    def draw(im, d, y):
        d.text((PAD, y + 4), label, font=font(24), fill=FG)
        for i, (img, tag, st, col) in enumerate(((li, ltag, lstat, MUTED), (ri, rtag, rstat, TEAL))):
            x = PAD + i * (cw + PAD)
            im.paste(img, (x, y + 40))
            d.rectangle([x, y + 40, x + img.width - 1, y + 40 + img.height - 1], outline=col, width=2)
            d.rectangle([x, y + 40, x + 14 + d.textlength(tag, font=font(22)), y + 74], fill=(0, 0, 0))
            d.text((x + 7, y + 44), tag, font=font(22), fill=col)
            if st:
                s = "luma=%.3f  ROI>0.96=%.2f%%" % st
                tw = d.textlength(s, font=font(20, False))
                d.rectangle([x + img.width - tw - 16, y + 40 + img.height - 32, x + img.width, y + 40 + img.height], fill=(0, 0, 0))
                d.text((x + img.width - tw - 8, y + 40 + img.height - 29), s, font=font(20, False), fill=FG)
    board.add(ih + 40 + 26, draw)


def single_row(board, label, path, w):
    img = fit(Image.open(path).convert("RGB"), w)

    def draw(im, d, y):
        d.text((PAD, y + 4), label, font=font(24), fill=FG)
        im.paste(img, (PAD, y + 40))
        d.rectangle([PAD, y + 40, PAD + img.width - 1, y + 40 + img.height - 1], outline=TEAL, width=2)
    board.add(img.height + 40 + 26, draw)


def taskbar_row(board, old_shot, new_shot):
    box = (1380, 0, 1920, 330)
    cw = (W - PAD * 3) // 2
    li = fit(Image.open(old_shot).convert("RGB").crop(box), cw)
    ri = fit(Image.open(new_shot).convert("RGB").crop(box), cw)

    def draw(im, d, y):
        d.text((PAD, y + 4), "第一章东界 · 右上角任务栏（截图右上 540×330 区域放大）", font=font(24), fill=FG)
        for i, (img, tag, col) in enumerate(((li, "旧版（12-03）：进第一章仍追踪序章「浮尸惊渡 0/4」", MUTED),
                                              (ri, "现版：自动切到第一章主线「暗潮入舫 1/4」", TEAL))):
            x = PAD + i * (cw + PAD)
            im.paste(img, (x, y + 40))
            d.rectangle([x, y + 40, x + img.width - 1, y + 40 + img.height - 1], outline=col, width=2)
            d.rectangle([x, y + 40 + img.height - 36, x + img.width, y + 40 + img.height], fill=(0, 0, 0))
            d.text((x + 8, y + 40 + img.height - 32), tag, font=font(22), fill=col)
    board.add(li.height + 40 + 26, draw)


TEXT_EXAMPLES = [
    ("钱算盘 · 交出账页", "拿去！拿去！原来桥下那具尸首真是你们灭的口。", "拿去！拿去！人是我毒的，可药是他们给的——", "与故事圣经冲突：毒是他下的"),
    ("花三爷 · 招募", "单打独斗哪有咱们四个人唱对台戏热闹？", "单打独斗哪有四个人搭台唱戏热闹？", "「唱对台戏」用反了"),
    ("花三爷 · 赠物", "顺手再赠你两枚万能铁丝撬锁器。", "这两根铁丝送你，开锁用。", "去掉现代说法"),
    ("听月画舫 · 祭台", "……纵使画舫众人皆已伏诛，此间线索仍已掌握。", "……人都死了，账还在。", "去掉说给玩家听的元叙述"),
    ("严铁衣 · 登场", "身披锦衣玄铁甲的严铁衣按刀立于铁闸绞盘前，沉声喝道", "严铁衣按刀站在绞盘前", "短句、少形容词"),
]


def text_panel(board):
    row_h = 92

    def draw(im, d, y):
        d.text((PAD, y + 4), "序章 + 第一章对白去系统腔（15 处中选 5 处；只改措辞，数值与检定门槛 0 改动）", font=font(24), fill=FG)
        y0 = y + 44
        d.rectangle([PAD, y0, W - PAD, y0 + row_h * len(TEXT_EXAMPLES) + 8], fill=PANEL)
        for i, (who, old, new, why) in enumerate(TEXT_EXAMPLES):
            yy = y0 + 10 + i * row_h
            d.text((PAD + 16, yy), who, font=font(22), fill=GOLD)
            d.text((PAD + 260, yy), "旧：" + old, font=font(22, False), fill=MUTED)
            d.text((PAD + 260, yy + 36), "新：" + new, font=font(24), fill=TEAL)
            tw = d.textlength(why, font=font(20, False))
            d.text((W - PAD - 16 - tw, yy + 4), why, font=font(20, False), fill=MUTED)
            if i:
                d.line([PAD + 16, yy - 8, W - PAD - 16, yy - 8], fill=(48, 56, 62), width=1)
    board.add(44 + row_h * len(TEXT_EXAMPLES) + 8 + 30, draw)


LATEST = [
    ("m6_shots", "m6_03_party_4heroes_explore.png", "青溪渡 · 四人小队探索（白天，新地面 B）"),
    ("ch1_shots", "ch1_01_yanyu_west_street_lanterns.png", "画舫渡西水街 · 灯笼与烟雨"),
    ("ch1_shots", "ch1_02_yanyu_canal_flower_boat.png", "画舫渡运河 · 水面 B"),
    ("ch1_shots", "ch1_05_black_pawnshop_cutaway.png", "无影当行 · 室内剖切"),
    ("ch1_shots", "ch1_10_flower_boat_water_combat.png", "听月画舫 · 水上战斗"),
    ("m6_shots", "m6_13a_night_4hero_plaza.png", "青溪渡 · 夜间广场"),
]


def latest_grid(board):
    cols = 3
    cw = (W - PAD * (cols + 1)) // cols
    imgs = [(fit(Image.open(p(a, b)).convert("RGB"), cw), c) for a, b, c in LATEST]
    ih = max(i.height for i, _ in imgs)
    rows = (len(imgs) + cols - 1) // cols

    def draw(im, d, y):
        for k, (img, cap) in enumerate(imgs):
            r, c = divmod(k, cols)
            x = PAD + c * (cw + PAD)
            yy = y + r * (ih + 50)
            im.paste(img, (x, yy))
            d.text((x, yy + img.height + 8), cap, font=font(22), fill=FG)
    board.add(rows * (ih + 50) + 10, draw)


def summary_block(board):
    sp = os.path.join(REVIEW, "board_summary.json")
    lines = []
    if os.path.exists(sp):
        with open(sp, encoding="utf-8") as fh:
            s = json.load(fh)
        lines = [(t, {"ok": GREEN, "bad": RED, "warn": GOLD}.get(k, FG)) for k, t in s.get("lines", [])]
    else:
        lines = [("（门禁与冷启审查结论待填：board_summary.json 未生成）", GOLD)]
    lh = 38

    def draw(im, d, y):
        d.rectangle([PAD, y, W - PAD, y + 20 + lh * len(lines)], fill=PANEL)
        for i, (t, col) in enumerate(lines):
            d.text((PAD + 18, y + 12 + i * lh), t, font=font(24, i > 0), fill=col)
    board.add(20 + lh * len(lines) + 30, draw)


def main():
    b = Board()

    def header(im, d, y):
        d.text((PAD, 26), "《青溪寒刃》收口轮 · 交接板", font=font(52), fill=FG)
        d.text((PAD, 92), "2026-12-04 · 全部为 1080p 真 GPU 同机位无 HUD 实拍（任务栏与实机图带 HUD）· 地面选 B 沧州古砌 · 水面选 B 水墨青澜 · 画舫渡默认烟雨 A",
               font=font(22, False), fill=MUTED)
    b.add(140, header)

    summary_block(b)

    section_title(b, "一、共享地面：旧版 1024px 写实 → 方案 B 沧州古砌（256px，条石/方砖/碎石分区 + 路缘石 + 缝隙苔痕）")
    pair_row(b, "机位 1 · 青溪渡拱桥前广场（白天）", p("stage2_compare", "gredo_1_qingxi_plaza_old.png"),
             p("stage2_groundB_final", "gredo_1_qingxi_plaza_final.png"), "旧版", "方案 B 终版")
    pair_row(b, "机位 2 · 画舫渡西水街（白天干地；左上水井角碎石已压暗约 12%，旧绿苔垫片与长条石板已移除）",
             p("stage2_compare", "gredo_2_yanyu_street_dry_old.png"),
             p("stage2_groundB_final", "gredo_2_yanyu_street_dry_final.png"), "旧版", "方案 B 终版")

    section_title(b, "二、水面：旧版晚霞噪点反射 → 方案 B 水墨青澜（DEPTH 水深吸收 + 昼夜天光 + 岸边白沫）")
    pair_row(b, "青溪渡拱桥（白天）", p("stage2_compare", "g2_qingxi_bridge_water_old.png"),
             p("stage2_compare", "g2_qingxi_bridge_water_optB.png"), "旧版", "方案 B")

    section_title(b, "三、画舫渡烟雨：旧版晴天 → 烟雨 A 清润细雨（终版含地面 B 与左主街湿面暖反光）")
    pair_row(b, "画舫渡西水街（夜，烟雨）", p("stage2_compare", "g3_yanyu_street_rain_old.png"),
             p("stage2_groundB_final", "gredo_3_yanyu_street_rainA_final.png"), "旧版（无雨）", "烟雨 A + 地面 B 终版")

    section_title(b, "四、任务栏：进入第一章后自动切到第一章主线")
    taskbar_row(b, os.path.join(REVIEW, "inputs", "ch1_00_before_taskbar_fix_20261203.png"),
                p("ch1_shots", "ch1_00_east_boundary_seamless.png"))

    section_title(b, "五、文案示例")
    text_panel(b)

    section_title(b, "六、最新实机图（今日 1080p GPU 门禁实拍）")
    latest_grid(b)

    section_title(b, "七、需要你拍板：方案 B 贴图同时改到了对比板没拍到的地方",
                  "这 7 组贴图槽位还被草地、屋顶、墙裙/台基和侧边石垫共用。左为改动前（12-02/03 同机位），右为现状。")
    old_ch1 = os.path.join(REVIEW, "inputs", "ch1_00_before_taskbar_fix_20261203.png")
    old_m6 = os.path.join(REVIEW, "inputs", "m6_00_before_groundB_20261202.png")
    pair_row(b, "A · 草地：青溪渡东界道路两侧，绿草变成橄榄褐色的碎石土斑块（视觉审查 P1）", old_ch1,
             p("ch1_shots", "ch1_00_east_boundary_seamless.png"), "改动前", "现状")
    pair_row(b, "B · 侧边石垫与草块：青溪渡广场左下角，直边接缝在暖色方砖上更显眼（视觉审查 P1，一票否决第 4 条）", old_m6,
             p("m6_shots", "m6_00_cold_start_default.png"), "改动前", "现状")
    single_row(b, "C · 屋顶：无影当行屋顶的瓦片纹理变了、整体暗约 14%（代码审查 P1；上为改动前、下为现状）",
               os.path.join(REVIEW, "code_qa_logs", "roof_pair.png"), 960)

    im = b.render()
    out1 = os.path.join(ROOT, "收口轮_交接板.png")
    out2 = os.path.join(REVIEW, "收口轮_交接板.png")
    im.save(out1, optimize=True)
    im.save(out2, optimize=True)
    print("BOARD:", out1, im.size)


if __name__ == "__main__":
    main()
