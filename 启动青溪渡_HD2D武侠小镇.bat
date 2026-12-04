@echo off
chcp 65001 >nul
cd /d "%~dp0"
"E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe" --path "%~dp0godot_project" %*
