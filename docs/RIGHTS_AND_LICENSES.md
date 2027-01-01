# Droits, Licences Open-Source et Propriété Intellectuelle

Ce guide distingue clairement ce qui est **100 % libre et redistribuable** de ce qui relève de **l'usage familial strictement privé** afin que le projet reste propre, serein et respectueux des droits.

---

## 1. Licences des Briques et Outils Open-Source

| Ressource | Licence | Ce que vous avez le droit de faire | Obligation principale |
| :--- | :--- | :--- | :--- |
| **LDraw Parts Library** | **CC BY 4.0** (LDraw Contributor Agreement) | Copier, modifier, rendre en 3D, utiliser dans des jeux ou films (usage personnel **ou** commercial). | Créditer **LDraw.org** et les auteurs de pièces. Ne jamais importer de maillages extraits de jeux commerciaux (ex. jeux TT Games). |
| **Godot Engine 4.7** | **MIT** | Tout faire : jeux, films, outils, usage privé ou publication, zéro royalties. | Conserver la mention de licence MIT de Godot. |
| **Blender** | **GPL-3.0** | Gratuit et libre. Les créations produites (modèles `.glb`, vidéos, jeux) **vous appartiennent intégralement** (non soumises à la GPL). | La GPL s'applique uniquement si vous redistribuez une version modifiée de Blender ou des addons GPL. |
| **ImportLDraw / EpicFigRig / LeoCAD** | **GPL-3.0 / GPL-2.0** | Utiliser librement pour préparer vos modèles et animations. | Si vous modifiez et redistribuez le code du plugin, partager les modifications sous GPL. |
| **ldr_tools_blender** | **MIT / Apache-2.0** | Très permissif, utilisable dans tout pipeline. | Conserver la notice de licence. |
| **Poly Haven / Quaternius / Kenney** | **CC0 (Domaine public)** | Utilisation libre totale sans restriction. | Aucune obligation (crédit apprécié). |

---

## 2. Politique « Fair Play » de The LEGO Group

The LEGO Group protège ses marques (**LEGO®**, le logo rouge, la forme déposée de la minifigurine dans certains pays).

- **Usage privé à la maison :** créer des jeux et petits films pour jouer avec son fils en local ne pose aucun problème.
- **Si vous partagez ou publiez un jour le projet (GitHub public, YouTube, etc.) :**
  1. Ne pas utiliser le nom **LEGO** dans le titre du jeu/projet ni le logo rouge officiel (c'est pourquoi ce projet s'appelle **BrickTales Studio**).
  2. Ne pas laisser entendre un partenariat ou une approbation officielle (ajouter la mention : *« Projet indépendant non affilié ni approuvé par The LEGO Group »*).
  3. Utiliser des personnages originaux en briques ou des formes stylisées libres si vous envisagez une diffusion publique large.

---

## 3. Le cas spécifique de Star Wars (Disney / Lucasfilm)

C'est le point juridique le plus strict : **Star Wars** (noms, personnages, vaisseaux iconiques comme X-Wing / Faucon Millenium / TIE Fighter, musiques, sons officiels) appartient à **Disney / Lucasfilm**.

| Scénario | Statut pratique | Recommandation |
| :--- | :--- | :--- |
| **Usage strictement privé en famille** (sur votre PC local, non publié, non monétisé) | Toléré / sphère privée familiale | Placer les modèles `.mpd`/`.glb` Star Wars uniquement dans `assets/private_family/` (exclu de Git via `.gitignore`). |
| **Publication gratuite en ligne** (GitHub, YouTube, itch.io) | **Risque élevé** de retrait DMCA / blocage droits d'auteur | **Ne pas publier** d'assets, noms, musiques ou personnages Star Wars. Utiliser notre univers original *« Galaxie des Briques »* (chevaliers stellaires, sabres plasma, droïdes cubiques, chasseurs modulaires originaux). |
| **Usage commercial / monétisation** | **Interdit** sans licence officielle Disney & LEGO | Strictement réservé aux créations 100 % originales + assets CC0 / LDraw crédités. |

---

## 4. Règle d'hygiène adoptée dans ce dépôt

Nous séparons physiquement le code et les assets dès le départ :
- `godot_project/`, `story_engine/`, `assets/open_cc0/` → **100 % propres, originaux et partageables** (univers spatial original inspiré du genre *space opera* en briques).
- `assets/private_family/` → **Ignoré par Git (`.gitignore`)** pour vos essais personnels à la maison avec votre fils.
- **Jamais d'extraction de fichiers depuis des jeux commerciaux existants** : uniquement des créations communautaires LDraw, vos propres constructions LeoCAD/Studio, et des assets libres CC0.
