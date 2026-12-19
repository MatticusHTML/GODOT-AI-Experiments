@echo off
rem Opens the game on the victory screen, so you can try the FINAL CHALLENGER
rem as Dan The Frog, without winning all three races first. Wait 3 seconds for the button.
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0." -- --skip-intro --victory --dan
