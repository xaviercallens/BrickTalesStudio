class_name DuelArena
extends Node3D

## Scène Hangar Spatial en briques LDraw (inspirée des photos LED Light My Bricks) :
## - Sol sombre brillant reflétant les couleurs vives des sabres laser
## - Portail violet d'énergie + porte de réacteur ambre/orange en arrière-plan
## - Objets manipulables par la Force (ForceThrowable) + explosion en vraies briques RigidBody3D
## - Ondes de choc lumineuses (Force / Clash / Grand Saut)

signal stud_collected(value: int)
signal force_object_impact(impact_pos: Vector3, hit_target: Node3D)

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const BrickDebrisScript := preload("res://artifacts/props/brick_physics_debris.gd")
const CollectibleStudScript := preload("res://artifacts/props/brick_collectible_stud.gd")
const ForceThrowableScript := preload("res://artifacts/props/force_throwable.gd")

var crystal_node: Node3D
var crystal_light: OmniLight3D
var throwables: Array[ForceThrowableScript] = []
var sparks: Array[Dictionary] = []
var shockwaves: Array[Dictionary] = []
var clash_flash_light: OmniLight3D
var spark_container: Node3D
var debris_container: Node3D
var stud_container: Node3D
var fx_container: Node3D


func build_arena() -> void:
	for c in get_children():
		c.queue_free()
	throwables.clear()
	sparks.clear()
	shockwaves.clear()

	_build_dark_studded_hangar_floor()
	_build_reflective_duel_bridge()
	_build_glowing_hangar_arches()
	_build_parked_brick_shuttle()
	_build_energy_crystal()
	_build_force_throwables()

	spark_container = Node3D.new()
	spark_container.name = "Sparks"
	add_child(spark_container)

	debris_container = Node3D.new()
	debris_container.name = "Debris"
	add_child(debris_container)

	fx_container = Node3D.new()
	fx_container.name = "Shockwaves"
	add_child(fx_container)

	stud_container = Node3D.new()
	stud_container.name = "CollectibleStuds"
	add_child(stud_container)
	spawn_arena_studs()

	clash_flash_light = OmniLight3D.new()
	clash_flash_light.light_color = Color("#FFF4B8")
	clash_flash_light.light_energy = 0.0
	clash_flash_light.omni_range = 9.0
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
	var mi := LDrawLoader.create_mesh_instance(res_path, color, 0.04, 0.12, emission)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = Vector3.ONE * scl
	parent.add_child(mi)
	return mi


func _add_stud_grid_multimesh(parent: Node3D, origin: Vector3, nx: int, nz: int, step: float, mat: Material) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = nx * nz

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


func _build_dark_studded_hangar_floor() -> void:
	# Sol de hangar spatial en ABS gris-bleu lumineux (bien lisible tout en reflétant les sabres LED !)
	var hangar_floor := BrickMat.abs_plastic(Color("#3D4E68"), 0.10, 0.13, 0.0, 0.92)
	var border_steel := BrickMat.abs_plastic(Color("#546785"), 0.14, 0.14, 0.0, 0.88)
	_add_solid_brick(self, Vector3(0.0, -0.35, 0.0), Vector3(24.0, 0.7, 16.0), hangar_floor, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 0.064, 0.0), 30, 20, 0.8, hangar_floor)

	_add_solid_brick(self, Vector3(0.0, 0.15, -7.2), Vector3(22.4, 0.3, 1.2), border_steel, true)
	_add_solid_brick(self, Vector3(0.0, 0.15, 7.2), Vector3(22.4, 0.3, 1.2), border_steel, true)
	for ix in range(-4, 5):
		_add_ldraw_prop(self, "res://artifacts/meshes/brick_2x4.obj", Vector3(ix * 2.4, 0.0, -6.4), Color("#637694"), Vector3.ZERO, 1.0)
		_add_ldraw_prop(self, "res://artifacts/meshes/slope_2x2.obj", Vector3(ix * 2.4 + 1.1, 0.0, -6.2), Color("#4A5D7A"), Vector3(0.0, 180.0, 0.0), 1.0)


func _build_reflective_duel_bridge() -> void:
	# Pont central gris-bleu satiné lumineux (personnages très visibles + beaux reflets des lames !)
	var bridge_obsidian := BrickMat.abs_plastic(Color("#2D3D56"), 0.16, 0.10, 0.0, 0.95)
	var trim_gold := BrickMat.abs_plastic(Color("#F6C034"), 0.14, 0.11, 0.18)
	var plat_mat := BrickMat.abs_plastic(Color("#4A5D7A"), 0.12, 0.13, 0.0, 0.90)

	_add_solid_brick(self, Vector3(0.0, 0.125, 0.0), Vector3(11.2, 0.25, 4.4), bridge_obsidian, true)
	_add_solid_brick(self, Vector3(0.0, 0.27, -2.15), Vector3(11.2, 0.08, 0.22), trim_gold, false)
	_add_solid_brick(self, Vector3(0.0, 0.27, 2.15), Vector3(11.2, 0.08, 0.22), trim_gold, false)

	for side in [-1.0, 1.0]:
		_add_solid_brick(self, Vector3(side * 7.6, 0.45, 0.0), Vector3(4.0, 0.9, 5.6), plat_mat, true)
		_add_stud_grid_multimesh(self, Vector3(side * 7.6, 0.964, 0.0), 5, 7, 0.8, plat_mat)
		_add_solid_brick(self, Vector3(side * 5.8, 0.25, 0.0), Vector3(0.9, 0.5, 3.6), trim_gold, true)
		_add_solid_brick(self, Vector3(side * 5.3, 0.125, 0.0), Vector3(0.7, 0.25, 3.6), plat_mat, true)

		for bz in [-2.0, 2.0]:
			_add_ldraw_prop(self, "res://artifacts/meshes/plate_1x1_round.obj", Vector3(side * 5.2, 0.25, bz), Color("#18A8FF"), Vector3.ZERO, 1.25, 4.0)

	# Poste de BRIK-2 au fond
	_add_solid_brick(self, Vector3(0.0, 0.35, -4.6), Vector3(3.6, 0.7, 2.4), plat_mat, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 0.764, -4.6), 4, 3, 0.8, trim_gold)


func _build_glowing_hangar_arches() -> void:
	# Architecture Hangar Spatial lumineux : piliers acier clair, bandeaux plafond, néons ambre et portail violet !
	var wall_dark := BrickMat.abs_plastic(Color("#495B76"), 0.14, 0.15)
	var accent_red := BrickMat.abs_plastic(Color("#DE2D2D"), 0.06, 0.12)
	var glow_amber := BrickMat.plasma_glow(Color("#FF922B"), 4.2)
	var glow_purple := BrickMat.plasma_glow(Color("#B554FF"), 4.4)
	var glow_ceiling := BrickMat.plasma_glow(Color("#DDEEFF"), 2.4)

	# Bandeaux lumineux de hangar au-dessus du pont pour éclairer nettement Léo, Zara et BRIK-2
	for lx in [-3.4, 3.4]:
		_add_solid_brick(self, Vector3(lx, 5.25, -5.08), Vector3(2.8, 0.18, 0.12), glow_ceiling, false)
		var bay_light := OmniLight3D.new()
		bay_light.light_color = Color("#EEF5FF")
		bay_light.light_energy = 2.4
		bay_light.omni_range = 13.0
		bay_light.position = Vector3(lx, 5.4, 1.8)
		add_child(bay_light)

	for sx in [-6.8, 6.8]:
		_add_solid_brick(self, Vector3(sx, 2.5, -5.8), Vector3(1.6, 5.0, 1.6), wall_dark, true)
		_add_solid_brick(self, Vector3(sx, 5.2, -5.8), Vector3(2.0, 0.5, 2.0), accent_red, true)
		_add_solid_brick(self, Vector3(sx, 3.1, -4.95), Vector3(0.35, 1.4, 0.12), glow_amber, false)
		_add_ldraw_prop(self, "res://artifacts/meshes/brick_2x4.obj", Vector3(sx, 0.0, -4.6), Color("#D62828"), Vector3.ZERO, 1.1)
		_add_ldraw_prop(self, "res://artifacts/meshes/slope_2x2.obj", Vector3(sx, 0.56, -4.6), Color("#F0B429"), Vector3.ZERO, 1.1)

	_add_solid_brick(self, Vector3(0.0, 5.2, -5.8), Vector3(12.2, 0.75, 1.4), wall_dark, true)
	_add_stud_grid_multimesh(self, Vector3(0.0, 5.64, -5.8), 15, 1, 0.8, accent_red)

	# Anneau-portail violet lumineux derrière le poste de BRIK-2 (clin d'œil à l'image de référence 1 !)
	var portal := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.15
	torus.outer_radius = 2.38
	torus.rings = 32
	portal.mesh = torus
	portal.material_override = glow_purple
	portal.position = Vector3(0.0, 2.55, -5.9)
	portal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(portal)

	var portal_light := OmniLight3D.new()
	portal_light.light_color = Color("#A84DFF")
	portal_light.light_energy = 2.2
	portal_light.omni_range = 8.5
	portal_light.position = Vector3(0.0, 2.6, -4.8)
	add_child(portal_light)

	# Lueur chaude de porte de réacteur ambre à droite
	var reactor_light := OmniLight3D.new()
	reactor_light.light_color = Color("#FF8822")
	reactor_light.light_energy = 2.4
	reactor_light.omni_range = 9.0
	reactor_light.position = Vector3(6.8, 3.0, -3.8)
	add_child(reactor_light)


func _build_parked_brick_shuttle() -> void:
	var ship := Node3D.new()
	ship.position = Vector3(-7.6, 0.90, -4.0)
	ship.rotation_degrees = Vector3(0.0, -145.0, 0.0)
	add_child(ship)

	_add_ldraw_prop(ship, "res://artifacts/meshes/brick_2x4.obj", Vector3(0.0, 0.0, 0.0), Color("#F0F4FA"), Vector3(0.0, 90.0, 0.0), 1.55)
	_add_ldraw_prop(ship, "res://artifacts/meshes/slope_2x2.obj", Vector3(0.0, 0.74, -0.55), Color("#141E2E"), Vector3.ZERO, 1.45)
	_add_ldraw_prop(ship, "res://artifacts/meshes/brick_2x4.obj", Vector3(-1.35, 0.15, 0.25), Color("#1252C4"), Vector3.ZERO, 1.15)
	_add_ldraw_prop(ship, "res://artifacts/meshes/brick_2x4.obj", Vector3(1.35, 0.15, 0.25), Color("#1252C4"), Vector3.ZERO, 1.15)
	_add_ldraw_prop(ship, "res://artifacts/meshes/plate_1x1_round.obj", Vector3(-0.35, 0.35, 1.30), Color("#20C4FF"), Vector3(90.0, 0.0, 0.0), 1.15, 4.5)
	_add_ldraw_prop(ship, "res://artifacts/meshes/plate_1x1_round.obj", Vector3(0.35, 0.35, 1.30), Color("#20C4FF"), Vector3(90.0, 0.0, 0.0), 1.15, 4.5)


func _build_energy_crystal() -> void:
	crystal_node = Node3D.new()
	crystal_node.position = Vector3(0.0, 0.25, -2.55)
	add_child(crystal_node)

	_add_ldraw_prop(crystal_node, "res://artifacts/meshes/brick_2x2.obj", Vector3(0.0, 0.0, 0.0), Color("#384254"), Vector3.ZERO, 1.2)
	_add_ldraw_prop(crystal_node, "res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.60, 0.0), Color("#22E8FF"), Vector3.ZERO, 1.35, 4.8)

	crystal_light = OmniLight3D.new()
	crystal_light.light_color = Color("#28E8FF")
	crystal_light.light_energy = 1.8
	crystal_light.omni_range = 5.0
	crystal_light.position = Vector3(0.0, 1.15, 0.0)
	crystal_node.add_child(crystal_light)


func _build_force_throwables() -> void:
	# 6 objets LEGO saisissables et lançables avec la Force (caisses + blocs 2x4 lourds)
	var specs: Array = [
		[Vector3(-3.6, 0.25, 1.45), Color("#E02424"), "res://artifacts/meshes/crate.obj", 0.86],
		[Vector3(3.6, 0.25, 1.45),  Color("#F5B81D"), "res://artifacts/meshes/crate.obj", 0.86],
		[Vector3(1.8, 0.25, -1.55), Color("#18B852"), "res://artifacts/meshes/crate.obj", 0.86],
		[Vector3(-2.0, 0.25, -1.55),Color("#1B6CE5"), "res://artifacts/meshes/brick_2x4.obj", 0.95],
		[Vector3(-6.8, 0.90, 1.6),  Color("#E85D1A"), "res://artifacts/meshes/crate.obj", 0.82],
		[Vector3(6.8, 0.90, 1.6),   Color("#A838FF"), "res://artifacts/meshes/brick_2x4.obj", 0.95],
	]
	for sp in specs:
		var ft: ForceThrowableScript = ForceThrowableScript.new()
		add_child(ft)
		ft.setup(sp[0], sp[1], sp[2], float(sp[3]))
		ft.impacted.connect(_on_throwable_impacted)
		throwables.append(ft)


func _on_throwable_impacted(throwable: Node3D, impact_pos: Vector3, hit_target: Node3D) -> void:
	_spawn_brick_explosion(impact_pos)
	spawn_clash_sparks(impact_pos, 20)
	spawn_force_shockwave(impact_pos, Color("#38D6FF") if throwable.prop_color.b > 0.4 else Color("#FF5238"))
	force_object_impact.emit(impact_pos, hit_target)


func find_nearest_grabbable(world_pos: Vector3, max_dist: float = 8.0) -> ForceThrowableScript:
	var best: ForceThrowableScript = null
	var best_d := max_dist
	for ft in throwables:
		if ft.can_be_grabbed():
			var d := ft.global_position.distance_to(world_pos)
			if d < best_d:
				best_d = d
				best = ft
	return best


func get_throwable(index: int) -> ForceThrowableScript:
	if index >= 0 and index < throwables.size():
		return throwables[index]
	return null


func spawn_arena_studs() -> void:
	if not stud_container:
		return
	for c in stud_container.get_children():
		c.queue_free()
	var spots: Array = [
		[Vector3(-4.2, 0.72, -1.2), 100, Color("#F6C927")],
		[Vector3(4.2, 0.72, -1.2), 100, Color("#F6C927")],
		[Vector3(-7.4, 1.48, 0.0), 1000, Color("#1E9EFF")],
		[Vector3(7.4, 1.48, 0.0), 1000, Color("#1E9EFF")],
		[Vector3(0.0, 2.25, 0.0), 500, Color("#D138FF")], # Tenon violet en hauteur pour récompenser les grands sauts !
	]
	for sp in spots:
		var st: CollectibleStudScript = CollectibleStudScript.new()
		stud_container.add_child(st)
		st.setup(sp[0], int(sp[1]), sp[2])
		st.collected.connect(func(val: int) -> void: stud_collected.emit(val))


func reset_crates() -> void:
	for ft in throwables:
		ft.reset_now()
	spawn_arena_studs()


func smash_crate(index: int) -> void:
	var ft := get_throwable(index)
	if ft and ft.state != ForceThrowableScript.State.BROKEN:
		ft.break_now(null)


func smash_nearest_crate(world_pos: Vector3, max_dist: float = 2.8) -> bool:
	for ft in throwables:
		if ft.state != ForceThrowableScript.State.BROKEN and ft.global_position.distance_to(world_pos) <= max_dist:
			ft.break_now(null)
			return true
	return false


func spawn_force_shockwave(world_pos: Vector3, color: Color = Color("#28C8FF")) -> void:
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.35
	torus.outer_radius = 0.48
	torus.rings = 28
	ring.mesh = torus
	ring.material_override = BrickMat.plasma_glow(color, 5.5)
	ring.position = world_pos
	fx_container.add_child(ring)
	shockwaves.append({"node": ring, "life": 0.42, "max_life": 0.42})


func _spawn_brick_explosion(origin: Vector3) -> void:
	var stud_colors: Array[Color] = [
		Color("#18A8FF"),
		Color("#FFD128"),
		Color("#FF2848"),
		Color("#24E068"),
		Color("#C638FF"),
	]
	var meshes := [
		"res://artifacts/meshes/plate_1x1_round.obj",
		"res://artifacts/meshes/brick_1x2.obj",
	]
	for i in range(16):
		var col := stud_colors[i % stud_colors.size()]
		var mpath: String = meshes[i % meshes.size()]
		var mi := LDrawLoader.create_mesh_instance(mpath, col, 0.08, 0.11, 0.45)
		mi.scale = Vector3.ONE * 0.78

		var rb: BrickDebrisScript = BrickDebrisScript.new()
		debris_container.add_child(rb)
		rb.global_position = origin + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.35), randf_range(-0.25, 0.25))
		var impulse := Vector3(randf_range(-4.2, 4.2), randf_range(4.6, 8.2), randf_range(-4.2, 4.2))
		var torque := Vector3(randf_range(-9.0, 9.0), randf_range(-9.0, 9.0), randf_range(-9.0, 9.0))
		rb.setup_piece(mi, Vector3(0.18, 0.14, 0.18), impulse, torque, 4.5)


func spawn_clash_sparks(world_pos: Vector3, count: int = 16) -> void:
	clash_flash_light.global_position = world_pos
	clash_flash_light.light_energy = 8.5

	var spark_mat := BrickMat.plasma_glow(Color("#FFF4B2"), 10.5)
	for i in range(count):
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.06, 0.22)
		mi.mesh = box
		mi.material_override = spark_mat
		mi.position = world_pos
		spark_container.add_child(mi)

		var vel := Vector3(randf_range(-5.2, 5.2), randf_range(1.8, 6.0), randf_range(-5.2, 5.2))
		sparks.append({"node": mi, "vel": vel, "life": randf_range(0.24, 0.52)})


func step_fx(delta: float) -> void:
	if crystal_node:
		crystal_node.rotation.y += delta * 1.1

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

	for i in range(shockwaves.size() - 1, -1, -1):
		var sw: Dictionary = shockwaves[i]
		var n: MeshInstance3D = sw["node"]
		sw["life"] = float(sw["life"]) - delta
		if float(sw["life"]) <= 0.0:
			n.queue_free()
			shockwaves.remove_at(i)
			continue
		var p := 1.0 - (float(sw["life"]) / float(sw["max_life"]))
		n.scale = Vector3(1.0 + p * 4.5, 0.35, 1.0 + p * 4.5)
