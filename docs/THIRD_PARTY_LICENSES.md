# Crédits & Licences Tiers — BrickTales Studio

BrickTales Studio est distribué sous licence **MIT** (`LICENSE`). Il réutilise et intègre les briques open-source suivantes dans le strict respect de leurs licences :

| Composant | Source / Auteur | Licence | Usage dans BrickTales Studio |
| :--- | :--- | :---: | :--- |
| **LDraw Parts Library** | LDraw.org / `pybricks/ldraw` | **CC BY 4.0** | 54 géométries officielles de briques et minifigurines compilées (`godot_project/artifacts/meshes/`, voir `CREDITS_LDRAW.md`). |
| **Phantom Camera** | `ramokz/phantom-camera` *(réutilisé depuis `xaviercallens/ReadyPlayerTogether`)* | **MIT** | Addon de caméras cinéma fluides (`godot_project/addons/phantom_camera/`). |
| **Oasis Brick Foundry & VRAM Governor** | `xaviercallens/ReadyPlayerTogether` (`D:\xdev\Oasis`) | **MIT** | Adaptés en `oasis_brick_foundry.gd` (import runtime `.glb`/`.gltf` en thread) et `oasis_vram_governor.gd` (budget VRAM RTX 2070 & Quest 3S). |
| **OpenXR & Passthrough Quest 3S** | `xaviercallens/OpenGrimdark-XR` + Godot 4.7 OpenXR | **MIT** | Architecture `BrickTalesXR.tscn` (Diorama Table 1:18 en Réalité Mixte Passthrough + Immersion 1:1 Taille Minifig + `export_presets.cfg`). |
| **Godot Engine 4.7 & Jolt Physics** | Godot Foundation / Jorrit Rouwe | **MIT** | Moteur de rendu Forward+ et moteur physique 3D natif. |
| **Plugins XR locaux optionnels** | `GodotVR/godot-xr-tools`, `GodotVR/godot_openxr_vendors` | **MIT** | Synchronisables en local hors Git via `tools/sync_oasis_xr_addons.ps1` pour les exports APK Meta Quest 3S avancés. |
| **Voix & Filtre Enfant** | `xaviercallens/liaspeaking` & `SocrateAI-Scientific-Robotics` | **MIT** | Filtrage strict tout public et cascade TTS/LLM (`story_engine/voice_bridge.py`). |
