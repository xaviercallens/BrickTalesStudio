# Modèle Physique & Standard d'Artefacts — BrickTales Studio

Ce document définit le **modèle physique de référence** utilisé pour garantir la cohérence géométrique, les proportions réelles des briques et l'orientation exacte de chaque articulation (zéro bras à l'envers, zéro sabre inversé).

---

## 1. Dimensions Physiques Réelles (LDraw LDU → Mètres Godot)

Le standard ouvert **LDraw (CC BY 4.0)** définit les dimensions physiques exactes :
- $1\text{ LDU} = 0.4\text{ mm}$
- **Pas d'un tenon (stud pitch)** : $20\text{ LDU} = 8.0\text{ mm}$
- **Hauteur d'une plaque (plate)** : $8\text{ LDU} = 3.2\text{ mm}$
- **Hauteur d'une brique standard** : $24\text{ LDU} = 9.6\text{ mm}$
- **Diamètre d'un tenon** : $12\text{ LDU} = 4.8\text{ mm}$ (hauteur $4\text{ LDU} = 1.6\text{ mm}$)
- **Minifigure complète** : hauteur totale $\approx 96\text{ LDU} = 38.4\text{ mm}$

### Échelle Monde Godot (`1 LDU = 0.02 m`)
Pour que la physique (`CharacterBody3D`, `RigidBody3D`, gravité $-9.8\text{ m/s}^2$), les caméras 3e personne et la VR (Étape 5) fonctionnent à échelle naturelle :
- **1 tenon** = `0.40 m`
- **1 plaque** = `0.16 m`
- **1 brique** = `0.48 m`
- **1 minifigure** = `~1.92 m`

---

## 2. Repère Physique & Convention d'Articulation (Règle de la Main Droite)

Repère canonique Godot 3D pour **tous** les personnages et objets :
- **`-Z`** = **AVANT** (direction du regard, visage, plastron, bout des pieds, pointe du sabre)
- **`+Y`** = **HAUT**
- **`+X`** = **DROITE** du personnage

### Signes de rotation vérifiés mathématiquement
Pour une rotation autour de `+X` d'angle $\theta$ : $y' = y\cos\theta - z\sin\theta$, $z' = y\sin\theta + z\cos\theta$.

| Articulation | Vecteur au repos | Rotation `+X` ($\theta > 0$) | Rotation `-X` ($\theta < 0$) |
| :--- | :--- | :--- | :--- |
| **Bras gauche / droit** (pivot épaule) | $(0, -1, 0)$ (vers le bas) | **Lève vers l'AVANT (`-Z`)** | Balance vers l'arrière (`+Z`) |
| **Jambe gauche / droite** (pivot hanche) | $(0, -1, 0)$ (vers le bas) | **Avance le pied (`-Z`)** | Recule le pied (`+Z`) |
| **Torse** (pivot hanches) | $(0, +1, 0)$ (vers le haut) | Penche en arrière (`+Z`) | **Penche en AVANT (`-Z`)** |
| **Cape** (pivot nuque, côté `+Z`) | $(0, -1, 0)$ (vers le bas) | Entre dans le dos (interdit) | **Flotte en ARRIÈRE (`+Z`)** |

---

## 3. Pipeline d'Artefacts Réutilisables

1. **Compilation LDraw → OBJ/MTL (`tools/ldraw_compiler.py`)** :
   - Compile les pièces officielles de `third_party/ldraw` (primitives haute résolution `p/48/`, BFC corrigé, normales lissées avec seuil d'arête `38°`, groupes de couleurs LDraw préservés).
   - Recale chaque pièce articulée sur son **pivot mécanique réel** (axe de hanche, axe d'épaule, axe de poignet, cou).
2. **Bibliothèques d'artefacts (`godot_project/artifacts/`)** :
   - `artifacts/meshes/` — Pièces LDraw compilées (minifig, coiffure, casque, visière, sabre `64567`, droïde `30367b`, briques `3001`, `3003`, pentes `3039`, caisse, cristal, tenons).
   - `artifacts/actions/action_library.gd` — Poses et actions clés physiquement cohérentes.
   - `artifacts/ldraw_mesh_loader.gd` — Chargeur automatique avec shader ABS verni (`lego_abs_plastic.gdshader`, IOR 1.54, clearcoat, micro-grain).
3. **Vérification Visuelle Automatisée (`godot_project/tools/CaptureStudio.tscn`)** :
   - Génère automatiquement 6 captures d'écran HD dans `renders/qa/` (turntable face/3/4/profil/dos, fiche des 5 actions clés, gros plan briques LDraw, duel clash lock et vue d'ensemble arène) pour contrôle visuel systématique avant intégration.
