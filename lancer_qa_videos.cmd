@echo off
title BrickTales Studio — Enregistrement QA Videos & Planches 10 FPS
set GODOT_EXE=d:\xdev\GODOT\Godot_v4.7.1-stable_win64_console.exe
"%GODOT_EXE%" --path "%~dp0godot_project" tools/CaptureMotionQA.tscn
python "%~dp0tools\build_qa_videos.py"
echo.
echo Videos MP4 et planches 10 FPS disponibles dans renders\qa_videos\
explorer "%~dp0renders\qa_videos"
