class_name SceneBuilder10
extends Node3D

## Constructeur modulaire des 10 Scènes 3D LEGO (pièces officielles LDraw CC BY 4.0).
## Utilisé par la Galerie Carrousel (`StudioGallery.tscn`), l'Arène Jouable et le Conteur Vocal IA.

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const ForceThrowableScript := preload("res://artifacts/props/force_throwable.gd")

var current_scene_id: String = "galaxie_hangar"
var animated_props: Array[Node3D] = []
var throwables: Array[ForceThrowableScript] = []


func build_scene(scene_id: String, world_env: WorldEnvironment = null) -> void:
	current_scene_id = scene_id
	for c in get_children():
		c.queue_free()
	animated_props.clear()
	throwables.clear()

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
		_:
			_apply_sky(world_env, "#1E3256", "#547AB2", "#243652", "#3F5A82", "#8EB2E6", 1.18)
			_build_galaxie_hangar()

	_add_studio_lights()


func step_animation(delta: float) -> void:
	for p in animated_props:
		if is_instance_valid(p):
			p.rotation.y += delta * 1.1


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
	env.ssao_intensity = 1.15
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.85
	env.glow_intensity = 0.52
	env.glow_bloom = 0.10
	world_env.environment = env


func _add_studio_lights() -> void:
	var overhead := OmniLight3D.new()
	overhead.light_color = Color("#FFF6E8")
	overhead.light_energy = 0.72
	overhead.omni_range = 20.0
	overhead.position = Vector3(0.0, 6.8, 5.2)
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
	cyl.top_radius = step * 0.30
	cyl.bottom_radius = step * 0.30
	cyl.height = step * 0.16
	cyl.radial_segments = 12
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


func _add_base_arena(floor_col: Color, stage_col: Color, trim_col: Color) -> void:
	_add_box(Vector3(0.0, -0.35, 0.0), Vector3(26.0, 0.7, 18.0), floor_col, 0.08, 0.12)
	_add_studs(Vector3(0.0, 0.064, 0.0), 30, 20, 0.8, floor_col)
	_add_box(Vector3(0.0, 0.125, 0.0), Vector3(11.0, 0.25, 5.2), stage_col, 0.14, 0.09)
	_add_box(Vector3(0.0, 0.27, -2.55), Vector3(11.0, 0.08, 0.22), trim_col, 0.12, 0.11, 0.15, false)
	_add_box(Vector3(0.0, 0.27, 2.55), Vector3(11.0, 0.08, 0.22), trim_col, 0.12, 0.11, 0.15, false)


# ── 1. Hangar Spatial des Sabres (Galaxie) ───────────────────────────────────
func _build_galaxie_hangar() -> void:
	_add_base_arena(Color("#3C4C66"), Color("#2B3952"), Color("#F7C238"))
	for sx in [-6.8, 6.8]:
		_add_box(Vector3(sx, 2.5, -5.8), Vector3(1.6, 5.0, 1.6), Color("#475876"))
		_add_box(Vector3(sx, 3.1, -4.95), Vector3(0.35, 1.4, 0.12), Color("#FF8822"), 0.0, 0.05, 4.2, false)
	_add_box(Vector3(0.0, 5.2, -5.8), Vector3(12.2, 0.75, 1.4), Color("#475876"))
	var portal := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 2.15; torus.outer_radius = 2.38; torus.rings = 32
	portal.mesh = torus
	portal.material_override = BrickMat.plasma_glow(Color("#A84DFF"), 4.6)
	portal.position = Vector3(0.0, 2.6, -5.9)
	portal.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	add_child(portal)
	var cry := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.55, -2.8), Color("#22E8FF"), Vector3.ZERO, 1.4, 4.5)
	animated_props.append(cry)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(-3.8, 0.25, 1.5), Color("#E02424"), Vector3.ZERO, 0.88)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(3.8, 0.25, 1.5), Color("#F5B81D"), Vector3.ZERO, 0.88)


# ── 2. Vallée Cubique & Mine d'Émeraude (Inspiration Minecraft LEGO) ─────────
func _build_monde_cubique() -> void:
	_add_base_arena(Color("#47A844"), Color("#8C6239"), Color("#56C44E"))
	# Rivière bleue cubique en briques
	_add_box(Vector3(0.0, 0.04, -4.6), Vector3(24.0, 0.14, 2.4), Color("#1FA4F0"), 0.05, 0.06, 0.35, false)
	# Collines de blocs empilés & blocs de minerais (Diamant, Émeraude, Or, Redstone)
	var ore_specs := [
		[Vector3(-6.2, 0.9, -4.2), Vector3(2.2, 1.8, 2.2), Color("#6E7680")],
		[Vector3(-6.2, 2.4, -4.2), Vector3(1.6, 1.2, 1.6), Color("#22E8FF")], # Bloc Diamant !
		[Vector3(6.2, 0.9, -4.2),  Vector3(2.2, 1.8, 2.2), Color("#6E7680")],
		[Vector3(6.2, 2.4, -4.2),  Vector3(1.6, 1.2, 1.6), Color("#18D868")], # Bloc Émeraude !
		[Vector3(-8.4, 1.2, -1.0), Vector3(2.4, 2.4, 2.4), Color("#7D5636")],
		[Vector3(-8.4, 2.6, -1.0), Vector3(2.4, 0.45, 2.4), Color("#47A844")],
		[Vector3(8.4, 1.2, -1.0),  Vector3(2.4, 2.4, 2.4), Color("#7D5636")],
		[Vector3(8.4, 2.6, -1.0),  Vector3(2.4, 0.45, 2.4), Color("#47A844")],
	]
	for sp in ore_specs:
		_add_box(sp[0], sp[1], sp[2])
	# Sapins LDraw officiels !
	for tx in [-7.6, -4.2, 4.2, 7.6]:
		_add_prop("res://artifacts/meshes/prop_pine.obj", Vector3(tx, 0.0, -6.0), Color("#1E8449"), Vector3.ZERO, 1.35)
	var em := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.65, -2.9), Color("#22F07A"), Vector3.ZERO, 1.5, 4.0)
	animated_props.append(em)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(-4.0, 0.25, 1.5), Color("#B87638"), Vector3.ZERO, 0.9)
	_add_prop("res://artifacts/meshes/brick_2x2.obj", Vector3(4.0, 0.25, 1.5), Color("#22E8FF"), Vector3.ZERO, 1.2, 0.6)


# ── 3. Baie des Corsaires & Île au Trésor (Inspiration Pirates des Caraïbes) ─
func _build_baie_corsaires() -> void:
	# Mer turquoise brillante + ponton en bois + île sable doré
	_add_box(Vector3(0.0, -0.35, 0.0), Vector3(26.0, 0.7, 18.0), Color("#1498D4"), 0.12, 0.06)
	_add_studs(Vector3(0.0, 0.064, 0.0), 28, 18, 0.85, Color("#1CA8E4"))
	_add_box(Vector3(0.0, 0.125, 0.0), Vector3(11.4, 0.25, 5.4), Color("#9C6334"), 0.03, 0.22)
	_add_box(Vector3(0.0, 0.27, -2.6), Vector3(11.4, 0.10, 0.24), Color("#F5C724"), 0.18, 0.12, 0.1, false)
	_add_box(Vector3(0.0, 0.27, 2.6), Vector3(11.4, 0.10, 0.24), Color("#F5C724"), 0.18, 0.12, 0.1, false)
	# Îlot de sable au fond + Mât de galion avec voile blanche
	_add_box(Vector3(0.0, 0.35, -5.6), Vector3(14.0, 0.7, 4.2), Color("#ECCE88"))
	_add_box(Vector3(-5.8, 2.6, -5.2), Vector3(0.38, 5.0, 0.38), Color("#6B3E1E"))
	_add_box(Vector3(-5.8, 3.6, -4.8), Vector3(3.4, 2.2, 0.12), Color("#FAF8F2"), 0.01, 0.30, 0.0, false)
	# Palmiers LEGO feuillus (tronc + couronne 4 palmes vertes)
	for px in [5.4, 7.6, -8.2]:
		_add_box(Vector3(px, 1.5, -5.2), Vector3(0.42, 2.8, 0.42), Color("#8B5A2B"))
		for ang in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
			var leaf := _add_box(Vector3(px, 3.05, -5.2), Vector3(2.2, 0.16, 0.48), Color("#239B56"), 0.02, 0.18, 0.0, false)
			leaf.rotation_degrees = Vector3(0.0, ang, -16.0)
	# Coffres au trésor LDraw (4738a.dat) + tenons d'or
	_add_prop("res://artifacts/meshes/prop_chest.obj", Vector3(0.0, 0.72, -4.6), Color("#8E5122"), Vector3(0.0, 180.0, 0.0), 1.65)
	_add_prop("res://artifacts/meshes/prop_chest.obj", Vector3(3.9, 0.25, 1.4), Color("#8E5122"), Vector3(0.0, -35.0, 0.0), 1.35)
	var gold := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 1.35, -4.6), Color("#FFD43B"), Vector3.ZERO, 1.25, 3.5)
	animated_props.append(gold)


# ── 4. Atelier Spatial des Ingénieurs ────────────────────────────────────────
func _build_atelier_ingenieurs() -> void:
	_add_base_arena(Color("#5B6778"), Color("#3E4959"), Color("#FF9F1A"))
	# Grande Fusée Spatiale LEGO au fond (cônes LDraw 3943b.dat + corps blanc/orange)
	_add_box(Vector3(-4.6, 2.1, -5.2), Vector3(1.6, 4.2, 1.6), Color("#F4F7FC"))
	_add_box(Vector3(-4.6, 1.2, -5.2), Vector3(2.8, 1.8, 0.8), Color("#FF7A18"))
	_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(-4.6, 4.2, -5.2), Color("#E02424"), Vector3.ZERO, 1.3)
	# Station Radar tournante (3960.dat)
	_add_box(Vector3(5.2, 1.5, -5.2), Vector3(1.8, 3.0, 1.8), Color("#2B6CB0"))
	var dish := _add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(5.2, 3.3, -5.2), Color("#F4F7FC"), Vector3(-30.0, 0.0, 0.0), 1.8)
	animated_props.append(dish)
	# Établi technique central + caisses d'outils
	_add_box(Vector3(0.0, 0.8, -4.8), Vector3(4.2, 1.1, 1.4), Color("#F5B81D"))
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(-3.8, 0.25, 1.4), Color("#1898FF"), Vector3.ZERO, 0.9)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(3.8, 0.25, 1.4), Color("#FF7A18"), Vector3.ZERO, 0.9)


# ── 5. Tour de la Métropole des Super-Héros (Inspiration Avengers) ───────────
func _build_metropole_heros() -> void:
	_add_base_arena(Color("#435066"), Color("#2E3A4E"), Color("#FF3B4E"))
	# Anneau Héliport lumineux sur le pont central
	var heli := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 1.95; t.outer_radius = 2.18; t.rings = 32
	heli.mesh = t
	heli.material_override = BrickMat.plasma_glow(Color("#38BDF8"), 3.2)
	heli.position = Vector3(0.0, 0.28, 0.0)
	add_child(heli)
	# Gratte-ciels de la Métropole en arrière-plan
	var towers := [
		[Vector3(-7.4, 3.2, -6.2), Vector3(2.4, 6.4, 2.2), Color("#384C6E")],
		[Vector3(-3.8, 4.2, -6.8), Vector3(2.6, 8.4, 2.2), Color("#2B5A9E")],
		[Vector3(0.0, 4.8, -7.2),  Vector3(3.2, 9.6, 2.4), Color("#1E4278")],
		[Vector3(3.8, 4.0, -6.8),  Vector3(2.6, 8.0, 2.2), Color("#2B5A9E")],
		[Vector3(7.4, 3.2, -6.2),  Vector3(2.4, 6.4, 2.2), Color("#384C6E")],
	]
	for tw in towers:
		_add_box(tw[0], tw[1], tw[2])
	# Balise lumineuse au sommet de la tour centrale
	_add_box(Vector3(0.0, 4.2, -5.9), Vector3(1.6, 0.32, 0.2), Color("#FF3B4E"), 0.0, 0.05, 4.5, false)
	var beacon := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 0.75, -3.1), Color("#38BDF8"), Vector3.ZERO, 1.4, 4.5)
	animated_props.append(beacon)


# ── 6. Place « Tout est Super Génial ! » (Inspiration LEGO Movie) ────────────
func _build_cite_super_genial() -> void:
	_add_base_arena(Color("#607288"), Color("#F5C724"), Color("#FF4FD8"))
	# Grand Arc-en-Ciel en briques 6 couleurs derrière la scène !
	var rainbow := [Color("#EF4444"), Color("#F97316"), Color("#FACC15"), Color("#22C55E"), Color("#38BDF8"), Color("#A855F7")]
	for idx in range(rainbow.size()):
		var r := 5.6 - idx * 0.45
		var segs := 11
		for k in range(segs):
			var ang := lerpf(deg_to_rad(15.0), deg_to_rad(165.0), float(k) / float(segs - 1))
			var p := Vector3(cos(ang) * r, sin(ang) * r + 0.2, -5.8)
			_add_box(p, Vector3(0.85, 0.55, 0.7), rainbow[idx], 0.04, 0.12, 0.25, false)
	# Enceintes de concert pop + blocs colorés joyeux
	for sx in [-6.8, 6.8]:
		_add_box(Vector3(sx, 1.8, -4.4), Vector3(1.8, 3.6, 1.6), Color("#1E293B"))
		_add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(sx, 2.6, -3.5), Color("#FF4FD8"), Vector3(90.0, 0.0, 0.0), 0.9, 1.2)
		_add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(sx, 1.1, -3.5), Color("#38BDF8"), Vector3(90.0, 0.0, 0.0), 0.9, 1.2)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(-4.0, 0.25, 1.5), Color("#FF4FD8"), Vector3.ZERO, 0.9)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(4.0, 0.25, 1.5), Color("#22C55E"), Vector3.ZERO, 0.9)


# ── 7. Cour du Château de Briques ────────────────────────────────────────────
func _build_chateau_chevaliers() -> void:
	_add_base_arena(Color("#7D8590"), Color("#9CA3AF"), Color("#DC2626"))
	# Tapis royal rouge au centre
	_add_box(Vector3(0.0, 0.26, 0.0), Vector3(10.6, 0.06, 2.0), Color("#C91A1A"), 0.02, 0.35, 0.0, false)
	# Muraille crénelée + deux tours de château
	_add_box(Vector3(0.0, 2.2, -6.0), Vector3(13.0, 4.4, 1.6), Color("#8B95A5"))
	for sx in [-6.8, 6.8]:
		_add_box(Vector3(sx, 3.1, -5.8), Vector3(2.4, 6.2, 2.4), Color("#707A8A"))
		_add_prop("res://artifacts/meshes/prop_cone_4x4.obj", Vector3(sx, 6.2, -5.8), Color("#1D4ED8"), Vector3.ZERO, 1.6)
	for cx in range(-4, 5, 2):
		_add_box(Vector3(cx * 1.2, 4.8, -5.8), Vector3(0.9, 0.9, 1.6), Color("#9CA3AF"))
	_add_prop("res://artifacts/meshes/prop_chest.obj", Vector3(0.0, 0.25, -3.5), Color("#8E5122"), Vector3(0.0, 180.0, 0.0), 1.4)


# ── 8. Temple Doré de la Jungle ──────────────────────────────────────────────
func _build_temple_jungle() -> void:
	_add_base_arena(Color("#4E8838"), Color("#D6B672"), Color("#22C55E"))
	# Pyramide à degrés en briques sable/or
	_add_box(Vector3(0.0, 0.8, -5.8), Vector3(9.6, 1.6, 3.6), Color("#C8A258"))
	_add_box(Vector3(0.0, 2.2, -5.8), Vector3(6.8, 1.4, 2.8), Color("#D8B468"))
	_add_box(Vector3(0.0, 3.5, -5.8), Vector3(4.0, 1.2, 2.2), Color("#E8C678"))
	var relic := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 4.2, -5.6), Color("#22F078"), Vector3.ZERO, 1.5, 4.5)
	animated_props.append(relic)
	for px in [-7.2, -5.2, 5.2, 7.2]:
		_add_box(Vector3(px, 1.5, -4.2), Vector3(0.45, 3.0, 0.45), Color("#784A24"))
		for ang in [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]:
			var lf := _add_box(Vector3(px, 3.15, -4.2), Vector3(2.3, 0.16, 0.50), Color("#1E8449"), 0.02, 0.18, 0.0, false)
			lf.rotation_degrees = Vector3(0.0, ang, -16.0)


# ── 9. Base Polaire des Explorateurs ─────────────────────────────────────────
func _build_base_polaire() -> void:
	_add_base_arena(Color("#D8EEFA"), Color("#A8D8F0"), Color("#FF6A1A"))
	# Glaciers translucides + station arctique orange fluo
	_add_box(Vector3(-5.8, 1.6, -5.2), Vector3(3.4, 3.2, 2.4), Color("#FF6A1A"))
	_add_box(Vector3(-5.8, 2.0, -3.9), Vector3(2.2, 1.1, 0.2), Color("#1898FF"), 0.1, 0.08, 0.8, false)
	var dish := _add_prop("res://artifacts/meshes/prop_radar_dish.obj", Vector3(-5.8, 3.5, -5.2), Color("#FFFFFF"), Vector3(-25.0, 0.0, 0.0), 1.6)
	animated_props.append(dish)
	for ix in [3.4, 6.2, -8.5]:
		var ic := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(ix, 0.2, -4.6), Color("#6CE5FF"), Vector3.ZERO, 2.8, 1.4)
		animated_props.append(ic)
	_add_prop("res://artifacts/meshes/crate.obj", Vector3(3.8, 0.25, 1.4), Color("#FF6A1A"), Vector3.ZERO, 0.9)


# ── 10. Arène Circuit Turbo Néon ─────────────────────────────────────────────
func _build_circuit_turbo() -> void:
	_add_base_arena(Color("#2E3548"), Color("#202636"), Color("#00F0FF"))
	# Damier de ligne d'arrivée
	for ix in range(-4, 5):
		var col := Color("#FFFFFF") if (ix % 2 == 0) else Color("#141822")
		_add_box(Vector3(ix * 1.1, 0.26, 0.0), Vector3(1.05, 0.05, 0.9), col, 0.05, 0.12, 0.0, false)
	# Arches néon cyan & magenta
	for az in [-4.5, -1.8]:
		var col_n := Color("#00F0FF") if az < -3.0 else Color("#FF3CE0")
		_add_box(Vector3(-5.4, 2.2, az), Vector3(0.45, 4.4, 0.45), col_n, 0.0, 0.05, 3.5, false)
		_add_box(Vector3(5.4, 2.2, az), Vector3(0.45, 4.4, 0.45), col_n, 0.0, 0.05, 3.5, false)
		_add_box(Vector3(0.0, 4.3, az), Vector3(11.2, 0.45, 0.45), col_n, 0.0, 0.05, 3.5, false)
	# Podium 1-2-3 au fond
	_add_box(Vector3(0.0, 0.65, -5.6), Vector3(2.0, 1.3, 1.8), Color("#FACC15"))
	_add_box(Vector3(-2.1, 0.45, -5.6), Vector3(1.8, 0.9, 1.8), Color("#CBD5E1"))
	_add_box(Vector3(2.1, 0.32, -5.6), Vector3(1.8, 0.64, 1.8), Color("#D97706"))
	var trophy := _add_prop("res://artifacts/meshes/crystal.obj", Vector3(0.0, 1.35, -5.6), Color("#FFD43B"), Vector3.ZERO, 1.2, 4.0)
	animated_props.append(trophy)
