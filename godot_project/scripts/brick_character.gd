class_name BrickCharacter
extends CharacterBody3D

const BrickMat := preload("res://scripts/brick_materials.gd")

@export var char_id: String = "hero"
@export var display_name: String = "Héros"
@export var archetype: String = "knight" # knight | captain | droid
@export var primary_color: Color = Color("#2A6FDB")
@export var accent_color: Color = Color("#F2C94C")
@export var saber_color: Color = Color("#33E6FF")

var body_root: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var cape_pivot: Node3D
var dome_pivot: Node3D

var blade_pivot: Node3D
var blade_mesh: MeshInstance3D
var blade_tip_marker: Marker3D
var saber_light: OmniLight3D

var saber_ignited: bool = false
var blade_extend: float = 0.0
var current_action: String = "idle"
var anim_time: float = 0.0
var base_ground_y: float = 0.25


func setup(cfg: Dictionary) -> void:
	char_id = str(cfg.get("id", char_id))
	display_name = str(cfg.get("name", display_name))
	archetype = str(cfg.get("archetype", archetype))
	primary_color = Color(str(cfg.get("primary_color", "#2A6FDB")))
	accent_color = Color(str(cfg.get("accent_color", "#F2C94C")))
	saber_color = Color(str(cfg.get("saber_color", "#33E6FF")))
	_rebuild_mesh()


func _ready() -> void:
	if body_root == null:
		_rebuild_mesh()


func _rebuild_mesh() -> void:
	for c in get_children():
		c.queue_free()

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.9
	col.shape = cap
	col.position = Vector3(0.0, 0.95, 0.0)
	add_child(col)

	body_root = Node3D.new()
	body_root.name = "BodyRoot"
	add_child(body_root)

	if archetype == "droid":
		_build_droid()
	else:
		_build_minifig()


func _add_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _add_cyl(parent: Node3D, pos: Vector3, r_top: float, r_bot: float, h: float, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bot
	c.height = h
	c.radial_segments = 20
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi


func _build_minifig() -> void:
	var body_mat := BrickMat.abs_plastic(primary_color, 0.05, 0.13)
	var accent_mat := BrickMat.abs_plastic(accent_color, 0.06, 0.14)
	var head_mat := BrickMat.abs_plastic(Color("#F7CE38"), 0.02, 0.11)
	var dark_mat := BrickMat.abs_plastic(Color("#1A1E26"), 0.14, 0.14)
	var chrome_mat := BrickMat.chrome_metal(Color("#D4DCE6"))
	var visor_mat := BrickMat.plasma_glow(saber_color, 3.0)

	# Hanches
	_add_box(body_root, Vector3(0.0, 0.68, 0.0), Vector3(0.64, 0.16, 0.36), accent_mat)

	# Jambe gauche & droite articulées
	left_leg_pivot = Node3D.new()
	left_leg_pivot.position = Vector3(-0.17, 0.62, 0.0)
	body_root.add_child(left_leg_pivot)
	_add_box(left_leg_pivot, Vector3(0.0, -0.28, 0.0), Vector3(0.28, 0.56, 0.34), accent_mat)
	_add_box(left_leg_pivot, Vector3(0.0, -0.56, -0.05), Vector3(0.28, 0.12, 0.44), dark_mat)

	right_leg_pivot = Node3D.new()
	right_leg_pivot.position = Vector3(0.17, 0.62, 0.0)
	body_root.add_child(right_leg_pivot)
	_add_box(right_leg_pivot, Vector3(0.0, -0.28, 0.0), Vector3(0.28, 0.56, 0.34), accent_mat)
	_add_box(right_leg_pivot, Vector3(0.0, -0.56, -0.05), Vector3(0.28, 0.12, 0.44), dark_mat)

	# Torse articulé (style minifig avec plastron & ceinture)
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0.0, 0.76, 0.0)
	body_root.add_child(torso_pivot)

	_add_box(torso_pivot, Vector3(0.0, 0.34, 0.0), Vector3(0.68, 0.68, 0.38), body_mat)
	# Plastron & ceinture en relief
	_add_box(torso_pivot, Vector3(0.0, 0.08, -0.01), Vector3(0.70, 0.11, 0.41), dark_mat)
	_add_box(torso_pivot, Vector3(0.0, 0.08, -0.21), Vector3(0.18, 0.10, 0.05), chrome_mat)
	_add_box(torso_pivot, Vector3(0.0, 0.40, -0.20), Vector3(0.42, 0.28, 0.04), accent_mat)
	# Emblème lumineux poitrine
	_add_cyl(torso_pivot, Vector3(0.0, 0.42, -0.23), 0.08, 0.08, 0.04, visor_mat, Vector3(90.0, 0.0, 0.0))

	# Cou + Tête cylindrique + Tenon
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.72, 0.0)
	torso_pivot.add_child(head_pivot)

	_add_cyl(head_pivot, Vector3(0.0, 0.06, 0.0), 0.13, 0.13, 0.14, head_mat)
	_add_cyl(head_pivot, Vector3(0.0, 0.31, 0.0), 0.26, 0.26, 0.44, head_mat)
	_add_cyl(head_pivot, Vector3(0.0, 0.58, 0.0), 0.13, 0.13, 0.12, head_mat)

	# Visage expressif
	for ex in [-0.095, 0.095]:
		var eye := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.036
		sp.height = 0.072
		eye.mesh = sp
		eye.material_override = dark_mat
		eye.position = Vector3(ex, 0.34, -0.245)
		head_pivot.add_child(eye)

		var brow := _add_box(head_pivot, Vector3(ex, 0.41, -0.248), Vector3(0.09, 0.022, 0.02), dark_mat)
		brow.rotation_degrees.z = -12.0 if (ex < 0.0 and archetype == "captain") else (12.0 if archetype == "captain" else 0.0)

	# Sourire / bouche déterminée
	_add_box(head_pivot, Vector3(0.0, 0.22, -0.248), Vector3(0.14, 0.024, 0.02), dark_mat)

	# Coiffure ou Casque selon archétype
	if archetype == "captain":
		var helmet_mat := BrickMat.abs_plastic(Color("#20242E"), 0.18, 0.11)
		_add_cyl(head_pivot, Vector3(0.0, 0.44, 0.02), 0.31, 0.33, 0.32, helmet_mat)
		_add_box(head_pivot, Vector3(0.0, 0.59, 0.02), Vector3(0.10, 0.16, 0.54), body_mat)
		_add_box(head_pivot, Vector3(0.0, 0.34, -0.29), Vector3(0.36, 0.10, 0.06), visor_mat)

		# Cape articulée
		cape_pivot = Node3D.new()
		cape_pivot.position = Vector3(0.0, 0.66, 0.22)
		torso_pivot.add_child(cape_pivot)
		var cape_mat := BrickMat.abs_plastic(Color("#8F1D24"), 0.02, 0.38, 0.0, 0.35)
		_add_box(cape_pivot, Vector3(0.0, -0.52, 0.08), Vector3(0.74, 1.06, 0.04), cape_mat, Vector3(12.0, 0.0, 0.0))
	else:
		# Coiffure de chevalier en briques
		var hair_mat := BrickMat.abs_plastic(Color("#5C3A21"), 0.02, 0.20)
		_add_box(head_pivot, Vector3(0.0, 0.53, 0.04), Vector3(0.56, 0.18, 0.54), hair_mat)
		_add_box(head_pivot, Vector3(0.0, 0.41, 0.22), Vector3(0.54, 0.24, 0.16), hair_mat)
		_add_box(head_pivot, Vector3(-0.14, 0.56, -0.21), Vector3(0.24, 0.12, 0.14), hair_mat, Vector3(0.0, 0.0, 14.0))

	# Bras gauche + main en C
	left_arm_pivot = Node3D.new()
	left_arm_pivot.position = Vector3(-0.45, 0.58, 0.0)
	torso_pivot.add_child(left_arm_pivot)
	_add_box(left_arm_pivot, Vector3(0.0, -0.24, 0.0), Vector3(0.20, 0.52, 0.22), body_mat, Vector3(0.0, 0.0, -6.0))
	_add_cyl(left_arm_pivot, Vector3(-0.02, -0.53, -0.04), 0.09, 0.09, 0.12, head_mat, Vector3(90.0, 0.0, 0.0))

	# Bras droit + main en C + Sabre Plasma
	right_arm_pivot = Node3D.new()
	right_arm_pivot.position = Vector3(0.45, 0.58, 0.0)
	torso_pivot.add_child(right_arm_pivot)
	_add_box(right_arm_pivot, Vector3(0.0, -0.24, 0.0), Vector3(0.20, 0.52, 0.22), body_mat, Vector3(0.0, 0.0, 6.0))
	_add_cyl(right_arm_pivot, Vector3(0.02, -0.53, -0.04), 0.09, 0.09, 0.12, head_mat, Vector3(90.0, 0.0, 0.0))

	if saber_color.get_luminance() > 0.04:
		var hilt_pivot := Node3D.new()
		hilt_pivot.position = Vector3(0.02, -0.54, -0.10)
		hilt_pivot.rotation_degrees = Vector3(78.0, 0.0, 0.0)
		right_arm_pivot.add_child(hilt_pivot)

		# Poignée détaillée en briques chrome/noir
		_add_cyl(hilt_pivot, Vector3(0.0, 0.0, 0.0), 0.045, 0.05, 0.28, chrome_mat)
		_add_cyl(hilt_pivot, Vector3(0.0, -0.02, 0.0), 0.052, 0.052, 0.10, dark_mat)
		_add_cyl(hilt_pivot, Vector3(0.0, 0.15, 0.0), 0.068, 0.055, 0.05, chrome_mat)

		# Lame plasma rétractable
		blade_pivot = Node3D.new()
		blade_pivot.position = Vector3(0.0, 0.18, 0.0)
		blade_pivot.scale = Vector3(1.0, 0.001, 1.0)
		hilt_pivot.add_child(blade_pivot)

		blade_mesh = _add_cyl(blade_pivot, Vector3(0.0, 0.72, 0.0), 0.032, 0.042, 1.44, BrickMat.plasma_glow(saber_color, 7.2))
		blade_mesh.visible = false

		blade_tip_marker = Marker3D.new()
		blade_tip_marker.position = Vector3(0.0, 1.05, 0.0)
		blade_pivot.add_child(blade_tip_marker)

		saber_light = OmniLight3D.new()
		saber_light.light_color = saber_color
		saber_light.light_energy = 0.0
		saber_light.omni_range = 4.2
		saber_light.position = Vector3(0.0, 0.75, 0.0)
		blade_pivot.add_child(saber_light)


func _build_droid() -> void:
	var white_mat := BrickMat.abs_plastic(primary_color, 0.04, 0.12)
	var accent_mat := BrickMat.abs_plastic(accent_color, 0.10, 0.13)
	var dark_mat := BrickMat.abs_plastic(Color("#222630"), 0.18, 0.14)
	var eye_mat := BrickMat.plasma_glow(Color("#FF3B30"), 5.0)
	var holo_mat := BrickMat.plasma_glow(Color("#33E6FF"), 4.0)

	_add_cyl(body_root, Vector3(0.0, 0.54, 0.0), 0.36, 0.36, 0.80, white_mat)
	_add_box(body_root, Vector3(0.0, 0.56, -0.35), Vector3(0.28, 0.42, 0.06), accent_mat)
	_add_box(body_root, Vector3(-0.44, 0.45, 0.0), Vector3(0.16, 0.86, 0.30), white_mat)
	_add_box(body_root, Vector3(0.44, 0.45, 0.0), Vector3(0.16, 0.86, 0.30), white_mat)
	_add_box(body_root, Vector3(-0.44, 0.07, -0.04), Vector3(0.22, 0.14, 0.42), dark_mat)
	_add_box(body_root, Vector3(0.44, 0.07, -0.04), Vector3(0.22, 0.14, 0.42), dark_mat)

	dome_pivot = Node3D.new()
	dome_pivot.position = Vector3(0.0, 0.94, 0.0)
	body_root.add_child(dome_pivot)

	var dome := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.36
	sp.height = 0.72
	sp.is_hemisphere = true
	dome.mesh = sp
	dome.material_override = accent_mat
	dome_pivot.add_child(dome)

	_add_box(dome_pivot, Vector3(0.0, 0.15, -0.33), Vector3(0.14, 0.14, 0.08), dark_mat)
	_add_cyl(dome_pivot, Vector3(0.0, 0.15, -0.37), 0.045, 0.045, 0.03, eye_mat, Vector3(90.0, 0.0, 0.0))
	_add_cyl(dome_pivot, Vector3(0.14, 0.13, -0.33), 0.03, 0.03, 0.03, holo_mat, Vector3(90.0, 0.0, 0.0))


func set_saber_ignited(ignited: bool) -> void:
	saber_ignited = ignited


func set_action(action_name: String) -> void:
	if current_action != action_name:
		current_action = action_name


func get_blade_tip_global_position() -> Vector3:
	if blade_tip_marker and is_inside_tree():
		return blade_tip_marker.global_position
	return global_position + Vector3(0.0, 1.3, 0.0)


func update_animation(delta: float) -> void:
	anim_time += delta

	# Extension / rétraction fluide du sabre plasma
	if blade_pivot:
		var target_ext := 1.0 if saber_ignited else 0.0
		blade_extend = lerpf(blade_extend, target_ext, clampf(delta * 11.0, 0.0, 1.0))
		blade_pivot.scale = Vector3(1.0, maxf(0.001, blade_extend), 1.0)
		if blade_mesh:
			blade_mesh.visible = blade_extend > 0.03
		if saber_light:
			saber_light.light_energy = blade_extend * (2.2 + sin(anim_time * 28.0) * 0.25)

	if archetype == "droid":
		_animate_droid(delta)
		return

	_animate_minifig(delta)


func _animate_droid(delta: float) -> void:
	var hop := 0.0
	if current_action == "droid_spin" or current_action == "cheer":
		hop = absf(sin(anim_time * 8.5)) * 0.24
		if dome_pivot:
			dome_pivot.rotation.y += delta * 6.5
	elif current_action == "talk_bounce":
		hop = absf(sin(anim_time * 6.0)) * 0.10
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 3.5) * 0.7
	else:
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 1.6) * 0.45

	body_root.position.y = lerpf(body_root.position.y, hop, clampf(delta * 12.0, 0.0, 1.0))


func _animate_minifig(delta: float) -> void:
	var k := clampf(delta * 12.0, 0.0, 1.0)
	var t_body_y := 0.0
	var t_body_rot := Vector3.ZERO
	var t_torso_rot := Vector3.ZERO
	var t_lleg_x := 0.0
	var t_rleg_x := 0.0
	var t_larm := Vector3.ZERO
	var t_rarm := Vector3(-0.25, 0.0, 0.0)
	var t_head_y := 0.0

	match current_action:
		"guard":
			t_body_y = absf(sin(anim_time * 3.0)) * 0.04
			t_torso_rot = Vector3(0.08, -0.25, 0.0)
			t_lleg_x = 0.22
			t_rleg_x = -0.22
			t_larm = Vector3(-0.55, 0.2, -0.25)
			t_rarm = Vector3(-0.95 + sin(anim_time * 3.5) * 0.08, -0.15, 0.18)
		"walk", "run":
			var spd := 12.0 if current_action == "run" else 7.5
			var amp := 0.75 if current_action == "run" else 0.45
			t_lleg_x = sin(anim_time * spd) * amp
			t_rleg_x = -sin(anim_time * spd) * amp
			t_larm = Vector3(-sin(anim_time * spd) * amp * 0.7, 0.0, 0.0)
			t_rarm = Vector3(-0.65 + sin(anim_time * spd) * 0.25, 0.0, 0.1)
			t_body_y = absf(sin(anim_time * spd)) * 0.12
			t_torso_rot = Vector3(0.12 if current_action == "run" else 0.05, 0.0, 0.0)
		"slash_right":
			var s := sin(anim_time * 9.5)
			t_torso_rot = Vector3(0.15, s * 0.65, 0.0)
			t_rarm = Vector3(-1.35 + s * 0.85, -0.45 + s * 0.4, 0.35)
			t_larm = Vector3(-0.5, 0.3, -0.3)
			t_lleg_x = 0.30
			t_rleg_x = -0.30
			t_body_y = absf(s) * 0.10
		"slash_left":
			var s := cos(anim_time * 9.5)
			t_torso_rot = Vector3(0.15, -s * 0.65, 0.0)
			t_rarm = Vector3(-1.15 - s * 0.75, 0.55 - s * 0.35, -0.30)
			t_larm = Vector3(-0.7, 0.0, -0.35)
			t_lleg_x = -0.25
			t_rleg_x = 0.25
		"overhead_strike":
			var s := sin(anim_time * 7.5)
			t_torso_rot = Vector3(0.22 - s * 0.25, 0.0, 0.0)
			t_rarm = Vector3(-2.15 + s * 1.15, -0.1, 0.08)
			t_larm = Vector3(-1.4 + s * 0.7, 0.25, -0.15)
			t_body_y = maxf(0.0, -s) * 0.32
		"block":
			t_torso_rot = Vector3(-0.08, 0.28, 0.0)
			t_rarm = Vector3(-1.35, 0.65, -0.55)
			t_larm = Vector3(-0.9, 0.25, -0.2)
			t_lleg_x = 0.28
			t_rleg_x = -0.28
		"clash_lock":
			var vib := sin(anim_time * 38.0) * 0.05
			t_torso_rot = Vector3(0.18, -0.18 + vib, vib)
			t_rarm = Vector3(-1.45 + vib, 0.32, -0.22)
			t_larm = Vector3(-1.15, 0.45, -0.3)
			t_lleg_x = 0.35
			t_rleg_x = -0.35
		"spin_attack":
			t_body_rot = Vector3(0.0, fmod(anim_time * 12.5, TAU), 0.0)
			t_rarm = Vector3(-1.45, -0.5, 0.65)
			t_larm = Vector3(-0.8, 0.0, -0.55)
			t_body_y = 0.35 + absf(sin(anim_time * 6.0)) * 0.25
		"jump_flip":
			var phase := fmod(anim_time * 2.2, 1.0)
			t_body_y = sin(phase * PI) * 1.55
			t_body_rot = Vector3(-phase * TAU, 0.0, 0.0)
			t_lleg_x = 0.55
			t_rleg_x = 0.55
			t_rarm = Vector3(-1.4, 0.0, 0.2)
		"dodge_back":
			t_body_y = absf(sin(anim_time * 6.5)) * 0.45
			t_torso_rot = Vector3(-0.28, 0.0, 0.0)
			t_rarm = Vector3(-1.0, 0.3, -0.25)
			t_lleg_x = -0.4
			t_rleg_x = 0.4
		"knockback":
			t_torso_rot = Vector3(-0.42, 0.2, 0.15)
			t_larm = Vector3(-1.1, 0.0, -0.6)
			t_rarm = Vector3(-0.8, 0.0, 0.6)
			t_body_y = 0.12
		"cheer":
			t_body_y = absf(sin(anim_time * 8.0)) * 0.52
			t_larm = Vector3(-2.5 + sin(anim_time * 12.0) * 0.25, 0.0, -0.35)
			t_rarm = Vector3(-2.5 - sin(anim_time * 12.0) * 0.25, 0.0, 0.35)
		"bow":
			t_torso_rot = Vector3(0.45, 0.0, 0.0)
			t_larm = Vector3(-0.35, 0.2, 0.0)
			t_rarm = Vector3(-0.35, -0.2, 0.0)
		"talk_bounce":
			t_body_y = absf(sin(anim_time * 6.5)) * 0.14
			t_head_y = sin(anim_time * 4.0) * 0.22
			t_larm = Vector3(-0.45 + sin(anim_time * 6.5) * 0.25, 0.0, -0.15)
			t_rarm = Vector3(-0.65 - sin(anim_time * 5.0) * 0.2, 0.0, 0.15)
		_:
			t_body_y = sin(anim_time * 2.4) * 0.03
			t_head_y = sin(anim_time * 1.4) * 0.12

	body_root.position.y = lerpf(body_root.position.y, t_body_y, k)
	if current_action == "spin_attack" or current_action == "jump_flip":
		body_root.rotation = t_body_rot
	else:
		body_root.rotation = body_root.rotation.lerp(t_body_rot, k)

	torso_pivot.rotation = torso_pivot.rotation.lerp(t_torso_rot, k)
	left_leg_pivot.rotation.x = lerpf(left_leg_pivot.rotation.x, t_lleg_x, k)
	right_leg_pivot.rotation.x = lerpf(right_leg_pivot.rotation.x, t_rleg_x, k)
	left_arm_pivot.rotation = left_arm_pivot.rotation.lerp(t_larm, k)
	right_arm_pivot.rotation = right_arm_pivot.rotation.lerp(t_rarm, k)
	head_pivot.rotation.y = lerpf(head_pivot.rotation.y, t_head_y, k)

	if cape_pivot:
		var cape_sway := 0.22 + absf(sin(anim_time * 4.5)) * 0.24
		if current_action in ["run", "spin_attack", "jump_flip", "slash_right", "overhead_strike"]:
			cape_sway += 0.35
		cape_pivot.rotation.x = lerpf(cape_pivot.rotation.x, cape_sway, k)
