# Roadmap — BrickTales Studio

Projet open-source (licence MIT) père-fils pour créer des **jeux 3D en briques haute qualité** et un **studio de courts-métrages interactifs pilotés à la voix**, construit sur **Godot 4.7.1 Forward+** et réutilisant l'écosystème `xaviercallens/*`.

> **Note PI :** Projet indépendant, non affilié ni approuvé par The LEGO Group ni par Disney/Lucasfilm. Tout le contenu publié sur GitHub utilise un univers spatial original (*La Galaxie des Briques*) et des assets libres (MIT / CC0 / CC BY 4.0 LDraw). Les modèles familiaux privés restent strictement en local dans `assets/private_family/` (ignoré par Git).

---

## Vue d'ensemble des 6 Étapes

```mermaid
flowchart LR
    E1["Étape 1\nPersonnages & Scènes Briques\nDémo Combat 3 min"] --> E2["Étape 2\nVoix FR & Conteur IA\nlia_speaking + Ollama/Gemini"]
    E2 --> E3["Étape 3\nAddons Oasis + Fonderie GLB\nContrôle Manette USB"]
    E3 --> E4["Étape 4\nConsignes Vocales Live\naux Personnages 3D"]
    E4 --> E5["Étape 5\nRéalité Virtuelle / Mixte\nMeta Quest 3S (OpenXR)"]
    E5 --> E6["Étape 6\nStudio Court-Métrage Vocal\nMontage + Export MP4"]
```

---

## Détail des Jalons

### Étape 1 — Personnages & Scènes en Briques + Mouvements Clés & Démo Combat 3 Minutes *(LIVRÉE — v0.3.0)*
- **Objectif :** Obtenir un rendu plastique ABS verni de haute qualité (Clearcoat, micro-grain, sabres LED polycarbonate translucide, reflets SSR sur sol sombre, portail violet) avec de vraies pièces LDraw articulées, des transitions fluides et une QA vidéo 10 FPS.
- **Livrables :**
  - **27 artefacts 3D officiels LDraw (CC BY 4.0)** compilés (`tools/ldraw_compiler.py`) : minifigurines articulées aux pivots officiels (`973p5b`, `973p6a`, `3626bp05`, `3626bp09`, `3815`–`3820`, `40233`, `2446`/`2447`, `23306`, `30374`), droïde astromécano (`30367b`/`30361a`/`17486`), briques, pentes, caisses `30150`, cristal `30385` et tenons `6141`.
  - **Physique Jolt Physics + Transitions du 2e ordre** (`spring_dynamics.gd` + `motion_catalog.json` + `action_library.gd`) : Cross-Fade Smoothstep + ressorts-amortisseurs par articulation, **Coup Laser Diagonal 120° Rentrant** (Haut-Droite → Bas-Gauche) avec traînée plasma progressive, **Grands Double-Sauts Jedi (2,85 m)** et **Pouvoir de la Force** (`force_throwable.gd` : saisir et jeter des objets LEGO en `RigidBody3D`).
  - **Arène Hangar Spatial sombre & lumineuse** (`duel_arena.gd`) inspirée *Light My Bricks* + **Démo chorégraphiée de 3 minutes (180 s)** en 5 actes + mode jeu interactif (`G` / manette USB).
  - **Studio QA Vidéo & Analyse 10 FPS** (`CaptureMotionQA.tscn` + `tools/build_qa_videos.py` + `lancer_qa_videos.cmd`) générant 4 vidéos MP4 H.264 et leurs planches chronologiques à 10 images/s.

### Étape 2 — Voix Françaises Multi-Personnages & Conteur IA
- **Réutilisation directe :**
  - `xaviercallens/liaspeaking` (`D:\AssistantVocal\lia_speaking`) : `core/filters.py` (filtrage enfant + mode nuit), `core/tts_hybrid_v5.py`, `core/google_tts.py` (`GOOGLE_TTS_API_KEY`), `core/_tts_edge.py` (`fr-FR-EloiseNeural`, `fr-FR-DeniseNeural`), `core/llm_engine_unified.py` (`MISTRAL_API_KEY` + Ollama).
  - `xaviercallens/SocrateAI-Scientific-Robotics` (`control_center/lia_voice.py`) : bascule propre **AUTO (Gemini API + Ollama local `127.0.0.1:11434`)** et routeur déterministe instantané.
- **Livrables :**
  - Serveur local Python `story_engine/voice_director_server.py` (FastAPI/HTTP) qui synthétise les répliques en `.wav`/`.mp3` avec **une voix française distincte par personnage** (+ effet vocodeur/pitch droïde pour BRIK-2).
  - Lecture audio synchronisée dans Godot 4.7 (animation bouche/tête sur l'amplitude audio).

### Étape 3 — Addons `Oasis`, Fonderie `.glb` (LDraw/Blender) & Prise de Contrôle Manette USB
- **Réutilisation directe :**
  - `xaviercallens/ReadyPlayerTogether` (`D:\xdev\Oasis`) : `addons/phantom_camera` (caméras cinéma fluides), `addons/third_person_controller`, `scripts/tools/oasis_asset_manager.gd`.
  - Dépôts open-source LDraw : `pybricks/ldraw` (CC BY 4.0), `TobyLobster/ImportLDraw`, `ScanMountGoat/ldr_tools_blender`, `BlenderBricks/EpicFigRig`.
- **Livrables :**
  - **Scène jouable à la manette / télécommande USB** (stick gauche = déplacement, stick droit = caméra, bouton A = saut, X/RB = coup de sabre, B = esquive, Y = changer de personnage ; clavier/souris en secours).
  - **Fonderie `.glb` (`brick_asset_foundry.gd`)** : import par lot de modèles LDraw/Blender avec application automatique du shader ABS verni et génération de collisions + destruction en briques.
  - Mini-jeu co-op local 2 joueurs (manette USB + clavier ou 2 manettes USB).

### Étape 4 — Consignes Vocales en Direct aux Personnages
- **Réutilisation directe :**
  - `Oasis/Server_AI/transcription_service.py` (`faster-whisper` CUDA INT8 FR, ~0,5 Go VRAM) et `liaspeaking/core/speech_to_text_v2.py`.
  - `Oasis/Server_AI/npc_bipartite_brain.py` (Cerveau LLM → directives JSON temps réel).
- **Livrables :**
  - Bouton *Push-to-Talk* (sur la manette USB ou touche `V`) : l'enfant parle au micro (*« Léo, saute sur le pont et fais une passe d'armes avec Zara ! »*).
  - Le filtre enfant `liaspeaking` valide la consigne, Ollama/Gemini génère les actions JSON structurées, les personnages exécutent la chorégraphie en 3D et répondent à voix haute en français.

### Étape 5 — Version Réalité Virtuelle & Réalité Mixte (Meta Quest 3S)
- **Réutilisation directe :**
  - `xaviercallens/OpenGrimdark-XR`, `xaviercallens/godot-xr-tools`, `xaviercallens/godot_openxr_vendors`, `xaviercallens/MR-Godot-Template`, `xaviercallens/tabletop-club`.
- **Livrables :**
  - **Mode Table Diorama (Réalité Mixte Passthrough)** : poser la scène en briques à l'échelle jouet sur la vraie table du salon et déplacer les figurines à la main.
  - **Mode Immersion Minifig (VR)** : entrer à taille réelle dans le décor en briques avec sabre plasma en main !
  - Respect du verrou GPU partagé RTX 2070 pour PCVR et preset APK autonome Quest 3S.

### Étape 6 — Studio de Court-Métrage Vocal (« BrickTales Movie Maker »)
- **Réutilisation directe :**
  - `xaviercallens/SocrateAI-Flow-Studio` (Kids Mode FR, Lip-Sync & transitions caméra), `D:\xdev\BitDrumBox` (bruitages/musiques originales libres), Godot `--write-movie` + option rendu Blender Cycles OptiX.
- **Livrables :**
  - Interface de montage simple pour enfant : dicter à la voix les personnages, les décors en briques et l'histoire en plusieurs scènes.
  - Génération automatique du storyboard multi-scènes (plans, caméras `PhantomCamera`, voix FR, bruitages sabres/briques, musique).
  - Prévisualisation temps réel, réorganisation des scènes par glisser-déposer et **export en film MP4** partageable en famille !
