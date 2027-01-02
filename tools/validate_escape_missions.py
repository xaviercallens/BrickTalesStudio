"""Validation rapide des 11 missions Escape Game coopératives (v2.0.0)."""

from __future__ import annotations

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def main() -> int:
    scenes = {
        s["id"]: s
        for s in json.loads((ROOT / "story_engine/catalog/scenes_10.json").read_text(encoding="utf-8"))["scenes"]
    }
    chars = {
        c["id"]: c
        for c in json.loads((ROOT / "story_engine/catalog/characters_100.json").read_text(encoding="utf-8"))["characters"]
    }
    missions = json.loads((ROOT / "story_engine/catalog/escape_missions_11.json").read_text(encoding="utf-8"))["missions"]

    errors: list[str] = []
    if len(missions) != 11:
        errors.append(f"Attendu 11 missions, trouvé {len(missions)}")

    seen_scenes: set[str] = set()
    for m in missions:
        mid = m["id"]
        sid = m["scene_id"]
        seen_scenes.add(sid)
        if sid not in scenes:
            errors.append(f"{mid}: scene_id inconnu '{sid}'")
        for hk in ("default_hero1", "default_hero2"):
            if m[hk] not in chars:
                errors.append(f"{mid}: {hk} inconnu '{m[hk]}'")
        if m.get("objective_type") not in ("bomb", "prisoner", "treasure"):
            errors.append(f"{mid}: objective_type invalide '{m.get('objective_type')}'")
        seq = m.get("code_sequence", [])
        if sorted(seq) != ["BLEU", "JAUNE", "VERT"]:
            errors.append(f"{mid}: code_sequence doit contenir BLEU, VERT, JAUNE -> {seq}")

    if seen_scenes != set(scenes.keys()):
        errors.append(f"Couverture scènes incomplète : manquantes={set(scenes.keys()) - seen_scenes}")

    if errors:
        print("[ESCAPE-QA] ERREURS :")
        for e in errors:
            print("  -", e)
        return 1

    print(f"[ESCAPE-QA] OK : 11/11 Escape Games valides couvrant les {len(scenes)} scènes et les {len(chars)} héros !")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
