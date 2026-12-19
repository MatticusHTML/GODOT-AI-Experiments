@echo off
rem Opens Free Drive with the boost effect ideas. Hold W + Space to boost,
rem and press 1 to 5 to switch between them.
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0." -- --skip-intro --boost-lab
