@echo off
rem Double-click to open the Visual Styles and Kinetics Library.
rem If Godot lives somewhere else, fix the path on the next line.
set "GODOT=%USERPROFILE%\Desktop\Matthew HQ\GODOT\4.8\Godot_v4.8-stable_win64.exe"
if not exist "%GODOT%" (
  echo Could not find Godot 4.8 at "%GODOT%"
  echo Open this file in Notepad and fix the path, or open the folder in Godot and press F5.
  pause
  exit /b 1
)
rem First run on a fresh copy: let Godot index the scripts and shaders once (takes a few seconds).
if not exist "%~dp0.godot\global_script_class_cache.cfg" (
  echo Setting up for the first time, one moment...
  "%GODOT%" --headless --path "%~dp0." --import >nul 2>&1
)
start "" /wait "%GODOT%" --path "%~dp0."
rem Screen-recording tools (Bandicam, OBS) can crash Godot's default graphics driver. If that happened, try again with
rem the other driver automatically.
if errorlevel 1 (
  echo The game closed with an error. Trying again with the Direct3D 12 graphics driver...
  start "" "%GODOT%" --rendering-driver d3d12 --path "%~dp0."
)
