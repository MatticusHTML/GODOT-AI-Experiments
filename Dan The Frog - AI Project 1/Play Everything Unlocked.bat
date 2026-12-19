@echo off
rem Starts the game with EVERYTHING in the Garage unlocked: every colour, plate, rim and engine tier, for this session only.
rem It does NOT touch your real unlocks or saved car looks: this launcher keeps its own separate save file,
rem so Play.bat still shows only what you have really earned. (The flag only works when started from this project folder.)
rem Find Godot 4.8. This works on both the work laptop and the home PC.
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
  echo Could not find Godot 4.8. These places were checked:
  echo   the GODOT_EXE setting
  echo   %USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\
  echo   %USERPROFILE%\OneDrive\Desktop\Matthew HQ\GODOT\4.8\
  echo   %USERPROFILE%\Downloads\
  echo Put Godot_v4.8-stable_win64.exe in one of those folders, or set GODOT_EXE to its full path.
  pause
  exit /b 1
)
start "" "%GODOT%" --path "%~dp0." -- --unlock-all
