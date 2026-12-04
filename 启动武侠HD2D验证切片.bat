@echo off
chcp 65001 >nul
cd /d "%~dp0"
set "GODOT_BIN=%GODOT_EXE%"
if "%GODOT_BIN%"=="" set "GODOT_BIN=E:\Godot\4.7.2\Godot_v4.7.2-stable_win64_console.exe"
"%GODOT_BIN%" --path "%~dp0godot_project" "res://scenes/wuxia_pilot.tscn" %*
