# Architecture v3.0 — BrickTales « Genie World » (Mondes 3D Génératifs & Interactifs)

Ce document définit les **conseils d'architecture**, le **comparatif technique honnête sur notre matériel réel** et la **fondation logicielle de la Release 3 (`v3.0.0`)** pour intégrer les *World Models* open-source (**HY-World 2.0 / 3**, **Matrix-Game 4.0**, **LingBot-World 2.0**, **NVIDIA Cosmos 3**) dans **BrickTales Studio**.

---

## 1. Verdict Architectural pour un Jeu LEGO (Godot 4.7 + Jolt + RTX 2070 + Quest 3S)

> **Règle d'or :** Un pur modèle de génération vidéo autorégressive (*type Genie / Matrix-Game 4.0 / LingBot-World*) crée une **illusion magique** mais **déforme les angles droits, fait fondre les tenons LEGO et ne fournit aucune collision physique Jolt déterministe ni rendu stéréo 90 Hz pour le Meta Quest 3S**.
> À l'inverse, un moteur 3D pur (*Godot + LDraw*) est géométriquement parfait mais limité aux décors programmés à l'avance.

### La Solution Gagnante : Architecture Hybride « Neuro-Symbolique 3D » à 2 Voies

```mermaid
flowchart TD
    CHILD["Idée vocale ou image de l'enfant\n(Micro FR / Texte / Capture Godot)"] --> ROUTER["Genie World Router\nworld_genie/genie_world_bridge.py"]

    ROUTER -->|"Voie A (Recommandée Jeu, Escape & VR)"| A1["1. Graphe de Monde Sémantique\n(Compositeur style Hy-World 3)"]
    A1 --> A2["2a. Générateur Procédural LEGO\n(Local RTX 2070 / CPU : 0 Go VRAM extra)"]
    A1 --> A3["2b. Import Maillage / 3DGS\n(HY-World 2.0 / 3 -> .GLB / .PLY)"]
    A2 --> GODOT["Godot 4.7 Forward+ + Jolt Physics\nShader ABS LDraw + Escape Games + Quest 3S"]
    A3 --> FOUNDRY["OasisBrickFoundry\nCollisions Jolt + Shader ABS verni"]
    FOUNDRY --> GODOT

    ROUTER -->|"Voie B (Mode 'Portail Rêve' Vidéo)"| B1["Export Image Seed LEGO\n864x480 (Matrix-Game) & 1280x720 (LingBot)"]
    B1 --> B2["LingBot-World 2.0 (Reactor Cloud)\nou Matrix-Game 4.0 (Serveur GPU distant)"]
    B2 -->|"Stream Vidéo piloté ZQSD/Manette"| VIEWER["Mode Portail Interactif\n+ Benchmark GameWorld Score"]

    GODOT <-->|"Physique / IA Autonome"| JEPA["EB-JEPA (run_s1) & futur\nNVIDIA Cosmos 3 Edge"]
```

### Pourquoi c'est la meilleure architecture pour vous et votre fils
1. **Voie A — Monde 3D Persistant & Éditable (Cœur du jeu, Escape Games & VR Quest 3S) :**
   - **Modèle de référence : `HY-World 2.0` / `Hy-World 3` (Tencent Hunyuan)** + notre **Compositeur Sémantique LEGO local (`world_genie/genie_world_bridge.py`)**.
   - **Avantages décisifs :**
     - Géométrie **100 % rigide et persistante** (les briques et tenons ne fondent jamais quand on tourne la tête).
     - **Vraies collisions Jolt Physics**, sauts, pouvoir de la Force, Escape Games (lasers, dalles coop, coffres) et **VR stéréoscopique 72/90 Hz** sur Meta Quest 3S.
     - **Module Compositeur (inspiré *Hy-World 3*) :** l'enfant peut dire *« Ajoute un volcan de lave à gauche »*, *« Mets la nuit cosmique »* ou *« Ajoute un château de glace »* et le monde 3D se modifie **en direct** sans tout recalculer !
     - Compatible dès aujourd'hui avec tout maillage `.glb` exporté depuis **HY-World 2.0** grâce à notre fonderie `godot_project/scripts/oasis_brick_foundry.gd` (auto-échelle + trimesh Jolt + shader ABS verni).
2. **Voie B — Mode « Portail Rêve / Image-to-World » (Exploration Vidéo Magique) :**
   - **Modèles de référence : `Matrix-Game 4.0` (Skywork AI, Apache-2.0)** & **`LingBot-World 2.0` (Robbyant / Reactor)**.
   - **Rôle idéal :** BrickTales Studio sert de **générateur d'images de départ (*Seed*) LEGO ultra-propres** (`864×480` pour Matrix-Game 4.0 et `1280×720` pour LingBot-World 2.0 / Reactor) depuis n'importe laquelle de nos 11 scènes + 100 héros, ou streame un serveur GPU distant (RTX 4090/5080 ou cloud) piloté directement au clavier/manette !
3. **Voie C — Physique & Cerveaux PNJ (`EB-JEPA` → `NVIDIA Cosmos 3 Edge`) :**
   - Complète directement notre pont WebSocket **`story_engine/jepa_bridge.py`** (`v0.10.0`) : les modèles vidéo-monde génèrent le décor, tandis que JEPA / Cosmos 3 Edge planifient les actions et prédisent la physique des agents autonomes.

---

## 2. Matrice Matérielle Honnête (RTX 2070 8 Go vs T4 16 Go vs RTX 5080 / Cloud)

Notre machine locale (`XAVGAMSRV`) possède une **NVIDIA RTX 2070 (8 GiB VRAM, architecture Turing `sm_75`, FP16 uniquement — `bf16` non supporté nativement)**.

| Piste Open-Source | Licence | VRAM requise | RTX 2070 (8 Go `sm_75`) | GCP Tesla T4 (16 Go) | RTX 5080 / Cloud (24 Go+) | Usage recommandé dans BrickTales v3 |
| :--- | :---: | :---: | :---: | :---: | :---: | :--- |
| **BrickTales Composer 3D** *(inclus v3.0)* | MIT | **0 Go** (Godot) | **60+ FPS natif** | 60+ FPS | 120 FPS | **Défaut local immédiat** : mondes LEGO infinis éditables à la voix + Jolt + VR |
| **HY-World 2.0 / 3** *(Tencent Hunyuan)* | Communautaire | 12–24 Go (gen) / **0 Go (import)** | **Import `.glb` natif 60 FPS** *(génération hors-ligne/cloud)* | Génération possible (quantifiée / lente) | Génération rapide + 3DGS | **Meilleur générateur de décors 3D éditables** importés via `OasisBrickFoundry` |
| **Matrix-Game 4.0** *(Skywork AI)* | Apache-2.0 | 16–24 Go (`bf16`/FP8) | Trop lourd en local (`sm_75` sans `bf16`) | Inférence lente (batch) | **Temps réel (jusqu'à 67 FPS 864×480)** | **Client WebSocket distant** + export Seed `864×480` + benchmark *GameWorld Score* |
| **LingBot-World 1 / 2.0** *(Robbyant)* | Apache-2.0 / CC BY-NC-SA | 24–48 Go (MoE 28B) | **Test immédiat via Reactor Web** *(0 Go VRAM !)* | Trop lourd | Cloud / Multi-GPU (16 FPS 720p) | **Test Image-to-World immédiat** avec nos Seeds `1280×720` exportés en 1 clic ! |
| **NVIDIA Cosmos 3 (Edge)** | OpenMDW 1.1 | 8–16 Go (Edge) | **Compatible version Edge quantifiée** | Compatible | Temps réel | **Évolution de `jepa_bridge.py`** pour la simulation physique & agents autonomes |

---

## 3. Comment Tester un Rendu LEGO dans LingBot-World 2.0 & HY-World 2.0 Dès Aujourd'hui

### Test 1 — Image-to-World LEGO dans le navigateur (LingBot-World 2.0 sur Reactor, 0 installation !)
1. Lance **`LANCER_BRICKTALES.cmd`** → choisis **`Genie World v3`** (ou appuie sur **`W`** dans la Galerie).
2. Dicte ou crée ton monde LEGO (ou choisis une des 11 scènes + tes 2 héros), puis clique sur **`Exporter Seed (S)`**.
3. BrickTales génère automatiquement dans `renders/genie_seeds/<nom>/` :
   - `seed_1280x720.png` *(format natif 16:9 pour **LingBot-World 2.0 / Reactor**)*
   - `seed_864x480.png` *(format natif pour **Matrix-Game 4.0**)*
   - `seed_prompt.txt` *(prompt de style briques ABS optimisé pour éviter la déformation des tenons)*
4. Ouvre [Reactor — LingBot-World 2.0](https://www.reactor.inc/lingbot-world-2), glisse `seed_1280x720.png`, et explore ton monde LEGO en direct au clavier !

### Test 2 — Scène 3D Persistante & Éditable (HY-World 2.0 → Godot 4.7 + Jolt)
1. Génère un décor en briques avec [HY-World 2.0](https://github.com/Tencent-Hunyuan/HY-World-2.0) (sur GPU 24 Go / Colab / Cloud) et exporte le maillage en **`.glb`**.
2. Copie ce `.glb` dans **`assets/custom_glb/`** (dossier déjà prêt et ignoré par Git).
3. Dans **`GenieWorld.tscn`**, clique sur **`Importer .GLB (HY-World)`** : `OasisBrickFoundry` l'importe en asynchrone, applique automatiquement des **collisions Jolt Physics** et le **shader plastique ABS verni**, et tes personnages LEGO peuvent sauter, utiliser la Force et jouer dedans !

---

## 4. Feuille de Route Release 3 (`v3.0` → `v3.3`)

- [x] **`v3.0.0` (Fondation Genie World — livrée maintenant) :**
  - Document d'architecture & matrice matérielle (`docs/ARCHITECTURE_V3_GENIE_WORLD.md`).
  - **Compositeur Sémantique de Mondes Infinis** (`world_genie/genie_world_bridge.py`) inspiré *Hy-World 3* : crée n'importe quel monde LEGO 3D depuis un prompt français ET l'édite en direct à la voix/texte (`ajoute un volcan`, `mets la nuit`, `ajoute un pont arc-en-ciel`, `ajoute un château de glace`, `supprime le dernier`).
  - **Scène 3D Interactive `GenieWorld.tscn`** : génération + édition live + exploration avec Léo & Zara + import `.glb` HY-World 2.0 + export en 1 clic de packs **Image-to-World Seed** (`1280×720` LingBot-World 2.0 & `864×480` Matrix-Game 4.0).
- [ ] **`v3.1.0` (Connecteur HY-World 2.0 / 3 & Brickifier 3DGS) :**
  - Script `world_genie/brickify_mesh.py` : voxelisation propre en vraies briques LDraw/MultiMesh depuis un `.glb` ou `.ply` 3DGS issu de HY-World 2.0 + placement automatique des dalles/lasers Escape Game.
- [ ] **`v3.2.0` (Client Streaming Matrix-Game 4.0 / LingBot-World + GameWorld Score) :**
  - Connecteur WebSocket bidirectionnel (clavier/manette Godot → frames JPEG/H.264 depuis un serveur GPU distant exécutant Matrix-Game 4.0) + harness de mesure *GameWorld Score* (fidélité des contrôles & stabilité des briques).
- [x] **`v3.3.0` (Voie C — Bridge `EB-JEPA` → `NVIDIA Cosmos 3 Edge` 8 Go) :**
  - Évolution de `story_engine/jepa_bridge.py` + `world_genie/cosmos_edge_planner.py` : garde-fou VRAM 8 Go (`sm_75`, FP16/INT8/Q4_K_M, budget `<= 4 800 MiB`, zéro `bf16`), **Action Chunking 8 pas**, prédiction balistique d'esquive des projectiles de la Force, adaptateur HTTP `Cosmos 3 Edge` + export ONNX (`world_genie/export_cosmos_edge_onnx.py`) + repli `EB-JEPA` (< 1 ms/pas), bascule à chaud touche **`K`** dans Godot (`jepa_npc_client.gd`) — voir [docs/COSMOS3_EDGE_BRIDGE.md](COSMOS3_EDGE_BRIDGE.md).
