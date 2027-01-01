# Recherche Moteur Physique & Transitions Fluides — BrickTales Studio

Ce document synthétise le choix du **moteur physique 3D** et du **système de transitions articulaires** retenus pour obtenir des mouvements LEGO fluides, naturels et physiquement cohérents.

---

## 1. Comparaison des Moteurs Physiques 3D pour Godot 4.7

| Moteur Physique | Intégration Godot 4.7 | Points forts | Limites | Verdict BrickTales |
| :--- | :--- | :--- | :--- | :--- |
| **Jolt Physics** *(C++, Jorrit Rouwe)* | **Natif intégré** (`3d/physics_engine="Jolt Physics"`) | 3 à 4× plus rapide que GodotPhysics3D, glissement `CharacterBody3D` sans blocage sur les marches de briques, solveur de contraintes et ressorts-amortisseurs mathématiquement stable, parfait pour les explosions de briques `RigidBody3D` et la télékinésie. | `Area3D` ignore les corps statiques par défaut (sans impact pour nos tenons/personnages). | **RETENU (Principal)** |
| **GodotPhysics3D** | Natif historique | Zéro config. | Micro-blocages sur les jonctions de briques, stabilisation Baumgarte sujette aux rebonds brusques. | Remplacé par Jolt |
| **Bullet** | Supprimé de Godot 4 | Historique Godot 3. | Plus maintenu dans Godot 4.4–4.7. | Écarté |
| **MuJoCo** | Externe (GDExtension, déjà utilisé dans `SocrateAI-Scientific-Robotics`) | Contraintes souples, biomécanique, RL robotique. | Trop lourd / non arcade pour un jeu de combat/plateforme 60 FPS en temps réel. | Réservé à la robotique |

---

## 2. Architecture des Transitions Fluides : Cross-Fade + Dynamique de Ressort du 2e Ordre (Inertialisation)

Une interpolation linéaire classique (`lerp(a, b, delta * 12)`) possède une accélération infinie à `t = 0` et aucune inertie : lors d'un changement d'action (`garde` → `coup laser 120°` → `saut` → `garde`), le personnage « casse » visuellement son élan.

Notre architecture (`godot_project/artifacts/actions/spring_dynamics.gd` + `action_library.gd`) combine **trois mécanismes complémentaires** :

1. **Catalogue d'artefacts de mouvements clés (`motion_catalog.json`)** :
   - Chaque mouvement clé (`guard`, `slash_diag_120`, `slash_left`, `overhead_strike`, `block`, `clash_lock`, `jump_flip`, `force_lift`, `force_throw`, `spin_attack`, `walk`, `run`, `dodge_back`, `knockback`, `bow`, `cheer`) définit explicitement :
     - Sa durée de cycle, ses phases (`anticipation` → `frappe / action` → `amorti / retour`),
     - Son temps de fondu enchaîné (`xfade_sec`, ex. `0.22 s`),
     - Ses paramètres physiques de ressort-amortisseur `(freq_hz, damping_zeta, response_r)`.
2. **Fondu enchaîné avec préservation de pose (Cross-Fade Smoothstep)** :
   - À chaque changement d'action, la pose précédente est échantillonnée et fondue en douceur (courbe `smoothstep` $3t^2 - 2t^3$) vers la nouvelle action sur `xfade_sec`.
   - Les rotations complètes (`jump_flip`, `spin_attack`) se déroulent proprement modulo $2\pi$ vers `0` à l'atterrissage (zéro saut d'angle !).
3. **Dynamique du 2e ordre (`SecondOrderSpring`, $\ddot{y} + 2\zeta\omega \dot{y} + \omega^2 y = \omega^2 (x + r\dot{x}/\omega)$)** :
   - Appliquée à **chaque articulation** (hauteur du corps, torse, tête, épaules gauche/droite, poignet/sabre, jambes, cape).
   - Donne un vrai **poids mécanique**, une légère **anticipation**, un **suivi d'élan (follow-through)** naturel sur la cape et le sabre, et des transitions 100 % continues en position **et en vitesse** ($C^1$).

---

## 3. Spécification du Coup Laser Diagonal 120° (`slash_diag_120`)

Coup signature de haut en bas et de droite à gauche avec **angle rentrant de 120°** :
1. **Armement / Anticipation (`0.00 → 0.24`)** : torsion du buste vers la droite, bras droit levé haut-droite (`+60°` au-dessus de l'horizontale, écarté à droite `+X`), genoux fléchis pour charger l'élan.
2. **Frappe Diagonale 120° Rentrante (`0.24 → 0.62`)** : balayage accéléré de **Haut-Droite (`+60°`, `+X`) → Centre → Bas-Gauche rentrant (`-60°`, `-X`, soit une amplitude totale exacte de `120°`)**, accompagné d'une **traînée plasma diagonale progressive** (`arc_progress` dans `saber_slash_arc.gdshader`) qui se dessine exactement dans le sillage de la lame.
3. **Amorti & Retour en Garde (`0.62 → 1.00`)** : décélération amortie du poignet et de la cape, puis transition naturelle vers la garde.

---

## 4. Pipeline QA Vidéo & Analyse d'Images à 10 FPS

Le studio QA vidéo (`godot_project/tools/CaptureMotionQA.tscn` + `tools/build_qa_videos.py`) :
1. Enregistre **4 courtes vidéos** (3 à 4 secondes chacune) couvrant les mouvements clés et leurs transitions sur la RTX 2070 (Godot Forward+ + Jolt Physics).
2. Extrait une **séquence exacte à 10 images par seconde (10 FPS)** (`t = 0.0s, 0.1s, 0.2s, ...`), génère des **planches chronologiques annotées** + les vidéos `.mp4` / `.gif` dans `renders/qa_videos/`.
3. Permet une vérification visuelle systématique image par image (toutes les 0,1 s) de la cohérence des trajectoires, de l'angle de 120°, des sauts et de la fluidité des transitions.
