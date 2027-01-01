class_name BrickCharacter
extends CharacterBody3D

## Personnage articulé en vraies pièces physiques LDraw (CC BY 4.0)
## Repère canonique vérifié par captures QA : +X Droite, +Y Haut, -Z Avant.
## Pivots mécaniques exacts issus de l'assemblage LDraw officiel 973c01 / 3815c01.

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const Actions := preload("res://artifacts/actions/action_library.gd")

@export var char_id: String = "hero"
@export var display_name: String = "Héros"
@export var archetype: String = "knight" # knight | captain | droid
@export var primary_color: Color = Color("#1E62C8")
@export var accent_color: Color = Color("#F2C94C")
@export var saber_color: Color = Color("#33E6FF")

var body_root: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_arm_mount: Node3D
var right_arm_mount: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var right_hand_pivot: Node3D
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


func setup(cfg: Dictionary) -> void:
	char_id = str(cfg.get("id", char_id))
	display_name = str(cfg.get("name", display_name))
	archetype = str(cfg.get("archetype", archetype))
	primary_color = Color(str(cfg.get("primary_color", "#1E62C8")))
	accent_color = Color(str(cfg.get("accent_color", "#F2C94C")))
	saber_color = Color(str(cfg.get("saber_color", "#33E6FF")))
	_rebuild_mesh()


func _ready() -> void:
	if body_root == null:
		_rebuild_mesh()


func _rebuild_mesh() -> void:
	for c in get_children():
		c.queue_free()

	# Collision physique CharacterBody3D calibrée sur la hauteur réelle de la minifig (1.96 m)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.96 if archetype != "droid" else 1.45
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	collision_layer = 2
	collision_mask = 1

	body_root = Node3D.new()
	body_root.name = "BodyRoot"
	add_child(body_root)

	if archetype == "droid":
		_build_ldraw_droid()
	else:
		_build_ldraw_minifig()


func _build_ldraw_minifig() -> void:
	var leg_color := accent_color if archetype == "captain" else Color("#243A5E")
	var hip_color := Color("#1D222B") if archetype == "captain" else Color("#2D4A78")
	var head_yellow := Color("#F7CA24")
	var hand_color := Color("#20242D") if archetype == "captain" else head_yellow

	# 1. Hanches LDraw (3815.dat) : bas des pieds = Y=0.0, pivot jambes = Y=0.56, ceinture = Y=0.80
	var hips := LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hips.obj", hip_color, 0.04, 0.13)
	hips.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(hips)

	# 2. Jambes articulées autour du vrai axe de hanche (Y=0.56, X=±0.20)
	right_leg_pivot = Node3D.new()
	right_leg_pivot.name = "RightLegPivot"
	right_leg_pivot.position = Vector3(0.20, 0.56, 0.0)
	body_root.add_child(right_leg_pivot)
	right_leg_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_leg_right.obj", leg_color, 0.03, 0.13))

	left_leg_pivot = Node3D.new()
	left_leg_pivot.name = "LeftLegPivot"
	left_leg_pivot.position = Vector3(-0.20, 0.56, 0.0)
	body_root.add_child(left_leg_pivot)
	left_leg_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_leg_left.obj", leg_color, 0.03, 0.13))

	# 3. Torse imprimé LDraw (973p5b pour Léo, 973p6a pour Zara) posé sur la ceinture (Y=0.80)
	torso_pivot = Node3D.new()
	torso_pivot.name = "TorsoPivot"
	torso_pivot.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(torso_pivot)

	var torso_path := "res://artifacts/meshes/minifig_torso_zara.obj" if archetype == "captain" else "res://artifacts/meshes/minifig_torso_leo.obj"
	torso_pivot.add_child(LDrawLoader.create_mesh_instance(torso_path, primary_color, 0.04, 0.12))

	# 4. Tête imprimée LDraw + Coiffure (Léo) ou Casque + Visière teintée (Zara)
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 0.66, 0.0)
	torso_pivot.add_child(head_pivot)

	var head_path := "res://artifacts/meshes/minifig_head_zara.obj" if archetype == "captain" else "res://artifacts/meshes/minifig_head_leo.obj"
	head_pivot.add_child(LDrawLoader.create_mesh_instance(head_path, head_yellow, 0.02, 0.11))

	if archetype == "captain":
		head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_helmet.obj", Color("#1F232C"), 0.16, 0.11))
		# Visière sombre brillante avec subtil reflet cramoisi (sans éblouissement)
		head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_visor.obj", Color("#6B1526"), 0.25, 0.06, 0.35))

		# Cape articulée attachée derrière le cou (+Z) — pivote vers -X pour flotter en arrière (+Z)
		cape_pivot = Node3D.new()
		cape_pivot.name = "CapePivot"
		cape_pivot.position = Vector3(0.0, 0.65, 0.21)
		torso_pivot.add_child(cape_pivot)
		var cape_panel := MeshInstance3D.new()
		var cape_box := BoxMesh.new()
		cape_box.size = Vector3(0.76, 1.02, 0.03)
		cape_panel.mesh = cape_box
		cape_panel.material_override = BrickMat.abs_plastic(Color("#8E1922"), 0.01, 0.42, 0.0, 0.20)
		cape_panel.position = Vector3(0.0, -0.51, 0.02)
		cape_pivot.add_child(cape_panel)
	else:
		head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hair_leo.obj", Color("#5B371C"), 0.02, 0.18))

	# 5. Bras Gauche (3819.dat) — angle d'épaule officiel -9.782° autour de Z
	#    Main en C inclinée à -45° autour de X pour que la tige du poignet rentre EXACTEMENT dans l'avant-bras !
	left_arm_mount = Node3D.new()
	left_arm_mount.position = Vector3(-0.311, 0.460, 0.0)
	left_arm_mount.rotation_degrees = Vector3(0.0, 0.0, -9.782)
	torso_pivot.add_child(left_arm_mount)

	left_arm_pivot = Node3D.new()
	left_arm_pivot.name = "LeftArmPivot"
	left_arm_mount.add_child(left_arm_pivot)
	left_arm_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_arm_left.obj", primary_color, 0.04, 0.13))

	var left_hand := Node3D.new()
	left_hand.position = Vector3(-0.100, -0.378, -0.198)
	left_hand.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	left_arm_pivot.add_child(left_hand)
	left_hand.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hand.obj", hand_color, 0.02, 0.12))

	# 6. Bras Droit (3818.dat) — angle d'épaule officiel +9.782° autour de Z
	right_arm_mount = Node3D.new()
	right_arm_mount.position = Vector3(0.311, 0.460, 0.0)
	right_arm_mount.rotation_degrees = Vector3(0.0, 0.0, 9.782)
	torso_pivot.add_child(right_arm_mount)

	right_arm_pivot = Node3D.new()
	right_arm_pivot.name = "RightArmPivot"
	right_arm_mount.add_child(right_arm_pivot)
	right_arm_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_arm_right.obj", primary_color, 0.04, 0.13))

	right_hand_pivot = Node3D.new()
	right_hand_pivot.name = "RightHandPivot"
	right_hand_pivot.position = Vector3(0.100, -0.378, -0.198)
	right_hand_pivot.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	right_arm_pivot.add_child(right_hand_pivot)
	right_hand_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hand.obj", hand_color, 0.02, 0.12))

	# 7. Sabre Plasma LDraw (Poignée 23306.dat + Lame 30374.dat)
	#    Vérifié par QA : la main étant à -45°, la direction +Y locale pointe HAUT-AVANT quand le bras est en garde !
	#    Sur 23306.dat l'émetteur évasé est à Y=-0.40 : on retourne la poignée (180° X) pour que l'émetteur ET la lame
	#    sortent ensemble par le HAUT-AVANT (+Y local de la main) !
	if saber_color.get_luminance() > 0.04:
		var grip := Node3D.new()
		grip.name = "SaberGrip"
		grip.position = Vector3(0.0, 0.016, -0.198)
		right_hand_pivot.add_child(grip)

		var hilt := LDrawLoader.create_mesh_instance("res://artifacts/meshes/lightsaber_hilt.obj", Color("#C8D2DE"), 0.88, 0.14)
		hilt.rotation_degrees = Vector3(180.0, 0.0, 0.0)
		grip.add_child(hilt)

		blade_pivot = Node3D.new()
		blade_pivot.name = "BladePivot"
		blade_pivot.position = Vector3(0.0, 0.36, 0.0)
		blade_pivot.scale = Vector3(1.0, 0.001, 1.0)
		grip.add_child(blade_pivot)

		blade_mesh = LDrawLoader.create_mesh_instance("res://artifacts/meshes/lightsaber_blade.obj", saber_color, 0.0, 0.05, 5.2)
		blade_mesh.visible = false
		blade_pivot.add_child(blade_mesh)

		blade_tip_marker = Marker3D.new()
		blade_tip_marker.position = Vector3(0.0, 1.15, 0.0)
		blade_pivot.add_child(blade_tip_marker)

		saber_light = OmniLight3D.new()
		saber_light.light_color = saber_color
		saber_light.light_energy = 0.0
		saber_light.omni_range = 3.2
		saber_light.position = Vector3(0.0, 0.85, 0.0)
		blade_pivot.add_child(saber_light)


func _build_ldraw_droid() -> void:
	# Vrai droïde astromécano LDraw : corps 30361a + dôme 30367b + jambes 17486 (tiges emboîtées vers l'intérieur !)
	var body := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_body.obj", primary_color, 0.04, 0.12)
	body.position = Vector3(0.0, 0.14, 0.0)
	body_root.add_child(body)

	var panel := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.32, 0.44, 0.06)
	panel.mesh = pb
	panel.material_override = BrickMat.abs_plastic(accent_color, 0.08, 0.13)
	panel.position = Vector3(0.0, 0.62, -0.39)
	body_root.add_child(panel)

	# Jambes 17486 : le pin est sur -Z local ; en tournant -90° Y à gauche (+X vers corps) et +90° Y à droite (-X vers corps),
	# les tiges s'emboîtent proprement dans le corps cylindrique !
	var leg_l := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_leg.obj", primary_color, 0.04, 0.12)
	leg_l.position = Vector3(-0.46, 0.0, 0.0)
	leg_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	body_root.add_child(leg_l)

	var leg_r := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_leg.obj", primary_color, 0.04, 0.12)
	leg_r.position = Vector3(0.46, 0.0, 0.0)
	leg_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	body_root.add_child(leg_r)

	dome_pivot = Node3D.new()
	dome_pivot.name = "DomePivot"
	dome_pivot.position = Vector3(0.0, 1.06, 0.0)
	body_root.add_child(dome_pivot)
	dome_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_dome.obj", accent_color, 0.12, 0.12))

	var eye := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.075
	sp.height = 0.15
	eye.mesh = sp
	eye.material_override = BrickMat.plasma_glow(Color("#FF3B30"), 4.2)
	eye.position = Vector3(0.0, 0.22, -0.37)
	dome_pivot.add_child(eye)


func set_saber_ignited(ignited: bool) -> void:
	saber_ignited = ignited


func set_action(action_name: String) -> void:
	current_action = action_name


func get_blade_tip_global_position() -> Vector3:
	if blade_tip_marker and is_inside_tree():
		return blade_tip_marker.global_position
	return global_position + Vector3(0.0, 1.3, 0.0)


func update_animation(delta: float) -> void:
	anim_time += delta

	if blade_pivot:
		var target_ext := 1.0 if saber_ignited else 0.0
		blade_extend = lerpf(blade_extend, target_ext, clampf(delta * 11.0, 0.0, 1.0))
		blade_pivot.scale = Vector3(1.0, maxf(0.001, blade_extend), 1.0)
		if blade_mesh:
			blade_mesh.visible = blade_extend > 0.03
		if saber_light:
			saber_light.light_energy = blade_extend * (1.05 + sin(anim_time * 28.0) * 0.12)

	if archetype == "droid":
		_animate_droid(delta)
		return

	var pose: Dictionary = Actions.evaluate_minifig_pose(current_action, anim_time)
	var k := clampf(delta * 12.0, 0.0, 1.0)

	body_root.position.y = lerpf(body_root.position.y, float(pose["body_y"]), k)
	if current_action == "spin_attack" or current_action == "jump_flip":
		body_root.rotation = pose["body_rot"]
	else:
		body_root.rotation = body_root.rotation.lerp(pose["body_rot"], k)

	torso_pivot.rotation = torso_pivot.rotation.lerp(pose["torso_rot"], k)
	head_pivot.rotation = head_pivot.rotation.lerp(pose["head_rot"], k)
	left_leg_pivot.rotation.x = lerpf(left_leg_pivot.rotation.x, float(pose["l_leg_x"]), k)
	right_leg_pivot.rotation.x = lerpf(right_leg_pivot.rotation.x, float(pose["r_leg_x"]), k)
	left_arm_pivot.rotation = left_arm_pivot.rotation.lerp(pose["l_arm_rot"], k)
	right_arm_pivot.rotation = right_arm_pivot.rotation.lerp(pose["r_arm_rot"], k)
	if right_hand_pivot:
		var base_hand := Vector3(deg_to_rad(-45.0), 0.0, 0.0)
		right_hand_pivot.rotation = right_hand_pivot.rotation.lerp(base_hand + pose["r_hand_rot"], k)
	if cape_pivot:
		cape_pivot.rotation.x = lerpf(cape_pivot.rotation.x, float(pose["cape_x"]), k)


func _animate_droid(delta: float) -> void:
	var hop := 0.0
	if current_action == "droid_spin" or current_action == "cheer":
		hop = absf(sin(anim_time * 8.0)) * 0.22
		if dome_pivot:
			dome_pivot.rotation.y += delta * 5.8
	elif current_action == "talk_bounce":
		hop = absf(sin(anim_time * 5.5)) * 0.10
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 3.5) * 0.7
	else:
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 1.6) * 0.45

	body_root.position.y = lerpf(body_root.position.y, hop, clampf(delta * 12.0, 0.0, 1.0))
