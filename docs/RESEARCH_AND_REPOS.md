# Recherche Technique : Repos GitHub, Moteurs 3D et Artefacts Réutilisables

Ce document synthétise les meilleurs dépôts GitHub open-source, bibliothèques d'artefacts 3D et moteurs 3D évalués pour créer des **jeux vidéo style LEGO® haute qualité** et des **petits films d'animation interactifs pilotés par histoires** sur cette machine (**NVIDIA RTX 2070 — 8 Go VRAM**, Windows).

---

## 1. Meilleurs GitHub Repos Open-Source (Écosystème Briques & 3D)

### A. Bibliothèques de briques & CAO ouverte (Standard LDraw)
| Projet / Repo GitHub | Licence | Usage & Points forts |
| :--- | :--- | :--- |
| **[pybricks/ldraw](https://github.com/pybricks/ldraw)** (miroir Git de [library.ldraw.org](https://library.ldraw.org/)) | **CC BY 4.0** (LDraw CA) | Bibliothèque complète de +10 000 pièces officielles (`.dat`, primitives, couleurs exactes) versionnée sur Git. Archive directe : `https://library.ldraw.org/library/updates/complete.zip`. |
| **[leozide/leocad](https://github.com/leozide/leocad)** | **GPL-2.0** | Logiciel CAO 3D open-source multiplateforme pour assembler des modèles LDraw (`.ldr`/`.mpd`), léger et scriptable. |
| **BrickLink Studio** *(gratuit, non open-source)* | Propriétaire (gratuit) | Référence UX pour construire facilement avec un enfant (aimantation intelligente, rendu photo intégré) ; exporte en `.ldr` / `.io` lisibles par les plugins open-source ci-dessous. |

### B. Import, Shaders Plastique ABS & Rigging Minifigs (Blender)
| Projet / Repo GitHub | Licence | Usage & Points forts |
| :--- | :--- | :--- |
| **[TobyLobster/ImportLDraw](https://github.com/TobyLobster/ImportLDraw)** | **GPL-3.0** | **Référence absolue** pour importer `.ldr`, `.mpd`, `.dat` et `.io` (Studio) dans Blender. Génère des matériaux PBR fidèles (ABS brillant, transparent, chrome, caoutchouc, stickers `!TEXMAP`, chanfreins/micro-imperfections). |
| **[ScanMountGoat/ldr_tools_blender](https://github.com/ScanMountGoat/ldr_tools_blender)** | **MIT / Apache-2.0** | Importateur moderne écrit en **Rust** (`ldr_tools`). Ultra-rapide avec instanciation optimisée pour importer des décors géants (dizaines de milliers de briques) sans ralentir Blender. |
| **[cuddlyogre/ExportLDraw](https://github.com/cuddlyogre/ExportLDraw)** | **GPL-3.0** | Complément bidirectionnel import/export LDraw dans Blender. |
| **[BlenderBricks/EpicFigRig](https://github.com/BlenderBricks/EpicFigRig)** *(et fork maintenu [ReeceTaylor512/EpicFigRig](https://github.com/ReeceTaylor512/EpicFigRig))* | **GPL-3.0** | Rigging automatique de minifigures dans Blender (squelette adapté aux bras/jambes/mains rigides, effets de *smear* pour animations dynamiques façon *The LEGO Movie*). |
| **[anteloc/ldraw-mecha](https://github.com/anteloc/ldraw-mecha)** | Open-source | Projet expérimental utilisant l'automatisation IA pour analyser les engrenages/axes d'un `.mpd` et générer des rigs mécaniques dans Blender. |

### C. Web, Moteurs & Intégration Jeux
| Projet / Repo GitHub | Licence | Usage & Points forts |
| :--- | :--- | :--- |
| **[ldrawjs/ldrawjs](https://github.com/ldrawjs/ldrawjs)** | **MIT** | Parseur/visualiseur LDraw pour Three.js / WebGL (utile si l'on veut un petit constructeur web ou un convertisseur `.ldr` → `.glb`). |
| **[ahujasid/mcp-for-blender](https://github.com/ahujasid/mcp-for-blender)** | **MIT** | Serveur MCP permettant à un agent IA de piloter Blender directement en langage naturel (placement de briques, caméras, lumières, rendu). |
| *Note sur Brickworks (Godot)* | Non publié | Souvent cité sur Reddit/80.lv comme prototype Godot façon TT Games, mais son auteur ne l'a pas publié sur GitHub. Nous créons notre propre base propre et ouverte dans `godot_project/`. |

### D. Conteur IA, Voix Françaises & Animation d'Histoires (100% Local possible)
| Projet / Repo GitHub | Licence | Usage & Points forts |
| :--- | :--- | :--- |
| **[SYSTRAN/faster-whisper](https://github.com/SYSTRAN/faster-whisper)** | **MIT** | Reconnaissance vocale locale (STT) excellente en français : l'enfant parle au micro pour dicter l'histoire aux personnages. |
| **[rhasspy/piper](https://github.com/rhasspy/piper)** | **MIT** | Synthèse vocale (TTS) ultra-rapide sur CPU avec d'excellentes voix françaises naturelles (ex. `fr_FR-siwis-medium`, `fr_FR-upmc-medium`). Idéal pour donner une voix différente à chaque héros/droïde. |
| **[hexgrad/Kokoro-82M](https://github.com/hexgrad/Kokoro-82M)** + **[remsky/Kokoro-FastAPI](https://github.com/remsky/Kokoro-FastAPI)** | **Apache-2.0** | TTS léger (82M paramètres) très expressif et rapide sur GPU/CPU, API compatible OpenAI. |

---

## 2. Comparaison des Moteurs 3D (Qualité visuelle vs RTX 2070 8 Go)

L'objectif est de retrouver le rendu emblématique des jeux modernes (*LEGO Star Wars: The Skywalker Saga* : plastique ABS verni avec micro-rayures, reflets nets, bords légèrement biseautés qui accrochent la lumière, sabres/lasers lumineux, profondeur de champ, éclairage cinématique) tout en permettant **à la fois des jeux fluides et des films d'animation pilotés par histoires**.

| Critère | **Godot 4.7** *(Recommandé — déjà installé)* | **Unreal Engine 5** *(Alternative AAA)* | **Blender (Cycles / EEVEE)** *(Partenaire indispensable)* |
| :--- | :--- | :--- | :--- |
| **Licence** | **100% MIT** (libre, gratuit à vie, sans royalties) | Source-available (gratuit < 1 M$, 5 % au-delà) | **100% GPL-3.0** (libre et gratuit) |
| **Rendu plastique ABS & Lumières** | Très bon : `StandardMaterial3D` / shader custom **Clearcoat**, micro-roughness, SSR, SDFGI/VoxelGI, Glow/Bloom, DoF, ACES | **Exceptionnel** : Lumen GI + réflexions ray-tracées + Clearcoat/Substrate + Nanite pour géométries très détaillées | **Photo-réaliste absolu (Cycles)** : identique au film *La Grande Aventure LEGO* (OptiX accéléré sur RTX 2070) |
| **Comportement sur RTX 2070 (8 Go)** | **Fluide 60+ FPS**, faible empreinte VRAM, démarrage en 2 s | **Exigeant** : 8 Go VRAM serrés avec Lumen HWRT + pièces transparentes ; nécessite réglages Software Lumen & pool de textures | **Très rapide en Cycles OptiX** pour des courts-métrages (quelques secondes par image avec débruiteur OptiX) |
| **Jeux jouables** | Excellent (GDScript simple, physique Jolt/Godot, co-op facile) | Excellent (Blueprints, Niagara, Chaos destruction) | Non (pas un moteur de jeu) |
| **Films & Histoires pilotées par IA** | **Très facile** : lecture directe de JSON + voix TTS en temps réel + export vidéo `--write-movie` | Excellent via Sequencer & Movie Render Queue, mais pipeline Python/IA plus lourd à câbler | Excellent pour rendu final haute qualité pilotable par Python (`bpy`) / MCP |
| **Poids disque** | ~150 Mo | 50 à 120 Go | ~1 Go |

### Recommandation d'architecture : Le Duo **Blender + Godot 4.7**
1. **Godot 4.7** comme **moteur principal** pour :
   - Jouer aux mini-jeux 3D (exploration, construction/destruction de briques, combats de sabres/blasters, missions spatiales en co-op).
   - Le **"Théâtre d'Histoires"** temps réel où votre fils demande une histoire et voit les personnages la jouer immédiatement avec voix françaises et caméra cinéma, avec bouton d'enregistrement vidéo.
2. **Blender** comme **atelier de fabrication & studio cinéma** pour :
   - Importer les briques/vaisseaux LDraw (`ImportLDraw` / `ldr_tools_blender`), rigger les personnages (`EpicFigRig`), cuire les biseaux pour garder des modèles légers en jeu, et exporter en `.glb` vers Godot.
   - Optionnellement, re-rendre les meilleures histoires en **qualité cinéma path-tracée (Cycles)** !
3. **Pont vers UE5 préservé** : tous nos assets `.glb`/`.fbx` et nos scénarios `.json` restent 100 % portables vers Unreal Engine 5 si vous souhaitez un jour un rendu Lumen sur un GPU 12-16+ Go.

---

## 3. Meilleurs Artefacts 3D Réutilisables

### A. Briques, Personnages et Modèles Complets
1. **LDraw Parts Library** (`library.ldraw.org` / `pybricks/ldraw`, licence **CC BY 4.0**) : +10 000 briques, têtes, casques, cockpits, réacteurs, plaques, armes de briques.
2. **LDraw OMR (Official Model Repository)** (`omr.ldraw.org`) : milliers de sets officiels modélisés par la communauté au format `.mpd` (dont de nombreux vaisseaux spatiaux pour un **usage familial strictement privé**, voir `RIGHTS_AND_LICENSES.md`).
3. **Mecabricks** (`mecabricks.com`) : bibliothèque web très complète avec décoration HD et export Blender gratuit (attention : conditions d'utilisation propres à Mecabricks — usage non-commercial / personnel ; privilégier LDraw CC BY 4.0 pour tout ce qui doit rester 100 % open-source).

### B. Décors, Ciels, Textures & Animations (100% CC0 / Libres)
1. **Poly Haven** (`polyhaven.com` — **CC0**) :
   - HDRIs d'éclairage studio, désert (ambiance Tatooine), neige (ambiance Hoth), forêt (ambiance Endor), crépuscule spatial.
   - Textures PBR haute qualité (sable, roche, neige, métal brossé) pour combiner des environnements naturels réalistes avec des constructions en briques — exactement la recette visuelle de *The Skywalker Saga* !
2. **Quaternius** (`quaternius.com` — **CC0**) : packs *Modular Sci-Fi Megakit*, *Spaceships Pack*, *Animated Mechs* (excellents pour prototyper des bases spatiales ou des accessoires originaux sans aucune contrainte de droits).
3. **Kenney** (`kenney.nl` — **CC0**) : kits spatiaux, effets sonores UI/sci-fi CC0, particules.
4. **Mixamo** (`mixamo.com` — gratuit) : banque d'animations (course, saut, salut, combat épée/sabre, célébration) retargetables sur des personnages humanoïdes ou servant de référence pour nos minifigs.
5. **OpenGameArt / Freesound (filtre CC0)** : bruitages libres (lasers, moteurs de vaisseaux, bruits de briques qui s'emboîtent ou se cassent, ambiances planétaires).
