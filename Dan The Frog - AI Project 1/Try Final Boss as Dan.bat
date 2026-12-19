@echo off
rem Opens the game on the victory screen, so you can try the FINAL CHALLENGER
rem as Dan The Frog, without winning all three races first. Wait 3 seconds for the button.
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
start "" "%GODOT%" --path "%~dp0." -- --skip-intro --victory --dan
