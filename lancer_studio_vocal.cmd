@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo =======================================================================
echo   BrickTales Studio - Theatre 3D + Voix Francaises + Conteur IA
echo   Touches : M = Voix ON/OFF | H = Inventer une histoire IA | G = Jouer
echo =======================================================================
python story_engine\launch_studio.py
if errorlevel 1 (
    echo.
    echo [ERREUR] Verifie que Python 3 et Godot 4.7 sont installes.
    pause
)
