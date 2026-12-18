@echo off
rem Double-click to open the Lambda animation viewer. If Godot moves, fix the path on the next line.
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  echo Open this file in Notepad and fix the path, or open the project in Godot and press F5.
  pause
  exit /b 1
)
if not exist "%~dp0.godot\imported" "%GODOT%" --headless --path "%~dp0." --import
start "" "%GODOT%" --path "%~dp0."
