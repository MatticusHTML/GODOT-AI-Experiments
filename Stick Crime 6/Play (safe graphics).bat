@echo off
rem Same as Play.bat, but always uses the Direct3D 12 graphics driver (use this if Play.bat crashes at launch).
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
rem Let Godot pick up any new or changed files (voices, the menu song).
"%GODOT%" --headless --rendering-driver d3d12 --path "%~dp0." --import >nul 2>&1
start "" "%GODOT%" --rendering-driver d3d12 --path "%~dp0."
