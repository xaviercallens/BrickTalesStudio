"""Générateur déterministe du catalogue open-source BrickTales Studio :
- 100 personnages LEGO LDraw uniques répartis en 6 catégories thématiques
- 10 scènes 3D thématiques pré-configurées pour la Galerie Carrousel et le Conteur IA vocal.

Univers 100 % originaux et tout public (MIT + pièces LDraw CC BY 4.0).
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any, Dict, List

ROOT_DIR = Path(__file__).resolve().parent.parent
OUT_DIR = ROOT_DIR / "story_engine" / "catalog"

CATEGORIES: List[Dict[str, str]] = [
    {"id": "galaxie", "label": "Galaxie & Sabres", "color": "#1898FF", "icon": "⚡", "desc": "Chevaliers des étoiles, pilotes et droïdes lumineux"},
    {"id": "cubique", "label": "Monde Cubique", "color": "#2ECC71", "icon": "⛏", "desc": "Mineurs, bâtisseurs et aventuriers à tête cubique"},
    {"id": "corsaires", "label": "Corsaires & Trésors", "color": "#E67E22", "icon": "⚓", "desc": "Capitaines, moussaillons et chasseurs de coffres"},
    {"id": "ingenieurs", "label": "Ingénieurs & Fusées", "color": "#F1C40F", "icon": "🔧", "desc": "Inventeurs, roboticiens, mécanos et astronautes"},
    {"id": "super_heros", "label": "Super-Héros", "color": "#E74C3C", "icon": "🛡", "desc": "Armures volantes, boucliers et pouvoirs cosmiques"},
    {"id": "rigolos", "label": "Rigolos & Super Génial", "color": "#C050FF", "icon": "🎸", "desc": "Héros drôles de chantier, chefs, DJ et magiciens"},
]

SCENES_10: List[Dict[str, Any]] = [
    {
        "id": "galaxie_hangar",
        "name": "Hangar Spatial des Sabres",
        "category": "galaxie",
        "tagline": "Pont brillant, navette garée, cristal d'énergie et portail violet lumineux.",
        "keywords": ["espace", "galaxie", "sabre", "hangar", "etoile", "star", "vaisseau", "jedi", "force"],
        "sky_top": "#1E3256",
        "sky_horizon": "#547AB2",
        "floor_color": "#3C4C66",
        "accent_color": "#28C8FF",
        "default_heroes": ["leo", "zara", "brik2"],
    },
    {
        "id": "monde_cubique",
        "name": "Vallée Cubique & Mine d'Émeraude",
        "category": "cubique",
        "tagline": "Collines d'herbe en briques, sapins, cascades bleues et blocs de diamant et d'émeraude !",
        "keywords": ["minecraft", "cube", "cubique", "mine", "pioche", "diamant", "emeraude", "bloc", "creeper"],
        "sky_top": "#4A9EF5",
        "sky_horizon": "#B4E2FF",
        "floor_color": "#45A848",
        "accent_color": "#2EE898",
        "default_heroes": ["cube_alex", "cube_clara", "cube_robot8"],
    },
    {
        "id": "baie_corsaires",
        "name": "Baie des Corsaires & Île au Trésor",
        "category": "corsaires",
        "tagline": "Ponton de galion en bois, mer turquoise, palmiers et coffres remplis d'or !",
        "keywords": ["pirate", "corsaire", "bateau", "galion", "mer", "ile", "tresor", "caraibes", "coffre"],
        "sky_top": "#2E86DE",
        "sky_horizon": "#FFD89B",
        "floor_color": "#E6C78B",
        "accent_color": "#F5B81D",
        "default_heroes": ["pir_barbe", "pir_elena", "pir_perroquet"],
    },
    {
        "id": "atelier_ingenieurs",
        "name": "Atelier Spatial des Ingénieurs",
        "category": "ingenieurs",
        "tagline": "Pas de tir avec fusée géante, parabole radar, établis techniques et robots.",
        "keywords": ["ingenieur", "fusee", "robot", "atelier", "mecanique", "science", "construire", "laboratoire"],
        "sky_top": "#2A477A",
        "sky_horizon": "#84B0E8",
        "floor_color": "#5A6778",
        "accent_color": "#FF9F1A",
        "default_heroes": ["ing_max", "ing_ada", "ing_thomas"],
    },
    {
        "id": "metropole_heros",
        "name": "Tour de la Métropole des Super-Héros",
        "category": "super_heros",
        "tagline": "Héliport lumineux au sommet de la tour des héros avec balises d'énergie !",
        "keywords": ["super", "heros", "avenger", "ville", "tour", "metropole", "bouclier", "armure", "eclair"],
        "sky_top": "#2C4A88",
        "sky_horizon": "#FF9A6C",
        "floor_color": "#435066",
        "accent_color": "#FF3B4E",
        "default_heroes": ["sup_solaire", "sup_bouclier", "sup_eclair"],
    },
    {
        "id": "cite_super_genial",
        "name": "Place « Tout est Super Génial ! »",
        "category": "rigolos",
        "tagline": "Grand arc-en-ciel de briques, chantier joyeux, scène de concert et couleurs pop !",
        "keywords": ["genial", "film", "rigolo", "drole", "chantier", "arc-en-ciel", "concert", "fete", "danse", "emmet"],
        "sky_top": "#3FA9F5",
        "sky_horizon": "#FFE299",
        "floor_color": "#5C6B80",
        "accent_color": "#FF4FD8",
        "default_heroes": ["rig_emile", "rig_chat", "rig_dj"],
    },
    {
        "id": "chateau_chevaliers",
        "name": "Cour du Château de Briques",
        "category": "super_heros",
        "tagline": "Remparts crénelés, donjon, drapeaux royaux et grand tournoi amical !",
        "keywords": ["chateau", "chevalier", "roi", "reine", "dragon", "tournoi", "medieval", "epee"],
        "sky_top": "#3B7BD6",
        "sky_horizon": "#CFE7FF",
        "floor_color": "#7D8590",
        "accent_color": "#E5A823",
        "default_heroes": ["rig_roi", "sup_protecteur", "rig_magicien"],
    },
    {
        "id": "temple_jungle",
        "name": "Temple Doré de la Jungle",
        "category": "corsaires",
        "tagline": "Pyramide en briques sable, forêt de palmiers et cristal mystérieux !",
        "keywords": ["jungle", "temple", "pyramide", "foret", "aventure", "explorateur", "dino"],
        "sky_top": "#2E7D6F",
        "sky_horizon": "#B8E6A8",
        "floor_color": "#5E8C42",
        "accent_color": "#FFD43B",
        "default_heroes": ["rig_dino", "pir_oceane", "cube_emeraude"],
    },
    {
        "id": "base_polaire",
        "name": "Base Polaire des Explorateurs",
        "category": "ingenieurs",
        "tagline": "Banquise brillante, cristaux de glace bleus, station radar orange fluo !",
        "keywords": ["glace", "neige", "polaire", "arctique", "hiver", "froid", "banquise"],
        "sky_top": "#2B5E9E",
        "sky_horizon": "#D8F2FF",
        "floor_color": "#DCEEF8",
        "accent_color": "#FF6A1A",
        "default_heroes": ["ing_luna", "sup_glace", "ing_sam"],
    },
    {
        "id": "circuit_turbo",
        "name": "Arène Circuit Turbo Néon",
        "category": "rigolos",
        "tagline": "Piste de course futuriste, arches néon cyan/magenta et podium des champions !",
        "keywords": ["course", "voiture", "turbo", "circuit", "vitesse", "neon", "podium", "sport"],
        "sky_top": "#23255C",
        "sky_horizon": "#7B4BB8",
        "floor_color": "#343B4E",
        "accent_color": "#00F0FF",
        "default_heroes": ["ing_turbo", "sup_vitesse", "rig_disco"],
    },
]


def _make_char(
    cid: str,
    name: str,
    category: str,
    archetype: str,
    primary: str,
    accent: str,
    legs: str,
    head_style: str,
    torso_style: str,
    hat: str,
    hat_color: str,
    weapon: str,
    saber_color: str,
    cape_color: str,
    voice_role: str,
    signature_action: str,
    power: str,
    catchphrase: str,
) -> Dict[str, Any]:
    return {
        "id": cid,
        "name": name,
        "category": category,
        "archetype": archetype,
        "primary_color": primary,
        "accent_color": accent,
        "legs_color": legs,
        "head_style": head_style,
        "torso_style": torso_style,
        "hat": hat,
        "hat_color": hat_color,
        "weapon": weapon,
        "saber_color": saber_color,
        "cape_color": cape_color,
        "voice_role": voice_role,  # "leo" (Remy HD) | "zara" (Vivienne HD) | "brik2" (Eloise + bip-boup)
        "signature_action": signature_action,
        "power": power,
        "catchphrase": catchphrase,
    }


def build_100_characters() -> List[Dict[str, Any]]:
    chars: List[Dict[str, Any]] = []

    # ── 1. GALAXIE & SABRES (18 personnages — inspiration Star Wars) ─────────
    gal_specs = [
        ("leo", "Léo le Chevalier", "knight", "#1252C4", "#F5C724", "#18325E", "leo", "leo", "hair_leo", "#4E2D15", "saber", "#1498FF", "", "leo", "slash_diag_120", "Sabre Cyan & Force", "En garde ! La Force des briques est avec nous !"),
        ("zara", "Capitaine Zara", "captain", "#D61E2A", "#171B24", "#161922", "zara", "zara", "helmet_visor", "#14171F", "saber", "#FF1828", "#A81420", "zara", "slash_diag_120", "Sabre Cramoisi & Salto", "Toujours prête pour un duel galactique !"),
        ("brik2", "BRIK-2 le Droïde", "droid", "#F4F6FA", "#1E56C5", "#F4F6FA", "leo", "plain", "none", "#1E56C5", "none", "#000000", "", "brik2", "droid_spin", "Radar Turbo & Bip-Boup", "Bip-boup ! Tous les systèmes sont super prêts !"),
        ("gal_solaire", "Maître Solaire", "knight", "#E8B923", "#FFF3C4", "#5C421C", "smile", "leo", "hair_male", "#E8ECEF", "saber", "#20E860", "#4A3618", "leo", "force_lift", "Force Solaire & Sabre Vert", "Calme et lumière guident chaque brique !"),
        ("gal_nova", "Nova la Pilote", "captain", "#FF6B1A", "#FFFFFF", "#2B3A52", "zara", "zara", "helmet_visor", "#FFFFFF", "saber", "#22D4FF", "", "zara", "jump_flip", "Vol Hyperespace", "Hyperpropulsion engagée, accrochez-vous !"),
        ("gal_z9", "Droïde Z-9 Doré", "droid", "#F5C724", "#C48A10", "#F5C724", "leo", "plain", "none", "#C48A10", "none", "#000000", "", "brik2", "droid_spin", "Traducteur 6 Millions Langues", "Bip-salut ! Je connais un million d'histoires !"),
        ("gal_emeraude", "Gardienne Émeraude", "knight", "#179A52", "#F5C724", "#124228", "zara", "leo", "hair_female", "#3A2212", "saber", "#22F068", "#0F5E34", "zara", "slash_diag_120", "Lame Émeraude", "Personne ne passe sans mon sourire !"),
        ("gal_amethyste", "Chevalier Améthyste", "knight", "#6D28D9", "#F5C724", "#2E1065", "shades", "hero", "hair_male", "#18181B", "saber", "#D938FF", "#4C1D95", "leo", "spin_attack", "Tourbillon Violet", "Attention à ma lame améthyste !"),
        ("gal_comete", "Pilote Comète", "knight", "#0EA5E9", "#F8FAFC", "#1E3A5F", "smile", "hero", "helmet", "#0284C7", "saber", "#38BDF8", "", "leo", "jump_flip", "Turbo Réacteur", "Vitesse lumière activée !"),
        ("gal_astral", "Sage Astral", "knight", "#334155", "#38BDF8", "#1E293B", "leo", "knight", "wizard", "#1E3A8A", "saber", "#00E5FF", "#1E3A8A", "leo", "force_lift", "Lévitation Géante", "Même la plus grosse brique devient légère !"),
        ("gal_beep7", "Droïde BEEP-7 Rouge", "droid", "#E53935", "#FFFFFF", "#E53935", "leo", "plain", "none", "#E53935", "none", "#000000", "", "brik2", "droid_spin", "Éclaireur Express", "Bip-turbo ! J'ai repéré le cristal !"),
        ("gal_nebuleuse", "Éclaireuse Nébuleuse", "captain", "#EC4899", "#FDE047", "#3B0764", "zara", "zara", "hair_female", "#9333EA", "saber", "#FF4FD8", "#701A75", "zara", "spin_attack", "Saut Étoile Filante", "Attrapez-moi entre deux étoiles !"),
        ("gal_stella", "Princesse Stella", "captain", "#F8FAFC", "#38BDF8", "#CBD5E1", "zara", "plain", "crown", "#F5C724", "saber", "#38BDF8", "#2563EB", "zara", "hero_super_pose", "Bouclier Lumière", "Ensemble, on protège toute la galaxie !"),
        ("gal_cobalt", "Commandant Cobalt", "captain", "#1D4ED8", "#E2E8F0", "#0F172A", "shades", "hero", "helmet_visor", "#1D4ED8", "saber", "#60A5FA", "#1E3A8A", "leo", "block", "Défense Invincible", "Boucliers d'énergie à cent pour cent !"),
        ("gal_meca4", "Droïde MÉCA-4 Vert", "droid", "#22C55E", "#14532D", "#22C55E", "leo", "plain", "none", "#16A34A", "none", "#000000", "", "brik2", "droid_spin", "Réparation Instantanée", "Bip-clic ! Vaisseau réparé en trois secondes !"),
        ("gal_orion", "Apprenti Orion", "knight", "#F59E0B", "#1E293B", "#78350F", "smile", "leo", "hair_leo", "#92400E", "saber", "#22E588", "", "leo", "slash_diag_120", "Double Saut Agile", "Regarde mon super double-saut !"),
        ("gal_plasma", "Championne Plasma", "captain", "#14B8A6", "#F8FAFC", "#134E4A", "zara", "hero", "helmet", "#0F766E", "saber", "#2DD4BF", "#0D9488", "zara", "slash_diag_120", "Arc Plasma", "Précision et vitesse de la lumière !"),
        ("gal_hyper", "Gardien Hyperespace", "knight", "#4F46E5", "#FACC15", "#1E1B4B", "leo", "knight", "helmet_visor", "#312E81", "saber", "#A855F7", "#3730A3", "leo", "force_throw", "Projection Cosmique", "En route vers de nouvelles planètes !"),
    ]
    for s in gal_specs:
        chars.append(_make_char(s[0], s[1], "galaxie", *s[2:]))

    # ── 2. MONDE CUBIQUE (16 personnages — inspiration Minecraft LEGO) ───────
    cub_specs = [
        ("cube_alex", "Alex le Mineur Cubique", "knight", "#2AA6C8", "#7A4F2B", "#3B429F", "cube", "plain", "none", "#4A2E14", "pickaxe", "#000000", "", "leo", "mine_swing", "Pioche Diamant", "Allez, on creuse pour trouver des diamants !"),
        ("cube_clara", "Clara la Bâtisseuse", "knight", "#5DBB47", "#D97706", "#5C4033", "cube", "eng", "none", "#D97706", "pickaxe", "#000000", "", "zara", "mine_swing", "Construction Turbo", "En dix blocs, je construis une super maison !"),
        ("cube_forgeron", "Forgeron Diamant", "knight", "#38BDF8", "#1E293B", "#0369A1", "cube", "knight", "helmet", "#0EA5E9", "sword", "#000000", "", "leo", "slash_diag_120", "Épée Diamant", "Rien de plus solide que le diamant cubique !"),
        ("cube_emeraude", "Gardien Émeraude", "knight", "#10B981", "#FDE047", "#065F46", "cube", "knight", "crown", "#34D399", "sword", "#000000", "#047857", "leo", "hero_super_pose", "Protection du Village", "Le village cubique est bien gardé !"),
        ("cube_redstone", "Ingénieure Redstone", "knight", "#DC2626", "#F8FAFC", "#450A0A", "cube", "eng", "hardhat", "#EF4444", "wrench", "#000000", "", "zara", "engineer_build", "Circuits Rouges", "Un piston ici, un levier là, et hop !"),
        ("cube_alchimiste", "Alchimiste Cubique", "knight", "#8B5CF6", "#F472B6", "#3B0764", "cube", "plain", "wizard", "#6D28D9", "pickaxe", "#000000", "#5B21B6", "zara", "force_lift", "Potions de Saut", "Une potion de super-saut pour toute l'équipe !"),
        ("cube_bucheron", "Bûcheron Pixel", "knight", "#B45309", "#EF4444", "#1E3A8A", "cube", "eng", "none", "#78350F", "pickaxe", "#000000", "", "leo", "mine_swing", "Coupe Express", "Du bois frais pour notre cabane géante !"),
        ("cube_etoiles", "Chasseuse d'Étoiles Cube", "knight", "#1D4ED8", "#FACC15", "#172554", "cube", "hero", "none", "#1E40AF", "sword", "#000000", "#1E3A8A", "zara", "jump_flip", "Boussole Magique", "Suivez la carte cubique vers la montagne !"),
        ("cube_fermiere", "Fermière des Blocs", "knight", "#EAB308", "#22C55E", "#713F12", "cube", "eng", "hardhat", "#FACC15", "pickaxe", "#000000", "", "zara", "super_genial_dance", "Récolte Dorée", "Des carottes et du blé en briques pour tous !"),
        ("cube_obsidienne", "Chevalier Obsidienne", "knight", "#312E81", "#A855F7", "#0F172A", "cube", "knight", "knight_helm", "#1E1B4B", "sword", "#000000", "#4C1D95", "leo", "slash_diag_120", "Armure Obsidienne", "Même un volcan ne me fait pas peur !"),
        ("cube_caverne", "Guide des Cavernes", "knight", "#F97316", "#FDE047", "#431407", "cube", "eng", "hardhat", "#FB923C", "pickaxe", "#000000", "", "leo", "mine_swing", "Lampe Torche", "J'éclaire la grotte aux cristaux !"),
        ("cube_chevaliere", "Chevalière d'Or Cubique", "knight", "#F59E0B", "#FFFBEB", "#92400E", "cube", "knight", "knight_helm", "#FBBF24", "shield", "#000000", "#D97706", "zara", "block", "Bouclier d'Or", "Je protège nos constructions en briques !"),
        ("cube_robot8", "Robot Cube-8", "droid", "#22C55E", "#15803D", "#22C55E", "cube", "plain", "none", "#16A34A", "none", "#000000", "", "brik2", "droid_spin", "Trieur de Blocs", "Bip-bloc ! Cent briques empilées en un éclair !"),
        ("cube_pecheur", "Pêcheur de Briques", "knight", "#0284C7", "#F8FAFC", "#0C4A6E", "cube", "plain", "none", "#0369A1", "pickaxe", "#000000", "", "leo", "cheer", "Pêche au Trésor", "J'ai pêché un coffre en briques bleues !"),
        ("cube_piston", "Inventrice Piston", "knight", "#EC4899", "#FDE047", "#831843", "cube", "eng", "hardhat", "#F472B6", "wrench", "#000000", "", "zara", "engineer_build", "Ascenseur Secret", "Appuie sur le bouton pour ouvrir le passage !"),
        ("cube_magicien", "Enchanteur Cubique", "knight", "#6366F1", "#38BDF8", "#1E1B4B", "cube", "plain", "wizard", "#4338CA", "sword", "#000000", "#3730A3", "leo", "force_lift", "Pioche Enchantée", "Abracadabra ! Vos outils brillent de magie !"),
    ]
    for s in cub_specs:
        chars.append(_make_char(s[0], s[1], "cubique", *s[2:]))

    # ── 3. CORSAIRES & TRÉSORS (16 personnages — inspiration Pirates des Caraïbes)
    pir_specs = [
        ("pir_barbe", "Capitaine Barbe-Brique", "captain", "#7C2D12", "#F5C724", "#1C1917", "leo", "pirate", "pirate", "#1C1917", "cutlass", "#000000", "#7F1D1D", "leo", "pirate_flourish", "Sabre d'Abordage", "Mille briques ! Hissez les voiles vers le trésor !"),
        ("pir_elena", "Corsaire Éléna", "captain", "#BE123C", "#FDE047", "#1F2937", "zara", "pirate", "pirate", "#111827", "cutlass", "#000000", "#9F1239", "zara", "pirate_flourish", "Escrime Éclair", "La boussole indique l'île aux merveilles !"),
        ("pir_tim", "Moussaillon Tim", "knight", "#DC2626", "#FFFFFF", "#1E3A8A", "smile", "pirate", "hair_leo", "#78350F", "cutlass", "#000000", "", "leo", "jump_flip", "Saut de Mât", "Terre en vue ! Je vois le palmier doré !"),
        ("pir_perroquet", "Perroquet-Bot Coco", "droid", "#EF4444", "#FACC15", "#22C55E", "leo", "plain", "none", "#EF4444", "none", "#000000", "", "brik2", "droid_spin", "Longue-Vue Radar", "Bip-croa ! Trésor détecté à tribord !"),
        ("pir_oceane", "Cartographe Océane", "captain", "#0284C4", "#FDE047", "#0F172A", "zara", "pirate", "hair_female", "#3E2723", "cutlass", "#000000", "", "zara", "hero_super_pose", "Carte Secrète", "J'ai déchiffré la carte au trésor !"),
        ("pir_ruby", "Canonnière Ruby", "captain", "#991B1B", "#F59E0B", "#292524", "zara", "pirate", "pirate", "#450A0A", "cutlass", "#000000", "", "zara", "pirate_flourish", "Confettis Géants", "Feu de confettis colorés sur le pont !"),
        ("pir_sol", "Navigateur Sol", "knight", "#D97706", "#FEF3C7", "#451A03", "shades", "pirate", "hair_male", "#1C1917", "cutlass", "#000000", "", "leo", "guard", "Cap aux Étoiles", "Vent favorable, on file sur les vagues !"),
        ("pir_or", "Trésorier Pièce-d'Or", "knight", "#EAB308", "#78350F", "#422006", "smile", "pirate", "pirate", "#713F12", "cutlass", "#000000", "", "leo", "cheer", "Coffre Infini", "Regardez tous ces tenons dorés qui brillent !"),
        ("pir_sirene", "Capitaine Sirène", "captain", "#06B6D4", "#A855F7", "#0E7490", "zara", "pirate", "crown", "#38BDF8", "cutlass", "#000000", "#0891B2", "zara", "force_lift", "Vague Magique", "Les dauphins de briques nagent avec nous !"),
        ("pir_ecume", "Matelot Écume", "knight", "#2563EB", "#FFFFFF", "#1E293B", "smile", "pirate", "hair_male", "#D97706", "cutlass", "#000000", "", "leo", "run", "Nœuds Marins", "Amarrons le galion près de la plage !"),
        ("pir_sabreor", "Duelliste Sabre-d'Or", "captain", "#1E293B", "#FACC15", "#0F172A", "shades", "pirate", "pirate", "#0F172A", "cutlass", "#000000", "#B45309", "leo", "pirate_flourish", "Parade Royale", "Un duel amical pour le titre de champion !"),
        ("pir_coffre", "Gardienne du Coffre", "captain", "#15803D", "#FACC15", "#14532D", "zara", "pirate", "pirate", "#14532D", "shield", "#000000", "", "zara", "block", "Bouclier Écaille", "Seuls les vrais amis ouvrent ce coffre !"),
        ("pir_bricole", "Pirate Bricoleur", "knight", "#EA580C", "#FDE047", "#431407", "smile", "eng", "pirate", "#7C2D12", "wrench", "#000000", "", "leo", "engineer_build", "Réparation Galion", "J'ai mis des turbos sur notre bateau pirate !"),
        ("pir_vague", "Moussaillonne Vague", "knight", "#0EA5E9", "#FDE047", "#0C4A6E", "zara", "pirate", "hair_female", "#F59E0B", "cutlass", "#000000", "", "zara", "jump_flip", "Glisse sur Pont", "À l'abordage de la grande aventure !"),
        ("pir_reine", "Reine des Îles", "captain", "#9333EA", "#FACC15", "#3B0764", "zara", "pirate", "crown", "#FACC15", "cutlass", "#000000", "#6B21A8", "zara", "hero_super_pose", "Couronne des Mers", "Bienvenue dans la Baie des Corsaires !"),
        ("pir_gentil", "Capitaine Phare-Bleu", "captain", "#14B8A6", "#CCFBF1", "#115E59", "leo", "pirate", "pirate", "#0F766E", "cutlass", "#000000", "#0D9488", "leo", "pirate_flourish", "Lanterne Magique", "Ma lanterne guide tous les navires la nuit !"),
    ]
    for s in pir_specs:
        chars.append(_make_char(s[0], s[1], "corsaires", *s[2:]))

    # ── 4. INGÉNIEURS & INVENTEURS (16 personnages) ──────────────────────────
    ing_specs = [
        ("ing_max", "Ingénieur Max", "knight", "#F59E0B", "#1E3A8A", "#1E40AF", "smile", "eng", "hardhat", "#FACC15", "wrench", "#000000", "", "leo", "engineer_build", "Clé Universelle", "Avec de bonnes briques et une idée, tout fonctionne !"),
        ("ing_ada", "Professeure Ada", "captain", "#F8FAFC", "#0284C7", "#334155", "zara", "eng", "hair_female", "#27272A", "wrench", "#000000", "", "zara", "engineer_build", "Code & Algorithmes", "J'ai programmé le robot pour nous aider !"),
        ("ing_lea", "Roboticienne Léa", "knight", "#0EA5E9", "#F59E0B", "#1E293B", "zara", "eng", "hardhat", "#38BDF8", "wrench", "#000000", "", "zara", "force_lift", "Bras Robotique", "Attention, prototype de bras géant activé !"),
        ("ing_turbo", "Mécanicien Turbo", "knight", "#EF4444", "#FACC15", "#1F2937", "shades", "eng", "hardhat", "#EF4444", "wrench", "#000000", "", "leo", "engineer_build", "Moteur Fusée", "Trois coups de clé et ça file à mach dix !"),
        ("ing_thomas", "Astronaute Thomas", "captain", "#F8FAFC", "#2563EB", "#E2E8F0", "smile", "hero", "helmet_visor", "#F8FAFC", "wrench", "#000000", "", "leo", "jump_flip", "Saut Lunaire", "Décollage dans trois, deux, un… zéro !"),
        ("ing_bulle", "Chimiste Bulle", "knight", "#A855F7", "#4ADE80", "#3B0764", "zara", "plain", "hair_female", "#9333EA", "wrench", "#000000", "", "zara", "cheer", "Bulles Lumineuses", "Regardez cette réaction brillante et sans danger !"),
        ("ing_archi", "Architecte Briques", "knight", "#2563EB", "#FACC15", "#1E3A8A", "leo", "eng", "hardhat", "#FFFFFF", "wrench", "#000000", "", "leo", "engineer_build", "Plans 3D", "On va bâtir un pont plus haut que les nuages !"),
        ("ing_sam", "Pilote d'Essai Sam", "knight", "#F97316", "#F8FAFC", "#1E293B", "shades", "hero", "helmet_visor", "#F97316", "wrench", "#000000", "", "leo", "jump_flip", "Ailes Solaires", "Test de vol réussi à cent pour cent !"),
        ("ing_pixel", "Informaticienne Pixel", "knight", "#14B8A6", "#FDE047", "#0F172A", "zara", "hero", "hair_female", "#0D9488", "wrench", "#000000", "", "zara", "engineer_build", "Hologrammes", "J'affiche le plan holographique en direct !"),
        ("ing_energie", "Docteure Énergie", "captain", "#22C55E", "#F8FAFC", "#14532D", "zara", "eng", "hardhat", "#22C55E", "wrench", "#000000", "", "zara", "force_lift", "Batterie Solaire", "Énergie propre et infinie pour toute la base !"),
        ("ing_fusee", "Inventeur Fusée", "knight", "#E11D48", "#F8FAFC", "#1E293B", "smile", "eng", "hardhat", "#F8FAFC", "wrench", "#000000", "", "leo", "cheer", "Mini-Propulseurs", "Ma fusée en briques est prête pour Mars !"),
        ("ing_etincelle", "Soudeuse Étincelle", "knight", "#EA580C", "#FACC15", "#292524", "zara", "eng", "helmet_visor", "#EA580C", "wrench", "#000000", "", "zara", "engineer_build", "Soudure Laser", "Des briques assemblées au millimètre !"),
        ("ing_chronos", "Horloger Chronos", "knight", "#B45309", "#FDE047", "#451A03", "leo", "knight", "hair_male", "#94A3B8", "wrench", "#000000", "", "leo", "guard", "Engrenages d'Or", "Chaque rouage tourne en parfaite harmonie !"),
        ("ing_volt", "Électricien Volt", "knight", "#EAB308", "#0284C7", "#1E3A8A", "shades", "eng", "hardhat", "#EAB308", "wrench", "#000000", "", "leo", "engineer_build", "Éclair Néon", "J'allume toutes les LED du studio !"),
        ("ing_cristal", "Géologue Cristal", "knight", "#06B6D4", "#F59E0B", "#164E63", "zara", "eng", "hardhat", "#06B6D4", "pickaxe", "#000000", "", "zara", "mine_swing", "Scanner Minéral", "J'ai trouvé un cristal d'énergie rarissime !"),
        ("ing_luna", "Chef de Mission Luna", "captain", "#1D4ED8", "#F8FAFC", "#0F172A", "zara", "hero", "helmet_visor", "#FFFFFF", "wrench", "#000000", "", "zara", "hero_super_pose", "Contrôle Spatial", "Ici base polaire, tous les voyants sont au vert !"),
    ]
    for s in ing_specs:
        chars.append(_make_char(s[0], s[1], "ingenieurs", *s[2:]))

    # ── 5. SUPER-HÉROS (17 personnages — inspiration Avengers) ───────────────
    sup_specs = [
        ("sup_solaire", "Armure Solaire", "captain", "#DC2626", "#FACC15", "#B91C1C", "shades", "hero", "helmet_visor", "#DC2626", "saber", "#38BDF8", "", "leo", "hero_super_pose", "Propulseurs & Rayon", "Armure activée ! Prêt à sauver la ville !"),
        ("sup_bouclier", "Capitaine Bouclier", "captain", "#1D4ED8", "#EF4444", "#1E3A8A", "leo", "hero", "helmet", "#1D4ED8", "shield", "#000000", "", "leo", "block", "Bouclier Étoile", "Super-héros, rassemblement !"),
        ("sup_eclair", "Maître Éclair", "captain", "#334155", "#38BDF8", "#1E293B", "leo", "knight", "knight_helm", "#94A3B8", "sword", "#000000", "#DC2626", "leo", "slash_diag_120", "Marteau Tonnerre", "Par la puissance de la foudre en briques !"),
        ("sup_fleche", "Flèche Émeraude", "knight", "#15803D", "#FACC15", "#14532D", "zara", "hero", "hair_female", "#78350F", "sword", "#000000", "#166534", "zara", "jump_flip", "Tir Précision", "Dans le mille à chaque fois !"),
        ("sup_panthere", "Panthère Nuit", "captain", "#18181B", "#A855F7", "#09090B", "shades", "hero", "helmet", "#18181B", "saber", "#A855F7", "", "leo", "spin_attack", "Bond Furtif", "Rapide, silencieux et invincible !"),
        ("sup_guepe", "Guêpe Turbo", "captain", "#EAB308", "#18181B", "#713F12", "zara", "hero", "helmet_visor", "#EAB308", "saber", "#FACC15", "", "zara", "jump_flip", "Vol Miniature", "Petite taille mais immense courage !"),
        ("sup_stargard", "Star-Gardienne", "captain", "#7C3AED", "#38BDF8", "#2E1065", "zara", "hero", "hair_female", "#EC4899", "saber", "#38BDF8", "#4C1D95", "zara", "hero_super_pose", "Énergie Stellaire", "Les étoiles veillent sur nos héros !"),
        ("sup_titan", "Titan Vert", "knight", "#16A34A", "#7C3AED", "#581C87", "smile", "plain", "hair_male", "#18181B", "none", "#000000", "", "leo", "force_throw", "Super Force", "Titan Vert soulève dix caisses d'un coup !"),
        ("sup_portail", "Docteur Portail", "captain", "#1E40AF", "#F97316", "#1E1B4B", "leo", "knight", "hair_male", "#1F2937", "saber", "#FF8C1A", "#DC2626", "leo", "force_lift", "Anneaux Magiques", "J'ouvre un portail vers une nouvelle scène !"),
        ("sup_cosmique", "Miss Cosmique", "captain", "#E11D48", "#FACC15", "#1D4ED8", "zara", "hero", "hair_female", "#FACC15", "saber", "#FFD43B", "#BE123C", "zara", "hero_super_pose", "Éclat Solaire", "Plus haut, plus loin, plus vite !"),
        ("sup_faucon", "Faucon d'Acier", "captain", "#64748B", "#EF4444", "#334155", "shades", "hero", "helmet_visor", "#475569", "shield", "#000000", "#DC2626", "leo", "jump_flip", "Plané Aérien", "Je survole la métropole en éclaireur !"),
        ("sup_glace", "Héroïne Glace", "captain", "#38BDF8", "#F8FAFC", "#0284C7", "zara", "plain", "crown", "#BAE6FD", "saber", "#7DD3FC", "#0EA5E9", "zara", "force_lift", "Pont de Cristal", "Je crée un toboggan de glace magique !"),
        ("sup_comete", "Comète Rose", "knight", "#EC4899", "#FDE047", "#831843", "zara", "hero", "helmet", "#DB2777", "saber", "#FF4FD8", "#BE185D", "zara", "spin_attack", "Sprint Cosmique", "Regardez ma traînée rose étoilée !"),
        ("sup_protecteur", "Protecteur d'Or", "captain", "#D97706", "#FEF08A", "#78350F", "leo", "knight", "knight_helm", "#F59E0B", "shield", "#000000", "#B45309", "leo", "block", "Rempart Sacré", "Je défends le château et mes amis !"),
        ("sup_ninja", "Ninja Cyber", "knight", "#0F172A", "#22D3EE", "#020617", "shades", "hero", "helmet", "#0F172A", "saber", "#22D3EE", "", "leo", "spin_attack", "Double Salto", "Vitesse ninja activée !"),
        ("sup_brique", "Super-Brique", "captain", "#2563EB", "#FACC15", "#DC2626", "smile", "hero", "hair_male", "#18181B", "none", "#000000", "#DC2626", "leo", "hero_super_pose", "Vol Supersonique", "Super-Brique arrive à la rescousse !"),
        ("sup_vitesse", "Vitesse Éclair", "knight", "#EF4444", "#FDE047", "#991B1B", "smile", "hero", "helmet", "#EF4444", "none", "#000000", "", "leo", "run", "Hyper-Vitesse", "J'ai déjà fait trois fois le tour de l'arène !"),
    ]
    for s in sup_specs:
        chars.append(_make_char(s[0], s[1], "super_heros", *s[2:]))

    # ── 6. RIGOLOS & CINÉ « SUPER GÉNIAL ! » (17 personnages) ────────────────
    rig_specs = [
        ("rig_emile", "Émile « Super Génial »", "knight", "#FF6B1A", "#2563EB", "#1D4ED8", "smile", "eng", "hardhat", "#FACC15", "wrench", "#000000", "", "leo", "super_genial_dance", "Canapé à Étages !", "Tout est super génial quand on construit en équipe !"),
        ("rig_chat", "Princesse Chat-Arc-en-Ciel", "captain", "#FF5EDB", "#38BDF8", "#FACC15", "zara", "plain", "crown", "#FF5EDB", "guitar", "#000000", "#38BDF8", "zara", "super_genial_dance", "Pluie d'Étoiles", "Youpi ! Des paillettes et des briques partout !"),
        ("rig_chef", "Chef Spaghettis", "knight", "#F8FAFC", "#EF4444", "#1F2937", "smile", "plain", "chef", "#FFFFFF", "wrench", "#000000", "", "leo", "cheer", "Super Pizza Briques", "À table les héros, ma pizza turbo est prête !"),
        ("rig_dj", "DJ Rock-Brique", "knight", "#9333EA", "#22D3EE", "#1E1B4B", "shades", "hero", "hair_male", "#EC4899", "guitar", "#000000", "", "leo", "super_genial_dance", "Solo de Guitare", "Montez le son, place à la danse des briques !"),
        ("rig_magicien", "Magicien Patatras", "captain", "#3B82F6", "#FACC15", "#1E3A8A", "smile", "knight", "wizard", "#1D4ED8", "saber", "#FACC15", "#1E3A8A", "leo", "force_lift", "Sorts Farfelus", "Hocus Pocus… oh, j'ai fait apparaître un lapin en briques !"),
        ("rig_police", "Policier Gentil-Sourire", "knight", "#1E3A8A", "#FACC15", "#0F172A", "smile", "hero", "police", "#1E3A8A", "none", "#000000", "", "leo", "cheer", "Sifflet Sympa", "Bonjour tout le monde, passez une super journée !"),
        ("rig_roi", "Roi Couronne-d'Or", "captain", "#B91C1C", "#FACC15", "#7F1D1D", "smile", "knight", "crown", "#FACC15", "sword", "#000000", "#991B1B", "leo", "hero_super_pose", "Décret de Fête", "Je déclare aujourd'hui journée officielle des jeux !"),
        ("rig_reine", "Reine Bonbons", "captain", "#F472B6", "#FEF08A", "#EC4899", "zara", "plain", "crown", "#FACC15", "guitar", "#000000", "#DB2777", "zara", "super_genial_dance", "Château Sucré", "Bienvenue au royaume des rires et des couleurs !"),
        ("rig_banane", "Pirate Banane", "knight", "#FACC15", "#713F12", "#CA8A04", "smile", "pirate", "pirate", "#EAB308", "cutlass", "#000000", "", "leo", "pirate_flourish", "Glissade Rigolote", "Attention, je suis le pirate le plus fruité des mers !"),
        ("rig_prof", "Professeur Farfelu", "knight", "#F8FAFC", "#22C55E", "#64748B", "shades", "eng", "hair_male", "#E2E8F0", "wrench", "#000000", "", "leo", "engineer_build", "Machine à Bulles", "Eurêka ! J'ai inventé la machine à chatouilles !"),
        ("rig_guitare", "Guitariste Étoile", "captain", "#EC4899", "#FACC15", "#3B0764", "zara", "hero", "hair_female", "#FACC15", "guitar", "#000000", "", "zara", "super_genial_dance", "Concert Galactique", "Un, deux, trois, quatre… que la musique commence !"),
        ("rig_dino", "Explorateur Dino", "knight", "#22C55E", "#F59E0B", "#15803D", "smile", "eng", "hardhat", "#16A34A", "pickaxe", "#000000", "", "leo", "jump_flip", "Rugissement Rigolo", "Graou ! J'adore explorer la jungle en briques !"),
        ("rig_mamie", "Super-Mamie Turbo", "captain", "#A855F7", "#FDE047", "#6B21A8", "zara", "plain", "hair_female", "#E2E8F0", "shield", "#000000", "#9333EA", "zara", "jump_flip", "Gâteaux Énergie", "Qui veut un super cookie pour recharger sa Force ?"),
        ("rig_clown", "Clown Confettis", "knight", "#EF4444", "#38BDF8", "#FACC15", "smile", "plain", "chef", "#FACC15", "guitar", "#000000", "", "leo", "super_genial_dance", "Jonglage Briques", "Tadaaa ! Regardez mon salto de confettis !"),
        ("rig_pizza", "Astronaute Pizza", "knight", "#FFFFFF", "#F97316", "#EF4444", "smile", "hero", "helmet_visor", "#F97316", "wrench", "#000000", "", "leo", "cheer", "Livraison Spatiale", "Livraison de pizza chaude sur la planète Sable-Étoile !"),
        ("rig_disco", "Danseuse Disco", "captain", "#06B6D4", "#FF4FD8", "#7C3AED", "shades", "hero", "hair_female", "#FF4FD8", "guitar", "#000000", "", "zara", "super_genial_dance", "Pas de Danse Néon", "La piste s'allume dès que je danse !"),
        ("rig_popcorn", "Gardien du Pop-Corn", "droid", "#FACC15", "#EF4444", "#FFFFFF", "smile", "plain", "none", "#EF4444", "none", "#000000", "", "brik2", "droid_spin", "Cinéma Instantané", "Bip-pop ! Silence sur le plateau, on tourne le film !"),
    ]
    for s in rig_specs:
        chars.append(_make_char(s[0], s[1], "rigolos", *s[2:]))

    assert len(chars) == 100, f"Expected 100 characters, got {len(chars)}"
    return chars


def main() -> int:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    characters = build_100_characters()

    chars_payload = {
        "version": "1.0",
        "count": len(characters),
        "categories": CATEGORIES,
        "characters": characters,
    }
    scenes_payload = {
        "version": "1.0",
        "count": len(SCENES_10),
        "scenes": SCENES_10,
    }

    chars_path = OUT_DIR / "characters_100.json"
    scenes_path = OUT_DIR / "scenes_10.json"
    chars_path.write_text(json.dumps(chars_payload, ensure_ascii=False, indent=2), encoding="utf-8")
    scenes_path.write_text(json.dumps(scenes_payload, ensure_ascii=False, indent=2), encoding="utf-8")

    by_cat: Dict[str, int] = {}
    for c in characters:
        by_cat[c["category"]] = by_cat.get(c["category"], 0) + 1
    print(f"[CATALOG OK] {len(characters)} characters -> {chars_path}")
    print(f"[CATALOG OK] {len(SCENES_10)} scenes     -> {scenes_path}")
    print("Distribution:", by_cat)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
