# Roadmap — BrickTales Studio

Projet open-source (licence MIT) père-fils pour créer des **jeux 3D en briques haute qualité** et un **studio de courts-métrages interactifs pilotés à la voix**, construit sur **Godot 4.7.1 Forward+** et réutilisant l'écosystème `xaviercallens/*`.

> **Note PI :** Projet indépendant, non affilié ni approuvé par The LEGO Group ni par Disney/Lucasfilm. Tout le contenu publié sur GitHub utilise un univers spatial original (*La Galaxie des Briques*) et des assets libres (MIT / CC0 / CC BY 4.0 LDraw). Les modèles familiaux privés restent strictement en local dans `assets/private_family/` (ignoré par Git).

---

## Vue d'ensemble des 6 Étapes

```mermaid
flowchart LR
    E1["Étape 1 (v0.3-v0.4)\nPersonnages & Scènes Briques\nJolt Physics + QA Vidéo 10 FPS"] --> E2["Étape 2 (v0.5)\nVoix FR & Conteur IA\nlia_speaking + Ollama/Gemini"]
    E2 --> E3["Étape 3a\nAddons Oasis + Fonderie GLB\nContrôle Manette USB"]
    E3 --> E3B["Étape 3b\nSkeleton3D (IK/SpringBone)\n& Cerveau WebSocket EB-JEPA"]
    E3B --> E4["Étape 4\nConsignes Vocales Live\naux Personnages 3D"]
    E4 --> E5["Étape 5\nRéalité Virtuelle / Mixte\nQuest 3S (OpenXR) + ONNX"]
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

### Étape 3a — Addons `Oasis`, Fonderie `.glb` (LDraw/Blender) & Prise de Contrôle Manette USB
- **Réutilisation directe :**
  - `xaviercallens/ReadyPlayerTogether` (`D:\xdev\Oasis`) : `addons/phantom_camera` (caméras cinéma fluides), `addons/third_person_controller`, `scripts/tools/oasis_asset_manager.gd`.
  - Dépôts open-source LDraw : `pybricks/ldraw` (CC BY 4.0), `TobyLobster/ImportLDraw`, `ScanMountGoat/ldr_tools_blender`, `BlenderBricks/EpicFigRig`.
- **Livrables :**
  - **Scène jouable à la manette / télécommande USB** (stick gauche = déplacement, stick droit = caméra, bouton A = grand double-saut, X/RB = coup laser 120°, LB = Force saisir/jeter, B = esquive, Y = changer de personnage ; clavier/souris en secours).
  - **Fonderie `.glb` (`brick_asset_foundry.gd`)** : import par lot de modèles LDraw/Blender avec application automatique du shader ABS verni et génération de collisions + destruction en briques.
  - Mini-jeu co-op local 2 joueurs (manette USB + clavier ou 2 manettes USB).

### Étape 3b — Physique `Skeleton3D` (IK / SpringBone) & Cerveau Autonome `EB-JEPA` *(LIVRÉE — v0.10.0)*
- **Réutilisation directe :**
  - `xaviercallens/SocrateAI-Scientific-Robotics` (`simulation/jepa_sim/guidage_autonome.py`, modèle **EB-JEPA `run_s1`** sur RTX 2070 : `43,7 MiB VRAM`, `8,8 ms/pas`, bouclier 3 faisceaux anti-collision).
  - `xaviercallens/HiveMind` (`HiveMind-wt-jepa`, LLM-JEPA pour traduire des consignes en sous-buts latents).
- **Livrables :**
  - **Upgrade `BrickCharacter` vers un vrai `Skeleton3D` Godot 4.7 + Jolt Physics** :
    - `SpringBoneSimulator3D` pour la cape de Zara et les accessoires secondaires.
    - `SkeletonIK3D` pour les parades de sabre adaptatives (`block`/`clash_lock`), le ciblage de la main de la Force et le placage des pieds sur les marches en briques.
    - Réaction physique hybride (`PhysicalBoneSimulator3D` / impulsion Jolt) déclenchée sur impact d'objet lancé par la Force.
  - **Pont WebSocket léger (`story_engine/jepa_bridge.py` ↔ `godot_project/scripts/jepa_npc_client.gd`)** : pilote **Capitaine Zara** (adversaire tactique autonome) et **BRIK-2** (compagnon autonome) dans une arène multi-salles avec visualisation pédagogique optionnelle des trajectoires latentes prédites (`J`), + **repli heuristique pur GDScript** si Python/PyTorch n'est pas lancé (dépôt public 100 % jouable sans installation lourde).
  - *Note :* l'**export ONNX embarqué** est réservé à l'Étape 5 (packaging autonome tout public & Meta Quest 3S).

### Étape 4 — Consignes Vocales en Direct aux Personnages *(LIVRÉE — v0.11.0)*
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

### Étape 6 — Studio de Court-Métrage Vocal (« BrickTales Movie Maker ») *(LIVRÉE — v1.0.0)*
- **Réutilisation directe :**
  - `xaviercallens/SocrateAI-Flow-Studio` (Kids Mode FR, Lip-Sync & transitions caméra), `D:\xdev\BitDrumBox` (bruitages/musiques originales libres), Godot `--write-movie` + option rendu Blender Cycles OptiX.
- **Livrables :**
  - Interface de montage simple pour enfant : dicter à la voix les personnages, les décors en briques et l'histoire en plusieurs scènes.
  - Génération automatique du storyboard multi-scènes (plans, caméras `PhantomCamera`, voix FR, bruitages sabres/briques, musique).
  - Prévisualisation temps réel, réorganisation des scènes par glisser-déposer et **export en film MP4** partageable en famille !

### Version 2.0 — 11 Escape Games Coopératifs en Duo *(LIVRÉE — v2.0.0)*
- **Objectif :** Transformer chacune des 11 grandes scènes (dont la nouvelle salle **Q.G. Agent Secret & Coffre-Fort Laser**) en véritable **Escape Game coopératif** où l'enfant choisit ses **2 personnages** : il contrôle le leader pendant que son compagnon le suit automatiquement (`Tab` pour changer de héros, `C` pour l'ordre « Reste ici ! / Suis-moi ! », ou Co-op 2 manettes USB).
- **Livrables :**
  - **11 missions thématiques** (`story_engine/catalog/escape_missions_11.json`) : *Agent Secret (bombe & lasers)*, *Galaxie (prisonnier BRIK-2 à libérer)*, *Pirates (coffre au trésor)*, *Ingénieurs (fusée en surchauffe)*, *Monde Cubique*, *Super-Héros*, *Super Génial*, *Château Médiéval*, *Temple Jungle*, *Base Polaire*, *Circuit Turbo*.
  - **Moteur d'énigmes 3D physique** (`godot_project/scripts/escape_room_engine.gd`) : 2 dalles de pression coopératives + barrière laser Jolt + 3 bornes de code couleur séquence + clé collectible + 3 objectifs finaux animés (`bomb`, `prisoner`, `treasure`) + compte à rebours et indices vocaux FR HD.

### Version 3.0 — BrickTales « Genie World » (World Models Open-Source Hybrides) *(FONDATION LIVRÉE — v3.0.0)*
- **Architecture complète :** voir [docs/ARCHITECTURE_V3_GENIE_WORLD.md](docs/ARCHITECTURE_V3_GENIE_WORLD.md) (comparatif **HY-World 2.0/3**, **Matrix-Game 4.0**, **LingBot-World 2.0**, **NVIDIA Cosmos 3** & matrice RTX 2070 8 Go / T4 / RTX 5080).
- **Livrables `v3.0.0` :**
  - **Compositeur Sémantique de Mondes 3D Infinis** (`world_genie/genie_world_bridge.py` + `GenieWorld.tscn`) inspiré *Hy-World 3* : génération et édition vocale incrémentale de mondes LEGO 3D persistants avec physique Jolt.
  - **Import `.glb` HY-World 2.0** via `OasisBrickFoundry` (collisions Jolt + shader ABS verni).
  - **Exporteur de Packs Image-to-World Seed** (`1280×720` LingBot-World 2.0 / Reactor & `864×480` Matrix-Game 4.0).
- **Jalons suivants :** `v3.2` Brickifier 3DGS/Mesh HY-World → LDraw & Streaming WebSocket Matrix-Game 4.0 + *GameWorld Score* · `v3.3` VR Quest 3S hybride.

### Version 3.1 — Voie C : Pont Physique Unifié `EB-JEPA → NVIDIA Cosmos 3 Edge` *(LIVRÉE — v3.1.0)*
- **Documentation complète :** [docs/COSMOS3_EDGE_BRIDGE.md](COSMOS3_EDGE_BRIDGE.md).
- **Livrables `v3.1.0` :**
  - **Planificateur physique 3D Edge 8 Go (`sm_75`)** (`world_genie/cosmos_edge_planner.py`) : sonde `nvidia-smi` (`bf16_supported=false`, plancher VRAM `1 536 MiB`, budget `<= 4 800 MiB`), prédiction balistique 3D des projectiles Force (`hazards`), esquive sautée parabolique (`jump_flip`), barrière laser `escape_coop`.
  - **Exportateur ONNX léger** (`world_genie/export_cosmos_edge_onnx.py`) : politique neurale `CosmosEdgePolicyNet` vérifiée via `onnxruntime` (`renders/models/cosmos_edge_policy.onnx`, hors Git).
  - **Backends WebSocket interchangeables à chaud** (`story_engine/jepa_bridge.py` ↔ `jepa_npc_client.gd`, touche **`K`** en arène) : `cosmos-3-edge-physics` ↔ `cosmos-3-edge-onnx` ↔ `cosmos-3-edge-http` (`COSMOS_EDGE_URL`) ↔ `eb-jepa-run_s1` ↔ `eb-jepa-mpc-lite`.
