@echo off
rem Starts race 1 with the driver voices turned way up: short gaps between lines, so you hear lots of banter quickly.
rem This is only for trying the banter out. The normal game (Play.bat) spaces the lines out much more.
rem
rem   Play as someone else:   Try Banter.bat dan      (a car id like kaminari, or a first name: kaz, dan, vera, rocco, mika ...)
rem   Race the Final Boss:    Try Banter.bat kaz boss
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  pause
  exit /b 1
)
set "DRIVER=%~1"
if "%DRIVER%"=="" set "DRIVER=kaz"
set "BOSS="
if /i "%~2"=="boss" set "BOSS=--boss"
start "" "%GODOT%" --path "%~dp0." -- --skip-intro --banter --driver=%DRIVER% %BOSS%
