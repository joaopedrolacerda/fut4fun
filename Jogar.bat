@echo off
cd /d "%~dp0"
set "engine=%USERPROFILE%\Downloads\Godot_v4.7.2-stable_win64.exe"
if exist "%engine%" (
  start "" "%engine%" --path .
) else (
  echo Abra project.godot no Godot 4.7 e pressione F5.
  pause
)