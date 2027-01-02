"""Résolveur du catalogue de 100 personnages & 10 scènes pour les commandes vocales narratives.

Permet au Conteur IA (Ollama / Mistral / Gemini) de sélectionner automatiquement
les bons personnages et la bonne scène 3D dès qu'un enfant dit par exemple :
« Fais une histoire avec un pirate, un ingénieur et Émile sur l'Île au Trésor ! »
"""

from __future__ import annotations

import json
import re
import unicodedata
from pathlib import Path
from typing import Any, Dict, List, Tuple

ROOT_DIR = Path(__file__).resolve().parent.parent
CATALOG_DIR = ROOT_DIR / "story_engine" / "catalog"


def _norm(text: str) -> str:
    s = unicodedata.normalize("NFKD", text.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"\s+", " ", s).strip()


def load_catalog() -> Tuple[List[Dict[str, Any]], List[Dict[str, Any]]]:
    chars_p = CATALOG_DIR / "characters_100.json"
    scenes_p = CATALOG_DIR / "scenes_10.json"
    chars = json.loads(chars_p.read_text(encoding="utf-8")).get("characters", []) if chars_p.exists() else []
    scenes = json.loads(scenes_p.read_text(encoding="utf-8")).get("scenes", []) if scenes_p.exists() else []
    return chars, scenes


def resolve_voice_prompt(prompt: str, max_chars: int = 3) -> Dict[str, Any]:
    """Trouve la meilleure scène parmi les 10 et jusqu'à 3 personnages parmi les 100."""
    chars, scenes = load_catalog()
    q = _norm(prompt)

    # 1. Choisir la scène la plus pertinente
    best_scene = scenes[0] if scenes else {"id": "galaxie_hangar", "name": "Hangar Spatial"}
    best_score = -1
    for sc in scenes:
        score = 0
        for kw in sc.get("keywords", []):
            if kw in q:
                score += 3
        if _norm(sc.get("name", "")) in q:
            score += 6
        if score > best_score:
            best_score = score
            best_scene = sc

    # 2. Choisir jusqu'à 3 personnages mentionnés par nom, catégorie ou thème
    cat_keywords = {
        "galaxie": ("star", "jedi", "sabre", "galaxie", "droide", "force", "spatial", "leo", "zara", "brik"),
        "cubique": ("minecraft", "cube", "cubique", "mineur", "pioche", "diamant", "bloc", "alex"),
        "corsaires": ("pirate", "corsaire", "caraibes", "bateau", "tresor", "barbe", "moussaillon", "sirene"),
        "ingenieurs": ("ingenieur", "inventeur", "fusee", "mecano", "robot", "astronaute", "chimiste", "agent", "secret", "espion", "laser", "bombe"),
        "super_heros": ("super", "heros", "avenger", "bouclier", "armure", "eclair", "ninja", "titan"),
        "rigolos": ("rigolo", "genial", "emile", "chef", "pizza", "dj", "guitare", "magicien", "clown", "dino", "chat", "roi", "reine", "police"),
    }

    scored_chars: List[Tuple[int, Dict[str, Any]]] = []
    for ch in chars:
        sc = 0
        nm = _norm(ch["name"])
        for tok in nm.split():
            if len(tok) >= 3 and re.search(rf"\b{re.escape(tok)}\b", q):
                sc += 8
        for kw in cat_keywords.get(ch["category"], ()):
            if kw in q:
                sc += 2
        if sc > 0:
            scored_chars.append((sc, ch))

    scored_chars.sort(key=lambda x: -x[0])
    chosen: List[Dict[str, Any]] = []
    seen_ids = set()
    for _, ch in scored_chars:
        if ch["id"] not in seen_ids:
            chosen.append(ch)
            seen_ids.add(ch["id"])
        if len(chosen) >= max_chars:
            break

    # Compléter avec les héros par défaut de la scène choisie si < max_chars
    by_id = {c["id"]: c for c in chars}
    for def_id in best_scene.get("default_heroes", ["leo", "zara", "brik2"]):
        if len(chosen) >= max_chars:
            break
        if def_id in by_id and def_id not in seen_ids:
            chosen.append(by_id[def_id])
            seen_ids.add(def_id)

    return {
        "scene": best_scene,
        "characters": chosen[:max_chars],
    }


if __name__ == "__main__":
    for test in [
        "Un pirate et un ingénieur trouvent un coffre sur l'île au trésor",
        "Alex le mineur cubique et un super-héros construisent un château en diamant",
        "Émile super génial fait un concert rigolo avec DJ et Princesse Chat",
    ]:
        r = resolve_voice_prompt(test)
        print(test)
        print("  -> Scene :", r["scene"]["id"], "|", r["scene"]["name"])
        print("  -> Cast  :", [c["name"] for c in r["characters"]])
