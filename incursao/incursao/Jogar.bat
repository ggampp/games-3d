@echo off
rem Abre o jogo com o Godot instalado pelo winget (ou o que estiver no PATH).
set "G="
for /d %%D in ("%LOCALAPPDATA%\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_*") do for %%F in ("%%D\Godot_v4*_win64.exe") do set "G=%%F"
if not defined G for %%F in (godot.exe) do set "G=%%~$PATH:F"
if not defined G (
  echo Godot 4 nao encontrado. Instale com: winget install GodotEngine.GodotEngine
  pause
  exit /b 1
)
start "" "%G%" --path "%~dp0."
