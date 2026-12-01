@echo off
setlocal
set "GODOT_EXE=godot"
where godot >nul 2>nul
if errorlevel 1 (
  echo Godot was not found in PATH.
  echo Enter the full path to your Godot 4.x executable, for example:
  echo C:\Games\Godot\Godot_v4.7.2-stable_win64.exe
  set /p GODOT_EXE=Godot executable path: 
)
start "Godot - Chess for Dumb People v3" "%GODOT_EXE%" --editor --path "%~dp0"
endlocal
