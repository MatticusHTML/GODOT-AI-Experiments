@echo off
rem Starts race 1 with the driver voices turned way up: short gaps between lines, so you hear lots of banter quickly.
rem This is only for trying the banter out. The normal game (Play.bat) spaces the lines out much more.
rem
rem   Play as someone else:   Try Banter.bat dan      (a car id like kaminari, or a first name: kaz, dan, vera, rocco, mika ...)
rem   Race the Final Boss:    Try Banter.bat kaz boss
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
set "DRIVER=%~1"
if "%DRIVER%"=="" set "DRIVER=kaz"
set "BOSS="
if /i "%~2"=="boss" set "BOSS=--boss"
start "" "%GODOT%" --path "%~dp0." -- --skip-intro --banter --driver=%DRIVER% %BOSS%
