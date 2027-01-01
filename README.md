<div align="center">

# BrickTales Studio

**Le studio 3D open-source pour tout public et les enfants : crée tes propres jeux en briques et tes petits films d'animation !**

[![Godot 4.7](https://img.shields.io/badge/Godot-4.7%20Forward%2B-478CBF?logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Jolt Physics](https://img.shields.io/badge/Physique-Jolt%20Physics%203D-2EA043)](https://github.com/jrouwe/JoltPhysics)
[![LDraw CC BY 4.0](https://img.shields.io/badge/Briques-LDraw%20CC%20BY%204.0-F5C724)](https://www.ldraw.org/)
[![Tout Public & Enfants](https://img.shields.io/badge/Public-Familles%20%26%20Enfants-FF6B6B)](CODE_OF_CONDUCT.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

![Duel de sabres laser en briques dans le Hangar Spatial](docs/images/hero_duel_hangar.jpg)

*Projet indépendant 100 % gratuit, sans publicité et sans suivi — conçu en binôme parent-enfant pour apprendre la 3D, la physique, le jeu vidéo et le cinéma d'animation en s'amusant.*

</div>

---

## Galerie — Ce que tu peux déjà faire dans BrickTales Studio

| Sabres LED Polycarbonate (4 couleurs) | Pouvoir de la Force : Saisir & Jeter des objets ! |
| :---: | :---: |
| ![Vitrine des sabres laser LED en briques](docs/images/sabers_led_showcase.jpg) | ![Lévitation télékinétique d'une caisse LEGO avec la Force](docs/images/force_telekinesis.jpg) |
| **Grands Sauts Héroïques Jedi (Double-Saut)** | **Arène Hangar Spatial & Portail Violet** |
| ![Grand saut Jedi par-dessus le pont](docs/images/high_force_jump.jpg) | ![Vue d'ensemble du Hangar Spatial en briques](docs/images/arena_overview.jpg) |

### Analyse Mouvements & Transitions Fluides (QA Vidéo 10 FPS)

Tous les mouvements clés utilisent **Jolt Physics** + un **solveur de transitions du 2e ordre** (ressorts-amortisseurs par articulation), vérifiés image par image toutes les `0,1 s` :

| Coup Laser Diagonal 120° Rentrant (Haut-Droite → Bas-Gauche) | Pouvoir de la Force : Lévitation → Projection → Explosion Briques |
| :---: | :---: |
| ![Planche QA 10 FPS du coup laser diagonal 120 degrés](docs/images/qa_10fps_slash_120.jpg) | ![Planche QA 10 FPS du pouvoir de la Force et explosion en briques](docs/images/qa_10fps_force_throw.jpg) |

---

## Pour les Enfants & les Familles : Jouer en 3 étapes !

### 1. Installer Godot 4 (gratuit et léger, ~150 Mo)
Téléchargez **Godot Engine 4.4 ou 4.7+** sur [godotengine.org](https://godotengine.org/) (aucun compte requis).

### 2. Télécharger BrickTales Studio
```bash
git clone https://github.com/xaviercallens/BrickTalesStudio.git
cd BrickTalesStudio
```

### 3. Lancer la Démo Combat 3 Minutes & le Mode Jeu !
- **Sous Windows :** double-cliquez sur `lancer_demo_combat_3min.cmd` (ou ouvrez `godot_project/project.godot` dans Godot puis appuyez sur **`F5`**).
- **En ligne de commande :**
```bash
godot --path godot_project scenes/DuelDemo.tscn
```

### Commandes (Manette USB ou Clavier)

| Action | Manette USB | Clavier / Souris |
| :--- | :---: | :---: |
| **Passer du Film 3 min au Mode Jeu** | Bouton **`Start`** | Touche **`G`** |
| **Se déplacer** | Stick Gauche | **`Z Q S D`** ou Flèches |
| **Tourner la caméra** | Stick Droit | — |
| **Grand Saut Jedi & Double-Saut Salto** | Bouton **`A`** *(x2 en l'air !)* | **`Espace`** *(x2 en l'air !)* |
| **Coup Laser Diagonal 120°** | Bouton **`X`** ou **`RB`** | **`F`** ou Clic Gauche |
| **Pouvoir de la Force (Saisir → Jeter !)** | Bouton **`LB`** *(1er appui = saisir, 2e = jeter)* | **`E`** ou Clic Droit |
| **Salto d'esquive** | Bouton **`B`** | **`Maj` (Shift)** |
| **Changer de héros (Léo ↔ Zara)** | Bouton **`Y`** | **`Tab`** |
| **Pause / Acte suivant / Rejouer (Film)** | — | **`Espace`** / **`N`** / **`R`** |

---

## Inventer ta propre histoire (sans programmer !)

Chaque histoire est un simple fichier JSON facile à modifier (voir [story_engine/examples/duel_3min.json](story_engine/examples/duel_3min.json) ou [mission_sable_etoile.json](story_engine/examples/mission_sable_etoile.json)).
Tu peux valider ton scénario avec Python :

```bash
python story_engine/director.py story_engine/examples/duel_3min.json
```

---

## Feuille de Route (6 Étapes)

Voir le détail complet dans [docs/ROADMAP.md](docs/ROADMAP.md) et [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) :

- [x] **Étape 1 (`v0.1` → `v0.4`) :** 27 vraies pièces **LDraw CC BY 4.0**, personnages articulés, shader plastique ABS verni & sabres LED polycarbonate, **Jolt Physics**, transitions fluides du 2e ordre, **Coup Laser 120° rentrant**, **Grands Double-Sauts**, **Pouvoir de la Force (saisir & jeter des objets)**, démo chorégraphiée de 3:00 exactes, mode jeu manette USB et **studio QA vidéo 10 FPS**.
- [ ] **Étape 2 :** Voix françaises multi-personnages & Conteur IA bienveillant (filtrage enfant strict + contrôle parental + Ollama local / Gemini / TTS français).
- [ ] **Étape 3 :** Caméras cinéma avancées (`PhantomCamera`), fonderie `.glb` (LDraw / Blender) et mode co-op 2 joueurs (2 manettes USB).
- [ ] **Étape 4 :** **Consignes vocales en direct** au micro (*« Léo, saute sur le pont et soulève la caisse ! »*) exécutées immédiatement en 3D.
- [ ] **Étape 5 :** **Réalité Virtuelle & Réalité Mixte (Meta Quest 3S)** — poser le diorama en briques sur la table du salon ou entrer dedans à taille minifig !
- [ ] **Étape 6 :** **Studio de Court-Métrage Vocal** — dicter les scènes et les personnages à la voix, monter son petit film et l'exporter en **MP4**.

---

## Documentation & Outils

- [docs/ROADMAP.md](docs/ROADMAP.md) — Feuille de route complète des 6 étapes.
- [docs/IMPLEMENTATION_PLAN.md](docs/IMPLEMENTATION_PLAN.md) — Architecture globale du studio.
- [docs/PHYSICAL_BRICK_MODEL.md](docs/PHYSICAL_BRICK_MODEL.md) — Modèle physique réel LDraw (`1 LDU = 0,4 mm`) & conventions d'articulation.
- [docs/PHYSICS_AND_TRANSITIONS.md](docs/PHYSICS_AND_TRANSITIONS.md) — Comparatif Jolt Physics et solveur de transitions du 2e ordre.
- [docs/RESEARCH_AND_REPOS.md](docs/RESEARCH_AND_REPOS.md) — Meilleurs dépôts open-source LDraw, Blender, rigging et voix.
- [docs/RIGHTS_AND_LICENSES.md](docs/RIGHTS_AND_LICENSES.md) — Guide clair sur les droits, LDraw CC BY 4.0 et la propriété intellectuelle.
- [CONTRIBUTING.md](CONTRIBUTING.md) & [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) — Comment participer en famille ou comme développeur.

---

## Sécurité Enfants, Crédits & Licences

- **Code source & scènes originales :** Licence **MIT** ([LICENSE](LICENSE)).
- **Géométries de briques 3D (`godot_project/artifacts/meshes/`) :** Compilées depuis la bibliothèque officielle **LDraw Parts Library** ([ldraw.org](https://www.ldraw.org/)) sous licence **CC BY 4.0** — voir [CREDITS_LDRAW.md](godot_project/artifacts/meshes/CREDITS_LDRAW.md).
- **Respect des marques :** Projet indépendant open-source, non affilié, sponsorisé ni approuvé par The LEGO Group ni par Disney / Lucasfilm. Aucun contenu protégé par copyright tiers ni aucune clé secrète ne sont inclus dans ce dépôt.
