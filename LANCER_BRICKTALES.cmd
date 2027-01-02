@echo off
chcp 65001 >nul
cd /d "%~dp0"
title BrickTales Studio - 100 Heros, 10 Scenes & Voix FR HD

echo.
echo  =========================================================================
echo     BRICKTALES STUDIO - 100 Heros, 10 Scenes 3D & Voix Francaises HD
echo  =========================================================================
echo.
echo    [1] Galerie 100 Heros ^& 10 Grandes Scenes (72x64m) + Carrousel 3D  (defaut)
echo    [2] Film Duel 3 Minutes + Barres 100 PV + Conteur IA (H) + Mode Jeu (G)
echo    [3] Mode VR / Realite Mixte Meta Quest 3S (Diorama Table ^& Immersion 1:1)
echo    [4] Studio Conteur Libre (MainStudio)
echo    [5] Ouvrir le dossier des Videos ^& Images QA
echo.
set "CHOIX=1"
set /p "CHOIX=Choisis un numero (1-5) puis Entree [defaut=1] : "

if "%CHOIX%"=="2" goto :DUEL
if "%CHOIX%"=="3" goto :XR
if "%CHOIX%"=="4" goto :STUDIO
if "%CHOIX%"=="5" goto :QA
goto :GALERIE

:GALERIE
echo.
echo  Astuces : Fleches = Carrousel ^| P = Panoramique ^| V = Voix FR ^| X = VR Quest 3S ^| Entree = Jouer (Co-op 2 manettes!)
python story_engine\launch_all.py --mode galerie
goto :END

:DUEL
echo.
echo  Astuces : C = Galerie 100 Heros ^| H = Histoire IA ^| G = Jouer (Sabre, Saut, Force) ^| M = Voix
python story_engine\launch_all.py --mode duel
goto :END

:XR
echo.
echo  Astuces Quest 3S / Bureau : T (ou B/Y) = Diorama Table 1:18 ^<^> Immersion 1:1 ^| P (ou A/X) = Passthrough MR ^| Fleches = 10 Scenes
python story_engine\launch_all.py --mode xr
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
