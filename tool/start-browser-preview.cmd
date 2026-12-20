@echo off
setlocal
where node >nul 2>nul
if errorlevel 1 (
  echo Node.js 22 or later is required on this computer.
  echo Install Node.js, then try again. Flutter is not required.
  pause
  exit /b 1
)
node "%~dp0launch-browser-preview.mjs"
if errorlevel 1 pause
