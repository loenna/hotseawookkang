@echo off
set "ENGINE=D:\Godot\Godot_v4.7.2-stable\Godot_v4.7.2-stable_win64.exe"
if not exist "%~dp0.godot\imported\rabbit.glb-*.scn" start "" /wait "%ENGINE%" --headless --path "%~dp0." --import
start "" "%ENGINE%" --path "%~dp0."
