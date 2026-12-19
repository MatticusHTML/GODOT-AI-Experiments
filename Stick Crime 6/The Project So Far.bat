@echo off
rem The Project So Far: opens a page with videos, GIFs and pictures of everything in Stick Crime 6 right now.
rem The first time (or when you add "rebuild"), it records fresh videos of the game. That takes about 5 minutes
rem in a hidden Godot window that never steals focus, so you can keep using the PC.
rem The videos are big, so they live outside the repo: D:\GODOT - Hard Drive Assetts\Stick Crime 6 - Project So Far
rem (or your Videos folder if there is no D: drive).
setlocal
set "REPORT=D:\GODOT - Hard Drive Assetts\Stick Crime 6 - Project So Far"
if not exist "D:\GODOT - Hard Drive Assetts\" set "REPORT=%USERPROFILE%\Videos\Stick Crime 6 - Project So Far"
if /i not "%~1"=="rebuild" if exist "%REPORT%\index.html" if exist "%REPORT%\media\carhit.mp4" goto open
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
if not exist "%~dp0assets\anim\stick_rig.scn" (
  echo The stickman animation files are missing ^(assets\anim\stick_rig.scn and stick_moves.res^).
  echo They are built from the Quaternius animation packs and are not in the public repo.
  echo See "assets/anim" in README.md for the one command that rebuilds them.
  pause
  exit /b 1
)
echo Recording the game for the report. This takes about 5 minutes; Godot runs hidden in the background.
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\report\make_report.ps1" -Godot "%GODOT%" -Out "%REPORT%"
if errorlevel 1 (
  echo Something went wrong while recording. The messages above say what.
  pause
  exit /b 1
)
:open
start "" "%REPORT%\index.html"
echo Opened the report. To record it again after changing the game, run:  "The Project So Far.bat" rebuild
