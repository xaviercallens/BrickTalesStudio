@echo off
chcp 65001 >nul
cd /d "%~dp0"
title BrickTales Studio - 100 Heros, 10 Scenes & Voix FR HD

echo.
echo  =========================================================================
echo     BRICKTALES STUDIO - 100 Heros, 10 Scenes 3D & Voix Francaises HD
echo  =========================================================================
echo.
echo    [1] Galerie 100 Heros ^& 10 Scenes + Carrousel 3D  (recommande)
echo    [2] Film Duel 3 Minutes + Barres 100 PV + Conteur IA (H) + Mode Jeu (G)
echo    [3] Studio Conteur Libre (MainStudio)
echo    [4] Ouvrir le dossier des Videos ^& Images QA
echo.
set "CHOIX=1"
set /p "CHOIX=Choisis un numero (1-4) puis Entree [defaut=1] : "

if "%CHOIX%"=="2" goto :DUEL
if "%CHOIX%"=="3" goto :STUDIO
if "%CHOIX%"=="4" goto :QA
goto :GALERIE

:GALERIE
echo.
echo  Astuces : Fleches = Carrousel ^| V = Voix FR ^| M = Mouvement ^| Entree = Jouer ^| D = Duel 3 min
python story_engine\launch_all.py --mode galerie
goto :END

:DUEL
echo.
echo  Astuces : C = Galerie 100 Heros ^| H = Histoire IA ^| G = Jouer (Sabre, Saut, Force) ^| M = Voix
python story_engine\launch_all.py --mode duel
goto :END

:STUDIO
python story_engine\launch_all.py --mode studio
goto :END

:QA
if exist "renders\qa_catalog" (
    start "" explorer "renders\qa_catalog"
) else (
    start "" explorer "docs\images"
)
goto :EOF

:END
if errorlevel 1 (
    echo.
    echo [ERREUR] Verifie que Python 3 et Godot 4.7 sont bien installes.
    pause
)
