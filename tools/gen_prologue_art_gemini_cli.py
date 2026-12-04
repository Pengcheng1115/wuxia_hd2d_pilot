#!/usr/bin/env python3
"""Parallel Prologue Art Production via official `gemini-api` CLI (`gemini-nano-banana-2.1`).

Stages:
  1. Reuses the 3 already-downloaded Google Flow NPC portraits (`boss_cao`, `salt_bandit`, `spy_archer`).
  2. Generates the remaining 6 Prologue NPC Gongbi portraits (3:4, solid #F8F5EE paper bg).
  3. Runs `polish_wuxia_r34_assets.py` so ALL 13+ portraits have clean transparent `*_bust.png` + `*_avatar.png`.
  4. Generates 13 crisp 5-angle standing orthographic turnarounds (`16:9`, solid #FF00FF magenta bg,
     Left-to-Right: Front, Front-Left, Left, Back-Left, Back), passing each character's own portrait/sheet
     via `-i` for 100% face & costume consistency!
  5. Generates 3 Prologue 16:9 Gongbi Ink-Wash Story CGs (`cg_prologue_01..03`).
  6. Compiles all 13 turnarounds via `tools/build_wuxia_8dir_sprites.py` into 512x1280 8-dir sheets + QA lineup!
"""

from __future__ import annotations

import argparse
import concurrent.futures
import json
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
PORT_DIR = ROOT / "godot_project" / "assets" / "characters" / "portraits"
MODEL_DIR = ROOT / "godot_project" / "assets" / "characters" / "models"
SPRITE_RAW_DIR = ROOT / "tools" / "prologue_raw" / "sprites_5view"
CG_DIR = ROOT / "godot_project" / "assets" / "cg"
FLOW_DL_DIR = Path(r"C:\Users\82362\.gemini\antigravity\brain\e528ed4c-ec4c-4c8c-b4b5-a3ea834ad5a9\browser_sandbox\downloads")
GEMINI_API_EXE = r"C:\Users\82362\AppData\Local\Programs\gemini-api\gemini-api.exe"

REUSE_FLOW_PORTRAITS = {
    "boss_cao": "Burly_man_holding_broadsword_por__e4d0848d.jpg",
    "salt_bandit": "Salt_Gang_enforcer_holding_broad__8c3ab8db.jpg",
    "spy_archer": "Crossbowman_portrait_ink_painting_c80c3940.jpg",
}

PORTRAIT_STYLE = (
    "Chinese wuxia CRPG character bust portrait, Song-Ming Gongbi ink-and-wash painting style, "
    "realistic gritty classical martial arts novel aesthetic, crisp fine ink lineart and muted mineral pigments, "
    "3/4 bust view from chest up, clean solid off-white #F8F5EE background, strictly no text, no calligraphy, "
    "no red seals, no frame border, no extra limbs."
)

NPC_PORTRAITS: dict[str, str] = {
    "qian_suanpan": (
        f"{PORTRAIT_STYLE} 'Qian Suanpan' (Salt Gang scheming accountant): gaunt middle-aged man in his 40s "
        "with narrow calculating eyes, thin goatee mustache, black scholar cap, muted dark teal-grey silk long robe "
        "with dark fur-trimmed vest, holding an ebony wooden abacus in long bony fingers, sly smug expression."
    ),
    "master_zhou": (
        f"{PORTRAIT_STYLE} 'Zhou Zhenshan' (Qingfeng Martial Hall master): dignified 45-year-old righteous martial artist, "
        "neat iron-grey streaked hair bound in topknot, composed weathered face with weary eyes hiding an internal injury, "
        "deep navy-blue traditional cross-collar martial arts robe with dark bronze clasp, calm hand near sword pommel."
    ),
    "innkeeper_sun": (
        f"{PORTRAIT_STYLE} 'Sun Zhanggui' (Jiangnan riverside innkeeper): slightly stout shrewd 50-year-old innkeeper "
        "with round friendly face and sharp watchful eyes, short neat beard, warm chestnut-brown brocade vest over dark "
        "hemp robe with a clean white tavern towel draped over one shoulder, knowing half-smile holding a small brass key."
    ),
    "waiter_xiaoer": (
        f"{PORTRAIT_STYLE} Jiangnan tavern waiter (Dian Xiaoer): nimble street-smart young man in early 20s, "
        "hair tied neatly with dark cloth band, grey-indigo short cotton tunic with white apron and cloth towel draped "
        "over shoulder, holding a dark stoneware tea kettle, alert curious expression."
    ),
    "apothecary_chen": (
        f"{PORTRAIT_STYLE} 'Old Apothecary Chen' (Jiangnan herbalist and wine shop elder): kindly yet secretive "
        "62-year-old elder with long white beard and wise weathered eyes, faded celadon-grey scholar robe and dark cloth cap, "
        "holding a small antique brass herb balance scale and medicine pouch."
    ),
    "boatman_wu": (
        f"{PORTRAIT_STYLE} Old Qingxi River ferryman: lean weather-beaten 58-year-old Jiangnan boatman with sun-tanned "
        "wrinkled face, wearing a wide woven bamboo rain hat (douli) and weathered straw rain cloak (suoyi) over dark "
        "indigo homespun shirt, holding a long bamboo tobacco pipe, calm stoic gaze."
    ),
}

TURNAROUND_HEADER = (
    "2D HD-2D tactical RPG pixel-art character sprite turnaround sheet on a 100% solid uniform pure magenta #FF00FF "
    "background (no ground shadow, no pedestal, no floor line, no text, no labels, no grid lines). "
    "Exactly 5 full-body standing orthographic views arranged cleanly in ONE horizontal row from left to right with "
    "clear empty magenta space between each figure, identical character height and feet aligned on the exact same horizontal baseline: "
    "1) Front view facing straight toward viewer, "
    "2) Front-Left 3/4 view turned 45 degrees to the viewer's LEFT, "
    "3) Pure Left side profile facing straight to the viewer's LEFT, "
    "4) Back-Left 3/4 view facing away and to the viewer's LEFT, "
    "5) Pure Back view facing directly away. "
    "Match the exact face, hairstyle, outfit colors, and weapon of the attached reference image. "
    "Classic Octopath Traveler / Triangle Strategy refined 16-bit/32-bit HD-2D pixel-art proportions (~5.5 heads tall, crisp dark outline, neutral standing pose, arms relaxed, feet slightly apart, ZERO magenta color anywhere on the character)."
)

CHARACTER_TURNAROUNDS: list[tuple[str, str, str]] = [
    ("shenjuan", "model", "Shen Juan (young male Jianghu coroner-swordsman): dark slate-grey cross-collar wuxia robe, black leather bracers, narrow dark straight saber scabbard at waist, dark topknot hair, black cloth boots."),
    ("subanxia", "model", "Su Banxia (young female apothecary-poison doctor): muted sage-celadon and ivory layered wuxia dress robe, dark wooden herb satchel and silver needle pouch at waist, neat braided dark hair with hairpin, soft cloth shoes."),
    ("luqingshuang", "model", "Lu Qingshuang (young female swordswoman): crisp ivory-white and ink-black martial arts tunic and split skirt, high dark ponytail, long straight sword scabbard at hip, black martial boots."),
    ("huasanye", "model", "Hua Sanye (wily Jianghu gentleman thief): muted maroon-brown short martial vest over charcoal tunic, folded bamboo fan tucked in belt, agile dark trousers and stealth cloth boots, roguish bun hairstyle."),
    ("boss_cao", "portrait", "Hei Mian Cao (burly Salt Gang boss): broad muscular frame, dark charcoal-brown sleeveless martial tunic, muted crimson cloth waist sash, iron bracers, heavy broadsword slung across back/hip, dark boots."),
    ("salt_bandit", "portrait", "Salt Gang enforcer: sturdy rugged martial ruffian, dark slate-blue cloth headscarf, coarse grey-brown martial short jacket with hemp rope belt, ring-pommel saber at hip, wrapped shin leggings."),
    ("spy_archer", "portrait", "Imperial Secret Police hidden crossbowman: lean dark indigo-black embroidered Feiyu martial coat, wide conical black bamboo hat (douli), dark cloth face mask, compact bronze wrist-crossbow on forearm, dark boots."),
    ("qian_suanpan", "portrait", "Qian Suanpan (Salt Gang accountant): slim middle-aged man, black scholar cap, muted dark teal-grey long silk gown with dark vest, carrying a small dark ebony abacus against hip, cloth scholar shoes."),
    ("master_zhou", "portrait", "Zhou Zhenshan (Qingfeng Martial Hall master): tall dignified middle-aged martial master, deep navy-blue traditional wide-sleeve cross-collar robe, dark leather belt with bronze clasp, iron-grey topknot, dark cloth boots."),
    ("innkeeper_sun", "portrait", "Sun Zhanggui (Jiangnan innkeeper): slightly stout friendly 50-year-old innkeeper, warm chestnut-brown brocade vest over dark long hemp robe, white tavern towel over shoulder, dark cloth shoes."),
    ("waiter_xiaoer", "portrait", "Jiangnan tavern waiter: lean agile young man, dark cloth headband, grey-indigo short cotton jacket, tied white waist apron, white towel over shoulder, dark trousers and straw-cloth shoes."),
    ("apothecary_chen", "portrait", "Old Apothecary Chen: elderly white-bearded herbalist, dark cloth cap, faded celadon-grey scholar robe, small medicine gourd at waist, traditional black cloth shoes."),
    ("boatman_wu", "portrait", "Old Qingxi River ferryman: lean elderly boatman, wide woven bamboo rain hat (douli), textured brown-tan straw rain cloak (suoyi) over dark indigo homespun trousers, bare-ankle straw sandals."),
]

STORY_CGS: dict[str, str] = {
    "cg_prologue_01_corpse_mist": (
        "16:9 widescreen cinematic Chinese wuxia painting, Song-Ming Gongbi ink-and-wash illustration style, "
        "atmospheric gritty martial arts RPG opening scene. Early morning mist drifting over Qingxi Crossing, a stone "
        "arch bridge spanning a dark emerald Jiangnan river lined with weeping willows and whitewashed black-tile houses. "
        "In the foreground by wet mossy bluestone river steps, a dark-robed young coroner (Shen Juan) and a celadon-robed "
        "female doctor (Su Banxia) kneel solemnly inspecting a rain-soaked nameless courier corpse clutching a charred bronze "
        "escort plaque, while ominous armed silhouettes watch silently from the misty stone bridge above. "
        "Muted celadon, charcoal ink, warm lantern amber accent, dramatic depth, no text, no UI, no watermark."
    ),
    "cg_prologue_02_hanya_fire": (
        "16:9 widescreen cinematic Chinese wuxia flashback painting, Song-Ming Gongbi ink-and-wash illustration style. "
        "Fifteen years ago at Frozen Raven Valley (Hanya Valley) in a violent winter snowstorm at night: a burning timber "
        "escort stronghold and overturned silver-cargo wagons engulfed in roaring crimson-amber flames against swirling dark "
        "snowflakes and jagged ink-black snow cliffs. Masked black-clad assassins surround fallen escort guards, while an old "
        "coroner pulls a scarred nine-year-old boy out from the burning ruins. High dramatic chiaroscuro, ink splatter energy, "
        "muted crimson fire and icy slate-blue night snow, no text, no UI, no watermark."
    ),
    "cg_prologue_03_night_boat": (
        "16:9 widescreen cinematic Chinese wuxia painting, Song-Ming Gongbi ink-and-wash illustration style. "
        "Fine twilight rain falling over Qingxi Crossing as a traditional Jiangnan black-canopy wooden boat (wupeng boat) "
        "glides quietly away from the lantern-lit stone dock into vast misty layered blue-green mountain waters. "
        "On the boat stand three silhouetted wuxia companions (dark-robed swordsman, celadon-robed doctor, white-clad swordswoman) "
        "with an old straw-cloaked boatman poling at the stern, warm glowing red paper lantern reflecting gently across dark "
        "emerald ripples. Poetic, solemn, epic start of a Jianghu journey, no text, no UI, no watermark."
    ),
}


def _run_gemini_image(prompt: str, out_path: Path, aspect: str, ref_img: Path | None = None, dry_run: bool = False) -> dict:
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        GEMINI_API_EXE,
        "image",
        prompt,
        "-m", "gemini-nano-banana-2.1",
        "--aspect-ratio", aspect,
        "--image-size", "1K",
        "--out", str(out_path),
    ]
    if ref_img is not None and ref_img.exists():
        cmd.extend(["-i", str(ref_img)])
    if dry_run:
        cmd.append("--dry-run")

    t0 = time.time()
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=140, encoding="utf-8", errors="replace")
    dt = round(time.time() - t0, 1)
    if p.returncode != 0:
        return {"ok": False, "out": str(out_path), "rc": p.returncode, "dt": dt, "err": (p.stderr or p.stdout)[-400:]}
    # gemini-api may adjust file extension based on returned mime type; normalize to exact out_path PNG if needed
    printed = (p.stdout or "").strip().splitlines()
    actual = Path(printed[-1].strip()) if printed else out_path
    if not dry_run and actual.exists() and actual.resolve() != out_path.resolve():
        from PIL import Image
        Image.open(actual).save(out_path)
        try:
            actual.unlink()
        except OSError:
            pass
    return {"ok": True, "out": str(out_path), "dt": dt, "dry_run": dry_run}


def stage_reuse_flow_portraits() -> list[str]:
    from PIL import Image
    PORT_DIR.mkdir(parents=True, exist_ok=True)
    reused = []
    for cid, fname in REUSE_FLOW_PORTRAITS.items():
        src = FLOW_DL_DIR / fname
        dst = PORT_DIR / f"{cid}_portrait.png"
        if src.exists():
            Image.open(src).convert("RGB").save(dst)
            reused.append(cid)
            print(f"  [REUSE-FLOW] {cid} <- {fname}")
        else:
            print(f"  [WARN] missing Flow download {src}")
    return reused


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--workers", type=int, default=4)
    ap.add_argument("--stage", choices=["all", "portraits", "sprites", "cgs"], default="all")
    ap.add_argument("--force", action="store_true")
    args = ap.parse_args()

    stage_reuse_flow_portraits()

    summary: dict[str, list[dict]] = {"portraits": [], "sprites": [], "cgs": []}

    # Stage 1: Remaining 6 NPC Portraits
    if args.stage in ("all", "portraits"):
        print("\n=== Stage 1: Generating remaining NPC Gongbi portraits (3:4) ===")
        style_ref = PORT_DIR / "boss_cao_portrait.png"
        tasks = []
        for cid, prompt in NPC_PORTRAITS.items():
            out_p = PORT_DIR / f"{cid}_portrait.png"
            if out_p.exists() and not args.force and not args.dry_run:
                print(f"  [SKIP-EXISTS] {cid}_portrait.png")
                summary["portraits"].append({"ok": True, "out": str(out_p), "skipped": True})
                continue
            tasks.append((cid, prompt, out_p))

        with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as ex:
            futs = {
                ex.submit(_run_gemini_image, pr, op, "3:4", None, args.dry_run): cid
                for cid, pr, op in tasks
            }
            for fut in concurrent.futures.as_completed(futs):
                cid = futs[fut]
                res = fut.result()
                summary["portraits"].append({"id": cid, **res})
                print(f"  [{'OK' if res['ok'] else 'FAIL'}] portrait:{cid:16s} ({res['dt']}s) {res.get('err','')}")

        if not args.dry_run:
            # Polish ALL portraits (creates clean transparent *_bust.png and *_avatar.png for all 18 portraits!)
            print("\n=== Polishing all portraits into transparent *_bust.png & *_avatar.png ===")
            subprocess.run([sys.executable, str(ROOT / "tools" / "polish_wuxia_r34_assets.py")], check=True, timeout=120)

    # Stage 2: 13 Character 5-View Turnaround Plates (16:9 on #FF00FF magenta)
    if args.stage in ("all", "sprites"):
        print("\n=== Stage 2: Generating 13 character 5-angle turnarounds (16:9 #FF00FF) ===")
        SPRITE_RAW_DIR.mkdir(parents=True, exist_ok=True)
        tasks = []
        for cid, ref_kind, desc in CHARACTER_TURNAROUNDS:
            out_p = SPRITE_RAW_DIR / f"{cid}.png"
            if out_p.exists() and not args.force and not args.dry_run:
                print(f"  [SKIP-EXISTS] {cid}.png")
                summary["sprites"].append({"ok": True, "out": str(out_p), "skipped": True})
                continue
            ref_p = (MODEL_DIR / f"{cid}_model_sheet.png") if ref_kind == "model" else (PORT_DIR / f"{cid}_portrait.png")
            if not ref_p.exists():
                ref_p = PORT_DIR / f"{cid}_portrait.png"
            prompt = f"{TURNAROUND_HEADER} Character design: {desc}"
            tasks.append((cid, prompt, out_p, ref_p if ref_p.exists() else None))

        with concurrent.futures.ThreadPoolExecutor(max_workers=args.workers) as ex:
            futs = {
                ex.submit(_run_gemini_image, pr, op, "16:9", rp, args.dry_run): cid
                for cid, pr, op, rp in tasks
            }
            for fut in concurrent.futures.as_completed(futs):
                cid = futs[fut]
                res = fut.result()
                summary["sprites"].append({"id": cid, **res})
                print(f"  [{'OK' if res['ok'] else 'FAIL'}] sprite5v:{cid:16s} ({res['dt']}s) {res.get('err','')}")

        if not args.dry_run:
            print("\n=== Compiling 13 8-direction HD-2D sprite sheets + Normal + ORM ===")
            subprocess.run([sys.executable, str(ROOT / "tools" / "build_wuxia_8dir_sprites.py")], check=True, timeout=240)

    # Stage 3: 3 Prologue 16:9 Story CGs
    if args.stage in ("all", "cgs"):
        print("\n=== Stage 3: Generating 3 Prologue 16:9 Ink-Wash Story CGs ===")
        CG_DIR.mkdir(parents=True, exist_ok=True)
        tasks = []
        for cgid, prompt in STORY_CGS.items():
            out_p = CG_DIR / f"{cgid}.png"
            if out_p.exists() and not args.force and not args.dry_run:
                print(f"  [SKIP-EXISTS] {cgid}.png")
                summary["cgs"].append({"ok": True, "out": str(out_p), "skipped": True})
                continue
            tasks.append((cgid, prompt, out_p))

        with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:
            futs = {
                ex.submit(_run_gemini_image, pr, op, "16:9", None, args.dry_run): cgid
                for cgid, pr, op in tasks
            }
            for fut in concurrent.futures.as_completed(futs):
                cgid = futs[fut]
                res = fut.result()
                summary["cgs"].append({"id": cgid, **res})
                print(f"  [{'OK' if res['ok'] else 'FAIL'}] cg:{cgid:28s} ({res['dt']}s) {res.get('err','')}")

    rep_p = ROOT / "deliverables" / "prologue_art" / "gemini_art_gen_report.json"
    rep_p.parent.mkdir(parents=True, exist_ok=True)
    rep_p.write_text(json.dumps(summary, indent=2, ensure_ascii=False), encoding="utf-8")
    n_fail = sum(1 for k in summary for r in summary[k] if not r.get("ok"))
    print(f"\n[PROLOGUE_ART_GEN_DONE] failures={n_fail} report={rep_p}")
    if n_fail > 0:
        sys.exit(1)


if __name__ == "__main__":
    main()
