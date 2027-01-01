class_name ActionLibrary
extends RefCounted

## Bibliothèque d'artefacts de mouvements clés & transitions physiques pour minifigurines.
##
## Convention physique vérifiée (repère Godot main droite : +X Droite, +Y Haut, -Z Avant) :
## - Jambes / Bras (vecteur repos = -Y) :
##     rotation.x > 0  => lève vers l'AVANT (-Z)
##     rotation.z > 0  => écarte vers +X (extérieur bras droit / intérieur bras gauche)
##     rotation.z < 0  => écarte vers -X (intérieur bras droit / extérieur bras gauche)
## - Torse (vecteur repos = +Y) :
##     rotation.x < 0  => penche vers l'AVANT (-Z)
##     rotation.y > 0  => pivote vers la GAUCHE (-X)
##     rotation.y < 0  => pivote vers la DROITE (+X)
## - Cape (vecteur repos = -Y, derrière le dos +Z) :
##     rotation.x < 0  => flotte vers l'ARRIÈRE (+Z)


static func get_transition_duration(action: String) -> float:
	match action:
		"slash_diag_120", "slash_right", "slash_left":
			return 0.24
		"block", "force_throw":
			return 0.20
		"guard", "idle", "force_lift":
			return 0.34
		"jump_flip", "spin_attack", "overhead_strike":
			return 0.26
		_:
			return 0.30


static func _smoothstep01(x: float) -> float:
	# Smootherstep quintique (continuité C2 : vitesse ET accélération nulles aux bornes !)
	var c := clampf(x, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)


static func _ease_in_out_cubic(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	if c < 0.5:
		return 4.0 * c * c * c
	return 1.0 - pow(-2.0 * c + 2.0, 3.0) * 0.5


static func blend_poses(a: Dictionary, b: Dictionary, alpha: float) -> Dictionary:
	var k := _smoothstep01(alpha)
	return {
		"body_y": lerpf(float(a["body_y"]), float(b["body_y"]), k),
		"body_rot": Vector3(
			lerp_angle(a["body_rot"].x, b["body_rot"].x, k),
			lerp_angle(a["body_rot"].y, b["body_rot"].y, k),
			lerp_angle(a["body_rot"].z, b["body_rot"].z, k)
		),
		"torso_rot": a["torso_rot"].lerp(b["torso_rot"], k),
		"head_rot": a["head_rot"].lerp(b["head_rot"], k),
		"l_leg_x": lerpf(float(a["l_leg_x"]), float(b["l_leg_x"]), k),
		"r_leg_x": lerpf(float(a["r_leg_x"]), float(b["r_leg_x"]), k),
		"l_arm_rot": a["l_arm_rot"].lerp(b["l_arm_rot"], k),
		"r_arm_rot": a["r_arm_rot"].lerp(b["r_arm_rot"], k),
		"r_hand_rot": a["r_hand_rot"].lerp(b["r_hand_rot"], k),
		"cape_x": lerpf(float(a["cape_x"]), float(b["cape_x"]), k),
		"slash_alpha": lerpf(float(a["slash_alpha"]), float(b["slash_alpha"]), k),
		"slash_progress": lerpf(float(a["slash_progress"]), float(b["slash_progress"]), k),
		"slash_plane_rot": a["slash_plane_rot"].lerp(b["slash_plane_rot"], k),
	}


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
		"slash_alpha": 0.0,
		"slash_progress": 0.0,
		"slash_plane_rot": Vector3(0.0, 0.0, -40.0),
	}

	match action:
		"idle":
			pose["body_y"] = sin(t * 2.2) * 0.015
			pose["head_rot"] = Vector3(0.0, sin(t * 1.3) * 0.14, 0.0)
			pose["l_arm_rot"] = Vector3(0.10 + sin(t * 2.2) * 0.04, 0.0, -0.08)
			pose["r_arm_rot"] = Vector3(0.22 - sin(t * 2.2) * 0.04, 0.0, 0.08)
			pose["cape_x"] = -0.18 - absf(sin(t * 2.2)) * 0.06

		"guard":
			pose["body_y"] = absf(sin(t * 2.8)) * 0.025
			pose["torso_rot"] = Vector3(-0.08, 0.22, 0.0)
			pose["head_rot"] = Vector3(0.04, -0.20, 0.0)
			pose["l_leg_x"] = 0.26
			pose["r_leg_x"] = -0.24
			pose["l_arm_rot"] = Vector3(0.55, 0.0, -0.24)
			pose["r_arm_rot"] = Vector3(0.46 + sin(t * 3.4) * 0.05, 0.14, -0.14)
			pose["r_hand_rot"] = Vector3(-0.18, 0.0, -0.16)
			pose["cape_x"] = -0.26 - absf(sin(t * 2.8)) * 0.07

		"slash_diag_120", "slash_right":
			# COUP LASER SIGNATURE : Haut-Droite (+X,+Y,-Z) -> Bas-Gauche rentrant (-X,-Y,-Z) avec angle de 120° !
			# Mathématiquement vérifié sur la lame +Y (base_hand = -45° X) :
			#   Armement : arm.x=+0.92, hand.x=-0.38 -> theta=-0.25 rad (HAUT-AVANT) ; hand.z=-0.68 -> penché à DROITE (+X)
			#   Fin coup : arm.x=+0.34, hand.x=-1.68 -> theta=-2.12 rad (BAS-AVANT)  ; hand.z=+0.72 -> rentré à GAUCHE (-X)
			#   Arc 3D total sur le plan diagonal devant le héros (-Z) = ~120° exacts !
			var p := fmod(maxf(0.0, t), 0.90) / 0.90

			var guard_torso := Vector3(-0.08, 0.22, 0.0)
			var wind_torso  := Vector3(0.06, -0.58, -0.08)   # Torsion vers la droite, buste prêt
			var end_torso   := Vector3(-0.26, 0.68, 0.08)    # Torsion puissante vers la gauche rentrante

			var guard_rarm := Vector3(0.46, 0.14, -0.14)
			var wind_rarm  := Vector3(0.95, -0.22, 0.48)     # Épaule levée haut-avant et ouverte à droite (+X)
			var end_rarm   := Vector3(0.32, 0.35, -0.52)     # Bras rabattu bas-avant et croisé à gauche (-X)

			var guard_rhand := Vector3(-0.18, 0.0, -0.16)
			var wind_rhand  := Vector3(-0.36, 0.0, -0.68)    # Lame pointée HAUT-DROITE devant le héros
			var end_rhand   := Vector3(-1.62, 0.0, 0.72)     # Lame balayée BAS-GAUCHE rentrant (120° diagonal !)

			var guard_larm := Vector3(0.55, 0.0, -0.24)
			var wind_larm  := Vector3(0.78, 0.0, 0.18)
			var end_larm   := Vector3(0.28, 0.0, -0.50)

			if p < 0.24:
				# Phase 1 : Armement haut-droite fluide
				var k := _smoothstep01(p / 0.24)
				pose["body_y"] = lerpf(0.02, 0.08, k)
				pose["torso_rot"] = guard_torso.lerp(wind_torso, k)
				pose["head_rot"] = Vector3(0.04, lerpf(-0.20, 0.44, k), 0.0)
				pose["l_leg_x"] = lerpf(0.26, 0.14, k)
				pose["r_leg_x"] = lerpf(-0.24, -0.34, k)
				pose["l_arm_rot"] = guard_larm.lerp(wind_larm, k)
				pose["r_arm_rot"] = guard_rarm.lerp(wind_rarm, k)
				pose["r_hand_rot"] = guard_rhand.lerp(wind_rhand, k)
				pose["cape_x"] = lerpf(-0.26, -0.40, k)
				pose["slash_alpha"] = 0.0
				pose["slash_progress"] = 0.0
				pose["slash_plane_rot"] = Vector3(8.0, 0.0, 42.0)
			elif p < 0.62:
				# Phase 2 : Frappe diagonale 120° Haut-Droite -> Bas-Gauche rentrant !
				var raw_k := (p - 0.24) / 0.38
				var k := _ease_in_out_cubic(raw_k)
				pose["body_y"] = 0.08 + sin(raw_k * PI) * 0.18
				pose["torso_rot"] = wind_torso.lerp(end_torso, k)
				pose["head_rot"] = Vector3(0.06, lerpf(0.44, -0.52, k), 0.0)
				pose["l_leg_x"] = lerpf(0.14, 0.46, k)
				pose["r_leg_x"] = lerpf(-0.34, -0.42, k)
				pose["l_arm_rot"] = wind_larm.lerp(end_larm, k)
				pose["r_arm_rot"] = wind_rarm.lerp(end_rarm, k)
				pose["r_hand_rot"] = wind_rhand.lerp(end_rhand, k)
				pose["cape_x"] = lerpf(-0.40, -0.82, k)
				pose["slash_alpha"] = sin(clampf(raw_k, 0.0, 1.0) * PI) * 0.96
				pose["slash_progress"] = lerpf(0.06, 1.12, k)
				pose["slash_plane_rot"] = Vector3(8.0, 0.0, 42.0)
			else:
				# Phase 3 : Amorti & retour fluide en garde
				var k := _smoothstep01((p - 0.62) / 0.38)
				pose["body_y"] = lerpf(0.08, 0.02, k)
				pose["torso_rot"] = end_torso.lerp(guard_torso, k)
				pose["head_rot"] = Vector3(0.04, lerpf(-0.52, -0.20, k), 0.0)
				pose["l_leg_x"] = lerpf(0.46, 0.26, k)
				pose["r_leg_x"] = lerpf(-0.42, -0.24, k)
				pose["l_arm_rot"] = end_larm.lerp(guard_larm, k)
				pose["r_arm_rot"] = end_rarm.lerp(guard_rarm, k)
				pose["r_hand_rot"] = end_rhand.lerp(guard_rhand, k)
				pose["cape_x"] = lerpf(-0.82, -0.26, k)
				pose["slash_alpha"] = maxf(0.0, 1.0 - k * 3.0)
				pose["slash_progress"] = 1.15
				pose["slash_plane_rot"] = Vector3(8.0, 0.0, 42.0)

		"slash_left":
			# Riposte diagonale montante Bas-Gauche -> Haut-Droite (120°)
			var p := fmod(maxf(0.0, t), 0.85) / 0.85
			var s := _ease_in_out_cubic(clampf((p - 0.18) / 0.44, 0.0, 1.0)) if p < 0.62 else (1.0 - _smoothstep01((p - 0.62) / 0.38))
			pose["body_y"] = 0.04 + sin(s * PI) * 0.14
			pose["torso_rot"] = Vector3(-0.16, lerpf(0.55, -0.58, s), 0.0)
			pose["head_rot"] = Vector3(0.05, lerpf(-0.42, 0.45, s), 0.0)
			pose["l_leg_x"] = lerpf(-0.28, 0.38, s)
			pose["r_leg_x"] = lerpf(0.32, -0.34, s)
			pose["l_arm_rot"] = Vector3(0.62, 0.0, -0.30)
			pose["r_arm_rot"] = Vector3(lerpf(0.35, 1.82, s), lerpf(0.38, -0.35, s), lerpf(-0.52, 0.52, s))
			pose["r_hand_rot"] = Vector3(lerpf(-0.55, -0.18, s), 0.0, lerpf(-0.35, 0.35, s))
			pose["cape_x"] = -0.45 - s * 0.30
			pose["slash_alpha"] = sin(s * PI) * 0.92 if p >= 0.18 and p <= 0.72 else 0.0
			pose["slash_progress"] = lerpf(0.05, 1.12, s)
			pose["slash_plane_rot"] = Vector3(-10.0, 0.0, 40.0)

		"overhead_strike":
			var p := fmod(maxf(0.0, t), 1.05) / 1.05
			var s := _ease_in_out_cubic(clampf((p - 0.25) / 0.38, 0.0, 1.0)) if p < 0.65 else (1.0 - _smoothstep01((p - 0.65) / 0.35))
			pose["body_y"] = sin(clampf(p * 1.4, 0.0, 1.0) * PI) * 0.95
			pose["torso_rot"] = Vector3(lerpf(0.14, -0.32, s), 0.08, 0.0)
			pose["l_leg_x"] = lerpf(0.20, 0.44, s)
			pose["r_leg_x"] = lerpf(-0.20, -0.40, s)
			pose["l_arm_rot"] = Vector3(lerpf(1.75, 0.35, s), 0.0, 0.12)
			pose["r_arm_rot"] = Vector3(lerpf(2.25, 0.22, s), 0.08, -0.12)
			pose["r_hand_rot"] = Vector3(lerpf(-0.12, -0.68, s), 0.0, 0.0)
			pose["cape_x"] = -0.68
			pose["slash_alpha"] = sin(s * PI) * 0.95 if p >= 0.25 and p <= 0.72 else 0.0
			pose["slash_progress"] = lerpf(0.05, 1.12, s)
			pose["slash_plane_rot"] = Vector3(0.0, 0.0, -86.0)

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

		"block":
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

		"force_lift":
			var pulse := sin(t * 6.5) * 0.05
			pose["body_y"] = 0.04 + absf(sin(t * 3.2)) * 0.04
			pose["torso_rot"] = Vector3(-0.10, -0.18, 0.0)
			pose["head_rot"] = Vector3(0.05, 0.16, 0.0)
			pose["l_leg_x"] = 0.32
			pose["r_leg_x"] = -0.28
			pose["l_arm_rot"] = Vector3(1.52 + pulse, 0.0, -0.05)
			pose["r_arm_rot"] = Vector3(0.32, 0.15, 0.22)
			pose["r_hand_rot"] = Vector3(-0.12, 0.0, 0.0)
			pose["cape_x"] = -0.38

		"force_throw":
			var p := clampf(t / 0.55, 0.0, 1.0)
			var k := _ease_in_out_cubic(p)
			pose["body_y"] = sin(k * PI) * 0.16
			pose["torso_rot"] = Vector3(lerpf(-0.08, -0.30, k), lerpf(-0.18, -0.36, k), 0.0)
			pose["head_rot"] = Vector3(0.12, 0.28, 0.0)
			pose["l_leg_x"] = lerpf(0.30, 0.48, k)
			pose["r_leg_x"] = lerpf(-0.28, -0.46, k)
			pose["l_arm_rot"] = Vector3(lerpf(1.48, 1.78, k), 0.0, 0.12)
			pose["r_arm_rot"] = Vector3(0.18, 0.0, 0.35)
			pose["cape_x"] = -0.74

		"spin_attack":
			pose["body_y"] = 0.95 + absf(sin(t * 5.2)) * 0.65
			pose["body_rot"] = Vector3(0.0, fmod(t * 13.0, TAU), 0.0)
			pose["torso_rot"] = Vector3(-0.14, 0.0, 0.0)
			pose["l_arm_rot"] = Vector3(0.85, 0.0, -0.55)
			pose["r_arm_rot"] = Vector3(0.75, 0.0, 0.65)
			pose["r_hand_rot"] = Vector3(-0.35, 0.0, 0.0)
			pose["cape_x"] = -0.85
			pose["slash_alpha"] = 0.85
			pose["slash_progress"] = fmod(t * 3.2, 1.1)
			pose["slash_plane_rot"] = Vector3(0.0, 0.0, -10.0)

		"jump_flip":
			# Saut héroïque Jedi (2.85 m) avec anticipation d'impulsion & réception amortie !
			var phase := fmod(maxf(0.0, t), 0.95) / 0.95
			if phase < 0.14:
				# Flexion d'impulsion au sol
				var c := _smoothstep01(phase / 0.14)
				pose["body_y"] = -0.08 * c
				pose["torso_rot"] = Vector3(-0.24 * c, 0.0, 0.0)
				pose["l_leg_x"] = 0.35 * c
				pose["r_leg_x"] = -0.25 * c
				pose["l_arm_rot"] = Vector3(-0.25 * c, 0.0, -0.25)
				pose["r_arm_rot"] = Vector3(0.15, 0.0, 0.25)
			elif phase < 0.86:
				var air := (phase - 0.14) / 0.72
				pose["body_y"] = sin(air * PI) * 2.85
				pose["body_rot"] = Vector3(-_ease_in_out_cubic(air) * TAU, 0.0, 0.0)
				pose["l_leg_x"] = 0.62
				pose["r_leg_x"] = 0.42
				pose["l_arm_rot"] = Vector3(1.60, 0.0, -0.35)
				pose["r_arm_rot"] = Vector3(1.42, 0.0, 0.32)
				pose["cape_x"] = -0.88
			else:
				# Réception amortie en flexion douce
				var land := _smoothstep01((phase - 0.86) / 0.14)
				pose["body_y"] = -0.10 * sin(land * PI)
				pose["torso_rot"] = Vector3(-0.22 * (1.0 - land), 0.0, 0.0)
				pose["l_leg_x"] = lerpf(0.38, 0.24, land)
				pose["r_leg_x"] = lerpf(-0.34, -0.22, land)
				pose["l_arm_rot"] = Vector3(0.55, 0.0, -0.24)
				pose["r_arm_rot"] = Vector3(0.46, 0.14, -0.14)
				pose["cape_x"] = -0.35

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
			pose["body_y"] = absf(sin(t * 7.8)) * 0.42
			pose["l_arm_rot"] = Vector3(2.65 + sin(t * 11.0) * 0.18, 0.0, -0.32)
			pose["r_arm_rot"] = Vector3(2.65 - sin(t * 11.0) * 0.18, 0.0, 0.32)
			pose["cape_x"] = -0.45

		"bow":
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

		"hero_super_pose":
			# Pose héroïque Super-Héros (torse fier, poings levés, cape au vent)
			pose["body_y"] = 0.04 + absf(sin(t * 2.6)) * 0.05
			pose["torso_rot"] = Vector3(0.10, sin(t * 1.4) * 0.10, 0.0)
			pose["head_rot"] = Vector3(-0.06, -sin(t * 1.4) * 0.10, 0.0)
			pose["l_leg_x"] = 0.28
			pose["r_leg_x"] = -0.24
			pose["l_arm_rot"] = Vector3(0.35, 0.0, -0.58)
			pose["r_arm_rot"] = Vector3(2.45 + sin(t * 3.2) * 0.08, 0.0, 0.22)
			pose["cape_x"] = -0.68 - absf(sin(t * 4.5)) * 0.16

		"pirate_flourish":
			# Moulinet de sabre corsaire flamboyant !
			var w := sin(t * 6.5)
			pose["body_y"] = absf(sin(t * 4.2)) * 0.12
			pose["torso_rot"] = Vector3(-0.12, w * 0.48, w * 0.08)
			pose["head_rot"] = Vector3(0.0, -w * 0.25, 0.0)
			pose["l_leg_x"] = 0.34
			pose["r_leg_x"] = -0.32
			pose["l_arm_rot"] = Vector3(0.45, 0.0, -0.72)
			pose["r_arm_rot"] = Vector3(1.15 + w * 0.65, w * 0.28, 0.25 - w * 0.42)
			pose["r_hand_rot"] = Vector3(-0.35 + w * 0.45, 0.0, -w * 0.55)
			pose["cape_x"] = -0.45 - absf(w) * 0.28

		"engineer_build":
			# Mouvement d'ingénieur qui serre des boulons et assemble des briques !
			var b := sin(t * 8.5)
			pose["body_y"] = absf(sin(t * 4.2)) * 0.05
			pose["torso_rot"] = Vector3(-0.18, sin(t * 2.5) * 0.15, 0.0)
			pose["head_rot"] = Vector3(0.14, sin(t * 2.5) * 0.12, 0.0)
			pose["l_leg_x"] = 0.14
			pose["r_leg_x"] = -0.14
			pose["l_arm_rot"] = Vector3(1.12 - b * 0.16, 0.15, 0.22)
			pose["r_arm_rot"] = Vector3(1.25 + b * 0.28, -0.15, -0.20)
			pose["r_hand_rot"] = Vector3(-0.20, 0.0, b * 0.55)
			pose["cape_x"] = -0.20

		"mine_swing":
			# Coup de pioche cubique énergique (haut -> bas) !
			var m := fmod(maxf(0.0, t), 0.72) / 0.72
			var k := _ease_in_out_cubic(m)
			var swing := sin(k * PI)
			pose["body_y"] = swing * 0.14
			pose["torso_rot"] = Vector3(lerpf(0.18, -0.34, swing), 0.0, 0.0)
			pose["l_leg_x"] = 0.24
			pose["r_leg_x"] = -0.24
			pose["l_arm_rot"] = Vector3(lerpf(0.65, 1.15, swing), 0.0, -0.18)
			pose["r_arm_rot"] = Vector3(lerpf(2.35, 0.35, swing), 0.0, 0.14)
			pose["r_hand_rot"] = Vector3(lerpf(-0.15, -0.95, swing), 0.0, 0.0)
			pose["cape_x"] = -0.32

		"super_genial_dance":
			# Danse joyeuse « Tout est Super Génial ! » avec sauts, bras rythmés et déhanché !
			var beat := sin(t * 9.0)
			var beat2 := cos(t * 4.5)
			pose["body_y"] = absf(sin(t * 9.0)) * 0.32
			pose["torso_rot"] = Vector3(-0.06, beat2 * 0.35, beat * 0.16)
			pose["head_rot"] = Vector3(0.0, -beat2 * 0.24, -beat * 0.14)
			pose["l_leg_x"] = beat * 0.42
			pose["r_leg_x"] = -beat * 0.42
			pose["l_arm_rot"] = Vector3(1.85 + beat * 0.65, 0.0, -0.42)
			pose["r_arm_rot"] = Vector3(1.85 - beat * 0.65, 0.0, 0.42)
			pose["cape_x"] = -0.50 - absf(beat) * 0.25

	return pose
