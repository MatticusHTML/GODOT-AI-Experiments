@echo off
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at:
  echo   %GODOT%
  echo Open Play.bat in Notepad and change the path on the second line.
  pause
  exit /b
)
start "" "%GODOT%" --path "%~dp0."
