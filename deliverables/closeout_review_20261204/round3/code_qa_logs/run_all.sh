#!/bin/bash
ROOT=/c/Users/82362/.gemini/antigravity/scratch/wuxia_hd2d_pilot
L=$ROOT/deliverables/closeout_review_20261204/round3/code_qa_logs
G="/e/Godot/4.7.2/Godot_v4.7.2-stable_win64_console.exe"
cd $ROOT
S=$(date +%s); python -I C:/Users/82362/.gemini/cache/awesome-gamedev-agent-skills/skills/godot/godot-nodes-scenes/scripts/check_godot_project.py godot_project > $L/check_project.log 2>&1; echo "exit=$? sec=$(( $(date +%s)-S ))" >> $L/check_project.log
cd $ROOT/godot_project
S=$(date +%s); timeout 600 "$G" --headless --path . --script C:/Users/82362/.gemini/cache/awesome-gamedev-agent-skills/skills/godot/godot-gdscript/assets/check_scripts_compile.gd > $L/compile.log 2>&1; echo "exit=$? sec=$(( $(date +%s)-S ))" >> $L/compile.log
for n in test_stage1_polish test_ch2_ch3_dryrun test_m55_crpg_regression test_m6_quest_party test_m6_complete test_ch1_yanyu; do
 S=$(date +%s); timeout 600 "$G" --headless --path . -s res://tests/$n.gd > $L/$n.log 2>&1; echo "exit=$? sec=$(( $(date +%s)-S ))" >> $L/$n.log
done
echo ALLDONE > $L/done.flag
