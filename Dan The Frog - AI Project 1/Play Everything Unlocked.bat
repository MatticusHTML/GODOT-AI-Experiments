@echo off
rem Starts the game with EVERYTHING in the Garage unlocked: every colour, plate, rim and engine tier, for this session only.
rem It does NOT touch your real unlocks or saved car looks: this launcher keeps its own separate save file,
rem so Play.bat still shows only what you have really earned. (The flag only works when started from this project folder.)
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0." -- --unlock-all
