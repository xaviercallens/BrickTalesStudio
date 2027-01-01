@echo off
title BrickTales Studio — Demo Combat 3 Minutes (Godot 4)
setlocal

if defined GODOT_EXE if exist "%GODOT_EXE%" goto :run
if exist "d:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe" (
    set "GODOT_EXE=d:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe"
    goto :run
)
where godot >nul 2>&1
if %ERRORLEVEL%==0 (
    set "GODOT_EXE=godot"
    goto :run
)

echo.
echo [INFO] Godot Engine 4 n'a pas ete detecte automatiquement.
echo Telechargez Godot 4 gratuitement sur https://godotengine.org/
echo puis ouvrez godot_project\project.godot ou definissez GODOT_EXE.
pause
exit /b 1

:run
"%GODOT_EXE%" --path "%~dp0godot_project" scenes/DuelDemo.tscn
