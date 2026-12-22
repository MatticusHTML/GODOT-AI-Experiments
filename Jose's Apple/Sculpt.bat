@echo off
rem Double-click to open the land in the Godot editor, ready to sculpt.
rem To use a copy somewhere else, set GODOT_EXE to the full path of the Godot .exe.
set "GODOT="
for %%P in (
  "%GODOT_EXE%"
  "%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
  "%USERPROFILE%\OneDrive\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
  "%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe\Godot_v4.8-stable_win64.exe"
  "%USERPROFILE%\Downloads\Godot_v4.8-stable_win64\Godot_v4.8-stable_win64.exe"
  "%USERPROFILE%\Downloads\Godot_v4.8-stable_win64.exe"
) do if not defined GODOT if exist "%%~P" if not exist "%%~P\*" set "GODOT=%%~P"
if not defined GODOT (
  echo Could not find Godot 4.8. Put it in your Downloads folder, or set GODOT_EXE to its full path.
  pause
  exit /b 1
)
echo Getting the orchard ready, one moment...
"%GODOT%" --headless --path "%~dp0." --import >nul 2>&1
start "" "%GODOT%" --editor --path "%~dp0." res://scenes/land.tscn
