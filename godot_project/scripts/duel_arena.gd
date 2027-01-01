class_name DuelArena
extends Node3D

## Scène réutilisable d'arène en briques utilisant de vraies pièces LDraw compilées
## (briques 2x4, 2x2, pentes 45°, caisses 30150, cristal 5 pointes 30385, tenons 6141)
## + physique RigidBody3D pour les débris projetés lors des impacts.

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const BrickDebrisScript := preload("res://artifacts/props/brick_physics_debris.gd")
const CollectibleStudScript := preload("res://artifacts/props/brick_collectible_stud.gd")

signal stud_collected(value: int)

var crystal_node: Node3D
var crystal_light: OmniLight3D
var destructible_crates: Array[Node3D] = []
var crate_intact: Array[bool] = []
var sparks: Array[Dictionary] = []
var clash_flash_light: OmniLight3D
var spark_container: Node3D
var debris_container: Node3D
var stud_container: Node3D


func build_arena() -> void:
	for c in get_children():
		c.queue_free()
	destructible_crates.clear()
	crate_intact.clear()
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

	stud_container = Node3D.new()
	stud_container.name = "CollectibleStuds"
	add_child(stud_container)
	spawn_arena_studs()

	clash_flash_light = OmniLight3D.new()
	clash_flash_light.light_color = Color("#FFF0A6")
	clash_flash_light.light_energy = 0.0
	clash_flash_light.omni_range = 8.0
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
		body.collision_layer = 1
		var shape := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = size
		shape.shape = bshape
		body.add_child(shape)
		mi.add_child(body)

	return mi


func _add_ldraw_prop(parent: Node3D, res_path: String, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, scl: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var mi := LDrawLoader.create_mesh_instance(res_path, color, 0.04, 0.13, emission)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = Vector3.ONE * scl
	parent.add_child(mi)
	return mi


func _add_stud_grid_multimesh(parent: Node3D, origin: Vector3, nx: int, nz: int, step: float, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = nx * nz

	# Tenon aux dimensions physiques exactes : diamètre 0.24 m (rayon 0.12 m) pour un pas 0.40 m,
	# ou échelle 2x (pas 0.80 m -> rayon 0.24 m, hauteur 0.12 m)
	var cyl := CylinderMesh.new()
	cyl.top_radius = step * 0.30
	cyl.bottom_radius = step * 0.30
	cyl.height = step * 0.16
	cyl.radial_segments = 16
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
	var sand_mat := BrickMat.abs_plastic(Color("#D8A86C"), 0.02, 0.16)
	var sand_dark := BrickMat.abs_plastic(Color("#BF8B4F"), 0.02, 0.18)
	_add_solid_brick(self, Vector3(0.0, -0.35, 0.0), Vector3(24.0, 0.7, 16.0), sand_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 0.064, 0.0), 30, 20, 0.8, sand_mat)

	# Bordures en vraies briques LDraw 2x4 & pentes 45°
	_add_solid_brick(self, Vector3(0.0, 0.15, -7.2), Vector3(22.4, 0.3, 1.2), sand_dark, true)
	_add_solid_brick(self, Vector3(0.0, 0.15, 7.2), Vector3(22.4, 0.3, 1.2), sand_dark, true)
	for ix in range(-4, 5):
		_add_ldraw_prop(self, "res://artifacts/meshes/brick_2x4.obj", Vector3(ix * 2.4, 0.0, -6.4), Color("#C28A4E"), Vector3.ZERO, 1.0)
		_add_ldraw_prop(self, "res://artifacts/meshes/slope_2x2.obj", Vector3(ix * 2.4 + 1.1, 0.0, -6.2), Color("#A66F3A"), Vector3(0.0, 180.0, 0.0), 1.0)


func _build_bridge_and_platforms() -> void:
	var slate_mat := BrickMat.abs_plastic(Color("#38404E"), 0.10, 0.14)
	var trim_gold := BrickMat.abs_plastic(Color("#EBB12E"), 0.05, 0.13)

	# Pont central de duel (surface à Y = 0.25)
	_add_solid_brick(self, Vector3(0.0, 0.125, 0.0), Vector3(11.2, 0.25, 4.4), slate_mat, true)
	_add_solid_brick(self, Vector3(0.0, 0.27, -2.15), Vector3(11.2, 0.08, 0.22), trim_gold, false)
	_add_solid_brick(self, Vector3(0.0, 0.27, 2.15), Vector3(11.2, 0.08, 0.22), trim_gold, false)

	# Plateformes latérales Ouest & Est + escaliers + balises LDraw 1x1 rondes lumineuses
	for side in [-1.0, 1.0]:
		_add_solid_brick(self, Vector3(side * 7.6, 0.45, 0.0), Vector3(4.0, 0.9, 5.6), slate_mat, true)
		_add_stud_grid_multimesh(self, Vector3(side * 7.6, 0.964, 0.0), 5, 7, 0.8, slate_mat)
		_add_solid_brick(self, Vector3(side * 5.8, 0.25, 0.0), Vector3(0.9, 0.5, 3.6), trim_gold, true)
		_add_solid_brick(self, Vector3(side * 5.3, 0.125, 0.0), Vector3(0.7, 0.25, 3.6), slate_mat, true)

		for bz in [-2.0, 2.0]:
			_add_ldraw_prop(self, "res://artifacts/meshes/plate_1x1_round.obj", Vector3(side * 5.2, 0.25, bz), Color("#33E6FF"), Vector3.ZERO, 1.25, 4.5)

	# Poste d'observation de BRIK-2 au fond (surface à Y = 0.70)
	_add_solid_brick(self, Vector3(0.0, 0.35, -4.6), Vector3(3.6, 0.7, 2.4), slate_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 0.764, -4.6), 4, 3, 0.8, trim_gold)


func _build_temple_arches() -> void:
	var stone_mat := BrickMat.abs_plastic(Color("#B87D47"), 0.03, 0.17)
	var accent_red := BrickMat.abs_plastic(Color("#CC3B2B"), 0.05, 0.13)
	var glow_amber := BrickMat.plasma_glow(Color("#FFB833"), 3.8)

	for sx in [-6.8, 6.8]:
		_add_solid_brick(self, Vector3(sx, 2.3, -5.8), Vector3(1.6, 4.6, 1.6), stone_mat, true)
		_add_solid_brick(self, Vector3(sx, 4.8, -5.8), Vector3(2.0, 0.5, 2.0), accent_red, true)
		_add_solid_brick(self, Vector3(sx, 3.1, -4.95), Vector3(0.35, 1.1, 0.12), glow_amber, false)
		# Vraies briques LDraw empilées en décoration de socle
		_add_ldraw_prop(self, "res://artifacts/meshes/brick_2x4.obj", Vector3(sx, 0.0, -4.6), Color("#CC3B2B"), Vector3.ZERO, 1.1)
		_add_ldraw_prop(self, "res://artifacts/meshes/slope_2x2.obj", Vector3(sx, 0.56, -4.6), Color("#EBB12E"), Vector3.ZERO, 1.1)

	_add_solid_brick(self, Vector3(0.0, 4.85, -5.8), Vector3(12.2, 0.75, 1.4), stone_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 5.29, -5.8), 15, 1, 0.8, accent_red)


func _build_parked_brick_shuttle() -> void:
	# Chasseur spatial en vraies briques et pentes LDraw (nez vers l'avant-droite, réacteurs à l'arrière)
	var ship := Node3D.new()
	ship.position = Vector3(-7.6, 0.90, -4.0)
	ship.rotation_degrees = Vector3(0.0, -145.0, 0.0)
	add_child(ship)

	_add_ldraw_prop(ship, "res://artifacts/meshes/brick_2x4.obj", Vector3(0.0, 0.0, 0.0), Color("#F2F4F8"), Vector3(0.0, 90.0, 0.0), 1.55)
	_add_ldraw_prop(ship, "res://artifacts/meshes/slope_2x2.obj", Vector3(0.0, 0.74, -0.55), Color("#1A273B"), Vector3.ZERO, 1.45)
	_add_ldraw_prop(ship, "res://artifacts/meshes/brick_2x4.obj", Vector3(-1.35, 0.15, 0.25), Color("#1E62C8"), Vector3.ZERO, 1.15)
	_add_ldraw_prop(ship, "res://artifacts/meshes/brick_2x4.obj", Vector3(1.35, 0.15, 0.25), Color("#1E62C8"), Vector3.ZERO, 1.15)
	_add_ldraw_prop(ship, "res://artifacts/meshes/plate_1x1_round.obj", Vector3(-0.35, 0.35, 1.30), Color("#38D6FF"), Vector3(90.0, 0.0, 0.0), 1.15, 4.5)
	_add_ldraw_prop(ship, "res://artifacts/meshes/plate_1x1_round.obj", Vector3(0.35, 0.35, 1.30), Color("#38D6FF"), Vector3(90.0, 0.0, 0.0), 1.15, 4.5)


func _build_energy_crystal() -> void:
	crystal_node = Node3D.new()
	crystal_node.position = Vector3(0.0, 0.25, -2.55)
	add_child(crystal_node)

	_add_ldraw_prop(crystal_node, "res://artifacts/meshes/brick_2x2.obj", Vector3(0.0, 0.0, 0.0), Color("#4E5666"), Vector3.ZERO, 1.2)
	_add_ldraw_prop(crystal_node, "res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.60, 0.0), Color("#30F2FF"), Vector3.ZERO, 1.35, 5.5)

	crystal_light = OmniLight3D.new()
	crystal_light.light_color = Color("#4DF5FF")
	crystal_light.light_energy = 2.0
	crystal_light.omni_range = 5.5
	crystal_light.position = Vector3(0.0, 1.15, 0.0)
	crystal_node.add_child(crystal_light)


func _build_destructible_crates() -> void:
	var crate_positions: Array[Vector3] = [
		Vector3(-3.6, 0.25, 1.45),
		Vector3(3.6, 0.25, 1.45),
		Vector3(1.8, 0.25, -1.55),
	]
	var crate_colors: Array[Color] = [
		Color("#D93829"),
		Color("#EBB12E"),
		Color("#259A5B"),
	]

	for i in range(crate_positions.size()):
		var crate := Node3D.new()
		crate.position = crate_positions[i]
		add_child(crate)
		_add_ldraw_prop(crate, "res://artifacts/meshes/crate.obj", Vector3.ZERO, crate_colors[i], Vector3.ZERO, 0.85)
		destructible_crates.append(crate)
		crate_intact.append(true)


func spawn_arena_studs() -> void:
	if not stud_container:
		return
	for c in stud_container.get_children():
		c.queue_free()
	var spots: Array = [
		[Vector3(-4.2, 0.72, -1.2), 100, Color("#F6C927")],
		[Vector3(4.2, 0.72, -1.2), 100, Color("#F6C927")],
		[Vector3(-7.4, 1.38, 0.0), 1000, Color("#33B8FF")],
		[Vector3(7.4, 1.38, 0.0), 1000, Color("#33B8FF")],
		[Vector3(0.0, 0.72, 1.4), 500, Color("#D15CFF")],
	]
	for sp in spots:
		var st: CollectibleStudScript = CollectibleStudScript.new()
		stud_container.add_child(st)
		st.setup(sp[0], int(sp[1]), sp[2])
		st.collected.connect(func(val: int) -> void: stud_collected.emit(val))


func reset_crates() -> void:
	for i in range(destructible_crates.size()):
		destructible_crates[i].visible = true
		crate_intact[i] = true
	spawn_arena_studs()


func smash_crate(index: int) -> void:
	if index < 0 or index >= destructible_crates.size():
		return
	if not crate_intact[index]:
		return
	crate_intact[index] = false
	var crate := destructible_crates[index]
	crate.visible = false
	_spawn_brick_explosion(crate.global_position + Vector3(0.0, 0.45, 0.0))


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
	var meshes := [
		"res://artifacts/meshes/plate_1x1_round.obj",
		"res://artifacts/meshes/brick_1x2.obj",
	]
	for i in range(14):
		var col := stud_colors[i % stud_colors.size()]
		var mpath: String = meshes[i % meshes.size()]
		var mi := LDrawLoader.create_mesh_instance(mpath, col, 0.08, 0.11, 0.35)
		mi.scale = Vector3.ONE * 0.75

		var rb: BrickDebrisScript = BrickDebrisScript.new()
		debris_container.add_child(rb)
		rb.global_position = origin + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.35), randf_range(-0.25, 0.25))
		var impulse := Vector3(randf_range(-3.6, 3.6), randf_range(4.2, 7.2), randf_range(-3.6, 3.6))
		var torque := Vector3(randf_range(-8.0, 8.0), randf_range(-8.0, 8.0), randf_range(-8.0, 8.0))
		rb.setup_piece(mi, Vector3(0.18, 0.14, 0.18), impulse, torque, 4.5)


func spawn_clash_sparks(world_pos: Vector3, count: int = 12) -> void:
	clash_flash_light.global_position = world_pos
	clash_flash_light.light_energy = 7.5

	var spark_mat := BrickMat.plasma_glow(Color("#FFF2A8"), 9.5)
	for i in range(count):
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.06, 0.18)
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
