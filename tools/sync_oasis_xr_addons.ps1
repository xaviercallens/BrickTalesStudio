# Synchronisation optionnelle des plugins XR locaux lourds (Meta Quest 3S / PCVR)
# depuis les dépôts frères locaux `ReadyPlayerTogether` (D:\xdev\Oasis) et `OpenGrimdark-XR`
# sans alourdir le dépôt public GitHub BrickTalesStudio.

param(
    [string]$OasisRoot = "D:\xdev\Oasis",
    [string]$OpenGrimdarkRoot = "D:\xdev\OpenGrimdark-XR"
)

$destAddons = Join-Path $PSScriptRoot "..\godot_project\addons"
New-Item -ItemType Directory -Force -Path $destAddons | Out-Null

$pairs = @(
    @{ Name = "godot-xr-tools"; Src = (Join-Path $OpenGrimdarkRoot "godot_xr\addons\godot-xr-tools"); Fallback = (Join-Path $OasisRoot "addons\godot-xr-tools") },
    @{ Name = "godotopenxrvendors"; Src = (Join-Path $OpenGrimdarkRoot "godot_xr\addons\godotopenxrvendors"); Fallback = "" }
)

foreach ($p in $pairs) {
    $src = if (Test-Path $p.Src) { $p.Src } elseif ($p.Fallback -and (Test-Path $p.Fallback)) { $p.Fallback } else { "" }
    if (-not $src) {
        Write-Host "[SKIP] $($p.Name) introuvable en local (le mode OpenXR natif de BrickTalesXR fonctionne tout de même sans ce plugin)."
        continue
    }
    $dst = Join-Path $destAddons $p.Name
    Write-Host "[SYNC] $($p.Name) <- $src"
    robocopy $src $dst /E /XD .git /XF *.import /NFL /NDL /NJH /NJS | Out-Null
    Write-Host "[OK]   $dst"
}

Write-Host "`nTerminé ! Pour exporter l'APK Meta Quest 3S, ouvre godot_project/project.godot dans Godot 4.7 -> Projet -> Exporter -> Meta Quest 3S (Android OpenXR)."
