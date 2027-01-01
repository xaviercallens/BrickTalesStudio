class_name BrickCharacter
extends CharacterBody3D

## Personnage articulé en vraies pièces physiques LDraw (CC BY 4.0)
## - Sabre LED polycarbonate translucide (shader Light My Bricks) + traînée laser en arc
## - Pouvoir de la Force : aura main gauche + rayon télékinétique vers l'objet saisi

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const Actions := preload("res://artifacts/actions/action_library.gd")
const BLADE_SHADER := preload("res://shaders/lego_lightsaber_blade.gdshader")
const SLASH_ARC_SHADER := preload("res://shaders/saber_slash_arc.gdshader")

@export var char_id: String = "hero"
@export var display_name: String = "Héros"
@export var archetype: String = "knight" # knight | captain | droid
@export var primary_color: Color = Color("#1252C4")
@export var accent_color: Color = Color("#F5C724")
@export var saber_color: Color = Color("#1498FF")

var body_root: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_arm_mount: Node3D
var right_arm_mount: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_hand_pivot: Node3D
var right_hand_pivot: Node3D
var cape_pivot: Node3D
var dome_pivot: Node3D

var blade_pivot: Node3D
var blade_mesh: MeshInstance3D
var blade_tip_marker: Marker3D
var saber_light: OmniLight3D
var slash_arc_mesh: MeshInstance3D
var slash_arc_mat: ShaderMaterial

var force_hand_marker: Marker3D
var force_hand_light: OmniLight3D
var force_beam_mesh: MeshInstance3D
var force_target_node: Node3D = null

var saber_ignited: bool = false
var blade_extend: float = 0.0
var slash_alpha: float = 0.0
var current_action: String = "idle"
var anim_time: float = 0.0


func setup(cfg: Dictionary) -> void:
	char_id = str(cfg.get("id", char_id))
	display_name = str(cfg.get("name", display_name))
	archetype = str(cfg.get("archetype", archetype))
	primary_color = Color(str(cfg.get("primary_color", "#1252C4")))
	accent_color = Color(str(cfg.get("accent_color", "#F5C724")))
	saber_color = Color(str(cfg.get("saber_color", "#1498FF")))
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


func _build_slash_arc_mesh() -> ArrayMesh:
	# Ruban incurvé en arc de cercle (120°) pour la traînée laser des coups de sabre
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 18
	var r_inner := 0.55
	var r_outer := 1.85
	var start_ang := deg_to_rad(-65.0)
	var end_ang := deg_to_rad(65.0)

	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(start_ang, end_ang, u0)
		var a1 := lerpf(start_ang, end_ang, u1)

		var p00 := Vector3(sin(a0) * r_inner, 0.0, -cos(a0) * r_inner)
		var p01 := Vector3(sin(a0) * r_outer, 0.0, -cos(a0) * r_outer)
		var p10 := Vector3(sin(a1) * r_inner, 0.0, -cos(a1) * r_inner)
		var p11 := Vector3(sin(a1) * r_outer, 0.0, -cos(a1) * r_outer)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)

	return st.commit()


func _build_ldraw_minifig() -> void:
	var leg_color := Color("#161922") if archetype == "captain" else Color("#18325E")
	var hip_color := Color("#11131A") if archetype == "captain" else Color("#1F427D")
	var head_yellow := Color("#F7CA24")
	var hand_color := Color("#14171F") if archetype == "captain" else head_yellow

	# 1. Hanches & Jambes LDraw
	var hips := LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hips.obj", hip_color, 0.04, 0.12)
	hips.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(hips)

	right_leg_pivot = Node3D.new()
	right_leg_pivot.position = Vector3(0.20, 0.56, 0.0)
	body_root.add_child(right_leg_pivot)
	right_leg_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_leg_right.obj", leg_color, 0.03, 0.12))

	left_leg_pivot = Node3D.new()
	left_leg_pivot.position = Vector3(-0.20, 0.56, 0.0)
	body_root.add_child(left_leg_pivot)
	left_leg_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_leg_left.obj", leg_color, 0.03, 0.12))

	# 2. Torse imprimé LDraw
	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(torso_pivot)

	var torso_path := "res://artifacts/meshes/minifig_torso_zara.obj" if archetype == "captain" else "res://artifacts/meshes/minifig_torso_leo.obj"
	torso_pivot.add_child(LDrawLoader.create_mesh_instance(torso_path, primary_color, 0.04, 0.11))

	# Traînée laser en arc attachée au torse pour les grands coups de sabre
	slash_arc_mesh = MeshInstance3D.new()
	slash_arc_mesh.mesh = _build_slash_arc_mesh()
	slash_arc_mat = ShaderMaterial.new()
	slash_arc_mat.shader = SLASH_ARC_SHADER
	slash_arc_mat.set_shader_parameter("arc_color", saber_color)
	slash_arc_mat.set_shader_parameter("arc_alpha", 0.0)
	slash_arc_mat.set_shader_parameter("arc_energy", 4.2)
	slash_arc_mesh.material_override = slash_arc_mat
	slash_arc_mesh.position = Vector3(0.15, 0.45, -0.25)
	slash_arc_mesh.visible = false
	torso_pivot.add_child(slash_arc_mesh)

	# 3. Tête imprimée LDraw + Coiffure ou Casque/Visière
	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.66, 0.0)
	torso_pivot.add_child(head_pivot)

	var head_path := "res://artifacts/meshes/minifig_head_zara.obj" if archetype == "captain" else "res://artifacts/meshes/minifig_head_leo.obj"
	head_pivot.add_child(LDrawLoader.create_mesh_instance(head_path, head_yellow, 0.02, 0.11))

	if archetype == "captain":
		head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_helmet.obj", Color("#14171F"), 0.18, 0.09))
		head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_visor.obj", Color("#A8142A"), 0.22, 0.05, 0.65))

		cape_pivot = Node3D.new()
		cape_pivot.position = Vector3(0.0, 0.65, 0.21)
		torso_pivot.add_child(cape_pivot)
		var cape_panel := MeshInstance3D.new()
		var cape_box := BoxMesh.new()
		cape_box.size = Vector3(0.76, 1.04, 0.03)
		cape_panel.mesh = cape_box
		cape_panel.material_override = BrickMat.abs_plastic(Color("#A81420"), 0.01, 0.40, 0.0, 0.18)
		cape_panel.position = Vector3(0.0, -0.52, 0.02)
		cape_pivot.add_child(cape_panel)
	else:
		head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hair_leo.obj", Color("#4E2D15"), 0.02, 0.16))

	# 4. Bras Gauche + Main en C + Émetteur de la Force (télékinésie !)
	left_arm_mount = Node3D.new()
	left_arm_mount.position = Vector3(-0.311, 0.460, 0.0)
	left_arm_mount.rotation_degrees = Vector3(0.0, 0.0, -9.782)
	torso_pivot.add_child(left_arm_mount)

	left_arm_pivot = Node3D.new()
	left_arm_mount.add_child(left_arm_pivot)
	left_arm_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_arm_left.obj", primary_color, 0.04, 0.12))

	left_hand_pivot = Node3D.new()
	left_hand_pivot.position = Vector3(-0.100, -0.378, -0.198)
	left_hand_pivot.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	left_arm_pivot.add_child(left_hand_pivot)
	left_hand_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hand.obj", hand_color, 0.02, 0.11))

	force_hand_marker = Marker3D.new()
	force_hand_marker.position = Vector3(0.0, 0.0, -0.22)
	left_hand_pivot.add_child(force_hand_marker)

	force_hand_light = OmniLight3D.new()
	force_hand_light.light_color = saber_color
	force_hand_light.light_energy = 0.0
	force_hand_light.omni_range = 3.2
	force_hand_marker.add_child(force_hand_light)

	# Rayon télékinétique reliant la main gauche à l'objet soulevé par la Force
	force_beam_mesh = MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.045
	beam_cyl.bottom_radius = 0.085
	beam_cyl.height = 1.0
	beam_cyl.radial_segments = 12
	force_beam_mesh.mesh = beam_cyl
	force_beam_mesh.material_override = BrickMat.plasma_glow(saber_color, 4.8)
	force_beam_mesh.visible = false
	add_child(force_beam_mesh)

	# 5. Bras Droit + Main en C + Sabre Laser LED Polycarbonate LDraw
	right_arm_mount = Node3D.new()
	right_arm_mount.position = Vector3(0.311, 0.460, 0.0)
	right_arm_mount.rotation_degrees = Vector3(0.0, 0.0, 9.782)
	torso_pivot.add_child(right_arm_mount)

	right_arm_pivot = Node3D.new()
	right_arm_mount.add_child(right_arm_pivot)
	right_arm_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_arm_right.obj", primary_color, 0.04, 0.12))

	right_hand_pivot = Node3D.new()
	right_hand_pivot.position = Vector3(0.100, -0.378, -0.198)
	right_hand_pivot.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	right_arm_pivot.add_child(right_hand_pivot)
	right_hand_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hand.obj", hand_color, 0.02, 0.11))

	if saber_color.get_luminance() > 0.04:
		var grip := Node3D.new()
		grip.position = Vector3(0.0, 0.016, -0.198)
		right_hand_pivot.add_child(grip)

		var hilt := LDrawLoader.create_mesh_instance("res://artifacts/meshes/lightsaber_hilt.obj", Color("#D8E0EA"), 0.92, 0.11)
		hilt.rotation_degrees = Vector3(180.0, 0.0, 0.0)
		grip.add_child(hilt)

		blade_pivot = Node3D.new()
		blade_pivot.position = Vector3(0.0, 0.36, 0.0)
		blade_pivot.scale = Vector3(1.0, 0.001, 1.0)
		grip.add_child(blade_pivot)

		# Lame LDraw 30374 avec shader LED polycarbonate (cœur blanc chaud + halo couleur saturée)
		var blade_data := LDrawLoader.load_ldraw_obj("res://artifacts/meshes/lightsaber_blade.obj")
		blade_mesh = MeshInstance3D.new()
		blade_mesh.mesh = blade_data["mesh"]
		var blade_mat := ShaderMaterial.new()
		blade_mat.shader = BLADE_SHADER
		blade_mat.set_shader_parameter("blade_color", saber_color)
		blade_mat.set_shader_parameter("core_energy", 2.0)
		blade_mat.set_shader_parameter("rim_energy", 3.4)
		blade_mat.set_shader_parameter("blade_height", 1.60)
		blade_mesh.material_override = blade_mat
		blade_mesh.visible = false
		blade_pivot.add_child(blade_mesh)

		blade_tip_marker = Marker3D.new()
		blade_tip_marker.position = Vector3(0.0, 1.20, 0.0)
		blade_pivot.add_child(blade_tip_marker)

		# Lumière saturée du sabre projetant de beaux reflets colorés sur le sol sombre du hangar !
		saber_light = OmniLight3D.new()
		saber_light.light_color = saber_color
		saber_light.light_energy = 0.0
		saber_light.omni_range = 5.4
		saber_light.omni_attenuation = 1.35
		saber_light.position = Vector3(0.0, 0.90, 0.0)
		blade_pivot.add_child(saber_light)


func _build_ldraw_droid() -> void:
	var body := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_body.obj", Color("#F4F7FC"), 0.04, 0.11)
	body.position = Vector3(0.0, 0.14, 0.0)
	body_root.add_child(body)

	var panel := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.32, 0.44, 0.06)
	panel.mesh = pb
	panel.material_override = BrickMat.abs_plastic(accent_color, 0.10, 0.12)
	panel.position = Vector3(0.0, 0.62, -0.39)
	body_root.add_child(panel)

	var leg_l := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_leg.obj", Color("#F4F7FC"), 0.04, 0.11)
	leg_l.position = Vector3(-0.46, 0.0, 0.0)
	leg_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	body_root.add_child(leg_l)

	var leg_r := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_leg.obj", Color("#F4F7FC"), 0.04, 0.11)
	leg_r.position = Vector3(0.46, 0.0, 0.0)
	leg_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	body_root.add_child(leg_r)

	dome_pivot = Node3D.new()
	dome_pivot.position = Vector3(0.0, 1.06, 0.0)
	body_root.add_child(dome_pivot)
	dome_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_dome.obj", accent_color, 0.18, 0.10))

	var eye := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.075
	sp.height = 0.15
	eye.mesh = sp
	eye.material_override = BrickMat.plasma_glow(Color("#FF2438"), 5.5)
	eye.position = Vector3(0.0, 0.22, -0.37)
	dome_pivot.add_child(eye)


func set_saber_ignited(ignited: bool) -> void:
	saber_ignited = ignited


func set_action(action_name: String) -> void:
	current_action = action_name


func set_force_target(target: Node3D) -> void:
	force_target_node = target


func get_blade_tip_global_position() -> Vector3:
	if blade_tip_marker and is_inside_tree():
		return blade_tip_marker.global_position
	return global_position + Vector3(0.0, 1.3, 0.0)


func update_animation(delta: float) -> void:
	anim_time += delta

	if blade_pivot:
		var target_ext := 1.0 if saber_ignited else 0.0
		blade_extend = lerpf(blade_extend, target_ext, clampf(delta * 12.0, 0.0, 1.0))
		blade_pivot.scale = Vector3(1.0, maxf(0.001, blade_extend), 1.0)
		if blade_mesh:
			blade_mesh.visible = blade_extend > 0.03
		if saber_light:
			saber_light.light_energy = blade_extend * (2.6 + sin(anim_time * 28.0) * 0.22)

	if archetype == "droid":
		_animate_droid(delta)
		return

	var pose: Dictionary = Actions.evaluate_minifig_pose(current_action, anim_time)
	var k := clampf(delta * 13.0, 0.0, 1.0)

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

	# Traînée laser en arc visible lors des coups de sabre !
	if slash_arc_mesh and slash_arc_mat:
		var is_slashing := saber_ignited and current_action in ["slash_right", "slash_left", "overhead_strike", "spin_attack"]
		slash_alpha = lerpf(slash_alpha, 0.92 if is_slashing else 0.0, clampf(delta * 16.0, 0.0, 1.0))
		slash_arc_mesh.visible = slash_alpha > 0.04
		slash_arc_mat.set_shader_parameter("arc_alpha", slash_alpha)
		if current_action == "overhead_strike":
			slash_arc_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		elif current_action == "slash_left":
			slash_arc_mesh.rotation_degrees = Vector3(14.0, 0.0, -18.0)
		else:
			slash_arc_mesh.rotation_degrees = Vector3(-14.0, 0.0, 18.0)

	# Rayon télékinétique de la Force reliant la main gauche à l'objet soulevé
	_update_force_beam(delta)


func _update_force_beam(delta: float) -> void:
	var channeling := (current_action == "force_lift" or current_action == "force_throw") or is_instance_valid(force_target_node)
	if force_hand_light:
		force_hand_light.light_energy = lerpf(force_hand_light.light_energy, 3.2 if channeling else 0.0, clampf(delta * 12.0, 0.0, 1.0))

	if force_beam_mesh and force_hand_marker and is_instance_valid(force_target_node) and force_target_node.visible:
		var p0 := force_hand_marker.global_position
		var p1 := force_target_node.global_position + Vector3(0.0, 0.42, 0.0)
		var dist := p0.distance_to(p1)
		if dist > 0.15:
			force_beam_mesh.visible = true
			force_beam_mesh.global_position = (p0 + p1) * 0.5
			var dir := (p1 - p0).normalized()
			var up_ref := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
			force_beam_mesh.global_basis = Basis.looking_at(dir, up_ref) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
			force_beam_mesh.scale = Vector3(1.0 + sin(anim_time * 24.0) * 0.18, dist, 1.0 + sin(anim_time * 24.0) * 0.18)
		else:
			force_beam_mesh.visible = false
	elif force_beam_mesh:
		force_beam_mesh.visible = false


func _animate_droid(delta: float) -> void:
	var hop := 0.0
	if current_action == "droid_spin" or current_action == "cheer":
		hop = absf(sin(anim_time * 8.0)) * 0.25
		if dome_pivot:
			dome_pivot.rotation.y += delta * 6.0
	elif current_action == "talk_bounce":
		hop = absf(sin(anim_time * 5.5)) * 0.12
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 3.5) * 0.7
	else:
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 1.6) * 0.45

	body_root.position.y = lerpf(body_root.position.y, hop, clampf(delta * 12.0, 0.0, 1.0))
