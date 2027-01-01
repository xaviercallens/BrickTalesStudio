# BrickTales Studio

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7.1%20Forward%2B-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Projet open-source père-fils pour créer des **jeux 3D en briques haute qualité** et un **studio de courts-métrages interactifs pilotés à la voix**, construit sur **Godot 4.7.1 Forward+** et connecté à l'écosystème IA & XR `xaviercallens/*`.

> **Note Propriété Intellectuelle :** Projet indépendant (licence MIT), non affilié ni approuvé par The LEGO Group ni par Disney/Lucasfilm. Tout le contenu publié dans ce dépôt utilise des créations originales et des assets ouverts (MIT / CC0 / CC BY 4.0 LDraw). Voir [docs/RIGHTS_AND_LICENSES.md](docs/RIGHTS_AND_LICENSES.md).

---

## Étape 1 prête à lancer : Démo Combat 3 Minutes (2 Personnages en Briques)

Double-cliquez sur **`lancer_demo_combat_3min.cmd`** (ou lancez avec Godot 4.7.1) :

```powershell
& "d:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe" --path "d:\xdev\BrickTalesStudio\godot_project" scenes/DuelDemo.tscn
```

Ce que contient la démo :
- **Personnages en briques articulés (vraies pièces LDraw CC BY 4.0)** (`godot_project/scripts/brick_character.gd`) : **Léo le Chevalier** (sabre LED polycarbonate bleu électrique), **Capitaine Zara** (casque + visière, cape articulée, sabre rouge profond) et **BRIK-2 le Droïde** (astromécano LDraw).
- **Physique & Transitions fluides** : moteur **Jolt Physics** natif Godot 4.7 + solveur de **dynamique du 2e ordre (ressorts-amortisseurs)** + **Coup Laser Diagonal 120° Rentrant** (Haut-Droite → Bas-Gauche) avec traînée plasma progressive, **Grands Double-Sauts Jedi** et **Pouvoir de la Force** (saisir & jeter des caisses/briques LEGO en `RigidBody3D`).
- **Arène Hangar Spatial sombre & lumineuse** (`duel_arena.gd`) : pont obsidienne brillant avec reflets (SSR), portail violet lumineux, néons réacteur ambre, 6 objets manipulables par la Force et tenons à collecter.
- **Chorégraphie complète de 3:00 exactes (180 s)** en 5 actes (`story_engine/examples/duel_3min.json`) avec sous-titres FR, minuterie `00:00 / 03:00` et mode jeu interactif (`G` / manette USB).
- **QA Vidéo & Analyse 10 FPS** (`lancer_qa_videos.cmd`) : génère automatiquement 4 courtes vidéos MP4 H.264 des mouvements clés et leurs planches chronologiques à **10 images/seconde** (`renders/qa_videos/`).

---

## Feuille de Route (6 Étapes)

Voir les détails complets dans [docs/ROADMAP.md](docs/ROADMAP.md) et [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) :

1. **Étape 1 *(livrée)* :** Personnages articulés & scènes en briques + **Démo Combat 3 minutes** (2 duellistes + droïde + caisses destructibles).
2. **Étape 2 :** Voix françaises multi-personnages & Conteur IA via [`xaviercallens/liaspeaking`](https://github.com/xaviercallens/liaspeaking) + [`SocrateAI-Scientific-Robotics`](https://github.com/xaviercallens/SocrateAI-Scientific-Robotics) (**Ollama local + Gemini + Mistral + Google TTS / Edge TTS** + filtrage enfant).
3. **Étape 3 :** Réutilisation des addons [`ReadyPlayerTogether` (`Oasis`)](https://github.com/xaviercallens/ReadyPlayerTogether) (`phantom_camera`, `third_person_controller`) + **Fonderie `.glb` (LDraw/Blender)** + **mode jeu jouable complet à la manette USB**.
4. **Étape 4 :** **Consignes vocales en direct** aux personnages 3D (`faster-whisper` FR + LLM → actions temps réel + réponses vocales).
5. **Étape 5 :** **Version Réalité Virtuelle & Réalité Mixte (Meta Quest 3S)** via [`OpenGrimdark-XR`](https://github.com/xaviercallens/OpenGrimdark-XR) (`godot-xr-tools`, `godot_openxr_vendors`, `tabletop-club`).
6. **Étape 6 :** **Studio de Court-Métrage Vocal** pour organiser et exporter un petit film complet (Godot `--write-movie`, [`SocrateAI-Flow-Studio`](https://github.com/xaviercallens/SocrateAI-Flow-Studio), bruitages `BitDrumBox`, rendu Cycles optionnel).

---

## Documentation & Outils

- [docs/ROADMAP.md](docs/ROADMAP.md) — Feuille de route complète des 6 étapes.
- [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) — Architecture détaillée et réutilisation des repos `xaviercallens/*`.
- [docs/LOCAL_MACHINE_AUDIT.md](docs/LOCAL_MACHINE_AUDIT.md) — Audit matériel RTX 2070, Ollama, Godot 4.7.1 et repos locaux.
- [docs/RESEARCH_AND_REPOS.md](docs/RESEARCH_AND_REPOS.md) — Meilleurs repos open-source LDraw, Blender, rigging et moteurs 3D.
- [docs/RIGHTS_AND_LICENSES.md](docs/RIGHTS_AND_LICENSES.md) — Guide des licences et propriété intellectuelle.
- [scripts/setup_repos.ps1](scripts/setup_repos.ps1) — Clonage des dépôts open-source LDraw (`pybricks/ldraw`, `ImportLDraw`, `ldr_tools_blender`, `EpicFigRig`).

## Vérification rapide

```powershell
python story_engine/director.py story_engine/examples/duel_3min.json
& "d:\xdev\GODOT\Godot_v4.7.1-stable_win64_console.exe" --headless --path "d:\xdev\BrickTalesStudio\godot_project" --quit-after 3
```
