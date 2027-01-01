"""Lanceur 1-clic BrickTales Studio Vocal (Étape 2).

1. Pré-génère les 27 voix françaises du duel 3 minutes si absentes du cache local.
2. Démarre le serveur vocal & conteur IA local (`127.0.0.1:8745`) s'il n'est pas déjà actif.
3. Lance Godot 4.7 sur la scène `DuelDemo.tscn` (avec voix FR + barre Histoire IA + mode jeu).
"""

from __future__ import annotations

import os
import shutil
import subprocess
import sys
import time
import urllib.request
from pathlib import Path

ROOT_DIR = Path(__file__).resolve().parent.parent
HEALTH_URL = "http://127.0.0.1:8745/api/health"


def _is_server_up() -> bool:
    try:
        with urllib.request.urlopen(HEALTH_URL, timeout=1.0) as resp:
            return resp.status == 200
    except Exception:
        return False


def _find_godot_exe() -> str | None:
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
    voice_dir = ROOT_DIR / "renders" / "voices" / "duel_3min"
    existing_audio = (
        list(voice_dir.glob("shot_*.mp3")) + list(voice_dir.glob("shot_*.wav"))
        if voice_dir.exists()
        else []
    )
    if len(existing_audio) < 27:
        print("[BrickTales] Préparation des 27 voix françaises (une seule fois)...")
        subprocess.run(
            [sys.executable, str(ROOT_DIR / "story_engine" / "voice_director_server.py"), "--prerender-duel"],
            cwd=str(ROOT_DIR),
            check=False,
        )

    server_proc = None
    if not _is_server_up():
        print("[BrickTales] Démarrage du serveur Vocal & Conteur IA (http://127.0.0.1:8745)...")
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
        for _ in range(30):
            if _is_server_up():
                print("[BrickTales] Serveur Vocal & Conteur IA prêt !")
                break
            time.sleep(0.25)
    else:
        print("[BrickTales] Serveur Vocal & Conteur IA déjà actif sur http://127.0.0.1:8745.")

    godot = _find_godot_exe()
    if not godot:
        print("[ERREUR] Godot 4.7 introuvable. Définis GODOT_EXE ou ajoute godot au PATH.")
        return 1

    print(f"[BrickTales] Ouverture de Godot 4.7 : {godot}")
    try:
        res = subprocess.run(
            [godot, "--path", str(ROOT_DIR / "godot_project")],
            cwd=str(ROOT_DIR),
            check=False,
        )
        return res.returncode
    finally:
        if server_proc is not None and server_proc.poll() is None:
            server_proc.terminate()


if __name__ == "__main__":
    raise SystemExit(main())
