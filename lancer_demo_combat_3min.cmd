@echo off
title BrickTales Studio — Demo Combat 3 Minutes (Godot 4.7)
set GODOT_EXE=d:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe
if not exist "%GODOT_EXE%" (
    echo [ERREUR] Godot 4.7.1 introuvable a %GODOT_EXE%
    pause
    exit /b 1
)
"%GODOT_EXE%" --path "%~dp0godot_project" scenes/DuelDemo.tscn
