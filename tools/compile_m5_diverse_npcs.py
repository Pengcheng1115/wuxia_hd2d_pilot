#!/usr/bin/env python3
"""M5 Diverse 3.2-Head Living Town NPC Harvester, Compiler, Legacy Alias Upgrader & QA Sheet Builder.

Usage:
  # Compile all downloaded Flow 5-view plates in <downloads-dir>:
  python tools/compile_m5_diverse_npcs.py --downloads-dir <path>

  # Compile a subset (e.g., first batch of 5):
  python tools/compile_m5_diverse_npcs.py --downloads-dir <path> --only salt_bandit wuguan_disciple female_vendor

  # Recompile directly from tools/prologue_raw/sprites_5view/ without staging new downloads:
  python tools/compile_m5_diverse_npcs.py --reuse-existing --include-core
"""

from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
RAW_5V_DIR = ROOT / "tools" / "prologue_raw" / "sprites_5view"
SPRITE_OUT = ROOT / "godot_project" / "assets" / "sprites" / "wuxia_8dir"
POLICY_JSON = ROOT / "tools" / "prologue_raw" / "panel_policies.json"
GODOT_DIR = ROOT / "godot_project"
IMPORTED_DIR = GODOT_DIR / ".godot" / "imported"
BACKUP_DIR = ROOT / "deliverables" / "backup_m4_npcs"
SHOTS_DIR = ROOT / "deliverables" / "m5_shots"
DEFAULT_QA_OUT = SHOTS_DIR / "m5_diverse_npcs_qa_sheet.png"
GODOT_EXE = Path(os.environ.get("GODOT_EXE", r"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"))

CELL_W, CELL_H = 128, 160
SOLE_Y = 155

M5_DIVERSE_ARCHS: list[tuple[str, str, str]] = [
    ("salt_bandit", "盐帮刀手", "3.2头身凶悍短打砍刀手 · h=139"),
    ("wuguan_disciple", "清风武馆弟子", "青白短打扎马出拳 · h=134"),
    ("female_vendor", "江南鱼嫂/茶娘", "蓝印花布包头围裙提篮 · h=129"),
    ("dock_porter", "码头扛盐壮汉", "宽肩汗巾背麻袋苦力 · h=140"),
    ("scholar_youth", "江南青衫书生", "儒巾折扇长衫 · h=134"),
    ("elder_angler", "青溪垂钓老翁", "箬笠白须蓑衣钓竿 · h=132"),
    ("innkeeper_merchant", "富态胖掌柜", "圆润体态瓜皮帽红马褂算盘 · h=134"),
    ("waiter_hawker", "青溪跑堂摊贩", "白巾搭肩围裙端笼伙计 · h=131"),
    ("artisan_smith", "铁坊壮汉铁匠", "黑皮围裙重锻锤 · h=141"),
    ("girl_apprentice", "药铺茶肆少女", "双丫髻鹅黄短袄裙 · h=124"),
]

CORE_32HEAD_ARCHS: list[tuple[str, str, str]] = [
    ("shenjuan", "沈倦·灰道仵作", "墨黑朱里残披风 + 断刀 · h=138"),
    ("subanxia", "苏半夏·毒医", "孔雀翠绿双髻 + 采药竹篓 · h=131"),
    ("luqingshuang", "陆青霜·女剑客", "霜白靛蓝鹤氅 + 断重剑 · h=133"),
    ("boss_cao", "黑面曹·盐帮头目", "玄铁半面具 + 鬼头环刀 · h=141"),
    ("spy_archer", "提刑司暗卫弩手", "宽黑竹斗笠 + 寒铁臂弩 · h=137"),
]

STORY_32HEAD_ARCHS: list[tuple[str, str, str]] = [
    ("huasanye", "花三爷·神偷", "胡茬乱髻暗紫褐披肩短打 + 折扇双飞刀 · h=135"),
    ("master_zhou", "周镇山·武馆馆主", "花白盘髻留须深藏青长袍 + 佩剑 · h=139"),
    ("apothecary_chen", "陈老药师·药铺", "黑布软帽长白须淡青灰药袍 + 药秤药袋葫芦 · h=134"),
    ("innkeeper_sun", "孙掌柜·客栈", "瓜皮帽富态焦糖棕提花马褂搭肩巾 + 铜钥匙 · h=136"),
    ("boatman_wu", "老船夫·青溪渡", "斗笠短白须蓑衣灰蓝粗布短打 + 旱烟枪 · h=134"),
    ("qian_suanpan", "钱算盘·盐帮账房", "尖削瓜皮帽黑毛领马甲暗青灰长袍 + 黑珠算盘 · h=135"),
    ("waiter_xiaoer", "店小二·客栈跑堂", "黑抹额发髻灰蓝挽袖短衫白围裙肩巾 + 粗陶茶壶 · h=130"),
]

ARCH_META: dict[str, tuple[str, str]] = {
    a: (cn, desc) for a, cn, desc in (M5_DIVERSE_ARCHS + STORY_32HEAD_ARCHS + CORE_32HEAD_ARCHS)
}

ALL_22_ARCHS: list[str] = [
    a for a, _, _ in (CORE_32HEAD_ARCHS + STORY_32HEAD_ARCHS + M5_DIVERSE_ARCHS)
]

# M5.5: All 22 town archetypes have dedicated independent 3.2-head 5-view sheets.
# Byte-level legacy alias copying has been permanently removed (0/22 alias overrides).

IMAGE_EXTS = {".png", ".jpg", ".jpeg", ".webp"}


def _load_font(sz: int):
    for p in [
        ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Medium.ttf",
        ROOT / "godot_project" / "assets" / "fonts" / "LXGWWenKaiGB-Regular.ttf",
        Path(r"C:\Windows\Fonts\msyh.ttc"),
    ]:
        if p.exists():
            try:
                return ImageFont.truetype(str(p), sz)
            except OSError:
                pass
    return ImageFont.load_default()


def _dilate_4(mask: np.ndarray) -> np.ndarray:
    out = mask.copy()
    out[1:, :] |= mask[:-1, :]
    out[:-1, :] |= mask[1:, :]
    out[:, 1:] |= mask[:, :-1]
    out[:, :-1] |= mask[:, 1:]
    return out


def _find_download_5view(dl_dir: Path, arch: str) -> Path | None:
    if not dl_dir.exists():
        return None
    arch_low = arch.lower()
    exact_5v: list[Path] = []
    fallback: list[Path] = []

    candidates: list[Path] = []
    for p in dl_dir.iterdir():
        if p.is_file() and p.suffix.lower() in IMAGE_EXTS:
            candidates.append(p)
        elif p.is_dir():
            for sub in p.iterdir():
                if sub.is_file() and sub.suffix.lower() in IMAGE_EXTS:
                    candidates.append(sub)

    for p in candidates:
        stem = p.stem.lower()
        try:
            if p.stat().st_size < 10_000:
                continue
        except OSError:
            continue
        if stem.startswith(f"{arch_low}_5view") or f"{arch_low}_5view" in stem:
            exact_5v.append(p)
        elif (
            (stem == arch_low or stem.startswith(f"{arch_low}_") or stem.startswith(f"{arch_low}-"))
            and not any(bad in stem for bad in ("portrait", "bust", "avatar", "sheet", "normal", "orm"))
        ):
            fallback.append(p)

    pool = exact_5v if exact_5v else fallback
    if not pool:
        return None
    pool.sort(key=lambda x: x.stat().st_mtime, reverse=True)
    return pool[0]


def _backup_if_needed(path: Path) -> None:
    if path.exists():
        BACKUP_DIR.mkdir(parents=True, exist_ok=True)
        dst = BACKUP_DIR / path.name
        if not dst.exists():
            shutil.copy2(path, dst)


def stage_downloads(
    dl_dir: Path,
    targets: list[str],
    explicit_files: dict[str, str] | None = None,
    dry_run: bool = False,
) -> tuple[list[str], list[str]]:
    RAW_5V_DIR.mkdir(parents=True, exist_ok=True)
    staged: list[str] = []
    missing: list[str] = []
    explicit_files = explicit_files or {}

    for arch in targets:
        if arch in explicit_files:
            cand = Path(explicit_files[arch])
            src = cand if cand.is_absolute() else (dl_dir / cand)
            if not src.exists():
                src = None
        else:
            src = _find_download_5view(dl_dir, arch)
        if src is None:
            missing.append(arch)
            print(f"  [MISS]   {arch:20s} (not found in {dl_dir})")
            continue
        dst = RAW_5V_DIR / f"{arch}.png"
        if dry_run:
            print(f"  [DRYRUN] {arch:20s} <- {src.name} ({src.stat().st_size // 1024} KB)")
            staged.append(arch)
            continue
        _backup_if_needed(dst)
        for suf in ("_sheet.png", "_sheet_normal.png", "_sheet_orm.png"):
            _backup_if_needed(SPRITE_OUT / f"{arch}{suf}")
        im = Image.open(src).convert("RGB")
        im.save(dst)
        print(f"  [STAGED] {arch:20s} <- {src.name} size={im.size}")
        staged.append(arch)
    return staged, missing


def update_panel_policies(archs: list[str], flip_overrides: dict[str, list[bool]] | None = None, order_overrides: dict[str, list[int]] | None = None) -> None:
    if not archs:
        return
    flip_overrides = flip_overrides or {}
    order_overrides = order_overrides or {}
    pol: dict[str, Any] = {}
    if POLICY_JSON.exists():
        try:
            pol = json.loads(POLICY_JSON.read_text(encoding="utf-8"))
        except Exception:
            pol = {}
    for arch in archs:
        pol[arch] = {
            "order": order_overrides.get(arch, [0, 1, 2, 3, 4]),
            "flip": flip_overrides.get(arch, [False, False, False, False, False]),
        }
    POLICY_JSON.parent.mkdir(parents=True, exist_ok=True)
    POLICY_JSON.write_text(json.dumps(pol, indent=2, ensure_ascii=False), encoding="utf-8")
    print(f"[POLICY_OK] Updated {len(archs)} archetypes in {POLICY_JSON}")


def compile_8dir_sheets(archs: list[str]) -> None:
    if not archs:
        return
    cmd = [
        sys.executable,
        str(ROOT / "tools" / "build_wuxia_8dir_sprites.py"),
        "--only",
        *archs,
    ]
    print(f"[COMPILE] Running: {' '.join(cmd)}")
    res = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, timeout=360)
    if res.stdout:
        print(res.stdout.rstrip())
    if res.returncode != 0:
        if res.stderr:
            print(res.stderr.rstrip(), file=sys.stderr)
        raise RuntimeError(f"build_wuxia_8dir_sprites.py failed with exit {res.returncode}")


def verify_zero_duplicate_sheets() -> tuple[int, list[tuple[str, str]]]:
    import hashlib
    hashes: dict[str, str] = {}
    dups: list[tuple[str, str]] = []
    present = 0
    for arch in ALL_22_ARCHS:
        p = SPRITE_OUT / f"{arch}_sheet.png"
        if not p.exists():
            continue
        present += 1
        h = hashlib.sha256(p.read_bytes()).hexdigest()
        if h in hashes:
            dups.append((arch, hashes[h]))
        else:
            hashes[h] = arch
    print(f"[UNIQUENESS] {len(hashes)}/{present} unique sheets across {len(ALL_22_ARCHS)} archetypes (duplicates={len(dups)})")
    for a, b in dups:
        print(f"  [DUP_WARN] {a}_sheet.png is byte-identical to {b}_sheet.png")
    return len(hashes), dups


def purge_godot_import_cache(archs: list[str]) -> int:
    if not IMPORTED_DIR.exists():
        return 0
    purged = 0
    for arch in sorted(set(archs)):
        for f in IMPORTED_DIR.glob(f"{arch}_*"):
            if f.is_file():
                f.unlink(missing_ok=True)
                purged += 1
    print(f"[CACHE_PURGED] Removed {purged} stale .ctex/.md5 files in {IMPORTED_DIR}")
    return purged


def run_godot_import() -> int:
    if not GODOT_EXE.exists():
        print(f"[WARN] Godot console executable not found at {GODOT_EXE}; skipping --import")
        return -1
    cmd = [str(GODOT_EXE), "--path", str(GODOT_DIR), "--headless", "--import"]
    print(f"[GODOT_IMPORT] Running: {' '.join(cmd)}")
    res = subprocess.run(cmd, cwd=str(ROOT), capture_output=True, text=True, timeout=240)
    if res.stdout:
        tail = "\n".join(res.stdout.splitlines()[-15:])
        print(tail)
    if res.returncode != 0 and res.stderr:
        print(res.stderr.rstrip(), file=sys.stderr)
    print(f"[GODOT_IMPORT] exit={res.returncode}")
    return res.returncode


def measure_sheet_qa(arch: str) -> dict[str, Any]:
    sp = SPRITE_OUT / f"{arch}_sheet.png"
    orm_p = SPRITE_OUT / f"{arch}_sheet_orm.png"
    nrm_p = SPRITE_OUT / f"{arch}_sheet_normal.png"
    if not sp.exists():
        return {"exists": False}
    sh = np.array(Image.open(sp).convert("RGBA"))
    fg = sh[:, :, 3] > 0
    e1 = fg & _dilate_4(~fg)
    e2 = fg & _dilate_4(e1) & (~e1)
    r, g, b = sh[:, :, 0].astype(np.int32), sh[:, :, 1].astype(np.int32), sh[:, :, 2].astype(np.int32)
    mdom = np.minimum(r, b) - g
    e1_m = int((e1 & (mdom > 4)).sum())
    e2_m = int((e2 & (mdom > 4)).sum())

    met_pct = 0.0
    rough_med = 234
    if orm_p.exists():
        orm = np.array(Image.open(orm_p).convert("RGB"))
        fg_n = max(1, int(fg.sum()))
        met_pct = 100.0 * float((orm[:, :, 1] > 0).sum()) / fg_n
        if fg.any():
            rough_med = int(np.median(orm[fg, 0]))

    nx_max = 0.0
    if nrm_p.exists() and fg.any():
        nm = np.array(Image.open(nrm_p).convert("RGB"))
        nx = (nm[fg, 0].astype(np.float32) / 255.0) * 2.0 - 1.0
        nx_max = float(np.max(np.abs(nx)))

    # Measure R0 body span
    r0 = sh[0:CELL_H, 0:CELL_W, 3] > 0
    ys = np.where(r0.any(axis=1))[0]
    foot_y = int(ys.max()) if len(ys) else 0
    span_h = int(ys.max() - ys.min() + 1) if len(ys) else 0
    return {
        "exists": True,
        "e1_mag": e1_m,
        "e2_mag": e2_m,
        "met_pct": met_pct,
        "rough_med": rough_med,
        "nx_max": nx_max,
        "r0_h": span_h,
        "foot_y": foot_y,
    }


def render_m5_qa_sheet(archs: list[str], out_path: Path) -> Path:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    f_title = _load_font(22)
    f_name = _load_font(15)
    f_sub = _load_font(12)
    f_col = _load_font(12)

    preview_cells: list[tuple[int, int, str]] = [
        (0, 0, "R0 正面"),
        (1, 0, "R1 左前"),
        (2, 0, "R2 正左"),
        (3, 0, "R3 左后"),
        (4, 0, "R4 背面"),
        (6, 0, "R6 正右"),
        (2, 1, "R2 走F1"),
        (2, 3, "R2 走F3"),
    ]

    pad = 16
    hdr_h = 58
    info_w = 278
    col_gap = 8
    row_h = CELL_H + 34
    w = pad * 2 + info_w + len(preview_cells) * (CELL_W + col_gap)
    h = hdr_h + max(1, len(archs)) * row_h + pad

    cv = Image.new("RGB", (w, h), (15, 21, 26))
    dr = ImageDraw.Draw(cv)
    compiled_n = sum(1 for a in archs if (SPRITE_OUT / f"{a}_sheet.png").exists())
    dr.text(
        (pad, 15),
        f"《青溪寒刃》M5 多样化 3.2 头身活镇 NPC 8向精灵质检表 ({compiled_n}/{len(archs)} | 512x1280 4x8 | Despill+SoftNRM+MatteORM)",
        fill=(242, 230, 198),
        font=f_title,
    )

    for ri, arch in enumerate(archs):
        y0 = hdr_h + ri * row_h
        dr.rectangle([pad, y0, w - pad, y0 + row_h - 6], fill=(22, 30, 37), outline=(66, 92, 98), width=1)
        cn, desc = ARCH_META.get(arch, (arch, ""))
        qa = measure_sheet_qa(arch)

        dr.text((pad + 10, y0 + 12), f"#{ri + 1:02d} {arch}", fill=(246, 224, 168), font=f_name)
        dr.text((pad + 10, y0 + 34), cn, fill=(148, 214, 192), font=f_name)
        dr.text((pad + 10, y0 + 58), desc, fill=(186, 198, 204), font=f_sub)

        if qa.get("exists"):
            st_col = (128, 226, 156) if (qa["e1_mag"] == 0 and qa["met_pct"] <= 1.2) else (246, 192, 108)
            dr.text(
                (pad + 10, y0 + 84),
                f"R0高={qa['r0_h']}px  脚底Y={qa['foot_y']}",
                fill=(206, 216, 222),
                font=f_sub,
            )
            dr.text(
                (pad + 10, y0 + 104),
                f"边紫溢: e1={qa['e1_mag']} e2={qa['e2_mag']}",
                fill=st_col,
                font=f_sub,
            )
            dr.text(
                (pad + 10, y0 + 124),
                f"金属={qa['met_pct']:.2f}% 粗糙={qa['rough_med']}",
                fill=st_col,
                font=f_sub,
            )
            dr.text(
                (pad + 10, y0 + 144),
                f"法线|nx|_max={qa['nx_max']:.2f}",
                fill=(176, 208, 226),
                font=f_sub,
            )
        else:
            dr.text((pad + 10, y0 + 92), "STATUS: PENDING FLOW 5-VIEW", fill=(214, 146, 118), font=f_sub)

        sp = SPRITE_OUT / f"{arch}_sheet.png"
        sheet_im = Image.open(sp).convert("RGBA") if sp.exists() else None
        for ci, (sr, sc, clbl) in enumerate(preview_cells):
            cx = pad + info_w + ci * (CELL_W + col_gap)
            cy = y0 + 22
            if ri == 0:
                dr.text((cx + 4, y0 + 4), clbl, fill=(210, 222, 226), font=f_col)
            # Checkerboard-neutral dark slate cell backdrop so any pink/green halo stands out instantly
            dr.rectangle([cx, cy, cx + CELL_W - 1, cy + CELL_H - 1], fill=(34, 42, 48), outline=(74, 96, 104))
            dr.line([(cx + 1, cy + SOLE_Y), (cx + CELL_W - 2, cy + SOLE_Y)], fill=(64, 98, 92), width=1)
            if sheet_im is not None:
                cell = sheet_im.crop((sc * CELL_W, sr * CELL_H, (sc + 1) * CELL_W, (sr + 1) * CELL_H))
                cv.paste(cell, (cx, cy), cell)
            else:
                dr.text((cx + 30, cy + 72), "PENDING", fill=(118, 128, 136), font=f_sub)

    cv.save(out_path)
    print(f"[QA_SHEET_OK] {out_path} ({w}x{h}, rows={len(archs)})")
    return out_path


def main() -> None:
    ap = argparse.ArgumentParser(description="Compile M5 diverse 3.2-head living town NPC sprites.")
    ap.add_argument("--downloads-dir", type=Path, default=None, help="Directory with Flow downloaded <arch>_5view*.jpg/.png files")
    ap.add_argument("--only", nargs="+", default=None, help="Specific archetypes to compile (space or comma separated)")
    ap.add_argument("--map", dest="file_maps", action="append", default=[], help="Explicit mapping: arch=filename (repeatable)")
    ap.add_argument("--flip", dest="flip_maps", action="append", default=[], help="Explicit 5-panel flip mask: arch=01110 (repeatable)")
    ap.add_argument("--order", dest="order_maps", action="append", default=[], help="Explicit 5-panel order: arch=01234 (repeatable)")
    ap.add_argument("--include-core", action="store_true", help="Also include the 5 core 3.2-head heroes")
    ap.add_argument("--include-story", action="store_true", help="Also include the 7 independent 3.2-head story NPCs")
    ap.add_argument("--reuse-existing", action="store_true", help="Compile existing plates in tools/prologue_raw/sprites_5view without staging downloads")
    ap.add_argument("--no-legacy-aliases", action="store_true", help="Deprecated no-op (legacy alias copying has been permanently removed)")
    ap.add_argument("--skip-import", action="store_true", help="Skip Godot --headless --import")
    ap.add_argument("--dry-run", action="store_true", help="Only report discovered files without writing")
    ap.add_argument("--qa-out", type=Path, default=DEFAULT_QA_OUT, help="Output QA sheet path")
    args = ap.parse_args()

    explicit_files: dict[str, str] = {}
    for item in args.file_maps:
        if "=" in item:
            k, v = item.split("=", 1)
            explicit_files[k.strip()] = v.strip()

    flip_overrides: dict[str, list[bool]] = {}
    for item in args.flip_maps:
        if "=" in item:
            k, v = item.split("=", 1)
            bits = [c in ("1", "t", "T", "y", "Y") for c in v.strip().replace(",", "")]
            if len(bits) == 5:
                flip_overrides[k.strip()] = bits

    order_overrides: dict[str, list[int]] = {}
    for item in args.order_maps:
        if "=" in item:
            k, v = item.split("=", 1)
            toks = [int(c) for c in v.strip().replace(",", "")]
            if len(toks) == 5:
                order_overrides[k.strip()] = toks

    targets: list[str] = []
    if args.only:
        for tok in args.only:
            targets.extend([t.strip() for t in tok.split(",") if t.strip()])
    elif explicit_files:
        targets = list(explicit_files.keys())
    else:
        targets = [a for a, _, _ in M5_DIVERSE_ARCHS]
    if args.include_story:
        for a, _, _ in STORY_32HEAD_ARCHS:
            if a not in targets:
                targets.append(a)
    if args.include_core:
        for a, _, _ in CORE_32HEAD_ARCHS:
            if a not in targets:
                targets.append(a)

    to_compile: list[str] = []
    newly_staged: list[str] = []
    if args.downloads_dir is not None:
        print(f"[STAGE] Scanning {args.downloads_dir} for {len(targets)} archetypes...")
        staged, missing = stage_downloads(args.downloads_dir, targets, explicit_files=explicit_files, dry_run=args.dry_run)
        newly_staged.extend(staged)
        to_compile.extend(staged)
        if missing and args.reuse_existing:
            for a in missing:
                if (RAW_5V_DIR / f"{a}.png").exists():
                    to_compile.append(a)
                    print(f"  [REUSE]  {a:20s} (using existing {RAW_5V_DIR / (a + '.png')})")
    elif args.reuse_existing:
        for a in targets:
            if (RAW_5V_DIR / f"{a}.png").exists():
                to_compile.append(a)
            else:
                print(f"  [SKIP]   {a:20s} (missing in {RAW_5V_DIR})")
    else:
        ap.error("Provide --downloads-dir <path> or --reuse-existing")

    if args.dry_run:
        print(f"[DRYRUN] Would compile {len(to_compile)} archetypes: {to_compile}")
        return

    policy_archs = sorted(set(newly_staged) | set(flip_overrides.keys()) | set(order_overrides.keys()))
    if policy_archs:
        update_panel_policies(policy_archs, flip_overrides=flip_overrides, order_overrides=order_overrides)

    if to_compile:
        compile_8dir_sheets(to_compile)
    else:
        print("[WARN] No archetypes were staged or found to compile.")

    verify_zero_duplicate_sheets()

    purge_targets = list(set(to_compile))
    if purge_targets:
        purge_godot_import_cache(purge_targets)

    if not args.skip_import and purge_targets:
        run_godot_import()

    qa_archs = list(targets)
    if args.include_story:
        for a, _, _ in STORY_32HEAD_ARCHS:
            if a not in qa_archs:
                qa_archs.append(a)
    if args.include_core:
        for a, _, _ in CORE_32HEAD_ARCHS:
            if a not in qa_archs:
                qa_archs.append(a)
    render_m5_qa_sheet(qa_archs, args.qa_out)


if __name__ == "__main__":
    main()
