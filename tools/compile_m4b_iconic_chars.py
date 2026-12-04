#!/usr/bin/env python3
"""M4-B Iconic 3.2-Head Character Harvester, Compiler & Visual Comparison Board Builder."""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
DL_DIR = Path(r"C:\Users\82362\.gemini\antigravity\brain\baf96eb4-028d-4f43-9a80-0f7282b05e56\browser_sandbox\downloads")
PORT_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"
RAW_5V_DIR = ROOT / "tools" / "prologue_raw" / "sprites_5view"
SPRITE_OUT = ROOT / "godot_project" / "assets" / "sprites" / "wuxia_8dir"
POLICY_JSON = ROOT / "tools" / "prologue_raw" / "panel_policies.json"
BACKUP_DIR = ROOT / "deliverables" / "backup_m3_chars"
SHOTS_DIR = ROOT / "deliverables" / "m4b_shots"

CHARS = [
    ("shenjuan", "沈倦 · 灰道仵作", "墨黑朱里残披风 + 银发 + 缺口断刀 + 验尸暖灯", "shenjuan_portrait_440d55f7.jpg", "shenjuan_5view_e958b6fc.jpg"),
    ("subanxia", "苏半夏 · 药王谷毒医", "孔雀翠绿银铃双髻 + 巨型采药竹篓 + 紫毒葫芦", "subanxia_portrait_8ffc8587.jpg", "subanxia_5view_ca326c4c.jpg"),
    ("luqingshuang", "陆青霜 · 断剑女侠", "霜白靛蓝鹤氅 + 高马尾红带 + 裹布断重剑", "luqingshuang_portrait_67e60b41.jpg", "luqingshuang_5view_2de7c185.jpg"),
    ("boss_cao", "黑面曹 · 盐帮头目", "玄铁半面具 + 虎皮敞怀壮汉 + 巨型鬼头环刀", "boss_cao_portrait_0b0f76b1.jpg", "boss_cao_5view_05ae20a9.jpg"),
    ("spy_archer", "提刑司暗卫弩手", "超宽黑竹斗笠 + 飞鱼披风 + 寒铁臂弩", "spy_archer_portrait_150345c1.jpg", "spy_archer_5view_52a41bdf.jpg"),
]


def load_font(sz: int):
    for p in [
        ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Medium.ttf",
        ROOT / "godot_project/assets/fonts/LXGWWenKaiGB-Regular.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def main() -> None:
    BACKUP_DIR.mkdir(parents=True, exist_ok=True)
    SHOTS_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Verify all 10 Flow downloads exist & back up M3 originals before overwriting
    for cid, _, _, p_fn, s_fn in CHARS:
        p_src = DL_DIR / p_fn
        s_src = DL_DIR / s_fn
        if not p_src.exists() or p_src.stat().st_size < 10_000:
            raise FileNotFoundError(f"Missing or empty portrait download: {p_src}")
        if not s_src.exists() or s_src.stat().st_size < 10_000:
            raise FileNotFoundError(f"Missing or empty 5-view download: {s_src}")

        for old_p in [
            PORT_DIR / f"{cid}_portrait.png",
            PORT_DIR / f"{cid}_bust.png",
            PORT_DIR / f"{cid}_avatar.png",
            RAW_5V_DIR / f"{cid}.png",
            SPRITE_OUT / f"{cid}_sheet.png",
        ]:
            if old_p.exists() and not (BACKUP_DIR / old_p.name).exists():
                shutil.copy2(old_p, BACKUP_DIR / old_p.name)

        # Save lossless PNG copies into workspace art slots
        im_p = Image.open(p_src).convert("RGB")
        im_p.save(PORT_DIR / f"{cid}_portrait.png")
        im_s = Image.open(s_src).convert("RGB")
        im_s.save(RAW_5V_DIR / f"{cid}.png")
        print(f"[STAGED] {cid:14s} portrait={im_p.size} 5view={im_s.size}")

    # 2. Reset panel_policies.json for the 5 newly generated Flow turnarounds to default left_facing
    if POLICY_JSON.exists():
        pol = json.loads(POLICY_JSON.read_text(encoding="utf-8"))
    else:
        pol = {}
    for cid, _, _, _, _ in CHARS:
        pol[cid] = {"order": [0, 1, 2, 3, 4], "flip": [False, False, False, False, False]}
    POLICY_JSON.write_text(json.dumps(pol, indent=2, ensure_ascii=False), encoding="utf-8")

    # 3. Compile transparent busts + B2 avatars via polish_wuxia_r34_assets.polish_portraits()
    sys.path.insert(0, str(ROOT / "tools"))
    import polish_wuxia_r34_assets as polisher
    done_ports = polisher.polish_portraits()
    print(f"[PORTRAITS_OK] count={len(done_ports)} -> {done_ports}")

    # 4. Compile 512x1280 4x8 8-dir sprites + volumetric normals + ORM maps
    cmd = [
        sys.executable,
        str(ROOT / "tools" / "build_wuxia_8dir_sprites.py"),
        "--only",
        *[c[0] for c in CHARS],
    ]
    res = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, timeout=180)
    print(res.stdout)
    if res.returncode != 0:
        print(res.stderr)
        raise RuntimeError(f"build_wuxia_8dir_sprites failed with exit {res.returncode}")

    # 5. Purge stale Godot .ctex import cache for the 5 updated characters!
    imp_dir = ROOT / "godot_project" / ".godot" / "imported"
    purged = 0
    if imp_dir.exists():
        for cid, _, _, _, _ in CHARS:
            for f in imp_dir.glob(f"{cid}_*"):
                f.unlink(missing_ok=True)
                purged += 1
    print(f"[CACHE_PURGED] removed {purged} stale .ctex/.md5 files in .godot/imported/")

    # 6. Render QA Sprite+Portrait Inspection Sheet for immediate direction & visual recognition check!
    f_h = load_font(24)
    f_m = load_font(15)
    f_s = load_font(12)
    W, H = 1760, 1080
    cv = Image.new("RGB", (W, H), (14, 22, 27))
    dr = ImageDraw.Draw(cv)
    dr.text((22, 16), "《青溪寒刃》M4-B 5位3.2头身强特征人物重塑 · 2D立绘 / 抠像半身 / 头像 / 8向精灵方向与辨识度核查表", fill=(238, 228, 200), font=f_h)

    row_y0 = 64
    row_h = 196
    col_labels = ["2D立绘原图", "透明半身Bust", "B2头像", "R0正面", "R1左前", "R2正左", "R3左后", "R4背面", "R2走F1"]
    for ri, (cid, cn_name, spec, _, _) in enumerate(CHARS):
        y = row_y0 + ri * row_h
        dr.rectangle([16, y, W - 16, y + row_h - 8], fill=(20, 32, 39), outline=(72, 102, 108), width=2)
        dr.text((26, y + 10), f"{cn_name}", fill=(246, 226, 170), font=f_m)
        dr.text((26, y + 32), spec, fill=(154, 214, 198), font=f_s)

        # Old M3 sprite vs New M4-B preview
        p_raw = Image.open(PORT_DIR / f"{cid}_portrait.png").convert("RGB").resize((120, 148), Image.Resampling.LANCZOS)
        cv.paste(p_raw, (28, y + 40))

        p_bust = Image.open(PORT_DIR / f"{cid}_bust.png").convert("RGBA").resize((118, 148), Image.Resampling.LANCZOS)
        dr.rectangle([160, y + 40, 278, y + 188], fill=(34, 48, 56), outline=(92, 128, 134))
        cv.paste(p_bust, (160, y + 40), p_bust)

        p_av = Image.open(PORT_DIR / f"{cid}_avatar.png").convert("RGB").resize((112, 112), Image.Resampling.LANCZOS)
        cv.paste(p_av, (294, y + 58))

        sheet = Image.open(SPRITE_OUT / f"{cid}_sheet.png").convert("RGBA")
        # Show R0, R1, R2, R3, R4, R6(right), R2-walk1
        cells = [(0, 0, "R0正"), (1, 0, "R1左前"), (2, 0, "R2正左"), (3, 0, "R3左后"), (4, 0, "R4背"), (6, 0, "R6正右"), (2, 1, "R2步1")]
        for ci, (sr, sc, clbl) in enumerate(cells):
            cx = 430 + ci * 184
            dr.rectangle([cx, y + 26, cx + 128, y + 186], fill=(32, 42, 49), outline=(76, 104, 110))
            if ri == 0:
                dr.text((cx + 4, y + 8), clbl, fill=(214, 224, 224), font=f_s)
            cell = sheet.crop((sc * 128, sr * 160, (sc + 1) * 128, (sr + 1) * 160))
            cv.paste(cell, (cx, y + 26), cell)

    qa_out = SHOTS_DIR / "m4b_5chars_qa_sheet.png"
    cv.save(qa_out)
    print(f"[QA_SHEET_OK] {qa_out}")


if __name__ == "__main__":
    main()
