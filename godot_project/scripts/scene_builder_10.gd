class_name SceneBuilder10
extends Node3D

## Moteur de Génération de Grandes Scènes 3D LEGO par Thème (72 m x 64 m jouables + skyline panoramique).
## Utilise des pièces officielles LDraw (CC BY 4.0), du GPU instancing MultiMesh pour les tenons,
## des plateformes multi-niveaux avec escaliers, des objets saisissables par la Force et des tenons à collecter.

signal stud_collected(value: int)
signal force_object_impact(impact_pos: Vector3, hit_target: Node3D)

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const ForceThrowableScript := preload("res://artifacts/props/force_throwable.gd")
const CollectibleStudScript := preload("res://artifacts/props/brick_collectible_stud.gd")
const BrickDebrisScript := preload("res://artifacts/props/brick_physics_debris.gd")

const WORLD_HALF_X: float = 30.0
const WORLD_HALF_Z: float = 26.0

var current_scene_id: String = "galaxie_hangar"
var animated_props: Array[Node3D] = []
var throwables: Array[ForceThrowableScript] = []
var debris_container: Node3D
var stud_container: Node3D


func build_scene(scene_id: String, world_env: WorldEnvironment = null) -> void:
	current_scene_id = scene_id
	for c in get_children():
		c.queue_free()
	animated_props.clear()
	throwables.clear()

	debris_container = Node3D.new()
	debris_container.name = "Debris"
	add_child(debris_container)

	stud_container = Node3D.new()
	stud_container.name = "CollectibleStuds"
	add_child(stud_container)

	match scene_id:
		"monde_cubique":
			_apply_sky(world_env, "#4A9EF5", "#B8E6FF", "#3A8238", "#6EC464", "#D8F0FF", 1.25)
			_build_monde_cubique()
		"baie_corsaires":
			_apply_sky(world_env, "#2B7EDB", "#FFE0A3", "#1A8AB8", "#58C8E8", "#FFEED0", 1.28)
			_build_baie_corsaires()
		"atelier_ingenieurs":
			_apply_sky(world_env, "#29467A", "#8CB8EE", "#3D495C", "#5B6D88", "#D0E4FF", 1.22)
			_build_atelier_ingenieurs()
		"metropole_heros":
			_apply_sky(world_env, "#2A4278", "#FF9A68", "#2B3448", "#5E5670", "#FFDCC4", 1.20)
			_build_metropole_heros()
		"cite_super_genial":
			_apply_sky(world_env, "#3DA8F5", "#FFE8A8", "#4D627A", "#90C8F0", "#FFF4D6", 1.30)
			_build_cite_super_genial()
		"chateau_chevaliers":
			_apply_sky(world_env, "#3B7BD6", "#D2EAFF", "#4E6846", "#88A878", "#E6F0FF", 1.25)
			_build_chateau_chevaliers()
		"temple_jungle":
			_apply_sky(world_env, "#2E7D6F", "#C4EDB0", "#3D6630", "#6FA050", "#DFF5C8", 1.22)
			_build_temple_jungle()
		"base_polaire":
			_apply_sky(world_env, "#2C62A6", "#E0F5FF", "#B8D8EC", "#DDF2FF", "#E4F4FF", 1.30)
			_build_base_polaire()
		"circuit_turbo":
			_apply_sky(world_env, "#1F2258", "#7C4CC2", "#1B2038", "#3D386E", "#B8B8FF", 1.15)
			_build_circuit_turbo()
		"qg_agent_secret":
			_apply_sky(world_env, "#0E1626", "#233758", "#151B28", "#27344E", "#8FB4E8", 1.16)
			_build_qg_agent_secret()
		_:
			_apply_sky(world_env, "#1E3256", "#547AB2", "#243652", "#3F5A82", "#8EB2E6", 1.18)
			_build_galaxie_hangar()

	_add_studio_lights()
	_spawn_exploration_studs()


func step_animation(delta: float) -> void:
	for p in animated_props:
		if is_instance_valid(p):
			p.rotation.y += delta * 1.05


func find_nearest_grabbable(origin: Vector3, max_dist: float = 10.0) -> ForceThrowableScript:
	var best: ForceThrowableScript = null
	var best_d := max_dist
	for ft in throwables:
		if is_instance_valid(ft) and ft.can_be_grabbed():
			var d := origin.distance_to(ft.global_position)
			if d < best_d:
				best_d = d
				best = ft
	return best


# ── Helpers Moteur de Monde LEGO Procédural ──────────────────────────────────

func _apply_sky(world_env: WorldEnvironment, top: String, horiz: String, gbot: String, ghor: String, amb: String, amb_e: float) -> void:
	if world_env == null:
		return
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(top)
	sm.sky_horizon_color = Color(horiz)
	sm.ground_bottom_color = Color(gbot)
	sm.ground_horizon_color = Color(ghor)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(amb)
	env.ambient_light_energy = amb_e * 0.58
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.02
	env.ssao_enabled = true
	env.ssao_intensity = 1.10
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.85
	env.glow_intensity = 0.52
	env.glow_bloom = 0.10
	world_env.environment = env


func _add_studio_lights() -> void:
	var overhead := OmniLight3D.new()
	overhead.light_color = Color("#FFF6E8")
	overhead.light_energy = 0.78
	overhead.omni_range = 34.0
	overhead.position = Vector3(0.0, 9.5, 6.0)
	add_child(overhead)


func _add_box(pos: Vector3, size: Vector3, color: Color, metallic: float = 0.06, rough: float = 0.14, emission: float = 0.0, with_col: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = size
	mi.mesh = bx
	mi.material_override = BrickMat.abs_plastic(color, metallic, rough, emission)
	mi.position = pos
	add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = size
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _add_studs(origin: Vector3, nx: int, nz: int, step: float, color: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = nx * nz
	var cyl := CylinderMesh.new()
	cyl.top_radius = step * 0.28
	cyl.bottom_radius = step * 0.28
	cyl.height = step * 0.13
	cyl.radial_segments = 10
	mm.mesh = cyl
	var sx := -((nx - 1) * step) * 0.5
	var sz := -((nz - 1) * step) * 0.5
	var i := 0
	for ix in range(nx):
		for iz in range(nz):
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, origin + Vector3(sx + ix * step, 0.0, sz + iz * step)))
			i += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = BrickMat.abs_plastic(color, 0.06, 0.13)
	add_child(mmi)


func _add_prop(res_path: String, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, scl: float = 1.0, emission: float = 0.0) -> MeshInstance3D:
	var mi := LDrawLoader.create_mesh_instance(res_path, color, 0.05, 0.12, emission)
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = Vector3.ONE * scl
	add_child(mi)
	return mi


func _add_giant_world_base(floor_col: Color, stage_col: Color, trim_col: Color) -> void:
	# Grande baseplate jouable 72 m x 64 m avec tenons instanciés GPU
	_add_box(Vector3(0.0, -0.4, 0.0), Vector3(72.0, 0.8, 64.0), floor_col, 0.08, 0.12)
	_add_studs(Vector3(0.0, 0.055, 0.0), 42, 36, 1.6, floor_col)
	# Esplanade / Pont central du duel (16 m x 7.2 m)
	_add_box(Vector3(0.0, 0.125, 0.0), Vector3(16.0, 0.25, 7.2), stage_col, 0.14, 0.09)
	_add_box(Vector3(0.0, 0.27, -3.5), Vector3(16.0, 0.09, 0.26), trim_col, 0.12, 0.11, 0.18, false)
	_add_box(Vector3(0.0, 0.27, 3.5), Vector3(16.0, 0.09, 0.26), trim_col, 0.12, 0.11, 0.18, false)


func _add_elevated_terrace(pos: Vector3, size: Vector3, body_col: Color, trim_col: Color, stairs_dir: Vector3 = Vector3.ZERO) -> void:
	_add_box(pos, size, body_col, 0.08, 0.13)
	var top_y := pos.y + size.y * 0.5
	_add_box(Vector3(pos.x, top_y + 0.04, pos.z), Vector3(size.x + 0.15, 0.08, size.z + 0.15), trim_col, 0.10, 0.12, 0.08, false)
	var nx := maxi(2, int(size.x / 1.6))
	var nz := maxi(2, int(size.z / 1.6))
	_add_studs(Vector3(pos.x, top_y + 0.11, pos.z), nx, nz, 1.5, trim_col)
	if stairs_dir.length() > 0.1:
		var n_steps := maxi(3, int(round(top_y / 0.36)))
		var step_h := top_y / float(n_steps)
		for s in range(n_steps):
			var frac := float(s + 1) / float(n_steps)
			var h := step_h * float(n_steps - s)
			var offset := stairs_dir.normalized() * (size.x * 0.5 + 0.45 + float(s) * 0.72)
			if absf(stairs_dir.z) > absf(stairs_dir.x):
				offset = stairs_dir.normalized() * (size.z * 0.5 + 0.45 + float(s) * 0.72)
			var sw := 3.2 if absf(stairs_dir.z) > 0.5 else 0.75
			var sd := 0.75 if absf(stairs_dir.z) > 0.5 else 3.2
			_add_box(Vector3(pos.x + offset.x, h * 0.5, pos.z + offset.z), Vector3(sw, h, sd), trim_col if s % 2 == 0 else body_col)
			var _unused := frac


func _add_windowed_tower(pos: Vector3, w: float, h: float, d: float, wall_col: Color, win_col: Color, accent_col: Color = Color("#F5C724")) -> void:
	_add_box(Vector3(pos.x, h * 0.5, pos.z), Vector3(w, h, d), wall_col, 0.10, 0.15)
	_add_box(Vector3(pos.x, h + 0.25, pos.z), Vector3(w + 0.3, 0.5, d + 0.3), accent_col, 0.12, 0.12)
	var floors := maxi(2, int(h / 2.2))
	for fl in range(1, floors):
		var wy := float(fl) * (h / float(floors))
		_add_box(Vector3(pos.x, wy, pos.z + d * 0.5 + 0.06), Vector3(w * 0.68, 0.58, 0.10), win_col, 0.05, 0.08, 1.8, false)
		_add_box(Vector3(pos.x, wy, pos.z - d * 0.5 - 0.06), Vector3(w * 0.68, 0.58, 0.10), win_col, 0.05, 0.08, 1.4, false)


func _add_palm_tree(pos: Vector3, trunk_h: float = 3.4) -> void:
	_add_box(Vector3(pos.x, pos.y + trunk_h * 0.5, pos.z), Vector3(0.46, trunk_h, 0.46), Color("#8B5A2B"))
	for ang in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
		var leaf := _add_box(Vector3(pos.x, pos.y + trunk_h + 0.15, pos.z), Vector3(2.8, 0.18, 0.54), Color("#239B56"), 0.02, 0.18, 0.0, false)
		leaf.rotation_degrees = Vector3(0.0, ang, -18.0)


func _add_brick_shuttle(pos: Vector3, yaw_deg: float, hull_col: Color, wing_col: Color) -> void:
	var ship := Node3D.new()
	ship.position = pos
	ship.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(ship)
	var body := MeshInstance3D.new()
	var bb := BoxMesh.new(); bb.size = Vector3(2.6, 1.6, 5.2)
	body.mesh = bb; body.position = Vector3(0.0, 1.1, 0.0)
	body.material_override = BrickMat.abs_plastic(hull_col, 0.08, 0.12)
	ship.add_child(body)
	var nose := MeshInstance3D.new()
	var nb := BoxMesh.new(); nb.size = Vector3(1.8, 1.1, 2.2)
	nose.mesh = nb; nose.position = Vector3(0.0, 0.85, -3.2)
	nose.material_override = BrickMat.abs_plastic(hull_col, 0.08, 0.12)
	ship.add_child(nose)
	var cockpit := MeshInstance3D.new()
	var cb := BoxMesh.new(); cb.size = Vector3(1.5, 0.65, 1.6)
	cockpit.mesh = cb; cockpit.position = Vector3(0.0, 1.75, -1.6)
	cockpit.material_override = BrickMat.abs_plastic(Color("#1A2638"), 0.25, 0.06)
	ship.add_child(cockpit)
	for sx in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var wb := BoxMesh.new(); wb.size = Vector3(3.4, 0.28, 2.6)
		wing.mesh = wb; wing.position = Vector3(sx * 2.8, 0.9, 0.6)
		wing.material_override = BrickMat.abs_plastic(wing_col, 0.08, 0.12)
		ship.add_child(wing)
		var thr := MeshInstance3D.new()
		var tb := CylinderMesh.new(); tb.top_radius = 0.42; tb.bottom_radius = 0.42; tb.height = 0.6
		thr.mesh = tb; thr.position = Vector3(sx * 0.75, 1.0, 2.7); thr.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		thr.material_override = BrickMat.plasma_glow(Color("#20C8FF"), 4.0)
		ship.add_child(thr)


func _spawn_force_objects(specs: Array) -> void:
	for sp in specs:
		var ft: ForceThrowableScript = ForceThrowableScript.new()
		add_child(ft)
		ft.setup(sp[0], sp[1], sp[2], float(sp[3]))
		ft.impacted.connect(_on_throwable_impacted)
		throwables.append(ft)


func _on_throwable_impacted(_throwable: Node3D, impact_pos: Vector3, hit_target: Node3D) -> void:
	var colors := [Color("#E02424"), Color("#F5B81D"), Color("#1898FF"), Color("#22C55E")]
	for i in range(6):
		var deb: BrickDebrisScript = BrickDebrisScript.new()
		debris_container.add_child(deb)
		deb.launch(impact_pos + Vector3(randf_range(-0.3, 0.3), 0.3, randf_range(-0.3, 0.3)), colors[i % colors.size()])
	force_object_impact.emit(impact_pos, hit_target)


func _spawn_exploration_studs() -> void:
	var ring_pts := [
		Vector3(-6.0, 0.8, 0.0), Vector3(6.0, 0.8, 0.0),
		Vector3(-12.0, 2.0, 0.0), Vector3(12.0, 2.0, 0.0),
		Vector3(0.0, 0.8, 7.5), Vector3(-6.0, 0.8, 10.0), Vector3(6.0, 0.8, 10.0),
		Vector3(-9.0, 0.8, -8.0), Vector3(9.0, 0.8, -8.0),
		Vector3(0.0, 1.2, -10.0), Vector3(-16.0, 2.4, -6.0), Vector3(16.0, 2.4, -6.0),
	]
	for idx in range(ring_pts.size()):
		var st: CollectibleStudScript = CollectibleStudScript.new()
		stud_container.add_child(st)
		var val := 1000 if idx % 4 == 0 else (100 if idx % 2 == 0 else 10)
		var col := Color("#28B8FF") if val == 1000 else (Color("#FFD43B") if val == 100 else Color("#CBD5E1"))
		st.setup(ring_pts[idx], val, col)
		st.collected.connect(func(v: int) -> void: stud_collected.emit(v))


# ── 1. GRAND HANGAR SPATIAL DES SABRES (Galaxie) ────────────────────────────
func _build_galaxie_hangar() -> void:
	_add_giant_world_base(Color("#3C4C66"), Color("#2B3952"), Color("#F7C238"))
	# Plateformes latérales d'atterrissage avec escaliers jouables
	_add_elevated_terrace(Vector3(-14.5, 0.75, 0.0), Vector3(8.5, 1.5, 12.0), Color("#465672"), Color("#F7C238"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(14.5, 0.75, 0.0), Vector3(8.5, 1.5, 12.0), Color("#465672"), Color("#F7C238"), Vector3(-1.0, 0.0, 0.0))
	# Deux grandes navettes spatiales garées Est & Ouest
	_add_brick_shuttle(Vector3(-16.0, 1.5, -13.0), -145.0, Color("#F0F4FA"), Color("#1864D4"))
	_add_brick_shuttle(Vector3(16.0, 1.5, -13.0), 145.0, Color("#E2E8F0"), Color("#D62828"))
	# Grande baie monumentale Nord + double anneau-portail violet + tour de contrôle
	for sx in [-8.5, 8.5, -22.0, 22.0]:
		_add_box(Vector3(sx, 4.5, -10.5), Vector3(2.2, 9.0, 2.2), Color("#475876"))
		_add_box(Vector3(sx, 4.8, -9.3), Vector3(0.45, 2.8, 0.16), Color("#FF8822"), 0.0, 0.05, 4.0, false)
	_add_box(Vector3(0.0, 9.2, -10.5), Vector3(48.0, 1.2, 2.4), Color("#36455E"))
	for r_pair in [[3.4, 3.75, "#A84DFF"], [4.3, 4.55, "#28C8FF"]]:
		var portal := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(r_pair[0]); torus.outer_radius = float(r_pair[1]); torus.rings = 36
		portal.mesh = torus
		portal.material_override = BrickMat.plasma_glow(Color(str(r_pair[2])), 4.2)
		portal.position = Vector3(0.0, 4.4, -10.5)
		portal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		add_child(portal)
	# Tour de contrôle spatiale en fond lointain
	_add_windowed_tower(Vector3(0.0, 0.0, -21.0), 9.0, 14.0, 6.0, Color("#334155"), Color("#38BDF8"), Color("#F59E0B"))
	var cry := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.55, -4.4), Color("#22E8FF"), Vector3.ZERO, 1.7, 4.5)
	animated_props.append(cry)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#E02424"), "res://artifacts/meshes/crate.obj", 0.90],
		[Vector3(4.5, 0.25, 2.0),  Color("#F5B81D"), "res://artifacts/meshes/crate.obj", 0.90],
		[Vector3(-12.5, 1.55, 2.0), Color("#1898FF"), "res://artifacts/meshes/crate.obj", 0.90],
		[Vector3(12.5, 1.55, 2.0),  Color("#22C55E"), "res://artifacts/meshes/crate.obj", 0.90],
	])


# ── 2. GRANDE VALLÉE CUBIQUE & MINE D'ÉMERAUDE (Inspiration Minecraft LEGO) ──
func _build_monde_cubique() -> void:
	_add_giant_world_base(Color("#47A844"), Color("#8C6239"), Color("#56C44E"))
	# Rivière bleue sinueuse traversée par le pont central + ponts latéraux
	_add_box(Vector3(0.0, 0.04, -7.2), Vector3(68.0, 0.14, 4.2), Color("#1FA4F0"), 0.05, 0.06, 0.30, false)
	_add_box(Vector3(0.0, 0.20, -7.2), Vector3(5.6, 0.28, 5.2), Color("#A46E3C"))
	# Grande montagne cubique en gradins au nord + entrée de mine lumineuse + cascade !
	_add_box(Vector3(0.0, 2.2, -16.5), Vector3(26.0, 4.4, 10.0), Color("#6E7680"))
	_add_box(Vector3(0.0, 5.6, -18.5), Vector3(18.0, 3.6, 8.0), Color("#5E6670"))
	_add_box(Vector3(0.0, 8.4, -20.0), Vector3(10.0, 2.8, 6.0), Color("#E8F2F8")) # Sommet enneigé !
	_add_box(Vector3(-4.5, 4.0, -11.4), Vector3(2.4, 7.6, 0.5), Color("#26B4FF"), 0.05, 0.06, 0.65, false) # Cascade !
	_add_box(Vector3(3.5, 1.5, -11.3), Vector3(3.4, 3.0, 0.6), Color("#1B2028"), 0.02, 0.30, 0.0, false) # Entrée de mine !
	# Blocs géants de Diamant, Émeraude, Or et Redstone
	var ores := [
		[Vector3(-8.5, 1.4, -4.6), Vector3(2.8, 2.8, 2.8), Color("#6E7680")],
		[Vector3(-8.5, 3.6, -4.6), Vector3(2.2, 1.8, 2.2), Color("#22E8FF")], # Diamant
		[Vector3(8.5, 1.4, -4.6),  Vector3(2.8, 2.8, 2.8), Color("#6E7680")],
		[Vector3(8.5, 3.6, -4.6),  Vector3(2.2, 1.8, 2.2), Color("#18D868")], # Émeraude
		[Vector3(-18.0, 1.8, -11.0), Vector3(3.2, 3.6, 3.2), Color("#F5C724")], # Or
		[Vector3(18.0, 1.8, -11.0),  Vector3(3.2, 3.6, 3.2), Color("#E53935")], # Redstone
	]
	for o in ores:
		_add_box(o[0], o[1], o[2])
	# Maison cubique de bâtisseur à l'Ouest + Tour de guet en briques à l'Est (avec escaliers)
	_add_elevated_terrace(Vector3(-16.0, 0.8, 3.0), Vector3(9.0, 1.6, 9.0), Color("#7D5636"), Color("#47A844"), Vector3(1.0, 0.0, 0.0))
	_add_box(Vector3(-17.5, 3.2, 2.0), Vector3(5.2, 3.2, 5.2), Color("#B87A42"))
	_add_box(Vector3(-17.5, 5.1, 2.0), Vector3(6.2, 0.8, 6.2), Color("#D62828"))
	_add_elevated_terrace(Vector3(16.0, 0.8, 3.0), Vector3(9.0, 1.6, 9.0), Color("#7D5636"), Color("#47A844"), Vector3(-1.0, 0.0, 0.0))
	_add_windowed_tower(Vector3(17.5, 1.6, 2.0), 4.0, 7.5, 4.0, Color("#8A94A0"), Color("#FFD43B"), Color("#47A844"))
	# Forêt de 14 sapins LDraw autour de la vallée !
	var pine_pts := [
		Vector3(-24.0, 0.0, -14.0), Vector3(-20.0, 0.0, -18.0), Vector3(-13.0, 0.0, -13.0),
		Vector3(-10.0, 0.0, -18.0), Vector3(10.0, 0.0, -18.0), Vector3(13.0, 0.0, -13.0),
		Vector3(20.0, 0.0, -18.0), Vector3(24.0, 0.0, -14.0), Vector3(-24.0, 0.0, 8.0),
		Vector3(-20.0, 0.0, 14.0), Vector3(20.0, 0.0, 14.0), Vector3(24.0, 0.0, 8.0),
		Vector3(-12.0, 0.0, 16.0), Vector3(12.0, 0.0, 16.0),
	]
	for pt in pine_pts:
		_add_prop("res://artifacts/meshes/prop_pine.obj", pt, Color("#1E8449"), Vector3.ZERO, 1.65)
	var em := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.65, -3.6), Color("#22F07A"), Vector3.ZERO, 1.6, 4.0)
	animated_props.append(em)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#B87638"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#22E8FF"), "res://artifacts/meshes/brick_2x2.obj", 1.25],
		[Vector3(0.0, 0.25, 6.2),  Color("#18D868"), "res://artifacts/meshes/brick_2x2.obj", 1.25],
	])


# ── 3. GRANDE BAIE DES CORSAIRES & GALION (Inspiration Pirates des Caraïbes) ─
func _build_baie_corsaires() -> void:
	_add_box(Vector3(0.0, -0.4, 0.0), Vector3(72.0, 0.8, 64.0), Color("#1498D4"), 0.10, 0.06)
	_add_studs(Vector3(0.0, 0.055, 0.0), 40, 34, 1.65, Color("#1CA8E4"))
	# Grand ponton central en bois + jetées Est & Ouest
	_add_box(Vector3(0.0, 0.125, 0.0), Vector3(16.0, 0.25, 7.2), Color("#9C6334"), 0.03, 0.22)
	_add_box(Vector3(0.0, 0.27, -3.5), Vector3(16.0, 0.10, 0.26), Color("#F5C724"), 0.18, 0.12, 0.1, false)
	_add_box(Vector3(0.0, 0.27, 3.5), Vector3(16.0, 0.10, 0.26), Color("#F5C724"), 0.18, 0.12, 0.1, false)
	# Grande Île au Trésor centrale au Nord + Îles latérales
	_add_elevated_terrace(Vector3(0.0, 0.45, -12.0), Vector3(22.0, 0.9, 10.0), Color("#ECCE88"), Color("#E6BE6A"), Vector3(0.0, 0.0, 1.0))
	_add_elevated_terrace(Vector3(17.5, 0.70, -4.0), Vector3(11.0, 1.4, 11.0), Color("#E6C278"), Color("#D4AE60"), Vector3(-1.0, 0.0, 0.0))
	# VRAI GALION PIRATE GÉANT à 3 mâts amarré à l'Ouest !
	_add_box(Vector3(-17.0, 1.2, -5.0), Vector3(7.0, 2.4, 17.0), Color("#6E3D1C"))
	_add_box(Vector3(-17.0, 2.9, -11.5), Vector3(6.6, 1.8, 4.5), Color("#5A3014")) # Gaillard arrière
	_add_box(Vector3(-17.0, 2.4, 3.8), Vector3(3.2, 1.2, 4.0), Color("#6E3D1C"))   # Proue
	for mz in [-9.0, -4.5, 0.0]:
		_add_box(Vector3(-17.0, 6.2, mz), Vector3(0.45, 9.0, 0.45), Color("#4A2810"))
		_add_box(Vector3(-17.0, 7.2, mz + 0.35), Vector3(5.8, 3.2, 0.16), Color("#FAF8F2"), 0.01, 0.30, 0.0, false)
		_add_box(Vector3(-17.0, 10.8, mz), Vector3(1.8, 0.9, 0.12), Color("#C91A1A"), 0.02, 0.25, 0.0, false)
	# Phare & Fortin des Corsaires sur l'île Est
	_add_windowed_tower(Vector3(19.0, 1.4, -6.0), 4.6, 11.0, 4.6, Color("#F4F6FA"), Color("#FFD43B"), Color("#D62828"))
	_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(19.0, 12.6, -6.0), Color("#D62828"), Vector3.ZERO, 2.2)
	# 10 Palmiers géants répartis sur les îles
	for pp in [Vector3(-8.0, 0.9, -14.0), Vector3(-4.0, 0.9, -15.5), Vector3(5.5, 0.9, -14.5), Vector3(9.0, 0.9, -13.0), Vector3(14.5, 1.4, -1.0), Vector3(20.5, 1.4, 0.5), Vector3(-22.0, 0.0, 11.0), Vector3(22.0, 0.0, 11.0)]:
		_add_palm_tree(pp, 3.8)
	# Coffres au trésor LDraw + cristal d'or
	_add_prop("res://artifacts/meshes/prop_chest.obj", Vector3(0.0, 0.95, -9.2), Color("#8E5122"), Vector3(0.0, 180.0, 0.0), 1.9)
	_add_prop("res://artifacts/meshes/prop_chest.obj", Vector3(15.5, 1.45, -6.0), Color("#8E5122"), Vector3(0.0, -45.0, 0.0), 1.6)
	var gold := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 1.75, -9.2), Color("#FFD43B"), Vector3.ZERO, 1.45, 3.8)
	animated_props.append(gold)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#8E5122"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#F5B81D"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(0.0, 0.25, 6.0),  Color("#B86B28"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 4. GRAND ATELIER SPATIAL DES INGÉNIEURS & PAS DE TIR FUSÉE ──────────────
func _build_atelier_ingenieurs() -> void:
	_add_giant_world_base(Color("#5B6778"), Color("#3E4959"), Color("#FF9F1A"))
	_add_elevated_terrace(Vector3(-15.5, 0.8, 0.0), Vector3(10.0, 1.6, 14.0), Color("#4A5568"), Color("#FF9F1A"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(15.5, 0.8, 0.0), Vector3(10.0, 1.6, 14.0), Color("#4A5568"), Color("#38BDF8"), Vector3(-1.0, 0.0, 0.0))
	# FUSÉE GÉANTE SATURNE-BRIQUE (14 m de haut) + Tour de lancement rouge !
	_add_box(Vector3(-6.0, 5.2, -13.5), Vector3(3.0, 10.4, 3.0), Color("#F4F7FC"))
	_add_box(Vector3(-6.0, 2.4, -13.5), Vector3(5.6, 4.2, 1.5), Color("#FF7A18"))
	_add_box(Vector3(-6.0, 7.6, -13.5), Vector3(3.2, 0.8, 3.2), Color("#1E3A8A"))
	_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(-6.0, 10.4, -13.5), Color("#E02424"), Vector3.ZERO, 2.2)
	_add_windowed_tower(Vector3(-11.5, 0.0, -13.5), 2.8, 12.5, 2.8, Color("#DC2626"), Color("#FFD43B"), Color("#F59E0B"))
	_add_box(Vector3(-8.8, 8.2, -13.5), Vector3(3.8, 0.45, 1.2), Color("#F59E0B")) # Bras ombilical !
	# Double Station Radar tournante + Centre de Contrôle
	_add_windowed_tower(Vector3(8.5, 0.0, -14.0), 8.0, 8.5, 6.0, Color("#2B6CB0"), Color("#6CE5FF"), Color("#F4F7FC"))
	for rx in [6.0, 11.0]:
		var dish := _add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(rx, 9.2, -14.0), Color("#F4F7FC"), Vector3(-28.0, 0.0, 0.0), 2.2)
		animated_props.append(dish)
	# Établis techniques sur les terrasses + navette en réparation
	_add_brick_shuttle(Vector3(16.0, 1.6, -2.0), 120.0, Color("#F8FAFC"), Color("#FF9F1A"))
	_add_box(Vector3(-16.0, 2.2, -2.0), Vector3(5.6, 1.2, 2.2), Color("#F5B81D"))
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#1898FF"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#FF7A18"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(-13.0, 1.65, 3.0), Color("#F5B81D"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 5. MÉTROPOLE & TOUR DES SUPER-HÉROS (Inspiration Avengers) ───────────────
func _build_metropole_heros() -> void:
	_add_giant_world_base(Color("#435066"), Color("#2E3A4E"), Color("#FF3B4E"))
	# Double anneau héliport lumineux au centre
	for rad in [[2.4, 2.65, "#38BDF8"], [3.8, 4.0, "#FF3B4E"]]:
		var heli := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = float(rad[0]); t.outer_radius = float(rad[1]); t.rings = 36
		heli.mesh = t
		heli.material_override = BrickMat.plasma_glow(Color(str(rad[2])), 3.2)
		heli.position = Vector3(0.0, 0.28, 0.0)
		add_child(heli)
	# Passerelles aériennes Est & Ouest avec escaliers
	_add_elevated_terrace(Vector3(-15.0, 1.0, 0.0), Vector3(9.0, 2.0, 13.0), Color("#334460"), Color("#38BDF8"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(15.0, 1.0, 0.0), Vector3(9.0, 2.0, 13.0), Color("#334460"), Color("#FF3B4E"), Vector3(-1.0, 0.0, 0.0))
	# Skyline grandiose de 9 gratte-ciels illuminés !
	var towers := [
		[Vector3(-24.0, 0.0, -14.0), 5.5, 14.0, 5.0, Color("#334B72"), Color("#FFD43B")],
		[Vector3(-16.0, 0.0, -16.0), 6.0, 18.0, 5.5, Color("#294E86"), Color("#38BDF8")],
		[Vector3(-8.5, 0.0, -18.0),  5.8, 16.0, 5.5, Color("#264478"), Color("#FF9A68")],
		[Vector3(0.0, 0.0, -17.5),   7.6, 23.0, 6.4, Color("#1D3E75"), Color("#38BDF8")], # Méga-Tour des Héros !
		[Vector3(8.5, 0.0, -18.0),   5.8, 16.0, 5.5, Color("#264478"), Color("#FF9A68")],
		[Vector3(16.0, 0.0, -16.0),  6.0, 18.0, 5.5, Color("#294E86"), Color("#38BDF8")],
		[Vector3(24.0, 0.0, -14.0),  5.5, 14.0, 5.0, Color("#334B72"), Color("#FFD43B")],
	]
	for tw in towers:
		_add_windowed_tower(tw[0], float(tw[1]), float(tw[2]), float(tw[3]), tw[4], tw[5], Color("#FF3B4E"))
	# Balise lumineuse héroïque + cristal d'énergie
	_add_box(Vector3(0.0, 14.5, -14.2), Vector3(3.6, 0.65, 0.35), Color("#FF3B4E"), 0.0, 0.05, 4.5, false)
	var beacon := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.75, -5.0), Color("#38BDF8"), Vector3.ZERO, 1.7, 4.5)
	animated_props.append(beacon)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.2), Color("#DC2626"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.2),  Color("#2563EB"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(0.0, 0.25, 6.4),  Color("#F5C724"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 6. GRANDE PLACE « TOUT EST SUPER GÉNIAL ! » (Inspiration LEGO Movie) ─────
func _build_cite_super_genial() -> void:
	_add_giant_world_base(Color("#607288"), Color("#F5C724"), Color("#FF4FD8"))
	# GIGANTESQUE ARC-EN-CIEL EN BRIQUES (18 m d'envergure !)
	var rainbow := [Color("#EF4444"), Color("#F97316"), Color("#FACC15"), Color("#22C55E"), Color("#38BDF8"), Color("#A855F7")]
	for idx in range(rainbow.size()):
		var r := 11.2 - idx * 0.75
		var segs := 15
		for k in range(segs):
			var ang := lerpf(deg_to_rad(12.0), deg_to_rad(168.0), float(k) / float(segs - 1))
			var p := Vector3(cos(ang) * r, sin(ang) * r + 0.4, -11.5)
			_add_box(p, Vector3(1.45, 0.82, 1.1), rainbow[idx], 0.04, 0.12, 0.22, false)
	# Grande scène de concert + 4 tours d'enceintes géantes néon
	for sx in [-9.5, 9.5]:
		_add_box(Vector3(sx, 3.2, -7.5), Vector3(2.8, 6.4, 2.4), Color("#1E293B"))
		_add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(sx, 4.6, -6.2), Color("#FF4FD8"), Vector3(90.0, 0.0, 0.0), 1.4, 1.4)
		_add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(sx, 1.9, -6.2), Color("#38BDF8"), Vector3(90.0, 0.0, 0.0), 1.4, 1.4)
	# Chantier joyeux avec grande grue jaune à l'Ouest + Château Bonbon à l'Est !
	_add_elevated_terrace(Vector3(-16.5, 0.85, 1.0), Vector3(10.0, 1.7, 11.0), Color("#F97316"), Color("#FACC15"), Vector3(1.0, 0.0, 0.0))
	_add_box(Vector3(-18.5, 6.8, -3.0), Vector3(1.4, 12.0, 1.4), Color("#FACC15"))
	_add_box(Vector3(-14.5, 12.2, -3.0), Vector3(10.0, 1.0, 1.2), Color("#FACC15")) # Flèche de grue !
	_add_elevated_terrace(Vector3(16.5, 0.85, 1.0), Vector3(10.0, 1.7, 11.0), Color("#EC4899"), Color("#38BDF8"), Vector3(-1.0, 0.0, 0.0))
	_add_windowed_tower(Vector3(18.0, 1.7, -2.0), 5.0, 10.0, 5.0, Color("#F472B6"), Color("#FEF08A"), Color("#38BDF8"))
	_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(18.0, 11.9, -2.0), Color("#A855F7"), Vector3.ZERO, 2.4)
	# Immeubles pop colorés en fond
	_add_windowed_tower(Vector3(-20.0, 0.0, -18.0), 6.0, 14.0, 5.5, Color("#38BDF8"), Color("#FEF08A"), Color("#EF4444"))
	_add_windowed_tower(Vector3(20.0, 0.0, -18.0),  6.0, 14.0, 5.5, Color("#22C55E"), Color("#FEF08A"), Color("#F97316"))
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#FF4FD8"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#22C55E"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(0.0, 0.25, 6.2),  Color("#FACC15"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 7. GRANDE FORTERESSE & COUR DU CHÂTEAU DE BRIQUES ────────────────────────
func _build_chateau_chevaliers() -> void:
	_add_giant_world_base(Color("#6A8458"), Color("#9CA3AF"), Color("#DC2626"))
	# Douves bleues devant le château + pont-levis royal
	_add_box(Vector3(0.0, 0.04, -7.8), Vector3(54.0, 0.14, 4.4), Color("#1D84C8"), 0.06, 0.08, 0.15, false)
	_add_box(Vector3(0.0, 0.20, -7.8), Vector3(6.4, 0.28, 5.2), Color("#8B5A2B"))
	_add_box(Vector3(0.0, 0.27, 0.0), Vector3(15.2, 0.06, 2.4), Color("#C91A1A"), 0.02, 0.35, 0.0, false)
	# Grande muraille crénelée + Donjon central de 16 m + 4 Tours royales !
	_add_box(Vector3(0.0, 4.2, -13.5), Vector3(34.0, 8.4, 2.8), Color("#8B95A5"))
	for cx in range(-14, 15, 3):
		_add_box(Vector3(float(cx), 9.1, -13.5), Vector3(1.5, 1.5, 2.8), Color("#9CA3AF"))
	_add_windowed_tower(Vector3(0.0, 0.0, -17.5), 9.0, 16.0, 7.0, Color("#7D8798"), Color("#FFD43B"), Color("#1D4ED8"))
	_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(0.0, 16.4, -17.5), Color("#1D4ED8"), Vector3.ZERO, 3.6)
	for sx in [-17.5, -9.0, 9.0, 17.5]:
		_add_windowed_tower(Vector3(sx, 0.0, -13.2), 4.6, 11.5, 4.6, Color("#707A8A"), Color("#FFD43B"), Color("#C91A1A"))
		_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(sx, 11.9, -13.2), Color("#1D4ED8"), Vector3.ZERO, 2.4)
	# Tribunes de tournoi Est & Ouest avec escaliers
	_add_elevated_terrace(Vector3(-15.5, 0.85, 2.0), Vector3(9.0, 1.7, 12.0), Color("#7D8590"), Color("#C91A1A"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(15.5, 0.85, 2.0), Vector3(9.0, 1.7, 12.0), Color("#7D8590"), Color("#F5C724"), Vector3(-1.0, 0.0, 0.0))
	_add_prop("res://artifacts/meshes/prop_chest.obj", Vector3(0.0, 0.25, -4.6), Color("#8E5122"), Vector3(0.0, 180.0, 0.0), 1.6)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#8E5122"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#C91A1A"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 8. GRANDE CITÉ & TEMPLE DORÉ DE LA JUNGLE ────────────────────────────────
func _build_temple_jungle() -> void:
	_add_giant_world_base(Color("#4E8838"), Color("#D6B672"), Color("#22C55E"))
	# Immense Pyramide Maya escaladable à 5 étages au Nord !
	var tiers := [
		[Vector3(0.0, 1.0, -14.5), Vector3(22.0, 2.0, 12.0), Color("#C49A4E")],
		[Vector3(0.0, 3.0, -14.5), Vector3(17.5, 2.0, 9.6),  Color("#D2AA5E")],
		[Vector3(0.0, 5.0, -14.5), Vector3(13.0, 2.0, 7.2),  Color("#DFBA6E")],
		[Vector3(0.0, 7.0, -14.5), Vector3(8.5, 2.0, 5.0),   Color("#ECC87C")],
		[Vector3(0.0, 8.8, -14.5), Vector3(4.8, 1.6, 3.4),   Color("#F5D68E")],
	]
	for t in tiers:
		_add_box(t[0], t[1], t[2])
	var relic := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 9.8, -14.5), Color("#22F078"), Vector3.ZERO, 2.4, 4.5)
	animated_props.append(relic)
	# Deux sanctuaires latéraux avec escaliers
	_add_elevated_terrace(Vector3(-16.5, 0.9, -2.0), Vector3(9.5, 1.8, 10.5), Color("#C8A258"), Color("#22C55E"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(16.5, 0.9, -2.0), Vector3(9.5, 1.8, 10.5), Color("#C8A258"), Color("#22C55E"), Vector3(-1.0, 0.0, 0.0))
	# Canopée dense de 14 palmiers de la jungle !
	for pp in [
		Vector3(-13.0, 0.0, -10.0), Vector3(-19.0, 0.0, -13.0), Vector3(-23.0, 0.0, -8.0),
		Vector3(13.0, 0.0, -10.0), Vector3(19.0, 0.0, -13.0), Vector3(23.0, 0.0, -8.0),
		Vector3(-10.0, 0.0, 8.0), Vector3(-18.0, 0.0, 11.0), Vector3(10.0, 0.0, 8.0),
		Vector3(18.0, 0.0, 11.0), Vector3(-24.0, 0.0, 4.0), Vector3(24.0, 0.0, 4.0),
	]:
		_add_palm_tree(pp, 4.2)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#C8A258"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#22C55E"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 9. GRANDE BASE POLAIRE & GLACIER ARCTIQUE ────────────────────────────────
func _build_base_polaire() -> void:
	_add_giant_world_base(Color("#D8EEFA"), Color("#A8D8F0"), Color("#FF6A1A"))
	# Terrasses de station arctique orange fluo Est & Ouest
	_add_elevated_terrace(Vector3(-15.5, 0.85, -1.0), Vector3(10.5, 1.7, 12.0), Color("#FF6A1A"), Color("#F8FAFC"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(15.5, 0.85, -1.0), Vector3(10.5, 1.7, 12.0), Color("#2B6CB0"), Color("#FF6A1A"), Vector3(-1.0, 0.0, 0.0))
	# Grand Dôme Laboratoire Arctique au Nord + Radar géant
	_add_windowed_tower(Vector3(-9.0, 0.0, -14.0), 8.5, 7.5, 6.5, Color("#FF6A1A"), Color("#38BDF8"), Color("#F8FAFC"))
	var dish := _add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(-9.0, 8.2, -14.0), Color("#FFFFFF"), Vector3(-25.0, 0.0, 0.0), 2.4)
	animated_props.append(dish)
	# Chaîne de grands glaciers cristallins translucides au Nord & Est !
	for g in [
		[Vector3(4.0, 0.0, -15.0), 5.5], [Vector3(11.0, 0.0, -13.5), 4.6],
		[Vector3(18.0, 0.0, -15.5), 6.2], [Vector3(-20.0, 0.0, -14.0), 5.0],
		[Vector3(-24.0, 0.0, 8.0), 3.8], [Vector3(24.0, 0.0, 8.0), 3.8],
	]:
		var ic := _add_prop("res://artifacts/meshes/crystal.obj", g[0], Color("#6CE5FF"), Vector3.ZERO, float(g[1]), 1.1)
		animated_props.append(ic)
	_add_brick_shuttle(Vector3(16.0, 1.7, -2.0), 135.0, Color("#FF6A1A"), Color("#F8FAFC"))
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.0), Color("#FF6A1A"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.0),  Color("#38BDF8"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 10. GRAND STADE CIRCUIT TURBO NÉON ───────────────────────────────────────
func _build_circuit_turbo() -> void:
	_add_giant_world_base(Color("#2E3548"), Color("#202636"), Color("#00F0FF"))
	# Ligne d'arrivée en damier élargie
	for ix in range(-6, 7):
		var col := Color("#FFFFFF") if (ix % 2 == 0) else Color("#141822")
		_add_box(Vector3(ix * 1.15, 0.26, 0.0), Vector3(1.10, 0.05, 1.1), col, 0.05, 0.12, 0.0, false)
	# 4 Grandes Arches Néon formant un tunnel de vitesse futuriste !
	var arch_zs := [-15.0, -10.0, -5.0, 6.5]
	for i in range(arch_zs.size()):
		var az: float = float(arch_zs[i])
		var col_n := Color("#00F0FF") if i % 2 == 0 else Color("#FF3CE0")
		_add_box(Vector3(-8.2, 3.4, az), Vector3(0.65, 6.8, 0.65), col_n, 0.0, 0.05, 3.4, false)
		_add_box(Vector3(8.2, 3.4, az), Vector3(0.65, 6.8, 0.65), col_n, 0.0, 0.05, 3.4, false)
		_add_box(Vector3(0.0, 6.6, az), Vector3(17.0, 0.65, 0.65), col_n, 0.0, 0.05, 3.4, false)
	# Grandes Tribunes Spectateurs Est & Ouest avec gradins colorés !
	_add_elevated_terrace(Vector3(-16.5, 0.9, 0.0), Vector3(9.5, 1.8, 22.0), Color("#334155"), Color("#00F0FF"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(16.5, 0.9, 0.0), Vector3(9.5, 1.8, 22.0), Color("#334155"), Color("#FF3CE0"), Vector3(-1.0, 0.0, 0.0))
	var grad_cols: Array[Color] = [Color("#EF4444"), Color("#FACC15"), Color("#38BDF8")]
	for step_i in range(3):
		var col_g: Color = grad_cols[step_i]
		_add_box(Vector3(-20.0 - step_i * 1.4, 2.5 + step_i * 1.1, 0.0), Vector3(1.3, 0.9, 20.0), col_g)
		_add_box(Vector3(20.0 + step_i * 1.4, 2.5 + step_i * 1.1, 0.0), Vector3(1.3, 0.9, 20.0), col_g)
	# Méga-Podium 1-2-3 + Trophée Cristal Géant au Nord !
	_add_box(Vector3(0.0, 1.1, -18.5), Vector3(3.6, 2.2, 3.0), Color("#FACC15"))
	_add_box(Vector3(-3.8, 0.75, -18.5), Vector3(3.2, 1.5, 3.0), Color("#CBD5E1"))
	_add_box(Vector3(3.8, 0.55, -18.5), Vector3(3.2, 1.1, 3.0), Color("#D97706"))
	var trophy := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 2.4, -18.5), Color("#FFD43B"), Vector3.ZERO, 2.1, 4.2)
	animated_props.append(trophy)
	_spawn_force_objects([
		[Vector3(-4.5, 0.25, 2.5), Color("#00F0FF"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(4.5, 0.25, 2.5),  Color("#FF3CE0"), "res://artifacts/meshes/crate.obj", 0.92],
	])


# ── 11. Q.G. AGENT SECRET & COFFRE-FORT LASER ────────────────────────────────
func _build_qg_agent_secret() -> void:
	_add_giant_world_base(Color("#222938"), Color("#181E2B"), Color("#FF2A4B"))
	# Allée haute sécurité avec bandes cyan et rouge espion
	_add_box(Vector3(0.0, 0.27, -2.0), Vector3(11.0, 0.04, 24.0), Color("#1A202E"), 0.14, 0.10, 0.0, false)
	for sx in [-5.6, 5.6]:
		_add_box(Vector3(sx, 0.29, -2.0), Vector3(0.28, 0.05, 24.0), Color("#00E5FF"), 0.0, 0.05, 2.8, false)
	# Passerelles d'observation Est & Ouest avec escaliers d'infiltration
	_add_elevated_terrace(Vector3(-15.5, 0.95, -2.0), Vector3(9.5, 1.9, 18.0), Color("#2D3748"), Color("#00E5FF"), Vector3(1.0, 0.0, 0.0))
	_add_elevated_terrace(Vector3(15.5, 0.95, -2.0), Vector3(9.5, 1.9, 18.0), Color("#2D3748"), Color("#FF2A4B"), Vector3(-1.0, 0.0, 0.0))
	# Grand Coffre-Fort Blindé au fond de la salle (porte circulaire + anneaux lumineux)
	_add_box(Vector3(0.0, 4.8, -16.5), Vector3(16.0, 9.6, 3.0), Color("#1E2636"), 0.45, 0.18)
	_add_box(Vector3(0.0, 4.8, -14.8), Vector3(8.4, 7.6, 0.6), Color("#334155"), 0.65, 0.14)
	var vault_ring := MeshInstance3D.new()
	var vt := TorusMesh.new()
	vt.inner_radius = 2.4
	vt.outer_radius = 3.1
	vault_ring.mesh = vt
	vault_ring.material_override = BrickMat.abs_plastic(Color("#94A3B8"), 0.75, 0.14, 0.0)
	vault_ring.position = Vector3(0.0, 4.6, -14.3)
	vault_ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(vault_ring)
	var vault_core := MeshInstance3D.new()
	var vc := CylinderMesh.new()
	vc.top_radius = 0.85
	vc.bottom_radius = 0.85
	vc.height = 0.45
	vault_core.mesh = vc
	vault_core.material_override = BrickMat.plasma_glow(Color("#FF2A4B"), 3.6)
	vault_core.position = Vector3(0.0, 4.6, -14.1)
	vault_core.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(vault_core)
	animated_props.append(vault_ring)
	# Écrans de contrôle & paraboles radars espions sur les tours latérales
	for sx in [-12.0, 12.0]:
		_add_box(Vector3(sx, 3.8, -14.5), Vector3(5.2, 3.2, 0.35), Color("#0F172A"), 0.2, 0.1)
		_add_box(Vector3(sx, 3.8, -14.25), Vector3(4.6, 2.5, 0.12), Color("#0EA5E9"), 0.0, 0.08, 2.4, false)
	var dish_l := _add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(-15.5, 2.6, -8.0), Color("#E2E8F0"), Vector3(-20.0, 35.0, 0.0), 1.8)
	var dish_r := _add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(15.5, 2.6, -8.0), Color("#E2E8F0"), Vector3(-20.0, -35.0, 0.0), 1.8)
	animated_props.append(dish_l)
	animated_props.append(dish_r)
	# Pylônes d'alerte lumineux
	for pz in [-10.0, -2.0, 6.0]:
		for sx in [-9.2, 9.2]:
			_add_box(Vector3(sx, 2.6, pz), Vector3(0.9, 5.2, 0.9), Color("#334155"), 0.35, 0.16)
			_add_box(Vector3(sx, 5.3, pz), Vector3(0.55, 0.45, 0.55), Color("#FF2A4B"), 0.0, 0.05, 4.0, false)
	_spawn_force_objects([
		[Vector3(-6.2, 0.25, 3.2), Color("#38BDF8"), "res://artifacts/meshes/crate.obj", 0.92],
		[Vector3(6.2, 0.25, 3.2),  Color("#F59E0B"), "res://artifacts/meshes/crate.obj", 0.92],
	])
