@echo off
chcp 65001 >nul
cd /d "%~dp0"
title BrickTales Studio v1.0 - 100 Heros, 10 Scenes, VR Quest 3S & Studio Film MP4

echo.
echo  =========================================================================
echo     BRICKTALES STUDIO v1.0 - Jeux LEGO 3D, VR Quest 3S & Films MP4 !
echo  =========================================================================
echo.
echo    [1] Galerie 100 Heros ^& 10 Grandes Scenes (72x64m) + Micro Live (V) + JEPA (J)
echo    [2] Film Duel 3 Minutes + Barres 100 PV + Conteur IA (H) + Mode Jeu (G)
echo    [3] Mode VR / Realite Mixte Meta Quest 3S (Diorama Table ^& Immersion 1:1)
echo    [4] Studio Court-Metrage Vocal (Dicter un film + Montage + Export MP4 !)
echo    [5] Studio Conteur Libre (MainStudio)
echo    [6] Ouvrir le dossier des Films MP4 ^& Videos QA
echo.
set "CHOIX=1"
set /p "CHOIX=Choisis un numero (1-6) puis Entree [defaut=1] : "

if "%CHOIX%"=="2" goto :DUEL
if "%CHOIX%"=="3" goto :XR
if "%CHOIX%"=="4" goto :MOVIE
if "%CHOIX%"=="5" goto :STUDIO
if "%CHOIX%"=="6" goto :QA
goto :GALERIE

:GALERIE
echo.
echo  Astuces : Fleches = Carrousel ^| P = Panoramique ^| V = Micro Live ^| J = Cerveau JEPA ^| X = VR Quest 3S ^| Entree = Jouer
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

:MOVIE
echo.
echo  Astuces Movie Maker : V = Dicter ton film au micro ^| Boutons Timeline = Reorganiser ^| Exporter MP4 = Film avec voix FR HD !
python story_engine\launch_all.py --mode movie
goto :END

:STUDIO
python story_engine\launch_all.py --mode studio
goto :END

:QA
if exist "renders\movies" (
    start "" explorer "renders\movies"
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
