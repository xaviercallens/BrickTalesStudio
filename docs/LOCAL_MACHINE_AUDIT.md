# Audit de la Machine Locale & Réutilisation des Dépôts Existants

Date d'analyse : 2027-01-01 | Machine : `XAVGAMSRV` (Windows, **NVIDIA GeForce RTX 2070 — 8 Go VRAM**).

> **Sécurité :** Aucune valeur de clé secrète n'est stockée ni affichée ici — seule la **présence** des variables/fichiers de configuration a été vérifiée.

---

## 1. Moteurs 3D & Outils Locaux Déjà Installés

| Outil / Moteur | Emplacement local | Statut & Usage pour BrickTales Studio |
| :--- | :--- | :--- |
| **Godot 4.7.1 Stable** | `D:\xdev\GODOT\Godot_v4.7.1-stable_win64.exe` | **Prêt immédiatement** (déjà utilisé dans `Oasis` et `OpenGrimdark-XR`). |
| **Ollama (serveur actif)** | `D:\ollama\bin\ollama.exe` (`http://127.0.0.1:11434`) | **En ligne !** 8 modèles déjà téléchargés dans `D:\ollama\models` (`qwen2.5-coder:7b-instruct`, `qwen2.5-coder:3b-instruct`, `qwen2.5-coder:1.5b-instruct`, `granite3.1-moe:3b`, `qwen2.5-coder:0.5b`...). |
| **Python 3.11 + `uv` + `git` + `gh` CLI** | `Python311`, `D:\App\MinGit`, `GitHub CLI` | **Prêts.** |
| **Unity Hub / Editor** | `C:\Program Files\Unity` | Présent (mais Godot 4.7.1 est déjà votre socle principal sur *Oasis* et *OpenGrimdark-XR*). |
| **FreeCAD 1.0 & ElegooSlicer** | `D:\App\FreeCAD 1.0`, `D:\Program Files\ElegooSlicer` | Bonus : possibilité même d'imprimer en 3D certaines créations en briques ! |
| **Blender** | Non trouvé dans `PATH` / `Program Files` | **Seul outil manquant** si l'on veut importer directement les bibliothèques **LDraw** (`.ldr`/`.mpd`) et faire des rendus cinéma Cycles OptiX. |

---

## 2. Clés API & Configurations Déjà En Place (sans réinvention)

1. **Variables d'environnement Windows (globales, déjà configurées) :**
   - `GEMINI_API_KEY` et `GOOGLE_API_KEY` (présentes)
   - `GCP_PROJECT` / `GOOGLE_CLOUD_PROJECT` (présentes)
   - `OLLAMA_MODELS = D:\ollama\models`
   - `HF_HOME = D:\caches\huggingface`
2. **Clés créées pour votre fils dans `D:\AssistantVocal\lia_speaking\.env` :**
   - `MISTRAL_API_KEY` (présente)
   - `GOOGLE_TTS_API_KEY` (présente — Google Cloud Text-to-Speech déjà configuré pour les voix françaises !)
3. **Remarque importante sur les environnements Python :**
   - Le Python global (`Python311`) et les venvs vérifiés (`kepa-eb-jepa-venv`, `xPersonaShield\.venv`, `GWAYA\.venv`) n'ont pas les packages voix/GenAI regroupés au même endroit ; il faudra créer un `.venv` propre dédié (ou réutiliser le venv de `lia_speaking` si existant) via `uv` avec `google-genai`, `mistralai`, `edge-tts`, `faster-whisper`, `fastapi`, `uvicorn`.

---

## 3. Vos Propres Dépôts GitHub & Locaux Directement Réutilisables

| Dépôt (`xaviercallens/*`) | Chemin local | Briques exactes à réutiliser dans BrickTales Studio |
| :--- | :--- | :--- |
| **`liaspeaking`** | `D:\AssistantVocal\lia_speaking` | **Cœur vocal & sécurité enfant déjà fait pour votre fils !** Modules `core/tts_hybrid_v5.py`, `core/google_tts.py`, `core/gemini_tts.py`, `core/_tts_edge.py` (`fr-FR-EloiseNeural`, `fr-FR-DeniseNeural`), `core/llm_engine_unified.py` (Ollama + Mistral + Gemini), `core/speech_to_text_v2.py` (Whisper FR), `core/filters.py` (filtrage enfant strict + contrôle parental + mode nuit), `core/sentiment_analyzer.py`, `core/conversation_memory.py`. |
| **`SocrateAI-Scientific-Robotics`** | `D:\xdev\SocrateAI-Scientific-Robotics` | **Hub vocal J.A.R.V.I.S. × LIA** (`control_center/lia_voice.py`, `server.py`, `jarvis.html`) : bascule propre **AUTO (Gemini + Ollama local)** + routeur de commandes déterministes instantanées (< 1 ms) + sécurité enfant + lanceur desktop natif (`launcher.py`). |
| **`ReadyPlayerTogether` (`Oasis`)** | `D:\xdev\Oasis` | **Votre projet père-fils Godot 4.7.1 Forward+ / Jolt Physics !** Contient déjà sur disque : <br>• Addons Godot prêts : `addons/phantom_camera` (caméras cinéma!), `addons/third_person_controller` (gameplay 3e personne!), `addons/ai_dialog`, `addons/godot_mcp`, `addons/godot-xr-tools` (Quest 3S), `addons/vrm`. <br>• `scripts/tools/oasis_asset_manager.gd` : fonderie d'import `.glb` par lot (`GLTFDocument`, auto-scaling, collisions Trimesh, upgrade PBR). <br>• `Server_AI/transcription_service.py` + `Server_AI/faster-whisper` (STT français CUDA INT8 ~0,5 Go VRAM). <br>• `Server_AI/RVC-WebUI` (transformation de voix pour donner une vraie voix de droïde ou de héros !) & `Server_AI/npc_bipartite_brain.py`. |
| **`OpenGrimdark-XR`** + forks MIT | `D:\xdev\OpenGrimdark-XR` | Scripts de lancement Godot RTX 2070 respectant le verrou GPU partagé (`scripts/run_godot_pcvr.ps1`), passerelle **Meta Quest 3S** (`xaviercallens/godot_openxr_vendors`, `xaviercallens/MR-Godot-Template`) et physique de figurines sur plateau (`xaviercallens/tabletop-club`). |
| **`SocrateAI-Flow-Studio`** *(sur GitHub)* | *(À cloner si besoin)* | Votre studio vidéo IA **Pro EN/FR & Kids Mode** avec **Living Lip-Sync + Camera Transitions** et serveur MCP — complément idéal pour exporter des courts-métrages cinématiques à partir des histoires ! |
| **`BitDrumBox`** | `D:\xdev\BitDrumBox` | Moteur Python de synthèse rythmique & effets sonores pour créer des musiques/bruitages 100 % originaux (sans droits Star Wars). |
| **`Xpybricks-micropython`** *(sur GitHub)* | *(Référence)* | Lien futur possible avec de vrais moteurs/robots LEGO physiques si votre fils veut faire bouger un vrai modèle en même temps que le film ! |

---

## 4. Plan d'Intégration Recommandé (Zéro Travail Perdu)

1. **Étape 1 — Pont Vocal & Conteur IA (réutilisation directe `lia_speaking` + `SocrateAI-Scientific-Robotics`) :**
   - Brancher `story_engine/` sur vos clés existantes (`GEMINI_API_KEY` + `MISTRAL_API_KEY` + `GOOGLE_TTS_API_KEY` + **Ollama local actif sur `127.0.0.1:11434`**) et réutiliser `filters.py` (sécurité enfant + mode nuit) et `tts_hybrid_v5.py` / `google_tts.py` / `edge_tts` pour donner **une voix française distincte à chaque personnage en briques** (ex. Léo = voix enfant/jeune, BRIK-2 = voix filtrée droïde, Capitaine Zara = voix héroïne).
   - Réutiliser `Oasis/Server_AI/transcription_service.py` (`faster-whisper`) ou la capture micro de `lia_speaking` pour que votre fils **parle au micro** et commande l'histoire à la voix.
2. **Étape 2 — Enrichissement Godot 4.7 (réutilisation directe `Oasis` + `OpenGrimdark-XR`) :**
   - Copier/brancher `addons/phantom_camera` (plans cinéma fluides) et `addons/third_person_controller` depuis `D:\xdev\Oasis\addons\` dans `BrickTalesStudio/godot_project/addons/`.
   - Adapter `Oasis/scripts/tools/oasis_asset_manager.gd` en **`brick_asset_foundry.gd`** : import `.glb` par lot qui applique automatiquement notre shader `lego_abs_plastic.gdshader` + collisions physiques (et mode destructible/constructible).
   - Respecter le protocole de verrou GPU RTX 2070 déjà utilisé dans `OpenGrimdark-XR`.
3. **Étape 3 — Assets Briques Haute Qualité (LDraw + Blender) :**
   - Installer **Blender LTS** + exécuter `scripts/setup_repos.ps1` (`pybricks/ldraw` + `ImportLDraw` + `EpicFigRig`) pour convertir de vraies briques, minifigs et vaisseaux en `.glb` vers `BrickTalesStudio`.
   - Optionnel : connecter **`SocrateAI-Flow-Studio`** (Kids Mode) pour générer des cinématiques bonus ou des décors illustrés.
