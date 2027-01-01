<#
.SYNOPSIS
    Récupère les dépôts open-source recommandés pour BrickTales Studio (LDraw, Blender addons, rigging).
.DESCRIPTION
    Clone les dépôts dans third_party/ (exclu de Git) et vérifie la présence locale de Godot, Blender et Python.
    Exécuter depuis la racine du projet : .\scripts\setup_repos.ps1
#>

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$ThirdParty = Join-Path $Root "third_party"

New-Item -ItemType Directory -Force -Path $ThirdParty | Out-Null

$Repos = @(
    @{ Name = "ldraw";             Url = "https://github.com/pybricks/ldraw.git";                  Note = "Bibliothèque de +10 000 pièces LDraw (CC BY 4.0)" },
    @{ Name = "ImportLDraw";       Url = "https://github.com/TobyLobster/ImportLDraw.git";         Note = "Addon Blender import LDraw + shaders ABS PBR (GPL-3.0)" },
    @{ Name = "ldr_tools_blender"; Url = "https://github.com/ScanMountGoat/ldr_tools_blender.git"; Note = "Addon Blender haute performance en Rust (MIT/Apache-2.0)" },
    @{ Name = "EpicFigRig";        Url = "https://github.com/BlenderBricks/EpicFigRig.git";        Note = "Rigging automatique de minifigures dans Blender (GPL-3.0)" }
)

Write-Host "=== Vérification des outils locaux ===" -ForegroundColor Cyan
$GodotExe = "d:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe"
if (Test-Path $GodotExe) {
    Write-Host "[OK] Godot 4.7.1 détecté : $GodotExe" -ForegroundColor Green
} else {
    Write-Host "[INFO] Godot non trouvé à $GodotExe — installer Godot 4.x (https://godotengine.org)" -ForegroundColor Yellow
}

if (Get-Command blender -ErrorAction SilentlyContinue) {
    Write-Host "[OK] Blender détecté dans PATH" -ForegroundColor Green
} else {
    Write-Host "[INFO] Blender non détecté — installer Blender LTS (https://www.blender.org) pour convertir les modèles LDraw en .glb" -ForegroundColor Yellow
}

Write-Host "`n=== Clonage des dépôts open-source dans third_party/ ===" -ForegroundColor Cyan
foreach ($r in $Repos) {
    $Dest = Join-Path $ThirdParty $r.Name
    if (Test-Path $Dest) {
        Write-Host "[DÉJÀ PRÉSENT] $($r.Name) — $($r.Note)" -ForegroundColor DarkGray
    } else {
        Write-Host "[CLONE] $($r.Name) ($($r.Note))..." -ForegroundColor Cyan
        git clone --depth 1 $r.Url $Dest
    }
}

Write-Host "`nTerminé ! Prochaine étape : installer Blender, activer ImportLDraw + EpicFigRig, puis exporter vos modèles en .glb dans godot_project/assets/." -ForegroundColor Green
