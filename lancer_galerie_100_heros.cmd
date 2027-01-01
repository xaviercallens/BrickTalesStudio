@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo ===========================================================================
echo   BrickTales Studio - Galerie 100 Heros & 10 Scenes 3D + Carrousel Vocal
echo   Touches : Fleches = Carrousel | V = Voix FR | M = Mouvement | Entree = Jouer
echo ===========================================================================
set "GODOT=D:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe"
if exist "%GODOT%" (
    "%GODOT%" --path godot_project res://scenes/StudioGallery.tscn
) else (
    godot --path godot_project res://scenes/StudioGallery.tscn
)
