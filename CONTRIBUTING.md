# Contribuer à BrickTales Studio

Bienvenue ! Que tu sois **un enfant avec une super idée d'histoire**, **un parent**, **un artiste 3D** ou **un développeur Godot / Python**, tu peux contribuer facilement.

## 1. Proposer une nouvelle histoire en briques (aucun code nécessaire !)
1. Copie `story_engine/examples/mission_sable_etoile.json` ou `duel_3min.json`.
2. Modifie les personnages, leurs couleurs de sabres et leurs dialogues en français (tout public).
3. Vérifie que le scénario est valide :
   ```bash
   python story_engine/director.py story_engine/examples/mon_histoire.json
   ```

## 2. Ajouter de nouvelles pièces LDraw (CC BY 4.0)
1. Clone la bibliothèque officielle `pybricks/ldraw` dans `third_party/ldraw/` (voir `scripts/setup_repos.ps1`).
2. Ajoute la pièce dans `tools/ldraw_parts_manifest.json` et compile-la :
   ```bash
   python tools/ldraw_compiler.py --ldraw third_party/ldraw --manifest tools/ldraw_parts_manifest.json
   ```
3. Mets à jour `godot_project/artifacts/meshes/CREDITS_LDRAW.md`.

## 3. Tester et vérifier visuellement avant une Pull Request
- Validation Godot 4.7 headless :
  ```bash
  godot --headless --path godot_project scenes/DuelDemo.tscn --quit
  ```
- QA Vidéo & planches 10 FPS :
  ```bash
  godot --path godot_project tools/CaptureMotionQA.tscn
  python tools/build_qa_videos.py
  ```

## Règles de propreté du dépôt
- Respecter le [Code de Conduite tout public](CODE_OF_CONDUCT.md).
- Ne jamais commiter de clés API (`.env`), de fichiers issus de jeux commerciaux, ni d'assets sous marque déposée/copyright tiers.
