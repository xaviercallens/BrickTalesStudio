# Implementation Plan — BrickTales Studio

Ce plan détaille l'architecture technique, la cartographie de réutilisation des dépôts locaux (`xaviercallens/*`) et l'ordre d'exécution concret des 6 étapes.

---

## 1. Architecture Globale du Système

```mermaid
flowchart TD
    subgraph Child["Interface Enfant (PC / Manette USB / Micro / Quest 3S)"]
        Mic["Micro FR"]
        Pad["Manette / Télécommande USB"]
        VR["Meta Quest 3S (Étape 5)"]
    end

    subgraph PythonAI["Serveur Conteur & Voix (Python — story_engine/)"]
        STT["STT Français\nOasis faster-whisper / liaspeaking"]
        Filter["Sécurité Enfant\nliaspeaking/core/filters.py"]
        LLM["Cerveau Conteur JSON\nOllama local (11434) + Gemini + Mistral"]
        TTS["Voix Multi-Personnages\nliaspeaking Google TTS / Edge / RVC"]
        AudioFX["Musique & Bruitages\nBitDrumBox"]
    end

    subgraph Godot["Moteur 3D Temps Réel (Godot 4.7.1 Forward+ — godot_project/)"]
        Foundry["Fonderie GLB / LDraw\n(adaptée d'Oasis)"]
        Shader["Shader ABS Verni\nlego_abs_plastic.gdshader"]
        Chars["Minifigs Articulées\nbrick_character.gd"]
        Arena["Scènes & Arènes Briques\nduel_arena.gd"]
        Director["Réalisateur & Caméras\nduel_demo_3min.gd + PhantomCamera"]
        GameCtrl["Contrôleur Jeu USB\n(Étape 3)"]
        MovieExp["Export Film MP4\n--write-movie / Flow-Studio"]
    end

    Mic --> STT --> Filter --> LLM
    LLM --> TTS --> Director
    LLM --> Director
    AudioFX --> Director
    Pad --> GameCtrl --> Chars
    VR --> Arena
    Foundry --> Shader --> Chars & Arena
    Director --> MovieExp
```

---

## 2. Cartographie Exacte de Réutilisation

| Composant cible dans `BrickTalesStudio` | Source existante | Stratégie d'intégration |
| :--- | :--- | :--- |
| **Moteur 3D** | `D:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe` | Réutilisation directe (zéro installation supplémentaire). |
| **Sécurité enfant & TTS FR** | `D:\AssistantVocal\lia_speaking\core\` (`filters.py`, `tts_hybrid_v5.py`, `google_tts.py`, `_tts_edge.py`) | Import via `PYTHONPATH` / adaptateur propre dans `story_engine/voice_bridge.py` (zéro clé commitée). |
| **Bascule LLM local/cloud** | `D:\xdev\SocrateAI-Scientific-Robotics\control_center\lia_voice.py` | Réutilisation du pattern `AUTO (Ollama 11434 -> Gemini -> Mistral)` avec sorties JSON strictes conformes à `story_schema.json`. |
| **STT micro français** | `D:\xdev\Oasis\Server_AI\transcription_service.py` + `faster-whisper` | Microservice local HTTP/WS sur RTX 2070 (INT8, ~0,5 Go VRAM). |
| **Caméras cinéma & Contrôleur 3P** | `D:\xdev\Oasis\addons\phantom_camera` & `third_person_controller` | Copie propre des addons MIT dans `godot_project/addons/` à l'Étape 3. |
| **Fonderie `.glb`** | `D:\xdev\Oasis\scripts\tools\oasis_asset_manager.gd` | Adaptation en `brick_asset_foundry.gd` appliquant `lego_abs_plastic.gdshader` + collisions Jolt/Trimesh. |
| **XR / Quest 3S** | `D:\xdev\OpenGrimdark-XR` (`godot-xr-tools`, `godot_openxr_vendors`) | Intégration à l'Étape 5 (Passthrough MR + PCVR RTX 2070 avec verrou GPU partagé). |
| **Briques LDraw officielles** | `pybricks/ldraw` (CC BY 4.0) + `ImportLDraw` + `EpicFigRig` | Clonés dans `third_party/` via `scripts/setup_repos.ps1` (exclus de Git). |

---

## 3. Spécification Détaillée de l'Étape 1 (Implémentation Immédiate)

### 3.1 Personnages en briques articulés (`godot_project/scripts/brick_character.gd`)
Chaque personnage est un `CharacterBody3D` modulaire entièrement construit avec `lego_abs_plastic.gdshader` :
- **Hanches & 2 jambes articulées** (`LeftLegPivot`, `RightLegPivot`) avec pieds plats et encoches arrière.
- **Torse trapézoïdal biseauté** avec plastron/ceinture colorée.
- **2 bras articulés** (`LeftArmPivot`, `RightArmPivot`) avec **mains en C emblématiques**.
- **Tête cylindrique + tenon supérieur**, yeux/sourcils expressifs + **casque / coiffure / visière** selon l'archétype (`knight`, `captain`, `droid`).
- **Cape articulée** pour le rival (`Capitaine Zara`).
- **Sabre plasma rétractable** (`PlasmaBladePivot`) : poignée métallique + lame lumineuse animable (`ignite()` / `retract()`) + `OmniLight3D` dynamique + émetteur d'étincelles de choc (`spark_burst()`).
- **Système d'animations procédurales nommées** : `idle`, `guard`, `walk`, `run`, `slash_right`, `slash_left`, `overhead_strike`, `block`, `clash_lock`, `spin_attack`, `jump_flip`, `dodge_back`, `knockback`, `cheer`, `bow`, `droid_spin`.

### 3.2 Scène d'arène en briques (`godot_project/scripts/duel_arena.gd`)
- **Plaque de base à tenons** multi-niveaux (style temple spatial désertique au coucher de soleil, inspiré de l'esthétique *briques brillantes + éclairage cinéma*).
- **Pont central de duel** reliant deux plateformes surélevées avec escaliers en briques.
- **Arches, piliers, balises lumineuses, cristaux d'énergie** et **caisses en briques destructibles** qui explosent en tenons colorés bondissants lors des combats !
- **Poste d'observation** où le droïde **BRIK-2** encourage les combattants.

### 3.3 Chorégraphie complète de 3 minutes (`180.0 s`)
Fichier de scénario : `story_engine/examples/duel_3min.json` (validé par `story_engine/director.py`) et lecteur dédié `godot_project/scripts/duel_demo_3min.gd` :
1. **Acte I (0:00 – 0:32) — L'Arrivée sur le Pont de Sable-Étoile** : ouverture panoramique, dialogue de défi amical, allumage dramatique des deux sabres plasma (cyan vs cramoisi).
2. **Acte II (0:32 – 1:10) — Premiers Échanges & Esquives** : avances synchronisées, enchaînements de coups/parades, premiers chocs d'étincelles, saut d'esquive vers les plateformes.
3. **Acte III (1:10 – 1:52) — Le Choc sur le Pont Central** : verrouillage de sabres (*clash lock*) avec étincelles continues et secousse caméra, explosion d'une caisse de briques en tenons multicolores, commentaires de BRIK-2.
4. **Acte IV (1:52 – 2:32) — Sauts Acrobatiques & Coup Spécial** : duels aériens au-dessus du cristal, attaque tournoyante, parade finale spectaculaire en contre-plongée.
5. **Acte V (2:32 – 3:00) — Réconciliation & Équipe Galactique** : extinction des sabres, salut respectueux, saut de victoire avec BRIK-2 et annonce de la suite (prise de contrôle & nouvelles histoires).

### 3.4 Bonus de transition vers Étape 3 déjà câblé
Un bouton **« Prendre le contrôle (Manette USB / Clavier) »** dans l'interface permet dès l'Étape 1 de tester la prise de contrôle immédiate de Léo dans l'arène (stick gauche manette USB / ZQSD-flèches, bouton A / Espace = saut, X / Clic = coup de sabre, Y / Tab = changer de héros) !

---

## 4. Plan d'Exécution des Étapes Suivantes

| Étape | Fichiers principaux à livrer | Critère de validation |
| :--- | :--- | :--- |
| **Étape 1** *(actuelle)* | `brick_character.gd`, `duel_arena.gd`, `duel_demo_3min.gd`, `duel_3min.json`, `DuelDemo.tscn`, `lancer_demo_combat_3min.cmd` | Démo 180 s exacte, 0 erreur Godot 4.7 headless, repo GitHub public poussé. |
| **Étape 2** *(en cours)* | `story_engine/voice_bridge.py`, `story_engine/voice_director_server.py`, `godot_project/scripts/voice_client.gd`, `lancer_studio_vocal.cmd` | Chaque personnage (Léo, Zara, BRIK-2) parle en français avec une voix distincte (Google TTS / Edge / SAPI + effet droïde), conteur IA Ollama/Gemini/Mistral + filtrage enfant `liaspeaking`. |
| **Étape 3a** | `godot_project/addons/phantom_camera`, `third_person_controller`, `tools/brick_asset_foundry.gd`, `scenes/PlayableArena.tscn` | Contrôle fluide à la manette USB, import `.glb` LDraw fonctionnel avec shader ABS, co-op 2 joueurs. |
| **Étape 3b (JEPA)** | `BrickCharacter` `Skeleton3D` (`SpringBoneSimulator3D` + `SkeletonIK3D`), `story_engine/jepa_bridge.py`, `godot_project/scripts/jepa_npc_client.gd` | Zara & BRIK-2 autonomes via WebSocket `EB-JEPA` (`guidage_autonome.py`, 43,7 MiB VRAM) + repli heuristique pur GDScript. |
| **Étape 4** | `story_engine/live_voice_commander.py` (branché sur `faster-whisper`) + UI Push-to-Talk | Consigne vocale au micro exécutée en < 3 s par les personnages 3D avec réponse vocale FR. |
| **Étape 5** | `godot_project/scenes/BrickVRStage.tscn` + `addons/godot-xr-tools` + `godot_openxr_vendors` + export ONNX | Lancement PCVR RTX 2070 ou APK Meta Quest 3S en Passthrough MR + politique JEPA embarquée ONNX. |
| **Étape 6** | `godot_project/scenes/MovieStudio.tscn` + `story_engine/movie_assembler.py` | Création d'un court-métrage multi-scènes dicté à la voix + export MP4 complet. |
