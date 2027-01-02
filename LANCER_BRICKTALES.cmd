@echo off
chcp 65001 >nul
cd /d "%~dp0"
title BrickTales Studio v3.0 - Genie World, 11 Escape Games, 100 Heros, VR Quest 3S & Films MP4

echo.
echo  =========================================================================
echo     BRICKTALES STUDIO v3.0 - GENIE WORLD, ESCAPE GAMES, VR ^& FILMS MP4 !
echo  =========================================================================
echo.
echo    [1] ESCAPE GAMES COOPERATIFS v2.0 (11 Themes : Agent Secret, Galaxie, Pirates...)
echo    [2] NOUVEAU v3.0 : GENIE WORLD (Mondes LEGO Infinis, Compositeur Hy-World ^& Seed LingBot/Matrix-Game)
echo    [3] Galerie 100 Heros ^& 11 Grandes Scenes (72x64m) + Micro Live (V) + JEPA (J)
echo    [4] Film Duel 3 Minutes + Barres 100 PV + Conteur IA (H) + Mode Jeu (G)
echo    [5] Mode VR / Realite Mixte Meta Quest 3S (Diorama Table ^& Immersion 1:1)
echo    [6] Studio Court-Metrage Vocal (Dicter un film + Montage + Export MP4 !)
echo    [7] Ouvrir le dossier des Seeds Genie World / Films MP4
echo.
set "CHOIX=2"
set /p "CHOIX=Choisis un numero (1-7) puis Entree [defaut=2] : "

if "%CHOIX%"=="1" goto :ESCAPE
if "%CHOIX%"=="3" goto :GALERIE
if "%CHOIX%"=="4" goto :DUEL
if "%CHOIX%"=="5" goto :XR
if "%CHOIX%"=="6" goto :MOVIE
if "%CHOIX%"=="7" goto :QA
goto :GENIE

:GENIE
echo.
echo  Astuces Genie World v3 : V = Dicter ton monde ^| +Editer = Modifier en direct ^| S = Exporter Seed LingBot/Matrix-Game !
python story_engine\launch_all.py --mode genie
goto :END

:ESCAPE
echo.
echo  Astuces Escape Game : Choisis tes 2 Heros ^| Tab (ou Y) = Changer de Heros ^| C (ou B) = Compagnon Suis/Reste ^| I = Indice Vocal !
python story_engine\launch_all.py --mode escape
goto :END

:GALERIE
echo.
echo  Astuces : Fleches = Carrousel ^| E = Escape Games ^| W = Genie World v3 ^| V = Micro Live ^| J = JEPA ^| C = Film MP4 ^| X = VR Quest 3S
python story_engine\launch_all.py --mode galerie
goto :END

:DUEL
echo.
echo  Astuces : C = Galerie 100 Heros ^| H = Histoire IA ^| G = Jouer (Sabre, Saut, Force) ^| M = Voix
python story_engine\launch_all.py --mode duel
goto :END

:XR
echo.
echo  Astuces Quest 3S / Bureau : T (ou B/Y) = Diorama Table 1:18 ^<^> Immersion 1:1 ^| P (ou A/X) = Passthrough MR ^| Fleches = 11 Scenes
python story_engine\launch_all.py --mode xr
goto :END

:MOVIE
echo.
echo  Astuces Movie Maker : V = Dicter ton film au micro ^| Boutons Timeline = Reorganiser ^| Exporter MP4 = Film avec voix FR HD !
python story_engine\launch_all.py --mode movie
goto :END

:QA
if exist "renders\genie_seeds" (
    start "" explorer "renders\genie_seeds"
) else if exist "renders\movies" (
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
