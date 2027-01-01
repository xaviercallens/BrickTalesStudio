class_name StudioStage
extends Node3D

const ABS_SHADER := preload("res://shaders/lego_abs_plastic.gdshader")

var characters: Dictionary = {}
var character_home_positions: Dictionary = {}
var crystal_node: Node3D
var crystal_light: OmniLight3D


func build_default_stage(story_characters: Array, planet_mood: String = "desert_sunset") -> void:
	for child in get_children():
		child.queue_free()
	characters.clear()
	character_home_positions.clear()

	_build_baseplate(planet_mood)
	_build_landing_pad()
	_build_crystal_prop()
	_build_background_bricks(planet_mood)
	_spawn_characters(story_characters)


func make_abs_material(color: Color, metallic: float = 0.04, roughness: float = 0.16, emission_energy: float = 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ABS_SHADER
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("metallic_amount", metallic)
	mat.set_shader_parameter("roughness_base", roughness)
	mat.set_shader_parameter("clearcoat_amount", 0.90)
	mat.set_shader_parameter("clearcoat_roughness", 0.07)
	mat.set_shader_parameter("emission_color", color)
	mat.set_shader_parameter("emission_energy", emission_energy)
	return mat


func _add_brick(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, add_studs: bool = true, stud_step: float = 0.8) -> MeshInstance3D:
	var mesh_inst := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mesh_inst.mesh = box
	mesh_inst.material_override = mat
	mesh_inst.position = pos
	parent.add_child(mesh_inst)

	if add_studs:
		var stud_mesh := CylinderMesh.new()
		stud_mesh.top_radius = 0.24
		stud_mesh.bottom_radius = 0.24
		stud_mesh.height = 0.16
		stud_mesh.radial_segments = 16

		var nx: int = maxi(1, int(floor(size.x / stud_step)))
		var nz: int = maxi(1, int(floor(size.z / stud_step)))
		var start_x: float = -((nx - 1) * stud_step) * 0.5
		var start_z: float = -((nz - 1) * stud_step) * 0.5

		for ix in range(nx):
			for iz in range(nz):
				var stud := MeshInstance3D.new()
				stud.mesh = stud_mesh
				stud.material_override = mat
				stud.position = Vector3(start_x + ix * stud_step, size.y * 0.5 + 0.08, start_z + iz * stud_step)
				mesh_inst.add_child(stud)

	return mesh_inst


func _build_baseplate(planet_mood: String) -> void:
	var ground_color := Color("#D6A76C")
	var accent_color := Color("#C28E52")
	if planet_mood == "ice_base":
		ground_color = Color("#DDEAF5")
		accent_color = Color("#A8CBE8")
	elif planet_mood == "forest_moon":
		ground_color = Color("#4B8B46")
		accent_color = Color("#346831")
	elif planet_mood == "starship_hangar":
		ground_color = Color("#464D59")
		accent_color = Color("#2C323B")

	var base_mat := make_abs_material(ground_color, 0.02, 0.20)
	var accent_mat := make_abs_material(accent_color, 0.02, 0.22)

	# Grande plaque de base avec tenons visibles (style diorama brique)
	_add_brick(self, Vector3(0.0, -0.25, 0.0), Vector3(14.4, 0.5, 10.4), base_mat, true, 0.8)
	_add_brick(self, Vector3(-4.8, 0.15, -3.2), Vector3(3.2, 0.3, 2.4), accent_mat, true, 0.8)
	_add_brick(self, Vector3(4.8, 0.15, -3.2), Vector3(3.2, 0.3, 2.4), accent_mat, true, 0.8)


func _build_landing_pad() -> void:
	var pad_dark := make_abs_material(Color("#363D47"), 0.12, 0.15)
	var pad_trim := make_abs_material(Color("#E6A92E"), 0.05, 0.14)
	var beacon_mat := make_abs_material(Color("#33E6FF"), 0.0, 0.08, 3.5)

	_add_brick(self, Vector3(0.0, 0.12, -0.4), Vector3(5.6, 0.24, 4.0), pad_dark, false)
	_add_brick(self, Vector3(0.0, 0.26, -2.3), Vector3(5.6, 0.1, 0.25), pad_trim, false)
	_add_brick(self, Vector3(0.0, 0.26, 1.5), Vector3(5.6, 0.1, 0.25), pad_trim, false)

	for sx in [-2.6, 2.6]:
		for sz in [-2.2, 1.4]:
			var lamp := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.16
			cyl.bottom_radius = 0.18
			cyl.height = 0.22
			lamp.mesh = cyl
			lamp.material_override = beacon_mat
			lamp.position = Vector3(sx, 0.34, sz)
			add_child(lamp)


func _build_crystal_prop() -> void:
	crystal_node = Node3D.new()
	crystal_node.position = Vector3(0.0, 0.25, 0.55)
	add_child(crystal_node)

	var base_mat := make_abs_material(Color("#555E6B"), 0.1, 0.18)
	var glow_mat := make_abs_material(Color("#2FF3FF"), 0.0, 0.08, 4.2)

	_add_brick(crystal_node, Vector3(0.0, 0.14, 0.0), Vector3(0.8, 0.28, 0.8), base_mat, true, 0.8)

	var shard := MeshInstance3D.new()
	var prism := CylinderMesh.new()
	prism.top_radius = 0.02
	prism.bottom_radius = 0.22
	prism.height = 0.72
	prism.radial_segments = 6
	shard.mesh = prism
	shard.material_override = glow_mat
	shard.position = Vector3(0.0, 0.65, 0.0)
	crystal_node.add_child(shard)

	crystal_light = OmniLight3D.new()
	crystal_light.light_color = Color("#4DF5FF")
	crystal_light.light_energy = 1.8
	crystal_light.omni_range = 4.5
	crystal_light.position = Vector3(0.0, 0.85, 0.0)
	crystal_node.add_child(crystal_light)


func _build_background_bricks(planet_mood: String) -> void:
	var pillar_col := Color("#B87B44") if planet_mood == "desert_sunset" else Color("#7B8FA6")
	var pillar_mat := make_abs_material(pillar_col, 0.03, 0.18)
	var crate_mat := make_abs_material(Color("#D6453A"), 0.04, 0.14)
	var crate_top := make_abs_material(Color("#F0C43E"), 0.04, 0.14)

	_add_brick(self, Vector3(-5.2, 1.35, -3.5), Vector3(1.6, 2.4, 1.6), pillar_mat, true, 0.8)
	_add_brick(self, Vector3(5.2, 1.55, -3.5), Vector3(1.6, 2.8, 1.6), pillar_mat, true, 0.8)
	_add_brick(self, Vector3(-4.2, 0.5, 1.8), Vector3(1.6, 1.0, 1.6), crate_mat, true, 0.8)
	_add_brick(self, Vector3(4.2, 0.4, 1.6), Vector3(1.6, 0.8, 0.8), crate_top, true, 0.8)


func _spawn_characters(story_characters: Array) -> void:
	var slots: Array[Vector3] = [
		Vector3(-2.1, 0.25, -0.35),
		Vector3(0.0, 0.25, -1.15),
		Vector3(2.1, 0.25, -0.35),
		Vector3(-3.3, 0.25, 0.6),
		Vector3(3.3, 0.25, 0.6),
	]

	for i in range(story_characters.size()):
		var cdata: Dictionary = story_characters[i]
		var cid: String = str(cdata.get("id", "char_%d" % i))
		var archetype: String = str(cdata.get("archetype", "knight"))
		var primary := Color(str(cdata.get("primary_color", "#2A6FDB")))
		var accent := Color(str(cdata.get("accent_color", "#F2C94C")))
		var saber := Color(str(cdata.get("saber_color", "#33E6FF")))

		var char_root: Node3D
		if archetype == "droid":
			char_root = _create_brick_droid(primary, accent)
		else:
			char_root = _create_brick_minifig(primary, accent, saber, archetype == "knight" or archetype == "captain")

		var pos: Vector3 = slots[i % slots.size()]
		add_child(char_root)
		char_root.look_at_from_position(pos, Vector3(0.0, pos.y, 2.5), Vector3.UP)

		characters[cid] = char_root
		character_home_positions[cid] = pos


func _create_brick_minifig(primary: Color, accent: Color, saber_col: Color, has_saber: bool) -> Node3D:
	var root := Node3D.new()
	var body_mat := make_abs_material(primary, 0.04, 0.14)
	var accent_mat := make_abs_material(accent, 0.05, 0.15)
	var head_mat := make_abs_material(Color("#F6CE3B"), 0.02, 0.12)
	var dark_mat := make_abs_material(Color("#1D2129"), 0.15, 0.14)

	# Jambes
	_add_brick(root, Vector3(-0.18, 0.34, 0.0), Vector3(0.28, 0.68, 0.34), accent_mat, false)
	_add_brick(root, Vector3(0.18, 0.34, 0.0), Vector3(0.28, 0.68, 0.34), accent_mat, false)

	# Torse
	_add_brick(root, Vector3(0.0, 1.02, 0.0), Vector3(0.68, 0.68, 0.38), body_mat, false)

	# Tête cylindrique + tenon emblématique
	var head := MeshInstance3D.new()
	var head_cyl := CylinderMesh.new()
	head_cyl.top_radius = 0.25
	head_cyl.bottom_radius = 0.25
	head_cyl.height = 0.44
	head.mesh = head_cyl
	head.material_override = head_mat
	head.position = Vector3(0.0, 1.62, 0.0)
	root.add_child(head)

	var stud := MeshInstance3D.new()
	var stud_cyl := CylinderMesh.new()
	stud_cyl.top_radius = 0.12
	stud_cyl.bottom_radius = 0.12
	stud_cyl.height = 0.10
	stud.mesh = stud_cyl
	stud.material_override = head_mat
	stud.position = Vector3(0.0, 0.27, 0.0)
	head.add_child(stud)

	# Yeux stylisés
	for ex in [-0.09, 0.09]:
		var eye := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.035
		sp.height = 0.07
		eye.mesh = sp
		eye.material_override = dark_mat
		eye.position = Vector3(ex, 0.04, -0.23)
		head.add_child(eye)

	# Bras gauche
	_add_brick(root, Vector3(-0.46, 1.02, 0.0), Vector3(0.20, 0.56, 0.22), body_mat, false)

	# Pivot bras droit (pour agiter le sabre plasma)
	var right_arm := Node3D.new()
	right_arm.name = "RightArmPivot"
	right_arm.position = Vector3(0.46, 1.24, 0.0)
	root.add_child(right_arm)
	_add_brick(right_arm, Vector3(0.0, -0.22, 0.0), Vector3(0.20, 0.56, 0.22), body_mat, false)

	if has_saber and saber_col.get_luminance() > 0.05:
		var hilt := MeshInstance3D.new()
		var hilt_cyl := CylinderMesh.new()
		hilt_cyl.top_radius = 0.04
		hilt_cyl.bottom_radius = 0.045
		hilt_cyl.height = 0.24
		hilt.mesh = hilt_cyl
		hilt.material_override = dark_mat
		hilt.position = Vector3(0.0, -0.48, -0.14)
		hilt.rotation_degrees = Vector3(70.0, 0.0, 0.0)
		right_arm.add_child(hilt)

		var blade := MeshInstance3D.new()
		blade.name = "PlasmaBlade"
		var blade_cyl := CylinderMesh.new()
		blade_cyl.top_radius = 0.032
		blade_cyl.bottom_radius = 0.038
		blade_cyl.height = 1.25
		blade.mesh = blade_cyl
		blade.material_override = make_abs_material(saber_col, 0.0, 0.06, 5.5)
		blade.position = Vector3(0.0, 0.72, 0.0)
		hilt.add_child(blade)

		var saber_light := OmniLight3D.new()
		saber_light.light_color = saber_col
		saber_light.light_energy = 1.4
		saber_light.omni_range = 3.2
		saber_light.position = Vector3(0.0, 0.6, 0.0)
		blade.add_child(saber_light)

	return root


func _create_brick_droid(primary: Color, accent: Color) -> Node3D:
	var root := Node3D.new()
	var white_mat := make_abs_material(primary, 0.04, 0.13)
	var accent_mat := make_abs_material(accent, 0.08, 0.14)
	var eye_mat := make_abs_material(Color("#FF3B30"), 0.0, 0.08, 4.0)

	# Corps cylindrique
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.78
	body.mesh = cyl
	body.material_override = white_mat
	body.position = Vector3(0.0, 0.52, 0.0)
	root.add_child(body)

	# Pieds latéraux
	_add_brick(root, Vector3(-0.42, 0.42, 0.0), Vector3(0.16, 0.84, 0.30), white_mat, false)
	_add_brick(root, Vector3(0.42, 0.42, 0.0), Vector3(0.16, 0.84, 0.30), white_mat, false)

	# Dôme rotatif
	var dome_pivot := Node3D.new()
	dome_pivot.name = "DomePivot"
	dome_pivot.position = Vector3(0.0, 0.91, 0.0)
	root.add_child(dome_pivot)

	var dome := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.34
	sp.height = 0.68
	sp.is_hemisphere = true
	dome.mesh = sp
	dome.material_override = accent_mat
	dome_pivot.add_child(dome)

	var eye := MeshInstance3D.new()
	var eye_box := BoxMesh.new()
	eye_box.size = Vector3(0.12, 0.12, 0.08)
	eye.mesh = eye_box
	eye.material_override = eye_mat
	eye.position = Vector3(0.0, 0.14, -0.32)
	dome_pivot.add_child(eye)

	return root
