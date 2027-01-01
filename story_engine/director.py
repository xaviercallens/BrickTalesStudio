"""BrickTales Studio — Réalisateur & Validateur de scénarios (Python).

Usage:
    python story_engine/director.py story_engine/examples/mission_sable_etoile.json
    python story_engine/director.py --create "Un chevalier et son droïde construisent une fusée sur une planète de glace"
"""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

REQUIRED_ROOT_KEYS = {"title", "language", "planet_mood", "characters", "shots"}
VALID_MOODS = {"desert_sunset", "ice_base", "forest_moon", "starship_hangar"}
VALID_CAMERAS = {
    "wide_stage",
    "wide_arena",
    "closeup_speaker",
    "hero_low_angle",
    "orbit_action",
    "over_shoulder_leo",
    "over_shoulder_zara",
    "clash_closeup",
    "bridge_tracking",
    "dramatic_orbit",
}
VALID_ACTIONS = {
    "idle",
    "guard",
    "walk",
    "run",
    "talk_bounce",
    "saber_swing",
    "slash_diag_120",
    "slash_right",
    "slash_left",
    "overhead_strike",
    "block",
    "clash_lock",
    "force_lift",
    "force_throw",
    "spin_attack",
    "jump_flip",
    "dodge_back",
    "knockback",
    "cheer",
    "bow",
    "droid_spin",
    "jump_cheer",
    "approach_center",
}


def validate_story(data: dict) -> list[str]:
    errors: list[str] = []
    missing = REQUIRED_ROOT_KEYS - set(data.keys())
    if missing:
        errors.append(f"Champs racine manquants : {sorted(missing)}")
        return errors

    if data["planet_mood"] not in VALID_MOODS:
        errors.append(f"planet_mood invalide : {data['planet_mood']}")

    char_ids: set[str] = set()
    for idx, ch in enumerate(data["characters"]):
        cid = ch.get("id")
        if not cid:
            errors.append(f"Personnage #{idx} sans id")
        else:
            char_ids.add(cid)

    for shot in data["shots"]:
        sid = shot.get("id", "?")
        if shot.get("speaker") not in char_ids:
            errors.append(f"Plan {sid}: speaker inconnu '{shot.get('speaker')}'")
        if shot.get("camera") not in VALID_CAMERAS:
            errors.append(f"Plan {sid}: camera invalide '{shot.get('camera')}'")
        if "action" in shot and shot.get("action") not in VALID_ACTIONS:
            errors.append(f"Plan {sid}: action invalide '{shot.get('action')}'")
        for k in ("leo_action", "zara_action", "brik2_action"):
            if k in shot and shot.get(k) not in VALID_ACTIONS:
                errors.append(f"Plan {sid}: {k} invalide '{shot.get(k)}'")
        if float(shot.get("duration_sec", 0)) < 1.0:
            errors.append(f"Plan {sid}: duration_sec doit être >= 1.0")

    return errors


def print_storyboard(data: dict) -> None:
    char_map = {c["id"]: c["name"] for c in data["characters"]}
    total_sec = sum(float(s["duration_sec"]) for s in data["shots"])
    print(f"=== {data['title']} ===")
    print(f"Ambiance : {data['planet_mood']} | Langue : {data['language']} | Durée : {total_sec:.1f}s")
    print("-" * 72)
    for shot in data["shots"]:
        speaker_name = char_map.get(shot["speaker"], shot["speaker"])
        act_label = shot.get("action") or f"{shot.get('leo_action', 'idle')}/{shot.get('zara_action', 'idle')}"
        print(
            f"[Plan {shot['id']:02d} | {shot['duration_sec']:4.1f}s | {shot['camera']:18s} | {act_label:20s}] "
            f"{speaker_name} : « {shot['dialogue']} »"
        )
    print("-" * 72)


def build_template_from_prompt(prompt: str) -> dict:
    """Crée un brouillon de scénario prêt à être enrichi par un LLM (local Ollama ou API)."""
    mood = "ice_base" if "glace" in prompt.lower() or "neige" in prompt.lower() else "desert_sunset"
    return {
        "title": f"Aventure : {prompt[:48]}",
        "language": "fr-FR",
        "planet_mood": mood,
        "characters": [
            {
                "id": "leo",
                "name": "Léo le Chevalier",
                "archetype": "knight",
                "primary_color": "#2A6FDB",
                "accent_color": "#F2C94C",
                "saber_color": "#33E6FF",
                "voice_id": "fr_FR-upmc-medium",
            },
            {
                "id": "brik2",
                "name": "BRIK-2 le Droïde",
                "archetype": "droid",
                "primary_color": "#F4F6FA",
                "accent_color": "#1E56C5",
                "saber_color": "#000000",
                "voice_id": "fr_FR-siwis-medium",
            },
            {
                "id": "zara",
                "name": "Capitaine Zara",
                "archetype": "captain",
                "primary_color": "#D93829",
                "accent_color": "#232730",
                "saber_color": "#FF4D6D",
                "voice_id": "fr_FR-siwis-medium",
            },
        ],
        "shots": [
            {
                "id": 1,
                "speaker": "leo",
                "dialogue": f"Nouvelle mission aujourd'hui : {prompt} !",
                "emotion": "excited",
                "duration_sec": 4.5,
                "camera": "wide_stage",
                "action": "talk_bounce",
                "fx": "none",
            },
            {
                "id": 2,
                "speaker": "brik2",
                "dialogue": "Bip-boup ! Je prépare les plans en briques et j'allume les propulseurs !",
                "emotion": "curious",
                "duration_sec": 4.2,
                "camera": "closeup_speaker",
                "action": "droid_spin",
                "fx": "brick_sparkle",
            },
            {
                "id": 3,
                "speaker": "zara",
                "dialogue": "Super équipe ! On va réussir cette aventure en un clin d'œil !",
                "emotion": "happy",
                "duration_sec": 4.2,
                "camera": "orbit_action",
                "action": "jump_cheer",
                "fx": "hyper_flash",
            },
        ],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="BrickTales Studio — Validateur & Générateur de scénarios")
    parser.add_argument("story_file", nargs="?", help="Chemin vers un fichier scénario JSON")
    parser.add_argument("--create", type=str, help="Créer un brouillon de scénario à partir d'une idée d'histoire")
    parser.add_argument("--out", type=str, default="story_engine/output/custom_story.json", help="Fichier de sortie")
    args = parser.parse_args()

    if args.create:
        story = build_template_from_prompt(args.create)
        out_path = Path(args.out)
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out_path.write_text(json.dumps(story, indent=2, ensure_ascii=False), encoding="utf-8")
        print(f"Scénario généré : {out_path}")
        print_storyboard(story)
        return 0

    if not args.story_file:
        parser.print_help()
        return 1

    story_path = Path(args.story_file)
    data = json.loads(story_path.read_text(encoding="utf-8"))
    errors = validate_story(data)
    if errors:
        print("Erreurs de validation :", file=sys.stderr)
        for err in errors:
            print(f" - {err}", file=sys.stderr)
        return 2

    print("Scénario valide !")
    print_storyboard(data)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
