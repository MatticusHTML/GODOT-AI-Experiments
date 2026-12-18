@echo off
rem Double-click to open the banter preview page in your normal browser. Nothing is installed or uploaded.
if not exist "%~dp0Banter Preview.html" (
  echo Could not find "Banter Preview.html" next to this file.
  pause
  exit /b 1
)
start "" "%~dp0Banter Preview.html"
