class_name ActionLibrary
extends RefCounted

## Bibliothèque réutilisable d'actions clés physiques pour minifigurines en briques.
##
## Convention physique vérifiée (repère Godot main droite : +X Droite, +Y Haut, -Z Avant) :
## - Jambes / Bras (vecteur repos = -Y) :
##     rotation.x > 0  => balance vers l'AVANT (-Z)
##     rotation.x < 0  => balance vers l'ARRIÈRE (+Z)
##     rotation.z > 0  => écarte vers +X (extérieur bras droit / intérieur bras gauche)
##     rotation.z < 0  => écarte vers -X (extérieur bras gauche / intérieur bras droit)
## - Torse (vecteur repos = +Y) :
##     rotation.x < 0  => penche vers l'AVANT (-Z)
##     rotation.x > 0  => penche vers l'ARRIÈRE (+Z)
## - Cape (vecteur repos = -Y, derrière le dos +Z) :
##     rotation.x < 0  => flotte vers l'ARRIÈRE (+Z)


static func evaluate_minifig_pose(action: String, t: float) -> Dictionary:
	var pose := {
		"body_y": 0.0,
		"body_rot": Vector3.ZERO,
		"torso_rot": Vector3.ZERO,
		"head_rot": Vector3.ZERO,
		"l_leg_x": 0.0,
		"r_leg_x": 0.0,
		"l_arm_rot": Vector3(0.08, 0.0, -0.08),
		"r_arm_rot": Vector3(0.18, 0.0, 0.08),
		"r_hand_rot": Vector3.ZERO,
		"cape_x": -0.18,
	}

	match action:
		"idle":
			pose["body_y"] = sin(t * 2.2) * 0.015
			pose["head_rot"] = Vector3(0.0, sin(t * 1.3) * 0.14, 0.0)
			pose["l_arm_rot"] = Vector3(0.10 + sin(t * 2.2) * 0.04, 0.0, -0.08)
			pose["r_arm_rot"] = Vector3(0.22 - sin(t * 2.2) * 0.04, 0.0, 0.08)
			pose["cape_x"] = -0.18 - absf(sin(t * 2.2)) * 0.06

		"guard":
			# Position de garde chevalier : bras levé devant (+0.52 rad), main à -45° => sabre pointe HAUT-AVANT (-Z, +Y) !
			pose["body_y"] = absf(sin(t * 3.0)) * 0.03
			pose["torso_rot"] = Vector3(-0.08, 0.24, 0.0)
			pose["head_rot"] = Vector3(0.04, -0.22, 0.0)
			pose["l_leg_x"] = 0.26   # jambe gauche en avant (-Z)
			pose["r_leg_x"] = -0.24  # jambe droite en appui arrière (+Z)
			pose["l_arm_rot"] = Vector3(0.55, 0.0, -0.25)
			pose["r_arm_rot"] = Vector3(0.45 + sin(t * 3.6) * 0.06, 0.14, -0.15)
			pose["r_hand_rot"] = Vector3(-0.18, 0.0, -0.18)
			pose["cape_x"] = -0.28 - absf(sin(t * 3.0)) * 0.08

		"walk":
			var s := sin(t * 7.2)
			pose["body_y"] = absf(s) * 0.06
			pose["torso_rot"] = Vector3(-0.06, -s * 0.08, 0.0)
			pose["l_leg_x"] = s * 0.48
			pose["r_leg_x"] = -s * 0.48
			pose["l_arm_rot"] = Vector3(-s * 0.40 + 0.12, 0.0, -0.10)
			pose["r_arm_rot"] = Vector3(s * 0.35 + 0.45, 0.0, 0.10)
			pose["cape_x"] = -0.32 - absf(s) * 0.12

		"run":
			var s := sin(t * 11.5)
			pose["body_y"] = absf(s) * 0.11
			pose["torso_rot"] = Vector3(-0.18, -s * 0.14, 0.0)
			pose["head_rot"] = Vector3(0.10, 0.0, 0.0)
			pose["l_leg_x"] = s * 0.72
			pose["r_leg_x"] = -s * 0.72
			pose["l_arm_rot"] = Vector3(-s * 0.62 + 0.20, 0.0, -0.18)
			pose["r_arm_rot"] = Vector3(0.65 + s * 0.30, 0.0, 0.22)
			pose["cape_x"] = -0.58 - absf(s) * 0.20

		"slash_right":
			# Grand coup horizontal vers l'AVANT-GAUCHE (sabre bien devant le personnage)
			var s := sin(t * 8.5)
			pose["body_y"] = absf(s) * 0.08
			pose["torso_rot"] = Vector3(-0.14, 0.50 * s, 0.0)
			pose["head_rot"] = Vector3(0.05, -0.40 * s, 0.0)
			pose["l_leg_x"] = 0.34
			pose["r_leg_x"] = -0.32
			pose["l_arm_rot"] = Vector3(0.45, 0.0, -0.35)
			pose["r_arm_rot"] = Vector3(0.58 + s * 0.35, 0.35 * s, -0.15 + s * 0.45)
			pose["r_hand_rot"] = Vector3(-0.35, 0.0, -0.35 * s)
			pose["cape_x"] = -0.48 - absf(s) * 0.22

		"slash_left":
			var s := cos(t * 8.5)
			pose["body_y"] = absf(s) * 0.08
			pose["torso_rot"] = Vector3(-0.14, -0.50 * s, 0.0)
			pose["head_rot"] = Vector3(0.05, 0.40 * s, 0.0)
			pose["l_leg_x"] = -0.28
			pose["r_leg_x"] = 0.32
			pose["l_arm_rot"] = Vector3(0.65, 0.0, -0.28)
			pose["r_arm_rot"] = Vector3(0.55 - s * 0.35, -0.30 * s, -0.25 - s * 0.40)
			pose["r_hand_rot"] = Vector3(-0.32, 0.0, 0.30 * s)
			pose["cape_x"] = -0.48 - absf(s) * 0.22

		"overhead_strike":
			# Arme levée HAUT DEVANT puis abattue vers l'AVANT
			var s := sin(t * 7.2)
			var swing := lerpf(1.35, 0.28, (s + 1.0) * 0.5)
			pose["body_y"] = maxf(0.0, -s) * 0.26
			pose["torso_rot"] = Vector3(-0.20 * ((s + 1.0) * 0.5), 0.08, 0.0)
			pose["l_leg_x"] = 0.36
			pose["r_leg_x"] = -0.32
			pose["l_arm_rot"] = Vector3(swing * 0.75, 0.0, 0.15)
			pose["r_arm_rot"] = Vector3(swing, 0.10, -0.15)
			pose["r_hand_rot"] = Vector3(-0.40, 0.0, 0.0)
			pose["cape_x"] = -0.52

		"block":
			# Parade défensive : sabre devant le buste en diagonale (lame en haut-avant)
			pose["body_y"] = 0.0
			pose["torso_rot"] = Vector3(0.06, -0.20, 0.0)
			pose["head_rot"] = Vector3(-0.04, 0.18, 0.0)
			pose["l_leg_x"] = 0.28
			pose["r_leg_x"] = -0.30
			pose["l_arm_rot"] = Vector3(0.85, 0.0, 0.20)
			pose["r_arm_rot"] = Vector3(0.62, 0.25, -0.45)
			pose["r_hand_rot"] = Vector3(-0.15, 0.0, 0.58)
			pose["cape_x"] = -0.32

		"clash_lock":
			# Croisement de sabres tendus droit DEVANT (-Z, +Y) avec micro-vibrations d'énergie
			var vib := sin(t * 36.0) * 0.04
			pose["body_y"] = 0.02
			pose["torso_rot"] = Vector3(-0.18 + vib, 0.16, vib)
			pose["head_rot"] = Vector3(0.08, -0.14, 0.0)
			pose["l_leg_x"] = 0.38
			pose["r_leg_x"] = -0.40
			pose["l_arm_rot"] = Vector3(0.95, 0.0, 0.24)
			pose["r_arm_rot"] = Vector3(0.58 + vib, 0.20, -0.28)
			pose["r_hand_rot"] = Vector3(-0.45, 0.0, -0.24)
			pose["cape_x"] = -0.46

		"spin_attack":
			pose["body_y"] = 0.32 + absf(sin(t * 6.0)) * 0.20
			pose["body_rot"] = Vector3(0.0, fmod(t * 11.5, TAU), 0.0)
			pose["torso_rot"] = Vector3(-0.14, 0.0, 0.0)
			pose["l_arm_rot"] = Vector3(0.85, 0.0, -0.55)
			pose["r_arm_rot"] = Vector3(1.45, 0.0, 0.55)
			pose["cape_x"] = -0.78

		"jump_flip":
			var phase := fmod(t * 1.9, 1.0)
			pose["body_y"] = sin(phase * PI) * 1.45
			pose["body_rot"] = Vector3(-phase * TAU, 0.0, 0.0)
			pose["l_leg_x"] = 0.55
			pose["r_leg_x"] = 0.45
			pose["l_arm_rot"] = Vector3(1.55, 0.0, -0.35)
			pose["r_arm_rot"] = Vector3(1.65, 0.0, 0.35)
			pose["cape_x"] = -0.75

		"dodge_back":
			pose["body_y"] = absf(sin(t * 6.0)) * 0.36
			pose["torso_rot"] = Vector3(0.24, 0.0, 0.0)
			pose["l_leg_x"] = -0.38
			pose["r_leg_x"] = 0.38
			pose["l_arm_rot"] = Vector3(0.75, 0.0, -0.32)
			pose["r_arm_rot"] = Vector3(1.15, 0.0, 0.20)
			pose["cape_x"] = -0.22

		"knockback":
			pose["body_y"] = 0.10
			pose["torso_rot"] = Vector3(0.36, -0.18, 0.12)
			pose["l_leg_x"] = 0.35
			pose["r_leg_x"] = -0.20
			pose["l_arm_rot"] = Vector3(1.25, 0.0, -0.55)
			pose["r_arm_rot"] = Vector3(1.10, 0.0, 0.55)
			pose["cape_x"] = -0.12

		"cheer":
			# Bras levés bien HAUT vers le ciel (+2.65 rad) + sauts joyeux
			pose["body_y"] = absf(sin(t * 7.8)) * 0.42
			pose["l_arm_rot"] = Vector3(2.65 + sin(t * 11.0) * 0.18, 0.0, -0.32)
			pose["r_arm_rot"] = Vector3(2.65 - sin(t * 11.0) * 0.18, 0.0, 0.32)
			pose["cape_x"] = -0.45

		"bow":
			# Salut respectueux vers l'avant (-X sur le torse)
			pose["torso_rot"] = Vector3(-0.46, 0.0, 0.0)
			pose["head_rot"] = Vector3(-0.18, 0.0, 0.0)
			pose["l_arm_rot"] = Vector3(0.45, 0.0, 0.15)
			pose["r_arm_rot"] = Vector3(0.45, 0.0, -0.15)
			pose["cape_x"] = -0.12

		"talk_bounce":
			pose["body_y"] = absf(sin(t * 6.0)) * 0.10
			pose["head_rot"] = Vector3(0.0, sin(t * 3.8) * 0.22, 0.0)
			pose["l_arm_rot"] = Vector3(0.55 + sin(t * 6.0) * 0.22, 0.0, -0.18)
			pose["r_arm_rot"] = Vector3(0.70 - sin(t * 5.2) * 0.20, 0.0, 0.18)
			pose["cape_x"] = -0.24

	return pose
