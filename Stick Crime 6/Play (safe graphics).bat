@echo off
rem Same as Play.bat, but always uses the Direct3D 12 graphics driver (use this if Play.bat crashes at launch).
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
rem Let Godot pick up any new or changed files (voices, the menu song).
"%GODOT%" --headless --rendering-driver d3d12 --path "%~dp0." --import >nul 2>&1
start "" "%GODOT%" --rendering-driver d3d12 --path "%~dp0."
