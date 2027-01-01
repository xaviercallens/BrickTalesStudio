class_name DuelArena
extends Node3D

const BrickMat := preload("res://scripts/brick_materials.gd")

var crystal_node: Node3D
var crystal_light: OmniLight3D
var destructible_crates: Array[Node3D] = []
var crate_intact: Array[bool] = []
var flying_debris: Array[Dictionary] = []
var sparks: Array[Dictionary] = []
var clash_flash_light: OmniLight3D
var spark_container: Node3D
var debris_container: Node3D


func build_arena() -> void:
	for c in get_children():
		c.queue_free()
	destructible_crates.clear()
	crate_intact.clear()
	flying_debris.clear()
	sparks.clear()

	_build_studded_ground()
	_build_bridge_and_platforms()
	_build_temple_arches()
	_build_parked_brick_shuttle()
	_build_energy_crystal()
	_build_destructible_crates()

	spark_container = Node3D.new()
	spark_container.name = "Sparks"
	add_child(spark_container)

	debris_container = Node3D.new()
	debris_container.name = "Debris"
	add_child(debris_container)

	clash_flash_light = OmniLight3D.new()
	clash_flash_light.light_color = Color("#FFF0A6")
	clash_flash_light.light_energy = 0.0
	clash_flash_light.omni_range = 7.5
	add_child(clash_flash_light)


func _add_solid_brick(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, with_collision: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	if with_collision:
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = size
		shape.shape = bshape
		body.add_child(shape)
		mi.add_child(body)

	return mi


func _add_stud_grid_multimesh(parent: Node3D, origin: Vector3, nx: int, nz: int, step: float, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = nx * nz

	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.24
	cyl.bottom_radius = 0.24
	cyl.height = 0.14
	cyl.radial_segments = 14
	mm.mesh = cyl

	var start_x := -((nx - 1) * step) * 0.5
	var start_z := -((nz - 1) * step) * 0.5
	var idx := 0
	for ix in range(nx):
		for iz in range(nz):
			var p := origin + Vector3(start_x + ix * step, 0.0, start_z + iz * step)
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, p))
			idx += 1

	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	parent.add_child(mmi)


func _build_studded_ground() -> void:
	var sand_mat := BrickMat.abs_plastic(Color("#D8A66A"), 0.02, 0.18)
	var sand_dark := BrickMat.abs_plastic(Color("#BF894E"), 0.02, 0.20)
	_add_solid_brick(self, Vector3(0.0, -0.35, 0.0), Vector3(24.0, 0.7, 16.0), sand_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 0.07, 0.0), 28, 18, 0.8, sand_mat)

	# Bordures décoratives en briques
	_add_solid_brick(self, Vector3(0.0, 0.15, -7.2), Vector3(22.4, 0.3, 1.2), sand_dark, true)
	_add_solid_brick(self, Vector3(0.0, 0.15, 7.2), Vector3(22.4, 0.3, 1.2), sand_dark, true)


func _build_bridge_and_platforms() -> void:
	var slate_mat := BrickMat.abs_plastic(Color("#363D4A"), 0.12, 0.14)
	var trim_gold := BrickMat.abs_plastic(Color("#E8AE2F"), 0.06, 0.13)
	var neon_cyan := BrickMat.plasma_glow(Color("#33E6FF"), 4.2)

	# Pont central surélevé de duel (y top = 0.25)
	_add_solid_brick(self, Vector3(0.0, 0.125, 0.0), Vector3(11.2, 0.25, 4.4), slate_mat, true)
	_add_solid_brick(self, Vector3(0.0, 0.27, -2.15), Vector3(11.2, 0.08, 0.22), trim_gold, false)
	_add_solid_brick(self, Vector3(0.0, 0.27, 2.15), Vector3(11.2, 0.08, 0.22), trim_gold, false)

	# Plateformes latérales Ouest & Est (avec marches)
	for side in [-1.0, 1.0]:
		_add_solid_brick(self, Vector3(side * 7.6, 0.45, 0.0), Vector3(4.0, 0.9, 5.6), slate_mat, true)
		_add_stud_grid_multimesh(self, Vector3(side * 7.6, 0.97, 0.0), 4, 6, 0.8, slate_mat)
		_add_solid_brick(self, Vector3(side * 5.8, 0.25, 0.0), Vector3(0.9, 0.5, 3.6), trim_gold, true)

		# Balises lumineuses aux coins du pont
		for bz in [-2.0, 2.0]:
			var beacon := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.16
			c.bottom_radius = 0.20
			c.height = 0.30
			beacon.mesh = c
			beacon.material_override = neon_cyan
			beacon.position = Vector3(side * 5.3, 0.40, bz)
			add_child(beacon)

	# Poste d'observation de BRIK-2 au fond
	_add_solid_brick(self, Vector3(0.0, 0.35, -4.6), Vector3(3.6, 0.7, 2.4), slate_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 0.77, -4.6), 4, 2, 0.8, trim_gold)


func _build_temple_arches() -> void:
	var stone_mat := BrickMat.abs_plastic(Color("#B67B47"), 0.03, 0.19)
	var accent_red := BrickMat.abs_plastic(Color("#C93A2B"), 0.05, 0.14)
	var glow_amber := BrickMat.plasma_glow(Color("#FFB833"), 3.6)

	for sx in [-6.8, 6.8]:
		_add_solid_brick(self, Vector3(sx, 2.3, -5.8), Vector3(1.6, 4.6, 1.6), stone_mat, true)
		_add_solid_brick(self, Vector3(sx, 4.8, -5.8), Vector3(2.0, 0.5, 2.0), accent_red, true)
		_add_solid_brick(self, Vector3(sx, 3.1, -4.95), Vector3(0.35, 1.1, 0.12), glow_amber, false)

	# Linteau d'arche en briques au fond
	_add_solid_brick(self, Vector3(0.0, 4.85, -5.8), Vector3(12.2, 0.75, 1.4), stone_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 5.29, -5.8), 14, 1, 0.8, accent_red)


func _build_parked_brick_shuttle() -> void:
	# Petit vaisseau spatial en briques garé en arrière-plan pour l'ambiance Star-Opera !
	var ship := Node3D.new()
	ship.position = Vector3(-7.6, 1.25, -4.2)
	ship.rotation_degrees = Vector3(0.0, 28.0, 0.0)
	add_child(ship)

	var hull := BrickMat.abs_plastic(Color("#ECEFF4"), 0.06, 0.12)
	var stripe := BrickMat.abs_plastic(Color("#2A6FDB"), 0.06, 0.13)
	var glass := BrickMat.abs_plastic(Color("#1A2433"), 0.25, 0.06)
	var engine := BrickMat.plasma_glow(Color("#38D6FF"), 5.5)

	_add_solid_brick(ship, Vector3(0.0, 0.35, 0.0), Vector3(1.4, 0.65, 3.2), hull, false)
	_add_solid_brick(ship, Vector3(0.0, 0.75, -0.3), Vector3(0.95, 0.45, 1.3), glass, false)
	_add_solid_brick(ship, Vector3(-1.45, 0.28, 0.3), Vector3(1.8, 0.16, 1.4), stripe, false)
	_add_solid_brick(ship, Vector3(1.45, 0.28, 0.3), Vector3(1.8, 0.16, 1.4), stripe, false)
	_add_solid_brick(ship, Vector3(-0.35, 0.35, 1.65), Vector3(0.32, 0.32, 0.16), engine, false)
	_add_solid_brick(ship, Vector3(0.35, 0.35, 1.65), Vector3(0.32, 0.32, 0.16), engine, false)


func _build_energy_crystal() -> void:
	crystal_node = Node3D.new()
	crystal_node.position = Vector3(0.0, 0.30, -2.55)
	add_child(crystal_node)

	var ped := BrickMat.abs_plastic(Color("#4E5666"), 0.12, 0.16)
	var glow := BrickMat.plasma_glow(Color("#30F2FF"), 5.2)
	_add_solid_brick(crystal_node, Vector3(0.0, 0.18, 0.0), Vector3(0.95, 0.36, 0.95), ped, false)

	var shard := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.02
	c.bottom_radius = 0.26
	c.height = 0.85
	c.radial_segments = 6
	shard.mesh = c
	shard.material_override = glow
	shard.position = Vector3(0.0, 0.78, 0.0)
	crystal_node.add_child(shard)

	crystal_light = OmniLight3D.new()
	crystal_light.light_color = Color("#4DF5FF")
	crystal_light.light_energy = 1.9
	crystal_light.omni_range = 5.5
	crystal_light.position = Vector3(0.0, 1.0, 0.0)
	crystal_node.add_child(crystal_light)


func _build_destructible_crates() -> void:
	var crate_positions: Array[Vector3] = [
		Vector3(-3.2, 0.65, 1.45),
		Vector3(3.2, 0.65, 1.45),
		Vector3(0.0, 0.65, 1.65),
	]
	var crate_colors: Array[Color] = [
		Color("#E04538"),
		Color("#F2C037"),
		Color("#2FA866"),
	]

	for i in range(crate_positions.size()):
		var crate := Node3D.new()
		crate.position = crate_positions[i]
		add_child(crate)

		var main_mat := BrickMat.abs_plastic(crate_colors[i], 0.04, 0.13)
		var lid_mat := BrickMat.abs_plastic(Color("#2D333E"), 0.10, 0.15)
		_add_solid_brick(crate, Vector3.ZERO, Vector3(0.85, 0.80, 0.85), main_mat, false)
		_add_solid_brick(crate, Vector3(0.0, 0.45, 0.0), Vector3(0.92, 0.12, 0.92), lid_mat, false)

		destructible_crates.append(crate)
		crate_intact.append(true)


func reset_crates() -> void:
	for i in range(destructible_crates.size()):
		destructible_crates[i].visible = true
		crate_intact[i] = true


func smash_crate(index: int) -> void:
	if index < 0 or index >= destructible_crates.size():
		return
	if not crate_intact[index]:
		return
	crate_intact[index] = false
	var crate := destructible_crates[index]
	crate.visible = false
	_spawn_brick_explosion(crate.global_position)


func smash_nearest_crate(world_pos: Vector3, max_dist: float = 2.6) -> bool:
	for i in range(destructible_crates.size()):
		if crate_intact[i] and destructible_crates[i].global_position.distance_to(world_pos) <= max_dist:
			smash_crate(i)
			return true
	return false


func _spawn_brick_explosion(origin: Vector3) -> void:
	var stud_colors: Array[Color] = [
		Color("#33E6FF"),
		Color("#FFD13B"),
		Color("#FF4D6D"),
		Color("#4CE08A"),
		Color("#FFFFFF"),
	]
	for i in range(16):
		var mi := MeshInstance3D.new()
		if i % 2 == 0:
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.14
			cyl.bottom_radius = 0.14
			cyl.height = 0.11
			mi.mesh = cyl
		else:
			var box := BoxMesh.new()
			box.size = Vector3(0.28, 0.18, 0.22)
			mi.mesh = box

		var col := stud_colors[i % stud_colors.size()]
		mi.material_override = BrickMat.abs_plastic(col, 0.08, 0.11, 0.45)
		mi.position = origin + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.35), randf_range(-0.25, 0.25))
		debris_container.add_child(mi)

		var vel := Vector3(randf_range(-3.6, 3.6), randf_range(3.5, 6.8), randf_range(-3.6, 3.6))
		var ang := Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
		flying_debris.append({"node": mi, "vel": vel, "ang": ang, "life": 4.2})


func spawn_clash_sparks(world_pos: Vector3, count: int = 12) -> void:
	clash_flash_light.global_position = world_pos
	clash_flash_light.light_energy = 7.5

	var spark_mat := BrickMat.plasma_glow(Color("#FFF2A8"), 9.5)
	for i in range(count):
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.07, 0.07, 0.18)
		mi.mesh = box
		mi.material_override = spark_mat
		mi.position = world_pos
		spark_container.add_child(mi)

		var vel := Vector3(randf_range(-4.5, 4.5), randf_range(1.5, 5.2), randf_range(-4.5, 4.5))
		sparks.append({"node": mi, "vel": vel, "life": randf_range(0.22, 0.48)})


func step_fx(delta: float) -> void:
	if crystal_node:
		crystal_node.rotation.y += delta * 0.95

	if clash_flash_light and clash_flash_light.light_energy > 0.01:
		clash_flash_light.light_energy = lerpf(clash_flash_light.light_energy, 0.0, clampf(delta * 14.0, 0.0, 1.0))

	for i in range(sparks.size() - 1, -1, -1):
		var item: Dictionary = sparks[i]
		var n: MeshInstance3D = item["node"]
		item["life"] = float(item["life"]) - delta
		if float(item["life"]) <= 0.0:
			n.queue_free()
			sparks.remove_at(i)
			continue
		var v: Vector3 = item["vel"]
		v.y -= 13.0 * delta
		item["vel"] = v
		n.position += v * delta
		n.scale = Vector3.ONE * clampf(float(item["life"]) * 2.5, 0.1, 1.0)

	for i in range(flying_debris.size() - 1, -1, -1):
		var d: Dictionary = flying_debris[i]
		var n: MeshInstance3D = d["node"]
		d["life"] = float(d["life"]) - delta
		if float(d["life"]) <= 0.0:
			n.queue_free()
			flying_debris.remove_at(i)
			continue
		var v: Vector3 = d["vel"]
		v.y -= 14.0 * delta
		n.position += v * delta
		if n.position.y < 0.34:
			n.position.y = 0.34
			v.y = absf(v.y) * 0.48
			v.x *= 0.78
			v.z *= 0.78
		d["vel"] = v
		var ang: Vector3 = d["ang"]
		n.rotation += ang * delta
