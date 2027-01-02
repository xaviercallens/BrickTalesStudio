"""BrickTales Studio v3.0 — Genie World Bridge & Compositeur de Mondes 3D.

Architecture hybride neuro-symbolique inspirée de :
- **HY-World 2.0 / Hy-World 3** (Tencent Hunyuan) : graphe de scène 3D persistant +
  module Compositeur permettant d'ajouter, remplacer ou modifier des objets en direct.
- **Matrix-Game 4.0** (Skywork AI) & **LingBot-World 2.0** (Robbyant) : export automatique
  de packs Image-to-World Seed (`864x480` & `1280x720`) et interface adaptateur prête
  pour le streaming WebSocket vers un serveur GPU distant.
- **NVIDIA Cosmos 3 / EB-JEPA** : respect strict de la physique Jolt déterministe en local.

100 % autonome en local sur RTX 2070 / CPU (zéro poids lourd requis pour démarrer !).

Usage :
    python world_genie/genie_world_bridge.py --self-test
    python world_genie/genie_world_bridge.py --prompt "Cité sous-marine avec volcan doré et pont arc-en-ciel"
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
import time
import unicodedata
from pathlib import Path
from typing import Any, Dict, List, Optional

from PIL import Image

ROOT_DIR = Path(__file__).resolve().parent.parent
SEEDS_DIR = ROOT_DIR / "renders" / "genie_seeds"
WORLDS_DIR = ROOT_DIR / "renders" / "genie_worlds"

sys.path.insert(0, str(ROOT_DIR / "story_engine"))
import voice_bridge  # noqa: E402


def _norm(text: str) -> str:
    s = unicodedata.normalize("NFKD", text.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"\s+", " ", s).strip()


# ── Palettes de Biomes (extensibles à l'infini) ──────────────────────────────
BIOME_PRESETS: Dict[str, Dict[str, Any]] = {
    "sous_marin": {
        "label": "Cité Sous-Marine de Corail",
        "sky_top": "#072B52",
        "sky_horizon": "#1FA6B8",
        "floor_color": "#1A6B8A",
        "accent_color": "#00F5D4",
        "trim_color": "#FF6B9D",
        "keywords": ("mer", "ocean", "sous-marin", "sous marin", "corail", "requin", "poisson", "atlantide", "eau", "aquatique"),
    },
    "volcan": {
        "label": "Île Volcanique de Lave",
        "sky_top": "#2B1018",
        "sky_horizon": "#D94E28",
        "floor_color": "#382D30",
        "accent_color": "#FF6A00",
        "trim_color": "#FFD43B",
        "keywords": ("volcan", "lave", "feu", "magma", "dragon", "enfer", "flamme"),
    },
    "bonbon": {
        "label": "Royaume des Bonbons & Arc-en-Ciel",
        "sky_top": "#FF85C0",
        "sky_horizon": "#FFF0B8",
        "floor_color": "#F9A8D4",
        "accent_color": "#38BDF8",
        "trim_color": "#FDE047",
        "keywords": ("bonbon", "gateau", "sucre", "chocolat", "arc-en-ciel", "nuage", "magique", "licorne", "fete"),
    },
    "foret_magique": {
        "label": "Forêt des Champignons Lumineux",
        "sky_top": "#162A4A",
        "sky_horizon": "#3CA67A",
        "floor_color": "#2E6F40",
        "accent_color": "#A855F7",
        "trim_color": "#4ADE80",
        "keywords": ("foret", "champignon", "elfe", "arbre", "nature", "jungle", "dinosaure", "dino"),
    },
    "glace_cristal": {
        "label": "Citadelle des Cristaux de Glace",
        "sky_top": "#1A4B8C",
        "sky_horizon": "#CBEFFF",
        "floor_color": "#D4EEFA",
        "accent_color": "#38BDF8",
        "trim_color": "#F472B6",
        "keywords": ("glace", "neige", "hiver", "cristal", "diamant", "polaire", "banquise"),
    },
    "cyber_espace": {
        "label": "Métropole Cosmique Néon",
        "sky_top": "#0D1330",
        "sky_horizon": "#4C2889",
        "floor_color": "#22293F",
        "accent_color": "#00F0FF",
        "trim_color": "#FF2ED1",
        "keywords": ("espace", "planete", "etoile", "cyber", "futur", "robot", "laser", "vaisseau", "galaxie", "lune", "mars"),
    },
    "desert_or": {
        "label": "Cité Dorée des Sables",
        "sky_top": "#2D7DD2",
        "sky_horizon": "#FFD180",
        "floor_color": "#E6BE7A",
        "accent_color": "#F59E0B",
        "trim_color": "#06B6D4",
        "keywords": ("desert", "sable", "pyramide", "pharaon", "tresor", "pirate", "ile", "or"),
    },
}

# ── Structures Composables 3D (inspirées du module Hy-World 3 Composer) ──────
STRUCTURE_KEYWORDS: List[tuple[tuple[str, ...], str, str]] = [
    (("volcan", "lave", "magma"), "volcano", "#FF5500"),
    (("chateau", "donjon", "forteresse", "palais"), "castle_tower", "#CBD5E1"),
    (("pont", "arc-en-ciel", "arcade", "passerelle"), "rainbow_bridge", "#38BDF8"),
    (("champignon", "arbre", "palmier", "foret", "corail"), "giant_mushroom", "#EC4899"),
    (("fusee", "vaisseau", "navette", "station"), "rocket_ship", "#F8FAFC"),
    (("cristal", "diamant", "emeraude", "energie", "portail"), "crystal_portal", "#00F0FF"),
    (("pyramide", "temple", "statue"), "gold_pyramid", "#F59E0B"),
    (("tour", "immeuble", "gratte-ciel", "ville", "cite"), "neon_tower", "#6366F1"),
    (("coffre", "tresor", "pirate", "bateau"), "treasure_vault", "#FACC15"),
    (("laser", "piege", "escape", "espion", "bombe"), "laser_gate", "#FF2A4B"),
]

# Positions d'implantation propres autour de l'arène jouable centrale (pour ne jamais bloquer le spawn)
_SLOTS: List[List[float]] = [
    [0.0, 0.0, -14.5],
    [-12.5, 0.0, -9.5],
    [12.5, 0.0, -9.5],
    [-15.5, 0.0, 1.0],
    [15.5, 0.0, 1.0],
    [-8.5, 0.0, -16.0],
    [8.5, 0.0, -16.0],
    [0.0, 0.0, -6.5],
]


def _pick_biome(q: str) -> tuple[str, Dict[str, Any]]:
    best_id = "cyber_espace"
    best_score = 0
    for bid, cfg in BIOME_PRESETS.items():
        sc = sum(2 for kw in cfg["keywords"] if kw in q)
        if sc > best_score:
            best_score = sc
            best_id = bid
    return best_id, dict(BIOME_PRESETS[best_id])


def generate_world_graph(prompt: str) -> Dict[str, Any]:
    """Génère un Graphe de Monde 3D JSON éditable à partir de n'importe quel prompt français."""
    cleaned = prompt.strip() or "Une cité sous-marine de corail avec un volcan doré et un pont arc-en-ciel"
    safe, refusal = voice_bridge.check_child_safe(cleaned)
    if not safe:
        return {"ok": False, "blocked": True, "error": refusal}

    q = _norm(cleaned)
    biome_id, biome = _pick_biome(q)

    # Ambiance nuit / coucher de soleil / jour
    time_of_day = "day"
    if any(w in q for w in ("nuit", "sombre", "etoile", "lune", "minuit", "neon", "cosmique")):
        time_of_day = "night"
        biome["sky_top"] = "#070B1A"
        biome["sky_horizon"] = "#1E2A5E"
    elif any(w in q for w in ("coucher", "soleil", "orange", "crepuscule")):
        time_of_day = "sunset"
        biome["sky_top"] = "#2C3E7A"
        biome["sky_horizon"] = "#FF8C5A"

    # Extrait les structures demandées par l'enfant
    objects: List[Dict[str, Any]] = []
    used_types: List[str] = []
    for keywords, stype, col in STRUCTURE_KEYWORDS:
        if any(kw in q for kw in keywords):
            slot = _SLOTS[len(objects) % len(_SLOTS)]
            objects.append({
                "id": f"obj_{len(objects) + 1}",
                "type": stype,
                "pos": slot,
                "scale": 1.0,
                "color": col,
                "accent": biome["accent_color"],
            })
            used_types.append(stype)

    # Garantit au moins 4 structures riches pour un monde LEGO spectaculaire !
    defaults = [
        ("crystal_portal", biome["accent_color"]),
        ("neon_tower", biome["trim_color"]),
        ("rainbow_bridge", "#38BDF8"),
        ("giant_mushroom", biome["accent_color"]),
    ]
    for stype, col in defaults:
        if len(objects) >= 5:
            break
        if stype not in used_types:
            slot = _SLOTS[len(objects) % len(_SLOTS)]
            objects.append({
                "id": f"obj_{len(objects) + 1}",
                "type": stype,
                "pos": slot,
                "scale": 1.0,
                "color": col,
                "accent": biome["trim_color"],
            })
            used_types.append(stype)

    slug = re.sub(r"[^a-zA-Z0-9]+", "_", q)[:34].strip("_") or "monde_genie"
    world = {
        "ok": True,
        "version": "3.0",
        "backend": "hy_world_composer_local",
        "slug": f"{slug}_{int(time.time()) % 10000}",
        "title": f"Monde Génie : {cleaned[:52]}",
        "prompt": cleaned,
        "biome_id": biome_id,
        "biome_label": biome["label"],
        "time_of_day": time_of_day,
        "sky_top": biome["sky_top"],
        "sky_horizon": biome["sky_horizon"],
        "floor_color": biome["floor_color"],
        "accent_color": biome["accent_color"],
        "trim_color": biome["trim_color"],
        "objects": objects,
        "history": [f"Création : {cleaned}"],
    }

    WORLDS_DIR.mkdir(parents=True, exist_ok=True)
    wpath = WORLDS_DIR / f"{world['slug']}.json"
    wpath.write_text(json.dumps(world, indent=2, ensure_ascii=False), encoding="utf-8")
    world["world_path"] = str(wpath)
    return world


def edit_world_graph(world: Dict[str, Any], edit_prompt: str) -> Dict[str, Any]:
    """Module Compositeur inspiré *Hy-World 3* : édite un monde 3D en direct sans tout détruire !"""
    cleaned = edit_prompt.strip()
    if not cleaned:
        return {"ok": False, "error": "Commande d'édition vide"}
    safe, refusal = voice_bridge.check_child_safe(cleaned)
    if not safe:
        return {"ok": False, "blocked": True, "error": refusal}

    q = _norm(cleaned)
    w = json.loads(json.dumps(world))
    objs: List[Dict[str, Any]] = list(w.get("objects", []))
    changes: List[str] = []

    # 1. Suppression du dernier objet
    if any(k in q for k in ("supprime", "enleve", "retire", "efface")):
        if objs:
            removed = objs.pop()
            changes.append(f"Objet '{removed['type']}' retiré")

    # 2. Changement d'ambiance lumineuse (jour / nuit / coucher de soleil)
    if "nuit" in q or "sombre" in q:
        w["time_of_day"] = "night"
        w["sky_top"] = "#070B1A"
        w["sky_horizon"] = "#1E2A5E"
        changes.append("Ambiance passée en Nuit Cosmique")
    elif "jour" in q or "soleil" in q or "clair" in q:
        w["time_of_day"] = "day"
        w["sky_top"] = "#3B9EFF"
        w["sky_horizon"] = "#D6F0FF"
        changes.append("Ambiance passée en Plein Jour")

    # 3. Changement de biome sol si demandé explicitement
    for bid, bcfg in BIOME_PRESETS.items():
        if any(kw in q for kw in bcfg["keywords"]) and any(v in q for v in ("passe", "change", "transforme", "mets", "sol")):
            w["biome_id"] = bid
            w["biome_label"] = bcfg["label"]
            w["floor_color"] = bcfg["floor_color"]
            w["accent_color"] = bcfg["accent_color"]
            changes.append(f"Biome transformé en {bcfg['label']}")
            break

    # 4. Ajout / remplacement de structures 3D
    if not any(k in q for k in ("supprime", "enleve", "retire", "efface")):
        for keywords, stype, col in STRUCTURE_KEYWORDS:
            if any(kw in q for kw in keywords):
                slot = _SLOTS[len(objs) % len(_SLOTS)]
                # Décalage léger si le slot est déjà pris
                if len(objs) >= len(_SLOTS):
                    slot = [slot[0] * 0.75, 0.0, slot[2] + 3.0]
                objs.append({
                    "id": f"obj_{len(objs) + 1}",
                    "type": stype,
                    "pos": slot,
                    "scale": 1.15 if "geant" in q or "grand" in q else 1.0,
                    "color": col,
                    "accent": w.get("accent_color", "#00F0FF"),
                })
                changes.append(f"Ajout de '{stype}'")

    if not changes:
        changes.append("Décor enrichi avec un cristal d'énergie")
        slot = _SLOTS[len(objs) % len(_SLOTS)]
        objs.append({
            "id": f"obj_{len(objs) + 1}",
            "type": "crystal_portal",
            "pos": slot,
            "scale": 1.0,
            "color": w.get("accent_color", "#00F0FF"),
            "accent": w.get("trim_color", "#FFD43B"),
        })

    w["objects"] = objs
    hist = list(w.get("history", []))
    hist.append(f"Édition : {cleaned} ({', '.join(changes)})")
    w["history"] = hist[-12:]
    w["last_edit_summary"] = " · ".join(changes)
    w["ok"] = True
    return w


def export_genie_seed_pack(source_image_path: Path, prompt: str, slug: str = "lego_world_seed") -> Dict[str, Any]:
    """Prépare un pack Image-to-World Seed prêt pour LingBot-World 2.0 (Reactor) & Matrix-Game 4.0."""
    if not source_image_path.is_file():
        return {"ok": False, "error": f"Image source introuvable : {source_image_path}"}

    out_dir = SEEDS_DIR / slug
    out_dir.mkdir(parents=True, exist_ok=True)
    im = Image.open(source_image_path).convert("RGB")

    # 1. Seed 1280x720 (LingBot-World 2.0 / Reactor)
    im_lingbot = im.resize((1280, 720), Image.Resampling.LANCZOS)
    p_lingbot = out_dir / "seed_lingbot_1280x720.png"
    im_lingbot.save(p_lingbot)

    # 2. Seed 864x480 (Matrix-Game 4.0 natif)
    im_matrix = im.resize((864, 480), Image.Resampling.LANCZOS)
    p_matrix = out_dir / "seed_matrix_game_864x480.png"
    im_matrix.save(p_matrix)

    # 3. Prompt & Guide de test prêt à copier-coller
    guide = (
        f"=== BrickTales Studio v3.0 — Pack Image-to-World Seed ===\n"
        f"Prompt enfant : {prompt}\n\n"
        f"1) TEST IMMEDIAT DANS LE NAVIGATEUR (LingBot-World 2.0 sur Reactor, 0 VRAM locale) :\n"
        f"   - Ouvre https://www.reactor.inc/lingbot-world-2\n"
        f"   - Glisse l'image : {p_lingbot.name}\n"
        f"   - Prompt recommande : Stylized glossy ABS plastic LEGO brick 3D world, sharp studs, vibrant colors, {prompt}\n\n"
        f"2) TEST MATRIX-GAME 4.0 (Skywork AI, Apache-2.0, GPU >= 16-24 Go) :\n"
        f"   - Image de depart native 864x480 : {p_matrix.name}\n\n"
        f"3) SCENE 3D EDITABLE HY-WORLD 2.0 / 3 :\n"
        f"   - Exporte le maillage .glb depuis HY-World 2.0 puis depose-le dans assets/custom_glb/\n"
        f"   - Clique 'Importer .GLB (HY-World)' dans GenieWorld.tscn !\n"
    )
    p_txt = out_dir / "README_SEED.txt"
    p_txt.write_text(guide, encoding="utf-8")

    return {
        "ok": True,
        "seed_dir": str(out_dir),
        "lingbot_png": str(p_lingbot),
        "matrix_png": str(p_matrix),
        "guide_txt": str(p_txt),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="BrickTales Studio v3.0 — Genie World Bridge")
    parser.add_argument("--prompt", type=str, help="Génère un World Graph JSON depuis un prompt")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        w = generate_world_graph("Une cité sous-marine de corail avec un volcan doré et un pont arc-en-ciel")
        assert w["ok"] and w["biome_id"] == "sous_marin" and len(w["objects"]) >= 4
        w2 = edit_world_graph(w, "Ajoute un château géant et mets la nuit cosmique !")
        assert w2["ok"] and w2["time_of_day"] == "night" and len(w2["objects"]) > len(w["objects"])
        print(
            f"[GENIE-SELFTEST] OK : biome={w['biome_id']}, objs={len(w['objects'])} -> après édition={len(w2['objects'])} "
            f"({w2['last_edit_summary']})"
        )
        return 0

    if args.prompt:
        print(json.dumps(generate_world_graph(args.prompt), indent=2, ensure_ascii=False))
        return 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
