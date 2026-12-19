@echo off
rem Use this one if Play.bat crashes or shows a black window. It forces the Direct3D 12 graphics driver.
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  pause
  exit /b 1
)
if not exist "%~dp0.godot\global_script_class_cache.cfg" "%GODOT%" --headless --path "%~dp0." --import >nul 2>&1
start "" "%GODOT%" --rendering-driver d3d12 --path "%~dp0."
