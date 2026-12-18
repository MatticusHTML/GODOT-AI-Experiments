@echo off
rem Double-click to open the banter preview page (every line, with a button to play it) in your normal browser.
if not exist "%~dp0banter\Banter Preview.html" (
  echo Could not find banter\Banter Preview.html next to this file.
  pause
  exit /b 1
)
start "" "%~dp0banter\Banter Preview.html"
