"""Lanceur unifié tout-en-un BrickTales Studio.

Démarre le serveur Vocal HD & Conteur IA local (127.0.0.1:8745), vérifie le cache
vocal français puis ouvre la scène Godot 4.7 choisie (Galerie 100 Héros & 10 Scènes,
Duel 3 minutes 100 PV, ou Studio Conteur Libre), et arrête proprement le serveur à la fin.
"""

from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
HEALTH_URL = "http://127.0.0.1:8745/api/health"

SCENES = {
    "escape": "res://scenes/EscapeGame.tscn",
    "genie": "res://scenes/GenieWorld.tscn",
    "galerie": "res://scenes/StudioGallery.tscn",
    "duel": "res://scenes/DuelDemo.tscn",
    "xr": "res://scenes/BrickTalesXR.tscn",
    "movie": "res://scenes/MovieMaker.tscn",
    "studio": "res://scenes/MainStudio.tscn",
}


def _is_server_up() -> bool:
    try:
        with urllib.request.urlopen(HEALTH_URL, timeout=1.0) as resp:
            return resp.status == 200
    except Exception:
        return False


def _find_godot() -> str | None:
    env_exe = os.environ.get("GODOT_EXE")
    if env_exe and Path(env_exe).exists():
        return env_exe
    for candidate in (
        r"D:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe",
        r"D:\xdev\GODOT\Godot_v4.7.1-stable_win64_console.exe",
    ):
        if Path(candidate).exists():
            return candidate
    for name in ("godot", "godot4", "Godot_v4.7.1-stable_win64.exe"):
        found = shutil.which(name)
        if found:
            return found
    return None


def main() -> int:
    parser = argparse.ArgumentParser(description="Lanceur unifié BrickTales Studio")
    parser.add_argument("--mode", choices=list(SCENES.keys()), default="galerie")
    parser.add_argument("--preset", default=os.environ.get("BRICKTALES_VOICE_PRESET", "naturel_hd"))
    parser.add_argument(
        "--jepa-backend",
        default=os.environ.get("BRICKTALES_JEPA_BACKEND", "auto"),
        choices=["auto", "cosmos-3-edge-physics", "cosmos-3-edge-onnx", "cosmos-3-edge-http", "eb-jepa-run_s1", "eb-jepa-mpc-lite"],
        help="Backend physique Voie C (EB-JEPA -> NVIDIA Cosmos 3 Edge 8 Go)",
    )
    parser.add_argument("--openxr", action="store_true", help="Active le casque OpenXR (Meta Quest 3S Link / SteamVR)")
    parser.add_argument("--dry-run", action="store_true", help="Vérifie l'environnement sans ouvrir Godot")
    args = parser.parse_args()

    os.environ["BRICKTALES_VOICE_PRESET"] = args.preset
    godot = _find_godot()
    if not godot:
        print("[ERREUR] Godot 4.7 introuvable. Définis GODOT_EXE ou ajoute godot au PATH.")
        return 1

    scene_res = SCENES[args.mode]
    if args.dry_run:
        print(f"[OK] Godot   : {godot}")
        print(f"[OK] Scene   : {scene_res}")
        print(f"[OK] Preset  : {args.preset}")
        print(f"[OK] Voices  : {len(list((ROOT_DIR / 'renders' / 'voices' / 'duel_3min').glob('*')))} duel + {len(list((ROOT_DIR / 'renders' / 'voices' / 'gallery').glob('*')))} galerie")
        return 0

    server_proc = None
    jepa_proc = None
    if not _is_server_up():
        print(f"[BrickTales] Démarrage du serveur Voix FR HD ({args.preset}) & Conteur IA sur http://127.0.0.1:8745 ...")
        kwargs = {}
        if os.name == "nt":
            kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
        server_proc = subprocess.Popen(
            [sys.executable, str(ROOT_DIR / "story_engine" / "voice_director_server.py")],
            cwd=str(ROOT_DIR),
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            **kwargs,
        )
        for _ in range(28):
            if _is_server_up():
                print("[BrickTales] Serveur Vocal & Conteur IA prêt !")
                break
            time.sleep(0.25)
    else:
        print("[BrickTales] Serveur Vocal & Conteur IA déjà actif.")

    jepa_script = ROOT_DIR / "story_engine" / "jepa_bridge.py"
    if jepa_script.is_file():
        jkw = {"creationflags": subprocess.CREATE_NEW_PROCESS_GROUP} if os.name == "nt" else {}
        jepa_proc = subprocess.Popen(
            [sys.executable, str(jepa_script), "--backend", args.jepa_backend],
            cwd=str(ROOT_DIR),
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            **jkw,
        )
        print(
            f"[BrickTales] Pont WebSocket Voie C (EB-JEPA -> Cosmos 3 Edge, backend={args.jepa_backend}) "
            "actif sur ws://127.0.0.1:8746 (J:Traj / K:Backend)"
        )

    print(f"[BrickTales] Lancement de {scene_res} ...")
    godot_cmd = [godot, "--path", str(ROOT_DIR / "godot_project")]
    if args.openxr:
        godot_cmd.extend(["--xr-mode", "on"])
    godot_cmd.append(scene_res)
    try:
        res = subprocess.run(
            godot_cmd,
            cwd=str(ROOT_DIR),
            check=False,
        )
        return res.returncode
    finally:
        if server_proc is not None and server_proc.poll() is None:
            server_proc.terminate()
        if jepa_proc is not None and jepa_proc.poll() is None:
            jepa_proc.terminate()


if __name__ == "__main__":
    raise SystemExit(main())
